# Modular architecture: shared parts, tool modules, launchers

How every tool is built so that its pieces can be reused by later tools, by an Event
Viewer build that also runs the Intune MDM diagnostics, and by a possible all-in-one
script, without rewriting anything. Written on 2026-12-01 after a full audit of all six
tool repositories (Event Viewer 2.11.0, Secure Boot 4.3.1, Audit Mode 3.5.0, Repair
Toolkit 2.2.1, DiskCheck 3.3.0, Intune MDM 1.0.0) and this repository at 1.4.1.

Every tool still ships as **one standalone `.cmd` file** that runs on its own. Modularity
lives in the source files; the build step (`tools/sync-components.mjs`) pastes them into
the `.cmd`, so the user still downloads and runs a single file.

## Three layers

| Layer | Lives in | Who edits it | Example |
| --- | --- | --- | --- |
| 1. Shared components | this repository, `components/<group>/Toolkit-*.ps1` | only here, then copied verbatim | `Get-ToolkitOsInfo`, `Invoke-ToolkitBoundedCommand` |
| 2. Tool modules | each tool repository, `components/*.ps1` (not `components/shared/`) | in the tool | `components/Check-PhysicalDisks.ps1` in DiskCheck |
| 3. Launcher | each tool repository, the root `.cmd` | in the tool (the `LAUNCHER v1` block only here) | `Invoke-SafeDiskHealthCheck.cmd` |

The launcher is: header, `TOOL_*` settings, the shared `LAUNCHER v1` block, the
`:TOOL_ADAPTER`, the `#===PS1_START===` marker, `param(...)`, one
`# >>> COMPONENT <path>` block per shared component and per tool module, and finally
one call to the tool's entry function and `exit`. All logic sits in layer 1 or 2.

## Rules for tool modules (layer 2)

1. **One job per file**, named for that job (`Check-VolumesDirtyBit.ps1`,
   `SecureBoot-Audit.ps1`). The file starts with the same header block as a shared
   component: `Component`, `Version`, `Requires`, `Depends on`, `Purpose`.
2. **Tool function prefix.** Every function a tool defines has a noun that starts with
   the tool's prefix, declared in `toolkit.json` as `"functionPrefix"`. Two tools can then
   be embedded in the same payload without one silently replacing the other's function.
   `tools/verify-toolkit.mjs` (check 9) enforces it once the prefix is set.

   | Tool | Prefix | Status on 2026-12-01 |
   | --- | --- | --- |
   | Event Viewer | `Evd` | 20 of 43 functions prefixed |
   | Intune MDM Diagnostic | `Imd` | all 88 prefixed |
   | Secure Boot | `Sb` | 14 of 43 prefixed |
   | Audit Mode | `Am` | none of 32 prefixed |
   | Repair Toolkit | `Rt` | none of 38 prefixed |
   | DiskCheck | `Dc` | none of 13 prefixed |

   No two tools define the same function name today, but `Write-Log`, `Read-TimedChoice`,
   `Get-ParentDir` and `Compare-VersionStrings` are generic enough to collide with the
   next tool, so all tools move to their prefix.
3. **No `exit` in a module.** Only the launcher's last payload lines end the process.
   A module returns a result (or sets `$global:TOOLKIT_EXIT_CODE`) and returns.
4. **Two entry points per tool.**
   - `Invoke-<Prefix>Tool` is the *session* entry: console guards, running indicator,
     log, the closing key prompt. Only the tool's own launcher calls it.
   - `Invoke-<Prefix>Checks` (or another `Invoke-<Prefix>...` name for a task that is not
     a check) does the work only and returns an object with at least `Tool`, `ExitCode`,
     `Result` (`Completed`, `Failed`, `Cancelled`) and `Lines` or `Findings`. A host calls
     this one inside its own session, so guards, logs and prompts are never doubled.
5. **State.** New code keeps run state in one `$script:<Prefix>` hashtable (for example
   `$script:Dc`), not in many loose `$script:` variables, so two modules in one payload
   do not share a variable by accident. Existing loose variables are moved when the file
   is next changed for another reason.
6. **Shared first.** Before writing a helper, check the catalogue in
   [`../README.md`](../README.md). A generic helper used by two or more tools belongs
   here; a helper with one caller stays in the tool.

