-- FL27_ParallelMark.lua v0.1-test - Parallel urgency-weighted man-marking prototype
-- Standalone Sider module (FL27 & Steam PES 2021). Does NOT touch FL_2027.exe on disk,
-- FHE mentality (+0xB8A4), presets (+0x8E08), flags (+0xA26D/+0xA270), or CpuLevel rows.
--
-- How it works:
--   Hooks ActionBasePosition output epilogue (FL27 +0x9575F9 / Steam +0x957749, 15B)
--   using a dedicated RWX codecave (far JMP 14B + NOP). For each assigned CPU defender,
--   the cave smoothly blends the engine's freshly computed (native_x, native_z) toward
--   a goal-side marking target using per-player urgency u in [0.0, 1.0]:
--       out_x = native_x + u * (mark_x - native_x)
--       out_z = native_z + u * (mark_z - native_z)
--   At u = 0.0 (or unassigned), output is 100% untouched vanilla.
--
-- Urgency model (per pair, updated ~10 Hz):
--   u = clamp(stam_u * time_u * state_u * dist_u, 0.0, 1.0)
--     * time_u : smoothly decays from 1.00 (0') down to 0.45 (90'+)
--     * stam_u : defaults to 1.00 until STAMINA_OFF is verified via live match probe
--                (plug verified PlayerMatch float offset below to enable per-player decay)
--     * state_u: scales with live CPU mentality (+0xB8A4) and press posture
--     * dist_u : fades smoothly to zonal as opponent moves 14m -> 32m away
--   Mandatory cover guard: keeps the deepest unmarked CB goal-side of the deepest
--   opposing outfield threat (margin > 0). If cover is lost, CB urgency drops to 0.0.
--
-- Controls (no conflict with FHE [4-0], Fluidity [F5-F9], DfLineCap [F10-F11], Kickoff [Ins/Del/Home/End]):
--   [Page Up]   Toggle parallel marking ON / OFF (sets active_mask = 0 immediately)
--   [Page Down] Toggle native hook / exact 15B stock rollback

local M = { version = "0.2.0-test" }

-- Set after verifying exact PlayerMatch stamina float offset (range 0.0..1.0) in a live match probe.
local STAMINA_OFF = nil

local memory = _G.memory or memory
local ffi = _G.ffi or ffi
local has_real_pcall = (_G.pcall ~= nil)
local pcall = _G.pcall or function(fn, ...)
    local ok, res = true, fn(...)
    return ok, res
end

