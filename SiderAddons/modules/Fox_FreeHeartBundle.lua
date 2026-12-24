-- Fox_FreeHeartBundle.lua — FreeHeartEngine Bundle (FHE Organic + ParallelMark + DfLineCap)
-- Auto-bundled composite Sider module (dynamic base, Steam-safe signature guards).
-- Generated: 2026-12-24 17:05:39
-- Members: FreeHeartEngine_Organic.lua, Fox_ParallelMark_0.5.0-test.lua, Fox_DfLineCap.lua

local function _safe_call(fn, ...)
    if type(pcall) == "function" then return pcall(fn, ...) end
    return true, fn(...)
end

local _dyn_base_cache = nil
local function _fl27_dyn_base()
    if _dyn_base_cache then return _dyn_base_cache end
    local f = ffi
    if not f and type(require) == "function" then
        local ok, req = _safe_call(require, "ffi")
        if ok and req then f = req end
    end
    if f and f.cdef and f.C then
        _safe_call(f.cdef, "void* GetModuleHandleA(const char* name);")
        local okh, h = _safe_call(f.C.GetModuleHandleA, nil)
        if okh and h ~= nil then
            local okn, n = _safe_call(function() return tonumber(f.cast("uint64_t", h)) end)
            if okn and n and n > 0x10000 then _dyn_base_cache = n; return n end
        end
    end
    _dyn_base_cache = 0x140000000
    return _dyn_base_cache
end

local _bundle = {}
local _hooks = { display_frame = {}, key_down = {}, overlay_on = {}, set_teams = {}, context_reset = {}, after_set_conditions = {} }
local _sub_ctx_extra = {}
local function _call_init(fn, base_ctx, tag)
    local orig_reg = base_ctx.register
    base_ctx.register = function(evt, cb)
        if _hooks[evt] then
            _hooks[evt][#_hooks[evt] + 1] = { tag = tag, fn = cb }
        else
            orig_reg(evt, cb)
        end
    end
    local ok, err = _safe_call(fn, base_ctx)
    base_ctx.register = orig_reg
    return ok, err
end

-- ================================================================
-- SUBMODULE 1: FreeHeartEngine_Organic.lua
-- ================================================================
local function _load_sub_1()
-- Movement Project | FHE Organic 3.7.3-test | FL27 & Steam PES 2021 exhibition test
-- CPU-only per-team mentality and P1/P3. The existing difficulty adjustments are match-wide.
-- 2 audit, 3 CpuLevel, 4 dynamics, 5 CPU P3 test, 6 preset control, 8 mentality, 9 panel, 0 duel.
-- Pair with FreeHeartEngine/teams.txt, presets.txt and the matching EDIT.
local memory = _G.memory or memory
local ffi = _G.ffi or ffi

-- Safe pcall shim in case Sider Lua sandbox does not expose native pcall
local pcall = pcall or _G.pcall or function(fn, ...)
    local ok, res = true, fn(...)
    return ok, res
end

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
    end)
end

local ok_vq_mbi, vq_mbi = false, nil
if ffi ~= nil then
    ok_vq_mbi, vq_mbi = pcall(ffi.new, "MEMORY_BASIC_INFORMATION")
    if not ok_vq_mbi then vq_mbi = nil end
end
local vq_size = (vq_mbi ~= nil) and ffi.sizeof("MEMORY_BASIC_INFORMATION") or 48

-- Validates that [addr, addr + span) lies within a committed, non-guarded page range
-- before any dynamic heap dereference (prevents Return-to-Menu teardown 0xC0000005 crashes).
local function is_valid_mem(addr, span, need_write)
    if not addr or addr < 0x10000 or addr > 0x7FFFFFFFFFFF then
        return false
    end
    span = span or 8
    if ffi == nil or not ffi.C or not vq_mbi then
        return false
    end
    local cur = addr
    local remaining = span
    while remaining > 0 do
        local ok_vq, ret = pcall(ffi.C.VirtualQuery, ffi.cast("void*", ffi.cast("uint64_t", cur)), vq_mbi, vq_size)
        if not ok_vq then
            vq_mbi = nil
            return false
        end
        if ret == 0 then return false end
        -- MEM_COMMIT = 0x1000
        if tonumber(vq_mbi.State) ~= 0x1000 then return false end
        local prot = tonumber(vq_mbi.Protect) or 0
        -- Disallow PAGE_NOACCESS (0x01) and PAGE_GUARD (0x100)
        if prot == 0 or (prot % 256) == 0x01 or (math.floor(prot / 0x100) % 2) == 1 then
            return false
        end
        if need_write then
            local low = prot % 256
            if low ~= 0x04 and low ~= 0x08 and low ~= 0x40 and low ~= 0x80 then
                return false
            end
        end
        local reg_base = tonumber(ffi.cast("uint64_t", vq_mbi.BaseAddress)) or 0
        local reg_size = tonumber(vq_mbi.RegionSize) or 0
        local reg_end = reg_base + reg_size
        if reg_end <= cur then return false end
        local covered = reg_end - cur
        if covered >= remaining then
            return true
        end
        cur = reg_end
        remaining = remaining - covered
    end
    return true
end

local function numeric_address(value)
    if not value then return nil end
    if type(value) == "number" then return value end
    local direct = tonumber(value)
    if direct then return direct end
    if ffi ~= nil then
        return tonumber(ffi.cast("uint64_t", value))
    end
    local packed = memory.pack("u64", value)
    if not packed then return nil end
    return tonumber(memory.unpack("u64", packed))
end

local function alloc_near(target, size, exe_base)
    if ffi == nil then return nil end
    target = numeric_address(target)
    if not target then return nil end
    local GRAN = 0x10000
    -- Probe just below module image base first (hits free low-adjacent page in 1-2 syscalls)
    local img_b = numeric_address(exe_base) or target
    local img_aligned = img_b - (img_b % GRAN)
    for i = 1, 512 do
        local a = img_aligned - (i * GRAN)
        if a > 0x10000 and math.abs(a - target) < 0x70000000 then
            local p = ffi.C.VirtualAlloc(
                ffi.cast("void*", ffi.cast("uint64_t", a)),
                size, 0x3000, 0x40)
            if p ~= nil and tonumber(ffi.cast("uint64_t", p)) ~= 0 then
                local num = tonumber(ffi.cast("uint64_t", p))
                if math.abs(num - target) < 0x70000000 then
                    return num
                end
            end
        end
    end
    -- Fallback scan above PE sections within +/-1.75GB (capped at 1024 syscalls)
    local hi_base = img_aligned + 0x04000000
    for i = 0, 1023 do
        local a = hi_base + (i * GRAN)
        if math.abs(a - target) < 0x70000000 then
            local p = ffi.C.VirtualAlloc(
                ffi.cast("void*", ffi.cast("uint64_t", a)),
                size, 0x3000, 0x40)
            if p ~= nil and tonumber(ffi.cast("uint64_t", p)) ~= 0 then
                local num = tonumber(ffi.cast("uint64_t", p))
                if math.abs(num - target) < 0x70000000 then
                    return num
                end
            end
        end
    end
    return nil
end

local M = { version = "3.7.3-test FL27+Steam" }
_G.FREEHEARTENGINE_ORGANIC = M

local current_ctx = nil

-- Environment & Runtime State
local detected_env = "detecting"
local detected_name = "Detecting Executable..."
local base_addr = nil
local table_base = nil
local has_vanilla_backup = false
local is_initialized = false
local engine_enabled = true
local duel_neutralizer_enabled = true   -- ON by default: removes Konami scripted 50/50 duel penalty


local legend_ai_fix1_active = false
local legend_ai_fix2_active = false
local div_zero_guard_active = false

-- Teams Database & Tactical Styles
local teams_db = {}
local STYLE_NAMES = {
    [1] = "Possession (Tiki-Taka)",
    [2] = "High Press (Heavy Metal)",
    [3] = "Counterattack (Direct)",
    [4] = "Balanced (Pragmatic)",
    [5] = "Direct Play (Target Man)",
    [6] = "Low Block (Catenaccio)",
}

-- Konami Concept Arrange Enums (PLAY_DATA_GAME_PLAN_CONCEPT_ARRANGE_*)
local CONCEPT = {
    NONE           = 0,
    WIDE_POS       = 1,
    PUSH_UP_SB     = 2,
    FLOW_TO_SIDE   = 3,
    TIQUITACA      = 4,
    FALSO_9        = 5,
    CROSS_ORIENTED = 6,
    FALSO_LATERAL  = 7,
    DEFENSIVE      = 8,
    FALSE_WING     = 9,
    HARD_MARK      = 10,
    COUNTER        = 13,
    GEGENPRESS     = 14,
    WINGBACK       = 15,
}

local CONCEPT_NAMES = {
    [0]  = "None",
    [1]  = "Wide Possession",
    [2]  = "Attacking Fullbacks",
    [3]  = "Wing Rotation",
    [4]  = "Tiki-Taka",
    [5]  = "False 9",
    [6]  = "Centering Targets",
    [7]  = "False Fullbacks",
    [8]  = "Deep Defensive Line",
    [9]  = "Hug The Touchline",
    [10] = "Tight Marking",
    [13] = "Counter Target",
    [14] = "Gegenpress",
    [15] = "Wing Back",
}

-- Tactical SubConcept Presets (Mapped from teams.txt ProfileID + Concept IDs)
local SUBCONCEPT_PRESETS = {
    [1] = {
        name = "Tiki-Taka & Inverted Wingbacks",
        atk1 = "Tiki-Taka (Triangle Pass & Go)",
        atk2 = "False Fullbacks (Innerlap)",
        def1 = "Gegenpress (Transition Chase)",
        def2 = "Tight Marking (Central Trap)",
        atk1_id = CONCEPT.TIQUITACA, atk2_id = CONCEPT.FALSO_LATERAL,
        def1_id = CONCEPT.GEGENPRESS, def2_id = CONCEPT.HARD_MARK,
        desc = "Short passing triangles, inverted fullbacks, counter-press on loss."
    },
    [2] = {
        name = "High Press & Heavy Metal",
        atk1 = "Attacking Fullbacks (High Overlap)",
        atk2 = "Wing Rotation (Vertical Overload)",
        def1 = "Gegenpress (Forecheck Swarm)",
        def2 = "Tight Marking (Double Press)",
        atk1_id = CONCEPT.PUSH_UP_SB, atk2_id = CONCEPT.FLOW_TO_SIDE,
        def1_id = CONCEPT.GEGENPRESS, def2_id = CONCEPT.HARD_MARK,
        desc = "High defensive line, aggressive Gegenpress, rapid vertical transitions."
    },
    [3] = {
        name = "Direct Counter & Mid/Low Block",
        atk1 = "Wing Rotation (Channel Break)",
        atk2 = "Hug The Touchline (Weak-Side Outlet)",
        def1 = "Deep Defensive Line (Compact Block)",
        def2 = "Counter Target (Spring Transition)",
        atk1_id = CONCEPT.FLOW_TO_SIDE, atk2_id = CONCEPT.FALSE_WING,
        def1_id = CONCEPT.DEFENSIVE, def2_id = CONCEPT.COUNTER,
        desc = "Absorbs pressure in a compact block and springs fast wide counters."
    },
    [4] = {
        name = "Balanced Structure",
        atk1 = "Wide Possession (Triangles & Support)",
        atk2 = "Attacking Fullbacks (Balanced Overlap)",
        def1 = "Tight Marking (Mid-Block Screen)",
        def2 = "Gegenpress (Controlled Recovery)",
        atk1_id = CONCEPT.WIDE_POS, atk2_id = CONCEPT.PUSH_UP_SB,
        def1_id = CONCEPT.HARD_MARK, def2_id = CONCEPT.GEGENPRESS,
        desc = "Disciplined shape, adaptable build-up, measured pressing triggers."
    },
    [5] = {
        name = "Target Man & Direct Long Ball",
        atk1 = "Centering Targets (Box Aerials)",
        atk2 = "False 9 / Target Layoff",
        def1 = "Counter Target (Target Outlet)",
        def2 = "Deep Defensive Line (Second-Ball Shield)",
        atk1_id = CONCEPT.CROSS_ORIENTED, atk2_id = CONCEPT.FALSO_9,
        def1_id = CONCEPT.COUNTER, def2_id = CONCEPT.DEFENSIVE,
        desc = "Direct service to focal strikers, second-ball swarm, early crosses."
    },
    [6] = {
        name = "Ultra Low Block & Catenaccio",
        atk1 = "Hug The Touchline (Relief Channels)",
        atk2 = "Wing Back (5-Back Transition)",
        def1 = "Deep Defensive Line (Box Packing)",
        def2 = "Counter Target (GK Outlet)",
        atk1_id = CONCEPT.FALSE_WING, atk2_id = CONCEPT.NONE,
        def1_id = CONCEPT.DEFENSIVE, def2_id = CONCEPT.COUNTER,
        desc = "Deep containment block, box packing, central lane denial."
    }
}

-- Match State & Dual Team Data
local match_time = 0
local match_period = 1
local home_id = nil
local away_id = nil
local home_score = 0
local away_score = 0
local DEFAULT_TEAM_INFO = {
    profile = 4, ovr = 75, support_range = 5, compactness = 5,
    def_line = 5, atk_style = 0, def_style = 0, pressing = 0, atk_area = 0
}
local home_info = DEFAULT_TEAM_INFO
local away_info = DEFAULT_TEAM_INFO

local home_profile_id = 4
local away_profile_id = 4
local home_ovr = 75
local away_ovr = 75
local live_ovr_resolved = false
local home_style_name = "Balanced (Pragmatic)"
local away_style_name = "Balanced (Pragmatic)"
local home_mentality = 2 -- 0=Full Blue, 1=Blue, 2=Green, 3=Red, 4=Full Red
local away_mentality = 2
local home_quick_preset = 0 -- 0=P1 Main, 1=P2 Defensive, 2=P3 Attacking
local away_quick_preset = 0
local home_preset_last_min = -99
local away_preset_last_min = -99
local home_opp_red_since = -1
local home_opp_blue_since = -1
local away_opp_red_since = -1
local away_opp_blue_since = -1
local home_live_sc = { atk1 = 0, atk2 = 0, def1 = 0, def2 = 0 }
local away_live_sc = { atk1 = 0, atk2 = 0, def1 = 0, def2 = 0 }
local home_ctx_cached = nil
local away_ctx_cached = nil
local in_active_match = false
local mgr_seen_live_in_match = false
local last_update_min = -1
local last_update_period = -1
local last_update_diff = -1
local match_state_dirty = true
local current_difficulty = nil
local last_frame_tick_clock = 0
local frame_counter = 0

-- ==============================================================================
-- 1. ADDRESS REPOSITORY & ENVIRONMENT CONFIGURATION
-- ==============================================================================
local ENV_CONFIGS = {
    fl27 = {
        name = "SP Football Life 2027 / FL26 / CPY (FL_2027.exe)",
        duel_rva = 0x5032A0,
        duel_sig = "\xF3\x41\x0F\x59\xF9", -- mulss xmm7, xmm9
        cpulevel_getter_rva = 0xA603C0,
        table_rva = 0x2645A40,
        mgr_ptr_rva = 0x36F3DC8,
        fix1_rva = 0x1FCDE5D,
        fix2_rva = 0x1FC09D0,
        div0_rva = 0x628747,
        install35_rva = 0x4F86D7,
        shot_rvas = {
            Gate1_dot064  = 0x21215CC,
            Gate2a_dot081 = 0x2121861,
            Gate2b_dot081 = 0x212202C,
            Gate3_dist16  = 0x2121DEE,
            Gate4_ang40   = 0x2121EB0,
            Gate5_ang70   = 0x2121CBF,
        },
        owners_vt = 0x2597558,
        slot_vt = 0x2596CD8,
        state_vt = 0x25969B8,
        pm_vt = 0x259B150,
        ball_vt = 0x259AFB0,
        ai_vt = 0x259D590,
        pass_sites = {
            {0x2125E02,"\xf3\x44\x0f\x10\x35\xd1\x5f\x47\x00",0x259BDE4,"\x00\x00\x20\x40"},
            {0x21262B4,"\xf3\x0f\x10\x35\x70\xbf\x46\x00",0x259BDEC,"\x00\x00\xc0\x40"},
            {0x212626D,"\xf3\x0f\x10\x35\x7f\x5b\x47\x00",0x259D60C,"\x00\x00\x10\x41"},
            {0x21262FE,"\xf3\x0f\x10\x35\x5e\x5f\x46\x00",0x25A1FF4,"\x00\x00\x90\x40"},
        },
        home_ctx_off = 0x1928,
        away_ctx_off = 0x1950,
        mentality_off = 0xB8A4,
        auto_change_off = 0xA26D,
        preset_enable_off = 0xA270,
        quick_preset_off = 0x8E08,
    },
    steam = {
        name = "Steam PES 2021 (Official 1.07.01 / 1.07.02)",
        duel_rva = 0x5032D4,
        duel_sig = "\xF3\x41\x0F\x59\xF9", -- mulss xmm7, xmm9
        cpulevel_getter_rva = 0xA60550,
        table_rva = 0x264AB10,
        mgr_ptr_rva = 0x36FBFC8,
        fix1_rva = 0x1FD2BAD,
        fix2_rva = 0x1FC5810,
        div0_rva = 0x628B67,
        install35_rva = 0x4F8927,
        shot_rvas = {
            Gate1_dot064  = 0x212626C,
            Gate2a_dot081 = 0x2126501,
            Gate2b_dot081 = 0x2126CCC,
            Gate3_dist16  = 0x2126A8E,
            Gate4_ang40   = 0x2126B50,
            Gate5_ang70   = 0x212695F,
        },
        owners_vt = 0x259C638, -- CursorInfoRef@registry@match@@
        slot_vt = 0x259BDB8,   -- TeamAIInfoRef@registry@match@@
        state_vt = 0x259BA98,  -- MatchInfoRef@registry@match@@
        pm_vt = 0x25A0230,     -- PlayerMoveRef@registry@match@@
        ball_vt = 0x25A0090,   -- BallInfoRef@registry@match@@
        ai_vt = 0x25A2670,     -- AnalyzeInfoRef@registry@match@@
        pass_sites = {
            {0x212AAA2,"\xf3\x44\x0f\x10\x35\x11\x64\x47\x00",0x25A0EC4,"\x00\x00\x20\x40"}, -- 1.5 -> 2.5f
            {0x212AF54,"\xf3\x0f\x10\x35\xa0\xc3\x46\x00",0x25A0ECC,"\x00\x00\xc0\x40"}, -- 5.0 -> 6.0f
            {0x212AF0D,"\xf3\x0f\x10\x35\xbf\x5f\x47\x00",0x25A26EC,"\x00\x00\x10\x41"}, -- 8.0 -> 9.0f
            {0x212AF9E,"\xf3\x0f\x10\x35\xbe\x62\x46\x00",0x25A70D4,"\x00\x00\x90\x40"}, -- 3.0 -> 4.5f
        },
        home_ctx_off = 0x1928,
        away_ctx_off = 0x1950,
        mentality_off = 0xB8A4,
        auto_change_off = 0xA26D,
        preset_enable_off = 0xA270,
        quick_preset_off = 0x8E08,
    }
}

local function clone_cfg(src)
    local dst = {}
    for k, v in pairs(src) do dst[k] = v end
    return dst
end

local active_cfg = clone_cfg(ENV_CONFIGS.fl27)
local resolved_duel_addr = nil
local steam_shifted = false

-- Row mapping for the 34-row CpuLevel table (verified against FL_2027.exe & cpuLevel.o)
-- Numeric rows read via A603C0 (GetCpuLevelFloat): 0, 2, 11, 12, 13, 32
-- Switch rows read via A604D0 (fabs(v) > 2^-23):
--   3, 4, 5, 6, 7, 8, 9, 10, 14, 15, 16, 17, 20, 21, 22, 28, 29, 30, 31, 33
local ROW_MAP = {
    GkWaitMult          = 0,  -- Float (slot0=1): [4.0..0.5] player/gk wait multiplier (4FE59A)
    DefPosInterval      = 2,  -- Int ticks (slot0=0): [60..0] defensive position refresh interval (6286CF)
    MarkCoverSwitch     = 3,  -- Switch (slot0=0): [1..1] marking & cover assignments (534B4E)
    PressDelaySwitch    = 6,  -- Switch (slot0=0): [0,0,1..1] press/delay restriction bypass (53729F)
    DefMarkDistBias     = 11, -- Float (slot0=1): [4.0..0.0] team/defenceMark target distance add (6249DE)
    ActionDelayAdd      = 12, -- Float (slot0=1): [2.0..0.0] ActionDelay adjustment (96B07A)
    DefMarkCap          = 13, -- Float (slot0=1): [30..100] team/defenceMark calc ceiling (62241B)
    WaitTimeAdd         = 32, -- Float (slot0=1): [10.0..0.0] (rate/48)*row wait-time add (4FE579, 502E60)
}

local DIFFICULTY_NAMES = {
    [0] = "Beginner",
    [1] = "Amateur",
    [2] = "Regular",
    [3] = "Professional",
    [4] = "Top Player",
    [5] = "Superstar",
    [6] = "Legend"
}

local MENTALITY_NAMES = {
    [0] = "FULL BLUE (Ultra-Defensive)",
    [1] = "BLUE (Defensive)",
    [2] = "GREEN (Neutral / Balanced)",
    [3] = "RED (Attacking)",
    [4] = "FULL RED (All-Out Attack)"
}

