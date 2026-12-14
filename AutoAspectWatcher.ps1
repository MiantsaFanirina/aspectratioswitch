# Universal Dynamic Display Aspect Ratio Watcher for Cemu (Breath of the Wild)
# Configure these values at the top of the script.
$CemuDataPath = "%appdata%\Cemu"
$CheckIntervalSeconds = 5
$EnableLogging = $false
$LogFilePath = ""

# ---------------------------------------------------------------------------
# DPI awareness must be initialized before any display query.
# ---------------------------------------------------------------------------
Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
public class DpiBootstrap {
    [DllImport("user32.dll")]
    public static extern bool SetProcessDpiAwarenessContext(IntPtr dpiContext);
    public static void EnablePerMonitorV2() {
        try { SetProcessDpiAwarenessContext(new IntPtr(-4)); } catch {}
    }
}
"@ -ErrorAction SilentlyContinue
[DpiBootstrap]::EnablePerMonitorV2()

Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
[StructLayout(LayoutKind.Sequential, CharSet=CharSet.Ansi)]
public struct DEVMODE {
    [MarshalAs(UnmanagedType.ByValTStr, SizeConst=32)] public string dmDeviceName;
    public short dmSpecVersion;
    public short dmDriverVersion;
    public short dmSize;
    public short dmDriverExtra;
    public int dmFields;
    public int dmPositionX;
    public int dmPositionY;
    public int dmDisplayOrientation;
    public int dmDisplayFixedOutput;
    public short dmColor;
    public short dmDuplex;
    public short dmYResolution;
    public short dmTTOption;
    public short dmCollate;
    [MarshalAs(UnmanagedType.ByValTStr, SizeConst=32)] public string dmFormName;
    public short dmLogPixels;
    public int dmBitsPerPel;
    public int dmPelsWidth;
    public int dmPelsHeight;
    public int dmDisplayFlags;
    public int dmDisplayFrequency;
    public int dmICMMethod;
    public int dmICMIntent;
    public int dmMediaType;
    public int dmDitherType;
    public int dmReserved1;
    public int dmReserved2;
    public int dmPanningWidth;
    public int dmPanningHeight;
}
public class DisplayApi {
    [DllImport("user32.dll", CharSet=CharSet.Ansi)]
    public static extern bool EnumDisplaySettings(string deviceName, int modeNum, ref DEVMODE devMode);
    [DllImport("gdi32.dll")]
    public static extern int GetDeviceCaps(IntPtr hdc, int nIndex);
    [DllImport("user32.dll")]
    public static extern IntPtr GetDC(IntPtr hWnd);
    [DllImport("user32.dll")]
    public static extern int ReleaseDC(IntPtr hWnd, IntPtr hDC);
    [DllImport("shcore.dll")]
    public static extern int GetDpiForMonitor(IntPtr hMonitor, int dpiType, out uint dpiX, out uint dpiY);
    [DllImport("user32.dll")]
    public static extern IntPtr MonitorFromPoint(POINT pt, uint flags);
    [StructLayout(LayoutKind.Sequential)]
    public struct POINT { public int x; public int y; }
}
"@

Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
public class NativeDisplay {
    [StructLayout(LayoutKind.Sequential, CharSet=CharSet.Ansi)]
    public struct DEVMODE {
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst=32)] public string dmDeviceName;
        public short dmSpecVersion;
        public short dmDriverVersion;
        public short dmSize;
        public short dmDriverExtra;
        public int dmFields;
        public int dmPositionX;
        public int dmPositionY;
        public int dmDisplayOrientation;
        public int dmDisplayFixedOutput;
        public short dmColor;
        public short dmDuplex;
        public short dmYResolution;
        public short dmTTOption;
        public short dmCollate;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst=32)] public string dmFormName;
        public short dmLogPixels;
        public int dmBitsPerPel;
        public int dmPelsWidth;
        public int dmPelsHeight;
        public int dmDisplayFlags;
        public int dmDisplayFrequency;
        public int dmICMMethod;
        public int dmICMIntent;
        public int dmMediaType;
        public int dmDitherType;
        public int dmReserved1;
        public int dmReserved2;
        public int dmPanningWidth;
        public int dmPanningHeight;
    }
    [DllImport("user32.dll", CharSet=CharSet.Ansi)]
    public static extern bool EnumDisplaySettings(string deviceName, int modeNum, ref DEVMODE devMode);
    [DllImport("shcore.dll")]
    public static extern int GetDpiForMonitor(IntPtr hMonitor, int dpiType, out uint dpiX, out uint dpiY);
    [DllImport("user32.dll")]
    public static extern IntPtr MonitorFromPoint(POINT pt, uint flags);
    [StructLayout(LayoutKind.Sequential)]
    public struct POINT { public int x; public int y; }
    [DllImport("gdi32.dll")]
    public static extern int GetDeviceCaps(IntPtr hdc, int nIndex);
    [DllImport("user32.dll")]
    public static extern IntPtr GetDC(IntPtr hWnd);
    [DllImport("user32.dll")]
    public static extern int ReleaseDC(IntPtr hWnd, IntPtr hDC);
    public static string GetPhysicalResolution() {
        DEVMODE dm = new DEVMODE();
        dm.dmSize = (short)Marshal.SizeOf(typeof(DEVMODE));
        bool ok = EnumDisplaySettings(null, -1, ref dm);
        if (!ok) throw new Exception("EnumDisplaySettings failed: " + Marshal.GetLastWin32Error());
        if (dm.dmPelsWidth <= 0 || dm.dmPelsHeight <= 0) throw new Exception("Invalid physical resolution");
        return dm.dmPelsWidth + "x" + dm.dmPelsHeight;
    }
    public static int GetScalingPercent() {
        try {
            POINT pt = new POINT(); pt.x = 0; pt.y = 0;
            IntPtr hMon = MonitorFromPoint(pt, 1);
            uint dx = 0, dy = 0;
            int hr = GetDpiForMonitor(hMon, 0, out dx, out dy);
            if (hr == 0 && dx > 0) return (int)(dx / 96.0 * 100);
        } catch {}
        try {
            IntPtr hdc = GetDC(IntPtr.Zero);
            int dpi = GetDeviceCaps(hdc, 88);
            ReleaseDC(IntPtr.Zero, hdc);
            if (dpi > 0) return (int)(dpi / 96.0 * 100);
        } catch {}
        return 100;
    }
}
"@

