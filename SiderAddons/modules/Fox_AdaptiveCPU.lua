-- Fox Adaptive CPU 0.1.0 (MatchRecorder-style dynamic playstyle adaptation)
-- Dual-build: FL_2027.exe & Steam PES 2021 (1.07.01/1.07.02).
-- Read-only live telemetry (ReadProcessMemory) -> publishes ctx.fox_adapt for
-- FreeHeartEngine_Organic.lua (CpuLevel rows) & Fox_CPUCarryLab.lua (HoldScan).
-- Optional verified tackle.o desperate-tackle modulation strictly OUTSIDE the box
-- (|x| > 17.5m) when a rugged CPU side faces constant pressing / danger runs.
-- Keys: [F] Adaptive CPU ON/OFF | [G] Desperate Tackle outside box ON/OFF.

local M = { version = "0.1.0" }
local ffi = _G.ffi or ffi
local memory = _G.memory or memory
local pcall = pcall or _G.pcall or function(f, ...) return true, f(...) end

local ENV = {
    fl27 = {
        name = "FL27",
        mgr_rva = 0x36F3DC8,
        const_rva = 0x37F4808,
        state_vt = 0x25969B8,
        slot_vt = 0x2596CD8,
        owners_vt = 0x2597558,
        pm_vt = 0x259B150,
        ball_vt = 0x259AFB0,
        ai_vt = 0x259D590,
        sig_addr = 0x7A4E50,
        sig_bytes = "\xe8\x0b\xfc\x00\x00",
    },
    steam = {
        name = "Steam10702",
        mgr_rva = 0x36FBFC8,
        const_rva = nil,
        state_vt = 0x259BA98,
        slot_vt = 0x259BDB8,
        owners_vt = 0x259C638,
        pm_vt = 0x25A0230,
        ball_vt = 0x25A0090,
        ai_vt = 0x25A2670,
        sig_addr = nil,
        sig_bytes = nil,
    },
}

local base = 0x140000000
local cfg = nil
local rpm = nil
local proc = nil
local buf = nil
local nread = nil

local enabled = true
local tackle_enabled = true
local match_ptr = nil
local last_tick = -1
local last_log_tick = -1000
local prev_owner = -1
local prev_ball_x, prev_ball_z = nil, nil
local prev_user_x, prev_user_z, prev_user_t = nil, nil

-- Rolling EMA user playstyle telemetry
local st = {
    user_press = 0.0,
    mid_trap = 0.0,
    wing_bias = 0.5,
    danger_run = 0.0,
    tempo = 0.0,
    cpu_turnovers = 0,
    mid_turnovers = 0,
    desp = 0.0,
    press_react = 0.0,
    wing_react = 0.0,
    rugged_tackle = 0.0,
    swarm = 0,
    mid_zone = false,
    cpu_has_ball = false,
    tech = 0.5,
    rugged = 0.5,
    tackle_state = "IDLE",
    last_label = "",
}

-- Verified runtime tackle.o state (exact float fingerprint match only!)
local tk = {
    ready = false,
    scanned = false,
    active = false,
    safe_addr = nil,
    ang_addr = nil,
    orig_safe = nil,
    orig_ang = nil,
    mod_safe = nil,
    mod_ang = nil,
}

local function clamp(v, lo, hi)
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

local function valid(v)
    return v and v >= 65536 and v < 0x7ffffffff000
end

local function to_num(v)
    if type(v) == "number" then return v end
    if ffi and v ~= nil then
        local ok, n = pcall(function() return tonumber(ffi.cast("uint64_t", v)) end)
        if ok and n then return n end
    end
    return tonumber(v)
end

local function read_mem(p, len)
    if not rpm or not valid(p) or len <= 0 or len > 4096 then return nil end
    if rpm(proc, ffi.cast("void*", p), buf, len, nread) ~= 0 and tonumber(nread[0]) == len then
        return ffi.string(buf, len)
    end
    return nil
end

local function i32(b, off)
    if not b or off + 4 > #b then return nil end
    return memory.unpack("i32", b:sub(off + 1, off + 4))
end