local MENTALITY_TAGS = {
    [0] = "[FULL BLUE]",
    [1] = "[BLUE]",
    [2] = "[NEUTRAL]",
    [3] = "[RED]",
    [4] = "[FULL RED]"
}

-- ==============================================================================
-- 2. UTILITY & MEMORY HELPERS
-- ==============================================================================
local function safe_hex(v)
    if not v then return "0x0" end
    if type(v) == "string" then return v end
    if memory and memory.hex then
        local ok, s = pcall(memory.hex, v)
        if ok and s then return tostring(s) end
    end
    local n = numeric_address(v)
    if type(n) == "number" then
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
        log("[FHE-ORGANIC] " .. res)
    else
        local parts = { "[FHE-ORGANIC]" }
        for i = 1, #safe_args do
            table.insert(parts, tostring(safe_args[i]))
        end
        log(table.concat(parts, " | "))
    end
end

local function get_base()
    if memory and memory.base_address then
        return memory.base_address
    end
    local info = memory and memory.get_process_info and memory.get_process_info()
    if info and info.modules and #info.modules > 0 then
        return info.modules[1].start
    end
    return 0x140000000
end

-- ==============================================================================
-- 3. ENVIRONMENT RESOLUTION & TABLE DETECTION
-- ==============================================================================
local function detect_environment(ctx)
    base_addr = get_base()
    steam_shifted = false

    local exe_hint = ""
    if ctx and ctx.exe_name then
        exe_hint = string.lower(ctx.exe_name)
    elseif sider and sider.exe_name then
        exe_hint = string.lower(sider.exe_name)
    else
        local info = memory.get_process_info and memory.get_process_info()
        if info and info.name then
            exe_hint = string.lower(info.name)
        elseif info and info.modules and #info.modules > 0 and info.modules[1].name then
            exe_hint = string.lower(info.modules[1].name)
        end
    end

    -- Distinctive instruction bytes & 16-byte 34-Row table probes
    local tbl_sig  = "\x01\x00\x00\x00\x00\x00\x80\x40\x00\x00\x60\x40\x00\x00\x40\x40"
    local st_depth = memory.read(base_addr + 0x5FAA23, 5)
    local fl_depth = memory.read(base_addr + 0x5FA5E3, 5)
    local st_tbl   = memory.read(base_addr + ENV_CONFIGS.steam.table_rva, 16)
    local fl_tbl   = memory.read(base_addr + ENV_CONFIGS.fl27.table_rva, 16)

    -- Duel instruction bytes probe (with AOB fallback for shifted Steam 1.07.02)
    local steam_duel = base_addr + ENV_CONFIGS.steam.duel_rva
    local fl_duel = base_addr + ENV_CONFIGS.fl27.duel_rva
    local steam_check = memory.read(steam_duel, 5)
    local fl_check = memory.read(fl_duel, 5)

    local duel_ctx_sig = "\x0F\x84\x12\x01\x00\x00\xF3\x41\x0F\x59\xF9\xE9\x08\x01\x00\x00"
    local duel_nop_sig = "\x0F\x84\x12\x01\x00\x00\x90\x90\x90\x90\x90\xE9\x08\x01\x00\x00"
    local dyn_duel = nil
    if st_depth ~= "\xE8\xB8\x5C\x46\x00" and fl_depth ~= "\xE8\x58\x5D\x46\x00" and memory.search then
        local ok_d, df = pcall(memory.search, duel_ctx_sig, base_addr + 0x4F0000, base_addr + 0x530000)
        if not ok_d or not df then
            ok_d, df = pcall(memory.search, duel_nop_sig, base_addr + 0x4F0000, base_addr + 0x530000)
        end
        if ok_d and df then dyn_duel = numeric_address(df) + 6 end
    end

    -- Check FL27 fast path first (unchanged behavior for FL_2027.exe)
    if fl_depth == "\xE8\x58\x5D\x46\x00" or fl_tbl == tbl_sig or (fl_check and fl_check == ENV_CONFIGS.fl27.duel_sig) or string.find(exe_hint, "fl_20") or string.find(exe_hint, "start") then
        detected_env = "fl27"
        active_cfg = clone_cfg(ENV_CONFIGS.fl27)
        resolved_duel_addr = fl_duel
        detected_name = active_cfg.name
        logf("Environment Confirmed: %s (Base: %s, Duel: %s)", detected_name, safe_hex(base_addr), safe_hex(resolved_duel_addr))
        return true
    end

    -- Check Steam PES 2021 direct fast path (1.07.01 / exact extracted EXE)
    if st_depth == "\xE8\xB8\x5C\x46\x00" or st_tbl == tbl_sig or (steam_check and steam_check == ENV_CONFIGS.steam.duel_sig) or string.find(exe_hint, "pes2021") then
        detected_env = "steam"
        active_cfg = clone_cfg(ENV_CONFIGS.steam)
        local direct_ok = (st_depth == "\xE8\xB8\x5C\x46\x00" and st_tbl == tbl_sig and steam_check == ENV_CONFIGS.steam.duel_sig)
        if not direct_ok then steam_shifted = true end
        resolved_duel_addr = (direct_ok and steam_duel) or dyn_duel or steam_duel
        detected_name = active_cfg.name
        logf("Environment Confirmed: %s (Base: %s, Duel: %s%s)", detected_name, safe_hex(base_addr), safe_hex(resolved_duel_addr), steam_shifted and ", shifted-AOB" or "")
        return true
    end

    -- Dynamic Steam 1.07.02 fallback: Sider 7.4.1 omits ctx.exe_name and 1.07.02 shifts RVAs (e.g. duel +0x6E0)
    if dyn_duel then
        detected_env = "steam"
        active_cfg = clone_cfg(ENV_CONFIGS.steam)
        steam_shifted = true
        resolved_duel_addr = dyn_duel
        detected_name = active_cfg.name .. " (Dynamic 1.07.02)"
        logf("Environment Confirmed: %s (Base: %s, Duel: %s, Delta: +0x%X)", detected_name, safe_hex(base_addr), safe_hex(resolved_duel_addr), dyn_duel - steam_duel)
        return true
    end

    -- Secondary dynamic Steam fallback (if another mod already modified duel bytes)
    if memory.search then
        local ok_s, s1 = pcall(memory.search, "\x83\xfa\x02\x77\x02\x89\x11\xc3", base_addr + 0x860000, base_addr + 0x930000)
        if ok_s and s1 then
            detected_env = "steam"
            active_cfg = clone_cfg(ENV_CONFIGS.steam)
            steam_shifted = true
            resolved_duel_addr = steam_duel
            detected_name = active_cfg.name .. " (Dynamic AOB)"
            logf("Environment Confirmed: %s (Base: %s, sig1: %s)", detected_name, safe_hex(base_addr), safe_hex(numeric_address(s1)))
            return true
        end
    end

    -- Fallback to Steam PES 2021 as primary default
    detected_env = "steam"
    active_cfg = clone_cfg(ENV_CONFIGS.steam)
    resolved_duel_addr = steam_duel
    detected_name = active_cfg.name .. " (Default)"
    logf("Environment Defaulted: %s (Base: %s, Duel: %s)", detected_name, safe_hex(base_addr), safe_hex(resolved_duel_addr))
    return false
end

local function resolve_table_address()
    if table_base then return table_base end
    local base = base_addr or get_base()

    local aob_r0 = "\x01\x00\x00\x00\x00\x00\x80\x40\x00\x00\x60\x40\x00\x00\x40\x40"
    local aob_r1 = "\x01\x00\x00\x00\x00\x00\x80\x40"
    local function is_real_table(addr)
        return memory.read(addr, 16) == aob_r0 and memory.read(addr + 32, 8) == aob_r1
    end

    local direct_addr = base + active_cfg.table_rva
    if is_real_table(direct_addr) then
        table_base = direct_addr
        logf("Verified 34-Row Table Base at RVA 0x%X (%s)", active_cfg.table_rva, safe_hex(table_base))
        return table_base
    end

    if memory.search then
        local pos = base + 0x2500000
        local hi  = base + 0x2850000
        for _ = 1, 8 do
            local found = memory.search(aob_r0, pos, hi)
            if not found then break end
            if is_real_table(found) then
                table_base = found
                logf("AOB Found Verified 34-Row Table Base at %s", safe_hex(table_base))
                return table_base
            end
            pos = found + 4
        end
    end

    logf("WARNING: Could not resolve 34-row table address yet.")
    return nil
end

-- CpuLevel is shared by the entire match. Only numeric rows have tunable
-- magnitudes. Preserve every switch (including the native tier split on
-- PressDelaySwitch), unknown row, slot-zero flag and Beginner–Regular value.
local CPU = {
    enabled=true, status="native", original={}, written={},
    numeric={0,2,11,12,13,32},
    switches={3,4,5,6,7,8,9,10,14,15,16,17,20,21,22,28,29,30,31,33},
    unknown={1,18,19,23,24,25,26,27}
}

-- Timing floors and marking ceilings, Professional through Legend.
-- Each column is anchored separately. Shorter waits and closer marking
-- must never exceed the native ability of that tier.
CPU.curve = {
    [ROW_MAP.GkWaitMult]      = {2.10,1.64,1.19,0.84},
    [ROW_MAP.DefPosInterval]  = {15,13,7,4},
    [ROW_MAP.DefMarkDistBias] = {1.66,1.16,0.57,0.34},
    [ROW_MAP.ActionDelayAdd]  = {0.78,0.62,0.50,0.40},
    [ROW_MAP.DefMarkCap]      = {87,90,92,94},
    [ROW_MAP.WaitTimeAdd]     = {4.40,3.85,2.80,2.00},
}

function CPU.backup()
    if has_vanilla_backup then return true end
    if not table_base then return false end
    local snapshot={}
    for r=0,33 do
        local bytes=memory.read(table_base+r*32,32)
        if not bytes or #bytes~=32 then
            logf("CpuLevel: incomplete row %d, no tuning",r)
            return false
        end
        snapshot[r]=bytes
        if CPU.curve[r] then
            local prev
            for slot=1,7 do
                local v=memory.unpack("f",bytes:sub(slot*4+1,slot*4+4))
                if not v or not (v>=0 and v<=100) or
                   (prev and ((r==ROW_MAP.DefMarkCap and v<prev) or
                              (r~=ROW_MAP.DefMarkCap and v>prev))) then
                    logf("CpuLevel: unexpected row %d slot %d, no tuning",r,slot)
                    return false
                end
                prev=v
            end
        end
    end
    CPU.original=snapshot
    has_vanilla_backup=true
    logf("CpuLevel: captured 34 rows. 6 numeric, 20 native switches, 8 protected. Slots 4-7 only.")
    return true
end

-- Explicit diagnostic only. Never interpret an unknown row as a tuning knob.
function CPU.audit()
    if not has_vanilla_backup then
        logf("CpuLevel: no valid snapshot")
        return
    end
    local labels={}
    for _,r in ipairs(CPU.unknown) do labels[r]="unmapped" end
    for _,r in ipairs(CPU.switches) do labels[r]="switch" end
    for name,r in pairs(ROW_MAP) do labels[r]=name end
    logf("CpuLevel %s | %s | %s",DIFFICULTY_NAMES[current_difficulty] or "?",CPU.status,CPU.key or "-")
    for r=0,33 do
        local live=memory.read(table_base+r*32,32)
        if live and #live==32 then
            local before=CPU.original[r]
            local values={}
            for slot=1,7 do
                local i=slot*4+1
                local a,b=before:sub(i,i+3),live:sub(i,i+3)
                local function show(bytes)
                    if labels[r]=="unmapped" then
                        return string.format("%02X%02X%02X%02X",bytes:byte(1,4))
                    end
                    return string.format("%.3f",memory.unpack("f",bytes))
                end
                values[slot]=a==b and show(a) or show(a).."->"..show(b)
            end
            logf("CpuLevel %02d %s | %s%s",r,labels[r],table.concat(values," "),
                live:sub(1,4)~=before:sub(1,4) and " | FLAG CHANGED" or "")
        else
            logf("CpuLevel %02d unreadable",r)
        end
    end
end

-- ==============================================================================
-- 4. ANTI-SCRIPTING & DUEL PENALTY NEUTRALIZATION
-- ==============================================================================
local DUEL_ORIG = "\xF3\x41\x0F\x59\xF9" -- mulss xmm7, xmm9
local DUEL_NOP  = "\x90\x90\x90\x90\x90" -- nop nop nop nop nop

local function apply_duel_neutralizer(enable)
    if not resolved_duel_addr then return false end
    local cur = memory.read(resolved_duel_addr, 5)
    if not cur then return false end

    if enable then
        if cur == DUEL_NOP then return true end
        if cur == DUEL_ORIG then
            memory.write(resolved_duel_addr, DUEL_NOP)
            local verified = (memory.read(resolved_duel_addr, 5) == DUEL_NOP)
            logf("Duel Penalty Neutralizer -> %s", verified and "ENABLED (Organic Physics)" or "FAILED")
            return verified
        end
    else
        if cur == DUEL_ORIG then return true end
        if cur == DUEL_NOP then
            memory.write(resolved_duel_addr, DUEL_ORIG)
            local verified = (memory.read(resolved_duel_addr, 5) == DUEL_ORIG)
            logf("Duel Penalty Neutralizer -> %s (Vanilla Restored)", verified and "RESTORED" or "FAILED")
            return verified
        end
    end
    return false
end

-- ==============================================================================
-- 5. SLOT-PRESERVING TABLE TUNING (Preserves Tier Separation & Protected Rows)
-- ==============================================================================
local function clamp(v, lo, hi)
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

-- The saved EDIT sliders are the main signal. Profile IDs supply a small
-- bias so custom databases with different profile conventions still work.
--                       press, cover, directness
CPU.style = {
    { 0.04, 0.00,-0.16}, -- possession
    { 0.16,-0.06, 0.03}, -- high press
    {-0.04, 0.06, 0.12}, -- counter
    { 0.00, 0.00, 0.00}, -- balanced
    {-0.03, 0.00, 0.16}, -- direct
    {-0.16, 0.14,-0.04}, -- low block
}

-- Outfield role weights indexed by the EDIT role code (CB through CF).
CPU.roleDepth={-0.30,-0.19,-0.19,-0.24,0,0.05,0.05,0.22,0.36,0.36,0.32,0.50}

function CPU.identity(info,x)
    local bias=CPU.style[info.profile] or CPU.style[4]
    local intent=(x.level-2)/2
    -- Only trust an observed, paired preset. P3 may add cover rather
    -- than forwards. A pending request never changes the row values.
    local shape,width=0,0
    if x.roles then
        -- Sorted role codes from presets.txt. A supporting SS or AMF
        -- commits less depth than another CF. Wide outlets stretch cover.
        for code in x.roles:gmatch("%x") do
            local role=tonumber(code,16)
            shape=shape+(CPU.roleDepth[role] or 0)
            if role==6 or role==7 or role==9 or role==10 then width=width+1 end
        end
        shape=clamp(shape,-1,1)
        width=clamp(width/4,0,1)
    end
    local press=0.40*(1-info.pressing)+0.20*(1-info.def_style)
        +0.35*info.def_line/10+bias[1]+0.09*intent+0.05*shape
    local cover=0.65*info.compactness/10+0.20*info.def_style
        +0.10*(1-info.def_line/10)+bias[2]-0.08*intent-0.08*shape-0.04*width
    local direct=0.44*info.support_range/10+0.30*(1-info.atk_style)
        +0.09*(1-info.atk_area)+bias[3]+0.12*intent+0.09*shape+0.04*width
    return {press=clamp(press,0,1),cover=clamp(cover,0,1),direct=clamp(direct,0,1)}
end

-- Higher press trades faster defensive updates for a looser block.
-- More direct teams release sooner, but retain a minimum action delay.
-- No score, time, OVR, random wave or comeback multiplier enters this path.
function CPU.value(r,slot,native,attack,defence,box)
    if slot<4 or slot>7 or not CPU.curve[r] then return native end
    local v=CPU.curve[r][slot-3]
    local press,cover,pace=defence.press-0.5,defence.cover-0.5,attack.direct-0.5
    local ad=current_ctx and current_ctx.fox_adapt
    local desp=ad and ad.desperation or 0
    local preact=ad and ad.press_react or 0
    local wreact=ad and ad.wing_react or 0
    if r==ROW_MAP.GkWaitMult then
        if box then return native end
        -- Keep goalkeeper timing independent of outfield tactics.
    elseif r==ROW_MAP.DefPosInterval then
        v=math.floor(v-3*press-2*preact+0.5)
    elseif r==ROW_MAP.DefMarkDistBias then
        v=v-0.22*cover+0.10*press-0.14*wreact
        if box then v=v-0.06 end
    elseif r==ROW_MAP.ActionDelayAdd then
        v=v-0.16*pace-0.22*desp
    elseif r==ROW_MAP.DefMarkCap then
        return math.min(native,v+3*cover-press+1.5*wreact)
    elseif r==ROW_MAP.WaitTimeAdd then
        v=v-0.60*pace-0.38*press-1.15*desp
    end
    return math.max(native,v)
end

-- Restore only bytes we own. A different mod may be using this table.
function CPU.restore()
    for _,r in ipairs(CPU.numeric) do
        local old=CPU.written[r]
        if old then
            local addr=table_base+r*32+16
            local native=CPU.original[r]:sub(17)
            if memory.read(addr,16)==old then memory.write(addr,native) end
            if memory.read(addr,16)~=native then
                CPU.fault=true
                logf("CpuLevel: row %d changed or failed to restore, check Sider mods and restart",r)
            end
            CPU.written[r]=nil
        end
    end
    CPU.key=nil
    CPU.status=CPU.fault and "conflict" or "native"
end

function CPU.apply(attack,defence,box)
    for _,r in ipairs(CPU.numeric) do
        local native=CPU.original[r]:sub(17)
        local parts={}
        for i=1,4 do
            local raw=native:sub(i*4-3,i*4)
            local v=CPU.value(r,i+3,memory.unpack("f",raw),attack,defence,box)
            parts[i]=memory.pack("f",v)
        end
        local bytes=table.concat(parts)
        local addr=table_base+r*32+16
        local expected=CPU.written[r] or native
        if memory.read(addr,16)~=expected then return false,r end
        if bytes~=expected then
            memory.write(addr,bytes)
            if memory.read(addr,16)~=bytes then return false,r end
            CPU.written[r]=bytes~=native and bytes or nil
        end
    end
    return true
end

-- ==============================================================================
-- 6. TEAMS DATABASE LOADER (teams.txt)
-- ==============================================================================
local function load_teams_db()
    local sdir = (current_ctx and current_ctx.sider_dir) or ""
    if sdir ~= "" then
        sdir = sdir:gsub("[\\/]+$", "") .. "\\"
    end
    local candidates = {
        sdir .. "modules\\teams.txt",
        sdir .. "modules\\FreeHeartEngine\\teams.txt",
        sdir .. "teams.txt",
        "modules\\teams.txt",
        "modules\\FreeHeartEngine\\teams.txt",
        ".\\modules\\teams.txt",
        ".\\modules\\FreeHeartEngine\\teams.txt",
        ".\\teams.txt",
    }

    local f = nil
    for _, p in ipairs(candidates) do
        f = io.open(p, "r")
        if f then break end
    end

    if not f then
        logf("teams.txt not found (dynamic inference will be used).")
        return
    end

    local count = 0
    for line in f:lines() do
        if line:sub(1,1) ~= ";" then
            local tid, pid, ovr, s_range, comp, d_line, a_style, d_style, press, a_area =
                line:match("(%d+)%s*=%s*(%d+)%s*,%s*(%d+)%s*,%s*(%d+)%s*,%s*(%d+)%s*,%s*(%d+)%s*,%s*(%d+)%s*,%s*(%d+)%s*,%s*(%d+)%s*,%s*(%d+)")
            if tid then
                count = count + 1
                teams_db[tonumber(tid)] = {
                    profile = tonumber(pid),
                    ovr = tonumber(ovr),
                    support_range = tonumber(s_range),
                    compactness = tonumber(comp),
                    def_line = tonumber(d_line),
                    atk_style = tonumber(a_style),
                    def_style = tonumber(d_style),
                    pressing = tonumber(press),
                    atk_area = tonumber(a_area)
                }
            end
        end
    end
    f:close()
    logf("Loaded %d teams from teams.txt database.", count)
end

local function get_team_info(tid)
    local t = teams_db[tid]
    if not t then
        return {
            profile = 4,
            ovr = 75,
            support_range = 5,
            compactness = 5,
            def_line = 5,
            atk_style = 0,
            def_style = 0,
            pressing = 0,
            atk_area = 0
        }
    end
    return t
end

