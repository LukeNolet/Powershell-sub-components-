# Uniformity map

Which shared component each tool uses, and which tool-local helpers still do a similar
job and why they stay. Re-audited on 2026-12-01 against the `main` branch of all five
tool repositories, after Event Viewer 2.7.0, Secure Boot 4.1.0, Audit Mode 3.3.0,
DiskCheck 3.1.0 and Repair Toolkit 2.1.1 merged. The Intune MDM Diagnostic column was
added with shared 1.4.0 (tool 1.0.0). "Adopted" means the tool carries a
verbatim copy and embeds it through `tools/sync-components.mjs`; each tool's pull
request checks prove the copy is unchanged with `tools/check-shared-drift.mjs`.

When a tool adopts a component it copies the file verbatim (see the rules in
[`../README.md`](../README.md)) and deletes its local helper.

## Which tool uses which component

| Component | Event Viewer | Secure Boot | Audit Mode | Repair | DiskCheck | Intune MDM |
| --- | --- | --- | --- | --- | --- | --- |
| `core/Toolkit-SafeHelpers.ps1` | yes | yes | yes | yes | yes | yes |
| `console/Toolkit-SessionGuards.ps1` | yes | yes | yes | yes | yes | yes |
| `console/Toolkit-ScrollbackReplay.ps1` | yes | yes | yes | yes | yes | yes |
| `console/Toolkit-Activity.ps1` | yes | yes | yes | yes | yes | yes |
| `console/Toolkit-Confirm.ps1` | yes | yes | yes | yes | no (read-only tool, nothing to confirm) | yes |
| `console/Toolkit-TimedChoice.ps1` | no (see below) | no | no | no (see below) | no | yes (device type and mode prompts) |
| `system/Toolkit-MemoryCheck.ps1` | yes | yes | yes | yes | yes | yes |
| `logging/Toolkit-Log.ps1` | no (writes its own report files) | yes | yes | no (see below) | yes | yes |
| `io/Toolkit-OutputDir.ps1` | yes | no | no | no | no | no (fixed ProgramData folder locked to Administrators) |
| `system/Toolkit-OsInfo.ps1` | no (see below) | yes | no (see below) | yes | no | yes |
| `system/Toolkit-PendingReboot.ps1` | yes | yes | yes | yes | no | yes |
| `system/Toolkit-PowerSource.ps1` | no | yes | no | yes | no | no |
| `system/Toolkit-UpdateHistory.ps1` | yes (the origin) | no | no | no | no | yes |
| `security/Toolkit-BitLockerStatus.ps1` | yes (since 2.7.1) | yes | no (see below) | yes | yes | yes |
| `secureboot/Toolkit-SecureBootStatus.ps1` | yes | no (full audit is its own) | no | no | no | yes |
| `core/Toolkit-DependencyCheck.ps1` | planned (1.6.0) | planned | planned | planned | planned | planned |
| `core/Toolkit-BoundedCommand.ps1` | no | no | no | no | no | yes (the origin) |
| `core/Toolkit-HResult.ps1` | no | no | no | no | no | yes (the origin) |
| `core/Toolkit-RegistryTree.ps1` | no | no | no | no | no | yes (the origin) |
| `core/Toolkit-ExecutionContext.ps1` | no | no | no | no | no | yes (the origin) |
| `core/Toolkit-CollectionStep.ps1` | no | no | no | no | no | yes (the origin, 1.7.0) |
| `events/Toolkit-EventRecency.ps1` | no | no | no | no | no | yes (the origin) |
| `identity/Toolkit-Dsregcmd.ps1` | no | no | no | no | no | yes (the origin) |
| `security/Toolkit-CertificateKey.ps1` | no | no | no | no | no | yes (the origin) |
| `security/Toolkit-LocalAdmins.ps1` | no | no | no | no | no | yes (the origin) |
| `system/Toolkit-TpmStatus.ps1` | no | no | no | no | no | yes (the origin) |
| `system/Toolkit-TimeSync.ps1` | no | no | no | no | no | yes (the origin) |
| `system/Toolkit-ComponentHealth.ps1` | no | no | no | no | no | yes (the origin) |
| `network/Toolkit-EndpointTest.ps1` | no | no | no | no | no | yes (the origin) |
| `cloud/Toolkit-GraphRequest.ps1` | no | no | no | no | no | yes (the origin) |
| `io/Toolkit-Sanitize.ps1` | no | no | no | no | no | yes (the origin) |
| `io/Toolkit-EvidenceFolder.ps1` | no | no | no | no | no | yes (the origin) |
| `system/Toolkit-ServiceState.ps1` | no | no | no | no | no | yes (the origin) |
| `system/Toolkit-ScheduledTaskState.ps1` | no | no | no | no | no | yes (the origin) |
| `apps/Toolkit-AppxState.ps1` | no | no | no | no | no | yes (the origin) |
| `core/Toolkit-RegistrySnapshot.ps1` | no (planned, see below) | no | no | no | no | yes (the origin, 1.7.0) |
| `identity/Toolkit-EntraJoinState.ps1` | no (planned, see below) | no | no | no | no | yes (the origin, 1.7.0) |
| `identity/Toolkit-DomainHealth.ps1` | no (planned, see below) | no | no | no | no | yes (the origin, 1.7.0) |
| `system/Toolkit-WindowsEdition.ps1` | no (planned, see below) | no | no | no | no | yes (the origin, 1.7.0) |
| `mdm/Toolkit-MdmPolicyState.ps1` | no (planned, see below) | no | no | no | no | yes (the origin, 1.7.0) |
| `mdm/Toolkit-IntuneAppState.ps1` | no (planned, see below) | no | no | no | no | yes (the origin, 1.7.0) |
| `mdm/Toolkit-CoManagement.ps1` | no (planned, see below) | no | no | no | no | yes (the origin, 1.7.0) |
| `mdm/Toolkit-MdmWmiBridge.ps1` | no (planned, see below) | no | no | no | no | yes (the origin, 1.7.0) |
| `security/Toolkit-DefenderFirewall.ps1` | no (planned, see below) | no | no | no | no | yes (the origin, 1.7.0) |
| `core/Toolkit-RunAsUser.ps1` | no | no | no | no | no | planned (first consumer) |

