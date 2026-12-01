# network

Read-only reachability tests for the cloud services a tool depends on.

| File | Version | In short |
| --- | --- | --- |
| `Toolkit-EndpointTest.ps1` | 1.0.0 | TCP connect, TLS handshake with the certificate result, an HTTP answer, and the WinHTTP and user proxy settings, so "can this PC reach the service" is answered step by step. |

| Function | Result |
| --- | --- |
| `Test-ToolkitTcpPort -HostName -Port` | `Connected`, `Timeout` or `Failed: <reason>` |
| `Test-ToolkitTlsHandshake -HostName` | Result (`TlsOk`, `TlsFailed`, `TcpTimeout`, `TcpFailed`), PolicyErrors, Issuer, Subject |
| `Test-ToolkitHttpReachability -Url` | `HTTP <code>` or `NoHttpResponse: <reason>` |
| `Get-ToolkitProxyConfiguration -IsSystem` | WinHttp (`netsh winhttp show proxy` lines), UserProxyEnable, UserProxyServer, UserAutoConfigUrl, UserContextNote |

The TLS callback only records what Windows decided; an invalid certificate still fails
the handshake. Any HTTP answer, even 401 or 404, only proves the host is reachable.
Nothing changes the proxy or network settings.

## Changes

- 1.4.0: EndpointTest added (from the Intune MDM diagnostic tool).

Details: [`CHANGELOG.md`](../../CHANGELOG.md).
