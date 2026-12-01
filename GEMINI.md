# Instructions for AI assistants (Gemini and others)

Read this file before you change anything in this repository or in any of the six
toolkit repositories that copy from it. It tells you what this repository is, which
rules are fixed, and what you must never do. When this file and a chat request
disagree, ask the owner before you break a rule here.

## This repository is the anchor

**https://github.com/LukeNolet/Powershell-sub-components-** (branch `main`) is the single
source of truth for every shared component, the `LAUNCHER v1` block and the verify
tools. Every tool repository's AI readme links here. To prevent drift, a shared change
is made here first, released with a CHANGELOG entry and a `Version` bump, and only then
copied unchanged into the tools (`node tools/sync-components.mjs` embeds it).
Each tool's pull request checks run `tools/check-shared-drift.mjs` against this
repository and fail if any shared file in the tool differs.

## What this repository is

The master collection of shared building blocks for six Windows 10/11 maintenance
tools owned by the same person:

| Tool repository | Main standalone script, kept in the repository root |
| --- | --- |
| Windows11-EventViewer-Diagnostic | `Invoke-EventViewerDiagnostics.cmd` (plus `-Compat` for older Windows) |
| Windows11-SecureBoot2023-Audit-Enroll | `Check-SecureBoot2023.cmd`, `Update-SecureBoot.cmd` (plus `-Compat` versions) |
| Windows11-AuditMode-Sysprep | `RUN-IMMEDIATELY-NO-INTERNET-AUDIT-MODE-START.cmd`, `Run-Sysprep.cmd` |
| Windows-11-System-Repair-Toolkit | `windows11_repair.cmd` |
| DiskCheck | `Invoke-SafeDiskHealthCheck.cmd` |
| Windows11-Intune-MDM-Diagnostic | `Invoke-IntuneMdmDiagnostics.cmd` (plus the generated `Invoke-IntuneMdmDiagnostics.ps1`) |

The main standalone `.cmd` of every tool stays in the repository root, so a user can
download that one file and run it. Each tool is a standalone `.cmd` file: a shared `LAUNCHER v1` batch block (admin check,
UAC, Windows Terminal hand-off) followed by an embedded PowerShell payload after the line
`#===PS1_START===`. The repositories are the source of truth. Code shown in a web app,
an AI Studio project or a chat is a copy and may be stale.

## Fixed rules for every script file

1. Pure 7-bit ASCII. No smart quotes, em dashes, arrows, emoji or non-breaking spaces,
   in code, comments or strings. `cmd.exe` and Windows PowerShell 5.1 misread them.
2. CRLF line endings for `.cmd`, `.bat`, `.ps1`, `.psm1`. The files are stored
   byte-for-byte (`-text` in `.gitattributes`). Never convert them to LF.
3. Must run on Windows PowerShell 5.1 (64-bit and 32-bit) and PowerShell 7.x, under
   `Set-StrictMode -Version 2.0`. Do not use PowerShell 7-only syntax: no `??`, `?.`,
   ternary `a ? b : c`, `&&` / `||` between commands, `-Parallel`, or `clean {}` blocks.
4. Shared functions keep the `Toolkit` noun prefix (`Get-ToolkitOsInfo`). A tool's own
   functions must not use that prefix; they use the tool's own prefix from
   `toolkit.json` `functionPrefix` (`Evd`, `Imd`, `Sb`, `Am`, `Rt`, `Dc`). Tool code
   lives in module files under `components/`, never calls `exit`, and offers an
   `Invoke-<Prefix>Checks` entry a host can call. Read `docs/ARCHITECTURE.md` before
   restructuring a tool.
   Before writing a helper in a new tool, check the catalogue in `README.md`: since 1.4.0
   it holds diagnostic building blocks (time-limited commands, error-code names,
   registry state, `dsregcmd`, services, tasks, Store apps, endpoint tests, Graph GET,
   sanitizing). Generic helpers belong here, not in the tool.
5. Components are copied verbatim into tools. Never edit a copied component inside a
   tool repository. Change it here, bump its `Version` header, add a CHANGELOG entry,
   then copy it again.
6. Every component file starts with the header block: `Component`, `Version` (SemVer),
   `Requires`, `Depends on`, `Purpose`, and `Source` when code came from a tool.
7. The `LAUNCHER v1` block is identical in every launcher. Do not edit it inside a tool.
   Change `launcher/launcher-block.cmd` here and run `node tools/sync-launcher.mjs`.
8. Batch lines above the payload marker stay under 1000 characters.
9. Text that `cmd.exe` echoes (`TOOL_NAME`, `TOOL_ADMIN_REASON`) contains none of
   `& | < > ^ % ! ( ) "`.

## Behaviour rules for every tool

- No `Write-Progress`. Use `console/Toolkit-Activity.ps1` (step lines, live status line,
  window-title heartbeat, taskbar progress).
- Any step that could cause problems on the system asks for a typed word through
  `Read-ToolkitTypedConfirmation`: `REPAIR` (DISM, SFC, cleanup), `RESTART` (reboot),
  `APPLY` (policy, registry, Secure Boot changes), `SYSPREP` (Sysprep reseal
  with `/oobe`), `GENERALIZE` (Sysprep `/generalize`, cannot be undone), `SUSPEND`
  (BitLocker suspension), `CONTINUE` (go on despite a warning). Keep `CONTINUE` separate
  from the action word so pre-approving one never approves the other. Never replace this with a Y/N prompt or a default of Yes.
- Check free memory at start with `Test-ToolkitFreeMemory` using the values in
  `README.md`. It warns; it does not block.
- Read-only checks never write to the registry, the power plan, BCD or services.
  Session guards restore everything they change.
