# Changelog

All notable changes to the PowerShell sub-components collection are documented here.
Each component also carries its own `Version` line in its header. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/), newest first.

## [1.12.0] - 2026-12-02

### Changed
- `logging/Toolkit-Log.ps1` 1.2.0: the debug log and the transcript no longer contain the computer name, the
  account name or the account SID. Each log line is masked (`<computer name masked>`, `<account name masked>`,
  `S-1-5-21-<masked>`); the transcript, which PowerShell writes itself, is masked when `Stop-ToolkitLog` closes it.
  New function `Protect-ToolkitLogText`. The log file names still carry the computer name (local files only).
  Why: found in a VM test run of the Event Viewer tool, where the debug log and transcript held both names.
  Needs only the signed-in user; no admin.

## [1.11.1] - 2026-12-02

### Fixed
- Launcher block: a non-elevated `/NonInteractive` run (or a declined or timed-out UAC question) wrote no log
  and printed a multi-line warning. It now writes `logs\Launcher_Debug.log` next to the script (one file,
  overwritten; falls back to `%TEMP%`) with the tool, time, reason and next step, and prints one line:
  `[ABORTED] Not running as Administrator. Log: <path>`. No computer, user or path names are written to the log.
  Interactive runs still show the explanation and the UAC question. Needs only the signed-in user.

## [1.11.0] - 2026-12-02

### Added
- `system/Toolkit-TestEnvironment.ps1` 1.0.0: `Get-ToolkitTestEnvironment` returns `VM` (Hyper-V guest
  signature) or `HOST` (anything else; unreadable counts as HOST).
  Read-only, no admin, no machine, user or VM names read or stored. The header tells AI agents to run it before
  testing a script and to follow their project's testing rule, which is kept outside this repository.
  Why a new component: every tool and every test run needs the same safe answer, and it must not be
  re-implemented per tool.
- `components/compat.json`, `components/manifest.json`, README catalogue, "Test environment check" section and
  Sources updated; `tools/Test-ToolkitComponents.ps1` tests the live result.

## [1.10.0] - 2026-12-02

### Added
- `system/Toolkit-LocalAiStack.ps1` 1.0.0: read-only evidence for a local AI stack (NVIDIA, WSL 2, Docker
  Desktop, Ollama in a container). `Invoke-ToolkitLocalAiSnapshot` runs `nvidia-smi -q`, `wsl --version`,
  `--status` and `-l -v`, reads `.wslconfig`, the TDR and `HwSchMode` registry values, `docker info`,
  `docker ps -a`, opt-in `docker logs` of an Ollama container (`-IncludeDockerLogs`) and the WSL `dmesg`,
  each with a per-program time limit (`-TimeoutSec`), an overall budget, a line cap (`-LogTail`) and one status
  row (`ok`, `not-installed`, `not-running`, `needs-admin`, `needs-user`, `timed-out`, `not-applicable`,
  `skipped`, `failed`) with the rights it needs. `Test-ToolkitLocalAiPresence` auto-skips PCs without NVIDIA,
  WSL or Docker. `Get-ToolkitLocalAiEventChannels` / `Get-ToolkitLocalAiProviderNames` list the optional
  Hyper-V, DxgKrnl and WSL channels and the GPU providers; `Get-ToolkitGpuBugcheckInfo` decodes bugchecks
  0x116, 0x117, 0x141 and 0x142; `Format-ToolkitLocalAiText` writes the report lines.
  Why a new component: the probes (time limits, UTF-16 `wsl.exe` output, "never start WSL", Docker error
  mapping, masking of URL passwords) are self-contained and reusable by other tools, and must not grow the
  Event Viewer tool's own code. Read-only: nothing is started, changed or uploaded; `docker inspect`, Docker
  `config.json`, environment variables and `docker desktop diagnose --upload` are never used.
- `components/compat.json`, `components/manifest.json`, README catalogue, "Local AI stack evidence" section and
  Sources updated; `tools/Test-ToolkitComponents.ps1` 1.6.0 tests the decoder, the cleaner and the
  snapshot's skip, SYSTEM and not-installed paths.
## [1.10.1] - 2026-12-02

### Added
- `Toolkit-DependencyCheck` 1.3.0: `Test-ToolkitMicrosoftPublisher` (Authenticode signer
  `CN=Microsoft Corporation`, or the Microsoft Store package with publisher id `8wekyb3d8bbwe`),
  `Get-ToolkitWindowsTerminalStatus`, and `Preview`, `Verified`, `Publisher`, `Rejected` and
  `StableFallback` in `Get-ToolkitPowerShell7Status`. A pwsh.exe not published by Microsoft is
  ignored. PowerShell preview (MSI `7-preview` or the Store preview app) is found only when no
  stable PowerShell 7 exists, with a warning.