## When a new shared component is made

Only when it is truly needed: at least two tools (or one tool plus a planned host) would
otherwise carry the same code, and the job can be described without naming a tool.
The reason goes into the CHANGELOG entry and into [`UNIFORMITY.md`](UNIFORMITY.md). If a
shared part does not fit a tool well (different output, a format fixed elsewhere, more
dependencies than the job is worth), the tool keeps its helper and the reason is listed
under "Local helpers that stay" in `UNIFORMITY.md`. See "Fit warnings" below.

## Dependency check and compatibility editions

Every tool calls `Test-ToolkitDependencies` (`core/Toolkit-DependencyCheck.ps1`, 1.6.0)
right after the session guards and stops with exit code 1 when an item blocks. Each
problem comes with an action line, and the user is told whether PowerShell 7 can be
installed safely on that PC and with which command. A host or the all-in-one script runs
it once, with the union of its guests' requirements.

A tool is split into separate compatibility editions only when one file cannot serve
every supported Windows version cleanly. Review on 2026-12-01:

| Tool | Editions | Why |
| --- | --- | --- |
| Event Viewer | Main (build 26200+) and Compat (build 26100 and older, Windows 10, Server 2016-2025) | Different event channels and features per Windows generation; already split, payloads kept identical by `tools/check-editions.mjs` |
| Secure Boot | Main and Compat for the audit and for the enrollment, plus the Legacy BIOS readiness check | Servicing task and registry staging differ before 25H2; already split |
| Repair Toolkit | `windows11_repair.cmd`, `windows_repair_compat.cmd`, the batch-only `modular/` edition | DISM and image handling differ before 25H2; the batch edition works where PowerShell cannot run; already split |
| Audit Mode | one file per task | Windows 10 and 11 client only; the dependency check blocks Server and builds outside the range |
| DiskCheck | one file | Storage cmdlets and the dirty-bit call exist on every supported version; missing Storage cmdlets only warn |
| Intune MDM | one file (plus the generated `.ps1`) | Windows 10 and 11 client; missing optional parts (Graph module, Company Portal) only warn |

No new edition is needed. Each edition passes its build range and the other edition's
file name to the dependency check, so running the wrong file says which one to use.

## Hosts: a tool that runs another tool's modules

The first planned host is Event Viewer running the Intune MDM diagnostics; the second is
a possible all-in-one script. A host embeds the other tool's module files **verbatim**,
the same way tools embed shared components:

- The guest's module files are copied to `components/modules/<guest>/` in the host repo
  and embedded with `# >>> COMPONENT components/modules/<guest>/<file>.ps1` markers.
- The host lists the source in `toolkit.json`, for example
  `"moduleSources": { "components/modules/intune/": "LukeNolet/windows11-intune-mdm-diagnostic:components/" }`.
  `check-shared-drift.mjs` will compare those copies with the guest repository's `main`
  branch (added when the first host needs it, together with the workflow step that
  checks the guest repository out).
- The host calls only the guest's `Invoke-<Prefix>Checks` entry, never its session entry.
- The guest's shared components are already in the host when both carry the same
  version, which the drift check guarantees; a component embedded twice fails check 9a.

### What Intune needs before Event Viewer can host it

1. Split `Invoke-IntuneMdmDiagnostics.cmd` (about 2,700 lines of tool code between the
   shared components and the end) into module files under `components/`, one per section
   (inventory, enrollment, certificates, tasks and services, events, Autopilot, network,
   Graph, classification, remediation, reports). The `.cmd` and the generated `.ps1` stay
   byte-identical in behaviour; only `# >>> COMPONENT` lines are added.
2. Expose `Invoke-ImdChecks -Mode Diagnose` returning the classification, the summary
   lines and the output folder, without its own prompts when a host passes
   `-NonInteractive` or `-HostedBy 'EventViewer'`.
3. Event Viewer already has device join, Entra ID, domain and MDM checks (2.11.0) that
   overlap with Intune (`ConvertFrom-EvdDsregStatus`, `Get-EvdMdmEnrollments`,
   `Invoke-EvdReadOnlyCommand`). They move to the shared `Toolkit-Dsregcmd` and
   `Toolkit-BoundedCommand` first, so the two tools read the same data the same way
   before one hosts the other.

