# Windows Security Audit - Windows PowerShell 5.1 / Windows 10 or 11
# Read-only inventory. Does not remediate, run third-party files, upload data,
# change settings, collect passwords/cookies, or start antivirus scans.
[CmdletBinding()]
param([ValidateRange(1,90)][int]$Days = 7)

$ErrorActionPreference = 'Stop'
$principal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Warning 'Open Windows PowerShell as Administrator, then run this script again.'
    return
}
$since = (Get-Date).AddDays(-$Days)
$reportDir = Join-Path $env:LOCALAPPDATA 'SecurityAudit'
New-Item -ItemType Directory -Path $reportDir -Force | Out-Null
$report = Join-Path $reportDir ('SecurityAudit_{0}.txt' -f (Get-Date -Format 'yyyyMMdd_HHmmss_fff'))
$script:sectionCount = 0
$script:errorCount = 0
$script:reviewCount = 0
$script:review = New-Object 'System.Collections.Generic.List[string]'
function Write-Report([string]$Text) { Add-Content -LiteralPath $report -Value $Text -Encoding UTF8 }
function Review([string]$Text) { $script:review.Add($Text); $script:reviewCount++ }
function Section([string]$Name, [scriptblock]$Body) {
    $script:sectionCount++
    Write-Host ('[{0}] {1}' -f $script:sectionCount,$Name) -ForegroundColor Cyan
    Write-Report "`r`n============================================================`r`n$Name`r`n============================================================"
    try {
        $result = & $Body | Out-String -Width 300
        if ([string]::IsNullOrWhiteSpace($result)) { Write-Report '(No results returned.)' }
        else { Write-Report $result.TrimEnd() }
    } catch {
        $script:errorCount++
        Write-Report ('CHECK INCOMPLETE: ' + $_.Exception.Message)
        Write-Warning ('Check incomplete: ' + $Name)
    }
}
function Events([string]$Log, [int[]]$Ids, [int]$Limit = 150) {
    $query = @{LogName=$Log; StartTime=$since; Id=$Ids}
    try {
        Get-WinEvent -FilterHashtable $query -MaxEvents $Limit -ErrorAction Stop |
            Select-Object TimeCreated, Id, ProviderName, LevelDisplayName, Message | Format-List
    } catch {
        if ($_.FullyQualifiedErrorId -like 'NoMatchingEventsFound*') { 'No matching events in the time window.' }
        else { throw }
    }
}
function RegistryValues([string[]]$Keys) {
    foreach ($key in $Keys) {
        if (Test-Path -LiteralPath $key) {
            $item = Get-Item -LiteralPath $key
            foreach ($name in $item.GetValueNames()) {
                [pscustomobject]@{Key=$key; Name=$name; Value=($item.GetValue($name) -join '; ')}
            }
        }
    }
}
Write-Report "WINDOWS SECURITY AUDIT`r`nCreated: $(Get-Date -Format o)`r`nComputer: $env:COMPUTERNAME`r`nEvent/file lookback: $Days days (since $since)`r`nRead-only triage, not proof of infection or absence of infection.`r`nReports may include local paths, usernames, IPs and command lines. Review before sharing."