$CemuDataPath = [Environment]::ExpandEnvironmentVariables($CemuDataPath)
if ([string]::IsNullOrWhiteSpace($LogFilePath)) {
    $LogFilePath = Join-Path $CemuDataPath "auto_aspect.log"
}

$RulesDir = Join-Path $CemuDataPath "graphicPacks\downloadedGraphicPacks\BreathOfTheWild\Graphics"
$RulesPath = Join-Path $RulesDir "rules.txt"
$BackupRulesPath = Join-Path $RulesDir "rules_backup.txt"
$SettingsPath = Join-Path $CemuDataPath "settings.xml"

function Get-Gcd($a, $b) {
    $a = [math]::Abs([int]$a)
    $b = [math]::Abs([int]$b)
    while ($b -ne 0) { $t = $b; $b = $a % $b; $a = $t }
    if ($a -eq 0) { return 1 }
    return $a
}

function Write-Log($msg) {
    if (-not $EnableLogging) { return }
    try {
        $line = "$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') $msg"
        Add-Content -Path $LogFilePath -Value $line -ErrorAction SilentlyContinue
        $fi = Get-Item $LogFilePath -ErrorAction SilentlyContinue
        if ($fi -and $fi.Length -gt 1MB) {
            $bytes = [System.IO.File]::ReadAllBytes($LogFilePath)
            $keep = 512KB
            if ($bytes.Length -gt $keep) {
                $tail = $bytes[($bytes.Length - $keep)..($bytes.Length - 1)]
                [System.IO.File]::WriteAllBytes($LogFilePath, $tail)
            }
        }
    } catch {}
}

function Get-PhysicalResolution {
    $r = [NativeDisplay]::GetPhysicalResolution()
    $parts = $r.Split('x')
    return @{ Width = [int]$parts[0]; Height = [int]$parts[1]; Orientation = 0 }
}

function Get-ScalingPercent {
    return [NativeDisplay]::GetScalingPercent()
}

function Test-CemuRunning {
    return [bool](Get-Process -Name "Cemu" -ErrorAction SilentlyContinue)
}

function Ensure-Backups {
    $rb = Join-Path $RulesDir "rules.txt.bak"
    if (-not (Test-Path $rb) -and (Test-Path $RulesPath)) {
        Copy-Item $RulesPath $rb -ErrorAction SilentlyContinue
    }
    $sb = Join-Path $CemuDataPath "settings.xml.bak"
    if (-not (Test-Path $sb) -and (Test-Path $SettingsPath)) {
        Copy-Item $SettingsPath $sb -ErrorAction SilentlyContinue
    }
}

