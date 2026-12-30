-- Movement Project 2.0 | Independent submodule: Fox_DefenderGear.lua
-- Extracted from: Fox_Movement.lua :: Fox_CarryLab :: Fox_DefenderGear.lua (do NOT enable alongside its parent consolidated Fox_* module)
-- Fox_DefenderGear.lua v0.1.0 - Sequential manual-gear movement governor for off-ball defenders
-- Enforces 1 -> 2 -> 3 -> 4 -> 3 -> 2 -> 1 gear transitions (no skipping!) on target lead distance,
-- letting FL_2027.exe play real Walk -> Jog -> Run -> Dash animations with zero foot sliding.
-- Does NOT modify FL_2027.exe on disk, dt18, FHE, or ParallelMark (0x9575F9).
--
-- Hook: FL_2027.exe + 0x957608 (15B epilogue right after ParallelMark's 0x9575F9 hook -> 0x957617)
--       Registers verified: rdi = float[3]* target, [rsi+4] = pid (0..21), r12 = MatchInfo*
-- Controls:
--   [F8] Toggle DefenderGear ON / OFF (passthru to native targets when OFF)
--   [F7] Cycle feel preset: Standard (10t) -> Heavy (14t) -> Crisp (7t)

local M = { version = "0.1.0" }

local ffi = _G.ffi or ffi
local memory = _G.memory or memory
local pcall = pcall or _G.pcall or function(fn, ...) return true, fn(...) end

local HOOK_RVA = 0x957608
local RET_RVA  = 0x957617
local ORIG_15  = "\x0f\x28\xb4\x24\xb0\x00\x00\x00\x48\x81\xc4\xc8\x00\x00\x00"
local ENV_CFGS = {
    fl27 = {
        label = "FL27", hook = 0x957608, ret = 0x957617,
        mgr = 0x36f3dc8, check = 0x7a4e50,
        ball_vt = 0x259afb0, state_vt = 0x25969b8, ai_vt = 0x259d590,
        owners_vt = 0x2597558, slot_vt = 0x2596cd8, pm_vt = 0x259b150,
    },
    steam = {
        label = "Steam10702", hook = 0x957ca8, ret = 0x957cb7,
        mgr = 0x3702208, check = 0x7a5700,
        ball_vt = 0x25a4090, state_vt = 0x259fa98, ai_vt = 0x25a6670,
        owners_vt = 0x25a0638, slot_vt = 0x259fdb8, pm_vt = 0x25a4230,
    },
}
local ec = ENV_CFGS.fl27
local CAVE_CODE = "\x41\x52\x4c\x8d\x15\xf7\x01\x00\x00\x9c\x50\x51\x52\x41\x50\x41\x51\x48\x83\xec\x20\x0f\x11\x04\x24\x0f\x11\x4c\x24\x10\x4d\x39\x22\x0f\x85\xb3\x00\x00\x00\x41\x83\xbc\x24\x6c\x11\x00\x00\x01\x0f\x85\xa4\x00\x00\x00\x8b\x4e\x04\x83\xf9\x15\x0f\x87\x98\x00\x00\x00\x41\x8b\x94\x24\x98\x11\x00\x00\x44\x8b\xc1\x49\xc1\xe0\x04\x4d\x01\xd0\xf3\x0f\x10\x07\xf3\x0f\x10\x4f\x08\xf3\x41\x0f\x11\x80\x00\x02\x00\x00\xf3\x41\x0f\x11\x88\x04\x02\x00\x00\x41\x89\x90\x08\x02\x00\x00\x41\xff\x80\x0c\x02\x00\x00\x41\x8b\x42\x10\xa8\x01\x0f\x85\x51\x00\x00\x00\x44\x8b\xca\x45\x2b\x4a\x14\x41\x83\xf9\x03\x0f\x87\x40\x00\x00\x00\x41\x83\x78\x28\x00\x0f\x84\x35\x00\x00\x00\xf3\x41\x0f\x10\x40\x20\xf3\x41\x0f\x10\x48\x24\x0f\x2e\xc0\x0f\x8a\x20\x00\x00\x00\x0f\x2e\xc9\x0f\x8a\x17\x00\x00\x00\x41\x3b\x42\x10\x0f\x85\x0d\x00\x00\x00\xf3\x0f\x11\x07\xf3\x0f\x11\x4f\x08\x41\x89\x50\x2c\x0f\x10\x04\x24\x0f\x10\x4c\x24\x10\x48\x83\xc4\x20\x41\x59\x41\x58\x5a\x59\x58\x9d\x41\x5a\x0f\x28\xb4\x24\xb0\x00\x00\x00\x48\x81\xc4\xc8\x00\x00\x00\xff\x25\x02\x01\x00\x00"

local DATA_OFF   = 0x200 -- relative to cave base
local OUT_OFF    = 0x020 -- relative to data base (22 * 16B)
local RAW_OFF    = 0x200 -- relative to data base (22 * 16B)

local VK_F7 = 0x76
local VK_F8 = 0x77

local PRESETS = {
    { name = "Standard", dwell_up = 10, dwell_down = 10, duel_m = 3.0 },
    { name = "Heavy",    dwell_up = 14, dwell_down = 13, duel_m = 2.6 },
    { name = "Crisp",    dwell_up = 7,  dwell_down = 7,  duel_m = 3.4 },
}

-- Distance-to-gear thresholds with hysteresis (no boundary buzz)
local UP_DIST   = { 2.0, 4.3, 8.0 } -- 1->2, 2->3, 3->4
local DOWN_DIST = { 1.5, 3.6, 7.0 } -- 2->1, 3->2, 4->3
-- Upshift leash (meters from player along true target vector)
local LEASH = { 1.6, 3.4, 6.2, 999.0 }
-- Downshift coast runway (meters along current heading when v > 0.9 m/s)
local COAST = { 0.0, 1.4, 2.8, 4.5 }

local base = 0
local cave = nil
local data = nil
local patch = nil
local hooked = false
local enabled = true
local faulted = false
local preset_idx = 1
local seq = 0
local rpm_read = nil
local note = "init"

local st = {}        -- per pid state: gear, changed, px, pz, vx, vz, last_t
local last_mi = 0
local last_tick = nil
local last_sign = nil
local last_log = 0
local stats = {
    active = 0, overrides = 0, ups = 0, downs = 0, skips = 0,
    g = { 0, 0, 0, 0 }, raw_hits = 0, exempt = 0,
}

local function logf(fmt, ...)
    if log then log("[Fox-DefGear] " .. string.format(fmt, ...)) end
end

local function ensure_ffi()
    if not ffi and require then
        local ok, lib = pcall(require, "ffi")
        if ok and lib then ffi = lib end
    end
    if not ffi then return false end
    pcall(function()
        if not ffi.C or not pcall(function() return ffi.C.VirtualAlloc end) then
            ffi.cdef[[void* VirtualAlloc(void* lpAddress, size_t dwSize, uint32_t flAllocationType, uint32_t flProtect);]]
        end
        ffi.cdef[[int __stdcall ReadProcessMemory(void*, const void*, void*, size_t, size_t*);]]
    end)
    return ffi.C ~= nil
end

local function to_num(v)
    if type(v) == "number" then return v end
    if ffi and v ~= nil then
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

local function valid(p) return p and p >= 65536 and p < 0x7ffffffff000 end
local function u32_b(v) return memory.pack("u32", v) end
local function u64_b(v) return memory.pack("u64", v) end
local function f32_b(v) return memory.pack("f", v) end

local dg_read_raw, dg_void_t
local dg_b = {}
local function dg_u64_u32p(u32p, byte_off)
    local k = byte_off * 0.25
    local lo, hi = u32p[k], u32p[k + 1]
    if hi >= 2147483648 then hi = hi - 4294967296 end
    return lo + hi * 4294967296
end
local function safe_read(a, len)
    if not rpm_read then
        if not ensure_ffi() then return nil end
        local rpm, proc = ffi.C.ReadProcessMemory, ffi.cast("void*", -1)
        local buf, n = ffi.new("uint8_t[3072]"), ffi.new("size_t[1]")
        local tmp_buf = ffi.new("uint8_t[8]")
        dg_void_t = ffi.typeof and ffi.typeof("void*") or "void*"
        if type(buf) == "cdata" then
            dg_b.buf = buf
            dg_b.buf_u8 = ffi.cast("const uint8_t*", buf)
            dg_b.buf_i32 = ffi.cast("const int32_t*", buf)
            dg_b.buf_u32 = ffi.cast("const uint32_t*", buf)
            dg_b.buf_f32 = ffi.cast("const float*", buf)
            dg_b.tmp_buf = tmp_buf
            dg_b.tmp_u8 = ffi.cast("uint8_t*", tmp_buf)
            dg_b.tmp_i32 = ffi.cast("const int32_t*", tmp_buf)
            dg_b.tmp_u32 = ffi.cast("const uint32_t*", tmp_buf)
            dg_b.tmp_f32 = ffi.cast("const float*", tmp_buf)
        end
        dg_read_raw = function(p, l)
            if not valid(p) or l < 1 or l > 3072 then return nil end
            if rpm(proc, ffi.cast(dg_void_t, p), buf, l, n) == 0 or tonumber(n[0]) ~= l then return nil end
            return buf
        end
        rpm_read = function(p, l)
            if dg_read_raw(p, l) then return ffi.string(buf, l) end
            return nil
        end
        if jit and jit.off then
            pcall(jit.off, dg_read_raw, true)
            pcall(jit.off, rpm_read, true)
        end
    end
    return rpm_read(a, len)
end

local function r_i64(a)
    if dg_read_raw and dg_b.buf_u32 then return dg_read_raw(a, 8) and dg_u64_u32p(dg_b.buf_u32, 0) or 0 end
    local b = safe_read(a, 8)
    if not b then return 0 end
    return to_num(memory.unpack("i64", b)) or 0
end
local function r_u64(a)
    if dg_read_raw and dg_b.buf_u32 then
        if not dg_read_raw(a, 8) then return 0 end
        return dg_b.buf_u32[0] + dg_b.buf_u32[1] * 4294967296
    end
    local b = safe_read(a, 8)
    if not b then return 0 end
    return to_num(memory.unpack("u64", b)) or 0
end
local function r_u32(a)
    if dg_read_raw and dg_b.buf_u32 then return dg_read_raw(a, 4) and dg_b.buf_u32[0] or 0 end
    local b = safe_read(a, 4)
    if not b then return 0 end
    return memory.unpack("u32", b) or 0
end
local function r_i32(a)
    if dg_read_raw and dg_b.buf_i32 then return dg_read_raw(a, 4) and dg_b.buf_i32[0] or 0 end
    local b = safe_read(a, 4)
    if not b then return 0 end
    return memory.unpack("i32", b) or 0
end
local function unp(b, off, fmt)
    if dg_b.tmp_u8 then
        if type(b) == "cdata" and b == dg_b.buf then
            if off % 4 == 0 then
                if fmt == "i64" then return dg_u64_u32p(dg_b.buf_u32, off)
                elseif fmt == "u64" then local k = off * 0.25; return dg_b.buf_u32[k] + dg_b.buf_u32[k + 1] * 4294967296
                elseif fmt == "u32" then return dg_b.buf_u32[off * 0.25]
                elseif fmt == "f" then return dg_b.buf_f32[off * 0.25]
                else return dg_b.buf_i32[off * 0.25] end
            end
            local tu, u8 = dg_b.tmp_u8, dg_b.buf_u8
            local n = (fmt == "i64" or fmt == "u64") and 8 or 4
            for j = 0, n - 1 do tu[j] = u8[off + j] end
            if fmt == "i64" then return dg_u64_u32p(dg_b.tmp_u32, 0)
            elseif fmt == "u64" then return dg_b.tmp_u32[0] + dg_b.tmp_u32[1] * 4294967296
            elseif fmt == "u32" then return dg_b.tmp_u32[0]
            elseif fmt == "f" then return dg_b.tmp_f32[0]
            else return dg_b.tmp_i32[0] end
        elseif type(b) == "string" then
            if fmt == "i64" or fmt == "u64" then
                local b0,b1,b2,b3,b4,b5,b6,b7 = b:byte(off+1, off+8)
                if not b7 then return nil end
                local lo = b0+b1*256+b2*65536+b3*16777216
                local hi = b4+b5*256+b6*65536+b7*16777216
                if fmt == "i64" and hi >= 2147483648 then hi = hi - 4294967296 end
                return lo + hi * 4294967296
            elseif fmt == "f" then
                local b0,b1,b2,b3 = b:byte(off+1, off+4)
                if not b3 then return nil end
                local tu = dg_b.tmp_u8
                tu[0]=b0; tu[1]=b1; tu[2]=b2; tu[3]=b3
                return dg_b.tmp_f32[0]
            else
                local b0,b1,b2,b3 = b:byte(off+1, off+4)
                if not b3 then return nil end
                local v = b0+b1*256+b2*65536+b3*16777216
                if fmt ~= "u32" and v >= 2147483648 then v = v - 4294967296 end
                return v
            end
        end
    end
    local sz = (fmt == "i64" or fmt == "u64") and 8 or 4
    return memory.unpack(fmt, string.sub(b, off + 1, off + sz))
end

local dg_b_m, dg_b_cache, dg_b_uses = nil, {}, 0
local function body(m, off, vt, bias, is_team, records, roffs)
    local a = records or safe_read(m + off, 40)
    local at = roffs or 0
    if not a or to_num(unp(a, at, "i64")) ~= base + vt then return nil end
    local link = to_num(unp(a, at + 16, "i64"))
    if not valid(link) then return nil end
    if m ~= dg_b_m or dg_b_uses >= 400 then dg_b_m = m; dg_b_cache = {}; dg_b_uses = 0 end
    dg_b_uses = dg_b_uses + 1
    local b = dg_b_cache[link]
    if not b then
        b = r_u64(link + 16)
        if not valid(b) then return nil end
        dg_b_cache[link] = b
    end
    local r = b + bias
    local cached = to_num(unp(a, at + 24, "i64"))
    if cached ~= 0 and cached ~= r then dg_b_cache[link] = nil; return nil end
    if is_team then
        local w = to_num(unp(a, at + 32, "i64"))
        if w ~= 0 and w ~= b + 0xc148 then dg_b_cache[link] = nil; return nil end
        if a:byte(at + 9) ~= 1 and cached ~= r and w == 0 then dg_b_cache[link] = nil; return nil end
    elseif a:byte(at + 9) ~= 1 then dg_b_cache[link] = nil; return nil end
    return r
end

local function vec_xz(p)
    if dg_read_raw and dg_b.buf_f32 then
        if not dg_read_raw(p, 12) then return nil end
        local pf = dg_b.buf_f32
        local x, y, z = pf[0], pf[1], pf[2]
        if math.abs(x) < 70 and math.abs(z) < 50 and math.abs(y) < 50 then return x, z, y end
        return nil
    end
    local raw = safe_read(p, 12)
    if not raw then return nil end
    local x, y, z = unp(raw, 0, "f"), unp(raw, 4, "f"), unp(raw, 8, "f")
    if math.abs(x) < 70 and math.abs(z) < 50 and math.abs(y) < 50 then return x, z, y end
end

local function bounded(v, mx)
    if v and v >= 0 and v <= mx then return v end
end

local function read_team(m, side)
    local r = body(m, 0x1910 + 40 * side, ec.slot_vt, 4, true)
    if not r then return nil end
    local d = safe_read(r + 0x254, 1)
    local plan = bounded(r_i32(r + 0x8e08), 2)
    local dir = d and d:byte(1)
    if not plan or (dir ~= 1 and dir ~= 255) then return nil end
    local w = r - 4 + 0xc148
    local arr = nil
    for _, rel in ipairs({ 0x8c8, 0x28 }) do
        local off = 0x8e08 + rel + plan * 132
        local rb = safe_read(r + off, 132)
        if rb and rb == safe_read(w + off, 132) then
            local a, gk = {}, 0
            for j = 0, 10 do
                local n = bounded(unp(rb, j * 4 * 3, "i32"), 12)
                if not n then break end
                a[j] = n
                if n == 0 then gk = gk + 1 end
            end
            if gk == 1 and a[10] then arr = a; break end
        end
    end
    return { dir = dir, roles = arr }
end

local function read_humans(m, ctx_opt)
    local c = body(m, 0x168, ec.owners_vt, 4)
    if not c then return nil end
    local fseq = ctx_opt and ctx_opt._fox_fseq
    local cb = ctx_opt and ctx_opt._fox_ctrl_raw
    local b
    if fseq and cb and cb.fseq == fseq and cb.m == m and cb.c == c then
        b = cb.b
    else
        b = safe_read(c, 24 * 116)
        if not b then return nil end
        if fseq and ctx_opt then ctx_opt._fox_ctrl_raw = { fseq = fseq, m = m, c = c, b = b } end
    end
    if not b then return nil end
    local skip = {}
    for j = 0, 23 do
        local off = j * 116
        local side = b:byte(off + 1)
        if b:byte(off + 14) == 0 and (b:byte(off + 4) ~= 0 or unp(b, off + 16, "i32") ~= -1) then
            if side == 0 or side == 2 then
                local pid = unp(b, off + 32, "i32")
                if pid < 0 or pid > 21 or side ~= (pid < 11 and 0 or 2) then
                    skip[side == 0 and "home" or "away"] = true
                else
                    skip[pid] = true
                end
            elseif side ~= 1 then return nil end
        end
    end
    return skip
end

local empty120=string.rep("\0",22*16)
local function clear_outputs()
    if not data then return end
    seq = (seq + 2) % 0x40000000
    memory.write(data + 0x10, u32_b(seq + 1))
    memory.write(data + OUT_OFF, empty120)
    memory.write(data + 0x10, u32_b(seq))
end

local function reset_state(reason)
    st = {}
    last_tick = nil
    last_sign = nil
    stats.active = 0
    stats.overrides = 0
    stats.g = { 0, 0, 0, 0 }
    clear_outputs()
    if reason then note = reason end
end

local function speed_to_gear(v)
    if v < 1.3 then return 1 end
    if v < 3.4 then return 2 end
    if v < 5.8 then return 3 end
    return 4
end

local function desired_gear(cur, dist)
    local g = cur
    while g < 4 and dist >= UP_DIST[g] do g = g + 1 end
    while g > 1 and dist <= DOWN_DIST[g - 1] do g = g - 1 end
    return g
end

local function clamp(v, lo, hi)
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

-- Project a decaying runway for non-urgent, off-ball downshifts only.
local function coast106(rec,speed,vx,vz,rdx,rdz,rdist,tick,dwell)
    rec.brake106=rec.brake106 or tick
    local align=clamp((vx*rdx+vz*rdz)/(speed*math.max(0.05,rdist)),-1,1)
    local age=clamp((tick-rec.brake106)/dwell,0,1)
    local runway=math.min(COAST[rec.gear],0.09*speed*speed)
    runway=runway*(1-0.55*age)*(0.72+0.28*align)
    return math.min(runway,math.max(0.30,rdist+0.25))
end
local gear_out, gear_words
local function step_frame(ctx)
    if not (ctx and ctx.home_team and ctx.away_team) then
        if last_mi ~= 0 then last_mi = 0; reset_state("Waiting for match") end
        return
    end
    local m = r_u64(base + ec.mgr)
    if not valid(m) then reset_state("No manager"); return end
    local mi = body(m, 0x258, ec.state_vt, 8)
    if not mi then reset_state("No MatchInfo"); return end
    if mi ~= last_mi then
        last_mi = mi
        reset_state("New match")
        memory.write(data, u64_b(mi))
    end
    if r_i32(mi + 0x116c) ~= 1 then
        clear_outputs()
        note = "Paused / set piece"
        return
    end
    local tick = r_i32(mi + 0x1198)
    if last_tick and (tick < last_tick or tick - last_tick > 18) then
        reset_state("Time jump")
    end
    if last_tick == tick then return end

    local ai = body(m, 0x2950, ec.ai_vt, 8)
    local ball = body(m, 0x28, ec.ball_vt, 4)
    if not ai or not ball then clear_outputs(); return end
    local bx, bz = vec_xz(ball + 0x88)
    local owner = r_i32(ai + 0x2601c)
    local skip = read_humans(m, ctx)
    local t0, t1 = read_team(m, 0), read_team(m, 1)
    if not bx or not skip or not t0 or not t1 or not t0.roles or not t1.roles then
        clear_outputs(); return
    end
    local sign = t0.dir == 1 and 1 or -1
    if (t1.dir == 1 and 1 or -1) ~= -sign then clear_outputs(); return end
    if last_sign and last_sign ~= sign then reset_state("Halftime flip") end
    last_sign = sign

    local raw_buf = safe_read(data + RAW_OFF, 22 * 16)
    if not raw_buf then clear_outputs(); return end
    if r_i32(mi + 0x1198) ~= tick or r_i32(mi + 0x116c) ~= 1 or r_u64(base + ec.mgr) ~= m then
        clear_outputs(); return
    end

    local pr = PRESETS[preset_idx]
    ffi.fill(gear_out, 22 * 16, 0)
    local active_n, ov_n, ex_n, total_hits = 0, 0, 0, 0
    local g_cnt = { 0, 0, 0, 0 }

    local pm_recs = safe_read(m + 0x1dc0, 22 * 40)
    for pid = 0, 21 do
        local s = pid < 11 and 0 or 1
        local slot = pid - s * 11
        local role = (s == 0 and t0.roles or t1.roles)[slot] or -1
        local is_def = (role == 1 or role == 2 or role == 3 or role == 4) -- CB, LB, RB, DMF
        local hits = unp(raw_buf, pid * 16 + 12, "u32")
        total_hits = total_hits + hits

        local side_skip = skip[s == 0 and "home" or "away"]
        local is_human = skip[pid] or side_skip
        local eligible = is_def and not is_human and pid ~= owner
        local tx, tz, px, pz
        if eligible then
            local seen_t = unp(raw_buf, pid * 16 + 8, "u32")
            eligible = seen_t > 0 and tick >= seen_t and (tick - seen_t) <= 6
            if eligible then
                tx = unp(raw_buf, pid * 16, "f")
                tz = unp(raw_buf, pid * 16 + 4, "f")
                eligible = math.abs(tx) < 55 and math.abs(tz) < 37
            end
        end
        if eligible then
            local pm = body(m, 0x1dc0 + 40 * pid, ec.pm_vt, 4, false, pm_recs, pm_recs and 40 * pid)
            if pm then px, pz = vec_xz(pm + 0x55c) end
        end
        local ball_d = (px and pz) and math.sqrt((px - bx) ^ 2 + (pz - bz) ^ 2) or 999.0

        local is_loose = (owner == 255 or owner < 0 or owner > 21)
        local own_half = (s == 0) and (bx * sign < 0) or (bx * sign > 0)
        local exempt_urgent = (is_loose and ball_d <= 12.0) or (own_half and ball_d <= 10.0)

        if px and ball_d > pr.duel_m and not exempt_urgent then
            local rec = st[pid]
            local speed, vx, vz = 0.0, 0.0, 0.0
            if rec and rec.last_t and tick > rec.last_t and (tick - rec.last_t) <= 12 then
                local dt_s = (tick - rec.last_t) / 54.0
                local dx, dz = px - rec.px, pz - rec.pz
                local dp = math.sqrt(dx * dx + dz * dz)
                if dp < 3.0 then
                    vx, vz = dx / dt_s, dz / dt_s
                    speed = math.sqrt(vx * vx + vz * vz)
                else
                    rec = nil -- teleport / kickoff
                end
            else
                rec = nil
            end

            if not rec then
                local g0 = speed_to_gear(speed)
                rec = { gear = g0, changed = tick, px = px, pz = pz, vx = vx, vz = vz, last_t = tick }
                st[pid] = rec
            else
                rec.px, rec.pz, rec.vx, rec.vz, rec.last_t = px, pz, vx, vz, tick
            end

            local rdx, rdz = tx - px, tz - pz
            local rdist = math.sqrt(rdx * rdx + rdz * rdz)
            local want = desired_gear(rec.gear, rdist)
            local old_g = rec.gear
            local dwell_up = own_half and math.max(4, pr.dwell_up - 4) or pr.dwell_up
            if want > rec.gear and (tick - rec.changed) >= dwell_up then
                rec.gear = rec.gear + 1
                rec.changed = tick
                stats.ups = stats.ups + 1
            elseif want < rec.gear and (tick - rec.changed) >= pr.dwell_down then
                rec.gear = rec.gear - 1
                rec.changed = tick
                stats.downs = stats.downs + 1
            end
            if math.abs(rec.gear - old_g) > 1 then
                stats.skips = stats.skips + 1
            end

            active_n = active_n + 1
            g_cnt[rec.gear] = g_cnt[rec.gear] + 1

            local ox, oz = nil, nil
            if rec.gear<=want or speed<=0.9 then rec.brake106=nil end
            if rec.gear < want and rdist > LEASH[rec.gear] then
                -- Upshift ramp: leash target distance along true direction so engine steps Walk->Jog->Run->Dash
                local sc = LEASH[rec.gear] / rdist
                ox = px + rdx * sc
                oz = pz + rdz * sc
            elseif rec.gear > want and speed > 0.9 and COAST[rec.gear] > 0 then
                -- Downshift coast: short runway along current heading to prevent slam braking
                local runway=coast106(rec,speed,vx,vz,rdx,rdz,rdist,tick,pr.dwell_down)
                if runway>=0.25 then
                    ox = px + vx * runway/speed
                    oz = pz + vz * runway/speed
                end
            end
            if ox and oz then
                ox = clamp(ox, -52.0, 52.0)
                oz = clamp(oz, -33.5, 33.5)
                local off = pid * 4
                gear_out[off], gear_out[off + 1] = ox, oz
                gear_words[off + 2] = 1  -- reserved fourth word remains zero
                ov_n = ov_n + 1
            end
        else
            if is_def then ex_n = ex_n + 1 end
            st[pid] = nil
        end
    end

    seq = (seq + 2) % 0x40000000
    memory.write(data + 0x10, u32_b(seq + 1))
    memory.write(data + 0x14, u32_b(tick))
    memory.write(data + OUT_OFF, ffi.string(gear_out, 22 * 16))
    memory.write(data + 0x10, u32_b(seq))

    last_tick = tick
    stats.active = active_n
    stats.overrides = ov_n
    stats.exempt = ex_n
    stats.g = g_cnt
    stats.raw_hits = total_hits

    if total_hits > 0 and (last_log == 0 or tick >= last_log + 2000 or tick < last_log) then
        last_log = tick
        note = string.format("%s | D:%d ov:%d ex:%d | G1:%d G2:%d G3:%d G4:%d | up:%d dn:%d skip:%d | hits:%d",
            pr.name, active_n, ov_n, ex_n, g_cnt[1], g_cnt[2], g_cnt[3], g_cnt[4],
            stats.ups, stats.downs, stats.skips, total_hits)
        logf("tick %d | %s", tick, note)
    end
end

local function install(ctx)
    local order = (ctx and ctx.exe_name and ctx.exe_name:lower():find("pes2021", 1, true))
        and { "steam", "fl27" } or { "fl27", "steam" }
    local matched = nil
    for _, k in ipairs(order) do
        local c = ENV_CFGS[k]
        if safe_read(base + c.hook, #ORIG_15) == ORIG_15 and safe_read(base + c.check, 5) == "\xe8\x0b\xfc\x00\x00" then
            ec = c; HOOK_RVA = c.hook; RET_RVA = c.ret; matched = k; break
        end
    end
    if not matched then
        note = "Guard mismatch (FL27/Steam10702)"
        logf("OFF: %s", note)
        return false
    end
    local addr = base + HOOK_RVA
    if not ensure_ffi() then
        note = "FFI unavailable"
        return false
    end
    gear_out = ffi.new("float[88]")
    gear_words = ffi.cast("uint32_t*", gear_out)
    local p = to_num(ffi.C.VirtualAlloc(nil, 4096, 0x3000, 0x40))
    if not valid(p) then
        note = "VirtualAlloc failed"
        return false
    end
    cave = p
    data = p + DATA_OFF
    local header = u64_b(0) .. u64_b(base + RET_RVA) .. u32_b(0) .. u32_b(0) .. u64_b(0)
        .. string.rep("\0", 22 * 16)
        .. string.rep("\0", 0x80)
        .. string.rep("\0", 22 * 16)
    memory.write(cave, CAVE_CODE .. string.rep("\0", DATA_OFF - #CAVE_CODE) .. header)
    if safe_read(cave, #CAVE_CODE) ~= CAVE_CODE then
        note = "Cave verify failed"
        return false
    end
    patch = "\xff\x25\x00\x00\x00\x00" .. u64_b(cave) .. "\x90"
    memory.write(addr, patch)
    if safe_read(addr, #ORIG_15) ~= patch then
        pcall(memory.write, addr, ORIG_15)
        note = "Hook write failed"
        return false
    end
    hooked = true
    note = "Waiting for open play"
    logf("Active v%s [%s] | hook +0x%X -> cave 0x%X | preset=%s", M.version, ec.label, HOOK_RVA, cave, PRESETS[preset_idx].name)
    return true
end

function M.display_frame(ctx)
    if not hooked or not enabled or faulted then return end
    local ok, err = pcall(step_frame, ctx)
    if not ok then
        faulted = true
        pcall(clear_outputs)
        note = "Paused (error): " .. tostring(err)
        logf("ERROR: %s", tostring(err))
    end
end

function M.key_down(ctx, key)
    if key == VK_F8 then
        enabled = not enabled
        faulted = false
        if not enabled then reset_state("OFF (native targets)") else reset_state("ON (waiting)") end
        return true
    elseif key == VK_F7 then
        preset_idx = (preset_idx % #PRESETS) + 1
        reset_state("Preset: " .. PRESETS[preset_idx].name)
        return true
    end
end

function M.overlay_on(ctx)
    return string.format("Defender Gear  [%s]   Preset: %s\n[F8] Toggle   [F7] Preset",
        enabled and "ON" or "OFF", PRESETS[preset_idx].name)
end

function M.init(ctx)
    base = get_base()
    if base ~= 0x140000000 then
        logf("OFF: unexpected base 0x%X", base)
        return
    end
    if not install(ctx) then return end
    if jit and jit.off then
        for _, _fn in ipairs({ dg_u64_u32p, safe_read, r_i64, r_u64, r_u32, r_i32, unp, body, vec_xz, read_team, step_frame, M.display_frame }) do
            if type(_fn) == "function" then pcall(jit.off, _fn, true) end
        end
    end
    ctx.register("display_frame", M.display_frame)
    ctx.register("key_down", M.key_down)
    ctx.register("overlay_on", M.overlay_on)
end

return M
