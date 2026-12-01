# security

`Toolkit-BitLockerStatus.ps1` (1.1.1): `Get-ToolkitBitLockerState` reports the BitLocker
state of a drive without changing it: protection on, off or suspended, encryption
progress, how many restarts are left on a suspension, which key protectors exist,
whether a recovery password exists, and whether someone must type a PIN, insert a
startup key or enter a passphrase at the next boot (`RequiresBootInput`).

Tools check this before any step that restarts the PC or touches firmware or Secure
Boot, so nobody is surprised by a BitLocker recovery screen. It reads the Windows
BitLocker management interface and needs administrator rights for full detail. It
never reads `manage-bde` text, which is translated on non-English Windows.

## Added in 1.4.0

| File | Version | Functions | In short |
| --- | --- | --- | --- |
| `Toolkit-CertificateKey.ps1` | 1.0.0 | `Test-ToolkitPrivateKeyAccess` | Can this session use a certificate's private key? Opens the RSA or ECDSA key and signs a fixed hash. Returns Accessible, Provider, Algorithm and Detail. A key that exists but cannot be used here (permissions, TPM, provider) is reported with the reason. Nothing is exported or changed. |
| `Toolkit-LocalAdmins.ps1` | 1.0.0 | `Get-ToolkitLocalAdministrators` | Members of the local Administrators group (SID `S-1-5-32-544`, so it works on non-English Windows). Falls back to ADSI when `Get-LocalGroupMember` fails on a member it cannot resolve, such as a deleted Entra account. |

## Added in 1.5.0

| File | Version | Functions | In short |
| --- | --- | --- | --- |
| `Toolkit-DefenderFirewall.ps1` | 1.0.0 | `Get-ToolkitDefenderFirewallState` | The Defender and firewall facts that compliance policies check: Defender running mode, real-time protection, tamper protection and signature age (`Get-MpComputerStatus`), and each firewall profile (`Get-NetFirewallProfile`). Read-only; never calls `Set-MpPreference` or `netsh advfirewall set`. Fields it could not read are listed in `Notes`. |

## Changes

- 1.5.0 (shared): DefenderFirewall added (from the Intune MDM diagnostic tool).
- 1.4.0 (shared): CertificateKey and LocalAdmins added (from the Intune MDM diagnostic tool).
- 1.1.1 (shared 1.3.5): "Suspended" only for a fully encrypted volume; a volume that is still being encrypted is Off. Event Viewer now uses this component too.
- 1.1.0 (shared 1.3.0): `RequiresBootInput` added.
- 1.0.0 (shared 1.2.0): first version, merged from four tools.

Details: [`CHANGELOG.md`](../../CHANGELOG.md).
