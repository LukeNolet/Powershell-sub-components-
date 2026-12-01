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

## Changes

- 1.1.1 (shared 1.3.5): "Suspended" only for a fully encrypted volume; a volume that is still being encrypted is Off. Event Viewer now uses this component too.
- 1.1.0 (shared 1.3.0): `RequiresBootInput` added.
- 1.0.0 (shared 1.2.0): first version, merged from four tools.

Details: [`CHANGELOG.md`](../../CHANGELOG.md).