-- ==============================================================================
-- 7. NATIVE MATCH MANAGER & TEAM CONTEXT RESOLVER
-- ==============================================================================
local resolved_mgr_ptr_addr = nil
-- Supports paired EDIT plans (presets.txt) and universal live-EDIT mode (any EDIT00000000). No formation construction in memory.
local H={plans={},edit_mode="paired",show=true,levels=true,quick=true,preview=false,ready=false,note="Waiting for match",sides={}}
function H.load(ctx)
    local path=(ctx.sider_dir or ""):gsub("[\\/]+$","")
    if path~="" then path=path.."\\" end
    local count=0
    local f=io.open(path.."modules\\FreeHeartEngine\\presets.txt","r")
    if f then
        for l in f:lines() do
            local id,p,q,r,s=l:match("^(%d+)=([%d%-]+),([%d%-]+),(%x+),(%x+)%s*$")
            id=tonumber(id)
            if id and not H.plans[id] and teams_db[id] and #r==11 and #s==11 and r~=s then
                H.plans[id]={p,q,r,s}
                count=count+1
            end
        end
        f:close()
    end
    if detected_env~="fl27" and count~=743 and H.edit_mode~="universal" then
        H.edit_mode="universal"
        logf("FHE 3.7.3-test | non-FL27 build (%s) with %d profiles -> universal mode",tostring(detected_env),count)
    end
    logf("FHE 3.7.3-test | %d paired EDIT profiles | mode=%s",count,tostring(H.edit_mode))
    return H.edit_mode=="universal" or count==743
end
local function h_search(sig, lo, hi)
    if not memory or not memory.search then return nil end
    local ok, hit = pcall(memory.search, sig, lo, hi)
    return (ok and hit) and numeric_address(hit) or nil
end
local function resolve_rtti_vtable(base, rtti_name)
    if not memory or not memory.search then return nil end
    local td_str = h_search(rtti_name .. "\x00", base + 0x35F0000, base + 0x3660000)
                or h_search(rtti_name .. "\x00", base + 0x33A4000, base + 0x36D0000)
    if not td_str then return nil end
    local td_rva = td_str - base - 0x10
    local td_pat = memory.pack("i32", td_rva)
    local function scan_col(lo, hi)
        local pos = lo
        while pos < hi do
            local h = h_search(td_pat, pos, hi)
            if not h then return nil end
            local col = h - 0x0C
            if memory.read(col, 4) == "\x01\x00\x00\x00" then
                return col
            end
            pos = h + 1
        end
        return nil
    end
    local col = scan_col(base + 0x2C70000, base + 0x2CF0000)
             or scan_col(base + 0x2535000, base + 0x33A0000)
    if not col then return nil end
    local col_pat = memory.pack("i64", col)
    local vt_ref = h_search(col_pat, base + 0x2580000, base + 0x25F0000)
                or h_search(col_pat, base + 0x2535000, base + 0x33A0000)
    if not vt_ref then return nil end
    return (vt_ref + 8) - base
end
local function resolve_mgr_ptr_from_sig3(sig3_addr)
    if not sig3_addr then return nil end
    local scan_lo = sig3_addr - 0xD0
    local buf = memory.read(scan_lo, 0xD0)
    if not buf or #buf < 7 then return nil end
    for i = #buf - 6, 1, -1 do
        local b1, b2, b3 = buf:byte(i, i + 2)
        if b1 == 0x48 and b2 == 0x8B and (b3 == 0x05 or b3 == 0x0D) then
            local disp = memory.unpack("i32", buf:sub(i + 3, i + 6))
            local tgt_rva = (scan_lo + (i - 1) + 7 + disp) - base_addr
            if tgt_rva >= 0x3600000 and tgt_rva <= 0x3800000 then
                return tgt_rva
            end
        end
    end
    return nil
end
local function resolve_steam_rtti_vtables(base)
    local specs = {
        { "owners_vt", ".?AVCursorInfoRef@registry@match@@" },
        { "slot_vt",   ".?AVTeamAIInfoRef@registry@match@@" },
        { "state_vt",  ".?AVMatchInfoRef@registry@match@@"  },
        { "pm_vt",     ".?AVPlayerMoveRef@registry@match@@" },
        { "ball_vt",   ".?AVBallInfoRef@registry@match@@"   },
        { "ai_vt",     ".?AVAnalyzeInfoRef@registry@match@@"},
    }
    -- Fast check: if MatchInfoRef matches configured state_vt, keep all 6 as-is.
    local probe_state = resolve_rtti_vtable(base, ".?AVMatchInfoRef@registry@match@@")
    if probe_state and probe_state == active_cfg.state_vt and not steam_shifted then
        return true
    end
    local resolved = 0
    for _, sp in ipairs(specs) do
        local vt = (sp[1] == "state_vt" and probe_state) or resolve_rtti_vtable(base, sp[2])
        if vt then
            active_cfg[sp[1]] = vt
            resolved = resolved + 1
        else
            logf("Steam RTTI miss: %s (%s)", sp[1], sp[2])
        end
    end
    logf("Steam RTTI vtables resolved: %d/6 (state_vt=0x%X)", resolved, active_cfg.state_vt or 0)
    return resolved == 6