function Write-AtomicFile($path, $content) {
    if ([string]::IsNullOrEmpty($content)) { throw "Refusing to write empty content to $path" }
    $dir = Split-Path $path
    $temp = Join-Path $dir ([System.IO.Path]::GetRandomFileName())
    [System.IO.File]::WriteAllText($temp, $content)
    if ((Get-Item $temp).Length -eq 0) { throw "Temp file is empty" }
    Move-Item -Force $temp $path
}

function Get-ResolutionPresetName($w, $h) {
    if (-not (Test-Path $RulesPath)) { return $null }
    $text = [System.IO.File]::ReadAllText($RulesPath)
    $pattern = '(?s)\[Preset\]\s*\r?\nname = ([^\r\n]+)\r?\ncategory = Resolution'
    foreach ($m in [regex]::Matches($text, $pattern)) {
        $name = $m.Groups[1].Value.Trim()
        if ($name -eq "${w}x${h}" -or $name.StartsWith("${w}x${h} ")) { return $name }
    }
    return $null
}

function Update-SettingsXml {
    param($hudMode = 0, $resolutionName = "")
    if (-not (Test-Path $SettingsPath)) { throw "settings.xml not found" }
    $xml = New-Object System.Xml.XmlDocument
    $xml.PreserveWhitespace = $true
    $xml.Load($SettingsPath)
    $root = $xml.DocumentElement
    $entry = $null
    foreach ($e in $root.GraphicPack.Entry) {
        if ($e.filename -like "*BreathOfTheWild/Graphics/rules.txt") { $entry = $e; break }
    }
    if (-not $entry) { throw "BreathOfTheWild Graphics entry not found in settings.xml" }

    $arPreset = $null
    if ($entry.Preset) {
        foreach ($p in $entry.Preset) {
            if ($p.category -eq "Aspect Ratio") { $arPreset = $p; break }
        }
    }
    if ($arPreset) {
        $arPreset.preset = "Auto-Detected Display"
    } else {
        $p = $xml.CreateElement("Preset")
        $c = $xml.CreateElement("category"); $c.InnerText = "Aspect Ratio"; $p.AppendChild($c) | Out-Null
        $pr = $xml.CreateElement("preset"); $pr.InnerText = "Auto-Detected Display"; $p.AppendChild($pr) | Out-Null
        $entry.AppendChild($p) | Out-Null
    }

    # Sync Resolution preset selection with detected resolution.
    if ($resolutionName) {
        $resPreset = $null
        if ($entry.Preset) {
            foreach ($p in $entry.Preset) {
                if ($p.category -eq "Resolution") { $resPreset = $p; break }
            }
        }
        if ($resPreset) {
            $resPreset.preset = $resolutionName
        } else {
            $p = $xml.CreateElement("Preset")
            $c = $xml.CreateElement("category"); $c.InnerText = "Resolution"; $p.AppendChild($c) | Out-Null
            $pr = $xml.CreateElement("preset"); $pr.InnerText = $resolutionName; $p.AppendChild($pr) | Out-Null
            $entry.AppendChild($p) | Out-Null
        }
    }

    # Sync Ultrawide HUD Mode selection with detected display.
    $hudPresetName = if ($hudMode -eq 1) { "Edge HUD (Default)" } else { "No HUD Fixes (stretched HUD)" }
    $hudPreset = $null
    if ($entry.Preset) {
        foreach ($p in $entry.Preset) {
            if ($p.category -eq "Ultrawide HUD Mode") { $hudPreset = $p; break }
        }
    }
    if ($hudPreset) {
        $hudPreset.preset = $hudPresetName
    } else {
        $p = $xml.CreateElement("Preset")
        $c = $xml.CreateElement("category"); $c.InnerText = "Ultrawide HUD Mode"; $p.AppendChild($c) | Out-Null
        $pr = $xml.CreateElement("preset"); $pr.InnerText = $hudPresetName; $p.AppendChild($pr) | Out-Null
        $entry.AppendChild($p) | Out-Null
    }

    $fsNode = $root.SelectSingleNode("//FullscreenScaling")
    if ($fsNode) { $fsNode.InnerText = "0" }

    $temp = Join-Path $CemuDataPath ([System.IO.Path]::GetRandomFileName())
    $xml.Save($temp)
    Move-Item -Force $temp $SettingsPath
}

