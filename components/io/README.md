# io

`Toolkit-OutputDir.ps1` (1.0.1): `Resolve-ToolkitWritableDir` picks the first folder the
tool can really write to (the preferred folder, normally next to the script, then
`%TEMP%`, then `%PUBLIC%\Documents`). It proves each one with a small test file and says
on screen when it had to use a fallback, for example when the script runs from a
read-only USB stick or a protected folder.

## Changes

- 1.0.1 (1.3.5): a drive root stays `E:\` instead of `E:` when the tool runs from the root of a USB drive.
- 1.0.0: first version, from the Event Viewer tool. Details: [`CHANGELOG.md`](../../CHANGELOG.md).
