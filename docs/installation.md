# Installation, rollback and synchronisation

## Install
1. Close FL27. Back up your `SiderAddons` folder.
2. Copy the ten active modules, `FreeHeartEngine/` and `Fox_KickoffRoutine_teams.txt` into `SiderAddons\modules\`, and copy `SiderAddons\livecpk\root\` (including `common\anime\` and `common\match\constant\`) into `SiderAddons\livecpk\root\`.
3. In `sider.ini` set `lua.enabled = 1`, `luajit.ext.enabled = 1`, `livecpk.enabled = 1`, and `cpk.root = ".\livecpk\root"`. Add the lines below after the standard FL27 modules, in this order:

```ini
lua.module = "FoxEngine_PrecisionUnlocker.lua"
lua.module = "FreeHeartEngine_Organic.lua"
lua.module = "Fox_DfLineCap.lua"
lua.module = "Fox_KickoffRoutine.lua"
lua.module = "Fox_ParallelMark_0.5.0-test.lua"
lua.module = "Fox_DefenderGear.lua"
lua.module = "Fox_AnalogCarry.lua"
lua.module = "Fox_CPUCarryLab.lua"
lua.module = "Fox_PassLab.lua"
lua.module = "Fox_MatchRecorder.lua"
```
4. No replacement of `Data\dt18_all.cpk` is needed: the 9 `constant_*.bin` files in `SiderAddons\livecpk\root\common\match\constant\` override it via LiveCPK.
5. Create `SiderAddons\MatchRecorder\` (the recorder does not create it).
6. FHE's paired mode expects `presets.txt` (743 profiles), `teams.txt` and the matching EDIT file (not in this repository).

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
