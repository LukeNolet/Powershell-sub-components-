# PowerShell sub-components

Master collection of reusable, tested-by-use PowerShell building blocks for the Windows
toolkits (Event Viewer Diagnostic, Secure Boot 2023 Audit & Enroll, Audit Mode & Sysprep,
System Repair Toolkit, DiskCheck). Build new scripts from these instead of rewriting them.

## Rules for every component

- Windows PowerShell 5.1 **and** PowerShell 7.x, `Set-StrictMode -Version 2.0` safe.
- Pure 7-bit ASCII, CRLF line endings (enforced by `.gitattributes`).
- No registry or power-plan changes unless the component says so in its header.
  Session guards restore everything they change.
- Every file starts with a header: `Component`, `Version` (SemVer), `Requires`,
  `Depends on`, `Purpose` and, where code came from a tool, `Source`.
- Functions use the `Toolkit` noun prefix (`Get-ToolkitSafeProperty`) so they never
  clash with a tool's own functions.
- Tools ship as standalone scripts, so components are **copied verbatim** into each tool
  (dot-sourced from a `components\` folder, or pasted into an embedded payload). Do not
  edit a copied function inside a tool: change it here, bump the component version,
  then copy it again. The verify tooling compares embedded copies with this repository.

## Catalogue

| Component | Version | Functions | Depends on |
| --- | --- | --- | --- |
| `console/Toolkit-Activity.ps1` | 1.0.0 | `Start-ToolkitActivity`, `Set-ToolkitActivityStep`, `Write-ToolkitActivityStatus`, `Clear-ToolkitActivityStatus`, `Set-ToolkitActivityWaiting`, `Invoke-ToolkitProcessWithActivity`, `Stop-ToolkitActivity`, `Format-ToolkitDuration` | SessionGuards (optional, taskbar) |
| `console/Toolkit-Confirm.ps1` | 1.0.0 | `Read-ToolkitTypedConfirmation` | none |
| `console/Toolkit-ScrollbackReplay.ps1` | 1.1.0 | `Enter-ToolkitAltBuffer`, `Exit-ToolkitAltBuffer`, `Wait-ToolkitExitKey`, `Write-Host` proxy | none |
| `console/Toolkit-SessionGuards.ps1` | 1.0.0 | `Enter-ToolkitSessionGuards`, `Exit-ToolkitSessionGuards`, `Set-ToolkitTaskbarProgress` | ScrollbackReplay |
| `console/Toolkit-TimedChoice.ps1` | 1.0.0 | `Read-ToolkitTimedChoice` | SafeHelpers |
| `core/Toolkit-SafeHelpers.ps1` | 1.0.0 | `Get-ToolkitSafeProperty`, `Get-ToolkitItemCount`, `Invoke-ToolkitNativeCommand`, `Test-ToolkitAdministrator`, `Test-ToolkitInteractiveSession`, `Get-ToolkitRegValue` | none |
| `io/Toolkit-OutputDir.ps1` | 1.0.0 | `Resolve-ToolkitWritableDir` | none |
| `logging/Toolkit-Log.ps1` | 1.0.0 | `Initialize-ToolkitLog`, `Write-ToolkitLog`, `Write-ToolkitDebugOnly`, `Stop-ToolkitLog` | none |
| `secureboot/Toolkit-SecureBootStatus.ps1` | 1.0.1 | `Get-ToolkitSecureBootState` | none |
| `system/Toolkit-MemoryCheck.ps1` | 1.0.0 | `Get-ToolkitMemoryStatus`, `Test-ToolkitFreeMemory` | none |

The `.cmd` launcher template (admin check, UAC, Windows Terminal handoff, payload
loader, crash-safe scroll restore) and the verify tooling live in `launcher/` and
`tools/`.

## Running indicator and progress (no Write-Progress)

`console/Toolkit-Activity.ps1` replaces `Write-Progress`. It gives four signals that
the tool is alive and how far it has got:

1. A timestamped step line, `[06:14:02] Step 3 of 7: DISM ScanHealth`, written with
   `Write-Host` so it is logged and replayed.
2. A live status line redrawn in place: spinner, step, label, percent when known and
   elapsed time. It is transient and never logged.
3. A heartbeat in the window title, updated every second from a background runspace:
   `[/ RUNNING 03:12 3/7 42%] Tool - Label`. It keeps moving while the script waits
   on a long cmdlet or program. It shows `WAITING FOR INPUT` during prompts.
4. Windows Terminal tab and taskbar progress: the percent when known, a busy
   indicator when not, and yellow (paused) while waiting for input.

```powershell
Start-ToolkitActivity -Name 'System Repair' -TotalSteps 4
Set-ToolkitActivityStep -Step 3 -Label 'DISM RestoreHealth'
$r = Invoke-ToolkitProcessWithActivity -FilePath "$env:SystemRoot\System32\dism.exe" `
        -ArgumentList '/Online /Cleanup-Image /RestoreHealth' -Label 'DISM RestoreHealth' -LogPath $log
# $r.ExitCode, $r.Output (lines without the progress bar), $r.ErrorOutput,
# $r.LastPercent, $r.Duration, $r.DurationText
Set-ToolkitActivityWaiting -Waiting $true    # around a prompt; Set-ToolkitActivityStep clears it
...
finally { Stop-ToolkitActivity -Result Completed; Exit-ToolkitSessionGuards }
```

`Invoke-ToolkitProcessWithActivity` redirects the program's output to a temporary file
and follows it. Progress text the program redraws with carriage returns
(`[=====  42.0%  ]`, `Verification 42% complete.`, `chkdsk` stage lines) only moves the
percent; every other line is printed once. It reads UTF-16 (sfc.exe) and the OEM code
page (dism.exe). The program is never killed: after Ctrl+C it keeps running and a
warning says so. In non-interactive runs a "still running" line is written every
60 seconds instead of the live line. For PowerShell work without a program, call
`Write-ToolkitActivityStatus -Text 'Reading System log' -Percent 40` inside the loop.

## Typed confirmation for risky steps

Any step that could cause problems on the system (repairs, cleanup, restarts, policy,
firmware or Secure Boot changes, BitLocker suspension, Sysprep) asks for a typed word:

```powershell
if (Read-ToolkitTypedConfirmation -Word 'REPAIR' -Prompt 'Run DISM RestoreHealth now' `
        -Details @('Replaces damaged system files from Windows Update or your media.', 'Takes 10 to 40 minutes.')) {
    # do it
}
```

It returns `$true` only when the word is typed (case does not matter). ESC, ENTER on its
own, three wrong answers or the timeout (default 300 seconds) return `$false`. Keys
typed before the prompt are discarded. Non-interactive runs return `$false` unless
`TOOLKIT_CONFIRM` was set to that exact word before the tool started
(`set TOOLKIT_CONFIRM=REPAIR`). Standard words: `REPAIR` (DISM, SFC, cleanup),
`RESTART` (reboot), `APPLY` (policy, registry or Secure Boot changes), `SYSPREP`
(generalize), `SUSPEND` (BitLocker suspension).

## Free-memory check

```powershell
$mem = Test-ToolkitFreeMemory -MinimumMB 1024 -RecommendedMB 2048 -Purpose 'DISM RestoreHealth'
# $mem.FreeMB, TotalMB, CommitFreeMB, MinimumMB, RecommendedMB, Met, Level (OK | Low |
# BelowMinimum | Unknown), Message, Source
```

It prints one `[PASS]`, `[WARN]` or `[INFO]` line and never blocks: the tool decides.
"Free" is the memory available to programs (`FreePhysicalMemory`, which includes the
standby cache). Toolkit guidance values (from testing, not published by Microsoft;
Windows 11 itself requires 4 GB installed):

| Tool | Minimum free | Recommended free |
| --- | --- | --- |
| Event Viewer Diagnostic (log export, zip) | 512 MB | 1024 MB |
| System Repair Toolkit (DISM, SFC) | 1024 MB | 2048 MB |
| Audit Mode and Sysprep | 1024 MB | 2048 MB |
| Secure Boot 2023 Audit and Enroll | 256 MB | 512 MB |
| DiskCheck | 256 MB | 512 MB |

## No-scroll with copyable output at the end

Tools run in the terminal's alternate screen buffer so the window never scrolls into
empty black space. When the run ends (success, error or Ctrl+C) the normal buffer comes
back and the whole session output is replayed into it, so you can scroll up, select and
copy. Typical use:

```powershell
. "$CompDir\Toolkit-ScrollbackReplay.ps1"
. "$CompDir\Toolkit-SessionGuards.ps1"

$exitCode = 1
try {
    $guards = Enter-ToolkitSessionGuards -AllowScroll ($env:TOOLKIT_ALLOW_SCROLL -eq '1') -NonInteractive ($env:TOOLKIT_NONINTERACTIVE -eq '1')
    # ... the tool's work, using Write-Host for everything the operator should see ...
    $exitCode = 0
} catch {
    Write-Host ('[ERROR] ' + $_.Exception.Message) -ForegroundColor Red
} finally {
    Stop-ToolkitLog -ExitCode $exitCode          # if Toolkit-Log is used
    Exit-ToolkitSessionGuards                    # QuickEdit back, scrollback back, replay
    if ($env:TOOLKIT_NONINTERACTIVE -ne '1') {
        Wait-ToolkitExitKey -PausedFlagPath $env:TOOLKIT_PAUSED_FLAG
    }
}
```

Crash safety: when the launcher sets `TOOLKIT_REPLAY_FILE`, the captured text is also
appended to that file. If PowerShell is killed before the `finally` block runs, the
launcher sees the file, restores the normal buffer (`ESC[?1049l`), prints the file and
pauses. A clean exit deletes the file.

## License

MIT, see `LICENSE`.
