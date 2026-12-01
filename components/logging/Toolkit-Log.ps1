# ============================================================================
# Component : Toolkit-Log
# Version   : 1.0.1
# Requires  : Windows PowerShell 5.1 or PowerShell 7.x, Set-StrictMode 2.0 safe
# Depends on: nothing
# Purpose   : Default UTF-8 (no BOM) debug log + Start-Transcript, opt-out with
#             $env:TOOLKIT_NO_LOG = '1' (/NoLog). Log folder candidates, first
#             writable wins: <PreferredDir>\logs, %PUBLIC%\Documents\<FallbackFolderName>,
#             %TEMP%\<FallbackFolderName>.
#               Initialize-ToolkitLog   - create log + start transcript, returns log path
#               Write-ToolkitLog        - console line (Write-Host, colored) + log line
#               Write-ToolkitDebugOnly  - log line only
#               Stop-ToolkitLog         - footer with exit code + Stop-Transcript
#             Call Stop-ToolkitLog BEFORE Exit-ToolkitAltBuffer so the replayed
#             output is not written to the transcript a second time.
# Source    : Write-ToolkitLog.ps1 from the Audit Mode / Sysprep repo, v3.1.0.
#             The fallback folder name is now a parameter instead of fixed.
#             1.0.1: Start-Transcript uses -LiteralPath. With -Path, a folder name
#             with [ or ] (for example "Tools [2025]") is read as a wildcard and
#             the transcript silently did not start.
# ============================================================================
Set-StrictMode -Version 2.0

$script:ToolkitLogPath        = ''
$script:ToolkitTranscriptPath = ''
$script:ToolkitTranscriptOn   = $false
$script:ToolkitUtf8NoBom      = New-Object System.Text.UTF8Encoding($false)

function Initialize-ToolkitLog {
    param(
        [Parameter(Mandatory = $false)]
        [string]$PreferredDir = '',
        [Parameter(Mandatory = $false)]
        [string]$Prefix = 'Toolkit',
        [Parameter(Mandatory = $false)]
        [string]$FallbackFolderName = 'Toolkit-Logs'
    )
    if ($env:TOOLKIT_NO_LOG -eq '1') {
        $script:ToolkitLogPath = ''
        return ''
    }

    $candidates = @()
    if (-not [string]::IsNullOrWhiteSpace($PreferredDir)) {
        $candidates += (Join-Path $PreferredDir 'logs')
    }
    if (-not [string]::IsNullOrWhiteSpace($env:PUBLIC)) {
        $candidates += (Join-Path (Join-Path $env:PUBLIC 'Documents') $FallbackFolderName)
    }
    if (-not [string]::IsNullOrWhiteSpace($env:TEMP)) {
        $candidates += (Join-Path $env:TEMP $FallbackFolderName)
    }

    $logDir = ''
    foreach ($dir in $candidates) {
        try {
            if (-not (Test-Path -LiteralPath $dir)) {
                [void][System.IO.Directory]::CreateDirectory($dir)
            }
            $probe = Join-Path $dir ('.write_test_' + [Guid]::NewGuid().ToString('N'))
            [System.IO.File]::WriteAllText($probe, 'ok', $script:ToolkitUtf8NoBom)
            Remove-Item -LiteralPath $probe -Force -ErrorAction SilentlyContinue
            $logDir = $dir
            break
        } catch {
            continue
        }
    }

    if ([string]::IsNullOrWhiteSpace($logDir)) {
        return ''
    }

    $stamp = (Get-Date).ToString('yyyyMMdd_HHmmss')
    $comp  = if ([string]::IsNullOrWhiteSpace($env:COMPUTERNAME)) { 'LOCALHOST' } else { $env:COMPUTERNAME }
    $script:ToolkitLogPath        = Join-Path $logDir ($Prefix + '_Debug_' + $comp + '_' + $stamp + '.log')
    $script:ToolkitTranscriptPath = Join-Path $logDir ($Prefix + '_Transcript_' + $comp + '_' + $stamp + '.log')

    $header = @(
        '============================================================================',
        ('Session Start : ' + (Get-Date).ToString('yyyy-MM-dd HH:mm:ss zzz')),
        ('Computer      : ' + $comp),
        ('User          : ' + $env:USERDOMAIN + '\' + $env:USERNAME),
        ('PowerShell    : ' + $PSVersionTable.PSVersion.ToString() + ' (' + $PSVersionTable.PSEdition + ')'),
        ('OS Process    : 64BitProcess=' + [Environment]::Is64BitProcess + ' | 64BitOS=' + [Environment]::Is64BitOperatingSystem),
        ('WT_SESSION    : ' + $(if ($env:WT_SESSION) { 'Active' } else { 'None (conhost)' })),
        '============================================================================'
    )
    try {
        [System.IO.File]::WriteAllLines($script:ToolkitLogPath, $header, $script:ToolkitUtf8NoBom)
    } catch {
        $script:ToolkitLogPath = ''
    }

    try {
        Start-Transcript -LiteralPath $script:ToolkitTranscriptPath -Force -ErrorAction Stop | Out-Null
        $script:ToolkitTranscriptOn = $true
    } catch {
        $script:ToolkitTranscriptOn = $false
    }

    return $script:ToolkitLogPath
}

function Write-ToolkitDebugOnly {
    param(
        [Parameter(Mandatory = $false)]
        [AllowEmptyString()]
        [string]$Message = ''
    )
    if ([string]::IsNullOrWhiteSpace($script:ToolkitLogPath)) { return }
    try {
        $ts = (Get-Date).ToString('yyyy-MM-dd HH:mm:ss.fff')
        [System.IO.File]::AppendAllText($script:ToolkitLogPath, ('[' + $ts + '] [DEBUG] ' + $Message + [Environment]::NewLine), $script:ToolkitUtf8NoBom)
    } catch {}
}

function Write-ToolkitLog {
    param(
        [Parameter(Mandatory = $false, Position = 0)]
        [AllowEmptyString()]
        [string]$Message = '',
        [Parameter(Mandatory = $false, Position = 1)]
        [string]$Color = 'White'
    )
    try {
        if ([string]::IsNullOrEmpty($Message)) {
            Write-Host ''
        } else {
            Write-Host $Message -ForegroundColor $Color
        }
    } catch {
        Write-Host $Message
    }

    if (-not [string]::IsNullOrWhiteSpace($script:ToolkitLogPath)) {
        try {
            $ts = (Get-Date).ToString('yyyy-MM-dd HH:mm:ss.fff')
            [System.IO.File]::AppendAllText($script:ToolkitLogPath, ('[' + $ts + '] ' + $Message + [Environment]::NewLine), $script:ToolkitUtf8NoBom)
        } catch {}
    }
}

function Stop-ToolkitLog {
    param(
        [Parameter(Mandatory = $false)]
        [int]$ExitCode = 0
    )
    if (-not [string]::IsNullOrWhiteSpace($script:ToolkitLogPath)) {
        try {
            $footer = '[' + (Get-Date).ToString('yyyy-MM-dd HH:mm:ss.fff') + '] Session End | ExitCode=' + $ExitCode + [Environment]::NewLine
            [System.IO.File]::AppendAllText($script:ToolkitLogPath, $footer, $script:ToolkitUtf8NoBom)
        } catch {}
    }
    if ($script:ToolkitTranscriptOn) {
        try { Stop-Transcript | Out-Null } catch {}
        $script:ToolkitTranscriptOn = $false
    }
}
