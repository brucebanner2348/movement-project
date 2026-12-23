# Module reference (FL27)

"In code" means read from the source. It does not mean observed in a match. RVAs are relative to `FL_2027.exe` base `0x140000000`. Common dependencies: Sider with LuaJIT extensions. To disable or roll back, see [installation.md](installation.md). Steam PES 2021 paths that some modules contain were not reviewed.

## 1. FoxEngine_PrecisionUnlocker 2.2
- **Purpose:** intended to remove throttling of the wide camera node and match command polling. Any gameplay benefit is unmeasured.
- **Patches:** 2-byte branches at `0x11A50C0`, `0x11A515B`, `0x11A51F4`, with signature-search fallback in `0x1190000`-`0x11C0000`.
- **Config / keys:** none. **Order:** first. **Unhook:** none, restart.
- **Limits:** the fallback writes at a signature match without a second byte comparison at that address.

## 2. FreeHeartEngine_Organic 3.7.3-test
- **Purpose:** per-team CPU mentality (M0-M4) and P1/P3 preset switching; match-wide CpuLevel tuning.
- **Mechanics:** reads match state from the manager pointer `0x36F3DC8`; duel neutralizer (`0x5032A0`), mentality arbitration (`0x4F86D7`), AI fixes (`0x1FCDE5D`, `0x1FC09D0`, `0x628747`), pass thresholds and ThinkUnitShoot gates located by signature.
- **New receiver screen (in code):** hooks `0x2126201`, `0x212A9A6`, `0x2126E90`, `0x21286CC`. It skips CPU pass candidates judged lane-blocked, tight or marked, only when a free outlet exists. The game still chooses and executes the pass. Installs only on FL27 with the expected pass tuning.
- **Score response (in code):** first two periods before minute 60: a trailing CPU is at least M2, M3 in some midfield cases at -2.
- **Config:** `FreeHeartEngine/teams.txt`, `presets.txt`. Defaults: paired mode, engine on, duel neutralizer on, presets and mentality on.
- **Keys:** `2` row log, `3` CpuLevel, `4` engine, `5` P3 test, `6` presets, `7` stats, `8` mentality, `9` HUD, `0` duel, `C` coach both, `R` receiver screen.
- **Interactions:** `C` sets `ctx.fhe_coach37`, which disables AnalogCarry and is recorded by MatchRecorder. Offsets may clash with third-party tactics/mentality mods.

## 3. FL27_DfLineCap 0.4-test
- **Purpose:** lets the defensive line advance past halfway.
- **Hooks:** `0x5FA446` (19 B, clamp 0 m + delta) and `0x5FBBCA` (17 B, clamp 2 m + delta).
- **Config:** delta cycle 0, 4, 6, 8, 10, 12 m; FL27 default **8 m**. **Keys:** `F10` cycle, `F11` hook/stock.
- **Interactions:** ParallelMark reads this cap. At 0 or unhooked, its extra CB advance is off.

## 4. FL27_KickoffRoutine 0.3.3-test
- **Purpose:** CPU-only kickoff launched toward the corner for listed teams, followed by about 12 s of man-marking pressure.
- **Hooks:** `0x211EED6` (17 B, decision), `0x97A726` (21 B, clear angle and power). Temporarily writes marking entries at TeamContext `+0x889C`.
- **Config:** `FL27_KickoffRoutine_teams.txt`; team IDs 114, 181, 8, 32, 39; `power=1.28`, `target_inset=1.5`, `target_out=0.6`.
- **Keys:** `Insert` on/off, `Delete` unhook/rehook, `Home` reload, `End` power (1.00/1.15/1.28/1.40/1.55).
- **Limits:** current version not live tested. An earlier return-to-menu crash was addressed with guarded reads; not retested.

