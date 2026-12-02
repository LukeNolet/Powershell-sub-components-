# system

Read-only facts about the PC that tools check before they start real work.

| File | Version | In short |
| --- | --- | --- |
| `Toolkit-LocalAiStack.ps1` | 1.0.0 | Read-only evidence for a local AI stack (NVIDIA, WSL 2, Docker Desktop, Ollama in a container): `Invoke-ToolkitLocalAiSnapshot` runs `nvidia-smi -q`, `wsl --version` / `--status` / `-l -v`, reads `.wslconfig`, the TDR and `HwSchMode` registry values, `docker info`, `docker ps -a`, opt-in Ollama `docker logs` and the WSL `dmesg`, each with a time limit and one status row (ok, not-installed, not-running, needs-admin, needs-user, timed-out, failed). Also the optional Hyper-V / DxgKrnl channel list and the GPU bugcheck decoder (0x116, 0x117, 0x141, 0x142). Never starts WSL, never uploads, never reads Docker config or environment variables. |
| `Toolkit-MemoryCheck.ps1` | 1.0.1 | Warns when free memory is below what the tool needs. Never stops the tool. |
| `Toolkit-OsInfo.ps1` | 1.1.1 | The Windows name, version (for example 25H2), build and update revision, architecture, install date and last boot. Fixes the registry still saying "Windows 10" on Windows 11. |
| `Toolkit-PendingReboot.ps1` | 1.1.0 | Is Windows waiting for a restart from updates, servicing, a rename or a firmware device? Leftover file-rename entries are shown but do not count, because they are often permanent. |
| `Toolkit-PowerSource.ps1` | 1.0.0 | Is the PC on mains power or battery? Long repairs and firmware changes should not run on battery. |
| `Toolkit-UpdateHistory.ps1` | 1.0.1 | One dated list of feature updates, monthly updates, drivers and packages, including failures and uninstalls, so a problem's start date can be matched to the change just before it. |
| `Toolkit-WindowsEdition.ps1` | 1.0.0 | `Get-ToolkitWindowsEdition`: caption, `EditionId`, SKU, `IsHome`, `EntraJoinSupported` (Home editions cannot join Microsoft Entra ID) and the activation state (`LicenseStatus` from `SoftwareLicensingProduct`). Read-only. |
| `Toolkit-ComponentHealth.ps1` | 1.0.0 | Reads DISM `/CheckHealth` and `sfc /verifyonly` results (`ConvertFrom-ToolkitDismCheckHealth`, `ConvertFrom-ToolkitSfcVerify`), the "cannot repair" lines in `CBS.log` and recent `dism.log` errors (`Get-ToolkitCbsSummary`), and the version and signature of System32 files (`Get-ToolkitFileSignatureInfo`). Parsing only: the tool decides whether DISM or SFC runs at all. |
| `Toolkit-ScheduledTaskState.ps1` | 1.0.0 | `Get-ToolkitScheduledTaskState -TaskPath`: every task under a folder with state, last and next run, last result (and its hex form), the program it runs and whether that program exists, and the account. Nothing is started, changed or removed. |
| `Toolkit-ServiceState.ps1` | 1.0.0 | `Get-ToolkitServiceState -Name -ExpectedRunning`: start mode, state, exit codes, dependencies, trigger-start, and an assessment (Running, Disabled, StoppedButExpectedRunning, StoppedNormal, Stopped, Missing). A stopped manual or trigger-start service is normal. |
| `Toolkit-TimeSync.ps1` | 1.0.0 | `Get-ToolkitTimeSync`: local and UTC time, time source, last sync and status from `w32tm /query /status`. Sign-in and certificate checks fail when the clock is wrong. Never resyncs or changes the time settings. |
| `Toolkit-TestEnvironment.ps1` | 1.0.0 | Is this a virtual test machine or a real PC? `Get-ToolkitTestEnvironment` returns `VM` (the machine reports the Hyper-V guest signature) or `HOST` (anything else, including unreadable). Read-only, no admin, no names read or stored. Header note tells AI agents to run it before testing a script and follow their project's testing rule. |
| `Toolkit-TpmStatus.ps1` | 1.0.0 | `Get-ToolkitTpmStatus`: present, ready, enabled, activated, spec and manufacturer version, from `Win32_Tpm` and `Get-Tpm`. Read-only; the TPM is never cleared or changed. |

## Changes

- 1.11.0: TestEnvironment added (host or virtual test machine check).
- 1.10.0: LocalAiStack added (from the Event Viewer tool).
- 1.7.0: WindowsEdition added (from the Intune MDM diagnostic tool).
- 1.4.0: ComponentHealth, ScheduledTaskState, ServiceState, TimeSync and TpmStatus added (from the Intune MDM diagnostic tool).
- 1.3.5: OsInfo 1.1.1 reads the native architecture from the registry, so x64 PowerShell 7 on an ARM64 PC reports ARM64.
- 1.3.1: OsInfo 1.1.0, PendingReboot 1.1.0 and UpdateHistory 1.0.1 read the 64-bit registry view from a 32-bit host. MemoryCheck 1.0.1 (comment wording only).
- 1.3.0: UpdateHistory 1.0.0 added (from the Event Viewer tool).
- 1.2.0: OsInfo, PendingReboot and PowerSource added.
- 1.1.0: MemoryCheck added.

Details: [`CHANGELOG.md`](../../CHANGELOG.md).
