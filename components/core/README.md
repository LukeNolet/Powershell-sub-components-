# core

`Toolkit-SafeHelpers.ps1` (1.2.0) holds the small helpers that keep scripts working
under `Set-StrictMode` on both Windows PowerShell 5.1 and PowerShell 7:

| Function | What it does |
| --- | --- |
| `Get-ToolkitSafeProperty` | Reads a property, or returns a default instead of throwing when it is missing |
| `Get-ToolkitItemCount` | Counts `$null`, a single item or a list correctly |
| `Invoke-ToolkitNativeCommand` | Runs an `.exe` and returns its output and exit code without PowerShell 5.1 turning stderr into errors |
| `Test-ToolkitAdministrator` | Is this an elevated session? |
| `Test-ToolkitInteractiveSession` | Is it safe to prompt (not `/NonInteractive`, input not redirected)? |
| `Get-ToolkitRegistryItem` | All values of a registry key, always from the 64-bit view |
| `Test-ToolkitRegistryKey` | Does a registry key exist, in the 64-bit view |
| `Get-ToolkitRegValue` | One registry value or a default (uses the 64-bit view) |

Why the 64-bit view matters: a 32-bit PowerShell on 64-bit Windows normally sees
`HKLM\SOFTWARE` through `WOW6432Node`, where `CurrentVersion` has no `UBR` or
`InstallDate` and the servicing keys do not exist. The launcher normally starts 64-bit
PowerShell, but these helpers give the right answer either way.

## Added in 1.4.0

| File | Version | Functions | In short |
| --- | --- | --- | --- |
| `Toolkit-BoundedCommand.ps1` | 1.0.0 | `Invoke-ToolkitBoundedCommand` | Runs a console program with a hard time limit (`TimedOut`, the program is stopped) and captures stdout lines, stderr text and the exit code. For read-only commands that can hang: `dsregcmd`, `nltest`, `gpresult`, `w32tm`, `sc`, `netsh`. `Invoke-ToolkitNativeCommand` has no limit and `Invoke-ToolkitProcessWithActivity` never stops the program. |
| `Toolkit-HResult.ps1` | 1.0.0 | `ConvertTo-ToolkitHResult`, `Get-ToolkitHResultsFromText`, `Get-ToolkitHResultInfo`, `Format-ToolkitHResultList` | Turns signed or unsigned decimals and hex into `0xXXXXXXXX` (registry and events store `0x80180024` as `-2145910748` or `2149056548`), finds every code in a text, and names the Microsoft-documented MDM enrollment (`MENROLL_E_*`), device registration (`DSREG_*`) and common Win32 codes. |
| `Toolkit-RegistryTree.ps1` | 1.0.0 | `Get-ToolkitRegistryKeyState`, `Get-ToolkitRegistryTree`, `Open-ToolkitRegistryKeyChecked`, `Get-ToolkitDictValue`, `Test-ToolkitGuid`, `ConvertTo-ToolkitGuidKey` | Reads keys in the 64-bit view and says why a key has no data: `Present`, `Empty`, `MissingKey`, `AccessDenied` or `Error`. `Get-ToolkitRegistryItem` returns `$null` for both a missing key and one the session may not read, which a diagnostic must tell apart. The tree walk has depth and key-count limits. |
| `Toolkit-CollectionStep.ps1` | 1.0.0 | `Invoke-ToolkitCollectionStep`, `New-ToolkitCoverage`, `Get-ToolkitRightsCheck`, `Add-ToolkitCoverageNote`, `Get-ToolkitCoverageSummary`, `Format-ToolkitCoverageText` | Added in 1.7.0. Runs each diagnostic step only where the session has the rights it needs (`None`, `Admin`, `System`, `User`, or `AdminForFull` / `SystemForFull` / `UserForFull`, which run anyway and are marked Partial) and keeps a coverage log: Collected, Partial, Skipped, AccessDenied or Failed, with the reason and how to get the rest (run elevated, as SYSTEM, or as the user). A failing step never stops the tool. |
| `Toolkit-ExecutionContext.ps1` | 1.0.0 | `Get-ToolkitExecutionContext` | Who the script runs as: identity and SID, SYSTEM or elevated or standard user, the signed-in user, the current UPN, 64-bit or not, PowerShell edition, and whether it is the expected user. Remote tools often run as SYSTEM, where per-user state is not visible. |

