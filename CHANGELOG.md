# Changelog

## Movement Project 2.0 (2026-12-30)

### Highlights & Performance Overhaul
- **Eliminated Fox gameplay microstutters:** Replaced per-call `ffi.cast` / boxed `int64_t` allocations with prebound zero-GC FFI views and safe `pcall(jit.off, fn, true)` across `ParallelMark`, `FreeHeartEngine_Organic`, `SetplayPos`, `AnalogCarry`, `CPUCarryLab`, and `DefenderGear` (`FHE.PM` spikes >2.5 ms dropped from `22–62` down to `0` per 600 frames; `FHE.Org` to `0`).
- **Clean runtime build:** Removed all temporary QPC/profiling instrumentation (`_qpc`, `qnow`, `_pp`, `collectgarbage` tuning, and `jit.attach` calls) and fixed Sider sandbox `pcall=nil` edge cases.
- **Consolidated FL27 architecture:** Shipped 5 clean core modules (`Fox_Core.lua`, `Fox_FreeHeart.lua`, `Fox_Movement.lua`, `Fox_BallPhysics.lua`, `Fox_Control.lua`) with Match 117 Team Spirit sync in `Fox_FreeHeart.lua`.
- **Module cleanup:**
  - Removed `FoxEngine_PrecisionUnlocker` from `Fox_Core.lua` (preserving `Fox_PhysProfile` and `ctx._fox_fseq` ticking).
  - Removed `Fox_CameraLab.lua` from release (moved to `testing/`).
- **18 independent submodules (`individualsubmodule/`):** Extracted all 18 standalone FL27 `.lua` submodules from the latest Match 117 / zero-GC consolidated builds for granular mix-and-match control (compile-verified `18/18`).

### Universal Installer & Compatibility
- **Universal path handling:** Zero hardcoded paths; auto-discovers `SiderAddons` across all drives and supports manual paths.
- **Auto-detects FL27 vs Steam PES 2021 (`1.07.02`):** Checks `PES2021.exe` PE signature at RVA `0x7A5700` and deploys the verified Christmas 1.1 `steam10702` compatibility set (`modules_steam/`) automatically on Steam.
- **Clean `sider.ini` management:** Strips old legacy Movement Project / Fox lines and block headers (`FL27 Gameplay Overhaul` / `Movement Project`) with UTF-8 no BOM, flags conflicting third-party mods, and offers Clean Setup vs Manual disabling.
- **Conflict filter fix:** Never flags any current or legacy Movement Project module (including `FoxLocomotion*`, `FHE_*`, or subfolder-prefixed paths); removed the broadcast/camera mod warning.
- **Custom-patch onboarding:** Asks whether you use our EDIT file or your own patch; displays the custom-patch caveat and runs the converter to install patch-matched `teams.txt`, `presets.txt`, and `PhysProfile\teams.json` (schema v2.0) without modifying your live `EDIT00000000`.
- **WindowsApps Python stub fix:** `Find-PythonExe` skips Microsoft Store `python.exe` aliases (exit `9009`) and probe-executes Python 3 candidates cleanly.
- **LiveCPK edition choice:** Installer offers **Full** (custom `.mtar` + `CancelData.bin` + `Parametricblendtable.bin` + `dt18`), **Vanilla Animations** (**no `.mtar` files**, keeps `CancelData.bin`, `Parametricblendtable.bin`, and `dt18`), or **Skip LiveCPK**, and ensures `cpk.root = ".\livecpk\root"` is enabled without duplicates.

### Pure-Python `FHE_Edit_Converter` (Zero `numpy`)
- **Removed `numpy` dependency completely:** Implemented bit-exact pure-Python stdlib MT19937 (`edit_io.py`), verified identical on live `EDIT00000000` (`10,997,575` B).
- **Tactics & profile inference:** Automatically guesses distinct P1 & attacking P3 tactics/sliders when cloned or flat defaults, infers `PhysProfile` team conditioning styles (outputting both `phys_team_profiles.json` v1.1 and drop-in `teams.json` v2.0), and classifies player archetypes via `build_player_type_table()` / optional `--players-json` (preserving explicit existing archetypes).

### LiveCPK & `dt18` Constant Upgrades (vs 1.1)
- **`constant_match.bin` (11 changes):** Lower `Air Resist Normal` (`1.00 → 0.90`), raised `Drag Speed Max/Min` (`78/52 → 97/57`), smoother `Grounder Friction Rate` (`0.9845 → 0.9875`), lower `Stop Speed` (`0.35 → 0.22`), stronger `Top Spin Down Dec Rate` (`0.92 → 1.04`), extended kick/shoot angle change offer timers (`0.333 → 1.000`).
- **`constant_player.bin` (78 changes):** Sharper `shoot.o` power/speed tiers & faster `Gauge Max` (`27.5 → 23.5`, `28.0 → 23.0`), ~28–30% quicker `trap.o` reaction times (`0.40 → 0.29`, `0.30 → 0.21`) with higher burst/dash-of-run, crisper `grounderpass.o` & tighter `throughpass.o` angles (`Angle Rate Max/Min` `120/85 → 90/55`, `Pass Frame Margin` `0.12 → 0.06`), wider `tackle.o` press angles, higher `dribble.o` dash angle limit (`45 → 58`), tighter `matchup.o` press distance (`3.0 → 2.6`), softer `contact.o` mid thresholds, shorter `avoid.o` `Goal Kick Time 2` (`4.0 → 0.5`).
- **`constant_team.bin` (5 changes):** Wider `Adjust DF Line Width Goal Kick` (`2.0 → 5.5`), extended `defence.o` `Match Up Ball Future Frame` (`30 → 38`), `Match Up DF X Limit` (`9.5 → 12.5`), `Match Up Z Limit` (`5.5 → 9.5`), and `Prediction Frame` (`30 → 40`).
- **`CancelData.bin`:** Updated follow-through & contact-safe lenient-feint cancel edits (included in **both** Full and Vanilla Animation LiveCPK editions).
- **`Parametricblendtable.bin`:** Preserved identically in **both** Full and Vanilla Animation LiveCPK editions.