## 5. FL27_ParallelMark 0.5.0-test (EXPERIMENTAL)
The log/overlay on FL27 says 0.5.0-test; the file also carries the older 0.2.0-test code used for the Steam path.
- **Purpose:** adjust off-ball movement targets (loose ball, pressure, full-back cover, line advance, smoothing of distant defenders).
- **Hook:** `0x9575F9` (15 B). Also **writes the game's marking tables** (`+0x964C + 44*plan`, both copies). Not hooked, but real data writes.
- **Conditional marking (in code):** only while defending; needs at least two CBs and a covering CB at least 1 m goal-side of the target; per-role distance limits. A CB marks only roles 11/12 within 12 m of centre. Despite the name "CB marking", roles 1-7 can be assigned as markers.
- **Back three or second plan:** requires exactly one LB and one RB and no more than 3 CBs; only wide-on-wide, one pair. Otherwise at most two pairs per side.
- **Weighted assignment (in code):** greedy lowest score, one new pair per 6 ticks: distance + 3 role mismatch penalty + 0.35 x forward gap + 0.07 x pitch depth + 0.08 x distance to ball. It is not a global optimum.
- **Cover protection (in code):** the deepest unmarked CB is excluded from marking, and from steering while that side has active pairs. The human-controlled player is excluded. In line advance, one anchor CB is kept behind the deepest threat.
- **Recovery (in code):** if release cannot be confirmed, marking locks; it needs at least 360 ticks, then empty tables for 120 ticks, within 1800 ticks, with unchanged context. Resume delay escalates 120/900/2700/5400 ticks. Failure blocks that side until the next fixture. **Never exercised in testing.**
- **Keys:** `PgUp` pause, `PgDn` unhook/rehook, `M` marking, `G` pass-in-flight guard.
- **Config:** none; defensive line values from FHE `teams.txt` (fallback 6). Marking limits are constants.
- **Conflicts:** `FL27_CB_ManMarking_Observer` uses the same position hook site according to this module's own log message. Marking layout and Dynamic Tactics detection follow Bjama82's work.

## 6. FL27_AnalogCarry 0.3.3
- **Purpose:** stick-dependent dribble pace with a short burst from rest, directional first touch, and a smoother animation blend.
- **Hooks:** `0x7B39DB`, `0x7B4B72`, `0x84EAE0`, blend `0x1AEEE05` (cubic on five dribble/movement callers, quintic elsewhere).
- **Keys:** `A` carry, `B` blend, `T` reception. **Requires:** one human on XInput slot 0 and `xinput1_4`.
- **Limits:** inactive with FHE coach-both; per-frame pointer reads use `memory.read` without `pcall` or `ReadProcessMemory`; no unhook.

## 7. FL27_CPUCarryLab 0.1.1
- **Purpose:** lets a CPU carrier request a body fake or burst under geometry and ability checks. Counters show requests, not completed moves.
- **Hook:** `0x2130E7D` (25 B). **Key:** `K` cycles Trace, Body fake, Burst, Both (default).
- **Limits:** CPU sides only; experimental thresholds; 180-tick retry spacing; no unhook.

## 8. FL27_PassLab 0.1
- **Purpose:** compare modified ground-pass aim and power with native behaviour.
- **Hooks:** `0x81A7BD` (22 B, aim), `0x81A9BF` (25 B) and `0x6DC12D` (23 B) (power). No ball writes.
- **Key:** `P` cycles Native, Aim, Power, Both. Default **Both**, so it changes play as soon as it loads.
- **Limits:** install failure restores sites; no runtime unhook (`Native` only bypasses the changes).

## 9. FL27_MatchRecorder 1.1
- **Purpose:** CSV telemetry in `SiderAddons\MatchRecorder\match-NNNNN.csv`. Writes no game memory.
- **Config (top of file):** `stride=6`, `stoppage_stride=2`, `flush_rows=10`, `limit_matches=100`, `stop_minute=0`; positions, ball, roles, tactics on.
- **Dependencies:** `match.stats`, `io`; optionally reads FHE's target slots via the hook at `0x4F86D7`. No keys.
- **Limits:** recording stoppages makes files larger; schema gained two trailing columns.
