# Changelog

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
