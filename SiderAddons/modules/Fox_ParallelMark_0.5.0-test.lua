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
    if not cover_ok then return 0.0, 0.0, 0.0 end
    local stam_u = clamp((stamina - 0.25) / 0.45, 0.0, 1.0)
    local time_u = clamp(1.0 - (match_min / 90.0) * 0.55, 0.35, 1.0)
    local state_u = clamp(0.90 + ((mentality or 2) >= 3 and 0.15 or ((mentality or 2) <= 1 and -0.10 or 0.0)), 0.70, 1.15)
    local dist_u = clamp(1.0 - (dist_m - 14.0) / 18.0, 0.0, 1.0)
    local u = clamp(stam_u * time_u * state_u * dist_u, 0.0, 1.0)
    return u, time_u, stam_u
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
    return string.format("ParallelMark v%s [%s] | %s/%s | %s | [PgUp]on [PgDn]hk",
        M.version, env_cfg.label, mode, hk, state.note)
end

local function new_shape(scfg)
scfg = scfg or ENV_TABLE.fl27
-- FL27 0.4.0. Base-position requests and guarded man-marking. No change to ball, animation or input.
-- Data+10h sequence, +14h tick, +18h match, +20h 22 requests (x,z,weight,limit).
-- Data+200h 22 observations (raw x,z, last calculation tick, last loose apply).
local P={version="0.5.0-test"}
local code="\x41\x52\x4c\x8d\x15\xf7\x01\x00\x00\x9c\x51\x52\x41\x50\x41\x51\x48\x83\xec\x50\x0f\x11\x04\x24\x0f\x11\x4c\x24\x10\x0f\x11\x54\x24\x20\x0f\x11\x5c\x24\x30\x0f\x11\x64\x24\x40\x4d\x39\x62\x18\x0f\x85\xef\x00\x00\x00\x41\x83\xbc\x24\x6c\x11\x00\x00\x01\x0f\x85\xe0\x00\x00\x00\x8b\x4e\x04\x83\xf9\x15\x0f\x87\xd4\x00\x00\x00\x41\x8b\x94\x24\x98\x11\x00\x00\x41\x89\xc8\x49\xc1\xe0\x04\x4d\x01\xd0\xf3\x0f\x10\x07\xf3\x0f\x10\x4f\x08\xf3\x41\x0f\x11\x80\x00\x02\x00\x00\xf3\x41\x0f\x11\x88\x04\x02\x00\x00\x41\x89\x90\x08\x02\x00\x00\x41\x8b\x42\x10\xa9\x01\x00\x00\x00\x0f\x85\x91\x00\x00\x00\x41\x89\xd1\x45\x2b\x4a\x14\x41\x83\xf9\x02\x0f\x87\x80\x00\x00\x00\x41\x83\x78\x2c\x00\x74\x79\xf3\x41\x0f\x10\x50\x28\xf3\x41\x0f\x10\x58\x20\xf3\x41\x0f\x10\x60\x24\xf3\x0f\x5c\xd8\xf3\x0f\x5c\xe1\xf3\x0f\x59\xda\xf3\x0f\x59\xe2\x45\x8b\x48\x2c\x41\x81\xe1\xff\xff\xff\x7f\x66\x41\x0f\x6e\xd1\xf3\x0f\x5d\xda\xf3\x0f\x5d\xe2\x41\x0f\x57\x92\xa0\x01\x00\x00\xf3\x0f\x5f\xda\xf3\x0f\x5f\xe2\xf3\x0f\x58\xd8\xf3\x0f\x58\xe1\x0f\x2e\xc0\x7a\x22\x0f\x2e\xc9\x7a\x1d\x41\x3b\x42\x10\x75\x17\xf3\x0f\x11\x1f\xf3\x0f\x11\x67\x08\x41\x83\x78\x2c\x00\x7d\x07\x41\x89\x90\x0c\x02\x00\x00\x0f\x10\x04\x24\x0f\x10\x4c\x24\x10\x0f\x10\x54\x24\x20\x0f\x10\x5c\x24\x30\x0f\x10\x64\x24\x40\x48\x83\xc4\x50\x41\x59\x41\x58\x5a\x59\x9d\x41\x5a\x48\x89\xf8\x48\x8b\x4d\xff\x48\x31\xe1\xff\x15\xa6\x00\x00\x00\xff\x25\xa8\x00\x00\x00"
local base,read,mem,addr,patch,active
local on=true
local faulted=false
local seq=0
local S={}
local lines={}
local note="Waiting for play"
local stopMarks
local function reset(fresh)
    local prior=fresh and {} or S
    S={chase={},press={},cover_d2={},smooth={},lift={},far={},pending={},follow={},issued=0,hit=0,late=0,timeout=0}
    S.checked=prior.checked or 0 S.moved=prior.moved or 0
    S.issued=prior.issued or 0 S.hit=prior.hit or 0 S.late=prior.late or 0
    S.timeout=prior.timeout or 0 S.logged=prior.logged S.lastChecked=prior.lastChecked
    if prior.pending then for _ in pairs(prior.pending) do S.timeout=S.timeout+1 end end
    if mem then memory.write(mem+0x18,u64_b(0)) end
