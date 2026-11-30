<#
.SYNOPSIS
  Regression check for the omnicom-serial skill against the locally installed OmniCOM.

.DESCRIPTION
  Resolves the install directory, then exercises the JSON CLI against the virtual DEMO port.
  Nothing is sent to a real port. Read-only checks always run; checks that open, close, reset or
  re-key the window's serial connection only run when the window is idle (no port open), because
  `open --port DEMO` would otherwise take the connection away from the user.

  Exit 0 when every executed check passed, 1 otherwise.

.PARAMETER InstallDir
  OmniCOM install directory (the one holding OmniCOM.pyz). Resolved automatically when omitted.

.PARAMETER IncludeGui
  Also exercise scripts/winui.ps1 (window list, PrintWindow capture, focus) against the OmniCOM
  window. This moves the mouse focus; it is off by default.

.PARAMETER AllowBusyPort
  Run the mutating checks even when the window already owns a port. Only do this on a machine where
  losing that connection is acceptable.

.EXAMPLE
  powershell -NoProfile -ExecutionPolicy Bypass -File regress-windows.ps1
.EXAMPLE
  powershell -NoProfile -ExecutionPolicy Bypass -File regress-windows.ps1 -IncludeGui
#>
[CmdletBinding()]
param(
    [string]$InstallDir,
    [switch]$IncludeGui,
    [switch]$AllowBusyPort
)

$ErrorActionPreference = 'Continue'
$OutputEncoding = [Text.Encoding]::UTF8
$Oc = Join-Path $PSScriptRoot 'oc.py'
$Gui = Join-Path $PSScriptRoot 'winui.ps1'
$Ps = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
if (-not (Test-Path $Ps)) { $Ps = 'powershell.exe' }
$Tmp = Join-Path ([IO.Path]::GetTempPath()) ("omnicom-regress-{0}" -f (Get-Date -Format 'yyyyMMdd-HHmmss'))
[void](New-Item -ItemType Directory -Path $Tmp -Force)
$results = New-Object System.Collections.ArrayList

# NB: never name a helper Cli/Gui - aliases outrank functions and `cli` is an alias for Clear-Item.
function Rec([string]$name, $ok, [string]$detail) {
    [void]$results.Add([pscustomobject]@{ check = $name; ok = [bool]$ok; detail = $detail })
    $tag = if ($ok) { 'PASS' } else { 'FAIL' }
    Write-Host ("  [{0}] {1}{2}" -f $tag, $name, $(if ($detail) { "  ($detail)" } else { '' }))
}
function Oc([string[]]$a) {
    $out = (& $Script:Py $Oc @a 2>&1 | Out-String)
    [pscustomobject]@{ rc = $LASTEXITCODE; out = $out.Trim() }
}
function RawCli([string[]]$a) {
    $out = (& $Script:Py $Script:Pyz cli @a 2>&1 | Out-String)
    [pscustomobject]@{ rc = $LASTEXITCODE; out = $out.Trim() }
}
function WinUi([string[]]$a) {
    $out = (& $Ps -NoProfile -ExecutionPolicy Bypass -File $Gui @a 2>&1 | Out-String)
    [pscustomobject]@{ rc = $LASTEXITCODE; out = $out.Trim() }
}
# Each call prints one JSON object per line plus a "[not ok] ..." stderr hint; take the first
# line that parses. PowerShell also hard-wraps long native stderr at console width, so never
# match Chinese message text across lines - assert on fields instead.
function Json($text) {
    if (-not $text) { return $null }
    foreach ($line in ($text -split "`r?`n")) {
        $t = $line.Trim()
        if (-not $t.StartsWith('{')) { continue }
        try { return ($t | ConvertFrom-Json) } catch { }
    }
    return $null
}

# --- resolve the install ------------------------------------------------------
if (-not $InstallDir) {
    foreach ($cand in @($env:OMNICOM_HOME, 'D:\Fatmear\OmniCOM', 'C:\Fatmear\OmniCOM')) {
        if ($cand -and (Test-Path (Join-Path $cand 'OmniCOM.pyz'))) { $InstallDir = $cand; break }
    }
}
if (-not $InstallDir) { throw "OmniCOM.pyz not found; pass -InstallDir <path>" }
$Install = (Resolve-Path $InstallDir).Path
$Script:Pyz = Join-Path $Install 'OmniCOM.pyz'
$Script:Py = Join-Path $Install 'runtime\python.exe'
if (-not (Test-Path $Script:Py)) {
    $cmd = Get-Command python -ErrorAction SilentlyContinue
    if (-not $cmd) { throw "no python runtime found next to OmniCOM.pyz and none on PATH" }
    $Script:Py = $cmd.Source
}
Write-Host "OmniCOM: $Install"
Write-Host "python : $Script:Py"
Write-Host "oc.py  : $Oc"

