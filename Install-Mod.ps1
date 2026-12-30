param(
    [string]$SiderDir = "",
    [ValidateSet("ask","clean","manual")]
    [string]$ConflictMode = "ask",
    [ValidateSet("auto","fl27","steam")]
    [string]$GameEdition = "auto",
    [ValidateSet("ask","bundled","custom")]
    [string]$EditMode = "ask",
    [string]$EditPath = "",
    [ValidateSet("guess","caveat")]
    [string]$ConverterMode = "guess",
    [ValidateSet("ask","full","vanilla","skip")]
    [string]$LiveCPKMode = "ask",
    [switch]$SkipLiveCPK,
    [switch]$DryRun,
    [switch]$NonInteractive
)
$ErrorActionPreference = 'Stop'

$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path

$FL27Modules = @(
    'Fox_Core.lua',
    'Fox_FreeHeart.lua',
    'Fox_Movement.lua',
    'Fox_BallPhysics.lua',
    'Fox_Control.lua'
)

$SteamModules = @(
    'FoxEngine_PrecisionUnlocker.lua',
    'Fox_FreeHeartBundle.lua',
    'Fox_KickoffRoutine.lua',
    'Fox_CarryLab.lua',
    'Fox_PhysicsLab.lua'
)

# All legacy / previous-release strings of our own mods (removed cleanly from sider.ini so it stays uncluttered)
$LegacyModNames = @(
    'FoxEngine_PrecisionUnlocker.lua',
    'FreeHeartEngine_Organic.lua',
    'Fox_DfLineCap.lua',
    'FL27_DfLineCap.lua',
    'Fox_KickoffRoutine.lua',
    'FL27_KickoffRoutine.lua',
    'Fox_ParallelMark_0.5.0-test.lua',
    'Fox_ParallelMark.lua',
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
    'Fox_DuelUnmagnet.lua',
    'Fox_PassGuide.lua',
    'Fox_PhysicsLab.lua',
    'Fox_CarryLab.lua',
    'Fox_FreeHeartBundle.lua',
    'Fox_Core.lua',
    'Fox_FreeHeart.lua',
    'Fox_Movement.lua',
    'Fox_Control.lua',
    'Fox_MatchRecorder.lua'
)

# Third-party modules commonly known to conflict with Movement Project gameplay/camera/shader headroom
$ConflictPatterns = @(
    @{ Pattern = 'OptimizedRealism';     Reason = 'heavy shader/RT hooks (can cause 150-250ms camera-switch spikes)' },
    @{ Pattern = 'gameplay|RealismMod|Holland|Twiggy|eSim|DynamicDifficulty|AI_?Tweaks|PES_?Realism'; Reason = 'gameplay / AI / physics override' },
    @{ Pattern = 'BallPhysics|PassMod|ShootMod|ShotMod|DribbleMod|TackleMod'; Reason = 'ball / movement physics override' },
    @{ Pattern = 'CursorMod|PlayerSwitch'; Reason = 'cursor switching override (conflicts with Fox_Control / CursorLab)' }
)

