# Movement Project

Sider Lua modules, tools, and technical docs for PES / SP Football Life gameplay and movement modding.

- **Currently supported:** SP Football Life 2027 (`FL_2027.exe`) and Steam PES 2021 (`1.07.01` / `1.07.02`).
- **Planned:** PES 2017 and PES 2019 versions.

> **Honest status note:** All Steam PES 2021 offsets are statically verified against `PES2021.exe` — Steam runtime testing has not yet been performed. Experimental modules are marked `-test`.

## Modules (`SiderAddons/modules/`)

| Module | Version | Scope | Status |
|---|---|---|---|
| `FreeHeartEngine_Organic.lua` | `3.5 FL27+Steam` | CPU mentality (`M0–M4`), preset switching (`P1 ↔ P3`), 8 dynamic `CpuLevel` rows, Legend AI fixes, `ShotAngleFreedom` (6/6), duel neutralizer, 4 forward-pass thresholds | Live verified on FL27 (`edit_mode="paired"` default; `"universal"` optional); Steam static only |
| `FoxLocomotion_Fluidity.lua` + `fox_locomotion.txt` | v2.0 Universal | Isolated float patches (51/51 sites on FL27); `pass_unclamp=0` (`0x4F7C15` restored), `T4`/`P1` restored to vanilla, 4 sibling sites added | Live verified on FL27 |
| `FoxEngine_PrecisionUnlocker.lua` | v2.2 | Camera node lock & command polling unthrottle (66 old display-only float format patches removed) | Live verified on FL27 |
| `FL27_DfLineCap.lua` | v0.3-test | Dual-hook halfway-line clamp adjustment (`0.0m` + `2.0m`). `[F10]` cycle delta, `[F11]` hook/stock rollback | Hooked on FL27; Steam static only |
| `FL27_KickoffRoutine.lua` + `FL27_KickoffRoutine_teams.txt` | v0.3-test | Optional CPU-only corner-flag kickoff routine (5 default teams: PSG, Lyon, France, Morocco, USA). `[Ins]` on/off, `[Del]` rollback, `[Home]` reload, `[End]` power | v0.1 fired live on FL27; v0.3 Steam static only |
| `FL27_ParallelMark.lua` | v0.1.1-test | Experimental urgency-weighted parallel man-marking via `ActionBasePosition` (`0x9575F9` / `0x957749`) with goal-side cover guard. `[PgUp]` on/off, `[PgDn]` rollback | REX.X crash bug fixed & Capstone-audited; pending live re-test |

## Tools (`tools/FHE_Edit_Tactics_Sync/`)
Python source (GUI + CLI) to sync real-world tactics into any PES 2021 / FL `EDIT00000000` using the public ESPN Soccer API and export matching `teams.txt` / `presets.txt`.
- Third-party binaries (`decrypter21.exe`, `FL_key.bin`) and save files (`EDIT00000000`) are intentionally excluded from this repository. Supply your own `tools/decrypter21.exe` (and `FL_key.bin` for Football Life) to run locally.

## Documentation (`docs/`)
- `FL27_Engine_Technical_Reference.html` — pure game-side `FL_2027.exe` engine & data reference (RVAs, runtime structs, ball/trap/AI/dribble pipelines, PES 2019 parity; no mod internals)
- `FHE_3.5_Technical_Breakdown.html` — interactive technical reference (SVG architecture diagram, searchable RVA/vtable table, formulas, open audit findings)
- `FHE_3.5_Technical_Breakdown.pdf` — print-styled A4 PDF export
- `technical_documentation.md` / `.txt` — full manifest, SHA-256 hashes, and plain-text OP notes

## Excluded From Git
- `save/EDIT00000000`, `FL_key.bin`, `decrypter21.exe`, LiveCPK `Animation.bin` / `CancelData.bin`, `.bak-*`, build caches, and compiled `.exe`/`.zip` files.

## Known Open Items
- 3 telemetry vtable checks in `FreeHeartEngine_Organic.lua` (`H.observe` / `H.fluid`, lines 2265 / 2386 / 2387) are still hardcoded to FL27 RVAs (`0x259B150`, `0x259AFB0`, `0x259D590`).
- Per-player stamina offset (`STAMINA_OFF`) in `FL27_ParallelMark.lua` is still `nil` pending a live read-only match probe.
- Do not run Bjama82's `FL27_Dynamic_Tactics.lua` / `FL27_Dynamic_Mentality.lua` alongside FHE 3.5 (same offsets).
