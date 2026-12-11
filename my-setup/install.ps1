#Requires -RunAsAdministrator
<#
Sets up frugalRGB on this PC the way it runs here. Safe to run again.

  1. puts frugalRGB.exe in %USERPROFILE%\apps\frugalRGB (downloads the pinned release and checks
     its SHA256 if it is not there yet) together with frugal-run.ps1
  2. copies frugalrgb_presets.json to %USERPROFILE%\.frugalrgb_presets.json (an existing file that
     differs is kept as .bak)
  3. switches OpenRGB off if it is installed: service disabled, its lock/unlock tasks disabled,
     its Startup shortcut moved away. Nothing is uninstalled.
  4. registers three tasks for the current user, run with highest privileges (RAM RGB needs admin):
       frugalRGB Lock Off   - on lock      -> frugalRGB off
       frugalRGB Unlock On  - on unlock    -> frugalRGB apply on
       frugalRGB Logon On   - at logon     -> frugalRGB apply on
  5. applies "on"

Needs PawnIO (https://pawnio.eu/) for the RAM sticks. Run from an elevated PowerShell:
    powershell -ExecutionPolicy Bypass -File .\install.ps1
#>

$ErrorActionPreference = 'Stop'
$here    = $PSScriptRoot
$version = '0.6.0'
$zipSha  = '0e64a3f7ce7def5998fa85705f38f094aa35a9e8731ff318f1a788dd7e3e1348'
$appDir  = Join-Path $env:USERPROFILE 'apps\frugalRGB'
$exe     = Join-Path $appDir 'frugalRGB.exe'

function Step($t) { Write-Host "`n== $t" -ForegroundColor Cyan }

# ------------------------------------------------------------------ 1. program
Step 'Program'
New-Item -ItemType Directory -Force $appDir | Out-Null
if (-not (Test-Path $exe)) {
    $tmp = Join-Path $env:TEMP "frugalRGB-$version"
    New-Item -ItemType Directory -Force $tmp | Out-Null
    $zip = Join-Path $tmp "frugalRGB-$version-windows-x64.zip"
    $url = "https://github.com/emaspa/frugalRGB/releases/download/v$version/frugalRGB-$version-windows-x64.zip"
    Invoke-WebRequest $url -OutFile $zip -UseBasicParsing
    $hash = (Get-FileHash $zip -Algorithm SHA256).Hash.ToLower()
    if ($hash -ne $zipSha) { throw "SHA256 mismatch for $zip ($hash)" }
    Expand-Archive $zip -DestinationPath $tmp -Force
    Copy-Item (Join-Path $tmp 'frugalRGB\*') $appDir -Force
    Remove-Item $tmp -Recurse -Force
    "  downloaded v$version"
} else {
    "  $exe already there"
}
Copy-Item (Join-Path $here 'frugal-run.ps1') $appDir -Force
'  frugal-run.ps1 copied'

# ------------------------------------------------------------------ 2. presets
Step 'Presets'
$presets = Join-Path $env:USERPROFILE '.frugalrgb_presets.json'
$src     = Join-Path $here 'frugalrgb_presets.json'
if ((Test-Path $presets) -and (Get-FileHash $presets).Hash -ne (Get-FileHash $src).Hash) {
    Copy-Item $presets "$presets.bak" -Force
    '  existing presets kept as .frugalrgb_presets.json.bak'
}
Copy-Item $src $presets -Force
"  $presets"

# ------------------------------------------------------------------ 3. OpenRGB off
Step 'OpenRGB'
if (Get-Service OpenRGB -ErrorAction SilentlyContinue) {
    Get-Process OpenRGB -ErrorAction SilentlyContinue | Stop-Process -Force
    sc.exe config OpenRGB start= disabled | Out-Null
    '  service stopped and disabled'
}
Get-ScheduledTask -TaskPath '\' -ErrorAction SilentlyContinue | Where-Object { $_.TaskName -like 'OpenRGB*' } | ForEach-Object {
    Disable-ScheduledTask -TaskName $_.TaskName | Out-Null
    "  task disabled: $($_.TaskName)"
}
$lnk = Join-Path ([Environment]::GetFolderPath('Startup')) 'OpenRGB.lnk'
if (Test-Path $lnk) {
    Move-Item $lnk (Join-Path $appDir 'OpenRGB.lnk.disabled') -Force
    '  Startup shortcut moved to apps\frugalRGB\OpenRGB.lnk.disabled'
}

# ------------------------------------------------------------------ 4. tasks
Step 'Scheduled tasks'
$user = "$env:USERDOMAIN\$env:USERNAME"
$cls  = Get-CimClass -Namespace root/Microsoft/Windows/TaskScheduler -ClassName MSFT_TaskSessionStateChangeTrigger
function Session-Trigger([int]$change) {
    $t = New-CimInstance -CimClass $cls -ClientOnly
    $t.StateChange = $change      # 7 = SessionLock, 8 = SessionUnlock
    $t.UserId      = $user
    $t.Enabled     = $true
    $t
}
function Run-Action($name) {
    New-ScheduledTaskAction -Execute 'conhost.exe' -Argument ('--headless powershell.exe -NoProfile -ExecutionPolicy Bypass -File "{0}" -Name {1}' -f (Join-Path $appDir 'frugal-run.ps1'), $name)
}
$principal = New-ScheduledTaskPrincipal -UserId $user -LogonType Interactive -RunLevel Highest
$settings  = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries `
                 -ExecutionTimeLimit (New-TimeSpan -Minutes 2) -MultipleInstances Queue

$tasks = @(
    @{ Name = 'frugalRGB Lock Off';  Trigger = (Session-Trigger 7);                         Profile = 'off'; Desc = 'Lock screen: RGB off' },
    @{ Name = 'frugalRGB Unlock On'; Trigger = (Session-Trigger 8);                         Profile = 'on';  Desc = 'Unlock: RGB preset "on"' },
    @{ Name = 'frugalRGB Logon On';  Trigger = (New-ScheduledTaskTrigger -AtLogOn -User $user); Profile = 'on';  Desc = 'Logon: RGB preset "on"' }
)
foreach ($t in $tasks) {
    $task = New-ScheduledTask -Action (Run-Action $t.Profile) -Trigger $t.Trigger -Principal $principal -Settings $settings -Description $t.Desc
    Register-ScheduledTask -TaskName $t.Name -InputObject $task -Force | Out-Null
    "  $($t.Name)"
}

# ------------------------------------------------------------------ 5. apply
Step 'Apply "on"'
& $exe list
& $exe apply on
"  done (log: $appDir\frugal-run.log)"
