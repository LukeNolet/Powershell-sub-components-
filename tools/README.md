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
| `tools/check-shared-drift.mjs` | `tools/check-shared-drift.mjs` | Compares every shared file in the tool with this repository; fails on any difference |
| `.gitattributes` | `.gitattributes` | CRLF rules for scripts and the PowerShell language bar |
| `tools/workflow-template/verify-toolkit.yml` | `.github/workflows/verify-toolkit.yml` | Runs all of these checks on each PR and on pushes to main |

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
8. Composability (since 1.6.0, see [`../docs/ARCHITECTURE.md`](../docs/ARCHITECTURE.md)),
   so one tool's modules can sit next to another's in a host or all-in-one script:
   no PowerShell function is defined twice in a launcher payload; no tool function
   uses the shared `Toolkit` noun prefix; when `toolkit.json` sets `"functionPrefix"`
   (for example `"Dc"`), every function the tool defines, in its `components/*.ps1`
   files and inline in the payload, has a noun starting with that prefix
   (`Get-DcPhysicalDiskSummary`); tool module files never call `exit`.

## What check-shared-drift.mjs checks

`sync-components.mjs --check` proves that the copies embedded in each `.cmd` match the
tool's own `components/` files. `check-shared-drift.mjs` proves the other half: that the
tool's files match this repository. The workflow checks this repository out to
`.shared-upstream` and runs `node tools/check-shared-drift.mjs .shared-upstream`, which
compares byte for byte:

1. Every tracked `Toolkit-<Name>.ps1` in the tool (any folder) with
   `components/<group>/Toolkit-<Name>.ps1` here. A `Toolkit-` file with no original here
   fails too.
2. `tools/launcher-block.cmd` with `launcher/launcher-block.cmd`.
3. `tools/check-shared-drift.mjs`, `sync-components.mjs`, `sync-launcher.mjs`,
   `verify-toolkit.mjs` and `Test-ToolkitLaunchers.ps1`, when the tool carries them.
4. `.github/workflows/verify-toolkit.yml` with `tools/workflow-template/verify-toolkit.yml`.
5. `.gitattributes` with `.gitattributes`.

Because the check reads `main` here, merge a shared change in this repository first,
then copy it into each tool.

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

## Test-ToolkitSyntax.ps1 (vendored, 1.8.0)

Parses every tracked `.ps1` and the payload of every `.cmd` and fails on parse errors and
on PowerShell 7-only syntax (ternary, `&&`/`||` chains, `??`, `?.`, `-Parallel`, `clean`),
which Windows PowerShell 5.1 cannot run. Run under PowerShell 7: `pwsh -NoProfile -File tools/Test-ToolkitSyntax.ps1`.

## build-manifest.mjs and assemble-tool.mjs (this repository only, 1.8.0)

`build-manifest.mjs` writes `components/manifest.json` from the component headers and
`components/compat.json` (`--check` fails CI when stale). `assemble-tool.mjs` has `list`,
`add` and `new`; see the main README, "Building a new script from components".

## Test-ToolkitComponents.ps1 (this repository only)

Behaviour tests for `components/` under PowerShell 5.1 64-bit, 5.1 32-bit and 7:
typed confirmation in non-interactive mode, free-memory check, the process runner with
carriage-return progress in the OEM code page and in UTF-16 (like `sfc.exe`), the
heartbeat shutdown, and the existing Secure Boot and native-command helpers. Read-only. 1.5.0 adds tests for the log (script folder only, rotation, trace and error lines), the dependency check admin modes and the manifest.
