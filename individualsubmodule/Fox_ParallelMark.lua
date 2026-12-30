-- Movement Project 2.0 | Independent submodule: Fox_ParallelMark.lua
-- Extracted from: Fox_FreeHeart.lua :: Fox_FreeHeartBundle :: Fox_ParallelMark_0.5.0-test.lua (do NOT enable alongside its parent consolidated Fox_* module)
-- FL27 0.4.0: see new_shape(). Steam retains its 0.2 compatibility path.
-- PgUp enable/pause, PgDn restore/reapply. Source for FL27 stub in tools/Shape38.
local M = { version = "0.2.0-test" }

-- Set after verifying exact PlayerMatch stamina float offset (range 0.0..1.0) in a live match probe.
local STAMINA_OFF = nil

local memory = _G.memory or memory
local ffi = _G.ffi or ffi
local has_real_pcall = (pcall ~= nil or _G.pcall ~= nil)
local pcall = pcall or _G.pcall or function(fn, ...)
    local ok, res = true, fn(...)
    return ok, res
end

local ENV_TABLE = {
    fl27 = {
        label = "FL27",
        mgr = 0x36F3DC8,
        check = 0x7a4e50,
        dfcap = 0x5fa446,
        dfcap_ret = 0x5fa459,
        owners_vt = 0x2597558,
        slot_vt = 0x2596CD8,
        state_vt = 0x25969B8,
        pm_vt = 0x259B150,
        ball_vt = 0x259AFB0,
        ai_vt = 0x259D590,
        hook = 0x9575F9,
        ret  = 0x957608,
        cookie = 0x159F3E0,
        orig = "\x48\x8b\xc7\x48\x8b\x4d\xff\x48\x33\xcc\xe8\xd8\x7d\xc4\x00",
    },
    steam10702 = {
        label = "Steam10702",
        mgr = 0x3702208,
        check = 0x7a5700,
        dfcap = 0x5fae46,
        dfcap_ret = 0x5fae59,
        owners_vt = 0x25A0638,
        slot_vt = 0x259FDB8,
        state_vt = 0x259FA98,
        pm_vt = 0x25A4230,
        ball_vt = 0x25A4090,
        ai_vt = 0x25A6670,
        hook = 0x957C99,
        ret  = 0x957CA8,
        cookie = 0x15A4410,
        orig = "\x48\x8b\xc7\x48\x8b\x4d\xff\x48\x33\xcc\xe8\x68\xc7\xc4\x00",
    },
    steam = {
        label = "Steam",
        mgr = 0x36FBFC8,
        ball_vt = 0x25A0090,
        hook = 0x957749,
        ret  = 0x957758,
        cookie = 0x15A1570,
        orig = "\x48\x8b\xc7\x48\x8b\x4d\xff\x48\x33\xcc\xe8\x18\x9e\xc4\x00",
    },
}

local env_cfg = ENV_TABLE.fl27
local DATA_OFF = 0x200
local ENTRY_BASE = 0x20 -- inside data block: 22 * 16B [f32 tx, f32 tz, f32 u, u32 flag]

local VK_PGUP = 0x21
local VK_PGDN = 0x22

local CAVE_CODE = "\x9C\x50\x51\x52\x41\x50\x41\x51\x41\x52\x41\x53\x48\x83\xEC\x50\x0F\x11\x04\x24\x0F\x11\x4C\x24\x10\x0F\x11\x54\x24\x20\x0F\x11\x5C\x24\x30\x0F\x11\x64\x24\x40\x4C\x8D\x15\xD1\x01\x00\x00\x41\x8B\x52\x10\x85\xD2\x0F\x84\xA3\x00\x00\x00\x48\x85\xF6\x0F\x84\x9A\x00\x00\x00\x48\x85\xFF\x0F\x84\x91\x00\x00\x00\x8B\x4E\x04\x83\xF9\x15\x0F\x87\x85\x00\x00\x00\x0F\xA3\xCA\x0F\x83\x7C\x00\x00\x00\x44\x8B\xC1\x49\xC1\xE0\x04\x4F\x8D\x44\x02\x20\x41\x83\x78\x0C\x01\x0F\x85\x65\x00\x00\x00\x8B\x07\x25\x00\x00\x80\x7F\x3D\x00\x00\x80\x7F\x0F\x84\x53\x00\x00\x00\x8B\x47\x08\x25\x00\x00\x80\x7F\x3D\x00\x00\x80\x7F\x0F\x84\x40\x00\x00\x00\xF3\x0F\x10\x07\xF3\x0F\x10\x4F\x08\xF3\x41\x0F\x10\x50\x08\xF3\x41\x0F\x10\x18\xF3\x0F\x5C\xD8\xF3\x0F\x59\xDA\xF3\x0F\x58\xD8\xF3\x41\x0F\x10\x60\x04\xF3\x0F\x5C\xE1\xF3\x0F\x59\xE2\xF3\x0F\x58\xE1\xF3\x0F\x11\x1F\xF3\x0F\x11\x67\x08\xF0\x41\xFF\x42\x14\x0F\x10\x04\x24\x0F\x10\x4C\x24\x10\x0F\x10\x54\x24\x20\x0F\x10\x5C\x24\x30\x0F\x10\x64\x24\x40\x48\x83\xC4\x50\x41\x5B\x41\x5A\x41\x59\x41\x58\x5A\x59\x58\x9D\x48\x8B\xC7\x48\x8B\x4D\xFF\x48\x33\xCC\xFF\x15\xEA\x00\x00\x00\xFF\x25\xEC\x00\x00\x00" -- 284 bytes, Capstone-verified

local UPDATE_EVERY_FRAMES = 6 -- ~10 Hz at 60fps
local MAX_PAIRS = 6
local ASSIGN_DIST_MAX = 24.0
local RELEASE_DIST_MAX = 32.0 -- hysteresis
local COVER_MIN_MARGIN = 0.25

local state = {
    status = "init",
    note = "Starting",
    enabled = true,
    base = 0,
    cave = nil,
    hooked = false,
    tick_div = 0,
    pairs = {},      -- [def_pid] = { opp = opp_pid, role = r, side = s, u = 0.0 }
    pair_count = 0,
    avg_u = 0.0,
    last_time_u = 1.0,
    cover_margin = 99.0,
    last_mask = 0,
}

local function logf(fmt, ...)
    if log then log("[Fox-ParallelMark] " .. string.format(fmt, ...)) end
end

local function clamp(v, lo, hi)
    if v < lo then return lo end
    if v > hi then return hi end
    return v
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

local function u32_b(v) return memory.pack("u32", v) end
local function u64_b(v) return memory.pack("u64", v) end
local function f32_b(v) return memory.pack("f", v) end

-- Game data reads must fail safely: memory.read crashes on a freed page.
local rpm_read
local function safe_read(a, len)
    if rpm_read == nil then
        rpm_read = false
        if ensure_ffi() then
            pcall(ffi.cdef, [[int __stdcall ReadProcessMemory(void*, const void*, void*, size_t, size_t*);]])
            local rpm, proc = ffi.C.ReadProcessMemory, ffi.cast("void*", -1)
            local buf, n = ffi.new("uint8_t[3072]"), ffi.new("size_t[1]")
            rpm_read = function(p, l)
                if p < 65536 or p >= 0x7ffffffff000 or l < 1 or l > 3072 then return nil end
                if rpm(proc, ffi.cast("void*", p), buf, l, n) == 0 or tonumber(n[0]) ~= l then return nil end
                return ffi.string(buf, l)
            end
        end
    end
    if rpm_read then return rpm_read(a, len) end
    return nil
end

local function r_u64(a)
    local b = safe_read(a, 8)
    if not b or #b ~= 8 then return 0 end
    return to_num(memory.unpack("u64", b)) or 0
end
local function r_u32(a)
    local b = safe_read(a, 4)
    if not b or #b ~= 4 then return 0 end
    return memory.unpack("u32", b) or 0
end
local function r_i32(a)
    local b = safe_read(a, 4)
    if not b or #b ~= 4 then return 0 end
    return memory.unpack("i32", b) or 0
end
local function r_f32(a)
    local b = safe_read(a, 4)
    if not b or #b ~= 4 then return nil end
    return memory.unpack("f", b)
end
local function r_vec3(a)
    local b = safe_read(a, 12)
    if not b or #b ~= 12 then return nil end
    return memory.unpack("f", string.sub(b, 1, 4)),
           memory.unpack("f", string.sub(b, 5, 8)),
           memory.unpack("f", string.sub(b, 9, 12))
end

local function ref_body(wrap, bias)
    local res = r_u64(wrap + 16)
    if res == 0 then return 0 end
    local b = r_u64(res + 16)
    if b == 0 then return 0 end
    return b + bias
