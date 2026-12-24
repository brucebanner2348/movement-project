# Movement Project

Sider Lua modules, tools, and technical docs for PES / SP Football Life gameplay, AI, ball physics, camera, and movement modding.

- **Currently supported:** SP Football Life 2027 (`FL_2027.exe`) and Steam PES 2021 (`1.07.01` / `1.07.02`).
- **Planned:** PES 2017 and PES 2019 versions.
- ## YouTube Gameplay videos and mod updates: [Watch on YouTube](https://www.youtube.com/channel/UC4rm8b_NxoWLgds1Mt7EBFw)


> **Honest status note:** All Steam PES 2021 offsets are statically verified against `PES2021.exe` — Steam runtime testing has not yet been performed. Experimental modules are marked `-test`.

## Module Guide (HTML & PDF)
- [`docs/Movement_Project_Module_Guide.html`](docs/Movement_Project_Module_Guide.html) — full visual guide explaining what every module does, how it works, hotkeys, load order, and known issues.
- [`docs/Movement_Project_Module_Guide.pdf`](docs/Movement_Project_Module_Guide.pdf) — printable PDF edition of the module guide.

## Modules (`SiderAddons/modules/`)

Active modules in live `sider.ini` are listed first, followed by optional/parked modules. All `FL27_*.lua` module names were renamed to `Fox_*.lua` as of 24 Dec 2026.

| Module | Version | SHA-256 (12) | Default / Hotkeys | Status |
|---|---|---|---|---|
| `FoxEngine_PrecisionUnlocker.lua` | `2.2` | `59CE7ED964FD` | Camera 60 Hz node lock & 2 command-polling unthrottle branches (no hotkeys) | Active in `sider.ini` |
| `FreeHeartEngine_Organic.lua` | `3.7.3-test` | `639CB3D33AAE` | `[2]` audit · `[3]` CpuLevel · `[4]` dynamics · `[5]` P3 test · `[6]` preset · `[8]` mentality · `[9]` panel · `[0]` duel · `[R]` receiver checks · includes `context_reset` teardown fix | Active in `sider.ini` |
| `Fox_AdaptiveCPU.lua` | `0.1.0` | `7A76772DE4BE` | `[F]` Adaptive CPU ON/OFF · `[G]` desperate tackle ON/OFF (outside box only); publishes `ctx.fox_adapt` | Active in `sider.ini` *(known `uz` nil bug on line 412)* |
| `Fox_DfLineCap.lua` | `0.4-test` | `21B7EFB5D2A8` | `[F10]` cycle cap · `[F11]` native; guarded `CalcDfTargetLineX` caps | Active in `sider.ini` |
| `Fox_KickoffRoutine.lua` + `Fox_KickoffRoutine_teams.txt` | `0.3.3-test` | `B607E7173B74` | `[Ins]` ON/OFF · `[Del]` rollback · `[Home]` reload · `[End]` power; CPU-only corner-flag kickoff routine with guarded `restore_press_marks` | Active in `sider.ini` |
| `Fox_ParallelMark_0.5.0-test.lua` | `0.2.0-test` (FL27 `0.4.0` path) | `27FC34FA32FC` | `[PgUp]` ON/OFF · `[PgDn]` hook/unhook · `[G]` pass guard | Active in `sider.ini` |
| `Fox_DefenderGear.lua` | `0.1.0` | `9FEBCCAB4BED` | Sequential off-ball defender gear governor (`1→2→3→4→3→2→1`) | Active in `sider.ini` |
| `Fox_AnalogCarry.lua` | `0.4.1` | `1C58503B7051` | XInput 0 · `[A]` carry ON/OFF · `[B]` Blend (`OFF` / `HYBRID` / **`CLASSIC` default**) · `[T]` first-touch reception input | Active in `sider.ini` |
| `Fox_CPUCarryLab.lua` | `0.4.1` | `9E08EAF0DCA7` | `[K]` carry mode · `[J]` HoldScan (`ctx.fox_adapt` aware) · `[L]` cycles `ST+SG` / `ST` / `OFF` | Active in `sider.ini` |
| `Fox_PassLab.lua` | `0.1` | `976AE28201D4` | `[P]` cycles ground pass comparison (`Both`, `Native`, `Aim`, `Power`) | Active in `sider.ini` |
| `Fox_BallPhysics.lua` | `0.1.0` | `CD6FAAACDBBD` | `[U]` cycles `FULL` (Aero+Roll) / `AERO` / `OFF` (Stock) | Active in `sider.ini` |
| `Fox_ShootLab.lua` | `0.1.0` | `1F0B6340BFA4` | `[Y]` ON/OFF (convex finishing skill-gap curve, 9°–40° launch envelope, `0.55×` post/bar safety margin) | Active in `sider.ini` |
| `Fox_CameraLab.lua` | `0.2.1` | `F2CC6AA10845` | `[V]` cycles `TV-PRO` / `TV-WIDE` / `CRISP` / `STOCK`; `bc_fov` rebased to `0x8A5B08` (fixes Stadium camera crash at `0x8A5B1A`) | Active in `sider.ini` |
| `Fox_MatchRecorder.lua` | `1.2` | `DC2908B05D08` | Read-only CSV match telemetry recorder (zero game writes, stride 6 / stoppage stride 2) | Active in `sider.ini` |
| `Fox_PassGuide.lua` | `0.1` | `23ADEE67D4A4` | `[G]` render gate (`0x20CB491`) · `[H]` Pad 0 directional guide flag | Commented out (optional prototype) |
| `FoxLocomotion_Fluidity.lua` + `fox_locomotion.txt` | `2.0` | `CD434799CBF2` | Legacy standalone float/blend module (blend moved into `Fox_AnalogCarry.lua`) | Commented out (parked) |