Section 'System and boot information' {
    Get-CimInstance Win32_OperatingSystem | Select-Object Caption,Version,BuildNumber,LastBootUpTime | Format-List
    Get-CimInstance Win32_VideoController | Select-Object Name,DriverVersion,DriverDate | Format-Table -AutoSize
    try { "Secure Boot: $(Confirm-SecureBootUEFI)" } catch { "Secure Boot query unavailable: $($_.Exception.Message)" }
}
Section 'Defender status and last scans' {
    $s = Get-MpComputerStatus
    foreach ($key in 'AMServiceEnabled','AntivirusEnabled','RealTimeProtectionEnabled','IsTamperProtected','BehaviorMonitorEnabled','IoavProtectionEnabled','OnAccessProtectionEnabled') {
        if ($s.$key -ne $true) { Review "Defender $key is not reported as enabled; investigate." }
    }
    if ($s.AntivirusSignatureAge -gt 2) { Review 'Defender signatures are more than two days old.' }
    $s | Select-Object AMRunningMode,AMServiceEnabled,AntivirusEnabled,RealTimeProtectionEnabled,IsTamperProtected,BehaviorMonitorEnabled,IoavProtectionEnabled,OnAccessProtectionEnabled,NISEnabled,AntivirusSignatureLastUpdated,AntivirusSignatureAge,FullScanStartTime,FullScanEndTime,QuickScanStartTime,QuickScanEndTime,RebootRequired | Format-List
}
Section 'Defender exclusions and protection preferences' {
    $p = Get-MpPreference
    foreach ($key in 'ExclusionPath','ExclusionProcess','ExclusionExtension','ExclusionIpAddress') {
        if (@($p.$key | Where-Object { $_ }).Count -gt 0) { Review "Defender $key contains entries; verify they are authorized." }
    }
    foreach ($key in 'DisableRealtimeMonitoring','DisableBehaviorMonitoring','DisableIOAVProtection','DisableScriptScanning') {
        if ($p.$key -eq $true) { Review "Defender preference $key is True; investigate." }
    }
    $p | Select-Object ExclusionPath,ExclusionProcess,ExclusionExtension,ExclusionIpAddress,DisableRealtimeMonitoring,DisableBehaviorMonitoring,DisableIOAVProtection,DisableScriptScanning,DisableArchiveScanning,PUAProtection,MAPSReporting,SubmitSamplesConsent | Format-List
}
Section 'Defender threat history' {
    $threats = @(Get-MpThreat)
    if (@($threats | Where-Object IsActive -eq $true).Count -gt 0) { Review 'Defender reports active threats. Keep the PC isolated and investigate.' }
    $threats | Select-Object ThreatName,ThreatID,SeverityID,IsActive,DidThreatExecute,Resources | Format-List
}
Section 'Individual Defender detections and remediation' {
    $d = @(Get-MpThreatDetection)
    if (@($d | Where-Object ActionSuccess -eq $false).Count -gt 0) { Review 'Some Defender remediation actions report failure; inspect their dates and status.' }
    $d | Sort-Object InitialDetectionTime -Descending | Select-Object ThreatID,InitialDetectionTime,LastThreatStatusChangeTime,Resources,ProcessName,ActionSuccess,ThreatStatusID,RemediationTime | Format-List
}
Section 'Defender event log (latest 200 matching events)' { Events 'Microsoft-Windows-Windows Defender/Operational' @(1000,1001,1002,1116,1117,1118,1119,1120,5000,5001,5007,5010,5012,5013) 200 }
Section 'Security services' {
    Get-Service -Name WinDefend,WdNisSvc,SecurityHealthService,wscsvc,mpssvc,BFE -ErrorAction Continue | Select-Object Name,Status,StartType | Format-Table -AutoSize
}
Section 'Firewall profiles' {
    $profiles = @(Get-NetFirewallProfile)
    if (@($profiles | Where-Object Enabled -eq $false).Count -gt 0) { Review 'At least one firewall profile is disabled; verify whether intentional.' }
    $profiles | Select-Object Name,Enabled,DefaultInboundAction,DefaultOutboundAction | Format-Table -AutoSize
}
Section 'Known OceanofGames installer traces (presence only)' {
    $paths = @((Join-Path $env:APPDATA 'OceanofGames.ccom'),(Join-Path $env:LOCALAPPDATA 'Updates'), 'D:\Aman\Games\Gta_Vice_City_oceangames)')
    foreach ($p in $paths) {
        $present = Test-Path -LiteralPath $p
        if ($present) { Review "Path exists; inspect without executing: $p" }
        [pscustomobject]@{Path=$p;Exists=$present}
    }
}
Section 'Running processes (snapshot; paths may be unavailable)' {
    Get-CimInstance Win32_Process | Sort-Object Name | Select-Object Name,ProcessId,ParentProcessId,ExecutablePath | Format-Table -AutoSize
}
Section 'Startup commands' {
    Get-CimInstance Win32_StartupCommand | Select-Object Name,Command,Location,User | Format-List
}
Section 'Registry startup entries and Winlogon' {
    $keys = @('HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run','HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\RunOnce','HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Run','HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\RunOnce','HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run','HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\RunOnce','HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer\Run','HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer\Run','HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon','HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Windows')
    # Restrict Winlogon to executable settings; never collect AutoLogon secrets.
    RegistryValues ($keys | Where-Object { $_ -notlike '*\Winlogon' }) | Format-List
    Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon' | Select-Object Shell,Userinit | Format-List
}
Section 'Startup folders (current user and common)' {
    foreach ($p in @([Environment]::GetFolderPath('Startup'),[Environment]::GetFolderPath('CommonStartup'))) {
        "Folder: $p"
        if ($p -and (Test-Path -LiteralPath $p)) { Get-ChildItem -LiteralPath $p -Force | Select-Object FullName,LastWriteTime | Format-Table -AutoSize }
    }
}
Section 'Scheduled tasks (all registered tasks, including disabled)' {
    Get-ScheduledTask | ForEach-Object {
        $t = $_
        [pscustomobject]@{Task=($t.TaskPath+$t.TaskName); State=$t.State; Author=$t.Author; RunAs=$t.Principal.UserId; Actions=(($t.Actions | ForEach-Object { "$($_.Execute) $($_.Arguments) $($_.ClassId)" }) -join ' | ')}
    } | Format-List
}
Section 'Windows services (including executable paths)' {
    Get-CimInstance Win32_Service | Sort-Object Name | Select-Object Name,State,StartMode,StartName,PathName | Format-List
}
Section 'Kernel drivers' {
    Get-CimInstance Win32_SystemDriver | Sort-Object Name | Select-Object Name,State,StartMode,PathName | Format-Table -AutoSize
}
Section 'WMI permanent event subscriptions' {
    foreach ($class in '__EventFilter','CommandLineEventConsumer','ActiveScriptEventConsumer','__FilterToConsumerBinding') {
        "Class: $class"
        Get-CimInstance -Namespace root/subscription -ClassName $class | Select-Object Name,Query,EventNamespace,ExecutablePath,CommandLineTemplate,ScriptFileName,ScriptingEngine,Filter,Consumer | Format-List
    }
}
Section 'Local accounts and administrators' {
    Get-LocalUser | Select-Object Name,Enabled,LastLogon,PasswordLastSet | Format-Table -AutoSize
    Get-LocalGroupMember -SID 'S-1-5-32-544' | Select-Object Name,ObjectClass,PrincipalSource | Format-Table -AutoSize
}
Section 'Recent account, task and audit-log changes (latest 150)' { Events 'Security' @(1102,4697,4698,4699,4702,4720,4722,4724,4732,4733,4719) 150 }
Section 'Recent service installations and graphics/system warnings (latest 150)' { Events 'System' @(7045,7040,4101,41,6008,17,18,19) 150 }
Section 'Task Scheduler registration events (if logging enabled)' { Events 'Microsoft-Windows-TaskScheduler/Operational' @(106,140,141) 100 }
Section 'TCP connections (snapshot; no external lookup)' {
    $names = @{}; Get-Process | ForEach-Object { $names[[int]$_.Id] = $_.ProcessName }
    Get-NetTCPConnection | Select-Object State,LocalAddress,LocalPort,RemoteAddress,RemotePort,OwningProcess,@{N='Process';E={$names[[int]$_.OwningProcess]}} | Sort-Object State,Process | Format-Table -AutoSize
}
Section 'UDP listeners (snapshot)' { Get-NetUDPEndpoint | Select-Object LocalAddress,LocalPort,OwningProcess | Format-Table -AutoSize }
Section 'DNS and proxy configuration' {
    Get-DnsClientServerAddress | Where-Object ServerAddresses | Select-Object InterfaceAlias,AddressFamily,ServerAddresses | Format-Table -AutoSize
    RegistryValues @('HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Internet Settings') | Where-Object Name -in @('ProxyEnable','ProxyServer','AutoConfigURL','AutoDetect') | Format-List
    netsh winhttp show proxy
}
Section 'Hosts file (non-comment lines)' {
    Get-Content -LiteralPath (Join-Path $env:SystemRoot 'System32\drivers\etc\hosts') | Where-Object { $_ -match '^\s*[^#\s]' }
}
Section 'Installed software (registry inventory, no MSI repair)' {
    $keys = @('HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*','HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*','HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*')
    Get-ItemProperty -Path $keys -ErrorAction SilentlyContinue | Where-Object DisplayName | Select-Object DisplayName,DisplayVersion,Publisher,InstallDate | Sort-Object InstallDate -Descending | Format-Table -AutoSize
}
Section 'Browser extension IDs and manifest names (current user, no browser secrets)' {
    $roots = @((Join-Path $env:LOCALAPPDATA 'Google\Chrome\User Data'),(Join-Path $env:LOCALAPPDATA 'Microsoft\Edge\User Data'),(Join-Path $env:LOCALAPPDATA 'BraveSoftware\Brave-Browser\User Data'))
    foreach ($root in $roots) {
        if (-not (Test-Path -LiteralPath $root)) { continue }
        foreach ($profile in (Get-ChildItem -LiteralPath $root -Directory -ErrorAction SilentlyContinue)) {
            $ext = Join-Path $profile.FullName 'Extensions'
            if (-not (Test-Path -LiteralPath $ext)) { continue }
            foreach ($f in (Get-ChildItem -LiteralPath $ext -Filter manifest.json -File -Recurse -Depth 3 -ErrorAction SilentlyContinue)) {
                try { $m = Get-Content -LiteralPath $f.FullName -Raw | ConvertFrom-Json; [pscustomobject]@{Browser=$root; Profile=$profile.Name; ExtensionID=$f.Directory.Parent.Name; Name=$m.name; Version=$m.version} }
                catch { "Manifest unavailable: $($f.FullName)" }
            }
        }
    }
    $ff = Join-Path $env:APPDATA 'Mozilla\Firefox\Profiles'
    if (Test-Path -LiteralPath $ff) {
        foreach ($p in (Get-ChildItem -LiteralPath $ff -Directory)) {
            $f = Join-Path $p.FullName 'extensions.json'
            if (Test-Path -LiteralPath $f) {
                try { (Get-Content -LiteralPath $f -Raw | ConvertFrom-Json).addons | Select-Object @{N='Profile';E={$p.Name}},id,active,@{N='Name';E={$_.defaultLocale.name}},version }
                catch { "Firefox extension inventory unavailable: $($p.Name)" }
            }
        }
    }
}
Section 'Browser policies (current machine and user)' {
    foreach ($key in @('HKLM:\SOFTWARE\Policies\Google\Chrome','HKCU:\SOFTWARE\Policies\Google\Chrome','HKLM:\SOFTWARE\Policies\Microsoft\Edge','HKCU:\SOFTWARE\Policies\Microsoft\Edge','HKLM:\SOFTWARE\Policies\Mozilla\Firefox','HKCU:\SOFTWARE\Policies\Mozilla\Firefox')) {
        if (Test-Path -LiteralPath $key) { Get-ChildItem -LiteralPath $key -Recurse | Select-Object Name; "Policy root: $key"; RegistryValues @($key) | Where-Object Name -match 'Extension|Proxy|Homepage|Startup' | Format-List }
    }
}
Section 'Recently modified executable/script files (limited triage; not a malware scan)' {
    $roots = @($env:APPDATA,$env:LOCALAPPDATA,$env:ProgramData,$env:TEMP,(Join-Path $env:USERPROFILE 'Downloads'),(Join-Path $env:USERPROFILE 'Desktop')) | Sort-Object -Unique
    $extensions = @('.exe','.dll','.sys','.bat','.cmd','.ps1','.vbs','.vbe','.js','.jse','.wsf','.hta','.scr','.msi','.lnk')
    'Up to 100 newest matching files per root, depth 3; inaccessible paths skipped. Many legitimate files are expected.'
    foreach ($root in $roots) {
        if (-not (Test-Path -LiteralPath $root)) { continue }
        "Root: $root"
        Get-ChildItem -LiteralPath $root -File -Force -Recurse -Depth 3 -ErrorAction SilentlyContinue | Where-Object { $_.LastWriteTime -ge $since -and $_.Extension -in $extensions } | Sort-Object LastWriteTime -Descending | Select-Object -First 100 FullName,LastWriteTime,Length | Format-Table -AutoSize
    }
}
Section 'Review summary' {
    "Checks attempted before summary: $($script:sectionCount - 1)"
    "Checks with caught errors: $script:errorCount"
    "Review indicators: $script:reviewCount"
    if ($script:reviewCount -eq 0) { 'No automated review indicators triggered. This does NOT mean the PC is clean.' }
    else { $script:review | ForEach-Object { "REVIEW: $_" } }
    'The full report requires human review. Legitimate software can trigger review indicators.'
    'Missing/disabled logs, inaccessible paths, limited file search and snapshot network data are blind spots.'
    'This audit cannot determine whether passwords or session tokens were stolen. Run antivirus full and offline scans separately.'
}
Write-Host "`nReport saved to: $report" -ForegroundColor Green
Write-Host "Review indicators: $script:reviewCount; incomplete checks: $script:errorCount. Neither count is a malware verdict."
