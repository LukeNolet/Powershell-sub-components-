# identity

How the PC is joined: Microsoft Entra ID, hybrid, Active Directory or workgroup.

| File | Version | In short |
| --- | --- | --- |
| `Toolkit-Dsregcmd.ps1` | 1.0.0 | Runs `dsregcmd /status` with a 90-second limit and turns its text into fields, a join type and notes about what the run context can and cannot see. Never runs `/leave`, `/join` or `/debug`. |

| Function | What it does |
| --- | --- |
| `Get-ToolkitDsregStatus -Context $ctx` | Ran, ExitCode, RawOutput, Fields, JoinType, RunContext, UserFieldsValid, Notes |
| `ConvertFrom-ToolkitDsregOutput` | `Name : Value` lines into an ordered dictionary, each field also as `<Section>/Name` |
| `Resolve-ToolkitJoinType` | HybridJoined, EntraJoined, OnPremDrsJoined, DomainJoined, Workgroup or Unknown |
| `Get-ToolkitDsregField` | One field from the status, or an empty string |
| `$script:ToolkitDsregFields` | The field names the tool reports on |

`$ctx` comes from `Get-ToolkitExecutionContext` (`core/`). Run as SYSTEM, the user
fields (`AzureAdPrt`, `NgcSet`, `WamDefaultSet`) describe SYSTEM, not the signed-in
user, and `UserFieldsValid` is `$false`.

## Changes

- 1.4.0: Dsregcmd added (from the Intune MDM diagnostic tool).

Details: [`CHANGELOG.md`](../../CHANGELOG.md).
