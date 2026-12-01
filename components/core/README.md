# core

`Toolkit-SafeHelpers.ps1` (1.1.0) holds the small helpers that keep scripts working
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

## Changes

- 1.3.1: 1.1.0 adds the 64-bit registry helpers.
- 1.0.0: first version, from the Event Viewer and Audit Mode tools.

Details: [`CHANGELOG.md`](../../CHANGELOG.md).
