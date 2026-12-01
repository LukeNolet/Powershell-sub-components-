# Changelog

All notable changes to the PowerShell sub-components collection are documented here.
Each component also carries its own `Version` line in its header. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/), newest first.

## [1.0.1] - 2026-12-01

### Fixed
- `secureboot/Toolkit-SecureBootStatus.ps1` 1.0.1: `UEFICA2023Status = Failed` is now
  reported as `ServicingError` (needs attention) even when `UEFICA2023Error` is empty or 0.
  Before, a Failed status with no error code fell through to `NotStarted` and was
  shown as informational, hiding a real servicing failure.

## [1.0.0] - 2026-12-01

### Added
- `console/Toolkit-ScrollbackReplay.ps1`: no-scroll alternate buffer with scrollback
  restore and a full, colored replay of the session output at finish, error or Ctrl+C,
  so the text can be scrolled and copied. Includes a transparent `Write-Host` proxy,
  a crash-safe `TOOLKIT_REPLAY_FILE` copy for the launcher, and `Wait-ToolkitExitKey`
  (ENTER/ESC, stray Ctrl+C ignored, copy tip, paused flag).
- `console/Toolkit-SessionGuards.ps1`: session-only QuickEdit, sleep, VT and taskbar
  progress guards merged from the Event Viewer and Audit Mode tools. QuickEdit is
  restored before the replay so text can be selected immediately.
- `console/Toolkit-TimedChoice.ps1`: `choice.exe` menu prompt that is visible while
  waiting (fixes the `| Out-Host` bug where the prompt only appeared after the keypress).
- `core/Toolkit-SafeHelpers.ps1`: StrictMode-safe property, count, registry, native
  command, admin and interactive-session helpers.
- `io/Toolkit-OutputDir.ps1`: first writable output folder with probe and fallback.
- `logging/Toolkit-Log.ps1`: UTF-8 (no BOM) debug log plus transcript with a
  configurable fallback folder.
- `secureboot/Toolkit-SecureBootStatus.ps1`: one shared, read-only verdict for the
  Windows UEFI CA 2023 servicing state (only "disabled" or a recorded error needs
  attention).
