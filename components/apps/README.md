# apps

Read-only state of Store (MSIX / Appx) apps.

| File | Version | In short |
| --- | --- | --- |
| `Toolkit-AppxState.ps1` | 1.0.0 | Is an app installed, which version, for which users, is it provisioned for new users, and which framework packages it needs. Runs `Get-AppxPackage` in a Windows PowerShell 5.1 child process because the Appx module does not load in PowerShell 7 on every build. |

```powershell
$cp = Get-ToolkitAppxPackageState -Name 'Microsoft.CompanyPortal' -AllUsers $true
# Installed, Version, Status, PackageFullName, Users[] (Sid, Name, State),
# Dependencies[], Provisioned ($null unless -AllUsers), Source, Error
```

The name must be a package family name (letters, digits, dots, dashes). Nothing is
installed, reset or removed.

## Changes

- 1.4.0: AppxState added (from the Intune MDM diagnostic tool).

Details: [`CHANGELOG.md`](../../CHANGELOG.md).
