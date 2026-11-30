<#
winui.ps1 - minimal, DPI-aware Windows GUI fallback for the OmniCOM window.

The OmniCOM CLI covers serial traffic. This helper exists only for what the CLI
cannot do: reading a rendered view, opening a preference page, pressing a
shortcut, or clicking a control that has no CLI equivalent.

    powershell -NoProfile -File winui.ps1 list
    powershell -NoProfile -File winui.ps1 shot  -Title OmniCOM -Path C:\temp\omnicom.png
    powershell -NoProfile -File winui.ps1 focus -Title OmniCOM [-Restore]
    powershell -NoProfile -File winui.ps1 click -Title OmniCOM -X 120 -Y 340
    powershell -NoProfile -File winui.ps1 type  -Title OmniCOM -Text "AT+CGMR"
    powershell -NoProfile -File winui.ps1 keys  -Title OmniCOM -Keys "^s"

Every action prints one JSON object with ok/action fields, matching the habit of
`cli ...`: read `ok`, ignore prose. Coordinates for click are CLIENT pixels
(0,0 = top-left of the window's client area), not screen pixels.

`keys` takes SendKeys syntax verbatim (^ = Ctrl, % = Alt, + = Shift, {ENTER},
{F5}, {TAB}); `type` escapes the same characters so the text is typed literally.

Limits: a locked or disconnected desktop renders black and swallows input; check
`list` and a fresh `shot` before trusting a click. Nothing here can move the
mouse into a different session or elevation level than this process.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true, Position = 0)]
    [ValidateSet('list', 'shot', 'focus', 'click', 'type', 'keys')]
    [string]$Action,

    [string]$Title = 'OmniCOM',
    [int]$WinPid = 0,
    [string]$Path,
    [int]$X = 0,
    [int]$Y = 0,
    [string]$Text,
    [string]$Keys,
    [switch]$Restore,
    [switch]$Keystrokes,
    [int]$Wait = 250
)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
try { Add-Type -AssemblyName System.Windows.Forms -ErrorAction Stop } catch { }