## Why 1.4.0 added eighteen components at once

The Intune MDM Diagnostic tool was built in December 2026 and needed a lot of plumbing
no shared component covered yet: commands that can hang (`dsregcmd`, `nltest`, `w32tm`,
`sc`), Windows error codes stored as signed decimals, registry keys that must say
whether they are missing or unreadable, `dsregcmd /status` parsing, service, scheduled
task, Store app, TPM, time and component store state, endpoint tests, event recency
labels, Microsoft Graph paging and throttling, and report sanitizing. Each of these is
needed again by any later diagnostic tool (a Windows Update, Defender or network
diagnostic would reuse most of them), so they were written once here, with the
`Toolkit` prefix, and the tool embeds them like every other component. Only code that
knows about Intune itself (enrollment keys, OMADM accounts, the classification rules,
the remediation plan, the AI report) stayed in the tool.

The other five tools do not use them yet. Candidates for a later pass: Event Viewer's
recency labels and sanitizer (`events/Toolkit-EventRecency.ps1`, `io/Toolkit-Sanitize.ps1`
came from the same rules), and Repair Toolkit's DISM / SFC result parsing
(`system/Toolkit-ComponentHealth.ps1`). Each adoption is its own pull request in that
tool, with its own tests.

`core/Toolkit-CollectionStep.ps1` (1.7.0) is the pattern any diagnostic tool should
follow for checks that need Administrator, SYSTEM or the signed-in user: declare the
rights, skip or degrade without them, and print the coverage table in the report.

## Built for the Event Viewer tool and an all-in-one script (1.7.0)

The Intune MDM Diagnostic is a separate script for now, but its device checks are
planned to move into the Event Viewer tool and, later, into one all-in-one script. So
1.7.0 moved every check that is not Intune-specific logic out of the tool: the device
profile and auto-detect (`identity/Toolkit-EntraJoinState.ps1`), Active Directory health
(`identity/Toolkit-DomainHealth.ps1`), Windows edition (`system/Toolkit-WindowsEdition.ps1`),
the MDM inventory (`mdm/`), Defender and firewall (`security/Toolkit-DefenderFirewall.ps1`)
and registry snapshots (`core/Toolkit-RegistrySnapshot.ps1`). None of them prints, asks a
question or classifies; each returns an object. A host script wraps each call in
`Invoke-ToolkitCollectionStep` with the rights it needs and decides what to show. The
Intune tool keeps only its classification rules, remediation plan and reports, so
including these files in Event Viewer gives the same facts without copying code.
## Why 1.8.0 added Toolkit-RunAsUser

Requested for the Intune MDM Diagnostic: when it runs elevated or as SYSTEM (Intune,
ScreenConnect), the user half of `dsregcmd /status`, WAM and token state, `HKCU` and the
user certificate store are invisible or show the administrator's view. Any later
diagnostic tool has the same gap (the Event Viewer build that hosts the Intune checks,
a Windows Hello or Office sign-in diagnostic), and no existing component starts a
process under another token, so it is a shared component rather than tool code. It is
separate from `core/Toolkit-BoundedCommand.ps1` so tools that never need the user
context do not carry its native helper. Each tool opts in per command with
`Invoke-ToolkitCommandInContext -RunAs SignedInUser`.

## Local helpers that stay, and why

