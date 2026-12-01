# events

Turning Windows event log rows into findings a person (or an AI assistant) can act on.

| File | Version | In short |
| --- | --- | --- |
| `Toolkit-EventRecency.ps1` | 1.0.0 | Labels every finding ONGOING, RECENT, QUIET or HISTORICAL so an old error is never treated as today's problem, groups rows by provider and event ID, and lists which wanted event channels exist on this PC. |

| Function | What it does |
| --- | --- |
| `Get-ToolkitRecencyStatus` | ONGOING (last 2 days and on 2+ days or 3+ times), RECENT (last 2 days), QUIET (2 to 7 days), HISTORICAL (older), UNKNOWN |
| `Test-ToolkitCurrentStatus` | `$true` for ONGOING, RECENT or NEW |
| `Get-ToolkitEventSignatures` | Groups rows (`Provider`, `Id`, `TimeValue`, `NewThisRun`, `HResults`, `FaultingModule`, ...) into signatures with count, first and last seen, active days, status (NEW when written during this run), error codes and faulting modules |
| `Get-ToolkitEventChannelList` | `-Patterns` (wildcards allowed) and `-Wanted` channel names; returns `Present[]` (LogName, Enabled, RecordCount) and `Missing[]` |

The thresholds are the same as the Event Viewer tool's, so every report uses the same
words for the same age.

## Changes

- 1.4.0: EventRecency added (from the Intune MDM diagnostic tool).

Details: [`CHANGELOG.md`](../../CHANGELOG.md).
