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
| `console/Toolkit-ScrollbackReplay.ps1` | 1.0.0 | `Enter-ToolkitAltBuffer`, `Exit-ToolkitAltBuffer`, `Wait-ToolkitExitKey`, `Write-Host` proxy | none |
| `console/Toolkit-SessionGuards.ps1` | 1.0.0 | `Enter-ToolkitSessionGuards`, `Exit-ToolkitSessionGuards`, `Set-ToolkitTaskbarProgress` | ScrollbackReplay |
| `console/Toolkit-TimedChoice.ps1` | 1.0.0 | `Read-ToolkitTimedChoice` | SafeHelpers |
| `core/Toolkit-SafeHelpers.ps1` | 1.0.0 | `Get-ToolkitSafeProperty`, `Get-ToolkitItemCount`, `Invoke-ToolkitNativeCommand`, `Test-ToolkitAdministrator`, `Test-ToolkitInteractiveSession`, `Get-ToolkitRegValue` | none |
| `io/Toolkit-OutputDir.ps1` | 1.0.0 | `Resolve-ToolkitWritableDir` | none |
| `logging/Toolkit-Log.ps1` | 1.0.0 | `Initialize-ToolkitLog`, `Write-ToolkitLog`, `Write-ToolkitDebugOnly`, `Stop-ToolkitLog` | none |
| `secureboot/Toolkit-SecureBootStatus.ps1` | 1.0.0 | `Get-ToolkitSecureBootState` | none |

The `.cmd` launcher template (admin check, UAC, Windows Terminal handoff, payload
loader, crash-safe scroll restore) and the verify tooling live in `launcher/` and
`tools/`.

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
