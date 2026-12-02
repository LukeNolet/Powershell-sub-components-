# ============================================================================
# Component : Toolkit-RunAsUser
# Version   : 1.0.0
# Requires  : Windows PowerShell 5.1 or PowerShell 7.x, Set-StrictMode 2.0 safe,
#             FullLanguage mode (Add-Type) for the UserToken and ShellToken methods
# Depends on: BoundedCommand (only for Method Direct)
# Purpose   : Run ONE chosen command as the signed-in user, NOT elevated, from an
#             elevated or SYSTEM script, and get its output and exit code back.
#               Get-ToolkitSignedInUser       - which user is signed in, in which
#                                               session (read-only, starts nothing)
#               Invoke-ToolkitAsSignedInUser  - run an .exe or a short PowerShell
#                                               script as that user, non-elevated,
#                                               with a time limit
#               Invoke-ToolkitCommandInContext - opt-in switch per command:
#                                               -RunAs Current | SignedInUser
#               ConvertTo-ToolkitCmdWrappedCommandLine, ConvertFrom-ToolkitCapturedBytes
#                                             - the command line and output decoding
#                                               used by the above (testable alone)
#             Why a new component: per-user state (dsregcmd /status user fields,
#             WAM / PRT state, HKCU, the user certificate store, user Store apps)
#             is only visible from the user's own non-elevated token. An elevated
#             session sees the admin's view, and SYSTEM (Intune, ScreenConnect,
#             PsExec -s) sees no user at all. Nothing else in this repository
#             starts a process under another token.
#             Methods (Auto picks in this order):
#               SYSTEM         -> UserToken (WTSQueryUserToken + CreateProcessAsUser),
#                                 then ScheduledTask
#               elevated admin -> ShellToken (Explorer's token +
#                                 CreateProcessWithTokenW), then ScheduledTask
#               not elevated   -> Direct (already the right context)
#             Output goes to two files in a fresh folder that only the caller,
#             SYSTEM, Administrators and the target user can use; they are deleted
#             afterwards. Child processes run in a job object and are stopped at
#             the time limit. Nothing is changed on the system except that temp
#             folder and, for ScheduledTask, a one-off task that is deleted again.
# ============================================================================
Set-StrictMode -Version 2.0

$script:ToolkitRunAsUserNativeSource = @'
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;
using System.Security.Principal;
using System.Text;

public static class ToolkitRunAsUserNative
{
    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    public struct STARTUPINFO
    {
        public int cb; public string lpReserved; public string lpDesktop; public string lpTitle;
        public int dwX; public int dwY; public int dwXSize; public int dwYSize;
        public int dwXCountChars; public int dwYCountChars; public int dwFillAttribute; public int dwFlags;
        public short wShowWindow; public short cbReserved2; public IntPtr lpReserved2;
        public IntPtr hStdInput; public IntPtr hStdOutput; public IntPtr hStdError;
    }
    [StructLayout(LayoutKind.Sequential)]
    public struct PROCESS_INFORMATION { public IntPtr hProcess; public IntPtr hThread; public int dwProcessId; public int dwThreadId; }
    [StructLayout(LayoutKind.Sequential)]
    struct WTS_SESSION_INFO { public int SessionId; public IntPtr pWinStationName; public int State; }
    [StructLayout(LayoutKind.Sequential)]
    struct LUID { public uint LowPart; public int HighPart; }
    [StructLayout(LayoutKind.Sequential)]
    struct TOKEN_PRIVILEGES { public int PrivilegeCount; public LUID Luid; public int Attributes; }
    [StructLayout(LayoutKind.Sequential)]
    struct IO_COUNTERS { public ulong a; public ulong b; public ulong c; public ulong d; public ulong e; public ulong f; }
    [StructLayout(LayoutKind.Sequential)]
    struct JOBOBJECT_BASIC_LIMIT_INFORMATION
    {
        public long PerProcessUserTimeLimit; public long PerJobUserTimeLimit; public uint LimitFlags;
        public UIntPtr MinimumWorkingSetSize; public UIntPtr MaximumWorkingSetSize; public uint ActiveProcessLimit;
        public UIntPtr Affinity; public uint PriorityClass; public uint SchedulingClass;
    }
    [StructLayout(LayoutKind.Sequential)]
    struct JOBOBJECT_EXTENDED_LIMIT_INFORMATION
    {
        public JOBOBJECT_BASIC_LIMIT_INFORMATION BasicLimitInformation; public IO_COUNTERS IoInfo;
        public UIntPtr ProcessMemoryLimit; public UIntPtr JobMemoryLimit; public UIntPtr PeakProcessMemoryUsed; public UIntPtr PeakJobMemoryUsed;
    }

