# Run one frugalRGB command from a scheduled task (lock -> off, unlock/logon -> apply on).
#
# frugalRGB's command line has no single-instance lock, so a quick lock/unlock could run two
# commands at once and interleave their writes. A named mutex runs them one after another, in
# arrival order, and each run is logged next to this script.
#
# RAM RGB needs admin (PawnIO SMBus), so the tasks run with highest privileges.

param([Parameter(Mandatory)][ValidateSet('on', 'off')][string]$Name)

$exe = Join-Path $PSScriptRoot 'frugalRGB.exe'
$log = Join-Path $PSScriptRoot 'frugal-run.log'
$cmd = if ($Name -eq 'off') { @('off') } else { @('apply', 'on') }

function Write-Log($msg) {
    try { Add-Content -Path $log -Value ('{0:yyyy-MM-dd HH:mm:ss}  [{1}] {2}' -f (Get-Date), $Name, $msg) -Encoding ASCII } catch { }
}

$mutex = New-Object Threading.Mutex($false, 'Global\frugalRGB-cli')
try {
    try { $got = $mutex.WaitOne(60000) } catch [Threading.AbandonedMutexException] { $got = $true }
    if (-not $got) { Write-Log 'another run held the lock for 60s - skipped'; exit 3 }

    $p = Start-Process -FilePath $exe -ArgumentList $cmd -PassThru -WindowStyle Hidden
    if (-not $p.WaitForExit(30000)) {
        try { $p.Kill() } catch { }
        Write-Log 'frugalRGB hung >30s - killed'
        exit 2
    }
    Write-Log "exit $($p.ExitCode)"
    exit $p.ExitCode
} finally {
    if ($got) { $mutex.ReleaseMutex() }
    $mutex.Dispose()
}