local ENV_TABLE = {
    fl27 = {
        label = "FL27",
        mgr = 0x36F3DC8,
        ball_vt = 0x259AFB0,
        hook = 0x9575F9,
        ret  = 0x957608,
        cookie = 0x159F3E0,
        orig = "\x48\x8b\xc7\x48\x8b\x4d\xff\x48\x33\xcc\xe8\xd8\x7d\xc4\x00",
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
    if log then log("[FL27-ParallelMark] " .. string.format(fmt, ...)) end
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

local function r_u64(a)
    local b = memory.read(a, 8)
    if not b or #b ~= 8 then return 0 end
    return to_num(memory.unpack("u64", b)) or 0
end
local function r_u32(a)
    local b = memory.read(a, 4)
    if not b or #b ~= 4 then return 0 end
    return memory.unpack("u32", b) or 0
end
local function r_i32(a)
    local b = memory.read(a, 4)
    if not b or #b ~= 4 then return 0 end
    return memory.unpack("i32", b) or 0
end
local function r_f32(a)
    local b = memory.read(a, 4)
    if not b or #b ~= 4 then return nil end
    return memory.unpack("f", b)
end
local function r_vec3(a)
    local b = memory.read(a, 12)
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
    local order = (exe_name and string.find(string.lower(exe_name), "pes2021")) and { "steam", "fl27" } or { "fl27", "steam" }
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
    local b = memory.read(p, 24 * 0x74)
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
        local bytes = memory.read(t_r + rel + p_off, 132)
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

    local f=state.ball
    local special={} local pressing=false
    if f then
        if not plan or plan<0 or plan>2 or ment<0 or ment>4 then return end
        if roles[1]~=0 or not cover_pid then return end
        local function guide(id,adv,z,u)
            if not id or id==cover_pid or special[id] then return end
            local p=pos[id]
            local tx=p.x+clamp(own_sign*adv-p.x,-8,8)
            local tz=p.z+clamp(z-p.z,-8,8)
            special[id]={clamp(tx,-51.5,51.5),clamp(tz,-33,33),u}
        end
        local sideZ=f.z>=0 and 1 or -1
        local function dist(p) return math.sqrt((p.x-f.x)^2+(p.z-f.z)^2) end
        local line,n,mid,nearest,behind=0,0,-100,100,0
        local dm,wing,am,far,back
        local depth=f.x*own_sign
        for j=1,10 do
            local id=side*11+j
            local p,r=pos[id],roles[j+1]
            local a=p.x*own_sign
            nearest=math.min(nearest,dist(p))
            if a>depth+2 then behind=behind+1 end
            if r==1 then line=line+a n=n+1 end
            if r==4 or r==5 then
                mid=math.max(mid,a)
                if not dm or r==4 and roles[dm-side*11+1]~=4 or (r==roles[dm-side*11+1] and a>pos[dm].x*own_sign) then dm=id end
            end
            if (r==6 or r==7 or r==9 or r==10) and p.z*sideZ>0 and (not wing or dist(p)<dist(pos[wing])) then wing=id end
            if r==8 and (not am or dist(p)<dist(pos[am])) then am=id end
            if (r==2 or r==3) and p.z*sideZ<0 then back=id end
        end
        if n<2 then return end
        line=line/n
        if f.side==side then
            -- Leave attacking runs alone while three outfielders provide cover.
            if depth<0 and behind<3 and back and back~=f.id then
                guide(back,math.max(depth+4,line-9),-sideZ*13,.28)
            end
            for id,t in pairs(special) do
                entry_writes[id]=f32_b(t[1])..f32_b(t[2])..f32_b(t[3])..u32_b(1)
                mask_ref[1]=mask_ref[1]+2^id
            end
            return
        end
        local wide=depth>0 and math.abs(f.z)>18
        local pr=state.press
        if not pr or pr.side~=side or pr.sign~=sideZ or f.tick<pr.tick or f.tick-pr.tick>18 then
            pr={side=side,sign=sideZ} state.press=pr
        end
        pr.tick=f.tick
        if not wide or line-mid<10 then pr.start=nil pr.active=false
        elseif nearest>5 and line-mid>13 then
            pr.start=pr.start or f.tick
            if f.tick-pr.start>=12 then pr.active=true end
        elseif not pr.active then pr.start=nil end
        if pr.active then guide(dm,line-9,sideZ*4,.48) end
        if wide and nearest>5 then
            local close=wing
            if not wing or pos[wing].x*own_sign<depth-3 then close=am or wing end
            if close and dist(pos[close])<22 then pressing=true guide(close,depth+1.6,f.z-2*sideZ,.38) end
            if wing~=close then guide(wing,depth-2,f.z-4*sideZ,.28) end
        end
        if depth>15 and math.abs(f.z)>8 then
            -- Cover the most advanced free far-side runner with a spare midfielder.
            local runner,best=nil,-100
            for j=1,10 do
                local p=pos[opp_side*11+j]
                local a=p.x*own_sign
                if p.z*sideZ<0 and math.abs(p.z)<19 and a>line-13 and a<=line+1 and a>best then
                    local d=100
                    for k=1,10 do
                        local v=pos[side*11+k]
                        d=math.min(d,(v.x-p.x)^2+(v.z-p.z)^2)
                    end
                    if d>25 then runner=p best=a end
                end
            end
            if runner then
                local limit=18^2
                for j=1,10 do
                    local id=side*11+j
                    local p,r=pos[id],roles[j+1]
                    local d=(p.x-runner.x)^2+(p.z-runner.z)^2
                    if (r==5 or r==8 or r==6 or r==7 or r==9 or r==10) and id~=dm and not special[id] and dist(p)>5 and d<limit then far=id limit=d end
                end
                guide(far,math.min(line,best+1.5),runner.z,.34)
            end
        end
    end
    -- Collect eligible defenders (roles 1..5: CB, LB, RB, DMF, CMF), skipping cover CB
    local used_opp = {}
    local new_pairs = {}
    local assigned = 0
    local u_sum = 0.0

    for id,t in pairs(special) do
        entry_writes[id]=f32_b(t[1])..f32_b(t[2])..f32_b(t[3])..u32_b(1)
        mask_ref[1]=mask_ref[1]+2^id
        u_sum=u_sum+t[3] assigned=assigned+1
    end
    for slot = 1, 10 do
        if assigned >= MAX_PAIRS then break end
        local role = roles[slot + 1]
        local dpid = side * 11 + slot
        if (role >= 1 and role <= 5) and dpid ~= cover_pid and not special[dpid] and pos[dpid] then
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
                if f then
                    u=math.min(u,is_cb and .30 or .48)
                    if is_cb and (cover_adv-dp.x*own_sign>6 or math.abs(op.z)>20 or best_d>9) then u=0 end
                    if role==4 and (math.abs(op.z)>15 or cover_adv-op.x*own_sign>13) then u=0 end
                    if best_d>14 then u=0 end
                    if best_opp==f.id and pressing and best_d>5 then u=0 end
                end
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
    state.ball=nil
    if env_cfg.label=="FL27" then
        if mi==0 or r_i32(mi+0x116C)~=1 or r_u64(m+0x2950)~=state.base+0x259D590 then clear_gpu_targets() return end
        local c=ctx.fhe_coach37
        if c and c.game==mi and c.m==m and c.own==own and c.home==ctx.home_team and c.away==ctx.away_team then own=0 end
        local ai,b=ref_body(m+0x2950,8),ref_body(m+0x28,4)
        if ai==0 or b==0 then clear_gpu_targets() return end
        local raw=memory.read(ai+0x2601C,4)
        local id=raw and #raw==4 and memory.unpack("i32",raw)
        local x,y,z=r_vec3(b+0x88)
        if not id or id<0 or id>21 or not x or not (math.abs(x)<=52.6 and math.abs(z)<=34.1 and y>=0 and y<30) then clear_gpu_targets() return end
        state.ball={id=id,side=math.floor(id/11),tick=r_i32(mi+0x1198),x=x,z=z}
    end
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

    if state.ball then
        for j=0,21 do
            local p=pos[j]
            if not p or not (math.abs(p.x)<60 and math.abs(p.z)<42) then clear_gpu_targets() return end
        end
        if r_i32(mi+0x1198)~=state.ball.tick then clear_gpu_targets() return end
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
    if state.ball and (r_i32(mi+0x116C)~=1 or r_i32(mi+0x1198)~=state.ball.tick) then clear_gpu_targets() return end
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

function M.init(ctx)
    state.base = get_base()
    local env = detect_env(state.base, ctx and ctx.exe_name)
    if not env then
        state.status = "unsupported"
        state.note = "Unrecognized EXE bytes"
        logf("Unsupported EXE (%s); no hooks applied.", tostring(ctx and ctx.exe_name))
        return
    end
    ctx.register("display_frame", M.display_frame)
    ctx.register("key_down", M.key_down)
    ctx.register("overlay_on", M.overlay_on)
    M.apply()
end

return M
