# console

Everything the operator sees or types while a tool runs.

| File | Version | In short |
| --- | --- | --- |
| `Toolkit-ScrollbackReplay.ps1` | 1.1.1 | Runs the tool in a clean full-window screen that never scrolls into black space. At the end (or on an error or Ctrl+C) it returns to the normal window and prints the whole session again so it can be scrolled and copied. Includes the close prompt. |
| `Toolkit-SessionGuards.ps1` | 1.0.1 | Turns off QuickEdit (a stray click would pause the script), keeps the PC awake, enables colour codes on the old console, starts the no-scroll screen, and puts everything back at the end. Nothing is written to the registry or power plan. |
| `Toolkit-Activity.ps1` | 1.0.3 | Shows that the tool is running and how far it is, without `Write-Progress`: timestamped step lines, one live status line, a window-title heartbeat and Windows Terminal taskbar progress. Also runs `dism.exe`, `sfc.exe` or `chkdsk.exe` and turns their progress bars into a percent. |
| `Toolkit-Confirm.ps1` | 1.0.1 | Asks the operator to type a word such as `REPAIR` before a risky step. Returns true or false; never confirms on its own. |
| `Toolkit-TimedChoice.ps1` | 1.1.0 | Single-key menu with a timeout and a default, using `choice.exe`. |

## How they fit together

```
Enter-ToolkitSessionGuards   -> QuickEdit off, sleep guard, no-scroll screen on
Start-ToolkitActivity        -> title heartbeat and taskbar start
  Set-ToolkitActivityStep / Invoke-ToolkitProcessWithActivity / prompts
Stop-ToolkitActivity         -> title and taskbar restored     (finally block)
Exit-ToolkitSessionGuards    -> QuickEdit back, screen back, session replayed
Wait-ToolkitExitKey          -> "Press ENTER or ESC to close"
```

Prompts (`Read-ToolkitTypedConfirmation`, `Read-ToolkitTimedChoice`) switch the title
and taskbar to "waiting for input" automatically when Toolkit-Activity is loaded.

## Changes

- 1.4.1: ScrollbackReplay 1.1.1 (the end-of-run replay was empty under PowerShell 7; see the CHANGELOG).
- 1.3.6: Activity 1.0.3 (after Ctrl+C, waits for the program before deleting its temporary output files).
- 1.3.5: Activity 1.0.2 (Windows argument quoting, unreadable exit code is -1) and SessionGuards 1.0.1 (VT checked on the console, not assumed from WT_SESSION).
- 1.3.0: Activity 1.0.1 (width fallback), Confirm 1.0.1 and TimedChoice 1.1.0 (waiting state).
- 1.1.0: Activity 1.0.0 and Confirm 1.0.0 added; ScrollbackReplay 1.1.0 clears the live status line.
- 1.0.0: ScrollbackReplay, SessionGuards and TimedChoice added.

Details: [`CHANGELOG.md`](../../CHANGELOG.md).
