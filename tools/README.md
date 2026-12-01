# Verify tooling

Shared checks that run on every pull request in each toolkit repo. Copy these files into
the tool repo unchanged:

| File in this repo | Copy to | What it does |
| --- | --- | --- |
| `tools/verify-toolkit.mjs` | `tools/verify-toolkit.mjs` | Static checks on Linux (Node 18+, no dependencies) |
| `tools/sync-launcher.mjs` | `tools/sync-launcher.mjs` | Rewrites the launcher block in every launcher file; `--sums` also refreshes SHA256SUMS |
| `tools/Test-ToolkitLaunchers.ps1` | `tools/Test-ToolkitLaunchers.ps1` | Windows checks under PowerShell 5.1 and 7 |
| `launcher/launcher-block.cmd` | `tools/launcher-block.cmd` | The canonical launcher block |
| `tools/sync-components.mjs` | `tools/sync-components.mjs` | Embeds `components/shared/*.ps1` into each launcher payload; `--check` fails on drift |
| `tools/workflow-template/verify-toolkit.yml` | `.github/workflows/verify-toolkit.yml` | Runs both checks on each PR and on pushes to main |

## toolkit.json

```json
{
  "tool": "Event Viewer Diagnostic",
  "launcherFiles": [
    "scripts/Invoke-EventViewerDiagnostics.cmd",
    "scripts/Invoke-EventViewerDiagnostics-Compat.cmd"
  ],
  "versionFiles": ["CHANGELOG.md", "package.json", "metadata.json"],
  "sha256sums": "SHA256SUMS.txt",
  "ignore": ["node_modules/", "dist/"],
  "smokeRun": []
}
```

`smokeRun` entries (`file`, `args`, `expectExit`, optional `expectOutput` regex) really
execute a launcher on the Windows runner, which is an administrator. Only list
payloads that are safe to run on a throwaway VM. No tool payload is listed today; the
sub-components repo lists its own template.

## What verify-toolkit.mjs checks

1. Every tracked `.cmd`, `.bat`, `.ps1`, `.psm1` is pure ASCII with CRLF endings.
2. Each launcher file has exactly one `LAUNCHER v1` block, byte-identical to
   `tools/launcher-block.cmd`.
3. `TOOL_NAME`, `TOOL_VERSION`, `TOOL_TITLE` are set above the block; text that cmd
   echoes has no characters that break `echo`; `:TOOL_ADAPTER` follows the block and
   ends with `goto :eof`; exactly one `#===PS1_START===` line comes after it.
4. The `:: Version : X.Y.Z` header equals `TOOL_VERSION`, all launchers agree, and the
   newest CHANGELOG entry and the `version` in each listed JSON file match.
5. Batch lines above the payload marker are under 1000 characters (split long
   PowerShell one-liners with `^` continuation).
6. Patterns that earlier versions shipped and later fixed are gone: temp-file
   elevation (`elev_*.ps1`), the wrong SID `S-1-5-16-12288`, pwsh via
   `%ProgramFiles%`, the old `::___PS_BEGIN___` marker, and `Sysnative` cmd.exe
   handed to Windows Terminal.
7. `SHA256SUMS.txt`, when configured, matches every file it lists.

## What Test-ToolkitLaunchers.ps1 checks (windows-latest: PowerShell 5.1 64-bit, 5.1 32-bit and 7)

The 32-bit run starts every launcher from `%SystemRoot%\SysWOW64\cmd.exe`, the way a
32-bit program would, so the `Sysnative` and `ProgramW6432` hand-over to the 64-bit
PowerShell is exercised on each PR. GitHub runners are already elevated, so the UAC
prompt path itself cannot be exercised in CI; it is covered by the static checks
(no temp-file elevation, correct integrity SIDs) and by testing on a real PC.

1. Each launcher answers `/?` with exit 0 and a usage line, without elevating,
   prompting or running its payload.
2. Each embedded payload parses with no errors.
3. Every tracked `.ps1` / `.psm1` parses with no errors.
4. `smokeRun` entries return their expected exit code.

## Test-ToolkitComponents.ps1 (this repository only)

Behaviour tests for `components/` under PowerShell 5.1 64-bit, 5.1 32-bit and 7:
typed confirmation in non-interactive mode, free-memory check, the process runner with
carriage-return progress in the OEM code page and in UTF-16 (like `sfc.exe`), the
heartbeat shutdown, and the existing Secure Boot and native-command helpers. Read-only.
