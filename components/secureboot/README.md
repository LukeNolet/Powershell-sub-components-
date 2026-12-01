# secureboot

`Toolkit-SecureBootStatus.ps1` (1.0.1): `Get-ToolkitSecureBootState` reads, without
changing anything, whether Secure Boot is on and how far Windows has got with the
Secure Boot 2023 certificate update, and gives one verdict every tool shares.

Only two things count as "needs attention": Secure Boot turned off in firmware, or a
servicing error recorded by Windows. A PC that simply has not received the 2023
certificates yet is not a fault, because Windows Update installs them over time.

## Changes

- 1.0.1: `UEFICA2023Status = Failed` is reported as a servicing error even without an error code.
- 1.0.0: first version, matching the Secure Boot 2023 Audit and Enroll tool.

Details: [`CHANGELOG.md`](../../CHANGELOG.md).