# --- where / info / ports -----------------------------------------------------
Write-Host "`nCLI surface"
$r = Oc @('where')
Rec 'oc.py resolves the install' ($r.rc -eq 0 -and $r.out -eq $Install) $r.out
$r = Oc @('info'); $j = Json $r.out
Rec 'info' ($r.rc -eq 0 -and $j.ok) "version=$($j.version) window=$($j.window.running) data=$($j.data_dir)"
$r = Oc @('ports', '--demo'); $j = Json $r.out
Rec 'ports --demo lists DEMO' ($r.rc -eq 0 -and ($j.ports.name -contains 'DEMO')) "count=$($j.count)"
$r = RawCli @('selftest'); $j = Json $r.out
Rec 'selftest' ($r.rc -eq 0 -and $j.passed -eq $j.total -and $j.total -ge 30) "passed=$($j.passed)/$($j.total)"
$r = Oc @('log', '--limit', '3'); $j = Json $r.out
Rec 'log --limit 3' ($r.rc -eq 0 -and $j.ok -and $j.count -eq 3) "count=$($j.count) pid=$($j.window_pid)"
$r = Oc @('screen', '--scrollback', '5'); $j = Json $r.out
Rec 'screen reports a grid' ($r.rc -eq 0 -and $j.ok -and $j.rows -gt 0 -and $j.cols -gt 0) "rows=$($j.rows) cols=$($j.cols)"
$r = Oc @('stats'); $j = Json $r.out
Rec 'stats' ($r.rc -eq 0 -and $j.ok) "rx=$($j.stats.rx) tx=$($j.stats.tx)"
$r = Oc @('state', '--port', 'DEMO'); $j = Json $r.out
Rec 'state exposes opts + seq' ($r.rc -eq 0 -and $j.ok -and $null -ne $j.opts.baudrate) "connected=$($j.connected) baud=$($j.opts.baudrate) seq=$($j.seq)"

# --- step files ---------------------------------------------------------------
Write-Host "`nStep files"
$bomPath = Join-Path $Tmp 'steps-bom.json'
Set-Content -LiteralPath $bomPath -Encoding UTF8 -Value '{"port":"DEMO","steps":[{"note":"probe"}]}'
$r = RawCli @('session', '--port', 'DEMO', '--script', $bomPath); $j = Json $r.out
Rec 'raw session rejects a BOM file' ($r.rc -eq 1 -and $j.ok -eq $false) "error=$($j.error)"
$r = Oc @('steps', $bomPath); $clean = $r.out.Trim()
$head = if ($clean -and (Test-Path $clean)) { [IO.File]::ReadAllBytes($clean)[0..2] -join ',' } else { 'none' }
Rec 'oc.py steps strips the BOM' ($r.rc -eq 0 -and $head -eq '123,34,112') "head=$head"
$badPath = Join-Path $Tmp 'steps-bad.json'
[IO.File]::WriteAllText($badPath, '{oops}', (New-Object Text.UTF8Encoding($false)))
$r = Oc @('steps', $badPath)
$norm = ($r.out -replace '\s', '')
Rec 'oc.py rejects broken JSON with exit 2' ($r.rc -eq 2 -and $norm -match 'notvalidUTF-8JSON' -and $r.out -notmatch 'Traceback') "rc=$($r.rc)"
$r = Oc @('--home', (Join-Path $Tmp 'nowhere'), 'where')
Rec 'oc.py rejects a bogus --home with exit 2' ($r.rc -eq 2) "rc=$($r.rc)"

