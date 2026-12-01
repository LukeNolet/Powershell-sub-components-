# PowerShell sub-components for Windows 10 and 11 tools

Shared PowerShell and batch building blocks used by five Windows maintenance scripts:
[Event Viewer Diagnostic](https://github.com/LukeNolet/Windows11-EventViewer-Diagnostic),
[Secure Boot 2023 Audit and Enroll](https://github.com/LukeNolet/Windows11-SecureBoot2023-Audit-Enroll),
[Audit Mode and Sysprep](https://github.com/LukeNolet/Windows11-AuditMode-Sysprep),
[System Repair Toolkit](https://github.com/LukeNolet/Windows-11-System-Repair-Toolkit) and
[DiskCheck](https://github.com/LukeNolet/DiskCheck).

It holds one tested copy of the pieces every tool needs: an elevating `.cmd` launcher
that hands over to PowerShell 7 or Windows PowerShell 5.1, console guards, a scrollback
replay, a running indicator that replaces `Write-Progress`, typed confirmations for
risky steps, a free-memory check, logging, and read-only checks for the Windows build,
pending restarts, power source, BitLocker and Secure Boot certificates. Everything runs
on Windows PowerShell 5.1 (32-bit and 64-bit) and PowerShell 7, and is checked on every
pull request on GitHub's Windows runners.

AI assistants: read [`GEMINI.md`](GEMINI.md) first. Which tool helper maps to which
component: [`docs/UNIFORMITY.md`](docs/UNIFORMITY.md).

## Rules for every component

- Windows PowerShell 5.1 **and** PowerShell 7.x, `Set-StrictMode -Version 2.0` safe.
- Pure 7-bit ASCII, CRLF line endings (enforced by `.gitattributes`).
- No registry or power-plan changes unless the component says so in its header.
  Session guards restore everything they change.
- Every file starts with a header: `Component`, `Version` (SemVer), `Requires`,
  `Depends on`, `Purpose` and, where code came from a tool, `Source`.
- Functions use the `Toolkit` noun prefix (`Get-ToolkitSafeProperty`) so they never
  clash with a tool's own functions.
- Tools ship as standalone scripts, so components are **copied verbatim** into each tool:
  the file goes under the tool's `components/shared/`, and `node tools/sync-components.mjs`
  embeds it into the `.cmd` payload between `# >>> COMPONENT <path>` and
  `# <<< COMPONENT <path>` lines. Do not
  edit a copied function inside a tool: change it here, bump the component version,
  then copy it again. In each tool's pull request checks, `sync-components.mjs --check`
  compares the embedded copies with the tool's files and `check-shared-drift.mjs` compares
  those files with this repository's `main` branch.

## Catalogue

Each folder has its own README with a plain explanation: [`components/`](components/README.md).

| Component | Version | Functions | Depends on |
| --- | --- | --- | --- |
| `console/Toolkit-Activity.ps1` | 1.0.3 | `Start-ToolkitActivity`, `Set-ToolkitActivityStep`, `Write-ToolkitActivityStatus`, `Clear-ToolkitActivityStatus`, `Set-ToolkitActivityWaiting`, `Invoke-ToolkitProcessWithActivity`, `Stop-ToolkitActivity`, `Format-ToolkitDuration` | SessionGuards (optional, taskbar) |
| `console/Toolkit-Confirm.ps1` | 1.0.1 | `Read-ToolkitTypedConfirmation` | Activity (optional) |
| `console/Toolkit-ScrollbackReplay.ps1` | 1.1.0 | `Enter-ToolkitAltBuffer`, `Exit-ToolkitAltBuffer`, `Wait-ToolkitExitKey`, `Write-Host` proxy | none |
| `console/Toolkit-SessionGuards.ps1` | 1.0.1 | `Enter-ToolkitSessionGuards`, `Exit-ToolkitSessionGuards`, `Set-ToolkitTaskbarProgress` | ScrollbackReplay |
| `console/Toolkit-TimedChoice.ps1` | 1.1.0 | `Read-ToolkitTimedChoice` | SafeHelpers, Activity (optional) |
| `core/Toolkit-SafeHelpers.ps1` | 1.1.0 | `Get-ToolkitSafeProperty`, `Get-ToolkitItemCount`, `Invoke-ToolkitNativeCommand`, `Test-ToolkitAdministrator`, `Test-ToolkitInteractiveSession`, `Get-ToolkitRegValue`, `Get-ToolkitRegistryItem`, `Test-ToolkitRegistryKey` | none |
| `io/Toolkit-OutputDir.ps1` | 1.0.1 | `Resolve-ToolkitWritableDir` | none |
| `logging/Toolkit-Log.ps1` | 1.0.1 | `Initialize-ToolkitLog`, `Write-ToolkitLog`, `Write-ToolkitDebugOnly`, `Stop-ToolkitLog` | none |
| `secureboot/Toolkit-SecureBootStatus.ps1` | 1.0.1 | `Get-ToolkitSecureBootState` | none |
| `security/Toolkit-BitLockerStatus.ps1` | 1.1.1 | `Get-ToolkitBitLockerState`, `Resolve-ToolkitBitLockerProtection` | none |
| `system/Toolkit-MemoryCheck.ps1` | 1.0.1 | `Get-ToolkitMemoryStatus`, `Test-ToolkitFreeMemory` | none |
| `system/Toolkit-OsInfo.ps1` | 1.1.1 | `Get-ToolkitOsInfo` | SafeHelpers |
| `system/Toolkit-PendingReboot.ps1` | 1.1.0 | `Get-ToolkitPendingReboot` | SafeHelpers |
| `system/Toolkit-PowerSource.ps1` | 1.0.0 | `Get-ToolkitPowerSource` | none |
| `system/Toolkit-UpdateHistory.ps1` | 1.0.1 | `Get-ToolkitUpdateTimeline`, `Get-ToolkitUpdateKind` | SafeHelpers |

The `.cmd` launcher template (admin check, UAC, Windows Terminal handoff, payload
loader, crash-safe scroll restore) and the verify tooling live in `launcher/` and
`tools/`.

## Read-only system checks

```powershell
$os  = Get-ToolkitOsInfo            # ProductName (Windows 11 corrected), DisplayVersion, Build, Ubr,
                                    # FullBuild, Architecture, InstallDate, LastBoot, Summary
$rb  = Get-ToolkitPendingReboot -IncludeFirmware
                                    # RebootPending, Reasons[], FirmwarePending,
                                    # PendingFileRenameCount (informational), ActiveServicing[]
$pwr = Get-ToolkitPowerSource       # State OnAc | OnBattery | NoBattery | Unknown, ChargePercent
$bl  = Get-ToolkitBitLockerState -MountPoint C:
                                    # Protection On | Off | Suspended | Unknown, ConversionStatus,
                                    # SuspendCount, KeyProtectors[], HasRecoveryPassword, HasPreBootPin,
                                    # RequiresBootInput (PIN, startup key or passphrase)

$tl  = Get-ToolkitUpdateTimeline -Since (Get-Date).AddDays(-30)
                                    # CurrentOs, FeatureHistory[], Updates[], Drivers[],
                                    # LastQuality, LastFeature, FailedInWindow[], Uninstalls[]
```

None of these change anything. `PendingFileRenameOperations` alone does not count as a
pending restart, because many installers leave entries there permanently.
`Get-ToolkitBitLockerState` needs Administrator for full detail and never parses
`manage-bde` text, which is translated on non-English Windows. `Get-ToolkitUpdateTimeline`
dates come from Windows Update history (treated as UTC and converted to local time), the hotfix list,
the Setup and System event logs and the `HKLM\SYSTEM\Setup\Source OS` keys that Windows
writes at each feature update.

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
   indicator when not, and the yellow warning state while waiting for input.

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
warning says so. After Ctrl+C it waits up to 3 seconds for the program to
exit, then deletes its temporary `tk_proc_*` files (the launcher removes any left over
after a day). In non-interactive runs a "still running" line is written every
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
(Sysprep reseal with `/oobe`), `GENERALIZE` (Sysprep `/generalize`, which cannot be
undone), `SUSPEND` (BitLocker suspension), `CONTINUE` (go on despite a warning such
as battery power, a busy servicing stack or a dirty volume). `CONTINUE` is kept separate
on purpose: `TOOLKIT_CONFIRM=REPAIR` in an unattended run never also accepts a warning.

## Free-memory check

```powershell
$mem = Test-ToolkitFreeMemory -MinimumMB 1024 -RecommendedMB 2048 -Purpose 'DISM RestoreHealth'
# $mem.FreeMB, TotalMB, CommitFreeMB, MinimumMB, RecommendedMB, Met, Level (OK | Low |
# BelowMinimum | Unknown), Message, Source
```

It prints one `[PASS]`, `[WARN]` or `[INFO]` line and never blocks: the tool decides.
"Free" is `Win32_OperatingSystem.FreePhysicalMemory`, physical memory that Windows
reports as currently unused and available. Toolkit guidance values (from testing, not published by Microsoft;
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

## Sources

- [Win32_OperatingSystem class](https://learn.microsoft.com/en-us/windows/win32/cimwin32prov/win32-operatingsystem) - Microsoft Learn: `FreePhysicalMemory`, `FreeVirtualMemory` (kilobytes) for the memory check.
- [Windows 11 requirements](https://learn.microsoft.com/en-us/windows/whats-new/windows-11-requirements) - Microsoft Learn: 4 GB minimum installed memory.
- [Win32_Battery class](https://learn.microsoft.com/en-us/windows/win32/cimwin32prov/win32-battery) - Microsoft Learn: `BatteryStatus` values 1 to 11 for the power-source check.
- [GetKeyProtectorType method of the Win32_EncryptableVolume class](https://learn.microsoft.com/en-us/windows/win32/secprov/getkeyprotectortype-win32-encryptablevolume) - Microsoft Learn: key protector type numbers 0 to 10.
- [GetProtectionStatus method of the Win32_EncryptableVolume class](https://learn.microsoft.com/en-us/windows/win32/secprov/getprotectionstatus-win32-encryptablevolume) - Microsoft Learn: PROTECTION OFF also covers a partially encrypted volume, so only a fully encrypted volume is reported as Suspended.
- [Start-Transcript](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.host/start-transcript?view=powershell-5.1) - Microsoft Learn: `-LiteralPath`, used so folder names with `[` `]` work.
- [about_Language_Modes](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_language_modes?view=powershell-7.4) - Microsoft Learn: `$ExecutionContext.SessionState.LanguageMode`, checked by the launcher before the payload runs.
- [GetSuspendCount method of the Win32_EncryptableVolume class](https://learn.microsoft.com/en-us/windows/win32/secprov/getsuspendcount-win32-encryptablevolume) - Microsoft Learn: reboots left before BitLocker protection resumes.
- [CM_PROB_NEED_RESTART](https://learn.microsoft.com/en-us/windows-hardware/drivers/install/cm-prob-need-restart) - Microsoft Learn: Device Manager code 14, used for the firmware restart check.
- [Set the progress bar in the Windows Terminal](https://learn.microsoft.com/en-us/windows/terminal/tutorials/progress-bar-sequences) - Microsoft Learn: OSC 9;4 states 0 to 4 for taskbar progress.
- [SetConsoleMode function](https://learn.microsoft.com/en-us/windows/console/setconsolemode) - Microsoft Learn: QuickEdit and virtual terminal console mode flags.
- [SetThreadExecutionState function](https://learn.microsoft.com/en-us/windows/win32/api/winbase/nf-winbase-setthreadexecutionstate) - Microsoft Learn: session-only sleep guard.
- [IUpdateHistoryEntry::get_Date](https://learn.microsoft.com/en-us/windows/win32/api/wuapi/nf-wuapi-iupdatehistoryentry-get_date) - Microsoft Learn: Windows Update history date used by the update timeline (the page does not state the time zone).
- [IUpdateHistoryEntry interface](https://learn.microsoft.com/en-us/windows/win32/api/wuapi/nn-wuapi-iupdatehistoryentry) - Microsoft Learn: history entry fields read by the update timeline.

## License

MIT, see `LICENSE`.
