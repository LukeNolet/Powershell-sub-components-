# io

`Toolkit-OutputDir.ps1` (1.0.1): `Resolve-ToolkitWritableDir` picks the first folder the
tool can really write to (the preferred folder, normally next to the script, then
`%TEMP%`, then `%PUBLIC%\Documents`). It proves each one with a small test file and says
on screen when it had to use a fallback, for example when the script runs from a
read-only USB stick or a protected folder.

## Added in 1.4.0

| File | Version | Functions | In short |
| --- | --- | --- | --- |
| `Toolkit-Sanitize.ps1` | 1.0.0 | `New-ToolkitSanitizer`, `ConvertTo-ToolkitSanitizedText`, `Get-ToolkitSanitizerToken`, `Export-ToolkitSanitizedCopy` | Replaces identifying values with stable tokens before a report is shared: e-mail addresses and UPNs, known literals (computer name, serial, domain), domain SIDs, GUIDs, 40-hex thumbprints, IPv4 and IPv6 addresses and user profile folder names. One value always gets the same token (`<USER-1>`, `<GUID-3>`). Well-known SIDs, `0.0.0.0`, loopback, times and error codes are kept. The token map is never written to disk. `Export-ToolkitSanitizedCopy` writes sanitized copies of a folder's text files plus `README_SANITIZED.txt`; binary files are left out. |
| `Toolkit-EvidenceFolder.ps1` | 1.0.0 | `Set-ToolkitAdminOnlyAcl`, `New-ToolkitZipFromFolder` | Locks the tool's own output folder to Administrators and SYSTEM (inheritance off) and ZIPs a folder. For reports that hold tenant, device or user identifiers. Only the folder passed in is changed. |

## Changes

- 1.4.0: Sanitize and EvidenceFolder added (from the Intune MDM diagnostic tool).
- 1.0.1 (1.3.5): a drive root stays `E:\` instead of `E:` when the tool runs from the root of a USB drive.
- 1.0.0: first version, from the Event Viewer tool. Details: [`CHANGELOG.md`](../../CHANGELOG.md).
