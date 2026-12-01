# system

Read-only facts about the PC that tools check before they start real work.

| File | Version | In short |
| --- | --- | --- |
| `Toolkit-MemoryCheck.ps1` | 1.0.1 | Warns when free memory is below what the tool needs. Never stops the tool. |
| `Toolkit-OsInfo.ps1` | 1.1.1 | The Windows name, version (for example 25H2), build and update revision, architecture, install date and last boot. Fixes the registry still saying "Windows 10" on Windows 11. |
| `Toolkit-PendingReboot.ps1` | 1.1.0 | Is Windows waiting for a restart from updates, servicing, a rename or a firmware device? Leftover file-rename entries are shown but do not count, because they are often permanent. |
| `Toolkit-PowerSource.ps1` | 1.0.0 | Is the PC on mains power or battery? Long repairs and firmware changes should not run on battery. |
| `Toolkit-UpdateHistory.ps1` | 1.0.1 | One dated list of feature updates, monthly updates, drivers and packages, including failures and uninstalls, so a problem's start date can be matched to the change just before it. |

## Changes

- 1.3.5: OsInfo 1.1.1 reads the native architecture from the registry, so x64 PowerShell 7 on an ARM64 PC reports ARM64.
- 1.3.1: OsInfo 1.1.0, PendingReboot 1.1.0 and UpdateHistory 1.0.1 read the 64-bit registry view from a 32-bit host. MemoryCheck 1.0.1 (comment wording only).
- 1.3.0: UpdateHistory 1.0.0 added (from the Event Viewer tool).
- 1.2.0: OsInfo, PendingReboot and PowerSource added.
- 1.1.0: MemoryCheck added.

Details: [`CHANGELOG.md`](../../CHANGELOG.md).
