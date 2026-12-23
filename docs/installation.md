# Installation, rollback and synchronisation

## Install
1. Close FL27. Back up your `SiderAddons` folder.
2. Copy the nine active modules, `FreeHeartEngine/` and `FL27_KickoffRoutine_teams.txt` into `SiderAddons\modules\`.
3. In `sider.ini` set `lua.enabled = 1` and `luajit.ext.enabled = 1`, and add the lines below after the standard FL27 modules, in this order:

```ini
lua.module = "FoxEngine_PrecisionUnlocker.lua"
lua.module = "FreeHeartEngine_Organic.lua"
lua.module = "FL27_DfLineCap.lua"
lua.module = "FL27_KickoffRoutine.lua"
lua.module = "FL27_ParallelMark_0.5.0-test.lua"
lua.module = "FL27_AnalogCarry.lua"
lua.module = "FL27_CPUCarryLab.lua"
lua.module = "FL27_PassLab.lua"
lua.module = "FL27_MatchRecorder.lua"
```
4. Create `SiderAddons\MatchRecorder\` (the recorder does not create it).
5. FHE's paired mode expects `presets.txt` (743 profiles), `teams.txt` and the matching EDIT file (not in this repository).

## Controls
Open the overlay with Space; `1` / `~` select the module. Sider sends keys to the selected module.
Do **not** use Sider's Lua reload (Shift+R) with these modules. Patches stay in game memory and several modules then refuse to start because the bytes are no longer stock. Restart the game.

## Disable / roll back
- One module: comment its line with `;` and restart FL27. Patches are in memory only, so a restart restores the executable.
- In session: DfLineCap `F11`, KickoffRoutine `Delete`, ParallelMark `PgDn`. The others have feature toggles or no unhook.
- Previous repository version: `git log -- SiderAddons/modules/<file>`, then `git checkout <commit> -- SiderAddons/modules/<file>` and copy it back.

## Synchronise future changes
Needs Python 3.8+ and Git.

```bat
python tools\sync\sync_fl27.py "D:\path\to\SiderAddons" --dry-run
python tools\sync\sync_fl27.py "D:\path\to\SiderAddons"
git diff
python tools\sync\sync_fl27.py "D:\path\to\SiderAddons" --commit
git push origin main
```
`--commit` commits the enabled modules, their config files and the inventory, including copies written by an earlier run. `--push` does the same and then pushes.
A new custom module is reported as `unreviewed` until you add it (and its config files) to `tools/sync/manifest.json`.
The script never deletes files and does not update documentation text.
