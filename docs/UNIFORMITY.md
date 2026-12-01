# Uniformity map

Which local helper in each tool does the same job as a shared component, and what each
tool should use instead. Audited on 2026-12-01 against the `main` branch of all five
tool repositories, and updated the same day for Event Viewer PR #5 (merged), Secure Boot
PR #6 and Audit Mode PR #8 (open when this was written). "Local" means the tool still
carries its own copy under its own name. "Adopted" means the tool embeds the shared
component through `tools/sync-components.mjs`.

When a tool adopts a component it copies the file verbatim (see the rules in
[`../README.md`](../README.md)) and deletes its local helper.

## Console and session

| Job | Shared component | Local copies found |
| --- | --- | --- |
| No-scroll screen, scrollback replay, exit key | `console/Toolkit-ScrollbackReplay.ps1` | Event Viewer (`Toolkit-ScrollbackReplay.ps1`, embedded), Audit Mode (`Toolkit-ScrollbackReplay.ps1`), DiskCheck (`shared/`), Repair (`Enter-NoScrollBuffer`, `Exit-NoScrollBuffer`) |
| QuickEdit, sleep and VT guards | `console/Toolkit-SessionGuards.ps1` | Event Viewer (`Enter-SessionGuards`, `Initialize-Win32Interop`), Audit Mode (`Enter-RepairSessionGuards`, `Initialize-NativeGuardsType`), Repair (`Disable-QuickEdit`, `Restore-QuickEdit`, `Enable-SleepGuard`, `Disable-SleepGuard`) |
| Taskbar progress (OSC 9;4) | `Set-ToolkitTaskbarProgress` in SessionGuards | Event Viewer and Secure Boot (`Set-TerminalProgress`), Repair (`Set-TaskbarProgress`), Audit Mode (`Set-RepairTaskbarProgress`) |
| Running indicator and step progress (no `Write-Progress`) | `console/Toolkit-Activity.ps1` | Repair (`Update-RepairProgress`, `Clear-RepairProgress`, uses `Write-Progress`), Audit Mode (`Update-RepairProgressBar`, `Repair-ConsoleProgress.ps1`), DiskCheck (`Update-DiskHealthProgress`), Event Viewer (`Repair-ConsoleProgress.ps1`) |
| Timed single-key menu | `console/Toolkit-TimedChoice.ps1` | Event Viewer (`Read-TimedChoice`), Repair (`Read-TimedYesNo`, `Read-TimedIndex`, `Wait-SkippableSeconds`), Secure Boot (`Read-YesNoPrompt`) |
| Typed-word confirmation for risky steps | `console/Toolkit-Confirm.ps1` | none before 1.1.0 (Repair, Secure Boot and Audit Mode used Y/N prompts that default to Yes). Event Viewer now asks for `CONTINUE`, not `EXPORT`, to go on despite low disk space (PR #5). Audit Mode asks for `SYSPREP` (reseal with `/oobe`) and `GENERALIZE` (`/generalize`) |
| Exit pause | `Wait-ToolkitExitKey` in ScrollbackReplay | Secure Boot (`Wait-ExitConfirmation`) |

## Core, logging and output

| Job | Shared component | Local copies found |
| --- | --- | --- |
| StrictMode-safe property read | `Get-ToolkitSafeProperty` | Event Viewer and Audit Mode (`Get-SafeProperty`), Repair (`Get-Prop`) |
| Count of `$null` / scalar / array | `Get-ToolkitItemCount` | Event Viewer (`Get-ItemCount`) |
| Native command with exit code | `Invoke-ToolkitNativeCommand` | Event Viewer (`Invoke-NativeCommand`) |
| Administrator check | `Test-ToolkitAdministrator` | Event Viewer (`Test-IsAdministrator`), Repair (`Test-AdminAndLaunchDir`) |
| Interactive-session check | `Test-ToolkitInteractiveSession` | Event Viewer (`Test-IsInteractiveSession`) |
| Registry value or default | `Get-ToolkitRegValue` | Audit Mode (`Get-RegVal`), Secure Boot (`Get-RegValueSafe`) |
| Writable output folder | `io/Toolkit-OutputDir.ps1` | Event Viewer (`Resolve-WritableOutputDir`) |
| Debug log and transcript | `logging/Toolkit-Log.ps1` | Audit Mode (`Write-ToolkitLog.ps1`), DiskCheck (`shared/`), Repair (`Initialize-SessionLog`, `Write-Log`, `Write-LogOnly`) |

## System state (read-only)

| Job | Shared component | Local copies found |
| --- | --- | --- |
| Free-RAM minimum warning | `system/Toolkit-MemoryCheck.ps1` | none before 1.1.0 |
| Windows product, version, build, UBR | `system/Toolkit-OsInfo.ps1` | Adopted: Secure Boot (PR #6). Local: Repair (`Get-InstalledOsInfo`), Audit Mode (`Get-OsAndAuditState`, stays local because it also reads the Audit Mode state), Event Viewer (`Get-DetailedSystemProfile`) |
| Pending restart | `system/Toolkit-PendingReboot.ps1` | Adopted: Event Viewer (PR #5), Secure Boot (PR #6), Audit Mode (PR #8). Local: Repair (`Test-DiskAndReboot`) |
| AC or battery power | `system/Toolkit-PowerSource.ps1` | Adopted: Secure Boot (PR #6, replaces `Get-PowerSourceStatus`, which did not count "fully charged" as AC). Local: Repair (`Test-PowerAndDisk`) |
| BitLocker state | `security/Toolkit-BitLockerStatus.ps1` | Adopted: Secure Boot (PR #6, replaces `Get-BitLockerStatusFromCim`, `-FromModule`, `-FromManageBde`, `New-BitLockerResult`). Local: DiskCheck (`Get-SystemDriveBitLockerSummary`), Audit Mode (`Get-FixedVolumeBitLockerState`, `Test-AllFixedVolumesDecrypted`, stays local because it checks every fixed volume), Repair (`Test-BitLockerPreBootPin`) |
| Secure Boot 2023 certificate verdict | `secureboot/Toolkit-SecureBootStatus.ps1` | Event Viewer (embedded copy), Secure Boot (`Get-SecureBootStateSafe`, full audit stays tool-local) |
| Installed updates and feature-update history | `system/Toolkit-UpdateHistory.ps1` (`Get-ToolkitUpdateTimeline`, lifted from Event Viewer) | Adopted: Event Viewer (PR #5, replaces `Get-UpdateChangeTimeline`, the original) |
| Embedding components into `.cmd` payloads | `tools/sync-components.mjs` | Secure Boot and DiskCheck (the origin), Repair, Event Viewer (PR #5, `components/shared/`) |

## Launcher and checks

All five tools use the `LAUNCHER v1` block and the verify tooling from this repository.
The 1.1.0 workflow template adds a 32-bit Windows PowerShell / 32-bit `cmd.exe` run.

## Tool-specific code that stays local

Event triage and the AI report (Event Viewer), DISM source discovery and error
decoding (Repair), Appx and Autopilot checks and Sysprep error decoding (Audit Mode),
Secure Boot staging, task and certificate inventory (Secure Boot), and disk, volume and
storage-event checks (DiskCheck). These have one caller each, so sharing them would add
copies without removing any.
