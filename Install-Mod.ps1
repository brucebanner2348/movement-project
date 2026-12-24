param(
    [string]$SiderDir = "",
    [switch]$SkipLiveCPK,
    [switch]$DryRun
)
$ErrorActionPreference = 'Stop'

$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$SrcModDir = Join-Path $ScriptDir 'modules'

$InstallOrder = @(
    'FoxEngine_PrecisionUnlocker.lua',
    'Fox_FreeHeartBundle.lua',
    'Fox_KickoffRoutine.lua',
    'Fox_CarryLab.lua',
    'Fox_PhysicsLab.lua'
)

$LegacyModules = @(
    'FoxEngine_PrecisionUnlocker.lua',
    'FreeHeartEngine_Organic.lua',
    'Fox_DfLineCap.lua',
    'FL27_DfLineCap.lua',
    'Fox_KickoffRoutine.lua',
    'FL27_KickoffRoutine.lua',
    'Fox_ParallelMark_0.5.0-test.lua',
    'FL27_ParallelMark.lua',
    'FoxLocomotion_Fluidity.lua',
    'Fox_DefenderGear.lua',
    'Fox_AnalogCarry.lua',
    'Fox_CPUCarryLab.lua',
    'Fox_AdaptiveCPU.lua',
    'Fox_PassLab.lua',
    'Fox_BallPhysics.lua',
    'Fox_ShootLab.lua',
    'Fox_CameraLab.lua',
    'Fox_PhysicsLab.lua',
    'Fox_CarryLab.lua',
    'Fox_FreeHeartBundle.lua'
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
        $ans = Read-Host "Press Enter to install here, or paste a different SiderAddons path"
        $SiderDir = if ([string]::IsNullOrWhiteSpace($ans)) { $found } else { $ans.Trim().Trim('"') }
    } else {
        Write-Host "Could not auto-detect SiderAddons folder." -ForegroundColor Yellow
        $SiderDir = (Read-Host "Paste full path to your SiderAddons folder (contains sider.ini)").Trim().Trim('"')
    }
}

$SiderIni = Join-Path $SiderDir 'sider.ini'
$DstModDir = Join-Path $SiderDir 'modules'
if (-not (Test-Path $SiderIni)) {
    throw "sider.ini not found at: $SiderIni"
}

Write-Host ""
Write-Host "=== Movement Project 1.1 - Christmas Build (AnimationMix Edition) Installer ===" -ForegroundColor Green
Write-Host "Target: $SiderDir"
if ($DryRun) { Write-Host "MODE: DRY RUN (no files modified)" -ForegroundColor Yellow }

if (-not $DryRun) {
    New-Item -ItemType Directory -Force -Path $DstModDir | Out-Null
    foreach ($m in $InstallOrder) {
        $src = Join-Path $SrcModDir $m
        $dst = Join-Path $DstModDir $m
        Copy-Item $src $dst -Force
        $sh = (Get-FileHash $src -Algorithm SHA256).Hash
        $dh = (Get-FileHash $dst -Algorithm SHA256).Hash
        if ($sh -ne $dh) { throw "SHA-256 mismatch copying $m" }
        Write-Host "  [OK] $m"
    }
    $fheSrc = Join-Path $SrcModDir 'FreeHeartEngine'
    if (Test-Path $fheSrc) {
        New-Item -ItemType Directory -Force -Path (Join-Path $DstModDir 'FreeHeartEngine') | Out-Null; Copy-Item (Join-Path $fheSrc '*') (Join-Path $DstModDir 'FreeHeartEngine') -Recurse -Force
        Write-Host "  [OK] FreeHeartEngine/ data folder"
    }
    $koTeams = Join-Path $SrcModDir 'Fox_KickoffRoutine_teams.txt'
    if (Test-Path $koTeams) {
        Copy-Item $koTeams (Join-Path $DstModDir 'Fox_KickoffRoutine_teams.txt') -Force
        Write-Host "  [OK] Fox_KickoffRoutine_teams.txt"
    }
    $lcpkSrc = Join-Path $ScriptDir 'livecpk\root'
    if ((-not $SkipLiveCPK) -and (Test-Path $lcpkSrc)) {
        $lcpkDst = Join-Path $SiderDir 'livecpk\root'
        New-Item -ItemType Directory -Force -Path $lcpkDst | Out-Null
        Copy-Item (Join-Path $lcpkSrc '*') $lcpkDst -Recurse -Force
        Write-Host "  [OK] livecpk\root\ (body_anime_file0..9.mtar, AnimeTable, Mbinfo, constant_*.bin)"
    }
}

