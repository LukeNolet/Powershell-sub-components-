# identity

How the PC is joined (Microsoft Entra ID, hybrid, Active Directory or workgroup) and how healthy an Active Directory membership is.

| File | Version | In short |
| --- | --- | --- |
| `Toolkit-Dsregcmd.ps1` | 1.0.0 | Runs `dsregcmd /status` with a 90-second limit and turns its text into fields, a join type and notes about what the run context can and cannot see. Never runs `/leave`, `/join` or `/debug`. |
| `Toolkit-EntraJoinState.ps1` | 1.0.0 | Decides the device profile (EntraJoined, Hybrid, Domain or Workgroup) from more than `dsregcmd`: an MDM enrollment, the Configuration Manager client and the domain membership, and says why. Also reads the Entra join registry (tenant, MDM URLs, hybrid SCP cache) and the current user's registered work accounts. Added in 1.5.0. |
| `Toolkit-DomainHealth.ps1` | 1.0.0 | Active Directory member health with read-only commands only: DC locator through DNS SRV records and `nltest`, site, the AD ports to the DC, SYSVOL and NETLOGON, secure channel, time offset to the DC, computer Group Policy result, user and computer Kerberos tickets, and the Group Policy operational log. Never resets the secure channel, resyncs the clock, purges tickets or rejoins the domain. Added in 1.5.0. |

| Function | What it does |
| --- | --- |
| `Get-ToolkitDsregStatus -Context $ctx` | Ran, ExitCode, RawOutput, Fields, JoinType, RunContext, UserFieldsValid, Notes |
| `ConvertFrom-ToolkitDsregOutput` | `Name : Value` lines into an ordered dictionary, each field also as `<Section>/Name` |
| `Resolve-ToolkitJoinType` | HybridJoined, EntraJoined, OnPremDrsJoined, DomainJoined, Workgroup or Unknown |
| `Get-ToolkitDsregField` | One field from the status, or an empty string |
| `$script:ToolkitDsregFields` | The field names the tool reports on |

| `Get-ToolkitDeviceJoinProfile -Entra $dsr -Inventory $inv` | Profile EntraJoined / Hybrid / Domain / Workgroup, Description, Reasons, MdmEnrolled, ConfigMgrClient |
| `Get-ToolkitJoinProfileFamily` | `Domain` for Hybrid and Domain, `Intune` otherwise (which rule set a tool runs) |
| `$script:ToolkitJoinProfiles` | Profile names and the one-line descriptions a start menu shows |
| `Get-ToolkitEntraJoinRegistry` | CloudDomainJoin JoinInfo and TenantInfo (with MDM URLs), the hybrid SCP cache, DeniedKeys |
| `Get-ToolkitWorkAccounts` | Work or school accounts the current user registered (Workplace Join). Run as the user, not SYSTEM |
| `Get-ToolkitDomainHealth -Inventory -Entra -OutputDir -IsAdmin` | DcName, DcReachable, Site, DcLocatorDns, DcSrvTargets, DcPorts, BlockedDcPorts, SysvolReachable, NetlogonReachable, SecureChannel, TimeOffsetSeconds, KerberosTickets, MachineKerberosTickets (admin only), hybrid join facts, Commands, Errors |
| `Get-ToolkitGroupPolicyHealth` | Errors and warnings in `Microsoft-Windows-GroupPolicy/Operational`, the last error and the last completed policy processing |

`BlockedDcPorts` leaves out 53 (DNS may be served by another server) and 3268 (only some
domain controllers are Global Catalogs), so it lists only ports every DC should answer.

`$ctx` comes from `Get-ToolkitExecutionContext` (`core/`). Run as SYSTEM, the user
fields (`AzureAdPrt`, `NgcSet`, `WamDefaultSet`) describe SYSTEM, not the signed-in
user, and `UserFieldsValid` is `$false`.

## Changes

- 1.5.0: EntraJoinState and DomainHealth added (from the Intune MDM diagnostic tool).
- 1.4.0: Dsregcmd added (from the Intune MDM diagnostic tool).

Details: [`CHANGELOG.md`](../../CHANGELOG.md).
