# Football Life 2027 static trace
Build SHA-256 EF263E8533D7BF1470C7E67B33A3CCDB5B31114BDF57EA47C3CB75B6A09642D1. PE x64 base 0x140000000. All code addresses below are hexadecimal RVAs. REA string inspection, Ghidra 12.2 targeted decompilation and Capstone instruction checks on a separate read-only copy. No execution or edits to game files.

## Initial evidence
The accompanying CSV lists 247 candidate parameter writes. Offsets are relative to individual settings objects. Key RVAs point to strings. They are separate from live player records. The configuration lookup 1E5CA20 indexes an array and reads the object pointer at +8. The registration table starts at 2B48CA0 with 16-byte entries.
* Index 62, player/trap.json, loader 1E681C0. ballControlRate +38 and ballControlWeekFootDownLimit +3C. Other keys cover running transitions, ground/air reactions and timing.
* Index 192, team/pairAnime.json, loader 1E61AB0. stamina.effect/max/min +60/+64/+68. Protection switches and touch count have consumers in 77Axxx. No proven drain calculation from these settings.
* Index 16, match/pesSmart.json, loader 1E7F240. Custom flags and values for contact, dash, defence, own side, dribbling, falling, jostling, metabolism, speed and stagger. No confirmed standard PC use.
* 910490 references stamina gauge visibility. 1CA40D0 contains progression-related data. Neither establishes a match drain formula.

## Control calculation
862530 averages the byte from 1B59E20 result +20 and the getter 6E6660 for ID 24 (decimal), truncating toward zero. If 85F4E0 returns true, subtract at most the average, using trunc((1-normalized ID 38)*ballControlWeekFootDownLimit). 860FD0 normalizes ID 38 over 0 to 3. Weak foot is inferred from the key. 8CAF60 uses table 2613C60. ID 24 bounds are 40 to 99. The return C is ballControlRate times clamp((adjusted-40)/59,0,1).
8614C0 compares a bounded sample divided by 1024 with 0.30*(1-C*C). For effective 80 and rate 1 the threshold is about 16.21%. At 90 it is about 8.45%. These are conditional thresholds, not observed error frequencies.

## Follow-up findings

### What the second input represents
At 8625BB the team/lineup lookup A3AF90 resolves a player record from a side and slot. 1B59E20 adds 0x30. The byte read at 8625D1 adds 0x20, making the final address record +0x50. The indexed reader at A0EE63–A0EE6C uses the same accessor followed by +8 + index. Thus +0x20 corresponds to index 0x18 (24 decimal) in that layout.
The separate getter 6E6660 uses A489F0 to fetch an active player pointer, 124DAD0 to add 0x70, then reads index 24, yielding active record +0x88. Both reads therefore fit the same attribute slot in two records. The team versus active distinction is supported. Original versus form-adjusted is a hypothesis, and no distinct dribbling, composure or tight-possession input was demonstrated. Label tables at 344C7D0 and 34F8CA8 have different orders. They do not justify mapping a raw index directly to an editor name.

### What the squared term changes
In 8614C0 the late branch requires the 32-bit field at argument 3 +8 to equal 1 or 2 and 6EAD40(player,3) to return zero. The semantic labels for these conditions remain unknown. Each of two tests calls 862530 again. Sample helper 6E6BF0 uses an integer remainder. For each comparison take k in 0..1023, and enter if k/1024 < 0.30*(1-C²). Two separate draws do not establish statistical independence. No uniformity is assumed.

When a test passes, the multiplier uses six additional samples per affected component. With samples s_i in 0..27276, set m = sum(s_i / 27277) / 6 and d = 2*abs(m-0.5). These real-number formulas approximate the machine's single-precision steps.
* At 862165–862215 the middle component is multiplied by 0.5 + 0.2*d, approximately 0.5 to 0.7.
* At 86221E–862312 the first and third components share one test but use separate groups of six draws. Each multiplier is 0.5 + 0.8*d, approximately 0.5 to 1.3. Unequal multipliers can change horizontal direction. A failed test skips that specific adjustment.
* For m=0.625, d=0.25. A selected middle component retains 55% of its previous magnitude. An outer component with the same illustrative mean retains 70%. The rate changes the threshold through C. It does not set these multiplier bounds.

Caller 85EEA2 passes the address of the three floats at stack +58 as argument 4. After the call at 85EED6 it subtracts the previous vector component by component and separately squares the first and third components for a planar magnitude. This supports interpreting the middle axis as vertical. The trace proves a vector adjustment in trapping, not a final velocity in metres per second, a guaranteed miscontrol, or the final displacement after other simulation steps. Other calculations occur earlier in the routine.

Constant RVAs and values
* 256AE1C = 1, 2565600 = 0.5, 259BDEC = 6, 25EAD90 = 27277
* 25F2120 = 1/1024, 2590D98 ≈ 0.30, 25E5ABC ≈ 0.20, 25F2134 ≈ 0.80

### Stamina evidence and limits
The RTTI for ModelStaminaGauge in match2D leads to vtable 2BDF890. Method 20E0230 takes a slot, uses zero for out-of-range low-byte indices >=24, and reads a byte at HUD data +0x1BC + 32*slot. It divides by 100 (constant 253EE30). A conditional alternative uses +0x4BC + 32*side. Method 20E0530 selects color entries at 3541688 for 100, 3541690 for <=16, otherwise 354168C. These thresholds are visual only.
Separately 910982 calls 8E2070. With a valid record it extracts word(+0x146) & 127 and the caller scales by 0.01. This is a separate display path. A 100-minus-value calculation at 132FE45 feeds a sampled comparison and a write to +0x148. It cannot be treated as stamina depletion.
Direct call scans for 1E5CA20, local field pairs, indexed stores and attribute getters did not establish a writer connecting current match stamina to a per-tick energy cost. Indirect calls, copies and computed addresses remain possible. No supported numerical cost for sprinting, contact, dribbling or recovery, no measured match rates and no demonstrated direct role for the PesSmart or PairAnime fields. A defensible next static target is the producer of the 32-byte HUD records and its upstream simulation state.

### Reproduction notes
Inspect the matching PE build only. Code RVAs here map to file offsets by subtracting 0xA00 in .trace, and the listed .rdata constants by subtracting 0x1200. Other sections require their own mappings. Ghidra was run on targeted slices at original virtual addresses. External functions and constants were cross-checked against bytes from the whole copy. The CSV of examples assumes equal input ratings, no penalty and rate 1. Counts enumerate accepted integers out of 1024, not measured probabilities. No game was run and no memory was read or modified.