### All-in-one script

Possible once every tool has its prefix and a `Checks` entry. The all-in-one launcher
embeds every shared component once and every tool's modules, offers a menu (or
`/Run:Disk,SecureBoot,Events`), and calls each selected `Invoke-<Prefix>Checks` inside one
session. Risky steps (repairs, Secure Boot staging, Sysprep) stay behind their typed
words; Audit Mode's Sysprep reseal is excluded from the all-in-one because it ends the
Windows session.

## Audit, tool by tool (2026-12-01)

| Tool | Tool code layout | Main gaps | Plan |
| --- | --- | --- | --- |
| Secure Boot | 5 modules, entry `Invoke-SbTool` | 29 unprefixed functions; entry mixes session and work | Prefix `Sb`; split `Invoke-SbChecks` out of `Invoke-SbTool` |
| Audit Mode | 10 modules | 32 unprefixed; entries `Invoke-AuditModeStartCheck` / `Invoke-SysprepReseal` mix session and work; `Get-EntraAndMdmEnrollmentState` runs `dsregcmd` without a time limit | Prefix `Am`; split entries; adopt `Toolkit-Dsregcmd` |
| DiskCheck | 7 modules, entry `Invoke-DiskHealthCheck` | 13 unprefixed; entry mixes session and work | Prefix `Dc`; `Invoke-DcChecks` + `Invoke-DcTool` |
| Repair Toolkit | about 1,700 lines inline in the payload; shared parts under `modular/lib/components/` | no tool modules; 38 unprefixed; shared folder path differs from every other tool | Move shared parts to `components/shared/`, split the payload into `components/*.ps1`, prefix `Rt` |
| Event Viewer | about 4,100 lines inline in the payload | no tool modules; 23 unprefixed; own copies of `dsregcmd` parsing, bounded commands, recency labels | Split into `components/*.ps1` (the payload already has one header per section); prefix `Evd`; adopt `Toolkit-Dsregcmd`, `Toolkit-BoundedCommand`, `Toolkit-EventRecency` where they fit |
| Intune MDM | about 2,700 lines inline in the payload; fully prefixed | no tool modules | Split into `components/*.ps1`; add `Invoke-ImdChecks` |

Event Viewer and Intune are restructured only after their open pull requests merge,
because moving code into files conflicts with every line those pull requests change.

## Fit warnings

Shared parts that do not fit a tool well today. The tool keeps its own helper until the
reason goes away.

| Shared part | Tool | Why it does not fit |
| --- | --- | --- |
| `system/Toolkit-ComponentHealth.ps1` `Get-ToolkitCbsSummary` | Repair Toolkit | Counts "Cannot repair" lines in the last 20,000 lines of CBS.log. Repair needs the `[SR]` lines of the SFC run it just started (repaired and cannot-repair counts per file, since a start time). Fits only if the shared function gains a `-Since` mode. |
| `system/Toolkit-ComponentHealth.ps1` | Event Viewer `Get-EvdSfcRuns` | Event Viewer lists every SFC run in CBS.log with its verdict; the shared function gives one summary. Same `-Since` / per-run gap. |
| `logging/Toolkit-Log.ps1` | Event Viewer, Repair Toolkit | Event Viewer writes its own report files; Repair's log format is fixed by the batch steps of its modular edition. |
| `console/Toolkit-TimedChoice.ps1` | Event Viewer, Repair Toolkit | Uses `choice.exe`: no ENTER-for-default, no ESC cancel. |
| `io/Toolkit-OutputDir.ps1` | Intune MDM | Reports must go to `%ProgramData%` locked to Administrators. |
| `identity/Toolkit-Dsregcmd.ps1` | Audit Mode | Fits, but brings three dependencies (`BoundedCommand`, `RegistryTree`, `ExecutionContext`, about 250 lines) for one join check. Worth it for the time limit. |

## Recommended shared components (not built)

Candidates found in the audit. None is built yet; each is made only when the first tool
that needs it is changed, following the rule above. Components already being built in
other work (`core/Toolkit-CollectionStep.ps1`, `core/Toolkit-RunAsUser.ps1`) are not
repeated here.

