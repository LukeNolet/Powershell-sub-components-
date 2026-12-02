# PowerShell sub-components for Windows 10 and 11 tools

Shared PowerShell and batch building blocks used by six Windows maintenance scripts:
[Event Viewer Diagnostic](https://github.com/LukeNolet/Windows11-EventViewer-Diagnostic),
[Secure Boot 2023 Audit and Enroll](https://github.com/LukeNolet/Windows11-SecureBoot2023-Audit-Enroll),
[Audit Mode and Sysprep](https://github.com/LukeNolet/Windows11-AuditMode-Sysprep),
[System Repair Toolkit](https://github.com/LukeNolet/Windows-11-System-Repair-Toolkit),
[DiskCheck](https://github.com/LukeNolet/DiskCheck) and
[Intune MDM Diagnostic](https://github.com/LukeNolet/Windows11-Intune-MDM-Diagnostic).

It holds one tested copy of the pieces every tool needs: an elevating `.cmd` launcher
that hands over to PowerShell 7 or Windows PowerShell 5.1, console guards, a scrollback
replay, a running indicator that replaces `Write-Progress`, typed confirmations for
risky steps, a free-memory check, logging, and read-only checks for the Windows build,
pending restarts, power source, BitLocker and Secure Boot certificates. Since 1.4.0 it
also holds the diagnostic building blocks a new tool would otherwise rewrite: commands
with a time limit, Windows error-code names, registry reads that say why a key is
empty, `dsregcmd /status` parsing, service, scheduled task, Store app, TPM, time and
component store state, network reachability tests, event recency labels, read-only
Microsoft Graph requests, and report sanitizing and evidence packaging. Since 1.8.0 an
elevated or SYSTEM tool can also run a chosen command as the signed-in user, not
elevated, and get its output back. Everything runs
on Windows PowerShell 5.1 (32-bit and 64-bit) and PowerShell 7, and is checked on every
pull request on GitHub's Windows runners.

Which tool helper maps to which
component: [`docs/UNIFORMITY.md`](docs/UNIFORMITY.md). How tools are split into shared
components, tool modules and launchers, so a later host (Event Viewer running the Intune
diagnostics) or an all-in-one script can reuse them, the per-tool audit, fit warnings
and the recommended components that are not built yet:
[`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md).

## Rules for every component

- Windows PowerShell 5.1 **and** PowerShell 7.x, `Set-StrictMode -Version 2.0` safe.
- Pure 7-bit ASCII, CRLF line endings (enforced by `.gitattributes`).
- No registry or power-plan changes unless the component says so in its header.
  Session guards restore everything they change.
- Every file starts with a header: `Component`, `Version` (SemVer), `Requires`,
  `Depends on`, `Purpose` and, where code came from a tool, `Source`.
- Functions use the `Toolkit` noun prefix (`Get-ToolkitSafeProperty`) so they never
  clash with a tool's own functions.
- Tools ship as standalone scripts, so components are **copied verbatim** into each tool:
  the file goes under the tool's `components/shared/`, and `node tools/sync-components.mjs`
  embeds it into the `.cmd` payload between `# >>> COMPONENT <path>` and
  `# <<< COMPONENT <path>` lines. Do not
  edit a copied function inside a tool: change it here, bump the component version,
  then copy it again. In each tool's pull request checks, `sync-components.mjs --check`
  compares the embedded copies with the tool's files and `check-shared-drift.mjs` compares
  those files with this repository's `main` branch.

## Catalogue

Each folder has its own README with a plain explanation: [`components/`](components/README.md).

| Component | Version | Functions | Depends on |
| --- | --- | --- | --- |
| `apps/Toolkit-AppxState.ps1` | 1.0.0 | `Get-ToolkitAppxPackageState` | BoundedCommand |
| `cloud/Toolkit-GraphRequest.ps1` | 1.0.0 | `Invoke-ToolkitGraphGet`, `Get-ToolkitGraphErrorInfo` | SafeHelpers; `Microsoft.Graph.Authentication` at run time |
| `console/Toolkit-Activity.ps1` | 1.1.0 | `Start-ToolkitActivity`, `Set-ToolkitActivityStep`, `Write-ToolkitActivityStatus`, `Clear-ToolkitActivityStatus`, `Set-ToolkitActivityWaiting`, `Invoke-ToolkitProcessWithActivity`, `Stop-ToolkitActivity`, `Format-ToolkitDuration` | SessionGuards (optional, taskbar) |
| `console/Toolkit-Confirm.ps1` | 1.0.1 | `Read-ToolkitTypedConfirmation` | Activity (optional) |
| `console/Toolkit-ScrollbackReplay.ps1` | 1.1.1 | `Enter-ToolkitAltBuffer`, `Exit-ToolkitAltBuffer`, `Wait-ToolkitExitKey`, `Write-Host` proxy | none |
| `console/Toolkit-SessionGuards.ps1` | 1.0.1 | `Enter-ToolkitSessionGuards`, `Exit-ToolkitSessionGuards`, `Set-ToolkitTaskbarProgress` | ScrollbackReplay |
| `console/Toolkit-TimedChoice.ps1` | 1.1.0 | `Read-ToolkitTimedChoice` | SafeHelpers, Activity (optional) |
| `core/Toolkit-SafeHelpers.ps1` | 1.2.0 | `Get-ToolkitSafeProperty`, `Get-ToolkitItemCount`, `Invoke-ToolkitNativeCommand`, `Test-ToolkitAdministrator`, `Test-ToolkitInteractiveSession`, `Get-ToolkitRegValue`, `Get-ToolkitRegistryItem`, `Test-ToolkitRegistryKey` | none |
| `core/Toolkit-DependencyCheck.ps1` | 1.3.0 | `Test-ToolkitDependencies`, `Get-ToolkitPowerShell7Status`, `Write-ToolkitDependencyReport` | none |
| `core/Toolkit-BoundedCommand.ps1` | 1.1.0 | `Invoke-ToolkitBoundedCommand` | none |
| `core/Toolkit-CollectionStep.ps1` | 1.0.0 | `Invoke-ToolkitCollectionStep`, `New-ToolkitCoverage`, `Get-ToolkitRightsCheck`, `Add-ToolkitCoverageNote`, `Get-ToolkitCoverageSummary`, `Format-ToolkitCoverageText` | none (takes an ExecutionContext object) |
| `core/Toolkit-ExecutionContext.ps1` | 1.0.0 | `Get-ToolkitExecutionContext` | SafeHelpers, BoundedCommand |
| `core/Toolkit-RunAsUser.ps1` | 1.0.0 | `Get-ToolkitSignedInUser`, `Invoke-ToolkitAsSignedInUser`, `Invoke-ToolkitCommandInContext`, `ConvertTo-ToolkitCmdWrappedCommandLine`, `ConvertFrom-ToolkitCapturedBytes` | BoundedCommand (only for `-Method Direct` and `-RunAs Current`) |
| `core/Toolkit-HResult.ps1` | 1.0.0 | `ConvertTo-ToolkitHResult`, `Get-ToolkitHResultsFromText`, `Get-ToolkitHResultInfo`, `Format-ToolkitHResultList` | none |
| `core/Toolkit-RegistrySnapshot.ps1` | 1.0.0 | `Get-ToolkitRegistrySnapshot` | RegistryTree |
| `core/Toolkit-RegistryTree.ps1` | 1.0.0 | `Get-ToolkitRegistryKeyState`, `Get-ToolkitRegistryTree`, `Open-ToolkitRegistryKeyChecked`, `Get-ToolkitDictValue`, `Test-ToolkitGuid`, `ConvertTo-ToolkitGuidKey` | SafeHelpers |
| `events/Toolkit-EventRecency.ps1` | 1.0.0 | `Get-ToolkitRecencyStatus`, `Test-ToolkitCurrentStatus`, `Get-ToolkitEventSignatures`, `Get-ToolkitEventChannelList` | none |
| `identity/Toolkit-Dsregcmd.ps1` | 1.0.0 | `Get-ToolkitDsregStatus`, `ConvertFrom-ToolkitDsregOutput`, `Resolve-ToolkitJoinType`, `Get-ToolkitDsregField` | BoundedCommand, RegistryTree, ExecutionContext |
| `identity/Toolkit-DomainHealth.ps1` | 1.0.0 | `Get-ToolkitDomainHealth`, `Get-ToolkitGroupPolicyHealth` | BoundedCommand, Dsregcmd, EndpointTest |
| `identity/Toolkit-EntraJoinState.ps1` | 1.0.0 | `Get-ToolkitDeviceJoinProfile`, `Get-ToolkitJoinProfileFamily`, `Get-ToolkitEntraJoinRegistry`, `Get-ToolkitWorkAccounts`, `$script:ToolkitJoinProfiles` | SafeHelpers, RegistryTree, RegistrySnapshot, Dsregcmd |
| `io/Toolkit-EvidenceFolder.ps1` | 1.0.0 | `Set-ToolkitAdminOnlyAcl`, `New-ToolkitZipFromFolder` | none |
| `io/Toolkit-OutputDir.ps1` | 1.0.1 | `Resolve-ToolkitWritableDir` | none |
| `io/Toolkit-Sanitize.ps1` | 1.0.0 | `New-ToolkitSanitizer`, `ConvertTo-ToolkitSanitizedText`, `Get-ToolkitSanitizerToken`, `Export-ToolkitSanitizedCopy` | none |
| `logging/Toolkit-Log.ps1` | 1.2.0 | `Initialize-ToolkitLog`, `Write-ToolkitLog`, `Write-ToolkitDebugOnly`, `Write-ToolkitTrace`, `Write-ToolkitError`, `Get-ToolkitLogPath`, `Stop-ToolkitLog` | none |
| `mdm/Toolkit-CoManagement.ps1` | 1.0.0 | `Get-ToolkitCoManagementState` | SafeHelpers, ServiceState |
| `mdm/Toolkit-IntuneAppState.ps1` | 1.0.0 | `Get-ToolkitIntuneExtensionState`, `Get-ToolkitMsiLobState` | SafeHelpers, HResult, RegistryTree, RegistrySnapshot |
| `mdm/Toolkit-MdmPolicyState.ps1` | 1.0.0 | `Get-ToolkitMdmPolicyState` | RegistryTree |
| `mdm/Toolkit-MdmWmiBridge.ps1` | 1.0.0 | `Get-ToolkitMdmWmiBridge` | none (needs SYSTEM at run time) |
| `network/Toolkit-EndpointTest.ps1` | 1.0.0 | `Test-ToolkitTcpPort`, `Test-ToolkitTlsHandshake`, `Test-ToolkitHttpReachability`, `Get-ToolkitProxyConfiguration` | BoundedCommand, RegistryTree |
| `secureboot/Toolkit-SecureBootStatus.ps1` | 1.0.1 | `Get-ToolkitSecureBootState` | none |
| `security/Toolkit-BitLockerStatus.ps1` | 1.1.1 | `Get-ToolkitBitLockerState`, `Resolve-ToolkitBitLockerProtection` | none |
| `security/Toolkit-CertificateKey.ps1` | 1.0.0 | `Test-ToolkitPrivateKeyAccess` | none |
| `security/Toolkit-DefenderFirewall.ps1` | 1.0.0 | `Get-ToolkitDefenderFirewallState` | SafeHelpers |
| `security/Toolkit-LocalAdmins.ps1` | 1.0.0 | `Get-ToolkitLocalAdministrators` | none |
| `system/Toolkit-ComponentHealth.ps1` | 1.0.0 | `ConvertFrom-ToolkitDismCheckHealth`, `ConvertFrom-ToolkitSfcVerify`, `Get-ToolkitCbsSummary`, `Get-ToolkitFileSignatureInfo` | none |
| `system/Toolkit-LocalAiStack.ps1` | 1.0.0 | `Invoke-ToolkitLocalAiSnapshot`, `Test-ToolkitLocalAiPresence`, `Get-ToolkitLocalAiEventChannels`, `Get-ToolkitLocalAiProviderNames`, `Get-ToolkitGpuBugcheckInfo`, `Format-ToolkitLocalAiText` | SafeHelpers, BoundedCommand |
| `system/Toolkit-MemoryCheck.ps1` | 1.0.1 | `Get-ToolkitMemoryStatus`, `Test-ToolkitFreeMemory` | none |
| `system/Toolkit-OsInfo.ps1` | 1.1.1 | `Get-ToolkitOsInfo` | SafeHelpers |
| `system/Toolkit-PendingReboot.ps1` | 1.1.0 | `Get-ToolkitPendingReboot` | SafeHelpers |
| `system/Toolkit-PowerSource.ps1` | 1.0.0 | `Get-ToolkitPowerSource` | none |
| `system/Toolkit-ScheduledTaskState.ps1` | 1.0.0 | `Get-ToolkitScheduledTaskState` | SafeHelpers, HResult |
| `system/Toolkit-ServiceState.ps1` | 1.0.0 | `Get-ToolkitServiceState` | BoundedCommand |
| `system/Toolkit-TimeSync.ps1` | 1.0.0 | `Get-ToolkitTimeSync` | BoundedCommand |
| `system/Toolkit-TestEnvironment.ps1` | 1.0.0 | `Get-ToolkitTestEnvironment` | none |
| `system/Toolkit-TpmStatus.ps1` | 1.0.0 | `Get-ToolkitTpmStatus` | SafeHelpers |
| `system/Toolkit-UpdateHistory.ps1` | 1.0.1 | `Get-ToolkitUpdateTimeline`, `Get-ToolkitUpdateKind` | SafeHelpers |
| `system/Toolkit-WindowsEdition.ps1` | 1.0.0 | `Get-ToolkitWindowsEdition` | SafeHelpers |

The `.cmd` launcher template (admin check, UAC, Windows Terminal handoff, payload
loader, crash-safe scroll restore) and the verify tooling live in `launcher/` and
`tools/`.

## Read-only system checks

<details>
<summary>Read-only system checks (click to expand)</summary>

```powershell
$os  = Get-ToolkitOsInfo            # ProductName (Windows 11 corrected), DisplayVersion, Build, Ubr,
                                    # FullBuild, Architecture, InstallDate, LastBoot, Summary
$rb  = Get-ToolkitPendingReboot -IncludeFirmware
                                    # RebootPending, Reasons[], FirmwarePending,
                                    # PendingFileRenameCount (informational), ActiveServicing[]
$pwr = Get-ToolkitPowerSource       # State OnAc | OnBattery | NoBattery | Unknown, ChargePercent
$bl  = Get-ToolkitBitLockerState -MountPoint C:
                                    # Protection On | Off | Suspended | Unknown, ConversionStatus,
                                    # SuspendCount, KeyProtectors[], HasRecoveryPassword, HasPreBootPin,
                                    # RequiresBootInput (PIN, startup key or passphrase)

$tl  = Get-ToolkitUpdateTimeline -Since (Get-Date).AddDays(-30)
                                    # CurrentOs, FeatureHistory[], Updates[], Drivers[],
                                    # LastQuality, LastFeature, FailedInWindow[], Uninstalls[]
```

None of these change anything. `PendingFileRenameOperations` alone does not count as a
pending restart, because many installers leave entries there permanently.
`Get-ToolkitBitLockerState` needs Administrator for full detail and never parses
`manage-bde` text, which is translated on non-English Windows. `Get-ToolkitUpdateTimeline`
dates come from Windows Update history (treated as UTC and converted to local time), the hotfix list,
the Setup and System event logs and the `HKLM\SYSTEM\Setup\Source OS` keys that Windows
writes at each feature update.

</details>

## Diagnostic building blocks (1.4.0)

<details>
<summary>Diagnostic building blocks (1.4.0) (click to expand)</summary>

Written for the Intune MDM diagnostic tool and moved here so the next diagnostic tool
starts from them instead of copying code. All read-only except `Set-ToolkitAdminOnlyAcl`,
which changes only the ACL of the folder it is given (the tool's own output folder).

```powershell
$r   = Invoke-ToolkitBoundedCommand -FilePath 'nltest.exe' -Arguments @('/dsgetdc:contoso.example') -TimeoutSeconds 60
                                    # ExitCode, Output[], ErrorText, TimedOut (program stopped), DurationSeconds
$hex = ConvertTo-ToolkitHResult -2145910748              # '0x80180024'
$why = Get-ToolkitHResultInfo $hex                       # Name MENROLL_E_PROV_SSLCERTNOTFOUND, Meaning, Area
$key = Get-ToolkitRegistryKeyState -Path 'HKLM:\SOFTWARE\Microsoft\Enrollments'
                                    # Status Present | Empty | MissingKey | AccessDenied | Error
$ctx = Get-ToolkitExecutionContext  # ContextKind SYSTEM | ElevatedUser | StandardUser, signed-in user
$dsr = Get-ToolkitDsregStatus -Context $ctx
                                    # Fields, JoinType HybridJoined | EntraJoined | DomainJoined | Workgroup, Notes
$svc = Get-ToolkitServiceState -Name 'DmEnrollmentSvc'   # Assessment Running | StoppedNormal | Disabled | Missing ...
$tsk = Get-ToolkitScheduledTaskState -TaskPath '\Microsoft\Windows\EnterpriseMgmt\*'
$app = Get-ToolkitAppxPackageState -Name 'Microsoft.CompanyPortal' -AllUsers $true
$tls = Test-ToolkitTlsHandshake -HostName 'enrollment.manage.microsoft.com'
$sig = Get-ToolkitEventSignatures -Rows $rows             # Status ONGOING | RECENT | QUIET | HISTORICAL | NEW
$san = New-ToolkitSanitizer -Literals @($env:COMPUTERNAME)
Export-ToolkitSanitizedCopy -SourceDir $runDir -DestDir ($runDir + '_Sanitized') -Sanitizer $san

# Run a step only where the session has the rights; record what was not collected (1.7.0)
$cov = New-ToolkitCoverage
$ime = Invoke-ToolkitCollectionStep -Coverage $cov -Name 'IME registry' -Requires AdminForFull -Context $ctx -ScriptBlock { Get-ToolkitRegistryTree -Path 'HKLM:\SOFTWARE\Microsoft\IntuneManagementExtension' }
$wmi = Invoke-ToolkitCollectionStep -Coverage $cov -Name 'MDM WMI bridge' -Requires System -Context $ctx -ScriptBlock { Get-CimInstance -Namespace 'root\cimv2\mdm\dmmap' -ClassName MDM_DevDetail_Ext01 }
Format-ToolkitCoverageText -Coverage $cov   # Collected / Partial / Skipped / AccessDenied / Failed, and how to get the rest
```

</details>

## Device profile, domain and MDM inventory (1.7.0)

<details>
<summary>Device profile, domain and MDM inventory (1.7.0) (click to expand)</summary>

Nine more read-only components from the Intune MDM diagnostic tool 1.1.0. Each one is
self-contained (only the `Depends on` components above), so the Event Viewer tool or a
future all-in-one script can include them unchanged and get the same device profile,
domain health and MDM inventory. Wrap each call in `Invoke-ToolkitCollectionStep` so a
session without the rights skips it or marks it Partial instead of failing.

```powershell
$prof = Get-ToolkitDeviceJoinProfile -Entra $dsr -Inventory $inv
                                    # Profile EntraJoined | Hybrid | Domain | Workgroup, Reasons
$fam  = Get-ToolkitJoinProfileFamily $prof.Profile         # Domain (Hybrid, Domain) or Intune
$dom  = Get-ToolkitDomainHealth -Inventory $inv -Entra $dsr -OutputDir $runDir -IsAdmin $ctx.IsAdmin
                                    # DcLocatorDns, BlockedDcPorts, SysvolReachable, SecureChannel, TimeOffsetSeconds
$gp   = Get-ToolkitGroupPolicyHealth                       # GroupPolicy/Operational errors, last completed processing
$ed   = Get-ToolkitWindowsEdition                          # EditionId, IsHome, EntraJoinSupported, LicenseStatus
$pol  = Get-ToolkitMdmPolicyState                          # PolicyManager areas, MDMWinsOverGP, DisableRegistration
$ime  = Get-ToolkitIntuneExtensionState -OutputDir $runDir -CopyLogs $false
                                    # Win32 app and script results with named error codes
$lob  = Get-ToolkitMsiLobState                             # MSI LOB apps: Status, LastError
$cm   = Get-ToolkitCoManagementState                       # ConfigMgr client, site code, CoManagementHandler.log
$wmi  = Invoke-ToolkitCollectionStep -Coverage $cov -Name 'MDM WMI bridge' -Requires System -Context $ctx -ScriptBlock { Get-ToolkitMdmWmiBridge }
$sec  = Get-ToolkitDefenderFirewallState                   # Defender mode, real-time, tamper, signature age; firewall profiles
$wa   = Invoke-ToolkitCollectionStep -Coverage $cov -Name 'Work accounts' -Requires User -Context $ctx -ScriptBlock { Get-ToolkitWorkAccounts }
$snap = Get-ToolkitRegistrySnapshot -Path 'HKLM:\SOFTWARE\Microsoft\PolicyManager\current\device' -MaxDepth 2
                                    # Present, Rows (KeyPath, ValueName, ValueData), DeniedKeys
```

Each folder README explains its functions: [`core/`](components/core/README.md),
[`identity/`](components/identity/README.md), [`events/`](components/events/README.md),
[`network/`](components/network/README.md), [`cloud/`](components/cloud/README.md),
[`apps/`](components/apps/README.md), [`io/`](components/io/README.md),
[`security/`](components/security/README.md), [`system/`](components/system/README.md),
[`mdm/`](components/mdm/README.md).

</details>

## Run a command as the signed-in user, not elevated (1.8.0)

<details>
<summary>Run a command as the signed-in user, not elevated (1.8.0) (click to expand)</summary>

Tools run elevated or as SYSTEM, but some answers only exist in the signed-in user's
own, non-elevated context: the user half of `dsregcmd /status` (`AzureAdPrt`,
`WorkplaceJoined`, NGC/Hello state), WAM and token state, `HKCU`, the user certificate
store and per-user Store apps. An elevated session sees the administrator's view, and
SYSTEM (Intune, ScreenConnect, PsExec `-s`) sees no user at all.
`core/Toolkit-RunAsUser.ps1` runs **one chosen command** as that user and hands back
its output and exit code. It is opt-in per command: everything else keeps running
elevated as before.

Why a new component instead of extending one: no existing component starts a process
under another token, and keeping it separate means tools that never need the user
context do not carry the native helper.

```powershell
$who = Get-ToolkitSignedInUser      # Found, Account (DOMAIN\user or AzureAD\user), Sid, SessionId,
                                    # State Active | Disconnected, IsConsole, Disconnected,
                                    # Sessions[], Reason
$r = Invoke-ToolkitAsSignedInUser -FilePath 'dsregcmd.exe' -Arguments '/status' -TimeoutSeconds 60
                                    # Status Completed | TimedOut | NoSignedInUser | Unavailable |
                                    #        Failed | Refused
                                    # Ran, Method, MethodsTried[], Command, User, UserSid, SessionId,
                                    # TokenElevated, ExitCode, Output[], ErrorText, TimedOut,
                                    # DurationSeconds, Reason, CleanupComplete
$c = Invoke-ToolkitAsSignedInUser -ScriptText 'Get-ChildItem Cert:\CurrentUser\My | Select-Object Subject, NotAfter | ConvertTo-Json'
$x = Invoke-ToolkitCommandInContext -FilePath 'whoami.exe' -Arguments '/upn' -RunAs SignedInUser   # or -RunAs Current
```

`Invoke-ToolkitCommandInContext` is the opt-in switch: a tool keeps one list of commands
and sets `-RunAs SignedInUser` only on the ones that must not run as admin. `-RunAs
Current` runs the command through `Invoke-ToolkitBoundedCommand` and returns the same
fields, so the caller reads the result the same way either way.

**With `Toolkit-CollectionStep`**: a step that needs the user's context (`Requires 'User'`
or `'UserForFull'`) is skipped when the tool runs as SYSTEM. Put the user-context
command inside the step's script block with `Invoke-ToolkitCommandInContext -RunAs
SignedInUser`, and the step can still collect it from SYSTEM (or from an elevated
session) and only reports `NoSignedInUser` in its reason when nobody is signed in.

**How it picks a method** (`-Method Auto`, the default; any one can be forced):

| Caller | First choice | Fallback |
| --- | --- | --- |
| SYSTEM (Intune, ScreenConnect, PsExec `-s`) | `UserToken`: `WTSQueryUserToken` for the user's session, then `CreateProcessAsUserW` with no window | `ScheduledTask` |
| Elevated administrator at the desk (also over-the-shoulder elevation) | `ShellToken`: the token of Explorer on this desktop (`GetShellWindow`), then `CreateProcessWithTokenW`, hidden | `ScheduledTask` |
| Not elevated | `Direct`: runs it with `Invoke-ToolkitBoundedCommand`, it is already the right context | none |

`ScheduledTask` registers a one-off task with no trigger, `LogonType InteractiveToken`
and `RunLevel LeastPrivilege` (Task Scheduler COM API, so it works the same in 5.1, 7 and
32-bit PowerShell), runs it, waits and deletes it. A console window can flash on the
user's screen with this method, so `-NoScheduledTaskFallback` turns it off.
`MethodsTried` records every method and why it failed, for example
`ShellToken: failed, no Explorer shell on this desktop`.

**Parameters**: `-FilePath` and `-Arguments`, or `-ScriptText` (Windows PowerShell 5.1
code; the script is written to a file the user can only read and is run through
`[ScriptBlock]::Create`, so the execution policy does not block it, and its output is
UTF-8); `-TimeoutSeconds` 1 to 3600 (default 60); `-Method`; `-NoScheduledTaskFallback`;
`-RequireNonElevated`; `-SessionId` to pick a session; `-WorkingDirectory` (default
System32); `-WorkRoot` for the temp folder (default the caller's temp folder).

**What it guarantees**

- **Time limit**: the command runs in a job object that stops the whole process tree at
  the limit (`Status TimedOut`, partial output kept). For `ScheduledTask` the task is
  stopped. When the job cannot be assigned, `Reason` says only `cmd.exe` was stopped.
- **Output and exit code**: stdout as `Output[]`, stderr as `ErrorText`, and the real
  exit code. Output is decoded as UTF-16, UTF-8 or the OEM code page, whichever it is.
- **No user signed in**: `Status NoSignedInUser` with a plain reason (for example a
  remote session to a machine at the sign-in screen); nothing is started and nothing
  throws. A disconnected session is used but noted in `Reason`.
- **Not elevated**: `TokenElevated` reports whether the user's own token is elevated
  (UAC off, or the built-in Administrator is signed in). The command still runs and
  `Reason` says so; with `-RequireNonElevated` the output is discarded and `Status` is
  `Refused`. `ScheduledTask` cannot read the token, so `TokenElevated` is empty there.
- **Clean temp files**: output goes through `cmd.exe /d /s /c` redirection into two
  pre-created files in a fresh `TkRunAsUser-<guid>` folder. Only the caller, SYSTEM and
  Administrators have full access; the user may only write those two files and read the
  script file. The files and folder are deleted afterwards without a recursive delete;
  `CleanupComplete` is `$false` if anything was left, and so is a scheduled task that
  could not be deleted.
- **32-bit PowerShell**: starts the 64-bit `cmd.exe` through `Sysnative`, so
  `dsregcmd.exe` and other 64-bit-only tools are found.
- **Constrained Language Mode**: returns `Unavailable` (the native helper needs
  `Add-Type`).

**Limits**: an argument containing `"`, `%` or a line break is refused (`cmd.exe`
cannot pass it safely); the command line must fit `cmd.exe` (8191 characters) and, for
`ShellToken`, `CreateProcessWithTokenW` (1024 characters, otherwise `ShellToken` is
skipped and the fallback is used). Intended for read-only commands: this component does
not ask for a typed confirmation.

**Methods considered and not used**: `runas /trustlevel` only restricts the caller's
own token, so from SYSTEM it can never become the signed-in user. Starting a child with
Explorer as its parent (`PROC_THREAD_ATTRIBUTE_PARENT_PROCESS`) does inherit Explorer's
token, but security software flags parent-process spoofing.

</details>

## Running indicator and progress (no Write-Progress)

<details>
<summary>Running indicator and progress (no Write-Progress) (click to expand)</summary>

`console/Toolkit-Activity.ps1` replaces `Write-Progress`. It gives four signals that
the tool is alive and how far it has got:

1. A timestamped step line, `[06:14:02] Step 3 of 7: DISM ScanHealth`, written with
   `Write-Host` so it is logged and replayed.
2. A live status line redrawn in place: spinner, step, label, percent when known and
   elapsed time. It is transient and never logged.
3. A heartbeat in the window title, updated every second from a background runspace:
   `[/ RUNNING 03:12 3/7 42%] Tool - Label`. It keeps moving while the script waits
   on a long cmdlet or program. It shows `WAITING FOR INPUT` during prompts.
4. Windows Terminal tab and taskbar progress: the percent when known, a busy
   indicator when not, and the yellow warning state while waiting for input.

```powershell
Start-ToolkitActivity -Name 'System Repair' -TotalSteps 4
Set-ToolkitActivityStep -Step 3 -Label 'DISM RestoreHealth'
$r = Invoke-ToolkitProcessWithActivity -FilePath "$env:SystemRoot\System32\dism.exe" `
        -ArgumentList '/Online /Cleanup-Image /RestoreHealth' -Label 'DISM RestoreHealth' -LogPath $log
# $r.ExitCode, $r.Output (lines without the progress bar), $r.ErrorOutput,
# $r.LastPercent, $r.Duration, $r.DurationText
Set-ToolkitActivityWaiting -Waiting $true    # around a prompt; Set-ToolkitActivityStep clears it
...
finally { Stop-ToolkitActivity -Result Completed; Exit-ToolkitSessionGuards }
```

`Invoke-ToolkitProcessWithActivity` redirects the program's output to a temporary file
and follows it. Progress text the program redraws with carriage returns
(`[=====  42.0%  ]`, `Verification 42% complete.`, `chkdsk` stage lines) only moves the
percent; every other line is printed once. It reads UTF-16 (sfc.exe) and the OEM code
page (dism.exe). The program is never killed: after Ctrl+C it keeps running and a
warning says so. After Ctrl+C it waits up to 3 seconds for the program to
exit, then deletes its temporary `tk_proc_*` files (the launcher removes any left over
after a day). In non-interactive runs a "still running" line is written every
60 seconds instead of the live line. For PowerShell work without a program, call
`Write-ToolkitActivityStatus -Text 'Reading System log' -Percent 40` inside the loop.

</details>

## Logging: script folder only, very verbose, silent in the terminal (1.9.0)

<details>
<summary>Logging: script folder only, very verbose, silent in the terminal (1.9.0) (click to expand)</summary>

`Toolkit-Log.ps1` 1.2.0 (1.12.0: the computer name, account name and SID are masked in the log and
transcript; only the log file names keep the computer name) writes two files per run into `logs\` next to the script, and
nothing else is printed for them: a debug log (`<prefix>-<timestamp>.log`) and a
PowerShell transcript. The debug log starts with an environment snapshot (Windows
build, PowerShell edition and version, 32/64-bit, elevation, language mode, culture,
script path, arguments) and then holds every `Write-ToolkitLog` line, `Write-ToolkitTrace
'CATEGORY' 'message'` lines (components trace their commands, timeouts and retries
here) and `Write-ToolkitError $_ 'context'` entries with the full exception, script
stack and position. Only the last 20 runs per prefix are kept. When the script folder
is not writable (a read-only share, a ZIP preview) the tool runs without a log and the
dependency report says so; it never writes elsewhere. Components that trace check
`Test-Path Function:\Write-ToolkitTrace`, so they still work in a tool without logging.
Add `logs/` to each tool repository's `.gitignore`.

</details>

## Admin awareness (1.9.0)

<details>
<summary>Admin awareness (1.9.0) (click to expand)</summary>

`Test-ToolkitDependencies -Admin None|Recommended|Required` (and `-AdminOnlyChecks`,
the list of checks that are skipped or partial without elevation) makes every tool say
what elevation changes. Required blocks with "Run as administrator", Recommended warns
and lists what will be partial, None stays silent. `Get-ToolkitElevationState` returns
`Elevated`, `IsAdminAccount` (member of Administrators but running filtered) and
`IsSystem`, and the result carries it as `Elevation`. The component's `admin` value in
the manifest uses the same words plus `system` and `user`.

</details>

## Building a new script from components (1.9.0)

```
node tools/assemble-tool.mjs list --admin none            # what exists, ranges, admin need
node tools/assemble-tool.mjs add Toolkit-TimeSync Toolkit-TpmStatus --tool ../Some-Tool
node tools/assemble-tool.mjs new --name "Windows Update Diagnostic" --prefix Wud \
     --file Invoke-WindowsUpdateDiagnostic --dir ../Windows11-Update-Diagnostic \
     --components Toolkit-OsInfo,Toolkit-ServiceState --admin recommended
```

`add` copies a component and everything it depends on (read from the manifest) into the
tool and embeds them in dependency order. `new` creates a complete tool repository
that already passes the verify checks and the launcher smoke test: launcher, entry module
with `Invoke-<Prefix>Checks` and `Invoke-<Prefix>Tool`, log, session guards, dependency
check, running indicator, memory check, `toolkit.json`, tests, README and CHANGELOG
skeletons, workflow and vendored tools.

### Compatibility manifest

<details>
<summary>Compatibility manifest (click to expand)</summary>

`components/compat.json` is where each component's facts are written once: PowerShell
range, Windows build range, Administrator need, architectures and notes. `node
tools/build-manifest.mjs` joins it with each header (version, dependencies, purpose) and
the functions found in the file into `components/manifest.json`; CI fails when the
manifest is out of date. `Test-ToolkitSyntax.ps1` is the matching static check: it
fails on PowerShell 7-only syntax (ternary, `&&`, `??`, `?.`, `-Parallel`) in anything
that must run on Windows PowerShell 5.1.

</details>

## Faster terminal handover (1.9.0)

<details>
<summary>Faster terminal handover (1.9.0) (click to expand)</summary>

The launcher looks for Windows Terminal once. When UAC is needed it opens an elevated
`wt.exe` directly, so there is one window hop fewer; without Windows Terminal it falls
back to an elevated `cmd.exe`. Elevation uses the same checks as before (Administrators
group, no shell metacharacters in the path, exit code 1223 on a cancelled prompt).

</details>

## Dependency check at start (1.6.0)

<details>
<summary>Dependency check at start (1.6.0) (click to expand)</summary>

Every tool runs this right after the session guards, before any other check, and stops
with exit code 1 when something blocks it. Each line says what is wrong and what the
user should do.

```powershell
$dep = Test-ToolkitDependencies -ToolName 'Event Viewer Diagnostic' -MinimumBuild 26200 `
        -OutsideBuildAction 'Use Invoke-EventViewerDiagnostics-Compat.cmd on Windows 11 24H2 and older, Windows 10 and Windows Server.' `
        -Commands @('Get-WinEvent', 'Get-CimInstance') -OptionalCommands @('Get-BitLockerVolume') `
        -Programs @('wevtutil.exe') -RequireAdmin $true
Write-ToolkitDependencyReport -Result $dep
if (-not $dep.Ok) { return 1 }
```

| Item | Block, warn or info | Action shown |
| --- | --- | --- |
| Windows build outside the tool's range | Block | `-OutsideBuildAction`: the other edition of the tool (for example the `-Compat` file) |
| Server Core | Info, or Block with `-AllowServerCore $false` | copy the report to a PC with a desktop |
| PowerShell older than `-MinimumPSVersion` (default 5.1) | Block | Windows PowerShell 5.1 comes with Windows 10 1607 and Windows Server 2016 and later |
| ConstrainedLanguage mode | Block | ask the administrator to allow the tool (a direct `.ps1` run skips the launcher's own check) |
| 32-bit PowerShell on 64-bit Windows | Warn, or Block with `-Require64BitProcess $true` | start from the `.cmd`, which opens 64-bit PowerShell |
| Not elevated (`-RequireAdmin $true`) | Block | Run as administrator |
| Missing `-Commands` / `-Programs` | Block | `/ForcePS5` under PowerShell 7, otherwise repair Windows |
| Missing `-OptionalCommands` / `-Modules` | Warn | the checks that need them are skipped |
| PowerShell 7 | Info, or Warn when the installed version is out of support | whether it can be installed safely and the exact command (see below) |

`Get-ToolkitPowerShell7Status` (1.2.0) looks everywhere PowerShell 7 can be, in the same
order as the launcher: the MSI path (`%ProgramFiles%\PowerShell\7\pwsh.exe`, 64-bit Program
Files), then `pwsh` on `PATH` (`Get-Command`), then the Microsoft Store / MSIX execution
alias (`%LOCALAPPDATA%\Microsoft\WindowsApps\pwsh.exe`), then the Store package folder
(`%ProgramFiles%\WindowsApps\Microsoft.PowerShell_*`, only when the user may list it), then
`Get-AppxPackage Microsoft.PowerShell`. The result's `Source` says `MSI`, `PATH` or `Store`.
The launcher uses the same MSI, alias and package-folder order, so a Store install is found
and used (it used to be reported as missing because only the MSI path was checked). The
detection is read-only and needs no Administrator.

Only PowerShell published by Microsoft is used: each candidate needs a valid Authenticode
signature from `CN=Microsoft Corporation` or, for the Store alias (which cannot be
signature-checked), an installed `Microsoft.PowerShell` package whose publisher is
`CN=Microsoft Corporation` with publisher id `8wekyb3d8bbwe`
(`Test-ToolkitMicrosoftPublisher`); anything else is ignored and named in `Rejected`.
Stable builds (MSI, Store, winget) are preferred. A **preview** build (`7-preview` MSI or the
`Microsoft.PowerShellPreview` Store app) is only chosen when no stable PowerShell 7 exists,
the result has `Preview = $true` and a warning, and the launcher asks before using it
(default after 20 seconds: no, fall back to Windows PowerShell 5.1); `/AllowPreview` skips
the question and a non-interactive run falls back. `Get-ToolkitWindowsTerminalStatus` does the
same for Windows Terminal (Store alias, package folder, Program Files, user Programs; the
launcher also checks the publisher before it opens Windows Terminal; Terminal Preview and
Canary are not used).

PowerShell 7 installs PowerShell 7 installs
side by side and never replaces Windows PowerShell 5.1, so installing it is safe; the
tools run on either. The advice it gives:

- 32-bit Windows: PowerShell 7 is published only for x64 and Arm64, so stay on 5.1.
- Windows 10/11 and Windows Server 2025: `winget install --id Microsoft.PowerShell --source winget`.
  Since 7.6.0 winget installs the MSIX (Store) package by default; the launcher and the check
  find both it and the MSI. `--installer-type wix` is no longer advised: on a PC that already
  has the Store copy it would add a second one. A Store install is updated in the Microsoft
  Store or with `winget upgrade --id Microsoft.PowerShell`.
- Windows Server 2022 and earlier (no winget) and Server Core: the MSI or ZIP from the
  PowerShell releases page, run as Administrator.
- Installed 7.4 or 7.5: out of support since 10 November 2026; update to 7.6 (LTS,
  supported to 14 November 2028) with `winget upgrade --id Microsoft.PowerShell`, or
  run the tool with `/ForcePS5`.

The support table is at the top of the component; update it when Microsoft publishes a
new release.

</details>

### Separate compatibility editions

<details>
<summary>Separate compatibility editions (click to expand)</summary>

A tool gets a separate edition (a second `.cmd`, like Event Viewer's and Secure Boot's
`-Compat` files) only when one file cannot serve every supported Windows version
cleanly: different commands, different event channels, or behaviour that would need
many version branches. Otherwise one file covers every version and the dependency check
warns about anything missing. Each edition passes its build range and the name of the
other edition to `Test-ToolkitDependencies`, so a user who runs the wrong file is told
which one to use. Which tools need which editions is listed in
[`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md).

</details>

## Typed confirmation for risky steps

<details>
<summary>Typed confirmation for risky steps (click to expand)</summary>

Any step that could cause problems on the system (repairs, cleanup, restarts, policy,
firmware or Secure Boot changes, BitLocker suspension, Sysprep) asks for a typed word:

```powershell
if (Read-ToolkitTypedConfirmation -Word 'REPAIR' -Prompt 'Run DISM RestoreHealth now' `
        -Details @('Replaces damaged system files from Windows Update or your media.', 'Takes 10 to 40 minutes.')) {
    # do it
}
```

It returns `$true` only when the word is typed (case does not matter). ESC, ENTER on its
own, three wrong answers or the timeout (default 300 seconds) return `$false`. Keys
typed before the prompt are discarded. Non-interactive runs return `$false` unless
`TOOLKIT_CONFIRM` was set to that exact word before the tool started
(`set TOOLKIT_CONFIRM=REPAIR`). Standard words: `REPAIR` (DISM, SFC, cleanup),
`RESTART` (reboot), `APPLY` (policy, registry or Secure Boot changes), `SYSPREP`
(Sysprep reseal with `/oobe`), `ENROLL` (re-run an existing MDM enrollment task),
`GENERALIZE` (Sysprep `/generalize`, which cannot be
undone), `SUSPEND` (BitLocker suspension), `CONTINUE` (go on despite a warning such
as battery power, a busy servicing stack or a dirty volume). `CONTINUE` is kept separate
on purpose: `TOOLKIT_CONFIRM=REPAIR` in an unattended run never also accepts a warning.

</details>

## Free-memory check

<details>
<summary>Free-memory check (click to expand)</summary>

```powershell
$mem = Test-ToolkitFreeMemory -MinimumMB 1024 -RecommendedMB 2048 -Purpose 'DISM RestoreHealth'
# $mem.FreeMB, TotalMB, CommitFreeMB, MinimumMB, RecommendedMB, Met, Level (OK | Low |
# BelowMinimum | Unknown), Message, Source
```

It prints one `[PASS]`, `[WARN]` or `[INFO]` line and never blocks: the tool decides.
"Free" is `Win32_OperatingSystem.FreePhysicalMemory`, physical memory that Windows
reports as currently unused and available. Toolkit guidance values (from testing, not published by Microsoft;
Windows 11 itself requires 4 GB installed):

| Tool | Minimum free | Recommended free |
| --- | --- | --- |
| Event Viewer Diagnostic (log export, zip) | 512 MB | 1024 MB |
| System Repair Toolkit (DISM, SFC) | 1024 MB | 2048 MB |
| Audit Mode and Sysprep | 1024 MB | 2048 MB |
| Secure Boot 2023 Audit and Enroll | 256 MB | 512 MB |
| DiskCheck | 256 MB | 512 MB |

</details>

## No-scroll with copyable output at the end

<details>
<summary>No-scroll with copyable output at the end (click to expand)</summary>

Tools run in the terminal's alternate screen buffer so the window never scrolls into
empty black space. When the run ends (success, error or Ctrl+C) the normal buffer comes
back and the whole session output is replayed into it, so you can scroll up, select and
copy. Typical use:

```powershell
. "$CompDir\Toolkit-ScrollbackReplay.ps1"
. "$CompDir\Toolkit-SessionGuards.ps1"

$exitCode = 1
try {
    $guards = Enter-ToolkitSessionGuards -AllowScroll ($env:TOOLKIT_ALLOW_SCROLL -eq '1') -NonInteractive ($env:TOOLKIT_NONINTERACTIVE -eq '1')
    # ... the tool's work, using Write-Host for everything the operator should see ...
    $exitCode = 0
} catch {
    Write-Host ('[ERROR] ' + $_.Exception.Message) -ForegroundColor Red
} finally {
    Stop-ToolkitLog -ExitCode $exitCode          # if Toolkit-Log is used
    Exit-ToolkitSessionGuards                    # QuickEdit back, scrollback back, replay
    if ($env:TOOLKIT_NONINTERACTIVE -ne '1') {
        Wait-ToolkitExitKey -PausedFlagPath $env:TOOLKIT_PAUSED_FLAG
    }
}
```

Crash safety: when the launcher sets `TOOLKIT_REPLAY_FILE`, the captured text is also
appended to that file. If PowerShell is killed before the `finally` block runs, the
launcher sees the file, restores the normal buffer (`ESC[?1049l`), prints the file and
pauses. A clean exit deletes the file.

</details>

## Local AI stack evidence (1.10.0)

<details>
<summary>Local AI stack evidence (1.10.0) (click to expand)</summary>

`system/Toolkit-LocalAiStack.ps1` collects read-only evidence for a PC that runs local AI
(an NVIDIA GPU, WSL 2, Docker Desktop, Ollama in a container). It is a new component
because the probes are self-contained and reusable by every tool: time limits for programs
that hang when the GPU driver or Docker engine is wedged, UTF-16 `wsl.exe` output, the
"is a distribution already running" check and the Docker error mapping do not belong in
one tool's code.

```powershell
$r = Invoke-ToolkitLocalAiSnapshot -OutDir $dir -TimeoutSec 20 -LogTail 200 -IncludeDockerLogs
Format-ToolkitLocalAiText -Result $r        # status table, fault lines and key facts
```

| Parameter | Meaning |
| --- | --- |
| `-OutDir` | Folder for the raw output files (one per snapshot). Empty: nothing is written. |
| `-TimeoutSec` | Limit per program, 3 to 300, default 20. A program that does not answer is stopped and the row says `timed-out`. |
| `-TotalTimeoutSec` | Budget for the whole snapshot, default 240; later rows become `timed-out` when it is used up. |
| `-LogTail` | Lines kept of `dmesg` and of each container log, default 200. |
| `-IncludeDockerLogs` | Also read `docker logs` of containers with "ollama" in the name or image. Off by default: logs can hold prompts and file names. |
| `-Skip` | `Nvidia`, `Wsl`, `Docker` or `Registry` rows to leave out. |

Rows: `nvidia-smi -q`, GraphicsDrivers registry values (`TdrLevel`, `TdrDelay`,
`TdrDdiDelay`, `TdrLimitTime`, `TdrLimitCount`, `HwSchMode`), `wsl --version`,
`wsl --status`, `wsl -l -v`, `.wslconfig`, the WSL kernel log, `docker info`,
`docker ps -a` and the opt-in container logs. Each row has `Needs` (`any`, `admin`,
`user`, `system`) and `Status`: `ok`, `not-installed`, `not-running`, `needs-admin`,
`needs-user`, `timed-out`, `not-applicable`, `skipped` or `failed`. A tool that is not
installed is a single `not-installed` row, so a PC without NVIDIA, WSL or Docker is
unaffected. WSL, Docker and `.wslconfig` are per-user state: SYSTEM gets `needs-user`.

Safety: WSL is never started (the kernel log is read only from a distribution that is
already running, because starting one boots the WSL VM); `docker inspect`, Docker
`config.json`, environment variables and `docker desktop diagnose --upload` are never
used; passwords inside URLs (proxy settings) are masked; nothing is changed or uploaded.

`Get-ToolkitLocalAiEventChannels` lists optional channels worth exporting (Hyper-V
Compute, Worker, VID, VmSwitch, Hypervisor, DxgKrnl, LxssManager); the tool checks each
with `wevtutil gl` and skips the ones this PC does not have.
`Get-ToolkitGpuBugcheckInfo -Text` finds the GPU stop codes 0x116, 0x117, 0x141 and 0x142
in a bugcheck message.

</details>

### Test environment check

<details>
<summary>Test environment check (click to expand)</summary>

`system/Toolkit-TestEnvironment.ps1`: `Get-ToolkitTestEnvironment` returns the string `VM` when
Win32_ComputerSystem reports manufacturer `Microsoft Corporation` and model `Virtual Machine`
(the Hyper-V guest signature), otherwise `HOST`. A machine that cannot be read is `HOST` (fail
safe). It is read-only, needs no Administrator rights and reads, stores and returns no machine,
user or VM name. The testing rule (what to do on VM and on HOST) is not kept in this public
repository: the file header tells AI agents to run the check before every test and to follow the
rule their project keeps. Other hypervisors are reported as HOST on purpose.

</details>

## Sources

<details>
<summary>Sources (click to expand)</summary>

- [Win32_ComputerSystem class](https://learn.microsoft.com/en-us/windows/win32/cimwin32prov/win32-computersystem) - Microsoft Learn: `Manufacturer` and `Model`, read by `system/Toolkit-TestEnvironment.ps1`.
- [Win32_OperatingSystem class](https://learn.microsoft.com/en-us/windows/win32/cimwin32prov/win32-operatingsystem) - Microsoft Learn: `FreePhysicalMemory`, `FreeVirtualMemory` (kilobytes) for the memory check.
- [Windows 11 requirements](https://learn.microsoft.com/en-us/windows/whats-new/windows-11-requirements) - Microsoft Learn: 4 GB minimum installed memory.
- [Win32_Battery class](https://learn.microsoft.com/en-us/windows/win32/cimwin32prov/win32-battery) - Microsoft Learn: `BatteryStatus` values 1 to 11 for the power-source check.
- [GetKeyProtectorType method of the Win32_EncryptableVolume class](https://learn.microsoft.com/en-us/windows/win32/secprov/getkeyprotectortype-win32-encryptablevolume) - Microsoft Learn: key protector type numbers 0 to 10.
- [GetProtectionStatus method of the Win32_EncryptableVolume class](https://learn.microsoft.com/en-us/windows/win32/secprov/getprotectionstatus-win32-encryptablevolume) - Microsoft Learn: PROTECTION OFF also covers a partially encrypted volume, so only a fully encrypted volume is reported as Suspended.
- [Start-Transcript](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.host/start-transcript?view=powershell-5.1) - Microsoft Learn: `-LiteralPath`, used so folder names with `[` `]` work.
- [about_Language_Modes](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_language_modes?view=powershell-7.4) - Microsoft Learn: `$ExecutionContext.SessionState.LanguageMode`, checked by the launcher before the payload runs.
- [GetSuspendCount method of the Win32_EncryptableVolume class](https://learn.microsoft.com/en-us/windows/win32/secprov/getsuspendcount-win32-encryptablevolume) - Microsoft Learn: reboots left before BitLocker protection resumes.
- [CM_PROB_NEED_RESTART](https://learn.microsoft.com/en-us/windows-hardware/drivers/install/cm-prob-need-restart) - Microsoft Learn: Device Manager code 14, used for the firmware restart check.
- [Set the progress bar in the Windows Terminal](https://learn.microsoft.com/en-us/windows/terminal/tutorials/progress-bar-sequences) - Microsoft Learn: OSC 9;4 states 0 to 4 for taskbar progress.
- [SetConsoleMode function](https://learn.microsoft.com/en-us/windows/console/setconsolemode) - Microsoft Learn: QuickEdit and virtual terminal console mode flags.
- [SetThreadExecutionState function](https://learn.microsoft.com/en-us/windows/win32/api/winbase/nf-winbase-setthreadexecutionstate) - Microsoft Learn: session-only sleep guard.
- [IUpdateHistoryEntry::get_Date](https://learn.microsoft.com/en-us/windows/win32/api/wuapi/nf-wuapi-iupdatehistoryentry-get_date) - Microsoft Learn: Windows Update history date used by the update timeline (the page does not state the time zone).
- [IUpdateHistoryEntry interface](https://learn.microsoft.com/en-us/windows/win32/api/wuapi/nn-wuapi-iupdatehistoryentry) - Microsoft Learn: history entry fields read by the update timeline.
- [Troubleshoot devices by using the dsregcmd command](https://learn.microsoft.com/en-us/entra/identity/devices/troubleshoot-device-dsregcmd) - Microsoft Learn: `dsregcmd /status` fields and sections, SYSTEM versus user context, read by `identity/Toolkit-Dsregcmd.ps1`.
- [MDM registration error values](https://learn.microsoft.com/en-us/windows/win32/mdmreg/mdm-registration-constants) - Microsoft Learn: the `MENROLL_E_...` codes in `core/Toolkit-HResult.ps1`.
- [System Error Codes (0-499)](https://learn.microsoft.com/en-us/windows/win32/debug/system-error-codes--0-499-) - Microsoft Learn: Win32 codes such as `0x80070002` and `0x80070005` in `core/Toolkit-HResult.ps1`.
- [2.3.1 NTSTATUS Values](https://learn.microsoft.com/en-us/openspecs/windows_protocols/ms-erref/596a1078-e883-4972-9bbc-49e60bebca55) - Microsoft Learn: `0xC0000005` in `core/Toolkit-HResult.ps1`.
- [Service Trigger Events](https://learn.microsoft.com/en-us/windows/win32/services/service-trigger-events) - Microsoft Learn: trigger-start services and `sc qtriggerinfo`, used by `system/Toolkit-ServiceState.ps1`.
- [Get-ScheduledTaskInfo](https://learn.microsoft.com/en-us/powershell/module/scheduledtasks/get-scheduledtaskinfo?view=windowsserver2025-ps) - Microsoft Learn: last run time and last task result in `system/Toolkit-ScheduledTaskState.ps1`.
- [Get-AppxPackage](https://learn.microsoft.com/en-us/powershell/module/appx/get-appxpackage?view=windowsserver2025-ps) - Microsoft Learn: per-user package state in `apps/Toolkit-AppxState.ps1`.
- [Get-AppxProvisionedPackage](https://learn.microsoft.com/en-us/powershell/module/dism/get-appxprovisionedpackage?view=windowsserver2025-ps) - Microsoft Learn: provisioned for new users in `apps/Toolkit-AppxState.ps1`.
- [Get-WinEvent](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.diagnostics/get-winevent) - Microsoft Learn: `-ListLog` channel listing in `events/Toolkit-EventRecency.ps1`.
- [netsh winhttp](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/netsh-winhttp) - Microsoft Learn: reading the WinHTTP proxy in `network/Toolkit-EndpointTest.ps1`.
- [Windows Time service tools and settings](https://learn.microsoft.com/en-us/windows-server/networking/windows-time-service/windows-time-service-tools-and-settings) - Microsoft Learn: `w32tm /query /status` in `system/Toolkit-TimeSync.ps1`.
- [Repair a Windows Image](https://learn.microsoft.com/en-us/windows-hardware/manufacture/desktop/repair-a-windows-image?view=windows-11) - Microsoft Learn: DISM `/CheckHealth` results parsed by `system/Toolkit-ComponentHealth.ps1`.
- [sfc](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/sfc) - Microsoft Learn: `/VERIFYONLY` results parsed by `system/Toolkit-ComponentHealth.ps1`.
- [Get-AuthenticodeSignature](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.security/get-authenticodesignature?view=powershell-7.6) - Microsoft Learn: file signatures in `system/Toolkit-ComponentHealth.ps1`.
- [RSACertificateExtensions.GetRSAPrivateKey(X509Certificate2) Method](https://learn.microsoft.com/en-us/dotnet/api/system.security.cryptography.x509certificates.rsacertificateextensions.getrsaprivatekey?view=net-10.0) - Microsoft Learn: the private key access test in `security/Toolkit-CertificateKey.ps1`.
- [Microsoft Graph throttling guidance](https://learn.microsoft.com/en-us/graph/throttling) - Microsoft Learn: 429 responses, `Retry-After` and back-off in `cloud/Toolkit-GraphRequest.ps1`.
- [Install PowerShell 7 on Windows](https://learn.microsoft.com/en-us/powershell/scripting/install/installing-powershell-on-windows) - Microsoft Learn: side-by-side install with Windows PowerShell 5.1, `%ProgramFiles%\PowerShell\7` (MSI), the Microsoft Store / MSIX package under `WindowsApps`, the winget commands (MSIX by default since 7.6.0, `--installer-type wix` for the MSI), x64 and Arm64 packages, no winget on Windows Server 2022 and earlier, used by `core/Toolkit-DependencyCheck.ps1`.
- [PowerShell Support Lifecycle](https://learn.microsoft.com/en-us/powershell/scripting/install/powershell-support-lifecycle) - Microsoft Learn: 7.6 LTS supported to 14 November 2028, 7.4 and 7.5 to 10 November 2026, Windows PowerShell 5.1 released with Windows 10 1607 and Windows Server 2016, used by `core/Toolkit-DependencyCheck.ps1`.
- [Differences between Windows PowerShell 5.1 and PowerShell 7.x](https://learn.microsoft.com/en-us/powershell/scripting/whats-new/differences-from-windows-powershell) - Microsoft Learn: cmdlets and modules missing from PowerShell 7 (`Get-WmiObject`, `*-EventLog`, LocalAccounts), why `-Commands` can block under PowerShell 7 and `/ForcePS5` is the action.
- [Invoke-MgGraphRequest](https://learn.microsoft.com/en-us/powershell/module/microsoft.graph.authentication/invoke-mggraphrequest?view=graph-powershell-1.0) - Microsoft Learn: the read-only GET in `cloud/Toolkit-GraphRequest.ps1`.
- [WTSQueryUserToken function](https://learn.microsoft.com/en-us/windows/win32/api/wtsapi32/nf-wtsapi32-wtsqueryusertoken) - Microsoft Learn: the signed-in user's token, callable only from LocalSystem with `SE_TCB_NAME`, used by the `UserToken` method in `core/Toolkit-RunAsUser.ps1`.
- [CreateProcessAsUserW function](https://learn.microsoft.com/en-us/windows/win32/api/processthreadsapi/nf-processthreadsapi-createprocessasuserw) - Microsoft Learn: `winsta0\default`, the environment block, and handles that cannot be inherited across sessions (why output goes through files), in `core/Toolkit-RunAsUser.ps1`.
- [CreateProcessWithTokenW function](https://learn.microsoft.com/en-us/windows/win32/api/winbase/nf-winbase-createprocesswithtokenw) - Microsoft Learn: `SE_IMPERSONATE_NAME`, the token access rights, and standard handles copied without validation, for the `ShellToken` method in `core/Toolkit-RunAsUser.ps1`.
- [CreateEnvironmentBlock function](https://learn.microsoft.com/en-us/windows/win32/api/userenv/nf-userenv-createenvironmentblock) - Microsoft Learn: the user's environment variables for the started command in `core/Toolkit-RunAsUser.ps1`.
- [GetShellWindow function](https://learn.microsoft.com/en-us/windows/win32/api/winuser/nf-winuser-getshellwindow) - Microsoft Learn: finds the Explorer shell whose token `ShellToken` uses; `NULL` when no shell runs.
- [Principal.LogonType property](https://learn.microsoft.com/en-us/windows/win32/taskschd/principal-logontype) - Microsoft Learn: `TASK_LOGON_INTERACTIVE_TOKEN` runs only in an existing interactive session, used by the `ScheduledTask` method.
- [Principal.RunLevel property](https://learn.microsoft.com/en-us/windows/win32/taskschd/principal-runlevel) - Microsoft Learn: `TASK_RUNLEVEL_LUA` (least privilege) for the `ScheduledTask` method.
- [UpdateProcThreadAttribute function](https://learn.microsoft.com/en-us/windows/win32/api/processthreadsapi/nf-processthreadsapi-updateprocthreadattribute) - Microsoft Learn: `PROC_THREAD_ATTRIBUTE_PARENT_PROCESS` inherits the parent's token; considered and not used by `core/Toolkit-RunAsUser.ps1`.
- [Bypass traverse checking](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-10/security/threat-protection/security-policy-settings/bypass-traverse-checking) - Microsoft Learn: held by Users and Everyone by default, so the user can open the output files in the caller's temp folder by full path.

- [Troubleshoot domain controller location issues in Windows](https://learn.microsoft.com/en-US/troubleshoot/windows-server/identity/how-domain-controllers-are-located) - Microsoft Learn: a client finds its domain controller through DNS SRV records; the DC locator SRV lookup in `identity/Toolkit-DomainHealth.ps1`.
- [Resolve-DnsName](https://learn.microsoft.com/en-us/powershell/module/dnsclient/resolve-dnsname?view=windowsserver2025-ps) - Microsoft Learn: `-Type SRV`, used for `_ldap._tcp.dc._msdcs.<domain>` in `identity/Toolkit-DomainHealth.ps1`.
- [Service overview and network port requirements for Windows](https://learn.microsoft.com/en-us/troubleshoot/windows-server/networking/service-overview-and-network-port-requirements) - Microsoft Learn: the Active Directory ports (DNS 53, Kerberos 88, RPC 135, LDAP 389, SMB 445, Global Catalog 3268) tested in `identity/Toolkit-DomainHealth.ps1`.
- [Nltest](https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-server-2012-r2-and-2012/cc731935(v=ws.11)) - Microsoft Learn: `/dsgetdc`, `/dsgetsite` and `/sc_query`, read-only, in `identity/Toolkit-DomainHealth.ps1`.
- [klist](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/klist) - Microsoft Learn: `-li` (logon ID, the documented example is `klist -li 0x3e7`) for the computer's own Kerberos tickets in `identity/Toolkit-DomainHealth.ps1`.
- [Applying Group Policy troubleshooting guidance](https://learn.microsoft.com/en-us/troubleshoot/windows-server/group-policy/applying-group-policy-troubleshooting-guidance) - Microsoft Learn: the `Microsoft-Windows-GroupPolicy/Operational` log and SYSVOL access, read by `identity/Toolkit-DomainHealth.ps1`.
- [Microsoft Entra joined devices](https://learn.microsoft.com/en-us/entra/identity/devices/concept-directory-join) - Microsoft Learn: Entra join works on every Windows 10 and 11 edition except Home; the EntraJoined profile and the Home check in `system/Toolkit-WindowsEdition.ps1`.
- [Microsoft Entra hybrid joined devices](https://learn.microsoft.com/en-us/entra/identity/devices/concept-hybrid-join) - Microsoft Learn: joined to on-premises Active Directory and registered with Entra ID; the Hybrid profile in `identity/Toolkit-EntraJoinState.ps1`.
- [Microsoft Entra registered devices](https://learn.microsoft.com/en-us/entra/identity/devices/concept-device-registration) - Microsoft Learn: registered (Workplace joined) work or school accounts, read by `Get-ToolkitWorkAccounts`.
- [SoftwareLicensingProduct class](https://learn.microsoft.com/en-us/previous-versions/windows/desktop/sppwmi/softwarelicensingproduct) - Microsoft Learn: `LicenseStatus` values 0 to 6 in `system/Toolkit-WindowsEdition.ps1`.
- [Policy CSP - ControlPolicyConflict](https://learn.microsoft.com/en-us/windows/client-management/mdm/policy-csp-controlpolicyconflict) - Microsoft Learn: `MDMWinsOverGP`, reported by `mdm/Toolkit-MdmPolicyState.ps1`.
- [Mobile device enrollment](https://learn.microsoft.com/en-us/windows/client-management/mobile-device-enrollment) - Microsoft Learn: the Disable MDM Enrollment policy and its `DisableRegistration` value, read by `mdm/Toolkit-MdmPolicyState.ps1`.
- [EnterpriseDesktopAppManagement CSP](https://learn.microsoft.com/en-us/windows/client-management/mdm/enterprisedesktopappmanagement-csp) - Microsoft Learn: MSI apps under `MSI/{ProductID}` with `Status` and `LastError`, read by `Get-ToolkitMsiLobState`.
- [Troubleshoot Win32 App Issues](https://learn.microsoft.com/en-us/intune/app-management/deployment/troubleshoot-win32) - Microsoft Learn: the Intune Management Extension log folder and `IntuneManagementExtension.log` / `AppWorkload.log`, read by `Get-ToolkitIntuneExtensionState`.
- [Intune Management Extension for Windows](https://learn.microsoft.com/en-us/intune/device-management/tools/management-extension-windows) - Microsoft Learn: the extension runs Win32 apps and PowerShell scripts and logs to `C:\ProgramData\Microsoft\IntuneManagementExtension\Logs`.
- [How to monitor co-management in Configuration Manager](https://learn.microsoft.com/en-us/intune/configmgr/comanage/how-to-monitor) - Microsoft Learn: `ComanagementHandler.log` on the client, checked by `mdm/Toolkit-CoManagement.ps1`.
- [Using PowerShell scripting with the WMI Bridge Provider](https://learn.microsoft.com/en-us/windows/client-management/using-powershell-scripting-with-the-wmi-bridge-provider) - Microsoft Learn: namespace `root\cimv2\mdm\dmmap`, which must be read as local system; `mdm/Toolkit-MdmWmiBridge.ps1`.
- [Get-MpComputerStatus](https://learn.microsoft.com/en-us/powershell/module/defender/get-mpcomputerstatus?view=windowsserver2025-ps) - Microsoft Learn: antimalware status (real-time protection, signatures) in `security/Toolkit-DefenderFirewall.ps1`.
- [Get-NetFirewallProfile](https://learn.microsoft.com/en-us/powershell/module/netsecurity/get-netfirewallprofile?view=windowsserver2025-ps) - Microsoft Learn: the Domain, Private and Public firewall profiles in `security/Toolkit-DefenderFirewall.ps1`.
- [Timeout Detection and Recovery (TDR)](https://learn.microsoft.com/en-us/windows-hardware/drivers/display/timeout-detection-and-recovery) - Microsoft Learn: bugchecks 0x116, 0x117, 0x141 and 0x142 and the TDR registry values (`TdrDelay`, `TdrDdiDelay`, `TdrLevel`, `TdrLimitTime`, `TdrLimitCount`) read by the local AI snapshot.
- [Basic commands for WSL](https://learn.microsoft.com/en-us/windows/wsl/basic-commands) - Microsoft Learn: `wsl --version`, `--status`, `--list --verbose` and `--list --running`.
- [Advanced settings configuration in WSL](https://learn.microsoft.com/en-us/windows/wsl/wsl-config) - Microsoft Learn: the `.wslconfig` file in the user profile.

</details>

## License

MIT, see `LICENSE`.