if (-not ('W32' -as [type])) {
    Add-Type -TypeDefinition @'
using System;
using System.Text;
using System.Runtime.InteropServices;

public class W32 {
    [StructLayout(LayoutKind.Sequential)] public struct RECT { public int Left, Top, Right, Bottom; }
    [StructLayout(LayoutKind.Sequential)] public struct POINT { public int X, Y; }

    public delegate bool EnumProc(IntPtr hWnd, IntPtr lParam);

    [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
    [DllImport("user32.dll")] public static extern bool EnumWindows(EnumProc cb, IntPtr lParam);
    [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr hWnd);
    [DllImport("user32.dll")] public static extern int GetWindowTextLength(IntPtr hWnd);
    [DllImport("user32.dll")] public static extern int GetWindowText(IntPtr hWnd, StringBuilder sb, int max);
    [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr hWnd, out uint pid);
    [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr hWnd);
    [DllImport("user32.dll")] public static extern bool BringWindowToTop(IntPtr hWnd);
    [DllImport("user32.dll")] public static extern IntPtr SetFocus(IntPtr hWnd);
    [DllImport("user32.dll")] public static extern bool AttachThreadInput(uint idAttach, uint idAttachTo, bool fAttach);
    [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr hWnd, int cmd);
    [DllImport("user32.dll")] public static extern bool IsIconic(IntPtr hWnd);
    [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr hWnd, out RECT r);
    [DllImport("user32.dll")] public static extern bool GetClientRect(IntPtr hWnd, out RECT r);
    [DllImport("user32.dll")] public static extern bool ClientToScreen(IntPtr hWnd, ref POINT p);
    [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
    [DllImport("user32.dll")] public static extern void mouse_event(uint flags, uint dx, uint dy, uint data, IntPtr extra);
    [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr hWnd, IntPtr after, int x, int y, int cx, int cy, uint flags);
    [DllImport("user32.dll")] public static extern bool PrintWindow(IntPtr hWnd, IntPtr hdc, uint flags);
}
'@
}

[void][W32]::SetProcessDPIAware()

function Get-WindowTitle([IntPtr]$h) {
    $n = [W32]::GetWindowTextLength($h)
    if ($n -le 0) { return '' }
    $sb = New-Object System.Text.StringBuilder ($n + 2)
    [void][W32]::GetWindowText($h, $sb, $sb.Capacity)
    return $sb.ToString()
}

function Get-TopWindows {
    $acc = New-Object System.Collections.ArrayList
    $cb = [W32+EnumProc] {
        param([IntPtr]$h, [IntPtr]$l)
        if ([W32]::IsWindowVisible($h)) {
            $t = Get-WindowTitle $h
            if ($t) {
                $procId = 0
                [void][W32]::GetWindowThreadProcessId($h, [ref]$procId)
                $r = New-Object W32+RECT
                [void][W32]::GetWindowRect($h, [ref]$r)
                $pname = ''
                try { $pname = (Get-Process -Id $procId -ErrorAction Stop).ProcessName } catch { }
                [void]$acc.Add([pscustomobject]@{
                    hwnd    = $h.ToInt64()
                    pid     = $procId
                    process = $pname
                    title   = $t
                    minimized = [W32]::IsIconic($h)
                    rect    = @{ left = $r.Left; top = $r.Top; width = $r.Right - $r.Left; height = $r.Bottom - $r.Top }
                })
            }
        }
        return $true
    }
    [void][W32]::EnumWindows($cb, [IntPtr]::Zero)
    return $acc
}

function Find-Target {
    param([string]$Name, [int]$ProcId)
    $all = Get-TopWindows
    if ($ProcId -gt 0) {
        $hit = $all | Where-Object { $_.pid -eq $ProcId } | Select-Object -First 1
    }
    else {
        $hit = $all | Where-Object { $_.title -like "*$Name*" -or $_.process -like "*$Name*" } | Select-Object -First 1
    }
    if (-not $hit) { throw "no visible window matches '$Name' (try action list)" }
    return $hit
}

function Focus-Handle([IntPtr]$h) {
    if ([W32]::IsIconic($h)) { [void][W32]::ShowWindow($h, 9) }   # SW_RESTORE
    if ([W32]::GetForegroundWindow() -eq $h) { return }
    # Windows refuses SetForegroundWindow from a background process; borrow the
    # foreground thread's input queue for the duration of the switch.
    [void][W32]::SetForegroundWindow($h)
    if ([W32]::GetForegroundWindow() -eq $h) { return }
    $fg = [W32]::GetForegroundWindow()
    $target = 0
    $owner = 0
    [void][W32]::GetWindowThreadProcessId($h, [ref]$target)
    $fgThread = [W32]::GetWindowThreadProcessId($fg, [ref]$owner)
    # [IntPtr]$null throws "Cannot convert null to type System.IntPtr" - use Zero.
    $self = [IntPtr]::Zero
    $myThread = [W32]::GetWindowThreadProcessId($self, [ref]$owner)
    foreach ($pair in @(@($fgThread, $target), @($myThread, $target))) {
        if ($pair[0] -and $pair[1] -and ($pair[0] -ne $pair[1])) {
            [void][W32]::AttachThreadInput($pair[0], $pair[1], $true)
            [void][W32]::BringWindowToTop($h)
            [void][W32]::SetForegroundWindow($h)
            [void][W32]::SetFocus($h)
            [void][W32]::AttachThreadInput($pair[0], $pair[1], $false)
        }
        if ([W32]::GetForegroundWindow() -eq $h) { break }
    }
}

$result = [ordered]@{ ok = $true; action = $Action }

try {
    switch ($Action) {
        'list' {
            $fg = [W32]::GetForegroundWindow().ToInt64()
            $result.windows = @(Get-TopWindows | Sort-Object process, title | ForEach-Object {
                    $_ | Add-Member -NotePropertyName foreground -NotePropertyValue ($_.hwnd -eq $fg) -PassThru
                })
            $result.count = $result.windows.Count
            $result.foreground_hwnd = $fg
        }

        'shot' {
            $w = Find-Target -Name $Title -ProcId $WinPid
            $h = [IntPtr]$w.hwnd
            if ([W32]::IsIconic($h)) { throw "window '$($w.title)' is minimized; run focus first" }
            $r = New-Object W32+RECT
            [void][W32]::GetWindowRect($h, [ref]$r)
            $width = $r.Right - $r.Left
            $height = $r.Bottom - $r.Top
            if ($width -le 0 -or $height -le 0) { throw "window has no drawable area" }
            if (-not $Path) {
                $Path = Join-Path ([IO.Path]::GetTempPath()) ("omnicom-shot-{0:yyyyMMdd-HHmmss}.png" -f (Get-Date))
            }
            $dir = Split-Path -Parent $Path
            if ($dir -and -not (Test-Path $dir)) { throw "directory does not exist: $dir" }
            $bmp = New-Object System.Drawing.Bitmap $width, $height
            $g = [System.Drawing.Graphics]::FromImage($bmp)
            $mode = 'print'
            $hdc = $g.GetHdc()
            try {
                if (-not [W32]::PrintWindow($h, $hdc, 2)) { $mode = 'copy' }
            }
            catch { $mode = 'copy' }
            finally { $g.ReleaseHdc($hdc) }
            if ($mode -eq 'copy') {
                $g.CopyFromScreen($r.Left, $r.Top, 0, 0, (New-Object System.Drawing.Size $width, $height))
            }
            $g.Dispose()
            $bmp.Save($Path, [System.Drawing.Imaging.ImageFormat]::Png)
            $bmp.Dispose()
            $result.title = $w.title
            $result.pid = $w.pid
            $result.mode = $mode
            $result.path = (Resolve-Path -LiteralPath $Path).Path
            $result.width = $width
            $result.height = $height
        }

        'focus' {
            $w = Find-Target -Name $Title -ProcId $WinPid
            $prev = [W32]::GetForegroundWindow()
            Focus-Handle ([IntPtr]$w.hwnd)
            Start-Sleep -Milliseconds $Wait
            if ($Restore -and $prev -ne [IntPtr]::Zero) {
                [void][W32]::SetForegroundWindow($prev)
                $result.restored = $true
            }
            $result.title = $w.title
            $result.pid = $w.pid
            $fg = [W32]::GetForegroundWindow()
            $result.foreground_hwnd = $fg.ToInt64()
            $result.foreground = ($fg -eq [IntPtr]$w.hwnd)
            # GetForegroundWindow() is NULL while the input desktop is the lock screen or a
            # disconnected RDP session; focus cannot take effect there, so say so instead of
            # letting the caller read foreground:false as "the click missed".
            if ($fg -eq [IntPtr]::Zero) {
                $result.note = 'no foreground window (session locked or on a non-interactive desktop)'
            }
        }

        'click' {
            $w = Find-Target -Name $Title -ProcId $WinPid
            $h = [IntPtr]$w.hwnd
            $cr = New-Object W32+RECT
            [void][W32]::GetClientRect($h, [ref]$cr)
            if ($X -lt 0 -or $Y -lt 0 -or $X -ge $cr.Right -or $Y -ge $cr.Bottom) {
                throw "client point ($X,$Y) outside $($cr.Right)x$($cr.Bottom) client area"
            }
            Focus-Handle $h
            Start-Sleep -Milliseconds $Wait
            $pt = New-Object W32+POINT
            $pt.X = $X
            $pt.Y = $Y
            [void][W32]::ClientToScreen($h, [ref]$pt)
            [void][W32]::SetCursorPos($pt.X, $pt.Y)
            [W32]::mouse_event(0x0002, 0, 0, 0, [IntPtr]::Zero)   # left down
            [W32]::mouse_event(0x0004, 0, 0, 0, [IntPtr]::Zero)   # left up
            $result.title = $w.title
            $result.client = @{ x = $X; y = $Y }
            $result.screen = @{ x = $pt.X; y = $pt.Y }
        }

        'type' {
            if ([string]::IsNullOrEmpty($Text)) { throw "type needs -Text" }
            $w = Find-Target -Name $Title -ProcId $WinPid
            Focus-Handle ([IntPtr]$w.hwnd)
            Start-Sleep -Milliseconds $Wait
            if ($Keystrokes) {
                $literal = $Text -replace '([+^%~(){}\[\]])', '{$1}'
                [System.Windows.Forms.SendKeys]::SendWait($literal)
                $result.method = 'keystrokes'
            }
            else {
                $prev = $null
                try { $prev = Get-Clipboard -Raw -ErrorAction Stop } catch { }
                Set-Clipboard -Value $Text
                Start-Sleep -Milliseconds 120
                [System.Windows.Forms.SendKeys]::SendWait('^v')
                Start-Sleep -Milliseconds 250
                $result.method = 'clipboard-paste'
                if ($null -ne $prev) {
                    try { Set-Clipboard -Value $prev } catch { }
                    $result.clipboard_restored = $true
                }
            }
            $result.title = $w.title
            $result.length = $Text.Length
        }

        'keys' {
            if ([string]::IsNullOrEmpty($Keys)) { throw "keys needs -Keys (SendKeys syntax: ^s %{F4} {ENTER})" }
            $w = Find-Target -Name $Title -ProcId $WinPid
            Focus-Handle ([IntPtr]$w.hwnd)
            Start-Sleep -Milliseconds $Wait
            [System.Windows.Forms.SendKeys]::SendWait($Keys)
            $result.title = $w.title
            $result.keys = $Keys
        }
    }
}
catch {
    $result.ok = $false
    $result.error = $_.Exception.Message
}

$result | ConvertTo-Json -Compress -Depth 5
if (-not $result.ok) { exit 1 }
exit 0

