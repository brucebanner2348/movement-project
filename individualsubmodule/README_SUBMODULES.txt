Movement Project 2.0 - Individual Submodules (Granular Control)
================================================================

This folder contains all 18 independent FL27 submodules extracted from the
latest verified Match 117 / zero-GC / QPC-free consolidated Fox_* modules.

IMPORTANT RULE:
  Do NOT enable an individual submodule at the SAME TIME as its parent
  consolidated module in sider.ini (they patch the same hooks).
  Either use the consolidated set (installed by default) OR comment out a
  consolidated module and enable only the individual submodules you want.

How to use any individual submodule:
  1. Copy the desired .lua file(s) into:  SiderAddons\modules\
  2. In SiderAddons\sider.ini, comment out the parent Fox_*.lua line and add:
       lua.module = "<SubmoduleName>.lua"
  3. Keep the shared data folders in SiderAddons\modules\ (already copied by
     the installer: FreeHeartEngine\, PhysProfile\, Fox_KickoffRoutine_teams.txt).

-------------------------------------------------------------------------------
Submodule List (by parent consolidated module)
-------------------------------------------------------------------------------

From Fox_Core.lua:
  - Fox_PhysProfile.lua         Player/team conditioning & stamina profile loader
                                (uses modules\PhysProfile\)

From Fox_FreeHeart.lua:
  - FreeHeartEngine_Organic.lua Dynamic CPU tactics, mentality, P1/P3 preset AI,
                                Team Spirit sync (uses modules\FreeHeartEngine\)
  - Fox_ParallelMark.lua        Defensive marking, pressing cover, passing lanes
                                (zero-GC prebound FFI + jit.off)
  - Fox_DfLineCap.lua           Defensive line height cap guard
  - Fox_KickoffRoutine.lua      Custom team kickoff routines
                                (uses modules\Fox_KickoffRoutine_teams.txt)
  - Fox_SetplayPos.lua          Set-piece positioning tweaks
  - Fox_GKLab.lua               Stat-based goalkeeper reaction / rush / PK hooks

From Fox_Movement.lua:
  - Fox_AnalogCarry.lua         Analog dribble / carry responsiveness (HYBRID)
  - Fox_CPUCarryLab.lua         CPU dribbling patience & vision (zero-GC)
  - Fox_DefenderGear.lua        Defender movement/jockey gears (zero-GC)
  - Fox_AgilityCurve.lua        Stat-to-agility responsiveness curve
  - Fox_HitboxFix.lua           Tighter contact/hitbox fix (29/29 hooks)

From Fox_BallPhysics.lua:
  - Fox_BallLab.lua             Aerodynamics, spin decay & ball observers
  - Fox_PassLab.lua             Passing weight/physics tuning
  - Fox_FinishingLab.lua        Shot/finishing physics tuning
  - Fox_ShotTypes.lua           Shot type variety & trajectory tuning
  - Fox_CpuShootAI.lua          CPU shooting decision/lane AI

From Fox_Control.lua:
  - Fox_CursorLab.lua           Cursor switching & receiver handoff tuning

Note on Steam PES 2021 (1.07.02):
  These extracted submodules target FL_2027.exe. For Steam PES 2021, use the
  installer's automatic Steam mode (modules_steam\).