### Documentation
- Rewrote `README.md` with plain-English features first.
- Added `GUIDE.md` detailing every module, what to expect on the pitch, and new ways of playing.

---

## 2026-12-24: moved dt18 constants to Sider LiveCPK
- Extracted all 9 `constant_*.bin` files (69,562 B, 227 objects, verified WESYS payloads) from live `dt18_all.cpk` (`714FC243...`) into `SiderAddons/livecpk/root/common/match/constant/` so Sider overrides them without modifying `Data/dt18_all.cpk`.
- Updated `docs/installation.md` with LiveCPK and `Fox_DefenderGear.lua` entries.

## 2026-12-24: renamed module prefix `FL27_` → `Fox_`
- Renamed all active prefixed modules & config (`FL27_*` → `Fox_*`) to avoid filename collisions with other FL27 mods: `Fox_AnalogCarry.lua`, `Fox_CPUCarryLab.lua`, `Fox_DefenderGear.lua`, `Fox_DfLineCap.lua`, `Fox_KickoffRoutine.lua`, `Fox_KickoffRoutine_teams.txt`, `Fox_MatchRecorder.lua`, `Fox_ParallelMark_0.5.0-test.lua`, `Fox_PassLab.lua`.
- Updated `sider.ini`, `FL27_KickoffRoutine`'s teams-file lookup (`Fox_KickoffRoutine_teams.txt`), Sider context keys (`_fox_*_handlers`), log prefixes (`[Fox-*]`), `tools/sync/manifest.json`, and active docs.

## 2026-12-24: defender gear, cover-shadow pressing, Steam 1.07.02 dual-build, mentality fluid fix, CPU HoldScan
- Added `FL27_DefenderGear.lua` 0.1.0 (disjoint post-cookie hook at `0x957608` / Steam `0x957CA8`, strict 1→2→3→4→3→2→1 step transitions, `F7` preset, `F8` toggle; fixed `pz=nil` multi-return `and` bug).
- `FreeHeartEngine_Organic.lua`: auto-switches to `universal` mode on non-FL27 builds with verified Steam 1.07.02 `install35`/receiver hooks; `H.fluid()` retains last live mentality across loose balls/flips (incl. `1↔2`, no 90t timeout) and holds `base` in midfield (`f.zone == 0`) instead of hardcoded neutral `M2`.
- `FL27_ParallelMark_0.5.0-test.lua`: added anti-stacking `coverShadow()` supporting-defender pressing, Steam 1.07.02 dual-EXE support (`0x957C99` / cookie `0x15A4410`), gated `poll_dt18_pm` to FL27.
- `FL27_CPUCarryLab.lua` 0.1.1 → 0.2.0: integrated disjoint `HoldScan` hook at `0x2130D12` (`J` toggle, default ON) converting unpressed slow/jog circling (`ebx=3/4`) to native stop/hold (`ebx=2` → `0x2119E90`).
- `FL27_MatchRecorder.lua`: updated to v1.2 with Steam 1.07.02 dual-EXE support.
- Fixed `_G.pcall or` shadowing across active modules (`FreeHeartEngine_Organic`, `FL27_ParallelMark_0.5.0-test`, `FL27_DefenderGear`, `FL27_MatchRecorder`, `FL27_DfLineCap`, `FL27_KickoffRoutine`, `FL27_AnalogCarry`, `FL27_CPUCarryLab`).
- Disabled unguarded `poll_dt18*()` raw memory reads in `FL27_AnalogCarry.lua`, `FL27_PassLab.lua`, and `FL27_DfLineCap.lua` to prevent `sider.dll+0x2FF8` team-selection crashes.
- Added sanitized `docs/FL27_Technical_Reference.pdf` and updated `tools/sync/manifest.json`.

## 2026-12-23: live install synchronisation
- Added `FL27_ParallelMark_0.5.0-test.lua` (experimental), `FL27_CPUCarryLab.lua` 0.1.1, `FL27_PassLab.lua` 0.1.
- FHE 3.7-test header (logs said 3.7.1) to 3.7.3-test: FL27 CPU receiver screen (4 hooks, `R`), early-match score response; `presets.txt` updated.
- DfLineCap 0.3.1-test to 0.4-test: FL27 starts at +8 m.
- KickoffRoutine 0.3.2-test to 0.3.3-test: guarded reads, kickoff-shape check, fixture reset handling.
- AnalogCarry 0.3.2 to 0.3.3: `T` toggles first-touch reception.
- MatchRecorder 1.0 to 1.1: samples stoppages; adds `play_state`, `sample_frame` columns.
- Added `tools/sync/`, module reference, installation guide, validation report.
- `FL27_ParallelMark.lua` 0.2 retained, inactive.
