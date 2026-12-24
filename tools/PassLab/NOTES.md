# Pass Lab 0.1 for FL27

This trial is for FL_2027.exe EF263E8533D7 with the matching gameplay constants. It changes assisted ground-pass decisions during open play. The game still chooses the teammate, the animation and the ball trajectory. Pass Lab does not edit ball.o, the flight calculation, player ratings or the controller.

## Match comparison

Select the Pass Lab overlay in Sider. Each team setup starts in Both. P cycles through Native, Aim, Power and Both. Native bypasses all three Pass Lab adjustments. The other modules stay active. Leave G and T on, CPU Carry Lab on Both and FHE's R setting unchanged during the comparison. You can change P after kick-off.

| Mode | Effect |
|---|---|
| Native | Original Pass Lab sites run the original calculations. |
| Aim | On both sides the 11-point search for a receiving position favours its centre a little less. A nearby safer option can win. No random aim error. |
| Power | Reduces a positive arrival-speed addition on the two supported calculation paths, including automatic play. Also smooths the assisted controller's internal mode 2 range response. |
| Both | Aim and Power together. |

The overlay counts calculations since the last switch or team setup. Auto and pad identify engine paths. A single pass can produce several calculations. Aim counts one evaluation at the centre of a sweep. Power counts each eligible positive addition and gauge counts eligible mode 2 distance blends. A zero gauge count can be normal for other assist modes or coach play. Automatic play never uses the human gauge. The mapping between the engine's internal values and the menu is unconfirmed.

Compare a simple square pass, a moving diagonal past a marker, a softly charged pass and a strongly charged pass to the same teammate. Check for a pass falling behind the runner, a newly exposed interception, or a routine pass losing too much speed. Keep the opponent and assist setting fixed. The recorder does not record P changes.

## Technical scope

- 81A7BD changes the centre preference coefficient from 0.25 to 0.18 and keeps its 0.05 floor. Equal clear options still select the centre. The synthetic adjacent option won with a 0.055 cost advantage on the new setting only.
- 81A9BF changes only the final range blend in internal mode 2. Use the gauge minus the selected range. Keep 12% of differences through 5 m, then smoothstep to the stock shorter or longer weight of 30% or 80% at 18 m. Earlier native gates, manual mode, other gauge modes and automatic range decisions stay intact. The full 20 m example went from a 20 to 29.6 m jump at gauge 31.99 vs 32 to about 25.975 vs 25.990 m in this isolated calculation. Final contact can differ.
- 6DC12D checks the two return addresses 81A2A0 and 81AE52, original caller frame, valid receiver, open play and manual flag. It trims 12% of the positive extra speed, capped at 1.5 internal speed units before any final scaling. Base speed and deductions are preserved. A base of 30 with an addition of 5.4 becomes 34.752 instead of 35.4. Changing both evaluations keeps the preliminary lead and later arrival calculations consistent. A lower boost may increase the lead factor.
- All sites are checked before enabling. The assembly starts with a zero mode and the Lua module arms it after verifying the redirects. To remove it completely, close the game and Sider, remove the FL27_PassLab.lua entry from sider.ini and restart. Native comparison mode leaves the redirects installed.

Offline tests passed in x64 emulation and LuaJIT with mock game state. Actual Sider activation, timing, player behaviour and pass completion rates still need match confirmation. The test_native.py script checks the embedded module against pass.asm and runs the isolated instruction comparisons with Python, Keystone and Unicorn.
