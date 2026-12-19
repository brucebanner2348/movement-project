# Movement Project — Technical Documentation

> Scope: SP Football Life 2027 (`FL_2027.exe`, SHA-256 `EF263E8533D7BF1470C7E67B33A3CCDB5B31114BDF57EA47C3CB75B6A09642D1`) and Steam PES 2021 1.07.01/1.07.02 (`PES2021.exe`, SHA-256 `24A72C172551401596BC96B7A42B1C5A26DF7818C55DB7A2B0BBE6A2C3A6A93C`).
> Verification labels: **Static** = verified against EXE bytes / RTTI / disassembly / sandbox; **Live** = confirmed loaded or observed in running `FL_2027.exe`; **Pending** = not yet tested in live gameplay.

---

## 1. File Manifest & SHA-256 Hashes (2026-12-19)

| File | Size | SHA-256 | Backup |
|---|---:|---|---|
| `SiderAddons/modules/FreeHeartEngine_Organic.lua` | 98,765 B | `E3651E7D9F3476163E62D0C6859328E14AF61593BF85F07AAC88AA528C3651CD` | `.bak-paired-default-20261219`, `.bak-universal35-20261219` |
| `SiderAddons/modules/FoxLocomotion_Fluidity.lua` | 116,050 B | `E4029D61CF7A2569E8E6837FB06F4C365F1D5DAD1E3D839813458036F06C11B2` | `.bak-auditfix-20261219` |
| `SiderAddons/modules/fox_locomotion.txt` | 555 B | `F1897569E7D6C288F8912E292C9F86F09AD279DCDFE0C109866DFC4CC0AB38C0` | `.bak-auditfix-20261219` |
| `SiderAddons/modules/FoxEngine_PrecisionUnlocker.lua` | 8,903 B | `6C5DB5BA8222B6A4E7292589B1D41813600493854E977CBA7B4476D8368478C6` | — |
| `SiderAddons/modules/FL27_DfLineCap.lua` | 12,651 B | `A16DB573B26F8866C73CE223737A38D914388381B1EB209943F0C5660768D48B` | `.bak-v1-20261219`, `.bak-pcallfix-20261219` |
| `SiderAddons/modules/FL27_KickoffRoutine.lua` | 28,395 B | `20154406E977D9447B360B7F16CBECCDAFB8F625629E6221DA33F1DED9647305` | — |
| `SiderAddons/sider.ini` | 1,855 B | `A3F2A732327B00A8846C920000FFAF747A4A90C6293E7259EFEB734C5E255A8E` | `.bak-kickoff-20261219`, `.bak-dflcap-20261219` |
| `SiderAddons/livecpk/root/common/anime/Mbinfo/bin/Animation.bin` | 156,420 B | `8A38C1B464C9CF7D8D641AF10AC2DA462DCB29F95AB79109C9A0635153E742F4` | `.bak-gkfix-20261219` |
| `SiderAddons/livecpk/root/common/anime/Mbinfo/bin/CancelData.bin` | 57,828 B | `7AAA62A9FBDADB65A91B457ED6F3C095B8254C8929A78F91F2F0347D8C35E653` | `.bak-gkfix-20261219` |
| `Movement Project - FHE 3.5 - FL27 .zip` | 11,040,478 B | `383EB507D58D3ADF08376016D44BAF4F42097E3AA712F369C2637BC91ABE1416` | — |
| `FHE_Edit_Tactics_Sync.exe` | 27,190,726 B | `45F769F2F930BAED255860C1176B4299B627EC107971B390F2A487EA83347A2D` | — |
| `FHE_Edit_Tactics_Sync_v1.0_Windows.zip` | 26,827,039 B | `03632EE1D4AB6E771A60826D9A48E21609898E4CAC423AD7CCD7DA4DAAF32A26` | — |

Untouched: `dt18_all.cpk`, `FL_2027.exe`, live `save/EDIT00000000`, and original `Movement Project - FHE 3.5 - FL27.zip`.

---

## 2. `FreeHeartEngine_Organic.lua` (`3.5 FL27+Steam`, `edit_mode="universal"`)

### Dual-EXE Offset & Guard Table (Static Verified on Both EXEs)

