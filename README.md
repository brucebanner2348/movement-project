# Movement Project

Sider Lua modules, tools, and technical docs for PES / SP Football Life gameplay and movement modding.

- **Currently supported:** SP Football Life 2027 (`FL_2027.exe`) and Steam PES 2021 (`1.07.01` / `1.07.02`).
- **Planned:** PES 2017 and PES 2019 versions.
- ## YouTube Gameplay videos and mod updates: [Watch on YouTube](https://www.youtube.com/channel/UC4rm8b_NxoWLgds1Mt7EBFw)


> **Honest status note:** All Steam PES 2021 offsets are statically verified against `PES2021.exe` — Steam runtime testing has not yet been performed. Experimental modules are marked `-test`.

## Modules (`SiderAddons/modules/`)

Active modules, in load order. None were live-match tested during the 23 Dec 2026 synchronisation; it was static analysis only.

| # | Module | Version | What it does | Live evidence on record |
|---|---|---|---|---|
| 1 | `FoxEngine_PrecisionUnlocker.lua` | 2.2 | Three camera/command polling branch patches | Recorded for this file |
| 2 | `FreeHeartEngine_Organic.lua` | 3.7.3-test | CPU mentality, presets, AI fixes, CPU receiver screen | 3.7.1 only |
| 3 | `FL27_DfLineCap.lua` | 0.4-test | Raises the DF line clamp (FL27 default +8 m) | Hook recorded for an earlier version |
| 4 | `FL27_KickoffRoutine.lua` | 0.3.3-test | CPU corner-flag kickoff for listed teams | 0.1 only |
| 5 | `FL27_ParallelMark_0.5.0-test.lua` | **0.5.0-test, EXPERIMENTAL** | Off-ball target shaping and conditional marking | None |
| 6 | `FL27_AnalogCarry.lua` | 0.3.3 | Analog carry pace, first touch, blend curve | 0.3.2 only |
| 7 | `FL27_CPUCarryLab.lua` | 0.1.1 | CPU body fake / burst requests (lab) | None |
| 8 | `FL27_PassLab.lua` | 0.1 | Ground-pass aim and power comparison (lab) | None |
| 9 | `FL27_MatchRecorder.lua` | 1.1 | CSV telemetry, no game writes | 1.0 only |

Inactive, retained for history: `FL27_ParallelMark.lua` (0.2) and `FoxLocomotion_Fluidity.lua` + `fox_locomotion.txt`.

- [Module reference](docs/modules.md)
- [Installation, rollback and future synchronisation](docs/installation.md)
- [Validation report](docs/validation.md)
- [Changelog](CHANGELOG.md)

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
- FHE telemetry vtable checks (`H.observe` / `H.fluid`) were previously noted as hardcoded to FL27 RVAs; not re-audited.
- `STAMINA_OFF` in the ParallelMark legacy path is still `nil`.
- Do not run `FL27_CB_ManMarking_Observer.lua` with ParallelMark, or Bjama82's Dynamic Tactics / Mentality with FHE without checking offsets.
