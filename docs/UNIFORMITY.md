# Uniformity map

Which shared component each tool uses, and which tool-local helpers still do a similar
job and why they stay. Re-audited on 2026-12-01 against the `main` branch of all five
tool repositories, after Event Viewer 2.7.0, Secure Boot 4.1.0, Audit Mode 3.3.0,
DiskCheck 3.1.0 and Repair Toolkit 2.1.1 merged. "Adopted" means the tool carries a
verbatim copy and embeds it through `tools/sync-components.mjs`; each tool's pull
request checks prove the copy is unchanged with `tools/check-shared-drift.mjs`.

When a tool adopts a component it copies the file verbatim (see the rules in
[`../README.md`](../README.md)) and deletes its local helper.

## Which tool uses which component

| Component | Event Viewer | Secure Boot | Audit Mode | Repair | DiskCheck |
| --- | --- | --- | --- | --- | --- |
| `core/Toolkit-SafeHelpers.ps1` | yes | yes | yes | yes | yes |
| `console/Toolkit-SessionGuards.ps1` | yes | yes | yes | yes | yes |
| `console/Toolkit-ScrollbackReplay.ps1` | yes | yes | yes | yes | yes |
| `console/Toolkit-Activity.ps1` | yes | yes | yes | yes | yes |
| `console/Toolkit-Confirm.ps1` | yes | yes | yes | yes | no (read-only tool, nothing to confirm) |
| `console/Toolkit-TimedChoice.ps1` | no (see below) | no | no | no (see below) | no |
| `system/Toolkit-MemoryCheck.ps1` | yes | yes | yes | yes | yes |
| `logging/Toolkit-Log.ps1` | no (writes its own report files) | yes | yes | no (see below) | yes |
| `io/Toolkit-OutputDir.ps1` | yes | no | no | no | no |
| `system/Toolkit-OsInfo.ps1` | no (see below) | yes | no (see below) | yes | no |
| `system/Toolkit-PendingReboot.ps1` | yes | yes | yes | yes | no |
| `system/Toolkit-PowerSource.ps1` | no | yes | no | yes | no |
| `system/Toolkit-UpdateHistory.ps1` | yes (the origin) | no | no | no | no |
| `security/Toolkit-BitLockerStatus.ps1` | yes (since 2.7.1) | yes | no (see below) | yes | yes |
| `secureboot/Toolkit-SecureBootStatus.ps1` | yes | no (full audit is its own) | no | no | no |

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

## Typed words in use

| Word | Where |
| --- | --- |
| `REPAIR` | Repair: DISM RestoreHealth with SFC, component store cleanup |
| `RESTART` | Repair: scheduled restart |
| `APPLY` | Secure Boot: registry staging and the servicing task |
| `SUSPEND` | Secure Boot: BitLocker suspension before the certificate update |
| `SYSPREP` | Audit Mode: reseal with `/oobe` |
| `GENERALIZE` | Audit Mode: Sysprep `/generalize` |
| `CONTINUE` | Repair: busy servicing stack, dirty volume, mismatched media, battery. Secure Boot: battery or unknown power source, unknown BitLocker state. Event Viewer: low disk space for the full export |

## Launcher and checks

All five tools use the `LAUNCHER v1` block, the verify tooling and the same
`.gitattributes` from this repository. The workflow template runs the static checks,
the embedded-copy check, the drift check against this repository, and the Windows
launcher checks under Windows PowerShell 5.1 (64-bit and 32-bit) and PowerShell 7.

## Tool-specific code that stays local

Event triage and the AI report (Event Viewer), DISM source discovery and error
decoding (Repair), Appx and Autopilot checks and Sysprep error decoding (Audit Mode),
Secure Boot staging, task and certificate inventory (Secure Boot), and disk, volume and
storage-event checks (DiskCheck). These have one caller each, so sharing them would add
copies without removing any.
