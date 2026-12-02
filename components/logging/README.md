# logging

`Toolkit-Log.ps1` (1.1.0) writes a UTF-8 debug log and a PowerShell transcript for each
run, unless the tool was started with `/NoLog`.

| Function | What it does |
| --- | --- |
| `Initialize-ToolkitLog` | Creates the log in `<script folder>\logs` only (no fallback; the tool runs without a log if that folder is not writable), writes the environment snapshot, rotates to 20 runs and starts the transcript. Nothing is shown in the terminal |
| `Write-ToolkitLog` | Writes a coloured line on screen and the same line to the log |
| `Write-ToolkitDebugOnly` | Writes to the log only |
| `Write-ToolkitTrace` | `Write-ToolkitTrace 'CAT' 'message'`: a TRACE line in the debug log only; components call it when it exists |
| `Write-ToolkitError` | `Write-ToolkitError $_ 'context'`: exception, script stack and position, log only |
| `Get-ToolkitLogPath` | Path of the current debug log |
| `Stop-ToolkitLog` | Adds the exit code and stops the transcript; call it before `Exit-ToolkitSessionGuards` |

## Changes

- 1.1.1 (1.9.1): the log folder in the snapshot is read wildcard-safe.
- 1.1.0 (1.9.0): script folder only, very verbose (environment snapshot, trace, errors), silent in the terminal, 20-run rotation.
- 1.0.1 (1.3.5): the transcript starts with `-LiteralPath`, so a folder with `[` `]` in its name works.
- 1.0.0: first version, from the Audit Mode tool. Details: [`CHANGELOG.md`](../../CHANGELOG.md).