$guide = @(
    '746B2CE21D3E5B15AF7631FF162F747EC847A5E4EED3D3D2EBAE7A48CA613236',
    'B2CDFBD7DC3477845DC4EA137D0648E35061ECF16A37F68F059FE8C9A5269ABE',
    'E834BF26A42F6B4963BE5A6DDD746E39EA34B0D326F04135DF5D69F9F11618B8'
)
$guideDir = Join-Path $SiderDir 'livecpk/root/Asset/model/game2d'
if (Test-Path $guideDir) {
    foreach ($f in Get-ChildItem $guideDir -Recurse -File) {
        if ($guide -contains (Get-FileHash $f.FullName).Hash) {
            if (-not $DryRun) { Move-Item $f.FullName ($f.FullName + '.mp_disabled') -Force }
            Write-Host "  [OK] Disabled pass-guide texture: $($f.Name)"
        }
    }
}

$iniRaw = [System.IO.File]::ReadAllText($SiderIni)
$stamp = Get-Date -Format 'yyyyMMdd_HHmmss'
$backupIni = Join-Path $SiderDir "sider.ini.bak_mp10_$stamp"

$lines = $iniRaw -split "`r?`n"
$outLines = New-Object System.Collections.Generic.List[string]
$inBlock = $false
$commented = 0

foreach ($line in $lines) {
    if ($line -match '^\s*;\s*>>>\s*FL27 Gameplay Overhaul\s*>>>') { $inBlock = $true; continue }
    if ($line -match '^\s*;\s*<<<\s*FL27 Gameplay Overhaul\s*<<<') { $inBlock = $false; continue }
    if ($inBlock) { continue }

    $matchedLegacy = $false
    foreach ($lm in $LegacyModules) {
        $esc = [regex]::Escape($lm)
        if ($line -match "^\s*lua\.module\s*=\s*`"$esc`"") {
            $matchedLegacy = $true
            break
        }
    }
    if ($matchedLegacy) {
        $outLines.Add("; [replaced by FL27 bundle] $line")
        $commented++
    } else {
        $outLines.Add($line)
    }
}

$outLines.Add("")
$outLines.Add("; >>> FL27 Gameplay Overhaul >>>")
foreach ($m in $InstallOrder) {
    $outLines.Add("lua.module = `"$m`"")
}
$outLines.Add("; <<< FL27 Gameplay Overhaul <<<")

if (-not $DryRun) {
    Copy-Item $SiderIni $backupIni -Force
    [System.IO.File]::WriteAllText($SiderIni, ($outLines -join "`r`n"), (New-Object System.Text.UTF8Encoding($false)))
    Write-Host "  [OK] Updated sider.ini (commented out $commented legacy lines; backup: $(Split-Path -Leaf $backupIni))"
} else {
    Write-Host "  [DRY] Would comment out $commented legacy lines and add $($InstallOrder.Count) bundle lines."
}

Write-Host ""
Write-Host "Optional EDIT save included at: $(Join-Path $ScriptDir 'save\EDIT00000000')" -ForegroundColor Cyan
Write-Host "Back up your own save first before copying it to Documents\SPGAME\Football Life\2027\save\." -ForegroundColor Cyan
Write-Host "Installation complete! Launch FL_2027.exe / PES2021.exe via Sider." -ForegroundColor Green
Write-Host "Contact: Happylilhooman | Evo-Web (https://evoweb.uk/members/happylilhooman.697627/)" -ForegroundColor Cyan
