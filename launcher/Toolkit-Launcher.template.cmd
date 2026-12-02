@echo off
setlocal EnableExtensions DisableDelayedExpansion
:: ============================================================================
:: Toolkit launcher template - copy this file to start a new tool
:: Version : 1.0.0
:: Runtime : PowerShell 7.x if installed, else Windows PowerShell 5.1 (/ForcePS5)
:: ============================================================================
:: ---- TOOL CONFIG (edit these; keep them above the launcher block) ----------
:: TOOL_NAME / TOOL_ADMIN_REASON*: plain text, no & | < > ^ % ! ( ) "
:: TOOL_TITLE: window / tab title, no ; " %
:: TOOL_UAC_DEFAULT: Y for read-only tools, N for tools that change the system
:: TOOL_SWITCHES: tool-only switch names without the slash; /Name sets TOOLKIT_SW_Name=1
:: TOOL_ALLOW_POSITIONAL: 1 to accept a file path after the switches
:: TOOL_PS5_ONLY: 1 to always use Windows PowerShell 5.1
:: TOOL_DEFAULT_EXIT: exit code when the payload never sets $global:TOOLKIT_EXIT_CODE
set "TOOL_NAME=Toolkit Launcher Template"
set "TOOL_VERSION=1.0.0"
set "TOOL_TITLE=Toolkit Launcher Template"
set "TOOL_ADMIN_REASON=Administrator rights are required to demonstrate the launcher."
set "TOOL_ADMIN_REASON2="
set "TOOL_UAC_DEFAULT=Y"
set "TOOL_SWITCHES=Warn Fail"
set "TOOL_ALLOW_POSITIONAL=0"
set "TOOL_PS5_ONLY=0"
set "TOOL_DEFAULT_EXIT=1"
:: >>> LAUNCHER v1 - shared toolkit launcher. Do not edit by hand.
:: Source: github.com/LukeNolet/Powershell-sub-components- launcher/launcher-block.cmd
:: Sync  : node tools/sync-launcher.mjs <file.cmd>   Check: node tools/verify-toolkit.mjs
:: ----------------------------------------------------------------------------
:: Inputs (set above this block): TOOL_NAME TOOL_VERSION TOOL_TITLE
::   TOOL_ADMIN_REASON TOOL_ADMIN_REASON2 TOOL_UAC_DEFAULT(Y/N) TOOL_SWITCHES
::   TOOL_ALLOW_POSITIONAL(0/1) TOOL_PS5_ONLY(0/1) TOOL_DEFAULT_EXIT(0/1)
:: Exit codes: 0 OK or warnings only | 1 script error, not admin, cancelled
::             2 blocked or critical finding | 3+ tool-specific (see README)
:: ----------------------------------------------------------------------------
set "SCRIPT_PATH=%~f0"
set "SCRIPT_DIR=%~dp0"
set "SYS_DIR=%SystemRoot%\System32"
if defined PROCESSOR_ARCHITEW6432 if exist "%SystemRoot%\Sysnative\cmd.exe" set "SYS_DIR=%SystemRoot%\Sysnative"
set "PS5_EXE=%SYS_DIR%\WindowsPowerShell\v1.0\powershell.exe"
set "PF64=%ProgramFiles%"
if defined ProgramW6432 set "PF64=%ProgramW6432%"
if not defined TOOL_UAC_DEFAULT set "TOOL_UAC_DEFAULT=Y"
if not defined TOOL_DEFAULT_EXIT set "TOOL_DEFAULT_EXIT=0"
set "TOOLKIT_LAUNCHER_VERSION=1"
set "TOOLKIT_FORCE_PS5=0"
set "TOOLKIT_NONINTERACTIVE=0"
set "TOOLKIT_SKIP_WT_PROMPT=0"
set "TOOLKIT_ALLOW_PREVIEW=0"
set "TOOLKIT_NO_LOG=0"
set "TOOLKIT_ALLOW_SCROLL=0"
set "TOOLKIT_TOOL_ARGS="
set "TOOLKIT_POSITIONAL1="
set "TOOLKIT_POSITIONAL_REST="
for %%S in (%TOOL_SWITCHES%) do set "TOOLKIT_SW_%%S="
set "TOOLKIT_PAUSED_FLAG=%TEMP%\tk_paused_%RANDOM%%RANDOM%_%RANDOM%.tmp"
set "TOOLKIT_REPLAY_FILE=%TEMP%\tk_replay_%RANDOM%%RANDOM%_%RANDOM%.txt"
if exist "%TOOLKIT_PAUSED_FLAG%" del /f /q "%TOOLKIT_PAUSED_FLAG%" >nul 2>&1
if exist "%TOOLKIT_REPLAY_FILE%" del /f /q "%TOOLKIT_REPLAY_FILE%" >nul 2>&1

:TK_PARSE
if "%~1"=="" goto TK_PARSE_DONE
set "TK_ARG=%~1"
if /I "%~1"=="/?" goto TK_HELP
if /I "%~1"=="-?" goto TK_HELP
if /I "%~1"=="/Help" goto TK_HELP
if /I "%~1"=="-Help" goto TK_HELP
if /I "%~1"=="/ForcePS5" (set "TOOLKIT_FORCE_PS5=1" & shift & goto TK_PARSE)
if /I "%~1"=="-ForcePS5" (set "TOOLKIT_FORCE_PS5=1" & shift & goto TK_PARSE)
if /I "%~1"=="/NonInteractive" (set "TOOLKIT_NONINTERACTIVE=1" & shift & goto TK_PARSE)
if /I "%~1"=="-NonInteractive" (set "TOOLKIT_NONINTERACTIVE=1" & shift & goto TK_PARSE)
if /I "%~1"=="/NoWT" (set "TOOLKIT_SKIP_WT_PROMPT=1" & shift & goto TK_PARSE)
if /I "%~1"=="-NoWT" (set "TOOLKIT_SKIP_WT_PROMPT=1" & shift & goto TK_PARSE)
if /I "%~1"=="/AllowPreview" (set "TOOLKIT_ALLOW_PREVIEW=1" & shift & goto TK_PARSE)
if /I "%~1"=="-AllowPreview" (set "TOOLKIT_ALLOW_PREVIEW=1" & shift & goto TK_PARSE)
if /I "%~1"=="/NoLog" (set "TOOLKIT_NO_LOG=1" & shift & goto TK_PARSE)
if /I "%~1"=="-NoLog" (set "TOOLKIT_NO_LOG=1" & shift & goto TK_PARSE)
if /I "%~1"=="/AllowScroll" (set "TOOLKIT_ALLOW_SCROLL=1" & shift & goto TK_PARSE)
if /I "%~1"=="-AllowScroll" (set "TOOLKIT_ALLOW_SCROLL=1" & shift & goto TK_PARSE)
if /I "%~1"=="/NoScroll" (shift & goto TK_PARSE)
if /I "%~1"=="-NoScroll" (shift & goto TK_PARSE)
set "TK_HIT="
for %%S in (%TOOL_SWITCHES%) do if /I "%~1"=="/%%S" set "TK_HIT=%%S"
for %%S in (%TOOL_SWITCHES%) do if /I "%~1"=="-%%S" set "TK_HIT=%%S"
if defined TK_HIT set "TOOLKIT_SW_%TK_HIT%=1"
if defined TK_HIT set "TOOLKIT_TOOL_ARGS=%TOOLKIT_TOOL_ARGS% /%TK_HIT%"
if defined TK_HIT (shift & goto TK_PARSE)
if "%TK_ARG:~0,1%"=="/" goto TK_UNKNOWN
if "%TK_ARG:~0,1%"=="-" goto TK_UNKNOWN
if not "%TOOL_ALLOW_POSITIONAL%"=="1" goto TK_UNKNOWN
set "TOOLKIT_POSITIONAL1=%~f1"
shift
:TK_POS_LOOP
if "%~1"=="" goto TK_PARSE_DONE
set "TOOLKIT_POSITIONAL_REST=%TOOLKIT_POSITIONAL_REST% %1"
shift
goto TK_POS_LOOP
:TK_UNKNOWN
echo [WARN] Unknown argument ignored: %1   ^(run with /? for the list^)
shift
goto TK_PARSE

