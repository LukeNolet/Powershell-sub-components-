# Shared launcher (LAUNCHER v1)

Every toolkit `.cmd` is a polyglot: a batch launcher on top, an embedded PowerShell
payload after the `#===PS1_START===` line. The launcher part is identical in every
tool. It lives in [`launcher-block.cmd`](launcher-block.cmd) and is copied byte for
byte between these two lines:

```
:: >>> LAUNCHER v1 ...
:: <<< LAUNCHER v1
```

It was built from the Audit Mode & Sysprep launcher (the most robust of the five)
plus the Event Viewer fixes, so every tool gets all of them:

- `DisableDelayedExpansion`, `%~f0` / `%~dp0`, `Sysnative` only to reach 64-bit
  `powershell.exe`, always `System32\cmd.exe` inside Windows Terminal.
- PowerShell 7 found through `ProgramW6432` (works from 32-bit cmd) as the MSI install, then as a Microsoft Store / MSIX install (the `%LOCALAPPDATA%\Microsoft\WindowsApps\pwsh.exe` alias, also located with `where.exe`, then the `WindowsApps\Microsoft.PowerShell_*` package folder); `/ForcePS5`
  or `TOOL_PS5_ONLY=1` forces Windows PowerShell 5.1.
- Admin check with `fltmc`, then the High / System integrity SIDs `S-1-16-12288` /
  `S-1-16-16384`.
- UAC elevation inline through `Start-Process -Verb RunAs` on signed `cmd.exe`.
  No temp `.ps1` files, so AppLocker / WDAC rules on `%TEMP%` do not break it.
- Windows Terminal handoff through `Start-Process` with `--` and a guard that
  refuses paths containing `; ^ & | < > % ! "`.
