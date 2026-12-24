param(
    [string]$SiderDir = "",
    [switch]$DryRun
)
$ErrorActionPreference = 'Stop'

$BundleFiles = @(
    'FoxEngine_PrecisionUnlocker.lua',
    'Fox_FreeHeartBundle.lua',
    'Fox_KickoffRoutine.lua',
    'Fox_CarryLab.lua',
    'Fox_PhysicsLab.lua',
    'Fox_MatchRecorder.lua'
)

function Find-SiderDir {
    $candidates = @(
        'C:\Games\SP Football Life 2027\SiderAddons',
        'D:\SP Football Life 2027\SiderAddons',
        'C:\SP Football Life 2027\SiderAddons',
        'C:\Program Files (x86)\Steam\steamapps\common\eFootball PES 2021\SiderAddons',
        'D:\SteamLibrary\steamapps\common\eFootball PES 2021\SiderAddons',
        'E:\SteamLibrary\steamapps\common\eFootball PES 2021\SiderAddons'
    )
    foreach ($c in $candidates) {
        if (Test-Path (Join-Path $c 'sider.ini')) { return $c }
    }
    return ""
}

if (-not $SiderDir) {
    $found = Find-SiderDir
    if ($found) {
        Write-Host "Detected SiderAddons: $found" -ForegroundColor Cyan
        $ans = Read-Host "Press Enter to uninstall from here, or paste a different SiderAddons path"
        $SiderDir = if ([string]::IsNullOrWhiteSpace($ans)) { $found } else { $ans.Trim().Trim('"') }
    } else {
        $SiderDir = (Read-Host "Paste full path to your SiderAddons folder (contains sider.ini)").Trim().Trim('"')
    }
}

$SiderIni = Join-Path $SiderDir 'sider.ini'
$DstModDir = Join-Path $SiderDir 'modules'
if (-not (Test-Path $SiderIni)) {
    throw "sider.ini not found at: $SiderIni"
}

Write-Host "=== Movement Project 1.0 Uninstaller ===" -ForegroundColor Yellow
if ($DryRun) { Write-Host "MODE: DRY RUN (no files modified)" -ForegroundColor Yellow }

$iniRaw = [System.IO.File]::ReadAllText($SiderIni)
$lines = $iniRaw -split "`r?`n"
$outLines = New-Object System.Collections.Generic.List[string]
$inBlock = $false
$restored = 0

foreach ($line in $lines) {
    if ($line -match '^\s*;\s*>>>\s*FL27 Gameplay Overhaul\s*>>>') { $inBlock = $true; continue }
    if ($line -match '^\s*;\s*<<<\s*FL27 Gameplay Overhaul\s*<<<') { $inBlock = $false; continue }
    if ($inBlock) { continue }

    if ($line -match '^;\s*\[replaced by FL27 bundle\]\s*(.*)$') {
        $outLines.Add($Matches[1])
        $restored++
    } else {
        $outLines.Add($line)
    }
}

if (-not $DryRun) {
    [System.IO.File]::WriteAllText($SiderIni, ($outLines -join "`r`n"), (New-Object System.Text.UTF8Encoding($false)))
    Write-Host "  [OK] Cleaned sider.ini (restored $restored legacy lines)."
    foreach ($m in $BundleFiles) {
        $p = Join-Path $DstModDir $m
        if (Test-Path $p) {
            Remove-Item $p -Force
            Write-Host "  [OK] Removed $m"
        }
    }
} else {
    Write-Host "  [DRY] Would clean sider.ini (restore $restored lines) and remove $($BundleFiles.Count) bundle files."
}

Write-Host "Uninstall complete." -ForegroundColor Green