function Apply-Config($w, $h) {
    if (-not (Test-Path $BackupRulesPath)) { throw "rules_backup.txt not found" }
    Ensure-Backups

    $g = Get-Gcd $w $h
    $arW = [int]($w / $g)
    $arH = [int]($h / $g)
    $decimal = [math]::Round($w / $h, 4)
    $ultrawideMode = if (($w / $h) -gt (16.0 / 9.0 + 0.01)) { 1 } else { 0 }
    Write-Log "Detected physical resolution ${w}x${h}; scaling $(Get-ScalingPercent)%; aspect ratio $decimal; reduced ${arW}:${arH}"

    $backupText = [System.IO.File]::ReadAllText($BackupRulesPath)
    $text = $backupText

    $presetBlock = @"
[Preset]
name = Auto-Detected Display
category = Aspect Ratio
`$aspectRatioWidth = $arW
`$aspectRatioHeight = $arH
`$showUltrawideOptions:int = 1
`$ultrawideHUDMode:int = $ultrawideMode
`$width = $w
`$height = $h
default = 1

"@

    if ($text -match 'name = Auto-Detected Display') {
        $pattern = '(?s)\[Preset\]\r?\nname = Auto-Detected Display.*?(?=\r?\n\[Preset\]|\z)'
        $text = [regex]::Replace($text, $pattern, $presetBlock, 1)
    } else {
        $idx = $text.IndexOf("# Aspect Ratio")
        if ($idx -lt 0) { throw "Aspect Ratio section not found in backup" }
        $presetIdx = $text.IndexOf("[Preset]", $idx)
        if ($presetIdx -lt 0) { throw "Preset marker not found" }
        $text = $text.Insert($presetIdx, $presetBlock + "`r`n")
    }

    if ($text -notmatch 'name = Auto-Detected Display') { throw "Auto-Detected Display preset missing after edit" }
    Write-AtomicFile $RulesPath $text
    $resName = Get-ResolutionPresetName $w $h
    Update-SettingsXml -hudMode $ultrawideMode -resolutionName $resName
    Write-Log "Configuration updated to ${w}x${h}"
}

# ---------------------------------------------------------------------------
# State
# ---------------------------------------------------------------------------
$script:LastWidth = 0
$script:LastHeight = 0
$script:AppliedWidth = -1
$script:AppliedHeight = -1
$script:PendingWidth = 0
$script:PendingHeight = 0

try {
    $r = Get-PhysicalResolution
    $script:LastWidth = $r.Width
    $script:LastHeight = $r.Height
    $script:PendingWidth = $r.Width
    $script:PendingHeight = $r.Height
} catch {
    Write-Log "Startup detection failed: $_"
}

$global:DisplayChangedFlag = $false
try {
    Register-ObjectEvent -InputObject ([Microsoft.Win32.SystemEvents]) -EventName DisplaySettingsChanged -Action { $global:DisplayChangedFlag = $true } | Out-Null
} catch {
    Write-Log "Display event registration failed: $_"
}

Write-Log "Watcher started. DPI awareness initialized."

while ($true) {
    try {
        $changed = $false
        if ($global:DisplayChangedFlag) { $global:DisplayChangedFlag = $false; $changed = $true }
        $res = Get-PhysicalResolution
        $w = $res.Width; $h = $res.Height
        if ($w -ne $script:LastWidth -or $h -ne $script:LastHeight) {
            $script:LastWidth = $w; $script:LastHeight = $h
            $changed = $true
            Write-Log "Physical display changed to ${w}x${h}"
        }

        $cemu = Test-CemuRunning
        if ($cemu) {
            if ($w -ne $script:PendingWidth -or $h -ne $script:PendingHeight -or $changed) {
                $script:PendingWidth = $w; $script:PendingHeight = $h
                Write-Log "Cemu running; queued pending update ${w}x${h}"
            }
        } else {
            if ($script:PendingWidth -gt 0 -and ($script:PendingWidth -ne $script:AppliedWidth -or $script:PendingHeight -ne $script:AppliedHeight)) {
                Apply-Config $script:PendingWidth $script:PendingHeight
                $script:AppliedWidth = $script:PendingWidth
                $script:AppliedHeight = $script:PendingHeight
            } elseif ($changed -and ($w -ne $script:AppliedWidth -or $h -ne $script:AppliedHeight)) {
                Apply-Config $w $h
                $script:AppliedWidth = $w
                $script:AppliedHeight = $h
                $script:PendingWidth = $w
                $script:PendingHeight = $h
            }
        }
    } catch {
        Write-Log "Loop error: $_"
    }
    Start-Sleep -Seconds $CheckIntervalSeconds
}
