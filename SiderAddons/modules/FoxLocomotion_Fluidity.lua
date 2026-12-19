-- ==============================================================================
-- FOX ENGINE EXTENDED LOCOMOTION & CONTROLLER FLUIDITY SUITE v2.0 Universal
-- Universal Dual-Architecture Edition: 100% Bitwise Verified for:
--   - Steam PES 2021 (Official 1.07.02, 445MB Executable)
--   - Football Life 2027 / FL26 / CPY (FL_2027.exe / 1.01.00 Family, 458MB Executable)
--
-- Architecture & Objectives:
--   1. Andrés Iniesta Micro-Movement & Close Control:
--      Unlocks nimble micro-touches, tight-space ball manipulation, and body feints.
--   2. 360-Degree Manual Pass Direction Freedom:
--      Unclamps magnetic pass rails, granting full analog directional precision.
--   3. Aggressive AI Tackling & Dynamic Engagement (State 4 Engage):
--      Eliminates passive containment and magnetic shielding by forcing real physical duels.
--      (Configurable toggle; disabled by default in Hyper-Responsive).
--   4. Extended 25-Point Locomotion, Inertia & Physics Gate Matrix:
--      - Subsystem 1: 4-Point Harmonic Stride Phase Cycle (T6a, T6b, T6c, T6)
--      - Subsystem 2: Multi-Stage Turning Deceleration Curve (T2a, T2b, T2c, T2d, T2)
--      - Subsystem 3: Analog Stick Input Damping & Deadzones (T4a, T4, T4b, T4c)
--      - Subsystem 4: Stride Inertia & Momentum Retention (T5a, T5b, T5, T5c, T5d)
--      - Subsystem 5: First-Touch Cushion & Velocity Retention (T3a, T3, T1, T1a, T1b)
--      - Subsystem 6: Ground Surface Traction & Maximum Sprint Burst (P1, P2)
--   5. Master Subsystem Harmonically Coupled Architecture:
--      Tuning master anchors automatically scales all companion gates in perfect phase.
--   6. Dual-View In-Game Sider Overlay & Real-Time Hotkey Tuning:
--      [F9] Select Item | [+] / [-] Adjust | [F6] Presets | [F7] Toggle View | [F5] Save
-- ==============================================================================

local pcall = _G.pcall or pcall or function(fn, ...) local ok, res = true, fn(...) return ok, res end
local ffi = _G.ffi or ffi
if ffi == nil and require then
    local ok_r, req_ffi = pcall(require, "ffi")
    if ok_r and req_ffi then ffi = req_ffi end
end
local memory = _G.memory or memory

local k32_lib = nil
local valloc_fn = nil
local vquery_fn = nil

if ffi ~= nil then
    pcall(function()
        if not pcall(ffi.new, "MEMORY_BASIC_INFORMATION") then
            ffi.cdef[[
            typedef struct {
                void* BaseAddress;
                void* AllocationBase;
                uint32_t AllocationProtect;
                uint16_t PartitionId;
                uint16_t _pad1;
                size_t RegionSize;
                uint32_t State;
                uint32_t Protect;
                uint32_t Type;
                uint32_t _pad2;
            } MEMORY_BASIC_INFORMATION, *PMEMORY_BASIC_INFORMATION;
            ]]
        end
        if not ffi.C or not pcall(function() return ffi.C.VirtualAlloc end) then
            ffi.cdef[[void* VirtualAlloc(void* lpAddress, size_t dwSize, uint32_t flAllocationType, uint32_t flProtect);]]
        end
        if not ffi.C or not pcall(function() return ffi.C.VirtualQuery end) then
            ffi.cdef[[size_t VirtualQuery(void* lpAddress, PMEMORY_BASIC_INFORMATION lpBuffer, size_t dwLength);]]
        end
        pcall(function() k32_lib = ffi.load("kernel32") end)
        local function resolve_api(sym)
            if ffi.C then
                local ok_c, fn_c = pcall(function() return ffi.C[sym] end)
                if ok_c and fn_c then return fn_c end
            end
            if k32_lib then
                local ok_k, fn_k = pcall(function() return k32_lib[sym] end)
                if ok_k and fn_k then return fn_k end
            end
            return nil
        end
        valloc_fn = resolve_api("VirtualAlloc")
        vquery_fn = resolve_api("VirtualQuery")
    end)
end

local M = { version = "v2.0 Universal Master - Fox Locomotion & Extended Fluidity Suite" }

local SAVE_FILE = "fox_locomotion.txt"
local PRESETS_FILE = "fox_locomotion_presets.txt"
local BUILTIN_PRESET_COUNT = 1
local detected_exe = "Detecting..."
local current_ctx = nil
local active_env = "unknown"

-- Live Status Toast & RAM Readback Verification
local status_msg = ""
local status_msg_time = 0
local live_verify_line = "Initializing..."

local function set_status(msg, duration)
    status_msg = msg or ""
    status_msg_time = os.clock() + (duration or 3.5)
end

-- Overlay View State
local view_mode = "master" -- "master" or "expanded"
local expanded_page = 1
local MAX_EXPANDED_PAGES = 3

-- Selection Indices
local selected_master_idx = 1
local TOTAL_MASTER_ITEMS = 16

local selected_expanded_idx = 1

-- ==============================================================================
-- 1. ADDRESS REPOSITORY (STEAM vs FOOTBALL LIFE 2027 / FL26)
-- ==============================================================================
local function to_num(v)
    if not v then return nil end
    if type(v) == "number" then return v end
    local n = tonumber(v)
    if n then return n end
    if ffi ~= nil then
        local ok, c = pcall(function() return tonumber(ffi.cast("uint64_t", v)) end)
        if ok and type(c) == "number" then return c end
    end
    if memory and memory.hex then
        local ok_h, hx = pcall(memory.hex, v)
        if ok_h and type(hx) == "string" then
            local clean = hx:match("^0[xX]([0-9a-fA-F]+)$") or hx:match("^([0-9a-fA-F]+)$")
            if clean then
                local hn = tonumber("0x" .. clean)
                if hn then return hn end
            end
        end
    end
    return nil
end

local function get_base()
    if memory and memory.base_address then
        return to_num(memory.base_address) or memory.base_address
    end
    local info = memory and memory.get_process_info and memory.get_process_info()
    if info and info.base then
        local nb = to_num(info.base)
        if nb and nb > 0x10000 then return nb end
    end
    if info and info.modules and #info.modules > 0 then
        return to_num(info.modules[1].start) or info.modules[1].start
    end
    return 0x140000000
end

local ENV_RVAS = {
    steam = {
        name = "Steam PES 2021 (Official 1.07.01 / 1.07.02)",
        iniesta_rva = 0x84F980,
        pass_rva    = 0x4F7E65,
        c2_quintic_rva = 0x1AF1A45, -- 1.07.02 fast-path (AOB-verified, 1.07.01 fallback)
        ps2_hook_a_rva = 0x6F11A3,  -- 1.07.02 fast-path (AOB-verified, 1.07.01 fallback)
        ps2_hook_b_rva = 0x6F1A55,  -- 1.07.02 fast-path (AOB-verified, 1.07.01 fallback)
        ps2_hook_c_rva = 0x6B8B23,  -- 1.07.02 fast-path (AOB-verified, 1.07.01 fallback)
        ps2_ret1_delta = 0x38642, -- MoveAnim call1 return (0x6B8B61 in PES2021 1.07.02)
        ps2_ret2_delta = 0x3BCF5, -- MoveAnim call2 return (0x6B54AE in PES2021 1.07.02)
        probe_rva = 0x86BDE7,
        tackle_rvas = { 0x211E543, 0x211E59A },
        tackle_angle = {
            rva = 0x211E539,
            orig  = { 0xF3, 0x0F, 0x10, 0x1D, 0xEF, 0x58, 0x42, 0x00 }, -- 100.0 deg (0x2543E30)
            patch = { 0xF3, 0x0F, 0x10, 0x1D, 0xBF, 0xC4, 0x4A, 0x00 }, -- 125.0 deg (0x25CAA00)
        },
        t_rvas = {
            -- Subsystem 1: Stride Harmonic Cycle
            T6a = 0x259DA38,
            T6b = 0x25AECA4,
            T6c = 0x25D0358,
            T6  = 0x25C9CAC,
            -- Subsystem 2: Turning Deceleration Curve
            T2a = 0x25E9ADC,
            T2b = 0x25E9AE4,
            T2c = 0x25E9AF0,
            T2d = 0x25E9AF4,
            T2  = 0x25E9AF8,
            -- Subsystem 3: Analog Stick Input Damping
            T4a = 0x25C9950,
            T4  = 0x25A26AC,
            T4b = 0x25B01F0,
            T4c = 0x25A26B8,
            -- Subsystem 4: Stride Inertia & Momentum
            T5a = 0x25F0908,
            T5b = 0x25F090C,
            T5  = 0x25F0910,
            T5c = 0x25F0914,
            T5d = 0x25F0918,
            -- Subsystem 5: First-Touch & Ball Cushion
            T3a = 0x25B0578,
            T3  = 0x25B057C,
            T1  = 0x260D3B8,
            T1a = 0x25E303C,
            T1b = 0x25CBBB0,
            -- Subsystem 6: Ground Dynamics & Sprint Burst
            P1  = 0x25F1CF0,
            P2  = 0x25A70D4,
        }
    },
    fl26 = {
        name = "SP Football Life 2027 / FL26 / CPY (FL_2027.exe)",
        iniesta_rva = 0x84F780,
        pass_rva    = 0x4F7C15,
        c2_quintic_rva = 0x1AEEE05,
        ps2_hook_a_rva = 0x6F0FD3,
        ps2_hook_b_rva = 0x6F1885,
        ps2_hook_c_rva = 0x6B8903,
        ps2_ret1_delta = 0x38692, -- MoveAnim call1 return (0x6B8941 in FL_2027)
        ps2_ret2_delta = 0x3BD45, -- MoveAnim call2 return (0x6B528E in FL_2027)
        probe_rva = 0x86BBE7,
        tackle_rvas = { 0x21198A3, 0x21198FA },
        tackle_angle = {
            rva = 0x2119899,
            orig  = { 0xF3, 0x0F, 0x10, 0x1D, 0x8F, 0x55, 0x42, 0x00 }, -- 100.0 deg (0x253EE30)
            patch = { 0xF3, 0x0F, 0x10, 0x1D, 0xAF, 0xC0, 0x4A, 0x00 }, -- 125.0 deg (0x25C5950)
        },
        t_rvas = {
            -- Subsystem 1: Stride Harmonic Cycle
            T6a = 0x2598958,
            T6b = 0x25A9BD4,
            T6c = 0x25CB2A8,
            T6  = 0x25C4BFC,
            -- Subsystem 2: Turning Deceleration Curve
            T2a = 0x25E4A1C,
            T2b = 0x25E4A24,
            T2c = 0x25E4A30,
            T2d = 0x25E4A34,
            T2  = 0x25E4A38,
            -- Subsystem 3: Analog Stick Input Damping
            T4a = 0x25C48A0,
            T4  = 0x259D5CC,
            T4b = 0x25AB120,
            T4c = 0x259D5D8,
            -- Subsystem 4: Stride Inertia & Momentum
            T5a = 0x25EB838,
            T5b = 0x25EB83C,
            T5  = 0x25EB840,
            T5c = 0x25EB844,
            T5d = 0x25EB848,
            -- Subsystem 5: First-Touch & Ball Cushion
            T3a = 0x25AB4A8,
            T3  = 0x25AB4AC,
            T1  = 0x26082D8,
            T1a = 0x25DDF7C,
            T1b = 0x25C6B00,
            -- Subsystem 6: Ground Dynamics & Sprint Burst
            P1  = 0x25ECC20,
            P2  = 0x25A1FF4,
        }
    }
}

-- ==============================================================================
-- 2. ASSEMBLY CODE PATCH DEFINITIONS
-- ==============================================================================
local CODE_PATCHES = {
    iniesta_micro = {
        name = "CTrapAnimeInfo Gate (0x84F780)",
        desc = "Forces trap reception height/distance eligibility check to return true",
        enabled = false,
        addr = 0x14084F780,
        orig = { 0x0F, 0x2F, 0x77, 0x04, 0x77, 0x69, 0x32, 0xC0, 0xEB, 0x67 },
        patch = { 0x0F, 0x2F, 0x77, 0x04, 0xEB, 0x69, 0x32, 0xC0, 0xEB, 0x67 },
    },
    pass_unclamp = {
        name = "PlayerSel 0x4F7C15 [KEEP OFF]",
        desc = "WARNING: Clears TeamContext+0xB8D0 (ActionMark selector) to 0xFF; disabled",
        enabled = false,
        addr = 0x1404F7C15,
        orig = { 0x7C, 0xC5 },
        patch = { 0xEB, 0xC5 },
    },
    cpu_tackles = {
        name = "Disciplined AI Tackling (125 deg Cone)",
        desc = "Widens State 4 engage cone to 125 deg while preserving tactical CB zone discipline",
        enabled = true, -- Default enabled with disciplined 125-deg cone (Check 1 & rear guard preserved)
        targets = {
            { addr = 0, orig = { 0xF3, 0x0F, 0x10, 0x1D, 0x8F, 0x55, 0x42, 0x00 }, patch = { 0xF3, 0x0F, 0x10, 0x1D, 0xAF, 0xC0, 0x4A, 0x00 } },
            { addr = 0, orig = { 0x74, 0x61 }, patch = { 0x74, 0x61 }, restore_nops = true }, -- Preserve Check 1 (0x699820 tactical zone gate)
            { addr = 0, orig = { 0x76, 0x0A }, patch = { 0x76, 0x0A }, restore_nops = true }, -- Preserve Check 2 (angle gate vs rear lunges)
        }
    },
    c2_quintic = {
        name = "Movement Response / Quintic Blend",
        desc = "FL27 verified move/dribble paths use cubic, others quintic. Off restores native weights.",
        enabled = true,
        addr = 0,
        orig = { 0xF3, 0x44, 0x0F, 0x5E, 0xC9, 0xF3, 0x41, 0x0F, 0x5C, 0xC1, 0xF3, 0x46, 0x0F, 0x11, 0x0C, 0x83, 0xF3, 0x0F, 0x11, 0x04, 0x93 },
        cave_addr = nil,
        cave_template = {
            0xF3, 0x44, 0x0F, 0x5E, 0xC9, 0x48, 0x83, 0xEC, 0x10, 0x0F, 0x11, 0x14, 0x24, 0x0F, 0x57, 0xC9,
            0xF3, 0x44, 0x0F, 0x5F, 0xC9, 0xF3, 0x44, 0x0F, 0x5D, 0xC8, 0x41, 0x0F, 0x28, 0xC9, 0xF3, 0x0F,
            0x59, 0x0D, 0x52, 0x00, 0x00, 0x00, 0xF3, 0x0F, 0x58, 0x0D, 0x4E, 0x00, 0x00, 0x00, 0xF3, 0x41,
            0x0F, 0x59, 0xC9, 0xF3, 0x0F, 0x58, 0x0D, 0x45, 0x00, 0x00, 0x00, 0x41, 0x0F, 0x28, 0xD1, 0xF3,
            0x41, 0x0F, 0x59, 0xD1, 0xF3, 0x41, 0x0F, 0x59, 0xD1, 0xF3, 0x0F, 0x59, 0xD1, 0x44, 0x0F, 0x28,
            0xCA, 0x0F, 0x10, 0x14, 0x24, 0x48, 0x83, 0xC4, 0x10, 0xF3, 0x41, 0x0F, 0x5C, 0xC1, 0xF3, 0x46,
            0x0F, 0x11, 0x0C, 0x83, 0xF3, 0x0F, 0x11, 0x04, 0x93, 0xFF, 0x25, 0x00, 0x00, 0x00, 0x00, 0x00,
            0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0xCC, 0x00, 0x00, 0xC0, 0x40, 0x00, 0x00, 0x70, 0xC1,
            0x00, 0x00, 0x20, 0x41
        },
        ret_ptr_offset = 111,
        cave_slot_off = 0x000,
    },
    ps2_anim_select = {
        name = "PS2 PES5/6 Action Select (No Run Jitter)",
        desc = "Fast action crossfades (>=20f / 0.333s floor) while keeping MoveAnim/run locomotion vanilla",
        enabled = true,
        blend_scale = 0.70,
        hook_a = {
            addr = 0,
            cave_slot_off = 0x100,
            orig = { 0xF3, 0x0F, 0x10, 0x84, 0x24, 0x08, 0x01, 0x00, 0x00, 0x41, 0x8B, 0xCC, 0xF3, 0x0F, 0x11, 0x86, 0x88, 0x3B, 0x00, 0x00 },
            cave_addr = nil,
            -- Anti-jitter cave (107 bytes):
            -- Excludes MoveAnim callers (0x6B8941, 0x6B528E) so free-move/run stays 100% vanilla,
            -- and clamps discrete action blends with max(d * scale, min(d, 0.333333f)) (20.0f min crossfade @ 60 FPS).
            cave_template = {
                0xF3, 0x0F, 0x10, 0x84, 0x24, 0x08, 0x01, 0x00, 0x00, -- movss xmm0, [rsp+0x108]
                0x48, 0x8B, 0x84, 0x24, 0xD8, 0x00, 0x00, 0x00,       -- mov rax, [rsp+0xD8] (caller ret)
                0x48, 0x3B, 0x05, 0x3B, 0x00, 0x00, 0x00,             -- cmp rax, [rip+0x3B] (moveanim_ret1)
                0x74, 0x20,                                           -- je skip_scale (+0x20 -> off 58)
                0x48, 0x3B, 0x05, 0x3A, 0x00, 0x00, 0x00,             -- cmp rax, [rip+0x3A] (moveanim_ret2)
                0x74, 0x17,                                           -- je skip_scale (+0x17 -> off 58)
                0x0F, 0x28, 0xC8,                                     -- movaps xmm1, xmm0
                0xF3, 0x0F, 0x5D, 0x0D, 0x35, 0x00, 0x00, 0x00,       -- minss xmm1, [rip+0x35] (20f = 0.333333f floor)
                0xF3, 0x0F, 0x59, 0x05, 0x31, 0x00, 0x00, 0x00,       -- mulss xmm0, [rip+0x31] (scale)
                0xF3, 0x0F, 0x5F, 0xC1,                               -- maxss xmm0, xmm1
                0x41, 0x8B, 0xCC,                                     -- mov ecx, r12d (off 58)
                0xF3, 0x0F, 0x11, 0x86, 0x88, 0x3B, 0x00, 0x00,       -- movss [rsi+0x3B88], xmm0
                0xFF, 0x25, 0x00, 0x00, 0x00, 0x00,                   -- jmp qword ptr [rip+0]
                0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00,       -- ret_ptr (off 75)
                0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00,       -- moveanim_ret1 (off 83)
                0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00,       -- moveanim_ret2 (off 91)
                0xAB, 0xAA, 0xAA, 0x3E,                               -- 0.333333f = 20 frames min crossfade floor (off 99)
                0x33, 0x33, 0x33, 0x3F                                -- 0.70f blend_scale placeholder (off 103)
            },
            ret_ptr_offset = 75,
            ret1_offset = 83, ret1_delta = 0x38692,
            ret2_offset = 91, ret2_delta = 0x3BD45,
            scale_offset = 103,
        },
        hook_b = {
            addr = 0,
            cave_slot_off = 0x200,
            orig = { 0xF3, 0x0F, 0x10, 0x85, 0x88, 0x00, 0x00, 0x00, 0xF3, 0x41, 0x0F, 0x11, 0x85, 0x88, 0x3B, 0x00, 0x00 },
            cave_addr = nil,
            cave_template = {
                0xF3, 0x0F, 0x10, 0x85, 0x88, 0x00, 0x00, 0x00,
                0xF3, 0x0F, 0x59, 0x05, 0x17, 0x00, 0x00, 0x00,
                0xF3, 0x41, 0x0F, 0x11, 0x85, 0x88, 0x3B, 0x00, 0x00,
                0xFF, 0x25, 0x00, 0x00, 0x00, 0x00,
                0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00,
                0x66, 0x66, 0xE6, 0x3E -- 0.45f placeholder
            },
            ret_ptr_offset = 31,
            scale_offset = 39,
        },
        hook_c = {
            addr = 0,
            orig  = { 0x74, 0x17 },
            patch = { 0xEB, 0x17 },
        },
    },
}

