# cloud

Read-only calls to Microsoft cloud services.

| File | Version | In short |
| --- | --- | --- |
| `Toolkit-GraphRequest.ps1` | 1.0.0 | A Microsoft Graph GET that follows every page and waits out throttling, so a tool reads a whole list without writing its own retry loop. Never sends anything but GET. |

```powershell
$r = Invoke-ToolkitGraphGet -Uri 'https://graph.microsoft.com/v1.0/deviceManagement/managedDevices?$top=50'
# Ok, Status (HTTP code of the last failure), Error, Items[], Pages
```

On HTTP 429 or 503 it waits for `Retry-After` (or 2, 4, 8 ... seconds, at most 120)
and tries again up to `-MaxRetries` (default 5). It needs the
`Microsoft.Graph.Authentication` module at run time and an existing sign-in: the tool
calls `Connect-MgGraph -ContextScope Process` with read-only scopes and checks the
tenant before using it. `Get-ToolkitGraphErrorInfo` reads the HTTP status and
`Retry-After` out of an error record.

## Changes

- 1.4.0: GraphRequest added (from the Intune MDM diagnostic tool).

Details: [`CHANGELOG.md`](../../CHANGELOG.md).
