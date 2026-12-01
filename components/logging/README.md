# logging

`Toolkit-Log.ps1` (1.0.1) writes a UTF-8 debug log and a PowerShell transcript for each
run, unless the tool was started with `/NoLog`.

| Function | What it does |
| --- | --- |
| `Initialize-ToolkitLog` | Creates the log in `<script folder>\logs`, or `%PUBLIC%\Documents\<tool>` / `%TEMP%\<tool>` if that is not writable, and starts the transcript |
| `Write-ToolkitLog` | Writes a coloured line on screen and the same line to the log |
| `Write-ToolkitDebugOnly` | Writes to the log only |
| `Stop-ToolkitLog` | Adds the exit code and stops the transcript; call it before `Exit-ToolkitSessionGuards` |

## Changes

- 1.0.1 (1.3.5): the transcript starts with `-LiteralPath`, so a folder with `[` `]` in its name works.
- 1.0.0: first version, from the Audit Mode tool. Details: [`CHANGELOG.md`](../../CHANGELOG.md).