- PATH and working directory locked to System32 against binary hijacking.
- In-memory payload loader (no temp files) with standard exit codes.
- Crash-safe scroll restore (see below).
- Stale temp files: each run deletes the launcher's own `tk_paused_*.tmp`, `tk_replay_*.txt`
  and `tk_proc_*.out` / `.err` files in `%TEMP%` that are more than a day old (left behind when
  cmd's "Terminate batch job" prompt after Ctrl+C was answered with `Y`).
- Through UAC the first window waits for the elevated one and returns its exit code (see Exit codes).

## Layout of a tool `.cmd`

```
@echo off
setlocal EnableExtensions DisableDelayedExpansion
:: header comments, including
:: Version : 2.5.0
set "TOOL_NAME=..."            <- tool config (see table)
...
:: >>> LAUNCHER v1             <- shared block, never edited by hand
...
:: <<< LAUNCHER v1
:TOOL_ADAPTER                  <- maps TOOLKIT_* to the payload's own names
set "EVD_NO_LOG=%TOOLKIT_NO_LOG%"
goto :eof
#===PS1_START===
...PowerShell payload...
```

[`Toolkit-Launcher.template.cmd`](Toolkit-Launcher.template.cmd) is a complete,
working example. Copy it to start a new tool.

## Tool config (set above the block)

| Variable | Required | Meaning |
| --- | --- | --- |
| `TOOL_NAME` | yes | Name shown by `/?`. Plain text: no `& \| < > ^ % ! ( ) "`. |
| `TOOL_VERSION` | yes | SemVer `X.Y.Z`. Must match the `:: Version : X.Y.Z` header line, CHANGELOG and package files (checked by `verify-toolkit.mjs`). |
| `TOOL_TITLE` | yes | Window and Windows Terminal tab title. No `; " %`. |
| `TOOL_ADMIN_REASON`, `TOOL_ADMIN_REASON2` | no | One line each, printed when the script is not elevated. Same character rules as `TOOL_NAME`. |
| `TOOL_UAC_DEFAULT` | no | `Y` (default) for read-only tools, `N` for tools that change the system. Default answer after 60 s. |
| `TOOL_SWITCHES` | no | Tool-only switches, space separated, without the slash (`AllTime Level1`). `/AllTime` sets `TOOLKIT_SW_AllTime=1` and is forwarded through UAC and Windows Terminal. |
| `TOOL_ALLOW_POSITIONAL` | no | `1` lets the first non-switch argument be a path (`TOOLKIT_POSITIONAL1`, full path) followed by raw extra args (`TOOLKIT_POSITIONAL_REST`). Used by the Repair Toolkit's drag-and-drop wrapper. |
| `TOOL_PS5_ONLY` | no | `1` always uses Windows PowerShell 5.1. |
| `TOOL_DEFAULT_EXIT` | no | Exit code when the payload never sets `$global:TOOLKIT_EXIT_CODE` (default `0`). |

## Standard switches

Every tool accepts these, with `/` or `-`, case-insensitive. Tool switches come after
them. Anything unknown prints `[WARN] Unknown argument ignored` instead of being
silently dropped.

| Switch | Effect | Environment variable for the payload |
| --- | --- | --- |
| `/ForcePS5` | Use Windows PowerShell 5.1 even if PowerShell 7 is installed | `TOOLKIT_FORCE_PS5=1` |
| `/NonInteractive` | No prompts or pauses; abort with exit 1 instead of asking for UAC | `TOOLKIT_NONINTERACTIVE=1` |
| `/NoWT` | Do not reopen in Windows Terminal | `TOOLKIT_SKIP_WT_PROMPT=1` |
| `/NoLog` | Do not write a log file | `TOOLKIT_NO_LOG=1` |
| `/AllowPreview` | Use PowerShell 7 **preview** (pre-release) without asking, when no stable PowerShell 7 exists | `TOOLKIT_ALLOW_PREVIEW=1` |
| `/AllowScroll` | Keep normal scrollback during the run | `TOOLKIT_ALLOW_SCROLL=1` |
| `/?`, `/Help` | Print usage and exit 0 | |

`/NoScroll` is still accepted and ignored, because the no-scroll screen is now the
default.

Other variables the launcher sets for the payload: `SCRIPT_PATH`, `SCRIPT_DIR`,
`SYS_DIR`, `PS_EXE`, `PS5_EXE`, `TOOLKIT_PS_ENGINE` (`PowerShell7` or
`WindowsPowerShell5.1`), `TOOLKIT_LAUNCHER_VERSION`, `TOOLKIT_TOOL_ARGS`,
`TOOLKIT_PAUSED_FLAG`, `TOOLKIT_REPLAY_FILE`, and every `TOOL_*` config value.

## Exit codes

| Code | Meaning |
| --- | --- |
| 0 | OK, or warnings only. |
| 1 | Script error, not admin, UAC declined or cancelled, payload marker missing, PowerShell not found |
| 2 | Blocked by a safety gate, or a critical finding |
| 3+ | Tool-specific, documented in that tool's README |

Not Administrator and not interactive (1.11.1): the launcher cannot ask the UAC question, so it writes `logs\Launcher_Debug.log` next to the script (else `%TEMP%`; one file, overwritten, no machine, user or path names) and prints a single `[ABORTED] Not running as Administrator. Log: <path>` line, exit code 1. A declined or timed-out UAC question writes the same log.

Through UAC (1.9.0): the launcher finds Windows Terminal once and opens an elevated `wt.exe` directly (one hop fewer), falling back to an elevated `cmd.exe`. When the script was not started as Administrator and you accept the UAC
prompt, the first window waits for the elevated window and ends with its exit code
(Ctrl+C or closing the elevated window gives 1, a cancelled or failed UAC prompt gives 1).
If the elevated window hands the run to Windows Terminal, the code from that tab cannot
be read and 0 is returned; add `/NoWT` when a caller needs the real exit code.

The payload sets `$global:TOOLKIT_EXIT_CODE`, or calls `exit N` itself. An unhandled
exception in the payload exits with 1.

## No-scroll screen and copyable output

Luke's rule: during a run the window must not scroll into empty black space, and when
the run ends, for any reason, scrolling comes back and the full output can be copied.

1. The payload enters the alternate screen with `Enter-ToolkitAltBuffer` /
   `Enter-ToolkitSessionGuards` (`components/console/`), unless `/AllowScroll` or
   `/NonInteractive` is set.
2. While the alternate screen is active, the `Write-Host` proxy also appends plain text
   to `TOOLKIT_REPLAY_FILE`.
3. On a normal finish or a caught error, `Exit-ToolkitAltBuffer` returns to the normal
   screen, replays the output there and deletes the file.
4. If PowerShell is killed or crashes first, the file is still there when control
   returns to the launcher. The launcher then sends `ESC[?1049l` to leave the
   alternate screen, prints the file between two rules and pauses. Scrolling and copy
   work again either way.

## Updating the block

1. Change `launcher/launcher-block.cmd` here, describe the change in `CHANGELOG.md`.
   Keep the marker at `LAUNCHER v1` for compatible changes. Use `v2` for breaking
   ones, such as a renamed variable.
2. Run `node tools/sync-launcher.mjs` and `node tools/verify-toolkit.mjs` here.
3. In each tool repo, copy the new `launcher-block.cmd` to `tools/`, run
   `node tools/sync-launcher.mjs --sums` and `node tools/verify-toolkit.mjs`, and open a PR.
   The PR check fails until every launcher in the repo matches the copy in `tools/`.

## PR check

Each tool repo vendors `tools/verify-toolkit.mjs`, `tools/sync-launcher.mjs`,
`tools/Test-ToolkitLaunchers.ps1`, `tools/launcher-block.cmd` and
`.github/workflows/verify-toolkit.yml` (from `tools/workflow-template/`), plus a
`toolkit.json` that lists its launcher files. See [`../tools/README.md`](../tools/README.md).