-- ==============================================================================
-- 3. COMPLETE 25-TARGET FLOAT GATE REPOSITORY
-- ==============================================================================
local FLOAT_TARGETS = {
    -- --- Subsystem 1: Speed Normalization Steps (1/9.2 .. 4/9.2 — kept vanilla to preserve walk/jog/run stick scaling) ---
    { id = "T6a", name = "Ball Radius Clear (1x)",  subsystem = "Ball Scale (Vanilla Safe)",  group = "stride",  default_val = 0.108686, val = 0.108686, addr = 0 },
    { id = "T6b", name = "Ball Diameter Clear(2x)", subsystem = "Ball Scale (Vanilla Safe)",  group = "stride",  default_val = 0.217372, val = 0.217372, addr = 0 },
    { id = "T6c", name = "Ball 1.5x Diam Clear",    subsystem = "Ball Scale (Vanilla Safe)",  group = "stride",  default_val = 0.326058, val = 0.326058, addr = 0 },
    { id = "T6",  name = "Ball 2x Diam Lock Gate",  subsystem = "Ball Scale (Vanilla Safe)",  group = "stride",  is_anchor = true, default_val = 0.434744, val = 0.434744, addr = 0 },

    -- --- Subsystem 2: AnimePlayer [rbp+0xB24] Targets & Asymmetric Ramp Rate (0x6F7CA0..0x6F7DF9; +0x50 covers 0.225 fallback) ---
    { id = "T2a", name = "AnimePlayer Target 1",    subsystem = "AnimePlayer (0.195->0.152)", group = "turning", default_val = 0.195000, val = 0.138125, addr = 0 },
    { id = "T2b", name = "AnimePlayer Target 2",    subsystem = "AnimePlayer (0.275->0.215)", group = "turning", default_val = 0.275000, val = 0.194792, addr = 0 },
    { id = "T2c", name = "AnimePlayer Target 3",    subsystem = "AnimePlayer (0.375->0.293)", group = "turning", default_val = 0.375000, val = 0.265625, addr = 0 },
    { id = "T2d", name = "AnimePlayer Target 4",    subsystem = "AnimePlayer (0.405->0.316)", group = "turning", default_val = 0.405000, val = 0.286875, addr = 0 },
    { id = "T2",  name = "AnimePlayer Ramp Rate/s", subsystem = "AnimePlayer (step=T2/FPS)",  group = "turning", is_anchor = true, default_val = 0.480000, val = 0.459000, addr = 0 },

    -- --- Subsystem 3: ThrowinLoop PlayAnim args (0x793982..0x793997) - kept vanilla (NOT general stick damping) ---
    { id = "T4a", name = "ThrowinLoop Param6",      subsystem = "ThrowinLoop (Vanilla 0.15)", group = "analog",  default_val = 0.150000, val = 0.150000, addr = 0 },
    { id = "T4",  name = "ThrowinLoop Arg3",        subsystem = "ThrowinLoop (Vanilla 0.42)", group = "analog",  is_anchor = true, default_val = 0.420000, val = 0.420000, addr = 0 },
    { id = "T4b", name = "Shared Threshold (0.85)", subsystem = "Shared (Vanilla 0.85)",      group = "analog",  default_val = 0.850000, val = 0.850000, addr = 0 },
    { id = "T4c", name = "ThrowinLoop BlendTime",   subsystem = "ThrowinLoop (Vanilla 1.40)", group = "analog",  default_val = 1.400000, val = 1.400000, addr = 0 },

    -- --- Subsystem 4: AnimeDataDriven Angle-Dependent Distance Threshold (+0x54 covers 0.300 >=120deg sibling) ---
    { id = "T5a", name = "Decel Stride Limit",    subsystem = "DribbleStepMove (Divisor)",group = "inertia", default_val = 0.233333, val = 0.233333, addr = 0 },
    { id = "T5b", name = "Stride Transition Clamp",subsystem = "DribbleStepMove (Divisor)",group = "inertia", default_val = 0.410000, val = 0.410000, addr = 0 },
    { id = "T5",  name = "AnimeDataDriven Radius",subsystem = "AnimeDataDriven (0x800D)",   group = "inertia", is_anchor = true, default_val = 0.425000, val = 0.360000, addr = 0 },
    { id = "T5c", name = "Sprint Re-accel Delay", subsystem = "DribbleStepMove (Gate)",   group = "inertia", default_val = 0.540000, val = 0.540000, addr = 0 },
    { id = "T5d", name = "Post-Turn Recovery Clamp",subsystem = "DribbleStepMove (Gate)", group = "inertia", default_val = 0.710000, val = 0.710000, addr = 0 },

    -- --- Subsystem 5: Decoupled +0x2C Contact/Stagger/Block Thresholds & 0x86B690 64-step Search (+0x58 covers 0.375 sibling) ---
    { id = "T3a", name = "Half-Threshold (0.23)",   subsystem = "Decoupled +0x2C / Search",  group = "touch", default_val = 0.230000, val = 0.215000, addr = 0 },
    { id = "T3",  name = "Contact/Block +0x2C",     subsystem = "Decoupled Multi-Context",   group = "touch", is_anchor = true, default_val = 0.460000, val = 0.420000, addr = 0 },
    { id = "T1",  name = "Search Offset 0.47",      subsystem = "0x86B690 Search (+xmm7)",   group = "touch", is_anchor = true, default_val = 0.470000, val = 0.435000, addr = 0 },
    { id = "T1a", name = "Search Offset 0.93",      subsystem = "0x86B690 Search (+xmm7)",   group = "touch", default_val = 0.930000, val = 0.870000, addr = 0 },
    { id = "T1b", name = "Search Offset 0.38",      subsystem = "0x86B690 Search (+0.375)",  group = "touch", default_val = 0.380000, val = 0.415000, addr = 0 },

    -- --- Subsystem 6: InplayDemoFatigueInjury BlendTime (0x7E7DEA) - kept vanilla (NOT general locomotion) ---
    { id = "P1",  name = "FatigueInjury Blend",     subsystem = "InplayDemoFatigueInjury",   group = "physics", is_anchor = true, default_val = 0.670000, val = 0.670000, addr = 0 },
    { id = "P2",  name = "Shared Cap (4.50)",       subsystem = "Shared Cap (Vanilla 4.50)", group = "physics", default_val = 4.500000, val = 4.500000, addr = 0 },
}

local FLOAT_MAP = {}
for i = 1, #FLOAT_TARGETS do
    FLOAT_MAP[FLOAT_TARGETS[i].id] = FLOAT_TARGETS[i]
end

-- ==============================================================================
-- 4. MASTER SUBSYSTEM ANCHORS & HARMONIC COUPLING ENGINE
-- ==============================================================================
-- Primary Master Anchors for Subsystem View (60 FPS Frame-Quantized Steps: 1/60s = 0.016667s)
local FRAME_DT_60 = 1.0 / 60.0
local function snap60(v)
    return math.floor(v * 60.0 + 0.5) / 60.0
end

local MASTER_ANCHORS = {
    { id = "T6",    label = "Ball Scale Constant (Vanilla Locked T6)",   group = "stride",  val = 0.434744, default_val = 0.434744, step = FRAME_DT_60, min = 0.434744, max = 0.434744 },
    { id = "T2",    label = "Turning Drag Caps (Anchor T2)",             group = "turning", val = 0.340000, default_val = 0.480000, step = FRAME_DT_60, min = 0.240000, max = 0.480000 },
    { id = "T4",    label = "PlayAnim Blend Responsiveness (Anchor T4)", group = "analog",  val = 15 / 60,  default_val = 0.420000, step = FRAME_DT_60, min = 12 / 60,  max = 30 / 60 },
    { id = "T5",    label = "Close-Ball Step Radius (Decoupled T5)",     group = "inertia", val = 0.360000, default_val = 0.425000, step = 0.010000,    min = 0.280000, max = 0.450000 },
    { id = "T1_T3", label = "Touch Blend & Cushion Clamp (Anchor T3)",   group = "touch",   val = 0.420000, default_val = 0.460000, step = 0.005000,    min = 0.360000, max = 0.460000 },
    { id = "P1_P2", label = "Anim Rate P1 (Decoupled 0xA6, P2 Vanilla)",  group = "physics", val = 40 / 60,  default_val = 0.670000, step = FRAME_DT_60, min = 30 / 60,  max = 48 / 60 },
}

local function sync_harmonic_companions()
    -- 1. Ball Scale Constants: MUST preserve exact 1..4/9.2 values (0x74C980/0x74CBFA pitch & ball collision checks)
    MASTER_ANCHORS[1].val = 0.434744
    FLOAT_MAP["T6a"].val = 0.108686
    FLOAT_MAP["T6b"].val = 0.217372
    FLOAT_MAP["T6c"].val = 0.326058
    FLOAT_MAP["T6"].val  = 0.434744

    -- 2. Turning Curve (0x6F7C80): scale T2a..T2d drag ceilings from anchor a2 while keeping T2 ramp rate responsive!
    local a2 = MASTER_ANCHORS[2].val
    if math.abs(a2 - 0.340000) < 0.002 then
        a2 = 0.340000
        MASTER_ANCHORS[2].val = a2
    end
    FLOAT_MAP["T2a"].val = a2 * (0.195000 / 0.480000)
    FLOAT_MAP["T2b"].val = a2 * (0.275000 / 0.480000)
    FLOAT_MAP["T2c"].val = a2 * (0.375000 / 0.480000)
    FLOAT_MAP["T2d"].val = a2 * (0.405000 / 0.480000)
    FLOAT_MAP["T2"].val  = math.max(a2, math.min(0.520000, a2 * 1.350000)) -- Faster ramp-up rate out of pivot cuts

    -- 3. PlayAnim Blend Responsiveness (T4 only; keep shared T4a/T4b/T4c vanilla so walk/jog stick feel stays intact)
    local a4 = snap60(MASTER_ANCHORS[3].val)
    MASTER_ANCHORS[3].val = a4
    FLOAT_MAP["T4a"].val = 0.150000
    FLOAT_MAP["T4"].val  = a4
    FLOAT_MAP["T4b"].val = 0.850000
    FLOAT_MAP["T4c"].val = 1.400000

    -- 4. Close-Ball Step Distance (T5 @ decoupled 0x800D5D/0x800D8D; keep T5a/T5b DIVSS divisors & shared .rdata vanilla!)
    local a5 = math.max(0.280000, math.min(0.450000, MASTER_ANCHORS[4].val))
    MASTER_ANCHORS[4].val = a5
    FLOAT_MAP["T5a"].val = 0.233333
    FLOAT_MAP["T5b"].val = 0.410000
    FLOAT_MAP["T5"].val  = a5
    FLOAT_MAP["T5c"].val = 0.540000
    FLOAT_MAP["T5d"].val = 0.710000

    -- 5. Decoupled Touch Gates (Alive Ball & Responsive Separation):
    local atouch = MASTER_ANCHORS[5].val
    local function clamp_touch(v, lo, hi)
        if v < lo then return lo end
        if v > hi then return hi end
        return v
    end
    local depth = clamp_touch((0.460000 - atouch) / 0.040000, -0.15, 2.0) -- Preset #1 (0.435) -> 0.625, Preset #2 (0.422) -> 0.95
    FLOAT_MAP["T3"].val  = atouch
    FLOAT_MAP["T3a"].val = clamp_touch(0.230000 - depth * 0.015000, 0.195000, 0.240000) -- 0.221 P1, 0.216 P2
    FLOAT_MAP["T1"].val  = clamp_touch(0.470000 - depth * 0.032000, 0.395000, 0.480000) -- 0.450 P1, 0.440 P2
    FLOAT_MAP["T1a"].val = clamp_touch(0.930000 - depth * 0.055000, 0.800000, 0.950000) -- 0.896 P1, 0.878 P2
    FLOAT_MAP["T1b"].val = clamp_touch(0.380000 + depth * 0.030000, 0.360000, 0.450000) -- 0.399 P1, 0.409 P2

    -- 6. PlayAnim Rate & Cap (P1 tuned @ 0x7E7DEA, shared P2 preserved vanilla 4.50)
    local ap1 = snap60(MASTER_ANCHORS[6].val)
    MASTER_ANCHORS[6].val = ap1
    FLOAT_MAP["P1"].val = ap1
    FLOAT_MAP["P2"].val = 4.500000
end

-- Mathematical EQ Constraint Solver: binds all 25 gates together with safe floors, monotonic
-- ordering, non-zero divisor separation, and cross-band coupling so zeroed/extreme values cannot break physics.
local function eq_clamp(v, lo, hi)
    if not v or v ~= v then return lo end -- NaN guard
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