end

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
    local order = (exe_name and string.find(string.lower(exe_name), "pes2021")) and { "steam10702", "steam", "fl27" } or { "fl27", "steam10702", "steam" }
    for _, key in ipairs(order) do
        local c = ENV_TABLE[key]
        if memory.read(base + c.hook, #c.orig) == c.orig then
            env_cfg = c
            return key
        end
    end
    -- Dynamic AOB + RTTI fallback for shifted Steam builds (e.g. Official Steam 1.07.02)
    if memory.search then
        local pm_pre = "\x48\x8b\xc7\x48\x8b\x4d\xff\x48\x33\xcc\xe8"
        local hit = search_addr(pm_pre, base + 0x930000, base + 0x980000)
        if hit then
            local orig = memory.read(hit, 15)
            local rel32 = memory.unpack("i32", orig:sub(12, 15))
            local cookie_rva = (hit + 15 + rel32) - base
            local mgr = resolve_mgr_rva(base)
            local bvt = resolve_rtti_vt(base, ".?AVBallInfoRef@registry@match@@")
            if orig and #orig == 15 and mgr and bvt then
                env_cfg = {
                    label = "Steam (AOB)",
                    mgr = mgr,
                    ball_vt = bvt,
                    hook = hit - base,
                    ret = (hit - base) + 15,
                    cookie = cookie_rva,
                    orig = orig,
                }
                return "steam"
            end
        end
    end
    return nil
end

local function clear_gpu_targets()
    if state.cave and state.last_mask ~= 0 then
        pcall(memory.write, state.cave + DATA_OFF + 0x10, u32_b(0))
        state.last_mask = 0
    end
    state.pairs = {}
    state.press=nil
    state.pair_count = 0
    state.avg_u = 0.0
end

local function is_hooked()
    if not state.cave or not state.hooked then return false end
    local patch = "\xff\x25\x00\x00\x00\x00" .. u64_b(state.cave) .. "\x90"
    return memory.read(state.base + env_cfg.hook, #env_cfg.orig) == patch
end

function M.rollback()
    clear_gpu_targets()
    local addr = state.base + env_cfg.hook
    local ok = pcall(memory.write, addr, env_cfg.orig)
    local restored = (memory.read(addr, #env_cfg.orig) == env_cfg.orig)
    if restored then
        state.hooked = false
        state.status = "stock"
        state.note = "Stock 15B restored"
        logf("Rolled back +0x%X to stock.", env_cfg.hook)
    end
    return ok and restored
end

function M.apply()
    if is_hooked() then return true end
    local addr = state.base + env_cfg.hook
    if memory.read(addr, #env_cfg.orig) ~= env_cfg.orig then
        state.status = "conflict"
        state.note = string.format("Byte mismatch (+0x%X)", env_cfg.hook)
        logf("GUARD FAILED at +0x%X", env_cfg.hook)
        return false
    end
    if not state.cave then
        if not ensure_ffi() then
            state.status = "error"
            state.note = "FFI unavailable"
            return false
        end
        local ptr = ffi.C.VirtualAlloc(nil, 4096, 0x3000, 0x40)
        state.cave = to_num(ptr)
        if not state.cave or state.cave == 0 then
            state.status = "error"
            state.note = "VirtualAlloc failed"
            return false
        end
    end

    local d_off = state.cave + DATA_OFF
    local header = u64_b(state.base + env_cfg.cookie)
        .. u64_b(state.base + env_cfg.ret)
        .. u32_b(0) -- active_mask
        .. u32_b(0) -- hit_count
        .. u64_b(0) -- pad
        .. string.rep("\0", 22 * 16)
    memory.write(d_off, header)
    memory.write(state.cave, CAVE_CODE)
    if memory.read(state.cave, #CAVE_CODE) ~= CAVE_CODE then
        state.status = "error"
        state.note = "Cave verify failed"
        return false
    end

    local patch = "\xff\x25\x00\x00\x00\x00" .. u64_b(state.cave) .. "\x90"
    local ok = pcall(memory.write, addr, patch)
    if not ok or memory.read(addr, #env_cfg.orig) ~= patch then
        pcall(memory.write, addr, env_cfg.orig)
        state.status = "error"
        state.note = "Hook write failed"
        return false
    end
    state.hooked = true
    state.status = "active"
    state.note = "Hooked (waiting for CPU match)"
    logf("Hook active [%s]: +0x%X -> cave 0x%X (stamina=%s)", env_cfg.label, env_cfg.hook, state.cave, STAMINA_OFF and string.format("+0x%X", STAMINA_OFF) or "pending-probe")
    return true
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
        if (f16 ~= "\xff\xff\xff\xff" or string.byte(b, j + 4) ~= 0) and string.byte(b, j + 14) == 0 then
            local s = string.byte(b, j + 1)
            if s == 0 then h = true elseif s == 2 then a = true elseif s~=1 then return nil end
        end
    end
    return (h and 1 or 0) + (a and 2 or 0)
end

local function read_team_roles(t_r, plan)
    -- Native role table: 11 entries spaced by 12B, preset stride 132B (0, 132, 264)
    local p_off = (plan == 2 and 264) or (plan == 1 and 132) or 0
    for _, rel in ipairs({ 0x8E08 + 0x8C8, 0x8E08 + 0x28 }) do
        local bytes = safe_read(t_r + rel + p_off, 132)
        if bytes and #bytes == 132 then
            local roles = {}
            local gks = 0
            local ok = true
            for i = 0, 10 do
                local v = string.byte(bytes, i * 12 + 1)
                if v > 12 then ok = false; break end
                if v == 0 then gks = gks + 1 end
                roles[i + 1] = v
            end
            if ok and gks == 1 then return roles end
        end
    end
    return nil
end

local function read_player_stamina(pm)
    if not STAMINA_OFF or pm == 0 then return 1.0 end
    local s = r_f32(pm + STAMINA_OFF)
    if not s or s ~= s then return 1.0 end
    if s > 1.5 and s <= 100.0 then s = s / 100.0 end
    return clamp(s, 0.0, 1.0)
end

-- Public helper for testing the urgency formula cleanly
function M.calc_urgency(match_min, stamina, mentality, dist_m, cover_ok)
    if cover_ok ~= true then return 0.0, 0.0, 0.0 end
    local fatigue = clamp((stamina - 0.25) / 0.45, 0.0, 1.0)
    local clock_decay = clamp(1.0 - 0.55 * (match_min / 90.0), 0.35, 1.0)
    local ment = mentality or 2
    local bias = (ment >= 3) and 1.05 or ((ment <= 1) and 0.80 or 0.90)
    local range_w = clamp(1.0 - (dist_m - 14.0) / 18.0, 0.0, 1.0)
    return clamp(fatigue * clock_decay * bias * range_w, 0.0, 1.0), clock_decay, fatigue
end

local function update_side(m, side, opp_side, match_min, pos, pms, mask_ref, entry_writes)
    local t_r = ref_body(m + 0x1910 + 0x28 * side, 4)
    if t_r == 0 then return end
    local plan = r_i32(t_r + 0x8E08)
    local ment = r_i32(t_r + 0xB8A4)
    local roles = read_team_roles(t_r, plan)
    if not roles then return end

    local own_gk = pos[side * 11]
    local opp_gk = pos[opp_side * 11]
    if not own_gk or not opp_gk or math.abs(own_gk.x) < 30 or math.abs(opp_gk.x) < 30 or own_gk.x * opp_gk.x >= 0 then
        return
    end
    local own_sign = own_gk.x > 0 and 1.0 or -1.0 -- +1 means own goal is at +X

    -- Find deepest opposing outfield threat (most negative own_sign*x is closest to our goal)
    local threat_x = -1e9
    for slot = 1, 10 do
        local op = pos[opp_side * 11 + slot]
        if op then
            local adv = op.x * own_sign -- larger = closer to our goal
            if adv > threat_x then threat_x = adv end
        end
    end

    -- Identify deepest CB as mandatory goal-side cover anchor (never pulled off cover)
    local cover_pid, cover_adv = nil, -1e9
    for slot = 1, 10 do
        if roles[slot + 1] == 1 then
            local dp = pos[side * 11 + slot]
            if dp then
                local adv = dp.x * own_sign
                if adv > cover_adv then cover_adv = adv; cover_pid = side * 11 + slot end
            end
        end
    end
    local margin = cover_adv - threat_x
    state.cover_margin = margin
    local cb_cover_ok = (cover_pid ~= nil and margin > COVER_MIN_MARGIN)

    -- Collect eligible defenders (roles 1..5: CB, LB, RB, DMF, CMF), skipping cover CB
    local used_opp = {}
    local new_pairs = {}
    local assigned = 0
    local u_sum = 0.0

    for slot = 1, 10 do
        if assigned >= MAX_PAIRS then break end
        local role = roles[slot + 1]
        local dpid = side * 11 + slot
        if (role >= 1 and role <= 5) and dpid ~= cover_pid and pos[dpid] then
            local dp = pos[dpid]
            local is_cb = (role == 1)
            local prev = state.pairs[dpid]
            local best_opp, best_d = nil, (prev and RELEASE_DIST_MAX or ASSIGN_DIST_MAX)

            -- Sticky check on previous assignment first
            if prev and prev.opp and not used_opp[prev.opp] and pos[prev.opp] then
                local op = pos[prev.opp]
                local d = math.sqrt((dp.x - op.x)^2 + (dp.z - op.z)^2)
                if d <= RELEASE_DIST_MAX then
                    best_opp, best_d = prev.opp, d
                end
            end
            if not best_opp then
                for oslot = 1, 10 do
                    local opid = opp_side * 11 + oslot
                    if not used_opp[opid] and pos[opid] then
                        local op = pos[opid]
                        local d = math.sqrt((dp.x - op.x)^2 + (dp.z - op.z)^2)
                        if d < best_d then best_d = d; best_opp = opid end
                    end
                end
            end

            if best_opp then
                local op = pos[best_opp]
                local stam = read_player_stamina(pms[dpid] or 0)
                local cover_ok = (not is_cb) or cb_cover_ok
                local u, tu = M.calc_urgency(match_min, stam, ment, best_d, cover_ok)
                state.last_time_u = tu
                if u >= 0.05 then
                    -- Place target slightly goal-side of opponent (tighter when u is high)
                    local cushion = 0.8 + (1.0 - u) * 2.2
                    local tx = clamp(op.x + own_sign * cushion, -51.5, 51.5)
                    local tz = clamp(op.z, -33.0, 33.0)
                    new_pairs[dpid] = { opp = best_opp, role = role, side = side, u = u }
                    entry_writes[dpid] = f32_b(tx) .. f32_b(tz) .. f32_b(u) .. u32_b(1)
                    mask_ref[1] = mask_ref[1] + (2 ^ dpid)
                    used_opp[best_opp] = true
                    assigned = assigned + 1
                    u_sum = u_sum + u
                end
            end
        end
    end

    for k, v in pairs(new_pairs) do state.pairs[k] = v end
    state.pair_count = state.pair_count + assigned
    state.avg_u = state.avg_u + u_sum
end

function M.display_frame(ctx)
    if not state.enabled or not state.hooked or not state.cave then return end
    if not (ctx and ctx.home_team and ctx.away_team) then
        state.pairs = {}
        state.pair_count = 0
        clear_gpu_targets()
        return
    end
    state.tick_div = state.tick_div + 1
    if state.tick_div < UPDATE_EVERY_FRAMES then return end
    state.tick_div = 0

    local m = r_u64(state.base + env_cfg.mgr)
    if m == 0 or r_u64(m + 0x28) ~= state.base + env_cfg.ball_vt then
        clear_gpu_targets()
        return
    end
    local own = read_human_owners(m)
    if own == nil then clear_gpu_targets(); return end

    local mi = ref_body(m + 0x258, 8)
    local match_min = (ctx and ctx.match_minute) or (mi ~= 0 and r_i32(mi + 0x1198) / 3600.0) or 0.0
    if match_min < 0 then match_min = 0 end

    local pos, pms = {}, {}
    for pid = 0, 21 do
        local pm = ref_body(m + 0x1DC0 + 40 * pid, 4)
        pms[pid] = pm
        if pm ~= 0 then
            local px, py, pz = r_vec3(pm + 0x55C)
            if px then pos[pid] = { x = px, y = py, z = pz } end
        end
    end

    local prev_pairs = state.pairs
    state.pairs = {}
    state.pair_count = 0
    state.avg_u = 0.0
    -- Keep sticky prev lookup available during update_side
    local saved_prev = prev_pairs
    local mask_ref = { 0 }
    local entry_writes = {}

    for side = 0, 1 do
        local is_cpu = (side == 0 and (own == 0 or own == 2)) or (side == 1 and (own == 0 or own == 1))
        if is_cpu then
            state.pairs = saved_prev
            local snap_count, snap_u = state.pair_count, state.avg_u
            state.pair_count, state.avg_u = 0, 0.0
            local side_pairs = {}
            local tmp = state.pairs
            state.pairs = tmp
            update_side(m, side, 1 - side, match_min, pos, pms, mask_ref, entry_writes)
            for k, v in pairs(state.pairs) do
                if v.side == side then side_pairs[k] = v end
            end
            saved_prev = tmp
            for k, v in pairs(side_pairs) do saved_prev[k] = v end
            state.pair_count = snap_count + state.pair_count
            state.avg_u = snap_u + state.avg_u
        end
    end
    state.pairs = {}
    for k in pairs(entry_writes) do
        if saved_prev[k] then state.pairs[k] = saved_prev[k] end
    end

    -- Write blended target entries before updating active_mask
    local d_base = state.cave + DATA_OFF
    if state.last_mask~=0 then memory.write(d_base+0x10,u32_b(0)) end
    for pid, blob in pairs(entry_writes) do
        pcall(memory.write, d_base + ENTRY_BASE + pid * 16, blob)
    end
    pcall(memory.write, d_base + 0x10, u32_b(mask_ref[1]))
    state.last_mask = mask_ref[1]
    if state.pair_count > 0 then
        state.avg_u = state.avg_u / state.pair_count
    end
    local hits = r_u32(d_base + 0x14)
    state.note = string.format("P:%d u:%.2f t:%.2f cov:%.1fm hits:%d",
        state.pair_count, state.avg_u, state.last_time_u, state.cover_margin, hits)
end

function M.key_down(ctx, key)
    if key == VK_PGUP then
        state.enabled = not state.enabled
        if not state.enabled then clear_gpu_targets() end
        state.note = state.enabled and "Enabled" or "Paused (mask=0)"
        logf("ParallelMark %s", state.enabled and "ENABLED" or "PAUSED")
    elseif key == VK_PGDN then
        if state.hooked then M.rollback() else M.apply() end
    end
end

function M.overlay_on(ctx)
    local mode = state.enabled and "ON" or "OFF"
    local hk = state.hooked and "HOOKED" or state.status:upper()
    return string.format("ParallelMark  [%s]   %s   [PgUp] Toggle   [PgDn] Hook", mode, hk)
end

local function new_shape(scfg)
scfg = scfg or ENV_TABLE.fl27
-- FL27 0.4.0. Base-position requests and guarded man-marking. No change to ball, animation or input.
-- Data+10h sequence, +14h tick, +18h match, +20h 22 requests (x,z,weight,limit).
-- Data+200h 22 observations (raw x,z, last calculation tick, last loose apply).
local P={version="0.8.8-cover103"}
local pm_ctx=nil
local code="\x41\x52\x4c\x8d\x15\xf7\x01\x00\x00\x9c\x51\x52\x41\x50\x41\x51\x48\x83\xec\x50\x0f\x11\x04\x24\x0f\x11\x4c\x24\x10\x0f\x11\x54\x24\x20\x0f\x11\x5c\x24\x30\x0f\x11\x64\x24\x40\x41\xff\x82\x64\x03\x00\x00\x41\x83\xbc\x24\x6c\x11\x00\x00\x03\x75\x07\x41\xff\x82\x68\x03\x00\x00\x4d\x39\x62\x18\x0f\x85\x6b\x01\x00\x00\x8b\x4e\x04\x83\xf9\x15\x0f\x87\x5f\x01\x00\x00\x41\x8b\x94\x24\x98\x11\x00\x00\x41\x89\xc8\x49\xc1\xe0\x04\x4d\x01\xd0\xf3\x0f\x10\x07\xf3\x0f\x10\x4f\x08\xf3\x41\x0f\x11\x80\x00\x02\x00\x00\xf3\x41\x0f\x11\x88\x04\x02\x00\x00\x41\x89\x90\x08\x02\x00\x00\x41\x8b\x42\x10\xa8\x01\x0f\x85\x1f\x01\x00\x00\x41\x89\xd1\x45\x2b\x4a\x14\x41\x83\xf9\x02\x0f\x87\x0e\x01\x00\x00\x45\x8b\x8c\x24\x6c\x11\x00\x00\x45\x3b\x8a\x80\x01\x00\x00\x0f\x85\xf9\x00\x00\x00\x41\x83\xf9\x01\x74\x1f\x41\x83\xf9\x03\x0f\x85\xe9\x00\x00\x00\x4d\x8b\x8c\x24\x54\x15\x00\x00\x4d\x3b\x8a\x84\x01\x00\x00\x0f\x85\xd4\x00\x00\x00\x41\x83\x78\x2c\x00\x0f\x84\xc9\x00\x00\x00\xf3\x41\x0f\x10\x50\x28\xf3\x41\x0f\x10\x58\x20\xf3\x41\x0f\x10\x60\x24\xf3\x0f\x5c\xd8\xf3\x0f\x5c\xe1\xf3\x0f\x59\xda\xf3\x0f\x59\xe2\x45\x8b\x48\x2c\x41\x81\xe1\xff\xff\xff\x7f\x66\x41\x0f\x6e\xd1\xf3\x0f\x5d\xda\xf3\x0f\x5d\xe2\x41\x0f\x57\x92\xa0\x01\x00\x00\xf3\x0f\x5f\xda\xf3\x0f\x5f\xe2\xf3\x0f\x58\xd8\xf3\x0f\x58\xe1\x0f\x2e\xc0\x7a\x72\x0f\x2e\xc9\x7a\x6d\x45\x8b\x8a\x8c\x01\x00\x00\x41\x3b\x42\x10\x75\x60\xf3\x0f\x11\x1f\xf3\x0f\x11\x67\x08\xe9\x98\x05\x00\x00\x90\x90\x41\x89\x90\x0c\x02\x00\x00\x41\x0f\xa3\xc9\x73\x43\x41\x89\x8a\x80\x03\x00\x00\x41\x89\x92\x84\x03\x00\x00\x41\x89\x94\x8a\x00\x04\x00\x00\xf3\x41\x0f\x11\x9a\x90\x03\x00\x00\xf3\x41\x0f\x11\xa2\x98\x03\x00\x00\x41\x83\xbc\x24\x6c\x11\x00\x00\x03\x75\x09\x41\xff\x82\x9c\x03\x00\x00\xeb\x07\x41\xff\x82\xa4\x03\x00\x00\x0f\x10\x04\x24\x0f\x10\x4c\x24\x10\x0f\x10\x54\x24\x20\x0f\x10\x5c\x24\x30\x0f\x10\x64\x24\x40\x48\x83\xc4\x50\x41\x59\x41\x58\x5a\x59\x9d\x41\x5a\x48\x89\xf8\x48\x8b\x4d\xff\x48\x31\xe1\xff\x15\x11\x00\x00\x00\xff\x25\x13\x00\x00\x00\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90"
local base,read,mem,addr,patch,active
local on=true
local faulted=false
local seq=0
local S={}
local lines={}
local note="Waiting for play"
local stopMarks
local function reset(fresh)
    if pm_ctx and pm_ctx.fox_cancel89 then pm_ctx.fox_cancel89() end
    local prior=fresh and {} or S
    S={chase={},press={},cover_d2={},smooth={},lift={},far={},pending={},follow={},vel={},fb_lock={},phi={[0]=0.5,[1]=0.5},ls_ov=0,ls_gap=0,ls_cov=0,am_sep=0,am_sup=0,am_trn=0,fb_n=0,issued=0,hit=0,late=0,timeout=0}
    S.assign95,S.flight95,S.swap95=prior.assign95 or 0,prior.flight95 or 0,prior.swap95 or 0
    S.rescue96,S.block96=prior.rescue96 or 0,prior.block96 or 0
    S.lastStats103=prior.lastStats103
    S.gkFlight=prior.gkFlight
    S.count109=prior.count109 or {keeper=0,corner=0,kh=0,ch=0,arc=0}
    S.user91=prior.user91 or 0
    S.held89=prior.held89 or 0 S.rotate90=prior.rotate90 or 0
    S.inside=prior.inside or 0 S.weakside=prior.weakside or 0 S.sync87=prior.sync87 or 0
    S.checked=prior.checked or 0 S.moved=prior.moved or 0
    S.issued=prior.issued or 0 S.hit=prior.hit or 0 S.late=prior.late or 0
    S.timeout=prior.timeout or 0 S.logged=prior.logged S.lastChecked=prior.lastChecked
    S.ls_ov=prior.ls_ov or 0 S.ls_gap=prior.ls_gap or 0 S.ls_cov=prior.ls_cov or 0
    S.am_sep=prior.am_sep or 0 S.am_sup=prior.am_sup or 0 S.am_trn=prior.am_trn or 0 S.fb_n=prior.fb_n or 0
    S.interrupted=prior.interrupted or 0
    if prior.pending then for _ in pairs(prior.pending) do S.interrupted=S.interrupted+1 end end
    if mem then memory.write(mem+0x18,u64_b(0)) end
end
local function clear()
    if pm_ctx and pm_ctx.fox_cancel89 then pm_ctx.fox_cancel89() end
    if pm_ctx then pm_ctx.fhe_shape=nil pm_ctx.fox_sp_diag=nil end
    if stopMarks then stopMarks("stoppage") end
    if S.mi then reset() note="Waiting for open play" end
end
local pm_b = {} -- prebound typed FFI views (zero per-call ffi.cast / int64_t boxing)
local pm_read_raw
local pm_void_t
local function pm_u64_u32p(u32p, byte_off)
    local k = byte_off * 0.25
    local lo, hi = u32p[k], u32p[k + 1]
    if hi >= 2147483648 then hi = hi - 4294967296 end
    return lo + hi * 4294967296
end
local function integer(buf,off,kind)
    if not buf then return nil end
    if pm_b.tmp_u8 then
        if type(buf)=="cdata" then
            local u32p,i32p,f32p,u8p
            if buf==pm_b.pos_buf then u32p,i32p,u8p=pm_b.pos_u32,pm_b.pos_i32,pm_b.pos_u8
            elseif buf==pm_b.rat_buf then u32p,i32p,u8p=pm_b.rat_u32,pm_b.rat_i32,pm_b.rat_u8
            elseif buf==pm_b.hist_buf then i32p,f32p=pm_b.hist_i32,pm_b.hist_f32
            elseif buf==pm_b.ctrl_buf then i32p,u8p=pm_b.ctrl_i32,pm_b.ctrl_u8 end
            if off%4==0 then
                if kind=="i64" and u32p then return pm_u64_u32p(u32p,off)
                elseif kind=="f" and f32p then return f32p[off*0.25]
                elseif kind=="u32" and u32p then return u32p[off*0.25]
                elseif (not kind or kind=="i32") and i32p then return i32p[off*0.25] end
            end
            if u8p then
                local tu=pm_b.tmp_u8
                local n=(kind=="i64") and 8 or 4
                for j=0,n-1 do tu[j]=u8p[off+j] end
                if kind=="i64" then return pm_u64_u32p(pm_b.tmp_u32,0)
                elseif kind=="f" then return pm_b.tmp_f32[0]
                elseif kind=="u32" then return pm_b.tmp_u32[0]
                else return pm_b.tmp_i32[0] end
            end
        else
            local tu=pm_b.tmp_u8
            if kind=="i64" then
                local b0,b1,b2,b3,b4,b5,b6,b7=buf:byte(off+1,off+8)
                if not b7 then return nil end
                local lo=b0+b1*256+b2*65536+b3*16777216
                local hi=b4+b5*256+b6*65536+b7*16777216
                if hi>=2147483648 then hi=hi-4294967296 end
                return lo+hi*4294967296
            elseif kind=="f" then
                local b0,b1,b2,b3=buf:byte(off+1,off+4)
                if not b3 then return nil end
                tu[0]=b0; tu[1]=b1; tu[2]=b2; tu[3]=b3
                return pm_b.tmp_f32[0]
            else
                local b0,b1,b2,b3=buf:byte(off+1,off+4)
                if not b3 then return nil end
                local v=b0+b1*256+b2*65536+b3*16777216
                if kind~="u32" and v>=2147483648 then v=v-4294967296 end
                return v
            end
        end
    end
    return tonumber(memory.unpack(kind or "i32",buf:sub(off+1,off+(kind=="i64" and 8 or 4))))
end
local function num(p)
    if pm_read_raw and pm_b.buf_i32 then
        if pm_read_raw(p,4) then return pm_b.buf_i32[0] end
        return nil
    end
    return integer(read(p,4),0)
end
local function ptr(p)
    if pm_read_raw and pm_b.buf_u32 then
        if pm_read_raw(p,8) then return pm_u64_u32p(pm_b.buf_u32,0) end
        return nil
    end
    return integer(read(p,8),0,"i64")
end
local function valid(v) return v and v>=65536 and v<0x7ffffffff000 end
local pm_b_m, pm_b_cache, pm_b_uses = nil, {}, 0
local function body(m,off,vt,bias,team,records,offset)
    local a=records or read(m+off,40)
    local at=offset or 0
    if not a or integer(a,at+0,"i64")~=base+vt then return nil end
    local link=integer(a,at+16,"i64")
    if not valid(link) then return nil end
    if m~=pm_b_m or pm_b_uses>=600 then pm_b_m=m pm_b_cache={} pm_b_uses=0 end
    pm_b_uses=pm_b_uses+1
    local b=pm_b_cache[link]
    if not b then
        b=ptr(link+16)
        if not valid(b) then return nil end
        pm_b_cache[link]=b
    end
    local r=b+bias
    local cached=integer(a,at+24,"i64")
    if cached~=0 and cached~=r then pm_b_cache[link]=nil return nil end
    local flg = (type(a)=="cdata") and a[at+8] or a:byte(at+9)
    if team then
        local w=integer(a,at+32,"i64")
        if w~=0 and w~=b+0xc148 then pm_b_cache[link]=nil return nil end
        if flg~=1 and cached~=r and w==0 then pm_b_cache[link]=nil return nil end
    elseif flg~=1 then pm_b_cache[link]=nil return nil end
    return r
end
local function vec(p)
    if not p then return end
    if pm_read_raw and pm_b.buf_f32 then
        if not pm_read_raw(p,12) then return end
        local pf=pm_b.buf_f32
        local x,y,z=pf[0],pf[1],pf[2]
        if math.abs(x)<70 and math.abs(z)<50 and math.abs(y)<50 then return x,z,y end
        return
    end
    local raw=read(p,12)
    if not raw then return end
    local x,y,z=integer(raw,0,"f"),integer(raw,4,"f"),integer(raw,8,"f")
    if math.abs(x)<70 and math.abs(z)<50 and math.abs(y)<50 then return x,z,y end
end

local cfg={roles=true}
local function bounded(v,max)
    if v and v>=0 and v<=max then return v end
end
local function team(m,i)
    local r=body(m,0x1910+40*i,scfg.slot_vt,4,true)
    if not r then return {} end
    local dir
    if pm_read_raw and pm_b.buf_u8 then
        if pm_read_raw(r+0x254,1) then dir=pm_b.buf_u8[0] end
    else
        local d=read(r+0x254,1)
        dir=d and d:byte(1)
    end
    return {r=r,w=r-4+0xc148,dir=dir,level=bounded(num(r+0xb8a4),4),
        plan=bounded(num(r+0x8e08),2)}
end
local pm_roles_cache = { [0] = nil, [1] = nil }
local function roles(t)
    if not cfg.roles or not t.r or not t.plan then return {} end
    local side = (t.r == (pm_roles_cache[0] and pm_roles_cache[0].r)) and 0
        or ((t.r == (pm_roles_cache[1] and pm_roles_cache[1].r)) and 1 or nil)
    if side then
        local c = pm_roles_cache[side]
        if c and c.w == t.w and c.plan == t.plan and S.t and c.t and S.t >= c.t and S.t - c.t < 18 then
            return c.a
        end
    end
    for _,rel in ipairs({0x8c8,0x28}) do
        local off=0x8e08+rel+t.plan*132
        local r=read(t.r+off,132)
        if r and r==read(t.w+off,132) then
            local a,gk={},0
            for j=0,10 do
                local n=bounded(integer(r,j*12),12)
                if not n then break end
                a[j]=n
                if n==0 then gk=gk+1 end
            end
            if gk==1 and a[10] then
                local slot = (pm_roles_cache[0] and pm_roles_cache[0].r == t.r) and 0
                    or ((pm_roles_cache[1] and pm_roles_cache[1].r == t.r) and 1
                    or (not pm_roles_cache[0] and 0 or 1))
                pm_roles_cache[slot] = { r = t.r, w = t.w, plan = t.plan, t = S.t or 0, a = a }
                return a
            end
        end
    end
    return {}
end

-- Scratch space for one sample. No table or game pointer survives via these buffers.
local orders119,tags119
local pm_read_into
local pm_pos_buf, pm_rat_buf, pm_hist_buf
local ids119={inside=1,rotation=1,weakside=2,sync87=3}
local function setup()
    if not ensure_ffi() then return false end
    orders119=ffi.new("float[88]")
    tags119=ffi.new("uint8_t[22]")
    pm_pos_buf=ffi.new("uint8_t[880]")
    pm_rat_buf=ffi.new("uint8_t[880]")
    pm_hist_buf=ffi.new("uint8_t[352]")
    pcall(ffi.cdef,[[int __stdcall ReadProcessMemory(void*, const void*, void*, size_t, size_t*);]])
    local rpm=ffi.C.ReadProcessMemory
    local proc=ffi.cast("void*",-1)
    local buf=ffi.new("uint8_t[3072]")
    local n=ffi.new("size_t[1]")
    local ctrl_buf=ffi.new("uint8_t[2784]")
    local tmp_buf=ffi.new("uint8_t[8]")
    pm_void_t=ffi.typeof and ffi.typeof("void*") or "void*"
    if type(buf)=="cdata" then
        pm_b.buf_u8=ffi.cast("const uint8_t*",buf)
        pm_b.buf_i32=ffi.cast("const int32_t*",buf)
        pm_b.buf_u32=ffi.cast("const uint32_t*",buf)
        pm_b.buf_f32=ffi.cast("const float*",buf)
        pm_b.pos_buf=pm_pos_buf
        pm_b.pos_u8=ffi.cast("const uint8_t*",pm_pos_buf)
        pm_b.pos_i32=ffi.cast("const int32_t*",pm_pos_buf)
        pm_b.pos_u32=ffi.cast("const uint32_t*",pm_pos_buf)
        pm_b.rat_buf=pm_rat_buf
        pm_b.rat_u8=ffi.cast("const uint8_t*",pm_rat_buf)
        pm_b.rat_i32=ffi.cast("const int32_t*",pm_rat_buf)
        pm_b.rat_u32=ffi.cast("const uint32_t*",pm_rat_buf)
        pm_b.hist_buf=pm_hist_buf
        pm_b.hist_i32=ffi.cast("const int32_t*",pm_hist_buf)
        pm_b.hist_f32=ffi.cast("const float*",pm_hist_buf)
        pm_b.ctrl_buf=ctrl_buf
        pm_b.ctrl_u8=ffi.cast("const uint8_t*",ctrl_buf)
        pm_b.ctrl_i32=ffi.cast("const int32_t*",ctrl_buf)
        pm_b.tmp_buf=tmp_buf
        pm_b.tmp_u8=ffi.cast("uint8_t*",tmp_buf)
        pm_b.tmp_i32=ffi.cast("const int32_t*",tmp_buf)
        pm_b.tmp_u32=ffi.cast("const uint32_t*",tmp_buf)
        pm_b.tmp_f32=ffi.cast("const float*",tmp_buf)
        pm_b.ctrl_cb={fseq=nil,m=nil,c=nil}
    end
    pm_read_into=function(p,dst,len)
        if valid(p) and len>0 and rpm(proc,ffi.cast(pm_void_t,p),dst,len,n)~=0 and n[0]==len then
            return dst
        end
    end
    pm_read_raw=function(p,len)
        if valid(p) and len>0 and len<=3072 and rpm(proc,ffi.cast(pm_void_t,p),buf,len,n)~=0 and n[0]==len then
            return buf
        end
    end
    read=function(p,len)
        if pm_read_raw(p,len) then return ffi.string(buf,len) end
    end
    if jit and jit.off then
        pcall(jit.off, pm_read_into, true)
        pcall(jit.off, pm_read_raw, true)
        pcall(jit.off, read, true)
    end
    return read(base+scfg.check,5)=="\xe8\x0b\xfc\x00\x00"
end
local function controllers(m, ctx_opt, fresh123)
    local c=body(m,0x168,scfg.owners_vt,4)
    if not c then return end
    local cx=ctx_opt or pm_ctx
    local fseq=cx and cx._fox_fseq
    if pm_read_into and pm_b.ctrl_buf then
        local cb=pm_b.ctrl_cb
        if fresh123 or not fseq or cb.fseq~=fseq or cb.m~=m or cb.c~=c then
            if not pm_read_into(c,pm_b.ctrl_buf,24*116) then return end
            cb.fseq,cb.m,cb.c=fseq,m,c
        end
        local u8,i32=pm_b.ctrl_u8,pm_b.ctrl_i32
        local skip={}
        for j=0,23 do
            local off=j*116
            local side=u8[off]
            if u8[off+13]==0 and (u8[off+3]~=0 or i32[off*0.25+4]~=-1) then
                if side==0 or side==2 then
                    local pid=i32[off*0.25+8]
                    if pid<0 or pid>21 or side~=(pid<11 and 0 or 2) then
                        skip[side==0 and "home" or "away"]=true
                    else skip[pid]=true end
                elseif side~=1 then return end
            end
        end
        return skip,c
    end
    local cb=cx and cx._fox_ctrl_raw
    local b
    if not fresh123 and fseq and cb and cb.fseq==fseq and cb.m==m and cb.c==c then
        b=cb.b
    else
        b=read(c,24*116)
        if not b then return end
        if fseq and cx then cx._fox_ctrl_raw={fseq=fseq,m=m,c=c,b=b} end
    end
    if not b then return end
    local skip={}
    for j=0,23 do
        local off=j*116
        local side=b:byte(off+1)
        if b:byte(off+14)==0 and (b:byte(off+4)~=0 or integer(b,off+16)~=-1) then
            if side==0 or side==2 then
                local pid=integer(b,off+32)
                if pid<0 or pid>21 or side~=(pid<11 and 0 or 2) then
                    skip[side==0 and "home" or "away"]=true
                else skip[pid]=true end
            elseif side~=1 then return end
        end
    end
    return skip,c
end
-- Respect F10 (including zero), F11, missing module and foreign hooks.
local function cap()
    local j=read(base+scfg.dfcap,19)
    if not j or j:sub(1,6)~="\xff\x25\0\0\0\0" then return 0 end
    local p=integer(j,6,"i64")
    local a=read(p,48)
    if not a or a:sub(1,7)~="\x0f\x2f\x35\x19\0\0\0" or integer(a,40,"i64")~=base+scfg.dfcap_ret then return 0 end
    local d=integer(a,32,"f")
    return d>=0 and d<=12 and d or 0
end
local function dist(p,x,z)
    return math.sqrt((p.x-x)^2+(p.z-z)^2)
end
-- Man-marking table verified directly in FL_2027.exe: tactics base +0x8E08 (0x416F78), table +0x844 (0x964C; get 0x8C50C4, set 0x8C5D43, clear 0x8C5671).
-- Table: 11 u32 per plan, index = marker slot, value = opponent slot, 255 = empty.
local marking=true
local MAX_PAIRS,EMPTY=2,255
local mk
local function forgetMarks()
    mk={[0]={pairs={}},[1]={pairs={}},cool={},marked={}}
end
forgetMarks()
local function word(p) return integer(read(p,4),0) end
local function u32at(buf,i) return integer(buf,i*4,"u32") end
local function selector(t)
    if not t.r or not t.w then return nil end
    local a=read(t.r+0x8e08,4)
    if not a or a~=read(t.w+0x8e08,4) then return nil end
    local n=integer(a,0)
    if n>=0 and n<=2 then return n end
end
-- Return active plan index when native selector is unmodified; fail closed on unknown jmp hook.
local function livePlan(m,t,other)
    local plan=selector(t)
    if not plan then return nil end
    local probe=read(base+scfg.mgr-0x153c088,6)
    if not probe or probe=="\xff\x25\x00\x00\x00\x00" then return nil end
    return plan,"native"
end
local function tableAt(t,plan) return 0x964c+44*plan end
local function allEmpty(t,plan)
    for _,copy in ipairs({t.r,t.w}) do
        local buf=read(copy+tableAt(t,plan),44)
        if not buf then return false end
        for i=0,10 do if u32at(buf,i)~=EMPTY then return false end end
    end
    return true
end
-- Both copies must hold exactly our pairs and nothing else.
local function tableOurs(t,s,plan)
    local want={}
    for _,p in ipairs(mk[s].pairs) do want[p.slot]=p.target end
    for _,copy in ipairs({t.r,t.w}) do
        local buf=read(copy+tableAt(t,plan),44)
        if not buf then return false end
        for i=0,10 do if u32at(buf,i)~=(want[i] or EMPTY) then return false end end
    end
    return true
end
-- Clears a slot only while it still holds our own target.
-- Snapshot roster mapping in bounded reads (RPM buffer is 3072 bytes).
local function roster(m,s)
    local a=m+0x1960+s*40
    local w=read(a,40)
    if not w or w:byte(9)~=1 then return end
    local res=integer(w,16,"i64")
    local b=valid(res) and ptr(res+16)
    if not valid(b) then return end
    local p=b+8
    local cache=integer(w,24,"i64")
    if cache~=0 and cache~=p then return end
    local map=read(p+4,160)
    local n=num(p+0x2eec)
    if not map or not n or n<11 or n>40 then return end
    local ids,seen,seenid={}, {}, {}
    -- Up to four 2668-byte ranges. Never reuse snapshots across calls or teams.
    local blocks={}
    for i=0,39 do
        local v=u32at(map,i)
        if v~=255 then
            if v>39 or seen[v] then return end
            seen[v]=true
            local block=math.floor(v/10)
            local bytes=blocks[block]
            if bytes==nil then
                bytes=read(p+0xdc+block*10*0x128,9*0x128+4)
                if not bytes or #bytes~=9*0x128+4 then bytes=false end
                blocks[block]=bytes
            end
            local id
            if bytes then id=integer(bytes,(v-block*10)*0x128)
            else id=num(p+0xdc+v*0x128) end
            if not id or id<=0 or seenid[id] then return end
            seenid[id]=true; ids[v]=id
        elseif i<11 then return end
    end
    if read(a,40)~=w or ptr(res+16)~=b or read(p+4,160)~=map then return end
    return {res=res,b=b,map=map,n=n,ids=ids}
end
local function snapshot(f)
    local a={m=f.m,mi=S.mi,sign=f.sign,controller=f.controller,clubs=f.clubs}
    for s=0,1 do
        local t=f.tm[s]
        local current=team(f.m,s)
        if current.r~=t.r or current.w~=t.w then return end
        local plan,source=livePlan(f.m,t,f.tm[1-s])
        local raw=selector(t)
        local rr=plan and roles({r=t.r,w=t.w,plan=plan})
        local ro=roster(f.m,s)
        if not rr or rr[0]~=0 or not rr[10] or not ro or raw==nil then return end
        local key={}
        for j=0,10 do key[#key+1]=rr[j] end
        a[s]={r=t.r,w=t.w,plan=plan,source=source,raw=raw,roles=rr,key=table.concat(key,","),ro=ro}
    end
    return a
end
local function compare(a,b,allowSwap)
    if not a or not b or a.m~=b.m or a.mi~=b.mi or a.sign~=b.sign or a.controller~=b.controller or a.clubs~=b.clubs then return false end
    local changed=false
    for s=0,1 do
        local x,y=a[s],b[s]
        if x.r~=y.r or x.w~=y.w or x.plan~=y.plan or x.raw~=y.raw or x.source~=y.source or x.key~=y.key then return false end
        local u,v=x.ro,y.ro
        if u.res~=v.res or u.b~=v.b or u.n~=v.n then return false end
        for k,id in pairs(u.ids) do if v.ids[k]~=id then return false end end
        for k,id in pairs(v.ids) do if u.ids[k]~=id then return false end end
        local swaps={}
        for j=0,39 do
            local old,new=u32at(u.map,j),u32at(v.map,j)
            if old~=new then
                if not allowSwap or old>=40 or new>=40 or j>=math.min(u.n,23) then return false end
                if j<11 then swaps[old]=new
                elseif swaps[new]~=old then return false
                else swaps[new]=nil end
                changed=true
            end
        end
        for _ in pairs(swaps) do return false end
    end
    return true,changed
end
local function lock(side,p,why,split)
    if side.dirty then side.dirty.blocked=true; return end
    side.dirty={at=p.tick,plan=p.plan,snap=p.snap,split=split,blocked=not p.snap}
    logf("MARK recovery pending: %s",why)
end
local function release(s,k,why)
    local side=mk[s]
    local p=table.remove(side.pairs,k)
    mk.marked[p.marker]=nil
    mk.cool[p.marker]=p.tick+90
    local m=ptr(base+scfg.mgr)
    if not m or m==0 or m~=p.m or not body(m,0x28,scfg.ball_vt,4) then return end
    local t=team(m,s)
    if not t or t.r~=p.r or t.w~=p.w then lock(side,p,"binding changed"); side.dirty.blocked=true; return end
    local ok=true
    for _,a in ipairs({p.a,p.b}) do
        if word(a)==p.target then memory.write(a,u32_b(EMPTY)) end
        if word(a)~=EMPTY then ok=false end
    end
    if not ok then
        local a,b=word(p.a),word(p.b)
        local split=(a==p.target and b==EMPTY) or (b==p.target and a==EMPTY)
        lock(side,p,why,split and p or nil)
        if not split then side.dirty.blocked=true end
    end
    logf("MARK released side=%d slot=%d target=%d reason=%s confirmed=%s",s,p.slot,p.target,why,tostring(ok))
end
local function releaseSide(s,why,tick)
    for k=#mk[s].pairs,1,-1 do
        if tick then mk[s].pairs[k].tick=tick end
        release(s,k,why)
    end
end
local function releaseAll(why) releaseSide(0,why) releaseSide(1,why) end
local function recovered(s,t,f,snap)
    local side=mk[s]; local d=side.dirty
    if not d then return true end
    if d.blocked then return false end
    local tick=f.t
    local function block(why) d.blocked=true; logf("MARK RECOVERY_BLOCK side=%d %s",s,why); return false end
    if tick<d.at or tick>d.at+1800 then return block("deadline") end
    local ok,swap=compare(d.snap,snap,true)
    if not ok then return block("context") end
    if d.new then
        if not compare(d.new,snap,false) then return block("unstable XI") end
    elseif swap then d.new=snap; d.first=nil; logf("MARK SUB_RECHECK side=%d",s) end
    if tick<d.at+360 then return false end
    if not allEmpty(t,d.plan) then
        if d.split and not d.first and not d.new then
            local p=d.split
            local empty=string.rep(u32_b(EMPTY),11)
            local own=empty:sub(1,p.slot*4)..u32_b(p.target)..empty:sub(p.slot*4+5)
            local a,b=read(t.r+tableAt(t,d.plan),44),read(t.w+tableAt(t,d.plan),44)
            if (a==own and b==empty) or (b==own and a==empty) then return false end
        end
        return block("nonempty tables")
    end
    if not d.first then d.first=tick; return false end
    if tick<d.first+120 then return false end
    side.dirty=nil
    side.streak=(side.lastRecovery and tick-side.lastRecovery<7200) and math.min(4,(side.streak or 1)+1) or 1
    side.lastRecovery=tick; side.resume=tick+({120,900,2700,5400})[side.streak]
    logf("MARK RECOVERY_OK side=%d tick=%d",s,tick)
    return false
end
local function wide(r) return r==2 or r==3 or r==6 or r==7 or r==9 or r==10 end
local function anchor(f,rr,s,sign)
    local best
    for j=1,10 do
        local i=s*11+j
        if rr[j]==1 and not mk.marked[i] and not f.skip[i] and (not best or f.pos[i].x*sign<f.pos[best].x*sign) then best=i end
    end
    return best
end
local function zone(f,rr,s,sign,i,j,held,cover,extended,oppRoles)
    local r,qrole=rr[i%11],oppRoles[j%11]
    local p,q=f.pos[i],f.pos[j]
    local acquire=({[1]=6,[2]=9,[3]=9,[4]=10,[5]=8,[6]=8,[7]=8})[r]
    if not acquire or i==cover or not cover or f.skip[i] or qrole==0 then return false end
    if dist(p,q.x,q.z)>acquire+(held and 4 or 0) or q.x*sign>(held and 18 or 10) then return false end
    if f.pos[cover].x*sign>q.x*sign-1 then return false end
    if extended and not (wide(r) and wide(qrole)) then return false end
    if r==1 then
        if qrole~=11 and qrole~=12 then return false end
        if math.abs(q.z)>12 then return false end
    elseif wide(r) then
        if not wide(qrole) or p.z*q.z<=0 or math.abs(q.z)<(held and 7 or 10) then return false end
    elseif math.abs(q.z)>(held and 22 or 18) then return false end
    return true
end
-- Match 103. Ratings affect choices within existing zones, never the team dimensions.
local function skill103(p,k)
    local a=p and p.skill103
    return a and a[k] or 0
end
local function markSide(f,s,snap)
    local side=mk[s]; local t=f.tm[s]
    if not snap then releaseSide(s,"snapshot unavailable",f.t); return end
    local a=snap[s]; local plan,rr=a.plan,a.roles
    if side.pairs[1] and not compare(side.pairs[1].snap,snap,false) then releaseSide(s,"context changed",f.t) end
    if side.dirty then
        releaseSide(s,"group cleanup",f.t)
        if not recovered(s,t,f,snap) then return end
    end
    if f.side==1-s then side.defending=f.t end
    if f.side==s or not side.defending or f.t<side.defending or f.t-side.defending>30 then releaseSide(s,"not defending",f.t); return end
    if not tableOurs(t,s,plan) then releaseSide(s,"table changed",f.t); return end
    if f.skip[s==0 and "home" or "away"] then releaseSide(s,"ineligible",f.t); return end
    local sign=s==0 and f.sign or -f.sign
    local first,opp=s*11,(1-s)*11
    local cbs,lb,rb=0,0,0
    for j=1,10 do if rr[j]==1 then cbs=cbs+1 elseif rr[j]==2 then lb=lb+1 elseif rr[j]==3 then rb=rb+1 end end
    local planOk=(plan==0 and a.raw==0) or (plan==1 and ((a.raw==1 and a.source=="native") or (a.raw==0 and type(a.source)=="string" and a.source:sub(1,9)=="override:"))) or plan==2
    local extended=cbs>=3 or plan==1
    local cover=anchor(f,rr,s,sign)
    if not planOk or not cover or cbs<2 or (extended and (lb~=1 or rb~=1 or cbs>3)) then releaseSide(s,"shape or cover",f.t); return end
    local used={}
    for k=#side.pairs,1,-1 do
        local p=side.pairs[k]; p.tick=f.t
        if not zone(f,rr,s,sign,p.marker,opp+p.target,true,cover,extended,snap[1-s].roles) or opp+p.target==f.id or (extended and k>1) then release(s,k,"left zone or lost cover")
        else used[p.target]=true end
    end
    if side.dirty then releaseSide(s,"group cleanup",f.t); return end
    if #side.pairs>=(extended and 1 or MAX_PAIRS) or f.t<(side.resume or 0) or f.t<(side.next or 0) or f.side~=1-s then return end
    side.next=f.t+6
    local best,cost
    for j=1,10 do
        local i,r=first+j,rr[j]
        if r>=1 and r<=7 and not mk.marked[i] and not f.skip[i] and f.t>=(mk.cool[i] or 0) then
            for n=1,10 do
                local q=f.pos[opp+n]
                if not used[n] and opp+n~=f.id and zone(f,rr,s,sign,i,opp+n,false,cover,extended,snap[1-s].roles) then
                    local d=dist(f.pos[i],q.x,q.z)
                    local qr=snap[1-s].roles[n]
                    local penalty=(r==4 and (qr==8 or qr==11) or r==5 and (qr==5 or qr==8) or wide(r) and wide(qr) or r==1) and 0 or 3
                    local score=d+penalty+math.max(0,(q.x-f.pos[i].x)*sign)*0.35+q.x*sign*0.07+dist(q,f.x,f.z)*0.08-0.72*skill103(f.pos[i],"mark")-0.42*skill103(q,"run")
                    if not cost or score<cost then best,cost={marker=i,slot=j,role=r,target=n},score end
                end
            end
        end
    end
    if not best or ptr(base+scfg.mgr)~=f.m or not body(f.m,0x28,scfg.ball_vt,4) then return end
    local fresh=snapshot(f)
    local now=team(f.m,s)
    if not compare(snap,fresh,false) or now.r~=t.r or now.w~=t.w or not tableOurs(t,s,plan) then return end
    local p=best
    p.m,p.r,p.w,p.plan,p.tick,p.snap=f.m,t.r,t.w,plan,f.t,snap
    p.a=t.r+tableAt(t,plan)+p.slot*4; p.b=t.w+tableAt(t,plan)+p.slot*4
    if word(p.a)~=EMPTY or word(p.b)~=EMPTY or not body(f.m,0x28,scfg.ball_vt,4) then return end
    side.pairs[#side.pairs+1]=p; mk.marked[p.marker]=true
    memory.write(p.a,u32_b(p.target)); memory.write(p.b,u32_b(p.target))
    if not tableOurs(t,s,plan) then
        releaseSide(s,"postwrite mismatch",f.t)
        if not side.dirty then lock(side,p,"postwrite cleanup") end
        return
    end
    logf("MARK applied side=%d tick=%d slot=%d target=%d score=%.1f plan=P%d",s,f.t,p.slot,p.target,cost,plan+1)
end

-- Only numeric roster keys may enter the position, follow and marking tables.
local function slot100(i)
    return type(i)=="number" and i>=0 and i<=21 and i==math.floor(i)
end
-- PlayerInfo +0x70, zero-based offsets confirmed against 14 database rows.
-- Recheck the slot every frame. Refresh unchanged bodies in staggered batches.
local function rating103(m,i,t,records)
    if not valid(m) or not slot100(i) then return end
    local off=0x25e0+i*40
    local info=body(m,off,0x259b070,8,false,records,records and i*40)
    S.ratings103=S.ratings103 or {}
    local old=S.ratings103[i]
    if not valid(info) then S.ratings103[i]=nil return end
    if old and old.info==info and old.m==m and t>=old.t and t<old.refresh then return old end
    S.ratings103[i]=nil
    local raw=read(info+0x70,46)
    if not raw or #raw~=46 or body(m,off,0x259b070,8)~=info then return end
    local function value(k)
        local v=raw:byte(k+1)
        if v<30 or v>99 then return nil end
        return clamp((v-75)/22,-1,1)
    end
    local attack,def,control,finish,pass=value(20),value(21),value(24),value(26),value(27)
    local head,tackle,aggr,curl=value(29),value(30),value(31),value(33)
    local pace,power,balance,kick,acc,jump=value(39),value(40),value(41),value(42),value(43),value(44)
    if not (attack and def and control and finish and pass and head and tackle and aggr and curl
            and pace and power and balance and kick and acc and jump) then return end
    local a={m=m,info=info,t=t,refresh=t+1+(i-t-1)%18,pace=pace,acc=acc,balance=balance,
        mark=0.64*def+0.24*tackle+0.12*acc,cover=0.76*def+0.24*acc,
        press=0.39*aggr+0.34*tackle+0.27*acc,duel=0.58*tackle+0.42*power,
        aerial=0.32*jump+0.27*head+0.18*power+0.23*def,
        run=0.66*attack+0.34*control,pass=pass,finish=finish,
        angle=0.53*finish+0.27*kick+0.20*curl,settle=0.42*control+0.33*finish+0.25*attack}
    local weak=raw:byte(39)
    a.weak110=weak<=3 and (weak-1.5)/1.5 or 0
    a.touch110=0.54*control+0.28*(value(25) or control)+0.18*balance
    a.shot110=0.47*finish+0.23*kick+0.18*balance+0.12*attack
    if i%11==0 then
        local aw,catch,clear,ref,reach=value(22),value(34),value(35),value(36),value(37)
        if aw and catch and clear and ref and reach then
            a.gk110={aware=aw,catch=catch,clear=clear,ref=ref,reach=reach}
        end
    end
    S.ratings103[i]=a
    if a.gk110 and pm_ctx then
        pm_ctx.fox_gk111_stats=pm_ctx.fox_gk111_stats or {}
        pm_ctx.fox_gk111_stats[i==0 and 0 or 1]=a.gk110
    end
    -- Match 113: live star-team tier & top attacker/creator slots (zero hardcoded names)
    if pm_ctx and (not S.stars113_t or t-S.stars113_t>=36 or t<S.stars113_t) then
        local count_all=0
        for j=0,21 do if S.ratings103[j] then count_all=count_all+1 end end
        if count_all>=20 then
            S.stars113_t=t
            local xi,top3,tier,sslots={},{},{},{}
            for sd=0,1 do
                local list={}
                local sum,cnt=0,0
                for j=sd*11,sd*11+10 do
                    local r=S.ratings103[j]
                    if r then
                        -- Keep the last team ratings if a player record is incomplete.
                        if type(r.cover)~="number" or type(r.duel)~="number" then return a end
                        local ovr_est=75+22*(0.30*math.max(r.run,r.cover)+0.22*r.pass+0.20*r.touch110+0.14*r.pace+0.14*math.max(r.finish,r.duel))
                        if j%11==0 and r.gk110 then ovr_est=75+22*(0.35*r.gk110.ref+0.25*r.gk110.aware+0.20*r.gk110.reach+0.20*r.gk110.catch) end
                        sum=sum+ovr_est; cnt=cnt+1
                        local atk_sc=(j%11==0) and -99 or (0.30*r.run+0.25*r.pass+0.25*r.finish+0.20*r.touch110)
                        list[#list+1]={slot=j,ovr=ovr_est,atk=atk_sc}
                    end
                end
                table.sort(list,function(x,y) return x.ovr>y.ovr end)
                local xa=cnt>0 and (sum/cnt) or 75
                local t3=((list[1] and list[1].ovr or xa)+(list[2] and list[2].ovr or xa)+(list[3] and list[3].ovr or xa))/3
                xi[sd]=xa; top3[sd]=t3
                tier[sd]=(xa>=81.5 or t3>=86.0) and 2 or ((xa>=78.0 or t3>=82.0) and 1 or 0)
                table.sort(list,function(x,y) return x.atk>y.atk end)
                local map={}
                for k=1,3 do if list[k] and list[k].atk>-50 then map[list[k].slot]=true end end
                sslots[sd]=map
            end
            pm_ctx.fox_stars113={xi=xi,top3=top3,tier=tier,star_slots=sslots}
        end
    end
    return a
end
local function eligible(f,i,origin)
    if f and f.allowed103 and f.allowed103[i]~=nil then return f.allowed103[i] end
    -- Slot or position can disappear during a frame transition. Skip just that request.
    local valid=slot100(i) and (not f or not f.allowed103 or f.allowed103[i]~=nil)
    local p=valid and f and f.pos and f.pos[i]
    if not p or (p.slot100 and p.slot100~=i) or type(p.r)~="number" or not f.cover or not f.skip or not mk or not mk.marked then
        S.badSlot99=(S.badSlot99 or 0)+1
        if S.badSlot99<=3 then
            local key=type(i)=="number" and string.format("%.17g",i) or tostring(i)
            logf("eligibility rejected key=%s kind=%s tick=%s caller=%s",key,type(i),tostring(f and f.t),origin or "setplay")
        end
        return false
    end
    return i~=f.id and not mk.marked[i] and i~=f.cover[math.floor(i/11)] and not f.skip[i] and not f.skip[i<11 and "home" or "away"] and p.r>0
end
local function steer(f,i,x,z,w,limit,reason)
    if not eligible(f,i,reason) or f.out[i] or w<=0 or limit<=0 then return end
    if f.stay95 and f.stay95[i] and reason~="runner95" then return end
    if f.airMarker100==i and reason~="runner95" then return end
    if not (math.abs(x)<=60 and math.abs(z)<=42) then return end
    f.out[i]={clamp(x,-52.3,52.3),clamp(z,-33.8,33.8),math.min(w,1),limit,reason}
    f.count=f.count+1
    return true
end
-- A fast pass with no owner is not automatically a loose-ball contest.
-- Respond locally to a low playable ball, never send a second player chasing it.
-- Fujimura-Sugihara (2005) momentum-adjusted time-to-intercept (ticks, lower = faster arrival).
local function eta_ticks(p,vel,tx,tz)
    local dx,dz=tx-p.x,tz-p.z
    local d=math.sqrt(dx*dx+dz*dz)
    if d<0.05 then return 0.0 end
    local vmag=vel and math.sqrt(vel.x*vel.x+vel.z*vel.z) or 0.0
    local turn_pen=0.0
    if vmag>0.03 then
        local align=(vel.x*dx+vel.z*dz)/(vmag*d)
        turn_pen=clamp(1.0-align,0.0,2.0)*6.5*math.min(1.0,vmag/0.14)
    end
    -- Use first-step acceleration over short distances and pace on longer runs.
    local w=clamp((d-1.5)/10,0,1)
    local speed=0.135*(1+0.12*((1-w)*skill103(p,"acc")+w*skill103(p,"pace")))
    return d/speed+turn_pen*(1-0.14*skill103(p,"balance"))
end
local function contest(f,s)
    if s~=0 and s~=1 then return end
    local sign=s==0 and f.sign or -f.sign
    local own_half=(f.x*sign)<0
    local lead_t=own_half and 2.5 or 2.0
    local x,z=f.x+f.vx*lead_t,f.z+f.vz*lead_t
    local in_box=(math.abs(f.x)>36.0 and math.abs(f.z)<20.5)
    local rebound=(S.broken or (S.owned and f.t-S.owned<=24))
    local max_y=rebound and (own_half and 1.65 or 1.45) or (own_half and 1.45 or 1.15)
    local max_spd=rebound and (own_half and 0.44 or 0.40) or (own_half and 0.38 or 0.31)
    local max_d=in_box and 7.2 or (own_half and 9.8 or 7.6)
    local cb_max_d=in_box and 5.6 or (own_half and 8.2 or 4.8)
    if f.y>max_y or f.speed>max_spd or math.abs(x)>52.4 or math.abs(z)>33.9 then
        S.chase[s]=nil return
    end
    local blocked_close=(f.speed<0.34 or rebound)
    local best,cost=nil,1e5
    for i=s*11,s*11+10 do
        local p=f.pos[i]
        local d=dist(p,x,z)
        -- If a pass was blocked/deflected near the passer, keep the passer in contention
        -- instead of locking him out or rejecting him on the lead-distance check.
        local is_last=(i==S.lastCarrier and f.t-S.owned<=7)
        local rebound_actor=(i==S.lastCarrier and (S.broken or (f.touch and f.touch~=S.lastCarrier)) and p.d<6.5)
        local leaving=is_last and d>p.d+0.04 and not (blocked_close and p.d<6.5) and not rebound_actor
        local human=f.skip[i] or f.skip[s==0 and "home" or "away"]
        local lead_ok=rebound_actor or (d<=p.d+(own_half and 0.55 or 0.36))
        if p.r>0 and p.d<0.5 then S.chase[s]=nil return end
        if not leaving and p.r>0 and d<max_d and lead_ok
            and (human or (eligible(f,i,"contest:4472") and not f.out[i] and (p.r~=1 or d<=cb_max_d))) then
            local t_arr=eta_ticks(p,S.vel[i],x,z)-(S.chase[s]==i and 7.0 or 0.0)-(rebound_actor and 3.5 or 0.0)-2.4*skill103(p,"duel")
            if t_arr<cost then best,cost=i,t_arr end
        end
    end
    -- If the user is closest, leave the challenge to the user.
    if not best or not eligible(f,best,"contest:4478") then S.chase[s]=nil return end
    local p=f.pos[best]
    local d=dist(p,x,z)
    if d<0.5 or (p.r==1 and d>cb_max_d) then S.chase[s]=nil return end
    local u=clamp((max_d-d)/(own_half and 4.6 or 3.8),0,1)
    if u<0.08 then S.chase[s]=nil return end
    local w=own_half and (0.50+0.48*u) or (0.36+0.59*u)
    local lim=own_half and (3.0+6.5*u) or (2.0+6.0*u)
    -- Only commit the chosen outfielder on a short, slow, uncontested recovery.
    if not in_box and p.r>1 and d<=5.0 and f.speed<0.24 and f.y<1.1 then
        w=math.max(w,0.88) lim=math.max(lim,10)
    end
    if in_box then w=w*0.60 lim=lim*0.58 end
    if not steer(f,best,x,z,w,lim,"loose") then S.chase[s]=nil return end
    if S.chase[s]~=best then
        S.follow[best]=nil
        if S.pending[best] then S.interrupted=S.interrupted+1 end
        S.issued=S.issued+1
        S.pending[best]=f.t
        -- Project motion onto this request direction. Exclude players
        -- already running toward it and windows missing a game tick.
        local prev=S.previous and S.previous[best]
        local ux,uz=(x-p.x)/d,(z-p.z)/d
        if prev and f.dt==1 and (p.x-prev.x)*ux+(p.z-prev.z)*uz<0.018 then
            S.follow[best]={waiting=true,x=p.x,z=p.z,ux=ux,uz=uz}
        end
    end
    S.chase[s]=best
end
local function coverShadow(f,s,best,tx,tz,sign,u)
    if s~=0 and s~=1 then return end
    local opp_first=(1-s)*11
    local bx,bz=f.x,f.z
    local d1p=f.pos[best]
    local d1x,d1z=d1p.x-bx,d1p.z-bz
    local d1len=math.sqrt(d1x*d1x+d1z*d1z)
    local u1x,u1z=d1len>0.2 and d1x/d1len or -sign,d1len>0.2 and d1z/d1len or 0
    local best_lane,best_score=nil,1e5
    for j=opp_first,opp_first+10 do
        local q=f.pos[j]
        if j~=f.id and q and q.r>0 then
            local qv=S.vel[j]
            local qx=q.x+(qv and clamp(qv.x*4.0,-1.8,1.8) or 0.0)
            local qz=q.z+(qv and clamp(qv.z*4.0,-1.8,1.8) or 0.0)
            local lx,lz=qx-bx,qz-bz
            local L=math.sqrt(lx*lx+lz*lz)
            if L>=5.5 and L<=26.0 and lx*sign<=3.0 then
                local ux,uz=lx/L,lz/L
                -- Fernandez-Bornn (2018) lane-control penalty: penalize lanes already occupied by D1 or any nearby teammate.
                local cang=ux*u1x+uz*u1z
                local stack_pen=cang>0.86 and (cang-0.86)*22.0 or 0.0
                local best_mate_c=0.0
                for m=s*11,s*11+10 do
                    if m~=best and m~=f.id then
                        local mp=f.pos[m]
                        local mdx,mdz=mp and (mp.x-bx) or 0,mp and (mp.z-bz) or 0
                        if mp and mp.x then
                        local ml=math.sqrt(mdx*mdx+mdz*mdz)
                        if ml>=2.2 and ml<=L*0.85 then
                            local mc=(mdx*ux+mdz*uz)/ml
                            if mc>best_mate_c then best_mate_c=mc end
                        end
                        end
                    end
                end
                if best_mate_c>0.92 then stack_pen=stack_pen+(best_mate_c-0.92)*28.0 end
                local score=lx*sign*0.45+math.abs(qz)*0.14+L*0.08+stack_pen
                if score<best_score then
                    best_score=score
                    best_lane={ux=ux,uz=uz,len=L}
                end
            end
        end
    end
    if not best_lane then S.cover_d2[s]=nil return end
    local lead=clamp(best_lane.len*0.42,4.0,7.2)
    local sx=bx+best_lane.ux*lead-sign*0.65
    local sz=bz+best_lane.uz*lead
    -- Anti-stacking: enforce both distance >= 4.0m from D1 target and angle >= 28 deg from D1 ray.
    local dx1,dz1=sx-tx,sz-tz
    local d12=math.sqrt(dx1*dx1+dz1*dz1)
    local r2x,r2z=sx-bx,sz-bz
    local r2l=math.sqrt(r2x*r2x+r2z*r2z)
    local cang=r2l>0.2 and (r2x*u1x+r2z*u1z)/r2l or 1
    if d12<4.0 or cang>0.88 then
        -- Pick perpendicular side pointing away from D1 ray.
        local sgn=(d1x*(-best_lane.uz)+d1z*best_lane.ux)>=0 and -1 or 1
        local push=math.max(d12<4.0 and (4.2-d12) or 0, cang>0.88 and math.min(2.6,r2l*0.52) or 0)
        push=math.min(push,3.2)
        sx,sz=sx+(-best_lane.uz)*sgn*push,sz+(best_lane.ux)*sgn*push
    end
    sx=clamp(sx,-50.5,50.5)
    sz=clamp(sz,-32.0,32.0)
    local cbs=0
    for i=s*11,s*11+10 do if f.pos[i].r==1 then cbs=cbs+1 end end
    local depth=bx*sign
    local d2,cost=nil,1e5
    for i=s*11,s*11+10 do
        local p=f.pos[i]
        if i~=best and eligible(f,i,"coverShadow:4577") and not f.out[i] and not (f.stay95 and f.stay95[i]) and p.d<14.5
            and dist(p,d1p.x,d1p.z)>=3.2 then
            local allow_cb=(p.r~=1) or (depth<-6 and cbs>=2)
            if allow_cb then
                local pen=p.r==1 and 3.2 or ((p.r==4 or p.r==5) and -0.8 or 0.0)
                local ds=dist(p,sx,sz)
                if ds<11.0 then
                    local v=ds+pen-0.64*skill103(p,"cover")-(S.cover_d2[s]==i and 1.2 or 0.0)
                    if v<cost then d2,cost=i,v end
                end
            end
        end
    end
    if not d2 then S.cover_d2[s]=nil return end
    S.cover_d2[s]=d2
    local d_to=dist(f.pos[d2],sx,sz)
    local u2=clamp((15.0-d_to)/8.5,0.35,1.0)
    local sh_w=depth>0 and 0.36 or 0.46
    steer(f,d2,sx,sz,sh_w*u2*math.max(0.55,u),3.8*u2,"shadow")
end
local function pressure(f,s)
    if s~=0 and s~=1 then return end
    local sign=s==0 and f.sign or -f.sign
    local depth=f.x*sign
    local opp_half=depth>0
    local wide=math.abs(f.z)>16 and depth>0
    local t113_d=pm_ctx and pm_ctx.fox_tactics113 and pm_ctx.fox_tactics113[s]
    local dm113=t113_d and t113_d.mode or 0
    local stars113=pm_ctx and pm_ctx.fox_stars113
    local opp_star=stars113 and stars113.star_slots and stars113.star_slots[1-s] and stars113.star_slots[1-s][f.id]
    local opp_hot=t113_d and t113_d.hot_opp and t113_d.hot_opp==f.id
    local max_press_d=wide and 14.5 or (opp_half and 10.5 or 13.5)
    if dm113==6 then max_press_d=max_press_d+1.4         -- ANTI_TIKI: tighter press trap
    elseif dm113==5 and wide then max_press_d=max_press_d+1.6 -- ANTI_WING: tighter flank shut-down
    elseif dm113==3 then max_press_d=max_press_d-1.0 end -- PROTECT_P2: hold shape deeper
    if (opp_star or opp_hot) and not opp_half then max_press_d=max_press_d+1.2 end
    local has_near_wing=false
    if wide then
        for i=s*11,s*11+10 do
            local p=f.pos[i]
            if (p.r==6 or p.r==7 or p.r==9 or p.r==10) and p.z*f.z>0 and p.d<11.0 then
                has_near_wing=true
                break
            end
        end
    end
    local best,cost=nil,1e5
    local cover,mark,md=nil,nil,1e5
    for i=s*11,s*11+10 do
        local p=f.pos[i]
        local wing=p.r==6 or p.r==7 or p.r==9 or p.r==10
        local fb=p.r==2 or p.r==3
        if fb and p.z*f.z>0 then cover=i end
        if p.r>0 and p.d<max_press_d then
            -- Avoid sending a second man into an existing challenge.
            if p.d<2.2 then S.press[s]=nil S.cover_d2[s]=nil return end
            local v=p.d-0.85*skill103(p,"press")
            if wide and wing and p.z*f.z>0 then v=v-3.2 end
            if wide and (p.r==4 or p.r==5 or (fb and has_near_wing)) then v=v+2 end
            if wide and fb and p.z*f.z>0 and not has_near_wing then v=v-1.2 end
            if p.r==1 then v=v+4 end
            if S.press[s]==i then v=v-1.35 end
            if v<cost then best,cost=i,v end
        end
    end
    if not best or not eligible(f,best,"pressure:4633") or f.pos[best].r==1 then S.press[s]=nil S.cover_d2[s]=nil return end
    local p=f.pos[best]
    S.press[s]=best
    local u=clamp((max_press_d-p.d)/(opp_half and 7.5 or 7.0),0,1)
    local tx=f.x+f.vx*3-sign*1.45
    local tz=f.z+f.vz*3-clamp(f.z*0.052,-1.1,1.1)
    local press_w=opp_half and (0.36*u) or (0.52*u)
    local press_lim=opp_half and (2.5*u) or (3.6*u)
    steer(f,best,tx,tz,press_w,press_lim,"press")
    -- Near full-back protects the same-side outlet when ball is wide.
    if wide and cover and cover~=best and f.pos[cover].d<=24 then
        for j=(1-s)*11,(1-s)*11+10 do
            local q=f.pos[j]
            if j~=f.id and q.r>0 and q.z*f.z>0 and math.abs(q.z)>12 and (q.x-f.x)*sign<0 then
                local d=dist(f.pos[cover],q.x,q.z)
                if d<md and d<9 then mark,md=j,d end
            end
        end
        if mark then
            local q=f.pos[mark]
            steer(f,cover,q.x-1.55*sign,q.z*0.94,0.24*u,1.6,"cover")
        end
    end
    -- Secondary cover-shadow defender blocks the most dangerous forward pass lane.
    f.shadow95={s,best,tx,tz,sign,u}
end
-- Distant defensive targets follow the native line gradually. Allow immediate
-- recovery; never low-pass a break toward goal or a local challenge.
local function back(f,s)
    local sign=s==0 and f.sign or -f.sign
    local depth=f.x*sign
    local level=f.level[s]
    local line=f.line[s]
    local advance=f.cap>0 and S.side==s and f.t-S.since>=18 and level>=2
        and depth>18 and f.side==s
    local threat=100
    for i=(1-s)*11,(1-s)*11+10 do
        local p=f.pos[i]
        if p.r>0 then threat=math.min(threat,p.x*sign) end
    end
    local limit=math.min(f.cap,math.max(0,(line-3)*1.2+(level-2)*1.2))
    local wanted=advance and math.min(limit,(depth-18)*0.54) or 0
    local losing=f.side~=nil and f.side~=s or (f.loose and depth+f.vx*sign*10<12)
    local lift=S.lift[s] or 0
    -- A cross or square pass is ownerless for many ticks. Keep the line
    -- while the ball is safely ahead, without adding any further push.
    if f.loose and S.side==s and f.t-S.owned<=48 and depth>16 then wanted=math.min(lift,limit) end
    lift=lift+clamp(wanted-lift,-0.18*f.dt,0.105*f.dt)
    if losing or f.cap==0 or level<2 or depth<12 then lift=0 end
    lift=math.min(lift,f.cap) S.lift[s]=lift
    local cbs,anchor=0,nil
    for i=s*11,s*11+10 do
        local p=f.pos[i]
        if p.r==1 then
            cbs=cbs+1
            if not anchor or p.x*sign<f.pos[anchor].x*sign-0.65 then anchor=i end
        end
    end
    S.anchor=S.anchor or {}
    local prev=S.anchor[s]
    if anchor and prev and f.pos[prev].r==1 and (f.pos[prev].x-f.pos[anchor].x)*sign<1.4 then anchor=prev end
    S.anchor[s]=anchor
    for i=s*11,s*11+10 do
        local p=f.pos[i]
        local a=f.raw[i]
        local far=p.d>(S.far[i] and 18 or 22)
        S.far[i]=far
        local r=p.r
        local defender=r==1 or r==2 or r==3 or r==4
        if defender and far and eligible(f,i,"back:4702") and not f.out[i] and a and not (losing and f.vx*sign< -0.18) then
            local old=S.smooth[i]
            local ax,az=a.x,a.z
            if old and old.r==r and (ax-p.x)*sign> -3 and dist(old,ax,az)<6 then
                local own_def=depth<0
                local dz_min=own_def and 0.12 or 0.36
                local rate=own_def and 0.42 or 0.20
                local step_cap=own_def and 0.38 or 0.16
                local function follow(prev,v)
                    local d=v-prev
                    if math.abs(d)<dz_min then return prev end
                    return prev+clamp(d*rate,-step_cap,step_cap)*f.dt
                end
                ax,az=follow(old.x,ax),follow(old.z,az)
            end
            S.smooth[i]={x=ax,z=az,r=r}
            if r==1 and lift>0.1 and cbs>=2 and depth>14 and (a.x-p.x)*sign> -3 then
                -- Leave one covering defender if a striker stays on halfway.
                local goal=lift
                if i==anchor then goal=math.min(goal,threat-1.4) end
                if threat< -3 then goal=0 end
                if goal>0 and ax*sign<goal then
                    steer(f,i,sign*goal,az,0.89,7.5,"line")
                end
            end
            if not f.out[i] and (math.abs(ax-a.x)>0.03 or math.abs(az-a.z)>0.03) then
                steer(f,i,ax,az,0.85,depth<0 and 3.0 or 1.45,"calm")
            end
        else S.smooth[i]=nil end
    end
end
-- Let native runs deal with an intact pass. Never choose or move a receiver here.
local freePass=true
local function inTransit(f)
    local age=f.t-S.owned
    local last=S.flight
    S.flight=nil
    if not freePass or S.broken or not S.side or age>125 or f.y>1.05 then return false end
    -- Instant deflection/block break: ball_touch flipped to a different player while loose.
    if f.touch and f.touch>=0 and f.touch<=21 and S.lastTouch and f.touch~=S.lastTouch and f.touch~=S.lastCarrier then
        S.broken=true
        return false
    end
    -- Slow/blocked ball staying right next to the last actor: immediately return both sides to contest.
    local lc=S.lastCarrier and f.pos[S.lastCarrier]
    if lc and ((f.speed<0.25 and age>=2) or (f.speed<0.42 and age>=3 and age<=14)) and dist(lc,f.x,f.z)<4.8 then
        S.broken=true
        return false
    end
    if last then
        local dot=f.vx*last.vx+f.vz*last.vz
        -- Sharp turn, stop or new impulse returns both sides to contest this tick.
        if f.speed<0.065 or dot<0.94*last.speed*f.speed
           or f.speed<last.speed*(0.77-0.015*f.dt) or f.speed>last.speed*1.24+0.016 then
            S.broken=true
            return false
        end
    elseif age>12 or f.speed<0.115 or f.speed>0.70 then return false end
    local ux,uz=f.vx/f.speed,f.vz/f.speed
    local best_mate,best_opp=1e5,1e5
    local plausible=false
    for i=0,21 do
        if i~=S.lastCarrier then
            local p=f.pos[i]
            local dx,dz=p.x-f.x,p.z-f.z
            local along=dx*ux+dz*uz
            local cross=math.abs(dx*uz-dz*ux)
            local ticks=math.max(0,along/f.speed)
            if along> -0.45 and ticks<=95 and cross<=1.25+math.min(5.5,ticks*0.105) then
                local eta=eta_ticks(p,S.vel[i],f.x+ux*math.min(along,10.0),f.z+uz*math.min(along,10.0))
                if math.floor(i/11)==S.side then
                    plausible=true
                    if eta<best_mate then best_mate=eta end
                elseif eta<best_opp then best_opp=eta end
            end
        end
    end
    -- Spearman-style race check: if an opponent reaches the pass lane decisively earlier, break immediately.
    if not plausible or best_opp+9.0<best_mate then
        S.broken=true
        return false
    end
    S.flight={speed=f.speed,vx=f.vx,vz=f.vz}
    return true
end

-- Phase 1 Elastic Formation Shield (Frencken 2011 + Reynolds separation/springs + Bialkowski partner cover).
-- Runs on BOTH teams, INCLUDING inside 22m where back() turns off.
-- Explicitly treats user-controlled defender (f.skip[pid]) as a live fixed anchor node so AI teammates react around you.
-- Wide Fullback-on-Fullback Lock & Build-Up Press (modern pressing shape).
-- On an open flank (no deeper opposing threat pinning our FB back), our LB/RB steps tight
-- onto the opposing wide outlet/FB (e.g. Hakimi). If an opposing winger IS pinning our FB
-- deeper on that flank, our FB holds safely and our same-flank Winger/Wide Mid locks onto
-- the opposing FB instead â€” so nobody is left with 20m of free grass AND no winger gets free in behind.
local function wideFullbackPress(f,s)
    if s~=0 and s~=1 then return end
    local sign=s==0 and f.sign or -f.sign
    local defending_now=(f.side==1-s)
    local defending_recent=(f.loose and S.side==1-s and f.t-(S.owned or -100)<=36)
    if not (defending_now or defending_recent) then
        for j=1,10 do S.fb_lock[s*11+j]=nil end
        return
    end
    local depth=f.x*sign
    if depth< -26.0 or f.y>1.8 then return end
    local dna=pm_ctx and pm_ctx.fhe_dna and pm_ctx.fhe_dna[s]
    local def_line=dna and dna.def_line or 5
    local press_val=dna and dna.press or 0.5
    local lvl=f.level[s] or 2
    local agg=clamp(0.45*press_val+0.55*(def_line/10.0)+(lvl-2)*0.08,0.0,1.0)
    if agg<0.20 then return end
    local max_opp_x=22.0+agg*28.0
    local min_safe_x=math.max(-20.0,depth-26.0)
    local cb_z,cb_n=0.0,0
    for j=1,10 do
        local p=f.pos[s*11+j]
        if p and p.r==1 then cb_z=cb_z+p.z cb_n=cb_n+1 end
    end
    if cb_n>0 then cb_z=cb_z/cb_n end
    local opp_first=(1-s)*11
    local used_opp={}
    local function has_deeper_threat(side_z,target_oj,target_qx,fb_x)
        -- Returns true if another opponent (winger/mid/fwd) is sitting closer to our goal
        -- on the same flank behind target_oj, pinning our FB deep.
        for n=1,10 do
            local k=opp_first+n
            if k~=target_oj then
                local op=f.pos[k]
                if op and op.r>=6 and op.z*side_z>0 and math.abs(op.z)>=11.0 then
                    local oqx=op.x*sign
                    if oqx<target_qx-4.0 and oqx<fb_x+12.0 then
                        return true
                    end
                end
            end
        end
        return false
    end
    local function apply_lock(i,side_z,best_j,max_lim_base)
        used_opp[best_j]=true
        local q=f.pos[best_j]
        local qv=S.vel[best_j]
        local is_carrier=(best_j==f.id)
        local same_ball_flank=(f.z*side_z> -4.0)
        local tx,tz,w,lim
        if is_carrier then
            local standoff=1.1+(1.0-agg)*1.2
            tx=q.x+f.vx*3.0-sign*standoff
            tz=q.z+f.vz*3.0-side_z*clamp(math.abs(q.z)-18.0,0.0,12.0)*0.08
            w=clamp(0.46+0.26*agg,0.46,0.72)
            lim=clamp(max_lim_base*0.75+9.0*agg,7.0,18.0)
        else
            local base_so=1.9+(1.0-agg)*1.6
            local standoff=same_ball_flank and base_so or (base_so+0.8)
            local shade=same_ball_flank and clamp(0.8+(1.0-agg)*1.0,0.8,1.8) or clamp(1.4+(1.0-agg)*1.4,1.4,2.8)
            local lead_x=qv and clamp(qv.x*4.5,-2.0,2.0) or 0.0
            local lead_z=qv and clamp(qv.z*3.5,-1.4,1.4) or 0.0
            tx=q.x+lead_x-sign*standoff
            tz=q.z+lead_z-side_z*shade
            w=same_ball_flank and clamp(0.38+0.16*agg,0.38,0.54) or clamp(0.30+0.14*agg,0.30,0.44)
            lim=same_ball_flank and clamp(max_lim_base*0.80+8.0*agg,7.0,16.0) or clamp(max_lim_base*0.70+6.0*agg,6.0,13.0)
        end
        if tx*sign>= -20.0 then
            tx=clamp(tx,-48.0,48.0)
            tz=clamp(tz,-32.8,32.8)
            steer(f,i,tx,tz,w,lim,is_carrier and "fbpress" or "fbcover")
            if f.out[i] and (f.out[i][5]=="fbpress" or f.out[i][5]=="fbcover") then
                S.fb_n=(S.fb_n or 0)+1
            end
        end
    end
    local function already_covered(skip_i,oj,q,d_self)
        local is_carrier=(oj==f.id)
        local thr=is_carrier and 4.4 or 5.5
        for m=s*11,s*11+10 do
            if m~=skip_i and m~=f.id then
                local mp=f.pos[m]
                if mp and mp.r>0 then
                    local dm=dist(mp,q.x,q.z)
                    if dm<thr and dm<d_self-0.5 then return true end
                end
            end
        end
        return false
    end
    -- Pass 1: Same-flank fullbacks (LB/RB) jump onto opposing wide outlets when the flank behind is safe.
    for j=1,10 do
        local i=s*11+j
        local p=f.pos[i]
        if p and (p.r==2 or p.r==3) and eligible(f,i,"wideFullbackPress:4891") and not f.out[i] then
            local side_z=(math.abs(p.z)>3.0) and (p.z>=0 and 1.0 or -1.0) or (p.z>=cb_z and 1.0 or -1.0)
            local held=S.fb_lock[i]
            local min_qz=held and 11.5 or 14.0
            local fb_x=p.x*sign
            local best_j,best_score=nil,1e5
            for n=1,10 do
                local oj=opp_first+n
                local q=f.pos[oj]
                if q and not used_opp[oj] and (q.r==2 or q.r==3 or q.r==6 or q.r==7 or q.r==9 or q.r==10) then
                    local qx=q.x*sign
                    local on_flank=(q.z*side_z>0 and math.abs(q.z)>=min_qz)
                    if on_flank and qx>=min_safe_x and qx<=max_opp_x
                        and not has_deeper_threat(side_z,oj,qx,fb_x) then
                        local d_fb=dist(p,q.x,q.z)
                        local is_carrier=(oj==f.id)
                        local max_jump=is_carrier and 34.0 or 26.0
                        if d_fb<=max_jump and not already_covered(i,oj,q,d_fb) then
                            local score=math.abs(q.x-f.x)*0.40+d_fb*0.25
                            if is_carrier then score=score-18.0 end
                            if held==oj then score=score-2.5 end
                            if f.z*side_z>0 and math.abs(f.z)>12.0 then score=score-2.0 end
                            if score<best_score then best_j,best_score=oj,score end
                        end
                    end
                end
            end
            S.fb_lock[i]=best_j
            if best_j then apply_lock(i,side_z,best_j,10.0) end
        else
            S.fb_lock[i]=nil
        end
    end
    -- Pass 2: Same-flank Wingers/Wide Mids (LM/RM/LWF/RWF) pick up any remaining open opposing FB (r=2/3)
    -- when our own FB is pinned deeper by an opposing winger (unless the winger is tightly marking someone else).
    for j=1,10 do
        local i=s*11+j
        local p=f.pos[i]
        if p and (p.r==6 or p.r==7 or p.r==9 or p.r==10) and eligible(f,i,"wideFullbackPress:4929") and not f.out[i] then
            local side_z=(math.abs(p.z)>3.0) and (p.z>=0 and 1.0 or -1.0) or (p.z>=cb_z and 1.0 or -1.0)
            local busy=false
            for n=1,10 do
                local op=f.pos[opp_first+n]
                if op and op.r>0 and op.r~=2 and op.r~=3 and dist(p,op.x,op.z)<2.8 then
                    busy=true break
                end
            end
            if not busy then
            local held=S.fb_lock[i]
            local min_qz=held and 10.0 or 11.5
            local best_j,best_score=nil,1e5
            for n=1,10 do
                local oj=opp_first+n
                local q=f.pos[oj]
                if q and not used_opp[oj] and (q.r==2 or q.r==3) then
                    local qx=q.x*sign
                    local on_flank=(q.z*side_z>0 and math.abs(q.z)>=min_qz)
                    if on_flank and qx>=min_safe_x and qx<=max_opp_x then
                        local d_w=dist(p,q.x,q.z)
                        local is_carrier=(oj==f.id)
                        if d_w<=(is_carrier and 34.0 or 30.0) and not already_covered(i,oj,q,d_w) then
                            local score=math.abs(q.x-f.x)*0.35+d_w*0.30
                            if is_carrier then score=score-16.0 end
                            if held==oj then score=score-2.5 end
                            if score<best_score then best_j,best_score=oj,score end
                        end
                    end
                end
            end
            S.fb_lock[i]=best_j
            if best_j then apply_lock(i,side_z,best_j,8.0) end
            else
                S.fb_lock[i]=nil
            end
        elseif p and (p.r==6 or p.r==7 or p.r==9 or p.r==10) then
            S.fb_lock[i]=nil
        end
    end
end

local function pm_ls_cmp(a,b) local pos=pm_b.ls_pos; return pos[a].z<pos[b].z end
local function pm_rp95_cmp(x,y) return x.score>y.score or x.score==y.score and x.j<y.j end
local function lineShield(f,s)
    local sign=s==0 and f.sign or -f.sign
    local dna=pm_ctx and pm_ctx.fhe_dna and pm_ctx.fhe_dna[s]
    local comp=dna and dna.compactness or 5
    local phi=S.phi[s] or 0.5
    -- Tighter lateral spacing out-of-possession (phi=0) and for high-compactness teams.
    local t113_ls=pm_ctx and pm_ctx.fox_tactics113 and pm_ctx.fox_tactics113[s]
    local ls_m=t113_ls and t113_ls.mode or 0
    local ls_tight=(ls_m==5 and 0.9 or (ls_m==3 and 0.6 or (ls_m==6 and 0.4 or 0.0)))
    local max_gap=clamp(16.0-comp*0.25+phi*1.6-ls_tight,12.2,16.5)
    local max_cb_gap=clamp(13.8-comp*0.22+phi*1.2-ls_tight*0.8,10.6,14.5)
    local min_sep=5.5
    local min_cb_sep=5.8
    local defs={}
    local cbs={}
    local sum_z=0.0
    for j=1,10 do
        local i=s*11+j
        local p=f.pos[i]
        if p and (p.r==1 or p.r==2 or p.r==3) then
            defs[#defs+1]=i
            sum_z=sum_z+p.z
            if p.r==1 then cbs[#cbs+1]=i end
        end
    end
    if #defs<3 then return end
    -- Sort back line laterally by Z (left-to-right on pitch).
    pm_b.ls_pos=f.pos
    table.sort(defs,pm_ls_cmp)
    -- Only kick in aggressively when defending or in defensive transition (phi < 0.72), or on hard overlap anytime.
    local forces={}
    local reasons={}
    local function add_f(i,fx,fz,tag)
        if not eligible(f,i,"lineShield:5000") or f.out[i] then return end
        local cur=forces[i]
        if not cur then forces[i]={x=fx,z=fz}; reasons[i]=tag
        else cur.x=cur.x+fx; cur.z=cur.z+fz end
    end
    -- (A) Hard anti-overlap repulsion between ANY pair of defenders (including user-controlled pid!).
    for a=1,#defs do
        for b=a+1,#defs do
            local ia,ib=defs[a],defs[b]
            local pa,pb=f.pos[ia],f.pos[ib]
            local dx,dz=pb.x-pa.x,pb.z-pa.z
            local d=math.sqrt(dx*dx+dz*dz)
            local thr=(pa.r==1 and pb.r==1) and min_cb_sep or min_sep
            if d<thr then
                local ux,uz
                if d>0.15 then ux,uz=dx/d,dz/d
                else ux,uz=0.0,(pa.z<=pb.z) and 1.0 or -1.0 end
                local push=clamp((thr-d)*0.85,0.6,2.8)
                local ea,eb=eligible(f,ia,"lineShield:5018") and not f.out[ia],eligible(f,ib,"lineShield:5018") and not f.out[ib]
                if ea and eb then
                    local ov_tag=(pa.r==1 and pb.r==1) and "ov_cb" or "ov"
                    add_f(ia,-ux*push*0.55,-uz*push*0.55,ov_tag)
                    add_f(ib, ux*push*0.55, uz*push*0.55,ov_tag)
                elseif ea then
                    -- Partner is user-controlled or locked: AI defender absorbs the full separation!
                    add_f(ia,-ux*push,-uz*push,"ov")
                elseif eb then
                    add_f(ib, ux*push, uz*push,"ov")
                end
            end
        end
    end
    -- (B) Vacated-lane lateral gap closure:
    --     CB-CB gaps pull BOTH CBs inward to seal the central channel;
    --     CB-FB gaps ONLY tuck the FB inward so CBs are never yanked wide onto a FB.
    if phi<0.78 then
        local ball_z_bias=clamp(f.z*0.16,-4.0,4.0)
        for k=1,#defs-1 do
            local ia,ib=defs[k],defs[k+1]
            local pa,pb=f.pos[ia],f.pos[ib]
            local zgap=pb.z-pa.z
            local both_cb=(pa.r==1 and pb.r==1)
            local thr=both_cb and max_cb_gap or max_gap
            if zgap>thr then
                local excess=math.min(zgap-thr,5.0)
                local ea=eligible(f,ia,"lineShield:5044") and not f.out[ia] and reasons[ia]~="ov"
                local eb=eligible(f,ib,"lineShield:5045") and not f.out[ib] and reasons[ib]~="ov"
                if both_cb then
                    local sa=clamp((pa.z<ball_z_bias and 0.65 or 0.45)*excess,0.5,3.8)
                    local sb=clamp((pb.z>ball_z_bias and 0.65 or 0.45)*excess,0.5,3.8)
                    if ea and eb then
                        add_f(ia,0.0, sa,"gap")
                        add_f(ib,0.0,-sb,"gap")
                    elseif ea then add_f(ia,0.0, math.min(excess*0.95,4.2),"gap")
                    elseif eb then add_f(ib,0.0,-math.min(excess*0.95,4.2),"gap") end
                else
                    -- Only tuck a full-back inward when defending centrally in our own half
                    -- AND that flank has no opposing wide outlet occupying it.
                    local depth=f.x*sign
                    local function flank_occupied(fbp)
                        if f.z*fbp.z>0 and math.abs(f.z)>12.0 then return true end
                        for j=(1-s)*11,(1-s)*11+10 do
                            local q=f.pos[j]
                            if q and (q.r==2 or q.r==3 or q.r==6 or q.r==7 or q.r==9 or q.r==10)
                                and q.z*fbp.z>0 and math.abs(q.z)>14.0 and math.abs(q.x-fbp.x)<28.0 then
                                return true
                            end
                        end
                        return false
                    end
                    if depth<= -20.0 and math.abs(f.z)<=12.0 then
                        if pa.r~=1 and ea and not flank_occupied(pa) then
                            add_f(ia,0.0,clamp(excess*0.65,0.5,3.2),"gap")
                        elseif pb.r~=1 and eb and not flank_occupied(pb) then
                            add_f(ib,0.0,-clamp(excess*0.65,0.5,3.2),"gap")
                        end
                    end
                end
            end
        end
    end
    -- (C) Partner CB goal-side cover drop when one CB (incl. user-controlled CB!) steps out forward.
    if #cbs>=2 and phi<0.72 and f.side~=s then
        local front_cb,back_cb=cbs[1],cbs[2]
        if f.pos[back_cb].x*sign>f.pos[front_cb].x*sign then
            front_cb,back_cb=back_cb,front_cb
        end
        local step_diff=(f.pos[front_cb].x-f.pos[back_cb].x)*sign
        local user_stepped=(f.skip[front_cb]~=nil)
        if step_diff>(user_stepped and 3.0 or 3.2) and step_diff<16.0 then
            local ea=eligible(f,back_cb,"lineShield:5089") and not f.out[back_cb]
            if ea then
                local drop=-sign*clamp(step_diff*0.28,0.8,2.6)
                -- Also tuck slightly toward the stepped CB's lane to cover space in behind.
                local tuck=clamp((f.pos[front_cb].z-f.pos[back_cb].z)*0.22,-2.2,2.2)
                add_f(back_cb,drop,tuck,"cov")
            end
        end
    end
    -- Apply combined soft forces relative to native raw target (or current pos if raw stale).
    for i,fv in pairs(forces) do
        local mag=math.sqrt(fv.x*fv.x+fv.z*fv.z)
        if mag>0.35 then
            local base_p=f.raw[i] or f.pos[i]
            local lim=clamp(mag,0.6,2.4)
            local w
            if reasons[i]=="ov_cb" then w=clamp(0.38+mag*0.09,0.38,0.58)
            elseif reasons[i]=="ov" then w=clamp(0.25+mag*0.08,0.25,0.45)
            else w=clamp(0.18+mag*0.07,0.18,0.38) end
            steer(f,i,base_p.x+fv.x,base_p.z+fv.z,w,lim,"shield")
            if f.out[i] and f.out[i][5]=="shield" then
                if reasons[i]=="ov" or reasons[i]=="ov_cb" then S.ls_ov=S.ls_ov+1
                elseif reasons[i]=="gap" then S.ls_gap=S.ls_gap+1
                else S.ls_cov=S.ls_cov+1 end
            end
        end
    end
end

-- Phase 3 Attacking & Transition Formation Mesh (Shaw & Glickman 2019 + Frencken 2011 + F&B Space Gen).
-- Gentle soft forces (w=0.18..0.44) so Konami's runs, diagonals, and offside awareness stay natural.
-- Match106: compare trajectories in pitch metres over a short tick horizon.
-- Only steer off-ball AI targets. Never move the player or ball directly.
local function separation106(dx,dz,vx,vz)
    local u=clamp(-(dx*vx+dz*vz)/math.max(0.000001,vx*vx+vz*vz),0,7)
    return math.sqrt((dx+u*vx)^2+(dz+u*vz)^2)
end
-- Return a small lateral request only for a closing crossing off the ball.
local function sidestep106(p,v,q,w)
    if not v or not w or not q or p.d<8 or q.d<7 then return end
    local dx,dz=q.x-p.x,q.z-p.z
    if math.abs(dx)>2.25 or math.abs(dz)>2.25 then return end
    local d2=dx*dx+dz*dz
    local speed=math.sqrt(v.x*v.x+v.z*v.z)
    if d2<0.65^2 or d2>2.25^2 or speed<0.055 or speed>0.19 then return end
    local vx,vz=w.x-v.x,w.z-v.z
    if dx*vx+dz*vz>=-0.035 or dx*v.x+dz*v.z<=0 then return end
    local near=separation106(dx,dz,vx,vz)
    if near>=0.62 then return end
    local side=(v.x*dz-v.z*dx)>=0 and -1 or 1
    local offset=side*(0.44+0.38*(1-near/0.62))/speed
    return -v.z*offset,v.x*offset
end
local function phaseMesh(f,s)
    local sign=s==0 and f.sign or -f.sign
    local dna=pm_ctx and pm_ctx.fhe_dna and pm_ctx.fhe_dna[s]
    local sup=dna and dna.support_range or 5
    local direct=dna and dna.direct or 0.5
    local press=dna and dna.press or 0.5
    local phi=S.phi[s] or 0.5
    local age=f.t-(S.since or f.t)

    -- Defensive-transition rest-defense snap (when possession flips against team s).
    if f.side~=s and phi>=0.18 and phi<=0.82 and age<=90 then
        local depth=f.x*sign
        if depth<18 then
            for j=1,10 do
                local i=s*11+j
                local p=f.pos[i]
                if p and (p.r==2 or p.r==3 or p.r==4) and eligible(f,i,"phaseMesh:5133") and not f.out[i] then
                    local base_p=f.raw[i] or p
                    -- Only pull back players caught ahead of the ball / high line.
                    local ahead=(p.x-f.x)*sign
                    if ahead>2.0 then
                        local drop=-sign*clamp(1.2+press*1.0+ahead*0.18,1.2,3.4)
                        local tuck=clamp(-p.z*0.08,-1.8,1.8)
                        steer(f,i,base_p.x+drop,base_p.z+tuck,clamp(0.28+0.14*phi,0.28,0.44),2.8,"trn")
                        if f.out[i] and f.out[i][5]=="trn" then S.am_trn=S.am_trn+1 end
                    end
                end
            end
        end
        return
    end

    -- In-possession & attacking-transition mesh.
    if f.side~=s or phi<0.45 then return end
    local min_sep=clamp(5.8+sup*0.28,6.2,8.2)
    local atk_ids={}
    for j=1,10 do
        local i=s*11+j
        local p=f.pos[i]
        if p and p.r>=4 and p.r<=12 and i~=f.id then
            atk_ids[#atk_ids+1]=i
        end
    end
    local forces={}
    local tags={}
    local function add_f(i,fx,fz,tag)
        if not eligible(f,i,"phaseMesh:5163") or f.out[i] then return end
        local cur=forces[i]
        if not cur then forces[i]={x=fx,z=fz}; tags[i]=tag
        else cur.x=cur.x+fx; cur.z=cur.z+fz end
    end

    -- (A) Attacking anti-bunching repulsion (creates clean passing triangles, never crowds carrier).
    -- Playmaking-stat-based spacing: elite passers/receivers open cleaner triangles for BOTH teams (incl. user AI teammates).
    local function pm_score(idx)
        local pl=f.pos[idx]
        if not pl then return 0.0 end
        return clamp(0.45*skill103(pl,"pass")+0.30*skill103(pl,"touch110")+0.25*skill103(pl,"run"),-1.0,1.0)
    end
    local c_pass=(f.id and f.id<22 and f.pos[f.id]) and skill103(f.pos[f.id],"pass") or 0.0
    for a=1,#atk_ids do
        for b=a+1,#atk_ids do
            local ia,ib=atk_ids[a],atk_ids[b]
            local pa,pb=f.pos[ia],f.pos[ib]
            local dx,dz=pb.x-pa.x,pb.z-pa.z
            local d=math.sqrt(dx*dx+dz*dz)
            local projected=d
            local va,vb=S.vel[ia],S.vel[ib]
            local pair_sep=min_sep+0.45*(pm_score(ia)+pm_score(ib))
            if d<pair_sep+1 and va and vb and pa.d>=6 and pb.d>=6 and f.y<=1.6 and not f.spLock then
                projected=math.max(d-0.85,separation106(dx,dz,vb.x-va.x,vb.z-va.z))
            end
            if projected<pair_sep then
                local ux,uz
                if d>0.15 then ux,uz=dx/d,dz/d
                else ux,uz=0.0,(ia<ib) and 1.0 or -1.0 end
                local push=clamp((pair_sep-projected)*0.72,0.6,3.2)
                local ea,eb=eligible(f,ia,"phaseMesh:5181") and not f.out[ia],eligible(f,ib,"phaseMesh:5181") and not f.out[ib]
                if ea and eb then
                    add_f(ia,-ux*push*0.5,-uz*push*0.5,"sep")
                    add_f(ib, ux*push*0.5, uz*push*0.5,"sep")
                elseif ea then add_f(ia,-ux*push,-uz*push,"sep")
                elseif eb then add_f(ib, ux*push, uz*push,"sep") end
            end
        end
    end

    if f.y<=1.2 and not f.spLock and f.pstate==1 then
        local first=(1-s)*11
        for _,i in ipairs(atk_ids) do
            local p=f.pos[i]
            if not f.out[i] and not forces[i] and p.d>=8 and eligible(f,i,"avoid106") then
                for j=first+1,first+10 do
                    local ax,az=sidestep106(p,S.vel[i],f.pos[j],S.vel[j])
                    if ax then
                        add_f(i,ax,az,"avoid106")
                        break
                    end
                end
            end
        end
    end
    -- (B) Half-space & far-side width stretching (Fernandez & Bornn 2018 space generation).
    local ball_wide=math.abs(f.z)>10.0
    local atk_trans=(age<=75 and direct>=0.42)
    for _,i in ipairs(atk_ids) do
        local p=f.pos[i]
        local r=p.r
        local pm=pm_score(i)
        local pm_mul=1.0+0.35*pm
        -- Keep a passing outlet on either flank when building centrally (BOTH teams; eligible() protects user-controlled player).
        if not ball_wide and not f.spLock and f.id and f.id<22 and f.x*sign>=12 and f.x*sign<39
            and (r==6 or r==7 or r==9 or r==10) and tags[i]~="sep"
            and math.abs(p.z)>3 and math.abs(p.z)<18 and p.x*sign<40 and p.d<26 then
            local dz=(p.z>0 and 1 or -1)*math.min(3.4,(18.5-math.abs(p.z))*0.52*pm_mul)
            local free=true
            for k=0,21 do
                if i~=k and dist(f.pos[k],p.x,p.z+dz)<3 then free=false break end
            end
            if free then add_f(i,0,dz,"sup") end
        end
        -- Far-side wide player stretches pitch horizontally when ball is on opposite flank.
        if ball_wide and (r==6 or r==7 or r==9 or r==10) and p.z*f.z<0 then
            local want_z=(p.z>=0 and 1 or -1)*clamp(20.0+sup*0.8,21.0,27.5)
            local dz=want_z-p.z
            if math.abs(dz)>2.0 then
                add_f(i,0.0,clamp(dz*0.32*pm_mul,-2.6,2.6),"sup")
            end
        end
        -- Un-stack midfielder/forward standing directly in ball carrier's vertical lane (playmakers clear lanes faster).
        local dx_b=(p.x-f.x)*sign
        local dz_b=p.z-f.z
        if tags[i]~="sep" and dx_b>1.5 and dx_b<9.5 and math.abs(dz_b)<3.8 then
            local out_sgn=(dz_b>=0) and 1.0 or -1.0
            if math.abs(p.z)>26.0 then out_sgn=(p.z>0) and -1.0 or 1.0 end
            add_f(i,0.0,out_sgn*clamp((4.3-math.abs(dz_b))*0.58*pm_mul,0.6,2.4),"sup")
        end
        -- High-playmaking CM/DM/AM step into open passing pockets during controlled buildup (scales heavily with pass/touch/run).
        if not atk_trans and tags[i]~="sep" and not f.spLock and pm>0.12 and (r==4 or r==5 or r==6 or r==7 or r==8)
            and p.d>=6.5 and p.d<=22.0 and p.x*sign<36.0 then
            local pocket_x=sign*clamp(0.45+0.95*pm+0.30*c_pass,0.3,1.8)
            local pocket_z=(dz_b>=0 and 1.0 or -1.0)*clamp(0.35+0.75*pm,0.2,1.2)
            add_f(i,pocket_x,pocket_z,"sup")
        end
        -- (C) Attacking-transition vertical burst scaled by FHE directness + player playmaking + carrier vision (capped safe for offside).
        if atk_trans and tags[i]~="sep" and (r==8 or r==9 or r==10 or r==11 or r==12) and p.x*sign<36.0 then
            local push_x=sign*clamp((0.8+direct*1.4)*(1.0+0.38*pm+0.18*c_pass),0.7,2.8)
            add_f(i,push_x,0.0,"trn")
        end
    end

    local recent=S.mesh106 or {}
    S.mesh106={}
    for i,fv in pairs(forces) do
        if (tags[i]=="sep" or tags[i]=="avoid106") and f.pos[i].d>=6 then
            local old=recent[i]
            if old and f.t>old.t and f.t-old.t<=6 then
                -- Smooth the correction alone so the native run target remains live.
                local k=0.6^(f.t-old.t)
                fv.x=fv.x*(1-k)+old.x*k
                fv.z=fv.z*(1-k)+old.z*k
            end
            S.mesh106[i]={t=f.t,x=fv.x,z=fv.z}
        end
        local mag=math.sqrt(fv.x*fv.x+fv.z*fv.z)
        if mag>0.40 then
            local base_p=f.raw[i] or f.pos[i]
            local lim=clamp(mag,0.6,3.4)
            local w=tags[i]=="sep" and clamp(0.28+mag*0.07,0.28,0.42) or clamp(0.18+0.08*pm_score(i)+mag*0.05,0.14,0.34)
            steer(f,i,base_p.x+fv.x,base_p.z+fv.z,w,lim,"mesh")
            if f.out[i] and f.out[i][5]=="mesh" then
                if tags[i]=="avoid106" then f.avoid106=(f.avoid106 or 0)+1 end
                if tags[i]=="sep" then S.am_sep=S.am_sep+1
                elseif tags[i]=="trn" then S.am_trn=S.am_trn+1
                else S.am_sup=S.am_sup+1 end
            end
        end
    end
end

stopMarks=releaseAll
-- Cover the inside shoulder, protect an unmarked far-side runner, then level the spare CB.
-- Only unassigned players can move. Never pull a close marker away from his man.
-- Use the same pitch snapshot for pass lanes and off-ball coverage.
-- A player can be free of a marker yet unreachable through a closing lane.
-- Predict a reachable landing zone from the measured vertical velocity in metres/tick.
-- The bound includes the first bounce only while the same pass is still advancing.
-- Forecast from the observed ball only. Never feed changes back into ball physics.
local function flight109(f)
    local last=S.arc109
    S.arc109=nil
    if not f.loose or not slot100(f.touch) or not f.vy100 or f.dt>3
        or f.speed<0.045 or f.speed>0.72 or math.abs(f.vy100)>0.36 then return end
    local a={t=f.t,owner=f.touch,vx=f.vx,vz=f.vz,speed=f.speed,vy=f.vy100,drag=0.0048,turn=0}
    S.arc109=a
    if not last or last.owner~=f.touch or f.t-last.t~=f.dt or last.speed<0.045 then return end
    local dot=(last.vx*f.vx+last.vz*f.vz)/(last.speed*f.speed)
    local ratio=f.speed/last.speed
    if dot<0.99 or ratio<0.87 or ratio>1.09 or math.abs(f.vy100-last.vy)>0.042 then return end
    a.drag=clamp(last.drag*0.8+0.2*(1-ratio)/f.dt,0.001,0.011)
    local bend=(last.vx*f.vz-last.vz*f.vx)/(last.speed*f.speed*f.dt)
    a.turn=clamp(last.turn*0.75+0.25*bend,-0.004,0.004)
    local g=0.00285
    local vy=f.vy100-g*f.dt*0.5
    local eta=clamp((vy+math.sqrt(vy*vy+2*g*math.max(0,f.y-0.45)))/g,2,80)
    local travel=(1-math.exp(-a.drag*eta))/a.drag
    local curve=0.5*a.turn*math.min(eta,32)
    a.eta=eta
    a.x=f.x+(f.vx-f.vz*curve)*travel
    a.z=f.z+(f.vz+f.vx*curve)*travel
    a.vyNow=vy
    f.arc109=a
end

-- Cover the goal angle before release. Once the ball leaves the foot only
-- adjust for a credible, still-distant crossing of the goal plane.
local function keeper109(f)
    if not marking or f.spLock or f.pstate~=1 or f.y>4.5 then return end
    local id=f.loose and f.touch or f.id
    if not slot100(id) or id%11==0 then return end
    local atk=math.floor(id/11)
    local i=(1-atk)*11
    local p=f.pos[i]
    if not p or p.r~=0 or p.slot100~=i or f.skip[i] or f.skip[i==0 and "home" or "away"]
        or f.out[i] or mk.marked[i] or f.cover[1-atk]==i then return end
    local sign=atk==0 and f.sign or -f.sign
    local depth=52.5-sign*f.x
    local off=52.5-sign*p.x
    local v=S.vel[i]
    if depth<8 or depth>31 or off<0 or off>5.5 or math.abs(p.z)>5.3 or p.d<7
        or not v or v.x^2+v.z^2>0.108^2 then return end
    local g=p.skill103 and p.skill103.gk110
    local claim=g and (0.50*g.aware+0.32*g.catch+0.18*g.clear) or 0
    local line=clamp(1.1+depth*0.066-math.abs(f.z)*0.033+0.32*claim,0.85,3.1)
    local z=clamp(f.z*line/depth,-2.65,2.65)
    if f.loose then
        local a=f.arc109
        local speed=f.vx*sign
        if not a or speed<0.22 or depth*a.drag>=speed then return end
        local eta=-math.log(1-depth*a.drag/speed)/a.drag
        if eta<22 or eta>58 then return end
        if g and (eta>55+3*g.aware or eta<25-3*g.ref) then return end
        local crossing=f.z+(f.vz+0.5*f.vx*a.turn*math.min(eta,32))*depth/speed
        local height=f.y+a.vyNow*eta-0.001425*eta^2
        if math.abs(crossing)>4.1 or height>2.95 or (height< -0.2 and f.y>0.28) then return end
        line=math.min(off,1.7)
        local track=g and 0.65+0.09*g.ref+0.05*g.reach or 0.65
        z=clamp((1-track)*z+track*crossing,-3.05,3.05)
    elseif f.y>1 or math.abs(f.z)>24 or f.speed>0.23 then return end
    for k=0,21 do
        if k~=i and dist(f.pos[k],p.x,p.z)<2.6 then return end
    end
    local tx=(52.5-line)*sign
    local d=dist(p,tx,z)
    if d<0.45-(g and 0.10*g.aware or 0) then return end
    local scale=math.min(1,(f.loose and (0.75+(g and 0.15*g.reach or 0)) or 1.05)/d)
    f.out[i]={p.x+(tx-p.x)*scale,p.z+(z-p.z)*scale,0.52,1.05,"keeper109"}
    f.count=f.count+1
end
local function loftCover100(f,flight,a,b,sign,prev,cur,used,line)
    local vy=clamp(f.vy100 or 0,-0.25,0.25)
    local eta=clamp((vy+math.sqrt(vy*vy+0.0086*math.max(0,f.y-0.45)))/0.0043,2,80)
    local travel=eta*(1-eta*0.0024)
    local lx,lz=f.x+f.vx*travel,f.z+f.vz*travel
    if f.arc109 and f.y>0.45 then
        lx,lz,eta=f.arc109.x,f.arc109.z,f.arc109.eta
    end
    if lx*sign<26 or lx*sign>52.5 or math.abs(lz)>21 then return end
    local j,score=nil,100
    local reach=math.min(56,eta+10)
    for k=a+1,a+10 do
        local q,v=f.pos[k],S.vel[k]
        if k~=f.touch and q and q.r>0 and v and q.x*sign>=22 and math.abs(q.z)<19 then
            local lead=sign*v.x
            local retained=flight.j==k
            local err=dist(q,lx-v.x*reach,lz-v.z*reach)
            local onside=retained or q.x*sign<=math.max(line,flight.line or 0)+1.5
            if onside and err<=(retained and 8 or 6.5) and lead>=(retained and -0.02 or 0.035) then
                local cost=err-math.min(2,lead*17)-(retained and 2.2 or 0)
                if cost<score then j,score=k,cost end
            end
        end
    end
    if not j then flight.j=nil return end
    flight.j=j cur.receiver=j
    local q,v=f.pos[j],S.vel[j]
    local h=math.min(20,eta+5)
    local tx=clamp(q.x+v.x*h+sign*1.0,-51.5,51.5)
    local tz=q.z+v.z*h+clamp((lz-q.z)*0.20,-0.8,0.8)
    local def=b/11
    local old=prev[j]
    if not slot100(old) or math.floor(old/11)~=def or not f.pos[old] then old=nil end
    local protect=false
    if old then
        local p,u=f.pos[old],S.vel[old]
        local gap=dist(p,q.x,q.z)
        local future=(p.x-q.x+10*((u and u.x or 0)-v.x))*sign
        local projected=dist(p,q.x+10*(v.x-(u and u.x or 0)),q.z+10*(v.z-(u and u.z or 0)))
        protect=gap<=3.6 and future>=-0.4 and projected<=math.max(3.0,gap+0.55)
        if protect and (not eligible(f,old,"loftCover100:5292") or f.out[old] or old==S.press[def] or old==S.chase[def]) then
            -- Respect a user takeover, an engine pair or a live challenge without sending a second marker.
            cur[j]=old used[old]=true
            f.stay95=f.stay95 or {} f.stay95[old]=true
            return j
        end
    end
    local best,low=nil,100
    for i=b+1,b+10 do
        local p,u=f.pos[i],S.vel[i]
        local gap=dist(p,q.x,q.z)
        local ahead=(p.x-q.x)*sign
        local dv=sign*((u and u.x or 0)-v.x)
        local future=ahead+dv*12
        -- Never displace a user or a committed marker. Respect their close coverage
        -- only while it will still be goal-side when the receiver gets there.
        local available=eligible(f,i,"loftCover100:5308") and not f.out[i] and i~=S.press[def] and i~=S.chase[def]
        if not protect and not available and gap<2.35 and future>=-0.3 and ahead>=-0.35 then
            cur[j]=i used[i]=true return j
        end
        if available and (not protect or i==old) and p.r<=6 and gap<=11 and math.abs(p.z-q.z)<8.5
            and (i==old or ahead>=-3.5 or (future>=-1.4 and gap<=5.5)) then
            local occupied=false
            for other=a+1,a+10 do
                if other~=j and prev[other]==i and dist(p,f.pos[other].x,f.pos[other].z)<2.8 then
                    occupied=true break
                end
            end
            if not occupied then
                local cost=dist(p,tx,tz)+math.max(0,-future)*1.45+math.max(0,-ahead)*0.8
                    -0.84*skill103(p,"aerial")-0.24*skill103(p,"acc")
                if old==i and gap<6 and future> -1.6 then cost=cost-1.65 end
                if cost<low then best,low=i,cost end
            end
        end
    end
    if not best then f.free95=j return j end
    local p=f.pos[best]
    local d=dist(p,tx,tz)
    local k=math.min(1,5.2/math.max(0.1,d))
    -- Hold an already good position instead of chasing a distant landing projection.
    if protect and dist(p,q.x,q.z)<=2.7 then k=math.min(k,1.65/math.max(0.1,d)) end
    if d>0.55 and steer(f,best,p.x+(tx-p.x)*k,p.z+(tz-p.z)*k,0.95,5,"runner95") then
        f.airMarker100=best f.rescue96=best f.runner95=j f.marker95=best
        S.rescue96=(S.rescue96 or 0)+1 S.assign95=(S.assign95 or 0)+1
        S.flight95=(S.flight95 or 0)+1
        if old and old~=best then S.swap95=(S.swap95 or 0)+1 end
    end
    used[best]=true cur[j]=best cur.follow96={j=j,i=best,t=f.t}
    f.stay95=f.stay95 or {} f.stay95[best]=true
    return j
end

local function readPlay95(f)
    local old=S.pairs95
    S.pairs95=nil
    if f.spLock or f.pstate~=1 or f.y>5.5 or (not f.loose and f.y>1.6) then S.contact95=nil return end
    local loft
    local atk=f.side
    if f.loose then
        -- One-touch combinations can have no sampled owner at all. Only accept
        -- a new touch near the ball; never refresh its age from a stale ID.
        local touch=f.touch
        if not slot100(touch) or not f.pos[touch] or f.speed>0.76 then S.contact95=nil return end
        atk=math.floor(touch/11)
        local c=S.contact95
        if (not c or c.id~=touch) and f.pos[touch].d<=2.35 and f.y<1.1 then
            c={id=touch,t=f.t}
            S.contact95=c
        end
        if not c or c.id~=touch or f.t<c.t then return end
        local age=f.t-c.t
        local dir=atk==0 and f.sign or -f.sign
        local moving=f.vx*dir>0.045 and f.speed>=0.075 and f.speed<=0.405 and math.abs(f.z)<30
        -- Track a measured rising delivery only from a fresh touch. Drop the track
        -- on a new touch, a discontinuity or a clearance away from the box.
        if moving and old and old.side==atk and f.t>old.t and f.t-old.t<=3 then
            if old.air100 and old.air100.touch==touch and age<=124 then
                loft=old.air100
            elseif age<=40 and f.y>=0.85 and (f.vy100 or 0)>0.018 and f.x*dir>12 then
                loft={touch=touch,line=c.line100}
            end
        end
        if not loft and (f.y>1.6 or age>88) then S.contact95=nil return end
        if not loft and age>48 then
            -- Only continue an already observed low, forward pass to the same runner.
            if not old or not slot100(old.receiver) or old.side~=atk or f.t-old.t>6
                or f.speed<0.13 or f.y>1.15 then return end
            f.late96=old.receiver
        end
    elseif atk~=nil then
        S.contact95={id=f.id,t=f.t}
    else return end
    local def=1-atk
    local a,b=atk*11,def*11
    local sign=atk==0 and f.sign or -f.sign
    local depth=f.x*sign
    local prev=old and old.side==atk and f.t>old.t and f.t-old.t<=8 and old or {}
    local cur={side=atk,t=f.t,owner=f.id,air100=loft}
    S.pairs95=cur
    if prev.runs then
        cur.runs=prev.runs
        for i,when in pairs(cur.runs) do if i==f.id or f.t-when>105 then cur.runs[i]=nil end end
    else cur.runs={} end
    if prev.owner and prev.owner~=255 and prev.owner~=f.id then cur.runs[prev.owner]=f.t end
    if f.loose and not cur.runs[f.touch] then cur.runs[f.touch]=S.contact95.t end
    -- A centrally received through ball becomes an on-ball threat immediately.
    -- Keep closing that lane until a teammate is in range or normal pressure takes over.
    local chase=prev.follow96
    if marking and not f.loose and chase and slot100(chase.i) and math.floor(chase.i/11)==def and chase.j==f.id and f.t-chase.t<=24 and depth>=27 and math.abs(f.z)<13 then
        local i=chase.i
        local p=f.pos[i]
        local gap=p.d
        local behind=false
        local clear=true
        for k=b+1,b+10 do
            local teammate=f.pos[k]
            if f.skip[k] and (f.x-teammate.x)*sign>1.1 and teammate.d<=14 then behind=true end
            if k~=i and (teammate.d<4 or (k==S.press[def] and teammate.d<gap)) then clear=false end
        end
        if behind and clear and gap>3 and gap<12.5 and not f.out[i] and eligible(f,i,"readPlay95:5411")
            and i~=S.press[def] and i~=S.chase[def] then
            local tx,tz=f.x+sign*1.5,f.z*0.88
            local k=math.min(1,5.4/math.max(0.1,dist(p,tx,tz)))
            if steer(f,i,p.x+(tx-p.x)*k,p.z+(tz-p.z)*k,0.95,5,"runner95") then
                f.rescue96=i f.runner95=f.id f.marker95=i
                cur.follow96=chase
                S.rescue96=(S.rescue96 or 0)+1 S.assign95=(S.assign95 or 0)+1
            end
        end
    end
    local last,line=-100,-100
    for i=b,b+10 do
        local dx=f.pos[i].x*sign
        if dx>last then line,last=last,dx elseif dx>line then line=dx end
    end
    line=math.max(0,line,depth)
    if not f.loose then S.contact95.line100=line end
    local screen=pm_ctx and pm_ctx.fox_screen92
    local lanes=screen and screen.game==f.mi and screen.carrier95==f.id and screen.tick
        and f.t>=screen.tick and f.t-screen.tick<=2 and screen.lanes95
    local list,used={},{}
    local air=marking and loft and loftCover100(f,loft,a,b,sign,prev,cur,used,line)
    local best=-100
    local function free96(j)
        local q=f.pos[j]
        local first=j<11 and 11 or 0
        local v=S.vel[j]
        for i=first,first+10 do
            local p,u=f.pos[i],S.vel[i]
            local dx,dz=p.x-q.x,p.z-q.z
            local rx=(u and u.x or 0)-(v and v.x or 0)
            local rz=(u and u.z or 0)-(v and v.z or 0)
            local dt=clamp(-(dx*rx+dz*rz)/math.max(0.0001,rx*rx+rz*rz),0,10)
            if dx*dx+dz*dz<4.05^2 or (dx+dt*rx)^2+(dz+dt*rz)^2<3.8^2 then return false end
        end
        return true
    end
    for j=a+1,a+10 do
        local q=f.pos[j]
        local deep=q.x*sign
        local v=S.vel[j]
        local vx,vz=v and v.x or 0,v and v.z or 0
        local moving=sign*vx>0.035
        if j~=air and j~=f.id and q.r>0 and deep<=line+(f.loose and 2.5 or 0.7) and math.abs(q.z)<34
            and (not loft or (f.y<=1.6 and f.t-S.contact95.t<=48)) then
            -- Require separation at both the current and projected reception point.
            if not f.loose and q.d>=5 and q.d<=26 and deep<=line and deep>=depth-6 then
                local dx,dz=q.x+vx*7-f.x,q.z+vz*7-f.z
                local len2=dx*dx+dz*dz
                local safe=len2>9 and (not lanes or (lanes[j] and lanes[j].free))
                for i=b,b+10 do
                    if not safe then break end
                    local p,u=f.pos[i],S.vel[i]
                    local px,pz=p.x-f.x,p.z-f.z
                    local h=clamp((px*dx+pz*dz)/len2,0,1)
                    local t=math.min(12,h*q.d*1.8)
                    local ux,uz=px+(u and u.x or 0)*t,pz+(u and u.z or 0)*t
                    if dist(p,q.x,q.z)<3.8 or (ux-dx)^2+(uz-dz)^2<3.6^2
                        or (px-dx*h)^2+(pz-dz*h)^2<1.65^2
                        or (ux-dx*h)^2+(uz-dz*h)^2<(1.65+h*0.8)^2 then safe=false end
                end
                if safe then
                    local score=(deep-depth)*0.64-q.d*0.17-math.abs(q.z)*0.06+(moving and 2 or 0)
                        +1.25*skill103(q,"run")+skill103(f.pos[f.id],"pass")*((q.d-10)*0.085+(moving and 0.65 or 0))
                    local available=free96(j)
                    if not available then S.block96=(S.block96 or 0)+1 end
                    if score>best and available then
                        best=score
                        f.open95=j
                        f.release95=deep-depth>=2 or (deep>=33 and math.abs(q.z)<16)
                    end
                end
            end
            local st_early=moving and (q.r==11 or q.r==12) and depth>=2 and deep>=math.max(16,depth-10)
            if (depth>=10 and depth<=50 and deep>=math.max(22,depth-12) and deep<51.5
                and (depth>=16 or (deep>=28 and math.abs(q.z)<=12 and moving))
                and math.abs(q.z)<23 and (deep>=31 or moving or cur.runs[j]))
                or (st_early and depth<=50 and deep<51.5 and math.abs(q.z)<20) then
                local x=q.x+vx*7+sign*1.05
                local z=q.z+vz*7-clamp(q.z*0.085,-0.8,0.8)
                local central=deep>=28 and math.abs(q.z)<=12 and deep>=depth-3
                local inbound=false
                if f.loose and f.touch~=j and f.speed>0.12 and f.vx*sign>0.08 then
                    -- Aim at a meeting point. A pass to feet and a pass into
                    -- space have different closing velocities.
                    local dx,dz=q.x-f.x,q.z-f.z
                    for lead=0,1 do
                        local ax,az=f.vx-lead*vx,f.vz-lead*vz
                        local eta=clamp((dx*ax+dz*az)/math.max(0.001,ax*ax+az*az),0,central and 60 or 24)
                        if eta>0 and (dx-ax*eta)^2+(dz-az*eta)^2<3.5^2 then inbound=true break end
                    end
                end
                local emergency=false
                local release=f.loose and prev.follow96 and prev.follow96.j==j and f.t-S.contact95.t<=13
                    and (f.vx*sign>0.09 or f.t-S.contact95.t<=2) and math.abs(f.z-q.z)<14
                    and (f.z-q.z)*f.vz<=0.1 and deep>depth
                if central and (inbound or release or (moving and not f.loose and deep-depth>=4 and q.d<=25)) then
                    for i=b+1,b+10 do
                        local p=f.pos[i]
                        if f.skip[i] and dist(p,q.x,q.z)<13 and (q.x-p.x)*sign>1.1
                            and math.abs(p.z-q.z)<9 then emergency=true break end
                    end
                end
                if not f.late96 or (f.late96==j and inbound) then
                    local score=deep-math.abs(z)*0.48+1.05*skill103(q,"run")+(moving and 4 or 0)+(cur.runs[j] and 9 or 0)
                        +(inbound and 14 or 0)+(emergency and 25 or 0)
                    -- A marker within touching distance needs a shorter lead.
                    local near=false
                    if emergency then
                        for k=b+1,b+10 do
                            if not f.skip[k] and f.pos[k].r>0 and k~=S.press[def] and k~=S.chase[def]
                                and dist(f.pos[k],q.x,q.z)<3.6 then near=true break end
                        end
                        local lead=near and 4 or 14
                        x=q.x+sign*clamp((near and 0.85 or 1.6)+sign*vx*lead,0.85,near and 1.3 or 3.4)
                        z=q.z+vz*(near and 4 or 8)-clamp(q.z*0.12,-1.0,1.0)
                    end
                    -- A sprint towards the box can need cover before the pass leaves the boot.
                    local entering=not f.loose and deep>=28 and deep>=depth-3 and sign*vx>0.055
                        and math.abs(q.z+vz*12)<=13 and q.d<=26
                    -- Value a genuinely free runner over an equally deep already-covered one.
                    local nearest=100
                    for k=b+1,b+10 do
                        nearest=math.min(nearest,dist(f.pos[k],q.x,q.z))
                    end
                    local exposed=nearest>=4.5 and deep>=depth-4 and (moving or inbound or central)
                    local flank=exposed and math.abs(z)>=12 and math.abs(z)<=23 and q.d<=32 and (moving or inbound)
                    if exposed then score=score+math.min(5,nearest-2) end
                    list[#list+1]={j=j,x=clamp(x,-51.7,51.7),z=z,score=score,urgent=emergency,inbound=inbound,
                        entering=entering,near=near,exposed108=exposed,flank108=flank}
                end
            end
        end
    end
    if f.open95 and (f.id==f.open95 or math.floor(f.open95/11)~=f.side or not free96(f.open95)) then
        S.block96=(S.block96 or 0)+1
        f.open95,f.release95=nil,nil
    end
    if not marking then S.pairs95=nil return end
    if #list==0 then return end
    table.sort(list,pm_rp95_cmp)
    f.stay95=f.stay95 or {}
    for _,r in ipairs(list) do
        if not air and r.inbound then cur.receiver=r.j break end
    end
    -- Reserve a defender who is still closing on his own mark before
    -- considering a different runner crossing in front of him.
    local keep={}
    for _,r in ipairs(list) do
        local i=prev[r.j]
        if slot100(i) and math.floor(i/11)==def and not f.out[i] and not f.skip[i] and eligible(f,i,"readPlay95:5550") and i~=S.press[def] and i~=S.chase[def] then
            local p,q=f.pos[i],f.pos[r.j]
            local d=dist(p,q.x,q.z)
            local u,v=S.vel[i],S.vel[r.j]
            if d<3.8 and u then
                local dx,dz=u.x-(v and v.x or 0),u.z-(v and v.z or 0)
                if dist(p,q.x-6*dx,q.z-6*dz)<d-0.08 or d<2.15 then keep[i]=r.j end
            end
        end
    end
    local assigned={}
    for _,pair in ipairs(mk[def].pairs) do
        if slot100(pair.target) and pair.target<=10 and slot100(pair.marker) and math.floor(pair.marker/11)==def then
            assigned[a+pair.target]=pair.marker
        end
    end
    -- Reserve close coverage first. A human moving away ceases to cover the runner.
    for _,r in ipairs(list) do
        local q=f.pos[r.j]
        local pick,low=nil,100
        for i=b+1,b+10 do
            local p,u=f.pos[i],S.vel[i]
            if not used[i] and (not keep[i] or keep[i]==r.j) and p.r>0 and i~=S.chase[def] and i~=S.press[def] and not f.out[i] then
                local gap=dist(p,q.x,q.z)
                local ahead=dist(p,r.x-(u and u.x or 0)*7,r.z-(u and u.z or 0)*7)
                local inherited=prev[r.j]==i and not f.skip[i]
                local closing=false
                if inherited and gap<=3.8 and u then
                    local v=S.vel[r.j]
                    local dx=(u.x-(v and v.x or 0))*6
                    local dz=(u.z-(v and v.z or 0))*6
                    closing=dist(p,q.x-dx,q.z-dz)<gap-0.1 and ahead<4.4
                end
                local cost=gap+ahead*0.4-0.37*skill103(p,"mark")-(inherited and 1.0 or 0)
                local paired=assigned[r.j]==i and not f.skip[i]
                if paired and gap<3.25 and ahead<3.6 then cost=cost-2 end
                local separating=(r.near or r.inbound) and not paired and gap>1.35 and u and S.vel[r.j]
                    and dist(p,q.x+6*(S.vel[r.j].x-u.x),q.z+6*(S.vel[r.j].z-u.z))>gap+0.18
                if inherited and gap<3.3 and not separating and ahead<3.8 and (p.x-q.x)*sign>=-0.3 then
                    cost=cost-1.6
                end
                if not separating and (closing or (gap<2.55 and ahead<3.1) or (paired and gap<3.25 and ahead<3.6))
                    and cost<low then pick,low=i,cost end
            end
        end
        if pick then
            used[pick]=true
            cur[r.j]=pick
            f.stay95[pick]=true
        else
            f.free95=f.free95 or r.j
        end
    end
    -- Keep existing mark-table pairs and the covering centre back under engine control.
    -- Select up to two local spares, biased towards retaining a viable assignment.
    local count=f.rescue96 and 1 or 0
    for _,r in ipairs(list) do
        local j=r.j
        if not cur[j] and count<2 then
            local pick,low=nil,100
            for i=b+1,b+10 do
                local p=f.pos[i]
                local order=f.out[i]
                local support=order and (order[5]=="calm" or order[5]=="mesh" or order[5]=="shadow")
                -- Let a nearby winger track back only in his own channel.
                local localWing=(p.r==9 or p.r==10) and p.z*r.z>0 and (p.x-r.x)*sign>=-1
                    and dist(p,r.x,r.z)<=5.2 and (r.x*sign>=26 or r.inbound)
                if not used[i] and (not keep[i] or keep[i]==j) and (not order or (support and (r.urgent or r.inbound or r.exposed108 or localWing)))
                    and eligible(f,i,"readPlay95:5612") and (p.r<=8 or localWing) and p.d>2.6
                    and i~=S.chase[def] and i~=S.press[def] then
                    local d=dist(p,r.x,r.z)
                    local limit=p.r==1 and 5.6 or 8.2
                    if (r.near or r.inbound) and (p.x-r.x)*sign>=0 and math.abs(p.z-r.z)<5.5 then
                        limit=limit+1.15+0.55*skill103(p,"cover")
                    end
                    if r.urgent and p.r<=5 and math.abs(p.z-r.z)<12 and p.x*sign>=depth-6 then
                        limit=12.5
                    elseif r.entering and p.r<=5 and (p.x-r.x)*sign>0 and math.abs(p.z-r.z)<4 then
                        -- Use the goal-side defender already in this lane. Keep the usual step limit.
                        limit=math.max(limit,10.5)
                    end
                    if r.flank108 and (p.r==2 or p.r==3 or p.r==4) and p.z*r.z>0
                        and math.abs(p.z-r.z)<12 and (p.x-r.x)*sign>=-4 then
                        limit=math.max(limit,13.7+0.55*skill103(p,"cover"))
                    elseif r.exposed108 and p.r>=2 and p.r<=5 and math.abs(p.z-r.z)<6 and (p.x-r.x)*sign>=-2 then
                        limit=math.max(limit,10.4)
                    end
                    local cost=eta_ticks(p,S.vel[i],r.x,r.z)*0.135-0.65*skill103(p,"mark")+(localWing and 0.7 or 0)
                    local lost=false
                    if r.urgent or r.inbound then
                        local q,u,v=f.pos[j],S.vel[i],S.vel[j]
                        local behind=(q.x-p.x+8*((v and v.x or 0)-(u and u.x or 0)))*sign
                        lost=behind>1.15
                        if lost then cost=cost+math.min(3,behind*0.85) end
                    end
                    if prev[j]==i and not lost then cost=cost-2.3 end
                    if r.inbound and prev[j] and i~=prev[j] and lost and d>5.5 then cost=math.huge end
                    if d<=limit and cost<low then pick,low=i,cost end
                end
            end
            if pick then
                local p=f.pos[pick]
                local step=r.urgent and 5.4 or ((r.flank108 or p.r>=9) and 3.2 or 4.5)
                local k=math.min(1,step/math.max(0.1,dist(p,r.x,r.z)))
                local previous=f.out[pick]
                if previous then f.out[pick]=nil f.count=f.count-1 end
                if steer(f,pick,p.x+(r.x-p.x)*k,p.z+(r.z-p.z)*k,r.urgent and 0.95 or 0.84,r.urgent and 5 or 4.2,"runner95") then
                    if r.urgent then
                        S.rescue96=(S.rescue96 or 0)+1
                        f.rescue96=pick
                        cur.follow96={i=pick,j=j,t=f.t}
                    end
                    used[pick]=true
                    count=count+1
                    cur[j]=pick
                    if not f.runner95 then f.runner95,f.marker95=j,pick end
                    S.assign95=(S.assign95 or 0)+1
                    if f.loose then S.flight95=(S.flight95 or 0)+1 end
                    if prev[j] and prev[j]~=pick then S.swap95=(S.swap95 or 0)+1 end
                elseif previous then f.out[pick]=previous f.count=f.count+1 end
            end
        end
    end
end
local function unitCover(f,s)
    if s~=0 and s~=1 then return end
    if f.loose or f.pstate~=1 or f.spLock or f.y>1.6 then return end
    local sign=s==0 and f.sign or -f.sign
    local depth=-sign*f.x
    if depth< -34 or depth>49 then return end
    local first,opp=11*s,11*(1-s)
    local near,nd=nil,1e6
    local cb={}
    for i=first+1,first+10 do
        local p=f.pos[i]
        if p.d<nd then near,nd=i,p.d end
        if p.r==1 then cb[#cb+1]=i end
    end
    local function spare(i)
        local p=f.pos[i]
        if i==near or i==S.press[s] or p.r>5 or p.r<1 or f.out[i] or not eligible(f,i,"unitCover:5672") then return false end
        for j=opp+1,opp+10 do
            if j~=f.id and dist(p,f.pos[j].x,f.pos[j].z)<3.5 then return false end
        end
        return true
    end
    local function assign(i,x,z,tag,manualFill)
        if not i then return end
        local p=f.pos[i]
        x=clamp(x,-49.5,49.5) z=clamp(z,-32,32)
        local d=dist(p,x,z)
        if d<0.7 then return end
        local w=math.min(1,5/d)
        x=p.x+(x-p.x)*w z=p.z+(z-p.z)*w
        for k=first+1,first+10 do
            if k~=i and dist(f.pos[k],x,z)<3.6 then return end
        end
        if steer(f,i,x,z,manualFill and 0.92 or 0.72,manualFill and 4.9 or 4.2,tag) then
            S[tag]=(S[tag] or 0)+1
            return true
        end
    end
    -- One spare midfielder can fill the channel when a defender steps out.
    -- Recompute from the other three backs. Do not change team width or line depth.
    local stepper,backs=nil,{}
    for i=first+1,first+10 do
        local p=f.pos[i]
        if p.r>=1 and p.r<=3 then
            backs[#backs+1]=i
            if f.skip[i] then stepper=i end
        end
    end
    -- Remember the vacated lane briefly across a cursor switch, not a possession change.
    local old=S.channel91
    if old and (old.s~=s or old.owner~=f.id or f.t<old.t or f.t-old.t>30 or #backs~=4
        or not slot100(old.j) or math.floor(old.j/11)~=s or not f.pos[old.j] or f.pos[old.j].r<1 or f.pos[old.j].r>3) then old=nil S.channel91=nil end
    local manual=stepper~=nil
    if not stepper and old then stepper=old.j end
    if not stepper and nd<5.5 and f.pos[near].r<=3 then stepper=near end
    if #backs==4 and stepper then
        local lead=f.pos[stepper]
        local xs={}
        for _,i in ipairs(backs) do if i~=stepper then xs[#xs+1]=f.pos[i].x end end
        table.sort(xs)
        local line=xs[2]
        local delta=(lead.x-line)*sign
        local user=manual or (old and old.j==stepper)
        if user and delta>2.35 and delta<31 and lead.d<23 and math.abs(lead.z-f.z)<21 then
            local anchor=old and old.j==stepper and old.z or lead.z
            local tx=line+sign*0.8
            local tz=clamp(0.7*anchor+0.25*lead.z,-28,28)
            local best,rank,covered=nil,24,false
            for i=first+1,first+10 do
                local p=f.pos[i]
                local gap=dist(p,tx,tz)
                if i~=stepper and gap<4.6 then covered=true end
                local mid=p.r==4 or p.r==5
                local wing=(p.r==6 or p.r==7 or p.r==8) and math.abs(tz)>9 and p.z*tz>0
                local prior=f.out[i]
                if (mid or wing) and eligible(f,i,"unitCover:5731") and i~=near and i~=S.press[s] and p.d>4.5
                    and (not prior or prior[5]=="shadow") and gap<21 and math.abs(p.z-tz)<17
                    and (p.x-line)*sign> -1.5 then
                    local free=true
                    for j=opp+1,opp+10 do
                        if dist(p,f.pos[j].x,f.pos[j].z)<3.5 then free=false break end
                    end
                    local cost=eta_ticks(p,S.vel[i],tx,tz)*0.11-0.68*skill103(p,"cover")+(mid and 0 or 2)+(prior and 2 or 0)-(old and old.i==i and 2 or 0)
                    if free and cost<rank then best,rank=i,cost end
                end
            end
            if manual then
                S.channel91={s=s,j=stepper,z=anchor,t=f.t,owner=f.id,i=best}
            end
            if best and not covered then
                local saved=f.out[best]
                if saved then f.out[best]=nil f.count=f.count-1 end
                if assign(best,tx,tz,"rotation",true) then
                    S.rotate90=S.rotate90+1 S.user91=S.user91+1
                    f.fill91=best
                elseif saved then f.out[best]=saved f.count=f.count+1 end
            end
        elseif not user and delta>4 and delta<21 and lead.d<16 and math.abs(lead.z-f.z)<15 then
            local tx=line+sign*1.5
            local tz=clamp(lead.z*0.84,-25,25)
            local covered,best,cost=false,nil,16
            for i=first+1,first+10 do
                local p=f.pos[i]
                local d=dist(p,tx,tz)
                if i~=stepper and d<5 then covered=true end
                if (p.r==4 or p.r==5) and p.d>5 and spare(i) and d<cost
                    and (p.x-line)*sign>1 and math.abs(p.z-tz)<13 then
                    best,cost=i,d
                end
            end
            if not covered and best and assign(best,tx,tz,"rotation") then
                S.rotate90=S.rotate90+1
            end
        end
    end
    if depth<1 then return end
    -- Protect the far post without following a winger out to the touchline.
    if depth>=15 and math.abs(f.z)>13 then
        local best,bx,bz,cost=nil,nil,nil,1e5
        for j=opp+1,opp+10 do
            local q=f.pos[j]
            local qd=-sign*q.x
            if j~=f.id and q.z*f.z<0 and math.abs(q.z)>4 and math.abs(q.z)<23
                and qd>=depth-10 and qd>14 and qd<48 then
                local closest=1e5
                for k=first+1,first+10 do closest=math.min(closest,dist(f.pos[k],q.x,q.z)) end
                if closest>5 then
                    for k=first+1,first+10 do
                        local p=f.pos[k]
                        if (p.r==2 or p.r==3 or p.r==4 or p.r==5) and p.z*q.z>0 and spare(k) then
                            local d=dist(p,q.x,q.z)
                            local rank=d-qd*0.15
                            if d<16 and rank<cost then
                                best,bx,bz,cost=k,q.x-sign*1.7,q.z-(q.z>0 and 1.6 or -1.6),rank
                            end
                        end
                    end
                end
            end
        end
        assign(best,bx,bz,"weakside")
    end
    if nd<=5.5 then
        local tx=f.x-sign*math.min(5.5,(52.5-depth)*0.65)
        local tz=f.z-clamp(f.z*0.27,-5.5,5.5)
        local covered,best,cost=false,nil,1e5
        for i=first+1,first+10 do
            local p=f.pos[i]
            local d=dist(p,tx,tz)
            if i~=near and d<4.5 and (p.x-f.x)*sign<0 then covered=true end
            if d<12 and p.d>4 and spare(i) then
                local rank=d+(p.r==1 and 1.5 or 0)-(S.support87 and S.support87[s]==i and 1.3 or 0)
                if rank<cost then best,cost=i,rank end
            end
        end
        if not covered and assign(best,tx,tz,"inside") then
            S.support87=S.support87 or {} S.support87[s]=best
        end
    end
    if #cb==2 then
        local i,j=cb[1],cb[2]
        if f.pos[i].x*sign<f.pos[j].x*sign then i,j=j,i end
        local p,q=f.pos[i],f.pos[j]
        local step=(p.x-q.x)*sign
        if p.d>7 and spare(i) and (step>4.5 or math.abs(p.z-q.z)>14) then
            assign(i,p.x-sign*clamp(step-2.5,0,3.2),p.z+clamp((q.z-p.z)*0.18,-2.6,2.6),"sync87")
        end
    end
end

-- Keep two players at a local contest. A spare can screen a short lane away from them.
-- No changes to the team's defensive line, lateral spacing targets or tactical settings.
local function spacing103(f)
    local lastPairs=S.pairs106 or {}
    S.pairs106={}
    local old=S.space103
    S.space103=nil
    if f.pstate~=1 or f.spLock or f.y>1.6 or f.airMarker100 or not marking then return end
    local atk=f.side
    if f.loose then
        if not slot100(f.touch) or f.speed>0.55 then return end
        atk=math.floor(f.touch/11)
    end
    if atk~=0 and atk~=1 then return end
    local def=1-atk
    -- A partial roster cannot establish safe separation. Keep all other orders.
    if not f.pos then return end
    for slot=0,21 do
        local q=f.pos[slot]
        if not q or (q.slot100 and q.slot100~=slot) or type(q.x)~="number" or type(q.z)~="number"
            or type(q.d)~="number" or type(q.r)~="number" then return end
    end
    local start=def*11
    local sign=def==0 and f.sign or -f.sign
    local pick,rank=nil,-100
    local mates={}
    local previous=old and old.def==def and f.t>old.t and f.t-old.t<=3 and old or nil
    -- Keep primary pressure, manual control, active pairs, runner cover and first challenges intact.
    for i=start+1,start+10 do
        local p=f.pos[i]
        local out=f.out[i]
        local tag=out and out[5]
        if eligible(f,i,"spacing103:5849") and not (f.stay95 and f.stay95[i]) and i~=S.press[def] and i~=S.chase[def]
            and i~=f.fill91 and i~=f.rescue96 and (not tag or tag=="calm" or tag=="lb_drop"
            or tag=="lb_far" or tag=="lb_press" or (p.d>=9 and tag=="secondary" and p.r>=4) or tag=="backpress" or tag=="mesh" or tag=="shadow") then
            local held=previous and previous.i==i
            local away=p.d>=9
            local radius=held and 5.45 or (away and 4.95 or 4.45)
            local n,nearBall=0,0
            local sx,sz=0,0
            for k=start+1,start+10 do
                if k~=i then
                    local o=f.pos[k]
                    if not o then return end
                    if o.d<p.d then nearBall=nearBall+1 end
                    if math.abs(o.x-p.x)<radius and math.abs(o.z-p.z)<radius and dist(o,p.x,p.z)<radius then
                        n=n+1 mates[n]=k sx=sx+o.x sz=sz+o.z
                    end
                end
            end
            local parallel=false
            if n==1 and away and not f.loose then
                local j=mates[1]
                local o=f.pos[j]
                local a,b=S.vel[i],S.vel[j]
                if o and o.d>=9 and a and b and dist(o,p.x,p.z)<2.15 then
                    local aa,bb=a.x*a.x+a.z*a.z,b.x*b.x+b.z*b.z
                    local aligned=a.x*b.x+a.z*b.z
                    if aa>0.035^2 and bb>0.035^2 and aligned>0.86*math.sqrt(aa*bb)
                        and separation106(o.x-p.x,o.z-p.z,b.x-a.x,b.z-a.z)<2 then
                        local oldPair=lastPairs[i]
                        local since=f.t
                        if oldPair and oldPair.j==j and f.t>oldPair.t and f.t-oldPair.t<=6 then since=oldPair.since end
                        S.pairs106[i]={t=f.t,j=j,since=since}
                        parallel=f.t-since>=6
                    end
                end
            end
            if (parallel or n>=2) and (p.d>=4.5 or nearBall>=2 or (nearBall>=1 and p.r>=6)) then
                local compact=parallel
                for m=1,n-1 do
                    local u=f.pos[mates[m]]
                    for h=m+1,n do
                        if dist(f.pos[mates[h]],u.x,u.z)<radius then compact=true break end
                    end
                    if compact then break end
                end
                -- Don't pull the only close defender off a nearby opponent.
                local needed=false
                if compact then
                    for j=atk*11+1,atk*11+10 do
                        local q=f.pos[j]
                        local gap=dist(q,p.x,p.z)
                        if gap<3.4 or (away and gap<4.1) then
                            local covered=false
                            for m=1,n do
                                if dist(f.pos[mates[m]],q.x,q.z)<math.min(3.45,gap+1.1) then covered=true break end
                            end
                            if not covered then needed=true break end
                        end
                    end
                    local score=math.min(9,p.r)*0.5+(held and 3 or 0)+0.18*math.min(p.d,16)+n
                    if not needed and score>rank then
                        rank=score pick={i=i,cx=sx/n,cz=sz/n,held=held,pair=parallel}
                    end
                end
            end
        end
    end
    if not pick then return end
    local i=pick.i
    local p=f.pos[i]
    local dx,dz=p.x-pick.cx,p.z-pick.cz
    local goalSide=p.r<=3 and -sign or sign
    local lat=dz>=0 and 1 or -1
    local best,tx,tz=-100
    local function try(ax,az,retain)
        local d=math.sqrt(ax*ax+az*az)
        if d<0.05 then return end
        local step=retain and math.min(d,3.2) or 3.2
        local x,z=p.x+ax*step/d,p.z+az*step/d
        if math.abs(x)>50.8 or math.abs(z)>32.6 then return end
        local nearest=7
        for k=start+1,start+10 do
            if k~=i then
                local o=f.pos[k]
                    if not o then return end
                local v=S.vel[k]
                local distNow=dist(o,x,z)
                local distNext=dist(o,x-(v and v.x or 0)*7,z-(v and v.z or 0)*7)
                if distNow<2.9 or distNext<2.6 then return end
                nearest=math.min(nearest,distNow,distNext)
            end
        end
        if (x-f.x)^2+(z-f.z)^2<math.min(4,p.d+0.5)^2 then return end
        -- Reject an immediate off-ball crossing with either team. A player already
        -- shoulder-to-shoulder may move apart. No change to a live challenge.
        if p.d>=9 then
            local own=S.vel[i]
            local speed=own and clamp(math.sqrt(own.x^2+own.z^2),0.055,0.15) or 0.075
            local ux,uz=ax/d,az/d
            for j=0,21 do
                local o=f.pos[j]
                if j~=i and o and math.abs(o.x-p.x)<3 and math.abs(o.z-p.z)<3 then
                    local v=S.vel[j]
                    local gap=separation106(o.x-p.x,o.z-p.z,(v and v.x or 0)-speed*ux,(v and v.z or 0)-speed*uz)
                    if gap+0.005<math.min(0.72,dist(o,p.x,p.z)) then return end
                end
            end
        end
        local score=nearest+0.25*(x-p.x)*goalSide+0.15*(dx*ax+dz*az)/d
        if pick.held then score=score-0.7*math.sqrt((x-previous.x)^2+(z-previous.z)^2) end
        if score>best then best=score tx=x tz=z end
    end
    if pick.held then try(previous.x-p.x,previous.z-p.z,true) end
    try(goalSide,0) try(goalSide,lat) try(goalSide,-lat) try(0,lat) try(0,-lat)
    if p.d>=9 and p.r>=4 then try(dx,dz) end
    if not tx then return end
    local backup=f.out[i]
    if backup then f.out[i]=nil f.count=f.count-1 end
    if steer(f,i,tx,tz,pick.pair and 0.55 or 0.74,3.2,"space103") then
        if pick.pair then f.pair106=i S.parallel106=(S.parallel106 or 0)+1 end
        S.space103={t=f.t,i=i,def=def,x=tx,z=tz}
        S.spaceCount103=(S.spaceCount103 or 0)+1
        f.space103=i
    elseif backup then f.out[i]=backup f.count=f.count+1 end
end

if jit and jit.off then pcall(jit.off,spacing103,true) end
-- Short horizon only. Derive the difficulty from the last observed flight before
-- ownership, never from the artificial speed change on the controlling touch.
local function approach110(f)
    local last=S.receive110
    S.receive110=nil
    if f.pstate~=1 or f.spLock then return end
    if not f.loose then
        if last and last.id==f.id and f.t>=last.t and f.t-last.t<=7 and f.pos[f.id].d<=2.1
            and last.info==((f.pos[f.id].skill103 or {}).info) then
            f.receive110=last S.receive110=last
        end
        return
    end
    local a=f.arc109
    if not a or f.y>1.35 or f.speed<0.115 or f.speed>0.55 or S.lastCarrier~=f.touch
        or not S.owned or f.t-S.owned>110 or not S.side then return end
    local best,cost=nil,100
    for i=S.side*11+1,S.side*11+10 do
        local p=f.pos[i]
        local h=p.skill103
        if i~=f.touch and p.d<=4.8 and h and h.touch110 then
            local dx,dz=p.x-f.x,p.z-f.z
            local along=(dx*f.vx+dz*f.vz)/f.speed
            local lateral=math.abs(dx*f.vz-dz*f.vx)/f.speed
            if along>=0 and along<=f.speed*12 and lateral<1.1 and along+2*lateral<cost then
                best,cost=i,along+2*lateral
            end
        end
    end
    if not best then return end
    local p=f.pos[best]
    local v=S.vel[best]
    local across=v and math.min(1,math.abs(v.x*f.vz-v.z*f.vx)/(0.115*f.speed)) or 0
    local nearest=5
    for j=(1-S.side)*11,(1-S.side)*11+10 do nearest=math.min(nearest,dist(f.pos[j],p.x,p.z)) end
    local load=clamp((f.speed-0.26)*2.5+0.18*across+0.16*math.min(f.y,1)
        +30*math.abs(a.turn)+0.14*math.max(0,2.5-nearest)-0.58*p.skill103.touch110,-1,1)
    S.receive110={id=best,t=f.t,load=load,info=p.skill103.info}
    f.receive110=S.receive110
end

-- An intact low pass can be cut out if the closest defender reaches its
-- curved path before the ball. Leave marginal races and occupied lanes alone.
local function cut110(f)
    local a=f.arc109
    if not marking or not a or not S.side or not S.owned or f.t-S.owned>105 or f.spLock or f.touch~=S.lastCarrier or f.y>0.55
        or f.speed<0.14 or f.speed>0.44 or math.abs(f.x)>36 or f.t-S.owned<4 then return end
    local def=1-S.side
    for t=6,18,4 do
        local u=(1-math.exp(-a.drag*t))/a.drag
        local x=f.x+(f.vx-0.5*t*f.vz*a.turn)*u
        local z=f.z+(f.vz+0.5*t*f.vx*a.turn)*u
        if math.abs(x)>37 or math.abs(z)>33 or f.y+a.vyNow*t-0.001425*t*t>0.84 then return end
        local best,eta,rival=nil,100,100
        for i=0,21 do
            local p=f.pos[i]
            local gap=dist(p,x,z)
            if math.floor(i/11)==S.side then
                if i~=f.touch and gap<4.5 then rival=math.min(rival,eta_ticks(p,S.vel[i],x,z)) end
            elseif p.r>0 and gap<3.35 then
                -- Account for a standing foot reach of about 0.65 m.
                local time=math.max(0,eta_ticks(p,S.vel[i],x,z)-4.8)+2-2*skill103(p,"cover")
                if time<eta then best,eta=i,time end
            end
        end
        if rival<t-3 then return end
        if best and eta<=t and eta+5<rival then
            local p=f.pos[best]
            local prior=f.out[best]
            if not eligible(f,best,"cut110") or (prior and prior[5]~="loose") or dist(p,x,z)<0.45
                or dist(p,x,z)>(p.r==1 and 1.35 or 2.4) then return end
            for i=def*11,def*11+10 do
                if i~=best and dist(f.pos[i],x,z)<2.25 then return end
            end
            if prior then
                -- Redirect the same chaser without ordering a second one.
                prior[1],prior[2],prior[3],prior[4]=x,z,0.68,2.4
                f.cut110=best
                S.follow[best]=nil
            elseif not S.chase[def] and steer(f,best,x,z,0.68,2.4,"cut110") then S.chase[def]=best end
            return
        end
    end
end



local function plan(f)
    f.out={} f.count=0
    f.loose=f.id==255
    f.side=not f.loose and math.floor(f.id/11) or nil
    local elapsed106=f.t-(S.t or f.t-1)
    f.dt=clamp(elapsed106,1,6)
    f.vx,f.vz=0,0
    if S.t then f.vx=(f.x-S.x)/f.dt f.vz=(f.z-S.z)/f.dt end
    f.speed=math.sqrt(f.vx^2+f.vz^2)
    if S.y100 and S.t and f.t>S.t and f.t-S.t<=3 then f.vy100=(f.y-S.y100)/f.dt end
    if not f.guard109 or f.guard109.flight then flight109(f) end
    S.y100=f.y
    S.x,S.z,S.t=f.x,f.z,f.t
    for i,v in pairs(S.follow) do
        local p=f.pos[i]
        if not slot100(i) or f.dt~=1 or not f.loose or not eligible(f,i,"plan:5948") then S.follow[i]=nil
        elseif not v.waiting and f.t>v.t then
            local moved=(p.x-v.x)*v.ux+(p.z-v.z)*v.uz>=0.10
            if moved or f.t-v.t>=10 then
                S.checked=S.checked+1
                if moved then S.moved=S.moved+1 end
                S.follow[i]=nil
            end
        end
    end
    for i=0,21 do
        local p=f.pos[i]
        p.d=dist(p,f.x,f.z)
        local prev=S.previous and S.previous[i]
        local reuse123=S.vel[i]
        S.vel[i]=nil
        if prev and elapsed106>=1 and elapsed106<=6 then
            local vx,vz=(p.x-prev.x)/f.dt,(p.z-prev.z)/f.dt
            if math.abs(vx)<0.35 and math.abs(vz)<0.35 then
                if reuse123 then
                    reuse123.x,reuse123.z=vx,vz
                    S.vel[i]=reuse123
                else S.vel[i]={x=vx,z=vz} end
            else S.vel[i]=nil end
        end
    end
    approach110(f)
    -- Shaw & Glickman (2019) smooth phase-transition blend phi[s] in [0=OUT_POSS, 1=IN_POSS].
    for s=0,1 do
        local dna=pm_ctx and pm_ctx.fhe_dna and pm_ctx.fhe_dna[s]
        local tgt=S.phi[s] or 0.5
        if f.side==s then tgt=1.0
        elseif f.side==1-s then tgt=0.0
        elseif S.side==s and f.t-(S.owned or -100)<=30 then tgt=0.75
        elseif S.side==1-s and f.t-(S.owned or -100)<=30 then tgt=0.25 end
        local a_atk=dna and (0.045+0.045*dna.direct) or 0.06
        local a_def=dna and (0.050+0.050*dna.press) or 0.07
        local cur=S.phi[s] or 0.5
        S.phi[s]=clamp(cur+clamp(tgt-cur,-a_def*f.dt,a_atk*f.dt),0.0,1.0)
    end
    if not f.loose then
        if S.side~=f.side or f.t-(S.owned or -100)>48 then S.since=f.t end
        S.side,S.owned,S.lastCarrier,S.lastTouch=f.side,f.t,f.id,f.touch or f.id
        S.flight,S.broken=nil,nil
        S.chase={} S.press[f.side]=nil S.cover_d2[f.side]=nil
        if f.y<1.6 and not f.spLock then pressure(f,1-f.side) end
    else
        S.owned=S.owned or -100
        if f.t-S.owned>12 then S.press={} S.cover_d2={} end
        if S.observed then
            if inTransit(f) then
                if S.chase[0] or S.chase[1] then S.chase={} end
                cut110(f)
            else contest(f,0) contest(f,1) cut110(f) end
        end
        if f.touch and f.touch>=0 and f.touch<=21 then S.lastTouch=f.touch end
    end
    readPlay95(f)
    if f.shadow95 then
        local h=f.shadow95
        coverShadow(f,h[1],h[2],h[3],h[4],h[5],h[6])
    end
    S.observed=true S.previous=f.pos
    -- Retain a missing assignment briefly, only while the same opponent owns the ball.
    if f.loose or f.spLock or f.y>1.6 then S.channel91=nil end
    local prev=S.unit89 or {}
    S.unit89={}
    if not f.loose and not f.spLock and f.y<=1.6 then
        unitCover(f,1-f.side)
        local tags={}
        for i,v in pairs(f.out) do
            local tag=v[5]
            if tag=="inside" or tag=="weakside" or tag=="sync87" then
                tags[tag]=true
                S.unit89[i]={tag=tag,x=v[1],z=v[2],owner=f.id,t=f.t,bx=f.x,bz=f.z}
            end
        end
        local side=1-f.side
        local depth=f.x*f.sign*(side==1 and 1 or -1)
        local closest=nil
        for k=side*11+1,side*11+10 do
            if not closest or f.pos[k].d<f.pos[closest].d then closest=k end
        end
        for i=side*11+1,side*11+10 do
            local u=prev[i]
            local p=f.pos[i]
            if u and p and u.owner==f.id and depth>=1 and depth<=49 and f.t>u.t and f.t-u.t<=9
                and not tags[u.tag] and not f.out[i] and eligible(f,i,"plan:6028") and p.r<=5
                and i~=S.press[side] and i~=closest and p.d>5.5
                and (u.bx-f.x)^2+(u.bz-f.z)^2<4 and dist(p,u.x,u.z)>1 and dist(p,u.x,u.z)<=5 then
                local ok=true
                for k=0,21 do
                    if k~=i and ((math.floor(k/11)==side and dist(f.pos[k],u.x,u.z)<3.6)
                        or (math.floor(k/11)~=side and dist(f.pos[k],p.x,p.z)<3.5)) then ok=false break end
                end
                if ok and steer(f,i,u.x,u.z,0.60,3.2,u.tag) then
                    S.unit89[i]=u
                    S.held89=(S.held89 or 0)+1
                end
            end
        end
    end
    f.spRequests()
    -- Targeted rear-attacker back-press for high-aggression pressing teams (agg >= 0.60).
    local function rearAttackerPress(fr,sd)
        if fr.side~=1-sd or not fr.id or fr.id<0 or fr.id>21 or fr.y>1.8 then return end
        local q=fr.pos[fr.id]; if not q then return end
        local sg=sd==0 and fr.sign or -fr.sign
        local dna=pm_ctx and pm_ctx.fhe_dna and pm_ctx.fhe_dna[sd]
        local def_line=dna and dna.def_line or 5
        local press_val=dna and dna.press or 0.5
        local lvl=fr.level[sd] or 2
        local agg=clamp(0.45*press_val+0.55*(def_line/10.0)+(lvl-2)*0.08,0.0,1.0)
        if agg<0.60 then return end
        local best_i,best_d2=nil,14.0*14.0
        for j=1,10 do
            local idx=sd*11+j
            if not (fr.skip and fr.skip[idx]) and not fr.out[idx] then
                local p=fr.pos[idx]
                if p and p.r>=6 and (p.x-q.x)*sg>0.5 then
                    local dx,dz=p.x-q.x,p.z-q.z
                    local d2=dx*dx+dz*dz
                    if d2<best_d2 then best_i,best_d2=idx,d2 end
                end
            end
        end
        if best_i then
            local tx=clamp(q.x+fr.vx*2.5-sg*0.8,-48.0,48.0)
            local tz=clamp(q.z+fr.vz*2.5,-32.8,32.8)
            steer(fr,best_i,tx,tz,clamp(0.44+0.26*agg,0.44,0.70),14.0,"backpress")
        end
    end
    wideFullbackPress(f,0) wideFullbackPress(f,1)
    rearAttackerPress(f,0) rearAttackerPress(f,1)
    for i in pairs(S.follow) do
        if not f.out[i] or f.out[i][5]~="loose" then S.follow[i]=nil end
    end
    for i,when in pairs(S.pending) do
        if not f.out[i] or f.out[i][5]~="loose" then
            S.pending[i]=nil S.interrupted=S.interrupted+1
        elseif f.t-when>12 then
            S.follow[i]=nil S.pending[i]=nil S.timeout=S.timeout+1
        end
    end
    -- Low-block / mid-block vertical compactness: drop forwards & press midfield screen
    for s=0,1 do
        local def_now=(f.side==1-s)
        local def_rec=(f.loose and S.side==1-s and f.t-(S.owned or -100)<=30)
        if def_now or def_rec then
            local sign=s==0 and f.sign or -f.sign
            local depth=f.x*sign
            if depth<= -10.0 and f.y<=2.2 then
                local cb_min=1e9
                local mid_sum,mid_n=0.0,0
                for j=1,10 do
                    local p=f.pos[s*11+j]
                    if p then
                        local px=p.x*sign
                        if p.r==1 and px<cb_min then cb_min=px end
                        if p.r>=4 and p.r<=8 then mid_sum=mid_sum+px mid_n=mid_n+1 end
                    end
                end
                if cb_min<1e8 then
                    local is_low=(depth<=-22.0)
                    local max_len=is_low and 18.0 or 24.0
                    local mid_avg=(mid_n>0) and (mid_sum/mid_n) or (cb_min+10.0)
                    -- Find closest forward/attacker to the ball to screen/press the midfield zone
                    local press_k,best_d=nil,1e9
                    local outlet,outlet_x=nil,-1e9
                    local pressing=false
                    for j=1,10 do
                        local k=s*11+j
                        local p=f.pos[k]
                        if f.out[k] and (f.out[k][5]=="press" or f.out[k][5]=="loose") then pressing=true end
                        if p and (p.r==12 or p.r==11) and p.x*sign>outlet_x then
                            outlet,outlet_x=k,p.x*sign
                        end
                        local far=p and (p.r==6 or p.r==7 or p.r==9 or p.r==10) and math.abs(f.z)>10 and p.z*f.z<0
                        if p and p.r>=8 and eligible(f,k,"plan:6119") and not f.out[k] and not far then
                            local d=dist(p,f.x,f.z)
                            if d<best_d then press_k,best_d=k,d end
                        end
                    end
                    for j=1,10 do
                        local k=s*11+j
                        local p=f.pos[k]
                        if p and p.r>=6 and eligible(f,k,"plan:6127") and not f.out[k] then
                            local px=p.x*sign
                            local cap_x=math.min(cb_min+max_len, mid_avg+(is_low and 8.0 or 11.0))
                            local far=is_low and (p.r==6 or p.r==7 or p.r==9 or p.r==10)
                                and math.abs(f.z)>10 and p.z*f.z<0
                            if is_low and k==outlet then
                                cap_x=math.min(cb_min+23.0,mid_avg+13.0)
                            elseif far then
                                cap_x=math.min(cap_x,mid_avg+6.0)
                            end
                            if k==press_k and depth>=-38.0 and not pressing and not (is_low and k==outlet) then
                                -- Lead forward steps back to harass opposing midfielders in front of the block
                                local target_x=clamp((depth+7.5)*sign,-46.0,46.0)
                                local target_z=clamp(f.z*0.75+p.z*0.25,-30.0,30.0)
                                steer(f,k,target_x,target_z,0.85,22.0,"lb_press")
                            elseif px>cap_x then
                                -- Drop high forwards/wingers back to restore compact vertical block
                                local target_x=clamp(cap_x*sign,-46.0,46.0)
                                local tuck=far and 0.20 or 0.14
                                local target_z=clamp(p.z*(1-tuck)+f.z*tuck,-31.0,31.0)
                                local gap=px-cap_x
                                local w=clamp(0.58+gap*0.04,0.58,0.92)
                                steer(f,k,target_x,target_z,w,math.min(26.0,gap+6.0),far and "lb_far" or "lb_drop")
                            end
                        end
                    end
                end
            end
        end
    end
    lineShield(f,0) lineShield(f,1)
    phaseMesh(f,0) phaseMesh(f,1)
    back(f,0) back(f,1)
    spacing103(f)
    if not f.guard109 or f.guard109.keeper then keeper109(f) end
end
-- A/B test: match spacing103's jit.off on ParallelMark planner helpers to test if trace-abort thrashing causes rp/wf/pr/pm/bk spikes.
if jit and jit.off then
    for _, _fn in ipairs({
        eligible, steer, eta_ticks, contest, coverShadow, pressure, back,
        inTransit, wideFullbackPress, lineShield, separation106, sidestep106,
        phaseMesh, flight109, keeper109, loftCover100, readPlay95, unitCover,
        approach110, cut110, plan,
    }) do
        pcall(jit.off, _fn, true)
    end
end
-- Immediately retire any outstanding order for a newly selected slot.
local function retire107(ctx,i)
    if not slot100(i) or not active or not mem then return end
    if ctx.fox_cancel107 then ctx.fox_cancel107(i) end
    if not S.orders107 or not S.orders107[i] then return end
    seq=(seq+2)%0x40000000
    memory.write(mem+0x10,u32_b(seq+1))
    memory.write(mem+0x20+16*i,string.rep("\0",16))
    memory.write(mem+0x460+i,string.char(0))
    memory.write(mem+0x10,u32_b(seq))
    S.orders107[i]=nil
end
-- Keep the final state recheck separate from the initial snapshot.
local function state119(mi)
    if pm_read_raw and pm_b.buf_i32 then
        if pm_read_raw(mi+0x116c,48) then
            local p=pm_b.buf_i32
            return p[0],p[11]
        end
    end
    return num(mi+0x116c),num(mi+0x1198)
end
local pm_direct_mem = false
local pm_pool = {
    flip = false,
    pos_a = {}, pos_b = {},
    raw_a = {}, raw_b = {},
    stats_a = {}, stats_b = {},
    allowed = {},
    clubs_h = nil, clubs_a = nil, clubs_s = "",
}
for _i = 0, 21 do
    pm_pool.pos_a[_i] = { x=0, z=0, r=0, slot100=_i, skill103=nil, d=0 }
    pm_pool.pos_b[_i] = { x=0, z=0, r=0, slot100=_i, skill103=nil, d=0 }
    pm_pool.raw_a[_i] = { x=0, z=0 }
    pm_pool.raw_b[_i] = { x=0, z=0 }
end
local function sample(ctx)
    -- Defer by at most 1 rendered frame (~9 ms) when Organic ran a heavy slot on this exact frame.
    if ctx and ctx._fhe_heavy_fseq and ctx._fox_fseq and ctx._fhe_heavy_fseq==ctx._fox_fseq and (S.defer_n or 0)<1 then
        S.defer_n=(S.defer_n or 0)+1
        return
    end
    S.defer_n=0
    local m=ptr(base+scfg.mgr)
    if not valid(m) or not ctx.home_team or not ctx.away_team then return clear() end
    local mi=body(m,0x258,scfg.state_vt,8)
    if not mi then return clear() end
    local pstate,tick=state119(mi)
    if pstate~=1 and pstate~=3 then return clear() end
    if not tick or tick<0 then return clear() end
    if mi~=S.mi or m~=S.m then
        -- Match object changed (teardown / new fixture): drop cached mark pointers without writing to freed memory.
        pm_roles_cache[0]=nil pm_roles_cache[1]=nil
        forgetMarks()
        reset() S.mi=mi S.m=m
    elseif S.t and (tick<S.t or tick-S.t>6) then
        pm_roles_cache[0]=nil pm_roles_cache[1]=nil
        releaseAll("match clock discontinuity")
        reset() S.mi=mi S.m=m
    end
    if tick==S.t and pstate==S.phase and (pstate~=3 or (S.kind==num(mi+0x1554) and S.ks==num(mi+0x1558))) then
        if S.spLock then
            local ai123=body(m,0x2950,scfg.ai_vt,8)
            local holder123=ai123 and num(ai123+0x2601c)
            if holder123~=255 and (pstate~=3 or holder123~=S.spLock.side*11) then
                S.spLock=nil S.gkFlight=nil S.phase=nil
                if ctx.fox_cancel89 then ctx.fox_cancel89() end
                memory.write(mem+0x18,u64_b(0))
                return
            end
        end
        if pstate==1 or (pstate==3 and S.kind==3) then
            S.dup_n=(S.dup_n or 0)+1
            if S.dup_n%6==0 then
                local latest=controllers(m,ctx,true)
                if not latest then return clear() end
                for i=0,21 do
                    if latest[i] or latest[i<11 and "home" or "away"] then retire107(ctx,i) end
                end
            end
        end
        return
    end
    S.dup_n=0
    local a=body(m,0x2950,scfg.ai_vt,8)
    local b=body(m,0x28,scfg.ball_vt,4)
    if not a or not b then return clear() end
    local id=num(a+0x2601c)
    local x,z,y=vec(b+0x88)
    -- The taker holds the ball beyond the touchline. Only observe this state.
    local kind,side
    do
        if pm_read_raw and pm_b.buf_i32 and pm_read_raw(mi+0x1554,8) then
            local words=pm_b.buf_i32
            kind,side=words[0],words[1]
        else kind,side=num(mi+0x1554),num(mi+0x1558) end
    end
    local throw=pstate==3 and kind==2
    if (id~=255 and not slot100(id)) or not x or y<0 or y>25 or math.abs(x)>52.5 or math.abs(z)>(throw and 36.5 or 34) or not id or
       (id~=255 and (id<0 or id>21)) then return clear() end
    if pstate==3 and (not kind or not side or not ctx.fox_sp_plan) then return clear() end
    local skip,controller=controllers(m,ctx)
    if not skip then return clear() end
    pm_ctx=ctx
    local btouch=num(b+0x290c)
    if not slot100(btouch) then btouch=255 end
    if pm_pool.clubs_h~=ctx.home_team or pm_pool.clubs_a~=ctx.away_team then
        pm_pool.clubs_h,pm_pool.clubs_a=ctx.home_team,ctx.away_team
        pm_pool.clubs_s=tostring(ctx.home_team)..":"..tostring(ctx.away_team)
    end
    pm_pool.flip=not pm_pool.flip
    local pos_tbl=pm_pool.flip and pm_pool.pos_a or pm_pool.pos_b
    local raw_tbl=pm_pool.flip and pm_pool.raw_a or pm_pool.raw_b
    local raw_out={}
    local f={m=m,pstate=pstate,controller=controller,clubs=pm_pool.clubs_s,cover={},tm={},t=tick,id=id,touch=btouch,x=x,z=z,y=y,skip=skip,pos=pos_tbl,raw=raw_out,level={},cap=cap(),
        line={[0]=lines[ctx.home_team] or 6,lines[ctx.away_team] or 6}}
    local history
    if pm_direct_mem and pm_hist_buf and pm_b.mem_hist_src then
        ffi.copy(pm_hist_buf,pm_b.mem_hist_src,352)
        history=pm_hist_buf
    elseif pm_read_into and pm_hist_buf then
        history=pm_read_into(mem+0x200,pm_hist_buf,352)
    else
        history=read(mem+0x200,352)
    end
    if not history then return clear() end
    -- One zero-alloc snapshot per array into persistent FFI buffers.
    local positions=pm_read_into and pm_pos_buf and pm_read_into(m+0x1dc0,pm_pos_buf,22*40) or read(m+0x1dc0,22*40)
    local ratings=pm_read_into and pm_rat_buf and pm_read_into(m+0x25e0,pm_rat_buf,22*40) or read(m+0x25e0,22*40)
    for s=0,1 do
        local tm=team(m,s)
        local r=roles(tm)
        if not tm.level or not r[10] or (tm.dir~=1 and tm.dir~=255) then return clear() end
        local d=tm.dir==1 and 1 or -1
        if s==0 then f.sign=d elseif d~=-f.sign then return clear() end
        f.level[s]=tm.level
        f.tm[s]=tm
        for j=0,10 do
            local i=s*11+j
            local p=body(m,0x1dc0+i*40,scfg.pm_vt,4,false,positions,positions and i*40)
            if not p then return clear() end
            local px,pz=vec(p+0x55c)
            if not px or math.abs(px)>60 or math.abs(pz)>42 then return clear() end
            local skill=rating103(m,i,tick,ratings)
            if skill then f.rated103=(f.rated103 or 0)+1 end
            local slot_p=pos_tbl[i]
            slot_p.x,slot_p.z,slot_p.r,slot_p.slot100,slot_p.skill103=px,pz,r[j],i,skill
            local hi32,hf32=pm_b.hist_i32,pm_b.hist_f32
            local use_hf=(history==pm_b.hist_buf and hi32~=nil)
            local t=use_hf and hi32[i*4+2] or integer(history,i*16+8)
            if t>0 and tick>=t and tick-t<=12 and S.t and S.sign==f.sign then
                local tx=use_hf and hf32[i*4] or integer(history,i*16,"f")
                local tz=use_hf and hf32[i*4+1] or integer(history,i*16+4,"f")
                if math.abs(tx)<55 and math.abs(tz)<37 then
                    local rv=raw_tbl[i]; rv.x,rv.z=tx,tz
                    raw_out[i]=rv
                end
            end
            local when=S.pending[i]
            if when then
                local hit=use_hf and hi32[i*4+3] or integer(history,i*16+12)
                if hit>when and hit<=tick then
                    local v=S.follow[i]
                    if v and v.waiting then
                        v.waiting=nil v.t=tick v.x=px v.z=pz
                    end
                    if hit-when<=2 then S.hit=S.hit+1 else S.late=S.late+1 end
                    S.pending[i]=nil
                end
            end
        end
    end
    if S.sign and S.sign~=f.sign then return clear() end
    S.sign=f.sign
    do
        local phaseNow,tickNow=state119(mi)
        if tickNow~=tick or phaseNow~=pstate or ptr(base+scfg.mgr)~=m then return clear() end
    end
    f.side=id~=255 and math.floor(id/11) or nil
    if marking and pstate==1 then
        if #mk[0].pairs>0 or #mk[1].pairs>0 or mk[0].dirty or mk[1].dirty or tick%12==0 then
            local snap=snapshot(f)
            markSide(f,0,snap) markSide(f,1,snap)
        end
    end
    for side=0,1 do
        if #mk[side].pairs>0 then
            local rr=roles({r=f.tm[side].r,w=f.tm[side].w,plan=mk[side].pairs[1].plan})
            f.cover[side]=anchor(f,rr,side,side==0 and f.sign or -f.sign)
        end
    end
    -- The only player keys entering eligibility are the current frame's 22 slots.
    local al=pm_pool.allowed
    f.allowed103=al
    for index=0,21 do
        local p=f.pos[index]
        if p and p.slot100==index and type(p.r)=="number" then
            local side=index<11 and 0 or 1
            al[index]=index~=f.id and p.r>0 and not mk.marked[index] and index~=f.cover[side]
                and not f.skip[index] and not f.skip[side==0 and "home" or "away"]
        else
            al[index]=nil
        end
    end
    f.guard109=ctx.fox_offsets109
    f.mi,f.restart,f.restartSide=mi,kind,side
    f.miLink=ptr(m+0x268)
    S.phase,S.kind,S.ks=pstate,kind,side
    if pstate==1 and (not S.lastStats103 or tick<S.lastStats103 or tick-S.lastStats103>=1800) then
        logf("[Stats103] tick=%d verified player slots=%d/22",tick,f.rated103 or 0)
        S.lastStats103=tick
    end
    local last110=S.receive110
    if pstate==1 and last110 and last110.id==id and tick>=last110.t and tick-last110.t<=7
        and f.pos[id].skill103 and f.pos[id].skill103.info==last110.info and dist(f.pos[id],x,z)<2.1 then
        f.load110=last110.load
    end
    f.vel116=S.vel
    if ctx.fox_shot_lane then
        ctx.fox_shot_lane(f)
    end
    -- Recover only a verified keeper pass after a transient sample reset.
    local flight=S.spLock or S.gkFlight
    S.gkFlight=nil
    if flight and (flight.m~=m or flight.mi~=mi or flight.sign~=f.sign or tick<flight.t
        or (pstate==3 and (kind~=3 or side~=flight.side or tick-flight.t>6))
        or (pstate==1 and (tick-flight.t>12 or tick>flight.untilTick or (flight.kick and tick-flight.kick>150)
            or id~=255 or btouch~=flight.side*11 or y>=2.8 or x*(flight.side==0 and f.sign or -f.sign)>-12))) then
        if ctx.fox_cancel89 then ctx.fox_cancel89() end
        flight=nil S.spLock=nil
    end
    f.spLock=flight
    local function requests()
        if ctx.fox_sp_plan then
            f.sp=ctx.fox_sp_plan(ctx,f,eligible,steer)
            S.spLock=f.spLock
            if f.spLock then
                f.spLock.m,f.spLock.mi,f.spLock.sign=m,mi,f.sign
                S.gkFlight=f.spLock
            end
        end
    end
    if pstate==3 then
        -- Separate the restart from open-play pressure, loose-ball and mesh logic.
        for _ in pairs(S.pending) do S.interrupted=S.interrupted+1 end
        S.contact95=nil S.pairs95=nil S.channel91=nil S.unit89={}
        S.chase={}
        S.pairs106,S.mesh106,S.space103=nil,nil,nil
        S.arc109,S.y100,S.receive110=nil,nil,nil
        S.t,S.previous,S.vel,S.follow,S.pending=tick,nil,{},{},{}
        S.x,S.z,S.observed,S.side=x,z,false,nil
        f.out={} f.count=0
        requests()
    else
        f.spRequests=requests
        plan(f)
    end
    -- Revalidate after planning. Protect both sides of a mid-frame handoff.
    local gk123=f.gkPairs123~=nil or f.spLock~=nil
    local current,ownerTable=controllers(m,ctx,gk123)
    if not current or ownerTable~=controller or ptr(base+scfg.mgr)~=m
        or num(mi+0x1198)~=tick or num(mi+0x116c)~=pstate then
        memory.write(mem+0x18,u64_b(0))
        if gk123 then S.phase=nil S.spLock=nil S.gkFlight=nil end
        if ctx.fox_cancel89 then ctx.fox_cancel89() end
        return
    end
    for id107 in pairs(current) do skip[id107]=true end
    local pending=ctx.fox_cursor_diag and ctx.fox_cursor_diag.pending107
    if pending and pending.mi==mi and pending.mgr==m and tick>=pending.tick and tick-pending.tick<=2 then
        skip[pending.target]=true
    end
    -- A restart can complete while planning. Do not expose speculative targets.
    if gk123 then
        if not valid(f.miLink) or ptr(m+0x268)~=f.miLink or ptr(f.miLink+16)~=mi-8
            or num(a+0x2601c)~=id
            or (pstate==3 and (num(mi+0x1554)~=kind or num(mi+0x1558)~=side))
            or (pstate==1 and num(b+0x290c)~=btouch) then
            S.spLock=nil S.gkFlight=nil S.phase=nil
            memory.write(mem+0x18,u64_b(0))
            if ctx.fox_cancel89 then ctx.fox_cancel89() end
            return
        end
        if f.gkPairs123 and ctx.fox_publish123 then
            ctx.fox_publish123(f,f.gkPairs123,f.gkChannel123)
        end
    end
    local counts=S.count109
    local function hit110(k) counts[k]=(counts[k] or 0)+1 end
    if f.receive110 and not f.loose then hit110("receive") end
    if f.shot110 then hit110("shot") end
    if f.arc109 then counts.arc=counts.arc+1 end
    local sp_pg=pm_ctx and pm_ctx.fox_gk87
    local has_p109=false
    if S.pending109 then
        for _ in pairs(S.pending109) do has_p109=true break end
    end
    local sp_buf=(sp_pg and has_p109) and read(sp_pg+0x180,88) or nil
    local kept109={}
    for slot,order in pairs(S.pending109 or {}) do
        local stamp=integer(history,slot*16+12)
        local sp_at=(sp_buf and #sp_buf==88 and integer(sp_buf,slot*4,"u32")) or 0
        if (stamp and stamp>=order.t and stamp<=tick and tick-order.t<=6)
            or (sp_at and sp_at>=order.t and sp_at<=tick and tick-order.t<=6) then
            counts[order.key]=counts[order.key]+1
        elseif tick>=order.t and tick-order.t<=6 then
            kept109[slot]=order
        end
    end
    S.pending109=kept109
    S.orders107={}
    local paths={}
    ffi.fill(orders119,352)
    local stats=pm_pool.flip and pm_pool.stats_a or pm_pool.stats_b
    for k in pairs(stats) do stats[k]=nil end
    stats.t=tick stats.game=mi stats.gk_fb=0 stats.lb_drop=0 stats.lb_far=0 stats.lb_press=0 stats.loose=0
    stats.issued=S.issued stats.hits=S.hit+S.late stats.expired=S.timeout stats.interrupted=S.interrupted
    stats.checked=S.checked stats.moved=S.moved
    for i=0,21 do
        local v=f.out[i]
        if skip[i] or skip[i<11 and "home" or "away"] then
            v=nil f.out[i]=nil
        end
        -- Leave a marker to the game, apart from ball contests.
        if v and v[5]~="loose" and (mk.marked[i] or i==f.cover[math.floor(i/11)]) then v=nil end
        if v then
            S.orders107[i]=true
            if v[5]=="cut110" or f.cut110==i then hit110("cut")
            elseif v[5]=="runner110" then hit110("run")
            elseif v[5]=="keeper109" and f.pos[i].skill103 and f.pos[i].skill103.gk110 then hit110("gk") end
        end
        if v and (v[5]=="keeper109" or v[5]=="corner109") then
            local keeper=v[5]=="keeper109"
            local key=keeper and "keeper" or "corner"
            counts[key]=counts[key]+1
            S.pending109[i]={t=tick,key=keeper and "kh" or "ch"}
            if keeper then f.keeper109=i end
        end
        local tag=v and ids119[v[5]] or 0
        tags119[i]=tag
        local stale=not f.raw[i] or (f.fill91==i and tick-integer(history,i*16+8)>1)
        local runner=v and v[5]=="runner95"
        if runner then stale=not f.raw[i] or tick-integer(history,i*16+8)>1 end
        if v and (tag>0 or runner or f.space103==i) and (stale or f.airMarker100==i) and
            f.pos[i].d>(f.airMarker100==i and 2.5 or 4) and not f.spLock then
            local p=f.pos[i]
            local d=dist(p,v[1],v[2])
            if d>=1 then
                local scale=(f.fill91==i or f.rescue96==i) and math.min(0.97,4.8/d) or math.min(0.78,3.2/d)
                paths[#paths+1]={i,0,d,p.x+(v[1]-p.x)*scale,p.z+(v[2]-p.z)*scale,1,nil,runner}
            end
        end
        if v and stats[v[5]] then stats[v[5]]=stats[v[5]]+1 end
        if v then
            local k=i*4
            orders119[k],orders119[k+1],orders119[k+2]=v[1],v[2],v[3]
            orders119[k+3]=v[5]=="loose" and -v[4] or v[4]
        end
    end
    if ctx.fox_support89 and pstate==1 and not f.spLock then
        ctx.fox_support89(f,paths)
    end
    seq=(seq+2)%0x40000000
    if pm_direct_mem and pm_b.mem_u32 then
        local u32p=pm_b.mem_u32
        u32p[4]=seq+1
        ffi.copy(pm_b.mem_tags_dst,tags119,22)
        u32p[5]=tick
        u32p[6]=mi%4294967296
        u32p[7]=math.floor(mi/4294967296)
        ffi.copy(pm_b.mem_orders_dst,orders119,352)
        u32p[96]=pstate u32p[97]=pstate==3 and kind or 0 u32p[98]=pstate==3 and side or 0 u32p[99]=f.sp and f.sp.mask or 0
        u32p[4]=seq
    else
        memory.write(mem+0x10,u32_b(seq+1))
        memory.write(mem+0x460,ffi.string(tags119,22))
        memory.write(mem+0x14,u32_b(tick)..u64_b(mi)..ffi.string(orders119,352))
        memory.write(mem+0x180,u32_b(pstate)..u32_b(pstate==3 and kind or 0)..u32_b(pstate==3 and side or 0)..u32_b(f.sp and f.sp.mask or 0))
        memory.write(mem+0x10,u32_b(seq))
    end
    if f.sp then
        if pm_direct_mem and pm_b.mem_u32 then
            local u32p=pm_b.mem_u32
            f.sp.hits=u32p[231]
            f.sp.opHits=u32p[233]
            for _,pair in ipairs(f.sp.pairs) do
                local at=u32p[256+pair[1]]
                if at and at>0 and at<=tick and tick-at<=2 and pair[6]==1 then pair[7]=at end
            end
        else
            local snap=read(mem+0x39c,12)
            f.sp.hits=integer(snap,0) f.sp.opHits=integer(snap,8)
            for _,pair in ipairs(f.sp.pairs) do
                local at=num(mem+0x400+4*pair[1])
                if at and at>0 and at<=tick and tick-at<=2 and pair[6]==1 then pair[7]=at end
            end
        end
    end
    ctx.fox_sp_diag=f.sp
    stats.held89=S.held89 stats.rotate90=S.rotate90 stats.user91=S.user91 stats.fill91=f.fill91
    if pm_direct_mem and pm_b.mem_u32 then
        local u32p=pm_b.mem_u32
        stats.coverA=u32p[288]
        stats.farA=u32p[289]
        stats.lineA=u32p[290]
    else
        local applied=read(mem+0x480,12)
        stats.coverA=integer(applied,0) or num(mem+0x480)
        stats.farA=integer(applied,4) or num(mem+0x484)
        stats.lineA=integer(applied,8) or num(mem+0x488)
    end
    stats.inside87=S.inside+S.rotate90 stats.far87=S.weakside stats.line87=S.sync87
    stats.owner95=f.id stats.open95=f.open95 stats.release95=f.release95
    stats.rescue96=S.rescue96 or 0 stats.block96=S.block96 or 0
    stats.path96=f.path96 stats.hit96=f.hit96
    stats.parallel106=S.parallel106
    stats.space103=f.space103 stats.spaceCount103=S.spaceCount103
    stats.players104=f.pos stats.match104=f.m stats.receive110=f.receive110
    stats.count109=counts stats.arc109=f.y>0.45 and f.arc109 or nil stats.keeper109=f.keeper109
    stats.free95=f.free95 stats.runner95=f.runner95 stats.marker95=f.marker95
    stats.assign95=S.assign95 or 0 stats.flight95=S.flight95 or 0 stats.swap95=S.swap95 or 0
    ctx.fhe_shape=stats
    if S.issued>0 and (not S.logged or S.issued>=S.logged+10 or S.checked~=(S.lastChecked or 0)) then
        note=string.format("Targets %d | phi %.2f/%.2f | LS %d/%d/%d | AM %d/%d/%d | FB %d | loose %d/<=2t:%d/3+t:%d/expired:%d | mv10 %d/%d",
            f.count,S.phi[0] or 0.5,S.phi[1] or 0.5,S.ls_ov,S.ls_gap,S.ls_cov,S.am_sep,S.am_sup,S.am_trn,S.fb_n or 0,S.issued,S.hit,S.late,S.timeout,S.moved,S.checked)
        note=note..string.format(" | cover %d far %d line %d",S.inside,S.weakside,S.sync87)
        S.logged=S.issued S.lastChecked=S.checked if VERBOSE_FHE_LOG then logf("tick %d %s",tick,note) end
    end
end
if jit and jit.off then
    for _, _fn in ipairs({
        reset, clear, pm_u64_u32p, integer, num, ptr, valid, body, vec,
        bounded, team, roles, controllers, cap, dist, forgetMarks, word,
        u32at, selector, livePlan, tableAt, allEmpty, tableOurs, roster,
        snapshot, compare, lock, release, releaseSide, releaseAll, recovered,
        wide, anchor, zone, skill103, markSide, slot100, rating103,
        pm_ls_cmp, pm_rp95_cmp, retire107, state119, sample,
    }) do
        if type(_fn) == "function" then pcall(jit.off, _fn, true) end
    end
end
local function apply()
    local e=scfg
    if read(addr,15)~=e.orig then note="Position hook conflict" return end
    if not mem then
        local p=to_num(ffi.C.VirtualAlloc(nil,4096,0x3000,0x40))
        if not valid(p) then note="Allocation failed" return end
        mem=p+0x200
        patch="\xff\x25\0\0\0\0"..u64_b(p).."\x90"
    end
    local bytes=code..string.rep("\0",512-#code)..u64_b(base+e.cookie)..u64_b(base+e.ret)
        ..string.rep("\0",0x190)..u32_b(0x80000000)..string.rep("\0",0x1bc)
    local countCode="\x41\x83\x78\x2c\x00\x7c\x28\x52\x41\x0f\xb6\x94\x0a\x60\x04\x00\x00\x83\xfa\x03\x77\x13\x85\xd2\x74\x0f\x41\x3b\x42\x10\x75\x09\xf0\x41\xff\x84\x92\x7c\x04\x00\x00\x5a\xe9\x42\xfa\xff\xff\x41\x89\x90\x0c\x02\x00\x00\xe9\x36\xfa\xff\xff\x90\x90\x90\x90\x90"
    memory.write(mem+0x500,countCode)
    if read(mem+0x500,#countCode)~=countCode then note="Support counter verify failed" return end
    memory.write(mem-512,bytes)
    memory.write(mem+0x360,string.rep("\0",0x190))
    if read(mem-512,#bytes)~=bytes then note="Position code mismatch" return end
    reset()
    memory.write(addr,patch)
    active=read(addr,15)==patch
    if active then
        pm_direct_mem=false
        if ffi and ffi.cast and ffi.copy and mem then
            local ok,res=pcall(function()
                local cur=read(mem+0x10,4)
                if not cur or #cur~=4 then return false end
                local p=ffi.cast("uint32_t*",ffi.cast("uint64_t",mem+0x10))
                if type(p)~="cdata" then return false end
                return tonumber(p[0])==integer(cur,0,"u32")
            end)
            if ok and res==true then
                pm_b.mem_u32=ffi.cast("uint32_t*",ffi.cast("uint64_t",mem))
                pm_b.mem_hist_src=ffi.cast("const void*",ffi.cast("uint64_t",mem+0x200))
                pm_b.mem_tags_dst=ffi.cast("void*",ffi.cast("uint64_t",mem+0x460))
                pm_b.mem_orders_dst=ffi.cast("void*",ffi.cast("uint64_t",mem+0x20))
                pm_direct_mem=true
            end
        end
    end
    note=active and "Waiting for open play" or "Position hook failed"
    logf("Shape 0.8.8-cover103 | %s",note)
end
local function rollback()
    reset()
    if read(addr,15)~=patch then active=false note="Hook changed externally" return end
    memory.write(addr,scfg.orig)
    active=read(addr,15)~=scfg.orig
    note=active and "Restore failed" or "Native positioning"
end
function P.display_frame(ctx)
    if not active or not on then ctx.fhe_shape=nil ctx.fox_sp_diag=nil end
    if active and on then
        local ok,err=pcall(sample,ctx)
        if not ok then ctx.fox_sp_diag=nil on=false faulted=true forgetMarks() reset() note="Off until next match: error" logf("%s",tostring(err)) end
    end
end
function P.key_down(ctx,key)
    if key==0x47 then freePass=not freePass reset() return true end
    if key==0x4d then marking=not marking releaseAll("M key") return true end
    if key==VK_PGUP then on=not on faulted=false releaseAll("PgUp") reset() note=on and "Waiting for play" or "Paused"
    elseif key==VK_PGDN then if active then releaseAll("PgDn") rollback() else apply() end end
end
local dt18_pm = { logged = false, label = "" }
local function dt18_obj_pm(idx)
    if scfg.label ~= "FL27" or idx < 0 or idx >= 234 then return nil end
    local mgr = ptr(base + 0x37f4808)
    if not valid(mgr) then return nil end
    local tbl = ptr(mgr)
    if not valid(tbl) then return nil end
    local ent = ptr(tbl + idx * 8)
    if not valid(ent) then return nil end
    local obj = ptr(ent + 8)
    if not valid(obj) then return nil end
    return obj
end
local function dt18_f32_pm(o, off) return integer(read(o + off, 4), 0, "f") end
local function dt18_i32_pm(o, off) return integer(read(o + off, 4), 0, "i32") end
local function poll_dt18_pm()
    if scfg.label ~= "FL27" then return "" end
    local dc = dt18_obj_pm(187) -- team/defencecover
    local blk = dt18_obj_pm(39) -- player/block
    local dm = dt18_obj_pm(188) -- team/defencemark
    if not dc or not blk then return "" end
    local baseC = dt18_f32_pm(dc, 0x38)
    local transC = dt18_f32_pm(dc, 0x3c)
    local adjC = dt18_f32_pm(dc, 0x58)
    local covD = dt18_f32_pm(dc, 0x68)
    local minC = dt18_f32_pm(dc, 0x88)
    local chkA = dt18_i32_pm(blk, 0x0c)
    local gapK = dm and dt18_f32_pm(dm, 0xb4) or nil
    local overL = dm and dt18_f32_pm(dm, 0xd0) or nil
    if not baseC or not covD or not chkA then return "" end
    local badA = (chkA == 1065353216)
    dt18_pm.label = string.format("dc %.1f/%.1f min%.1f chkA=%s",
        baseC, covD, minC or 0, badA and "BUG" or tostring(chkA))
    if not dt18_pm.logged then
        dt18_pm.logged = true
        logf("Live dt18 defenceCover: base=%.2f trans=%.2f adj=%.2f dist=%.2f min=%.2f | defMark: keepGap=%.2f overLast=%.2f | block.checkArea=%d%s",
            baseC, transC or 0, adjC or 0, covD, minC or 0, gapK or 0, overL or 0, chkA, badA and " [FLOAT_IN_INT BUG!]" or "")
    end
    return dt18_pm.label
end
function P.overlay_on()
    local dt = poll_dt18_pm()
    return string.format("Formation Mesh 0.7.5  [%s]   Pass Guard: %s  |  Mark: %s\n[PgUp] Toggle   [PgDn] Hook   [G] Guard   [M] Mark",
        (active and on) and "ON" or "OFF", freePass and "ON" or "OFF", marking and (#mk[0].pairs.."/"..#mk[1].pairs) or "OFF")
end
function P.init(ctx)
    base=get_base() addr=base+scfg.hook
    local ok,ready=pcall(setup)
    if not ok or not ready then logf("FL27 safe reads unavailable") return end
    if io and io.open and ctx.sider_dir then
        local h=io.open(ctx.sider_dir:gsub("[\\/]+$","").."\\modules\\FreeHeartEngine\\teams.txt","r")
        if h then
            for row in h:lines() do
                local id,d=row:match("^(%d+)%s*=%s*%d+,%d+,%d+,%d+,(%d+)")
                if id then lines[tonumber(id)]=clamp(tonumber(d),1,10) end
            end
            h:close()
        end
    end
    ctx.register("display_frame",P.display_frame)
    ctx.register("key_down",P.key_down)
    ctx.register("overlay_on",P.overlay_on)
    -- Keep the handlers reachable through the shared Sider context.
    -- An error switches the module off for that fixture only. A manual pause stays.
    P.set_teams=function()
        -- Never write to cached team/arena pointers during fixture reset / teardown (prevents TLSF 0x3FDAC6 / 0x3FE2CD UAF).
        if faulted then faulted=false on=true end
        forgetMarks()
        reset(true)
        dt18_pm.logged=false
        pcall(poll_dt18_pm)
        note=on and "Waiting for play" or "Paused"
    end
    P.context_reset=function()
        -- Never write to cached team/arena pointers during teardown / return to menu (prevents 0x3FDAC6 UAF).
        if faulted then faulted=false on=true end
        forgetMarks()
        reset(true)
        dt18_pm.logged=false
        note=on and "Waiting for play" or "Paused"
    end
    ctx.fox_handoff107=function(m,mi,tick,i)
        if S.m==m and S.mi==mi and S.t and tick>=S.t and tick-S.t<=2 then retire107(ctx,i) end
    end
    ctx.fox_sp_clear=function()
        S.spLock=nil S.gkFlight=nil S.phase=nil ctx.fox_sp_diag=nil
        if active and mem then memory.write(mem+0x18,u64_b(0)) end
    end
    ctx._fox_ParallelMark_handlers=P
    ctx.register("set_teams",P.set_teams)
    ctx.register("context_reset",P.context_reset)
    apply()
    if active then ctx.fox_setplay_pos_addr=mem+0x260 ctx.fox_shape_version=P.version end
    pcall(poll_dt18_pm)
end
return P
end

function M.init(ctx)
    state.base = get_base()
    if ctx and ctx.exe_name and ctx.exe_name:lower():find("fl_2027",1,true)
        and memory.read(state.base+ENV_TABLE.fl27.hook,15)~=ENV_TABLE.fl27.orig then
        logf("OFF: position hook at +0x9575F9 is taken or the EXE differs. Disable overlapping CB_ManMarking_Observer before loading.")
        return
    end
    local env = detect_env(state.base, ctx and ctx.exe_name)
    if env=="fl27" or env=="steam10702" then return new_shape(env_cfg).init(ctx) end
    if not env then
        state.status = "unsupported"
        state.note = "Unrecognized EXE bytes"
        logf("Unsupported EXE (%s); no hooks applied.", tostring(ctx and ctx.exe_name))
        return
    end
    M.new_fixture = function()
        state.pairs = {}
        state.pair_count = 0
        if state.cave then clear_gpu_targets() end
    end
    ctx.register("set_teams", M.new_fixture)
    ctx.register("context_reset", M.new_fixture)
    ctx.register("display_frame", M.display_frame)
    ctx.register("key_down", M.key_down)
    ctx.register("overlay_on", M.overlay_on)
    M.apply()
end

return M