    [DllImport("wtsapi32.dll", SetLastError = true)]
    static extern bool WTSEnumerateSessionsW(IntPtr hServer, int reserved, int version, out IntPtr ppSessionInfo, out int count);
    [DllImport("wtsapi32.dll", SetLastError = true)]
    static extern bool WTSQuerySessionInformationW(IntPtr hServer, int sessionId, int infoClass, out IntPtr buffer, out int bytes);
    [DllImport("wtsapi32.dll")]
    static extern void WTSFreeMemory(IntPtr memory);
    [DllImport("wtsapi32.dll", SetLastError = true)]
    static extern bool WTSQueryUserToken(int sessionId, out IntPtr token);
    [DllImport("kernel32.dll")]
    static extern uint WTSGetActiveConsoleSessionId();
    [DllImport("kernel32.dll", SetLastError = true)]
    static extern bool CloseHandle(IntPtr h);
    [DllImport("kernel32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
    static extern IntPtr CreateJobObjectW(IntPtr attrs, string name);
    [DllImport("kernel32.dll", SetLastError = true)]
    static extern bool SetInformationJobObject(IntPtr job, int infoClass, ref JOBOBJECT_EXTENDED_LIMIT_INFORMATION info, int length);
    [DllImport("kernel32.dll", SetLastError = true)]
    static extern bool AssignProcessToJobObject(IntPtr job, IntPtr process);
    [DllImport("kernel32.dll", SetLastError = true)]
    static extern bool TerminateJobObject(IntPtr job, uint exitCode);
    [DllImport("kernel32.dll", SetLastError = true)]
    static extern bool TerminateProcess(IntPtr process, uint exitCode);
    [DllImport("kernel32.dll", SetLastError = true)]
    static extern uint ResumeThread(IntPtr thread);
    [DllImport("kernel32.dll", SetLastError = true)]
    static extern uint WaitForSingleObject(IntPtr h, uint ms);
    [DllImport("kernel32.dll", SetLastError = true)]
    static extern bool GetExitCodeProcess(IntPtr process, out uint code);
    [DllImport("kernel32.dll", SetLastError = true)]
    static extern IntPtr OpenProcess(uint access, bool inherit, int pid);
    [DllImport("kernel32.dll")]
    static extern IntPtr GetCurrentProcess();
    [DllImport("advapi32.dll", SetLastError = true)]
    static extern bool OpenProcessToken(IntPtr process, uint access, out IntPtr token);
    [DllImport("advapi32.dll", SetLastError = true)]
    static extern bool DuplicateTokenEx(IntPtr token, uint access, IntPtr attrs, int impersonationLevel, int tokenType, out IntPtr newToken);
    [DllImport("advapi32.dll", SetLastError = true)]
    static extern bool GetTokenInformation(IntPtr token, int infoClass, IntPtr info, int length, out int returned);
    [DllImport("advapi32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
    static extern bool LookupPrivilegeValueW(string system, string name, out LUID luid);
    [DllImport("advapi32.dll", SetLastError = true)]
    static extern bool AdjustTokenPrivileges(IntPtr token, bool disableAll, ref TOKEN_PRIVILEGES state, int length, IntPtr previous, IntPtr returned);
    [DllImport("advapi32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
    static extern bool CreateProcessAsUserW(IntPtr token, string app, StringBuilder cmd, IntPtr pa, IntPtr ta, bool inherit, uint flags, IntPtr env, string cwd, ref STARTUPINFO si, out PROCESS_INFORMATION pi);
    [DllImport("advapi32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
    static extern bool CreateProcessWithTokenW(IntPtr token, uint logonFlags, string app, StringBuilder cmd, uint flags, IntPtr env, string cwd, ref STARTUPINFO si, out PROCESS_INFORMATION pi);
    [DllImport("userenv.dll", SetLastError = true)]
    static extern bool CreateEnvironmentBlock(out IntPtr env, IntPtr token, bool inherit);
    [DllImport("userenv.dll", SetLastError = true)]
    static extern bool DestroyEnvironmentBlock(IntPtr env);
    [DllImport("user32.dll")]
    static extern IntPtr GetShellWindow();
    [DllImport("user32.dll", SetLastError = true)]
    static extern uint GetWindowThreadProcessId(IntPtr hwnd, out int pid);

    const uint TOKEN_ASSIGN_PRIMARY = 0x1, TOKEN_DUPLICATE = 0x2, TOKEN_IMPERSONATE = 0x4, TOKEN_QUERY = 0x8;
    const uint TOKEN_ADJUST_PRIVILEGES = 0x20, TOKEN_ADJUST_DEFAULT = 0x80, TOKEN_ADJUST_SESSIONID = 0x100;
    const uint PROCESS_QUERY_LIMITED_INFORMATION = 0x1000;
    const uint CREATE_SUSPENDED = 0x4, CREATE_NEW_CONSOLE = 0x10, CREATE_UNICODE_ENVIRONMENT = 0x400, CREATE_NO_WINDOW = 0x08000000;
    const uint WAIT_OBJECT_0 = 0, WAIT_TIMEOUT = 0x102;
    const int STARTF_USESHOWWINDOW = 0x1;
    const uint JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE = 0x2000;

    public class SessionInfo
    {
        public int SessionId; public string State = ""; public string UserName = ""; public string Domain = ""; public bool IsConsole;
    }

    public class RunResult
    {
        public bool Started; public int ExitCode = -1; public bool TimedOut; public int Win32Error; public string FailedStep = "";
        public string UserSid = ""; public string UserName = ""; public int SessionId = -1; public bool TokenElevated;
        public bool JobAssigned; public int ProcessId; public bool NoWindowFlagDropped;
    }

    static readonly string[] StateNames = { "Active", "Connected", "ConnectQuery", "Shadow", "Disconnected", "Idle", "Listen", "Reset", "Down", "Init" };

    static string QueryString(int sessionId, int infoClass)
    {
        IntPtr buf; int bytes;
        if (!WTSQuerySessionInformationW(IntPtr.Zero, sessionId, infoClass, out buf, out bytes)) return "";
        try { return Marshal.PtrToStringUni(buf) ?? ""; } finally { WTSFreeMemory(buf); }
    }

    public static List<SessionInfo> GetSessions()
    {
        List<SessionInfo> list = new List<SessionInfo>();
        uint console = WTSGetActiveConsoleSessionId();
        IntPtr p; int count;
        if (!WTSEnumerateSessionsW(IntPtr.Zero, 0, 1, out p, out count)) return list;
        try
        {
            int size = Marshal.SizeOf(typeof(WTS_SESSION_INFO));
            for (int i = 0; i < count; i++)
            {
                WTS_SESSION_INFO s = (WTS_SESSION_INFO)Marshal.PtrToStructure(new IntPtr(p.ToInt64() + (long)i * size), typeof(WTS_SESSION_INFO));
                SessionInfo si = new SessionInfo();
                si.SessionId = s.SessionId;
                si.State = (s.State >= 0 && s.State < StateNames.Length) ? StateNames[s.State] : s.State.ToString();
                si.UserName = QueryString(s.SessionId, 5);
                si.Domain = QueryString(s.SessionId, 7);
                si.IsConsole = ((uint)s.SessionId == console);
                list.Add(si);
            }
        }
        finally { WTSFreeMemory(p); }
        return list;
    }

    public static bool EnablePrivilege(string name)
    {
        IntPtr tok;
        if (!OpenProcessToken(GetCurrentProcess(), TOKEN_ADJUST_PRIVILEGES | TOKEN_QUERY, out tok)) return false;
        try
        {
            TOKEN_PRIVILEGES tp = new TOKEN_PRIVILEGES();
            tp.PrivilegeCount = 1; tp.Attributes = 2;
            if (!LookupPrivilegeValueW(null, name, out tp.Luid)) return false;
            if (!AdjustTokenPrivileges(tok, false, ref tp, 0, IntPtr.Zero, IntPtr.Zero)) return false;
            return Marshal.GetLastWin32Error() == 0;
        }
        finally { CloseHandle(tok); }
    }

    static void ReadTokenInfo(IntPtr token, RunResult r)
    {
        int len;
        IntPtr buf = Marshal.AllocHGlobal(256);
        try
        {
            if (GetTokenInformation(token, 1, buf, 256, out len))
            {
                IntPtr sidPtr = Marshal.ReadIntPtr(buf);
                SecurityIdentifier sid = new SecurityIdentifier(sidPtr);
                r.UserSid = sid.Value;
                try { r.UserName = sid.Translate(typeof(NTAccount)).Value; } catch { r.UserName = sid.Value; }
            }
            if (GetTokenInformation(token, 20, buf, 4, out len)) r.TokenElevated = Marshal.ReadInt32(buf) != 0;
            if (GetTokenInformation(token, 12, buf, 4, out len)) r.SessionId = Marshal.ReadInt32(buf);
        }
        finally { Marshal.FreeHGlobal(buf); }
    }

    static IntPtr NewKillOnCloseJob()
    {
        IntPtr job = CreateJobObjectW(IntPtr.Zero, null);
        if (job == IntPtr.Zero) return IntPtr.Zero;
        JOBOBJECT_EXTENDED_LIMIT_INFORMATION info = new JOBOBJECT_EXTENDED_LIMIT_INFORMATION();
        info.BasicLimitInformation.LimitFlags = JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE;
        if (!SetInformationJobObject(job, 9, ref info, Marshal.SizeOf(typeof(JOBOBJECT_EXTENDED_LIMIT_INFORMATION)))) { CloseHandle(job); return IntPtr.Zero; }
        return job;
    }

    // Starts the command suspended under the given primary token, puts it in a
    // kill-on-close job (so the whole tree stops at the time limit), resumes it
    // and waits. useWithToken: CreateProcessWithTokenW (admin, needs
    // SeImpersonatePrivilege) instead of CreateProcessAsUserW (SYSTEM).
    static void RunWithToken(IntPtr token, bool useWithToken, string commandLine, string cwd, int timeoutMs, RunResult r)
    {
        ReadTokenInfo(token, r);
        IntPtr env = IntPtr.Zero;
        if (!CreateEnvironmentBlock(out env, token, false)) env = IntPtr.Zero;
        IntPtr job = NewKillOnCloseJob();
        PROCESS_INFORMATION pi = new PROCESS_INFORMATION();
        try
        {
            STARTUPINFO si = new STARTUPINFO();
            si.cb = Marshal.SizeOf(typeof(STARTUPINFO));
            si.lpDesktop = "winsta0\\default";
            si.dwFlags = STARTF_USESHOWWINDOW;
            si.wShowWindow = 0;
            uint flags = CREATE_SUSPENDED | CREATE_NO_WINDOW;
            if (env != IntPtr.Zero) flags |= CREATE_UNICODE_ENVIRONMENT;
            bool ok;
            if (useWithToken)
            {
                ok = CreateProcessWithTokenW(token, 0, null, new StringBuilder(commandLine), flags, env, cwd, ref si, out pi);
                if (!ok && Marshal.GetLastWin32Error() == 87)
                {
                    // The documented flag list for this API does not name CREATE_NO_WINDOW:
                    // retry with a new, hidden console instead.
                    r.NoWindowFlagDropped = true;
                    flags = (flags & ~CREATE_NO_WINDOW) | CREATE_NEW_CONSOLE;
                    ok = CreateProcessWithTokenW(token, 0, null, new StringBuilder(commandLine), flags, env, cwd, ref si, out pi);
                }
            }
            else
            {
                ok = CreateProcessAsUserW(token, null, new StringBuilder(commandLine), IntPtr.Zero, IntPtr.Zero, false, flags, env, cwd, ref si, out pi);
            }
            if (!ok) { r.Win32Error = Marshal.GetLastWin32Error(); r.FailedStep = useWithToken ? "CreateProcessWithTokenW" : "CreateProcessAsUserW"; return; }
            r.Started = true;
            r.ProcessId = pi.dwProcessId;
            if (job != IntPtr.Zero) r.JobAssigned = AssignProcessToJobObject(job, pi.hProcess);
            ResumeThread(pi.hThread);
            uint w = WaitForSingleObject(pi.hProcess, (uint)timeoutMs);
            if (w == WAIT_TIMEOUT)
            {
                r.TimedOut = true;
                if (r.JobAssigned) TerminateJobObject(job, 1); else TerminateProcess(pi.hProcess, 1);
                WaitForSingleObject(pi.hProcess, 5000);
            }
            uint code;
            if (!r.TimedOut && GetExitCodeProcess(pi.hProcess, out code)) r.ExitCode = unchecked((int)code);
        }
        finally
        {
            if (pi.hThread != IntPtr.Zero) CloseHandle(pi.hThread);
            if (pi.hProcess != IntPtr.Zero) CloseHandle(pi.hProcess);
            if (env != IntPtr.Zero) DestroyEnvironmentBlock(env);
            // Closing a kill-on-close job also stops anything the command left running.
            if (job != IntPtr.Zero) CloseHandle(job);
        }
    }

    // From SYSTEM: the token Windows gave the user's session (the filtered,
    // non-elevated token when UAC is on), then CreateProcessAsUserW.
    public static RunResult RunAsSessionUser(int sessionId, string commandLine, string cwd, int timeoutMs)
    {
        RunResult r = new RunResult();
        EnablePrivilege("SeTcbPrivilege");
        EnablePrivilege("SeAssignPrimaryTokenPrivilege");
        EnablePrivilege("SeIncreaseQuotaPrivilege");
        IntPtr userToken, primary;
        if (!WTSQueryUserToken(sessionId, out userToken)) { r.Win32Error = Marshal.GetLastWin32Error(); r.FailedStep = "WTSQueryUserToken"; return r; }
        try
        {
            if (!DuplicateTokenEx(userToken, 0x02000000, IntPtr.Zero, 2, 1, out primary)) { r.Win32Error = Marshal.GetLastWin32Error(); r.FailedStep = "DuplicateTokenEx"; return r; }
            try { RunWithToken(primary, false, commandLine, cwd, timeoutMs, r); } finally { CloseHandle(primary); }
        }
        finally { CloseHandle(userToken); }
        return r;
    }

    // From an elevated admin: the token of the shell (Explorer) on this desktop,
    // which is the signed-in user's normal, non-elevated token, then
    // CreateProcessWithTokenW.
    public static RunResult RunAsShellUser(string commandLine, string cwd, int timeoutMs)
    {
        RunResult r = new RunResult();
        EnablePrivilege("SeImpersonatePrivilege");
        IntPtr hwnd = GetShellWindow();
        if (hwnd == IntPtr.Zero) { r.FailedStep = "GetShellWindow"; return r; }
        int pid;
        GetWindowThreadProcessId(hwnd, out pid);
        if (pid == 0) { r.Win32Error = Marshal.GetLastWin32Error(); r.FailedStep = "GetWindowThreadProcessId"; return r; }
        IntPtr proc = OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION, false, pid);
        if (proc == IntPtr.Zero) { r.Win32Error = Marshal.GetLastWin32Error(); r.FailedStep = "OpenProcess"; return r; }
        IntPtr shellToken = IntPtr.Zero, primary = IntPtr.Zero;
        try
        {
            if (!OpenProcessToken(proc, TOKEN_DUPLICATE | TOKEN_QUERY | TOKEN_IMPERSONATE, out shellToken))
            {
                // Explorer of another account (over-the-shoulder elevation): its token
                // may only be opened with SeDebugPrivilege, which Administrators hold.
                EnablePrivilege("SeDebugPrivilege");
                if (!OpenProcessToken(proc, TOKEN_DUPLICATE | TOKEN_QUERY | TOKEN_IMPERSONATE, out shellToken)) { r.Win32Error = Marshal.GetLastWin32Error(); r.FailedStep = "OpenProcessToken"; return r; }
            }
            uint access = TOKEN_QUERY | TOKEN_ASSIGN_PRIMARY | TOKEN_DUPLICATE | TOKEN_IMPERSONATE | TOKEN_ADJUST_DEFAULT | TOKEN_ADJUST_SESSIONID;
            if (!DuplicateTokenEx(shellToken, access, IntPtr.Zero, 2, 1, out primary)) { r.Win32Error = Marshal.GetLastWin32Error(); r.FailedStep = "DuplicateTokenEx"; return r; }
            RunWithToken(primary, true, commandLine, cwd, timeoutMs, r);
        }
        finally
        {
            if (primary != IntPtr.Zero) CloseHandle(primary);
            if (shellToken != IntPtr.Zero) CloseHandle(shellToken);
            CloseHandle(proc);
        }
        return r;
    }
}
'@

# ---------------------------------------------------------------------------
# Small helpers (no side effects)
# ---------------------------------------------------------------------------

# Builds:  /d /s /c ""<exe>" args 1>>"<out>" 2>>"<err>""
# cmd.exe does the redirection because output handles cannot be passed to a
# process in another session (SYSTEM is session 0) or reliably through
# CreateProcessWithTokenW. Arguments that contain cmd.exe special characters
# or spaces are quoted, so & | < > ^ ( ) are literal. A double quote, percent
# sign or line break cannot be passed safely through cmd.exe and is refused.
function ConvertTo-ToolkitCmdWrappedCommandLine {
    param(
        [Parameter(Mandatory = $true)][string]$ProgramPath,
        [string[]]$Arguments = @(),
        [Parameter(Mandatory = $true)][string]$OutFile,
        [Parameter(Mandatory = $true)][string]$ErrFile
    )
    $res = [ordered]@{ Ok = $false; CmdArguments = ''; Error = '' }
    $parts = New-Object System.Collections.Generic.List[string]
    $parts.Add('"' + $ProgramPath + '"')
    foreach ($a in @($Arguments)) {
        if ($null -eq $a) { continue }
        $s = [string]$a
        if ($s -match '["%\r\n]') {
            $res.Error = 'Argument contains a double quote, percent sign or line break, which cannot pass safely through cmd.exe: ' + $s
            return [PSCustomObject]$res
        }
        if ($s -eq '' -or $s -match '[\s&|<>^(),;=!]') {
            # A trailing backslash would escape the closing quote for the program.
            if ($s.EndsWith('\')) { $s = $s + '\' }
            $parts.Add('"' + $s + '"')
        } else { $parts.Add($s) }
    }
    foreach ($p in @($ProgramPath, $OutFile, $ErrFile)) {
        if ($p -match '["%\r\n]') { $res.Error = 'Path contains a double quote, percent sign or line break: ' + $p; return [PSCustomObject]$res }
    }
    $inner = ($parts.ToArray() -join ' ') + ' 1>>"' + $OutFile + '" 2>>"' + $ErrFile + '"'
    $res.CmdArguments = '/d /s /c "' + $inner + '"'
    # cmd.exe accepts at most 8191 characters on its command line.
    if (($res.CmdArguments.Length + 40) -gt 8191) {
        $res.Error = 'Command line is ' + $res.CmdArguments.Length + ' characters; cmd.exe accepts at most 8191.'
        $res.CmdArguments = ''
        return [PSCustomObject]$res
    }
    $res.Ok = $true
    return [PSCustomObject]$res
}

# Output written through a file: UTF-16 (BOM or NUL bytes), UTF-8, else the
# OEM code page that console programs use when redirected.
function ConvertFrom-ToolkitCapturedBytes {
    param([byte[]]$Bytes)
    if ($null -eq $Bytes -or $Bytes.Length -eq 0) { return '' }
    if ($Bytes.Length -ge 2 -and $Bytes[0] -eq 0xFF -and $Bytes[1] -eq 0xFE) {
        return [System.Text.Encoding]::Unicode.GetString($Bytes, 2, $Bytes.Length - 2)
    }
    if ($Bytes.Length -ge 3 -and $Bytes[0] -eq 0xEF -and $Bytes[1] -eq 0xBB -and $Bytes[2] -eq 0xBF) {
        return [System.Text.Encoding]::UTF8.GetString($Bytes, 3, $Bytes.Length - 3)
    }
    $nul = 0
    $limit = [Math]::Min($Bytes.Length, 512)
    for ($i = 1; $i -lt $limit; $i += 2) { if ($Bytes[$i] -eq 0) { $nul++ } }
    if ($limit -ge 4 -and $nul -ge [int]($limit / 4)) {
        return [System.Text.Encoding]::Unicode.GetString($Bytes)
    }
    try {
        $strict = New-Object System.Text.UTF8Encoding($false, $true)
        return $strict.GetString($Bytes)
    } catch {}
    try {
        $oem = [System.Globalization.CultureInfo]::CurrentCulture.TextInfo.OEMCodePage
        return [System.Text.Encoding]::GetEncoding($oem).GetString($Bytes)
    } catch {
        return [System.Text.Encoding]::Default.GetString($Bytes)
    }
}

function Get-ToolkitRunAsUserCallerKind {
    $kind = [ordered]@{ IsWindows = $true; IsSystem = $false; IsElevated = $false; Sid = ''; Name = ''; SessionId = -1; FullLanguage = $true }
    if ($PSVersionTable.PSVersion.Major -ge 6) {
        $isWin = $false
        try { $isWin = [bool](Get-Variable -Name 'IsWindows' -ValueOnly -ErrorAction Stop) } catch {}
        $kind.IsWindows = $isWin
    }
    try { $kind.FullLanguage = ([string]$ExecutionContext.SessionState.LanguageMode -eq 'FullLanguage') } catch {}
    if (-not $kind.IsWindows) { return [PSCustomObject]$kind }
    try {
        $id = [System.Security.Principal.WindowsIdentity]::GetCurrent()
        $kind.Sid = $id.User.Value
        $kind.Name = $id.Name
        $kind.IsSystem = ($kind.Sid -eq 'S-1-5-18')
        $kind.IsElevated = (New-Object System.Security.Principal.WindowsPrincipal($id)).IsInRole([System.Security.Principal.WindowsBuiltInRole]::Administrator)
    } catch {}
    try { $kind.SessionId = [System.Diagnostics.Process]::GetCurrentProcess().SessionId } catch {}
    return [PSCustomObject]$kind
}

function Initialize-ToolkitRunAsUserNative {
    if ('ToolkitRunAsUserNative' -as [type]) { return $true }
    try {
        Add-Type -TypeDefinition $script:ToolkitRunAsUserNativeSource -Language CSharp -ErrorAction Stop
        return $true
    } catch {
        $script:ToolkitRunAsUserNativeError = $_.Exception.Message
        return $false
    }
}
$script:ToolkitRunAsUserNativeError = ''

# ---------------------------------------------------------------------------
# Who is signed in (read-only)
# ---------------------------------------------------------------------------

# Picks the session to run in: -SessionId if given; otherwise the caller's own
# session when a user is signed in there (elevated admin at the desk); otherwise
# the console session; otherwise the first Active session with a user (RDP);
# otherwise the first Disconnected one (flagged, the user is not at the screen).
function Get-ToolkitSignedInUser {
    param([int]$SessionId = -1)
    $res = [ordered]@{
        Found = $false; SessionId = -1; UserName = ''; Domain = ''; Account = ''; Sid = ''; State = ''
        IsConsole = $false; Disconnected = $false; Sessions = @(); Reason = ''
    }
    $caller = Get-ToolkitRunAsUserCallerKind
    if (-not $caller.IsWindows) { $res.Reason = 'Not Windows.'; return [PSCustomObject]$res }
    if (-not $caller.FullLanguage) { $res.Reason = 'PowerShell is in ' + $ExecutionContext.SessionState.LanguageMode + ' mode, so sessions cannot be listed.'; return [PSCustomObject]$res }
    if (-not (Initialize-ToolkitRunAsUserNative)) { $res.Reason = 'Native helper could not be compiled: ' + $script:ToolkitRunAsUserNativeError; return [PSCustomObject]$res }
    $all = @()
    try { $all = @([ToolkitRunAsUserNative]::GetSessions()) } catch { $res.Reason = 'Sessions could not be listed: ' + $_.Exception.Message; return [PSCustomObject]$res }
    $res.Sessions = @($all | ForEach-Object {
        [PSCustomObject]@{ SessionId = $_.SessionId; State = $_.State; UserName = $_.UserName; Domain = $_.Domain; IsConsole = $_.IsConsole }
    })
    $withUser = @($all | Where-Object { -not [string]::IsNullOrEmpty($_.UserName) })
    $pick = $null
    if ($SessionId -ge 0) {
        $pick = @($withUser | Where-Object { $_.SessionId -eq $SessionId }) | Select-Object -First 1
        if ($null -eq $pick) { $res.Reason = 'No user is signed in to session ' + $SessionId + '.'; return [PSCustomObject]$res }
    } else {
        if (-not $caller.IsSystem -and $caller.SessionId -gt 0) {
            $pick = @($withUser | Where-Object { $_.SessionId -eq $caller.SessionId -and $_.State -eq 'Active' }) | Select-Object -First 1
        }
        if ($null -eq $pick) { $pick = @($withUser | Where-Object { $_.IsConsole -and $_.State -eq 'Active' }) | Select-Object -First 1 }
        if ($null -eq $pick) { $pick = @($withUser | Where-Object { $_.State -eq 'Active' }) | Select-Object -First 1 }
        if ($null -eq $pick) { $pick = @($withUser | Where-Object { $_.State -eq 'Disconnected' }) | Select-Object -First 1 }
    }
    if ($null -eq $pick) { $res.Reason = 'No user is signed in (no session with a user name).'; return [PSCustomObject]$res }
    $res.Found = $true
    $res.SessionId = $pick.SessionId
    $res.UserName = $pick.UserName
    $res.Domain = $pick.Domain
    $res.Account = $pick.UserName
    if (-not [string]::IsNullOrEmpty($pick.Domain)) { $res.Account = $pick.Domain + '\' + $pick.UserName }
    $res.State = $pick.State
    $res.IsConsole = $pick.IsConsole
    $res.Disconnected = ($pick.State -eq 'Disconnected')
    try { $res.Sid = (New-Object System.Security.Principal.NTAccount($res.Account)).Translate([System.Security.Principal.SecurityIdentifier]).Value } catch {}
    return [PSCustomObject]$res
}

# ---------------------------------------------------------------------------
# Work folder: caller, SYSTEM and Administrators full control; the target user
# may only read the folder and the script file, and write the two output files.
# Nothing else can be created there by the user.
# ---------------------------------------------------------------------------
function New-ToolkitRunAsUserWorkFolder {
    param([string]$UserSid = '', [string]$Root = '', [string]$ScriptText = '')
    $res = [ordered]@{ Ok = $false; Path = ''; OutFile = ''; ErrFile = ''; ScriptFile = ''; Error = '' }
    try {
        if ([string]::IsNullOrEmpty($Root)) { $Root = [System.IO.Path]::GetTempPath() }
        $dir = Join-Path $Root ('TkRunAsUser-' + [guid]::NewGuid().ToString('N'))
        [void][System.IO.Directory]::CreateDirectory($dir)
        $res.Path = $dir
        $res.OutFile = Join-Path $dir 'stdout.txt'
        $res.ErrFile = Join-Path $dir 'stderr.txt'
        [System.IO.File]::WriteAllBytes($res.OutFile, [byte[]]@())
        [System.IO.File]::WriteAllBytes($res.ErrFile, [byte[]]@())
        if (-not [string]::IsNullOrEmpty($ScriptText)) {
            $res.ScriptFile = Join-Path $dir 'script.txt'
            [System.IO.File]::WriteAllText($res.ScriptFile, $ScriptText, (New-Object System.Text.UTF8Encoding($true)))
        }
        if (-not [string]::IsNullOrEmpty($UserSid)) {
            $inherit = [System.Security.AccessControl.InheritanceFlags]'ContainerInherit, ObjectInherit'
            $none = [System.Security.AccessControl.InheritanceFlags]::None
            $prop = [System.Security.AccessControl.PropagationFlags]::None
            $owners = @('S-1-5-18', 'S-1-5-32-544', [System.Security.Principal.WindowsIdentity]::GetCurrent().User.Value) | Select-Object -Unique
            $acl = New-Object System.Security.AccessControl.DirectorySecurity
            $acl.SetAccessRuleProtection($true, $false)
            foreach ($sid in $owners) {
                $acl.AddAccessRule((New-Object System.Security.AccessControl.FileSystemAccessRule((New-Object System.Security.Principal.SecurityIdentifier($sid)), 'FullControl', $inherit, $prop, 'Allow')))
            }
            $u = New-Object System.Security.Principal.SecurityIdentifier($UserSid)
            $acl.AddAccessRule((New-Object System.Security.AccessControl.FileSystemAccessRule($u, 'ReadAndExecute', $none, $prop, 'Allow')))
            Set-Acl -LiteralPath $dir -AclObject $acl -ErrorAction Stop
            foreach ($f in @($res.OutFile, $res.ErrFile)) {
                $fa = Get-Acl -LiteralPath $f
                $fa.AddAccessRule((New-Object System.Security.AccessControl.FileSystemAccessRule($u, 'Read, Write', 'Allow')))
                Set-Acl -LiteralPath $f -AclObject $fa -ErrorAction Stop
            }
            if (-not [string]::IsNullOrEmpty($res.ScriptFile)) {
                $fa = Get-Acl -LiteralPath $res.ScriptFile
                $fa.AddAccessRule((New-Object System.Security.AccessControl.FileSystemAccessRule($u, 'Read', 'Allow')))
                Set-Acl -LiteralPath $res.ScriptFile -AclObject $fa -ErrorAction Stop
            }
        }
        $res.Ok = $true
    } catch {
        $res.Error = $_.Exception.Message
    }
    return [PSCustomObject]$res
}

# Deletes only the known files and then the (now empty) folder, never a
# recursive delete, so nothing the command may have left can redirect it.
function Remove-ToolkitRunAsUserWorkFolder {
    param($Work)
    if ($null -eq $Work -or [string]::IsNullOrEmpty([string]$Work.Path)) { return $true }
    # A program stopped at the time limit can hold the output file for a moment,
    # so try for up to 10 seconds.
    for ($attempt = 0; $attempt -lt 20; $attempt++) {
        $ok = $true
        foreach ($f in @($Work.OutFile, $Work.ErrFile, $Work.ScriptFile)) {
            if ([string]::IsNullOrEmpty([string]$f)) { continue }
            try { if ([System.IO.File]::Exists($f)) { [System.IO.File]::Delete($f) } } catch { $ok = $false }
        }
        try { if ([System.IO.Directory]::Exists($Work.Path)) { [System.IO.Directory]::Delete($Work.Path, $false) } } catch { $ok = $false }
        if ($ok) { return $true }
        Start-Sleep -Milliseconds 500
    }
    return $false
}

# Stops the cmd.exe whose command line names this run's work folder, and every
# process below it. Used after a scheduled task is stopped at the time limit.
function Stop-ToolkitRunAsUserProcessTree {
    param([Parameter(Mandatory = $true)][string]$Marker)
    try {
        $all = @(Get-CimInstance -ClassName Win32_Process -ErrorAction Stop | Select-Object ProcessId, ParentProcessId, CommandLine)
        $kill = New-Object System.Collections.Generic.List[int]
        foreach ($p in $all) {
            $cl = [string]$p.CommandLine
            if ($cl.IndexOf($Marker, [System.StringComparison]::OrdinalIgnoreCase) -ge 0) { $kill.Add([int]$p.ProcessId) }
        }
        $i = 0
        while ($i -lt $kill.Count) {
            $parent = $kill[$i]
            foreach ($p in $all) { if ([int]$p.ParentProcessId -eq $parent -and -not $kill.Contains([int]$p.ProcessId)) { $kill.Add([int]$p.ProcessId) } }
            $i++
        }
        for ($j = $kill.Count - 1; $j -ge 0; $j--) { try { Stop-Process -Id $kill[$j] -Force -ErrorAction Stop } catch {} }
    } catch {}
}

function Read-ToolkitRunAsUserFile {
    param([string]$Path)
    try { return (ConvertFrom-ToolkitCapturedBytes -Bytes ([System.IO.File]::ReadAllBytes($Path))) } catch { return '' }
}

function Format-ToolkitXmlText {
    param([string]$Text)
    return [System.Security.SecurityElement]::Escape([string]$Text)
}

# One-off task: interactive token of the signed-in user, least privilege, no
# trigger, deleted afterwards. Uses the Task Scheduler COM API, which works the
# same in Windows PowerShell 5.1, PowerShell 7 and 32-bit PowerShell.
function Invoke-ToolkitRunAsUserScheduledTask {
    param([string]$Account, [string]$CmdPath, [string]$CmdArguments, [string]$WorkingDirectory, [int]$TimeoutSeconds)
    $r = [ordered]@{ Started = $false; ExitCode = -1; TimedOut = $false; Error = ''; TaskDeleted = $true }
    $name = 'Toolkit-RunAsUser-' + [guid]::NewGuid().ToString('N')
    $folder = $null
    $registered = $false
    try {
        $svc = New-Object -ComObject 'Schedule.Service'
        $svc.Connect()
        $folder = $svc.GetFolder('\')
        $limit = 'PT' + ($TimeoutSeconds + 60) + 'S'
        $xml = '<?xml version="1.0" encoding="UTF-16"?>' +
            '<Task version="1.2" xmlns="http://schemas.microsoft.com/windows/2004/02/mit/task">' +
            '<RegistrationInfo><Description>One-off run of a read-only command as the signed-in user. Deleted automatically.</Description></RegistrationInfo>' +
            '<Principals><Principal id="Author"><UserId>' + (Format-ToolkitXmlText $Account) + '</UserId><LogonType>InteractiveToken</LogonType><RunLevel>LeastPrivilege</RunLevel></Principal></Principals>' +
            '<Settings><MultipleInstancesPolicy>IgnoreNew</MultipleInstancesPolicy><DisallowStartIfOnBatteries>false</DisallowStartIfOnBatteries>' +
            '<StopIfGoingOnBatteries>false</StopIfGoingOnBatteries><AllowHardTerminate>true</AllowHardTerminate><StartWhenAvailable>false</StartWhenAvailable>' +
            '<AllowStartOnDemand>true</AllowStartOnDemand><Enabled>true</Enabled><Hidden>true</Hidden><ExecutionTimeLimit>' + $limit + '</ExecutionTimeLimit>' +
            '<Priority>7</Priority><IdleSettings><StopOnIdleEnd>false</StopOnIdleEnd><RestartOnIdle>false</RestartOnIdle></IdleSettings></Settings>' +
            '<Actions Context="Author"><Exec><Command>' + (Format-ToolkitXmlText $CmdPath) + '</Command><Arguments>' + (Format-ToolkitXmlText $CmdArguments) + '</Arguments>' +
            '<WorkingDirectory>' + (Format-ToolkitXmlText $WorkingDirectory) + '</WorkingDirectory></Exec></Actions></Task>'
        # 6 = TASK_CREATE_OR_UPDATE, 3 = TASK_LOGON_INTERACTIVE_TOKEN
        $task = $folder.RegisterTask($name, $xml, 6, $Account, $null, 3)
        $registered = $true
        $r.TaskDeleted = $false
        $started = Get-Date
        [void]$task.Run($null)
        $seenRunning = $false
        $deadline = $started.AddSeconds($TimeoutSeconds)
        while ($true) {
            Start-Sleep -Milliseconds 250
            $t = $folder.GetTask($name)
            $state = [int]$t.State
            if ($state -eq 4) { $seenRunning = $true; $r.Started = $true }
            $last = [int64]0
            try { $last = [int64]$t.LastTaskResult } catch {}
            $ran = $false
            try { $ran = ($t.LastRunTime -ge $started.AddSeconds(-2)) } catch {}
            # 0x41303 SCHED_S_TASK_HAS_NOT_RUN, 0x41301 SCHED_S_TASK_RUNNING
            if ($state -ne 4 -and ($seenRunning -or $ran) -and $last -ne 0x41303 -and $last -ne 0x41301) {
                $r.Started = $true
                if ($last -gt [int]::MaxValue) { $last = $last - 4294967296 }
                $r.ExitCode = [int]$last
                break
            }
            if ((Get-Date) -gt $deadline) {
                if ($seenRunning -or $ran) {
                    $r.TimedOut = $true
                    try { $t.Stop(0) } catch {}
                } else {
                    $r.Error = 'The task did not start in time (last result 0x' + ('{0:X8}' -f ([int64]$last -band 0xFFFFFFFF)) + ').'
                }
                break
            }
            if (-not $seenRunning -and -not $ran -and ((Get-Date) -gt $started.AddSeconds(15)) -and $last -ne 0x41303 -and $last -ne 0) {
                $r.Error = 'The task could not start (last result 0x' + ('{0:X8}' -f ([int64]$last -band 0xFFFFFFFF)) + ').'
                break
            }
        }
    } catch {
        $r.Error = $_.Exception.Message
    } finally {
        if ($registered -and $null -ne $folder) {
            try { $folder.DeleteTask($name, 0); $r.TaskDeleted = $true } catch { $r.TaskDeleted = $false }
        }
    }
    return [PSCustomObject]$r
}

# ---------------------------------------------------------------------------
# Run one command as the signed-in user
# ---------------------------------------------------------------------------

# PowerShell command that runs a script file through [ScriptBlock]::Create, so
# the execution policy (which applies to script files) does not block it, and
# writes UTF-8 so non-English text survives the output file.
function Get-ToolkitRunAsUserScriptArguments {
    param([Parameter(Mandatory = $true)][string]$ScriptFile)
    $q = $ScriptFile -replace "'", "''"
    $cmd = "[Console]::OutputEncoding=[Text.Encoding]::UTF8;`$ProgressPreference='SilentlyContinue';& ([ScriptBlock]::Create([IO.File]::ReadAllText('" + $q + "')))"
    return @('-NoLogo', '-NoProfile', '-NonInteractive', '-Command', $cmd)
}

function Invoke-ToolkitAsSignedInUser {
    [CmdletBinding(DefaultParameterSetName = 'Program')]
    param(
        [Parameter(Mandatory = $true, ParameterSetName = 'Program')][string]$FilePath,
        [Parameter(ParameterSetName = 'Program')][string[]]$Arguments = @(),
        [Parameter(Mandatory = $true, ParameterSetName = 'Script')][string]$ScriptText,
        [ValidateRange(1, 3600)][int]$TimeoutSeconds = 60,
        [ValidateSet('Auto', 'Direct', 'UserToken', 'ShellToken', 'ScheduledTask')][string]$Method = 'Auto',
        [switch]$NoScheduledTaskFallback,
        [switch]$RequireNonElevated,
        [int]$SessionId = -1,
        [string]$WorkingDirectory = '',
        [string]$WorkRoot = ''
    )
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    $res = [ordered]@{
        Status = 'Failed'; Ran = $false; Method = ''; MethodsTried = @(); Command = ''
        User = ''; UserSid = ''; SessionId = -1; TokenElevated = $null
        ExitCode = -1; TimedOut = $false; Output = @(); ErrorText = ''
        DurationSeconds = 0; Reason = ''; CleanupComplete = $true
    }
    $tried = New-Object System.Collections.Generic.List[string]
    $finish = {
        $sw.Stop()
        $res.DurationSeconds = [Math]::Round($sw.Elapsed.TotalSeconds, 1)
        $res.MethodsTried = @($tried.ToArray())
        return [PSCustomObject]$res
    }

    $caller = Get-ToolkitRunAsUserCallerKind
    if (-not $caller.IsWindows) { $res.Status = 'Unavailable'; $res.Reason = 'Not Windows.'; return (& $finish) }

    # --- What to run: system folders as a 64-bit cmd.exe sees them ---------
    # 32-bit PowerShell sees System32 redirected to SysWOW64, where tools such
    # as dsregcmd.exe do not exist, so it checks and starts through Sysnative.
    $win = [Environment]::GetFolderPath('Windows')
    $sys = Join-Path $win 'System32'
    $sysForUs = $sys
    if (-not [Environment]::Is64BitProcess -and [Environment]::Is64BitOperatingSystem) { $sysForUs = Join-Path $win 'Sysnative' }
    $isScript = ($PSCmdlet.ParameterSetName -eq 'Script')
    if ($isScript) {
        $FilePath = Join-Path $sys 'WindowsPowerShell\v1.0\powershell.exe'
        $res.Command = 'powershell.exe <script, ' + $ScriptText.Length + ' characters>'
    } else {
        if (-not [System.IO.Path]::IsPathRooted($FilePath)) {
            if (Test-Path -LiteralPath (Join-Path $sysForUs $FilePath)) { $FilePath = Join-Path $sys $FilePath }
        }
        $res.Command = (@($FilePath) + @($Arguments)) -join ' '
    }
    $checkPath = $FilePath
    if ($sysForUs -ne $sys -and $FilePath.StartsWith($sys, [System.StringComparison]::OrdinalIgnoreCase)) { $checkPath = $sysForUs + $FilePath.Substring($sys.Length) }
    if (-not (Test-Path -LiteralPath $checkPath)) { $res.Reason = 'Program not found: ' + $FilePath; return (& $finish) }
    if ([string]::IsNullOrEmpty($WorkingDirectory)) { $WorkingDirectory = $sys }

    # --- Which methods to try ------------------------------------------------
    $plan = @()
    if ($Method -ne 'Auto') { $plan = @($Method) }
    elseif ($caller.IsSystem) { $plan = @('UserToken', 'ScheduledTask') }
    elseif ($caller.IsElevated) { $plan = @('ShellToken', 'ScheduledTask') }
    else { $plan = @('Direct') }
    if ($NoScheduledTaskFallback -and $Method -eq 'Auto') { $plan = @($plan | Where-Object { $_ -ne 'ScheduledTask' }) }

    # --- Direct: this session is already not elevated -------------------------
    if ($plan[0] -eq 'Direct') {
        $res.Method = 'Direct'
        $tried.Add('Direct')
        if ($caller.IsElevated -or $caller.IsSystem) { $res.Status = 'Refused'; $res.Reason = 'Method Direct was asked for, but this session is elevated or SYSTEM.'; return (& $finish) }
        if (-not (Get-Command -Name 'Invoke-ToolkitBoundedCommand' -ErrorAction SilentlyContinue)) { $res.Reason = 'Method Direct needs core/Toolkit-BoundedCommand.ps1.'; return (& $finish) }
        $dArgs = @($Arguments)
        if ($isScript) {
            $dArgs = @('-NoLogo', '-NoProfile', '-NonInteractive', '-EncodedCommand', [Convert]::ToBase64String([System.Text.Encoding]::Unicode.GetBytes('$ProgressPreference = ''SilentlyContinue''; ' + $ScriptText)))
        }
        $b = Invoke-ToolkitBoundedCommand -FilePath $FilePath -Arguments $dArgs -TimeoutSeconds $TimeoutSeconds
        $res.Ran = [bool]$b.Started
        $res.User = $caller.Name; $res.UserSid = $caller.Sid; $res.SessionId = $caller.SessionId; $res.TokenElevated = $false
        $res.ExitCode = $b.ExitCode; $res.TimedOut = $b.TimedOut; $res.Output = @($b.Output); $res.ErrorText = $b.ErrorText
        if ($b.TimedOut) { $res.Status = 'TimedOut'; $res.Reason = 'Stopped after ' + $TimeoutSeconds + ' s.' }
        elseif ($b.Started) { $res.Status = 'Completed' }
        else { $res.Reason = $b.ErrorText }
        return (& $finish)
    }

    # --- Elevated or SYSTEM: find the signed-in user ------------------------
    if (-not $caller.FullLanguage) {
        $res.Status = 'Unavailable'
        $res.Reason = 'PowerShell is in ' + $ExecutionContext.SessionState.LanguageMode + ' mode; running as the signed-in user needs FullLanguage.'
        return (& $finish)
    }
    $who = Get-ToolkitSignedInUser -SessionId $SessionId
    if (-not $who.Found) {
        $res.Status = 'NoSignedInUser'
        $res.Reason = $who.Reason + ' Per-user results are not available; run again while the user is signed in, or run the tool as that user.'
        return (& $finish)
    }
    $res.User = $who.Account; $res.UserSid = $who.Sid; $res.SessionId = $who.SessionId
    if ([string]::IsNullOrEmpty($who.Sid)) {
        $res.Reason = 'The SID of ' + $who.Account + ' could not be resolved, so the output folder cannot be shared with that user.'
        return (& $finish)
    }

    $scriptForWork = ''
    if ($isScript) { $scriptForWork = $ScriptText }
    $work = New-ToolkitRunAsUserWorkFolder -UserSid $who.Sid -Root $WorkRoot -ScriptText $scriptForWork
    $notes = New-Object System.Collections.Generic.List[string]
    try {
        $cl = $null
        if (-not $work.Ok) {
            $res.Reason = 'Temp folder for the output could not be prepared: ' + $work.Error
        } else {
            $runArgs = @($Arguments)
            if ($isScript) { $runArgs = Get-ToolkitRunAsUserScriptArguments -ScriptFile $work.ScriptFile }
            $cl = ConvertTo-ToolkitCmdWrappedCommandLine -ProgramPath $FilePath -Arguments $runArgs -OutFile $work.OutFile -ErrFile $work.ErrFile
            if (-not $cl.Ok) { $res.Reason = $cl.Error; $cl = $null }
        }
        if ($null -ne $cl) {
            # CreateProcessAsUserW resolves the path in this process (Sysnative when
            # 32-bit); CreateProcessWithTokenW is carried out by the 64-bit Secondary
            # Logon service, where Sysnative does not exist.
            $cmdLine = '"' + (Join-Path $sysForUs 'cmd.exe') + '" ' + $cl.CmdArguments
            $cmdLineService = '"' + (Join-Path $sys 'cmd.exe') + '" ' + $cl.CmdArguments
            foreach ($m in $plan) {
                if ($m -eq 'UserToken' -or $m -eq 'ShellToken') {
                    if ($m -eq 'UserToken' -and -not $caller.IsSystem) { $tried.Add('UserToken: skipped, needs SYSTEM'); continue }
                    if ($m -eq 'ShellToken' -and (-not $caller.IsElevated -or $caller.IsSystem)) { $tried.Add('ShellToken: skipped, needs an elevated (non-SYSTEM) session'); continue }
                    # CreateProcessWithTokenW takes at most 1024 characters.
                    if ($m -eq 'ShellToken' -and $cmdLineService.Length -gt 1023) { $tried.Add('ShellToken: skipped, command line longer than 1024 characters'); continue }
                    if (-not (Initialize-ToolkitRunAsUserNative)) { $tried.Add($m + ': native helper not available (' + $script:ToolkitRunAsUserNativeError + ')'); continue }
                    $ms = [int]$TimeoutSeconds * 1000
                    if ($m -eq 'UserToken') { $n = [ToolkitRunAsUserNative]::RunAsSessionUser($who.SessionId, $cmdLine, $WorkingDirectory, $ms) }
                    else { $n = [ToolkitRunAsUserNative]::RunAsShellUser($cmdLineService, $WorkingDirectory, $ms) }
                    if (-not $n.Started) {
                        $why = [string]$n.FailedStep
                        if ($n.Win32Error -ne 0) { $why = $why + ' error ' + $n.Win32Error + ' (' + (New-Object System.ComponentModel.Win32Exception($n.Win32Error)).Message + ')' }
                        if ($n.FailedStep -eq 'GetShellWindow') { $why = 'no Explorer shell on this desktop' }
                        $tried.Add($m + ': failed, ' + $why)
                        continue
                    }
                    $tried.Add($m + ': ran')
                    $res.Method = $m
                    $res.Ran = $true
                    if (-not [string]::IsNullOrEmpty($n.UserName)) { $res.User = $n.UserName }
                    if (-not [string]::IsNullOrEmpty($n.UserSid)) { $res.UserSid = $n.UserSid }
                    if ($n.SessionId -ge 0) { $res.SessionId = $n.SessionId }
                    $res.TokenElevated = [bool]$n.TokenElevated
                    $res.ExitCode = $n.ExitCode
                    $res.TimedOut = $n.TimedOut
                    if (-not $n.JobAssigned) { $notes.Add('Job object not assigned; at the time limit only cmd.exe was stopped.') }
                    break
                }
                if ($m -eq 'ScheduledTask') {
                    $st = Invoke-ToolkitRunAsUserScheduledTask -Account $who.Account -CmdPath (Join-Path $sys 'cmd.exe') -CmdArguments $cl.CmdArguments -WorkingDirectory $WorkingDirectory -TimeoutSeconds $TimeoutSeconds
                    # Stopping a task ends cmd.exe but not always the program it started.
                    if ($st.TimedOut) { Stop-ToolkitRunAsUserProcessTree -Marker $work.Path }
                    if (-not $st.TaskDeleted) { $notes.Add('The one-off scheduled task could not be deleted.'); $res.CleanupComplete = $false }
                    if (-not $st.Started) { $tried.Add('ScheduledTask: failed, ' + $st.Error); continue }
                    $tried.Add('ScheduledTask: ran')
                    $res.Method = 'ScheduledTask'
                    $res.Ran = $true
                    $res.TokenElevated = $null
                    $res.ExitCode = $st.ExitCode
                    $res.TimedOut = $st.TimedOut
                    break
                }
                if ($m -eq 'Direct') { $tried.Add('Direct: skipped, this session is elevated or SYSTEM') }
            }
            if ($res.Ran) {
                [string[]]$lines = @((Read-ToolkitRunAsUserFile -Path $work.OutFile) -split "`r?`n")
                if ($lines.Count -gt 0 -and $lines[$lines.Count - 1] -eq '') { $lines = @($lines | Select-Object -First ($lines.Count - 1)) }
                $res.Output = $lines
                $res.ErrorText = (Read-ToolkitRunAsUserFile -Path $work.ErrFile).Trim()
                if ($res.TimedOut) { $res.Status = 'TimedOut'; $notes.Insert(0, 'Stopped after ' + $TimeoutSeconds + ' s; output is partial.') }
                else { $res.Status = 'Completed' }
                if ($res.TokenElevated -eq $true) {
                    $notes.Add('The signed-in user''s own token is elevated (UAC off or the built-in Administrator), so the command did not run with standard rights.')
                    if ($RequireNonElevated) {
                        $res.Status = 'Refused'
                        $res.Output = @(); $res.ErrorText = ''
                        $notes.Add('Output discarded because -RequireNonElevated was given.')
                    }
                }
                if ($who.Disconnected) { $notes.Add('The user''s session is disconnected (not at the screen).') }
            } else {
                $res.Reason = 'No method could run the command as ' + $who.Account + ': ' + (@($tried.ToArray()) -join '; ')
            }
        }
    } finally {
        if (-not (Remove-ToolkitRunAsUserWorkFolder -Work $work)) { $res.CleanupComplete = $false; $notes.Add('Temp folder not fully removed: ' + $work.Path) }
    }
    if ($notes.Count -gt 0) {
        $text = @($notes.ToArray()) -join ' '
        if ([string]::IsNullOrEmpty($res.Reason)) { $res.Reason = $text } else { $res.Reason = $res.Reason + ' ' + $text }
    }
    return (& $finish)
}

# ---------------------------------------------------------------------------
# Opt-in per command: the caller decides which commands need the user context.
# Current runs exactly like Invoke-ToolkitBoundedCommand; SignedInUser runs
# through Invoke-ToolkitAsSignedInUser. Both return Status, Ran, ExitCode,
# Output, ErrorText, TimedOut, Method and Reason, so the caller can switch a
# command between contexts without changing how it reads the result.
# ---------------------------------------------------------------------------
function Invoke-ToolkitCommandInContext {
    param(
        [Parameter(Mandatory = $true)][string]$FilePath,
        [string[]]$Arguments = @(),
        [ValidateSet('Current', 'SignedInUser')][string]$RunAs = 'Current',
        [ValidateRange(1, 3600)][int]$TimeoutSeconds = 60,
        [switch]$NoScheduledTaskFallback,
        [switch]$RequireNonElevated
    )
    if ($RunAs -eq 'SignedInUser') {
        return (Invoke-ToolkitAsSignedInUser -FilePath $FilePath -Arguments $Arguments -TimeoutSeconds $TimeoutSeconds -NoScheduledTaskFallback:$NoScheduledTaskFallback -RequireNonElevated:$RequireNonElevated)
    }
    $b = Invoke-ToolkitBoundedCommand -FilePath $FilePath -Arguments $Arguments -TimeoutSeconds $TimeoutSeconds
    $status = 'Failed'
    if ($b.TimedOut) { $status = 'TimedOut' } elseif ($b.Started) { $status = 'Completed' }
    $reason = ''
    if (-not $b.Started) { $reason = $b.ErrorText }
    $me = ''
    try { $me = [System.Security.Principal.WindowsIdentity]::GetCurrent().Name } catch {}
    return [PSCustomObject][ordered]@{
        Status = $status; Ran = [bool]$b.Started; Method = 'Current'; MethodsTried = @('Current'); Command = (@($FilePath) + @($Arguments)) -join ' '
        User = $me; UserSid = ''; SessionId = -1; TokenElevated = $null
        ExitCode = $b.ExitCode; TimedOut = $b.TimedOut; Output = @($b.Output); ErrorText = $b.ErrorText
        DurationSeconds = $b.DurationSeconds; Reason = $reason; CleanupComplete = $true
    }
}