:TK_HELP
echo %TOOL_NAME% v%TOOL_VERSION%
echo.
echo Usage: "%~nx0" [standard switches] [tool switches]
echo.
echo Standard switches (all toolkit scripts):
echo   /ForcePS5        Use Windows PowerShell 5.1 even if PowerShell 7 is installed
echo   /NonInteractive  No prompts or pauses; abort instead of asking for UAC
echo   /NoWT            Stay in this console; do not reopen in Windows Terminal
echo   /AllowPreview    Use PowerShell 7 PREVIEW (pre-release) without asking when no stable PowerShell 7 exists
echo   /NoLog           Do not write a log file
echo   /AllowScroll     Keep normal scrollback during the run (no-scroll screen off)
echo(  /?               Show this help
echo.
if defined TOOL_SWITCHES echo Tool switches: %TOOL_SWITCHES%  (prefix each with /)
if defined TOOL_SWITCHES echo.
echo Exit codes: 0 OK or warnings only, 1 error / not admin / cancelled,
echo             2 blocked or critical finding, 3+ tool-specific (see README).
exit /b 0

:TK_PARSE_DONE
set "TK_ARG="
set "TK_HIT="
set "PS_EXE=%PS5_EXE%"
set "TOOLKIT_PS_ENGINE=WindowsPowerShell5.1"
if "%TOOL_PS5_ONLY%"=="1" set "TOOLKIT_FORCE_PS5=1"
set "TK_PS7_EXE="
set "TK_PS7_TRUST="
:: PowerShell 7 search order: 1 MSI install, 2 Microsoft Store / MSIX execution alias, 3 the alias found by where.exe
:: (some Windows builds hide the alias from "if exist"), 4 the Store package folder (needs rights to list WindowsApps),
:: 5 PowerShell PREVIEW (MSI or Store alias), only when no stable build exists. Whatever is found is verified as
:: published by Microsoft, and a preview needs consent, before it is used (section 2b below).
if not "%TOOLKIT_FORCE_PS5%"=="1" if exist "%PF64%\PowerShell\7\pwsh.exe" set "TK_PS7_EXE=%PF64%\PowerShell\7\pwsh.exe"
if not "%TOOLKIT_FORCE_PS5%"=="1" if not defined TK_PS7_EXE if exist "%LOCALAPPDATA%\Microsoft\WindowsApps\pwsh.exe" set "TK_PS7_EXE=%LOCALAPPDATA%\Microsoft\WindowsApps\pwsh.exe"
if not "%TOOLKIT_FORCE_PS5%"=="1" if not defined TK_PS7_EXE for /f "delims=" %%P in ('"%SYS_DIR%\where.exe" "%LOCALAPPDATA%\Microsoft\WindowsApps:pwsh.exe" 2^>nul') do if not defined TK_PS7_EXE set "TK_PS7_EXE=%%P" & set "TK_PS7_TRUST=1"
if not "%TOOLKIT_FORCE_PS5%"=="1" if not defined TK_PS7_EXE for /f "delims=" %%P in ('dir /b /ad /o:n "%PF64%\WindowsApps\Microsoft.PowerShell_*__8wekyb3d8bbwe" 2^>nul') do if exist "%PF64%\WindowsApps\%%P\pwsh.exe" set "TK_PS7_EXE=%PF64%\WindowsApps\%%P\pwsh.exe"
if not "%TOOLKIT_FORCE_PS5%"=="1" if not defined TK_PS7_EXE if exist "%PF64%\PowerShell\7-preview\pwsh.exe" set "TK_PS7_EXE=%PF64%\PowerShell\7-preview\pwsh.exe"
if not "%TOOLKIT_FORCE_PS5%"=="1" if not defined TK_PS7_EXE if exist "%LOCALAPPDATA%\Microsoft\WindowsApps\pwsh-preview.exe" set "TK_PS7_EXE=%LOCALAPPDATA%\Microsoft\WindowsApps\pwsh-preview.exe"
if defined TK_PS7_EXE set "TOOLKIT_PS_ENGINE=PowerShell7"
if defined TK_PS7_EXE set "PS_EXE=%TK_PS7_EXE%"
set "TK_FWD="
if "%TOOLKIT_FORCE_PS5%"=="1" set "TK_FWD=%TK_FWD% /ForcePS5"
if "%TOOLKIT_ALLOW_PREVIEW%"=="1" set "TK_FWD=%TK_FWD% /AllowPreview"
if "%TOOLKIT_NO_LOG%"=="1" set "TK_FWD=%TK_FWD% /NoLog"
if "%TOOLKIT_ALLOW_SCROLL%"=="1" set "TK_FWD=%TK_FWD% /AllowScroll"
set "TK_FWD=%TK_FWD%%TOOLKIT_TOOL_ARGS%"

:: Lock PATH and working directory to System32 (no CWD / PATH binary hijacking)
set "PATH=%SYS_DIR%;%SystemRoot%\System32;%SystemRoot%;%SystemRoot%\System32\Wbem;%SystemRoot%\System32\WindowsPowerShell\v1.0"
cd /d "%SystemRoot%\System32" >nul 2>&1

if not exist "%PS5_EXE%" (
    echo [ERROR] Windows PowerShell was not found at: %PS5_EXE%
    if not "%TOOLKIT_NONINTERACTIVE%"=="1" pause
    exit /b 1
)

:: 0. FIND WINDOWS TERMINAL ONCE (the elevation below and the handoff after it both use it;
:: /NoWT and /NonInteractive never look for it)
set "TK_WT_EXE="
if "%TOOLKIT_SKIP_WT_PROMPT%"=="1" goto TK_WT_FOUND
if "%TOOLKIT_NONINTERACTIVE%"=="1" goto TK_WT_FOUND
if exist "%LOCALAPPDATA%\Microsoft\WindowsApps\wt.exe" set "TK_WT_EXE=%LOCALAPPDATA%\Microsoft\WindowsApps\wt.exe"
if not defined TK_WT_EXE if exist "%PF64%\Windows Terminal\wt.exe" set "TK_WT_EXE=%PF64%\Windows Terminal\wt.exe"
if not defined TK_WT_EXE if exist "%LOCALAPPDATA%\Programs\Windows Terminal\wt.exe" set "TK_WT_EXE=%LOCALAPPDATA%\Programs\Windows Terminal\wt.exe"
if not defined TK_WT_EXE for /f "delims=" %%P in ('"%SYS_DIR%\where.exe" "%LOCALAPPDATA%\Microsoft\WindowsApps:wt.exe" 2^>nul') do if not defined TK_WT_EXE set "TK_WT_EXE=%%P"
if not defined TK_WT_EXE for /f "delims=" %%P in ('dir /b /ad /o:n "%PF64%\WindowsApps\Microsoft.WindowsTerminal_*__8wekyb3d8bbwe" 2^>nul') do if exist "%PF64%\WindowsApps\%%P\wt.exe" set "TK_WT_EXE=%PF64%\WindowsApps\%%P\wt.exe"
:: Use Windows Terminal only when wt.exe is verified as published by Microsoft (signature, or the Microsoft Store package for the alias)
if defined TK_WT_EXE "%PS5_EXE%" -NoProfile -ExecutionPolicy Bypass -Command "$p = $env:TK_WT_EXE; $ms = '^CN=Microsoft Corporation(,|$)'; $ok = $false; try { $s = Get-AuthenticodeSignature -LiteralPath $p -ErrorAction Stop; if ($s.Status -eq 'Valid' -and $s.SignerCertificate.Subject -match $ms) { $ok = $true } } catch {}; if (-not $ok -and $p -like '*\WindowsApps\*') { try { $k = @(Get-AppxPackage -Name 'Microsoft.WindowsTerminal' -ErrorAction Stop | Where-Object { $_.PublisherId -eq '8wekyb3d8bbwe' -and $_.Publisher -match $ms }); if ($k.Count -gt 0) { $ok = $true } } catch {} }; if ($ok) { exit 0 } else { exit 20 }" >nul 2>&1
if defined TK_WT_EXE if "%ERRORLEVEL%"=="20" set "TK_WT_EXE="
:TK_WT_FOUND

:: 1. ADMINISTRATOR CHECK (fltmc, then High / System integrity SID)
set "IS_ADMIN=0"
"%SYS_DIR%\fltmc.exe" >nul 2>&1
if "%ERRORLEVEL%"=="0" set "IS_ADMIN=1"
if "%IS_ADMIN%"=="1" goto TK_ADMIN_OK
"%SYS_DIR%\whoami.exe" /groups 2>nul | "%SYS_DIR%\findstr.exe" /C:"S-1-16-12288" /C:"S-1-16-16384" >nul 2>&1
if "%ERRORLEVEL%"=="0" set "IS_ADMIN=1"
if "%IS_ADMIN%"=="1" goto TK_ADMIN_OK

if not "%TOOLKIT_NONINTERACTIVE%"=="1" goto TK_NOADMIN_ASK
:: Non-interactive: nobody can answer a UAC question. Write a short log (logs folder next to the
:: script, else %TEMP%) and show one line that points to it. Single-line ifs on purpose: a path
:: with a closing parenthesis would break a parenthesised block.
set "TK_ABORT_WHY=Not running as Administrator (non-interactive session, no elevation offered)."
call :TK_NOADMIN_LOG
if defined TK_LOGDIR echo [ABORTED] Not running as Administrator. Log: %TK_LOGDIR%\Launcher_Debug.log
if not defined TK_LOGDIR echo [ABORTED] Not running as Administrator. No log could be written.
exit /b 1
:TK_NOADMIN_ASK
echo [WARNING] This script was NOT launched as Administrator.
if defined TOOL_ADMIN_REASON echo           %TOOL_ADMIN_REASON%
if defined TOOL_ADMIN_REASON2 echo           %TOOL_ADMIN_REASON2%
echo.
if /I "%TOOL_UAC_DEFAULT%"=="N" (
    "%SYS_DIR%\choice.exe" /C YN /T 60 /D N /N /M "Elevate to Administrator via User Account Control (UAC) now? [Y/N] (Defaults to No in 60s): "
) else (
    "%SYS_DIR%\choice.exe" /C YN /T 60 /D Y /N /M "Elevate to Administrator via User Account Control (UAC) now? [Y/N] (Defaults to Yes in 60s): "
)
if not "%ERRORLEVEL%"=="1" (
    set "TK_ABORT_WHY=Elevation declined or timed out at the UAC question."
    call :TK_NOADMIN_LOG
    echo.
    echo [ABORTED] Elevation declined or timed out. Right-click the script and
    echo           select "Run as administrator" ^(or launch from an elevated prompt^).
    pause
    exit /b 1
)
:: Inline elevation of signed System32\cmd.exe: no temp files, args passed via env
"%PS5_EXE%" -NoProfile -ExecutionPolicy Bypass -Command ^
  "Set-StrictMode -Version 2.0; $sp = $env:SCRIPT_PATH; if ([string]::IsNullOrWhiteSpace($sp) -or -not (Test-Path -LiteralPath $sp) -or $sp.IndexOf([char]34) -ge 0) { exit 1 }; $q = [char]34; $inner = $q + $sp + $q + $env:TK_FWD;" ^
  "if ($env:TOOLKIT_SKIP_WT_PROMPT -eq '1') { $inner += ' /NoWT' }; if (-not [string]::IsNullOrEmpty($env:TOOLKIT_POSITIONAL1)) { $inner += ' ' + $q + $env:TOOLKIT_POSITIONAL1 + $q + $env:TOOLKIT_POSITIONAL_REST };" ^
  "$cmdExe = Join-Path ([Environment]::SystemDirectory) 'cmd.exe'; $wt = [string]$env:TK_WT_EXE;" ^
  "if ($wt.Length -gt 0) { try { $tt = [string]$env:TOOL_TITLE; if ([string]::IsNullOrWhiteSpace($tt)) { $tt = 'Toolkit' }; $rest = [string]$env:TK_FWD + ' ' + [string]$env:TOOLKIT_POSITIONAL1 + [string]$env:TOOLKIT_POSITIONAL_REST;" ^
  "$same = @([Security.Principal.WindowsIdentity]::GetCurrent().Groups | Where-Object { $_.Value -eq 'S-1-5-32-544' }).Count -gt 0;" ^
  "if ($same -and $sp -notmatch '[;\x5E&|<>\x25!\x22]' -and $rest -notmatch '[;\x5E&|<>\x25!]' -and $tt -notmatch '[;\x22]') { $a = ' /NoWT' + $env:TK_FWD; if (-not [string]::IsNullOrEmpty($env:TOOLKIT_POSITIONAL1)) { $a += ' ' + $q + $env:TOOLKIT_POSITIONAL1 + $q + $env:TOOLKIT_POSITIONAL_REST };" ^
  "$argStr = '-w new new-tab --title ' + $q + $tt + $q + ' -- ' + $q + $cmdExe + $q + ' /d /c call ' + $q + $sp + $q + $a;" ^
  "Start-Process -FilePath $wt -ArgumentList $argStr -WorkingDirectory ([Environment]::SystemDirectory) -Verb RunAs -ErrorAction Stop; Write-Host '[INFO] Opened an elevated Windows Terminal window. This window can be closed.'; exit 0 } } catch { $w = $_.Exception; if (($w -is [System.ComponentModel.Win32Exception]) -and $w.NativeErrorCode -eq 1223) { exit 1223 } } };" ^
  "try { $p = Start-Process -FilePath $cmdExe -ArgumentList ('/d /c ' + $q + $inner + $q) -WorkingDirectory ([Environment]::SystemDirectory) -Verb RunAs -PassThru -ErrorAction Stop } catch { exit 1223 };" ^
  "if ($null -eq $p) { exit 0 }; try { $null = $p.Handle; Write-Host '[INFO] Running in the elevated window. This window closes when it finishes.'; $p.WaitForExit(); $c = $p.ExitCode } catch { $c = 0 }; if ($null -eq $c -or [int]$c -eq 1223) { $c = 1 }; exit [int]$c"
set "TK_ELEV_EXIT=%ERRORLEVEL%"
if "%TK_ELEV_EXIT%"=="1223" (
    echo [ERROR] UAC elevation was cancelled, unavailable, or failed.
    pause
    exit /b 1
)
:: The elevated window's exit code (0 when it handed off to Windows Terminal; see README)
if "%TK_ELEV_EXIT%"=="-1073741510" set "TK_ELEV_EXIT=1"
exit /b %TK_ELEV_EXIT%
:: Writes logs\Launcher_Debug.log (one file, overwritten each time) before the payload exists.
:: Falls back to %TEMP%. Sets TK_LOGDIR to the folder used, or clears it when nothing was writable.
:: Records no computer, user or path names.
:TK_NOADMIN_LOG
set "TK_LOGDIR=%SCRIPT_DIR%logs"
if not exist "%TK_LOGDIR%\" md "%TK_LOGDIR%" >nul 2>&1
copy /y nul "%TK_LOGDIR%\Launcher_Debug.log" >nul 2>&1
if errorlevel 1 set "TK_LOGDIR=%TEMP%"
copy /y nul "%TK_LOGDIR%\Launcher_Debug.log" >nul 2>&1
if errorlevel 1 set "TK_LOGDIR="
if not defined TK_LOGDIR exit /b 1
>>"%TK_LOGDIR%\Launcher_Debug.log" echo Launcher log : written before the PowerShell payload started
>>"%TK_LOGDIR%\Launcher_Debug.log" echo Time         : %DATE% %TIME%
>>"%TK_LOGDIR%\Launcher_Debug.log" echo Tool         : %TOOL_NAME% v%TOOL_VERSION%
>>"%TK_LOGDIR%\Launcher_Debug.log" echo Result       : ABORTED, exit code 1
>>"%TK_LOGDIR%\Launcher_Debug.log" echo Reason       : %TK_ABORT_WHY%
if defined TOOL_ADMIN_REASON >>"%TK_LOGDIR%\Launcher_Debug.log" echo Needs admin   : %TOOL_ADMIN_REASON%
if defined TOOL_ADMIN_REASON2 >>"%TK_LOGDIR%\Launcher_Debug.log" echo Needs admin   : %TOOL_ADMIN_REASON2%
>>"%TK_LOGDIR%\Launcher_Debug.log" echo Next step    : run this script from an elevated window, or accept the UAC question.
exit /b 0

:TK_ADMIN_OK
:: 2. WINDOWS TERMINAL HANDOFF (keeps elevation; /NoWT or /NonInteractive skip it)
if defined WT_SESSION goto TK_WT_DONE
if "%TOOLKIT_SKIP_WT_PROMPT%"=="1" goto TK_WT_DONE
if "%TOOLKIT_NONINTERACTIVE%"=="1" goto TK_WT_DONE
if not defined TK_WT_EXE goto TK_WT_DONE
:: Always System32\cmd.exe inside 64-bit wt.exe, '--' separator, refuse wt/cmd metacharacters
"%PS5_EXE%" -NoProfile -ExecutionPolicy Bypass -Command ^
  "Set-StrictMode -Version 2.0; $sp = $env:SCRIPT_PATH; $tt = [string]$env:TOOL_TITLE; $rest = [string]$env:TK_FWD + ' ' + [string]$env:TOOLKIT_POSITIONAL1 + [string]$env:TOOLKIT_POSITIONAL_REST;" ^
  "if ([string]::IsNullOrWhiteSpace($sp) -or -not (Test-Path -LiteralPath $sp) -or $sp -match '[;\x5E&|<>\x25!\x22]' -or $rest -match '[;\x5E&|<>\x25!]' -or $tt -match '[;\x22]') { exit 2 }; $q = [char]34;" ^
  "$a = ' /NoWT' + $env:TK_FWD; if (-not [string]::IsNullOrEmpty($env:TOOLKIT_POSITIONAL1)) { $a += ' ' + $q + $env:TOOLKIT_POSITIONAL1 + $q + $env:TOOLKIT_POSITIONAL_REST };" ^
  "if ([string]::IsNullOrWhiteSpace($tt)) { $tt = 'Toolkit' }; $cmdExe = Join-Path ([Environment]::SystemDirectory) 'cmd.exe';" ^
  "$argStr = '-w new new-tab --title ' + $q + $tt + $q + ' -- ' + $q + $cmdExe + $q + ' /d /c call ' + $q + $sp + $q + $a;" ^
  "try { Start-Process -FilePath $env:TK_WT_EXE -ArgumentList $argStr -WorkingDirectory ([Environment]::SystemDirectory) -ErrorAction Stop } catch { exit 3 }" >nul 2>&1
if "%ERRORLEVEL%"=="0" exit /b 0
echo [INFO] Unable to launch Windows Terminal; continuing in the current console.

:TK_WT_DONE
:: 2b. VERIFY THE POWERSHELL 7 FOUND ABOVE (runs only in the instance that will run the payload, so a UAC
:: relaunch or the Windows Terminal handoff does not ask twice). Exit 0 = Microsoft stable, 10 = Microsoft
:: PREVIEW, 20 = could not be verified as published by Microsoft.
if not defined TK_PS7_EXE goto TK_PS7_CHECKED
"%PS5_EXE%" -NoProfile -ExecutionPolicy Bypass -Command "$p = $env:TK_PS7_EXE; $ms = '^CN=Microsoft Corporation(,|$)'; $ok = $false; $pre = ($p -match '\\7-preview\\|pwsh-preview\.exe'); try { $s = Get-AuthenticodeSignature -LiteralPath $p -ErrorAction Stop; if ($s.Status -eq 'Valid' -and $s.SignerCertificate.Subject -match $ms) { $ok = $true } } catch {}; if (-not $ok -and $p -like '*\WindowsApps\*') { try { $k = @(Get-AppxPackage -Name 'Microsoft.PowerShell*' -ErrorAction Stop | Where-Object { $_.PublisherId -eq '8wekyb3d8bbwe' -and $_.Publisher -match $ms }); if ($k.Count -gt 0) { $ok = $true } } catch {} }; if ($ok -and -not $pre) { try { $v = (Get-Item -LiteralPath $p -ErrorAction Stop).VersionInfo.ProductVersion; if ($v -match '-(preview|rc)') { $pre = $true } } catch {} }; if (-not $ok) { exit 20 }; if ($pre) { exit 10 }; exit 0" >nul 2>&1
set "TK_PS7_RC=%ERRORLEVEL%"
if "%TK_PS7_RC%"=="0" goto TK_PS7_CHECKED
if "%TK_PS7_RC%"=="10" goto TK_PS7_PREVIEW
echo [WARN] A PowerShell 7 was found but could not be verified as published by Microsoft, so it is not used.
echo        Falling back to Windows PowerShell 5.1.
goto TK_PS7_FALLBACK
:TK_PS7_PREVIEW
echo [WARN] Only PowerShell 7 PREVIEW was found. Preview builds are pre-release and may be unstable.
if "%TOOLKIT_ALLOW_PREVIEW%"=="1" goto TK_PS7_CHECKED
if "%TOOLKIT_NONINTERACTIVE%"=="1" (
    echo        Falling back to Windows PowerShell 5.1 ^(use /AllowPreview to run on the preview^).
    goto TK_PS7_FALLBACK
)
"%SYS_DIR%\choice.exe" /C YN /T 20 /D N /N /M "Use the preview anyway? [Y/N] (Defaults to No in 20s: Windows PowerShell 5.1 is used): "
if "%ERRORLEVEL%"=="1" goto TK_PS7_CHECKED
echo        Falling back to Windows PowerShell 5.1.
:TK_PS7_FALLBACK
set "TK_PS7_EXE="
set "TK_PS7_TRUST="
set "TOOLKIT_PS_ENGINE=WindowsPowerShell5.1"
set "PS_EXE=%PS5_EXE%"
:TK_PS7_CHECKED

:: 3. TOOL ADAPTER (maps TOOLKIT_* to the payload's own names), then the payload
call :TOOL_ADAPTER
if not exist "%PS_EXE%" if not defined TK_PS7_TRUST set "PS_EXE=%PS5_EXE%"
"%PS_EXE%" -NoProfile -ExecutionPolicy Bypass -Command ^
  "if ($ExecutionContext.SessionState.LanguageMode -ne 'FullLanguage') { Write-Host ('[ERROR] PowerShell is running in ' + $ExecutionContext.SessionState.LanguageMode + ' mode (an AppLocker or Windows Defender Application Control policy). This tool needs FullLanguage mode; ask the administrator of this PC to allow it.') -ForegroundColor Red; exit 1 };" ^
  "try { $tp = [System.IO.Path]::GetTempPath(); $old = [DateTime]::Now.AddDays(-1); foreach ($pat in @('tk_paused_*.tmp', 'tk_replay_*.txt', 'tk_proc_*.out', 'tk_proc_*.err')) { foreach ($f in [System.IO.Directory]::GetFiles($tp, $pat)) { if ([System.IO.File]::GetLastWriteTime($f) -lt $old) { try { [System.IO.File]::Delete($f) } catch {} } } } } catch {};" ^
  "$global:TOOLKIT_EXIT_CODE = $null; try { if (-not [string]::IsNullOrWhiteSpace($env:TOOL_TITLE)) { $Host.UI.RawUI.WindowTitle = $env:TOOL_TITLE } } catch {}; $p = $env:SCRIPT_PATH;" ^
  "$lines = [System.IO.File]::ReadAllLines($p, [System.Text.Encoding]::ASCII); $m = '#' + '===PS1_START==='; $idx = [Array]::IndexOf($lines, $m);" ^
  "if ($idx -lt 0) { [Console]::Error.WriteLine('[ERROR] Embedded payload marker not found.'); exit 1 }; $code = ($lines[($idx + 1)..($lines.Length - 1)] -join [Environment]::NewLine);" ^
  "try { & ([ScriptBlock]::Create($code)) } catch { Write-Host ('[ERROR] ' + $_.Exception.Message) -ForegroundColor Red; exit 1 }; if ($null -ne $global:TOOLKIT_EXIT_CODE) { exit [int]$global:TOOLKIT_EXIT_CODE };" ^
  "exit [int]$env:TOOL_DEFAULT_EXIT"
set "PS_EXIT=%ERRORLEVEL%"
:: Ctrl+C / Ctrl+Break end PowerShell with STATUS_CONTROL_C_EXIT (0xC000013A): report it as 1 (cancelled)
if "%PS_EXIT%"=="-1073741510" set "PS_EXIT=1"

:: 4. SAFETY NET: PowerShell ended while the no-scroll screen was still active
:: (crash or forced exit). Leave the alternate buffer, then replay the output
:: into the normal buffer so it can be scrolled and copied.
if not exist "%TOOLKIT_REPLAY_FILE%" goto TK_REPLAY_DONE
"%PS5_EXE%" -NoProfile -ExecutionPolicy Bypass -Command "try { [Console]::Write([string][char]27 + '[?1049l') } catch {}"
echo.
echo [INFO] The run ended before the screen was restored. Its output is repeated
echo        below so you can scroll back and copy it.
echo ----------------------------------------------------------------------------
:: The file is UTF-8 (event messages on non-English Windows are not ASCII); "type" would print
:: it in the OEM code page, so PowerShell prints it and "type" is only the fallback.
"%PS5_EXE%" -NoProfile -ExecutionPolicy Bypass -Command "try { Write-Host ([System.IO.File]::ReadAllText($env:TOOLKIT_REPLAY_FILE, [System.Text.Encoding]::UTF8)) } catch { exit 1 }"
if errorlevel 1 type "%TOOLKIT_REPLAY_FILE%"
echo ----------------------------------------------------------------------------
del /f /q "%TOOLKIT_REPLAY_FILE%" >nul 2>&1
:TK_REPLAY_DONE

if not "%PS_EXIT%"=="0" (
    echo.
    echo [WARN] Script exited with code %PS_EXIT%.
)
if exist "%TOOLKIT_PAUSED_FLAG%" (
    del /f /q "%TOOLKIT_PAUSED_FLAG%" >nul 2>&1
) else (
    if not "%TOOLKIT_NONINTERACTIVE%"=="1" (
        echo.
        echo Press any key to close this window...
        pause >nul
    )
)
exit /b %PS_EXIT%
:: <<< LAUNCHER v1

:TOOL_ADAPTER
:: Map TOOLKIT_* to the payload's own variable names here (example below).
set "DEMO_NONINTERACTIVE=%TOOLKIT_NONINTERACTIVE%"
goto :eof

#===PS1_START===
Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'

# Shared components are embedded below by: node tools/sync-components.mjs
# >>> COMPONENT components/core/Toolkit-SafeHelpers.ps1
# ============================================================================
# Component : Toolkit-SafeHelpers
# Version   : 1.2.0
# Requires  : Windows PowerShell 5.1 or PowerShell 7.x, Set-StrictMode 2.0 safe
# Depends on: nothing
# Purpose   : Small StrictMode-safe building blocks used by every tool.
#               Get-ToolkitSafeProperty     - read a property without throwing
#               Get-ToolkitItemCount        - count $null / scalar / array safely
#               Invoke-ToolkitNativeCommand - run an .exe, capture stdout+stderr
#                                             and the exit code without PS 5.1
#                                             NativeCommandError under
#                                             ErrorActionPreference = Stop
#               Test-ToolkitAdministrator   - elevated token check
#               Test-ToolkitInteractiveSession - safe to prompt the user?
#               Get-ToolkitRegValue         - read one registry value or a default
#               Get-ToolkitRegistryItem     - all values of a key, 64-bit view (1.1.0)
#               Test-ToolkitRegistryKey     - key exists, 64-bit view (1.1.0)
#             1.2.0: Invoke-ToolkitNativeCommand writes the command line, exit code,
#             duration and output size to the run log (Write-ToolkitTrace from
#             Toolkit-Log, when that component is present; nothing is shown on screen).
#             1.1.0: a 32-bit PowerShell on 64-bit Windows sees HKLM\SOFTWARE
#             through WOW6432Node, where CurrentVersion lacks values such as
#             UBR and InstallDate and the servicing keys do not exist. The two
#             new functions always read the native (64-bit) view, and
#             Get-ToolkitRegValue now uses them.
# Source    : Windows11-EventViewer-Diagnostic v2.5.0 (Common-Helpers.ps1),
#             and Audit Mode v3.1.0 (Get-RegVal), renamed with the Toolkit-
#             prefix. Behaviour is unchanged.
# ============================================================================
Set-StrictMode -Version 2.0

function Get-ToolkitSafeProperty {
    param(
        [Parameter(Mandatory = $false)]
        $InputObject,
        [Parameter(Mandatory = $true)]
        [string]$PropertyName,
        [Parameter(Mandatory = $false)]
        $DefaultValue = $null
    )
    if ($null -eq $InputObject) { return $DefaultValue }
    $prop = $InputObject.PSObject.Properties[$PropertyName]
    if ($null -eq $prop) { return $DefaultValue }
    if ($null -eq $prop.Value) { return $DefaultValue }
    return $prop.Value
}

function Get-ToolkitItemCount {
    param(
        [Parameter(Mandatory = $false)]
        $Items
    )
    if ($null -eq $Items) { return 0 }
    if ($Items -is [System.Array]) { return $Items.Count }
    if ($Items -is [System.Collections.ICollection]) { return $Items.Count }
    return 1
}

function Invoke-ToolkitNativeCommand {
    param(
        [Parameter(Mandatory = $true)]
        [string]$FilePath,
        [Parameter(Mandatory = $false)]
        [string[]]$Arguments = @()
    )
    $prevEap = $ErrorActionPreference
    $lines = New-Object System.Collections.Generic.List[string]
    $code = -1
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    try {
        $ErrorActionPreference = 'Continue'
        $rawOut = @(& $FilePath @Arguments 2>&1)
        $code = $LASTEXITCODE
        foreach ($item in $rawOut) {
            if ($null -ne $item) {
                $lines.Add([string]$item)
            }
        }
    } catch {
        $lines.Add($_.Exception.Message)
        if ($code -eq 0 -or $code -eq -1) { $code = 1 }
    } finally {
        $ErrorActionPreference = $prevEap
    }
    if (Test-Path -LiteralPath 'Function:\Write-ToolkitTrace') {
        Write-ToolkitTrace 'CMD' ($FilePath + ' ' + ($Arguments -join ' ') + ' => exit ' + $code + ', ' + $lines.Count + ' line(s), ' + [int]$sw.Elapsed.TotalMilliseconds + ' ms')
    }
    return [PSCustomObject]@{
        ExitCode = $code
        Output   = @($lines.ToArray())
    }
}

function Test-ToolkitAdministrator {
    try {
        $id = [Security.Principal.WindowsIdentity]::GetCurrent()
        $principal = New-Object Security.Principal.WindowsPrincipal($id)
        return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    } catch {
        return $false
    }
}

function Test-ToolkitInteractiveSession {
    if ($env:TOOLKIT_NONINTERACTIVE -eq '1') { return $false }
    try {
        if (-not [Environment]::UserInteractive) { return $false }
        if ([Console]::IsInputRedirected) { return $false }
        return $true
    } catch {
        return $false
    }
}

function ConvertTo-ToolkitNativeRegPath {
    param([string]$Path)
    $m = [regex]::Match($Path, '^(?i)(HKLM|HKEY_LOCAL_MACHINE|HKCU|HKEY_CURRENT_USER):?\\(.*)$')
    if (-not $m.Success) { return $null }
    $hive = [Microsoft.Win32.RegistryHive]::LocalMachine
    if ($m.Groups[1].Value -match '^(?i)HKCU|HKEY_CURRENT_USER$') { $hive = [Microsoft.Win32.RegistryHive]::CurrentUser }
    return @($hive, $m.Groups[2].Value.TrimEnd('\'))
}

function Open-ToolkitNativeRegKey {
    param([string]$Path)
    $parts = ConvertTo-ToolkitNativeRegPath -Path $Path
    if ($null -eq $parts) { return $null }
    $view = [Microsoft.Win32.RegistryView]::Default
    if ([Environment]::Is64BitOperatingSystem) { $view = [Microsoft.Win32.RegistryView]::Registry64 }
    $base = [Microsoft.Win32.RegistryKey]::OpenBaseKey($parts[0], $view)
    try {
        return $base.OpenSubKey($parts[1], $false)
    } finally {
        $base.Dispose()
    }
}

function Test-ToolkitRegistryKey {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Path
    )
    try {
        $k = Open-ToolkitNativeRegKey -Path $Path
        if ($null -eq $k) {
            if ($null -eq (ConvertTo-ToolkitNativeRegPath -Path $Path)) { return (Test-Path -LiteralPath $Path) }
            return $false
        }
        $k.Dispose()
        return $true
    } catch {
        return (Test-Path -LiteralPath $Path)
    }
}

function Get-ToolkitRegistryItem {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Path
    )
    try {
        $k = Open-ToolkitNativeRegKey -Path $Path
        if ($null -eq $k) {
            if ($null -eq (ConvertTo-ToolkitNativeRegPath -Path $Path)) {
                return (Get-ItemProperty -LiteralPath $Path -ErrorAction Stop)
            }
            return $null
        }
        try {
            $h = [ordered]@{}
            foreach ($n in $k.GetValueNames()) {
                $key = $n
                if ([string]::IsNullOrEmpty($key)) { $key = '(default)' }
                $h[$key] = $k.GetValue($n, $null, [Microsoft.Win32.RegistryValueOptions]::None)
            }
            return [PSCustomObject]$h
        } finally {
            $k.Dispose()
        }
    } catch {
        try { return (Get-ItemProperty -LiteralPath $Path -ErrorAction Stop) } catch { return $null }
    }
}

function Get-ToolkitRegValue {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Path,
        [Parameter(Mandatory = $true)]
        [string]$Name,
        [Parameter(Mandatory = $false)]
        $DefaultValue = $null
    )
    $item = Get-ToolkitRegistryItem -Path $Path
    if ($null -eq $item) { return $DefaultValue }
    return (Get-ToolkitSafeProperty -InputObject $item -PropertyName $Name -DefaultValue $DefaultValue)
}
# <<< COMPONENT components/core/Toolkit-SafeHelpers.ps1
# >>> COMPONENT components/console/Toolkit-Confirm.ps1
# ============================================================================
# Component : Toolkit-Confirm
# Version   : 1.0.1
# Requires  : Windows PowerShell 5.1 or PowerShell 7.x, Set-StrictMode 2.0 safe
# Depends on: optional console/Toolkit-Activity.ps1 (title and taskbar show
#             WAITING FOR INPUT while the prompt is open)
# Purpose   : Typed-word confirmation for actions that could cause problems on
#             the system (repairs, reboots, policy or firmware changes, Sysprep,
#             BitLocker suspension). The operator must type a caller-chosen word
#             such as REPAIR or RESTART and press ENTER. A single stray key,
#             ENTER on its own, or a timeout never confirms.
#               Read-ToolkitTypedConfirmation - returns $true or $false
#
# Rules
#   - Returns a plain [bool]. $true only when the typed text equals -Word
#     (case-insensitive, surrounding spaces ignored).
#   - ESC, an empty ENTER, a timeout, or -MaxAttempts wrong answers return
#     $false. Ctrl+C keeps its normal meaning (stops the script).
#   - Non-interactive runs (-NonInteractive $true, TOOLKIT_NONINTERACTIVE=1,
#     redirected input, no console) return $false, so unattended runs skip
#     risky steps by default. To pre-approve one step in an unattended run, set
#     the environment variable TOOLKIT_CONFIRM to the same word before starting
#     the tool (for example: set TOOLKIT_CONFIRM=REPAIR). Only that word is
#     approved; any other risky step is still skipped.
#   - Keys typed before the prompt appeared are discarded first, so type-ahead
#     cannot answer it.
#   - The prompt and the outcome are written with Write-Host, so they appear in
#     the log, the transcript and the scrollback replay. The typed text itself
#     is echoed on screen only.
# ============================================================================
Set-StrictMode -Version 2.0

function Test-ToolkitConfirmConsole {
    if ($env:TOOLKIT_NONINTERACTIVE -eq '1') { return $false }
    try {
        if (-not [Environment]::UserInteractive) { return $false }
        if ([Console]::IsInputRedirected) { return $false }
        [void][Console]::KeyAvailable
        return $true
    } catch {
        return $false
    }
}

function Read-ToolkitTypedConfirmation {
    [CmdletBinding()]
    [OutputType([bool])]
    param(
        [Parameter(Mandatory = $true)]
        [ValidatePattern('^[A-Za-z0-9]{3,24}$')]
        [string]$Word,

        [Parameter(Mandatory = $true)]
        [Alias('Action')]
        [string]$Prompt,

        [Parameter(Mandatory = $false)]
        [AllowEmptyCollection()]
        [string[]]$Details = @(),

        [Parameter(Mandatory = $false)]
        [ValidateRange(0, 3600)]
        [int]$TimeoutSeconds = 300,

        [Parameter(Mandatory = $false)]
        [ValidateRange(1, 10)]
        [int]$MaxAttempts = 3,

        [Parameter(Mandatory = $false)]
        [bool]$NonInteractive = $false
    )

    $wordUpper = $Word.ToUpperInvariant()
    $rule = '----------------------------------------------------------------------------'

    $interactive = (-not $NonInteractive) -and (Test-ToolkitConfirmConsole)
    if (-not $interactive) {
        $pre = [string]$env:TOOLKIT_CONFIRM
        if (-not [string]::IsNullOrWhiteSpace($pre) -and $pre.Trim().ToUpperInvariant() -eq $wordUpper) {
            Write-Host ('[CONFIRMED] ' + $Prompt + ' (pre-approved: TOOLKIT_CONFIRM=' + $wordUpper + ')') -ForegroundColor Yellow
            return $true
        }
        Write-Host ('[SKIPPED] ' + $Prompt) -ForegroundColor Yellow
        Write-Host ('          This step needs the typed word ' + $wordUpper + ' and the run is non-interactive.') -ForegroundColor Yellow
        Write-Host ('          To allow it unattended, set TOOLKIT_CONFIRM=' + $wordUpper + ' before starting the tool.') -ForegroundColor Yellow
        return $false
    }

    Write-Host ''
    Write-Host $rule -ForegroundColor Yellow
    Write-Host ' CONFIRMATION REQUIRED' -ForegroundColor Yellow
    Write-Host (' ' + $Prompt) -ForegroundColor White
    foreach ($d in @($Details)) {
        if (-not [string]::IsNullOrWhiteSpace($d)) { Write-Host ('   - ' + $d) -ForegroundColor Gray }
    }
    Write-Host $rule -ForegroundColor Yellow

    $waitCmd = Get-Command -Name Set-ToolkitActivityWaiting -CommandType Function -ErrorAction SilentlyContinue
    if ($null -ne $waitCmd) { try { Set-ToolkitActivityWaiting -Waiting $true } catch {} }
    try {
        return (Read-ToolkitConfirmAttempts -WordUpper $wordUpper -Prompt $Prompt -TimeoutSeconds $TimeoutSeconds -MaxAttempts $MaxAttempts)
    } finally {
        if ($null -ne $waitCmd) { try { Set-ToolkitActivityWaiting -Waiting $false } catch {} }
    }
}

function Read-ToolkitConfirmAttempts {
    param(
        [string]$WordUpper,
        [string]$Prompt,
        [int]$TimeoutSeconds,
        [int]$MaxAttempts
    )
    $attempt = 0
    while ($attempt -lt $MaxAttempts) {
        $attempt++
        $hint = ' Type ' + $wordUpper + ' and press ENTER to continue. ESC or ENTER alone cancels'
        if ($TimeoutSeconds -gt 0) { $hint += ' (cancels after ' + $TimeoutSeconds + 's)' }
        Write-Host ($hint + '.') -ForegroundColor Yellow
        $answer = Read-ToolkitConfirmLine -TimeoutSeconds $TimeoutSeconds -Label ('Type ' + $wordUpper + ': ')
        if ($null -eq $answer) {
            Write-Host '[CANCELLED] No confirmation given. The step was skipped.' -ForegroundColor Yellow
            return $false
        }
        $clean = $answer.Trim()
        if ($clean.Length -eq 0) {
            Write-Host '[CANCELLED] Nothing was typed. The step was skipped.' -ForegroundColor Yellow
            return $false
        }
        if ($clean.ToUpperInvariant() -eq $wordUpper) {
            Write-Host ('[CONFIRMED] ' + $Prompt) -ForegroundColor Green
            return $true
        }
        $left = $MaxAttempts - $attempt
        if ($left -gt 0) {
            Write-Host ('[WARN] That does not match ' + $wordUpper + '. ' + $left + ' attempt(s) left.') -ForegroundColor Yellow
        }
    }
    Write-Host '[CANCELLED] The word did not match. The step was skipped.' -ForegroundColor Yellow
    return $false
}

# Reads one line with ESC-to-cancel and an optional timeout. Returns the typed
# text, or $null on ESC / timeout. Falls back to Read-Host when the console key
# APIs are not available (for example in the PowerShell ISE).
function Read-ToolkitConfirmLine {
    param(
        [int]$TimeoutSeconds = 0,
        [string]$Label = '> '
    )
    try {
        while ([Console]::KeyAvailable) { [void][Console]::ReadKey($true) }
    } catch {
        try { return [string](Read-Host $Label.TrimEnd(':', ' ')) } catch { return $null }
    }

    [Console]::Write($Label)
    $sb = New-Object System.Text.StringBuilder
    $deadline = $null
    if ($TimeoutSeconds -gt 0) { $deadline = (Get-Date).AddSeconds($TimeoutSeconds) }
    while ($true) {
        if (-not [Console]::KeyAvailable) {
            if ($null -ne $deadline -and (Get-Date) -ge $deadline) {
                [Console]::WriteLine('')
                return $null
            }
            Start-Sleep -Milliseconds 50
            continue
        }
        $k = [Console]::ReadKey($true)
        if ($k.Key -eq [ConsoleKey]::Enter) {
            [Console]::WriteLine('')
            return $sb.ToString()
        }
        if ($k.Key -eq [ConsoleKey]::Escape) {
            [Console]::WriteLine('')
            return $null
        }
        if ($k.Key -eq [ConsoleKey]::Backspace) {
            if ($sb.Length -gt 0) {
                [void]$sb.Remove($sb.Length - 1, 1)
                [Console]::Write(([string][char]8 + ' ' + [string][char]8))
            }
            continue
        }
        $ch = $k.KeyChar
        if ([int]$ch -ge 32 -and [int]$ch -lt 127 -and $sb.Length -lt 64) {
            [void]$sb.Append($ch)
            [Console]::Write([string]$ch)
        }
    }
}
# <<< COMPONENT components/console/Toolkit-Confirm.ps1
# >>> COMPONENT components/system/Toolkit-MemoryCheck.ps1
# ============================================================================
# Component : Toolkit-MemoryCheck
# Version   : 1.0.1
# Requires  : Windows PowerShell 5.1 or PowerShell 7.x, Set-StrictMode 2.0 safe
# Depends on: nothing (read-only)
# Purpose   : Free-RAM check before a tool starts heavy work. It WARNS and
#             returns an object; it never blocks or exits. The caller decides
#             what to do with the result.
#               Get-ToolkitMemoryStatus - available / total physical memory and
#                                         available commit, in MB
#               Test-ToolkitFreeMemory  - compare with a minimum (and optional
#                                         recommended) value and print one line
#
# Data source: Win32_OperatingSystem (FreePhysicalMemory = physical memory
# "currently unused and available", TotalVisibleMemorySize, and
# FreeVirtualMemory = virtual memory currently unused and available). WMI
# reports all three in kilobytes. Fallbacks: Get-WmiObject (Windows PowerShell 5.1) and
# Microsoft.VisualBasic.Devices.ComputerInfo.
#
# Thresholds are per tool. The values in README.md are toolkit guidance from
# testing, not Microsoft-published requirements (Windows 11 itself requires
# 4 GB of installed RAM).
# ============================================================================
Set-StrictMode -Version 2.0

function Get-ToolkitMemoryStatus {
    [CmdletBinding()]
    param()
    $result = [ordered]@{
        FreeMB        = -1
        TotalMB       = -1
        FreePercent   = -1
        CommitFreeMB  = -1
        Source        = ''
        Error         = ''
    }

    $os = $null
    try {
        $os = Get-CimInstance -ClassName Win32_OperatingSystem -OperationTimeoutSec 20 -ErrorAction Stop
        $result.Source = 'Win32_OperatingSystem (CIM)'
    } catch {
        $result.Error = $_.Exception.Message
        if (Get-Command -Name Get-WmiObject -ErrorAction SilentlyContinue) {
            try {
                $os = Get-WmiObject -Class Win32_OperatingSystem -ErrorAction Stop
                $result.Source = 'Win32_OperatingSystem (WMI)'
                $result.Error = ''
            } catch {
                $result.Error = $_.Exception.Message
            }
        }
    }

    if ($null -ne $os) {
        try {
            $result.FreeMB  = [int64][Math]::Floor([double]$os.FreePhysicalMemory / 1024)
            $result.TotalMB = [int64][Math]::Floor([double]$os.TotalVisibleMemorySize / 1024)
            $p = $os.PSObject.Properties['FreeVirtualMemory']
            if ($null -ne $p -and $null -ne $p.Value) {
                $result.CommitFreeMB = [int64][Math]::Floor([double]$p.Value / 1024)
            }
        } catch {
            $result.Error = $_.Exception.Message
            $result.FreeMB = -1
        }
    }

    if ($result.FreeMB -lt 0 -or $result.TotalMB -le 0) {
        try {
            Add-Type -AssemblyName Microsoft.VisualBasic -ErrorAction Stop
            $ci = New-Object Microsoft.VisualBasic.Devices.ComputerInfo
            $result.FreeMB  = [int64][Math]::Floor([double]$ci.AvailablePhysicalMemory / 1MB)
            $result.TotalMB = [int64][Math]::Floor([double]$ci.TotalPhysicalMemory / 1MB)
            $result.Source  = 'Microsoft.VisualBasic.Devices.ComputerInfo'
            $result.Error   = ''
        } catch {
            if ([string]::IsNullOrEmpty($result.Error)) { $result.Error = $_.Exception.Message }
        }
    }

    if ($result.FreeMB -ge 0 -and $result.TotalMB -gt 0) {
        $result.FreePercent = [int][Math]::Round(100.0 * $result.FreeMB / $result.TotalMB)
    }
    return [PSCustomObject]$result
}

function Test-ToolkitFreeMemory {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [ValidateRange(64, 1048576)]
        [int]$MinimumMB,

        [Parameter(Mandatory = $false)]
        [ValidateRange(0, 1048576)]
        [int]$RecommendedMB = 0,

        [Parameter(Mandatory = $false)]
        [string]$Purpose = 'this tool',

        [Parameter(Mandatory = $false)]
        [switch]$Quiet
    )
    $st = Get-ToolkitMemoryStatus
    $rec = [Math]::Max($RecommendedMB, $MinimumMB)

    $level = 'OK'
    $met = $true
    $msg = ''
    if ($st.FreeMB -lt 0) {
        $level = 'Unknown'
        $why = ([string]$st.Error -split "`r?`n")[0]
        $msg = 'Free memory could not be read (' + $why + '); continuing without the memory check.'
    } elseif ($st.TotalMB -lt $MinimumMB) {
        $level = 'BelowMinimum'
        $met = $false
        $msg = 'This PC has ' + $st.TotalMB + ' MB of RAM in total, less than the ' + $MinimumMB + ' MB that ' + $Purpose + ' needs. It may run very slowly or fail.'
    } elseif ($st.FreeMB -lt $MinimumMB) {
        $level = 'BelowMinimum'
        $met = $false
        $msg = 'Only ' + $st.FreeMB + ' MB of ' + $st.TotalMB + ' MB RAM is free; ' + $Purpose + ' needs at least ' + $MinimumMB + ' MB. Close other programs (browsers, games, virtual machines) or restart, then run it again.'
    } elseif ($st.FreeMB -lt $rec) {
        $level = 'Low'
        $msg = [string]$st.FreeMB + ' MB of ' + $st.TotalMB + ' MB RAM is free, below the ' + $rec + ' MB recommended for ' + $Purpose + '. It will run but may be slow.'
    } else {
        $msg = [string]$st.FreeMB + ' MB of ' + $st.TotalMB + ' MB RAM is free (minimum ' + $MinimumMB + ' MB).'
    }

    if (-not $Quiet) {
        switch ($level) {
            'OK'           { Write-Host ('[PASS] Memory: ' + $msg) -ForegroundColor Green }
            'Low'          { Write-Host ('[WARN] Memory: ' + $msg) -ForegroundColor Yellow }
            'BelowMinimum' { Write-Host ('[WARN] Memory: ' + $msg) -ForegroundColor Yellow }
            default        { Write-Host ('[INFO] Memory: ' + $msg) -ForegroundColor Gray }
        }
    }

    return [PSCustomObject]@{
        FreeMB        = $st.FreeMB
        TotalMB       = $st.TotalMB
        CommitFreeMB  = $st.CommitFreeMB
        MinimumMB     = $MinimumMB
        RecommendedMB = $rec
        Met           = $met
        Level         = $level
        Message       = $msg
        Source        = $st.Source
    }
}
# <<< COMPONENT components/system/Toolkit-MemoryCheck.ps1