end
local function clear()
    if stopMarks then stopMarks("stoppage") end
    if S.mi then reset() note="Waiting for open play" end
end
local function integer(buf,off,kind)
    if not buf then return nil end
    return tonumber(memory.unpack(kind or "i32",buf:sub(off+1,off+(kind=="i64" and 8 or 4))))
end
local function num(p) return integer(read(p,4),0) end
local function ptr(p) return integer(read(p,8),0,"i64") end
local function valid(v) return v and v>=65536 and v<0x7ffffffff000 end
local function body(m,off,vt,bias,team)
    local a=read(m+off,40)
    if not a or integer(a,0,"i64")~=base+vt then return nil end
    local link=integer(a,16,"i64")
    if not valid(link) then return nil end
    local b=ptr(link+16)
    if not valid(b) then return nil end
    local r=b+bias
    local cached=integer(a,24,"i64")
    if cached~=0 and cached~=r then return nil end
    if team then
        local w=integer(a,32,"i64")
        if w~=0 and w~=b+0xc148 then return nil end
        if a:byte(9)~=1 and cached~=r and w==0 then return nil end
    elseif a:byte(9)~=1 then return nil end
    return r
end
local function vec(p)
    if not p then return end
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
    local d=read(r+0x254,1)
    return {r=r,w=r-4+0xc148,dir=d and d:byte(1),level=bounded(num(r+0xb8a4),4),
        plan=bounded(num(r+0x8e08),2)}
end
local function roles(t)
    if not cfg.roles or not t.r or not t.plan then return {} end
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
            if gk==1 and a[10] then return a end
        end
    end
    return {}
end

local function setup()
    if not ensure_ffi() then return false end
    pcall(ffi.cdef,[[int __stdcall ReadProcessMemory(void*, const void*, void*, size_t, size_t*);]])
    local rpm=ffi.C.ReadProcessMemory
    local proc=ffi.cast("void*",-1)
    local buf=ffi.new("uint8_t[3072]")
    local n=ffi.new("size_t[1]")
    read=function(p,len)
        if valid(p) and len>0 and len<=3072 and rpm(proc,ffi.cast("void*",p),buf,len,n)~=0 and n[0]==len then
            return ffi.string(buf,len)
        end
    end
    return read(base+scfg.check,5)=="\xe8\x0b\xfc\x00\x00"
end
local function controllers(m)
    local c=body(m,0x168,scfg.owners_vt,4)
    local b=c and read(c,24*116)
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
-- Man-marking. Table layout and Dynamic Tactics lookup follow Bjama82's CB_ManMarking_Observer.
-- Table: 11 u32 per plan, index = marker slot, value = opponent slot, 255 = empty.
local marking=true
local MAX_PAIRS,EMPTY=2,255
local mk
local function forgetMarks()
    mk={[0]={pairs={}},[1]={pairs={}},cool={},marked={}}
end
forgetMarks()
local TACTICS_CODE="\156\065\082\139\001\131\248\001\119\050\072\059\013\079\000\000\000\116\009\072\059\013\078\000\000\000\117\032\076\139\021\085\000\000\000\077\139\018\076\059\021\067\000\000\000\117\013\139\005\075\000\000\000\240\255\005\072\000\000\000\065\090\157\195\000\000\000\000\000\000\000\000\000\000\000\000\000\000\000\000\000\000\000\000\000\000\000\000\000\000\000\000\000\000\000\000"
local function word(p) return integer(read(p,4),0) end
local function u32at(buf,i) return integer(buf,i*4,"u32") end
local function selector(t)
    if not t.r or not t.w then return nil end
    local a=read(t.r+0x8e08,4)
    if not a or a~=read(t.w+0x8e08,4) then return nil end
    local n=integer(a,0)
    if n>=0 and n<=2 then return n end
