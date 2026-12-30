-- Movement Project 2.0 | Independent submodule: Fox_HitboxFix.lua
-- Extracted from: Fox_Movement.lua :: Fox_HitboxFix (do NOT enable alongside its parent consolidated Fox_* module)
-- Fox_HitboxFix.lua — FL27 Player Hitbox & Capsule Realism Fix (v0.1.1)
-- v0.1.1: Keeps PlayerVsPlayer & HumanLeg tightened (no torso forcefield),
--         restores all 26 SetA/SetB ball-hit capsules to STOCK so players stop
--         missing easy balls passing right around their legs/feet/torso.
-- Verified from FL_2027.exe atari_init (0x215910) & capsule ctor (0x1b99b40):
--   Descriptor layout (stride 0x48): +0x38 = radius (cm), +0x3c = length (cm)
--   Zero code hooks, zero .rdata edits, exact stock-value guard before writing.
-- Hotkey [H] (0x48): REAL -> TIGHT -> STOCK (instant live rollback)

local M = { version = "0.1.1" }
local memory = _G.memory or memory
local ffi = _G.ffi or ffi
local safe_pcall = pcall or _G.pcall or function(f, ...) return true, f(...) end

local function to_num(v)
    if type(v) == "number" then return v end
    if ffi and v ~= nil then
        local okn, n = safe_pcall(function() return tonumber(ffi.cast("uint64_t", v)) end)
        if okn and n then return n end
    end
    return tonumber(v)
end

local function get_base()
    if memory and memory.base_address then
        local b = to_num(memory.base_address)
        if b and b > 0x10000 then return b end
    end
    if memory and memory.get_process_info then
        local ok, info = safe_pcall(memory.get_process_info)
        if ok and info and info.base then
            local b = to_num(info.base)
            if b and b > 0x10000 then return b end
        end
    end
    return 0x140000000
end

local function r_f32(addr)
    local b = memory.read(addr, 4)
    if not b or #b ~= 4 then return nil end
    return memory.unpack("f", b)
end

local function w_f32(addr, val)
    memory.write(addr, memory.pack("f", val))
end

local function close_to(a, b)
    return a ~= nil and math.abs(a - b) < 0.01
end

local OFF_RADIUS = 0x3C
local OFF_LENGTH = 0x40

-- Exact FL_2027.exe .bss capsule descriptor table (all RVAs verified from 0x215910)
-- { name, rva, stock_r, stock_len, real_r, tight_r }
local CAPSULES = {
    -- Player-vs-player torso forcefield (stock 40.5cm radius = 81cm diameter!)
    { "PlayerVsPlayer",        0x37f1d00, 40.50, 60.00, 31.00, 27.00 },

    -- SetA: Ball-hit capsules (11) — kept at STOCK radius to prevent missed traps/interceptions
    { "SetA_Ball_01_ThighL",   0x37f19e0,  9.50, 39.00,  9.50,  9.50 },
    { "SetA_Ball_02_ShinL",    0x37f1a28,  6.00, 32.50,  6.00,  6.00 },
    { "SetA_Ball_03_FootL",    0x37f1a70,  4.75, 15.00,  4.75,  4.75 },
    { "SetA_Ball_04_ThighR",   0x37f1ab8,  9.50, 39.00,  9.50,  9.50 },
    { "SetA_Ball_05_ShinR",    0x37f1b00,  6.00, 32.50,  6.00,  6.00 },
    { "SetA_Ball_06_FootR",    0x37f1b48,  4.75, 15.00,  4.75,  4.75 },
    { "SetA_Ball_07_Pelvis",   0x37f1b90, 16.00, 23.00, 16.00, 16.00 },
    { "SetA_Ball_08_Chest",    0x37f1bd8, 16.00, 20.00, 16.00, 16.00 },
    { "SetA_Ball_09_Head",     0x37f1c20,  9.50, 15.00,  9.50,  9.50 },
    { "SetA_Ball_10_ArmUL",    0x37f1c68,  5.50, 29.00,  5.50,  5.50 },
    { "SetA_Ball_12_ArmUR",    0x37f1cb0,  5.50, 29.00,  5.50,  5.50 },

    -- SetB: Ball-hit capsules (15) — kept at STOCK radius to prevent missed traps/interceptions
    { "SetB_Ball_01_ThighL",   0x37f1d50,  9.50, 39.00,  9.50,  9.50 },
    { "SetB_Ball_02_ShinL",    0x37f1d98,  6.00, 32.50,  6.00,  6.00 },
    { "SetB_Ball_03_FootL",    0x37f1de0,  4.75, 15.00,  4.75,  4.75 },
    { "SetB_Ball_04_ThighR",   0x37f1e28,  9.50, 39.00,  9.50,  9.50 },
    { "SetB_Ball_05_ShinR",    0x37f1e70,  6.00, 32.50,  6.00,  6.00 },
    { "SetB_Ball_06_FootR",    0x37f1eb8,  4.75, 15.00,  4.75,  4.75 },
    { "SetB_Ball_07_Pelvis",   0x37f1f00, 16.00, 23.00, 16.00, 16.00 },
    { "SetB_Ball_08_Chest",    0x37f1f48, 16.00, 20.00, 16.00, 16.00 },
    { "SetB_Ball_09_Head",     0x37f1f90,  9.50, 15.00,  9.50,  9.50 },
    { "SetB_Ball_10_ArmUL",    0x37f1fd8,  5.50, 29.00,  5.50,  5.50 },
    { "SetB_Ball_11_ArmFL",    0x37f2020,  4.00, 37.00,  4.00,  4.00 },
    { "SetB_Ball_12_HandL",    0x37f2068,  5.00,  8.00,  5.00,  5.00 },
    { "SetB_Ball_13_ArmUR",    0x37f20b0,  5.50, 29.00,  5.50,  5.50 },
    { "SetB_Ball_14_ArmFR",    0x37f20f8,  4.00, 37.00,  4.00,  4.00 },
    { "SetB_Ball_15_HandR",    0x37f2140,  5.00,  8.00,  5.00,  5.00 },

    -- Leg-vs-leg collision capsules (guarded by stock radius/len check)
    { "HumanLeg_00",           0x37f2190,  7.50, 32.50,  6.50,  6.00 },
    { "HumanLeg_01",           0x37f21d8,  7.50, 32.50,  6.50,  6.00 },
}