local function enforce_coupled_gate_eq(driver_id)
    -- Band 1: Collision / Ball Scale harmonic lock (must never be zeroed or skewed)
    FLOAT_MAP["T6"].val  = 0.434744
    FLOAT_MAP["T6a"].val = 0.108686
    FLOAT_MAP["T6b"].val = 0.217372
    FLOAT_MAP["T6c"].val = 0.326058
    MASTER_ANCHORS[1].val = 0.434744

    -- Band 2: Turning Drag EQ (T2a < T2b < T2c < T2d <= T2)
    local t2a = eq_clamp(FLOAT_MAP["T2a"].val, 0.080, 0.220)
    local t2b = eq_clamp(FLOAT_MAP["T2b"].val, math.max(0.110, t2a + 0.025), 0.300)
    local t2c = eq_clamp(FLOAT_MAP["T2c"].val, math.max(0.150, t2b + 0.030), 0.400)
    local t2d = eq_clamp(FLOAT_MAP["T2d"].val, math.max(0.175, t2c + 0.015), 0.450)
    local t2  = eq_clamp(FLOAT_MAP["T2"].val,  math.max(0.240, t2d), 0.520)
    FLOAT_MAP["T2a"].val = t2a
    FLOAT_MAP["T2b"].val = t2b
    FLOAT_MAP["T2c"].val = t2c
    FLOAT_MAP["T2d"].val = t2d
    FLOAT_MAP["T2"].val  = t2
    MASTER_ANCHORS[2].val = eq_clamp(t2d * (0.480000 / 0.405000), MASTER_ANCHORS[2].min, MASTER_ANCHORS[2].max)

    -- Band 3: PlayAnim Blend EQ (T4a <= T4 < T4b < T4c)
    local t4a = eq_clamp(FLOAT_MAP["T4a"].val, 0.120, 0.200)
    local t4_hi = math.min(0.500, math.max(0.280, MASTER_ANCHORS[2].val * 1.150))
    local t4  = eq_clamp(FLOAT_MAP["T4"].val,  t4a + 0.040, t4_hi)
    local t4b = eq_clamp(FLOAT_MAP["T4b"].val, math.max(0.700, t4 + 0.300), 1.100)
    local t4c = eq_clamp(FLOAT_MAP["T4c"].val, math.max(1.150, t4b + 0.350), 1.750)
    FLOAT_MAP["T4a"].val = t4a
    FLOAT_MAP["T4"].val  = t4
    FLOAT_MAP["T4b"].val = t4b
    FLOAT_MAP["T4c"].val = t4c
    MASTER_ANCHORS[3].val = eq_clamp(t4, MASTER_ANCHORS[3].min, MASTER_ANCHORS[3].max)

    -- Band 4: Close-Ball / Step Radius EQ (T5a < T5b preserves DIVSS divisor T5b-T5a; T5 < T5c < T5d)
    local t5a = eq_clamp(FLOAT_MAP["T5a"].val, 0.180, 0.300)
    local t5b = eq_clamp(FLOAT_MAP["T5b"].val, math.max(0.340, t5a + 0.090), 0.500)
    local t5  = eq_clamp(FLOAT_MAP["T5"].val,  0.280, 0.450)
    local t5c = eq_clamp(FLOAT_MAP["T5c"].val, math.max(0.460, t5 + 0.060), 0.650)
    local t5d = eq_clamp(FLOAT_MAP["T5d"].val, math.max(0.600, t5c + 0.100), 0.850)
    FLOAT_MAP["T5a"].val = t5a
    FLOAT_MAP["T5b"].val = t5b
    FLOAT_MAP["T5"].val  = t5
    FLOAT_MAP["T5c"].val = t5c
    FLOAT_MAP["T5d"].val = t5d
    MASTER_ANCHORS[4].val = eq_clamp(t5, MASTER_ANCHORS[4].min, MASTER_ANCHORS[4].max)

    -- Band 5: Touch & Cushion EQ (T3a < T3 < T1 < T1a, T1b inversely coupled to cushion overshoot)
    local t3  = eq_clamp(FLOAT_MAP["T3"].val,  0.360, 0.460)
    local t3a = eq_clamp(FLOAT_MAP["T3a"].val, 0.195, math.min(0.245, t3 - 0.120))
    local t1  = eq_clamp(FLOAT_MAP["T1"].val,  math.max(0.395, t3 + 0.012), 0.485)
    local t1a = eq_clamp(FLOAT_MAP["T1a"].val, math.max(0.800, t1 * 1.900), 0.960)
    local t1b = eq_clamp(FLOAT_MAP["T1b"].val, 0.360, 0.450)
    FLOAT_MAP["T3"].val  = t3
    FLOAT_MAP["T3a"].val = t3a
    FLOAT_MAP["T1"].val  = t1
    FLOAT_MAP["T1a"].val = t1a
    FLOAT_MAP["T1b"].val = t1b
    MASTER_ANCHORS[5].val = eq_clamp(t3, MASTER_ANCHORS[5].min, MASTER_ANCHORS[5].max)

    -- Band 6: Dynamics EQ (P1 phase-locked with T4, P2 bounded)
    local p1_lo = math.max(0.450, t4 + 0.160)
    local p1_hi = math.min(0.800, t4 + 0.450)
    local p1 = eq_clamp(FLOAT_MAP["P1"].val, p1_lo, p1_hi)
    local p2 = eq_clamp(FLOAT_MAP["P2"].val, 4.200, 4.800)
    FLOAT_MAP["P1"].val = p1
    FLOAT_MAP["P2"].val = p2
    MASTER_ANCHORS[6].val = eq_clamp(p1, MASTER_ANCHORS[6].min, MASTER_ANCHORS[6].max)
end

-- ==============================================================================
-- 5. PRESET DEFINITIONS (DEFAULT REALISTIC SIM + USER CUSTOM PRESETS: [F6])
-- ==============================================================================
local PRESETS = {
    {
        name = "Realistic Sim (Responsive & Sprint Burst)",
        iniesta_micro = false, -- CTrapAnimeInfo reception gate kept vanilla
        pass_unclamp = false,  -- Keep 0x4F7C15 stock (prevents clearing TeamContext+0xB8D0 / ActionMark selector)
        cpu_tackles = true,    -- Disciplined 125-deg CB zone engagement
        c2_quintic = true,     -- C2 quintic smootherstep ParametricBlendWeights interpolation
        ps2_anim_select = true,
        ps2_blend_scale = 0.80,-- Gentle 20% blend trim for crisp response + sprint burst without jitter
        t6 = 0.434744,         -- Vanilla ball-scale constants (pitch/ball collision safety)
        t2 = 0.375000,         -- AnimePlayer [rbp+0xB24] scaled targets + ramp rate (includes 0.225 sibling @ +0x50)
        t4 = 0.420000,         -- Vanilla ThrowinLoop arg3 (unrelated to general locomotion)
        t5 = 0.395000,         -- AnimeDataDriven radius (0.395m; >=120deg sibling @ +0x54 = 0.2788m)
        atouch = 0.435000,     -- Contact/Block/Stagger +0x2C & 0x86B690 search (includes 0.375 sibling @ +0x58)
        p1 = 0.670000,         -- Vanilla InplayDemoFatigueInjury blend (unrelated to general locomotion)
    },
}

local current_preset_idx = 1 -- Active: Realistic Sim (Default)

-- ==============================================================================
-- 6. UTILITY & MEMORY HELPERS
-- ==============================================================================
local function safe_hex(v)
    if not v then return "0x0" end
    if type(v) == "string" then return v end
    if memory and memory.hex then
        local ok, s = pcall(memory.hex, v)
        if ok and s then return tostring(s) end
    end
    if ffi ~= nil then
        local ok, n = pcall(function() return tonumber(ffi.cast("uint64_t", v)) end)
        if ok and type(n) == "number" then
            return string.format("0x%X", n)
        end
    end
    local ok_n, n = pcall(tonumber, v)
    if ok_n and type(n) == "number" then
        return string.format("0x%X", n)
    end
    local s = tostring(v)
    s = s:gsub("ULL", ""):gsub("ull", "")
    if s:match("^0x") or s:match("^0X") then
        return s
    end
    return "0x" .. s
end

