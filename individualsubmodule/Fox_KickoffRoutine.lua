-- Movement Project 2.0 | Independent submodule: Fox_KickoffRoutine.lua
-- Extracted from: Fox_FreeHeart.lua :: Fox_KickoffRoutine (do NOT enable alongside its parent consolidated Fox_* module)
-- Fox_KickoffRoutine.lua v0.3.1-test - CPU-only PSG-style kickoff routine (FL27 & Steam PES 2021)
-- Standalone Sider module (does NOT modify FL_2027.exe / PES2021.exe on disk, dt18, FHE 3.5, or DfLineCap).
--
-- Behavior for configured CPU teams only (default list in Fox_KickoffRoutine_teams.txt):
--   1) Detects kickoff (ball near 0,0) when kicker belongs to a configured CPU team.
--   2) Waits for Touch 1 (kickoff pass back to a teammate behind the ball).
--   3) Arms Touch 2 receiver so Hook 1 (ThinkUnitEval @ 0x211EED6, 17B) forces CLEAR (kind=5)
--      and Hook 2 (ActionClear @ 0x97A726, 21B) sets deeper corner-flag angle_deg + power (default 1.28),
--      lofting the ball deep out of play near the opponent's corner flag.
--   4) Immediately disarms both hooks and applies a temporary 12s high-press man-marking window
--      (via CPU TeamContext+0x889C w-copy) on up to 4 ball-side attackers, then restores original slots.
--
-- Team & power config: SiderAddons\modules\Fox_KickoffRoutine_teams.txt
-- Controls (no conflict with FHE [4-0], Fluidity [F5-F9], or DfLineCap [F10-F11]):
--   [Insert] Toggle kickoff routine ON / OFF (default: ON)
--   [Delete] Toggle native hooks / exact stock rollback (17B + 21B)
--   [Home]   Reload Fox_KickoffRoutine_teams.txt live
--   [End]    Cycle launch power (1.00 -> 1.15 -> 1.28 -> 1.40 -> 1.55)

local M = { version = "0.3.3-test" }

local memory = _G.memory or memory
local ffi = _G.ffi or ffi
local has_real_pcall = (_G.pcall ~= nil)
local pcall = pcall or _G.pcall or function(fn, ...)
    local ok, res = true, fn(...)
    return ok, res
end

-- Default configured CPU team IDs (overridden by Fox_KickoffRoutine_teams.txt)
local DEFAULT_TEAMS = {
    [114] = true, -- Paris Saint-Germain
    [181] = true, -- Olympique Lyonnais
    [8]   = true, -- France
    [32]  = true, -- Morocco
    [39]  = true, -- United States
}

local ENV_TABLE = {
    fl27 = {
        label = "FL27",
        mgr = 0x36F3DC8, ball_vt = 0x259AFB0,
        hook1 = 0x211EED6, ret1 = 0x211EEE7,
        hook2 = 0x97A726,  ret2 = 0x97A73B,
    },
    steam = {
        label = "Steam",
        mgr = 0x36FBFC8, ball_vt = 0x25A0090, -- BallInfoRef@registry@match@@
        hook1 = 0x2123B76, ret1 = 0x2123B87,
        hook2 = 0x97A876,  ret2 = 0x97A88B,
    },
}
local MATCH_MGR_RVA = ENV_TABLE.fl27.mgr
local BALL_VT_RVA   = ENV_TABLE.fl27.ball_vt

local HOOK1_RVA = ENV_TABLE.fl27.hook1
local RET1_RVA  = ENV_TABLE.fl27.ret1
local ORIG1     = "\x48\x8b\x01\x48\x8d\x51\x0c\x4c\x8b\xc7\xff\x50\x10\x48\x8b\x4f\x20" -- 17 bytes

local HOOK2_RVA = ENV_TABLE.fl27.hook2
local RET2_RVA  = ENV_TABLE.fl27.ret2
local ORIG2     = "\xf3\x0f\x11\x8f\x60\x0e\x00\x00\x48\x8b\xcd\xc7\x87\x68\x0e\x00\x00\x00\x00\x80\x3f" -- 21 bytes
local env_label = "FL27"

local function search_addr(sig, lo, hi)
    if not memory or not memory.search then return nil end
    local ok, hit = pcall(memory.search, sig, lo, hi)
    if not ok or not hit then return nil end
    return tonumber(hit) or (ffi and tonumber(ffi.cast("uint64_t", hit))) or nil
end

local function resolve_rtti_vt(base, rtti_name)
    local td_str = search_addr(rtti_name .. "\x00", base + 0x35F0000, base + 0x3660000)
                or search_addr(rtti_name .. "\x00", base + 0x33A4000, base + 0x36D0000)
    if not td_str then return nil end
    local td_pat = memory.pack("i32", td_str - base - 0x10)
    local function scan_col(lo, hi)
        local pos = lo
        while pos < hi do
            local h = search_addr(td_pat, pos, hi)
            if not h then return nil end
            if memory.read(h - 0x0C, 4) == "\x01\x00\x00\x00" then return h - 0x0C end
            pos = h + 1
        end
        return nil
    end
    local col = scan_col(base + 0x2C70000, base + 0x2CF0000) or scan_col(base + 0x2535000, base + 0x33A0000)
    if not col then return nil end
    local vt_ref = search_addr(memory.pack("i64", col), base + 0x2580000, base + 0x25F0000)
                or search_addr(memory.pack("i64", col), base + 0x2535000, base + 0x33A0000)
    if not vt_ref then return nil end
    return (vt_ref + 8) - base
