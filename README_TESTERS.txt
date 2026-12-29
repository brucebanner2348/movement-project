FL27 Fox Test Pack (2026-12-29)
===============================

Purpose:
  Clean reproducible build of the 5 consolidated Fox_* Sider modules +
  companion configs + LiveCPK anime/constants + dt18_all.cpk (+ optional EDIT).
  - Single-page spaced overlay UI (old [ ] paged UI removed; PhysProfile visible by default).
  - Pre-PES17 body_anime_file5.mtar (57D245485EE8) restored for crash isolation.
  - Fox_FreeHeart.lua updated with R.evaluate safe-support/safety fix + calmer TAC113 P3 gates.
  - Fox_Movement.lua L1629 nil 'last' guard fixed.
  - Fox_BallPhysics.lua hotkey collision fixed (CpuShootAI moved from [U] -> [O]).
  - No third-party mods included (no OptimizedRealism, no ModernCondensedFont).

Build Hashes (first 12 of SHA-256):
  Fox_Core.lua          D1A4BD4F4990
  Fox_FreeHeart.lua     C83BB5670F12
  Fox_Movement.lua      75FCF5B48945
  Fox_BallPhysics.lua   C51A25331B3D
  Fox_Control.lua       29E3ED97931F
  body_anime_file5.mtar 57D245485EE8  (pre-PES17 baseline)
  body_anime_file9.mtar 6E6A12C5D04B
  CancelData.bin        4744FDCF0687  (stock)
  dt18_all.cpk          7E448F42A9FD
  EDIT00000000          69D9FCCB8121  (optional)

Install Steps (back up your own files first!):
  1. Close FL_2027.exe and Sider 7 completely.
  2. Copy SiderAddons\modules\*     -> <Game>\SiderAddons\modules\
  3. Copy SiderAddons\livecpk\root\* -> <Game>\SiderAddons\livecpk\root\
  4. Back up and copy Data\dt18_all.cpk -> <Game>\Data\dt18_all.cpk
  5. (Optional, for matching team/preset tactics) Back up and copy
     save_optional\EDIT00000000 -> Documents\SPGAME\Football Life\2027\save\EDIT00000000
  6. Update <Game>\SiderAddons\sider.ini using sider_snippet.ini.
     Disable any standalone legacy Fox_*.lua, FreeHeartEngine_Organic.lua,
     Fox_MatchRecorder.lua, or third-party gameplay mods during testing.

Overlay & Keybinds (Space toggles overlay, [1] / ` cycles the 5 modules):
  Fox_Core        [F5] Stamina Probe   [F6] Hide/Show PhysProfile
  Fox_FreeHeart   [4] Dyn  [5] P3  [6] Presets  [8] Ment  [0] Duel  [R] Receiver Screen
                  [K] Restart  [L] Open play  [B] GKLab
  Fox_Movement    [K] Mode  [J] HS  [L] ST/SG  [F] Adapt  [G] Tk  [H] HitboxFix  [F9] Agility
  Fox_BallPhysics [P] PassLab  [U] Ball Physics  [J] ShotTypes  [Y] FoxShoot  [O] CpuShootAI
  Fox_Control     [V] Camera  [Y] CursorLab  [I] RS Mode

What to Test & Report Back:
  1. Stability: play at least 1-2 FULL 90' matches (especially past 23' and 34').
     If it crashes/exits silently, note exact match minute, whether window froze
     or vanished instantly, and whether Sider stayed open.
  2. Frame pacing / stutters: note if smooth with overlay CLOSED and OPEN,
     and whether you play on keyboard or controller (plus FPS cap / VSync setting).
  3. Superstar AI build-up: check if CPU circulates through midfield/wings
     instead of forcing every attack straight through the striker.
  4. Attach: <Game>\SiderAddons\sider.log (+ Event Viewer App Error ID 1000/1002 if crashed).