local function u64(b, off)
    if not b or off + 8 > #b then return nil end
    return to_num(memory.unpack("i64", b:sub(off + 1, off + 8)))
end

local function f32(b, off)
    if not b or off + 4 > #b then return nil end
    return memory.unpack("f", b:sub(off + 1, off + 4))
end

local function ptr(p) return u64(read_mem(p, 8), 0) end
local function num(p) return i32(read_mem(p, 4), 0) end

local function dist(dx, dz)
    return math.sqrt(dx * dx + dz * dz)
end

local function body(m, off, vt, bias)
    local a = read_mem(m + off, 40)
    if not a or u64(a, 0) ~= base + vt then return nil end
    local link = u64(a, 16)
    if not valid(link) then return nil end
    local b = ptr(link + 16)
    if not valid(b) then return nil end
    return b + bias
end

local function vec(p)
    local raw = read_mem(p, 12)
    if not raw then return nil end
    local x, y, z = f32(raw, 0), f32(raw, 4), f32(raw, 8)
    if not x or not y or not z then return nil end
    if math.abs(x) < 70 and math.abs(z) < 50 and math.abs(y) < 50 then
        return x, z, y
    end
end

local function restore_tackle()
    if tk.active and tk.safe_addr and tk.orig_safe then
        memory.write(tk.safe_addr, tk.orig_safe)
    end
    if tk.active and tk.ang_addr and tk.orig_ang then
        memory.write(tk.ang_addr, tk.orig_ang)
    end
    tk.active = false
end

local function reset_state(ctx)
    restore_tackle()
    match_ptr = nil
    last_tick = -1
    last_log_tick = -1000
    prev_owner = -1
    prev_ball_x, prev_ball_z = nil, nil
    prev_user_x, prev_user_z, prev_user_t = nil, nil
    st.user_press = 0.0
    st.mid_trap = 0.0
    st.wing_bias = 0.5
    st.danger_run = 0.0
    st.tempo = 0.0
    st.cpu_turnovers = 0
    st.mid_turnovers = 0
    st.desp = 0.0
    st.press_react = 0.0
    st.wing_react = 0.0
    st.rugged_tackle = 0.0
    st.swarm = 0
    st.mid_zone = false
    st.cpu_has_ball = false
    st.tackle_state = "IDLE"
    if ctx then ctx.fox_adapt = nil end
end

-- Locate tackle.o safety rates and press tackle enable angles ONLY by exact stock float fingerprint.
local function scan_tackle_cfg()
    if tk.scanned then return tk.ready end
    tk.scanned = true
    if not cfg or not cfg.const_rva then return false end
    local mgr = ptr(base + cfg.const_rva)
    if not valid(mgr) then return false end
    local tbl = ptr(mgr)
    if not valid(tbl) then return false end
    local ent = ptr(tbl + 60 * 8) -- tackle.o candidate index (verified 0x3C)
    if not valid(ent) then return false end
    local obj = ptr(ent + 8)
    if not valid(obj) then return false end
    local raw = read_mem(obj, 0x100)
    if not raw then return false end
    -- Stock safety rates: 0.40, 0.50, 0.40, 0.50, 0.30
    local pat_safe = memory.pack("f", 0.40) .. memory.pack("f", 0.50) .. memory.pack("f", 0.40) .. memory.pack("f", 0.50) .. memory.pack("f", 0.30)
    -- Stock press tackle enable angles: 90, 112.5, 125, 75, 90, 100
    local pat_ang = memory.pack("f", 90.0) .. memory.pack("f", 112.5) .. memory.pack("f", 125.0) .. memory.pack("f", 75.0) .. memory.pack("f", 90.0) .. memory.pack("f", 100.0)
    local is = raw:find(pat_safe, 1, true)
    local ia = raw:find(pat_ang, 1, true)
    if not is or not ia then
        -- Also scan nearby object indices (59..62) in case runtime table shifted by 1
        for idx = 58, 63 do
            if idx ~= 60 then
                local e2 = ptr(tbl + idx * 8)
                local o2 = valid(e2) and ptr(e2 + 8)
                local r2 = valid(o2) and read_mem(o2, 0x140)
                if r2 then
                    local s2 = r2:find(pat_safe, 1, true)
                    local a2 = r2:find(pat_ang, 1, true)
                    if s2 and a2 then
                        obj, raw, is, ia = o2, r2, s2, a2
                        break
                    end
                end
            end
        end
    end
    if not is or not ia then
        log("[FoxAdapt] tackle.o fingerprint not matched; using FHE+CarryLab adaptation only")
        return false
    end
    tk.safe_addr = obj + is - 1
    tk.ang_addr = obj + ia - 1
    tk.orig_safe = pat_safe
    tk.orig_ang = pat_ang
    -- Desperate outside-box tackle profile (modest, realistic urgency — never auto-lunge chaos):
    -- safety rates 0.40/0.50/0.40/0.50/0.30 -> 0.24/0.40/0.24/0.42/0.22
    tk.mod_safe = memory.pack("f", 0.24) .. memory.pack("f", 0.40) .. memory.pack("f", 0.24) .. memory.pack("f", 0.42) .. memory.pack("f", 0.22)
    -- press tackle enable angles 90/112.5/125/75/90/100 -> 108/128/140/92/108/120
    tk.mod_ang = memory.pack("f", 108.0) .. memory.pack("f", 128.0) .. memory.pack("f", 140.0) .. memory.pack("f", 92.0) .. memory.pack("f", 108.0) .. memory.pack("f", 120.0)
    tk.ready = true
    log(string.format("[FoxAdapt] tackle.o verified safe=0x%X ang=0x%X", tk.safe_addr, tk.ang_addr))
    return true
