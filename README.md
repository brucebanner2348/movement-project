# Movement Project — 1.0 Christmas Build

Sider Lua modules, LiveCPK animation/gameplay assets, save data, installer scripts, and tools for PES 2021 / SP Football Life 2027.

- **Release:** `MOVEMENTPROJECT1.0-ChristmasBuild`
- **Support & Match Recordings (Discord):** https://discord.gg/7J7ZEMQcJ — get help or submit optional `Fox_MatchRecorder.lua` CSV logs to help improve the AI.
- **Supported:** SP Football Life 2027 (`FL_2027.exe`) and Steam PES 2021 (`1.07.01` / `1.07.02`).
- **Planned:** PES 2017 and PES 2019 versions.
- ## YouTube Gameplay videos and mod updates: [Watch on YouTube](https://www.youtube.com/channel/UC4rm8b_NxoWLgds1Mt7EBFw)


> **Honest status note:** All 6 bundled modules and LiveCPK assets are **live verified in-game on FL27** with zero Lua errors and the TLSF `0x003FDAC6` / `0x003FE2CD` return-to-menu UAF crashes fixed. Steam PES 2021 offsets are statically verified (runtime testing pending); the 5 FL27-only submodules inside `CarryLab` / `PhysicsLab` are signature-guarded and skip safely on Steam.

## Modules (`SiderAddons/modules/` — 5 package modules + 1 optional standalone)

| Module | Contents | Steam 1.07.02 | Status |
|---|---|---|---|
| `FoxEngine_PrecisionUnlocker.lua` | Camera node lock & 60Hz command polling unthrottle | Dual-build | Live verified on FL27 |
| `Fox_FreeHeartBundle.lua` | `FreeHeartEngine_Organic` 3.7.3-test + `ParallelMark` 0.5.0-test *(TLSF UAF crash fixed, substitution-safe recovery, back-5/P2 wide marking)* + `DfLineCap` | Dual-build | Live verified on FL27 |
| `Fox_KickoffRoutine.lua` + `Fox_KickoffRoutine_teams.txt` | CPU-only corner-flag kickoff routine (`[Ins]`/`[Del]`/`[Home]`/`[End]`) | Dual-build | Live verified on FL27 |
| `Fox_CarryLab.lua` | `AnalogCarry` 0.4.1 (`[A]`/`[B]`/`[T]`) + `CPUCarryLab` 0.5.0 / AdaptiveCPU (`[K]`/`[J]`/`[L]`/`[F]`/`[G]`) + `DefenderGear` 0.1.0 (`[F7]`/`[F8]`) | DefenderGear dual; others sig-guarded | Live verified on FL27 |
| `Fox_PhysicsLab.lua` | `BallPhysics` 0.1.0 (`[U]`) + `PassLab` 0.1 (`[P]`) + `ShootLab` 0.1.0 (`[Y]`) + `CameraLab` 0.2.1 (`[V]`) | BallPhysics dual; others sig-guarded | Live verified on FL27 |
| `Fox_MatchRecorder.lua` *(separate optional download)* | Solo CSV match telemetry recorder — submit logs on [Discord](https://discord.gg/7J7ZEMQcJ) to help improve the AI | Dual-build | Live verified on FL27 |

## Additional Included Assets
- **`SiderAddons/livecpk/root/`:** `body_anime_file0..9.mtar` (201-clip missing PES17/18/19 semantic alias pack: 83 lossless raw-spliced PES17 + 118 native PES18/19), `AnimeTable`, `Mbinfo`, `constant_*.bin`, and manual cursor/target textures.
- **`save/EDIT00000000`:** Optional FL27 edit file (10.49 MB). **Back up your own save first.**
- **`SiderAddons/modules/FreeHeartEngine/`:** `presets.txt` and `teams.txt`.

## Quick Install / Uninstall
1. Download and extract **`MOVEMENTPROJECT1.0-ChristmasBuild.zip`** from the GitHub Releases page (or clone this repo).
2. Double-click **`Install-Mod.bat`** — auto-detects `SiderAddons`, backs up `sider.ini`, copies all 5 package modules + `FreeHeartEngine/` + `Fox_KickoffRoutine_teams.txt` + `livecpk/root/` (use `-SkipLiveCPK` to keep your own), verifies SHA-256, and replaces legacy module entries.
3. *(Optional)* Back up your existing save and copy `save/EDIT00000000` to `Documents\SPGAME\Football Life\2027\save\`.
4. To remove cleanly, double-click **`Uninstall-Mod.bat`**.

## Key Fixes in 1.0 Christmas Build
- **Fixed return-to-menu TLSF UAF crashes (`0x003FDAC6` / `0x003FE2CD`):** Added live `MatchManager` + `ball_vt` validation in `ParallelMark`'s `release()` and `markSide()`, switched `P.set_teams`, `P.display_frame` error path, and match-object change (`mi ~= S.mi or m ~= S.m`) to no-write `forgetMarks()`.
- **Sider 7.3.3 sandbox-safe module bundling:** Merged 13 Lua files into 6 using isolated closures, `_safe_call()` (no load-time `pcall` crash), and direct `ctx.register` swap (no `setmetatable` dependency, preserves cross-module `ctx` fields).
- **Dynamic image-base resolution:** Removed hardcoded `0x140000000` assumptions in favor of `_fl27_dyn_base()` (`GetModuleHandleA(nil)`).
- **Verified PES17/18/19 → FL27 animations:** `14B` `0x7FFE` quiet-NaN placeholder fix + lossless `SplicePes17ToPes21` raw-channel splicing (`0` structural errors across all `4,389` MTAR entries).

## Documentation & Tools
- `docs/FHE_3.5_Technical_Breakdown.html` / `.pdf`
- `docs/technical_documentation.md` / `.txt`
- `tools/FHE_Edit_Tactics_Sync/` — Python GUI + CLI to sync real-world tactics into `EDIT00000000`