| Symbol / Hook | `FL_2027.exe` RVA | `PES2021.exe` RVA | Notes |
|---|---|---|---|
| Env detect (`fl_depth` / `st_depth`) | `0x5FA5E3` | `0x5FAA23` (`e8b85c4600`) | 5-byte call match |
| `duel_rva` | `0x5032A0` | `0x5032D4` | `f3410f59f9` (`mulss xmm7, xmm9`) |
| `cpulevel_getter_rva` | `0xA603C0` | `0xA60550` | `GetCpuLevelFloat` |
| `table_rva` (34-row `CpuLevel`) | `0x2645A40` | `0x264AB10` | 34 × 32-byte rows |
| `mgr_ptr_rva` | `0x36F3DC8` | `0x36FBFC8` | Match manager pointer |
| `fix1_rva` (Legend jump table) | `0x1FCDE5D` | `0x1FD2BAD` | In-place relay verified (`0xCCCCCCCC` pad) |
| `fix2_rva` (Legend dispatcher) | `0x1FC09D0` | `0x1FC5810` | Verified prologue |
| `div0_rva` (div-by-zero guard) | `0x628747` | `0x628B67` | 32-byte exact match |
| `install35_rva` (mentality arb.) | `0x4F86D7` | `0x4F8927` | Unique 28B `sig35`; 36B exact match |
| `CursorInfoRef` vtable (`m+0x168`) | `0x2597558` | `0x259C638` | RTTI verified (delta `+0x50E0`) |
| `TeamAIInfoRef` vtable (`m+0x1910`) | `0x2596CD8` | `0x259BDB8` | RTTI verified (delta `+0x50E0`) |
| `MatchInfoRef` vtable (`m+0x258`) | `0x25969B8` | `0x259BA98` | RTTI verified (delta `+0x50E0`) |
| `pass_sites` `1.5 → 2.5f` | `0x2125E02 → 0x259BDE4` | `0x212AAA2 → 0x25A0EC4` | RIP-rel disp patch |
| `pass_sites` `5.0 → 6.0f` | `0x21262B4 → 0x259BDEC` | `0x212AF54 → 0x25A0ECC` | RIP-rel disp patch |
| `pass_sites` `8.0 → 9.0f` | `0x212626D → 0x259D60C` | `0x212AF0D → 0x25A26EC` | RIP-rel disp patch |
| `pass_sites` `3.0 → 4.5f` | `0x21262FE → 0x25A1FF4` | `0x212AF9E → 0x25A70D4` | RIP-rel disp patch |

`H.build()` verifies 6 instruction signatures (`0x8C5E20`, `0x4F84BB`, `0x41A803`, `0x8C5344`, `0xA55F20`, `0x8C5360` on FL27; all 6/6 located via bounded AOB on Steam).

### Universal `EDIT00000000` Mode
- `H.edit_mode = "paired"` (default; set to `"universal"` to run mentality arbitration without `presets.txt` and validate live role pairs directly).
- `H.load()` reads `presets.txt` if present without aborting `M.init()` when absent or `count ~= 743`.
- `H.live_roles()` reads live 396-byte role tables (`b + 0x8E08 + 0x8C8`, fallback `+ 0x28`) across both read/write buffers (`x.r`, `x.w`).
- `H.mapped()` returns `true, "paired"` when matching `presets.txt`, `true, "live"` for any valid differing pair (`r ~= s`, 1 GK each), or `false, "P1==P3"` when identical.
- `H.drive()` runs mentality arbitration (`M0–M4` via `H.publish35()`) for every CPU team ID regardless of `presets.txt` presence. Auto-tactics (`+0xA26D`) and switch-lock (`+0xA270`) checks remain active.

### Dynamic `CpuLevel` Gates (Match-Wide, Slots 1–7)

| Row | Name | Vanilla Slots 1–7 (`FL_2027.exe`) | Mode | Formula / Range | Legend Result |
|---:|---|---|---|---|---|
| 3 | `MarkCoverSwitch` | `1, 1, 1, 1, 1, 1, 1` | Lock | `1.00` (`GK_VIGILANCE_LOCK`) | `1.00` |
| 6 | `PressDelaySwitch` | `0, 0, 1, 1, 1, 1, 1` | Lock | `1.00` (`TRAP_DECISION_LOCK`) | `1.00` |
| 0 | `GkWaitMult` | `4.0, 3.5, 3.0, 2.0, 1.5, 1.0, 0.5` | Offset | `clamp(0.28 - pulse*0.08 - urgency*0.08 + fatigue*2.0, 0.14, 0.50)` | `0.64..1.00` |
| 2 | `DefPosInterval` | `60, 40, 20, 12, 12, 0, 0` | Offset (`+0`) | `clamp(4.0 - avg_vert*1.5 - urgency*2.0 + fatigue*12.0, 1.0, 6.0)` | `1..6` ticks |
| 11 | `DefMarkDistBias` | `4.0, 3.0, 2.0, 1.5, 1.0, 0.0, 0.0` | Offset (`+0`) | `clamp(0.35 - avg_vert*0.12 - urgency*0.18 + pulse*0.06 + fatigue*2.0, 0.12, 0.60)` | `0.12..0.60` |
| 12 | `ActionDelayAdd` | `2.0, 1.5, 1.0, 0.5, 0.0, 0.0, 0.0` | Offset (`+0`) | `clamp(0.22 + avg_buildup*0.11 + avg_vert*0.07 + max(0,pulse)*0.06 + fatigue, 0.18, 0.44)` | `+0.18..+0.44` |
| 13 | `DefMarkCap` | `30, 50, 85, 90, 95, 100, 100` | Scale (`×`) | `clamp(0.80 + avg_ovr*0.05 + avg_vert*0.02 + pulse*0.025 + urgency*0.025 - fatigue, 0.76, 0.90)` (clamp `[25, 90]`) | `76..90` |
| 32 | `WaitTimeAdd` | `10, 10, 5, 3, 3, 0, 0` | Offset (`+0`) | `clamp(1.60 - avg_press*0.45 - urgency*0.55 + pulse*0.25 + fatigue*6.0, 0.50, 2.40)` | `+0.50..+2.40` |

