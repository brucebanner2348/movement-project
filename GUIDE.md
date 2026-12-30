# Movement Project 2.0 — Player & Module Guide

This guide explains **what every module does**, **what you should expect to feel on the pitch**, and calls out when a module introduces a **new way of playing**.

> **Default vs Granular:** By default, the installer deploys the **5 consolidated modules** (`Fox_Core`, `Fox_FreeHeart`, `Fox_Movement`, `Fox_BallPhysics`, `Fox_Control`). If you want to mix and match individual pieces, copy from `individualsubmodule\` and comment out the parent consolidated `Fox_*.lua` in `sider.ini` — never enable both at the same time.

---

## 1. `Fox_Core.lua`

### `Fox_PhysProfile` *(individual: `Fox_PhysProfile.lua`)*
- **What it does:** Applies team conditioning styles (`Possession_Control`, `HighPress_Counter`, `LowBlock_Counter`, `Physical_Direct`, `Balanced`) and player archetypes (`Enforcer_CB`, `Pressing_Engine`, `Low_Gravity_Dribbler`, `Explosive_Sprinter`, `Ironman_Playmaker`, `Fragile_Creator`, `Balanced_Default`) across stamina drain, recovery, duels, and injury load.
- **What to expect:** Possession sides stay fresher late in games than relentless gegenpressers; ball-winning defenders absorb shoulder contact better than agile wingers; fragile creators carry slightly higher soft-tissue risk if overworked.
- **New way of playing:** **Squad rotation & tempo management matter.** You can tire out high-pressing opponents by circulating the ball in the first 60 minutes, and you'll feel the difference between an Enforcer CB and a low-gravity dribbler in physical duels.

---

## 2. `Fox_FreeHeart.lua`

### `FreeHeartEngine_Organic` *(individual: `FreeHeartEngine_Organic.lua`)*
- **What it does:** Dynamic CPU tactics brain. Reads team profiles (`teams.txt`), presets (`presets.txt`), match state, score, halftime, and **Team Spirit** to adjust CPU mentality, pressing intensity, and P1/P2/P3 switches organically — plus receiver screening for CPU play.
- **What to expect:** Teams actually play like their real-world counterparts. Top clubs adapt at halftime, protect leads or chase games realistically, and low-spirit teams look less cohesive.
- **New way of playing:** **You can't solve every opponent the same way.** You have to read the CPU's tactical shift (P1 vs P2 vs P3) and adjust your buildup, flanks, or defensive line during the match.

### `Fox_ParallelMark` *(individual: `Fox_ParallelMark.lua`)*
- **What it does:** Rebuilds off-the-ball marking, pressing cover shadows, and passing-lane denial with zero-GC prebound memory paths.
- **What to expect:** Defenders stop blindly running at the ball together; supporting players angle into cover shadows and respect back-5 / wide-threat shape.
- **New way of playing:** **Patient buildup and switching play are rewarded.** Blind vertical ping-pong passes into marked feet get cut off — use third-man runs, body feints, and switches of play to break the cover shadow.

### `Fox_DfLineCap` *(individual: `Fox_DfLineCap.lua`)*
- **What it does:** Guards the defensive line from collapsing too deep or pushing unrealistically high.
- **What to expect:** Cleaner back-line height and fewer absurdly stretched gaps between midfield and defense.

### `Fox_KickoffRoutine` *(individual: `Fox_KickoffRoutine.lua`)*
- **What it does:** Adds realistic team-specific CPU kickoff routines (configured via `Fox_KickoffRoutine_teams.txt`).
- **What to expect:** Less predictable kickoffs — teams vary between short circulation and wide/direct opening balls.

### `Fox_SetplayPos` *(individual: `Fox_SetplayPos.lua`)*
- **What it does:** Refines positioning on set pieces (corners, free kicks, goal kicks).
- **What to expect:** Better box structure, cleaner marking assignments, and fewer chaotic piles of players during dead balls.

### `Fox_GKLab` *(individual: `Fox_GKLab.lua`)*
- **What it does:** Stat-driven goalkeeper hooks for reaction delay, 1v1 rush keep-out hysteresis, penalty dive holdback, and reach-gated jump lift.
- **What to expect:** Elite keepers feel meaningfully sharper and calmer than lower-rated ones; keepers commit less robotically on penalties and 1v1s.
- **New way of playing:** **Finishing choices matter more against top GKs.** Pick corners, vary shot types, and respect keeper positioning in 1v1s instead of spamming one meta shot.

---

## 3. `Fox_Movement.lua`

### `Fox_AnalogCarry` *(individual: `Fox_AnalogCarry.lua`)*
- **What it does:** Hybrid analog dribbling & carry responsiveness tuning for human players.
- **What to expect:** Smoother micro-touches, more faithful left-stick angle response, and better separation between jogging, cruising, and sprinting.
- **New way of playing:** **Treat the left stick and sprint button gently.** Feathering the stick and using sprint only into open space unlocks far tighter control than holding R1/RB constantly.

### `Fox_CPUCarryLab` *(individual: `Fox_CPUCarryLab.lua`)*
- **What it does:** Gives the CPU dribble patience, vision cones, velocity-aware awareness of oncoming defenders, and a native hold/shield option instead of robotic circling.
- **What to expect:** CPU ball carriers look up, slow down, protect the ball, or take you on when they actually have a lane — fewer pointless spins in midfield.

### `Fox_DefenderGear` *(individual: `Fox_DefenderGear.lua`)*
- **What it does:** Smooth step-based acceleration/deceleration gears for defenders (1 → 2 → 3 → 4 → 3 → 2 → 1).
- **What to expect:** Defenders have real momentum — no instant teleporting from full stop to top speed or reversing on a dime.
- **New way of playing:** **Defend angles, not just the ball.** Over-committing or diving in leaves you beaten by momentum; jockey and delay attackers until support arrives.

### `Fox_AgilityCurve` *(individual: `Fox_AgilityCurve.lua`)*
- **What it does:** Smooths the stat-to-agility responsiveness curve so player ratings translate naturally into turning and balance.
- **What to expect:** Agile playmakers feel genuinely nimble compared to heavy target men or tall center backs.

### `Fox_HitboxFix` *(individual: `Fox_HitboxFix.lua`)*
- **What it does:** Tightens contact and collision hitboxes (`29/29` hooks) to reduce magnetic "vacuum" tackles.
- **What to expect:** Cleaner physical duels and fairer separation between ball carrier and defender.

---

## 4. `Fox_BallPhysics.lua`

### `Ball` *(individual: `Fox_BallLab.lua`)*
- **What it does:** Aerodynamics, spin decay over airtime, and live ball-contact observers.
- **What to expect:** Driven passes and long balls curve and dip more realistically, and the ball loses artificial "floating" spin naturally as it travels.

### `Pass` *(individual: `Fox_PassLab.lua`)*
- **What it does:** Tunes ground and lofted pass weight, trajectory, and feel (paired with `dt18` `grounderpass.o` / `throughpass.o`).
- **What to expect:** Crisper ball speed, tighter through-ball angles, and less rail-guided assistance.
- **New way of playing:** **Aim and power your passes deliberately.** Tighter through-ball angles reward vision and timing rather than blind L1+Triangle spam.

### `Finishing` *(individual: `Fox_FinishingLab.lua`)*
- **What it does:** Tunes shot physics and ball strike behavior.
- **What to expect:** Cleaner, punchier ball strikes with better connection between power gauge, player balance, and shot result.

### `Fox_ShotTypes` *(individual: `Fox_ShotTypes.lua`)*
- **What it does:** Enhances shot variety and trajectory differentiation.
- **What to expect:** Finesse shots, driven low strikes, power blasts, and volleys feel more distinct from one another.

### `Fox_CpuShootAI` *(individual: `Fox_CpuShootAI.lua`)*
- **What it does:** Velocity-projected shot-lane evaluation for the CPU.
- **What to expect:** The CPU shoots more convincingly when a real lane opens up instead of firing straight into a blocking defender or passing endlessly inside the box.

---

## 5. `Fox_Control.lua`

### `Fox_CursorLab` *(individual: `Fox_CursorLab.lua`)*
- **What it does:** Refines cursor switching responsiveness and receiver handoffs.
- **What to expect:** Cleaner, more predictable switching during fast transitions and loose balls.

---

## LiveCPK Editions: Full vs Vanilla Animations

| Edition | Folder | Includes `.mtar`? | Includes `CancelData.bin` + `Parametricblendtable.bin` + `dt18`? | Best For |
|---|---|---|---|---|
| **Full** | `livecpk\root\` | Yes (`body_anime_file0..9.mtar`) | Yes | Full Movement Project 2.0 animations + tuning |
| **Vanilla** | `livecpk_vanilla\root\` | **No** (keeps stock animations) | **Yes** | Players who prefer stock animations with our cancel-frame, parametric-blend, and `dt18` physics tuning |

---

## Performance Tips
- Play in **exclusive Fullscreen** with the **Sider overlay hidden** (`Space`).
- Keep third-party heavy shader/render-target mods disabled if you notice camera-switch freezes (`150–250 ms` spikes).
- If you run your own patch (`UML`, `SmokePatch`, `Dream Patch`, `VirtuaRED`, etc.), use option `[2] My own patch` in `Install-Mod.bat` (or drag & drop your `EDIT00000000` onto `tools\FHE_Edit_Converter\Run_FHE_Edit_Converter.bat`).