end
-- The plan the game is using, or nil when that cannot be established.
local function livePlan(m,t,other)
    local n=selector(t)
    if not n then return nil end
    local slot=base+scfg.mgr
    local h=read(slot-0x153c088,14)
    if not h then return nil end
    if h:sub(1,6)~="\255\037\000\000\000\000" then return n,"native" end -- no override mod
    local a=integer(h,6,"i64")
    if not valid(a) or read(a,96)~=TACTICS_CODE then return nil end
    local d=read(a+0x60,40)
    if not d or integer(d,24,"i64")~=slot then return nil end
    local r,w=integer(d,0,"i64"),integer(d,8,"i64")
    if r==0 and w==0 then return n,"native" end
    if integer(d,16,"i64")~=m then return nil end
    if r==t.r+0x8e08 and w==t.w+0x8e08 then
        local want=integer(d,32)
        if n==2 then return 2,"native" end
        if want>=0 and want<=2 then return want,"override:"..d:sub(1,36) end
        return nil
    end
    if r==other.r+0x8e08 and w==other.w+0x8e08 then return n,"native" end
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
    for i=0,39 do
        local v=u32at(map,i)
        if v~=255 then
            if v>39 or seen[v] then return end
            seen[v]=true
            local id=num(p+0xdc+v*0x128)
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
        if next(swaps) then return false end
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
    if m~=p.m then return end
    local t=team(m,s)
    if t.r~=p.r or t.w~=p.w then lock(side,p,"binding changed"); side.dirty.blocked=true; return end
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
    local extended=cbs>=3 or plan==1
    local cover=anchor(f,rr,s,sign)
    if not cover or cbs<2 or (extended and (lb~=1 or rb~=1 or cbs>3)) then releaseSide(s,"shape or cover",f.t); return end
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
                    local score=d+penalty+math.max(0,(q.x-f.pos[i].x)*sign)*0.35+q.x*sign*0.07+dist(q,f.x,f.z)*0.08
                    if not cost or score<cost then best,cost={marker=i,slot=j,role=r,target=n},score end
                end
            end
        end
    end
    if not best or ptr(base+scfg.mgr)~=f.m then return end
    local fresh=snapshot(f)
    local now=team(f.m,s)
    if not compare(snap,fresh,false) or now.r~=t.r or now.w~=t.w or not tableOurs(t,s,plan) then return end
    local p=best
    p.m,p.r,p.w,p.plan,p.tick,p.snap=f.m,t.r,t.w,plan,f.t,snap
    p.a=t.r+tableAt(t,plan)+p.slot*4; p.b=t.w+tableAt(t,plan)+p.slot*4
    if word(p.a)~=EMPTY or word(p.b)~=EMPTY then return end
    side.pairs[#side.pairs+1]=p; mk.marked[p.marker]=true
    memory.write(p.a,u32_b(p.target)); memory.write(p.b,u32_b(p.target))
    if not tableOurs(t,s,plan) then
        releaseSide(s,"postwrite mismatch",f.t)
        if not side.dirty then lock(side,p,"postwrite cleanup") end
        return
    end
    logf("MARK applied side=%d tick=%d slot=%d target=%d score=%.1f plan=P%d",s,f.t,p.slot,p.target,cost,plan+1)
end

local function eligible(f,i)
    return i~=f.id and not mk.marked[i] and i~=f.cover[math.floor(i/11)] and not f.skip[i] and not f.skip[i<11 and "home" or "away"] and f.pos[i].r>0
end
local function steer(f,i,x,z,w,limit,reason)
    if not eligible(f,i) or f.out[i] or w<=0 or limit<=0 then return end
    if not (math.abs(x)<=60 and math.abs(z)<=42) then return end
    f.out[i]={clamp(x,-52.3,52.3),clamp(z,-33.8,33.8),math.min(w,1),limit,reason}
    f.count=f.count+1
end
-- A fast pass with no owner is not automatically a loose-ball contest.
-- Respond locally to a low playable ball, never send a second player chasing it.
-- Keep CBs (p.r==1) tightly leashed (<=4.5m) so loose-ball reaction never opens back-line holes.
local function contest(f,s)
    local x,z=f.x+f.vx*3.5,f.z+f.vz*3.5
    if f.y>1.20 or f.speed>0.36 or math.abs(x)>52.4 or math.abs(z)>33.9 then
        S.chase[s]=nil return
    end
    local best,cost=nil,1e5
    for i=s*11,s*11+10 do
        local p=f.pos[i]
        local d=dist(p,x,z)
        local leaving=i==S.lastCarrier and f.t-S.owned<=7 and d>p.d+0.04
        local max_r=(p.r==1) and 4.5 or 9.5
        if not leaving and p.r>0 and d<max_r and d<=p.d+0.45 then
            local v=d-(S.chase[s]==i and 0.65 or 0)
            if v<cost then best,cost=i,v end
        end
    end
    -- If the user is closest, leave the challenge to the user.
    if not best or not eligible(f,best) then S.chase[s]=nil return end
    local p=f.pos[best]
    local d=dist(p,x,z)
    if d<0.5 or (p.r==1 and d>4.5) then S.chase[s]=nil return end
    local span=(p.r==1) and 4.5 or 9.5
    local u=clamp((span-d)/math.max(span-3.0,3.2),0,1)
    if u<0.08 then S.chase[s]=nil return end
    if S.chase[s]~=best then
        S.issued=S.issued+1
        S.pending[best]=f.t
        -- Project motion onto this request direction. Exclude players
        -- already running toward it and windows missing a game tick.
        local prev=S.previous and S.previous[best]
        local ux,uz=(x-p.x)/d,(z-p.z)/d
        if prev and f.dt==1 and (p.x-prev.x)*ux+(p.z-prev.z)*uz<0.018 then
            S.follow[best]={t=f.t,x=p.x,z=p.z,ux=ux,uz=uz}
        end
    end
    S.chase[s]=best
    local w=(p.r==1) and (0.36+0.59*u) or (0.50+0.48*u)
    steer(f,best,x,z,w,2+6*u,"loose")
end
local function coverShadow(f,s,best,tx,tz,sign,u)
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
            local lx,lz=q.x-bx,q.z-bz
            local L=math.sqrt(lx*lx+lz*lz)
            if L>=5.5 and L<=26.0 and lx*sign<=3.0 then
                local ux,uz=lx/L,lz/L
                -- Prefer open seams D1 is not already standing directly in front of.
                local cang=ux*u1x+uz*u1z
                local stack_pen=cang>0.86 and (cang-0.86)*22.0 or 0.0
                local score=lx*sign*0.45+math.abs(q.z)*0.14+L*0.08+stack_pen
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
        if i~=best and eligible(f,i) and not f.out[i] and p.d<14.5
            and dist(p,d1p.x,d1p.z)>=3.2 then
            local allow_cb=(p.r~=1) or (depth<-6 and cbs>=2)
            if allow_cb then
                local pen=p.r==1 and 3.2 or ((p.r==4 or p.r==5) and -0.8 or 0.0)
                local ds=dist(p,sx,sz)
                if ds<11.0 then
                    local v=ds+pen-(S.cover_d2[s]==i and 1.2 or 0.0)
                    if v<cost then d2,cost=i,v end
                end
            end
        end
    end
    if not d2 then S.cover_d2[s]=nil return end
    S.cover_d2[s]=d2
    local d_to=dist(f.pos[d2],sx,sz)
    local u2=clamp((15.0-d_to)/8.5,0.35,1.0)
    steer(f,d2,sx,sz,0.46*u2*math.max(0.55,u),3.8*u2,"shadow")
end
local function pressure(f,s)
    local sign=s==0 and f.sign or -f.sign
    local depth=f.x*sign
    local wide=math.abs(f.z)>17 and depth>0
    local best,cost=nil,1e5
    local cover,mark,md=nil,nil,1e5
    for i=s*11,s*11+10 do
        local p=f.pos[i]
        local wing=p.r==6 or p.r==7 or p.r==9 or p.r==10
        local fb=p.r==2 or p.r==3
        if fb and p.z*f.z>0 then cover=i end
        if p.r>0 and p.d<13 then
            -- Avoid sending a second man into an existing challenge.
            if p.d<2.2 then S.press[s]=nil S.cover_d2[s]=nil return end
            local v=p.d
            if wide and wing and p.z*f.z>0 then v=v-3.2 end
            if wide and (fb or p.r==4 or p.r==5) then v=v+2 end
            if p.r==1 then v=v+4 end
            if S.press[s]==i then v=v-1.35 end
            if v<cost then best,cost=i,v end
        end
    end
    if not best or not eligible(f,best) or f.pos[best].r==1 then S.press[s]=nil S.cover_d2[s]=nil return end
    local p=f.pos[best]
    S.press[s]=best
    local u=clamp((13-p.d)/8,0,1)
    local tx=f.x+f.vx*3-sign*1.45
    local tz=f.z+f.vz*3-clamp(f.z*0.052,-1.1,1.1)
    steer(f,best,tx,tz,0.5*u,3.4*u,"press")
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
    coverShadow(f,s,best,tx,tz,sign,u)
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
        if defender and far and eligible(f,i) and not f.out[i] and a and not (losing and f.vx*sign< -0.18) then
            local old=S.smooth[i]
            local ax,az=a.x,a.z
            if old and old.r==r and (ax-p.x)*sign> -3 and dist(old,ax,az)<6 then
                local function follow(prev,v)
                    local d=v-prev
                    if math.abs(d)<0.52 then return prev end
                    return prev+clamp(d*0.13,-0.115,0.115)*f.dt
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
                steer(f,i,ax,az,0.85,1.45,"calm")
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
    local plausible=false
    for i=S.side*11,S.side*11+10 do
        if i~=S.lastCarrier then
            local p=f.pos[i]
            local dx,dz=p.x-f.x,p.z-f.z
            local along=dx*ux+dz*uz
            local cross=math.abs(dx*uz-dz*ux)
            local ticks=math.max(0,along/f.speed)
            -- Receiver must be able to reach the forward lane. Allow running starts.
            if along> -0.45 and ticks<=95 and cross<=1.25+math.min(5.5,ticks*0.105) then
                plausible=true break
            end
        end
    end
    if not plausible then return false end
    S.flight={speed=f.speed,vx=f.vx,vz=f.vz}
    return true
end

stopMarks=releaseAll
local function plan(f)
    f.out={} f.count=0
    f.loose=f.id==255
    f.side=not f.loose and math.floor(f.id/11) or nil
    f.dt=clamp(f.t-(S.t or f.t-1),1,6)
    f.vx,f.vz=0,0
    if S.t then f.vx=(f.x-S.x)/f.dt f.vz=(f.z-S.z)/f.dt end
    f.speed=math.sqrt(f.vx^2+f.vz^2)
    S.x,S.z,S.t=f.x,f.z,f.t
    for i,v in pairs(S.follow) do
        local p=f.pos[i]
        if f.dt~=1 or not eligible(f,i) or not f.loose then S.follow[i]=nil
        else
            local moved=(p.x-v.x)*v.ux+(p.z-v.z)*v.uz>=0.018
            if moved or f.t-v.t>=2 then
                S.checked=S.checked+1
                if moved then S.moved=S.moved+1 end
                S.follow[i]=nil
            else v.x,v.z=p.x,p.z end
        end
    end
    for i=0,21 do f.pos[i].d=dist(f.pos[i],f.x,f.z) end
    if not f.loose then
        if S.side~=f.side or f.t-(S.owned or -100)>48 then S.since=f.t end
        S.side,S.owned,S.lastCarrier=f.side,f.t,f.id
        S.flight,S.broken=nil,nil
        S.chase={} S.press[f.side]=nil S.cover_d2[f.side]=nil
        if f.y<1.6 then pressure(f,1-f.side) end
    else
        S.owned=S.owned or -100
        if f.t-S.owned>12 then S.press={} S.cover_d2={} end
        if S.observed then
            if inTransit(f) then
                if S.chase[0] or S.chase[1] then S.chase={} end
            else contest(f,0) contest(f,1) end
        end
    end
    S.observed=true S.previous=f.pos
    back(f,0) back(f,1)
end
local function sample(ctx)
    local m=ptr(base+scfg.mgr)
    if not valid(m) or not ctx.home_team or not ctx.away_team then return clear() end
    local mi=body(m,0x258,scfg.state_vt,8)
    if not mi or num(mi+0x116c)~=1 then return clear() end
    local tick=num(mi+0x1198)
    if not tick or tick<0 then return clear() end
    if mi~=S.mi or m~=S.m or (S.t and (tick<S.t or tick-S.t>6)) then
        releaseAll("match clock discontinuity")
        reset() S.mi=mi S.m=m
    end
    if tick==S.t then return end
    local a=body(m,0x2950,scfg.ai_vt,8)
    local b=body(m,0x28,scfg.ball_vt,4)
    if not a or not b then return clear() end
    local id=num(a+0x2601c)
    local x,z,y=vec(b+0x88)
    if not x or y<0 or y>25 or math.abs(x)>52.5 or math.abs(z)>34 or not id or
       (id~=255 and (id<0 or id>21)) then return clear() end
    local skip,controller=controllers(m)
    if not skip then return clear() end
    local f={m=m,controller=controller,clubs=tostring(ctx.home_team)..":"..tostring(ctx.away_team),cover={},tm={},t=tick,id=id,x=x,z=z,y=y,skip=skip,pos={},raw={},level={},cap=cap(),
        line={[0]=lines[ctx.home_team] or 6,lines[ctx.away_team] or 6}}
    local history=read(mem+0x200,352)
    if not history then return clear() end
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
            local p=body(m,0x1dc0+i*40,scfg.pm_vt,4)
            if not p then return clear() end
            local px,pz=vec(p+0x55c)
            if not px or math.abs(px)>60 or math.abs(pz)>42 then return clear() end
            f.pos[i]={x=px,z=pz,r=r[j]}
            local t=integer(history,i*16+8)
            if t>0 and tick>=t and tick-t<=12 and S.t and S.sign==f.sign then
                local tx,tz=integer(history,i*16,"f"),integer(history,i*16+4,"f")
                if math.abs(tx)<55 and math.abs(tz)<37 then f.raw[i]={x=tx,z=tz} end
            end
            local when=S.pending[i]
            if when then
                local hit=integer(history,i*16+12)
                if hit>when and hit<=tick then
                    if hit-when<=2 then S.hit=S.hit+1 else S.late=S.late+1 end
                    S.pending[i]=nil
                elseif tick-when>2 then S.timeout=S.timeout+1 S.pending[i]=nil end
            end
        end
    end
    if S.sign and S.sign~=f.sign then return clear() end
    S.sign=f.sign
    if num(mi+0x1198)~=tick or num(mi+0x116c)~=1 or ptr(base+scfg.mgr)~=m then return clear() end
    f.side=id~=255 and math.floor(id/11) or nil
    if marking then
        if #mk[0].pairs>0 or #mk[1].pairs>0 or mk[0].dirty or mk[1].dirty or tick%6==0 then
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
    plan(f)
    local entries={}
    for i=0,21 do
        local v=f.out[i]
        -- Leave a marker to the game, apart from ball contests.
        if v and v[5]~="loose" and (mk.marked[i] or i==f.cover[math.floor(i/11)]) then v=nil end
        entries[i+1]=v and f32_b(v[1])..f32_b(v[2])..f32_b(v[3])..f32_b(v[5]=="loose" and -v[4] or v[4]) or string.rep("\0",16)
    end
    seq=(seq+2)%0x40000000
    memory.write(mem+0x10,u32_b(seq+1))
    memory.write(mem+0x14,u32_b(tick)..u64_b(mi)..table.concat(entries))
    memory.write(mem+0x10,u32_b(seq))
    note=string.format("Targets %d | CB %.1f/%.1f m | loose requests %d, applied in 2t %d, late %d, missed %d | moved in 2t %d/%d",
        f.count,S.lift[0],S.lift[1],S.issued,S.hit,S.late,S.timeout,S.moved,S.checked)
    if S.issued>0 and (not S.logged or S.issued>=S.logged+10 or S.checked~=(S.lastChecked or 0)) then
        S.logged=S.issued S.lastChecked=S.checked logf("tick %d %s",tick,note)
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
    memory.write(mem-512,bytes)
    if read(mem-512,#bytes)~=bytes then note="Position code mismatch" return end
    reset()
    memory.write(addr,patch)
    active=read(addr,15)==patch
    note=active and "Waiting for open play" or "Position hook failed"
    logf("Shape 0.5.0-test | %s",note)
end
local function rollback()
    reset()
    if read(addr,15)~=patch then active=false note="Hook changed externally" return end
    memory.write(addr,scfg.orig)
    active=read(addr,15)~=scfg.orig
    note=active and "Restore failed" or "Native positioning"
end
function P.display_frame(ctx)
    if active and on then
        local ok,err=pcall(sample,ctx)
        if not ok then on=false faulted=true pcall(releaseAll,"error") reset() note="Off until next match: error" logf("%s",tostring(err)) end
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
    return "ParallelMark 0.5.0-test "..scfg.label.." | G pass guard "..(freePass and "ON" or "OFF").." | "..(active and on and "ON" or "OFF").." | "..note..(dt ~= "" and (" | "..dt) or "").." | M marking "..(marking and (#mk[0].pairs.."/"..#mk[1].pairs) or "OFF").." | PgUp on/off  PgDn hook"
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
        if faulted then faulted=false on=true end
        releaseAll("fixture reset")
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
    ctx._fox_ParallelMark_handlers=P
    ctx.register("set_teams",P.set_teams)
    ctx.register("context_reset",P.context_reset)
    apply()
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