Note: `CpuLevel` changes are match-wide; per-team differentiation comes from `H.publish35()` mentality arbitration and `P1 ↔ P3` preset switching. Status: **Static + LuaJIT 2.1 unit-tested (6/6)**; **Pending** live FL27 and Steam PES 2021 runs.

---

## 3. `FoxLocomotion_Fluidity.lua` + `fox_locomotion.txt` (Audit Fixes)

Static disassembly of FL27 RVAs plus Codex cross-check changed the following:
- **Disabled `pass_unclamp` (`0x4F7C15` → `pass_unclamp=0`):** original patch unconditionally jumped to `mov [rax+0xB8D0], 0xFF; ret`, bypassing native team-level player-selection logic (used by `ActionMark` and others). Exact tactical purpose of `0x4F7BA0` remains unresolved.
- **Restored misattributed gates to vanilla:**
  - `T4` / `anchor_t4 = 0.420000` (`0x793982..0x793997` belongs to `ThrowinLoop`).
  - `P1` / `anchor_p1 = 0.670000` (`0x7E7BD0` belongs to `InplayDemoFatigueInjury`).
- **Added 4 missing FL27 isolated sibling `disp32` sites** (`is_valid_mem` expanded `0x54 → 0x60`; Steam table untouched):
  - Cave `+0x50`: `0x6F7D7C` & `0x6F7DBC` (`0x25CCA20`, `0.225 → 0.175782` at Preset #1, fixes `T2b` inversion).
  - Cave `+0x54`: `0x800D7D` (`0x2590D98`, `0.300 → 0.278824`, `AnimeDataDriven` `≥120°` branch).
  - Cave `+0x58`: `0x86BC52` (`0x25E4A30`, `0.375 → 0.393503`, `0x86B690` `T1b` sibling).
- **Retained:** `0x86B690` touch constants (`T1`, `T1a`, `T1b`, `T3a`, `T3_chase`) and `AnimePlayer` `T2` ramp rate. Exact gameplay names remain hypotheses pending deeper trace of `0x795D89` (Trap), `0x7A663D` (Dribble), `0x735147` (Dodge), and `0x72EE05` (Contact).
- Status: **Static + LuaJIT 2.1 syntax verified**; **Pending** FL27 restart to confirm live isolated site count and feel.

---

## 4. `FL27_DfLineCap.lua` (v0.2-test, Dual-Hook)

Root cause of CBs stopping at the halfway line (`TeamData = ts["r"] + 0xC48`): two separate clamps called from `0x5FBCB0`:
- **Site A** `0x5FA446..0x5FA458` (19 B, inside `0x5F9EB0`): clamps `TeamData+0x7B14` at `0.0f` → cave raises cap to `0.0 + delta`.
- **Site B** `0x5FBBCA..0x5FBBDA` (17 B, inside `0x5FB6F0`): clamps `TeamData+0x7B50` at `+2.0f` → cave raises cap to `2.0 + delta`.
- Hotkeys: `[F10]` (`0x79`) cycles `0 → 4 → 6 → 8 → 10 → 12m`; `[F11]` (`0x7A`) toggles hooks / exact stock byte rollback.
- Includes `pcall` shim because Sider strips bare global `pcall`.
- Status: **Live hooked confirmed** (`sider.log`: `A=0x1405FA446 B=0x1405FBBCA`); **Pending** COM vs COM read-only coordinate verification at `+8m / +10m`.

---

## 5. `FL27_KickoffRoutine.lua` (v0.1-test, CPU-Only PSG Kickoff)

- Default target: CPU team `114` (PSG), overridable via `modules/FL27_KickoffRoutine_teams.txt`.
- **Hook 1** `0x211EED6..0x211EEE6` (17 B, `ThinkUnitEval`): for `armed_pid` only, forces `Decision.kind = 5` (`CLEAR`) and `Decision.angle = angle_deg`.
- **Hook 2** `0x97A726..0x97A73A` (21 B, `ActionClear::slot[7]`): for `armed_pid` only, forces `[rdi+0xE60] = angle_deg`, `[rdi+0xE68] = power` (`1.0`).
- Angle convention verified from `0x45DFA8`: `atan2(dx, dz) * 180/π` wrapped to `[0, 360)`.
- Flow: detects kickoff (`ball < 1.5m`, speed `< 0.8`), waits for Touch 1 (`dist > 2.5m`), arms Touch 2 receiver toward opposing corner flag (alternating flank), disarms on launch, temporarily assigns up to 4 nearest slots 4–10 to CPU `TeamContext+0x889C` for ~12s (`720` frames), then restores saved `+0x889C`.
- Hotkeys: `[Insert]` (`0x2D`) toggle ON/OFF; `[Delete]` (`0x2E`) toggle hooks / exact 17B+21B rollback.
- Status: **Capstone + LuaJIT sandbox verified & live hooked** (`sider.log`); **Pending** full match kickoff observation.

---

## 6. LiveCPK Goalkeeper Clearance Fix

- Restored records in `SiderAddons/livecpk/root/common/anime/Mbinfo/bin/Animation.bin` (`0x0808`, `0x0582`, `0x075e`) and 4 records in `CancelData.bin` (`0x0808`, `0x0582`).
- Status: **Installed with `.bak-gkfix-20261219` backups**; **Pending** post-restart `0x075e → 0x0582 → 0x0808` sequence check.

---

## 7. `FoxEngine_PrecisionUnlocker.lua` (v2.2)

- Unchanged from previous build (`6C5DB5BA...78C6`).
- Note from earlier static audit: the old 66 floating-point formatting patches (`%.2f` → `%f`, etc.) only altered displayed text formatting (including rating strings), not simulation math. Keep them removed; camera/command-polling instruction patches remain separate items for independent verification.

---

## 8. `FHE_Edit_Tactics_Sync` (v1.0 Standalone)

- Source: `C:/Users/Happylilhooman/.gemini/antigravity/scratch/FHE_Edit_Tactics_Sync/`.
- Release: `dist/FHE_Edit_Tactics_Sync.exe` (27.19 MB, PyInstaller 6.22.3, Python 3.12, `numpy`, `requests`, `rapidfuzz`, `unidecode`, embedded `tools/decrypter21.exe` + `tools/FL_key.bin`).
- **Dual mode:** double-click or drag-and-drop `EDIT00000000` for `tkinter` GUI; pass flags (`--edit`, `--season`, `--since`, `--until`, `--leagues`, `--teams`, `--matches`, `--dry-run`, `--export-fhe-db`, `--in-place`) for CLI.
- **Data provider:** public ESPN Soccer JSON API (`site.api.espn.com/apis/site/v2/sports/soccer/...`) with disk cache under `cache/`. (FotMob's `/api/data/search/suggest` returned `403 TURNSTILE_SILENT` and is **not** bypassed; `FotMobOptionalSSR` only performs polite HTTP 200 SSR reads and disables itself on `403`/`429`.)
- **EDIT I/O:** auto-detects FL (`FL_key.bin`) vs Steam PES 2021 (no key), auto-locates team-name table (`stride=588`, name at `+104`), updates GamePlan sliders (`0xA09880`, stride `628`, presets × `160`, offsets `+103/+105/+107/+109/+144/+146/+147`), exports paired `teams.txt` + `presets.txt`, re-encrypts via `encryptHeader.dat`, and verifies byte-for-byte round-trip re-decryption before completing.
- **Verified:** End-to-end test via frozen `.exe` (2 clubs) and surgical diff test (5 clubs: 48 bytes changed, **0 unexpected bytes**, only team IDs `[101, 103, 108, 109, 114]` modified; exported 745 `teams.txt` / 743 `presets.txt` entries). GUI window visual check still pending user double-click.

---

## 9. Known Limitations & Pending Checks

1. **No live Steam PES 2021 runtime test yet** (no Steam install on build PC — EXE-level static verification only).
2. **FL27 restart required** to test the updated `FreeHeartEngine_Organic.lua` (universal mode + Steam-aligned constants), `FoxLocomotion_Fluidity.lua`, and GK LiveCPK fix together.
3. **`FL27_DfLineCap` v0.2 & `FL27_KickoffRoutine` v0.1** are marked `-test`: hooked cleanly in Sider, awaiting live match telemetry confirmation.
4. **Deeper Fluidity 2.0 work** (not yet implemented): tracing writers of `xmm9`/`xmm10` in Dribble (`0x7A6512..0x7A6642`) and `[r14+0x4C]` (`rate`) in Trap (`0x795D2C..0x795D89`).
