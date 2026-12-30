# Movement Project 2.0

A complete gameplay, AI, physics, and animation overhaul for **SP Football Life 2027 (`FL_2027.exe`)** and **Steam eFootball PES 2021 (`1.07.02`)** — built to feel like real football, run silky smooth at 60 FPS, and install in one click.

- **Release:** `Movement Project 2.0`
- **Contact:** [Happylilhooman | Evo-Web](https://evoweb.uk/members/happylilhooman.697627/)
- **Videos & Updates:** [Watch on YouTube](https://www.youtube.com/channel/UC4rm8b_NxoWLgds1Mt7EBFw)
- **Full Module & Gameplay Guide:** [GUIDE.md](GUIDE.md)
- **Changelog:** [CHANGELOG.md](CHANGELOG.md)

---

## What Movement Project 2.0 Does (In Plain English)

- **Smarter, distinct teams (not generic AI):** Every club plays its real identity — high pressers hunt in packs, low blocks stay compact, possession sides keep the ball moving, and teams dynamically switch between P1/P2/P3 plans, mentality, and Team Spirit as the match unfolds.
- **Better off-the-ball movement & defending:** Defenders hold a smarter line, mark passing lanes instead of blindly ball-chasing, step out in cover shadows, and switch gears smoothly when accelerating or jockeying.
- **More natural dribbling & ball carrying:** Both human players and the CPU turn, shield, hesitate, and carry the ball with weight and intent — less robotic zig-zagging, less teleporting into tackles.
- **Real physics for ball, passes, and shots:** Livelier ball roll and spin decay, quicker-charging and more varied shots, tighter through-ball angles, cleaner contact/hitboxes, and snappier first-touch reactions.
- **Stat-based goalkeepers:** Keepers react, rush in 1v1s, dive on penalties, and jump based on their actual ratings instead of robotic identical scripts.
- **Real conditioning & fatigue profiles:** Possession teams stay fresher than high-pressing counter teams; player archetypes shape stamina drain, duels, and injury load.
- **Smooth, stutter-free performance:** Zero-GC prebound memory paths and QPC-free runtime — eliminates the microstutters and GC spikes from earlier builds.
- **Works with YOUR patch (no `numpy` needed):** Includes a pure-Python `EDIT00000000` converter that automatically generates matching `teams.txt`, `presets.txt`, inferred P1/P3 tactics, and `PhysProfile` team styles for UML, SmokePatch, Dream Patch, VirtuaRED, and custom saves.
- **Two animation choices built in:**
  - **Full LiveCPK (`livecpk\root\`):** Custom `.mtar` animations + `CancelData.bin` + `Parametricblendtable.bin` + `dt18` constants.
  - **Vanilla Animations (`livecpk_vanilla\root\`):** Keeps all `CancelData.bin`, `Parametricblendtable.bin`, and `dt18` tuning **without** any custom `.mtar` files (keeps stock animations).
- **Granular control:** Prefer to pick and choose? All **18 independent FL27 submodules** are included in `individualsubmodule\`.

---

## Quick Install

1. Download/extract **Movement Project 2.0** anywhere.
2. Double-click **`Install-Mod.bat`**.
3. Follow the 4 quick prompts:
   - **[1/4] SiderAddons folder** — auto-detected across all drives (or paste your path).
   - **[2/4] Conflict heads-up** — flags third-party gameplay/shader mods that can conflict (never flags your own previous Movement Project modules).
   - **[3/4] Clean setup vs manual** — auto-comments conflicting third-party mods while keeping safe visuals (stadiums, kits, scoreboards, audio, fonts), or leaves them untouched.
   - **[4/4] Our EDIT file vs your own patch** — if you use your own patch, the installer shows a caveat and runs the pure-Python converter to generate and install matching profiles & presets (**your live `EDIT00000000` is never overwritten**).
4. Choose your **LiveCPK edition**:
   - `[1]` Full Movement Project animations (includes custom `.mtar`s)
   - `[2]` Vanilla animations (**no `.mtar`s**; keeps `CancelData.bin`, `Parametricblendtable.bin`, and `dt18`)
   - `[3]` Skip LiveCPK
5. Launch via Sider in **exclusive Fullscreen** and hide the Sider overlay (`Space`) during matches.

To uninstall cleanly and restore any disabled third-party lines, double-click **`Uninstall-Mod.bat`**.

---

## Package Layout

| Path | What's Inside |
|---|---|
| `Install-Mod.bat` / `Install-Mod.ps1` | Universal FL27 & Steam `1.07.02` installer |
| `Uninstall-Mod.bat` / `Uninstall-Mod.ps1` | Clean uninstaller + conflict restorer |
| `SiderAddons/modules/` *(or `modules_fl27/`)* | 5 consolidated FL27 modules (`Fox_Core`, `Fox_FreeHeart`, `Fox_Movement`, `Fox_BallPhysics`, `Fox_Control`) + `FreeHeartEngine/` + `PhysProfile/` |
| `modules_steam/` | Verified Christmas 1.1 `steam10702` compatibility set (auto-selected on `PES2021.exe`) |
| `individualsubmodule/` | All **18** independent FL27 `.lua` submodules for granular mix-and-match control (see `README_SUBMODULES.txt`) |
| `SiderAddons/livecpk/root/` *(or `livecpk/root/`)* | Full LiveCPK: `.mtar` animations, `CancelData.bin`, `Parametricblendtable.bin`, `dt18` constants |
| `livecpk_vanilla/root/` | Vanilla-animation LiveCPK: **no `.mtar` files**, keeps `CancelData.bin`, `Parametricblendtable.bin`, and `dt18` constants |
| `tools/FHE_Edit_Converter/` | Pure-Python `EDIT00000000` converter (zero `numpy` needed; drag & drop onto `Run_FHE_Edit_Converter.bat`) |
| `GUIDE.md` | Full breakdown of every module, what to expect, and new ways of playing |
| `CHANGELOG.md` | Full release history and Movement Project 2.0 changes |

---

## Compatibility Notes

- **SP Football Life 2027 (`FL_2027.exe`):** Full Match 117 / zero-GC consolidated module set + all 18 individual submodules.
- **Steam eFootball PES 2021 (`1.07.02`):** Installer checks the `PES2021.exe` PE signature at RVA `0x7A5700` and automatically deploys the verified `steam10702` compatibility set so Steam users never crash on FL27-only hooks.
- **Safe to keep alongside:** Stadiums, kits, scoreboards, fonts, audio, referee, balls, trophies, cinematics.
- **Use caution with:** Heavy shader/render-target mods (e.g., `OptimizedRealism` / heavy ReShade) can cause camera-switch freezes; other AI/gameplay/ball-physics/cursor mods will compete with Movement Project hooks.
- **Removed from 2.0:** `FoxEngine_PrecisionUnlocker` (no longer bundled in `Fox_Core.lua`) and `Fox_CameraLab.lua` (moved out to testing).
