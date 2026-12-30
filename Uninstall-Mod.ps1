param(
    [string]$SiderDir = "",
    [switch]$DryRun
)
$ErrorActionPreference = 'Stop'

$AllBundleFiles = @(
    'Fox_Core.lua',
    'Fox_FreeHeart.lua',
    'Fox_Movement.lua',
    'Fox_BallPhysics.lua',
    'Fox_Control.lua',
    'Fox_CameraLab.lua',
    'FoxEngine_PrecisionUnlocker.lua',
    'Fox_FreeHeartBundle.lua',
    'Fox_KickoffRoutine.lua',
    'Fox_CarryLab.lua',
    'Fox_PhysicsLab.lua'
)

function Find-AllSiderDirs {
    $found = New-Object System.Collections.Generic.List[string]
    $subPaths = @(
        'Games\SP Football Life 2027\SiderAddons',
        'SP Football Life 2027\SiderAddons',
        'Games\SP Football Life 2026\SiderAddons',
        'SP Football Life 2026\SiderAddons',
        'Program Files (x86)\Steam\steamapps\common\eFootball PES 2021\SiderAddons',
        'SteamLibrary\steamapps\common\eFootball PES 2021\SiderAddons',
        'Games\eFootball PES 2021\SiderAddons'
    )
    $drives = Get-PSDrive -PSProvider FileSystem -ErrorAction SilentlyContinue | Where-Object { $_.Root -match '^[A-Z]:\\$' }
    foreach ($d in $drives) {
        foreach ($sub in $subPaths) {
            $cand = Join-Path $d.Root $sub
            if ((Test-Path (Join-Path $cand 'sider.ini')) -and -not $found.Contains($cand)) {
                $found.Add($cand)
            }
        }
    }
    return ,$found
}

if (-not $SiderDir) {
    $found = Find-AllSiderDirs
    if ($found.Count -ge 1) {
        Write-Host "Detected SiderAddons: $($found[0])" -ForegroundColor Cyan
        $ans = Read-Host "Press Enter to uninstall from here, or paste a different SiderAddons path"
        $SiderDir = if ([string]::IsNullOrWhiteSpace($ans)) { $found[0] } else { $ans.Trim().Trim('"') }
    } else {
        $SiderDir = (Read-Host "Paste full path to your SiderAddons folder (contains sider.ini)").Trim().Trim('"')
    }
}

$SiderIni = Join-Path $SiderDir 'sider.ini'
$DstModDir = Join-Path $SiderDir 'modules'
if (-not (Test-Path $SiderIni)) {
    throw "sider.ini not found at: $SiderIni"
}

Write-Host "=== Movement Project 2.0 Uninstaller ===" -ForegroundColor Yellow
if ($DryRun) { Write-Host "MODE: DRY RUN (no files modified)" -ForegroundColor Yellow }

$iniRaw = [System.IO.File]::ReadAllText($SiderIni)
$lines = $iniRaw -split "`r?`n"
$outLines = New-Object System.Collections.Generic.List[string]
$inBlock = $false
$restored = 0

foreach ($line in $lines) {
    if ($line -match '^\s*;\s*>>>\s*(?:FL27 Gameplay Overhaul|Movement Project[^>]*)\s*>>>') { $inBlock = $true; continue }
    if ($line -match '^\s*;\s*<<<\s*(?:FL27 Gameplay Overhaul|Movement Project[^<]*)\s*<<<') { $inBlock = $false; continue }
    if ($inBlock) { continue }

    if ($line -match '^;\s*\[(?:replaced by FL27 bundle|MP disabled - conflict)\]\s*(.*)$') {
        $outLines.Add($Matches[1])
        $restored++
    } else {
        $outLines.Add($line)
    }
}

if (-not $DryRun) {
    $stamp = Get-Date -Format 'yyyyMMdd_HHmmss'
    Copy-Item $SiderIni (Join-Path $SiderDir "sider.ini.bak_mp_uninst_$stamp") -Force
    [System.IO.File]::WriteAllText($SiderIni, ($outLines -join "`r`n") + "`r`n", (New-Object System.Text.UTF8Encoding($false)))
    Write-Host "  [OK] Cleaned sider.ini (restored $restored previously disabled line(s))."
    foreach ($m in $AllBundleFiles) {
        $p = Join-Path $DstModDir $m
        if (Test-Path $p) {
            Remove-Item $p -Force
            Write-Host "  [OK] Removed $m"
        }
    }
} else {
    Write-Host "  [DRY] Would restore $restored lines and remove installed Movement Project modules."
}

Write-Host "Uninstall complete." -ForegroundColor Green