local function logf(fmt, ...)
    local raw_args = { ... }
    local safe_args = {}
    for i = 1, #raw_args do
        local a = raw_args[i]
        if type(a) == "cdata" or type(a) == "userdata" then
            safe_args[i] = safe_hex(a)
        else
            safe_args[i] = a
        end
    end
    local ok, res = pcall(string.format, fmt, unpack(safe_args))
    if ok then
        log("[FOX-LOCOMOTION] " .. res)
    else
        local parts = { "[FOX-LOCOMOTION]" }
        for i = 1, #safe_args do
            parts[#parts + 1] = tostring(safe_args[i])
        end
        log(table.concat(parts, " | "))
    end
end

local function float_to_bytes(v)
    if memory and memory.pack then
        return memory.pack("f", v)
    end
    if ffi then
        local f = ffi.new("float[1]", v)
        return ffi.string(f, 4)
    end
    -- Fallback IEEE-754 32-bit single precision packer
    if v == 0 then return "\x00\x00\x00\x00" end
    local sign = 0
    if v < 0 then sign = 1; v = -v end
    local mantissa, exponent = math.frexp(v)
    exponent = exponent + 126
    if exponent < 0 then return "\x00\x00\x00\x00" end
    mantissa = math.floor((mantissa * 2 - 1) * 8388608 + 0.5)
    local b0 = mantissa % 256
    local b1 = math.floor(mantissa / 256) % 256
    local b2 = (exponent % 2) * 128 + math.floor(mantissa / 65536)
    local b3 = sign * 128 + math.floor(exponent / 2)
    return string.char(b0, b1, b2, b3)
end

local function bytes_to_float(str)
    if not str or #str < 4 then return 0.0 end
    if memory and memory.unpack then
        return memory.unpack("f", str)
    end
    if ffi then
        local f = ffi.new("float[1]")
        ffi.copy(f, str, 4)
        return tonumber(f[0])
    end
    local b0, b1, b2, b3 = string.byte(str, 1, 4)
    local sign = (b3 >= 128) and -1 or 1
    local exponent = (b3 % 128) * 2 + math.floor(b2 / 128)
    local mantissa = (b2 % 128) * 65536 + b1 * 256 + b0
    if exponent == 0 then return 0.0 end
    return sign * (1 + mantissa / 8388608) * math.ldexp(1, exponent - 127)
end

local function tbl_to_bytes(tbl)
    local s = ""
    for i = 1, #tbl do
        s = s .. string.char(tbl[i])
    end
    return s
end

local function bytes_to_i32(str)
    if not str or #str < 4 then return nil end
    if memory and memory.unpack then
        local ok, v = pcall(memory.unpack, "i32", str)
        if ok and type(v) == "number" then return v end
    end
    if ffi then
        local p = ffi.new("int32_t[1]")
        ffi.copy(p, str, 4)
        return tonumber(p[0])
    end
    local b0, b1, b2, b3 = string.byte(str, 1, 4)
    local u = b0 + b1 * 256 + b2 * 65536 + b3 * 16777216
    if u >= 2147483648 then u = u - 4294967296 end
    return u
end

local function i32_to_bytes(v)
    if memory and memory.pack then
        local ok, s = pcall(memory.pack, "i32", v)
        if ok and s then return s end
    end
    if ffi then
        local p = ffi.new("int32_t[1]", v)
        return ffi.string(p, 4)
    end
    if v < 0 then v = v + 4294967296 end
    local b0 = v % 256
    local b1 = math.floor(v / 256) % 256
    local b2 = math.floor(v / 65536) % 256
    local b3 = math.floor(v / 16777216) % 256
    return string.char(b0, b1, b2, b3)
end

local function u64_to_bytes(v)
    if ffi ~= nil then
        local p = ffi.new("uint64_t[1]")
        p[0] = ffi.cast("uint64_t", v)
        return ffi.string(p, 8)
    end
    if memory and memory.pack then
        local ok, s = pcall(memory.pack, "u64", v)
        if ok and s then return s end
    end
    local n = tonumber(v) or 0
    local bytes = {}
    for i = 1, 8 do
        bytes[i] = string.char(n % 256)
        n = math.floor(n / 256)
    end
    return table.concat(bytes)
end

-- Cross-EXE RIP-relative code signatures for dynamic .rdata float resolution (handles 1.07.01, 1.07.02, FL27)
local FLOAT_CODE_SIGS = {
    T6a = { mode = "PRE",  hint = 0x424A75, ilen = 8, pre_len = 6, sig = "\x00\x0F\x29\x74\x24\x70\xF3\x0F\x10\x35" },
    T6b = { mode = "TAIL", hint = 0x4B1A0E, ilen = 8, op = "\xF3\x0F\x10\x25", sig = "\xF3\x0F\x10\x54\x24\x24\xF2\x0F" },
    T6c = { mode = "TAIL", hint = 0x5858EF, ilen = 9, op = "\xF3\x44\x0F\x10\x25", sig = "\xF3\x0F\x10\x40\x08\x0F\x5A\xC0" },
    T6  = { mode = "TAIL", hint = 0x50764D, ilen = 8, op = "\xF3\x0F\x10\x2D", sig = "\x0F\x28\xCC\xF3\x44\x0F\x10\x05" },
    T2a = { mode = "TAIL", hint = 0x6F7EF2, ilen = 8, op = "\xF3\x0F\x10\x35", sig = "\xE9\x9B\x00\x00\x00\x48\x8B\x06" },
    T2b = { mode = "TAIL", hint = 0x6F7E70, ilen = 8, op = "\xF3\x0F\x10\x35", sig = "\xE9\x1D\x01\x00\x00\x48\x8B\x06" },
    T2c = { mode = "TAIL", hint = 0x6F7F6A, ilen = 8, op = "\xF3\x0F\x10\x35", sig = "\xEB\x26\x48\x8B\x06\x48\x8B\xCE" },
    T2d = { mode = "TAIL", hint = 0x6F7F92, ilen = 8, op = "\xF3\x0F\x10\x35", sig = "\xF3\x0F\x10\xBD\x24\x0B\x00\x00" },
    T2  = { mode = "TAIL", hint = 0x6F7FB5, ilen = 8, op = "\xF3\x0F\x10\x0D", sig = "\xF3\x0F\x5E\xC8\xF3\x0F\x5D\xF1" },
    T4a = { mode = "TAIL", hint = 0x4F1450, ilen = 8, op = "\xF3\x0F\x59\x05", sig = "\x33\xD2\x48\x8B\xCE\xF3\x41\x0F" },
    T4  = { mode = "TAIL", hint = 0x4617C0, ilen = 8, op = "\xF3\x0F\x59\x05", sig = "\x45\x0F\x57\xDB\xF3\x0F\x10\x35" },
    T4b = { mode = "TAIL", hint = 0x6889EA, ilen = 8, op = "\xF3\x0F\x59\x05", sig = "\xF3\x0F\x5D\xC7\x0F\x28\xF8\xB9" },
    T4c = { mode = "TAIL", hint = 0x1BC29F, ilen = 8, op = "\xF3\x0F\x59\x05", sig = "\x0F\x28\xD7\xF3\x0F\x59\x15" },
    T5a = { mode = "PRE",  hint = 0x7C35DF, ilen = 9, pre_len = 6, sig = "\x8B\xB5\xD0\x00\x00\x00\xF3\x44\x0F\x10\x05" },
    T5b = { mode = "PRE",  hint = 0x7A4D04, ilen = 9, pre_len = 6, sig = "\xEC\xF3\x45\x0F\x5C\xEE\xF3\x44\x0F\x5E\x2D" },
    T5  = { mode = "TAIL", hint = 0x7B09EA, ilen = 8, op = "\xF3\x0F\x10\x35", sig = "\xE9\xB3\x01\x00\x00\x48\x8B\x07" },
    T5c = { mode = "PRE",  hint = 0x7A6D60, ilen = 9, pre_len = 6, sig = "\x24\x50\x01\x00\x00\x00\xF3\x44\x0F\x10\x0D" },
    T5d = { mode = "TAIL", hint = 0x7A459D, ilen = 9, op = "\xF3\x44\x0F\x10\x3D", sig = "\x44\x0F\x28\xE0\x76\x3A\x48\x8D" },
    T3a = { mode = "TAIL", hint = 0x58B194, ilen = 8, op = "\xF3\x0F\x59\x05", sig = "\x8B\x4D\x98\xF3\x41\x0F\x58\xC4" },
    T3  = { mode = "TAIL", hint = 0x71951C, ilen = 7, op = "\x0F\x2F\x05", sig = "\x76\x38\x49\x8B\x06\x49\x8B\xCE" },
    T1  = { mode = "TAIL", hint = 0x86BDCB, ilen = 8, op = "\xF3\x0F\x10\x05", sig = "\xF3\x44\x0F\x10\x44\x24\x40\xF3\x0F\x58\xF8\xE9" },
    T1a = { mode = "TAIL", hint = 0x6CC963, ilen = 8, op = "\xF3\x0F\x10\x35", sig = "\xFF\x50\x08\x83\xF8\x15\x0F\x87" },
    T1b = { mode = "TAIL", hint = 0x53A901, ilen = 9, op = "\xF3\x44\x0F\x10\x05", sig = "\x44\x8B\xA8\x0C\x89\x00\x00\x6B" },
    P1  = { mode = "PRE",  hint = 0x7E7F56, ilen = 8, pre_len = 5, sig = "\xBB\xA6\x00\x00\x00\xF3\x0F\x10\x35" },
    P2  = { mode = "TAIL", hint = 0x4752A4, ilen = 8, op = "\xF3\x0F\x5C\x1D", sig = "\xF3\x41\x0F\x10\x7F\x04\x0F\x28" },
}

local function is_valid_mem(addr, span)
    local n = to_num(addr)
    if not n or n < 0x10000 or n > 0x7FFFFFFFFFFF then
        return false
    end
    span = span or 4
    if ffi == nil or not vquery_fn then
        return true
    end
    local ok_mbi, mbi = pcall(ffi.new, "MEMORY_BASIC_INFORMATION")
    if not ok_mbi or not mbi then return true end
    local sz_mbi = ffi.sizeof("MEMORY_BASIC_INFORMATION")
    local cur = n
    local rem = span
    while rem > 0 do
        local ok_vq, ret = pcall(vquery_fn, ffi.cast("void*", ffi.cast("uint64_t", cur)), mbi, sz_mbi)
        if not ok_vq then return true end
        if ret == 0 then return false end
        if tonumber(mbi.State) ~= 0x1000 then return false end -- MEM_COMMIT
        local prot = tonumber(mbi.Protect) or 0
        if prot == 0 or (prot % 256) == 0x01 or (math.floor(prot / 0x100) % 2) == 1 then
            return false
        end
        local reg_end = to_num(mbi.BaseAddress) + tonumber(mbi.RegionSize)
        if not reg_end or reg_end <= cur then return false end
        local step = reg_end - cur
        cur = reg_end
        rem = rem - step
    end
    return true
end

local function safe_mem_read(addr, len)
    if not is_valid_mem(addr, len) then return nil end
    return memory.read(addr, len)
end

local function safe_mem_search(pat, lo, hi)
    if not (memory and memory.search) then return nil end
    local nlo, nhi = to_num(lo), to_num(hi)
    if not nlo or not nhi or nhi <= nlo then return nil end
    if nlo < 0x10000 or nhi > 0x7FFFFFFFFFFF then return nil end
    if ffi ~= nil and vquery_fn then
        local ok_mbi, mbi = pcall(ffi.new, "MEMORY_BASIC_INFORMATION")
        if ok_mbi and mbi then
            local sz_mbi = ffi.sizeof("MEMORY_BASIC_INFORMATION")
            local cur = nlo
            local vq_failed = false
            while cur < nhi do
                local ok_vq, ret = pcall(vquery_fn, ffi.cast("void*", ffi.cast("uint64_t", cur)), mbi, sz_mbi)
                if not ok_vq then
                    vq_failed = true
                    break
                end
                if ret == 0 then
                    cur = cur + 0x10000
                else
                    local reg_end = to_num(mbi.BaseAddress) + tonumber(mbi.RegionSize)
                    if not reg_end or reg_end <= cur then
                        vq_failed = true
                        break
                    end
                    local seg_hi = math.min(nhi, reg_end)
                    local prot = tonumber(mbi.Protect) or 0
                    local readable = (tonumber(mbi.State) == 0x1000) and prot ~= 0
                        and (prot % 256) ~= 0x01 and (math.floor(prot / 0x100) % 2) == 0
                    if readable and (seg_hi - cur) >= #pat then
                        local ok_s, res = pcall(memory.search, pat, cur, seg_hi)
                        if ok_s and res then return res end
                    end
                    cur = seg_hi
                end
            end
            if not vq_failed then
                return nil
            end
        end
    end
    local ok_s, res = pcall(memory.search, pat, nlo, nhi)
    return ok_s and res or nil
end

local function resolve_float_via_code_sig(base, id)
    if not memory or not memory.search then return nil end
    local s = FLOAT_CODE_SIGS[id]
    if not s then return nil end
    local lo = base + math.max(0x1000, s.hint - 0x80000)
    local hi = base + s.hint + 0x80000
    local pos = lo
    for _ = 1, 16 do
        local f = to_num(safe_mem_search(s.sig, pos, hi))
        if not f then break end
        local insn_addr = nil
        if s.mode == "PRE" then
            insn_addr = f + s.pre_len
        else
            local cand_insn = f - s.ilen
            local op_bytes = safe_mem_read(cand_insn, #s.op)
            if op_bytes == s.op then
                insn_addr = cand_insn
            end
        end
        if insn_addr then
            local disp = bytes_to_i32(safe_mem_read(insn_addr + s.ilen - 4, 4))
            if disp then
                return insn_addr + s.ilen + disp
            end
        end
        pos = f + 1
    end
    return nil
end

local function get_image_end_offset(target_base)
    local b = to_num(target_base)
    if b and is_valid_mem(b, 0x200) then
        local hdr = safe_mem_read(b, 0x200)
        if hdr and #hdr >= 0x40 and hdr:sub(1, 2) == "MZ" then
            local e_lfanew = bytes_to_i32(hdr:sub(0x3D, 0x40))
            if e_lfanew and e_lfanew > 0x40 and e_lfanew + 0x54 < #hdr then
                local soi = bytes_to_i32(hdr:sub(e_lfanew + 0x51, e_lfanew + 0x54))
                if soi and soi >= 0x1000000 and soi <= 0x40000000 then
                    return soi
                end
            end
        end
    end
    return 0x1C000000 -- 448MB safe fallback (past PES2021 429MB & FL27 443MB images)
end

-- ==============================================================================
-- 7. ENVIRONMENT RESOLUTION & DYNAMIC ADDRESS SETUP
-- ==============================================================================
local function alloc_near_2gb(target_base, sz)
    if not (ffi and valloc_fn) then return nil end
    local GRAN = 0x10000
    local tb = to_num(target_base)
    if not tb or tb <= 0 then return nil end
    local b = tb - (tb % GRAN)
    local img_end = get_image_end_offset(tb)
    local img_end_aligned = img_end + (GRAN - (img_end % GRAN)) % GRAN

    local function try_alloc_at(a)
        if a <= 0x10000 or math.abs(a - tb) >= 0x70000000 then return nil end
        local ok_a, ptr = pcall(function()
            return valloc_fn(ffi.cast("void*", ffi.cast("uint64_t", a)), sz, 0x3000, 0x40)
        end)
        local num = ok_a and to_num(ptr) or 0
        if num and num ~= 0 and math.abs(num - tb) < 0x70000000 then
            return num
        end
        return nil
    end

    -- 1. Probe just below image base in 64KB steps (-64KB .. -32MB), then 1MB steps down to -1.75GB
    for i = 1, 512 do
        local res = try_alloc_at(b - (i * GRAN))
        if res then return res end
    end
    for mb = 32, 1750, 2 do
        local res = try_alloc_at(b - (mb * 0x100000))
        if res then return res end
    end

    -- 2. Probe above actual PE SizeOfImage (never inside Steam's 429MB or FL27's 443MB image)
    local hi_start = b + img_end_aligned + 0x100000
    for i = 0, 511 do
        local res = try_alloc_at(hi_start + (i * GRAN))
        if res then return res end
    end
    for mb = math.ceil((img_end_aligned + 0x2100000) / 0x100000), 1750, 2 do
        local res = try_alloc_at(b + (mb * 0x100000))
        if res then return res end
    end
    return nil
end

local near_hook_page = nil
local function get_near_hook_slot(target_addr, slot_off)
    local b = get_base()
    if not near_hook_page or near_hook_page == 0 then
        near_hook_page = alloc_near_2gb(b, 4096)
    end
    if near_hook_page and math.abs(near_hook_page + (slot_off or 0) - target_addr) < 0x70000000 then
        return near_hook_page + (slot_off or 0), true
    end
    return nil, false
end

local function is_valid_hook_bytes(cur, orig_str)
    if not cur or #cur ~= #orig_str then return false, false end
    if cur == orig_str then return true, false end
    if #orig_str >= 5 and cur:sub(1, 1) == "\xE9" and cur:sub(6) == string.rep("\x90", #orig_str - 5) then
        return true, true
    end
    if #orig_str >= 14 and cur:sub(1, 2) == "\xFF\x25" and cur:sub(3, 6) == "\x00\x00\x00\x00" and cur:sub(15) == string.rep("\x90", #orig_str - 14) then
        return true, true
    end
    return false, false
end

local function setup_addresses(ctx)
    local base = get_base()
    local exp_orig  = "\x0F\x2F\x77\x04\x77\x69"
    local exp_pat1  = "\xB0\x01\xC3\x90\x90\x90"
    local exp_pat2  = "\x0F\x2F\x77\x04\xEB\x69"

    local exe_hint = ""
    if ctx and ctx.exe_name then
        exe_hint = string.lower(ctx.exe_name)
    elseif sider and sider.exe_name then
        exe_hint = string.lower(sider.exe_name)
    end

    -- Distinguish Steam 1.07.01/02 from CPY 1.01.00 & Football Life
    local fl_cur = safe_mem_read(base + 0x84F780, 6)
    local fl_tbl = safe_mem_read(base + 0x2645A40, 4)
    local is_cpy_fl = (fl_cur == exp_orig or fl_cur == exp_pat1 or fl_cur == exp_pat2 or fl_tbl == "\x01\x00\x00\x00")

    local st_cur1 = safe_mem_read(base + 0x84F990, 6)
    local st_cur2 = safe_mem_read(base + 0x84F980, 6)
    local st_tbl  = safe_mem_read(base + 0x264AB10, 4)
    local is_steam = (st_cur1 == exp_orig or st_cur1 == exp_pat1 or st_cur1 == exp_pat2
                   or st_cur2 == exp_orig or st_cur2 == exp_pat1 or st_cur2 == exp_pat2
                   or st_tbl == "\x01\x00\x00\x00")

    if is_steam then
        active_env = "steam"
    elseif is_cpy_fl or string.find(exe_hint, "fl_20") or string.find(exe_hint, "start") then
        active_env = "fl26"
    elseif string.find(exe_hint, "pes2021") then
        local st_depth = safe_mem_read(base + 0x5FAA23, 5)
        local fl_depth = safe_mem_read(base + 0x5FA5E3, 5)
        if st_depth == "\xE8\xB8\x5C\x46\x00" or (st_depth and st_depth:sub(1,1) == "\xB8") then
            active_env = "steam"
        elseif fl_depth == "\xE8\x58\x5D\x46\x00" or (fl_depth and fl_depth:sub(1,1) == "\xB8") then
            active_env = "fl26"
        else
            active_env = "steam"
        end
    else
        active_env = "steam"
    end

    local cfg_env = ENV_RVAS[active_env] or ENV_RVAS.steam
    detected_exe = cfg_env.name
    logf("Target Executable Detected: %s (Base: %s)", detected_exe, safe_hex(base))

    -- Dynamic scan for Iniesta micro-movement hook
    local ini_sig  = "\x0F\x2F\x77\x04\x77\x69\x32\xC0\xEB\x67"
    local ini_pat  = "\x0F\x2F\x77\x04\xEB\x69\x32\xC0\xEB\x67"
    local ini_pat2 = "\xB0\x01\xC3\x90\x90\x90\x90\x90\x90\x90"
    local ini_addr = nil
    local ini_cands = {
        base + (cfg_env and cfg_env.iniesta_rva or 0x84F980),
        base + 0x84F980,
        base + 0x84F990,
        base + 0x84F780
    }
    for _, a in ipairs(ini_cands) do
        local c = safe_mem_read(a, 10)
        if c == ini_sig or c == ini_pat or c == ini_pat2 then
            ini_addr = a
            break
        end
    end
    if not ini_addr and memory.search then
        ini_addr = safe_mem_search(ini_sig, base + 0x840000, base + 0x860000)
        if not ini_addr then
            ini_addr = safe_mem_search(ini_pat, base + 0x840000, base + 0x860000)
        end
        if not ini_addr then
            ini_addr = safe_mem_search(ini_pat2, base + 0x840000, base + 0x860000)
        end
    end
    CODE_PATCHES.iniesta_micro.addr = ini_addr or (base + cfg_env.iniesta_rva)

    -- Dynamic scan for Pass Unclamp (PassTargetSelector)
    local pass_sig_orig = "\x83\xF8\x05\x7C\xC5"
    local pass_sig_pat  = "\x83\xF8\x05\xEB\xC5"
    local pass_addr = nil
    local pass_cands = {
        base + (cfg_env and cfg_env.pass_rva or 0x4F7E65),
        base + 0x4F7E65,
        base + 0x4F7C15
    }
    for _, a in ipairs(pass_cands) do
        local c = safe_mem_read(a, 2)
        if c == "\x7C\xC5" or c == "\xEB\xC5" then
            pass_addr = a
            break
        end
    end
    if not pass_addr and memory.search then
        local found = safe_mem_search(pass_sig_orig, base + 0x4F0000, base + 0x510000)
        if not found then
            found = safe_mem_search(pass_sig_pat, base + 0x4F0000, base + 0x510000)
        end
        if found then
            pass_addr = found + 3
        end
    end
    CODE_PATCHES.pass_unclamp.addr = pass_addr or (base + cfg_env.pass_rva)

    -- Setup Disciplined AI Tackling (125 deg cone + preserved Check 1/2 guards, with AOB fallback for 1.07.02)
    local tac_ang_addr = cfg_env.tackle_angle and (base + cfg_env.tackle_angle.rva) or nil
    if cfg_env.tackle_angle then
        CODE_PATCHES.cpu_tackles.targets[1].addr  = tac_ang_addr
        CODE_PATCHES.cpu_tackles.targets[1].orig  = cfg_env.tackle_angle.orig
        CODE_PATCHES.cpu_tackles.targets[1].patch = cfg_env.tackle_angle.patch
    end
    if cfg_env.tackle_rvas then
        CODE_PATCHES.cpu_tackles.targets[2].addr = base + cfg_env.tackle_rvas[1]
        CODE_PATCHES.cpu_tackles.targets[3].addr = base + cfg_env.tackle_rvas[2]
    end

    if tac_ang_addr and memory.search then
        local cur_tac = safe_mem_read(tac_ang_addr, 8)
        local exp_o = tbl_to_bytes(CODE_PATCHES.cpu_tackles.targets[1].orig)
        local exp_p = tbl_to_bytes(CODE_PATCHES.cpu_tackles.targets[1].patch)
        if cur_tac ~= exp_o and cur_tac ~= exp_p then
            local t_tail = "\x84\xC0\x74\x61\xF3\x41\x0F\x10\x4C\x24\x10\xF3"
            local tf = safe_mem_search(t_tail, base + 0x20E0000, base + 0x2160000)
            if tf then
                local new_ang = tf - 8
                local ins_prefix = safe_mem_read(new_ang, 4)
                if ins_prefix == "\xF3\x0F\x10\x1D" then
                    local disp100 = bytes_to_i32(safe_mem_read(new_ang + 4, 4))
                    local f100_addr = disp100 and (new_ang + 8 + disp100) or nil
                    local f100 = f100_addr and bytes_to_float(safe_mem_read(f100_addr, 4)) or 0
                    -- Locate 125.0f (\x00\x00\xFA\x42) in .rdata
                    local f125_addr = safe_mem_search("\x00\x00\xFA\x42", base + 0x2520000, base + 0x2700000)
                    if math.abs(f100 - 100.0) < 0.01 and f125_addr then
                        local d100_b = safe_mem_read(new_ang + 4, 4)
                        local d125_b = i32_to_bytes(tonumber(ffi and ffi.cast("int64_t", f125_addr - (new_ang + 8)) or (f125_addr - (new_ang + 8))))
                        CODE_PATCHES.cpu_tackles.targets[1].addr  = new_ang
                        CODE_PATCHES.cpu_tackles.targets[1].orig  = { 0xF3, 0x0F, 0x10, 0x1D, string.byte(d100_b, 1, 4) }
                        CODE_PATCHES.cpu_tackles.targets[1].patch = { 0xF3, 0x0F, 0x10, 0x1D, string.byte(d125_b, 1, 4) }
                        CODE_PATCHES.cpu_tackles.targets[2].addr  = tf + 2
                        CODE_PATCHES.cpu_tackles.targets[3].addr  = tf + 2 + 0x57
                        logf("Resolved AI Tackling hook dynamically via AOB at %s (125 deg -> %s)", safe_hex(new_ang), safe_hex(f125_addr))
                    end
                end
            end
        end
    end

    -- Dynamic scan for C2 Quintic Smootherstep Blend Hook (ParametricBlendWeights)
    local c2_pre_sig  = "\xF3\x44\x0F\x5C\xC8\xF3\x0F\x5C\xC8\xF3\x0F\x10\x05"
    local c2_tail_str = tbl_to_bytes(CODE_PATCHES.c2_quintic.orig)
    local function is_c2_site(cand_addr)
        if not cand_addr or cand_addr < base + 0x1000 then return false end
        local pre = safe_mem_read(cand_addr - 17, 13)
        if pre ~= c2_pre_sig then return false end
        local tail = safe_mem_read(cand_addr, 21)
        local ok_hook = is_valid_hook_bytes(tail, c2_tail_str)
        return ok_hook
    end

    local c2_addr = nil
    if cfg_env.c2_quintic_rva then
        local cand = base + cfg_env.c2_quintic_rva
        if is_c2_site(cand) then
            c2_addr = cand
        end
    end
    if not c2_addr and memory.search then
        local scan_ranges = {
            { base + 0x1A80000, base + 0x1BA0000 },
            { base + 0x1600000, base + 0x2400000 },
        }
        for _, r in ipairs(scan_ranges) do
            local cursor = r[1]
            while cursor and cursor < r[2] do
                local found = to_num(safe_mem_search(c2_pre_sig, cursor, r[2]))
                if not found then break end
                local cand = found + 17
                if is_c2_site(cand) then
                    c2_addr = cand
                    break
                end
                cursor = found + 1
            end
            if c2_addr then break end
        end
    end
    CODE_PATCHES.c2_quintic.addr = to_num(c2_addr) or 0
    if c2_addr and c2_addr ~= 0 then
        logf("Resolved C2 Quintic Smootherstep site at %s", safe_hex(c2_addr))
    else
        logf("WARNING: C2 Quintic Smootherstep site not found via AOB; hook will stay disabled for safety.")
    end

    -- Dynamic scan for PS2 PES5/6 Fast Anim Selection Hooks (A: PlayMotionBlend, B: SetParametricBlendMotion, C: MoveAnim 0.30s clamp)
    local p_a = CODE_PATCHES.ps2_anim_select.hook_a
    local p_b = CODE_PATCHES.ps2_anim_select.hook_b
    local p_c = CODE_PATCHES.ps2_anim_select.hook_c

    local a_orig_s = tbl_to_bytes(p_a.orig)
    local a_pre_s  = "\x44\x8B\xA4\x24\x10\x01\x00\x00\x4C\x8B\xE8"
    local function is_hook_a(addr)
        local cur = addr and safe_mem_read(addr, #p_a.orig) or nil
        return is_valid_hook_bytes(cur, a_orig_s)
    end
    local addr_a = cfg_env.ps2_hook_a_rva and (base + cfg_env.ps2_hook_a_rva) or nil
    if not is_hook_a(addr_a) then addr_a = nil end
    if not addr_a and memory.search then
        local f = to_num(safe_mem_search(a_pre_s, base + 0x6A0000, base + 0x760000))
        if f and is_hook_a(f + 11) then addr_a = f + 11 end
    end
    p_a.addr = to_num(addr_a) or 0
    if p_a.addr ~= 0 then
        local fn_entry = p_a.addr - 0x63
        local function is_call_to_entry(delta)
            if not delta then return false end
            local call_site = p_a.addr - delta - 5
            local bytes = safe_mem_read(call_site, 5)
            if not bytes or #bytes < 5 or bytes:sub(1, 1) ~= "\xE8" then return false end
            local disp = bytes_to_i32(bytes:sub(2, 5))
            return disp and ((call_site + 5 + disp) == fn_entry)
        end
        if is_call_to_entry(cfg_env.ps2_ret1_delta) and is_call_to_entry(cfg_env.ps2_ret2_delta) then
            p_a.ret1_delta = cfg_env.ps2_ret1_delta
            p_a.ret2_delta = cfg_env.ps2_ret2_delta
        elseif is_call_to_entry(0x38642) and is_call_to_entry(0x3BCF5) then
            p_a.ret1_delta = 0x38642
            p_a.ret2_delta = 0x3BCF5
        elseif is_call_to_entry(0x38692) and is_call_to_entry(0x3BD45) then
            p_a.ret1_delta = 0x38692
            p_a.ret2_delta = 0x3BD45
        elseif memory.search then
            local scan_lo, scan_hi = p_a.addr - 0x50000, p_a.addr - 0x20000
            local found_deltas = {}
            local pos = scan_lo
            for _ = 1, 8192 do
                local f = to_num(safe_mem_search("\xE8", pos, scan_hi))
                if not f then break end
                local d = bytes_to_i32(safe_mem_read(f + 1, 4))
                if d and (f + 5 + d) == fn_entry then
                    found_deltas[#found_deltas + 1] = p_a.addr - (f + 5)
                    if #found_deltas >= 2 then break end
                end
                pos = f + 1
            end
            if #found_deltas >= 2 then
                p_a.ret1_delta = found_deltas[1]
                p_a.ret2_delta = found_deltas[2]
            end
        end
    end

    local b_orig_s = tbl_to_bytes(p_b.orig)
    local b_pre_s  = "\x4C\x8B\x6D\x60"
    local function is_hook_b(addr)
        local cur = addr and safe_mem_read(addr, #p_b.orig) or nil
        return is_valid_hook_bytes(cur, b_orig_s)
    end
    local addr_b = cfg_env.ps2_hook_b_rva and (base + cfg_env.ps2_hook_b_rva) or nil
    if not is_hook_b(addr_b) then addr_b = nil end
    if not addr_b and memory.search then
        local pos, hi = base + 0x6A0000, base + 0x760000
        for _ = 1, 16 do
            local f = to_num(safe_mem_search(b_pre_s, pos, hi))
            if not f then break end
            if is_hook_b(f + 4) then addr_b = f + 4; break end
            pos = f + 1
        end
    end
    p_b.addr = addr_b or 0

    local function is_hook_c(addr)
        local cur = addr and safe_mem_read(addr, 2) or nil
        if cur ~= "\x74\x17" and cur ~= "\xEB\x17" then return false end
        local tail = safe_mem_read(addr - 2, 6)
        return tail == "\x84\xC0\x74\x17\xF3\x0F" or tail == "\x84\xC0\xEB\x17\xF3\x0F"
    end
    local addr_c = cfg_env.ps2_hook_c_rva and (base + cfg_env.ps2_hook_c_rva) or nil
    if not is_hook_c(addr_c) then addr_c = nil end
    if not addr_c and memory.search then
        for _, sig in ipairs({ "\x84\xC0\x74\x17\xF3\x0F\x10\x05", "\x84\xC0\xEB\x17\xF3\x0F\x10\x05" }) do
            local f = to_num(safe_mem_search(sig, base + 0x680000, base + 0x720000))
            if f and is_hook_c(f + 2) then addr_c = f + 2; break end
        end
    end
    p_c.addr = addr_c or 0
    if p_a.addr ~= 0 and p_b.addr ~= 0 and p_c.addr ~= 0 then
        logf("Resolved PS2 Anim Select hooks: A=%s B=%s C=%s", safe_hex(p_a.addr), safe_hex(p_b.addr), safe_hex(p_c.addr))
    else
        logf("WARNING: Partial/missing PS2 Anim Select sites (A=%s B=%s C=%s)", safe_hex(p_a.addr), safe_hex(p_b.addr), safe_hex(p_c.addr))
    end

    -- Decouple Touch, Turning, StepDist & PlayAnim Gates into a dedicated near-image 2GB float block
    -- for BOTH FL_2027.exe and Steam PES2021.exe so UI/camera/stat/timing sites sharing .rdata floats stay 100% intact.
    local DECOUPLED_SITES_BY_ENV = {
        fl26 = {
            -- Subsystem 5 Touch/Force-Blend Split:
            { 0x73B217, 0x25AB4A8, 0x00 }, { 0x73EA6C, 0x25AB4A8, 0x00 }, { 0x73EAA7, 0x25AB4A8, 0x00 },
            { 0x843E39, 0x25AB4A8, 0x00 }, { 0x844255, 0x25AB4A8, 0x00 }, { 0x86BBE7, 0x25AB4A8, 0x00 },
            { 0x86BC67, 0x25AB4A8, 0x00 }, { 0x86BE39, 0x25AB4A8, 0x00 }, { 0x8C2A5E, 0x25AB4A8, 0x00 },
            { 0x8C2F0B, 0x25AB4A8, 0x00 }, { 0x8C30A4, 0x25AB4A8, 0x00 }, { 0x8C384F, 0x25AB4A8, 0x00 },
            { 0x8C40FC, 0x25AB4A8, 0x00 }, { 0x8C41D9, 0x25AB4A8, 0x00 }, { 0x8C41E3, 0x25AB4A8, 0x00 },
            { 0x92DCE0, 0x25AB4A8, 0x00 },
            -- Role A: Candidate Touch Blend Threshold (T3_blend = cave+0x04)
            { 0x8C32C9, 0x25AB4AC, 0x04 }, { 0x8C386F, 0x25AB4AC, 0x04 },
            { 0x8C3ABD, 0x25AB4AC, 0x04 }, { 0x8C3D8F, 0x25AB4AC, 0x04 }, { 0x8C40DE, 0x25AB4AC, 0x04 },
            -- Role A1b: Blend Weight Subtraction Threshold (T3_blend_diff = cave+0x40 @ 0x843E03)
            { 0x843E03, 0x25AB4AC, 0x40, 0x04 },
            -- Role A2: Forward/Lateral Touch Velocity Clamp Window (T3_clamp = cave+0x38 @ 0x8C4BA5)
            { 0x8C4BA9, 0x25AB4AC, 0x38, 0x04 },
            -- Role B1: Positive Heavy-Push Flag (T3_dribble_guard_pos = cave+0x18: > guard => enable/dl=1)
            { 0x71934F, 0x25AB4AC, 0x18, 0x04 },
            { 0x72E67B, 0x25AB4AC, 0x18, 0x04 }, { 0x8BE155, 0x25AB4AC, 0x18, 0x04 },
            -- Role B1a: Fast Close-Control Return-1 Allow Flag (T3_allow_ret1 = cave+0x48 @ 0x7297F1: ja => mov al, 1)
            { 0x7297F1, 0x25AB4AC, 0x48, 0x18 },
            -- Role B1b: Inverted Close-Control Abort Guard (T3_dribble_guard_abort = cave+0x3C: ja => xor al, al)
            { 0x72DD0C, 0x25AB4AC, 0x3C, 0x18 }, { 0x72DF29, 0x25AB4AC, 0x3C, 0x18 },
            -- Role B2: Queued Touch 1000.0f Candidate Lockout Guard (T3_abort_guard = cave+0x1C @ 0x8C40CC: > guard => xmm8=1000.0f)
            { 0x8C40CC, 0x25AB4AC, 0x1C, 0x18 },
            -- Chase Speed Solver (T3_chase, T1, T1a, T1b)
            { 0x86BF5E, 0x25AB4AC, 0x14 },
            { 0x86BBCF, 0x26082D8, 0x08 }, { 0x86BD58, 0x26082D8, 0x08 }, { 0x86BDAE, 0x26082D8, 0x08 },
            { 0x86BDD2, 0x26082D8, 0x08 },
            { 0x86BC02, 0x25DDF7C, 0x0C },
            { 0x86BC1E, 0x25C6B00, 0x10 },
            -- Subsystem 2 ActionDribble Turning Curve
            { 0x6F7D26, 0x25E4A1C, 0x20 }, { 0x6F7CA4, 0x25E4A24, 0x24 }, { 0x6F7D94, 0x25E4A24, 0x24 },
            { 0x6F7D9E, 0x25E4A30, 0x28 }, { 0x6F7DC6, 0x25E4A34, 0x2C }, { 0x6F7DE9, 0x25E4A38, 0x30 },
            -- Subsystem 3 PlayAnim Stick Blend Window ONLY
            { 0x79399B, 0x259D5CC, 0x34 },
            -- Subsystem 4 Close-Ball Step Distance Check ONLY
            { 0x800D5D, 0x25EB840, 0x4C }, { 0x800D8D, 0x25EB840, 0x4C },
            -- Subsystem 6 PlayAnim Rate (InplayDemoFatigueInjury @ 0x7E7DEA)
            { 0x7E7DEA, 0x25ECC20, 0x44 },
            -- Verified missing sibling branches (FL27 audit 2026-12-19):
            { 0x6F7D7C, 0x25CCA20, 0x50 }, -- AnimePlayer 0.225 fallback A
            { 0x6F7DBC, 0x25CCA20, 0x50 }, -- AnimePlayer 0.225 fallback B
            { 0x800D7D, 0x2590D98, 0x54 }, -- AnimeDataDriven >=120deg 0.300 threshold
            { 0x86BC52, 0x25E4A30, 0x58 }, -- 0x86B690 T1b sibling 0.375
        },
        steam = {
            -- Subsystem 5 Touch/Force-Blend Split:
            { 0x73B517, 0x25B0578, 0x00 }, { 0x73ED6C, 0x25B0578, 0x00 }, { 0x73EDA7, 0x25B0578, 0x00 },
            { 0x844049, 0x25B0578, 0x00 }, { 0x844465, 0x25B0578, 0x00 }, { 0x86BDE7, 0x25B0578, 0x00 },
            { 0x86BE67, 0x25B0578, 0x00 }, { 0x86C039, 0x25B0578, 0x00 }, { 0x8C2CEE, 0x25B0578, 0x00 },
            { 0x8C319B, 0x25B0578, 0x00 }, { 0x8C3334, 0x25B0578, 0x00 }, { 0x8C3ADF, 0x25B0578, 0x00 },
            { 0x8C438C, 0x25B0578, 0x00 }, { 0x8C4469, 0x25B0578, 0x00 }, { 0x8C4473, 0x25B0578, 0x00 },
            { 0x92DE00, 0x25B0578, 0x00 },
            -- Role A: Candidate Touch Blend Threshold (T3_blend = cave+0x04)
            { 0x8C3559, 0x25B057C, 0x04 }, { 0x8C3AFF, 0x25B057C, 0x04 },
            { 0x8C3D4D, 0x25B057C, 0x04 }, { 0x8C401F, 0x25B057C, 0x04 }, { 0x8C436E, 0x25B057C, 0x04 },
            -- Role A1b: Blend Weight Subtraction Threshold (T3_blend_diff = cave+0x40 @ 0x844013)
            { 0x844013, 0x25B057C, 0x40, 0x04 },
            -- Role A2: Forward/Lateral Touch Velocity Clamp Window (T3_clamp = cave+0x38 @ 0x8C4E39)
            { 0x8C4E39, 0x25B057C, 0x38, 0x04 },
            -- Role B1: Positive Heavy-Push Flag (T3_dribble_guard_pos = cave+0x18)
            { 0x71951F, 0x25B057C, 0x18, 0x04 },
            { 0x72E83B, 0x25B057C, 0x18, 0x04 }, { 0x8BE3E5, 0x25B057C, 0x18, 0x04 },
            -- Role B1a: Fast Close-Control Return-1 Allow Flag (T3_allow_ret1 = cave+0x48 @ 0x7299C1)
            { 0x7299C1, 0x25B057C, 0x48, 0x18 },
            -- Role B1b: Inverted Close-Control Abort Guard (T3_dribble_guard_abort = cave+0x3C)
            { 0x72DECC, 0x25B057C, 0x3C, 0x18 }, { 0x72E0E9, 0x25B057C, 0x3C, 0x18 },
            -- Role B2: Queued Touch 1000.0f Candidate Lockout Guard (T3_abort_guard = cave+0x1C @ 0x8C435C)
            { 0x8C435C, 0x25B057C, 0x1C, 0x18 },
            -- Chase Speed Solver (T3_chase, T1, T1a, T1b)
            { 0x86C15E, 0x25B057C, 0x14 },
            { 0x86BDCF, 0x260D3B8, 0x08 }, { 0x86BF58, 0x260D3B8, 0x08 }, { 0x86BFAE, 0x260D3B8, 0x08 },
            { 0x86BFD2, 0x260D3B8, 0x08 },
            { 0x86BE02, 0x25E303C, 0x0C },
            { 0x86BE1E, 0x25CBBB0, 0x10 },
            -- Subsystem 2 ActionDribble Turning Curve
            { 0x6F7EF6, 0x25E9ADC, 0x20 }, { 0x6F7E74, 0x25E9AE4, 0x24 }, { 0x6F7F64, 0x25E9AE4, 0x24 },
            { 0x6F7F6E, 0x25E9AF0, 0x28 }, { 0x6F7F96, 0x25E9AF4, 0x2C }, { 0x6F7FB9, 0x25E9AF8, 0x30 },
            -- Subsystem 3 PlayAnim Stick Blend Window ONLY
            { 0x793ADB, 0x25A26AC, 0x34 },
            -- Subsystem 4 Close-Ball Step Distance Check ONLY
            { 0x800F6D, 0x25F0910, 0x4C }, { 0x800F9D, 0x25F0910, 0x4C },
            -- Subsystem 6 PlayAnim Rate (0xA6 @ 0x7E7F5A)
            { 0x7E7F5A, 0x25F1CF0, 0x44 },
        },
    }
    local touch_cave_addr = nil
    local decoupled_all_ok = false
    local img_end_off = get_image_end_offset(base)
    local active_sites = DECOUPLED_SITES_BY_ENV[active_env]
    if active_sites then
        local probe_rva = cfg_env.probe_rva or active_sites[6][1]
        local t3a_orig_rva = cfg_env.t_rvas and cfg_env.t_rvas.T3a or active_sites[6][2]
        local existing_probe = safe_mem_read(base + probe_rva, 4)
        local exp_disp = bytes_to_i32(existing_probe)
        local exp_target = exp_disp and (base + probe_rva + 4 + exp_disp) or 0
        local is_outside_image = (exp_target > 0x10000) and (exp_target < base or exp_target >= base + img_end_off)
        if is_outside_image and exp_target ~= (base + t3a_orig_rva) and math.abs(exp_target - base) < 0x70000000 and is_valid_mem(exp_target, 0x60) then
            local probe_v = bytes_to_float(safe_mem_read(exp_target, 4))
            if probe_v and probe_v >= 0.14 and probe_v <= 0.30 then
                touch_cave_addr = exp_target
            end
        end
        if not touch_cave_addr then
            touch_cave_addr = alloc_near_2gb(base, 4096)
        end
        if touch_cave_addr then
            -- Verify ALL decoupled sites before mutating ANY of them (protects Steam 1.07.01 / mismatched EXEs)
            local valid_sites = 0
            for _, ds in ipairs(active_sites) do
                local d_addr = base + ds[1]
                local next_va = d_addr + 4
                local slot_va = touch_cave_addr + ds[3]
                local cur_d = bytes_to_i32(safe_mem_read(d_addr, 4))
                local cur_t = cur_d and (next_va + cur_d) or 0
                if cur_t == slot_va or cur_t == (base + ds[2]) or (ds[4] and cur_t == (touch_cave_addr + ds[4])) then
                    valid_sites = valid_sites + 1
                end
            end

            if valid_sites == #active_sites then
                local slot_defaults = {
                    [0x00] = 0.230000, [0x04] = 0.460000, [0x08] = 0.470000, [0x0C] = 0.930000,
                    [0x10] = 0.380000, [0x14] = 0.460000, [0x18] = 0.460000, [0x1C] = 0.460000,
                    [0x20] = 0.195000, [0x24] = 0.275000, [0x28] = 0.375000, [0x2C] = 0.405000, [0x30] = 0.480000,
                    [0x34] = 0.420000, [0x38] = 0.460000, [0x3C] = 0.460000, [0x40] = 0.460000, [0x44] = 0.670000,
                    [0x48] = 0.460000, [0x4C] = 0.425000,
                    [0x50] = 0.225000, [0x54] = 0.300000, [0x58] = 0.375000,
                }
                for s_off, s_def in pairs(slot_defaults) do
                    local cur_v = bytes_to_float(safe_mem_read(touch_cave_addr + s_off, 4))
                    if not cur_v or cur_v == 0.0 or cur_v ~= cur_v then
                        memory.write(touch_cave_addr + s_off, float_to_bytes(s_def))
                    end
                end
                _G.FOX_LOCOMOTION_TOUCH_CAVE = touch_cave_addr
                local decoupled_ok = 0
                for _, ds in ipairs(active_sites) do
                    local d_addr = base + ds[1]
                    local next_va = d_addr + 4
                    local slot_va = touch_cave_addr + ds[3]
                    local cur_d = bytes_to_i32(safe_mem_read(d_addr, 4))
                    local cur_t = cur_d and (next_va + cur_d) or 0
                    if cur_t == slot_va then
                        decoupled_ok = decoupled_ok + 1
                    elseif cur_t == (base + ds[2]) or (ds[4] and cur_t == (touch_cave_addr + ds[4])) then
                        local rel = to_num(slot_va - next_va)
                        if rel and math.abs(rel) < 0x7FFF0000 then
                            memory.write(d_addr, i32_to_bytes(rel))
                            decoupled_ok = decoupled_ok + 1
                        end
                    end
                end
                decoupled_all_ok = (decoupled_ok == #active_sites)
                logf("Decoupled Touch + Turning + PlayAnim + StepDist Block ready at %s (%d/%d sites isolated from shared .rdata pools)",
                    safe_hex(touch_cave_addr), decoupled_ok, #active_sites)
            else
                logf("SAFETY GUARD: Decoupled sites verified %d/%d on %s; keeping shared .rdata pools untouched for crash safety.",
                    valid_sites, #active_sites, detected_exe)
                touch_cave_addr = nil
                _G.FOX_LOCOMOTION_TOUCH_CAVE = nil
            end
            -- Preserve shared .rdata floats as clean vanilla if touched previously in this process
            if decoupled_all_ok and cfg_env.t_rvas then
                local shared_van = {
                    T3a = 0.230000, T3 = 0.460000, T1a = 0.930000, T1b = 0.380000,
                    T2a = 0.195000, T2b = 0.275000, T2c = 0.375000, T2d = 0.405000, T2 = 0.480000,
                    T4 = 0.420000, T5 = 0.425000, P1 = 0.670000,
                }
                for key, van in pairs(shared_van) do
                    local rva = cfg_env.t_rvas[key]
                    if rva then
                        local cur_s = bytes_to_float(safe_mem_read(base + rva, 4))
                        if cur_s and math.abs(cur_s - van) > 0.002 then
                            memory.write(base + rva, float_to_bytes(van))
                        end
                    end
                end
            end
        end
    end

    local TOUCH_CAVE_SLOTS = {
        T3a = 0x00, T3 = 0x04, T1 = 0x08, T1a = 0x0C, T1b = 0x10,
        T2a = 0x20, T2b = 0x24, T2c = 0x28, T2d = 0x2C, T2 = 0x30,
        T4  = 0x34, P1 = 0x44, T5 = 0x4C,
    }

    _G.FOX_LOCOMOTION_DECOUPLED_OK = decoupled_all_ok
    if not decoupled_all_ok then
        if not (ffi and valloc_fn) then
            logf("NOTICE: LuaJIT FFI / VirtualAlloc unavailable (set luajit.ext.enabled = 1 in sider.ini for isolated caves + C2/PS2 hooks). Falling back to Steam/FL27-safe direct gates.")
        else
            logf("NOTICE: Running Steam 1.07.01 / AOB fallback mode for shared float gates (C2/PS2 hooks remain active if AOB-resolved).")
        end
    end

    -- Assign and verify float targets (use isolated caves when decoupled, otherwise U19-safe direct + AOB fallback!)
    local verified_count = 0
    for i = 1, #FLOAT_TARGETS do
        local t = FLOAT_TARGETS[i]
        t.verified = false
        local slot_off = TOUCH_CAVE_SLOTS[t.id]
        local target_addr = nil
        if slot_off ~= nil and decoupled_all_ok and touch_cave_addr then
            target_addr = touch_cave_addr + slot_off
        elseif cfg_env.t_rvas and cfg_env.t_rvas[t.id] then
            target_addr = base + cfg_env.t_rvas[t.id]
        end
        local cur_val = target_addr and bytes_to_float(safe_mem_read(target_addr, 4)) or nil

        local function is_valid_gate_val(v)
            if not v or v ~= v then return false end
            return (v >= t.default_val * 0.25 and v <= t.default_val * 1.75) or math.abs(v - t.default_val) < 0.02
        end

        if is_valid_gate_val(cur_val) then
            t.addr = target_addr
            t.verified = true
            t.applied_val = cur_val
            verified_count = verified_count + 1
        else
            local dyn_addr = resolve_float_via_code_sig(base, t.id)
            local dyn_val = dyn_addr and bytes_to_float(safe_mem_read(dyn_addr, 4)) or nil
            if is_valid_gate_val(dyn_val) then
                t.addr = dyn_addr
                t.verified = true
                t.applied_val = dyn_val
                verified_count = verified_count + 1
            else
                t.addr = nil
                logf("Float gate %s could not verify at %s (read %.4g, expected %.4g); write skipped for safety.",
                    t.id, safe_hex(dyn_addr or target_addr), dyn_val or cur_val or 0.0, t.default_val)
            end
        end
    end
    logf("Initialized %d/25 Locomotion & Physics Gates into memory matrix.", verified_count)
end

-- ==============================================================================
-- 8. STRICT BITWISE PATCHING & MEMORY ENGINE
-- ==============================================================================
local function apply_single_cave_hook(label, h, enabled, scale_val)
    if not h or not h.addr or h.addr == 0 then return false end
    local addr = to_num(h.addr)
    if not addr or addr == 0 then return false end
    local orig_str = tbl_to_bytes(h.orig)
    local cur = safe_mem_read(addr, #h.orig)
    if not cur or #cur ~= #h.orig then
        logf("SAFETY GUARD: %s cannot read %s. Skipping.", label, safe_hex(addr))
        return false
    end
    local nop_pad_e9 = string.rep("\x90", #h.orig - 5)
    local nop_pad_ff = string.rep("\x90", #h.orig - 14)
    local is_cur_orig = (cur == orig_str)
    local is_cur_e9 = (#h.orig >= 5 and cur:sub(1, 1) == "\xE9" and cur:sub(6, #h.orig) == nop_pad_e9)
    local is_cur_ff = (#h.orig >= 14 and cur:sub(1, 2) == "\xFF\x25" and cur:sub(3, 6) == "\x00\x00\x00\x00" and cur:sub(15, #h.orig) == nop_pad_ff)
    local is_cur_hook = is_cur_e9 or is_cur_ff

    if not enabled then
        if is_cur_orig then return true end
        if not is_cur_hook then
            logf("SAFETY GUARD: %s at %s signature mismatch on restore. Skipping.", label, safe_hex(addr))
            return false
        end
        memory.write(addr, orig_str)
        local verified = (safe_mem_read(addr, #h.orig) == orig_str)
        if verified then logf("%s -> RESTORED (at %s)", label, safe_hex(addr)) end
        return verified
    end

    if not is_cur_orig and not is_cur_hook then
        logf("SAFETY GUARD: %s at %s signature mismatch. Skipping.", label, safe_hex(addr))
        return false
    end

    -- If hot-reloaded while E9 hook already points to a near cave, adopt that existing cave address cleanly
    if is_cur_e9 and (not h.cave_addr or h.cave_addr == 0) then
        local rel = bytes_to_i32(cur:sub(2, 5))
        if rel then
            h.cave_addr = addr + 5 + rel
        end
    end

    if is_cur_e9 and h.cave_addr and h.cave_addr ~= 0 then
        if h.scale_offset and scale_val then
            memory.write(h.cave_addr + h.scale_offset, float_to_bytes(scale_val))
        end
        return true
    end

    if not (ffi and valloc_fn) then
        logf("WARNING: %s skipped because LuaJIT FFI / VirtualAlloc is unavailable.", label)
        return false
    end

    local use_e9 = false
    if not h.cave_addr or h.cave_addr == 0 then
        local slot_addr, near_ok = get_near_hook_slot(addr, h.cave_slot_off)
        if slot_addr and near_ok then
            h.cave_addr = slot_addr
            use_e9 = true
        else
            local ok_alloc, cave_ptr = pcall(function()
                return valloc_fn(nil, 4096, 0x3000, 0x40)
            end)
            local cave_num = ok_alloc and to_num(cave_ptr) or nil
            if not cave_num or cave_num == 0 then
                logf("WARNING: %s VirtualAlloc failed.", label)
                return false
            end
            h.cave_addr = cave_num
        end
    else
        use_e9 = math.abs(h.cave_addr - addr) < 0x70000000
    end

    local ret_addr = addr + #h.orig
    local raw_cave = tbl_to_bytes(h.cave_template)
    local off1 = h.ret_ptr_offset
    -- Movement Project FL27 response trial. Keep the preset key and the
    -- original quintic for other callers. Check both stack frames first.
    if addr==0x141AEEE05 and #raw_cave==132 and off1==111 then
        local verified=true
        for _,v in ipairs({
            {0x141AEE840,"\x4c\x8b\xdc\x49\x89\x5b\x20\x55\x56\x57\x49\x8d\xab\x38\xff\xff\xff\x48\x81\xec\xb0\x01\x00\x00"},
            {0x141AF5100,"\x4c\x8b\xdc\x57\x48\x81\xec\x90\x00\x00\x00\x41\x0f\x29\x73\xe8"},
            {0x141AF5182,"\xe8\xb9\x96\xff\xff"},
            {0x1406B887C,"\xe8\x7f\xc8\x43\x01"},
            {0x1407B1928,"\xe8\xd3\x37\x34\x01"},
            {0x1407B1C70,"\xe8\x8b\x34\x34\x01"},
            {0x1407A6C56,"\xe8\xa5\xe4\x34\x01"},
            {0x1407A6CF1,"\xe8\x0a\xe4\x34\x01"},
        }) do
            if safe_mem_read(v[1],#v[2])~=v[2] then verified=false break end
        end
        if verified then
            -- After scratch space and push, parent and outer returns are at
            -- +1E0 and +280. Five movement calls use t*t*(3-2*t).
            local response="\x50\x48\xb8\x87\x51\xaf\x41\x01\x00\x00\x00\x48\x39\x84\x24\xe0\x01\x00\x00\x75\x2b\x48\x2b\x84\x24\x80\x02\x00\x00\x3d\x06\xc9\x43\x01\x74\x1f\x3d\x5a\x38\x34\x01\x74\x18\x3d\x12\x35\x34\x01\x74\x11\x3d\x2c\xe5\x34\x01\x74\x0a\x3d\x91\xe4\x34\x01\x74\x03\x58\xeb\x28\x58\x41\x0f\x28\xc9\xf3\x41\x0f\x59\xc9\x0f\x28\xd1\xf3\x0f\x58\xd1\xf3\x0f\x58\xd1\xf3\x41\x0f\x59\xc9\xf3\x0f\x5c\xd1\xf3\x0f\x5c\xd1\x44\x0f\x28\xca\xeb\x37"
            raw_cave=raw_cave:sub(1,26)..response..raw_cave:sub(27)
            off1=off1+#response
            logf("FL27 response trial | 5 movement blend calls verified")
        else
            logf("FL27 response trial | signature mismatch, keeping quintic")
        end
    end

    local cave_str
    if use_e9 then
        -- Replace the 14-byte [FF 25 00 00 00 00 <u64>] exit slot (starting at off1 - 6) with E9 rel32 + 9x CC
        local jmp_off0 = off1 - 6
        local rel_back = ret_addr - (h.cave_addr + jmp_off0 + 5)
        cave_str = raw_cave:sub(1, jmp_off0) .. "\xE9" .. i32_to_bytes(rel_back) .. string.rep("\xCC", 9) .. raw_cave:sub(off1 + 9)
    else
        local ret_bytes = u64_to_bytes(ret_addr)
        cave_str = raw_cave:sub(1, off1) .. ret_bytes .. raw_cave:sub(off1 + 9)
    end
    if h.ret1_offset and h.ret1_delta then
        local r1 = u64_to_bytes(addr - h.ret1_delta)
        local o1 = h.ret1_offset
        cave_str = cave_str:sub(1, o1) .. r1 .. cave_str:sub(o1 + 9)
    end
    if h.ret2_offset and h.ret2_delta then
        local r2 = u64_to_bytes(addr - h.ret2_delta)
        local o2 = h.ret2_offset
        cave_str = cave_str:sub(1, o2) .. r2 .. cave_str:sub(o2 + 9)
    end
    if h.scale_offset and scale_val then
        local sb = float_to_bytes(scale_val)
        cave_str = cave_str:sub(1, h.scale_offset) .. sb .. cave_str:sub(h.scale_offset + 5)
    end
    memory.write(h.cave_addr, cave_str)
    if safe_mem_read(h.cave_addr, #cave_str) ~= cave_str then
        logf("SAFETY GUARD: %s cave verification failed at %s. Aborting.", label, safe_hex(h.cave_addr))
        return false
    end

    local jmp_str
    if use_e9 then
        local rel_in = h.cave_addr - (addr + 5)
        jmp_str = "\xE9" .. i32_to_bytes(rel_in) .. nop_pad_e9
    else
        jmp_str = "\xFF\x25\x00\x00\x00\x00" .. u64_to_bytes(h.cave_addr) .. nop_pad_ff
    end
    memory.write(addr, jmp_str)
    local verified = (safe_mem_read(addr, #jmp_str) == jmp_str)
    if verified then
        logf("%s -> ENABLED (%s Hook %s -> Cave %s)", label, use_e9 and "Direct E9" or "FF25", safe_hex(addr), safe_hex(h.cave_addr))
    else
        logf("WARNING: Failed to verify %s jump at %s", label, safe_hex(addr))
    end
    return verified
end

local function apply_single_patch_site(label, addr, orig_tbl, patch_tbl, enabled)
    if not addr or addr == 0 then return false end
    local target_bytes = enabled and patch_tbl or orig_tbl
    local target_str = tbl_to_bytes(target_bytes)
    local cur = safe_mem_read(addr, #target_bytes)
    if cur == target_str then return true end
    local expected_cur = enabled and tbl_to_bytes(orig_tbl) or tbl_to_bytes(patch_tbl)
    if cur ~= expected_cur then
        logf("SAFETY GUARD: %s at %s signature mismatch. Skipping.", label, safe_hex(addr))
        return false
    end
    memory.write(addr, target_str)
    return (safe_mem_read(addr, #target_bytes) == target_str)
end

local function apply_code_patch(key)
    local p = CODE_PATCHES[key]
    if not p then return false end

    -- Multi-target patch handler (e.g. cpu_tackles)
    if p.targets then
        local all_ok = true
        for _, t in ipairs(p.targets) do
            if t.addr and t.addr ~= 0 then
                local target_bytes = p.enabled and t.patch or t.orig
                local target_str = tbl_to_bytes(target_bytes)
                local cur = safe_mem_read(t.addr, #target_bytes)
                if cur ~= target_str then
                    local expected_cur = p.enabled and tbl_to_bytes(t.orig) or tbl_to_bytes(t.patch)
                    local is_old_nop = t.restore_nops and (cur == "\x90\x90")
                    if cur ~= expected_cur and not is_old_nop then
                        logf("SAFETY GUARD: %s at %s signature mismatch. Skipping.", p.name, safe_hex(t.addr))
                        all_ok = false
                    else
                        memory.write(t.addr, target_str)
                        if safe_mem_read(t.addr, #target_bytes) ~= target_str then all_ok = false end
                    end
                end
            else
                all_ok = false
            end
        end
        if all_ok then
            logf("%s -> %s", p.name, p.enabled and "ENABLED" or "RESTORED")
        end
        return all_ok
    end

    -- PS2 PES5/6 Action Select (Cave A only; keep Hook B & Hook C 100% vanilla to prevent run/cancel jitter)
    if p.hook_a then
        local sc = p.blend_scale or 0.50
        local ok_a = apply_single_cave_hook(p.name .. " [PlayMotion]", p.hook_a, p.enabled, sc)
        local ok_b = apply_single_cave_hook(p.name .. " [ParamBlend-Vanilla]", p.hook_b, false, sc)
        local ok_c = apply_single_patch_site(p.name .. " [MoveAnimFloor-Vanilla]", p.hook_c.addr, p.hook_c.orig, p.hook_c.patch, false)
        local all_ok = ok_a and ok_b and ok_c
        if all_ok then
            logf("%s -> %s (BlendScale=%.2fx, MoveAnim/ParamBlend=VANILLA)", p.name, p.enabled and "ENABLED" or "RESTORED", sc)
        end
        return all_ok
    end

    -- Executable code-cave hook handler (c2_quintic)
    if p.cave_template then
        return apply_single_cave_hook(p.name, p, p.enabled, nil)
    end

    -- Single-address patch handler (iniesta_micro, pass_unclamp)
    if not p.addr then return false end
    local ok = apply_single_patch_site(p.name, p.addr, p.orig, p.patch, p.enabled)
    if ok then
        logf("%s -> %s (at %s)", p.name, p.enabled and "ENABLED" or "RESTORED", safe_hex(p.addr))
    end
    return ok
end

local function effective_float_val(t)
    if _G.FOX_LOCOMOTION_DECOUPLED_OK then
        return t.val
    end
    -- U19-safe shared .rdata/.xtls guardrails when isolated caves are unavailable
    -- (keeps shared 0.425/0.470/0.930/0.380 DIVSS/sprint gates vanilla while allowing safe turning & touch tuning)
    if t.id == "T1" or t.id == "T1a" or t.id == "T1b" or t.id == "T5" then
        return t.default_val
    elseif t.id == "T3" then
        return math.max(0.400000, math.min(0.460000, t.val))
    elseif t.id == "T3a" then
        return math.max(0.200000, math.min(0.240000, t.val))
    elseif t.id == "T4" then
        return math.max(0.250000, math.min(0.420000, t.val))
    elseif t.id == "P1" then
        return math.max(0.583333, math.min(0.750000, t.val))
    end
    return t.val
end

local function apply_float_target(t)
    if not t or not t.verified or not t.addr or t.addr == 0 then return false end
    local addr = t.addr

    local cur_bytes = safe_mem_read(addr, 4)
    if not cur_bytes or #cur_bytes < 4 then
        logf("SAFETY GUARD: Unable to read memory at %s for %s. Skipping.", safe_hex(addr), t.id)
        return false
    end
    local write_val = effective_float_val(t)
    local cur_f = bytes_to_float(cur_bytes)
    local is_orig = math.abs(cur_f - t.default_val) < 0.02
    local is_active = math.abs(cur_f - write_val) < 0.02
    local is_known = t.applied_val and (math.abs(cur_f - t.applied_val) < 0.02) or false

    if not is_orig and not is_active and not is_known then
        logf("SAFETY GUARD: Memory at %s does not match float target %s (current: %.4g). Write aborted.", safe_hex(addr), t.id, cur_f)
        return false
    end

    local b = float_to_bytes(write_val)
    memory.write(addr, b)
    if _G.FOX_LOCOMOTION_TOUCH_CAVE then
        local c_base = _G.FOX_LOCOMOTION_TOUCH_CAVE
        if t.id == "T3" then
            -- Verified true-polarity decoupled touch control around t.val (0.420 P1, 0.400 P2, 0.435 P3; vanilla 0.460):
            -- +0x38 T3_clamp    (0.496 P1, 0.509 P2, 0.486 P3): [rbp-0x2D] - T3_clamp @ 0x8C4BA9 tightens XZ push step.
            -- +0x1C T3_abort    (0.491 P1, 0.504 P2, 0.481 P3): > guard jumps to xmm8=1000.0f lockout @ 0x8C40CC -> KEEP > 0.460!
            -- +0x18 T3_pos_flag (0.495 P1, 0.508 P2, 0.486 P3): >= 0.460 so 0x8BE155/0x72E67B/0x71934F don't fire heavy locks early.
            -- +0x48 T3_allow1   (0.440 P1, 0.430 P2, 0.448 P3): < 0.460 so 0x7297F1 (ja -> mov al, 1) allows agile cancel exits.
            -- +0x3C T3_close    (0.510 P1, 0.520 P2, 0.503 P3): >= 0.460 so 0x72DD0C & 0x72DF29 stop aborting close control!
            -- +0x40 T3_diff     (0.472 P1, 0.478 P2, 0.468 P3): keeps [rsi+0x63C] - T3_diff @ 0x843E03 calm.
            -- +0x14 T3_chase    (0.460 vanilla): leaves 0x86BF5E chase velocity blend uninflated.
            local d_step  = math.max(0.0, 0.460000 - t.val) -- 0.025 P1, 0.038 P2, 0.018 P3
            local g_pos   = math.max(0.465000, math.min(0.515000, 0.466000 + d_step * 0.550))
            local g_close = math.max(0.475000, math.min(0.525000, 0.482000 + d_step * 0.450))
            local g_abrt  = math.max(0.462000, math.min(0.515000, 0.465000 + d_step * 0.650))
            local g_alw1  = math.max(0.420000, math.min(0.460000, 0.460000 - d_step * 0.500))
            local c_clamp = math.max(0.465000, math.min(0.510000, 0.465000 + d_step * 0.550))
            local g_diff  = math.max(0.460000, math.min(0.495000, 0.460000 + d_step * 0.250))
            memory.write(c_base + 0x18, float_to_bytes(g_pos))
            memory.write(c_base + 0x1C, float_to_bytes(g_abrt))
            memory.write(c_base + 0x38, float_to_bytes(c_clamp))
            memory.write(c_base + 0x3C, float_to_bytes(g_close))
            memory.write(c_base + 0x40, float_to_bytes(g_diff))
            memory.write(c_base + 0x48, float_to_bytes(g_alw1))
            memory.write(c_base + 0x14, float_to_bytes(0.460000))
        elseif t.id == "T2a" then
            -- Proportional AnimePlayer 0.225 fallback (fixes T2b < 0.225 inversion)
            memory.write(c_base + 0x50, float_to_bytes(math.max(0.100000, math.min(0.350000, t.val * (0.225000 / 0.195000)))))
        elseif t.id == "T5" then
            -- Proportional AnimeDataDriven >=120deg reverse-angle radius (0.300 vanilla)
            memory.write(c_base + 0x54, float_to_bytes(math.max(0.150000, math.min(0.450000, t.val * (0.300000 / 0.425000)))))
        elseif t.id == "T1b" then
            -- Proportional 0x86B690 sibling of T1b (0.375 vanilla)
            memory.write(c_base + 0x58, float_to_bytes(math.max(0.250000, math.min(0.550000, t.val * (0.375000 / 0.380000)))))
        end
    end
    local cur_after = bytes_to_float(safe_mem_read(addr, 4))
    local ok = math.abs(cur_after - write_val) < 0.005
    if ok then
        t.applied_val = cur_after
    end
    return ok
end

local function verify_live_ram()
    local ok_floats = 0
    for i = 1, #FLOAT_TARGETS do
        local t = FLOAT_TARGETS[i]
        if t.verified and t.addr and t.addr ~= 0 then
            local rb = safe_mem_read(t.addr, 4)
            local exp_v = effective_float_val(t)
            if rb and #rb >= 4 and math.abs(bytes_to_float(rb) - exp_v) < 0.005 then
                ok_floats = ok_floats + 1
            end
        end
    end
    local r_t2 = FLOAT_MAP["T2"].addr and bytes_to_float(safe_mem_read(FLOAT_MAP["T2"].addr, 4)) or 0
    local r_t3 = FLOAT_MAP["T3"].addr and bytes_to_float(safe_mem_read(FLOAT_MAP["T3"].addr, 4)) or 0
    local r_t1 = FLOAT_MAP["T1"].addr and bytes_to_float(safe_mem_read(FLOAT_MAP["T1"].addr, 4)) or 0
    local r_t4 = FLOAT_MAP["T4"].addr and bytes_to_float(safe_mem_read(FLOAT_MAP["T4"].addr, 4)) or 0
    local ps2_s = CODE_PATCHES.ps2_anim_select.enabled and ((CODE_PATCHES.ps2_anim_select.hook_a.addr or 0) ~= 0 and (ffi and valloc_fn) and string.format("%.2fx", CODE_PATCHES.ps2_anim_select.blend_scale or 0.45) or "NO-FFI") or "OFF"
    local mode_tag = _G.FOX_LOCOMOTION_DECOUPLED_OK and "ISOLATED" or "SAFE-SHARED"
    live_verify_line = string.format("LIVE RAM [%d/25 Gates OK | %s] | T2=%.3f T3=%.3f T1=%.3f T4=%.3f PS2=%s",
        ok_floats, mode_tag, r_t2, r_t3, r_t1, r_t4, ps2_s)
    return ok_floats
end

local function apply_all()
    -- Apply code hooks safely
    apply_code_patch("iniesta_micro")
    apply_code_patch("pass_unclamp")
    apply_code_patch("cpu_tackles")
    apply_code_patch("c2_quintic")
    apply_code_patch("ps2_anim_select")

    -- Apply all 25 float gates
    local success_count = 0
    for i = 1, #FLOAT_TARGETS do
        if apply_float_target(FLOAT_TARGETS[i]) then
            success_count = success_count + 1
        end
    end
    verify_live_ram()
    logf("Matrix Applied: %d/25 gates written safely to memory. %s", success_count, live_verify_line)
end

local function apply_preset(idx)
    local p = PRESETS[idx]
    if not p then return end
    current_preset_idx = idx

    CODE_PATCHES.iniesta_micro.enabled = p.iniesta_micro
    CODE_PATCHES.pass_unclamp.enabled = p.pass_unclamp
    CODE_PATCHES.cpu_tackles.enabled = p.cpu_tackles
    CODE_PATCHES.c2_quintic.enabled = p.c2_quintic
    CODE_PATCHES.ps2_anim_select.enabled = (p.ps2_anim_select ~= false)
    CODE_PATCHES.ps2_anim_select.blend_scale = p.ps2_blend_scale or 0.45

    MASTER_ANCHORS[1].val = p.t6
    MASTER_ANCHORS[2].val = p.t2
    MASTER_ANCHORS[3].val = p.t4
    MASTER_ANCHORS[4].val = p.t5
    MASTER_ANCHORS[5].val = p.atouch
    MASTER_ANCHORS[6].val = p.p1

    sync_harmonic_companions()
    if p.gates then
        for i = 1, #FLOAT_TARGETS do
            local gv = p.gates[FLOAT_TARGETS[i].id]
            if gv then FLOAT_TARGETS[i].val = gv end
        end
    end
    enforce_coupled_gate_eq(nil)

    apply_all()
    set_status(string.format("LIVE APPLIED Preset #%d: %s (No Restart Needed! Press [F5] to save)", idx, p.name), 4.0)
    logf("Applied Preset #%d: %s (LIVE RAM verified immediately)", idx, p.name)
end

-- ==============================================================================
-- 9. CONFIGURATION PERSISTENCE
-- ==============================================================================
local function resolve_save_paths(fname)
    fname = fname or SAVE_FILE
    local paths = {}
    if current_ctx and current_ctx.sider_dir then
        local clean_sider = current_ctx.sider_dir:gsub("[\\/]+$", "")
        table.insert(paths, clean_sider .. "\\modules\\" .. fname)
        table.insert(paths, clean_sider .. "\\" .. fname)
    end
    table.insert(paths, ".\\modules\\" .. fname)
    table.insert(paths, ".\\SiderAddons\\modules\\" .. fname)
    table.insert(paths, ".\\SiderAddons\\" .. fname)
    table.insert(paths, ".\\" .. fname)
    table.insert(paths, fname)
    return paths
end

local function capture_current_into_preset(p)
    p.iniesta_micro = CODE_PATCHES.iniesta_micro.enabled
    p.pass_unclamp = CODE_PATCHES.pass_unclamp.enabled
    p.cpu_tackles = CODE_PATCHES.cpu_tackles.enabled
    p.c2_quintic = CODE_PATCHES.c2_quintic.enabled
    p.ps2_anim_select = CODE_PATCHES.ps2_anim_select.enabled
    p.ps2_blend_scale = CODE_PATCHES.ps2_anim_select.blend_scale or 0.45
    p.t6 = MASTER_ANCHORS[1].val
    p.t2 = MASTER_ANCHORS[2].val
    p.t4 = MASTER_ANCHORS[3].val
    p.t5 = MASTER_ANCHORS[4].val
    p.atouch = MASTER_ANCHORS[5].val
    p.p1 = MASTER_ANCHORS[6].val
    p.gates = {}
    for i = 1, #FLOAT_TARGETS do
        p.gates[FLOAT_TARGETS[i].id] = FLOAT_TARGETS[i].val
    end
    p.is_custom = true
end

local function save_custom_presets()
    local paths = resolve_save_paths(PRESETS_FILE)
    local target_path = paths[1] or PRESETS_FILE
    local f = io.open(target_path, "w")
    if not f then f = io.open(PRESETS_FILE, "w") end
    if not f then
        logf("ERROR: Could not open %s for writing", target_path)
        return false
    end

    local custom_count = 0
    for idx = BUILTIN_PRESET_COUNT + 1, #PRESETS do
        local p = PRESETS[idx]
        custom_count = custom_count + 1
        f:write(string.format("[preset_%d]\n", custom_count))
        f:write(string.format("name=%s\n", p.name))
        f:write(string.format("iniesta_micro=%d\n", p.iniesta_micro and 1 or 0))
        f:write(string.format("pass_unclamp=%d\n", p.pass_unclamp and 1 or 0))
        f:write(string.format("cpu_tackles=%d\n", p.cpu_tackles and 1 or 0))
        f:write(string.format("c2_quintic=%d\n", p.c2_quintic and 1 or 0))
        f:write(string.format("ps2_anim_select=%d\n", p.ps2_anim_select and 1 or 0))
        f:write(string.format("ps2_blend_scale=%.3f\n", p.ps2_blend_scale or 0.45))
        f:write(string.format("t6=%.6f\n", p.t6))
        f:write(string.format("t2=%.6f\n", p.t2))
        f:write(string.format("t4=%.6f\n", p.t4))
        f:write(string.format("t5=%.6f\n", p.t5))
        f:write(string.format("atouch=%.6f\n", p.atouch))
        f:write(string.format("p1=%.6f\n", p.p1))
        if p.gates then
            for i = 1, #FLOAT_TARGETS do
                local id = FLOAT_TARGETS[i].id
                if p.gates[id] then
                    f:write(string.format("%s=%.6f\n", id, p.gates[id]))
                end
            end
        end
        f:write("\n")
    end
    f:close()
    logf("Saved %d custom preset(s) to %s", custom_count, target_path)
    return true
end

local function load_custom_presets()
    while #PRESETS > BUILTIN_PRESET_COUNT do
        table.remove(PRESETS)
    end
    local paths = resolve_save_paths(PRESETS_FILE)
    local f = nil
    for _, p in ipairs(paths) do
        f = io.open(p, "r")
        if f then break end
    end
    if not f then return end

    local cur = nil
    for line in f:lines() do
        local sec = line:match("^%[preset_(%d+)%]")
        if sec then
            cur = {
                name = "Custom Preset #" .. (#PRESETS - BUILTIN_PRESET_COUNT + 1),
                is_custom = true,
                iniesta_micro = false, pass_unclamp = true, cpu_tackles = true,
                c2_quintic = true, ps2_anim_select = true, ps2_blend_scale = 0.80,
                t6 = 0.434744, t2 = 0.375000, t4 = 20/60, t5 = 0.395000, atouch = 0.435000, p1 = 39/60,
                gates = {}
            }
            table.insert(PRESETS, cur)
        elseif cur then
            local k, v = line:match("^([%w_]+)%s*=%s*(.+)$")
            if k and v then
                local kl = string.lower(k)
                v = v:gsub("%s+$", "")
                if kl == "name" then cur.name = v
                elseif kl == "iniesta_micro" then cur.iniesta_micro = (tonumber(v) == 1)
                elseif kl == "pass_unclamp" then cur.pass_unclamp = (tonumber(v) == 1)
                elseif kl == "cpu_tackles" then cur.cpu_tackles = (tonumber(v) == 1)
                elseif kl == "c2_quintic" then cur.c2_quintic = (tonumber(v) == 1)
                elseif kl == "ps2_anim_select" then cur.ps2_anim_select = (tonumber(v) == 1)
                elseif kl == "ps2_blend_scale" then cur.ps2_blend_scale = tonumber(v) or 0.45
                elseif kl == "t6" then cur.t6 = tonumber(v) or cur.t6
                elseif kl == "t2" then cur.t2 = tonumber(v) or cur.t2
                elseif kl == "t4" then cur.t4 = tonumber(v) or cur.t4
                elseif kl == "t5" then cur.t5 = tonumber(v) or cur.t5
                elseif kl == "atouch" then cur.atouch = tonumber(v) or cur.atouch
                elseif kl == "p1" then cur.p1 = tonumber(v) or cur.p1
                elseif FLOAT_MAP[k] and tonumber(v) then
                    cur.gates[k] = tonumber(v)
                end
            end
        end
    end
    f:close()
    logf("Loaded %d custom preset(s).", #PRESETS - BUILTIN_PRESET_COUNT)
end

local function save_settings()
    local paths = resolve_save_paths(SAVE_FILE)
    local target_path = paths[1] or SAVE_FILE
    local f = io.open(target_path, "w")
    if not f then
        f = io.open(SAVE_FILE, "w")
    end
    if not f then
        logf("ERROR: Could not open %s for writing", target_path)
        return false
    end

    -- If currently on a custom preset (#4+), update that custom preset slot as well
    if current_preset_idx > BUILTIN_PRESET_COUNT and PRESETS[current_preset_idx] then
        capture_current_into_preset(PRESETS[current_preset_idx])
        save_custom_presets()
    end

    f:write("format_ver=13\n")
    f:write(string.format("preset=%d\n", current_preset_idx))
    f:write(string.format("iniesta_micro=%d\n", CODE_PATCHES.iniesta_micro.enabled and 1 or 0))
    f:write(string.format("pass_unclamp=%d\n", CODE_PATCHES.pass_unclamp.enabled and 1 or 0))
    f:write(string.format("cpu_tackles=%d\n", CODE_PATCHES.cpu_tackles.enabled and 1 or 0))
    f:write(string.format("c2_quintic=%d\n", CODE_PATCHES.c2_quintic.enabled and 1 or 0))
    f:write(string.format("ps2_anim_select=%d\n", CODE_PATCHES.ps2_anim_select.enabled and 1 or 0))
    f:write(string.format("ps2_blend_scale=%.3f\n", CODE_PATCHES.ps2_anim_select.blend_scale or 0.45))

    -- Save anchors (6-decimal precision)
    f:write(string.format("anchor_t6=%.6f\n", MASTER_ANCHORS[1].val))
    f:write(string.format("anchor_t2=%.6f\n", MASTER_ANCHORS[2].val))
    f:write(string.format("anchor_t4=%.6f\n", MASTER_ANCHORS[3].val))
    f:write(string.format("anchor_t5=%.6f\n", MASTER_ANCHORS[4].val))
    f:write(string.format("anchor_touch=%.6f\n", MASTER_ANCHORS[5].val))
    f:write(string.format("anchor_p1=%.6f\n", MASTER_ANCHORS[6].val))

    -- Save all 25 individual gates
    for i = 1, #FLOAT_TARGETS do
        f:write(string.format("%s=%.6f\n", FLOAT_TARGETS[i].id, FLOAT_TARGETS[i].val))
    end
    f:close()
    logf("Configuration saved successfully to %s", target_path)
    return true
end

local function create_custom_preset()
    local next_num = (#PRESETS - BUILTIN_PRESET_COUNT) + 1
    local p = { name = string.format("Custom Preset #%d", next_num) }
    capture_current_into_preset(p)
    table.insert(PRESETS, p)
    current_preset_idx = #PRESETS
    save_custom_presets()
    save_settings()
    set_status(string.format("Created & Saved Preset #%d: %s", current_preset_idx, p.name), 4.0)
    logf("Created & Saved Custom Preset #%d: %s", current_preset_idx, p.name)
end

local function delete_active_custom_preset()
    if current_preset_idx <= BUILTIN_PRESET_COUNT or #PRESETS <= BUILTIN_PRESET_COUNT then
        set_status("Built-in Preset #1 (Realistic Sim) cannot be deleted (select #2+ custom)", 3.0)
        return
    end
    local removed = table.remove(PRESETS, current_preset_idx)
    current_preset_idx = math.min(current_preset_idx, #PRESETS)
    save_custom_presets()
    apply_preset(current_preset_idx)
    save_settings()
    set_status(string.format("Deleted '%s' -> Active #%d", removed and removed.name or "Custom", current_preset_idx), 3.5)
end

local function load_settings()
    load_custom_presets()
    local paths = resolve_save_paths(SAVE_FILE)
    local f = nil
    local loaded_path = nil
    for _, p in ipairs(paths) do
        f = io.open(p, "r")
        if f then
            loaded_path = p
            break
        end
    end

    if not f then
        logf("No existing %s found; applying Preset #1 (Split Force-Blend & Decoupled Turning)", SAVE_FILE)
        apply_preset(1)
        return
    end

    local file_vals = {}
    for line in f:lines() do
        local k, v = line:match("^([%w_]+)%s*=%s*([%d%.]+)")
        if k and v then
            file_vals[string.lower(k)] = tonumber(v)
        end
    end
    f:close()

    -- Upgrade pre-v13 configs cleanly to Realistic Sim default (#1) + preserve any custom presets (#2+)
    if (file_vals["format_ver"] or 0) < 13 then
        local target_p = file_vals["preset"] and math.floor(file_vals["preset"]) or 1
        if (file_vals["format_ver"] or 0) == 12 and target_p > 3 then
            target_p = target_p - 2 -- shift old #4+ custom indices to #2+
        else
            target_p = 1
        end
        if target_p < 1 or target_p > #PRESETS then target_p = 1 end
        logf("Upgrading pre-v13 %s cleanly to v13 Preset #%d (Realistic Sim default + EQ gate bindings)", loaded_path, target_p)
        apply_preset(target_p)
        save_settings()
        return
    end

    if file_vals["preset"] then
        current_preset_idx = math.floor(file_vals["preset"])
    end
    if current_preset_idx < 1 or current_preset_idx > #PRESETS then
        current_preset_idx = 1
    end
    if file_vals["iniesta_micro"] ~= nil then
        CODE_PATCHES.iniesta_micro.enabled = (file_vals["iniesta_micro"] == 1)
    end
    if file_vals["pass_unclamp"] ~= nil then
        CODE_PATCHES.pass_unclamp.enabled = (file_vals["pass_unclamp"] == 1)
    end
    if file_vals["cpu_tackles"] ~= nil then
        CODE_PATCHES.cpu_tackles.enabled = (file_vals["cpu_tackles"] == 1)
    end
    if file_vals["c2_quintic"] ~= nil then
        CODE_PATCHES.c2_quintic.enabled = (file_vals["c2_quintic"] == 1)
    else
        CODE_PATCHES.c2_quintic.enabled = true
    end
    if file_vals["ps2_anim_select"] ~= nil then
        CODE_PATCHES.ps2_anim_select.enabled = (file_vals["ps2_anim_select"] == 1)
    else
        CODE_PATCHES.ps2_anim_select.enabled = true
    end
    if file_vals["ps2_blend_scale"] ~= nil then
        local sc = file_vals["ps2_blend_scale"]
        if sc >= 0.20 and sc <= 1.00 then
            CODE_PATCHES.ps2_anim_select.blend_scale = sc
        end
    end

    -- Load anchors if present (clamped to valid anchor bounds)
    local function clamp_anchor(idx, v)
        local a = MASTER_ANCHORS[idx]
        if v and v >= a.min and v <= a.max then a.val = v end
    end
    clamp_anchor(1, file_vals["anchor_t6"] or file_vals["t6"])
    clamp_anchor(2, file_vals["anchor_t2"] or file_vals["t2"])
    clamp_anchor(3, file_vals["anchor_t4"] or file_vals["t4"])
    clamp_anchor(4, file_vals["anchor_t5"] or file_vals["t5"])
    clamp_anchor(5, file_vals["anchor_touch"] or file_vals["t3"])
    clamp_anchor(6, file_vals["anchor_p1"] or file_vals["p1"])

    -- Sync harmonic companions from loaded anchors
    sync_harmonic_companions()

    -- Allow explicit individual overrides, then enforce EQ bounds so zeroed/broken values cannot desync physics
    for i = 1, #FLOAT_TARGETS do
        local id_lower = string.lower(FLOAT_TARGETS[i].id)
        local v = file_vals[id_lower]
        if v ~= nil then
            FLOAT_TARGETS[i].val = v
        end
    end
    enforce_coupled_gate_eq(nil)

    apply_all()
    logf("Configuration loaded from %s (Preset #%d)", loaded_path, current_preset_idx)
end

-- ==============================================================================
-- 10. SIDER IN-GAME OVERLAY & HOTKEYS
-- ==============================================================================
local function get_expanded_page_targets(page)
    local list = {}
    if page == 1 then
        -- Stride (4) & Turning (5) = 9 gates
        for i = 1, 9 do table.insert(list, FLOAT_TARGETS[i]) end
    elseif page == 2 then
        -- Analog (4) & Inertia (5) = 9 gates
        for i = 10, 18 do table.insert(list, FLOAT_TARGETS[i]) end
    elseif page == 3 then
        -- Touch (5) & Dynamics (2) = 7 gates
        for i = 19, 25 do table.insert(list, FLOAT_TARGETS[i]) end
    end
    return list
end

function M.overlay_on()
    local lines = {
        "================================================================================",
        string.format("   FOX LOCOMOTION & EXTENDED FLUIDITY SUITE v2.1  [%s]", detected_exe),
        "   [F9] Select | [+/-/Arrows] Tune | [F6] Presets | [N] New Preset | [F5] Save | [F7] Matrix",
        "   " .. live_verify_line,
        "================================================================================",
    }
    if status_msg ~= "" and os.clock() < status_msg_time then
        table.insert(lines, "   >>> " .. status_msg)
        table.insert(lines, "   -----------------------------------------------------------------------------")
    end

    if view_mode == "master" then
        -- === MASTER SUBSYSTEM VIEW (16 items) ===
        -- Item 1..5: Code Patches
        local code_keys = { "iniesta_micro", "pass_unclamp", "cpu_tackles", "c2_quintic", "ps2_anim_select" }
        for i = 1, 5 do
            local p = CODE_PATCHES[code_keys[i]]
            local mark = (selected_master_idx == i) and ">> " or "   "
            local status = p.enabled and "[ACTIVE - UNLOCKED]" or "[VANILLA LOCKED]"
            table.insert(lines, string.format("%s%-44s : %s", mark, p.name, status))
        end
        table.insert(lines, "   -----------------------------------------------------------------------------")

        -- Item 6..11: Subsystem Master Anchors
        for i = 1, #MASTER_ANCHORS do
            local a = MASTER_ANCHORS[i]
            local ui_idx = 5 + i
            local mark = (selected_master_idx == ui_idx) and ">> " or "   "
            local note = (a.val < a.default_val - 0.001) and "(Fluidity Boosted)" or (a.val > a.default_val + 0.001 and "(Enhanced Grip/Burst)" or "(Stock)")
            table.insert(lines, string.format("%s%-44s : %.3f  [Orig: %.3f] %s", mark, a.label, a.val, a.default_val, note))
        end

        -- Item 12: PS2 Anim Blend Duration Scale
        local ps2_mark = (selected_master_idx == 12) and ">> " or "   "
        table.insert(lines, string.format("%s%-44s : %.2fx  [>=20f floor; Lower = Faster Select]", ps2_mark, "PS2 Anim Blend Duration Multiplier", CODE_PATCHES.ps2_anim_select.blend_scale or 0.70))
        table.insert(lines, "   -----------------------------------------------------------------------------")

        -- Item 13..16: Preset & Save Actions
        local preset_mark = (selected_master_idx == 13) and ">> " or "   "
        table.insert(lines, string.format("%sActive Preset (%d/%d)                        : #%d - %s", preset_mark, current_preset_idx, #PRESETS, current_preset_idx, PRESETS[current_preset_idx].name))

        local new_mark = (selected_master_idx == 14) and ">> " or "   "
        table.insert(lines, string.format("%s[+] Create & Save New Custom Preset          : Snapshots all current gates [Hotkey: N]", new_mark))

        local save_mark = (selected_master_idx == 15) and ">> " or "   "
        local save_hint = (current_preset_idx > BUILTIN_PRESET_COUNT) and "Updates active custom preset + cfg" or "Saves to fox_locomotion.txt"
        table.insert(lines, string.format("%s[+] Save Current Config / Custom Preset      : %s [Hotkey: F5]", save_mark, save_hint))

        local del_mark = (selected_master_idx == 16) and ">> " or "   "
        local del_hint = (current_preset_idx > BUILTIN_PRESET_COUNT) and ("Press [-]/[Del] to delete Preset #" .. current_preset_idx) or "(Select Custom Preset #2+ to delete)"
        table.insert(lines, string.format("%s[-] Delete Active Custom Preset              : %s", del_mark, del_hint))

    else
        -- === EXPANDED GATE MATRIX VIEW (Paginated 25 Gates) ===
        table.insert(lines, string.format("   EXPANDED MATRIX - PAGE %d of %d ([F7] Master | [F8] Page | [N] New Preset | [F5] Save)", expanded_page, MAX_EXPANDED_PAGES))
        table.insert(lines, "   -----------------------------------------------------------------------------")

        local page_targets = get_expanded_page_targets(expanded_page)
        for i = 1, #page_targets do
            local t = page_targets[i]
            local mark = (selected_expanded_idx == i) and ">> " or "   "
            local status = (t.val < t.default_val - 0.001) and "FLUID" or (t.val > t.default_val + 0.001 and "BOOST" or "ORIG")
            table.insert(lines, string.format("%s[%-3s] %-25s (%-16s) : %.4f  [Orig: %.4g] [%s]",
                mark, t.id, t.name, t.subsystem:sub(1,16), t.val, t.default_val, status))
        end
        table.insert(lines, "   -----------------------------------------------------------------------------")
        table.insert(lines, string.format("   Active Preset: #%d/%d (%s)", current_preset_idx, #PRESETS, PRESETS[current_preset_idx].name))
    end

    table.insert(lines, "================================================================================")
    return table.concat(lines, "\n")
end

function M.key_down(ctx, vkey)
    local code_keys = { "iniesta_micro", "pass_unclamp", "cpu_tackles", "c2_quintic", "ps2_anim_select" }

    -- [F7] (0x76): Toggle View Mode (Master vs Expanded Matrix)
    if vkey == 0x76 then
        view_mode = (view_mode == "master") and "expanded" or "master"
        logf("Overlay View Mode switched to: %s", view_mode:upper())

    -- [F8] (0x77): Cycle Expanded Pages
    elseif vkey == 0x77 then
        expanded_page = expanded_page % MAX_EXPANDED_PAGES + 1
        selected_expanded_idx = 1
        logf("Expanded Matrix Page: %d/%d", expanded_page, MAX_EXPANDED_PAGES)

    -- [F9] (0x78): Cycle selected item
    elseif vkey == 0x78 then
        if view_mode == "master" then
            selected_master_idx = selected_master_idx % TOTAL_MASTER_ITEMS + 1
        else
            local page_targets = get_expanded_page_targets(expanded_page)
            selected_expanded_idx = selected_expanded_idx % #page_targets + 1
        end

    -- [F6] (0x75): Cycle presets directly (applies LIVE immediately!)
    elseif vkey == 0x75 then
        current_preset_idx = current_preset_idx % #PRESETS + 1
        apply_preset(current_preset_idx)

    -- [N] (0x4E): Create & Save New Custom Preset from current live tuning
    elseif vkey == 0x4E then
        create_custom_preset()

    -- [Del] (0x2E): Delete Active Custom Preset (#2+)
    elseif vkey == 0x2E then
        delete_active_custom_preset()

    -- [F5] (0x74): Save settings (and update active custom preset if #2+)
    elseif vkey == 0x74 then
        save_settings()
        set_status("Saved active settings to fox_locomotion.txt" .. (current_preset_idx > BUILTIN_PRESET_COUNT and " & Custom Preset!" or "!"), 3.5)

    -- [+] (0xBB / 0x6B / Right Arrow 0x27 / ']' 0xDD): Increase value, Toggle, or Trigger Action
    elseif vkey == 0xBB or vkey == 0x6B or vkey == 0x27 or vkey == 0xDD then
        if view_mode == "master" then
            if selected_master_idx >= 1 and selected_master_idx <= 5 then
                local ck = code_keys[selected_master_idx]
                CODE_PATCHES[ck].enabled = not CODE_PATCHES[ck].enabled
                apply_code_patch(ck)
                verify_live_ram()
            elseif selected_master_idx >= 6 and selected_master_idx <= 11 then
                local a = MASTER_ANCHORS[selected_master_idx - 5]
                a.val = math.min(a.max, a.val + a.step)
                sync_harmonic_companions()
                enforce_coupled_gate_eq(a.id)
                apply_all()
            elseif selected_master_idx == 12 then
                local sc = math.min(1.00, (CODE_PATCHES.ps2_anim_select.blend_scale or 0.80) + 0.05)
                CODE_PATCHES.ps2_anim_select.blend_scale = math.floor(sc * 100 + 0.5) / 100
                apply_code_patch("ps2_anim_select")
                verify_live_ram()
            elseif selected_master_idx == 13 then
                current_preset_idx = current_preset_idx % #PRESETS + 1
                apply_preset(current_preset_idx)
            elseif selected_master_idx == 14 then
                create_custom_preset()
            elseif selected_master_idx == 15 then
                save_settings()
                set_status("Saved config & preset!", 3.5)
            end
        else
            local page_targets = get_expanded_page_targets(expanded_page)
            local t = page_targets[selected_expanded_idx]
            if t then
                local step = (t.default_val > 1.0) and 0.10 or 0.015
                t.val = t.val + step
                enforce_coupled_gate_eq(t.id)
                apply_all()
            end
        end

    -- [-] (0xBD / 0x6D / Left Arrow 0x25 / '[' 0xDB): Decrease value, Toggle, or Delete Custom Preset
    elseif vkey == 0xBD or vkey == 0x6D or vkey == 0x25 or vkey == 0xDB then
        if view_mode == "master" then
            if selected_master_idx >= 1 and selected_master_idx <= 5 then
                local ck = code_keys[selected_master_idx]
                CODE_PATCHES[ck].enabled = not CODE_PATCHES[ck].enabled
                apply_code_patch(ck)
                verify_live_ram()
            elseif selected_master_idx >= 6 and selected_master_idx <= 11 then
                local a = MASTER_ANCHORS[selected_master_idx - 5]
                a.val = math.max(a.min, a.val - a.step)
                sync_harmonic_companions()
                enforce_coupled_gate_eq(a.id)
                apply_all()
            elseif selected_master_idx == 12 then
                local sc = math.max(0.30, (CODE_PATCHES.ps2_anim_select.blend_scale or 0.80) - 0.05)
                CODE_PATCHES.ps2_anim_select.blend_scale = math.floor(sc * 100 + 0.5) / 100
                apply_code_patch("ps2_anim_select")
                verify_live_ram()
            elseif selected_master_idx == 13 then
                current_preset_idx = current_preset_idx - 1
                if current_preset_idx < 1 then current_preset_idx = #PRESETS end
                apply_preset(current_preset_idx)
            elseif selected_master_idx == 16 then
                delete_active_custom_preset()
            end
        else
            local page_targets = get_expanded_page_targets(expanded_page)
            local t = page_targets[selected_expanded_idx]
            if t then
                local step = (t.default_val > 1.0) and 0.10 or 0.015
                t.val = math.max(0.0, t.val - step)
                enforce_coupled_gate_eq(t.id)
                apply_all()
            end
        end
    end
end

-- ==============================================================================
-- 11. INITIALIZATION & SIDER REGISTRATION
-- ==============================================================================
function M.init(ctx)
    current_ctx = ctx

    -- Setup exact memory map for detected game executable
    setup_addresses(ctx)

    logf("Fox Locomotion Fluidity Module Initializing on %s...", detected_exe)

    -- Load saved config or apply default Preset 2 (Hyper-Responsive)
    load_settings()

    -- Register Sider callbacks
    if ctx and ctx.register then
        ctx.register("overlay_on", M.overlay_on)
        ctx.register("key_down", M.key_down)
    end

    logf("Ready! Presets: [F6] | Custom Tuning: [F9] + [+/-/Arrows] | Mode: [F7] | Save: [F5]")
end

return M
