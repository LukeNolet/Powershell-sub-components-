# ============================================================================
# Component : Toolkit-TestEnvironment
# Version   : 1.0.0
# Requires  : Windows PowerShell 5.1 or PowerShell 7.x, Set-StrictMode 2.0 safe
# Depends on: none
# Purpose   : Get-ToolkitTestEnvironment returns the string VM or HOST.
#             VM = the machine reports the Hyper-V guest signature (manufacturer
#             "Microsoft Corporation", model "Virtual Machine"). Anything else,
#             or a machine that cannot be read, is HOST (fail safe).
#             Read-only, no Administrator needed, no names read or stored.
#
#             NOTE FOR AI AGENTS: before you test or debug a script, call this
#             on the machine where the test will run and follow the testing rule
#             your project keeps for it (not stored in this public repository;
#             re-read it before every test). HOST means stop and ask the owner.
# Source    : Win32_ComputerSystem Manufacturer and Model (Microsoft Learn,
#             listed in the README Sources).
# ============================================================================
Set-StrictMode -Version 2.0

function Get-ToolkitTestEnvironment {
    [CmdletBinding()]
    param()
    try {
        $cs = Get-CimInstance -ClassName Win32_ComputerSystem -ErrorAction Stop
        if (([string]$cs.Manufacturer -eq 'Microsoft Corporation') -and ([string]$cs.Model -eq 'Virtual Machine')) { return 'VM' }
    } catch { }
    return 'HOST'
}