end

local function resolve_mgr_rva(base)
    local sig3 = "\x49\x8b\x46\x08\x48\x8b\x48\x10\x48\x81\xc1\x48\xc1\x00\x00\x49\x89\x4e\x18"
    local hit = search_addr(sig3, base + 0x3F0000, base + 0x450000)
    if not hit then return nil end
    local s3 = hit + 8
    local lo = s3 - 0xD0
    local buf = memory.read(lo, 0xD0)
    if not buf or #buf < 7 then return nil end
    for i = #buf - 6, 1, -1 do
        local b1, b2, b3 = buf:byte(i, i + 2)
        if b1 == 0x48 and b2 == 0x8B and (b3 == 0x05 or b3 == 0x0D) then
            local disp = memory.unpack("i32", buf:sub(i + 3, i + 6))
            local rva = (lo + (i - 1) + 7 + disp) - base
            if rva >= 0x3600000 and rva <= 0x3800000 then return rva end
        end
    end
    return nil
end

local function detect_env(base, exe_name)
    local order = (exe_name and string.find(string.lower(exe_name), "pes2021")) and { "steam", "fl27" } or { "fl27", "steam" }
    for _, key in ipairs(order) do
        local e = ENV_TABLE[key]
        if memory.read(base + e.hook1, #ORIG1) == ORIG1 and memory.read(base + e.hook2, #ORIG2) == ORIG2 then
            MATCH_MGR_RVA, BALL_VT_RVA = e.mgr, e.ball_vt
            HOOK1_RVA, RET1_RVA = e.hook1, e.ret1
            HOOK2_RVA, RET2_RVA = e.hook2, e.ret2
            env_label = e.label
            return key
        end
    end
    -- Dynamic AOB + RTTI fallback for shifted Steam builds (e.g. Official Steam 1.07.02)
    if memory.search then
        local h1 = search_addr(ORIG1, base + 0x2100000, base + 0x2150000)
        local h2 = search_addr(ORIG2, base + 0x960000, base + 0x9A0000)
        if h1 and h2 then
            local mgr = resolve_mgr_rva(base)
            local bvt = resolve_rtti_vt(base, ".?AVBallInfoRef@registry@match@@")
            if mgr and bvt then
                MATCH_MGR_RVA, BALL_VT_RVA = mgr, bvt
                HOOK1_RVA, RET1_RVA = h1 - base, (h1 - base) + #ORIG1
                HOOK2_RVA, RET2_RVA = h2 - base, (h2 - base) + #ORIG2
                env_label = "Steam (AOB)"
                return "steam"
            end
        end
    end
    return nil
end

local CAVE1_OFF = 0x000
local CAVE2_OFF = 0x080
local DATA_OFF  = 0x100 -- shared block: +00 armed_pid, +04 mode, +08 angle_deg, +0C power, +10 eval_hits, +14 kick_hits

local VK_INSERT = 0x2D
local VK_DELETE = 0x2E
local VK_HOME   = 0x24
local VK_END    = 0x23

local POWER_PRESETS = { 1.00, 1.15, 1.28, 1.40, 1.55 }
local LAUNCH_POWER = 1.28
local TARGET_INSET = 1.5      -- meters short of opponent goal line (was 3.5)
local TARGET_OUT   = 0.6      -- meters outside touchline (was 1.8)
local PRESS_FRAMES = 720      -- ~12s at 60fps
local ARM_TIMEOUT_FRAMES = 270 -- ~4.5s wait for Touch 2
local LAUNCH_TIMEOUT_FRAMES = 210 -- ~3.5s for receiver to strike clearance

local function u32_bytes(v) return memory.pack("u32", v) end
local function u64_bytes(v) return memory.pack("u64", v) end
local function f32_bytes(v) return memory.pack("f", v) end

local state = {
    status = "init",
    note = "Starting",
    enabled = true,
    base = 0,
    cave = nil,
    hooked1 = false,
    hooked2 = false,
    teams = {},
    team_count = 0,
    power_idx = 3, -- 1.28
    power = LAUNCH_POWER,
    target_inset = TARGET_INSET,
    target_out = TARGET_OUT,
    last_ctx = nil,
    home_id = nil,
    away_id = nil,
    -- Runtime kickoff state machine
    phase = "IDLE", -- IDLE | ARMED_KO | ARMED_LAUNCH | HIGH_PRESS
    ko_side = nil,  -- 0=H, 1=A
    ko_dir = 1,
    ko_team = nil,
    kicker_pid = nil,
    armed_pid = nil,
    flank = 1,      -- alternates +1 / -1 each kickoff
    phase_frame = 0,
    last_kick_hits = 0,
    last_eval_hits = 0,
    last_angle = 0.0,
    runs = 0,
    saved_889c = nil, -- saved 11 u32s (44 bytes) from w-copy before press
    saved_889c_addr = nil,
    saved_889c_m = nil,
    saved_889c_side = nil,
    idle_div = 0,
}

for k, v in pairs(DEFAULT_TEAMS) do state.teams[k] = v; state.team_count = state.team_count + 1 end

local function logf(fmt, ...)
    if log then log("[Fox-Kickoff] " .. string.format(fmt, ...)) end
end

local function ensure_ffi()
    if not ffi and require then
        local ok, lib = pcall(require, "ffi")
        if ok and lib then ffi = lib end
    end
    if not ffi then return false end
    local need_decl = true
    if has_real_pcall and ffi.C then
        local ok_va, va = pcall(function() return ffi.C.VirtualAlloc end)
        if ok_va and va ~= nil then need_decl = false end
    end
    if need_decl then
        pcall(function()
            ffi.cdef[[void* VirtualAlloc(void* lpAddress, size_t dwSize, uint32_t flAllocationType, uint32_t flProtect);]]
        end)
    end
    return ffi.C ~= nil
end

local function to_num(v)
    if type(v) == "number" then return v end
    if ffi ~= nil and v ~= nil then
        local ok, n = pcall(function() return tonumber(ffi.cast("uint64_t", v)) end)
        if ok and n then return n end
    end
    return tonumber(v)
end

local function get_base()
    if memory and memory.base_address then
        local b = to_num(memory.base_address)
        if b and b > 0x10000 then return b end
    end
    if memory and memory.get_process_info then
        local ok, info = pcall(memory.get_process_info)
        if ok and info and info.base then
            local b = to_num(info.base)
            if b and b > 0x10000 then return b end
        end
    end
    return 0x140000000
end

-- ReadProcessMemory returns failure on a freed page; memory.read would crash the game.
local safe_read_fn
local function safe_read(addr, len)
    if safe_read_fn == nil then
        safe_read_fn = false
        if ensure_ffi() then
            pcall(ffi.cdef, [[int __stdcall ReadProcessMemory(void*, const void*, void*, size_t, size_t*);]])
            local rpm = ffi.C.ReadProcessMemory
            local proc = ffi.cast("void*", -1)
            local buf = ffi.new("uint8_t[3072]")
            local n = ffi.new("size_t[1]")
            safe_read_fn = function(a, l)
                if a < 65536 or a >= 0x7ffffffff000 or l < 1 or l > 3072 then return nil end
                if rpm(proc, ffi.cast("void*", a), buf, l, n) == 0 or tonumber(n[0]) ~= l then return nil end
                return ffi.string(buf, l)
            end
        end
    end
    if safe_read_fn then return safe_read_fn(addr, len) end
    return nil
end

local function r_u64(addr)
    local b = safe_read(addr, 8)
    if not b or #b ~= 8 then return 0 end
    return to_num(memory.unpack("u64", b)) or 0
end

local function r_u32(addr)
    local b = safe_read(addr, 4)
    if not b or #b ~= 4 then return 0 end
    return memory.unpack("u32", b)
end

local function r_i32(addr)
    local b = safe_read(addr, 4)
    if not b or #b ~= 4 then return 0 end
    return memory.unpack("i32", b)
end

local function r_f32(addr)
    local b = safe_read(addr, 4)
    if not b or #b ~= 4 then return 0.0 end
    return memory.unpack("f", b)
end

local function r_i8(addr)
    local b = safe_read(addr, 1)
    if not b or #b ~= 1 then return 0 end
    local v = string.byte(b, 1)
    if v >= 128 then return v - 256 end
    return v
end

local function r_vec3(addr)
    local b = safe_read(addr, 12)
    if not b or #b ~= 12 then return nil end
    return memory.unpack("f", string.sub(b, 1, 4)),
           memory.unpack("f", string.sub(b, 5, 8)),
           memory.unpack("f", string.sub(b, 9, 12))
end

local function ref_body(wrap, body_off)
    local res = r_u64(wrap + 16)
    if res == 0 then return 0 end
    local body = r_u64(res + 16)
    if body == 0 then return 0 end
    return body + body_off
end

local function read_human_owners(m)
    local p = ref_body(m + 0x168, 4)
    if p == 0 then return nil end
    local b = safe_read(p, 24 * 0x74)
    if not b or #b ~= 24 * 0x74 then return nil end
    local h, a = false, false
    for i = 0, 23 do
        local j = i * 0x74
        local f16 = string.sub(b, j + 17, j + 20)
        local b3 = string.byte(b, j + 4)
        local b13 = string.byte(b, j + 14)
        if (f16 ~= "\xff\xff\xff\xff" or b3 ~= 0) and b13 == 0 then
            local s = string.byte(b, j + 1)
            if s == 0 then h = true
            elseif s == 2 then a = true end
        end
    end
    return (h and 1 or 0) + (a and 2 or 0)
end

local function load_team_list(ctx)
    if not io or not io.open then return 0 end
    local dir = (ctx and ctx.sider_dir) or (state.last_ctx and state.last_ctx.sider_dir) or ""
    if dir ~= "" and dir:sub(-1) ~= "\\" and dir:sub(-1) ~= "/" then dir = dir .. "\\" end
    local path = dir .. "modules\\Fox_KickoffRoutine_teams.txt"
    local ok, f = pcall(io.open, path, "r")
    if not ok or not f then return 0 end
    local custom = {}
    local count = 0
    local new_power = nil
    local new_inset = nil
    local new_out = nil
    for line in f:lines() do
        local body = string.match(line, "^([^#;]*)") or ""
        local k, v = string.match(body, "^%s*([%w_]+)%s*=%s*([%d%.]+)%s*$")
        if k and v then
            local num = tonumber(v)
            if k == "power" and num and num >= 0.6 and num <= 2.0 then new_power = num
            elseif k == "target_inset" and num and num >= -2.0 and num <= 15.0 then new_inset = num
            elseif k == "target_out" and num and num >= 0.0 and num <= 6.0 then new_out = num end
        else
            local clean = string.match(body, "^%s*(%d+)%s*$")
            if clean then
                local tid = tonumber(clean)
                if tid and tid > 0 and not custom[tid] then
                    custom[tid] = true
                    count = count + 1
                end
            end
        end
    end
    f:close()
    if new_power then state.power = new_power end
    if new_inset then state.target_inset = new_inset end
    if new_out then state.target_out = new_out end
    if count > 0 then
        state.teams = custom
        state.team_count = count
        logf("Loaded %d team IDs (power=%.2f inset=%.1f out=%.1f) from %s", count, state.power, state.target_inset, state.target_out, path)
    else
        logf("Config reloaded (power=%.2f inset=%.1f out=%.1f); keeping %d default teams", state.power, state.target_inset, state.target_out, state.team_count)
    end
    return count
end

-- Exact x64 codecave 1 (at cave + 0x000, replaces 17B @ 0x211EED6):
--   +0x00: 48 8B 01                 mov  rax, [rcx]
--   +0x03: 48 8D 51 0C              lea  rdx, [rcx + 0x0C]
--   +0x07: 4C 8B C7                 mov  r8, rdi
--   +0x0A: FF 50 10                 call qword ptr [rax + 0x10]
--   +0x0D: 50                       push rax
--   +0x0E: 51                       push rcx
--   +0x0F: 52                       push rdx
--   +0x10: 48 8D 05 E9 00 00 00     lea  rax, [rip + 0xE9]       ; -> cave + 0x100
--   +0x17: 8B 08                    mov  ecx, [rax]              ; armed_pid
--   +0x19: 83 F9 FF                 cmp  ecx, -1
--   +0x1C: 74 22                    je   skip (+0x40)
--   +0x1E: 48 85 FF                 test rdi, rdi
--   +0x21: 74 1D                    je   skip (+0x40)
--   +0x23: 48 8B 17                 mov  rdx, [rdi]
--   +0x26: 48 85 D2                 test rdx, rdx
--   +0x29: 74 15                    je   skip (+0x40)
--   +0x2B: 3B 0A                    cmp  ecx, [rdx]              ; player_id == armed_pid?
--   +0x2D: 75 11                    jne  skip (+0x40)
--   +0x2F: C7 43 0C 05 00 00 00     mov  dword ptr [rbx+0x0C], 5 ; Decision.kind = CLEAR
--   +0x36: 8B 48 08                 mov  ecx, [rax + 0x08]       ; angle_deg bits
--   +0x39: 89 4B 14                 mov  [rbx + 0x14], ecx       ; Decision.angle = angle_deg
--   +0x3C: F0 FF 40 10              lock inc dword ptr [rax+0x10]; eval_hits++
--   +0x40: 5A                       pop  rdx
--   +0x41: 59                       pop  rcx
--   +0x42: 58                       pop  rax
--   +0x43: 48 8B 4F 20              mov  rcx, [rdi + 0x20]
--   +0x47: FF 25 03 00 00 00        jmp  qword ptr [rip + 0x03]  ; -> +0x50
--   +0x4D: 90 90 90                 pad to +0x50
--   +0x50: u64 ret1_addr
local function build_cave1(ret1)
    return "\x48\x8b\x01"
        .. "\x48\x8d\x51\x0c"
        .. "\x4c\x8b\xc7"
        .. "\xff\x50\x10"
        .. "\x50\x51\x52"
        .. "\x48\x8d\x05\xe9\x00\x00\x00"
        .. "\x8b\x08"
        .. "\x83\xf9\xff"
        .. "\x74\x22"
        .. "\x48\x85\xff"
        .. "\x74\x1d"
        .. "\x48\x8b\x17"
        .. "\x48\x85\xd2"
        .. "\x74\x15"
        .. "\x3b\x0a"
        .. "\x75\x11"
        .. "\xc7\x43\x0c\x05\x00\x00\x00"
        .. "\x8b\x48\x08"
        .. "\x89\x4b\x14"
        .. "\xf0\xff\x40\x10"
        .. "\x5a\x59\x58"
        .. "\x48\x8b\x4f\x20"
        .. "\xff\x25\x03\x00\x00\x00"
        .. "\x90\x90\x90"
        .. u64_bytes(ret1)
end

-- Exact x64 codecave 2 (at cave + 0x080, replaces 21B @ 0x97A726):
--   +0x00: 50                       push rax
--   +0x01: 51                       push rcx
--   +0x02: 48 8D 05 77 00 00 00     lea  rax, [rip + 0x77]       ; -> cave + 0x100 (0x80+0x09+0x77=0x100)
--   +0x09: 8B 08                    mov  ecx, [rax]              ; armed_pid
--   +0x0B: 83 F9 FF                 cmp  ecx, -1
--   +0x0E: 74 22                    je   normal (+0x32)
--   +0x10: 3B 4E 04                 cmp  ecx, [rsi + 4]          ; player_id == armed_pid?
--   +0x13: 75 1D                    jne  normal (+0x32)
--   +0x15: F3 0F 10 48 08           movss xmm1, [rax + 0x08]     ; override angle_deg
--   +0x1A: F3 0F 11 8F 60 0E 00 00  movss [rdi + 0xE60], xmm1
--   +0x22: 8B 48 0C                 mov  ecx, [rax + 0x0C]       ; override power (f32 bits)
--   +0x25: 89 8F 68 0E 00 00        mov  [rdi + 0xE68], ecx
--   +0x2B: F0 FF 40 14              lock inc dword ptr [rax+0x14]; kick_hits++
--   +0x2F: 59                       pop  rcx
--   +0x30: 58                       pop  rax
--   +0x31: 90                       nop (fall into tail? No: jump over normal!) -> let's use EB 15 at +0x2F? Simpler:
-- Better layout without extra jump:
--   +0x2F: 59 58                    pop rcx; pop rax
--   +0x31: EB 15                    jmp tail (+0x48)
--   +0x33: 59 58                    normal: pop rcx; pop rax
--   +0x35: F3 0F 11 8F 60 0E 00 00  movss [rdi + 0xE60], xmm1
--   +0x3D: C7 87 68 0E 00 00 00 00 80 3F  mov dword [rdi + 0xE68], 1.0f
--   +0x47: 90                       pad
--   +0x48: 48 8B CD                 tail: mov rcx, rbp
--   +0x4B: FF 25 00 00 00 00        jmp qword ptr [rip + 0x00]   ; -> +0x51
--   +0x51: u64 ret2_addr
local function build_cave2(ret2)
    return "\x50\x51"
        .. "\x48\x8d\x05\x77\x00\x00\x00"
        .. "\x8b\x08"
        .. "\x83\xf9\xff"
        .. "\x74\x23"
        .. "\x3b\x4e\x04"
        .. "\x75\x1e"
        .. "\xf3\x0f\x10\x48\x08"
        .. "\xf3\x0f\x11\x8f\x60\x0e\x00\x00"
        .. "\x8b\x48\x0c"
        .. "\x89\x8f\x68\x0e\x00\x00"
        .. "\xf0\xff\x40\x14"
        .. "\x59\x58"
        .. "\xeb\x14"
        .. "\x59\x58"
        .. "\xf3\x0f\x11\x8f\x60\x0e\x00\x00"
        .. "\xc7\x87\x68\x0e\x00\x00\x00\x00\x80\x3f"
        .. "\x48\x8b\xcd"
        .. "\xff\x25\x00\x00\x00\x00"
        .. u64_bytes(ret2)
end

local function build_hook1(addr) return "\xff\x25\x00\x00\x00\x00" .. u64_bytes(addr) .. "\x90\x90\x90" end -- 17B
local function build_hook2(addr) return "\xff\x25\x00\x00\x00\x00" .. u64_bytes(addr) .. "\x90\x90\x90\x90\x90\x90\x90" end -- 21B

local function disarm()
    if state.cave then
        pcall(memory.write, state.cave + DATA_OFF, u32_bytes(0xFFFFFFFF))
    end
    state.armed_pid = nil
end

local function arm_launch(pid, angle_deg, power)
    if not state.cave then return false end
    local d = state.cave + DATA_OFF
    pcall(memory.write, d + 0x04, u32_bytes(5) .. f32_bytes(angle_deg) .. f32_bytes(power))
    pcall(memory.write, d + 0x00, u32_bytes(pid))
    state.armed_pid = pid
    state.last_angle = angle_deg
    return r_u32(d + 0x00) == pid
end

local function restore_press_marks()
    -- Re-validate live MatchManager + TeamContext before writing (prevents TLSF UAF on return-to-menu)
    if state.saved_889c and state.saved_889c_addr and state.saved_889c_m and state.saved_889c_side ~= nil then
        local m = r_u64(state.base + MATCH_MGR_RVA)
        if m ~= 0 and m == state.saved_889c_m and r_u64(m + 0x28) == state.base + BALL_VT_RVA then
            local res = r_u64(m + 0x1910 + 0x28 * state.saved_889c_side + 16)
            if res ~= 0 then
                local tb = r_u64(res + 16)
                if tb ~= 0 and (tb + 0xC148 + 0x889C) == state.saved_889c_addr then
                    pcall(memory.write, state.saved_889c_addr, state.saved_889c)
                end
            end
        end
    end
    state.saved_889c = nil
    state.saved_889c_addr = nil
    state.saved_889c_m = nil
    state.saved_889c_side = nil
end

local function clear_press_marks_no_write()
    state.saved_889c = nil
    state.saved_889c_addr = nil
    state.saved_889c_m = nil
    state.saved_889c_side = nil
end

local function reset_sm()
    disarm()
    restore_press_marks()
    state.phase = "IDLE"
    state.ko_side = nil
    state.ko_team = nil
    state.kicker_pid = nil
    state.armed_pid = nil
end

local function is_hooked() return state.hooked1 and state.hooked2 end

function M.rollback()
    reset_sm()
    local a1 = state.base + HOOK1_RVA
    local a2 = state.base + HOOK2_RVA
    local ok_all = true
    if state.hooked1 and state.cave then
        if memory.read(a1, #ORIG1) ~= build_hook1(state.cave + CAVE1_OFF) then
            state.status = "conflict"
            state.note = "Hook 1 changed externally"
            ok_all = false
        else
            local ok = pcall(memory.write, a1, ORIG1)
            if ok and memory.read(a1, #ORIG1) == ORIG1 then state.hooked1 = false else ok_all = false end
        end
    end
    if state.hooked2 and state.cave then
        if memory.read(a2, #ORIG2) ~= build_hook2(state.cave + CAVE2_OFF) then
            state.status = "conflict"
            state.note = "Hook 2 changed externally"
            ok_all = false
        else
            local ok = pcall(memory.write, a2, ORIG2)
            if ok and memory.read(a2, #ORIG2) == ORIG2 then state.hooked2 = false else ok_all = false end
        end
    end
    if ok_all then
        state.status = "stock"
        state.note = "Stock restored (17B+21B)"
        logf("Rolled back Hook 1 & Hook 2 to stock.")
    end
    return ok_all
end

function M.apply()
    if is_hooked() then return true end
    local a1 = state.base + HOOK1_RVA
    local a2 = state.base + HOOK2_RVA
    if not state.hooked1 and memory.read(a1, #ORIG1) ~= ORIG1 then
        state.status = "conflict"
        state.note = string.format("Hook 1 mismatch (+0x%X)", HOOK1_RVA)
        logf("GUARD FAILED at Hook 1 0x%X", a1)
        return false
    end
    if not state.hooked2 and memory.read(a2, #ORIG2) ~= ORIG2 then
        state.status = "conflict"
        state.note = string.format("Hook 2 mismatch (+0x%X)", HOOK2_RVA)
        logf("GUARD FAILED at Hook 2 0x%X", a2)
        return false
    end
    if not state.cave then
        if not ensure_ffi() then
            state.status = "error"
            state.note = "FFI unavailable"
            return false
        end
        local ptr = ffi.C.VirtualAlloc(nil, 4096, 0x3000, 0x40)
        if ptr == nil then
            state.status = "error"
            state.note = "VirtualAlloc failed"
            return false
        end
        state.cave = to_num(ptr)
        if not state.cave or state.cave == 0 then
            state.status = "error"
            state.note = "Bad cave address"
            return false
        end
    end
    local c1 = build_cave1(state.base + RET1_RVA)
    local c2 = build_cave2(state.base + RET2_RVA)
    local init_data = u32_bytes(0xFFFFFFFF) .. u32_bytes(5) .. f32_bytes(90.0) .. f32_bytes(LAUNCH_POWER) .. u32_bytes(0) .. u32_bytes(0)
    memory.write(state.cave + CAVE1_OFF, c1)
    memory.write(state.cave + CAVE2_OFF, c2)
    memory.write(state.cave + DATA_OFF, init_data)
    if memory.read(state.cave + CAVE1_OFF, #c1) ~= c1 or memory.read(state.cave + CAVE2_OFF, #c2) ~= c2 then
        state.status = "error"
        state.note = "Cave verify failed"
        return false
    end
    local h1 = build_hook1(state.cave + CAVE1_OFF)
    local h2 = build_hook2(state.cave + CAVE2_OFF)
    if #h1 ~= #ORIG1 or #h2 ~= #ORIG2 then
        state.status = "error"
        state.note = "Bad hook len"
        return false
    end
    if not state.hooked1 then
        local ok = pcall(memory.write, a1, h1)
        if not ok or memory.read(a1, #ORIG1) ~= h1 then
            pcall(memory.write, a1, ORIG1)
            state.status = "error"
            state.note = "Hook 1 write failed"
            return false
        end
        state.hooked1 = true
    end
    if not state.hooked2 then
        local ok = pcall(memory.write, a2, h2)
        if not ok or memory.read(a2, #ORIG2) ~= h2 then
            pcall(memory.write, a2, ORIG2)
            M.rollback()
            state.status = "error"
            state.note = "Hook 2 write failed (both rolled back)"
            return false
        end
        state.hooked2 = true
    end
    state.status = "active"
    state.note = "Ready"
    logf("Hooks active: H1=0x%X H2=0x%X cave=0x%X", a1, a2, state.cave)
    return true
end

local function wrap360(deg)
    deg = deg % 360.0
    if deg < 0.0 then deg = deg + 360.0 end
    return deg
end

-- Exact game angle convention verified from 0x45DFA8 (atan2(dx, dz) * rad2deg wrapped to [0, 360))
local function calc_corner_angle(bx, bz, ko_dir, flank, half_len, half_wid)
    local tx = ko_dir * (half_len - state.target_inset)
    local tz = flank * (half_wid + state.target_out)
    local dx = tx - bx
    local dz = tz - bz
    return wrap360(math.atan2(dx, dz) * (180.0 / math.pi))
end

local function in_kickoff_shape(m, side, dir)
    for pid = 0, 21 do
        local pm = ref_body(m + 0x1DC0 + 40 * pid, 4)
        if pm == 0 then return false end
        local px = r_vec3(pm + 0x55C)
        if not px then return false end
        local own = ((pid >= 11) and 1 or 0) == side
        if own and px * dir > 1.5 then return false end
        if not own and px * dir < -1.5 then return false end
    end
    return true
end

local function apply_corner_press(m, ko_side, ko_dir, flank, half_len, half_wid)
    local res = r_u64(m + 0x1910 + 0x28 * ko_side + 16)
    if res == 0 then return end
    local tb = r_u64(res + 16)
    if tb == 0 then return end
    local w_addr = tb + 0xC148 + 0x889C
    if not state.saved_889c then
        local orig = safe_read(w_addr, 44)
        if not orig or #orig ~= 44 then return end
        state.saved_889c = orig
        state.saved_889c_addr = w_addr
        state.saved_889c_m = m
        state.saved_889c_side = ko_side
    end
    -- Score opponent players closest to target corner flag
    local opp_side = 1 - ko_side
    local tx = ko_dir * (half_len - state.target_inset)
    local tz = flank * (half_wid + state.target_out)
    local opps = {}
    for slot = 1, 10 do
        local pid = opp_side * 11 + slot
        local pm = ref_body(m + 0x1DC0 + 40 * pid, 4)
        if pm ~= 0 then
            local px, _, pz = r_vec3(pm + 0x55C)
            if px then
                local d2 = (px - tx) * (px - tx) + (pz - tz) * (pz - tz)
                opps[#opps + 1] = { pid = pid, d2 = d2 }
            end
        end
    end
    table.sort(opps, function(a, b) return a.d2 < b.d2 end)
    -- Assign top 4 nearest forward/midfielders (slots 4..10) to mark top 4 corner-side opponents
    local marks = {}
    for i = 1, 11 do
        marks[i] = memory.unpack("u32", string.sub(state.saved_889c, (i - 1) * 4 + 1, i * 4))
    end
    local used = {}
    local assigned = 0
    for k = 1, math.min(4, #opps) do
        local opp = opps[k]
        local best_slot, best_d2 = nil, 1e12
        for slot = 4, 10 do
            if not used[slot + 1] then
                local pid = ko_side * 11 + slot
                local pm = ref_body(m + 0x1DC0 + 40 * pid, 4)
                if pm ~= 0 then
                    local px, _, pz = r_vec3(pm + 0x55C)
                    if px then
                        local d2 = (px - tx) * (px - tx) + (pz - tz) * (pz - tz)
                        if d2 < best_d2 then best_d2 = d2; best_slot = slot + 1 end
                    end
                end
            end
        end
        if best_slot then
            marks[best_slot] = opp.pid
            used[best_slot] = true
            assigned = assigned + 1
        end
    end
    if assigned > 0 then
        local chunks = {}
        for i = 1, 11 do chunks[i] = u32_bytes(marks[i]) end
        pcall(memory.write, w_addr, table.concat(chunks))
        logf("Corner press active: assigned %d markers near (%.1f, %.1f)", assigned, tx, tz)
    end
end

function M.context_reset(ctx)
    state.home_id = nil
    state.away_id = nil
    disarm()
    clear_press_marks_no_write()
    state.phase = "IDLE"
    state.ko_side = nil
    state.ko_team = nil
    state.kicker_pid = nil
    state.armed_pid = nil
end

function M.set_teams(ctx, home, away)
    state.home_id = home
    state.away_id = away
    clear_press_marks_no_write()
    reset_sm()
end

function M.display_frame(ctx)
    if not state.enabled or not is_hooked() or not state.cave then return end
    if state.phase == "IDLE" then
        state.idle_div = (state.idle_div + 1) % 6
        if state.idle_div ~= 0 then return end
    end
    local hid = ctx and ctx.home_team
    local aid = ctx and ctx.away_team
    if not hid or not aid then
        M.context_reset(ctx)
        return
    end
    if not state.teams[hid] and not state.teams[aid] then return end

    local m = r_u64(state.base + MATCH_MGR_RVA)
    if m == 0 or r_u64(m + 0x28) ~= state.base + BALL_VT_RVA then return end

    local b = ref_body(m + 0x28, 4)
    local mi = ref_body(m + 0x258, 8)
    local a = ref_body(m + 0x2950, 8)
    if b == 0 or mi == 0 or a == 0 then return end

    local bx, _, bz = r_vec3(b + 0x88)
    local vx, _, vz = r_vec3(b + 0x2948)
    if not bx or not vx then return end
    local frame = r_i32(mi + 0x1198)
    local ctrl = r_i32(a + 0x2601C)
    local dist0 = math.sqrt(bx * bx + bz * bz)
    local spd = math.sqrt(vx * vx + vz * vz)

    local pitch = r_u64(m + 0x2AA8)
    local half_len = (pitch ~= 0) and r_f32(pitch + 0x10) or 52.5
    local half_wid = (pitch ~= 0) and r_f32(pitch + 0x14) or 34.0
    if half_len < 40.0 or half_len > 65.0 then half_len = 52.5 end
    if half_wid < 25.0 or half_wid > 45.0 then half_wid = 34.0 end

    local eval_hits = r_u32(state.cave + DATA_OFF + 0x10)
    local kick_hits = r_u32(state.cave + DATA_OFF + 0x14)

    if state.phase == "IDLE" then
        if dist0 < 1.5 and spd < 0.8 and ctrl >= 0 and ctrl <= 21 then
            local side = (ctrl >= 11) and 1 or 0
            local tid = (side == 0) and hid or aid
            if state.teams[tid] then
                local own = read_human_owners(m)
                local is_cpu = (own ~= nil) and ((side == 0 and (own == 0 or own == 2)) or (side == 1 and (own == 0 or own == 1)))
                if is_cpu then
                    local tr = ref_body(m + 0x1910 + 0x28 * side, 4)
                    local d = (tr ~= 0) and r_i8(tr + 0x254) or (side == 0 and 1 or -1)
                    if d ~= 1 and d ~= -1 then d = (side == 0 and 1 or -1) end
                    if not in_kickoff_shape(m, side, d) then return end
                    state.phase = "ARMED_KO"
                    state.ko_side = side
                    state.ko_dir = d
                    state.ko_team = tid
                    state.kicker_pid = ctrl
                    state.phase_frame = frame
                    state.flank = -state.flank
                    state.note = string.format("KO armed (T%d dir=%+d)", tid, d)
                    logf("Kickoff detected: side=%d team=%d dir=%+d kicker=%d flank=%+d", side, tid, d, ctrl, state.flank)
                end
            end
        end
    elseif state.phase == "ARMED_KO" then
        if frame - state.phase_frame > ARM_TIMEOUT_FRAMES then
            reset_sm()
            state.note = "KO timeout (idle)"
            return
        end
        if dist0 > 2.5 then
            local recv = nil
            if ctrl >= 0 and ctrl <= 21 then
                local cside = (ctrl >= 11) and 1 or 0
                if cside ~= state.ko_side then
                    reset_sm()
                    state.note = "KO lost (idle)"
                    return
                end
                if ctrl ~= state.kicker_pid then recv = ctrl end
            end
            if not recv then
                -- Fallback: pick closest teammate to ball if ball is moving back
                local best_d2 = 16.0
                for s = 1, 10 do
                    local pid = state.ko_side * 11 + s
                    if pid ~= state.kicker_pid then
                        local pm = ref_body(m + 0x1DC0 + 40 * pid, 4)
                        if pm ~= 0 then
                            local px, _, pz = r_vec3(pm + 0x55C)
                            if px then
                                local d2 = (px - bx) * (px - bx) + (pz - bz) * (pz - bz)
                                if d2 < best_d2 then best_d2 = d2; recv = pid end
                            end
                        end
                    end
                end
            end
            if recv then
                local ang = calc_corner_angle(bx, bz, state.ko_dir, state.flank, half_len, half_wid)
                state.last_eval_hits = eval_hits
                state.last_kick_hits = kick_hits
                if arm_launch(recv, ang, state.power) then
                    state.phase = "ARMED_LAUNCH"
                    state.phase_frame = frame
                    state.note = string.format("Launch p%d -> %.0f deg @ %.2f", recv, ang, state.power)
                    logf("Touch 2 armed: pid=%d ball=(%.1f,%.1f) -> corner_ang=%.1f deg power=%.2f", recv, bx, bz, ang, state.power)
                end
            end
        end
    elseif state.phase == "ARMED_LAUNCH" then
        local kicked = (kick_hits > state.last_kick_hits) or (bx * state.ko_dir > 20.0)
        local opp_got = (ctrl >= 0 and ctrl <= 21) and (((ctrl >= 11) and 1 or 0) ~= state.ko_side)
        if kicked then
            disarm()
            state.runs = state.runs + 1
            state.phase = "HIGH_PRESS"
            state.phase_frame = frame
            apply_corner_press(m, state.ko_side, state.ko_dir, state.flank, half_len, half_wid)
            state.note = string.format("Corner press (#%d, %.0f deg)", state.runs, state.last_angle)
            logf("Launch fired (eval+%d kick+%d); entering corner press.", eval_hits - state.last_eval_hits, kick_hits - state.last_kick_hits)
        elseif opp_got or (frame - state.phase_frame > LAUNCH_TIMEOUT_FRAMES) then
            reset_sm()
            state.note = opp_got and "Lost before launch" or "Launch timeout"
            logf("Launch aborted: %s", state.note)
        else
            -- Keep corner angle fresh as receiver carries ball slightly before striking
            local ang = calc_corner_angle(bx, bz, state.ko_dir, state.flank, half_len, half_wid)
            if state.armed_pid and state.cave then
                pcall(memory.write, state.cave + DATA_OFF + 0x08, f32_bytes(ang))
                state.last_angle = ang
            end
        end
    elseif state.phase == "HIGH_PRESS" then
        local broken = (bx * state.ko_dir < -5.0)
        local expired = (frame - state.phase_frame > PRESS_FRAMES)
        local reset_ko = (dist0 < 1.0 and spd < 0.3)
        if broken or expired or reset_ko then
            restore_press_marks()
            state.phase = "IDLE"
            state.note = string.format("Ready (runs=%d)", state.runs)
            logf("Corner press ended (%s).", broken and "broken" or (reset_ko and "deadball" or "timer"))
        end
    end
end

function M.key_down(ctx, key)
    if key == VK_INSERT then
        state.enabled = not state.enabled
        if not state.enabled then reset_sm() end
        state.note = state.enabled and "Enabled" or "Paused"
        logf("Routine %s", state.enabled and "ENABLED" or "PAUSED")
    elseif key == VK_DELETE then
        if state.hooked1 or state.hooked2 then
            M.rollback()
        else
            M.apply()
        end
    elseif key == VK_HOME then
        local n = load_team_list(ctx or state.last_ctx)
        state.note = string.format("Reloaded (%d teams, p=%.2f)", state.team_count, state.power)
    elseif key == VK_END then
        state.power_idx = (state.power_idx % #POWER_PRESETS) + 1
        state.power = POWER_PRESETS[state.power_idx]
        state.note = string.format("Power -> %.2f", state.power)
        logf("Launch power cycled to %.2f", state.power)
    end
end

function M.overlay_on(ctx)
    local on_s = (state.enabled and is_hooked()) and "ON" or "OFF"
    return string.format("Kickoff Routine  [%s]   Power %.2f  |  %d teams\n[Ins] Toggle   [Del] Hook   [Home] Reload   [End] Power", on_s, state.power, state.team_count)
end

function M.init(ctx)
    state.last_ctx = ctx
    state.base = get_base()
    local env = detect_env(state.base, ctx and ctx.exe_name)
    if not env then
        state.status = "unsupported"
        state.note = "Unrecognized EXE bytes"
        logf("Unsupported EXE (%s); no hooks applied.", tostring(ctx and ctx.exe_name))
        return
    end
    load_team_list(ctx)
    ctx.register("context_reset", M.context_reset)
    ctx.register("set_teams", M.set_teams)
    ctx.register("display_frame", M.display_frame)
    ctx.register("key_down", M.key_down)
    ctx.register("overlay_on", M.overlay_on)
    M.apply()
end

return M