## Key 24 Dec 2026 Fixes & Changes
- **`FreeHeartEngine_Organic.lua` (`3.7.3-test`)**: Registered `context_reset`, guarded `H.put`/`H.publish35`/`H.applyPlayRows` with `in_active_match` and `1 <= match_period < 3`, added `no_write` teardown (`clear_match_session_state(true)`), and published `ctx.fox_cpu_info` / consumed `ctx.fox_adapt`. Note: version string remains `3.7.3-test`; verify `Registered for "context_reset" event` in `sider.log`.
- **`Fox_CameraLab.lua` (`0.2.1`)**: Fixed `0xc0000005` crash at `FL_2027.exe+0x8A5B1A` when selecting Stadium (or any non-Broadcast) camera by rebasing `bc_fov` from `0x8A5B0D` (17B) to `0x8A5B08` (18B), preserving the `jne 0x8A5B1A` branch target.
- **`Fox_AnalogCarry.lua` (`0.4.1`)**: Changed default Blend mode from `HYBRID` (`1`) to **`CLASSIC` (`2`)** and synced `blend_data+12` on init.

## LiveCPK Animation Mod (`SiderAddons/livecpk/root/`)
16 animation files (`29.78 MB` total): 10 body MTARs (`FoxAnim/Body/body_anime_file0..9.mtar`), `AnimeTable/bin/`, and `Mbinfo/bin/`. Enable in `sider.ini` with `cpk.root = ".\livecpk\root"`.

## Tools (`tools/`)
- `tools/FHE_Edit_Tactics_Sync/` — Python GUI + CLI to sync real-world tactics into `EDIT00000000` via ESPN Soccer API and export `teams.txt` / `presets.txt` (supply your own `decrypter21.exe` and `FL_key.bin`).
- `tools/PassLab/`, `tools/Receiver373/`, `tools/Shape38/` — reference assembly, notes, and offline test harnesses for PassLab, FHE 3.7.3 receiver checks, and ParallelMark.

## Documentation (`docs/`)
- `Movement_Project_Module_Guide.html` / `.pdf` — complete current guide to every module, hotkey, architecture, and known issue (24 Dec 2026)
- `FL27_Engine_Technical_Reference.html` — pure game-side `FL_2027.exe` engine & data reference
- `FHE_3.5_Technical_Breakdown.html` / `.pdf` — *archived 19 Dec FHE 3.5 snapshot*
- `technical_documentation.md` / `.txt` — *archived 19 Dec FHE 3.5 snapshot*

## Known Open Items
- `Fox_AdaptiveCPU.lua` line 412 (`local ux, uz = pm and vec(pm + 0x55C)`) truncates `vec()`'s multiple return values to one value, causing `uz` nil errors in `sider.log` when the user owns the ball.
- `[G]` keybind collision if `Fox_PassGuide.lua` is enabled alongside `Fox_AdaptiveCPU.lua` or `Fox_ParallelMark_0.5.0-test.lua`.
- Do not run Bjama82's `FL27_Dynamic_Tactics.lua` / `FL27_Dynamic_Mentality.lua` alongside FHE `3.5+` (same offsets).
- `FreeHeartEngine_Organic.lua` still has 3 FL27-specific telemetry vtable checks in `H.observe`/`H.fluid` for Steam runtime testing.