## Added in 1.6.0

| File | Version | Functions | In short |
| --- | --- | --- | --- |
| `Toolkit-DependencyCheck.ps1` | 1.3.0 | `Test-ToolkitDependencies`, `Get-ToolkitPowerShell7Status`, `Write-ToolkitDependencyReport` | The start-of-run check every tool runs: Windows build range (and which edition to use outside it), Server Core, PowerShell version and edition, language mode, 32-bit PowerShell on 64-bit Windows, Administrator, required and optional commands, modules and System32 programs. Each item is Ok, Info, Warn or Block with an action in plain words. Also says whether PowerShell 7 is installed, still supported, and whether and how it can be installed safely. No dependencies, so it can run before anything else. |

## Added in 1.7.0

| File | Version | Functions | In short |
| --- | --- | --- | --- |
| `Toolkit-RegistrySnapshot.ps1` | 1.0.0 | `Get-ToolkitRegistrySnapshot -Path -MaxDepth -MaxKeys` | Flattens a registry tree into rows (`KeyPath`, `ValueName`, `ValueData`) for a CSV or JSON report. Returns `Present`, `Rows` and `DeniedKeys`: keys the session could not open are counted, not hidden, so a caller can mark its step Partial. Depth and key limits keep big trees bounded. |

`Toolkit-CollectionStep.ps1` (above) is also new in 1.7.0.

## Added in 1.8.0

| File | Version | Functions | In short |
| --- | --- | --- | --- |
| `Toolkit-RunAsUser.ps1` | 1.0.0 | `Get-ToolkitSignedInUser`, `Invoke-ToolkitAsSignedInUser`, `Invoke-ToolkitCommandInContext`, `ConvertTo-ToolkitCmdWrappedCommandLine`, `ConvertFrom-ToolkitCapturedBytes` | Runs one chosen command (an `.exe` or a short PowerShell script) as the signed-in user, **not elevated**, from an elevated or SYSTEM script, and returns `Status`, `Output`, `ErrorText`, `ExitCode`, `TimedOut`, the method used and every method tried. SYSTEM uses the session's user token (`WTSQueryUserToken`), an elevated admin uses Explorer's token, both fall back to a one-off scheduled task; a non-elevated caller runs it directly. Time limit through a job object, temp files only the user may write and that are always removed, `NoSignedInUser` instead of an error when nobody is signed in. Opt in per command with `Invoke-ToolkitCommandInContext -RunAs SignedInUser`. Full description: [`README.md`](../../README.md#run-a-command-as-the-signed-in-user-not-elevated-180). |

## Changes

- 1.8.0: RunAsUser added (asked for by the owner; first consumer the Intune MDM diagnostic tool).
- 1.7.0: CollectionStep and RegistrySnapshot added (from the Intune MDM diagnostic tool).
- 1.6.0: DependencyCheck added (asked for by the owner for all six tools).
- 1.4.0: BoundedCommand, HResult, RegistryTree and ExecutionContext added (from the Intune MDM diagnostic tool).
- 1.3.1: 1.1.0 adds the 64-bit registry helpers.
- 1.0.0: first version, from the Event Viewer and Audit Mode tools.

Details: [`CHANGELOG.md`](../../CHANGELOG.md).

1.10.1: `Toolkit-DependencyCheck` 1.3.0 verifies that PowerShell 7 and Windows Terminal are published by Microsoft (`Test-ToolkitMicrosoftPublisher`, `Get-ToolkitWindowsTerminalStatus`), and supports PowerShell preview with a warning and a fallback.

1.9.2: `Toolkit-DependencyCheck` 1.2.0 finds PowerShell 7 from the Microsoft Store (MSIX) as well as the MSI, and reports `Source`.

1.9.0: `Toolkit-SafeHelpers` 1.2.0, `Toolkit-BoundedCommand` 1.1.0 and `Toolkit-DependencyCheck` 1.1.0 write trace lines to the debug log when `Write-ToolkitTrace` exists; the dependency check adds `-Admin`, `-AdminOnlyChecks` and `Get-ToolkitElevationState` (see the main README).