Write-Host ($env:TOOL_NAME + ' v' + $env:TOOL_VERSION + ' (' + $env:TOOLKIT_PS_ENGINE + ', launcher v' + $env:TOOLKIT_LAUNCHER_VERSION + ')')
Write-Host ('  NonInteractive=' + $env:TOOLKIT_NONINTERACTIVE + ' NoLog=' + $env:TOOLKIT_NO_LOG + ' AllowScroll=' + $env:TOOLKIT_ALLOW_SCROLL + ' ForcePS5=' + $env:TOOLKIT_FORCE_PS5)
Write-Host ('  Tool switches:' + $env:TOOLKIT_TOOL_ARGS)

if ($env:TOOLKIT_SW_Fail -eq '1') {
    Write-Host '[CRITICAL] Demo critical finding (/Fail).' -ForegroundColor Red
    $global:TOOLKIT_EXIT_CODE = 2
    return
}
if ($env:TOOLKIT_SW_Warn -eq '1') {
    Write-Host '[WARN] Demo warning (/Warn). Warnings still exit 0.' -ForegroundColor Yellow
}
$mem = Test-ToolkitFreeMemory -MinimumMB 64 -Purpose 'the template'
if (Read-ToolkitTypedConfirmation -Word 'APPLY' -Prompt 'Demo risky step (does nothing)') {
    Write-Host '[INFO] Demo risky step confirmed.'
}
Write-Host '[PASS] Template payload finished.' -ForegroundColor Green
$global:TOOLKIT_EXIT_CODE = 0