end

local function set_tackle_active(want)
    if not tk.ready or not tackle_enabled then
        if tk.active then restore_tackle() end
        return
    end
    if want and not tk.active then
        if memory.read(tk.safe_addr, #tk.orig_safe) == tk.orig_safe
           and memory.read(tk.ang_addr, #tk.orig_ang) == tk.orig_ang then
            memory.write(tk.safe_addr, tk.mod_safe)
            memory.write(tk.ang_addr, tk.mod_ang)
            if memory.read(tk.safe_addr, #tk.mod_safe) == tk.mod_safe
               and memory.read(tk.ang_addr, #tk.mod_ang) == tk.mod_ang then
                tk.active = true
            else
                restore_tackle()
            end
        end
    elseif not want and tk.active then
        restore_tackle()
    end
end

local function read_human_sides(m)
    local c = body(m, 0x168, cfg.owners_vt, 4)
    local b = c and read_mem(c, 24 * 116)
    if not b then return nil end
    local human = { [0] = false, [1] = false }
    for j = 0, 23 do
        local off = j * 116
        local side = b:byte(off + 1)
        if b:byte(off + 14) == 0 and (b:byte(off + 4) ~= 0 or i32(b, off + 16) ~= -1) then
            if side == 0 then human[0] = true
            elseif side == 2 then human[1] = true end
        end
    end
    return human
end

local function cpu_caps(ctx, cpu_side)
    local info_tbl = ctx and ctx.fox_cpu_info
    local info = info_tbl and (cpu_side == 0 and info_tbl.home or info_tbl.away)
    if not info then
        return 0.50, 0.45
    end
    local ovr = info.ovr or 75
    local prof = info.profile or 4
    local press = info.pressing or 0
    local dstyle = info.def_style or 0
    local comp = info.compactness or 5
    -- Technical/retention capability: higher OVR & possession/balanced profiles circulate crisply
    local tech = clamp((ovr - 66) / 26 + (prof == 1 and 0.22 or 0) - (prof == 6 and 0.18 or 0), 0, 1)
    -- Rugged/aggressive defense capability: low-block/high-press/direct + aggressive pressing + compact shape
    local base_r = (prof == 6 and 0.52) or (prof == 2 and 0.48) or (prof == 5 and 0.44)
        or (prof == 3 and 0.30) or (prof == 1 and 0.10) or 0.22
    local rugged = clamp(base_r + (1 - press) * 0.24 + (dstyle == 0 and 0.14 or 0) + (comp / 10) * 0.12, 0, 1)
    return tech, rugged
end

local function update(ctx)
    if not enabled or not cfg then
        restore_tackle()
        if ctx then ctx.fox_adapt = nil end
        return
    end
    local m = ptr(base + cfg.mgr_rva)
    if not valid(m) or not ctx.home_team or not ctx.away_team then
        reset_state(ctx)
        return
    end
    local mi = body(m, 0x258, cfg.state_vt, 8)
    if not mi or num(mi + 0x116C) ~= 1 then
        restore_tackle()
        st.tackle_state = "PAUSED"
        return
    end
    local t = num(mi + 0x1198)
    if not t or t < 1 then return end
    if mi ~= match_ptr or (last_tick > 0 and t < last_tick) then
        reset_state(ctx)
        match_ptr = mi
        scan_tackle_cfg()
    end
    if t == last_tick or (last_tick > 0 and t - last_tick < 6) then return end
    last_tick = t

    local ai = body(m, 0x2950, cfg.ai_vt, 8)
    local ball = body(m, 0x28, cfg.ball_vt, 4)
    if not ai or not ball then return end
    local bx, bz, by = vec(ball + 0x88)
    if not bx then return end
    local owner = num(ai + 0x2601C)
    if not owner or (owner ~= 255 and (owner < 0 or owner > 21)) then return end
    local human = read_human_sides(m)
    if not human then return end

    local mid_zone = math.abs(bx) <= 24.0
    -- FL27 centered pitch coords: x in [-52.5, +52.5], z in [-34, +34]; penalty box is |x|>=36.0, |z|<=20.16.
    local in_pen_box = math.abs(bx) >= 35.5 and math.abs(bz) <= 21.5
    local outside_pen_box = math.abs(bx) >= 16.0 and math.abs(bx) < 35.5

    st.mid_zone = mid_zone
    local cpu_side = (human[0] and not human[1]) and 1 or ((human[1] and not human[0]) and 0 or -1)
    local owner_side = owner ~= 255 and (owner < 11 and 0 or 1) or -1
    local cpu_owns = (owner_side >= 0 and not human[owner_side])
    local user_owns = (owner_side >= 0 and human[owner_side])
    st.cpu_has_ball = cpu_owns

    local alpha = 0.08 -- smooth ~12-sample EMA (~1.2s fast response without jitter)
    local slow_alpha = 0.025

    -- Detect CPU turnover (especially midfield steals / overloads)
    if prev_owner >= 0 and prev_owner <= 21 and owner_side >= 0 then
        local prev_side = prev_owner < 11 and 0 or 1
        if (not human[prev_side]) and human[owner_side] then
            st.cpu_turnovers = st.cpu_turnovers + 1
            if math.abs(prev_ball_x or bx) <= 24.0 then
                st.mid_turnovers = st.mid_turnovers + 1
            end
            st.mid_trap = clamp(st.mid_turnovers / math.max(1, st.cpu_turnovers), 0, 1)
        end
    end

    local swarm = 0
    local min_opp_d = 99.0
    local danger_sample = 0.0
    local press_sample = 0.0
    local tempo_sample = 0.0

    if cpu_owns then
        -- Count opposing (user) defenders closing on CPU carrier
        local def_side = 1 - owner_side
        local pm = body(m, 0x1DC0 + owner * 40, cfg.pm_vt, 4)
        local cx, cz = pm and vec(pm + 0x55C)
        if cx then
            for i = def_side * 11, def_side * 11 + 10 do
                local dm = body(m, 0x1DC0 + i * 40, cfg.pm_vt, 4)
                local dx, dz = dm and vec(dm + 0x55C)
                if dx then
                    local gd = dist(dx - cx, dz - cz)
                    if gd < min_opp_d then min_opp_d = gd end
                    if gd <= 8.5 then swarm = swarm + 1 end
                end
            end
            if min_opp_d < 4.5 or swarm >= 2 then
                press_sample = 1.0
            elseif min_opp_d < 6.8 then
                press_sample = (6.8 - min_opp_d) / 2.3
            end
        end
        st.user_press = st.user_press * (1 - alpha) + press_sample * alpha
        prev_user_x, prev_user_z, prev_user_t = nil, nil, nil
    elseif user_owns then
        -- Track user wing vs central bias, forward tempo, and danger runs outside the box
        local wing_s = math.abs(bz) > 15.0 and 1.0 or (math.abs(bz) < 11.0 and 0.0 or 0.5)
        st.wing_bias = st.wing_bias * (1 - slow_alpha) + wing_s * slow_alpha
        local pm = body(m, 0x1DC0 + owner * 40, cfg.pm_vt, 4)
        local ux, uz = pm and vec(pm + 0x55C)
        if ux and prev_user_x and prev_user_t and t > prev_user_t and (t - prev_user_t) <= 18 then
            local dt_s = (t - prev_user_t) / 60.0
            local spd = dist(ux - prev_user_x, uz - prev_user_z) / math.max(0.05, dt_s)
            local dir_sign = (owner_side == 0) and (ux > 0 and 1 or -1) or (ux < 0 and 1 or -1)
            local fwd = ((ux - prev_user_x) / math.max(0.05, dt_s))
            tempo_sample = clamp(spd / 7.5, 0, 1)
            st.tempo = st.tempo * (1 - alpha) + tempo_sample * alpha
            if outside_pen_box and spd >= 4.6 then
                danger_sample = clamp((spd - 3.6) / 3.4, 0, 1)
                if math.abs(uz) > 14.0 then
                    danger_sample = clamp(danger_sample + 0.15, 0, 1)
                end
            end
            -- Also treat sustained vertical speed as pressing-style high-tempo threat
            if math.abs(fwd) > 4.0 and outside_pen_box then
                st.user_press = clamp(st.user_press * 0.985 + 0.015 * clamp(spd / 7.0, 0, 1), 0, 1)
            end
        end
        st.danger_run = st.danger_run * (1 - 0.18) + danger_sample * 0.18
        prev_user_x, prev_user_z, prev_user_t = ux, uz, t
    else
        st.danger_run = st.danger_run * 0.85
        prev_user_x, prev_user_z, prev_user_t = nil, nil, nil
    end

    st.swarm = swarm
    prev_owner = owner
    prev_ball_x, prev_ball_z = bx, bz

    -- CPU capabilities (if CPU v CPU, pick active side)
    local ref_side = cpu_owns and owner_side or (cpu_side >= 0 and cpu_side or 1)
    local tech, rugged = cpu_caps(ctx, ref_side)
    st.tech = tech
    st.rugged = rugged

    -- 1. Midfield desperation (faster decisions / press resistance / anti-overload)
    local live_swarm = (swarm >= 2) and 0.45 or ((swarm == 1 and min_opp_d < 5.0) and 0.25 or 0.0)
    local raw_desp = 0.45 * st.user_press + 0.30 * st.mid_trap + live_swarm
    if mid_zone and cpu_owns then raw_desp = raw_desp + 0.20 end
    -- Both high-OVR/technical (faster circulation) and lower-OVR (urgent escape) respond, shaped differently
    st.desp = clamp(raw_desp * (0.85 + 0.30 * tech), 0, 1)

    -- 2. Reactive press / wing tightness against user's detected style
    st.press_react = clamp(0.55 * st.tempo + 0.45 * st.user_press, 0, 1)
    st.wing_react = clamp(0.55 * st.wing_bias + 0.45 * st.danger_run, 0, 1)

    -- 3. Desperate outside-the-box tackles for rugged teams facing constant pressing / wing+striker danger runs
    local want_tackle = false
    if user_owns and outside_pen_box and not in_pen_box then
        local trigger = (rugged >= 0.42) and (st.user_press >= 0.32 or st.danger_run >= 0.30 or st.tempo >= 0.55)
        if trigger then
            st.rugged_tackle = clamp(rugged * (0.45 + 0.35 * st.danger_run + 0.25 * st.user_press), 0, 1)
            want_tackle = st.rugged_tackle >= 0.36
        else
            st.rugged_tackle = 0.0
        end
    else
        st.rugged_tackle = 0.0
    end

    set_tackle_active(want_tackle)
    st.tackle_state = (not tackle_enabled or not tk.ready) and "N/A"
        or (in_pen_box and "BOX-SAFE")
        or (tk.active and "ACTIVE")
        or "IDLE"

    ctx.fox_adapt = {
        desperation = st.desp,
        press_react = st.press_react,
        wing_react = st.wing_react,
        rugged_tackle = st.rugged_tackle,
        user_press = st.user_press,
        mid_trap = st.mid_trap,
        wing_bias = st.wing_bias,
        danger_run = st.danger_run,
        swarm = st.swarm,
        mid_zone = st.mid_zone,
        cpu_has_ball = st.cpu_has_ball,
        tech = tech,
        rugged = rugged,
    }

    if t - last_log_tick >= 540 then
        last_log_tick = t
        log(string.format(
            "[FoxAdapt] press=%.2f trap=%.2f wing=%.2f run=%.2f tempo=%.2f | swarm=%d desp=%.2f rug=%.2f tech=%.2f | tackle=%s",
            st.user_press, st.mid_trap, st.wing_bias, st.danger_run, st.tempo,
            st.swarm, st.desp, st.rugged, st.tech, st.tackle_state
        ))
    end
end

function M.context_reset(ctx)
    reset_state(ctx)
end

function M.display_frame(ctx)
    local ok, err = pcall(update, ctx)
    if not ok then
        restore_tackle()
        if ctx then ctx.fox_adapt = nil end
        enabled = false
        log("[FoxAdapt] disabled on error: " .. tostring(err))
    end
end

function M.key_down(ctx, k)
    if k == 0x46 then -- [F]
        enabled = not enabled
        if not enabled then reset_state(ctx) end
        log("[FoxAdapt] Adaptive CPU -> " .. (enabled and "ON" or "OFF"))
        return true
    end
    if k == 0x47 then -- [G]
        tackle_enabled = not tackle_enabled
        if not tackle_enabled then restore_tackle() end
        log("[FoxAdapt] Desperate Tackle (outside box) -> " .. (tackle_enabled and "ON" or "OFF"))
        return true
    end
end

function M.overlay_on(ctx)
    return string.format(
        "Adaptive CPU 0.1.0 | F %s | G Tackle %s (%s) | Press %.2f Trap %.2f Wing %.2f Run %.2f | Swarm %d Desp %.2f Rug %.2f Tech %.2f",
        enabled and "ON" or "OFF",
        tackle_enabled and "ON" or "OFF",
        st.tackle_state,
        st.user_press, st.mid_trap, st.wing_bias, st.danger_run,
        st.swarm, st.desp, st.rugged, st.tech
    )
end

function M.init(ctx)
    if not ffi and require then
        local ok, lib = pcall(require, "ffi")
        if ok and lib then ffi = lib end
    end
    if not ffi or not memory or not memory.read or not memory.write then
        log("[FoxAdapt] inactive: missing ffi/memory")
        return
    end
    local ok_cdef = pcall(ffi.cdef, [[int __stdcall ReadProcessMemory(void*, const void*, void*, size_t, size_t*);]])
    if not ok_cdef and not ffi.C.ReadProcessMemory then
        log("[FoxAdapt] inactive: ReadProcessMemory unavailable")
        return
    end
    rpm = ffi.C.ReadProcessMemory
    proc = ffi.cast("void*", -1)
    buf = ffi.new("uint8_t[4096]")
    nread = ffi.new("size_t[1]")

    if memory.base_address then
        local b = to_num(memory.base_address)
        if b and b > 0x10000 then base = b end
    end
    local b_fl = read_mem(base + ENV.fl27.sig_addr, 5)
    if b_fl == ENV.fl27.sig_bytes then
        cfg = ENV.fl27
    else
        cfg = ENV.steam
    end
    ctx.register("display_frame", M.display_frame)
    ctx.register("context_reset", M.context_reset)
    ctx.register("key_down", M.key_down)
    ctx.register("overlay_on", M.overlay_on)
    log(string.format("[FoxAdapt] 0.1.0 ready (build=%s, [F] toggle, [G] desperate tackle)", cfg.name))
end

return M