local base = get_base()
local mode = 1 -- 1=REAL, 2=TIGHT, 0=STOCK
local mode_names = { [0] = "STOCK", [1] = "REAL", [2] = "TIGHT" }
local verified = {}   -- entries verified to match stock on first init
local applied_count = 0
local init_done = false

local function verify_once()
    if init_done then return #verified > 0 end
    init_done = true
    local ok_n, skip_n = 0, 0
    for _, c in ipairs(CAPSULES) do
        local name, rva, sr, sl = c[1], c[2], c[3], c[4]
        local addr = base + rva
        local cur_r = r_f32(addr + OFF_RADIUS)
        local cur_l = r_f32(addr + OFF_LENGTH)
        if close_to(cur_r, sr) and close_to(cur_l, sl) then
            verified[#verified + 1] = c
            ok_n = ok_n + 1
        elseif cur_r ~= nil then
            skip_n = skip_n + 1
            log(string.format("[HitboxFix] SKIP %s (0x%x): cur_r=%.2f cur_l=%.2f (expected %.2f/%.2f)",
                name, rva, cur_r, cur_l or -1, sr, sl))
        end
    end
    log(string.format("[HitboxFix] verified %d/%d capsules (skipped=%d, base=0x%x)",
        ok_n, #CAPSULES, skip_n, base))
    return #verified > 0
end

local function apply_mode(m)
    if not verify_once() then return 0 end
    local n = 0
    for _, c in ipairs(verified) do
        local target_r = (m == 0) and c[3] or ((m == 1) and c[5] or c[6])
        local addr = base + c[2] + OFF_RADIUS
        w_f32(addr, target_r)
        if close_to(r_f32(addr), target_r) then
            n = n + 1
        end
    end
    applied_count = n
    log(string.format("[HitboxFix] mode -> %s (%d/%d capsules updated)", mode_names[m], n, #verified))
    return n
end

function M.overlay_on()
    local pvp = r_f32(base + 0x37f1d00 + OFF_RADIUS) or 0
    local chest = r_f32(base + 0x37f1f48 + OFF_RADIUS) or 0
    local thigh = r_f32(base + 0x37f1d50 + OFF_RADIUS) or 0
    return string.format("HitboxFix %s | H:%s (%d/%d) | pvp:%.1f chest:%.1f thigh:%.1f cm",
        M.version, mode_names[mode], applied_count, #verified, pvp, chest, thigh)
end

function M.key_down(ctx, k)
    if k ~= 0x48 then return end -- [H]
    if mode == 1 then mode = 2 elseif mode == 2 then mode = 0 else mode = 1 end
    apply_mode(mode)
    return true
end

function M.after_set_conditions(ctx)
    apply_mode(mode)
end

function M.init(ctx)
    ctx.register("key_down", M.key_down)
    ctx.register("overlay_on", M.overlay_on)
    ctx.register("after_set_conditions", M.after_set_conditions)
    local n = apply_mode(mode)
    log(string.format("[HitboxFix] v%s ready (mode=%s, applied=%d) | [H] REAL/TIGHT/STOCK",
        M.version, mode_names[mode], n))
end

return M