| Tool | Local helper | Why it stays local |
| --- | --- | --- |
| Event Viewer | `Read-TimedChoice` / `Read-EvdTimedChoiceCore` | Reads keys directly, ENTER takes the default and invalid keys are ignored; `Read-ToolkitTimedChoice` uses `choice.exe`, which has neither. |
| Event Viewer | `Get-DetailedSystemProfile` | Collects far more than `Get-ToolkitOsInfo` (model, BIOS, RAM, GPU, disks, power plan) for the AI report. |
| Repair | `Read-TimedYesNo`, `Read-TimedIndex`, `Wait-SkippableSeconds` | ESC cancels and every answer is written to the repair log; the three editions share them. |
| Repair | `Initialize-SessionLog`, `Write-Log`, `Write-LogOnly` | The batch steps of the modular edition write to the same log file, so the log format is fixed by the `.cmd` side. |
| Repair | `Confirm-RiskyStep` | A thin wrapper over `Read-ToolkitTypedConfirmation` that also logs the answer. |
| Secure Boot | `Read-YesNoPrompt` | Used only for factual acknowledgements (recovery key backed up, no firmware flash queued). Risky steps use typed words. |
| Secure Boot | `Get-SecureBootStateSafe` | Feeds the full certificate audit; the shared verdict is a subset. |
| Audit Mode | `Get-OsAndAuditState` | Also reads `ImageState`, `AuditBoot` and the Sysprep generalization state. |
| Audit Mode | `Get-FixedVolumeBitLockerState`, `Test-AllFixedVolumesDecrypted` | Sysprep needs every fixed volume decrypted, not only the system drive. |
| DiskCheck | `Get-SystemDriveBitLockerSummary` | A short formatter over `Get-ToolkitBitLockerState`. |
| Intune MDM | `Get-ImdServiceInventory`, `Get-ImdScheduledTaskInventory`, `Get-ImdCompanyPortalState` | Thin wrappers over the shared service, task and Appx components that add the Intune meaning (Intune Management Extension not installed is normal, task to enrollment GUID, Company Portal for the intended user). |
| Repair | `Get-SfcCbsSummary` | Needs the `[SR]` lines of the SFC run it just started, per file, since a start time; `Get-ToolkitCbsSummary` counts the CBS.log tail. Fits once the shared function gains a `-Since` mode (see `ARCHITECTURE.md`, fit warnings). |
| Event Viewer | `Get-EvdSfcRuns` | Lists every SFC run in CBS.log with its verdict; the shared function returns one summary. |
| Intune MDM | `Get-ImdOutputRoot` | Reports must go to `%ProgramData%` locked to Administrators and SYSTEM, not next to the script, so `Resolve-ToolkitWritableDir` does not fit. |

## Tool function prefixes

Each tool's own functions use one noun prefix so modules from several tools can share a
payload (a host or an all-in-one script). The prefix is set in each tool's `toolkit.json`
as `functionPrefix` and enforced by `tools/verify-toolkit.mjs` check 9. Event Viewer `Evd`,
Intune MDM `Imd`, Secure Boot `Sb`, Audit Mode `Am`, Repair Toolkit `Rt`, DiskCheck `Dc`.
The rules, the per-tool audit and the plan are in [`ARCHITECTURE.md`](ARCHITECTURE.md).

## Typed words in use

| Word | Where |
| --- | --- |
| `REPAIR` | Repair: DISM RestoreHealth with SFC, component store cleanup. Intune MDM: start a stopped service, reset Company Portal, DISM RestoreHealth with SFC when damage was found |
| `RESTART` | Repair: scheduled restart. Intune MDM: restart in 5 minutes when one is pending |
| `ENROLL` | Intune MDM: run the existing auto-enrollment task once and watch for event 75 / 76 |
| `APPLY` | Secure Boot: registry staging and the servicing task |
| `SUSPEND` | Secure Boot: BitLocker suspension before the certificate update |
| `SYSPREP` | Audit Mode: reseal with `/oobe` |
| `GENERALIZE` | Audit Mode: Sysprep `/generalize` |
| `CONTINUE` | Repair: busy servicing stack, dirty volume, mismatched media, battery. Secure Boot: battery or unknown power source, unknown BitLocker state. Event Viewer: low disk space for the full export |

## Launcher and checks

All six tools use the `LAUNCHER v1` block, the verify tooling and the same
`.gitattributes` from this repository. The workflow template runs the static checks,
the embedded-copy check, the drift check against this repository, and the Windows
launcher checks under Windows PowerShell 5.1 (64-bit and 32-bit) and PowerShell 7.

## Tool-specific code that stays local

Event triage and the AI report (Event Viewer), DISM source discovery and error
decoding (Repair), Appx and Autopilot checks and Sysprep error decoding (Audit Mode),
Secure Boot staging, task and certificate inventory (Secure Boot), and disk, volume and
storage-event checks (DiskCheck), and enrollment registry, OMADM account, MDM
certificate, Autopilot and ESP checks, the failure classification, the staged
remediation plan and the AI report (Intune MDM). These have one caller each, so sharing them would add
copies without removing any.
