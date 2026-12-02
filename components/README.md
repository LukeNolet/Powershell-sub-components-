# Components

Each `.ps1` file here is one shared building block that the Windows toolkit scripts copy
unchanged. Files are grouped by job:

| Folder | What it is for |
| --- | --- |
| [`apps/`](apps/README.md) | Read-only state of Store (MSIX / Appx) apps |
| [`cloud/`](cloud/README.md) | Read-only Microsoft Graph requests with paging and throttling |
| [`console/`](console/README.md) | What the operator sees and types: no-scroll screen and replay, console guards, running indicator, prompts and typed confirmations |
| [`core/`](core/README.md) | Small StrictMode-safe helpers every other component and tool relies on, plus time-limited commands, error-code names, registry reads that say why a key is empty, and the run context |
| [`events/`](events/README.md) | Event log findings: recency labels, grouping, which channels exist |
| [`identity/`](identity/README.md) | Microsoft Entra / domain join state from `dsregcmd /status`, the device profile (Entra joined, hybrid, domain, workgroup) and Active Directory member health |
| [`io/`](io/README.md) | Choosing a folder the tool can write its reports to, sanitizing reports, locking and zipping the evidence folder |
| [`logging/`](logging/README.md) | Debug log and transcript |
| [`mdm/`](mdm/README.md) | Read-only MDM state: policies received, Intune app and script results, co-management, the MDM WMI bridge |
| [`network/`](network/README.md) | Read-only TCP, TLS and HTTP reachability tests and proxy settings |
| [`secureboot/`](secureboot/README.md) | Read-only verdict on the Secure Boot 2023 certificate update |
| [`security/`](security/README.md) | Read-only BitLocker state, certificate private key access, local Administrators, Defender and firewall state |
| [`system/`](system/README.md) | Read-only facts about the PC: memory, Windows version, pending restart, power source, update history, services, scheduled tasks, TPM, time sync, component store health, Windows edition and activation |

## How a tool uses a component

1. Copy the file into the tool repository under `components/shared/`, unchanged.
2. Add `# >>> COMPONENT components/shared/<file>` and `# <<< COMPONENT components/shared/<file>`
   lines to the `.cmd` payload where the code should go.
3. Run `node tools/sync-components.mjs`. The PR check (`--check`) fails if a copy drifts.

## Rules every component follows

- Runs on Windows PowerShell 5.1 (32-bit and 64-bit) and PowerShell 7, under
  `Set-StrictMode -Version 2.0`.
- Pure ASCII with CRLF line endings.
- Starts with a header: `Component`, `Version`, `Requires`, `Depends on`, `Purpose`,
  and `Source` when the code came from a tool.
- Function names use the `Toolkit` noun prefix.
- Read-only unless the header says otherwise; anything a component changes for the
  session is put back on exit.

## Versions and changes

Each file carries its own `Version`. Any change, even a comment, bumps it, so two copies
with the same version are always identical. The history of every component is in the
repository [`CHANGELOG.md`](../CHANGELOG.md); each folder README lists the current
versions and the changelog entries that touched them.