# --- mutating checks: DEMO only, window must be idle ---------------------------
$st = Json (Oc @('info')).out
$busy = $false
if ($st -and $st.window -and $st.window.running) {
    $snap = Json (Oc @('state', '--port', 'DEMO')).out
    if ($snap -and $snap.connected -and $snap.port -ne 'DEMO') { $busy = $true }
    if ($st.window.windows) {
        foreach ($w in $st.window.windows) { if ($w.port -and $w.port -ne 'DEMO') { $busy = $true } }
    }
}
if ($busy -and -not $AllowBusyPort) {
    Write-Host "`nMutating checks SKIPPED: the OmniCOM window already owns a port" -ForegroundColor Yellow
    Write-Host "  (they would take the connection away from the user; re-run with -AllowBusyPort on a spare machine)"
}
else {
    Write-Host "`nSend / capture on the virtual DEMO port"
    $r = Oc @('send', '--port', 'DEMO', '--data', 'AT', '--expect', 'OK', '--wait', '2'); $j = Json $r.out
    Rec 'send AT expect OK' ($r.rc -eq 0 -and $j.ok -and $j.matched) "via=$($j.via) bytes=$($j.response.bytes)"
    $r = Oc @('send', '--port', 'DEMO', '--data', 'AT', '--expect', 'ZZTOP', '--wait', '1')
    Rec 'failing expect => exit 1 + [not ok]' ($r.rc -eq 1 -and $r.out -match '\[not ok\]') "rc=$($r.rc)"
    $r = Oc @('send', '--port', 'DEMO', '--data', 'AT', '--expect', 'ZZTOP', '--ok-if-silent', '--wait', '1'); $j = Json $r.out
    Rec 'ok-if-silent does not rescue a miss' ($j.ok -eq $false -and $j.silent -eq $false) "silent=$($j.silent)"
    $r = Oc @('send', '--port', 'DEMO', '--hex', '41 54 0d 0a', '--wait', '1', '--expect', 'OK'); $j = Json $r.out
    Rec 'send --hex' ($r.rc -eq 0 -and $j.matched) "sent=$($j.sent_hex)"
    $recRoot = Join-Path $Tmp 'rec'
    $r = Oc @('read', '--port', 'DEMO', '--timeout', '1', '--record'); $j = Json $r.out
    Rec 'read --record writes a traffic log' ($r.rc -eq 0 -and $j.record.path -and (Test-Path $j.record.path)) "bytes=$($j.record.bytes)"
    $r = RawCli @('monitor', '--port', 'DEMO', '--duration', '2', '--grep', 'temp', '--limit-lines', '3')
    $lines = @($r.out -split "`r?`n" | Where-Object { $_.Trim().StartsWith('{') })
    $first = Json $lines[0]; $last = Json $lines[-1]
    Rec 'monitor emits NDJSON' ($r.rc -eq 0 -and $lines.Count -gt 0 -and $first.dir -eq 'rx' -and $last.done) "lines=$($lines.Count)"
    $r = Oc @('keys', '--port', 'DEMO', '--key', 'up', '--wait', '1'); $j = Json $r.out
    Rec 'keys --key up sends ESC [ A' ($r.rc -eq 0 -and $j.sent.hex -eq '1b 5b 41') "hex=$($j.sent.hex)"
    $r = Oc @('reset', '--port', 'DEMO', '--low-ms', '50'); $j = Json $r.out
    Rec 'reset pulses DTR' ($r.rc -eq 0 -and $j.ok) "ok=$($j.ok)"
    $r = Oc @('lines', '--port', 'DEMO'); $j = Json $r.out
    Rec 'known defect: lines fails in window mode' ($j.ok -eq $false -and $j.error -match "has no attribute 'state'") "error=$($j.error)"
    $r = Oc @('session', $bomPath, '--port', 'DEMO'); $j = Json $r.out
    Rec 'oc.py session accepts a BOM file' ($r.rc -eq 0 -and $j.ok -and $j.steps_run -eq 1) "steps=$($j.steps_run)/$($j.steps_total)"
    $coPath = Join-Path $Tmp 'steps-continue.json'
    [IO.File]::WriteAllText($coPath, '{"port":"DEMO","steps":[{"send":"AT","wait":1,"expect":["ZZTOP"]},{"send":"AT","wait":1,"expect":["OK"]}]}', (New-Object Text.UTF8Encoding($false)))
    $r = RawCli @('session', '--port', 'DEMO', '--script', $coPath, '--continue-on-error'); $j = Json $r.out
    Rec 'continue-on-error runs all steps' ($r.rc -eq 1 -and $j.ok -eq $false -and $j.steps_run -eq 2) "steps=$($j.steps_run)/$($j.steps_total)"
    $r = Oc @('close'); $j = Json $r.out
    Rec 'close disconnects' ($r.rc -eq 0 -and $j.ok -and $j.connected -eq $false) "connected=$($j.connected)"
}

# --- window fallback ----------------------------------------------------------
if ($IncludeGui) {
    Write-Host "`nWindow helper (winui.ps1)"
    $r = WinUi @('list'); $j = Json $r.out
    $win = $j.windows | Where-Object { $_.title -like 'OmniCOM*' } | Select-Object -First 1
    Rec 'list finds the OmniCOM window' ($r.rc -eq 0 -and $j.ok -and $win) "hwnd=$($win.hwnd) minimized=$($win.minimized)"
    $png = Join-Path $Tmp 'shot.png'
    $r = WinUi @('focus'); $j = Json $r.out
    # foreground may legitimately be false on a locked / disconnected desktop - assert the
    # helper reported a verdict for the right window instead of demanding the switch.
    Rec 'focus targets the window' ($r.rc -eq 0 -and $j.ok -and $j.title -like 'OmniCOM*' -and $null -ne $j.foreground) "foreground=$($j.foreground) fg_hwnd=$($j.foreground_hwnd)"
    if ($j.note) { Write-Host "         note: $($j.note)" -ForegroundColor DarkYellow }
    Start-Sleep -Milliseconds 300
    $r = WinUi @('shot', '-Path', $png); $j = Json $r.out
    Rec 'shot writes a PNG' ($r.rc -eq 0 -and $j.ok -and (Test-Path $png) -and (Get-Item $png).Length -gt 10000) "mode=$($j.mode) bytes=$(if (Test-Path $png) { (Get-Item $png).Length } else { 0 })"
}

# --- summary ------------------------------------------------------------------
$pass = ($results | Where-Object ok).Count
Write-Host ("`nPASS {0} / {1}" -f $pass, $results.Count)
$results | Where-Object { -not $_.ok } | ForEach-Object { Write-Host ("FAILED: {0} :: {1}" -f $_.check, $_.detail) -ForegroundColor Red }
Write-Host "artifacts: $Tmp"
if ($pass -ne $results.Count) { exit 1 }
exit 0