Built in 1.7.0 from the Intune MDM Diagnostic 1.1.0, so Event Viewer can host the same
device checks: `core/Toolkit-CollectionStep.ps1`, `core/Toolkit-RegistrySnapshot.ps1`,
`identity/Toolkit-EntraJoinState.ps1` (device profile for an auto-detect menu),
`identity/Toolkit-DomainHealth.ps1`, `system/Toolkit-WindowsEdition.ps1`, the `mdm/`
folder (`MdmPolicyState`, `IntuneAppState`, `CoManagement`, `MdmWmiBridge`) and
`security/Toolkit-DefenderFirewall.ps1`. `identity/Toolkit-MdmEnrollments.ps1` below is
still not built: enrollment records stay in the Intune tool for now.

| Proposed component | What it would do | Would replace or serve |
| --- | --- | --- |
| `core/Toolkit-ModuleResult.ps1` | One result shape for a module run (tool, status PASS / WARN / CRITICAL, findings with severity, exit code, coverage) and a merge function | Every tool's `Invoke-<Prefix>Checks`; needed before Event Viewer hosts Intune and before an all-in-one script |
| `console/Toolkit-ScoreCard.ps1` | Print the end-of-run score card from a module result: counts, coloured verdict lines, next steps | DiskCheck `Write-DiskHealthLine` summary, Event Viewer `Show-EvdRunSummary`, Intune `Write-ImdConsoleFindings`, Repair `Write-RepairSummary`, Audit Mode summary |
| `events/Toolkit-EventQuery.ps1` | `Get-WinEvent` with a registered-provider check, "no events" handled as empty, safe timestamp / ID / provider reads, message formatting | Event Viewer `Invoke-SafeWinEventQuery` and `Get-Safe*`, Intune `Get-ImdEnrollmentEvents`, DiskCheck `Get-RecentStorageIoEvents`, Secure Boot servicing events |
| `identity/Toolkit-MdmEnrollments.ps1` | Read `HKLM\SOFTWARE\Microsoft\Enrollments` into enrollment records (type, provider, UPN, state) | Event Viewer `Get-EvdMdmEnrollments`, Intune `Get-ImdEnrollmentRecords`, Audit Mode `Get-EntraAndMdmEnrollmentState` |
| `system/Toolkit-HardwareProfile.ps1` | Model, manufacturer, firmware / BIOS version and date, RAM, disks, GPU | Event Viewer `Get-DetailedSystemProfile`, Secure Boot `Get-SbFirmwareInfo`, Intune `Get-ImdSystemInventory` |
| `system/Toolkit-DiskSpace.ps1` | Free space on a drive against a required amount, with the typed `CONTINUE` override | Event Viewer `Confirm-EvdExportSpace`, Repair `Test-PowerAndDisk` (space part), Intune evidence folder |
| `io/Toolkit-ReportFiles.ps1` | Write text, CSV, JSON and simple HTML reports as ASCII-safe UTF-8, one file layout per run | Intune `Write-ImdTextFile` / `Write-ImdCsvFile` / `ConvertTo-ImdJson` / HTML, Event Viewer report files |
| `system/Toolkit-RegistryChangeRecord.ps1` | Make a registry change with a marker that records the old value, and undo it later (also after a failure) | Audit Mode Store lock (`Set-StoreAutoDownloadLock` / marker), Secure Boot `AvailableUpdates` staging |
| `core/Toolkit-ModuleHost.ps1` | Run a list of module `Checks` entries inside one session with a menu and `/Run:` switch | The all-in-one script and Event Viewer hosting Intune; build only when one of them is started |

## Fast build and compatibility (1.9.0)

New scripts start from `node tools/assemble-tool.mjs new ...` and grow with `add`;
`components/manifest.json` (generated from headers and `components/compat.json`) is the
catalogue the tool reads, so dependencies, PowerShell and Windows ranges and the
Administrator need are never copied by hand. Every component declares a compatibility
range; a component that does not fit a tool's range is a reason for a separate edition
(see the README) or a warning from the dependency check, never a silent skip.