end
function H.build()
    if not vq_mbi or vq_size~=48 then
        logf("%s build check failed: VirtualQuery unavailable (vq_mbi=%s vq_size=%s)", tostring(detected_env), tostring(vq_mbi~=nil), tostring(vq_size))
        return false
    end
    if detected_env~="fl27" and detected_env~="steam" then
        logf("Build check failed: unsupported env=%s", tostring(detected_env))
        return false
    end
    -- {direct_rva, short_direct_sig, unique_aob_sig, offset_in_aob}
    local fl27_sigs={
        {0x8C5E20,"\x83\xfa\x02\x77\x02\x89\x11\xc3"},
        {0x4F84BB,"\x89\x81\xa4\xb8\x00\x00"},
        {0x41A803,"\x48\x81\xc1\x48\xc1\x00\x00"},
        {0x8C5344,"\x41\x8b\x84\x8a\xc8\x08\x00\x00"},
        {0xA55F20,"\x83\x79\x10\xff\x75\x06\x80\x79\x03\x00"},
        {0x8C5360,"\x0f\xb6\x81\x68\x14\x00\x00\xc3"}}
    local steam_sigs={
        {0x8C60F0,"\x83\xfa\x02\x77\x02\x89\x11\xc3","\x83\xfa\x02\x77\x02\x89\x11\xc3",0},
        {0x4F870B,"\x89\x81\xa4\xb8\x00\x00","\x0f\xb6\x81\xa4\xb8\x00\x00\xfe\xc0\x0f\xb6\xc0\x89\x81\xa4\xb8\x00\x00\x8b\x44\x24\x20\x83\xf8\x18",12},
        {0x41A823,"\x48\x81\xc1\x48\xc1\x00\x00","\x49\x8b\x46\x08\x48\x8b\x48\x10\x48\x81\xc1\x48\xc1\x00\x00\x49\x89\x4e\x18",8},
        {0x8C5614,"\x41\x8b\x84\x8a\xc8\x08\x00\x00","\x41\x8b\x84\x8a\xc8\x08\x00\x00\xc3\xb8\x0c\x00\x00\x00\xc3",0},
        {0xA56140,"\x83\x79\x10\xff\x75\x06\x80\x79\x03\x00","\x83\x79\x10\xff\x75\x06\x80\x79\x03\x00",0},
        {0x8C5630,"\x0f\xb6\x81\x68\x14\x00\x00\xc3","\x0f\xb6\x81\x68\x14\x00\x00\xc3",0}}
    local sigs = (detected_env=="steam") and steam_sigs or fl27_sigs
    local sig3_addr = base_addr + (detected_env=="steam" and 0x41A823 or 0x41A803)
    local any_shifted = false
    for i,s in ipairs(sigs) do
        local got = memory.read(base_addr+s[1],#s[2])
        if got~=s[2] then
            if detected_env=="steam" then
                local lo=base_addr+math.max(0x1000,s[1]-0x60000)
                local hi=base_addr+s[1]+0x60000
                local pat=s[3] or s[2]
                local off=s[4] or 0
                local hit=h_search(pat,lo,hi)
                if hit then
                    local resolved=hit+off
                    any_shifted=true
                    if i==3 then sig3_addr=resolved end
                    logf("Steam build guard #%d matched via AOB at +0x%X (delta +0x%X)", i, resolved-base_addr, (resolved-base_addr)-s[1])
                else
                    logf("Steam build guard miss #%d at +0x%X (got=%s)", i, s[1], got and "mismatch" or "nil")
                    return false
                end
            else
                logf("FL27 build guard miss #%d at +0x%X (got=%s)", i, s[1], got and "mismatch" or "nil")
                return false
            end
        end
    end
    if detected_env=="steam" and (any_shifted or steam_shifted) then
        steam_shifted = true
        local dyn_mgr = resolve_mgr_ptr_from_sig3(sig3_addr)
        if not dyn_mgr then
            logf("Steam mgr_ptr_rva dynamic resolution failed near +0x%X", sig3_addr-base_addr)
            return false
        end
        if dyn_mgr ~= active_cfg.mgr_ptr_rva then
            logf("Steam mgr_ptr_rva resolved: 0x%X (was 0x%X)", dyn_mgr, active_cfg.mgr_ptr_rva)
        end
        active_cfg.mgr_ptr_rva = dyn_mgr
        if not resolve_steam_rtti_vtables(base_addr) then
            logf("Steam RTTI vtable resolution incomplete (owners/slot/state required)")
            if not active_cfg.owners_vt or not active_cfg.slot_vt or not active_cfg.state_vt then return false end
        end
    end
    return true
end
function H.int(a,n)
    if not vq_mbi or not is_valid_mem(a,n,false) or not vq_mbi then return end
    local b=memory.read(a,n)
    if b and #b==n then
        if n==1 then return b:byte(1) end
        return tonumber(memory.unpack(n==8 and "i64" or "i32",b))
    end
end
-- Movement Project 3.3. Set false before launching to compare native passing.
H.tunePassing=true
H.pass="stock"
function H.installPass()
    if not H.tunePassing then return end
    local sites=active_cfg and active_cfg.pass_sites
    if not sites then
        H.pass="unsupported"
        logf("Forward pass thresholds: no verified sites for %s", tostring(detected_env))
        return
    end
    local direct_ok=true
    local work={}
    for idx,p in ipairs(sites) do
        local ip,raw,to=p[1],p[2],p[3]
        local new_b=raw:sub(1,-5)..memory.pack("i32",to-ip-#raw)
        local data=memory.read(base_addr+ip,#raw)
        if (data~=raw and data~=new_b) or memory.read(base_addr+to,4)~=p[4] then
            direct_ok=false
            break
        end
        work[idx]={ip=ip,raw=raw,new=new_b,original=data}
    end
    if not direct_ok and detected_env=="steam" and memory.search then
        -- Dynamic masked-AOB fallback for shifted Steam 1.07.02 (own 16B float cave, zero .rdata offset dependency)
        local specs={
            {pre="\xf3\x44\x0f\x10\x35",pre_ctx="",post="\xf3\x44\x0f\x10\x25",orig_f=1.5,new_f=2.5},
            {pre="\xf3\x0f\x10\x35",pre_ctx="",post="\xf3\x0f\x59\xf6\x0f\x2f\x73\x04",orig_f=5.0,new_f=6.0},
            {pre="\xf3\x0f\x10\x35",pre_ctx="",post="\xeb\x45\x48\x8b\x4f\x30\xe8",orig_f=8.0,new_f=9.0},
            {pre="\xf3\x0f\x10\x35",pre_ctx="\x45\x84\xe4\x74\x08",post="\xe8",orig_f=3.0,new_f=4.5},
        }
        local lo,hi=base_addr+0x2110000,base_addr+0x2150000
        local dyn_hits={}
        for idx,sp in ipairs(specs) do
            local needle=sp.pre_ctx..sp.pre
            local pos=lo
            local found=nil
            while pos<hi do
                local h=h_search(needle,pos,hi)
                if not h then break end
                local ip=h+#sp.pre_ctx
                local ilen=#sp.pre+4
                if memory.read(ip+ilen,#sp.post)==sp.post then
                    local disp=memory.unpack("i32",memory.read(ip+#sp.pre,4))
                    local tgt=ip+ilen+disp
                    if is_valid_mem(tgt,4,false) then
                        local fv=memory.unpack("f",memory.read(tgt,4))
                        if fv and math.abs(fv-sp.orig_f)<1e-3 then
                            found={ip=ip-base_addr,raw=memory.read(ip,ilen),ilen=ilen,new_f=sp.new_f}
                            break
                        end
                    end
                end
                pos=h+1
            end
            if not found then
                H.pass="conflict"
                logf("Forward pass dynamic AOB miss #%d (Steam 1.07.02)",idx)
                return
            end
            dyn_hits[idx]=found
        end
        local cave=alloc_near(base_addr+dyn_hits[1].ip,64,base_addr)
        if not cave then H.pass="error" logf("Forward pass dynamic float cave alloc failed") return end
        local blob=memory.pack("f",2.5)..memory.pack("f",6.0)..memory.pack("f",9.0)..memory.pack("f",4.5)
        memory.write(cave,blob)
        if memory.read(cave,16)~=blob then H.pass="error" return end
        work={}
        for idx,dh in ipairs(dyn_hits) do
            local to_abs=cave+(idx-1)*4
            local new_b=dh.raw:sub(1,-5)..memory.pack("i32",to_abs-(base_addr+dh.ip+dh.ilen))
            work[idx]={ip=dh.ip,raw=dh.raw,new=new_b,original=dh.raw}
        end
    elseif not direct_ok then
        H.pass="conflict" logf("Forward pass guard failed") return
    end
    local applied={}
    local ok,complete=pcall(function()
        for _,p in ipairs(work) do
            if p.original==p.raw then
                if memory.read(base_addr+p.ip,#p.raw)~=p.raw then return false end
                applied[#applied+1]=p
                memory.write(base_addr+p.ip+#p.raw-4,p.new:sub(-4))
            end
            if memory.read(base_addr+p.ip,#p.raw)~=p.new then return false end
        end
        return true
    end)
    if not ok or not complete then
        for _,p in ipairs(applied) do
            if memory.read(base_addr+p.ip,#p.raw)==p.new then
                pcall(memory.write,base_addr+p.ip+#p.raw-4,p.raw:sub(-4))
            end
        end
        H.pass="error" logf("Pass patch failed. Restart with tunePassing=false.") return
    end
    H.pass="2.5/6/9 +4.5"
    logf("Forward pass 2.5/6/9, inner projected radius 4.5 verified%s", direct_ok and "" or " (dynamic cave)")
end

-- FL27 receiver screen. Native AI still chooses the pass and executes it.
-- A set bit skips that one candidate. No destination or ball writes.
do
local R={on=true,serial=0}
H.receiver=R
local function norm(x,z) return math.sqrt(x*x+z*z) end
local function forecast(p,t)
    return p.x+t*(p.vx or 0),p.z+t*(p.vz or 0)
end
-- Inputs are metres and metres per game tick. Estimate up to 18 ticks of
-- movement, never extrapolate an entire long pass or a sprint from a teleport.
function R.evaluate(p,id,sign)
    local a=p[id]
    local first=id<11 and 0 or 11
    local other=11-first
    local second,deep,press=-100,-100,100
    for i=other,other+10 do
        local q=p[i]
        local d=q.x*sign
        if d>deep then second,deep=deep,d elseif d>second then second=d end
        press=math.min(press,norm(q.x-a.x,q.z-a.z))
    end
    local list={}
    local outlets,short=0,0
    local offside=math.max(0,a.x*sign,second)
    for i=first,first+10 do
        local b=p[i]
        if i~=id and i~=first then
            local length=norm(b.x-a.x,b.z-a.z)
            if length>=2 and length<=40 then
                local horizon=clamp(length*1.75,6,18)
                local tx,tz=forecast(b,horizon)
                local dx,dz=tx-a.x,tz-a.z
                local len=norm(dx,dz)
                if len>1 then
                    local ux,uz=dx/len,dz/len
                    local near,future,lane=100,100,100
                    local facing=false
                    for j=other,other+10 do
                        local q=p[j]
                        local mx,mz=q.x-b.x,q.z-b.z
                        local gap=norm(mx,mz)
                        near=math.min(near,gap)
                        local ex,ez=forecast(q,horizon)
                        future=math.min(future,norm(ex-tx,ez-tz))
                        if gap<3.5 and (mx*ux+mz*uz)< -0.35*gap then facing=true end
                        -- Test the lane at the defender's approximate crossing time.
                        local along=(q.x-a.x)*ux+(q.z-a.z)*uz
                        local px,pz=forecast(q,horizon*clamp(along/len,0,1))
                        local t=(px-a.x)*ux+(pz-a.z)*uz
                        if t>1.35 and t<len-0.75 then
                            lane=math.min(lane,math.abs((px-a.x)*uz-(pz-a.z)*ux))
                        end
                    end
                    local central=math.abs(tz)<16
                    local radius=central and 3.25 or 2.75
                    local sealed=lane<math.min(1.35,0.7+len*0.04)
                    local tight=math.min(near,future)<1.65
                    local escaping=future>=radius and future-near>=0.6 and not sealed
                    local bounce=length<=8 and not facing and not sealed and math.min(near,future)>1.45
                    local crowded=near<radius and future<radius+0.25
                    local closing=future<radius-0.45 and near-future>0.5
                    local reason
                    -- An open receiver may be reachable around a defender.
                    -- Leave long clear switches to the native lane evaluator.
                    if sealed and math.min(near,future)<4.25 then reason="lane"
                    elseif not escaping and not bounce then
                        if tight then reason="tight"
                        elseif crowded or closing or (facing and future<radius+0.25) then reason="marked" end
                    end
                    local free=not reason and math.min(near,future)>=3.65 and lane>=1.65
                        and length<=26 and length>=3 and b.x*sign<=offside
                        and math.abs(tz)<33.7 and math.abs(tx)<52
                    if free then
                        outlets=outlets+1
                        if length<=17 then short=short+1 end
                    end
                    list[i]={reason=reason,near=near,future=future,lane=lane,free=free}
                end
            end
        end
    end
    local forward,safety=0,0
    for i,v in pairs(list) do
        if v.reason and outlets>0 then
            local dangerous=v.reason~="marked"
            -- Under pressure do not remove a possible escape without a short outlet.
            if press>=2.2 or (dangerous and short>0) then forward=forward+2^i end
            -- Preserve safety outlets. One short alternative is enough only for
            -- a smothered target when the passer has room to look up.
            local smothered=math.min(v.near,v.future)<1.65 and press>=3
            if (outlets>=2 or smothered) and short>=1 and press>=1.8 and (dangerous or press>=3) then
                safety=safety+2^i
            end
        end
    end
    return forward,safety,list
end
local sites={
    {0x2126201,"\x45\x84\xe4\x0f\x85\xc0\x00\x00\x00\x8b\x8d\xe0\x00\x00\x00","\x9c\x50\x41\x52\x41\x53\x4c\x8d\x15\xf3\x03\x00\x00\x45\x8b\x1a\x41\xf6\xc3\x01\x0f\x85\x8e\x00\x00\x00\x41\x83\xff\x15\x0f\x87\x84\x00\x00\x00\x45\x0f\xa3\x7a\x0c\x73\x7d\x48\x8b\x07\x8b\x00\x83\xf8\x15\x77\x73\x41\x3b\x42\x04\x75\x6d\x49\x8b\x42\x28\x48\x8b\x00\x48\x85\xc0\x74\x61\x49\x3b\x42\x18\x75\x5b\x48\x8b\x80\x70\x02\x00\x00\x48\x85\xc0\x74\x4f\x49\x3b\x42\x20\x75\x49\x83\xb8\x6c\x11\x00\x00\x01\x75\x40\x8b\x80\x98\x11\x00\x00\x41\x2b\x42\x08\x83\xf8\x05\x77\x31\x49\x8b\x42\x18\x48\x8b\x80\x68\x29\x00\x00\x48\x85\xc0\x74\x21\x8b\x80\x1c\x60\x02\x00\x41\x3b\x42\x04\x75\x15\x45\x3b\x1a\x75\x10\x41\xff\x42\x30\x41\x5b\x41\x5a\x58\x9d\xff\x25\x40\x00\x00\x00\x41\x5b\x41\x5a\x58\x9d\x45\x84\xe4\x75\x0c\x8b\x8d\xe0\x00\x00\x00\xff\x25\x21\x00\x00\x00\xff\x25\x2b\x00\x00\x00",0x2126536,0x21262CA},
    {0x212A9A6,"\x84\xc0\x0f\x84\x5b\x01\x00\x00\xf3\x0f\x10\x86\xec\x00\x00\x00","\x84\xc0\x0f\x84\xbc\x00\x00\x00\x9c\x50\x41\x52\x41\x53\x4c\x8d\x15\xeb\x02\x00\x00\x45\x8b\x1a\x41\xf6\xc3\x01\x0f\x85\x8e\x00\x00\x00\x41\x83\xff\x15\x0f\x87\x84\x00\x00\x00\x45\x0f\xa3\x7a\x0c\x73\x7d\x48\x8b\x07\x8b\x00\x83\xf8\x15\x77\x73\x41\x3b\x42\x04\x75\x6d\x49\x8b\x42\x28\x48\x8b\x00\x48\x85\xc0\x74\x61\x49\x3b\x42\x18\x75\x5b\x48\x8b\x80\x70\x02\x00\x00\x48\x85\xc0\x74\x4f\x49\x3b\x42\x20\x75\x49\x83\xb8\x6c\x11\x00\x00\x01\x75\x40\x8b\x80\x98\x11\x00\x00\x41\x2b\x42\x08\x83\xf8\x05\x77\x31\x49\x8b\x42\x18\x48\x8b\x80\x68\x29\x00\x00\x48\x85\xc0\x74\x21\x8b\x80\x1c\x60\x02\x00\x41\x3b\x42\x04\x75\x15\x45\x3b\x1a\x75\x10\x41\xff\x42\x34\x41\x5b\x41\x5a\x58\x9d\xff\x25\x38\x00\x00\x00\x41\x5b\x41\x5a\x58\x9d\xf3\x0f\x10\x86\xec\x00\x00\x00\xff\x25\x1c\x00\x00\x00\xff\x25\x26\x00\x00\x00",0x212AB09,0x212AB09},
    {0x2126E90,"\x44\x03\xe8\x41\x83\xfd\x15\x0f\x87\x6e\x0c\x00\x00\x41\x3b\xf5\x0f\x84\x65\x0c\x00\x00","\x41\x01\xc5\x41\x83\xfd\x15\x0f\x87\xbe\x00\x00\x00\x44\x39\xee\x0f\x84\xb5\x00\x00\x00\x9c\x50\x41\x52\x41\x53\x4c\x8d\x15\xdd\x01\x00\x00\x45\x8b\x1a\x41\xf6\xc3\x01\x0f\x85\x8f\x00\x00\x00\x41\x83\xfd\x15\x0f\x87\x85\x00\x00\x00\x45\x0f\xa3\x6a\x10\x73\x7e\x49\x8b\x04\x24\x8b\x00\x83\xf8\x15\x77\x73\x41\x3b\x42\x04\x75\x6d\x49\x8b\x42\x28\x48\x8b\x00\x48\x85\xc0\x74\x61\x49\x3b\x42\x18\x75\x5b\x48\x8b\x80\x70\x02\x00\x00\x48\x85\xc0\x74\x4f\x49\x3b\x42\x20\x75\x49\x83\xb8\x6c\x11\x00\x00\x01\x75\x40\x8b\x80\x98\x11\x00\x00\x41\x2b\x42\x08\x83\xf8\x05\x77\x31\x49\x8b\x42\x18\x48\x8b\x80\x68\x29\x00\x00\x48\x85\xc0\x74\x21\x8b\x80\x1c\x60\x02\x00\x41\x3b\x42\x04\x75\x15\x45\x3b\x1a\x75\x10\x41\xff\x42\x38\x41\x5b\x41\x5a\x58\x9d\xff\x25\x29\x00\x00\x00\x41\x5b\x41\x5a\x58\x9d\xff\x25\x15\x00\x00\x00\xff\x25\x1f\x00\x00\x00",0x2127B0B,0x2127B0B},
    {0x21286CC,"\x44\x8b\x06\x41\x83\xf8\x15\x0f\x87\xe1\x02\x00\x00\xf3\x0f\x10\x46\x04\x0f\x2f\xc7\x0f\x87\xd3\x02\x00\x00","\x44\x8b\x06\x41\x83\xf8\x15\x0f\x87\xc2\x00\x00\x00\xf3\x0f\x10\x46\x04\x0f\x2f\xc7\x0f\x87\xb4\x00\x00\x00\x9c\x50\x41\x52\x41\x53\x4c\x8d\x15\xd8\x00\x00\x00\x45\x8b\x1a\x41\xf6\xc3\x01\x0f\x85\x8e\x00\x00\x00\x41\x83\xf8\x15\x0f\x87\x84\x00\x00\x00\x45\x0f\xa3\x42\x10\x73\x7d\x49\x8b\x06\x8b\x00\x83\xf8\x15\x77\x73\x41\x3b\x42\x04\x75\x6d\x49\x8b\x42\x28\x48\x8b\x00\x48\x85\xc0\x74\x61\x49\x3b\x42\x18\x75\x5b\x48\x8b\x80\x70\x02\x00\x00\x48\x85\xc0\x74\x4f\x49\x3b\x42\x20\x75\x49\x83\xb8\x6c\x11\x00\x00\x01\x75\x40\x8b\x80\x98\x11\x00\x00\x41\x2b\x42\x08\x83\xf8\x05\x77\x31\x49\x8b\x42\x18\x48\x8b\x80\x68\x29\x00\x00\x48\x85\xc0\x74\x21\x8b\x80\x1c\x60\x02\x00\x41\x3b\x42\x04\x75\x15\x45\x3b\x1a\x75\x10\x41\xff\x42\x3c\x41\x5b\x41\x5a\x58\x9d\xff\x25\x25\x00\x00\x00\x41\x5b\x41\x5a\x58\x9d\xff\x25\x11\x00\x00\x00\xff\x25\x1b\x00\x00\x00",0x21289A3,0x21289BA},
}
local function i32(v) return memory.pack("i32",v) end
local function i64(v) return memory.pack("i64",v) end
function R.clear()
    if R.data and R.live then memory.write(R.data+4,i32(255)) end
    R.live=nil R.last=nil R.prev=nil
end
function R.install()
    if (detected_env~="fl27" and detected_env~="steam") or not H.tunePassing or H.pass~="2.5/6/9 +4.5" or R.data then return end
    local active_sites=sites
    if detected_env=="steam" then
        active_sites={
            {0x212E881,sites[1][2],sites[1][3],0x212EBB6,0x212E94A},
            {0x2133036,sites[2][2],sites[2][3],0x2133199,0x2133199},
            {0x212F510,sites[3][2],sites[3][3],0x213018B,0x213018B},
            {0x2130D4C,sites[4][2],sites[4][3],0x2131023,0x213103A},
        }
    end
    for _,q in ipairs(active_sites) do
        if memory.read(base_addr+q[1],#q[2])~=q[2] then
            logf("Receiver screen skipped at %X (conflict)",q[1]) return
        end
    end
    local p=alloc_near(base_addr+active_sites[1][1],4096,base_addr)
    if not p then return end
    local data=p+1024
    local mgr_addr=resolved_mgr_ptr_addr or (base_addr+active_cfg.mgr_ptr_rva)
    local buf=i32(0)..i32(255)..string.rep("\0",32)..i64(mgr_addr)..string.rep("\0",48)
    for i,q in ipairs(active_sites) do
        local code=q[3]
        local at=p+(i-1)*256
        local dest=code..string.rep("\x90",224-#code)..i64(base_addr+q[1]+#q[2])..i64(base_addr+q[4])..i64(base_addr+q[5])
        memory.write(at,dest)
        if memory.read(at,#dest)~=dest then return end
        q[6]="\xff\x25\0\0\0\0"..i64(at)..string.rep("\x90",#q[2]-14)
    end
    memory.write(data,buf)
    if memory.read(data,#buf)~=buf then return end
    local ok,complete=pcall(function()
        for _,q in ipairs(active_sites) do
            local a=base_addr+q[1]
            if memory.read(a,#q[2])~=q[2] then return false end
            memory.write(a,q[6])
            if memory.read(a,#q[6])~=q[6] then return false end
        end
        return true
    end)
    if not ok or not complete then
        for _,q in ipairs(active_sites) do
            local a=base_addr+q[1]
            if memory.read(a,#q[6])==q[6] then memory.write(a,q[2]) end
        end
        logf("Receiver screen unavailable, native candidate loops retained") return
    end
    R.data=data
    R.label="R on"
    logf("Receiver screen verified 4/4 | R toggles on the FHE overlay")
end
local function update(ctx)
    local s=H.live
    if not s or not ctx.home_team or not ctx.away_team or ctx.home_team~=home_id or ctx.away_team~=away_id
        or not H.same(s,H.snapshot()) or H.int(s.game+0x116C,4)~=1 then return R.clear() end
    local tick=H.int(s.game+0x1198,4)
    if not tick or tick<1 then return R.clear() end
    if tick==R.last and R.live==s.game then return end
    local x,y,z,id,dir=H.readBall(s,tick)
    if not x or id==255 or id==0 or id==11 or y>1.6 or s[id<11 and "h" or "a"].human then return R.clear() end
    local p={}
    local dt=tick-(R.last or tick)
    local prev=R.live==s.game and dt>0 and dt<=8 and R.prev or nil
    for i=0,21 do
        local pm=H.ref(s.m,0x1dc0+40*i,active_cfg.pm_vt,4,0x568)
        local raw=pm and memory.read(pm+0x55c,12)
        if not raw or #raw~=12 then return R.clear() end
        local px=memory.unpack("f",raw:sub(1,4))
        local pz=memory.unpack("f",raw:sub(9,12))
        if not (math.abs(px)<60 and math.abs(pz)<42) then return R.clear() end
        local v={x=px,z=pz}
        if prev then
            local q=prev[i]
            local vx,vz=(px-q.x)/dt,(pz-q.z)/dt
            if vx*vx+vz*vz<=0.21^2 then v.vx=vx v.vz=vz end
        end
        p[i]=v
    end
    if norm(p[id].x-x,p[id].z-z)>2.6 then return R.clear() end
    local sign=(dir==1 and 1 or -1)*(id<11 and 1 or -1)
    local fm,sm=R.evaluate(p,id,sign)
    if H.int(s.game+0x1198,4)~=tick or H.int(s.game+0x116c,4)~=1 then return R.clear() end
    R.serial=(R.serial+2)%0x40000000
    local d=R.data
    memory.write(d,i32(R.serial-1))
    memory.write(d+4,i32(id)..i32(tick)..i32(fm)..i32(sm)..i32(0)..i64(s.m)..i64(s.game))
    memory.write(d,i32(R.serial))
    R.live=s.game R.last=tick R.prev=p
    if not R.report or tick<R.report or tick-R.report>=108 then
        R.report=tick
        local a,b,c,e=H.int(d+48,4),H.int(d+52,4),H.int(d+56,4),H.int(d+60,4)
        if a and b and c and e then
            R.label=string.format("R skip F%d S%d",a+b,c+e)
            if not R.logged or tick<R.logged or tick-R.logged>=1080 then
                R.logged=tick logf("R candidate skips at %d | forward %d/%d safety %d/%d",tick,a,b,c,e)
            end
        end
    end
end
function R.poll(ctx)
    if not R.data or not R.on then return end
    local ok=pcall(update,ctx)
    if not ok then
        R.on=false R.clear() R.label="R error" logf("Receiver screen suspended after sampling error")
    end
end
end

-- Registry caches are transient. Only accept a matching wrapper and backing object.
function H.ref(m,off,vt,bias,size)
    local w=m+off
    if vt and H.int(w,8)~=base_addr+vt then return end
    if H.int(w+8,1)~=1 then return end
    local link=H.int(w+16,8)
    if not is_valid_mem(link,24,false) then return end
    local b=H.int(link+16,8)
    if not is_valid_mem(b,bias+size,false) then return end
    local cached=H.int(w+24,8)
    if cached~=0 and cached~=b+bias then return end
    return b+bias
end
function H.owners(m)
    -- FL27 A55EF0. 24 controller records. 0 is home, 2 away, 1 neutral.
    local p=H.ref(m,0x168,active_cfg.owners_vt,4,24*0x74)
    if not is_valid_mem(p,24*0x74,false) then return end
    local b=memory.read(p,24*0x74)
    if not b or #b~=24*0x74 then return end
    local h,a=false,false
    for i=0,23 do
        local j=i*0x74
        if (b:sub(j+17,j+20)~="\xff\xff\xff\xff" or b:byte(j+4)~=0) and b:byte(j+14)==0 then
            local s=b:byte(j+1)
            if s==0 then h=true elseif s==2 then a=true elseif s~=1 then return end
        end
    end
    return (h and 1 or 0)+(a and 2 or 0)
end
function H.slot(m,side)
    local wrap=m+0x1910+0x28*side
    if H.int(wrap,8)~=base_addr+active_cfg.slot_vt then return end
    local res=H.int(wrap+16,8)
    if not is_valid_mem(res,24,false) then return end
    local b=H.int(res+16,8)
    if not is_valid_mem(b,0xC148+0xB8A8,false) then return end
    local r,w=b+4,b+0xC148
    local cr,cw=H.int(wrap+24,8),H.int(wrap+32,8)
    if (cr~=0 and cr~=r) or (cw~=0 and cw~=w) then return end
    if H.int(wrap+8,1)~=1 and cr~=r and cw~=w then return end
    local level=H.int(r+0xB8A4,4)
    local plan=H.int(r+0x8E08,4)
    if not level or level<0 or level>4 or not plan or plan<0 or plan>2 then return end
    return {r=r,w=w,level=level,plan=plan}
end
function H.snapshot()
    if not H.ready or not vq_mbi then return end
    local m=H.int(base_addr+active_cfg.mgr_ptr_rva,8)
    if not is_valid_mem(m,0x1960,false) then return end
    local state=H.ref(m,0x258,active_cfg.state_vt,8,0x11A0)
    if not is_valid_mem(state,0x11A0,false) then return end
    local own=H.owners(m)
    if own==nil then return end
    local h,a=H.slot(m,0),H.slot(m,1)
    if not h or not a or math.abs(h.r-a.r)<0x18280 then return end
    local c=H.coach
    if c and (c.game~=state or c.m~=m or c.own~=own or c.hr~=h.r or c.ar~=a.r) then
        H.clearCoach()
        c=nil
    end
    h.human=not c and own%2==1
    a.human=not c and own>=2
    return {m=m,game=state,own=own,h=h,a=a,coach=c~=nil}
end
function H.same(x,y)
    return x and y and x.m==y.m and x.game==y.game and x.own==y.own and x.coach==y.coach and x.h.r==y.h.r and x.a.r==y.a.r
end
function H.roles(p)
    -- Native role table indexed by preset, player and phase. Compare multisets to allow lineup reordering.
    local bytes=memory.read(p,396)
    if not bytes or #bytes~=396 then return end
    local function key(base)
        local counts={}
        for i=0,10 do
            local at=base+i*12+1
            local v=bytes:byte(at)
            if v>12 or bytes:sub(at+1,at+3)~="\0\0\0" then return end
            counts[v]=(counts[v] or 0)+1
        end
        if counts[0]~=1 then return end
        local s=""
        for i=0,12 do s=s..string.rep(string.format("%x",i),counts[i] or 0) end
        return s
    end
    return key(0),key(264)
end
function H.live_roles(x)
    local lr,ls=nil,nil
    for _,b in ipairs({x.r,x.w}) do
        local r,s=H.roles(b+0x8E08+0x8C8)
        if not r or not s then
            r,s=H.roles(b+0x8E08+0x28)
        end
        if not r or not s then return nil,nil end
        if lr and (lr~=r or ls~=s) then return nil,nil end
        lr,ls=r,s
    end
    return lr,ls
end
function H.mapped(x,plan)
    if H.edit_mode=="paired" then
        if not plan then return false,"no profile" end
        for _,b in ipairs({x.r,x.w}) do
            local r,s=H.roles(b+0x8E08+0x8C8)
            if r~=plan[3] or s~=plan[4] then
                r,s=H.roles(b+0x8E08+0x28)
                if r~=plan[3] or s~=plan[4] then return false,"EDIT mismatch" end
            end
        end
        return true,"paired"
    end
    local r,s=H.live_roles(x)
    if not r or not s then return false,"roles unavailable" end
    if plan and r==plan[3] and s==plan[4] then return true,"paired" end
    if r==s then return false,"P1==P3" end
    return true,"live"
end
function H.put(s,key,off,v)
    if not in_active_match or not H.live or not match_period or match_period<1 or match_period>=3 then return false end
    local now=H.snapshot()
    if not H.same(s,now) or not H.same(H.live,now) or now[key].human then return false end
    local x=now[key]
    local n=off==0xA270 and 1 or 4
    if off==0x8E08 then
        if v~=0 and v~=2 then return false end
    elseif off~=0xA270 or v~=1 then return false end
    if H.int(now.game+0x116C,4)~=1 or not H.mapped(x,H.plans[key=="h" and home_id or away_id]) then return false end
    local old=H.int(x.r+off,n)
    if old==nil or old~=H.int(x.w+off,n) or (n==1 and old>1) then return false end
    if old==v then return true end
    if not is_valid_mem(x.w+off,n,true) or not is_valid_mem(x.r+off,n,true) or not vq_mbi then return false end
    local b=n==1 and "\1" or memory.pack("i32",v)
    -- Synchronize the game’s two team copies only on an actual transition.
    memory.write(x.w+off,b)
    if H.int(x.w+off,n)~=v then return false end
    if H.int(x.r+off,n)==old then memory.write(x.r+off,b) end
    return H.int(x.r+off,n)==v
end

-- 3.5. Resolve only the validated CPU write slot during active play.
-- Replay mov rcx,[rdi+6d50]. Only EBX changes. Native code replaces
-- flags and EAX immediately, and retains its clamp, store and timestamp.
function H.install35()
    local orig="\x48\x8b\x8f\x50\x6d\x00\x00"
    local at=nil
    local direct=active_cfg and active_cfg.install35_rva
    if direct then
        local cand=base_addr+direct
        if memory.read(cand,7)==orig then at=cand end
    end
    if not at then
        -- Unique 28-byte sequence around mov rcx,[rdi+0x6d50] (verified unique in FL_2027.exe & Steam PES2021.exe)
        local sig35="\x3b\xdd\x74\x0b\x41\x83\xbf\x6c\x11\x00\x00\x01\x0f\x45\xdd\x48\x8b\x8f\x50\x6d\x00\x00\x41\x3b\xde\x8b\xc3\x41"
        local hit=h_search(sig35,base_addr+0x4E0000,base_addr+0x520000)
        if hit and memory.read(hit+15,7)==orig then at=hit+15 end
    end
    if not at then return false end
    local c=alloc_near(at,512,base_addr)
    if not c or math.abs(c-at)>0x70000000 then return false end
    local code="\x48\x8b\x8f\x50\x6d\x00\x00\x41\x83\xbf\x6c\x11\x00\x00\x01\x75\x66\x48\x3b\x0d\x68\x00\x00\x00\x75\x2a\x4c\x3b\x3d\x67\x00\x00\x00\x75\x54\x41\x8b\x87\x98\x11\x00\x00\x2b\x05\x60\x00\x00\x00\x83\xf8\x48\x77\x42\x8b\x05\x59\x00\x00\x00\x83\xf8\x04\x77\x37\x89\xc3\xeb\x33\x48\x3b\x0d\x4d\x00\x00\x00\x75\x2a\x4c\x3b\x3d\x4c\x00\x00\x00\x75\x21\x41\x8b\x87\x98\x11\x00\x00\x2b\x05\x45\x00\x00\x00\x83\xf8\x48\x77\x0f\x8b\x05\x3e\x00\x00\x00\x83\xf8\x04\x77\x04\x89\xc3\xeb\x00\xe9"..memory.pack("i32",at+7-(c+124)).."\x0f\x1f\x40\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\xff\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\xff\x00\x00\x00"
    memory.write(c,code)
    if memory.read(c,#code)~=code or memory.read(at,7)~=orig then return false end
    local branch="\xE9"..memory.pack("i32",c-at-5).."\x90\x90"
    memory.write(at,branch)
    if memory.read(at,7)~=branch then return false end
    H.slots=c+128
    return true
end
function H.release35()
    H.receiver.clear()
    H.setShotProfile("native")
    if H.flow then H.flow.checkShots=false end
    if H.sides.h and H.sides.a then H.sides.h.level=nil H.sides.a.level=nil end
    if H.slots then
        for i=0,1 do memory.write(H.slots+i*24+20,memory.pack("i32",255)) end
    end
end
function H.publish35(s,key,id,v)
    if not H.slots then return "native" end
    local ptr=H.slots+(key=="h" and 0 or 24)
    local t=H.snapshot()
    if not in_active_match or not match_period or match_period<1 or match_period>=3
       or not H.same(s,t) or t[key].human or H.int(t.game+0x116C,4)~=1
       or type(v)~="number" or v%1~=0 or v<0 or v>4 then
        memory.write(ptr+20,memory.pack("i32",255))
        return "native"
    end
    local tick=H.int(t.game+0x1198,4)
    if not tick or tick<0 then return "clock" end
    local x=t[key]
    local z=H.sides[key]
    if not z.level or z.level.v~=v or z.level.w~=x.w or z.level.game~=t.game then
        memory.write(ptr+20,memory.pack("i32",255))
        memory.write(ptr,memory.pack("i64",x.w)..memory.pack("i64",t.game))
        z.level={v=v,w=x.w,game=t.game,start=tick}
        logf("Team %d CPU target M%d at %d",id,v,tick)
    end
    memory.write(ptr+16,memory.pack("i32",tick))
    memory.write(ptr+20,memory.pack("i32",v))
    local q=z.level
    if x.level~=v then
        q.miss=q.miss or tick
        q.ok=false
        return tick-q.miss>72 and "drift" or "sync"
    end
    q.miss=nil
    if tick<=q.start then return "checking" end
    if not q.ok then logf("Team %d live M%d at %d",id,v,tick) q.ok=true end
    return "OK"
end

-- One CPU side supplies its own attacking and defending tendencies. In
-- CPU v CPU use the established possession side and its opponent. Keep
-- the same pairing during short loose balls, neutral blend before control.
function H.applyPlayRows(flow)
    local s=H.live
    if not has_vanilla_backup or not CPU.enabled or CPU.fault or not s
       or not in_active_match or not match_period or match_period<1 or match_period>=3
       or (DIFFICULTY_NAMES[current_difficulty] and current_difficulty<3)
       or not flow or not flow.frame or flow.frame-flow.started<60
       or (s.h.human and s.a.human) then
        if CPU.key then CPU.restore() end
        return
    end
    local function sideKey(x,id)
        if x.human then return "-" end
        return string.format("%d/M%d/P%d/%s",id,x.level,x.plan+1,x.roles or "-")
    end
    local both=not s.h.human and not s.a.human
    local owner=both and flow.owner or nil
    local ad=current_ctx and current_ctx.fox_adapt
    local ak=ad and string.format("%d%d%d",math.floor(ad.desperation*4+0.5),math.floor(ad.press_react*2+0.5),math.floor(ad.wing_react*2+0.5)) or "-"
    local key=sideKey(s.h,home_id).." "..sideKey(s.a,away_id).." "..(owner or 0)..(flow.nearBox and "B" or "").." "..ak
    if CPU.key==key then return end

    local home=not s.h.human and CPU.identity(home_info,s.h)
    local away=not s.a.human and CPU.identity(away_info,s.a)
    local attack,defence=home or away,home or away
    local label=s.h.human and ("Away "..away_style_name) or ("Home "..home_style_name)
    if both then
        if owner==1 then attack,defence,label=home,away,"Home v Away"
        elseif owner==2 then attack,defence,label=away,home,"Away v Home"
        else
            attack={direct=(home.direct+away.direct)/2}
            defence={press=(home.press+away.press)/2,cover=(home.cover+away.cover)/2}
            label="Both"
        end
    end
    local ok,r=CPU.apply(attack,defence,flow.nearBox)
    if not ok then
        logf("CpuLevel: row %d conflict or failed write, disabling tuning",r)
        CPU.fault=true
        CPU.restore()
        return
    end
    CPU.key=key
    CPU.status=string.format("%s | direct %.0f  press %.0f  cover %.0f",label,
        attack.direct*100,defence.press*100,defence.cover*100)
end

-- Optional FL27 coach-mode recorder. The installer places a marker in
-- modules/FreeHeartEngine. No match memory writes occur in this recorder.
local Coach={}

function Coach.arm(ctx)
    if detected_env~="fl27" or not io or not io.open then return end
    local dir=(ctx.sider_dir or ""):gsub("[\\/]+$","")
    if dir~="" then dir=dir.."\\" end
    local marker=io.open(dir.."modules\\FreeHeartEngine\\coach10.txt","r")
    if not marker then return end
    marker:close()
    Coach.dir=dir
    Coach.status="Coach10 armed | PSG v Arsenal"
    logf("%s",Coach.status)
end

function Coach.finish(reason)
    if not Coach.file then return end
    local file=Coach.file
    Coach.file=nil
    Coach.done=true
    file:write(string.format("#%s,%d,%d\n",reason,Coach.n,Coach.missed))
    file:close()
    Coach.status=string.format("Coach10 %s | %d samples | %s",reason,Coach.n,Coach.name)
    logf("%s",Coach.status)
end

function Coach.start()
    -- Retain previous matches, including partial recordings.
    for i=1,999 do
        local name=string.format("FHE-coach10-%03d.csv",i)
        local path=Coach.dir..name
        local old=io.open(path,"rb")
        if old then old:close()
        else
            local f=io.open(path,"wb")
            if not f then break end
            Coach.file,Coach.name,Coach.n,Coach.missed=f,name,0,0
            local cols={"minute","second","tick","home","away","home_goals","away_goals","controllers",
                "home_dir","owner","ball_x","ball_z","home_M","away_M","home_P","away_P","cpu_tuned","shot"}
            for i=0,21 do
                for _,key in ipairs({"role","x","z"}) do cols[#cols+1]="p"..i.."_"..key end
            end
            f:write(table.concat(cols,",").."\n")
            f:flush()
            logf("Coach10 recording %s",path)
            return true
        end
    end
    Coach.status="Coach10 cannot create CSV in Sider folder"
    Coach.done=true
    logf("%s",Coach.status)
end

function Coach.roles(team)
    -- Preserve per-slot order. A sorted formation key loses player identity.
    for _,rel in ipairs({0x8C8,0x28}) do
        local off=0x8E08+rel+team.plan*132
        local raw=memory.read(team.r+off,132)
        if raw and #raw==132 and raw==memory.read(team.w+off,132) then
            local roles,gk={},0
            for i=0,10 do
                local at=i*12+1
                local v=raw:byte(at)
                if v>12 or raw:sub(at+1,at+3)~="\0\0\0" then break end
                if v==0 then gk=gk+1 end
                roles[i]=v
            end
            if gk==1 and roles[10] then return roles end
        end
    end
    return {}
end

function Coach.sample(st,s)
    if not Coach.dir or Coach.done or not st or not st.period or not st.clock_minutes then return end
    if not ((home_id==114 and away_id==101) or (home_id==101 and away_id==114)) then return end
    local minute=st.clock_minutes
    if st.period==1 and minute>=10 then Coach.finish("complete") return end
    if st.period~=1 or minute<0 or not s then return end
    local tick=H.int(s.game+0x1198,4)
    if not tick or tick<0 or tick==Coach.tick or H.int(s.game+0x116C,4)~=1 then return end
    if Coach.minute and minute<Coach.minute then Coach.finish("interrupted") return end
    local bx,_,bz,owner,sign=H.readBall(s,tick)
    if not bx then return end
    if not Coach.file and not Coach.start() then return end
    local function metres(v) return (string.format("%.2f",v):gsub(",",".")) end
    local data={minute,st.clock_seconds or -1,tick,home_id,away_id,st.home_score or -1,
        st.away_score or -1,s.own,sign==1 and 1 or -1,owner,metres(bx),metres(bz),
        s.h.level,s.a.level,s.h.plan+1,s.a.plan+1,CPU.key and 1 or 0,
        H.shots and H.shots.current or "inactive"}
    local count=0
    for side=0,1 do
        local roles=Coach.roles(side==0 and s.h or s.a)
        for slot=0,10 do
            local pm=H.ref(s.m,0x1DC0+(side*11+slot)*40,active_cfg.pm_vt,4,0x568)
            local raw=pm and memory.read(pm+0x55C,12)
            local x,z="",""
            if raw and #raw==12 then
                local px=memory.unpack("f",raw:sub(1,4))
                local pz=memory.unpack("f",raw:sub(9,12))
                if math.abs(px)<60 and math.abs(pz)<42 then
                    x,z=metres(px),metres(pz)
                    count=count+1
                end
            end
            data[#data+1]=roles[slot] or -1
            data[#data+1]=x
            data[#data+1]=z
        end
    end
    if tick~=H.int(s.game+0x1198,4) or H.int(s.game+0x116C,4)~=1 or count==0 then
        Coach.missed=Coach.missed+1
        return
    end
    if not Coach.file:write(table.concat(data,",").."\n") or not Coach.file:flush() then
        Coach.finish("write_error")
        return
    end
    Coach.n,Coach.tick,Coach.minute=Coach.n+1,tick,minute
    Coach.status=string.format("Coach10 REC | %d min | %d samples | %d/22 tracked",minute,Coach.n,count)
end

function H.clearCoach()
    if H.coach then
        H.coach.ctx.fhe_coach37=nil
        H.coach=nil
        H.release35()
        logf("Coach both OFF")
    end
end
function H.reset()
    H.clearCoach()
    H.release35()
    H.flow=nil H.identity=nil H.radar=nil
    H.last=nil H.sides={h={},a={}} H.preview=false H.live=nil H.note="Waiting for match clock"
    home_opp_red_since,home_opp_blue_since,away_opp_red_since,away_opp_blue_since=-1,-1,-1,-1
    home_quick_preset,away_quick_preset=0,0
    home_preset_last_min,away_preset_last_min=-99,-99
end
function H.drive(s,key,id,level,choice)
    local x,z,p=s[key],H.sides[key],H.plans[id]
    local label=x.human and "PLAYER" or "CPU"
    if not p and H.edit_mode=="paired" then return label.." | No EDIT profile" end
    local want=H.preview and 2 or choice
    local reason=""
    local matched_kind="live"
    if not x.human then
        local function issue(field,off,val,actual)
            local tick=H.int(s.game+0x1198,4) or 0
            local q=z[field]
            if not q or q.v~=val then
                q={v=val,n=0,seen=0,logged=false}
                z[field]=q
            end
            if actual==val then
                q.seen=q.seen+1
                if q.seen>=3 then q.wait=nil end
                if q.seen==2 and q.n>0 and not q.logged then
                    q.logged=true
                    z.preset_cd_until=tick+1800
                    logf("Team %d %s confirmed %d (cd 1800t, total %d/8)",id,field,val,z.preset_writes or 0)
                end
                return q.seen>=2 and "OK" or "checking"
            end
            q.seen=0
            if (z.preset_writes or 0)>=8 then return "cap" end
            if q.n>=3 then return "native override" end
            if z.preset_cd_until and tick<z.preset_cd_until and q.n==0 then return "cooldown" end
            if q.wait and q.wait>0 then q.wait=q.wait-1 return "pending" end
            if H.put(s,key,off,val) then
                q.n=q.n+1 q.wait=3
                z.preset_writes=(z.preset_writes or 0)+1
                logf("Team %d %s request %d attempt %d (total %d/8)",id,field,val,q.n,z.preset_writes)
                return "pending"
            end
            return "buffer busy"
        end
        local lv=H.levels and H.publish35(s,key,id,level) or "off"
        local qp="off"
        local ok_map,map_info=H.mapped(x,p)
        if ok_map and map_info=="paired" then matched_kind="paired" end
        if H.quick then
            if not ok_map then qp=map_info or "EDIT mismatch"
            elseif H.int(x.r+0xA26D,1)~=0 then qp="auto tactics active"
            elseif H.int(x.r+0xA270,1)~=1 and not H.put(s,key,0xA270,1) then qp="switch locked"
            else matched_kind=map_info or "live" qp=issue("preset",0x8E08,want,x.plan) end
        end
        reason=string.format(" | target M%d %s P%d %s",level,lv,want+1,qp)
    elseif p then
        local ok_map,map_info=H.mapped(x,p)
        if ok_map and map_info=="paired" then matched_kind="paired" end
    end
    x.roles=nil
    if not x.human and matched_kind=="paired" and p then
        x.roles=x.plan==0 and p[3] or x.plan==2 and p[4] or nil
    end
    local shape=(matched_kind=="paired" and p) and (x.plan==0 and p[1] or x.plan==2 and p[2] or "native") or (x.plan==1 and "native" or "live")
    local txt=string.format("%s %d | live M%d P%d %s",label,id,x.level,x.plan+1,shape)..reason
    if z.text~=txt then z.text=txt logf("%s",txt) end
    return txt
end


local function clear_match_session_state(no_write)
    Coach.finish("interrupted")
    if no_write then
        CPU.key=nil
    elseif in_active_match then
        H.applyPlayRows(nil)
    end
    H.reset()
    in_active_match = false
    mgr_seen_live_in_match = false
    home_ctx_cached = nil
    away_ctx_cached = nil
    home_id = nil
    away_id = nil
    current_difficulty = nil
    live_ovr_resolved = false
    home_quick_preset = 0
    away_quick_preset = 0
    home_preset_last_min = -99
    away_preset_last_min = -99
    home_opp_red_since = -1
    home_opp_blue_since = -1
    away_opp_red_since = -1
    away_opp_blue_since = -1
    match_time = 0
    match_period = 1
    home_score = 0
    away_score = 0
    last_update_min = -1
    last_update_period = -1
    last_update_diff = -1
    match_state_dirty = true
end


local function is_team_agg_press(t)
    local pid = t.profile or 4
    local d_line = t.def_line or 5
    return (pid == 2) or (pid == 1 and (t.pressing or 1) == 0) or (d_line >= 7 and (t.pressing or 1) == 0)
end

local function is_team_low_block(t)
    local pid = t.profile or 4
    local d_line = t.def_line or 5
    return (pid == 6) or (pid == 3 and (t.def_style or 0) == 1 and d_line <= 4)
end

local function calculate_dynamic_mentality(is_home, goal_diff, opp_ovr_gap, minute, period, info, opp_info, pulse, opp_posture_bias)
    local t = info or DEFAULT_TEAM_INFO
    local opp = opp_info or DEFAULT_TEAM_INFO
    local pid = t.profile or 4
    local ovr = t.ovr or 75
    local d_line = t.def_line or 5
    local is_agg_press = is_team_agg_press(t)
    local is_direct_high = ((pid == 3 or pid == 5) and ((t.pressing or 1) == 0 or d_line >= 6))
    local is_low_block = is_team_low_block(t)
    local opp_agg_press = is_team_agg_press(opp)
    local opp_low_block = is_team_low_block(opp)
    local is_et = (period >= 3)
    local late_allout = (is_et and minute >= 115) or (not is_et and minute >= 80)

    local mentality = 2 -- Neutral Green default

    if minute < 30 and period <= 1 then
        -- Opening Spell (0' - 30'): Reflects tactical identity & opponent matchup
        if goal_diff <= -2 then
            mentality = 3
        elseif goal_diff >= 2 then
            mentality = 1
        elseif goal_diff == 0 then
            if is_agg_press and (is_home or opp_ovr_gap >= 1 or opp_low_block or (pulse or 0) > 0.10 or ovr >= 77) then
                mentality = 3 -- Red: assertive early press
            elseif is_direct_high and (is_home or (pulse or 0) > 0.25) then
                mentality = 3 -- Red: sharp vertical pressing start
            elseif is_low_block and (not is_home or opp_agg_press or opp_ovr_gap <= -5) then
                mentality = 1 -- Blue: disciplined early block
            elseif pid == 1 and opp_low_block and is_home then
                mentality = 3 -- Red: push up to pin low block
            end
        elseif goal_diff == -1 and is_home and (ovr >= 76 or is_agg_press or is_direct_high) then
            mentality = 3
        end
    elseif minute < 60 then
        -- Middle Battle (30' - 60', covers both 1st half 30-45+ and 2nd half 45-59)
        if goal_diff <= -2 then
            mentality = 3
        elseif goal_diff >= 2 then
            mentality = 1
        elseif goal_diff == -1 then
            if is_agg_press or is_direct_high or is_home or opp_ovr_gap >= 2 then
                mentality = 3
            else
                mentality = 2
            end
        elseif goal_diff == 1 then
            if is_low_block or (not is_home and (opp_agg_press or opp_ovr_gap <= -3) and not is_agg_press) then
                mentality = 1
            else
                mentality = 2
            end
        else
            if (is_agg_press or is_direct_high or (pid == 1 and opp_low_block)) and (pulse or 0) > 0.05 and (is_home or ovr >= 76) then
                mentality = 3
            elseif (is_low_block or (pid == 3 and opp_agg_press and not is_home)) and opp_ovr_gap <= 0 then
                mentality = 1
            else
                mentality = 2
            end
        end
    elseif minute >= 60 and minute < 80 and not is_et then
        -- Tactical Pivot Window (60' - 79'): 2+ goal margin can escalate, 1 goal stays controlled
        if goal_diff <= -2 then
            mentality = (minute >= 70) and 4 or 3
        elseif goal_diff == -1 then
            mentality = 3
        elseif goal_diff >= 2 then
            mentality = (is_low_block and minute >= 72) and 0 or 1
        elseif goal_diff == 1 then
            mentality = (is_low_block or not is_agg_press) and 1 or 2
        else
            if is_agg_press or (is_direct_high and (pulse or 0) > 0.0) or (is_home and opp_ovr_gap >= 5) then
                mentality = 3
            elseif is_low_block then
                mentality = 1
            else
                mentality = 2
            end
        end
    else
        -- Late Game (80'+ or 105'+ ET): Full Red / Full Blue reserved for true endgame
        if goal_diff <= -2 then
            mentality = 4
        elseif goal_diff == -1 then
            mentality = (late_allout and (is_agg_press or pid == 1 or is_home)) and 4 or 3
        elseif goal_diff >= 2 then
            mentality = 0
        elseif goal_diff == 1 then
            mentality = (late_allout and (is_low_block or not is_home or opp_ovr_gap <= 0)) and 0 or 1
        else
            if (pid == 1 or pid == 2) and (is_home or ovr >= 81) and not late_allout then
                mentality = 3
            elseif is_low_block and not is_home then
                mentality = 1
            else
                mentality = 2
            end
        end
    end

    -- ATI: Respond to opponent's sustained live mentality (e.g. human pushing Red or parking Blue)
    if opp_posture_bias == 1 and goal_diff >= 0 and minute >= 15 then
        -- Opponent sustained Red/Full Red -> counter/low-block/balanced sides tighten to absorb & break
        if pid == 3 or pid == 6 or (pid == 4 and goal_diff >= 1) then
            mentality = math.min(mentality, 1)
        end
    elseif opp_posture_bias == -1 and goal_diff <= 0 and minute >= 20 then
        -- Opponent sustained Blue/Full Blue -> attacking/possession/press sides push up to pin them
        if pid == 1 or pid == 2 or (pid == 4 and is_home) then
            mentality = math.max(mentality, 3)
        end
    end

    if is_et and minute<115 then
        if goal_diff<0 then return 3 elseif goal_diff>0 then return 1 end
    end
    return clamp(mentality, 0, 4)
end

-- Organic chase thresholds. P2 stays available through the normal game controls.
local function calculate_quick_preset(home,gap,minute,period,level,own,opp,cur,switched)
    if gap>=0 then return 0 end
    local early=is_team_agg_press(own) or own.profile==1
    local pivot=(home and early) and 65 or 72
    if (own.profile==3 or own.profile==5) and opp.def_line>=7 then pivot=pivot-4 end
    if is_team_low_block(opp) and own.atk_style==1 then pivot=pivot-3 end
    if own.ovr>=opp.ovr+5 then pivot=pivot-2 end
    if gap<=-2 then pivot=55 end
    if period>=3 then pivot=(gap<=-2 and 92 or 100) end
    if cur==2 and period<3 then return 2 end
    if minute<pivot and level<4 then return 0 end
    if cur~=2 and minute-switched<6 and gap==-1 and level<4 then return 0 end
    return 2
end

-- ==============================================================================
-- 9. ORGANIC ENGINE TICK & MEMORY UPDATE
-- ==============================================================================
local function update_organic_engine()
    if not engine_enabled then return end
    if not in_active_match or not home_id or not away_id then return end

    if not H.live then return end
    -- Keep the existing mentality pulse separate from CpuLevel.
    local seed = (((home_id or 17) * 31) + ((away_id or 23) * 17)) % 100
    local wave_phase = (match_time / 5.0) * math.pi + (seed * 0.0628)
    local pulse = clamp(math.sin(wave_phase) * 0.65 + math.sin(wave_phase * 0.5 + 1.1) * 0.35, -1.0, 1.0)

    -- Calculate Live Mentality (with ATI opponent-mentality response), P1/P3
    local home_diff = home_score - away_score
    local away_diff = away_score - home_score
    local ovr_gap = (home_ovr or 75) - (away_ovr or 75)

    local h_ati_bias = 0
    local a_ati_bias = 0
    do
        local live_a_ment=H.live.a.human and H.live.a.level or 2
        local live_h_ment=H.live.h.human and H.live.h.level or 2
        if live_a_ment >= 3 then
            if home_opp_red_since < 0 then home_opp_red_since = match_time end
            home_opp_blue_since = -1
            if (match_time - home_opp_red_since) >= 3 then h_ati_bias = 1 end
        elseif live_a_ment >= 0 and live_a_ment <= 1 then
            if home_opp_blue_since < 0 then home_opp_blue_since = match_time end
            home_opp_red_since = -1
            if (match_time - home_opp_blue_since) >= 3 then h_ati_bias = -1 end
        else
            home_opp_red_since = -1
            home_opp_blue_since = -1
        end
        if live_h_ment >= 3 then
            if away_opp_red_since < 0 then away_opp_red_since = match_time end
            away_opp_blue_since = -1
            if (match_time - away_opp_red_since) >= 3 then a_ati_bias = 1 end
        elseif live_h_ment >= 0 and live_h_ment <= 1 then
            if away_opp_blue_since < 0 then away_opp_blue_since = match_time end
            away_opp_red_since = -1
            if (match_time - away_opp_blue_since) >= 3 then a_ati_bias = -1 end
        else
            away_opp_red_since = -1
            away_opp_blue_since = -1
        end
    end

    home_mentality = calculate_dynamic_mentality(true,  home_diff,  ovr_gap, match_time, match_period, home_info, away_info, pulse, h_ati_bias)
    away_mentality = calculate_dynamic_mentality(false, away_diff, -ovr_gap, match_time, match_period, away_info, home_info, -pulse, a_ati_bias)

    local new_h_qp = calculate_quick_preset(true, home_diff, match_time, match_period, home_mentality, home_info, away_info, home_quick_preset, home_preset_last_min)
    if new_h_qp ~= home_quick_preset then
        home_quick_preset = new_h_qp
        home_preset_last_min = match_time
    end
    local new_a_qp = calculate_quick_preset(false, away_diff, match_time, match_period, away_mentality, away_info, home_info, away_quick_preset, away_preset_last_min)
    if new_a_qp ~= away_quick_preset then
        away_quick_preset = new_a_qp
        away_preset_last_min = match_time
    end
end

-- ==============================================================================
-- 9.5 LEGEND AI NATIVE UNLOCK & HARDWARE IMMUNITY (FL27 & STEAM PES 2021)
-- ==============================================================================
local function find_sig_bounded(sig, lo, hi)
    if not memory or not memory.search then return nil end
    return memory.search(sig, lo, hi)
end

local function apply_legend_ai_fix_1()
    local exe_base = base_addr or 0x140000000
    local sig = "\x83\xFB\x05\x77\x43\x48\x8D"
    local patched_sig = "\x83\xFB\x06"
    local addr = nil
    local direct_rva = active_cfg and active_cfg.fix1_rva
    if direct_rva then
        local probe = memory.read(exe_base + direct_rva, 7)
        if probe == sig or (probe and probe:sub(1, 3) == patched_sig) then
            addr = exe_base + direct_rva
        end
    end
    if not addr then
        addr = find_sig_bounded(sig, exe_base + 0x1E00000, exe_base + 0x2300000)
            or find_sig_bounded(sig, exe_base + 0x1000000, exe_base + 0x2500000)
    end

    if not addr then
        logf("Legend AI Fix 1: Jump table signature not found.")
        return false
    end

    addr = numeric_address(addr)
    if not addr then return false end

    local cur = memory.read(addr, 3)
    if cur == "\x83\xFB\x06" then
        legend_ai_fix1_active = true
        logf("Legend AI Fix 1: Jump table already patched to cmp ebx, 6.")
        return true
    end

    local exe_base = base_addr or 0x140000000
    local table_rva = memory.unpack("i32", memory.read(addr + 15, 4))
    local orig_table_abs = exe_base + table_rva

    -- Method A: In-place relay using alignment padding at addr + 0x57
    local align_sig = "\x33\xDB\x66\x66\x0F\x1F\x84\x00\x00\x00\x00\x00"
    local cur_align = memory.read(addr + 0x57, 12)
    local cur_tab_pad = memory.read(orig_table_abs + 24, 4)

    if cur_align == align_sig and cur_tab_pad == "\xCC\xCC\xCC\xCC" then
        -- In-place relay:
        -- EB 07          jmp +7 (to 31 DB 90 -> xor ebx, ebx; nop)
        -- BA 06 00 00 00 mov edx, 6
        -- EB DB          jmp -0x25 (to return address at addr + 0x3B)
        -- 31 DB          xor ebx, ebx
        -- 90             nop
        local relay_code = "\xEB\x07\xBA\x06\x00\x00\x00\xEB\xDB\x31\xDB\x90"
        memory.write(addr + 0x57, relay_code)

        local relay_rva = (addr - exe_base) + 0x57 + 2
        memory.write(orig_table_abs + 24, memory.pack("i32", relay_rva))

        memory.write(addr + 2, "\x06") -- cmp ebx, 6
        legend_ai_fix1_active = true
        logf("Legend AI Fix 1: Applied In-Place Relay at %s (Relay RVA: %s) - Legend Slot 6 Unlocked!", safe_hex(addr), safe_hex(relay_rva))
        return true
    end

    -- Method B: Codecave allocation fallback (Relocated table within +/-2GB)
    local cave_addr = nil
    if alloc_near then
        local allocated = alloc_near(addr, 128, exe_base)
        if allocated then cave_addr = numeric_address(allocated) end
    end
    if not cave_addr and memory.allocate_codecave then
        local allocated = numeric_address(memory.allocate_codecave(128))
        if allocated and math.abs((addr + 0x3B) - (allocated + 38)) < 0x7FFF0000 then
            cave_addr = allocated
        end
    end

    if cave_addr and math.abs((addr + 0x3B) - (cave_addr + 38)) < 0x7FFF0000 and math.abs(cave_addr - exe_base) < 0x7FFF0000 then
        local orig_pointers = memory.read(orig_table_abs, 24)
        memory.write(cave_addr, orig_pointers)

        local mini_cave_addr = cave_addr + 28
        local return_addr = addr + 0x3B
        local rel32 = return_addr - (mini_cave_addr + 10)

        local cave_code = "\xBA\x06\x00\x00\x00\xE9" .. memory.pack("i32", rel32)
        memory.write(mini_cave_addr, cave_code)

        local mini_cave_rva = mini_cave_addr - exe_base
        memory.write(cave_addr + 24, memory.pack("i32", mini_cave_rva))

        local new_table_rva = cave_addr - exe_base
        memory.write(addr + 15, memory.pack("i32", new_table_rva))
        memory.write(addr + 2, "\x06")

        legend_ai_fix1_active = true
        logf("Legend AI Fix 1: Applied Codecave Relocation at %s -> Cave %s", safe_hex(addr), safe_hex(cave_addr))
        return true
    end

    logf("Legend AI Fix 1: Failed to apply in-place or codecave patch.")
    return false
end

local function apply_legend_ai_fix_2()
    local exe_base = base_addr or 0x140000000
    local sig = "\xBA\x02\x00\x00\x00\x83\xF9\x05\x77\x39"
    local patched = "\x85\xC9\xB8\x02\x00\x00\x00\x74\x06\x83\xF9\x06\x0F\x46\xC1\xC3"
    local addr = nil
    local direct_rva = active_cfg and active_cfg.fix2_rva
    if direct_rva then
        local probe = memory.read(exe_base + direct_rva, 16)
        if (probe and probe:sub(1, 10) == sig) or probe == patched then
            addr = exe_base + direct_rva
        end
    end
    if not addr then
        addr = find_sig_bounded(sig, exe_base + 0x1E00000, exe_base + 0x2300000)
            or find_sig_bounded(sig, exe_base + 0x1000000, exe_base + 0x2500000)
    end

    if not addr then
        logf("Legend AI Fix 2: Dispatcher signature not found.")
        return false
    end

    addr = numeric_address(addr)
    if not addr then return false end

    local expected = "\xBA\x02\x00\x00\x00\x83\xF9\x05\x77\x39\x48\x63\xC1\x4C\x8D\x05"
    local cur = memory.read(addr, 16)
    local patch = "\x85\xC9\xB8\x02\x00\x00\x00\x74\x06\x83\xF9\x06\x0F\x46\xC1\xC3"

    if cur == patch then
        legend_ai_fix2_active = true
        logf("Legend AI Fix 2: Dispatcher patch already active.")
        return true
    end

    if cur == expected then
        memory.write(addr, patch)
        legend_ai_fix2_active = true
        logf("Legend AI Fix 2: Crash-Proof Dispatcher Patch Applied at %s (Legend Level 6 Enabled)!", safe_hex(addr))
        return true
    end

    logf("Legend AI Fix 2: Byte mismatch at %s.", safe_hex(addr))
    return false
end

local function apply_div_zero_guard()
    local exe_base = base_addr or 0x140000000
    local sig = "\x33\xD2\x44\x0F\xB6\xC3\x48\x8B\x81\x70\x02\x00\x00"
    local addr = nil
    local direct_rva = active_cfg and active_cfg.div0_rva
    if direct_rva then
        local probe = memory.read(exe_base + direct_rva, 13)
        if probe == sig or (probe and probe:sub(1, 1) == "\xE9") then
            addr = exe_base + direct_rva
        end
    end
    if not addr then
        addr = find_sig_bounded(sig, exe_base + 0x0500000, exe_base + 0x0A00000)
    end

    if not addr then
        logf("DivZero Guard: Signature not found.")
        return false
    end

    addr = numeric_address(addr)
    if not addr then return false end

    local first_byte = memory.read(addr, 1)
    if first_byte == "\xE9" then
        div_zero_guard_active = true
        logf("DivZero Guard: Already active at %s.", safe_hex(addr))
        return true
    end

    local cave_addr = nil
    if alloc_near then
        local allocated = alloc_near(addr, 64, exe_base)
        if allocated then cave_addr = numeric_address(allocated) end
    end
    if not cave_addr and memory.allocate_codecave then
        local allocated = numeric_address(memory.allocate_codecave(64))
        if allocated and math.abs(allocated - addr) < 0x7FFF0000 then
            cave_addr = allocated
        end
    end

    if cave_addr and math.abs(cave_addr - addr) < 0x7FFF0000 then
        local return_addr = addr + 6
        local jmp_rel32 = return_addr - (cave_addr + 19)
        local cave_code = "\x33\xD2\x44\x0F\xB6\xC3\x45\x85\xC0\x75\x03\x41\xFF\xC0\xE9" .. memory.pack("i32", jmp_rel32)
        memory.write(cave_addr, cave_code)

        local hook_rel32 = cave_addr - (addr + 5)
        local hook_code = "\xE9" .. memory.pack("i32", hook_rel32) .. "\x90"
        memory.write(addr, hook_code)

        div_zero_guard_active = true
        logf("DivZero Guard: Hardware Immunity Codecave Applied at %s -> Cave %s!", safe_hex(addr), safe_hex(cave_addr))
        return true
    else
        logf("DivZero Guard: Codecave unavailable (Dispatcher Fix 2 provides software safety).")
        return false
    end
end

-- FL27 only. "native" leaves the executable untouched. "wide" opts back
-- into the old ShotAngleFreedom settings on either supported game.
H.shotMode = "selective"

-- Only the private float table changes during play. No live instruction edits.
function H.setShotProfile(name)
    local t=H.shots
    if not t or t.current==name then return end
    local bytes=t[name]
    memory.write(t.addr,bytes)
    if memory.read(t.addr,#bytes)~=bytes then
        memory.write(t.addr,t.native)
        H.shots=nil
        logf("ThinkUnitShoot: profile write failed, restart the game")
        return
    end
    t.current=name
end

function H.installShots()
    local selective=H.shotMode=="selective" and detected_env=="fl27"
    if not selective and H.shotMode~="wide" then return end
    if not memory or not memory.read or not memory.write or not memory.pack or not memory.unpack then return end
    local exe_base = base_addr or 0x140000000
    -- Two checks use the same prime facing threshold.
    local gates = {
        {
            name = "Gate1_dot064",
            aob = "\x48\x8D\x53\x18\xE8",
            full_len = 31,
            check = function(b)
                return b:sub(10, 13) == "\xF3\x0F\x10\x0D" and b:sub(18, 22) == "\x0F\x2F\xC8\x0F\x87" and b:sub(27, 31) == "\xF3\x44\x0F\x10\x25"
            end,
            disp_off = 13, next_rip_off = 17, cave_off = 0, expected = 0.64
        },
        {
            name = "Gate2a_dot081",
            aob = "\x48\x8D\x53\x18\xE8",
            full_len = 22,
            check = function(b)
                return b:sub(10, 13) == "\xF3\x0F\x10\x0D" and b:sub(18, 22) == "\x0F\x2F\xC8\x77\x14"
            end,
            disp_off = 13, next_rip_off = 17, cave_off = 4, expected = 0.81
        },
        {
            name = "Gate2b_dot081",
            aob = "\x0F\x2F\xF7\x0F\x82",
            full_len = 18,
            check = function(b)
                return b:sub(10, 12) == "\x0F\x2F\x05" and b:sub(17, 18) == "\x0F\x86"
            end,
            disp_off = 12, next_rip_off = 16, cave_off = 4, expected = 0.81
        },
        {
            name = "Gate3_dist16",
            aob = "\x48\x8B\x47\x28\xF3\x0F\x10\x05",
            full_len = 21,
            check = function(b)
                return b:sub(13, 21) == "\x0F\x2F\x80\x3C\x0B\x00\x00\x0F\x86"
            end,
            disp_off = 8, next_rip_off = 12, cave_off = 8, expected = 16.0
        },
        {
            name = "Gate4_ang40",
            aob = "\x48\x8B\x47\x28\xF3\x44\x0F\x10\x05",
            full_len = 40,
            check = function(b)
                return b:sub(14, 27) == "\x44\x0F\x2F\x80\x3C\x0B\x00\x00\x76\x3D\xF3\x0F\x10\x05"
                    and b:sub(32, 40) == "\x0F\x2F\x80\x40\x0B\x00\x00\x76\x2C"
            end,
            disp_off = 27, next_rip_off = 31, cave_off = 12, expected = 40.0
        },
        {
            name = "Gate5_ang70",
            aob = "\x66\x0F\x5A\xC9\x0F\x2F\x0D",
            full_len = 16,
            check = function(b)
                return b:sub(12, 16) == "\x76\x1B\x45\x8B\xC6"
            end,
            disp_off = 7, next_rip_off = 11, cave_off = 16, expected = 70.0
        }
    }

    local search_fn = memory.search or memory.search_process
    local direct_map = active_cfg and active_cfg.shot_rvas or {}
    local search_start = exe_base + 0x2100000
    local search_end = exe_base + 0x2150000
    local matched = {}
    for _, g in ipairs(gates) do
        local hit = nil
        local drva = direct_map[g.name]
        if drva then
            local cand = exe_base + drva
            local buf = memory.read(cand, g.full_len)
            if buf and #buf == g.full_len and buf:sub(1, #g.aob) == g.aob and g.check(buf) then
                hit = cand
            end
        end
        if not hit and not selective and search_fn then
            local function scan_range(lo, hi)
                local pos = lo
                while pos < hi do
                    local ok, found = pcall(search_fn, g.aob, pos, hi)
                    if not ok or not found then break end
                    local fnum = numeric_address(found)
                    local buf = memory.read(fnum, g.full_len)
                    if buf and #buf == g.full_len and g.check(buf) then
                        return fnum
                    end
                    pos = fnum + 1
                end
                return nil
            end
            hit = scan_range(search_start, search_end)
               or scan_range(exe_base + 0x2080000, exe_base + 0x2200000)
        end
        if hit then
            matched[#matched + 1] = { gate = g, addr = hit }
        else
            logf("ShotAngleFreedom: %s not matched.", g.name)
        end
    end

    -- Exact native FL27 floats, including squared facing thresholds.
    local stock=detected_env=="fl27" and {
        Gate1_dot064="\x0b\xd7\x23\x3f",Gate2a_dot081="\x28\x5c\x4f\x3f",Gate2b_dot081="\x28\x5c\x4f\x3f"
    } or {}
    local native={}
    -- Validate every original operand before redirecting any of them.
    if #matched~=#gates then
        logf("ThinkUnitShoot: incomplete signatures, skipping shot tuning")
        return
    end
    for _,m in ipairs(matched) do
        local g=m.gate
        m.site=m.addr+g.disp_off
        m.nextIP=m.addr+g.next_rip_off
        m.orig=memory.read(m.site,4)
        if not m.orig or #m.orig~=4 then return end
        local src=m.nextIP+memory.unpack("i32",m.orig)
        if src<exe_base or src+4>exe_base+0x4000000 or
           memory.read(src,4)~=(stock[g.name] or memory.pack("f",g.expected)) then
            logf("ThinkUnitShoot: unexpected value at %s, skipping shot tuning",g.name)
            return
        end
        native[1+g.cave_off/4]=stock[g.name] or memory.pack("f",g.expected)
    end

    local anchor=matched[1].addr
    local addr=alloc_near(anchor,64,exe_base)
    if not addr and memory.allocate_codecave then
        addr=numeric_address(memory.allocate_codecave(64))
    end
    if not addr or addr==0 then
        logf("ThinkUnitShoot: no private float storage")
        return
    end
    for _,m in ipairs(matched) do
        local delta=addr+m.gate.cave_off-m.nextIP
        if math.abs(delta)>=0x7FFF0000 then return end
        m.new=memory.pack("i32",delta)
    end
    -- Body facing dot, prime cone dot, priority distance (m), inner/outer angles (degrees).
    local function limits(body,prime,dist,inner,outer)
        local pack=memory.pack
        return pack("f",body)..pack("f",prime)..pack("f",dist)..pack("f",inner)..pack("f",outer)
    end
    local t={
        addr=addr, current="native",
        native=table.concat(native),
        open=limits(0.66,0.83,19,38,66),
        marked=limits(0.84,0.94,9,23,48),
    }
    local initial=selective and t.native or limits(0.30,0.3827,26,67.5,82)
    memory.write(addr,initial)
    if memory.read(addr,#initial)~=initial then return end
    for i,m in ipairs(matched) do
        memory.write(m.site,m.new)
        if memory.read(m.site,4)~=m.new then
            for j=i,1,-1 do
                local prev=matched[j]
                memory.write(prev.site,prev.orig)
            end
            logf("ThinkUnitShoot: redirect failed, rolled back shot tuning")
            return
        end
    end
    if selective then H.shots=t end
    logf("ThinkUnitShoot: %s, verified 6/6 gates",H.shotMode)
end

-- ==============================================================================
-- 10. SIDER HOOKS & EVENT HANDLERS
-- ==============================================================================
function M.init(ctx)
    current_ctx = ctx
    H.reset()
    ctx.register("overlay_on",M.overlay_on)
    ctx.register("key_down",M.key_down)
    if not detect_environment(ctx) then
        H.note=string.format("%s env detect failed (base=%s)",detected_env or "EXE",safe_hex(base_addr)) logf(H.note) return
    end
    if not H.build() then
        H.note=string.format("%s build check failed",detected_env or "EXE") logf(H.note) return
    end
    resolve_table_address()
    if detected_env=="fl27" and table_base~=base_addr+active_cfg.table_rva then H.note="FL27 table mismatch" logf(H.note) return end
    if detected_env=="steam" and (not table_base or table_base==0) then H.note="Steam table not found" logf(H.note) return end
    if not CPU.backup() then CPU.fault=true end
    load_teams_db()
    if not H.load(ctx) then H.note="Check paired database" logf(H.note) return end
    H.ready=true
    Coach.arm(ctx)
    local ok35,on35=pcall(H.install35)
    logf("3.5 mentality arbitration %s",ok35 and on35 and "active" or "unavailable - native")
    H.installPass()
    local passOK=pcall(H.receiver.install)
    if not passOK then logf("Receiver screen initialization failed") end
    -- Apply Legend AI Native Fixes (Jump Table Expansion, Dispatcher Patch, Hardware Immunity)
    apply_legend_ai_fix_1()
    apply_legend_ai_fix_2()
    apply_div_zero_guard()
    H.installShots()

    if duel_neutralizer_enabled then
        apply_duel_neutralizer(true)
    else
        apply_duel_neutralizer(false)
        logf("Duel Penalty Neutralizer -> DISABLED (Vanilla Scripted Duels)")
    end

    in_active_match=false
    ctx.register("set_teams",M.set_teams)
    ctx.register("context_reset",M.context_reset)
    ctx.register("display_frame",M.display_frame)
    is_initialized=true
    logf("FHE 3.7.3-test ready | %s | CPU P1/P3 and mentality",detected_env=="fl27" and "FL27" or "Steam PES 2021")
end

function M.context_reset(ctx)
    if ctx then ctx.fox_cpu_info = nil end
    H.release35()
    clear_match_session_state(true)
    H.note="Menu / context reset"
end

function M.set_teams(ctx, home, away)
    if not engine_enabled then return end
    if not home or not away then
        clear_match_session_state()
        return
    end
    clear_match_session_state()
    in_active_match = true
    mgr_seen_live_in_match = false
    match_state_dirty = true
    last_update_min = -1
    last_update_period = -1
    last_update_diff = -1
    home_id = home
    away_id = away

    home_info = get_team_info(home)
    away_info = get_team_info(away)
    if ctx then ctx.fox_cpu_info = { home = home_info, away = away_info } end

    home_profile_id = home_info.profile or 4
    away_profile_id = away_info.profile or 4
    home_ovr = home_info.ovr or 75
    away_ovr = away_info.ovr or 75
    live_ovr_resolved = false

    home_score = 0
    away_score = 0

    home_style_name = STYLE_NAMES[home_profile_id] or "Balanced (Pragmatic)"
    away_style_name = STYLE_NAMES[away_profile_id] or "Balanced (Pragmatic)"

    logf("FHE fixture %d (%d) v %d (%d)",home_id,home_ovr,away_id,away_ovr)
end

local function poll_match_stats(ctx)
    if ctx and ctx.difficulty ~= nil and ctx.difficulty ~= current_difficulty then
        current_difficulty = ctx.difficulty
        match_state_dirty = true
    end
    local stats = match and match.stats and match.stats()
    if not stats and _G.match and _G.match.stats then
        stats = _G.match.stats()
    end

    local new_min = stats and stats.clock_minutes or nil
    local new_period = stats and stats.period or nil
    if new_period == nil and new_min ~= nil and new_min > 45 then
        new_period = 2
    end
    local h_new = stats and stats.home_score or nil
    local a_new = stats and stats.away_score or nil

    if new_min ~= nil and new_min ~= match_time then
        match_time = new_min
        match_state_dirty = true
    end
    if new_period ~= nil and new_period ~= match_period then
        match_period = new_period
        match_state_dirty = true
    end
    if h_new ~= nil and a_new ~= nil then
        if h_new ~= home_score or a_new ~= away_score then
            home_score = h_new
            away_score = a_new
            match_state_dirty = true
        end
    end
    return stats
end

-- Share the opponent scan with the tactical observer. Extra shot samples
-- must not contribute to the possession and tactical history.
function H.pressure(s,owner,x,z,sign,shotOnly)
    local dir=(sign==1 and 1 or -1)*(owner==1 and 1 or -1)
    local depth=x*dir
    -- Use actual possession, not the delayed team/zone estimate. Start
    -- ahead of the box so a CPU carrying the ball in is already constrained.
    local goalX,goalZ=(52.5-depth)*dir,-z
    local goalDist=math.sqrt(goalX*goalX+goalZ*goalZ)
    local cpuAttack=H.shots and not s[owner==1 and "h" or "a"].human
        and depth>=29 and math.abs(z)<=24 and goalDist>5.5
    if shotOnly and not cpuAttack then
        H.setShotProfile("native")
        return
    end
    local marked=false
    local nearby,middle,seen=0,0,0
    for slot=(2-owner)*11,(2-owner)*11+10 do
        local pm=H.ref(s.m,0x1DC0+slot*40,active_cfg.pm_vt,4,0x568)
        if pm then
            local buf=memory.read(pm+0x55C,12)
            if buf and #buf==12 then
                local px=memory.unpack("f",buf:sub(1,4))
                local pz=memory.unpack("f",buf:sub(9,12))
                if math.abs(px)<60 and math.abs(pz)<42 then
                    seen=seen+1
                    local dx,dz=px-x,pz-z
                    local d2=dx*dx+dz*dz
                    if d2<=25 then nearby=nearby+1 end
                    if cpuAttack and not marked then
                        -- Close marker, or a defender in the first 6 m of the
                        -- shot lane. Do not count a keeper on the goal line.
                        local along=(dx*goalX+dz*goalZ)/goalDist
                        local across=math.abs(dx*goalZ-dz*goalX)/goalDist
                        marked=d2<=2.5*2.5 or (along>0 and along<math.min(6,goalDist-2) and across<=1)
                    end
                    if math.abs(pz)<13 and dx*dir>=0 and dx*dir<=24 then middle=middle+1 end
                end
            end
        end
    end
    local profile="native"
    if cpuAttack and seen>=9 then profile=marked and "marked" or "open" end
    H.setShotProfile(profile)
    return depth,nearby,middle,seen
end

-- Actual control, not a predicted receiver or last touch. Samples at 1/12 display rate.
-- Observed play only. One sample per moving live poll, no credit for loose balls.
H.detail=true
function H.observe(s,owner,x,z,sign)
    local r=H.radar
    if not r or r.period~=match_period or r.hs~=home_score or r.as~=away_score then
        r={period=match_period,hs=home_score,as=away_score,t=0,list={},h={},a={}}
        H.radar=r
    end
    if not owner then
        H.setShotProfile("native")
        if H.flow.loose>5 then r.last=nil end
        return
    end
    local depth,nearby,middle,seen=H.pressure(s,owner,x,z,sign,false)
    local loss
    if r.last~=owner then
        if r.last and r.prev< -12 then loss=r.last end
        r.start=depth
    end
    r.last=owner r.prev=depth
    r.start=math.min(r.start,depth)
    r.t=r.t+1
    r.list[(r.t-1)%150+1]={side=owner,d=depth,loss=loss,advance=depth-r.start>=14,
        tracked=seen>=9,press=nearby>=1,block=middle>=4}
end

function H.tactic(s,k,base)
    local r=H.radar
    if not r or s[k].human then return base end
    local home=k=="h"
    local side=home and 1 or 2
    local team=home and home_id or away_id
    local q=r[k]
    local gap=(r.hs-r.as)*(home and 1 or -1)
    if not q.last or r.t-q.last>=10 then
        q.last=r.t
        local n,own,high,deep,press,block,advance,seen,loss,threat,territory= #r.list,0,0,0,0,0,0,0,0,0,0
        for _,v in ipairs(r.list) do
            if v.side==side then
                own=own+1
                if v.d>17 then high=high+1 end
                if v.d< -12 then deep=deep+1 end
                if v.advance then advance=advance+1 end
                if v.tracked then
                    seen=seen+1
                    if v.press then press=press+1 end
                    if v.block then block=block+1 end
                end
            elseif v.d>17 then threat=threat+1 end
            if v.loss==side then loss=loss+1 end
            if (v.side==side and v.d>0) or (v.side~=side and v.d<0) then territory=territory+1 end
        end
        local function pct(a,b) return math.floor(100*a/math.max(b,1)+0.5) end
        local pos,tilt,prog=pct(own,n),pct(territory,n),pct(advance,own)
        local pressure,crowd=pct(press,seen),pct(block,seen)
        local tracked=seen>=12
        local function show(x) return tracked and (x.."%") or "--" end
        q.stats=string.format("CPU %s  |  Control %d%%   Opp half %d%%   Progress %d%%   Under press %s   Centre packed %s   Deep losses %d   Threat %d%%",
            home and "H" or "A",pos,tilt,prog,show(pressure),show(crowd),loss,pct(threat,n))
        local p=H.plans[team]
        local function line(shape) return tonumber(shape:match("(%d+)$")) or 1 end
        local attack=line(p[2])>line(p[1])
        local reason
        local exposed=threat>=12 and threat>=n*.28
        local stuck=own>=16 and high<=own*.18 and prog<32
        if n>=40 then
            if exposed and (attack or gap>0) then reason="protect depth"
            elseif exposed and tilt<40 and pos<43 then reason="under siege"
            elseif loss>=2 or (tracked and pressure>=48 and deep>=10 and prog<35) then reason="escape press"
            elseif tracked and crowd>=42 and own>=18 and (stuck or tilt>=52) then reason="packed centre"
            elseif stuck and deep>=own*.50 and tilt<45 then reason="build-up stalled"
            elseif stuck and pos>=55 and tilt>=50 then reason="sterile control"
            elseif tracked and pressure>=55 and pos<42 and tilt<40 then reason="pressure overload" end
        end
        local wanted=reason and reason~="protect depth" and 2 or 0
        if gap>0 and attack then wanted=0 reason="hold lead" end
        if not reason and not tracked and q.plan==2 then wanted=2 end
        if q.vote~=wanted then q.votes=0 q.vote=wanted end
        q.votes=(q.votes or 0)+1
        q.plan=q.plan or 0
        local hold=math.max(0,(q.changed or -216)+216-r.t)
        if wanted~=q.plan and q.votes>=3 and hold==0 then
            q.plan=wanted q.changed=r.t q.trigger=reason
            logf("Adaptive %d P%d | %s | %s",team,wanted+1,reason or "pressure eased",q.stats)
        end
        if n<40 then q.why="reading play "..n.."/40"
        elseif wanted~=q.plan then q.why=(reason or "pressure eased")..(hold>0 and " | holding shape" or " | assessing")
        else q.why=reason or (q.plan==2 and not tracked and "holding (low tracking)" or "base shape") end
    end
    local choice=base==2 and 2 or q.plan
    local why=base==2 and "chasing score" or q.why
    if H.preview then choice=2 why="manual preview" end
    q.label=not H.quick and "native preset control" or ("P"..(choice+1).." "..H.plans[team][choice==2 and 2 or 1].." | "..why)
    return choice
end

function H.panel(msg)
    local r=H.radar
    if not r then return msg end
    for _,k in ipairs({"h","a"}) do
        local q=r[k]
        if q.label then
            msg=msg.."\n"..(k=="h" and "Home" or "Away").." decision  |  "..q.label
            if H.detail then msg=msg.."\n"..q.stats end
        end
    end
    return msg
end

function H.readBall(s,stamp)
    local b=H.ref(s.m,0x28,active_cfg.ball_vt,4,0x94)
    local ai=H.ref(s.m,0x2950,active_cfg.ai_vt,8,0x26020)
    local sign=H.int(s.h.r+0x254,1)
    local away=H.int(s.a.r+0x254,1)
    if not b or not ai or not ((sign==1 and away==255) or (sign==255 and away==1)) then
        return nil,"missing"
    end
    local xyz=memory.read(b+0x88,12)
    local id=H.int(ai+0x2601C,4)
    if not xyz or #xyz~=12 or not id or (id~=255 and (id<0 or id>21)) or
        stamp~=H.int(s.game+0x1198,4) then return nil,"retry" end
    local x=memory.unpack("f",xyz:sub(1,4))
    local y=memory.unpack("f",xyz:sub(5,8))
    local z=memory.unpack("f",xyz:sub(9,12))
    if not (math.abs(x)<=52.6 and y>=0 and y<30 and math.abs(z)<=34.1) then
        return nil,"out"
    end
    return x,y,z,id,sign
end

-- Recheck possession every three display frames near goal. Use fresh
-- verified buffers even when only a few frames have passed.
function H.pollShot(ctx)
    if ctx.home_team==home_id and ctx.away_team==away_id then
        local s=H.snapshot()
        if H.same(s,H.live) and H.int(s.game+0x116C,4)==1 then
            local stamp=H.int(s.game+0x1198,4)
            if stamp and stamp>=H.flow.frame then
                local x,_,z,id,sign=H.readBall(s,stamp)
                if x and id~=255 then
                    H.pressure(s,id<11 and 1 or 2,x,z,sign,true)
                    return
                end
            end
        end
    end
    H.setShotProfile("native")
end

function H.fluid(s,h,a)
    local stamp=H.int(s.game+0x1198,4)
    if not stamp or stamp<0 or H.int(s.game+0x116C,4)~=1 then
        H.flow=nil
        return nil,nil,"Restart / native control"
    end
    local f=H.flow
    if not f or f.period~=match_period or (f.frame and stamp<f.frame) then
        f={period=match_period,started=stamp,age=0,loose=0} H.flow=f
    end
    if f.frame==stamp then return nil,nil,"Clock stopped | "..(f.label or "waiting"),true end
    if f.frame and stamp-f.frame>72 then
        f={period=match_period,started=stamp,age=0,loose=0} H.flow=f
    end
    local x,y,z,id,sign=H.readBall(s,stamp)
    if not x then
        if y=="retry" then return nil,nil,"Resampling ball",true end
        H.flow=nil
        if y=="out" then return nil,nil,"Ball out | native control" end
        H.setShotProfile("native")
        H.radar=nil return h,a,"Base tactics | no telemetry"
    end
    f.checkShots=H.shots and math.abs(x)>=25 and not (s.h.human and s.a.human)
    f.frame=stamp
    -- 105 x 68 m pitch, penalty area plus a 3 m approach margin.
    f.nearBox = math.abs(x) >= 33 and math.abs(z) <= 23.16
    local live=id~=255
    local owner=live and (id<11 and 1 or 2) or nil
    if live then
        f.loose=0
        local progress=x*(sign==1 and 1 or -1)*(owner==1 and 1 or -1)
        local zone=progress< -17 and -1 or (progress>17 and 1 or 0)
        if f.owner==owner then
            if f.zone==-1 and progress< -13 then zone=-1 end
            if f.zone==1 and progress>13 then zone=1 end
        end
        if owner~=f.nextSide or zone~=f.nextZone then
            f.nextSide=owner f.nextZone=zone f.age=0
        end
        f.age=f.age+1
        if f.age>=2 then f.owner=owner f.zone=zone end
    else
        f.age=0 f.loose=f.loose+1
        if f.loose>5 then f.owner=nil f.zone=nil end
    end
    H.observe(s,owner,x,z,sign)
    local same_ctx=f.baseH==h and f.baseA==a and f.hs==home_score and f.as==away_score
    local function adapt(side,base,profile,prev)
        if not f.owner or (owner and owner~=f.owner) then return prev or base end
        local ours=side==f.owner
        local gap=(home_score-away_score)*(side==1 and 1 or -1)
        local late=match_time>=75 or match_period>=3
        if late and (base==0 or base==4) then return base end
        local target=base
        if ours then
            if f.zone<0 then target=1
            elseif f.zone==0 then target=base
            else target=3 end
            if profile and profile.atk_style==0 and f.zone<0 then target=2 end
        elseif f.zone==1 then target=1
        elseif f.zone==0 then target=base
        elseif profile and is_team_agg_press(profile) and gap<=0 then target=3
        else target=2 end
        -- Score response. Leave endgame, presets, pass and shot logic alone.
        if match_period<=2 and match_time<60 then
            if gap<0 then
                -- Don't retreat into blue when chasing. Commit in midfield at -2.
                target=math.max(target,2)
                if gap<=-2 and ours and f.zone==0 then target=3 end
            elseif gap==0 and match_time<30 and base==2 and profile and not is_team_low_block(profile) then
                target=math.max(target,2)
            end
        end
        if late and gap<0 then target=math.max(target,base) end
        if late and gap>0 then target=math.min(target,base) end
        return math.max(base-1,math.min(base+1,target))
    end
    f.label=string.format("XYZ %.1f %.1f %.1f | %s | %s",x,y,z,
        live and ((owner==1 and "H" or "A")..id) or "loose",
        f.owner and ((f.owner==1 and "Home " or "Away ")..({"build","middle","final"})[f.zone+2]) or "transition")
    local hl=adapt(1,h,teams_db[home_id],same_ctx and f.lastH or nil)
    local al=adapt(2,a,teams_db[away_id],same_ctx and f.lastA or nil)
    -- Keep control unknown on a loose ball or flip. Hold the last level across all tiers, never the owner.
    if live then f.lastControl=stamp end
    if not live then f.waiting=true end
    if live and f.age>=2 then f.waiting=false end
    if f.waiting and same_ctx then
        if f.lastH then hl=f.lastH end
        if f.lastA then al=f.lastA end
    end
    if same_ctx and f.lastH and f.changeH and stamp-f.changeH<108 and math.abs(hl-f.lastH)==1 then hl=f.lastH end
    if same_ctx and f.lastA and f.changeA and stamp-f.changeA<108 and math.abs(al-f.lastA)==1 then al=f.lastA end
    if hl~=f.lastH then f.changeH=stamp end
    if al~=f.lastA then f.changeA=stamp end
    f.lastH,f.lastA,f.baseH,f.baseA,f.hs,f.as=hl,al,h,a,home_score,away_score
    return hl,al,f.label
end

function M.display_frame(ctx)
    if not engine_enabled or not H.ready then return end
    frame_counter=(frame_counter+1)%12
    if frame_counter%3==0 then H.receiver.poll(ctx) end
    if frame_counter~=0 then
        if frame_counter%3==0 and H.flow and H.flow.checkShots and H.live then
            H.pollShot(ctx)
        end
        return
    end
    if not ctx.home_team or not ctx.away_team then
        H.release35() if in_active_match then clear_match_session_state() end
        return
    end
    if not in_active_match or ctx.home_team~=home_id or ctx.away_team~=away_id then
        M.set_teams(ctx,ctx.home_team,ctx.away_team)
    end
    if not H.plans[home_id] or not H.plans[away_id] then H.applyPlayRows(nil) H.release35() H.note="Unmapped teams" return end
    local st=poll_match_stats(ctx)
    local s=st and st.period==1 and st.clock_minutes and st.clock_minutes<10 and Coach.dir and not Coach.done and H.snapshot()
    if Coach.dir and not Coach.done then
        local ok=pcall(Coach.sample,st,s)
        if not ok then
            Coach.done=true
            Coach.status="Coach10 recorder error"
            logf("%s",Coach.status)
        end
    end
    if not st or not st.period or st.period<1 or st.period>4 or not st.clock_minutes
        or st.home_score==nil or st.away_score==nil or (st.clock_minutes<=0 and (st.clock_seconds or 0)<=0) then
        H.applyPlayRows(nil)
        H.release35() H.live=nil H.last=nil H.flow=nil H.note="Waiting for match clock"
        if st and st.period==5 then H.note="Shootout | native control" end
        return
    end
    s=s or H.snapshot()
    if not s then
        H.release35() H.note="Waiting for verified FL27 buffers" H.last=nil H.live=nil
        H.flow=nil H.applyPlayRows(nil)
        return
    end
    if not H.same(H.last,s) then
        H.applyPlayRows(nil)
        H.release35() H.last=s H.live=nil H.note="Checking team ownership"
        if H.same(H.identity,s) then return end
        H.identity=s H.flow=nil H.radar=nil
        H.sides={h={},a={}}
        home_opp_red_since,home_opp_blue_since,away_opp_red_since,away_opp_blue_since=-1,-1,-1,-1
        match_state_dirty=true
        return
    end
    H.live=s
    if match_state_dirty or match_time~=last_update_min or match_period~=last_update_period then
        last_update_min,last_update_period=match_time,match_period
        match_state_dirty=false
        update_organic_engine()
    end
    local hl,al,tele,hold_slot=H.fluid(s,home_mentality,away_mentality)
    if not hl then
        H.applyPlayRows(nil)
        if H.radar and (H.radar.period~=match_period or H.radar.hs~=home_score or H.radar.as~=away_score) then H.radar=nil end
        if H.radar and not H.flow then H.radar.last=nil end
        if not hold_slot then H.release35() end
        H.note=H.panel(tele.." | last reading") return
    end
    local h=H.drive(s,"h",home_id,hl,H.tactic(s,"h",home_quick_preset))
    local a=H.drive(s,"a",away_id,al,H.tactic(s,"a",away_quick_preset))
    H.applyPlayRows(H.flow)
    H.note=H.panel("Home  "..h.."\nAway  "..a.."\n"..tele.." | Pass "..H.pass..(H.receiver.label and " "..H.receiver.label or "")
        ..(H.shots and " | Shot "..H.shots.current or ""))
end
function M.key_down(ctx,key)
    if key==0x39 then H.show=not H.show return true end
    if not H.ready then return false end
    if key==0x52 and H.receiver.data then
        H.receiver.on=not H.receiver.on
        H.receiver.clear() H.receiver.report=nil
        H.receiver.label=H.receiver.on and "R on" or "R off"
        logf("CPU receiver screen %s",H.receiver.label)
        return true
    end
    if key==0x43 and detected_env=="fl27" and engine_enabled then
        local was=H.coach
        local s=H.snapshot()
        if not was and (not s or not H.same(s,H.live) or H.int(s.game+0x116C,4)~=1) then
            logf("Coach toggle requires active play")
            return true
        end
        H.applyPlayRows(nil)
        H.reset()
        if not was then
            H.coach={ctx=ctx,game=s.game,m=s.m,hr=s.h.r,ar=s.a.r,own=s.own}
            ctx.fhe_coach37={game=s.game,m=s.m,own=s.own,home=home_id,away=away_id}
            logf("Coach both ON | controller mask %d",s.own)
        end
    elseif key==0x32 then
        CPU.audit()
        return true
    elseif key==0x33 then
        CPU.enabled=not CPU.enabled
        if not CPU.enabled then CPU.restore() end
        logf("CpuLevel tuning %s",CPU.enabled and "on" or "off")
    elseif key==0x35 and engine_enabled and H.quick and H.live then
        H.preview=not H.preview
        H.sides.h.preset=nil H.sides.a.preset=nil
        logf("CPU P3 test %s",H.preview and "on" or "off")
    elseif key==0x37 then H.detail=not H.detail
    elseif key==0x36 then
        H.quick=not H.quick H.preview=false
        H.sides.h.preset=nil H.sides.a.preset=nil
    elseif key==0x38 then
        H.release35() H.levels=not H.levels
        H.sides.h.level=nil H.sides.a.level=nil
    elseif key==0x30 then
        duel_neutralizer_enabled=not duel_neutralizer_enabled
        apply_duel_neutralizer(duel_neutralizer_enabled)
    elseif key==0x34 then
        engine_enabled=not engine_enabled
        if not engine_enabled then CPU.restore() end
        H.reset()
    else return false end
    match_state_dirty=true
    return true
end
function M.overlay_on(ctx)
    if not H.show then return "" end
    local mode=not H.ready and "INACTIVE" or not engine_enabled and "STANDBY" or H.preview and "CPU P3 TEST" or "AUTO"
    mode=mode..(H.coach and " | C COACH BOTH ON" or " | C Coach both OFF")
    local difficulty=DIFFICULTY_NAMES[current_difficulty]
    local tuning=CPU.fault and "conflict" or not CPU.enabled and "off" or CPU.status
    return string.format("Movement Project | FHE 3.7.3-test | %s | %d'  %d - %d | OVR %d / %d\n%s\n2 Row log   3 CpuLevel %s | %s\n4 Dynamics   5 P3 test   6 Presets %s   7 Stats   8 Mentality %s   9 HUD   0 Duel %s",
        mode,match_time,home_score,away_score,home_ovr or 0,away_ovr or 0,(Coach.status and Coach.status.."\n" or "")..H.note,difficulty or "unknown",tuning,
        H.quick and "on" or "off",H.levels and "on" or "off",duel_neutralizer_enabled and "on" or "off")
end
return M

end
local _ok_1, _mod_1 = _safe_call(_load_sub_1)
if not _ok_1 then log('[Fox_FreeHeartBundle.lua] Failed to load FreeHeartEngine_Organic: ' .. tostring(_mod_1)) end

-- ================================================================
-- SUBMODULE 2: Fox_ParallelMark_0.5.0-test.lua
-- ================================================================
local function _load_sub_2()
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
                    local score=d+penalty+math.max(0,(q.x-f.pos[i].x)*sign)*0.35+q.x*sign*0.07+dist(q,f.x,f.z)*0.08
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
local function contest(f,s)
    local x,z=f.x+f.vx*2,f.z+f.vz*2
    if f.y>1.05 or f.speed>0.29 or math.abs(x)>52.4 or math.abs(z)>33.9 then
        S.chase[s]=nil return
    end
    local best,cost=nil,1e5
    for i=s*11,s*11+10 do
        local p=f.pos[i]
        local d=dist(p,x,z)
        local leaving=i==S.lastCarrier and f.t-S.owned<=7 and d>p.d+0.04
        if not leaving and p.r>0 and d<7 and d<=p.d+0.28 then
            local v=d-(S.chase[s]==i and 0.65 or 0)
            if v<cost then best,cost=i,v end
        end
    end
    -- If the user is closest, leave the challenge to the user.
    if not best or not eligible(f,best) then S.chase[s]=nil return end
    local p=f.pos[best]
    local d=dist(p,x,z)
    if d<0.5 or (p.r==1 and d>4.5) then S.chase[s]=nil return end
    local u=clamp((7-d)/3.8,0,1)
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
    steer(f,best,x,z,0.36+0.59*u,2+6*u,"loose")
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
    if mi~=S.mi or m~=S.m then
        -- Match object changed (teardown / new fixture): drop cached mark pointers without writing to freed memory.
        forgetMarks()
        reset() S.mi=mi S.m=m
    elseif S.t and (tick<S.t or tick-S.t>6) then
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
        if not ok then on=false faulted=true forgetMarks() reset() note="Off until next match: error" logf("%s",tostring(err)) end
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

end
local _ok_2, _mod_2 = _safe_call(_load_sub_2)
if not _ok_2 then log('[Fox_FreeHeartBundle.lua] Failed to load Fox_ParallelMark_0.5.0-test: ' .. tostring(_mod_2)) end

-- ================================================================
-- SUBMODULE 3: Fox_DfLineCap.lua
-- ================================================================
local function _load_sub_3()
-- Fox_DfLineCap.lua v0.4-test - Guarded, toggleable DF target line cap test (FL27 & Steam PES 2021)
-- Staged standalone Sider module (does NOT modify FL_2027.exe / PES2021.exe, dt18, or FHE 3.5).
-- Hooks BOTH CalcDfTargetLineX upper-clamp sites via dedicated RWX codecaves:
--   Site A: FL27 +0x5FA446 / Steam +0x5FA886 (19B, writes TeamData+0x7B14)
--           Stock clamps xmm6 <= 0.0f.  Cave A clamps xmm6 <= (0.0 + delta).
--   Site B: FL27 +0x5FBBCA / Steam +0x5FC00A (17B, writes TeamData+0x7B50)
--           Stock clamps xmm2 <= 2.0f.  Cave B clamps xmm2 <= (2.0 + delta).
-- FL27 starts at +8m. Steam retains stock. Zero shared .rdata edits.
--
-- Controls (no conflict with FHE [4-0] or Fluidity [F5-F9]):
--   [F10] Cycle delta: 0.0 (stock) -> 4.0 -> 6.0 -> 8.0 -> 10.0 -> 12.0 -> 0.0
--   [F11] Toggle hooks: restore exact original 19B + 17B / re-apply both codecaves

local M = { version = "0.4-test" }

local memory = _G.memory or memory
local ffi = _G.ffi or ffi
local has_real_pcall = (pcall ~= nil or _G.pcall ~= nil)
local pcall = pcall or _G.pcall or function(fn, ...)
    local ok, res = true, fn(...)
    return ok, res
end

local ENV_TABLE = {
    fl27  = { hook_a = 0x5FA446, ret_a = 0x5FA459, hook_b = 0x5FBBCA, ret_b = 0x5FBBDB, label = "FL27" },
    steam = { hook_a = 0x5FA886, ret_a = 0x5FA899, hook_b = 0x5FC00A, ret_b = 0x5FC01B, label = "Steam" },
}
local HOOK_A_RVA = ENV_TABLE.fl27.hook_a
local RET_A_RVA  = ENV_TABLE.fl27.ret_a
local ORIG_A     = "\x41\x0f\x2f\xf0\x76\x0d\x41\x0f\x28\xf0\xf3\x0f\x11\xb4\x24\x08\x01\x00\x00" -- 19 bytes
local STOCK_A    = 0.0

local HOOK_B_RVA = ENV_TABLE.fl27.hook_b
local RET_B_RVA  = ENV_TABLE.fl27.ret_b
local ORIG_B     = "\x0f\x2f\xd5\x76\x0c\xf3\x0f\x11\xac\x24\xe0\x00\x00\x00\x0f\x28\xd5" -- 17 bytes
local STOCK_B    = 2.0
local env_label  = "FL27"

local function to_num(v)
    if type(v) == "number" then return v end
    if ffi ~= nil and v ~= nil then
        local ok, n = pcall(function() return tonumber(ffi.cast("uint64_t", v)) end)
        if ok and n then return n end
    end
    return tonumber(v)
end

local function detect_env(base, exe_name)
    local order = (exe_name and string.find(string.lower(exe_name), "pes2021")) and { "steam", "fl27" } or { "fl27", "steam" }
    for _, key in ipairs(order) do
        local e = ENV_TABLE[key]
        if memory.read(base + e.hook_a, #ORIG_A) == ORIG_A and memory.read(base + e.hook_b, #ORIG_B) == ORIG_B then
            HOOK_A_RVA, RET_A_RVA = e.hook_a, e.ret_a
            HOOK_B_RVA, RET_B_RVA = e.hook_b, e.ret_b
            env_label = e.label
            return key
        end
    end
    -- Dynamic AOB fallback for shifted Steam builds (e.g. Official Steam 1.07.02)
    if memory.search then
        local ok_a, ha = pcall(memory.search, ORIG_A, base + 0x5E0000, base + 0x620000)
        local ok_b, hb = pcall(memory.search, ORIG_B, base + 0x5E0000, base + 0x620000)
        if ok_a and ha and ok_b and hb then
            local na, nb = to_num(ha), to_num(hb)
            if na and nb then
                HOOK_A_RVA = na - base
                RET_A_RVA  = HOOK_A_RVA + #ORIG_A
                HOOK_B_RVA = nb - base
                RET_B_RVA  = HOOK_B_RVA + #ORIG_B
                env_label  = "Steam (AOB)"
                return "steam"
            end
        end
    end
    return nil
end

local CAVE_B_OFF = 0x40
local DELTAS     = { 0.0, 4.0, 6.0, 8.0, 10.0, 12.0 }
local VK_F10     = 0x79
local VK_F11     = 0x7A

local state = {
    status = "init",
    base = 0,
    cave = nil,
    hooked_a = false,
    hooked_b = false,
    delta_idx = 1, -- starts at 0.0 (stock behavior: A=0.0, B=2.0)
    note = "Starting",
}

local function logf(fmt, ...)
    if log then log("[Fox-DfLineCap] " .. string.format(fmt, ...)) end
end

local function ensure_ffi()
    if not ffi then
        if require then
            local ok, lib = pcall(require, "ffi")
            if ok and lib then ffi = lib end
        end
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

local function pack_u64(v) return memory.pack("u64", v) end
local function pack_f32(v) return memory.pack("f", v) end

local function build_cave_a(cap_a, ret_addr)
    -- 48 bytes (0x30):
    --   +0x00: 0F 2F 35 19 00 00 00        comiss xmm6, dword ptr [rip+0x19]  ; [caveA+0x20]
    --   +0x07: 76 11                       jbe    +0x11                       ; -> +0x1A
    --   +0x09: F3 0F 10 35 0F 00 00 00     movss  xmm6, dword ptr [rip+0x0F]  ; [caveA+0x20]
    --   +0x11: F3 0F 11 B4 24 08 01 00 00  movss  dword ptr [rsp+0x108], xmm6
    --   +0x1A: FF 25 08 00 00 00           jmp    qword ptr [rip+0x08]        ; [caveA+0x28]
    --   +0x20: float32 cap_a | +0x24: u32 0 | +0x28: u64 ret_addr
    return "\x0f\x2f\x35\x19\x00\x00\x00"
        .. "\x76\x11"
        .. "\xf3\x0f\x10\x35\x0f\x00\x00\x00"
        .. "\xf3\x0f\x11\xb4\x24\x08\x01\x00\x00"
        .. "\xff\x25\x08\x00\x00\x00"
        .. pack_f32(cap_a)
        .. "\x00\x00\x00\x00"
        .. pack_u64(ret_addr)
end

local function build_cave_b(cap_b, ret_addr)
    -- 48 bytes (0x30):
    --   +0x00: 0F 2F 15 19 00 00 00        comiss xmm2, dword ptr [rip+0x19]  ; [caveB+0x20]
    --   +0x07: 76 11                       jbe    +0x11                       ; -> +0x1A
    --   +0x09: F3 0F 10 15 0F 00 00 00     movss  xmm2, dword ptr [rip+0x0F]  ; [caveB+0x20]
    --   +0x11: F3 0F 11 94 24 E0 00 00 00  movss  dword ptr [rsp+0xE0], xmm2
    --   +0x1A: FF 25 08 00 00 00           jmp    qword ptr [rip+0x08]        ; [caveB+0x28]
    --   +0x20: float32 cap_b | +0x24: u32 0 | +0x28: u64 ret_addr
    return "\x0f\x2f\x15\x19\x00\x00\x00"
        .. "\x76\x11"
        .. "\xf3\x0f\x10\x15\x0f\x00\x00\x00"
        .. "\xf3\x0f\x11\x94\x24\xe0\x00\x00\x00"
        .. "\xff\x25\x08\x00\x00\x00"
        .. pack_f32(cap_b)
        .. "\x00\x00\x00\x00"
        .. pack_u64(ret_addr)
end

local function build_hook_a(cave_a)
    -- 14B abs jmp + 5 NOPs = 19 bytes exact
    return "\xff\x25\x00\x00\x00\x00" .. pack_u64(cave_a) .. "\x90\x90\x90\x90\x90"
end

local function build_hook_b(cave_b)
    -- 14B abs jmp + 3 NOPs = 17 bytes exact
    return "\xff\x25\x00\x00\x00\x00" .. pack_u64(cave_b) .. "\x90\x90\x90"
end

local function current_caps()
    local d = DELTAS[state.delta_idx]
    return d, STOCK_A + d, STOCK_B + d
end

local function write_caps(cap_a, cap_b)
    if not state.cave then return false end
    local cave_a = state.cave
    local cave_b = state.cave + CAVE_B_OFF
    local pa, pb = pack_f32(cap_a), pack_f32(cap_b)
    local ok_a = pcall(memory.write, cave_a + 0x20, pa)
    local ok_b = pcall(memory.write, cave_b + 0x20, pb)
    if not (ok_a and ok_b) then return false end
    return memory.read(cave_a + 0x20, 4) == pa and memory.read(cave_b + 0x20, 4) == pb
end

local function is_hooked()
    return state.hooked_a and state.hooked_b
end

function M.rollback()
    local addr_a = state.base + HOOK_A_RVA
    local addr_b = state.base + HOOK_B_RVA
    local ok_all = true

    if state.hooked_a and state.cave then
        local hook_a = build_hook_a(state.cave)
        if memory.read(addr_a, #ORIG_A) ~= hook_a then
            state.status = "conflict"
            state.note = "Site A changed externally"
            logf("Rollback skipped at A (0x%X): unexpected bytes", addr_a)
            ok_all = false
        else
            local ok = pcall(memory.write, addr_a, ORIG_A)
            if ok and memory.read(addr_a, #ORIG_A) == ORIG_A then
                state.hooked_a = false
            else
                ok_all = false
                logf("Rollback verify failed at A (0x%X)", addr_a)
            end
        end
    end

    if state.hooked_b and state.cave then
        local hook_b = build_hook_b(state.cave + CAVE_B_OFF)
        if memory.read(addr_b, #ORIG_B) ~= hook_b then
            state.status = "conflict"
            state.note = "Site B changed externally"
            logf("Rollback skipped at B (0x%X): unexpected bytes", addr_b)
            ok_all = false
        else
            local ok = pcall(memory.write, addr_b, ORIG_B)
            if ok and memory.read(addr_b, #ORIG_B) == ORIG_B then
                state.hooked_b = false
            else
                ok_all = false
                logf("Rollback verify failed at B (0x%X)", addr_b)
            end
        end
    end

    if ok_all then
        state.status = "stock"
        state.note = "Stock A=0.0 B=2.0 restored"
        logf("Rolled back A (0x%X) and B (0x%X) to stock.", addr_a, addr_b)
    end
    return ok_all
end

function M.apply()
    if is_hooked() then return true end
    local addr_a = state.base + HOOK_A_RVA
    local addr_b = state.base + HOOK_B_RVA

    if not state.hooked_a then
        local cur_a = memory.read(addr_a, #ORIG_A)
        if cur_a ~= ORIG_A then
            state.status = "conflict"
            state.note = string.format("Site A bytes mismatch (+0x%X)", HOOK_A_RVA)
            logf("GUARD FAILED at Site A 0x%X", addr_a)
            return false
        end
    end
    if not state.hooked_b then
        local cur_b = memory.read(addr_b, #ORIG_B)
        if cur_b ~= ORIG_B then
            state.status = "conflict"
            state.note = string.format("Site B bytes mismatch (+0x%X)", HOOK_B_RVA)
            logf("GUARD FAILED at Site B 0x%X", addr_b)
            return false
        end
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

    local d, cap_a, cap_b = current_caps()
    local cave_a_addr = state.cave
    local cave_b_addr = state.cave + CAVE_B_OFF
    local cave_a = build_cave_a(cap_a, state.base + RET_A_RVA)
    local cave_b = build_cave_b(cap_b, state.base + RET_B_RVA)
    if #cave_a ~= 48 or #cave_b ~= 48 then
        state.status = "error"
        state.note = "Bad cave len"
        return false
    end

    memory.write(cave_a_addr, cave_a)
    memory.write(cave_b_addr, cave_b)
    if memory.read(cave_a_addr, 48) ~= cave_a or memory.read(cave_b_addr, 48) ~= cave_b then
        state.status = "error"
        state.note = "Cave verify failed"
        return false
    end

    local hook_a = build_hook_a(cave_a_addr)
    local hook_b = build_hook_b(cave_b_addr)
    if #hook_a ~= #ORIG_A or #hook_b ~= #ORIG_B then
        state.status = "error"
        state.note = "Bad hook len"
        return false
    end

    if not state.hooked_a then
        local ok_a = pcall(memory.write, addr_a, hook_a)
        if not ok_a or memory.read(addr_a, #ORIG_A) ~= hook_a then
            pcall(memory.write, addr_a, ORIG_A)
            state.status = "error"
            state.note = "Site A write failed"
            logf("Site A write failed; rolled back.")
            return false
        end
        state.hooked_a = true
    end

    if not state.hooked_b then
        local ok_b = pcall(memory.write, addr_b, hook_b)
        if not ok_b or memory.read(addr_b, #ORIG_B) ~= hook_b then
            pcall(memory.write, addr_b, ORIG_B)
            M.rollback()
            state.status = "error"
            state.note = "Site B write failed (both rolled back)"
            logf("Site B write failed; rolled back both.")
            return false
        end
        state.hooked_b = true
    end

    state.status = "active"
    state.note = string.format("A:%.1f B:%.1f", cap_a, cap_b)
    logf("Hooks active: A=0x%X->0x%X (%.1fm) B=0x%X->0x%X (%.1fm) delta=+%.1fm",
        addr_a, cave_a_addr, cap_a, addr_b, cave_b_addr, cap_b, d)
    return true
end

function M.key_down(ctx, key)
    if key == VK_F10 then
        if not is_hooked() then
            M.apply()
            return
        end
        state.delta_idx = (state.delta_idx % #DELTAS) + 1
        local d, cap_a, cap_b = current_caps()
        if write_caps(cap_a, cap_b) then
            state.note = string.format("A:%.1f B:%.1f%s", cap_a, cap_b, d == 0.0 and " (stock)" or "")
            logf("Set DF line delta=+%.1fm (A=%.1fm B=%.1fm)", d, cap_a, cap_b)
        else
            state.note = "Cap write failed"
        end
    elseif key == VK_F11 then
        if is_hooked() or state.hooked_a or state.hooked_b then
            M.rollback()
        else
            M.apply()
        end
    end
end

local dt18_info = { logged = false, label = "" }
local function read_dt18_u64(a)
    local b = memory.read(a, 8)
    if not b or #b ~= 8 then return 0 end
    return to_num(memory.unpack("u64", b)) or 0
end
local function dt18_obj(idx)
    if env_label ~= "FL27" or idx < 0 or idx >= 234 then return nil end
    local mgr = read_dt18_u64(state.base + 0x37f4808)
    if mgr < 65536 then return nil end
    local tbl = read_dt18_u64(mgr)
    if tbl < 65536 then return nil end
    local ent = read_dt18_u64(tbl + idx * 8)
    if ent < 65536 then return nil end
    local obj = read_dt18_u64(ent + 8)
    if obj < 65536 then return nil end
    return obj
end
local function dt18_i32(o, off)
    local b = memory.read(o + off, 4)
    return (b and #b == 4) and memory.unpack("i32", b) or nil
end
local function dt18_f32(o, off)
    local b = memory.read(o + off, 4)
    return (b and #b == 4) and memory.unpack("f", b) or nil
end
local function poll_dt18() do return "" end -- crash test: dt18 readout off
    if env_label ~= "FL27" then return "" end
    local bp = dt18_obj(183) -- team/baseposition
    if not bp then return "" end
    local dfL = dt18_i32(bp, 0x13c)
    local fdd = dt18_f32(bp, 0x184)
    local sld = dt18_i32(bp, 0x308)
    local pa = dt18_i32(bp, 0x23c)
    local pb = dt18_i32(bp, 0x240)
    if not dfL or not pb then return "" end
    local bad_pb = (pb > 100000 or pb < -100000)
    dt18_info.label = bad_pb
        and string.format("dt18 dfL=%d pred=BUG(%d)", dfL, pb)
        or string.format("dt18 dfL=%d pred=%d fdd=%.1f", dfL, pb, fdd or 0)
    if not dt18_info.logged then
        dt18_info.logged = true
        logf("Live dt18 baseposition: dfLine=%d slowDownDf=%d forceDashDf=%.2f predBase=%d%s predAdj=%d (0x5bd85b mul -0.0f)",
            dfL, sld or -1, fdd or -1, pb, bad_pb and " [FLOAT_IN_INT BUG!]" or "", pa or -1)
    end
    return dt18_info.label
end

function M.overlay_on(ctx)
    local d = DELTAS[state.delta_idx]
    local tag
    if is_hooked() then
        tag = (d == 0.0) and "ACTIVE (stock)" or string.format("ACTIVE (+%.1fm)", d)
    else
        tag = state.status:upper()
    end
    local dt = poll_dt18()
    return string.format("DF Line Cap v%s [%s] | %s | %s%s | [F10] cap  [F11] hook/stock",
        M.version, env_label, tag, state.note, dt ~= "" and (" | " .. dt) or "")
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
    if env=="fl27" then state.delta_idx=4 end -- allow settled CB support past halfway
    ctx.register("key_down", M.key_down)
    ctx.register("overlay_on", M.overlay_on)
    M.apply()
    pcall(poll_dt18)
end

return M

end
local _ok_3, _mod_3 = _safe_call(_load_sub_3)
if not _ok_3 then log('[Fox_FreeHeartBundle.lua] Failed to load Fox_DfLineCap: ' .. tostring(_mod_3)) end

local function _dispatch(evt, ...)
    local list = _hooks[evt]
    if not list then return end
    for i = 1, #list do
        local ok, err = _safe_call(list[i].fn, ...)
        if not ok then log('[Fox_FreeHeartBundle.lua:' .. list[i].tag .. ':' .. evt .. '] ' .. tostring(err)) end
    end
end

function _bundle.display_frame(ctx) _dispatch('display_frame', ctx) end
function _bundle.set_teams(ctx, home, away) _dispatch('set_teams', ctx, home, away) end
function _bundle.context_reset(ctx) _dispatch('context_reset', ctx) end
function _bundle.after_set_conditions(ctx) _dispatch('after_set_conditions', ctx) end
function _bundle.key_down(ctx, key)
    local list = _hooks.key_down
    for i = 1, #list do
        local ok, res = _safe_call(list[i].fn, ctx, key)
        if ok and res then return true end
    end
end
function _bundle.overlay_on(ctx)
    local parts = {}
    local list = _hooks.overlay_on
    for i = 1, #list do
        local ok, s = _safe_call(list[i].fn, ctx)
        if ok and type(s) == 'string' and s ~= '' then parts[#parts + 1] = s end
    end
    return table.concat(parts, '\n')
end

function _bundle.init(ctx)
    if _ok_1 and type(_mod_1) == 'table' and type(_mod_1.init) == 'function' then
        local ok, err = _call_init(_mod_1.init, ctx, 'FreeHeartEngine_Organic')
        if not ok then log('[Fox_FreeHeartBundle.lua] init error in FreeHeartEngine_Organic: ' .. tostring(err)) end
    end
    if _ok_2 and type(_mod_2) == 'table' and type(_mod_2.init) == 'function' then
        local ok, err = _call_init(_mod_2.init, ctx, 'Fox_ParallelMark_0.5.0-test')
        if not ok then log('[Fox_FreeHeartBundle.lua] init error in Fox_ParallelMark_0.5.0-test: ' .. tostring(err)) end
    end
    if _ok_3 and type(_mod_3) == 'table' and type(_mod_3.init) == 'function' then
        local ok, err = _call_init(_mod_3.init, ctx, 'Fox_DfLineCap')
        if not ok then log('[Fox_FreeHeartBundle.lua] init error in Fox_DfLineCap: ' .. tostring(err)) end
    end
    ctx.register('display_frame', _bundle.display_frame)
    ctx.register('key_down', _bundle.key_down)
    ctx.register('overlay_on', _bundle.overlay_on)
    ctx.register('set_teams', _bundle.set_teams)
    ctx.register('context_reset', _bundle.context_reset)
    ctx.register('after_set_conditions', _bundle.after_set_conditions)
    log('[Fox_FreeHeartBundle.lua] Ready (3 submodules)')
end

return _bundle
