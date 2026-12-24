# FHE 3.7.3-test · FL27 CPU passing

The CPU now considers where the receiver and nearby defenders are going. It can skip a risky receiver and continue its normal search. Press **R** with the FHE overlay selected to disable or re-enable the new checks. The older forward thresholds stay in place in either mode. F and S count skipped candidate evaluations on forward and safety paths. The same player can be evaluated repeatedly. These are not pass counts.

## What changes

- The additional screen runs on the CPU side during open play, with a confirmed owner. The high-risk threshold is 3.25 m in the centre and 2.75 m out wide. The decision also uses approach speed, defender position, the passing lane and an estimate up to 18 ticks ahead. A marker closing into the receiving point can matter before the striker is tightly marked.
- A receiver pulling away, or a short wall pass where the defender is behind the target, can remain available. The game keeps its own lane and tactical checks. The screen does not control pass power, accuracy, shot choice, tackling or human passing.
- An outlet must be onside by the sampled positions, at least 3.65 m clear now and in projection, and have a clear lane. These checks estimate availability. Native tactical rules can still reject that outlet. If there is no clean outlet, the screen defers to the game.
- Safety passes normally require two clean alternatives including a short one. One short alternative is enough when the target is within 1.65 m of a defender now or in projection and the passer has at least 3 m of room. A pressured passer keeps more escape options.
- The screen covers two forward and two safety searches. Dedicated one-two, cross, long-ball and through-ball selection routines have no new hooks. Close passes remain possible by design. The original FHE thresholds and the previous mentality, line and positioning changes remain installed.
- This test targets FL27 EF263E8533D7. Only the matching four sites are enabled as a group. The filter uses verified owner, team, game, phase and tick context. Stale or incomplete inputs revert to the underlying game and FHE choices. Steam retains the earlier passing behaviour.

## Checks

In the older PSG–Bayern recording match-00002, the receiver at 32:55 had 2.81 m before release. The closest opponent came within 0.61 m during the pass. Both screens identified the risk in the last three sampled possession frames. At 19:20 the player was 6.99 m clear. The first test rejected that pass on lane geometry, so the final rule leaves clearly open targets to the game's own lane check. The final version retained it.

Three old partial recordings supplied 904 eligible away-possession samples and 7,192 potential receiver observations. All 3,253 clear observations remained available. Forward screening flagged 1,062 of 1,350 observations with an opponent inside 3 m. These are repeated geometric samples, not distinct passes. The files do not identify the actual AI routine or intended target. Only 19 same-side changes of control met the transfer proxy. A live match is needed to evaluate behaviour.

Offline checks included 3,680 comparisons against the original native instructions, 56 position cases, simulated role changes and restarts, installation conflict and rollback, and the 38,636 existing mentality comparisons.

## Live comparison

On Superstar, PA1, 20 minutes, hold a narrow mid-block and let the CPU build around it. Compare R on and off with the same teams and tactics. Look for extra circulation when the centre is crowded, quick layoffs that still work, forward runs that become available and safe exits when the passer is pressed. Watch for excessive holding or unnecessary back passes. An unchanged F/S count while the CPU circulates would call for checking the active AI path in the Sider log.
