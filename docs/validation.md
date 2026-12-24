# Validation, 2026-12-23 (static only, no live match, no FL_2027.exe available)

| Check | Result |
|---|---|
| LuaJIT bytecode compile of 9 active modules | 9/9 pass (distribution LuaJIT, not Sider's bundled build) |
| Overlap of the fixed hook ranges listed in modules.md (DfLineCap, Kickoff, ParallelMark, Analog, CPUCarry, PassLab, FHE receiver) | No overlap found |
| FHE signature-located patch addresses | Not resolvable without the EXE; overlap unverified |
| Keyboard handlers | Keys are delivered per selected overlay module |
| Scan for user paths / tokens in synced files | None found |

## Findings (reported, not changed)
1. **Unguarded reads:** AnalogCarry reads match pointer chains every frame with `memory.read`, without `pcall`. KickoffRoutine's own comment says such a read of a freed page crashes the game. Possible crash at menu return or team selection; not reproduced.
2. **Lua reload:** hooks persist; modules that require stock bytes will not restart.
3. **ParallelMark data writes** to live marking tables; recovery paths untested.
4. **Overlapping behaviour:** FHE mentality, DfLineCap, ParallelMark line advance and Kickoff marking all influence defending. ParallelMark and Kickoff use different marking structures; combined effect untested.
5. **Per-frame load:** ParallelMark, AnalogCarry, FHE, MatchRecorder, CPUCarry and Kickoff sample on display frames. Cost not measured.
6. **No unhook:** Unlocker, AnalogCarry, CPUCarry, PassLab, FHE.
7. **Version labels:** ParallelMark carries 0.2.0-test and 0.5.0-test.