- Exit codes: 0 OK or warnings only, 1 error / not admin / cancelled, 2 blocked or
  critical finding, 3 and up tool-specific and documented in that tool's README.
- Use `Get-ToolkitOsInfo` for the Windows name and build. The registry `ProductName`
  says "Windows 10" on Windows 11.

## Wording and acronyms

- Write plain, calm English. No hype, no "ultimate", "military-grade", "bulletproof",
  "zero-risk", "forensic-grade" or similar claims.
- Only use acronyms that really exist and are used by Microsoft or the industry. Spell
  each one out on first use in each document. Never invent an acronym or a bracket tag
  that looks like one.
- Approved acronyms (spelled out): UEFI (Unified Extensible Firmware Interface),
  TPM (Trusted Platform Module), DISM (Deployment Image Servicing and Management),
  SFC (System File Checker), CBS (Component-Based Servicing), UAC (User Account Control),
  OOBE (Out-of-Box Experience), KEK (Key Exchange Key), DB / DBX (Secure Boot signature
  database / forbidden signature database), WinRE (Windows Recovery Environment),
  WSUS (Windows Server Update Services), WUA (Windows Update Agent), NCSI (Network
  Connectivity Status Indicator), WHEA (Windows Hardware Error Architecture), SMART
  (Self-Monitoring, Analysis and Reporting Technology), NTFS (New Technology File
  System), WIM / ESD / SWM (Windows Imaging Format / Electronic Software Download /
  split WIM), LTSC (Long-Term Servicing Channel), ESU (Extended Security Updates),
  MDM (Mobile Device Management), WDAC (Windows Defender Application Control, now App
  Control for Business), CIM / WMI (Common Information Model / Windows Management
  Instrumentation), OSC (Operating System Command, the terminal escape sequence),
  VT (virtual terminal), UBR (Update Build Revision), QMR (Quick Machine Recovery),
  CFR (Controlled Feature Rollout), RAC (Reliability Analysis Component), EVTX (Windows
  event log file format), KB (Knowledge Base article number), PCR (Platform
  Configuration Register), SBAT (Secure Boot Advanced Targeting), SVN (Security Version
  Number), CSM (Compatibility Support Module), ECC (Error-Correcting Code memory).
- Every source you rely on (Microsoft Learn page, support article, forum thread) is
  listed with the repository's other sources, in the same format, in the README
  `## Sources` section and in the PDF source page:
  `- [Exact page title](URL) - Publisher: what it backs in this repository.`
  Do not cite a page you did not open.
- GitHub language: every toolkit repository shows as PowerShell. `.gitattributes` maps
  `.cmd` / `.bat` to PowerShell and hides `.mjs`, `.js`, `.ts`, `.tsx`, `.html`, `.css`
  from the language bar. Keep those lines when you edit `.gitattributes`.
- License: MIT, `Copyright (c) 2026 LukeNolet`, identical in every repository. Do not
  change it or add other license text.
- If you need an acronym that is not on this list, check that Microsoft Learn uses it
  first, then add it here.

## Regenerating PDFs, images and web app content

The tool repositories carry PDF guides (for example
`docs/Windows11_AuditMode_Sysprep_Guide.pdf`) and a React/Vite viewer app (`src/`,
`index.html`). When you regenerate any of them:

Do:
- Build the content from the repository files on `main`: the `.cmd` scripts, the
  README, the CHANGELOG. Quote switch names, exit codes, file paths and version numbers
  exactly as they appear there.
- Put the tool version from `CHANGELOG.md` (newest entry) on the cover and in the
  footer. It must equal `TOOL_VERSION` in the launcher and `version` in
  `package.json` / `metadata.json`.
- Keep the PDF in the same path and file name, and also update the copy under
  `public/docs/` when the repository has one.
- Base every Windows behaviour claim on Microsoft Learn or Microsoft Support, and link
  the page. Say "Microsoft documents..." only when you have that page.
- Keep screenshots and diagrams consistent with the current console output: step lines
  `[HH:mm:ss] Step N of M: ...`, the `[PASS]` / `[WARN]` / `[FAIL]` / `[INFO]` tags,
  typed confirmations, and no progress bar at the top of the window.
- Write images as PNG or SVG with plain ASCII file names, and describe each one in the
  surrounding text so the guide still reads correctly without images.

Do not:
- Do not add features, switches, checks or exit codes that the scripts do not have.
- Do not change any `.cmd` or `.ps1` file while regenerating documentation.
- Do not create `public/assets/aistudio/` copies of scripts with hashed names; they go
  stale. Link to the real files instead.
- Do not paste script code into the PDF beyond short examples; point to the file.
- Do not describe a typed confirmation as optional, or say a risky step runs
  automatically.
- Do not make up Microsoft statements, KB numbers, event IDs or registry values.
- Do not use non-ASCII characters in any script file, even if the PDF uses them.

## Checks to run before you hand back work

```
node tools/verify-toolkit.mjs                     # ASCII, CRLF, launcher block, versions
pwsh -File tools/Test-ToolkitLaunchers.ps1        # Windows only: parse + /? help
pwsh -File tools/Test-ToolkitComponents.ps1       # Windows only, this repository
```

Every pull request runs the same checks on GitHub (Linux plus Windows with PowerShell
5.1 64-bit, 5.1 32-bit and 7). Do not merge with a failing check, and never disable a
check to get green.

## Where things are

- `components/` shared PowerShell, one function family per file. Catalogue in `README.md`.
- `launcher/` the `LAUNCHER v1` block, its README and a working template.
- `tools/` verify scripts and the workflow template each tool copies.
- `docs/UNIFORMITY.md` which local helper in each tool maps to which shared component.
- `CHANGELOG.md` newest first. Every change gets an entry.