- Launcher: `/AllowPreview`. Before the payload starts, the PowerShell 7 that was found is verified as
  published by Microsoft; a preview asks `Use the preview anyway? [Y/N]` (default No after 20 seconds)
  and otherwise, or when non-interactive, falls back to Windows PowerShell 5.1.

### Changed
- Launcher: Windows Terminal is also found through `where.exe` and the Store package folder, and is only
  used when `wt.exe` is verified as published by Microsoft.

## [1.9.2] - 2026-12-02

### Fixed
- PowerShell 7 installed from the Microsoft Store (MSIX, under `WindowsApps`) was reported as
  missing because the launcher and `Get-ToolkitPowerShell7Status` only checked the MSI path
  `%ProgramFiles%\PowerShell\7\pwsh.exe`. The launcher block now tries the MSI path, the Store
  execution alias, `where.exe` on the alias folder and the Store package folder; the check
  (`core/Toolkit-DependencyCheck.ps1` 1.2.0) tries the MSI path, `Get-Command pwsh`, the alias, the
  package folder and `Get-AppxPackage`, and reports `Source` (`MSI`, `PATH`, `Store`).
- The install advice no longer adds `--installer-type wix` (that would install a second copy next
  to a Store install); a Store install is updated through the Store or winget.

## [1.9.1] - 2026-12-02

### Fixed
- `logging/Toolkit-Log.ps1` 1.1.1: the environment snapshot reads the log folder with
  `[System.IO.Path]::GetDirectoryName`, not `Split-Path -Parent`, so a folder with `[` `]` in its
  name is handled (wildcard-safe) and the Event Viewer tool's source check passes.

## [1.9.0] - 2026-12-02

### Added
- `tools/assemble-tool.mjs` (`list`, `add`, `new`), `components/compat.json`,
  generated `components/manifest.json` and `tools/build-manifest.mjs`: a script is built
  by naming components; dependencies are added in order, and compatibility (PowerShell,
  Windows build, Administrator need) is recorded once per component.
- `tools/Test-ToolkitSyntax.ps1`: fails on PowerShell 7-only syntax and parse errors in
  anything that must run on Windows PowerShell 5.1.
- `Toolkit-DependencyCheck` 1.1.0: `-Admin None|Recommended|Required`,
  `-AdminOnlyChecks`, `Get-ToolkitElevationState`, `Elevation` in the result.
- `Write-ToolkitTrace`, `Write-ToolkitError`, `Get-ToolkitLogPath` in `Toolkit-Log`.

### Changed
- `Toolkit-Log` 1.1.0: logs only in `<script folder>\logs`, very verbose (environment
  snapshot, trace, errors), nothing in the terminal, 20 runs kept per prefix.
  `Toolkit-SafeHelpers` 1.2.0, `Toolkit-BoundedCommand` 1.1.0 and `Toolkit-Activity` 1.1.0
  trace into it when it is present.
- Launcher: Windows Terminal is found once and, when elevation is needed, opened
  elevated directly (one hop fewer), with a fallback to an elevated `cmd.exe`.
- CI: syntax lint, manifest freshness and a new-tool smoke test.


## [1.8.0] - 2026-12-01

Run a chosen command as the signed-in user, not elevated, from an elevated or SYSTEM
tool. No existing component changed, so no tool has to re-sync.

