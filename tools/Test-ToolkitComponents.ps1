# Component : tools/Test-ToolkitComponents.ps1
# Version   : 1.1.0
# Requires  : Windows PowerShell 5.1 (32-bit or 64-bit) or PowerShell 7.x, Windows
# Purpose   : Windows-side behaviour tests for the shared components in this
#             repository. Read-only: nothing is changed on the runner except
#             files in %TEMP%. Runs on every PR under 64-bit Windows PowerShell
#             5.1, 32-bit Windows PowerShell 5.1 (SysWOW64) and PowerShell 7.
# Usage     : powershell -NoProfile -File tools\Test-ToolkitComponents.ps1
param(
    [string]$RepoRoot = (Split-Path -Parent $PSScriptRoot)
)
Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'

$script:Failures = 0
function Write-TestFail([string]$Message) { $script:Failures++; Microsoft.PowerShell.Utility\Write-Host ('[FAIL] ' + $Message) -ForegroundColor Red }
function Write-TestPass([string]$Message) { Microsoft.PowerShell.Utility\Write-Host ('[ OK ] ' + $Message) -ForegroundColor Green }
function Assert-True([bool]$Condition, [string]$Message) { if ($Condition) { Write-TestPass $Message } else { Write-TestFail $Message } }

$bits = '32-bit'
if ([Environment]::Is64BitProcess) { $bits = '64-bit' }
Microsoft.PowerShell.Utility\Write-Host ('Component tests with PowerShell ' + $PSVersionTable.PSVersion + ' (' + $bits + ')')

$comp = Join-Path $RepoRoot 'components'
foreach ($f in @(Get-ChildItem -LiteralPath $comp -Recurse -Filter '*.ps1' | Sort-Object FullName)) {
    . $f.FullName
}
Write-TestPass 'all components dot-source together under StrictMode 2.0'

# Non-interactive behaviour, as under /NonInteractive
$env:TOOLKIT_NONINTERACTIVE = '1'

# --- Toolkit-Confirm -------------------------------------------------------
$env:TOOLKIT_CONFIRM = ''
$r = Read-ToolkitTypedConfirmation -Word 'REPAIR' -Prompt 'Test step'
Assert-True (($r -is [bool]) -and (-not $r)) 'Read-ToolkitTypedConfirmation returns $false when non-interactive'
$env:TOOLKIT_CONFIRM = 'repair'
$r = Read-ToolkitTypedConfirmation -Word 'REPAIR' -Prompt 'Test step'
Assert-True ($r -eq $true) 'TOOLKIT_CONFIRM pre-approves the matching word'
$r = Read-ToolkitTypedConfirmation -Word 'RESTART' -Prompt 'Other step'
Assert-True ($r -eq $false) 'TOOLKIT_CONFIRM does not approve a different word'
$env:TOOLKIT_CONFIRM = ''

# --- Toolkit-MemoryCheck ---------------------------------------------------
$st = Get-ToolkitMemoryStatus
Assert-True ($st.FreeMB -gt 0 -and $st.TotalMB -ge $st.FreeMB) ('Get-ToolkitMemoryStatus: ' + $st.FreeMB + ' of ' + $st.TotalMB + ' MB free via ' + $st.Source)
$m = Test-ToolkitFreeMemory -MinimumMB 64 -Purpose 'the test'
Assert-True ($m.Met -and $m.Level -eq 'OK') 'Test-ToolkitFreeMemory passes a 64 MB minimum'
$m = Test-ToolkitFreeMemory -MinimumMB 1048576 -Purpose 'the test' -Quiet
Assert-True ((-not $m.Met) -and $m.Level -eq 'BelowMinimum') 'Test-ToolkitFreeMemory reports BelowMinimum for 1 TB, without throwing'

# --- Toolkit-Activity ------------------------------------------------------
Start-ToolkitActivity -Name 'Component test' -TotalSteps 2
Set-ToolkitActivityStep -Step 1 -Label 'Carriage-return progress (OEM code page)'
$ps5 = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
$childCode = "[Console]::Out.WriteLine('Header line'); foreach (`$p in 10,42,100) { [Console]::Out.Write([string][char]13 + '[=====   ' + `$p + '.0%   ]'); [Console]::Out.Flush(); Start-Sleep -Milliseconds 300 }; [Console]::Out.WriteLine(''); [Console]::Out.WriteLine('The operation completed successfully.'); exit 3"
$res = Invoke-ToolkitProcessWithActivity -FilePath $ps5 -ArgumentList @('-NoProfile', '-NonInteractive', '-Command', $childCode) -Label 'child'
Assert-True ($res.ExitCode -eq 3) ('exit code passed through (' + $res.ExitCode + ')')
Assert-True ($res.LastPercent -eq 100) ('percent read from CR progress (' + $res.LastPercent + ')')
Assert-True ((@($res.Output) -contains 'Header line') -and (@($res.Output) -contains 'The operation completed successfully.')) 'normal lines kept'
Assert-True (-not (@($res.Output) -match '%\s*\]')) 'progress bar lines not printed as output'