function Find-AllSiderDirs {
    $found = New-Object System.Collections.Generic.List[string]
    $subPaths = @(
        'Games\SP Football Life 2027\SiderAddons',
        'SP Football Life 2027\SiderAddons',
        'Games\SP Football Life 2026\SiderAddons',
        'SP Football Life 2026\SiderAddons',
        'Program Files (x86)\Steam\steamapps\common\eFootball PES 2021\SiderAddons',
        'Program Files\Steam\steamapps\common\eFootball PES 2021\SiderAddons',
        'SteamLibrary\steamapps\common\eFootball PES 2021\SiderAddons',
        'Steam\steamapps\common\eFootball PES 2021\SiderAddons',
        'Games\eFootball PES 2021\SiderAddons',
        'eFootball PES 2021\SiderAddons'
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

function Detect-GameEdition([string]$siderPath) {
    $gameRoot = Split-Path -Parent $siderPath
    $flExe = Join-Path $gameRoot 'FL_2027.exe'
    $pesExe = Join-Path $gameRoot 'PES2021.exe'
    if (Test-Path $flExe) { return @{ Edition = 'fl27'; Exe = $flExe; Label = 'SP Football Life 2027 (FL_2027.exe)' } }
    if (Test-Path $pesExe) {
        # Check Steam 1.07.02 signature at RVA 0x7A5700 via PE sections
        $label = 'eFootball PES 2021 Steam (PES2021.exe)'
        try {
            $fs = [System.IO.File]::OpenRead($pesExe)
            $br = New-Object System.IO.BinaryReader($fs)
            $fs.Position = 0x3C
            $peOff = $br.ReadUInt32()
            $fs.Position = $peOff + 6
            $numSec = $br.ReadUInt16()
            $fs.Position = $peOff + 20
            $optSz = $br.ReadUInt16()
            $so = $peOff + 24 + $optSz
            $targetRva = 0x7A5700
            for ($i = 0; $i -lt $numSec; $i++) {
                $fs.Position = $so + $i * 40 + 8
                $vsize = $br.ReadUInt32()
                $va = $br.ReadUInt32()
                $rsize = $br.ReadUInt32()
                $roff = $br.ReadUInt32()
                if ($targetRva -ge $va -and $targetRva -lt ($va + [Math]::Max($vsize, $rsize))) {
                    $fs.Position = $roff + ($targetRva - $va)
                    $sig = $br.ReadBytes(5)
                    if ($sig[0] -eq 0xE8 -and $sig[1] -eq 0x0B -and $sig[2] -eq 0xFC -and $sig[3] -eq 0x00 -and $sig[4] -eq 0x00) {
                        $label = 'eFootball PES 2021 Steam 1.07.02 (PES2021.exe - signature verified)'
                    }
                    break
                }
            }
            $br.Close(); $fs.Close()
        } catch {}
        return @{ Edition = 'steam'; Exe = $pesExe; Label = $label }
    }
    return @{ Edition = 'fl27'; Exe = ''; Label = 'Unknown EXE (defaulting to FL27; pass -GameEdition steam for PES 2021)' }
}

function Is-LegacyLine([string]$line) {
    $t = $line.Trim()
    if ($t -match '^;\s*\[replaced by FL27 bundle\]') { return $true }
    if ($t -match '^;\s*\[MP disabled\b') { return $false } # preserve conflict-disabled third-party lines
    foreach ($lm in $LegacyModNames) {
        $esc = [regex]::Escape($lm)
        if ($t -match "^;?\s*lua\.module\s*=\s*`"(?:[^`"]*\\)?$esc`"(?:\s*;.*)?$") {
            return $true
        }
    }
    return $false
}

function Find-EditFiles {
    $found = New-Object System.Collections.Generic.List[string]
    $docs = [Environment]::GetFolderPath('MyDocuments')
    if (-not $docs) { return ,$found }
    $roots = @(
        (Join-Path $docs 'KONAMI\eFootball PES 2021 SEASON UPDATE'),
        (Join-Path $docs 'KONAMI\SP Football Life 2027'),
        (Join-Path $docs 'KONAMI\SP Football Life 2026'),
        (Join-Path $docs 'KONAMI')
    )
    foreach ($r in $roots) {
        if (-not (Test-Path $r)) { continue }
        $hits = Get-ChildItem -Path $r -Recurse -File -Filter 'EDIT*' -ErrorAction SilentlyContinue |
            Where-Object { $_.Name -notmatch '\.bak' -and $_.Length -gt 1000000 } |
            Sort-Object LastWriteTime -Descending
        foreach ($h in $hits) {
            if (-not $found.Contains($h.FullName)) { $found.Add($h.FullName) }
        }
    }
    return ,$found
}

function Test-Python3Candidate([string]$exe, [string[]]$prefixArgs) {
    if (-not $exe -or -not (Test-Path $exe)) { return $false }
    try {
        $probeArgs = @($prefixArgs) + @('-c', 'import sys; print(sys.version_info[0])')
        $out = & $exe @probeArgs 2>$null
        return ($LASTEXITCODE -eq 0 -and ($out -join '').Trim() -eq '3')
    } catch {
        return $false
    }
}

function Find-PythonExe {
    foreach ($cand in @('py', 'python', 'python3')) {
        $cmds = Get-Command $cand -All -ErrorAction SilentlyContinue
        foreach ($cmd in $cmds) {
            if ($cmd.Source -match '\\WindowsApps\\') { continue }
            $pArgs = if ($cand -eq 'py') { @('-3', '-B', '-X', 'utf8') } else { @('-B', '-X', 'utf8') }
            if (Test-Python3Candidate $cmd.Source $pArgs) {
                return @{ Exe = $cmd.Source; Args = $pArgs }
            }
        }
    }
    $uvRoot = Join-Path $env:APPDATA 'uv\python'
    if (Test-Path $uvRoot) {
        $pyExes = Get-ChildItem -Path $uvRoot -Recurse -File -Filter 'python.exe' -ErrorAction SilentlyContinue |
            Where-Object { $_.DirectoryName -notmatch '\\Scripts$' } |
            Sort-Object FullName -Descending
        foreach ($pyExe in $pyExes) {
            $pArgs = @('-B', '-X', 'utf8')
            if (Test-Python3Candidate $pyExe.FullName $pArgs) {
                return @{ Exe = $pyExe.FullName; Args = $pArgs }
            }
        }
    }
    return $null
}

function Get-ConflictMatch([string]$line) {
    $t = $line.Trim()
    if ($t -notmatch '^lua\.module\s*=\s*"([^"]+)"') { return $null }
    $mod = $Matches[1]
    $base = Split-Path -Leaf $mod
    # Never flag our own modules (current or legacy, with or without subfolder prefix)
    if ($mod -match '(?i)(?:^|\\)(?:Fox_|FoxEngine_|FoxLocomotion|FreeHeartEngine|FL27_|FHE_)') { return $null }
    if ($LegacyModNames -contains $base) { return $null }
    foreach ($cp in $ConflictPatterns) {
        if ($mod -match $cp.Pattern) {
            return @{ Module = $mod; Reason = $cp.Reason }
        }
    }
    return $null
}

Write-Host ""
Write-Host "==============================================================" -ForegroundColor Cyan
Write-Host "  Movement Project 2.0 - Universal Installer (FL27 & Steam)   " -ForegroundColor Green
Write-Host "==============================================================" -ForegroundColor Cyan
Write-Host ""

# QUESTION 1: SiderAddons folder
if (-not $SiderDir) {
    $allFound = Find-AllSiderDirs
    if ($allFound.Count -eq 1) {
        Write-Host "[1/4] Detected SiderAddons folder:" -ForegroundColor Cyan
        Write-Host "      $($allFound[0])"
        $ans = Read-Host "Press Enter to use this folder, or paste another SiderAddons path"
        $SiderDir = if ([string]::IsNullOrWhiteSpace($ans)) { $allFound[0] } else { $ans.Trim().Trim('"') }
    } elseif ($allFound.Count -gt 1) {
        Write-Host "[1/4] Multiple SiderAddons folders detected:" -ForegroundColor Cyan
        for ($i = 0; $i -lt $allFound.Count; $i++) {
            Write-Host "  [$($i+1)] $($allFound[$i])"
        }
        $ans = Read-Host "Enter number (1-$($allFound.Count)) or paste a full SiderAddons path"
        $idx = 0
        if ([int]::TryParse($ans, [ref]$idx) -and $idx -ge 1 -and $idx -le $allFound.Count) {
            $SiderDir = $allFound[$idx - 1]
        } else {
            $SiderDir = $ans.Trim().Trim('"')
        }
    } else {
        Write-Host "[1/4] Could not auto-detect your SiderAddons folder." -ForegroundColor Yellow
        $SiderDir = (Read-Host "Paste full path to your SiderAddons folder (the folder containing sider.ini)").Trim().Trim('"')
    }
}

$SiderDir = $SiderDir.TrimEnd('\','/')
$SiderIni = Join-Path $SiderDir 'sider.ini'
$DstModDir = Join-Path $SiderDir 'modules'
if (-not (Test-Path $SiderIni)) {
    throw "sider.ini not found at: $SiderIni"
}

$det = Detect-GameEdition $SiderDir
if ($GameEdition -eq 'auto') { $GameEdition = $det.Edition }
Write-Host ""
Write-Host "Game detected : $($det.Label)" -ForegroundColor Cyan
Write-Host "Install mode  : $($GameEdition.ToUpper())" -ForegroundColor Cyan
if ($DryRun) { Write-Host "MODE          : DRY RUN (no files will be modified)" -ForegroundColor Yellow }

# QUESTION 2: Heads-up on potential module conflicts
Write-Host ""
Write-Host "[2/4] Module Conflict Heads-Up:" -ForegroundColor Yellow
Write-Host "  - Fox_FreeHeart   -> conflicts with other AI / tactics / gameplay Lua mods"
Write-Host "  - Fox_Movement    -> conflicts with dribble / tackle / hitbox / carry mods"
Write-Host "  - Fox_BallPhysics -> conflicts with ball / passing / shooting physics mods"
Write-Host "  - Fox_Control     -> conflicts with cursor-switching Lua mods (CursorLab)"
Write-Host "  - OptimizedRealism / heavy ReShade -> may cause 150-250ms camera-switch spikes"
Write-Host "    (Safe to keep: stadiums, kits, scoreboards, audio, referee, balls, fonts, trophies)"

# Scan sider.ini for active potentially conflicting third-party lines
$iniRaw = [System.IO.File]::ReadAllText($SiderIni)
$lines = $iniRaw -split "`r?`n"
$foundConflicts = New-Object System.Collections.Generic.List[object]
foreach ($ln in $lines) {
    $m = Get-ConflictMatch $ln
    if ($m) { $foundConflicts.Add($m) }
}
if ($foundConflicts.Count -gt 0) {
    Write-Host ""
    Write-Host "  Found $($foundConflicts.Count) potentially conflicting active module(s) in your sider.ini:" -ForegroundColor Yellow
    foreach ($fc in $foundConflicts) {
        Write-Host "    * $($fc.Module)  ($($fc.Reason))" -ForegroundColor DarkYellow
    }
}

# QUESTION 3: Clean Movement Project setup vs manual
if ($ConflictMode -eq 'ask' -and -not $NonInteractive) {
    Write-Host ""
    Write-Host "[3/4] How would you like to handle conflicting mods?" -ForegroundColor Cyan
    Write-Host "  [1] Clean Movement Project setup (auto-comment conflicting mods; safe visuals kept)"
    Write-Host "  [2] I will disable conflicting mods manually (leave third-party lines untouched)"
    $ansC = Read-Host "Enter 1 or 2 [1]"
    $ConflictMode = if ($ansC -eq '2') { 'manual' } else { 'clean' }
} elseif ($ConflictMode -eq 'ask') {
    $ConflictMode = 'manual'
}

# QUESTION 4: Our EDIT file vs user's own patch
if ($EditMode -eq 'ask' -and -not $NonInteractive) {
    Write-Host ""
    Write-Host "[4/4] Are you using our EDIT file or your own patch / EDIT00000000?" -ForegroundColor Cyan
    Write-Host "  [1] Our EDIT file (use bundled teams.txt, presets.txt & PhysProfile profiles)"
    Write-Host "  [2] My own patch / custom EDIT00000000 (generate matching profiles & presets for my patch)"
    $ansE = Read-Host "Enter 1 or 2 [1]"
    $EditMode = if ($ansE -eq '2') { 'custom' } else { 'bundled' }
} elseif ($EditMode -eq 'ask') {
    $EditMode = if ($EditPath) { 'custom' } else { 'bundled' }
}

$customGenerated = $false
if ($EditMode -eq 'custom') {
    Write-Host ""
    Write-Host "  [!] Custom Patch Caveat:" -ForegroundColor Yellow
    Write-Host "      - Bundled teams.txt, presets.txt, and PhysProfile\teams.json match OUR EDIT file."
    Write-Host "      - Using your own patch (UML, Dream Patch, VirtuaRED, SmokePatch, etc.) changes"
    Write-Host "        team IDs, formations, and sliders, so we will generate fresh profiles & presets"
    Write-Host "        directly from YOUR EDIT00000000 (pure Python, no numpy required)."
    Write-Host "      - Note: EDIT00000000 does not store full CPK player names/stats, so team tactics,"
    Write-Host "        P1/P3 presets, and PhysProfile team styles are tailored to your patch, while"
    Write-Host "        player-level PhysProfile keeps archetype rules & curated defaults."
    Write-Host "      - Teams with identical P1/P3 or flat default sliders will be inferred; your live"
    Write-Host "        EDIT00000000 is NEVER overwritten automatically."
    Write-Host ""

    if (-not $EditPath -and -not $NonInteractive) {
        $editFound = Find-EditFiles
        if ($editFound.Count -eq 1) {
            Write-Host "  Detected EDIT file: $($editFound[0])" -ForegroundColor Cyan
            $eAns = Read-Host "  Press Enter to use this EDIT file, or paste another EDIT00000000 path"
            $EditPath = if ([string]::IsNullOrWhiteSpace($eAns)) { $editFound[0] } else { $eAns.Trim().Trim('"') }
        } elseif ($editFound.Count -gt 1) {
            Write-Host "  Multiple EDIT files detected:" -ForegroundColor Cyan
            for ($i = 0; $i -lt $editFound.Count; $i++) {
                Write-Host "    [$($i+1)] $($editFound[$i])"
            }
            $eAns = Read-Host "  Enter number (1-$($editFound.Count)) or paste full EDIT00000000 path"
            $eIdx = 0
            if ([int]::TryParse($eAns, [ref]$eIdx) -and $eIdx -ge 1 -and $eIdx -le $editFound.Count) {
                $EditPath = $editFound[$eIdx - 1]
            } else {
                $EditPath = $eAns.Trim().Trim('"')
            }
        } else {
            $EditPath = (Read-Host "  Paste full path to your patch's EDIT00000000 file (or leave blank to skip)").Trim().Trim('"')
        }
    }

    if ($EditPath -and -not (Test-Path $EditPath)) {
        throw "EDIT file not found at: $EditPath"
    }
}

# Determine module set for selected edition
if ($GameEdition -eq 'steam') {
    $SrcModDir = Join-Path $ScriptDir 'modules_steam'
    $InstallOrder = @($SteamModules)
    if (-not (Test-Path $SrcModDir)) {
        throw "Steam compatibility folder missing: $SrcModDir"
    }
    Write-Host ""
    Write-Host "Steam PES 2021 (1.07.02) Note:" -ForegroundColor Cyan
    Write-Host "  Installs the verified Christmas 1.1 steam10702-compatible module set."
    Write-Host "  Signature-guarded FL27-only submodules skip safely on Steam without crashing."
} else {
    $SrcModDir = Join-Path $ScriptDir 'modules_fl27'
    $InstallOrder = @($FL27Modules)
}

$lcpkFullSrc = Join-Path $ScriptDir 'livecpk\root'
$lcpkVanillaSrc = Join-Path $ScriptDir 'livecpk_vanilla\root'
if ($SkipLiveCPK) { $LiveCPKMode = 'skip' }
if ($LiveCPKMode -eq 'ask') {
    if (-not $NonInteractive -and ((Test-Path $lcpkFullSrc) -or (Test-Path $lcpkVanillaSrc))) {
        Write-Host ""
        Write-Host "Choose LiveCPK Animation Edition:" -ForegroundColor Cyan
        Write-Host "  [1] Full Movement Project animations (custom .mtar + CancelData + Parametricblendtable + dt18)"
        Write-Host "  [2] Vanilla animations (NO .mtar files; keeps CancelData + Parametricblendtable + dt18)"
        Write-Host "  [3] Skip LiveCPK"
        $cpkAns = Read-Host "Enter 1, 2, or 3 [1]"
        $LiveCPKMode = switch ($cpkAns) {
            '2' { 'vanilla' }
            '3' { 'skip' }
            default { 'full' }
        }
    } else {
        $LiveCPKMode = if (Test-Path $lcpkFullSrc) { 'full' } elseif (Test-Path $lcpkVanillaSrc) { 'vanilla' } else { 'skip' }
    }
}
$lcpkSrc = if ($LiveCPKMode -eq 'vanilla') { $lcpkVanillaSrc } elseif ($LiveCPKMode -eq 'full') { $lcpkFullSrc } else { '' }
$includeLiveCPK = ($LiveCPKMode -ne 'skip' -and $lcpkSrc -and (Test-Path $lcpkSrc))

# Copy modules & data
Write-Host ""
Write-Host "Installing ($($GameEdition.ToUpper()))..." -ForegroundColor Green
if (-not $DryRun) {
    New-Item -ItemType Directory -Force -Path $DstModDir | Out-Null
    foreach ($m in $InstallOrder) {
        $src = Join-Path $SrcModDir $m
        $dst = Join-Path $DstModDir $m
        if (-not (Test-Path $src)) { throw "Missing package file: $src" }
        Copy-Item $src $dst -Force
        $sh = (Get-FileHash $src -Algorithm SHA256).Hash
        $dh = (Get-FileHash $dst -Algorithm SHA256).Hash
        if ($sh -ne $dh) { throw "SHA-256 mismatch copying $m" }
        Write-Host "  [OK] $m"
    }
    foreach ($sub in @('FreeHeartEngine', 'PhysProfile')) {
        $srcSub = Join-Path $SrcModDir $sub
        if (Test-Path $srcSub) {
            $dstSub = Join-Path $DstModDir $sub
            New-Item -ItemType Directory -Force -Path $dstSub | Out-Null
            Copy-Item (Join-Path $srcSub '*') $dstSub -Recurse -Force
            Write-Host "  [OK] $sub\ data folder"
        }
    }
    if ($EditMode -eq 'custom' -and $EditPath) {
        $convScript = Join-Path $ScriptDir 'tools\FHE_Edit_Converter\convert_edit.py'
        $pyInfo = Find-PythonExe
        if (-not (Test-Path $convScript)) {
            Write-Host "  [WARN] Converter script missing at $convScript; bundled profiles kept." -ForegroundColor Yellow
        } elseif (-not $pyInfo) {
            Write-Host "  [WARN] Python 3 not found on PATH; bundled profiles kept." -ForegroundColor Yellow
            Write-Host "         Install Python 3 or run tools\FHE_Edit_Converter\Run_FHE_Edit_Converter.bat manually." -ForegroundColor Yellow
        } else {
            $convOut = Join-Path ([System.IO.Path]::GetTempPath()) ("mp20_edit_conv_" + (Get-Date -Format 'yyyyMMdd_HHmmss'))
            New-Item -ItemType Directory -Force -Path $convOut | Out-Null
            Write-Host "  [...] Generating patch-matched profiles & presets from $(Split-Path -Leaf $EditPath)..." -ForegroundColor Cyan
            $convArgs = @($pyInfo.Args) + @($convScript, '--edit', $EditPath, '--out-dir', $convOut, '--mode', $ConverterMode)
            & $pyInfo.Exe @convArgs
            if ($LASTEXITCODE -ne 0) {
                throw "FHE_Edit_Converter failed with exit code $LASTEXITCODE"
            }
            $fheDst = Join-Path $DstModDir 'FreeHeartEngine'
            if (Test-Path $fheDst) {
                foreach ($fn in @('teams.txt', 'presets.txt')) {
                    $genFile = Join-Path $convOut $fn
                    if (Test-Path $genFile) {
                        Copy-Item $genFile (Join-Path $fheDst $fn) -Force
                        Write-Host "  [OK] Installed patch-matched FreeHeartEngine\$fn" -ForegroundColor Green
                    }
                }
            }
            $ppDst = Join-Path $DstModDir 'PhysProfile'
            if (Test-Path $ppDst) {
                $genTeamsJson = Join-Path $convOut 'teams.json'
                if (Test-Path $genTeamsJson) {
                    Copy-Item $genTeamsJson (Join-Path $ppDst 'teams.json') -Force
                    Write-Host "  [OK] Installed patch-matched PhysProfile\teams.json" -ForegroundColor Green
                }
                $genTypes = Join-Path $convOut 'phys_player_archetypes.json'
                if (Test-Path $genTypes) {
                    Copy-Item $genTypes (Join-Path $ppDst 'phys_player_archetypes.json') -Force
                    Write-Host "  [OK] Installed patch-matched PhysProfile\phys_player_archetypes.json" -ForegroundColor Green
                }
            }
            $editName = Split-Path -Leaf $EditPath
            $genEdit = Join-Path $convOut $editName
            if (Test-Path $genEdit) {
                $genEditDir = Join-Path $fheDst 'generated_edit'
                New-Item -ItemType Directory -Force -Path $genEditDir | Out-Null
                Copy-Item $genEdit (Join-Path $genEditDir $editName) -Force
                Write-Host "  [OK] Saved guessed EDIT copy (original untouched): modules\FreeHeartEngine\generated_edit\$editName" -ForegroundColor Green
            }
            $genReport = Join-Path $convOut 'report.json'
            if (Test-Path $genReport) {
                Copy-Item $genReport (Join-Path $fheDst 'patch_conversion_report.json') -Force
            }
            Remove-Item $convOut -Recurse -Force -ErrorAction SilentlyContinue
            $customGenerated = $true
        }
    } elseif ($EditMode -eq 'custom') {
        Write-Host "  [WARN] No EDIT00000000 path provided; bundled profiles kept for now." -ForegroundColor Yellow
    }
    $koTeams = Join-Path $SrcModDir 'Fox_KickoffRoutine_teams.txt'
    if (Test-Path $koTeams) {
        Copy-Item $koTeams (Join-Path $DstModDir 'Fox_KickoffRoutine_teams.txt') -Force
        Write-Host "  [OK] Fox_KickoffRoutine_teams.txt"
    }
    if ($includeLiveCPK -and (Test-Path $lcpkSrc)) {
        $lcpkDst = Join-Path $SiderDir 'livecpk\root'
        New-Item -ItemType Directory -Force -Path $lcpkDst | Out-Null
        Copy-Item (Join-Path $lcpkSrc '*') $lcpkDst -Recurse -Force
        Write-Host "  [OK] livecpk\root\ ($LiveCPKMode edition)"
    }
} else {
    foreach ($m in $InstallOrder) { Write-Host "  [DRY] Would copy $m" }
    if ($EditMode -eq 'custom' -and $EditPath) {
        Write-Host "  [DRY] Would run FHE_Edit_Converter (--mode $ConverterMode) on $(Split-Path -Leaf $EditPath) and install teams.txt, presets.txt, PhysProfile\teams.json"
    }
}

# Clean sider.ini: strip old Movement Project / Fox legacy lines & blocks, optionally comment conflicts
$outLines = New-Object System.Collections.Generic.List[string]
$inBlock = $false
$removedLegacy = 0
$disabledConflicts = 0
$prevBlank = $false

foreach ($line in $lines) {
    if ($line -match '^\s*;\s*>>>\s*(?:FL27 Gameplay Overhaul|Movement Project[^>]*)\s*>>>') { $inBlock = $true; $removedLegacy++; continue }
    if ($line -match '^\s*;\s*<<<\s*(?:FL27 Gameplay Overhaul|Movement Project[^<]*)\s*<<<') { $inBlock = $false; continue }
    if ($inBlock) { $removedLegacy++; continue }

    if (Is-LegacyLine $line) {
        $removedLegacy++
        continue
    }

    if ($ConflictMode -eq 'clean') {
        $cm = Get-ConflictMatch $line
        if ($cm) {
            $outLines.Add("; [MP disabled - conflict] $line")
            $disabledConflicts++
            $prevBlank = $false
            continue
        }
    }

    # Collapse consecutive blank lines left after cleanup
    $isBlank = [string]::IsNullOrWhiteSpace($line)
    if ($isBlank -and $prevBlank) { continue }
    $prevBlank = $isBlank
    $outLines.Add($line)
}

while ($outLines.Count -gt 0 -and [string]::IsNullOrWhiteSpace($outLines[$outLines.Count - 1])) {
    $outLines.RemoveAt($outLines.Count - 1)
}

$outLines.Add("")
$outLines.Add("; >>> Movement Project 2.0 ($($GameEdition.ToUpper())) >>>")
$hasRootCpk = $false
foreach ($ol in $outLines) {
    if ($ol.Trim() -match '^cpk\.root\s*=\s*"\.\\livecpk\\root"\s*(?:;.*)?$') {
        $hasRootCpk = $true
        break
    }
}
if ($includeLiveCPK -and (Test-Path $lcpkSrc) -and -not $hasRootCpk) {
    $outLines.Add('cpk.root = ".\livecpk\root"')
}
foreach ($m in $InstallOrder) {
    $outLines.Add("lua.module = `"$m`"")
}
$outLines.Add("; <<< Movement Project 2.0 <<<")

$stamp = Get-Date -Format 'yyyyMMdd_HHmmss'
$backupIni = Join-Path $SiderDir "sider.ini.bak_mp20_$stamp"
if (-not $DryRun) {
    Copy-Item $SiderIni $backupIni -Force
    [System.IO.File]::WriteAllText($SiderIni, ($outLines -join "`r`n") + "`r`n", (New-Object System.Text.UTF8Encoding($false)))
    Write-Host "  [OK] Cleaned sider.ini (removed $removedLegacy old mod line(s), disabled $disabledConflicts conflict(s))"
    Write-Host "  [OK] Backup saved: $(Split-Path -Leaf $backupIni)"
} else {
    Write-Host "  [DRY] Would remove $removedLegacy old mod line(s), disable $disabledConflicts conflict(s), add $($InstallOrder.Count) lines."
}

Write-Host ""
Write-Host "=== Universal Next Steps ===" -ForegroundColor Cyan
if ($customGenerated) {
    Write-Host "  * Patch-matched teams.txt, presets.txt, and PhysProfile\teams.json are installed!" -ForegroundColor Green
    Write-Host "  * Optional: inspect modules\FreeHeartEngine\patch_conversion_report.json for guessed P1/P3 teams."
} else {
    Write-Host "  * FHE EDIT Converter (no numpy needed!) is in: $(Join-Path $ScriptDir 'tools\FHE_Edit_Converter')"
    Write-Host "    Drag & drop your EDIT00000000 onto Run_FHE_Edit_Converter.bat to generate"
    Write-Host "    teams.txt, presets.txt, guessed P1/P3 tactics, and PhysProfile presets."
}
Write-Host "  * Granular control: all 18 independent FL27 submodules are included in:"
Write-Host "      $(Join-Path $ScriptDir 'individualsubmodule')"
Write-Host "    See individualsubmodule\README_SUBMODULES.txt to mix & match individual mods"
Write-Host "    (comment out a parent Fox_*.lua in sider.ini before enabling its split submodules)."
Write-Host "  * Tip: keep the game in exclusive Fullscreen & hide Sider overlay (Space) while playing."
Write-Host "Installation complete!" -ForegroundColor Green