### Added
- `core/Toolkit-RunAsUser.ps1` 1.0.0: `Get-ToolkitSignedInUser`,
  `Invoke-ToolkitAsSignedInUser`, `Invoke-ToolkitCommandInContext`,
  `ConvertTo-ToolkitCmdWrappedCommandLine`, `ConvertFrom-ToolkitCapturedBytes`.
  Methods: `UserToken` (SYSTEM: `WTSQueryUserToken` + `CreateProcessAsUserW`),
  `ShellToken` (elevated admin: Explorer's token + `CreateProcessWithTokenW`),
  `ScheduledTask` (one-off `InteractiveToken` / `LeastPrivilege` task, deleted again)
  and `Direct` (caller already not elevated). Per-command opt-in, time limit through a
  kill-on-close job object, output and exit code returned, temp files removed, clear
  `NoSignedInUser` result when nobody is signed in, `TokenElevated` and
  `-RequireNonElevated` for machines where the user's own token is elevated.
- `tools/Test-ToolkitComponents.ps1`: command-line wrapper, output decoding, native
  compile, session listing, work-folder permissions and cleanup, and (where the runner
  has a signed-in user) `whoami`, a script with an exit code and a time-limited command
  run as that user.

### Why a new component
Per-user state (the user half of `dsregcmd /status`, WAM / PRT, `HKCU`, user
certificates) is invisible to SYSTEM and shows the administrator's view when elevated.
The Intune MDM diagnostic needs it first and any later diagnostic tool will too, and no
existing component starts a process under another token. Kept apart from
`Toolkit-BoundedCommand.ps1` so tools that never need it do not carry the native helper.
See [`docs/UNIFORMITY.md`](docs/UNIFORMITY.md).
## [1.7.0] - 2026-12-01

### Added
- `core/Toolkit-CollectionStep.ps1` 1.0.0: rights-aware diagnostic steps. Each step
  declares what it needs (`None`, `Admin`, `System`, `User`, `AdminForFull`,
  `SystemForFull`, `UserForFull`). Without those rights it is skipped or marked Partial
  instead of failing, an "access denied" error is recorded as AccessDenied, any other
  error as Failed, and the tool always continues. The coverage log lists every step
  with its status, the reason and how to get the rest (run elevated, as SYSTEM, or as
  the signed-in user), so reports say what was not collected instead of implying it
  does not exist. First used by the Intune MDM Diagnostic 1.1.0.
- Nine read-only components moved out of the Intune MDM Diagnostic 1.1.0 so the Event
  Viewer tool or an all-in-one script can include them unchanged:
  - `core/Toolkit-RegistrySnapshot.ps1` 1.0.0: a registry tree as rows, with a count of
    keys the session could not open.
  - `identity/Toolkit-EntraJoinState.ps1` 1.0.0: device profile EntraJoined, Hybrid,
    Domain or Workgroup with the reasons (for an auto-detect menu), the Entra join
    registry and the user's registered work accounts.
  - `identity/Toolkit-DomainHealth.ps1` 1.0.0: Active Directory member health with
    read-only commands: DC locator (DNS SRV and `nltest`), site, AD ports to the DC,
    SYSVOL and NETLOGON, secure channel, time offset, Group Policy result, Kerberos
    tickets (the computer's own with `klist -li 0x3e7` when elevated), and the Group
    Policy operational log.
  - `system/Toolkit-WindowsEdition.ps1` 1.0.0: edition, Home check and activation.
  - `mdm/Toolkit-MdmPolicyState.ps1` 1.0.0: PolicyManager areas, `MDMWinsOverGP`, the
    MDM Group Policy keys including "Disable MDM Enrollment".
  - `mdm/Toolkit-IntuneAppState.ps1` 1.0.0: Intune Management Extension Win32 app and
    script results and logs, MSI line-of-business apps.
  - `mdm/Toolkit-CoManagement.ps1` 1.0.0: Configuration Manager client and co-management.
  - `mdm/Toolkit-MdmWmiBridge.ps1` 1.0.0: the MDM WMI bridge (SYSTEM only).
  - `security/Toolkit-DefenderFirewall.ps1` 1.0.0: Defender and firewall state.
- New folder `components/mdm/` with its README; catalogue, folder READMEs, the
  uniformity map and the sources list updated.
- `tools/Test-ToolkitComponents.ps1` 1.4.0 tests CollectionStep and the new components
  on the Windows runners (each must return its documented shape without stopping,
  whatever the runner's rights).

## [1.6.0] - 2026-12-01

Groundwork so every tool can be split into reusable modules and later combined: an
Event Viewer build that also runs the Intune MDM diagnostics, and a possible all-in-one
script. No component changed.

### Added
- `docs/ARCHITECTURE.md`: the three layers (shared components here, tool modules in each
  tool's `components/`, the standalone `.cmd` launcher), the rules for tool modules (one
  function prefix per tool, no `exit` in a module, a session entry and a host-callable
  `Invoke-<Prefix>Checks` entry, one state hashtable), how a host embeds another tool's
  modules and checks them for drift, the all-in-one plan, the full audit of all six
  tools on 2026-12-01, fit warnings for shared parts that do not suit a tool, and nine
  recommended components that are deliberately not built until a tool needs them.
- `core/Toolkit-DependencyCheck.ps1` 1.0.0: the start-of-run dependency check for every
  tool. `Test-ToolkitDependencies` checks the Windows build range (and names the other
  edition when the build is outside it), Server Core, the PowerShell version and edition,
  FullLanguage mode, 32-bit PowerShell on 64-bit Windows, elevation, required and
  optional commands, built-in modules and System32 programs; each item is Ok, Info, Warn
  or Block with an action line. `Get-ToolkitPowerShell7Status` says whether PowerShell 7
  is installed where the launcher looks, whether that version is still supported, and
  whether and how it can be installed safely on this PC (x64 and Arm64 only; winget with
  the MSI installer type on Windows 10/11 and Server 2025; the MSI or ZIP on Server 2022
  and earlier and Server Core). `Write-ToolkitDependencyReport` prints it. Why it is a
  new component: every tool needs the same check and the same advice, and none had one;
  the owner asked for it on 2026-12-01. No dependencies, so it runs first.
- `tools/Test-ToolkitComponents.ps1` 1.3.0: tests for the dependency check.
- `tools/verify-toolkit.mjs` check 9 (composability): a function defined twice in one
  payload fails (the second would silently replace the first); a tool function with the
  shared `Toolkit` prefix fails; when `toolkit.json` sets `"functionPrefix"`, every tool
  function must use it; a tool module file that calls `exit` fails. Every tool passes the
  duplicate check today; the prefix check is opt-in so each tool switches on in its own
  pull request.

Every tool repository re-syncs `tools/verify-toolkit.mjs` and embeds
`core/Toolkit-DependencyCheck.ps1` as it adopts the dependency check.

## [1.4.1] - 2026-12-01

### Fixed
- `console/Toolkit-ScrollbackReplay.ps1` 1.1.1: under PowerShell 7 the `Write-Host`
  proxy recorded nothing, so when a tool finished (or failed, or was stopped) and left
  the no-scroll screen, the replay that should reprint the whole session was empty and
  the run's output disappeared from the window. `Add-ToolkitCaptureRecord` called
  `.Contains()` on `$PSBoundParameters`; that is an explicit `IDictionary` member that
  PowerShell 7 cannot call ("Cannot find an overload for Contains"), and the error was
  swallowed. It now checks the key list instead, which works in Windows PowerShell 5.1
  and PowerShell 7. The crash-safe replay file (`TOOLKIT_REPLAY_FILE`) was empty for the
  same reason and is written again. Found by a new double-click launch test in the
  Event Viewer repository, which runs the tool through the Windows Terminal handoff
  instead of `/NonInteractive /NoWT`.
- `tools/Test-ToolkitComponents.ps1`: new check that the proxy records text, colour,
  `-Separator` and `-NoNewline`.

Every tool repository re-syncs this file (Event Viewer, Secure Boot, Audit Mode, Repair
Toolkit, DiskCheck, Intune MDM).

## [1.4.0] - 2026-12-01

Eighteen new read-only diagnostic components, first written for the new Intune MDM
Diagnostic tool and moved here so later tools reuse them instead of rewriting them.
No existing component changed, so no other tool has to re-sync.

### Added
- `core/Toolkit-BoundedCommand.ps1` 1.0.0: `Invoke-ToolkitBoundedCommand` runs a console
  program with a hard time limit and stops it when the limit passes.
- `core/Toolkit-HResult.ps1` 1.0.0: signed / unsigned decimal and hex to `0xXXXXXXXX`,
  codes found in text, names for Microsoft-documented MDM enrollment, device
  registration, Win32 and NTSTATUS codes.
- `core/Toolkit-RegistryTree.ps1` 1.0.0: key state Present / Empty / MissingKey /
  AccessDenied / Error in the 64-bit view, a bounded tree walk, GUID key helpers.
- `core/Toolkit-ExecutionContext.ps1` 1.0.0: SYSTEM, elevated or standard user, the
  signed-in user and UPN, and whether it is the expected user.
- `events/Toolkit-EventRecency.ps1` 1.0.0: ONGOING / RECENT / QUIET / HISTORICAL labels
  (same thresholds as the Event Viewer tool), provider + ID signatures, channel list.
- `identity/Toolkit-Dsregcmd.ps1` 1.0.0: `dsregcmd /status` with a 90-second limit,
  field parsing, join type and run-context notes.
- `security/Toolkit-CertificateKey.ps1` 1.0.0: can this session use a certificate's
  private key (signs a fixed hash, nothing exported).
- `security/Toolkit-LocalAdmins.ps1` 1.0.0: local Administrators by SID, with an ADSI
  fallback for unresolvable members.
- `system/Toolkit-TpmStatus.ps1`, `system/Toolkit-TimeSync.ps1`,
  `system/Toolkit-ServiceState.ps1`, `system/Toolkit-ScheduledTaskState.ps1`,
  `system/Toolkit-ComponentHealth.ps1` 1.0.0: TPM, clock and time source, one service
  with an assessment, the tasks under a task folder, DISM / SFC / CBS results and
  System32 file signatures.
- `network/Toolkit-EndpointTest.ps1` 1.0.0: TCP, TLS (certificate result recorded,
  never bypassed), HTTP reachability and proxy settings.
- `cloud/Toolkit-GraphRequest.ps1` 1.0.0: Microsoft Graph GET with paging and
  `Retry-After` back-off.
- `apps/Toolkit-AppxState.ps1` 1.0.0: Store app state for one or all users, through
  Windows PowerShell 5.1.
- `io/Toolkit-Sanitize.ps1` 1.0.0: stable tokens for e-mail addresses, names, SIDs,
  GUIDs, thumbprints, IP addresses and profile folders; sanitized folder copies.
- `io/Toolkit-EvidenceFolder.ps1` 1.0.0: lock the tool's output folder to Administrators
  and SYSTEM, and ZIP a folder.
- New folders `apps/`, `cloud/`, `events/`, `identity/` and `network/`, each with a README.
- `tools/Test-ToolkitComponents.ps1` 1.2.0 tests every new component on the Windows
  runners (64-bit and 32-bit Windows PowerShell 5.1, PowerShell 7).
- Typed word `ENROLL` (re-run an existing MDM enrollment task) in the standard list.
- `docs/UNIFORMITY.md`: Intune MDM Diagnostic column, why these components were added
  together, and the candidates for adoption by the other tools.

## [1.3.6] - 2026-12-01

Final re-audit. Every tool must copy `console/Toolkit-Activity.ps1` and run
`node tools/sync-components.mjs` and `node tools/sync-launcher.mjs`.

### Fixed
- Launcher: when the script was started without Administrator rights and the UAC
  prompt was accepted, the first window ended at once with exit code 0, whatever the
  elevated run returned. It now waits for the elevated window and ends with its exit
  code (Ctrl+C or closing that window gives 1; a cancelled or failed UAC prompt still
  gives 1). When the elevated window hands the run to Windows Terminal the code cannot
  be read and 0 is returned, so callers that need it add `/NoWT` (documented in
  `launcher/README.md`).
- Launcher: answering `Y` to cmd's "Terminate batch job (Y/N)?" after Ctrl+C skipped the
  launcher's clean-up, leaving `tk_paused_*.tmp` and `tk_replay_*.txt` in `%TEMP%`. Each
  run now deletes the launcher's own `tk_paused_*`, `tk_replay_*` and `tk_proc_*` files
  that are more than a day old (never a current run's files).
- `console/Toolkit-Activity.ps1` 1.0.3: after Ctrl+C, `Invoke-ToolkitProcessWithActivity`
  tried to delete its `tk_proc_*.out` / `.err` files while the program (dism, sfc,
  chkdsk) still had them open, so they stayed in `%TEMP%`. It now waits up to 3 seconds
  for the program to exit first.

## [1.3.5] - 2026-12-01

Ultra-deep recheck: every component and the launcher read line by line against
32-bit and 64-bit Windows PowerShell 5.1, PowerShell 7, non-English Windows, ARM64,
Constrained Language Mode, paths with spaces and brackets, USB drive roots and Ctrl+C.
Every tool must copy the changed files and run `node tools/sync-components.mjs` and
`node tools/sync-launcher.mjs`; the drift check fails until it does.

### Fixed
- `console/Toolkit-Activity.ps1` 1.0.2: `Invoke-ToolkitProcessWithActivity` quoted
  arguments without the Windows rules for backslashes, so a value ending in `\` inside
  quotes (`/Source:"C:\Mount Dir\"`, `/ScratchDir:"D:\Temp Dir\"`) escaped its own
  closing quote and the program saw a broken argument. Arguments now follow the
  CommandLineToArgvW rules. An exit code that cannot be read is reported as -1, never
  as 0 (success).
- `security/Toolkit-BitLockerStatus.ps1` 1.1.1: a volume still being encrypted (or with
  encryption paused) was reported as `Suspended`. Microsoft documents PROTECTION OFF for
  partially encrypted volumes too, so only a fully encrypted volume with key protectors
  and protection off is `Suspended` now. The rule is in the new
  `Resolve-ToolkitBitLockerProtection` and tested offline.
- `logging/Toolkit-Log.ps1` 1.0.1: `Start-Transcript -Path` reads `[` and `]` as
  wildcards, so in a folder such as `Tools [2025]` the transcript silently never
  started. It now uses `-LiteralPath` (log folder created with .NET for the same reason).
- `system/Toolkit-OsInfo.ps1` 1.1.1: an x64 PowerShell 7 running emulated on an ARM64 PC
  sees `PROCESSOR_ARCHITECTURE=AMD64` and no `PROCESSOR_ARCHITEW6432`, so the PC was
  reported as x64. The native value now comes from the machine-wide
  `Session Manager\Environment\PROCESSOR_ARCHITECTURE`.
- `console/Toolkit-SessionGuards.ps1` 1.0.1: VT support was assumed whenever
  `WT_SESSION` was set. A console window opened from Windows Terminal inherits that
  variable but is conhost, so the no-scroll and taskbar escape codes could print as
  text. The console mode is now checked (and VT turned on) in every case, and taskbar
  codes are only written when VT is on.
- `io/Toolkit-OutputDir.ps1` 1.0.1: run from the root of a USB drive, the output folder
  came back as `E:` (the current folder on E:) instead of `E:\`.
- Launcher block: the crash-safety replay printed the UTF-8 replay file with `type`,
  which garbles accented and non-Latin text on non-English Windows; PowerShell prints
  it now and `type` is only the fallback. Ctrl+C or Ctrl+Break (exit code
  -1073741510, STATUS_CONTROL_C_EXIT) is reported as exit code 1 (cancelled) as the
  exit-code contract says. In Constrained Language Mode (AppLocker or WDAC) the payload
  loader used to fail with a .NET method error; it now says plainly that the tool needs
  FullLanguage mode.

### Added
- `tools/Test-ToolkitComponents.ps1` 1.1.0: tests for argument quoting (including a
  real child process receiving `C:\Mount Dir\` as one argument), drive-root output
  folders, the BitLocker protection rule and logging into a folder with `[ ]`.

### Changed
- `docs/UNIFORMITY.md`: Event Viewer now uses `security/Toolkit-BitLockerStatus.ps1`
  (it parsed English `manage-bde` text before).

## [1.3.4] - 2026-12-01

### Added
- `tools/check-shared-drift.mjs`: compares every shared file a tool carries
  (`Toolkit-*.ps1` in any folder, the launcher block, the vendored check scripts, the
  workflow and `.gitattributes`) byte for byte with this repository, and fails the pull
  request on any difference. Until now the checks only proved that the copies embedded
  in each `.cmd` matched the tool's own `components/` folder, so a tool copy that had
  drifted from this repository passed. The recheck found that three tools
  (DiskCheck, Audit Mode, Secure Boot) carried a `sync-components.mjs` without its
  "Source of truth" header lines.
- Workflow template: checks this repository out to `.shared-upstream` and runs the
  drift check after the embedded-copy check.

### Changed
- `.gitattributes`: one file for all six repositories (this one had no `*.pdf binary`
  line, the tools had no comment on the language bar). The drift check now keeps it
  identical everywhere.
- `docs/UNIFORMITY.md`: rewritten for the current `main` of all five tools. The old map
  still listed helpers that the overnight changes had already removed (for example the
  Repair Toolkit's `Write-Progress` progress bar). It now has a component-by-tool table,
  the local helpers that stay with the reason for each, and where each typed word is used.
- `README.md`, `GEMINI.md`, `tools/README.md`: describe the drift check.

### Fixed
- `GEMINI.md`: the example PDF path said `doc/`; the Audit Mode guide is in `docs/`.

## [1.3.3] - 2026-12-01

### Changed
- Standard typed words (`README.md`, `GEMINI.md`): `SYSPREP` now means a Sysprep reseal
  with `/oobe`, and `GENERALIZE` is added for Sysprep `/generalize`, which cannot be
  undone. This matches what Audit Mode already asks for.
- `docs/UNIFORMITY.md`: updated for Event Viewer PR #5 (`components/shared/` with
  `sync-components`, shared UpdateHistory and PendingReboot, `CONTINUE` instead of
  `EXPORT`), Secure Boot PR #6 (shared OsInfo, BitLockerStatus, PowerSource and
  PendingReboot) and Audit Mode PR #8 (shared PendingReboot). Audit Mode's
  every-volume BitLocker check and `Get-OsAndAuditState` stay local.

## [1.3.2] - 2026-12-01

### Added
- A README in every folder (`components/` and each component group, `docs/`) with a
  plain explanation of what each file does, its current version and the changelog
  entries that touched it.

### Changed
- `GEMINI.md`: main-script table now lists the root `.cmd` files (all five tools keep
  their main standalone script in the repository root).
- `system/Toolkit-MemoryCheck.ps1` 1.0.1: version bumped for the 1.3.1 comment change, so
  two copies with the same version are always identical.

## [1.3.1] - 2026-12-01

### Fixed
- 32-bit PowerShell on 64-bit Windows read `HKLM\SOFTWARE` through `WOW6432Node`,
  where `CurrentVersion` has no `UBR` or `InstallDate` and the servicing keys do not
  exist. Found by the 32-bit Windows CI run (the update timeline lost the OS install
  date). `core/Toolkit-SafeHelpers.ps1` 1.1.0 adds `Get-ToolkitRegistryItem` and
  `Test-ToolkitRegistryKey`, which always read the native 64-bit view, and
  `Get-ToolkitRegValue` now uses them. `Toolkit-OsInfo` 1.1.0, `Toolkit-PendingReboot`
  1.1.0 and `Toolkit-UpdateHistory` 1.0.1 use them too.

## [1.3.0] - 2026-12-01

### Added
- `system/Toolkit-UpdateHistory.ps1` 1.0.0: `Get-ToolkitUpdateTimeline` and
  `Get-ToolkitUpdateKind`, lifted from the Event Viewer tool (PR #3). One dated list of
  feature updates, quality and preview updates, drivers, DISM/WUSA packages, failures and
  uninstalls, so a symptom's start date can be matched to the change before it.
- `tools/sync-components.mjs` (from the Secure Boot tool, PR #2): embeds component files
  into standalone `.cmd` payloads between `# >>> COMPONENT <path>` and
  `# <<< COMPONENT <path>` lines; `--check` fails a PR when an embedded copy drifts.
  The workflow template runs it on every PR.
- The launcher template now embeds SafeHelpers, Confirm and MemoryCheck the same way and
  runs the memory check and a typed confirmation (skipped under `/NonInteractive`); a
  smoke run checks that.
- `CONTINUE` is a standard confirmation word for going on despite a warning. It is
  separate from the action words so pre-approving `REPAIR` never accepts a warning.

### Changed
- `security/Toolkit-BitLockerStatus.ps1` 1.1.0: new `RequiresBootInput`, true when a
  PIN, startup key or passphrase protector means someone must be present at boot
  (`HasPreBootPin` alone missed TPM + startup key).
- `console/Toolkit-Confirm.ps1` 1.0.1 and `console/Toolkit-TimedChoice.ps1` 1.1.0: while
  a prompt is open, the Toolkit-Activity title and taskbar show "waiting for input"
  (when Toolkit-Activity is loaded), and the running state comes back afterwards.

### Fixed
- `console/Toolkit-Activity.ps1` 1.0.1: when the host reports a window width of 20 or
  less (0 on some hosts), the live status line now uses 79 columns instead of being cut
  to 20.

## [1.2.0] - 2026-12-01

### Added
- `system/Toolkit-OsInfo.ps1` 1.0.0: `Get-ToolkitOsInfo`, one Windows name/build answer
  with the Windows 11 `ProductName` correction. Replaces five tool-local versions.
- `system/Toolkit-PendingReboot.ps1` 1.0.0: `Get-ToolkitPendingReboot`. CBS, Windows
  Update, `pending.xml`, computer rename and (optional) firmware restart; pending file
  renames are reported but do not count as a pending restart.
- `system/Toolkit-PowerSource.ps1` 1.0.0: `Get-ToolkitPowerSource`, reading
  `root\wmi BatteryStatus.PowerOnline` first.
- `security/Toolkit-BitLockerStatus.ps1` 1.0.0: `Get-ToolkitBitLockerState`, read-only,
  including suspend count, key protector types and pre-boot PIN.
- `GEMINI.md`: instructions for AI assistants (fixed rules, approved acronyms, and what
  to do and not do when regenerating PDFs, images and the viewer app).
- `docs/UNIFORMITY.md`: map of every tool-local helper to its shared component.
- Component tests for the four new read-only checks on Windows.

### Fixed
- `system/Toolkit-OsInfo.ps1`: Windows Server builds 22000 and later are reported with
  `Family = Windows Server`, not Windows 11 (found by the Windows CI run on Server 2025).
- Power source: a laptop on AC with a full battery (`Win32_Battery.BatteryStatus` 3) or
  partially charged (11) was reported as "Unknown" by the Secure Boot copy.

### Changed
- README: plain introduction listing what the collection covers and which tools use it,
  and a Sources section with the Microsoft Learn pages the components rely on.
- `.gitattributes`: the repository language shows as PowerShell (`.cmd`/`.bat` counted
  as PowerShell; Node scripts and web files not counted).

## [1.1.0] - 2026-12-01

### Added
- `console/Toolkit-Activity.ps1` 1.0.0: running indicator and step progress that
  replaces `Write-Progress`. Step lines, a live status line with spinner and elapsed
  time, a window-title heartbeat from a background runspace (moves even while the main
  thread is blocked), Windows Terminal taskbar progress, and
  `Invoke-ToolkitProcessWithActivity`, which runs dism.exe / sfc.exe / chkdsk.exe with
  their carriage-return progress turned into a percent instead of screen noise.
- `console/Toolkit-Confirm.ps1` 1.0.0: `Read-ToolkitTypedConfirmation`, a typed-word
  confirmation for risky steps. Returns a plain bool, `$false` when non-interactive
  unless `TOOLKIT_CONFIRM` names the word.
- `system/Toolkit-MemoryCheck.ps1` 1.0.0: `Test-ToolkitFreeMemory` warns when free RAM
  is below a tool's minimum and returns an object; it never blocks.
- `tools/Test-ToolkitComponents.ps1`: behaviour tests for the components on Windows
  under PowerShell 5.1 64-bit, 5.1 32-bit (SysWOW64) and PowerShell 7.
- PR check: the launcher tests also run from 32-bit Windows PowerShell, so every
  launcher is started from a 32-bit `cmd.exe` and must hand over to the 64-bit host.

### Changed
- `console/Toolkit-ScrollbackReplay.ps1` 1.1.0: the `Write-Host` proxy erases a visible
  Toolkit-Activity status line before writing, so output never lands on top of it.
- `.gitattributes`: `.cmd`, `.bat`, `.ps1`, `.psm1` are stored byte-for-byte with CRLF
  (`-text`) so raw GitHub downloads keep CRLF; the same rule is used in every tool repo.

## [1.0.1] - 2026-12-01

### Fixed
- `secureboot/Toolkit-SecureBootStatus.ps1` 1.0.1: `UEFICA2023Status = Failed` is now
  reported as `ServicingError` (needs attention) even when `UEFICA2023Error` is empty or 0.
  Before, a Failed status with no error code fell through to `NotStarted` and was
  shown as informational, hiding a real servicing failure.

## [1.0.0] - 2026-12-01

### Added
- `console/Toolkit-ScrollbackReplay.ps1`: no-scroll alternate buffer with scrollback
  restore and a full, colored replay of the session output at finish, error or Ctrl+C,
  so the text can be scrolled and copied. Includes a transparent `Write-Host` proxy,
  a crash-safe `TOOLKIT_REPLAY_FILE` copy for the launcher, and `Wait-ToolkitExitKey`
  (ENTER/ESC, stray Ctrl+C ignored, copy tip, paused flag).
- `console/Toolkit-SessionGuards.ps1`: session-only QuickEdit, sleep, VT and taskbar
  progress guards merged from the Event Viewer and Audit Mode tools. QuickEdit is
  restored before the replay so text can be selected immediately.
- `console/Toolkit-TimedChoice.ps1`: `choice.exe` menu prompt that is visible while
  waiting (fixes the `| Out-Host` bug where the prompt only appeared after the keypress).
- `core/Toolkit-SafeHelpers.ps1`: StrictMode-safe property, count, registry, native
  command, admin and interactive-session helpers.
- `io/Toolkit-OutputDir.ps1`: first writable output folder with probe and fallback.
- `logging/Toolkit-Log.ps1`: UTF-8 (no BOM) debug log plus transcript with a
  configurable fallback folder.
- `secureboot/Toolkit-SecureBootStatus.ps1`: one shared, read-only verdict for the
  Windows UEFI CA 2023 servicing state (only "disabled" or a recorded error needs
  attention).
- `launcher/launcher-block.cmd` (LAUNCHER v1): the one shared `.cmd` launcher for every
  tool, built from the Audit Mode launcher plus the Event Viewer fixes. Standard switches
  `/ForcePS5 /NonInteractive /NoWT /NoLog /AllowScroll /?`, tool switches through
  `TOOL_SWITCHES`, unknown-argument warnings, standard exit codes (0 OK or warnings,
  1 error or not admin, 2 blocked or critical, 3+ tool-specific), inline UAC with no temp
  files, correct integrity SIDs, `ProgramW6432` pwsh lookup, guarded Windows Terminal
  handoff, and a crash-safe scroll restore that replays `TOOLKIT_REPLAY_FILE`.
- `launcher/Toolkit-Launcher.template.cmd`: complete working example for new tools.
- `tools/verify-toolkit.mjs`, `tools/sync-launcher.mjs`, `tools/Test-ToolkitLaunchers.ps1`
  and `tools/workflow-template/verify-toolkit.yml`: the PR check each tool repo vendors
  (ASCII/CRLF, launcher block identical to the template, version agreement, forbidden
  patterns, SHA256SUMS, `/?` smoke test and PowerShell 5.1 / 7 parse of every payload).
- `.github/workflows/verify-toolkit.yml` and `toolkit.json`: the same check on this repo,
  including real runs of the template launcher on a Windows runner.