Set-ToolkitActivityStep -Step 2 -Label 'UTF-16 output like sfc.exe'
$childCode = "[Console]::OutputEncoding = [System.Text.Encoding]::Unicode; [Console]::Out.WriteLine('Beginning verification phase of system scan.'); foreach (`$p in 5,50,100) { [Console]::Out.Write([string][char]13 + 'Verification ' + `$p + '% complete.') }; [Console]::Out.WriteLine(''); [Console]::Out.WriteLine('Windows Resource Protection did not find any integrity violations.')"
$res = Invoke-ToolkitProcessWithActivity -FilePath $ps5 -ArgumentList @('-NoProfile', '-NonInteractive', '-Command', $childCode) -Label 'child-utf16'
Assert-True ($res.ExitCode -eq 0) 'UTF-16 child exit code 0'
Assert-True (@($res.Output) -contains 'Windows Resource Protection did not find any integrity violations.') ('UTF-16 output decoded: ' + (@($res.Output) -join ' | '))
Assert-True ($res.LastPercent -eq 100) ('UTF-16 percent read (' + $res.LastPercent + ')')
Stop-ToolkitActivity
Assert-True ($null -eq $script:ToolkitActivityHeartbeat) 'heartbeat runspace stopped'

# --- System and security state (read-only) ---------------------------------
$os = Get-ToolkitOsInfo
Assert-True ($os.Build -gt 0 -and -not [string]::IsNullOrEmpty($os.ProductName)) ('Get-ToolkitOsInfo: ' + $os.Summary + ' family=' + $os.Family)
Assert-True (-not ($os.ProductName -match 'Server' -and $os.Family -ne 'Windows Server')) 'Windows Server is not reported as Windows 11'
Assert-True (-not ($os.Build -ge 22000 -and $os.ProductName -match '^Windows 10')) 'ProductName corrected for builds 22000+'
Assert-True ($os.Ubr -ge 0 -and $null -ne $os.InstallDate) ('UBR and install date read from the 64-bit registry view (UBR ' + $os.Ubr + ', installed ' + $os.InstallDate + ')')
Assert-True ((Get-ToolkitRegValue -Path 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -Name 'UBR' -DefaultValue -1) -ge 0) 'Get-ToolkitRegValue reads the 64-bit view'
Assert-True (Test-ToolkitRegistryKey -Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing') 'Test-ToolkitRegistryKey sees the CBS key'
Assert-True (-not (Test-ToolkitRegistryKey -Path 'HKLM:\SOFTWARE\Toolkit-Does-Not-Exist')) 'Test-ToolkitRegistryKey: missing key'
Assert-True ($os.Architecture -eq 'x64') ('native architecture seen from this host: ' + $os.Architecture)
$pr = Get-ToolkitPendingReboot -IncludeFirmware
Assert-True ($pr.RebootPending -is [bool]) ('Get-ToolkitPendingReboot: pending=' + $pr.RebootPending + ' reasons=' + (@($pr.Reasons) -join '; ') + ' PFRO=' + $pr.PendingFileRenameCount)
$pw = Get-ToolkitPowerSource
Assert-True ($pw.State -in @('OnAc', 'OnBattery', 'NoBattery', 'Unknown')) ('Get-ToolkitPowerSource: ' + $pw.State + ' (' + $pw.Source + ')')
$bl = Get-ToolkitBitLockerState
Assert-True ($bl.Protection -in @('On', 'Off', 'Suspended', 'Unknown')) ('Get-ToolkitBitLockerState ' + $bl.MountPoint + ': found=' + $bl.Found + ' protection=' + $bl.Protection + ' conversion=' + $bl.ConversionStatus + ' source=' + $bl.Source + ' ' + $bl.Error)

$n = New-Object System.Collections.Generic.List[string]
$tl = Get-ToolkitUpdateTimeline -Since (Get-Date).AddDays(-60) -Notes $n
Assert-True (@($tl.FeatureHistory).Count -ge 1) 'update timeline has the current OS install date (64-bit view)'
Assert-True (-not [string]::IsNullOrEmpty([string]$tl.CurrentOs.Build)) ('Get-ToolkitUpdateTimeline: current build ' + $tl.CurrentOs.Build + ', ' + @($tl.Updates).Count + ' updates, ' + @($tl.FeatureHistory).Count + ' OS installs/upgrades, ' + @($tl.Drivers).Count + ' driver events, ' + $tl.DefenderCount + ' Defender; notes: ' + (@($n) -join ' | '))
Assert-True ((Get-ToolkitUpdateKind -Title '2025-10 Cumulative Update for Windows 11 Version 25H2 for x64-based Systems (KB5066835) (26200.6899)') -eq 'Quality') 'update kind: cumulative update'
Assert-True ((Get-ToolkitUpdateKind -Title 'Feature update to Windows 11, version 25H2') -eq 'FeatureUpdate') 'update kind: feature update'
Assert-True ((Get-ToolkitUpdateKind -Title 'Security Intelligence Update for Microsoft Defender Antivirus - KB2267602 (Version 1.441.1.0)') -eq 'Defender') 'update kind: Defender'

# --- 1.3.5 recheck: argument quoting, drive roots, BitLocker rule, log paths ---
$q = [char]34
Assert-True ((ConvertTo-ToolkitArgumentString -ArgumentList @('/Source:C:\Mount Dir\')) -eq ($q + '/Source:C:\Mount Dir\\' + $q)) 'argument ending in a backslash keeps its closing quote'
Assert-True ((ConvertTo-ToolkitArgumentString -ArgumentList @('say "hi"')) -eq ($q + 'say \' + $q + 'hi\' + $q + $q)) 'embedded quotes are escaped'
Assert-True ((ConvertTo-ToolkitArgumentString -ArgumentList @('C:\a\b', '')) -eq ('C:\a\b ' + $q + $q)) 'plain argument untouched, empty argument quoted'
# -Command joins trailing arguments into the command text, so the trailing # makes them a comment
$childCode = 'exit ([Environment]::GetCommandLineArgs()[-1].Length) #'
$res = Invoke-ToolkitProcessWithActivity -FilePath $ps5 -ArgumentList @('-NoProfile', '-NonInteractive', '-Command', $childCode, 'C:\Mount Dir\') -Label 'argv' -Quiet
Assert-True ($res.ExitCode -eq 13) ('child received "C:\Mount Dir\" as one 13-character argument (got length ' + $res.ExitCode + ')')

$root = [System.IO.Path]::GetPathRoot([System.IO.Path]::GetTempPath())
$picked = Resolve-ToolkitWritableDir -PreferredDir $root
Assert-True ($picked -notmatch '^[A-Za-z]:$') ('Resolve-ToolkitWritableDir keeps a drive root rooted (' + $root + ' -> ' + $picked + ')')

Assert-True ((Resolve-ToolkitBitLockerProtection -ProtectionOn $false -ConversionStatus 'EncryptionInProgress' -KeyProtectorCount 2) -eq 'Off') 'BitLocker: encryption in progress is Off, not Suspended'
Assert-True ((Resolve-ToolkitBitLockerProtection -ProtectionOn $false -ConversionStatus 'FullyEncrypted' -KeyProtectorCount 2) -eq 'Suspended') 'BitLocker: fully encrypted with protection off is Suspended'
Assert-True ((Resolve-ToolkitBitLockerProtection -ProtectionOn $false -ConversionStatus 'FullyEncrypted' -KeyProtectorCount 0) -eq 'Off') 'BitLocker: no protectors (key in the clear) is Off'
Assert-True ((Resolve-ToolkitBitLockerProtection -ProtectionOn $true -ConversionStatus 'FullyEncrypted' -KeyProtectorCount 1) -eq 'On') 'BitLocker: On'
Assert-True ((Resolve-ToolkitBitLockerProtection -ProtectionOn $null) -eq 'Unknown') 'BitLocker: unknown stays Unknown'

$logRoot = Join-Path ([System.IO.Path]::GetTempPath()) ('tk log [' + [Guid]::NewGuid().ToString('N').Substring(0, 6) + ']')
[void][System.IO.Directory]::CreateDirectory($logRoot)
$env:TOOLKIT_NO_LOG = ''
$lp = Initialize-ToolkitLog -PreferredDir $logRoot -Prefix 'Test'
$trOn = $script:ToolkitTranscriptOn
$trPath = $script:ToolkitTranscriptPath
Write-ToolkitLog 'log line'
Stop-ToolkitLog -ExitCode 0
Assert-True (-not [string]::IsNullOrEmpty($lp) -and $lp.StartsWith($logRoot)) ('Initialize-ToolkitLog uses a folder with [ ] in its name (' + $lp + ')')
Assert-True ($trOn -and [System.IO.File]::Exists($trPath)) 'transcript starts in a folder with [ ] in its name'
try { [System.IO.Directory]::Delete($logRoot, $true) } catch {}

# --- Existing components ---------------------------------------------------
$sb = Get-ToolkitSecureBootState
Assert-True (-not [string]::IsNullOrEmpty($sb.Verdict)) ('Get-ToolkitSecureBootState verdict: ' + $sb.Verdict)
Assert-True ((Get-ToolkitItemCount -Items @(1, 2, 3)) -eq 3) 'Get-ToolkitItemCount'
$n = Invoke-ToolkitNativeCommand -FilePath (Join-Path $env:SystemRoot 'System32\cmd.exe') -Arguments @('/d', '/c', 'exit 7')
Assert-True ($n.ExitCode -eq 7) 'Invoke-ToolkitNativeCommand exit code'

Microsoft.PowerShell.Utility\Write-Host ''
if ($script:Failures -gt 0) {
    Microsoft.PowerShell.Utility\Write-Host ('Test-ToolkitComponents: ' + $script:Failures + ' failure(s)') -ForegroundColor Red
    exit 1
}
Microsoft.PowerShell.Utility\Write-Host 'Test-ToolkitComponents: all checks passed' -ForegroundColor Green
exit 0
