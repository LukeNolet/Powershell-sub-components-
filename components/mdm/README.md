# mdm

Read-only state of Windows MDM management: the policies that arrived, the apps and
scripts Intune deployed, co-management with Configuration Manager, and the MDM WMI
bridge. Added in 1.5.0 from the Intune MDM diagnostic tool, kept free of any Intune
classification logic so the Event Viewer tool or an all-in-one script can include them
unchanged.

| File | Version | Functions | In short |
| --- | --- | --- | --- |
| `Toolkit-MdmPolicyState.ps1` | 1.0.0 | `Get-ToolkitMdmPolicyState` | Policy areas and setting counts under `PolicyManager\current\device`, the number of policy providers, `MDMWinsOverGP`, and the MDM Group Policy keys (`AutoEnrollMDM`, `UseAADCredentialType`, `DisableRegistration`, which is the "Disable MDM Enrollment" policy). |
| `Toolkit-IntuneAppState.ps1` | 1.0.0 | `Get-ToolkitIntuneExtensionState -OutputDir -CopyLogs`, `Get-ToolkitMsiLobState` | Intune Management Extension: installed or not, Win32 app enforcement state and error codes (named with `core/Toolkit-HResult.ps1`), PowerShell script results, the log files and their recent error lines; with `-CopyLogs` the logs are copied to the output folder. MSI line-of-business apps from the EnterpriseDesktopAppManagement CSP with `Status` and `LastError`. |
| `Toolkit-CoManagement.ps1` | 1.0.0 | `Get-ToolkitCoManagementState` | Configuration Manager client installed, `CcmExec` service state, client version and assigned site code (`root\ccm`), and whether `CoManagementHandler.log` exists. |
| `Toolkit-MdmWmiBridge.ps1` | 1.0.0 | `Get-ToolkitMdmWmiBridge` | DevDetail, DevInfo, DeviceStatus and DMClient instances from `root\cimv2\mdm\dmmap`. Windows answers only to SYSTEM, so run it through `Invoke-ToolkitCollectionStep -Requires System`. The hardware hash and instance IDs are left out. |

Each function counts registry keys it could not open (`DeniedKeys`) instead of hiding
them, so the caller can mark its collection step Partial and say how to get the rest.

## Changes

- 1.5.0: folder added with MdmPolicyState, IntuneAppState, CoManagement and MdmWmiBridge (from the Intune MDM diagnostic tool).

Details: [`CHANGELOG.md`](../../CHANGELOG.md).
