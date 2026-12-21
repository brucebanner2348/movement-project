# Movement Project

Sider Lua modules, tools, and technical docs for PES / SP Football Life gameplay and movement modding.

- **Currently supported:** SP Football Life 2027 (`FL_2027.exe`) and Steam PES 2021 (`1.07.01` / `1.07.02`).
- **Planned:** PES 2017 and PES 2019 versions.

> **Honest status note:** All Steam PES 2021 offsets are statically verified against `PES2021.exe` — Steam runtime testing has not yet been performed. Experimental modules are marked `-test`.

## Modules (`SiderAddons/modules/`)

| Module | Version | Scope | Status |
|---|---|---|---|
| `FreeHeartEngine_Organic.lua` | `3.7.1-test` (`111F52E6ECFB`) | CPU mentality (`M0–M4`), preset switching (`P1 ↔ P3`), 8 dynamic `CpuLevel` rows, Legend AI fixes, `ThinkUnitShoot` (6/6 exact stock operands), duel neutralizer, 4 forward-pass thresholds, coach-both opt-in (`[C]`), transient-skip lease hold, symmetric loose-ball hold (`<90t`), `108t` dwell, `agg_press` `gap ≤ 0` gate, Adaptive `216t` hold | Live verified on FL27 (`match-00003.csv`: 29/29 targets & 16/16 presets confirmed, 0 held losses, 0 same-target reissues, 0 short targets); Steam static only |
| `FL27_AnalogCarry.lua` | `0.3.2` (`BA14B37E88E0`) | 3-site carry/prediction/reception module (XInput 0, `0x7B39DB` / `0x7B4B72` / `0x84EAE0`) + integrated `0x1AEEE05` blend-curve hook (**cubic** on 5 dribble/movement callers, **quintic** elsewhere; live **`[B]`** toggle, **`[A]`** carry toggle). Confirmed working better with LiveCPK tweaks | Live verified on FL27 (`blend C:28455 Q:1574`, zero errors) |
| `FL27_MatchRecorder.lua` | `1.0` (`3A1E68C17147`) | Read-only CSV match telemetry recorder (`ReadProcessMemory`, stride 6 + tactical transitions, optional FHE 3.7+ target slot reader) | Live verified on FL27 (`match-00001..00003.csv`, 0 missing XY) |
| `FoxEngine_PrecisionUnlocker.lua` | v2.2 (`59CE7ED964FD`) | Camera node lock & command polling unthrottle (66 old display-only float format patches removed) | Live verified on FL27 |
| `FL27_DfLineCap.lua` | v0.3-test (`893006A094A0`) | Dual-hook halfway-line clamp adjustment (`0.0m` + `2.0m`). `[F10]` cycle delta, `[F11]` hook/stock rollback | Hooked on FL27; Steam static only |
| `FL27_KickoffRoutine.lua` + `FL27_KickoffRoutine_teams.txt` | v0.3-test (`54D536189470`) | Optional CPU-only corner-flag kickoff routine (5 default teams: PSG, Lyon, France, Morocco, USA). `[Ins]` on/off, `[Del]` rollback, `[Home]` reload, `[End]` power | v0.1 fired live on FL27; v0.3 Steam static only |
| `FL27_ParallelMark.lua` | `0.2` (`E024ADE72021`) | Bounded defending-only parallel marking & wide-cover prototype | Disabled in live `sider.ini` — needs work later |
| `FoxLocomotion_Fluidity.lua` + `fox_locomotion.txt` | v2.0 (parked) | Legacy standalone float patches + blend hook (`ps2_anim_select=0` in live txt) | Parked / commented out in live `sider.ini` (cubic+quintic blend moved into `FL27_AnalogCarry.lua 0.3.2`) |

## LiveCPK Animation Mod (`SiderAddons/livecpk/root/`)
16 animation files (`29.78 MB` total): 10 body MTARs (`FoxAnim/Body/body_anime_file0..9.mtar`), `AnimeTable/bin/`, and `Mbinfo/bin/`. Enable in `sider.ini` with `cpk.root = ".\livecpk\root"`.

Current SHA-256 prefixes (supersede the older 19 Dec hashes in `docs/technical_documentation.md`):
- `Animation.bin`: `BBE78A3F80B4` · `CancelData.bin`: `8C5587D0522E` · `DemoConnectData.bin`: `0B70EA25ECCD`
- `Animetable.bin`: `0B3F9036A052` · `Parametricblendtable.bin`: `2EE7CA917FD3` · `Slidedribble.bin`: `024994AC91BF`

## Tools (`tools/FHE_Edit_Tactics_Sync/`)
Python source (GUI + CLI) to sync real-world tactics into any PES 2021 / FL `EDIT00000000` using the public ESPN Soccer API and export matching `teams.txt` / `presets.txt`.
- Third-party binaries (`decrypter21.exe`, `FL_key.bin`) and save files (`EDIT00000000`) are intentionally excluded from this repository. Supply your own `tools/decrypter21.exe` (and `FL_key.bin` for Football Life) to run locally.

## Documentation (`docs/`)
- `FL27_Engine_Technical_Reference.html` — pure game-side `FL_2027.exe` engine & data reference (RVAs, runtime structs, ball/trap/AI/dribble pipelines, PES 2019 parity; no mod internals)
- `FHE_3.5_Technical_Breakdown.html` / `.pdf` — *archived 19 Dec FHE 3.5 snapshot* (SVG architecture diagram, searchable RVA/vtable table, formulas, open audit findings)
- `technical_documentation.md` / `.txt` — *archived 19 Dec FHE 3.5 snapshot* (hashes predate current `3.7.1`, `Analog Carry 0.3.2`, and uploaded LiveCPK files)

## Excluded From Git
- `save/EDIT00000000`, `FL_key.bin`, `decrypter21.exe`, `.bak-*`, build caches, and compiled `.exe`/`.zip` files.

## Known Open Items
- 3 telemetry vtable checks in `FreeHeartEngine_Organic.lua` (`H.observe` / `H.fluid`, lines 2265 / 2386 / 2387) are still hardcoded to FL27 RVAs (`0x259B150`, `0x259AFB0`, `0x259D590`).
- Per-player stamina offset (`STAMINA_OFF`) in `FL27_ParallelMark.lua` is still `nil` pending a live read-only match probe.
- Do not run Bjama82's `FL27_Dynamic_Tactics.lua` / `FL27_Dynamic_Mentality.lua` alongside FHE `3.5+` / `3.7.1` (same offsets).
