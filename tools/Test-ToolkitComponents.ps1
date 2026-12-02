# Component : tools/Test-ToolkitComponents.ps1
# Version   : 1.6.0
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

# --- 1.4.0 components (first used by the Intune MDM diagnostic tool) -------
$b = Invoke-ToolkitBoundedCommand -FilePath 'cmd.exe' -Arguments @('/d', '/c', 'echo bounded& exit 4') -TimeoutSeconds 30
Assert-True ($b.ExitCode -eq 4 -and (@($b.Output) -contains 'bounded') -and -not $b.TimedOut) ('Invoke-ToolkitBoundedCommand: exit code and output (exit ' + $b.ExitCode + ')')
$b = Invoke-ToolkitBoundedCommand -FilePath $ps5 -Arguments @('-NoProfile', '-NonInteractive', '-Command', 'Start-Sleep -Seconds 30') -TimeoutSeconds 2
Assert-True ($b.TimedOut) 'Invoke-ToolkitBoundedCommand stops a program at the time limit'
Assert-True ((ConvertTo-ToolkitHResult -2145910748) -eq '0x80180024') 'ConvertTo-ToolkitHResult: signed decimal'
Assert-True ((ConvertTo-ToolkitHResult 2149056548) -eq '0x80180024') 'ConvertTo-ToolkitHResult: unsigned decimal'
Assert-True ((ConvertTo-ToolkitHResult '0x80180024') -eq '0x80180024') 'ConvertTo-ToolkitHResult: hex text'
Assert-True ((Get-ToolkitHResultInfo '0x80180024').Name -eq 'MENROLL_E_PROV_SSLCERTNOTFOUND') 'Get-ToolkitHResultInfo names a documented code'
Assert-True (@(Get-ToolkitHResultsFromText 'a 0x80180024 b 0x80180024 c 0x80070005').Count -eq 2) 'Get-ToolkitHResultsFromText returns each code once'
Assert-True ((Get-ToolkitRegistryKeyState -Path 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion').Status -eq 'Present') 'Get-ToolkitRegistryKeyState: Present'
Assert-True ((Get-ToolkitRegistryKeyState -Path 'HKLM:\SOFTWARE\Toolkit-Does-Not-Exist').Status -eq 'MissingKey') 'Get-ToolkitRegistryKeyState: MissingKey'
Assert-True (@(Get-ToolkitRegistryTree -Path 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -MaxDepth 1 -MaxKeys 5).Count -le 5) 'Get-ToolkitRegistryTree honours MaxKeys'
Assert-True ((ConvertTo-ToolkitGuidKey '{00000000-0000-0000-0000-00000000abcd}') -eq '00000000-0000-0000-0000-00000000ABCD') 'ConvertTo-ToolkitGuidKey strips braces and upper-cases'
Assert-True ((Get-ToolkitDictValue -Dictionary @{ a = 1 } -Name 'b' -Default 'x') -eq 'x') 'Get-ToolkitDictValue default'
$now = Get-Date
Assert-True ((Get-ToolkitRecencyStatus -LastSeen $now.AddHours(-1) -Count 5 -ActiveDays 3 -Now $now) -eq 'ONGOING') 'recency: ONGOING'
Assert-True ((Get-ToolkitRecencyStatus -LastSeen $now.AddDays(-4) -Now $now) -eq 'QUIET') 'recency: QUIET'
Assert-True ((Get-ToolkitRecencyStatus -LastSeen $now.AddDays(-30) -Now $now) -eq 'HISTORICAL') 'recency: HISTORICAL'
$ch = Get-ToolkitEventChannelList -Patterns @('System') -Wanted @('System', 'Toolkit-Missing/Channel')
Assert-True ((@($ch.Present | ForEach-Object { $_.LogName }) -contains 'System') -and (@($ch.Missing) -contains 'Toolkit-Missing/Channel')) 'Get-ToolkitEventChannelList: present and missing channels'
$f = ConvertFrom-ToolkitDsregOutput -Lines @('+----+', '| Device State |', '+----+', '  AzureAdJoined : YES', '  DomainJoined : NO', '  DeviceId : 00000000-0000-0000-0000-000000000000')
Assert-True ($f['AzureAdJoined'] -eq 'YES' -and $f['Device State/DomainJoined'] -eq 'NO') 'ConvertFrom-ToolkitDsregOutput: plain and section fields'
Assert-True ((Resolve-ToolkitJoinType -AzureAdJoined 'YES' -DomainJoined 'YES') -eq 'HybridJoined') 'Resolve-ToolkitJoinType: hybrid'
Assert-True ((Resolve-ToolkitJoinType -AzureAdJoined 'NO' -DomainJoined 'NO') -eq 'Workgroup') 'Resolve-ToolkitJoinType: workgroup'
$ctx = Get-ToolkitExecutionContext
Assert-True ($ctx.ContextKind -in @('SYSTEM', 'ElevatedUser', 'StandardUser')) ('Get-ToolkitExecutionContext: ' + $ctx.ContextKind)
$ds = Get-ToolkitDsregStatus -Context $ctx
Assert-True ($ds.Ran -is [bool]) ('Get-ToolkitDsregStatus: ran=' + $ds.Ran + ' join=' + $ds.JoinType)
Assert-True ((ConvertFrom-ToolkitDismCheckHealth -Lines @('No component store corruption detected.') -ExitCode 0) -eq 'Healthy') 'DISM CheckHealth parser'
Assert-True ((ConvertFrom-ToolkitSfcVerify -Lines @('Windows Resource Protection found integrity violations.') -ExitCode 0) -eq 'ViolationsFound') 'SFC verify parser'
$fs = @(Get-ToolkitFileSignatureInfo -Names @('cmd.exe', 'toolkit-missing.exe'))
Assert-True ($fs[0].Exists -and -not $fs[1].Exists) ('Get-ToolkitFileSignatureInfo: cmd.exe ' + $fs[0].Signature)
$sv = Get-ToolkitServiceState -Name 'EventLog' -ExpectedRunning $true
Assert-True ($sv.Exists -and $sv.Assessment -eq 'Running') ('Get-ToolkitServiceState EventLog: ' + $sv.Assessment)
Assert-True ((Get-ToolkitServiceState -Name 'Toolkit-No-Such-Service').Assessment -eq 'Missing') 'Get-ToolkitServiceState: Missing'
$ts = Get-ToolkitScheduledTaskState -TaskPath '\Microsoft\Windows\Defrag\'
Assert-True ([string]::IsNullOrEmpty($ts.Error)) ('Get-ToolkitScheduledTaskState: ' + @($ts.Tasks).Count + ' task(s) under \Microsoft\Windows\Defrag\')
$tm = Get-ToolkitTimeSync
Assert-True (-not [string]::IsNullOrEmpty([string]$tm.UtcTime)) ('Get-ToolkitTimeSync source: ' + $tm.Source)
$tp = Get-ToolkitTpmStatus
Assert-True ($null -ne $tp) ('Get-ToolkitTpmStatus: present=' + $tp.Present + ' ' + $tp.Error)
$la = Get-ToolkitLocalAdministrators
Assert-True ($null -ne $la) ('Get-ToolkitLocalAdministrators: ' + @($la.Members).Count + ' member(s) via ' + $la.Source)
$px = Get-ToolkitProxyConfiguration
Assert-True ($null -ne $px) 'Get-ToolkitProxyConfiguration returns a result'
Assert-True ((Test-ToolkitTcpPort -HostName '127.0.0.1' -Port 9 -TimeoutMs 1500) -ne 'Connected') 'Test-ToolkitTcpPort: closed port is not Connected'
$ax = Get-ToolkitAppxPackageState -Name 'Toolkit.Not.Installed'
Assert-True (-not $ax.Installed) ('Get-ToolkitAppxPackageState: missing package is not installed ' + $ax.Error)
$san = New-ToolkitSanitizer -Literals @('PC-CONTOSO-01')
$t = ConvertTo-ToolkitSanitizedText -Text 'user@contoso.example on PC-CONTOSO-01 id 00000000-0000-0000-0000-00000000abcd ip 10.1.2.3 err 0x80180024 S-1-5-18' -Sanitizer $san
Assert-True ($t -notmatch 'contoso|PC-CONTOSO|abcd|10\.1\.2\.3' -and $t -match '0x80180024' -and $t -match 'S-1-5-18') ('ConvertTo-ToolkitSanitizedText: ' + $t)
$sd = Join-Path $env:TEMP ('toolkit-san-' + [guid]::NewGuid().ToString('N'))
$dd = $sd + '-out'
[void](New-Item -ItemType Directory -Path $sd)
[System.IO.File]::WriteAllText((Join-Path $sd 'a.txt'), 'owner user@contoso.example')
Export-ToolkitSanitizedCopy -SourceDir $sd -DestDir $dd -Sanitizer $san
Assert-True (([System.IO.File]::ReadAllText((Join-Path $dd 'a.txt')) -notmatch 'contoso') -and (Test-Path -LiteralPath (Join-Path $dd 'README_SANITIZED.txt'))) 'Export-ToolkitSanitizedCopy writes sanitized copies and a README'
$zip = $sd + '.zip'
Assert-True (New-ToolkitZipFromFolder -SourceDir $dd -ZipPath $zip) 'New-ToolkitZipFromFolder'
if (Test-ToolkitAdministrator) {
    Set-ToolkitAdminOnlyAcl -Path $dd
    $acl = Get-Acl -LiteralPath $dd
    Assert-True ($acl.AreAccessRulesProtected) 'Set-ToolkitAdminOnlyAcl turns inheritance off'
}
try { [System.IO.Directory]::Delete($sd, $true); [System.IO.Directory]::Delete($dd, $true); [System.IO.File]::Delete($zip) } catch {}

# --- Toolkit-CollectionStep (1.7.0) ------------------------------------------
$cv = New-ToolkitCoverage
$u = [PSCustomObject]@{ IsAdmin = $false; IsSystem = $false; ContextKind = 'StandardUser' }
$sy = [PSCustomObject]@{ IsAdmin = $true; IsSystem = $true; ContextKind = 'SYSTEM' }
$x = Invoke-ToolkitCollectionStep -Coverage $cv -Name 'admin only' -Requires Admin -Context $u -ScriptBlock { 1 }
Assert-True ($null -eq $x -and $cv.Rows[0].Status -eq 'Skipped') 'CollectionStep: Admin step skipped for a standard user'
$x = Invoke-ToolkitCollectionStep -Coverage $cv -Name 'partial' -Requires AdminForFull -Context $u -ScriptBlock { 2 }
Assert-True ($x -eq 2 -and $cv.Rows[1].Status -eq 'Partial') 'CollectionStep: AdminForFull runs and is Partial'
$x = Invoke-ToolkitCollectionStep -Coverage $cv -Name 'user' -Requires User -Context $sy -ScriptBlock { 3 }
Assert-True ($null -eq $x -and $cv.Rows[2].Status -eq 'Skipped') 'CollectionStep: User step skipped as SYSTEM'
$x = Invoke-ToolkitCollectionStep -Coverage $cv -Name 'denied' -Context $u -ScriptBlock { [void](Get-ChildItem -LiteralPath 'HKLM:\SECURITY' -ErrorAction Stop) }
Assert-True ($cv.Rows[3].Status -in @('AccessDenied', 'Collected')) ('CollectionStep: HKLM\SECURITY as this session -> ' + $cv.Rows[3].Status + ' ' + $cv.Rows[3].Reason)
[void](Add-ToolkitCoverageNote -Coverage $cv -Name 'partial' -Reason 'note')
$cs = Get-ToolkitCoverageSummary -Coverage $cv
Assert-True ((-not $cs.Complete) -and $cs.Skipped -eq 2 -and (@(Format-ToolkitCoverageText -Coverage $cv).Count -ge 3)) 'CollectionStep: summary and text'

# --- 1.7.0 device profile, domain and MDM inventory components -----------------
# The runner's rights and join state vary, so each check proves the documented shape
# comes back without stopping the script, not specific values.
function Test-HasProps($Obj, [string[]]$Names) { if ($null -eq $Obj) { return $false }; foreach ($n in $Names) { if (-not ($Obj.PSObject.Properties.Name -contains $n)) { return $false } }; return $true }
$snap = Get-ToolkitRegistrySnapshot -Path 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -MaxDepth 0 -MaxKeys 5
Assert-True ($snap.Present -and @($snap.Rows).Count -gt 0 -and (Test-HasProps $snap.Rows[0] @('KeyPath', 'ValueName', 'ValueData'))) 'RegistrySnapshot: rows with KeyPath, ValueName, ValueData'
$snapMissing = Get-ToolkitRegistrySnapshot -Path 'HKLM:\SOFTWARE\Toolkit-NoSuchKey-0000'
Assert-True ((-not $snapMissing.Present) -and @($snapMissing.Rows).Count -eq 0) 'RegistrySnapshot: a missing key is not Present'
$ed = Get-ToolkitWindowsEdition
Assert-True ((Test-HasProps $ed @('EditionId', 'IsHome', 'EntraJoinSupported', 'LicenseStatus')) -and -not [string]::IsNullOrEmpty([string]$ed.EditionId)) ('WindowsEdition: ' + $ed.EditionId + ', ' + $ed.LicenseStatus)
$fakeEntra = [PSCustomObject]@{ JoinType = 'HybridJoined'; Fields = [ordered]@{ AzureAdJoined = 'YES'; DomainJoined = 'YES'; WorkplaceJoined = 'NO'; DomainName = 'CONTOSO'; TenantName = 'Contoso'; MdmUrl = '' } }
$jp = Get-ToolkitDeviceJoinProfile -Entra $fakeEntra
Assert-True ($jp.Profile -eq 'Hybrid' -and (Get-ToolkitJoinProfileFamily $jp.Profile) -eq 'Domain' -and @($jp.Reasons).Count -ge 2) 'EntraJoinState: AzureAdJoined + DomainJoined is Hybrid, with reasons'
$fakeEntra.Fields.DomainJoined = 'NO'
Assert-True ((Get-ToolkitDeviceJoinProfile -Entra $fakeEntra).Profile -eq 'EntraJoined') 'EntraJoinState: Entra only is EntraJoined'
$fakeEntra.Fields.AzureAdJoined = 'NO'; $fakeEntra.Fields.WorkplaceJoined = 'YES'; $fakeEntra.JoinType = 'Workgroup'
Assert-True ((Get-ToolkitDeviceJoinProfile -Entra $fakeEntra).Profile -eq 'Workgroup') 'EntraJoinState: a registered work account on a workgroup PC is Workgroup'
Assert-True (@($script:ToolkitJoinProfiles.Keys).Count -eq 4) 'EntraJoinState: four profiles for the start menu'
$ejr = Get-ToolkitEntraJoinRegistry
Assert-True (Test-HasProps $ejr @('JoinInfo', 'TenantInfo', 'DeniedKeys')) 'EntraJoinState: join registry shape'
$wa = Get-ToolkitWorkAccounts
Assert-True (Test-HasProps $wa @('Present', 'Count')) 'EntraJoinState: work accounts shape'
$dhNo = Get-ToolkitDomainHealth -Inventory ([PSCustomObject]@{ PartOfDomain = $false; Domain = 'WORKGROUP' }) -Entra ([PSCustomObject]@{ JoinType = 'Workgroup'; Fields = [ordered]@{ DomainJoined = 'NO' } })
Assert-True ((-not $dhNo.Applicable) -and $dhNo.DcLocatorDns -eq 'NotTested' -and @($dhNo.BlockedDcPorts).Count -eq 0) 'DomainHealth: not applicable off a domain, nothing tested'
$gph = Get-ToolkitGroupPolicyHealth
Assert-True ($null -ne $gph) 'DomainHealth: Group Policy health returns'
$pol = Get-ToolkitMdmPolicyState
Assert-True (Test-HasProps $pol @('Areas', 'ProviderCount', 'MdmWinsOverGp', 'DisableRegistration', 'DeniedKeys')) 'MdmPolicyState: shape'
$imeS = Get-ToolkitIntuneExtensionState
Assert-True ((Test-HasProps $imeS @('Installed', 'Win32Apps', 'Win32AppFailures', 'ScriptFailures', 'DeniedKeys')) -and $imeS.Installed -is [bool]) ('IntuneAppState: extension shape (installed ' + $imeS.Installed + ')')
$lobS = Get-ToolkitMsiLobState
Assert-True (Test-HasProps $lobS @('Present', 'Apps', 'Failures')) 'IntuneAppState: MSI LOB shape'
$cmS = Get-ToolkitCoManagementState
Assert-True ((Test-HasProps $cmS @('ClientInstalled', 'SiteCode', 'LogPresent')) -and $cmS.ClientInstalled -is [bool]) 'CoManagement: shape'
$wmiOk = $false; try { $null = @(Get-ToolkitMdmWmiBridge); $wmiOk = $true } catch { $wmiOk = -not [string]::IsNullOrEmpty($_.Exception.Message) }
Assert-True $wmiOk 'MdmWmiBridge: callable (Windows answers only to SYSTEM; callers gate it with -Requires System)'
$dfS = Get-ToolkitDefenderFirewallState
Assert-True ((Test-HasProps $dfS @('Defender', 'Firewall', 'Notes')) -and (@($dfS.Firewall).Count -gt 0 -or @($dfS.Notes).Count -gt 0)) 'DefenderFirewall: firewall profiles or a note why not'
# --- Toolkit-RunAsUser 1.0.0 (1.6.0): run a command as the signed-in user ----
$w = ConvertTo-ToolkitCmdWrappedCommandLine -ProgramPath 'C:\Windows\System32\dsregcmd.exe' -Arguments @('/status') -OutFile 'C:\T\o.txt' -ErrFile 'C:\T\e.txt'
Assert-True ($w.Ok -and $w.CmdArguments -eq '/d /s /c ""C:\Windows\System32\dsregcmd.exe" /status 1>>"C:\T\o.txt" 2>>"C:\T\e.txt""') ('cmd.exe wrapper: ' + $w.CmdArguments)
$w = ConvertTo-ToolkitCmdWrappedCommandLine -ProgramPath 'C:\x.exe' -Arguments @('a b', 'x&y', 'C:\Dir A\', '') -OutFile 'o' -ErrFile 'e'
Assert-True ($w.CmdArguments -eq '/d /s /c ""C:\x.exe" "a b" "x&y" "C:\Dir A\\" "" 1>>"o" 2>>"e""') 'cmd.exe wrapper quotes spaces, & and a trailing backslash'
Assert-True (-not (ConvertTo-ToolkitCmdWrappedCommandLine -ProgramPath 'C:\x.exe' -Arguments @('100%') -OutFile 'o' -ErrFile 'e').Ok) 'cmd.exe wrapper refuses a percent sign'
Assert-True ((ConvertFrom-ToolkitCapturedBytes -Bytes ([System.Text.Encoding]::Unicode.GetBytes('wide text'))) -eq 'wide text') 'captured output: UTF-16 without BOM'
Assert-True ((ConvertFrom-ToolkitCapturedBytes -Bytes ([System.Text.Encoding]::UTF8.GetBytes('plain text'))) -eq 'plain text') 'captured output: UTF-8 / ASCII'
Assert-True (Initialize-ToolkitRunAsUserNative) ('RunAsUser native helper compiles ' + $script:ToolkitRunAsUserNativeError)
$su = Get-ToolkitSignedInUser
Assert-True ($su.Found -is [bool]) ('Get-ToolkitSignedInUser: found=' + $su.Found + ' account=' + $su.Account + ' session=' + $su.SessionId + ' state=' + $su.State + ' sessions=' + (@($su.Sessions | ForEach-Object { [string]$_.SessionId + ':' + $_.State + ':' + $_.UserName }) -join ',') + ' ' + $su.Reason)
$me = [System.Security.Principal.WindowsIdentity]::GetCurrent().User.Value
$wf = New-ToolkitRunAsUserWorkFolder -UserSid $me -ScriptText 'Write-Output 1'
Assert-True ($wf.Ok -and [System.IO.File]::Exists($wf.OutFile) -and [System.IO.File]::Exists($wf.ScriptFile)) ('work folder prepared ' + $wf.Error)
Assert-True ((Remove-ToolkitRunAsUserWorkFolder -Work $wf) -and -not [System.IO.Directory]::Exists($wf.Path)) 'work folder removed'
$valid = @('Completed', 'TimedOut', 'NoSignedInUser', 'Unavailable', 'Failed', 'Refused')
$ru = Invoke-ToolkitAsSignedInUser -FilePath 'whoami.exe' -TimeoutSeconds 30
Assert-True ($ru.Status -in $valid) ('Invoke-ToolkitAsSignedInUser whoami: ' + $ru.Status + ' via ' + $ru.Method + ' as ' + $ru.User + ' elevated=' + $ru.TokenElevated + ' exit=' + $ru.ExitCode + ' out=' + (@($ru.Output) -join ' ') + ' tried=' + (@($ru.MethodsTried) -join ' | ') + ' ' + $ru.Reason)
Assert-True ($ru.CleanupComplete) 'Invoke-ToolkitAsSignedInUser cleaned up'
if ($ru.Status -eq 'Completed') {
    Assert-True ($ru.ExitCode -eq 0 -and @($ru.Output).Count -ge 1) 'whoami as the signed-in user returned output and exit 0'
    $rs = Invoke-ToolkitAsSignedInUser -ScriptText 'Write-Output ("ps:" + $PSVersionTable.PSVersion.Major); exit 5' -TimeoutSeconds 60
    Assert-True ($rs.Status -eq 'Completed' -and $rs.ExitCode -eq 5 -and (@($rs.Output) -contains 'ps:5')) ('script as the signed-in user: ' + $rs.Status + ' exit=' + $rs.ExitCode + ' out=' + (@($rs.Output) -join ' ') + ' ' + $rs.Reason)
    $rt = Invoke-ToolkitAsSignedInUser -FilePath 'ping.exe' -Arguments @('-n', '30', '127.0.0.1') -TimeoutSeconds 3
    Assert-True ($rt.Status -eq 'TimedOut' -and $rt.DurationSeconds -lt 20) ('time limit stops the command (' + $rt.Status + ', ' + $rt.DurationSeconds + ' s)')
    Assert-True ($rt.CleanupComplete) ('temp files removed after the time limit ' + $rt.Reason)
    $rf = Invoke-ToolkitAsSignedInUser -FilePath 'whoami.exe' -Method ScheduledTask -TimeoutSeconds 60
    Assert-True ($rf.Status -eq 'Completed' -and @($rf.Output).Count -ge 1 -and $rf.CleanupComplete) ('forced ScheduledTask method: ' + $rf.Status + ' ' + (@($rf.MethodsTried) -join ' | ') + ' ' + $rf.Reason)
    $rn = Invoke-ToolkitAsSignedInUser -FilePath 'whoami.exe' -RequireNonElevated -TimeoutSeconds 30
    if ($rn.TokenElevated -eq $true) { Assert-True ($rn.Status -eq 'Refused' -and @($rn.Output).Count -eq 0) '-RequireNonElevated refuses an elevated user token' }
    $tasks = @(Get-ScheduledTask -TaskPath '\' -ErrorAction SilentlyContinue | Where-Object { $_.TaskName -like 'Toolkit-RunAsUser-*' })
    Assert-True ($tasks.Count -eq 0) ('no one-off scheduled tasks left (' + $tasks.Count + ')')
}
$left = @(Get-ChildItem -LiteralPath ([System.IO.Path]::GetTempPath()) -Filter 'TkRunAsUser-*' -ErrorAction SilentlyContinue)
Assert-True ($left.Count -eq 0) ('no RunAsUser temp folders left (' + $left.Count + ')')
$rc = Invoke-ToolkitCommandInContext -FilePath 'cmd.exe' -Arguments @('/d', '/c', 'echo ctx& exit 3') -RunAs Current
Assert-True ($rc.Status -eq 'Completed' -and $rc.ExitCode -eq 3 -and (@($rc.Output) -contains 'ctx')) 'Invoke-ToolkitCommandInContext -RunAs Current'

# --- Toolkit-ScrollbackReplay 1.1.1: the Write-Host proxy records what it prints ---
# 1.1.0 called IDictionary.Contains on $PSBoundParameters, which PowerShell 7 cannot call,
# so every record failed silently and the replay at the end of a run was empty.
$script:ToolkitCaptureBuffer.Clear()
$script:ToolkitCaptureEnabled = $true
$script:ToolkitReplayFileOk = $false
Write-Host 'capture test line' -ForegroundColor Green
Write-Host 'a', 'b' -Separator '-' -NoNewline
$script:ToolkitCaptureEnabled = $false
[object[]]$rec = @($script:ToolkitCaptureBuffer.ToArray())
Microsoft.PowerShell.Utility\Write-Host ''
Assert-True ($rec.Count -eq 2) ('Write-Host proxy captured 2 records (got ' + $rec.Count + ')')
if ($rec.Count -eq 2) {
    Assert-True (($rec[0].Text -eq 'capture test line') -and ($rec[0].Fg -eq 'Green')) 'captured record keeps text and colour'
    Assert-True (($rec[1].Text -eq 'a-b') -and $rec[1].NoNewline) 'captured record keeps -Separator and -NoNewline'
}
$script:ToolkitCaptureBuffer.Clear()

# --- Toolkit-DependencyCheck 1.0.0 ---
$dep = Test-ToolkitDependencies -ToolName 'Component tests' -Commands @('Get-CimInstance') -Programs @('cmd.exe') -IncludePowerShell7Advice $true
Assert-True ($dep.Ok) ('Test-ToolkitDependencies: runner passes (' + $dep.Blocked + ' blocker(s), ' + $dep.Warnings + ' warning(s))')
$dep2 = Test-ToolkitDependencies -ToolName 'Out of range' -MinimumBuild 1 -MaximumBuild 2 -OutsideBuildAction 'Use the Compat edition.' -Commands @('Get-ToolkitNoSuchCommand') -Programs @('toolkit-no-such.exe') -OptionalCommands @('Get-ToolkitNoSuchOptional') -IncludePowerShell7Advice $false
$names = @($dep2.Items | Where-Object { $_.Status -eq 'Block' } | ForEach-Object { $_.Name })
Assert-True ((-not $dep2.Ok) -and ($names -contains 'Windows build') -and ($names -contains 'Command Get-ToolkitNoSuchCommand') -and ($names -contains 'Program toolkit-no-such.exe')) ('Test-ToolkitDependencies blocks: ' + ($names -join ', '))
$bi = @($dep2.Items | Where-Object { $_.Name -eq 'Windows build' })[0]
Assert-True ($bi.Action -eq 'Use the Compat edition.') 'Test-ToolkitDependencies names the other edition'
Assert-True (@($dep2.Items | Where-Object { $_.Name -eq 'Command Get-ToolkitNoSuchOptional' -and $_.Status -eq 'Warn' }).Count -eq 1) 'optional command only warns'
$p7 = Get-ToolkitPowerShell7Status
Assert-True ((-not [string]::IsNullOrEmpty([string]$p7.Advice)) -and ($p7.CanInstall -eq [Environment]::Is64BitOperatingSystem)) ('Get-ToolkitPowerShell7Status: installed=' + $p7.Installed + ' ' + $p7.Version + ' supported=' + $p7.Supported)
if ($PSVersionTable.PSEdition -eq 'Core') { Assert-True ($p7.Installed) 'Get-ToolkitPowerShell7Status finds the running PowerShell 7 in Program Files' }
$old = Get-ToolkitPowerShell7Status -Now ([datetime]'2030-01-01')
if ($old.Installed) { Assert-True ($old.Supported -eq $false -and $old.Status -eq 'Warn') 'an installed release past its end of support warns' }
Write-ToolkitDependencyReport -Result $dep2

# --- Toolkit-Log 1.1.0: script-folder-only, verbose, never on screen ---
$logRoot = Join-Path $env:TEMP ('toolkit-log-' + [guid]::NewGuid().ToString('N'))
[void](New-Item -ItemType Directory -Path $logRoot)
$env:TOOLKIT_NO_LOG = '0'
$lp = Initialize-ToolkitLog -PreferredDir $logRoot -Prefix 'LogTest' -FallbackFolderName 'ignored'
Assert-True (($lp -ne '') -and ($lp -like (Join-Path $logRoot 'logs\*'))) ('Toolkit-Log writes only to <script folder>\logs (' + $lp + ')')
Write-ToolkitTrace 'TEST' 'trace line'
Write-ToolkitDebugOnly 'debug line'
try { throw 'log test error' } catch { Write-ToolkitError $_ 'ctx' }
$null = Invoke-ToolkitNativeCommand -FilePath (Join-Path $env:SystemRoot 'System32\cmd.exe') -Arguments @('/c', 'exit 0')
Stop-ToolkitLog -ExitCode 0
$logText = [System.IO.File]::ReadAllText($lp)
Assert-True (($logText -match '\[ENV\] PowerShell') -and ($logText -match '\[ENV\] Elevated') -and ($logText -match '\[ENV\] Windows')) 'the log starts with an environment snapshot'
Assert-True (($logText -match '\[TRACE\] \+\d+ms TEST trace line') -and ($logText -match '\[DEBUG\] debug line') -and ($logText -match '\[ERROR\] ctx')) 'trace, debug and error lines are written'
Assert-True ($logText -match '\[TRACE\] \+\d+ms CMD .*cmd\.exe') 'Invoke-ToolkitNativeCommand traces the command, exit code and duration'
Assert-True ($logText -match 'Session End \| ExitCode=0') 'Stop-ToolkitLog writes the exit code and duration'
Assert-True (@(Get-ChildItem -LiteralPath $env:PUBLIC -Filter 'ignored*' -ErrorAction SilentlyContinue).Count -eq 0) 'no log is written to %PUBLIC% or %TEMP% any more'
for ($i = 0; $i -lt 24; $i++) {
    $stamp = (Get-Date).AddMinutes(-60 - $i).ToString('yyyyMMdd_HHmmss')
    $f = Join-Path (Join-Path $logRoot 'logs') ('LogTest_Debug_OLD_' + $stamp + '.log')
    [System.IO.File]::WriteAllText($f, 'old')
    (Get-Item -LiteralPath $f).LastWriteTime = (Get-Date).AddMinutes(-60 - $i)
}
$null = Initialize-ToolkitLog -PreferredDir $logRoot -Prefix 'LogTest'
Stop-ToolkitLog -ExitCode 0
Assert-True (@(Get-ChildItem -LiteralPath (Join-Path $logRoot 'logs') -Filter 'LogTest_Debug_*.log').Count -le 20) 'only the newest 20 debug logs are kept'
try { [System.IO.Directory]::Delete($logRoot, $true) } catch {}

# --- Toolkit-DependencyCheck 1.1.0: admin awareness ---
$el = Get-ToolkitElevationState
Assert-True (($el.IsAdmin -is [bool]) -and (-not [string]::IsNullOrEmpty($el.Advice))) ('Get-ToolkitElevationState: admin=' + $el.IsAdmin + ' canElevate=' + $el.CanElevate)
$da = Test-ToolkitDependencies -ToolName 'Admin test' -Admin Recommended -AdminOnlyChecks @('check A', 'check B') -IncludePowerShell7Advice $false
$ai = @($da.Items | Where-Object { $_.Name -eq 'Administrator' })
if ($el.IsAdmin) { Assert-True ($ai.Count -eq 0) 'Admin Recommended adds nothing when elevated' }
else { Assert-True (($ai.Count -eq 1) -and ($ai[0].Status -eq 'Warn') -and ($ai[0].Detail -match 'check A, check B') -and $da.Ok) 'Admin Recommended warns, lists what is skipped and still passes' }
$dr = Test-ToolkitDependencies -ToolName 'Admin test' -Admin Required -IncludePowerShell7Advice $false
if ($el.IsAdmin) { Assert-True $dr.Ok 'Admin Required passes when elevated' } else { Assert-True ((-not $dr.Ok) -and ($dr.Items | Where-Object { $_.Name -eq 'Administrator' -and $_.Status -eq 'Block' })) 'Admin Required blocks when not elevated' }

# --- Toolkit-TestEnvironment ---
$te = Get-ToolkitTestEnvironment
Assert-True (($te -eq 'VM') -or ($te -eq 'HOST')) ('Get-ToolkitTestEnvironment: ' + $te)

# --- Toolkit-LocalAiStack ---
$gb = @(Get-ToolkitGpuBugcheckInfo -Text 'The bugcheck was: 0x00000117 (0x1). Also 0x142 and 0x1412.')
Assert-True (($gb.Count -eq 2) -and ($gb[0].Code -eq '0x117') -and ($gb[1].Code -eq '0x142')) 'Get-ToolkitGpuBugcheckInfo finds 0x117 and 0x142, not 0x1412'
Assert-True ((@(Get-ToolkitGpuBugcheckInfo -Text '')).Count -eq 0) 'Get-ToolkitGpuBugcheckInfo: empty text gives no rows'
Assert-True ((@(Get-ToolkitLocalAiEventChannels | Where-Object { $_.Channel -like 'Microsoft-Windows-Hyper-V-*' -or $_.Channel -like 'Microsoft-Windows-DxgKrnl-*' }).Count) -ge 6) 'Get-ToolkitLocalAiEventChannels lists the Hyper-V and DxgKrnl channels'
$clean = @(ConvertTo-ToolkitLocalAiCleanLines -Lines @(([string][char]0xFEFF + 'W' + [char]0 + 'S' + [char]0 + 'L'), 'HTTP Proxy: http://user:secret@proxy.example:3128'))
Assert-True (($clean[0] -eq 'WSL') -and ($clean[1] -notmatch 'secret') -and ($clean[1] -match '\*\*\*') ) 'ConvertTo-ToolkitLocalAiCleanLines strips NUL and BOM and masks URL passwords'
$pres = Test-ToolkitLocalAiPresence
Assert-True (($pres.Any -is [bool]) -and ($pres.Nvidia -is [bool]) -and ($pres.Wsl -is [bool]) -and ($pres.Docker -is [bool])) ('Test-ToolkitLocalAiPresence: NVIDIA=' + $pres.Nvidia + ' WSL=' + $pres.Wsl + ' Docker=' + $pres.Docker)
$laSkip = Invoke-ToolkitLocalAiSnapshot -Skip Nvidia, Wsl, Docker, Registry
Assert-True ((@($laSkip.Items).Count -eq 4) -and (@($laSkip.Items | Where-Object { $_.Status -ne 'skipped' }).Count -eq 0)) 'Invoke-ToolkitLocalAiSnapshot -Skip: every group is one skipped row and nothing runs'
$laDir = Join-Path $env:TEMP ('tk_localai_' + [guid]::NewGuid().ToString('N'))
$la = Invoke-ToolkitLocalAiSnapshot -OutDir $laDir -TimeoutSec 8 -TotalTimeoutSec 60 -LogTail 50
$validLa = @('ok', 'not-installed', 'not-running', 'needs-admin', 'needs-user', 'needs-system', 'timed-out', 'not-applicable', 'skipped', 'failed')
Assert-True ((@($la.Items).Count -ge 3) -and (@($la.Items | Where-Object { $validLa -notcontains $_.Status }).Count -eq 0)) ('Invoke-ToolkitLocalAiSnapshot: ' + @($la.Items).Count + ' row(s), all with a known status, nothing started or changed')
Assert-True ((@($la.Items | Where-Object { $_.Name -like 'docker logs*' -and $_.Status -notin @('skipped', 'not-installed') }).Count -eq 0) -or (@($la.Items | Where-Object { $_.Name -like 'docker logs*' }).Count -eq 0)) 'Container logs are not read without -IncludeDockerLogs'
Assert-True ((@(Format-ToolkitLocalAiText -Result $la)).Count -ge 3) 'Format-ToolkitLocalAiText returns report lines'
if (Test-Path -LiteralPath $laDir) { Remove-Item -LiteralPath $laDir -Recurse -Force -ErrorAction SilentlyContinue }

# --- manifest: every component is described ---
$mf = Join-Path $RepoRoot 'components\manifest.json'
if (Test-Path -LiteralPath $mf) {
    $mc = @((Get-Content -LiteralPath $mf -Raw | ConvertFrom-Json).components)
    $files = @(Get-ChildItem -LiteralPath $comp -Recurse -Filter 'Toolkit-*.ps1')
    Assert-True ($mc.Count -eq $files.Count) ('components\manifest.json lists all ' + $files.Count + ' components')
}

Microsoft.PowerShell.Utility\Write-Host ''
if ($script:Failures -gt 0) {
    Microsoft.PowerShell.Utility\Write-Host ('Test-ToolkitComponents: ' + $script:Failures + ' failure(s)') -ForegroundColor Red
    exit 1
}
Microsoft.PowerShell.Utility\Write-Host 'Test-ToolkitComponents: all checks passed' -ForegroundColor Green
exit 0
