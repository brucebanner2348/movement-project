# Movement Project Â· FL27 positioning test

Built from GitHub main at cef93fb, including the 3.7.1 controller changes in 114755a. FL27 executable EF263E8533D7. Only three Lua files changed in the game folder. Steam keeps its previous marking implementation and default line setting. Steam was not tested.

## What to watch

1. Use Barcelona against a deep block. In settled possession over 18 m into the opposing half, watch both CBs, the nearest opposition outlet and the first recovery run after a turnover. Barcelona has a 10/10 line in the paired team database. At neutral or higher the support target can reach +8 m beyond halfway. One CB holds cover near an advanced striker. The cap is permission to advance, not a guaranteed location.
2. The FL27 line module starts at +8 m. F10 cycles through +10, +12, stock, +4, +6 and back to +8. F11 restores the native cap or reapplies the module. ParallelMark reads that setting. Zero also removes the added forward target.
3. In the ParallelMark overlay, PgUp pauses or resumes the new positioning logic. PgDn removes or reapplies its hook. Use PgUp to compare old game behaviour with the same line cap. To compare against fully native positioning, also restore the line cap. Avoid stacking another line or mentality controller.
4. Compare grounded rebounds with driven passes and aerial crosses. The responder is the closest eligible outfielder per side, with a small preference for the previous responder. A nearby selected human takes priority over assistance. The logic skips keepers, a manually controlled player, uncertain assignments and distant players. It cannot force an animation, cancel a committed action or guarantee a first touch.
5. For distant defenders and holding midfielders the filter starts outside 22 m and releases inside 18 m. Small target changes settle. Large moves, recovery and local challenges bypass smoothing. A cross can hold the line for 48 engine ticks while the ball stays safely ahead. Close pressure favours the near winger on wide outlets, with limited near full-back cover. The FL27 path no longer pulls six players toward individual opponents.
6. For mentality, test the first concession and a two-goal deficit. Before 60 minutes the live adjustment no longer drops a chasing team to blue. At two down midfield possession calls for attack. Before 30 minutes a balanced base stays at least balanced when level unless classified as a low block. Original holds, P1/P3 selection, shot and pass checks remain intact.

## Reaction counters

The module samples each new simulation tick it sees in the display callback. Attack and defence use the same player selection checks. It requests an adjustment on the first eligible observation of a low, slow loose ball. Fast passes, elevated balls and players outside the local area do not qualify. The native base-position routine can ignore a request if another action is running. Requests expire after two ticks.

- **Applied in 2t** counts new loose-ball assignments for which the native base-position hook returned a loose-ball adjustment within the following two ticks. Late and missed are separate. This measures use of the hook, not reaction time.
- **Moved in 2t** counts players who started moving toward the projected ball point by at least 1.8 cm in one tick within the following two ticks. The denominator excludes already approaching players, missing ticks, switches to human control and early possession changes. It is a movement proxy, not proof of causality. The counters appear in the overlay and the Sider log. A game tick and a rendered frame can differ.
- **CB** shows the requested team lift before individual coverage limits. Check actual positions in Match Recorder.

## Evidence and limits

LuaJIT tested 16,346 paired mentality scenarios and 22,290 final-third comparisons. Native emulation passed 225 target cases and 18 cap cases. Isolated buffers tested both directions, controller switching, loose-ball filters, 35-tick square passes, recovery, hotkeys and invalid input. A synthetic 0.48 m peak-to-peak target oscillation fell to 0.072 m. This describes the target, not player displacement.

Three prior recordings supplied 5,989 rows. The reader accepted 5,987 and released on two. Recorded player coordinates stood in for unavailable native target history. Their usual six-tick sampling cannot establish two-tick response. New on-pitch movement, timing and match balance still need live verification.
