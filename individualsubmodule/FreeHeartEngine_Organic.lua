-- Movement Project 2.0 | Independent submodule: FreeHeartEngine_Organic.lua
-- Extracted from: Fox_FreeHeart.lua :: Fox_FreeHeartBundle :: FreeHeartEngine_Organic.lua (do NOT enable alongside its parent consolidated Fox_* module)
-- Movement Project | FHE Organic 3.7.4-test | FL27 & Steam PES 2021 exhibition test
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
-- Short-TTL 16-slot region cache avoids repeated Win32 VirtualQuery syscalls on hot paths;
-- cleared on context_reset/set_teams, and sider.dll guards memory.read natively in C.
local VERBOSE_FHE_LOG = false
local VQ_CACHE_CAP = 64
local vq_b, vq_e, vq_w = {}, {}, {}
local vq_cache_n = 0
local vq_cache_head = 0
local vq_last_clear_fseq = -1
local function vq_cache_clear()
    vq_cache_n = 0
    vq_cache_head = 0
end
local function vq_cache_maybe_expire(ctx)
    local fseq = ctx and ctx._fox_fseq
    if not fseq then return end
    if vq_last_clear_fseq < 0 or fseq < vq_last_clear_fseq then
        vq_last_clear_fseq = fseq
        return
    end
    if fseq - vq_last_clear_fseq >= 180 then
        vq_last_clear_fseq = fseq
        vq_cache_clear()
    end
end
local function probe_direct_rwx(addr)
    if ffi == nil or not ffi.cast or not ffi.copy or not addr or addr < 0x10000 then return false end
    local ok, res = pcall(function()
        local cur = memory.read(addr, 4)
        if not cur or #cur ~= 4 then return false end
        local p = ffi.cast("uint32_t*", ffi.cast("uint64_t", addr))
        if type(p) ~= "cdata" then return false end
        return tonumber(p[0]) == memory.unpack("u32", cur)
    end)
    return ok and res == true
end
local function is_valid_mem(addr, span, need_write)
    if not addr or addr < 0x10000 or addr > 0x7FFFFFFFFFFF then
        return false
    end
    span = span or 8
    if ffi == nil or not ffi.C or not vq_mbi then
        return false
    end
    local end_addr = addr + span
    for i = 1, vq_cache_n do
        local rb = vq_b[i]
        local re = vq_e[i]
        if rb and re and addr >= rb and end_addr <= re and (not need_write or vq_w[i]) then
            return true
        end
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
        local low = prot % 256
        local writable = (low == 0x04 or low == 0x08 or low == 0x40 or low == 0x80)
        if need_write and not writable then
            return false
        end
        local reg_base = tonumber(ffi.cast("uint64_t", vq_mbi.BaseAddress)) or 0
        local reg_size = tonumber(vq_mbi.RegionSize) or 0
        local reg_end = reg_base + reg_size
        if reg_end <= cur then return false end
        vq_cache_head = (vq_cache_head % VQ_CACHE_CAP) + 1
        if vq_cache_n < VQ_CACHE_CAP then vq_cache_n = vq_cache_n + 1 end
        vq_b[vq_cache_head] = reg_base
        vq_e[vq_cache_head] = reg_end
        vq_w[vq_cache_head] = writable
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

local M = { version = "3.7.4-test FL27+Steam" }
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
-- PressDelaySwitch), unknown row, slot-zero flag and Beginnerâ€“Regular value.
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
    local am=attack.mode113 or 0
    local dm=defence.mode113 or 0
    -- Match 113 tactical bias: sub-tactic mode & star-team counter-plan (purely style/timing, zero OVR cheat)
    local a_del,w_del,d_int,m_bias,m_cap=0,0,0,0,0
    if am==1 then a_del=0.10; w_del=0.45         -- H2_POSS_PIVOT: patient short-pass build-up
    elseif am==2 then a_del=-0.02; w_del=-0.10   -- VERTICAL_OVERLOAD: gentler progression (avoids striker spam)
    elseif am==7 then a_del=-0.04; w_del=-0.25   -- ANTI_LOWBLOCK: brisk overload switches
    elseif am==8 then a_del=0.05; w_del=-0.18    -- ANTI_PRESS: composed release behind press
    end
    if dm==3 then d_int=0; m_bias=-0.12; m_cap=1.5          -- PROTECT_P2: tight compact block
    elseif dm==5 then d_int=0; m_bias=-0.18; m_cap=2.0      -- ANTI_WING: tighter wide/box marking
    elseif dm==6 then d_int=-2; m_bias=-0.10; m_cap=1.0     -- ANTI_TIKI: quicker central trap
    elseif dm==7 then d_int=-1; m_bias=-0.06; m_cap=0.5     -- ANTI_LOWBLOCK: hold higher pressure
    elseif dm==8 then d_int=1; m_bias=-0.08; m_cap=1.0      -- ANTI_PRESS: avoid lunging into holes
    end
    if r==ROW_MAP.GkWaitMult then
        if box then return native end
        -- Keep goalkeeper timing independent of outfield tactics.
    elseif r==ROW_MAP.DefPosInterval then
        v=math.floor(v-3*press-2*preact+d_int+0.5)
    elseif r==ROW_MAP.DefMarkDistBias then
        v=v-0.22*cover+0.10*press-0.14*wreact+m_bias
        if box then v=v-0.06 end
    elseif r==ROW_MAP.ActionDelayAdd then
        v=v-0.16*pace-0.22*desp+a_del
    elseif r==ROW_MAP.DefMarkCap then
        return math.min(native,v+3*cover-press+1.5*wreact+m_cap)
    elseif r==ROW_MAP.WaitTimeAdd then
        v=v-0.60*pace-0.38*press-1.15*desp+w_del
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
-- Users can switch mode easily via modules\FreeHeartEngine\config.ini (edit_mode = auto | paired | universal).
local H={plans={},edit_mode="auto",config_mode="auto",show=true,levels=true,quick=true,preview=false,ready=false,note="Waiting for match",sides={}}
local function read_fhe_edit_mode(path)
    local f=io.open(path.."modules\\FreeHeartEngine\\config.ini","r")
    if not f then return "auto" end
    local mode="auto"
    for line in f:lines() do
        local clean=line:gsub("[;#].*$","")
        local k,v=clean:match("^%s*([%w_]+)%s*=%s*([%w_]+)%s*$")
        if k and k:lower()=="edit_mode" then
            local lv=v:lower()
            if lv=="paired" or lv=="universal" or lv=="auto" then
                mode=lv
            end
            break
        end
    end
    f:close()
    return mode
end
function H.load(ctx)
    local path=(ctx.sider_dir or ""):gsub("[\\/]+$","")
    if path~="" then path=path.."\\" end
    H.config_mode=read_fhe_edit_mode(path)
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
    if H.config_mode=="universal" then
        H.edit_mode="universal"
    elseif H.config_mode=="paired" then
        H.edit_mode="paired"
    else
        -- auto: paired when FL27 743-team presets.txt is loaded, otherwise universal
        H.edit_mode=(detected_env=="fl27" and count==743) and "paired" or "universal"
    end
    logf("FHE 3.7.4-test | %d paired EDIT profiles | config=%s -> mode=%s",count,tostring(H.config_mode),tostring(H.edit_mode))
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
local role_vis116={[0]=0.95,[1]=1.05,[2]=1.18,[3]=1.18,[4]=1.32,[5]=1.38,[6]=1.22,[7]=1.22,[8]=1.42,[9]=1.15,[10]=1.15,[11]=1.20,[12]=1.08}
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
    local own_half=(a.x*sign)<0
    local free_gap=own_half and 2.85 or 3.65
    local free_lane=own_half and 1.25 or 1.65
    -- Match 116: dynamic pro-footballer vision horizon (stats + position, 12..48 ticks = 0.20..0.80s)
    -- Match 117: gentle live Team Spirit chemistry multiplier (0.94..1.04) from ctx.fox_spirit117
    local rm116=role_vis116[a.r or -1] or 1.15
    local sk116=a.skill103
    local vis116=sk116 and (0.45*(sk116.pass or 0)+0.30*(sk116.run or 0)+0.25*(sk116.touch110 or 0)) or 0
    local sp117=current_ctx and current_ctx.fox_spirit117 and current_ctx.fox_spirit117[first==0 and 0 or 1]
    local sp_mul117=(sp117 and sp117.act) and clamp(0.94+0.10*clamp((sp117.act-50)/49,0,1),0.94,1.04) or 1.0
    local h_mul116=(1.85+0.45*vis116)*rm116*sp_mul117
    local h_cap116=math.floor(clamp((22+7*vis116)*rm116*sp_mul117,12,30)+0.5)
    for i=first,first+10 do
        local b=p[i]
        if i~=id and i~=first then
            local length=norm(b.x-a.x,b.z-a.z)
            if length>=2 and length<=40 then
                local horizon=clamp(length*h_mul116,12,h_cap116)
                local tx,tz=forecast(b,horizon)
                local dx,dz=tx-a.x,tz-a.z
                local len=norm(dx,dz)
                if len>1 then
                    local ux,uz=dx/len,dz/len
                    local near,future,lane=100,100,100
                    local facing,rush,race=false,false,false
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
                        -- Build-up: a free receiver can be on the far side of a closing defender.
                        if a.x*sign<=16 and len>=5 and len<=30 and along>1.6 and along<len+0.5 then
                            local cross=(q.x-a.x)*uz-(q.z-a.z)*ux
                            local rate=(q.vx or 0)*uz-(q.vz or 0)*ux
                            local time=clamp(along*(3.20+0.45*vis116)*rm116,8,h_cap116)
                            -- Compare a short, momentum-limited approach to the ball at the
                            -- same instant. Preserve the established rush and escape rules.
                            local h=q.skill103
                            if h and a.skill103 and len>=8 and along<len-1 and not rush then
                                local speed=0.33+0.022*a.skill103.pass
                                local drift=(q.vx or 0)*ux+(q.vz or 0)*uz
                                local t=clamp(along/math.max(0.2,speed-drift),4,24)
                                local react=clamp(7-2*(h.cover or 0),4,10)
                                local run=math.max(0,t-react)*(0.106+0.015*(h.acc or 0))
                                local lateral=math.abs(cross+rate*math.min(t,react))
                                if cross*rate<=0 and t*speed<len-0.7 and math.abs(along+drift*math.min(t,react)-speed*t)<1.2
                                    and lateral<0.83+run and math.abs(cross)>1.05 then race=true end
                            end
                            local proj=along+time*((q.vx or 0)*ux+(q.vz or 0)*uz)
                            local reach=1.10+(q.user and math.min(1.05,time*0.04) or 0.2)
                            if proj>1 and proj<len+0.75 and (math.abs(cross)<1.05 or
                                (cross*rate<0 and math.abs(rate)>0.028 and math.abs(cross+rate*time)<reach)
                                or (q.user and math.abs(rate)<0.018 and math.abs(cross)<reach-0.25)) then rush=true end
                        end
                        local px,pz=forecast(q,horizon*clamp(along/len,0,1))
                        local t=(px-a.x)*ux+(pz-a.z)*uz
                        if t>1.35 and t<len-0.75 then
                            lane=math.min(lane,math.abs((px-a.x)*uz-(pz-a.z)*ux))
                        end
                    end
                    local central=math.abs(tz)<16
                    -- Only vary marginal build-up options. Leave clear lanes and definite blocks intact.
                    local profile=a.skill103
                    local margin=0
                    if profile and b.skill103 and a.x*sign<=16 and length<=30 then
                        margin=0.64*profile.pass+0.36*b.skill103.run
                    end
                    local radius=(central and 3.25 or 2.75)-0.54*margin
                    local sealed=lane<math.min(1.35,0.7+len*0.04)
                    local tight=math.min(near,future)<1.65
                    local escaping=future>=radius and future-near>=0.6 and not sealed
                    local bounce=length<=8 and not facing and not sealed and math.min(near,future)>1.45
                    local crowded=near<radius and future<radius+0.25
                    local closing=future<radius-0.45 and near-future>0.5
                    local reason
                    -- An open receiver may be reachable around a defender.
                    -- Leave long clear switches to the native lane evaluator.
                    if rush then reason="rush"
                    elseif race and not sealed and not bounce then reason="race110"
                    elseif sealed and math.min(near,future)<3.20 then reason="lane"
                    elseif margin<0 and length>=10 and not bounce and not escaping
                        and (lane<1.45-margin*0.85 or (future<3.4-margin*0.95 and future<near)) then reason="margin"
                    elseif not escaping and not bounce then
                        if tight then reason="tight"
                        elseif crowded or closing or (facing and future<radius+0.25) then reason="marked" end
                    end
                    local free=not reason and math.min(near,future)>=free_gap and lane>=free_lane
                        and length<=26 and length>=3 and b.x*sign<=offside
                        and math.abs(tz)<33.7 and math.abs(tx)<52
                    if free then
                        outlets=outlets+1
                        if length<=17 then short=short+1 end
                    end
                    list[i]={reason=reason,near=near,future=future,lane=lane,free=free,margin104=margin,len=length,own_half=own_half}
                end
            end
        end
    end
    local forward,safety=0,0
    for i,v in pairs(list) do
        if v.reason and outlets>0 then
            local safe_support=v.own_half and v.len and v.len<=14 and (v.reason=="marked" or v.reason=="margin" or v.reason=="race110") and (v.margin104 or 0)>=0 and v.near>=1.65 and v.future>=1.65
            if not safe_support then
                local dangerous=v.reason~="marked" and v.reason~="margin" and v.reason~="race110"
                -- Under pressure do not remove a possible escape without a short outlet.
                if press>=2.2 or (dangerous and short>0) then
                    forward=forward+2^i v.filtered=v.reason=="rush" v.race110=v.reason=="race110"
                end
                -- Preserve safety outlets; avoid culling build-up midfield options at moderate press.
                if v.reason~="race110" and v.reason~="margin" and outlets>=2 and short>=1 and press>=3.5 and (dangerous or press>=4.0) then
                    safety=safety+2^i
                end
            end
        end
    end
    return forward,safety,list
end
local sites={
    {0x2126201,"\x45\x84\xe4\x0f\x85\xc0\x00\x00\x00\x8b\x8d\xe0\x00\x00\x00","\x9c\x50\x41\x52\x41\x53\x4c\x8d\x15\xf3\x03\x00\x00\x45\x8b\x1a\x41\xf6\xc3\x01\x0f\x85\x8e\x00\x00\x00\x41\x83\xff\x15\x0f\x87\x84\x00\x00\x00\x45\x0f\xa3\x7a\x0c\x73\x7d\x48\x8b\x07\x8b\x00\x83\xf8\x15\x77\x73\x41\x3b\x42\x04\x75\x6d\x49\x8b\x42\x28\x48\x8b\x00\x48\x85\xc0\x74\x61\x49\x3b\x42\x18\x75\x5b\xe9\xae\x04\x00\x00\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x45\x3b\x1a\x75\x10\x41\xff\x42\x30\x41\x5b\x41\x5a\x58\x9d\xff\x25\x40\x00\x00\x00\x41\x5b\x41\x5a\x58\x9d\x45\x84\xe4\x75\x0c\x8b\x8d\xe0\x00\x00\x00\xff\x25\x21\x00\x00\x00\xff\x25\x2b\x00\x00\x00",0x2126536,0x21262CA},
    {0x212A9A6,"\x84\xc0\x0f\x84\x5b\x01\x00\x00\xf3\x0f\x10\x86\xec\x00\x00\x00","\x84\xc0\x0f\x84\xbc\x00\x00\x00\x9c\x50\x41\x52\x41\x53\x4c\x8d\x15\xeb\x02\x00\x00\x45\x8b\x1a\x41\xf6\xc3\x01\x0f\x85\x8e\x00\x00\x00\x41\x83\xff\x15\x0f\x87\x84\x00\x00\x00\x45\x0f\xa3\x7a\x0c\x73\x7d\x48\x8b\x07\x8b\x00\x83\xf8\x15\x77\x73\x41\x3b\x42\x04\x75\x6d\x49\x8b\x42\x28\x48\x8b\x00\x48\x85\xc0\x74\x61\x49\x3b\x42\x18\x75\x5b\xe9\xa6\x04\x00\x00\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x45\x3b\x1a\x75\x10\x41\xff\x42\x34\x41\x5b\x41\x5a\x58\x9d\xff\x25\x38\x00\x00\x00\x41\x5b\x41\x5a\x58\x9d\xf3\x0f\x10\x86\xec\x00\x00\x00\xff\x25\x1c\x00\x00\x00\xff\x25\x26\x00\x00\x00",0x212AB09,0x212AB09},
    {0x2126E90,"\x44\x03\xe8\x41\x83\xfd\x15\x0f\x87\x6e\x0c\x00\x00\x41\x3b\xf5\x0f\x84\x65\x0c\x00\x00","\x41\x01\xc5\x41\x83\xfd\x15\x0f\x87\xbe\x00\x00\x00\x44\x39\xee\x0f\x84\xb5\x00\x00\x00\x9c\x50\x41\x52\x41\x53\x4c\x8d\x15\xdd\x01\x00\x00\x45\x8b\x1a\x41\xf6\xc3\x01\x0f\x85\x8f\x00\x00\x00\x41\x83\xfd\x15\x0f\x87\x85\x00\x00\x00\x45\x0f\xa3\x6a\x10\x73\x7e\x49\x8b\x04\x24\x8b\x00\x83\xf8\x15\x77\x73\x41\x3b\x42\x04\x75\x6d\x49\x8b\x42\x28\x48\x8b\x00\x48\x85\xc0\x74\x61\x49\x3b\x42\x18\x75\x5b\xe9\x97\x04\x00\x00\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x45\x3b\x1a\x75\x10\x41\xff\x42\x38\x41\x5b\x41\x5a\x58\x9d\xff\x25\x29\x00\x00\x00\x41\x5b\x41\x5a\x58\x9d\xff\x25\x15\x00\x00\x00\xff\x25\x1f\x00\x00\x00",0x2127B0B,0x2127B0B},
    {0x21286CC,"\x44\x8b\x06\x41\x83\xf8\x15\x0f\x87\xe1\x02\x00\x00\xf3\x0f\x10\x46\x04\x0f\x2f\xc7\x0f\x87\xd3\x02\x00\x00","\x44\x8b\x06\x41\x83\xf8\x15\x0f\x87\xc2\x00\x00\x00\xf3\x0f\x10\x46\x04\x0f\x2f\xc7\x0f\x87\xb4\x00\x00\x00\x9c\x50\x41\x52\x41\x53\x4c\x8d\x15\xd8\x00\x00\x00\x45\x8b\x1a\x41\xf6\xc3\x01\x0f\x85\x8e\x00\x00\x00\x41\x83\xf8\x15\x0f\x87\x84\x00\x00\x00\x45\x0f\xa3\x42\x10\x73\x7d\x49\x8b\x06\x8b\x00\x83\xf8\x15\x77\x73\x41\x3b\x42\x04\x75\x6d\x49\x8b\x42\x28\x48\x8b\x00\x48\x85\xc0\x74\x61\x49\x3b\x42\x18\x75\x5b\xe9\x93\x04\x00\x00\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x45\x3b\x1a\x75\x10\x41\xff\x42\x3c\x41\x5b\x41\x5a\x58\x9d\xff\x25\x25\x00\x00\x00\x41\x5b\x41\x5a\x58\x9d\xff\x25\x11\x00\x00\x00\xff\x25\x1b\x00\x00\x00",0x21289A3,0x21289BA},
}
local function i32(v) return memory.pack("i32",v) end
local function i64(v) return memory.pack("i64",v) end
function R.clear()
    if R.data and R.live then
        if R.direct then
            ffi.cast("int32_t*", ffi.cast("uint64_t", R.data + 4))[0] = 255
        else
            memory.write(R.data+4,i32(255))
        end
    end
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
    local guards92="\x48\x83\xb8\x70\x02\x00\x00\x00\x74\x15\x48\x8b\x80\x70\x02\x00\x00\x49\x3b\x42\x20\x0f\x85\x8d\xfb\xff\xff\x49\x8b\x42\x18\x80\xb8\x60\x02\x00\x00\x01\x0f\x85\x7c\xfb\xff\xff\x48\x8b\x80\x68\x02\x00\x00\x48\x3d\x00\x00\x01\x00\x0f\x82\x69\xfb\xff\xff\x49\x3b\x42\x40\x0f\x85\x5f\xfb\xff\xff\x48\x8b\x40\x10\x48\x83\xc0\x08\x49\x3b\x42\x20\x0f\x85\x4d\xfb\xff\xff\x83\xb8\x6c\x11\x00\x00\x01\x0f\x85\x40\xfb\xff\xff\x8b\x80\x98\x11\x00\x00\x41\x2b\x42\x08\x83\xf8\x05\x0f\x87\x2d\xfb\xff\xff\x49\x8b\x42\x18\x48\x83\xb8\x68\x29\x00\x00\x00\x74\x15\x48\x8b\x80\x68\x29\x00\x00\x49\x3b\x42\x50\x0f\x85\x0e\xfb\xff\xff\x49\x8b\x42\x18\x80\xb8\x58\x29\x00\x00\x01\x0f\x85\xfd\xfa\xff\xff\x48\x8b\x80\x60\x29\x00\x00\x48\x3d\x00\x00\x01\x00\x0f\x82\xea\xfa\xff\xff\x49\x3b\x42\x48\x0f\x85\xe0\xfa\xff\xff\x48\x8b\x40\x10\x48\x83\xc0\x08\x49\x3b\x42\x50\x0f\x85\xce\xfa\xff\xff\x48\x3d\x00\x00\x01\x00\x0f\x82\xc2\xfa\xff\xff\x8b\x80\x1c\x60\x02\x00\x41\x3b\x42\x04\x0f\x85\xb2\xfa\xff\xff\xe9\x98\xfa\xff\xff\x00\x00\x00\x00\x00\x48\x83\xb8\x70\x02\x00\x00\x00\x74\x15\x48\x8b\x80\x70\x02\x00\x00\x49\x3b\x42\x20\x0f\x85\x95\xfb\xff\xff\x49\x8b\x42\x18\x80\xb8\x60\x02\x00\x00\x01\x0f\x85\x84\xfb\xff\xff\x48\x8b\x80\x68\x02\x00\x00\x48\x3d\x00\x00\x01\x00\x0f\x82\x71\xfb\xff\xff\x49\x3b\x42\x40\x0f\x85\x67\xfb\xff\xff\x48\x8b\x40\x10\x48\x83\xc0\x08\x49\x3b\x42\x20\x0f\x85\x55\xfb\xff\xff\x83\xb8\x6c\x11\x00\x00\x01\x0f\x85\x48\xfb\xff\xff\x8b\x80\x98\x11\x00\x00\x41\x2b\x42\x08\x83\xf8\x05\x0f\x87\x35\xfb\xff\xff\x49\x8b\x42\x18\x48\x83\xb8\x68\x29\x00\x00\x00\x74\x15\x48\x8b\x80\x68\x29\x00\x00\x49\x3b\x42\x50\x0f\x85\x16\xfb\xff\xff\x49\x8b\x42\x18\x80\xb8\x58\x29\x00\x00\x01\x0f\x85\x05\xfb\xff\xff\x48\x8b\x80\x60\x29\x00\x00\x48\x3d\x00\x00\x01\x00\x0f\x82\xf2\xfa\xff\xff\x49\x3b\x42\x48\x0f\x85\xe8\xfa\xff\xff\x48\x8b\x40\x10\x48\x83\xc0\x08\x49\x3b\x42\x50\x0f\x85\xd6\xfa\xff\xff\x48\x3d\x00\x00\x01\x00\x0f\x82\xca\xfa\xff\xff\x8b\x80\x1c\x60\x02\x00\x41\x3b\x42\x04\x0f\x85\xba\xfa\xff\xff\xe9\xa0\xfa\xff\xff\x00\x00\x00\x00\x00\x48\x83\xb8\x70\x02\x00\x00\x00\x74\x15\x48\x8b\x80\x70\x02\x00\x00\x49\x3b\x42\x20\x0f\x85\xa4\xfb\xff\xff\x49\x8b\x42\x18\x80\xb8\x60\x02\x00\x00\x01\x0f\x85\x93\xfb\xff\xff\x48\x8b\x80\x68\x02\x00\x00\x48\x3d\x00\x00\x01\x00\x0f\x82\x80\xfb\xff\xff\x49\x3b\x42\x40\x0f\x85\x76\xfb\xff\xff\x48\x8b\x40\x10\x48\x83\xc0\x08\x49\x3b\x42\x20\x0f\x85\x64\xfb\xff\xff\x83\xb8\x6c\x11\x00\x00\x01\x0f\x85\x57\xfb\xff\xff\x8b\x80\x98\x11\x00\x00\x41\x2b\x42\x08\x83\xf8\x05\x0f\x87\x44\xfb\xff\xff\x49\x8b\x42\x18\x48\x83\xb8\x68\x29\x00\x00\x00\x74\x15\x48\x8b\x80\x68\x29\x00\x00\x49\x3b\x42\x50\x0f\x85\x25\xfb\xff\xff\x49\x8b\x42\x18\x80\xb8\x58\x29\x00\x00\x01\x0f\x85\x14\xfb\xff\xff\x48\x8b\x80\x60\x29\x00\x00\x48\x3d\x00\x00\x01\x00\x0f\x82\x01\xfb\xff\xff\x49\x3b\x42\x48\x0f\x85\xf7\xfa\xff\xff\x48\x8b\x40\x10\x48\x83\xc0\x08\x49\x3b\x42\x50\x0f\x85\xe5\xfa\xff\xff\x48\x3d\x00\x00\x01\x00\x0f\x82\xd9\xfa\xff\xff\x8b\x80\x1c\x60\x02\x00\x41\x3b\x42\x04\x0f\x85\xc9\xfa\xff\xff\xe9\xaf\xfa\xff\xff\x00\x00\x00\x00\x00\x48\x83\xb8\x70\x02\x00\x00\x00\x74\x15\x48\x8b\x80\x70\x02\x00\x00\x49\x3b\x42\x20\x0f\x85\xa8\xfb\xff\xff\x49\x8b\x42\x18\x80\xb8\x60\x02\x00\x00\x01\x0f\x85\x97\xfb\xff\xff\x48\x8b\x80\x68\x02\x00\x00\x48\x3d\x00\x00\x01\x00\x0f\x82\x84\xfb\xff\xff\x49\x3b\x42\x40\x0f\x85\x7a\xfb\xff\xff\x48\x8b\x40\x10\x48\x83\xc0\x08\x49\x3b\x42\x20\x0f\x85\x68\xfb\xff\xff\x83\xb8\x6c\x11\x00\x00\x01\x0f\x85\x5b\xfb\xff\xff\x8b\x80\x98\x11\x00\x00\x41\x2b\x42\x08\x83\xf8\x05\x0f\x87\x48\xfb\xff\xff\x49\x8b\x42\x18\x48\x83\xb8\x68\x29\x00\x00\x00\x74\x15\x48\x8b\x80\x68\x29\x00\x00\x49\x3b\x42\x50\x0f\x85\x29\xfb\xff\xff\x49\x8b\x42\x18\x80\xb8\x58\x29\x00\x00\x01\x0f\x85\x18\xfb\xff\xff\x48\x8b\x80\x60\x29\x00\x00\x48\x3d\x00\x00\x01\x00\x0f\x82\x05\xfb\xff\xff\x49\x3b\x42\x48\x0f\x85\xfb\xfa\xff\xff\x48\x8b\x40\x10\x48\x83\xc0\x08\x49\x3b\x42\x50\x0f\x85\xe9\xfa\xff\xff\x48\x3d\x00\x00\x01\x00\x0f\x82\xdd\xfa\xff\xff\x8b\x80\x1c\x60\x02\x00\x41\x3b\x42\x04\x0f\x85\xcd\xfa\xff\xff\xe9\xb3\xfa\xff\xff\x90\x90\x90\x90\x90"
    memory.write(p+1280,guards92)
    if memory.read(p+1280,#guards92)~=guards92 then return end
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
    R.direct=probe_direct_rwx(data)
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
    if ctx._fox_fseq then ctx._fhe_heavy_fseq=ctx._fox_fseq end
    local x,y,z,id,dir=H.readBall(s,tick)
    if not x or id==255 or id==0 or id==11 or y>1.6 or s[id<11 and "h" or "a"].human then return R.clear() end
    local p={}
    local dt=tick-(R.last or tick)
    local prev=R.live==s.game and dt>0 and dt<=8 and R.prev or nil
    local prior=ctx.fhe_shape
    local reused=false
    if prior and prior.game==s.game and prior.match104==s.m and prior.t==tick and prior.players104 then
        local ok_all=true
        for i=0,21 do
            local q=prior.players104[i]
            if not q or not q.x or not q.z or not (math.abs(q.x)<60 and math.abs(q.z)<42) then ok_all=false break end
            local v={x=q.x,z=q.z,skill103=q.skill103,r=q.r}
            if prev then
                local pv=prev[i]
                local vx,vz=(q.x-pv.x)/dt,(q.z-pv.z)/dt
                if vx*vx+vz*vz<=0.21^2 then v.vx=vx v.vz=vz end
            end
            p[i]=v
        end
        reused=ok_all
    end
    if not reused then
        p={}
        local rows123=H.playerRows123(s.m,0,22)
        for i=0,21 do
            local pm=H.player123(s.m,i,rows123,0)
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
        if rows123 and rows123~=H.playerRows123(s.m,0,22) then
            for i=0,21 do
                local old=H.player123(s.m,i,rows123,0)
                if not old or old~=H.ref(s.m,0x1dc0+40*i,active_cfg.pm_vt,4,0x568) then return R.clear() end
            end
        end
    end
    if norm(p[id].x-x,p[id].z-z)>2.6 then return R.clear() end
    local sign=(dir==1 and 1 or -1)*(id<11 and 1 or -1)
    local game,ml=H.ref(s.m,0x258,active_cfg.state_vt,8,0x11A0)
    local ai,al=H.ref(s.m,0x2950,active_cfg.ai_vt,8,0x26020)
    if game~=s.game or not ai or H.int(ai+0x2601c,4)~=id then return R.clear() end
    local pads=H.ref(s.m,0x168,active_cfg.owners_vt,4,24*116)
    local raw=pads and memory.read(pads,24*116)
    if raw and #raw==24*116 then
        for off=0,23*116,116 do
            local team=raw:byte(off+1)
            if team==(id<11 and 2 or 0) and raw:byte(off+14)==0
                and (raw:byte(off+4)~=0 or raw:sub(off+17,off+20)~="\xff\xff\xff\xff") then
                local j=memory.unpack("i32",raw:sub(off+33,off+36))
                if p[j] and (j<11)==(team==0) then p[j].user=true end
            end
        end
    end
    if not reused and prior and prior.game==game and prior.match104==s.m and prior.owner95==id
        and prior.t and tick>=prior.t and tick-prior.t<=2 and prior.players104 then
        for slot=0,21 do
            local q=prior.players104[slot]
            if q and q.slot100==slot and q.skill103 and norm(q.x-p[slot].x,q.z-p[slot].z)<1.2 then
                p[slot].skill103=q.skill103
                p[slot].r=q.r
            end
        end
    end
    local fm,sm,list=R.evaluate(p,id,sign)
    if H.int(s.game+0x1198,4)~=tick or H.int(s.game+0x116c,4)~=1 then return R.clear() end
    R.serial=(R.serial+2)%0x40000000
    local d=R.data
    if R.direct then
        local dp=ffi.cast("uint8_t*",ffi.cast("uint64_t",d))
        local p32=ffi.cast("int32_t*",dp)
        local p64=ffi.cast("int64_t*",dp)
        p32[0]=R.serial-1
        p32[1]=id p32[2]=tick p32[3]=fm p32[4]=sm p32[5]=0
        p64[3]=s.m p64[4]=s.game
        p64[8]=ml or 0 p64[9]=al or 0 p64[10]=ai or 0
        p32[0]=R.serial
    else
        memory.write(d,i32(R.serial-1))
        memory.write(d+4,i32(id)..i32(tick)..i32(fm)..i32(sm)..i32(0)..i64(s.m)..i64(s.game))
        memory.write(d+64,i64(ml)..i64(al)..i64(ai))
        memory.write(d,i32(R.serial))
    end
    local stats=ctx.fox_screen92
    if not stats or stats.game~=game or tick<stats.tick then stats={game=game,rush=0,base=d} ctx.fox_screen92=stats end
    stats.tick=tick
    stats.carrier95,stats.lanes95=id,list
    for _,v in pairs(list) do if v.race110 then stats.races110=(stats.races110 or 0)+1 break end end
    if p[id].skill103 then
        stats.rated104=(stats.rated104 or 0)+1
        for _,v in pairs(list) do
            if v.reason=="margin" then stats.margin104=(stats.margin104 or 0)+1 break end
        end
        if stats.rated104%300==1 then logf("Pass104 rated=%d marginal=%d",stats.rated104,stats.margin104 or 0) end
    end
    for _,v in pairs(list) do if v.filtered then stats.rush=stats.rush+1 break end end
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
if jit and jit.off then
    for _, _fn in ipairs({ norm, forecast, R.evaluate, i32, i64, R.clear, update, R.poll }) do
        if type(_fn) == "function" then pcall(jit.off, _fn, true) end
    end
end
end

-- Registry caches are transient. Only accept a matching wrapper and backing object.
function H.header(w)
    if not vq_mbi or not is_valid_mem(w,24,false) then return end
    local raw=memory.read(w,24)
    if raw and #raw==24 then return raw end
end
function H.ref(m,off,vt,bias,size)
    local w=m+off
    local header=H.header(w)
    if not header or (vt and tonumber(memory.unpack("i64",header:sub(1,8)))~=base_addr+vt) then return end
    if header:byte(9)~=1 then return end
    local link=tonumber(memory.unpack("i64",header:sub(17,24)))
    if not is_valid_mem(link,24,false) then return end
    local b=H.int(link+16,8)
    if not is_valid_mem(b,bias+size,false) then return end
    local cached=H.int(w+24,8)
    if cached~=0 and cached~=b+bias then return end
    return b+bias,link
end
function H.playerRows123(m,first,count)
    local addr=m+0x1dc0+40*first
    local len=40*count
    if not vq_mbi or not is_valid_mem(addr,len,false) then return end
    local block=memory.read(addr,len)
    if block and #block==len then return block end
end
local H_pm_m, H_pm_cache, H_pm_uses = nil, {}, 0
function H.player123(m,i,block,first)
    if not block or not active_cfg.pm_vt then return H.ref(m,0x1dc0+40*i,active_cfg.pm_vt,4,0x568) end
    local off=(i-first)*40
    if block:byte(off+9)~=1 or tonumber(memory.unpack("i64",block:sub(off+1,off+8)))~=base_addr+active_cfg.pm_vt then return end
    local link=tonumber(memory.unpack("i64",block:sub(off+17,off+24)))
    if not link or link<0x10000 then return end
    if m~=H_pm_m or H_pm_uses>=600 then H_pm_m=m H_pm_cache={} H_pm_uses=0 end
    H_pm_uses=H_pm_uses+1
    local b=H_pm_cache[link]
    if not b then
        if not is_valid_mem(link,24,false) then return end
        b=H.int(link+16,8)
        if not is_valid_mem(b,4+0x568,false) then return end
        H_pm_cache[link]=b
    end
    local cached=tonumber(memory.unpack("i64",block:sub(off+25,off+32)))
    if cached~=0 and cached~=b+4 then H_pm_cache[link]=nil return end
    return b+4,link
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
    local header=H.header(wrap)
    if not header or tonumber(memory.unpack("i64",header:sub(1,8)))~=base_addr+active_cfg.slot_vt then return end
    local res=tonumber(memory.unpack("i64",header:sub(17,24)))
    if not is_valid_mem(res,24,false) then return end
    local b=H.int(res+16,8)
    if not is_valid_mem(b,0xC148+0xB8A8,false) then return end
    local r,w=b+4,b+0xC148
    local cr,cw=H.int(wrap+24,8),H.int(wrap+32,8)
    if (cr~=0 and cr~=r) or (cw~=0 and cw~=w) then return end
    if header:byte(9)~=1 and cr~=r and cw~=w then return end
    local level=H.int(r+0xB8A4,4)
    local plan=H.int(r+0x8E08,4)
    if not level or level<0 or level>4 or not plan or plan<0 or plan>2 then return end
    return {r=r,w=w,level=level,plan=plan}
end
local H_snap_fseq, H_snap_val = nil, nil
function H.snapshot(force)
    if not H.ready or not vq_mbi then return end
    local fseq=current_ctx and current_ctx._fox_fseq
    if not force and fseq and H_snap_fseq==fseq and H_snap_val~=nil then
        return H_snap_val or nil
    end
    local m=H.int(base_addr+active_cfg.mgr_ptr_rva,8)
    if not is_valid_mem(m,0x1960,false) then
        if fseq then H_snap_fseq=fseq H_snap_val=false end
        return
    end
    local state=H.ref(m,0x258,active_cfg.state_vt,8,0x11A0)
    if not is_valid_mem(state,0x11A0,false) then
        if fseq then H_snap_fseq=fseq H_snap_val=false end
        return
    end
    local own=H.owners(m)
    if own==nil then
        if fseq then H_snap_fseq=fseq H_snap_val=false end
        return
    end
    local h,a=H.slot(m,0),H.slot(m,1)
    if not h or not a or math.abs(h.r-a.r)<0x18280 then
        if fseq then H_snap_fseq=fseq H_snap_val=false end
        return
    end
    local c=H.coach
    if c and (c.game~=state or c.m~=m or c.own~=own or c.hr~=h.r or c.ar~=a.r) then
        H.clearCoach()
        c=nil
    end
    h.human=not c and own%2==1
    a.human=not c and own>=2
    local snap={m=m,game=state,own=own,h=h,a=a,coach=c~=nil}
    if fseq then H_snap_fseq=fseq H_snap_val=snap end
    return snap
end
function H.same(x,y)
    return x and y and x.m==y.m and x.game==y.game and x.own==y.own and x.coach==y.coach and x.h.r==y.h.r and x.a.r==y.a.r
end
do
local keys123,values123,slot123={},{},0
function H.roles(p)
    -- Native role table indexed by preset, player and phase. Compare multisets to allow lineup reordering.
    local bytes=memory.read(p,396)
    if not bytes or #bytes~=396 then return end
    local found=values123[bytes]
    if found then return found[1],found[2] end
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
    local a,b=key(0),key(264)
    if a and b then
        slot123=slot123%8+1
        if keys123[slot123] then values123[keys123[slot123]]=nil end
        keys123[slot123]=bytes
        values123[bytes]={a,b}
    end
    return a,b
end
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
    local now=H.snapshot(true)
    if not H.same(s,now) or not H.same(H.live,now) or now[key].human then return false end
    local x=now[key]
    local n=off==0xA270 and 1 or 4
    if off==0x8E08 then
        if v~=0 and v~=1 and v~=2 then return false end
    elseif off~=0xA270 or v~=1 then return false end
    if H.int(now.game+0x116C,4)~=1 or not H.mapped(x,H.plans[key=="h" and home_id or away_id]) then return false end
    local old=H.int(x.r+off,n)
    if old==nil or old~=H.int(x.w+off,n) or (n==1 and old>1) then return false end
    if old==v then return true end
    if not is_valid_mem(x.w+off,n,true) or not is_valid_mem(x.r+off,n,true) or not vq_mbi then return false end
    local b=n==1 and "\1" or memory.pack("i32",v)
    -- Synchronize the gameâ€™s two team copies only on an actual transition.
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
        if VERBOSE_FHE_LOG then logf("Team %d CPU target M%d at %d",id,v,tick) end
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
    if not q.ok then if VERBOSE_FHE_LOG then logf("Team %d live M%d at %d",id,v,tick) end q.ok=true end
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
    local t113=current_ctx and current_ctx.fox_tactics113
    local mh=t113 and t113[0] and t113[0].mode or 0
    local ma=t113 and t113[1] and t113[1].mode or 0
    local ak=ad and string.format("%d%d%d",math.floor(ad.desperation*4+0.5),math.floor(ad.press_react*2+0.5),math.floor(ad.wing_react*2+0.5)) or "-"
    local key=sideKey(s.h,home_id).." "..sideKey(s.a,away_id).." "..(owner or 0)..(flow.nearBox and "B" or "").." "..ak.." "..mh..ma
    if CPU.key==key then return end

    local dna_h = CPU.identity(home_info, s.h)
    local dna_a = CPU.identity(away_info, s.a)
    dna_h.mode113 = mh
    dna_a.mode113 = ma
    if current_ctx then
        current_ctx.fhe_dna = {
            [0] = { press=dna_h.press, cover=dna_h.cover, direct=dna_h.direct,
                    def_line=home_info.def_line or 5, compactness=home_info.compactness or 5,
                    support_range=home_info.support_range or 5, profile=home_info.profile or 4, level=s.h.level },
            [1] = { press=dna_a.press, cover=dna_a.cover, direct=dna_a.direct,
                    def_line=away_info.def_line or 5, compactness=away_info.compactness or 5,
                    support_range=away_info.support_range or 5, profile=away_info.profile or 4, level=s.a.level },
        }
    end
    local home=not s.h.human and dna_h
    local away=not s.a.human and dna_a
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
    H_snap_fseq=nil H_snap_val=nil H_pm_m=nil H_pm_cache={} H_pm_uses=0 H.pending_drive=nil
    if current_ctx then current_ctx.fhe_plans=nil current_ctx.fox_tactics113=nil current_ctx.fox_stars113=nil current_ctx.fox_spirit117=nil end
    H.clearCoach()
    H.release35()
    H.flow=nil H.identity=nil H.radar=nil H.mem=nil H.spirit117=nil H.spirit117_tick=nil H.spirit117_game=nil H.spirit117_logged=nil
    H.last=nil H.sides={h={},a={}} H.preview=false H.live=nil H.note="Waiting for match clock"
    home_opp_red_since,home_opp_blue_since,away_opp_red_since,away_opp_blue_since=-1,-1,-1,-1
    home_quick_preset,away_quick_preset=0,0
    home_preset_last_min,away_preset_last_min=-99,-99
end
-- Match 117: Read-only live Team Spirit reader from FL_2027.exe 3x13 matrix
-- Chain verified via objdump: mgr+0x1978+side*0x28 (0x140A489D0) -> roster+0xA8+slot_idx*0x128+0x30 (0x141B59E20)
-- -> spirit_obj + preset*13 + pos_slot + 0x5E (0x1408C7550); pos_slot from x.r+0x8E08+0x28 (0x1408C51B0)
do
-- Same-sample snapshots only. If a whole range is unreadable, use the original scalar guards.
local function spiritBlock(a,n)
    if not vq_mbi or not is_valid_mem(a,n,false) then return nil end
    local b=memory.read(a,n)
    if b and #b==n then return b end
end
local function spiritIndex(b,a,off)
    if not b then return H.int(a+off,4) end
    -- Only indices in 0..39 are legal, so reject any nonzero high bytes (including negatives).
    local lo,b1,b2,b3=b:byte(off+1,off+4)
    if b1==0 and b2==0 and b3==0 then return lo end
end
function H.readSpirit117(s)
    if not s or not s.m or not s.game then return end
    local tick=H.int(s.game+0x1198,4) or 0
    local changed=(H.spirit117_game~=s.game) or (not H.spirit117)
    if not changed and H.spirit117[0] and H.spirit117[1] then
        if s.h.plan~=H.spirit117[0].plan or s.a.plan~=H.spirit117[1].plan then changed=true end
    end
    if not changed and H.spirit117_tick and tick>=H.spirit117_tick and tick-H.spirit117_tick<18 then return end
    H.spirit117_game=s.game
    H.spirit117_tick=tick
    local out=H.spirit117 or {}
    for side=0,1 do
        local x=(side==0) and s.h or s.a
        local roster=H.int(s.m+0x1978+side*0x28,8)
        if x and x.r and roster and is_valid_mem(roster,0xA8+11*0x128,false) and H.int(roster,4)==side then
            local idxBase,flagBase,posBase=roster+4,x.r+0x8E08+0x1469,x.r+0x8E08+0x28
            local indices=spiritBlock(idxBase,11*4)
            local flags=spiritBlock(flagBase,3)
            local positions=spiritBlock(posBase,3*11*3*4)
            local scores={}
            local vals={}
            local valid_all=true
            for P=0,2 do
                local fluid=flags and flags:byte(P+1) or H.int(flagBase+P,1)
                local nph=(fluid and fluid~=0) and 3 or 1
                local sum,cnt,starters=0,0,0
                for p=0,10 do
                    local sidx=spiritIndex(indices,idxBase,p*4)
                    if sidx and sidx>=0 and sidx<40 then
                        local sobj=roster+0xA8+sidx*0x128+0x30
                        local row=scores[sidx]
                        if row or is_valid_mem(sobj,0x5E+39,false) then
                            if row==nil then
                                row=spiritBlock(sobj+0x5E,39) or false
                                scores[sidx]=row
                            end
                            local pok=false
                            for ph=0,nph-1 do
                                local pos=spiritIndex(positions,posBase,((P*11+p)*3+ph)*4)
                                if pos and pos>=0 and pos<13 then
                                    local v=row and row:byte(P*13+pos+1) or H.int(sobj+P*13+pos+0x5E,1)
                                    if v and v>=1 and v<=99 then sum=sum+v cnt=cnt+1 pok=true end
                                end
                            end
                            if pok then starters=starters+1 end
                        end
                    end
                end
                if starters>=9 and cnt>0 then vals[P+1]=sum/cnt else valid_all=false end
            end
            if valid_all and x.plan>=0 and x.plan<=2 then
                out[side]={p1=vals[1],p2=vals[2],p3=vals[3],act=vals[x.plan+1],plan=x.plan}
            end
        end
    end
    H.spirit117=out
    if current_ctx then current_ctx.fox_spirit117=out end
    if not H.spirit117_logged and out[0] and out[1] then
        H.spirit117_logged=true
        logf("[SPIRIT117] H P1=%.1f P2=%.1f P3=%.1f (act=%.1f) | A P1=%.1f P2=%.1f P3=%.1f (act=%.1f)",
            out[0].p1,out[0].p2,out[0].p3,out[0].act,out[1].p1,out[1].p2,out[1].p3,out[1].act)
    end
end
end
function H.drive(s,key,id,level,choice)
    local x,z,p=s[key],H.sides[key],H.plans[id]
    if current_ctx and current_ctx.fhe_plans then current_ctx.fhe_plans[key]=nil end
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
            -- Confirm using separate match ticks. A minute reset is a separate event
            -- from rejection of an initial request and is allowed once per minute.
            if actual==val then
                q.drift=nil
                if tick~=q.lastOK then q.seen=q.seen+1 end
                q.lastOK=tick
                if q.seen>=2 then
                    if q.awaiting then
                        z.failed=0
                        if not q.logged then z.preset_cd_until=tick+1800 end
                        q.awaiting=nil
                        if VERBOSE_FHE_LOG then logf("Team %d %s confirmed %d (total %d)",id,field,val,z.preset_writes or 0) end
                    end
                    q.logged=true
                    q.n=0 q.next_try=nil
                    q.confirmMinute=s.clockMinute
                end
                return q.seen>=2 and "OK" or "checking"
            end
            q.seen=0
            local minute=s.clockMinute
            local rollover=actual==0 and (val==2 or val==1) and q.logged and q.lastOK and tick>=q.lastOK
                and tick-q.lastOK<=120 and minute and q.confirmMinute and minute==q.confirmMinute+1
                and s.clockSecond and s.clockSecond>=0 and s.clockSecond<=6
                and (not z.restoredMinute or minute-z.restoredMinute>=2)
            if q.logged and not rollover then
                if not q.drift or tick<q.drift then q.drift=tick end
                if tick-q.drift<24 then return "settling" end
            end
            if q.n>=3 then return "native override" end
            if q.next_try and tick<q.next_try then return "pending" end
            if not q.logged and z.preset_cd_until and tick<z.preset_cd_until then return "cooldown" end
            if (z.failed or 0)>=8 then return "cap" end
            -- Respect an intentional second preset and stop repeated vetoes.
            if actual~=0 and actual~=1 and actual~=2 then return "native override" end
            if not rollover and z.lastWrite and tick>=z.lastWrite and tick-z.lastWrite<48 then return "pending" end
            if H.put(s,key,off,val) then
                if rollover then
                    z.restoredMinute=minute
                    z.restores=(z.restores or 0)+1
                end
                q.n=q.n+1 q.awaiting=true q.drift=nil
                q.next_try=tick+(q.n==1 and 48 or 120)
                z.lastWrite=tick z.failed=(z.failed or 0)+1
                z.preset_writes=(z.preset_writes or 0)+1
                if VERBOSE_FHE_LOG then logf("Team %d %s %s %d attempt %d (total %d)",id,field,rollover and "minute reset" or "request",val,q.n,z.preset_writes) end
                return rollover and "restoring" or "pending"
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
        if current_ctx then
            local diag=current_ctx.fhe_plans or {}
            current_ctx.fhe_plans=diag
            diag[key]={team=id,game=s.game,t=H.int(s.game+0x1198,4),plan=want+1,status=qp,writes=z.preset_writes or 0,restores=z.restores or 0}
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
    if z.text~=txt then
        z.text=txt
        if VERBOSE_FHE_LOG then logf("%s",txt) end
    end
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
    logf("FHE 3.7.4-test ready | %s | CPU P1/P3 and mentality",detected_env=="fl27" and "FL27" or "Steam PES 2021")
end

-- MatchHistory lookup & persistence (FreeHeartEngine\match_history.tsv).
-- Stores every initialized match (competition, match_info, leg, match_type, teams, score, OVR,
-- profiles, possession, plans, status). On 2nd-leg ties (ctx.match_leg == 2), looks up the matching
-- Leg 1 fixture and populates ctx.fox_tie118 so adapt() and TAC113 react to aggregate score.
local MH = { rows = {}, max_rows = 500, path = nil, cur = nil, tie = nil, h2h = nil, seq = 0, loaded = false }
local function mh_type(tid, minfo, leg)
    if not tid or tid == 0 or tid == 65535 then return "exhibition" end
    if leg == 1 or leg == 2 then return "two_leg_ko" end
    if minfo == 53 then return "final" end
    if minfo == 46 or minfo == 47 then return "ko" end
    return "league"
end
local function mh_ko_match(a, b)
    if a == b then return true end
    return (a == 46 or a == 47) and (b == 46 or b == 47)
end
local function mh_num(s, d)
    local v = tonumber(s)
    return v ~= nil and v or d
end
local function mh_now()
    if os and type(os.time) == "function" then
        local ok, t = pcall(os.time)
        if ok and t then return t end
    end
    MH.seq = MH.seq + 1
    return MH.seq
end
local MH_HDR = "sid\tts\ttid\tminfo\tleg\tmtype\thome\taway\ths\tas\tperiod\tmin\tsec\tdiff\th_ovr\ta_ovr\th_prof\ta_prof\th_poss\ta_poss\th_plan\ta_plan\tstatus"
function MH.load(ctx)
    if MH.loaded or not io or not io.open or not ctx or not ctx.sider_dir then return end
    local root = ctx.sider_dir:gsub("[\\/]+$", "")
    MH.path = root .. "\\modules\\FreeHeartEngine\\match_history.tsv"
    MH.rows = {}
    local ok, f = pcall(io.open, MH.path, "r")
    if ok and f then
        local first = true
        for line in f:lines() do
            if first and line:sub(1, 4) == "sid\t" then
                first = false
            elseif line ~= "" then
                first = false
                local c = {}
                for field in (line .. "\t"):gmatch("([^\t]*)\t") do c[#c + 1] = field end
                if #c >= 23 then
                    MH.rows[#MH.rows + 1] = {
                        sid=c[1], ts=mh_num(c[2],0), tid=mh_num(c[3],0), minfo=mh_num(c[4],0),
                        leg=mh_num(c[5],0), mtype=c[6], home=mh_num(c[7],0), away=mh_num(c[8],0),
                        hs=mh_num(c[9],0), as=mh_num(c[10],0), period=mh_num(c[11],0),
                        min=mh_num(c[12],0), sec=mh_num(c[13],0), diff=tostring(c[14] or ""),
                        h_ovr=mh_num(c[15],0), a_ovr=mh_num(c[16],0),
                        h_prof=mh_num(c[17],0), a_prof=mh_num(c[18],0),
                        h_poss=mh_num(c[19],50), a_poss=mh_num(c[20],50),
                        h_plan=mh_num(c[21],1), a_plan=mh_num(c[22],1),
                        status=c[23],
                    }
                end
            end
        end
        f:close()
    end
    MH.loaded = true
    logf("[MatchHist] loaded %d matches from match_history.tsv", #MH.rows)
end
function MH.write_all()
    if not MH.path or not io or not io.open then return end
    while #MH.rows > MH.max_rows do table.remove(MH.rows, 1) end
    local buf = { MH_HDR }
    for i = 1, #MH.rows do
        local r = MH.rows[i]
        buf[#buf + 1] = table.concat({
            tostring(r.sid), tostring(r.ts or 0), tostring(r.tid or 0), tostring(r.minfo or 0),
            tostring(r.leg or 0), tostring(r.mtype or "league"),
            tostring(r.home or 0), tostring(r.away or 0),
            tostring(r.hs or 0), tostring(r.as or 0),
            tostring(r.period or 0), tostring(r.min or 0), tostring(r.sec or 0),
            tostring(r.diff or ""), tostring(r.h_ovr or 0), tostring(r.a_ovr or 0),
            tostring(r.h_prof or 0), tostring(r.a_prof or 0),
            tostring(math.floor((r.h_poss or 50) + 0.5)), tostring(math.floor((r.a_poss or 50) + 0.5)),
            tostring(r.h_plan or 1), tostring(r.a_plan or 1), tostring(r.status or "init"),
        }, "\t")
    end
    local ok, f = pcall(io.open, MH.path, "w")
    if ok and f then
        f:write(table.concat(buf, "\n") .. "\n")
        f:close()
    end
end
function MH.lookup(home, away, tid, minfo, leg)
    local tie, h2h = nil, nil
    -- Search newest -> oldest so a replayed or current-season fixture wins.
    for i = #MH.rows, 1, -1 do
        local r = MH.rows[i]
        if r.sid ~= (MH.cur and MH.cur.sid) and r.tid == tid and tid ~= 0 and tid ~= 65535 then
            local rev = (r.home == away and r.away == home)
            local same = (r.home == home and r.away == away)
            if not h2h and (rev or same) and r.status ~= "init" then
                h2h = r
            end
            if not tie and leg == 2 and r.leg == 1 and mh_ko_match(r.minfo, minfo) and rev and r.status ~= "init" then
                tie = {
                    tid = tid, minfo = minfo, leg = 2,
                    leg1_home = r.home, leg1_away = r.away,
                    leg1_hs = r.hs, leg1_as = r.as, leg1_status = r.status,
                    -- Current home played away in Leg 1, current away played home in Leg 1.
                    agg_base_home = r.as, agg_base_away = r.hs,
                    agg_home = r.as, agg_away = r.hs,
                    agg_diff_home = r.as - r.hs, agg_diff_away = r.hs - r.as,
                }
                break
            end
        end
    end
    return tie, h2h
end
function MH.begin(ctx, home, away)
    if not MH.loaded and ctx then MH.load(ctx) end
    local tid = (ctx and tonumber(ctx.tournament_id)) or 0
    local minfo = (ctx and tonumber(ctx.match_info)) or 0
    local leg = (ctx and tonumber(ctx.match_leg)) or 0
    -- Record ONLY leg-based competition matches (skip exhibitions & single-leg/league fixtures).
    if tid == 0 or tid == 65535 or (leg ~= 1 and leg ~= 2) then
        MH.cur = nil
        MH.tie = nil
        MH.h2h = nil
        MH.last_sig = nil
        if ctx then
            ctx.fox_tie118 = nil
            ctx.fox_h2h118 = nil
        end
        return
    end
    local mtype = mh_type(tid, minfo, leg)
    MH.seq = MH.seq + 1
    local ts = mh_now()
    local sid = tostring(ts) .. "_" .. tostring(MH.seq) .. "_" .. tostring(home) .. "v" .. tostring(away)
    local row = {
        sid = sid, ts = ts, tid = tid, minfo = minfo, leg = leg, mtype = mtype,
        home = home, away = away, hs = 0, as = 0, period = 0, min = 0, sec = 0,
        diff = tostring(current_difficulty or ""), h_ovr = home_ovr or 75, a_ovr = away_ovr or 75,
        h_prof = home_profile_id or 4, a_prof = away_profile_id or 4,
        h_poss = 50, a_poss = 50, h_plan = 1, a_plan = 1, status = "init",
    }
    MH.cur = row
    MH.rows[#MH.rows + 1] = row
    MH.last_sig = "init"
    local tie, h2h = MH.lookup(home, away, tid, minfo, leg)
    MH.tie = tie
    MH.h2h = h2h
    if ctx then
        ctx.fox_tie118 = tie
        ctx.fox_h2h118 = h2h
    end
    if tie then
        logf("[MatchHist] Leg 2 tie | tid=%d mi=%d | L1(%dv%d) %d-%d -> agg base H%d-A%d",
            tid, minfo, tie.leg1_home, tie.leg1_away, tie.leg1_hs, tie.leg1_as, tie.agg_base_home, tie.agg_base_away)
    elseif h2h then
        logf("[MatchHist] H2H found | tid=%d mi=%d leg=%d | prev %dv%d %d-%d (%s)",
            tid, h2h.minfo, h2h.leg, h2h.home, h2h.away, h2h.hs, h2h.as, h2h.status)
    end
    MH.write_all()
end
function MH.update(ctx)
    local r = MH.cur
    if not r then return end
    local hs, as = home_score or 0, away_score or 0
    local per = match_period or 0
    local mn = match_time or 0
    if MH.tie then
        MH.tie.agg_home = MH.tie.agg_base_home + hs
        MH.tie.agg_away = MH.tie.agg_base_away + as
        MH.tie.agg_diff_home = MH.tie.agg_home - MH.tie.agg_away
        MH.tie.agg_diff_away = MH.tie.agg_away - MH.tie.agg_home
        if ctx then ctx.fox_tie118 = MH.tie end
    end
    -- Write to disk ONLY on kickoff / goal / period transition (zero per-frame I/O).
    local sig = tostring(hs) .. ":" .. tostring(as) .. ":" .. tostring(per)
    if sig == MH.last_sig then return end
    MH.last_sig = sig
    r.hs, r.as, r.period, r.min = hs, as, per, mn
    r.h_ovr, r.a_ovr = home_ovr or r.h_ovr, away_ovr or r.a_ovr
    r.status = (per >= 1) and "live" or "init"
    if H.mem113 and H.mem113.total and H.mem113.total > 0 then
        r.h_poss = 100 * (H.mem113.own[1] or 0) / H.mem113.total
        r.a_poss = 100 - r.h_poss
    end
    if ctx and ctx.fox_tactics113 then
        if ctx.fox_tactics113[0] then r.h_plan = (ctx.fox_tactics113[0].plan or 0) + 1 end
        if ctx.fox_tactics113[1] then r.a_plan = (ctx.fox_tactics113[1].plan or 0) + 1 end
    end
    MH.write_all()
end
function MH.finish(reason)
    local r = MH.cur
    if not r then return end
    r.hs, r.as, r.period, r.min = home_score or r.hs, away_score or r.as, match_period or r.period, match_time or r.min
    r.h_ovr, r.a_ovr = home_ovr or r.h_ovr, away_ovr or r.a_ovr
    if H.mem113 and H.mem113.total and H.mem113.total > 0 then
        r.h_poss = 100 * (H.mem113.own[1] or 0) / H.mem113.total
        r.a_poss = 100 - r.h_poss
    end
    r.status = (r.period >= 2 and r.min >= 88) and "done" or (r.period >= 1 and "ended" or "aborted")
    MH.write_all()
    MH.cur = nil
    MH.tie = nil
    MH.h2h = nil
    MH.last_sig = nil
end

function M.context_reset(ctx)
    MH.finish("reset")
    if ctx then ctx.fox_cpu_info = nil; ctx.fox_tie118 = nil; ctx.fox_h2h118 = nil end
    vq_cache_clear()
    H_snap_fseq=nil H_snap_val=nil H_pm_m=nil H_pm_cache={} H_pm_uses=0 H.pending_drive=nil
    H.release35()
    clear_match_session_state(true)
    H.note="Menu / context reset"
end

function M.set_teams(ctx, home, away)
    if not engine_enabled then return end
    if not home or not away then
        MH.finish("clear")
        if ctx then ctx.fox_tie118 = nil; ctx.fox_h2h118 = nil end
        H_snap_fseq=nil H_snap_val=nil H_pm_m=nil H_pm_cache={} H_pm_uses=0 H.pending_drive=nil
        clear_match_session_state()
        return
    end
    MH.finish("next")
    clear_match_session_state()
    vq_cache_clear()
    H_snap_fseq=nil H_snap_val=nil H_pm_m=nil H_pm_cache={} H_pm_uses=0 H.pending_drive=nil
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
    if ctx then
        ctx.fox_cpu_info = { home = home_info, away = away_info }
        local dh0 = CPU.identity(home_info, { level = 2, roles = nil })
        local da0 = CPU.identity(away_info, { level = 2, roles = nil })
        ctx.fhe_dna = {
            [0] = { press=dh0.press, cover=dh0.cover, direct=dh0.direct,
                    def_line=home_info.def_line or 5, compactness=home_info.compactness or 5,
                    support_range=home_info.support_range or 5, profile=home_info.profile or 4, level=2 },
            [1] = { press=da0.press, cover=da0.cover, direct=da0.direct,
                    def_line=away_info.def_line or 5, compactness=away_info.compactness or 5,
                    support_range=away_info.support_range or 5, profile=away_info.profile or 4, level=2 },
        }
    end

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
    MH.begin(ctx, home_id, away_id)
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
    MH.update(ctx)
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
    local first123=(2-owner)*11
    local rows123=H.playerRows123(s.m,first123,11)
    for slot=first123,first123+10 do
        local pm=H.player123(s.m,slot,rows123,first123)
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
local TAC113_NAMES = {
    [0]="BASE", [1]="H2_POSS_PIVOT", [2]="VERTICAL_OVERLOAD", [3]="PROTECT_P2",
    [4]="ESCAPE_PRESS", [5]="ANTI_WING", [6]="ANTI_TIKI", [7]="ANTI_LOWBLOCK", [8]="ANTI_PRESS"
}
local function mem113_ensure()
    local m=H.mem
    if not m then
        m={
            period=match_period or 1, total=0, h1_total=0, h1_done=false,
            own={0,0}, h1_own={0,0}, h1_gap_home=0,
            wing={0,0}, center={0,0}, cross_like={0,0}, long_jump={0,0},
            deep={0,0}, high={0,0}, red={0,0}, blue={0,0}, deep_loss={0,0},
            touches={}, last_owner=nil, last_depth=nil, last_t=0,
            state={ [0]={mode=0,reason="BASE",plan=0}, [1]={mode=0,reason="BASE",plan=0} },
            hot={ [0]=-1, [1]=-1 }
        }
        H.mem=m
    end
    -- Snapshot 1st-half possession & scoreline once we enter the 2nd half!
    if (match_period or 1)>=2 and not m.h1_done then
        m.h1_done=true
        m.h1_own={m.own[1],m.own[2]}
        m.h1_total=m.total
        m.h1_gap_home=(home_score or 0)-(away_score or 0)
        logf("[TAC113] HT snapshot | H poss=%d%% A poss=%d%% | H-A=%+d",
            math.floor(100*m.h1_own[1]/math.max(1,m.h1_total)+0.5),
            math.floor(100*m.h1_own[2]/math.max(1,m.h1_total)+0.5),
            m.h1_gap_home)
    end
    return m
end
function H.observe(s,owner,x,z,sign)
    local r=H.radar
    if not r or r.period~=match_period or r.hs~=home_score or r.as~=away_score then
        r={period=match_period,hs=home_score,as=away_score,t=0,list={},h={},a={}}
        H.radar=r
    end
    local mm=mem113_ensure()
    if not owner then
        H.setShotProfile("native")
        if H.flow.loose>5 then r.last=nil end
        return
    end
    local depth,nearby,middle,seen=H.pressure(s,owner,x,z,sign,false)
    local loss
    if r.last~=owner then
        if r.last and r.prev< -12 then
            loss=r.last
            mm.deep_loss[r.last]=(mm.deep_loss[r.last] or 0)+1
        end
        r.start=depth
    end
    -- Detect rapid long-ball jumps (>22m forward within same team possession across consecutive polls)
    if mm.last_owner==owner and mm.last_depth and (depth-mm.last_depth)>=22 then
        mm.long_jump[owner]=mm.long_jump[owner]+1
    end
    mm.total=mm.total+1
    mm.own[owner]=mm.own[owner]+1
    if math.abs(z)>15.0 then mm.wing[owner]=mm.wing[owner]+1
    elseif math.abs(z)<11.0 then mm.center[owner]=mm.center[owner]+1 end
    if math.abs(z)>16.0 and depth>24.0 then mm.cross_like[owner]=mm.cross_like[owner]+1 end
    if depth<-12.0 then mm.deep[owner]=mm.deep[owner]+1
    elseif depth>17.0 then mm.high[owner]=mm.high[owner]+1 end
    -- Track live mentality history (for detecting user parking Blue or pressing Red)
    local h_lv=s.h and s.h.level or 2
    local a_lv=s.a and s.a.level or 2
    if h_lv>=3 then mm.red[1]=mm.red[1]+1 elseif h_lv<=1 then mm.blue[1]=mm.blue[1]+1 end
    if a_lv>=3 then mm.red[2]=mm.red[2]+1 elseif a_lv<=1 then mm.blue[2]=mm.blue[2]+1 end
    -- Track hot carrier slot per team
    local ai=H.ref(s.m,0x2950,active_cfg.ai_vt,8,0x26020)
    local cid=ai and H.int(ai+0x2601C,4)
    if cid and cid>=0 and cid<=21 then
        mm.touches[cid]=(mm.touches[cid] or 0)+1
        local sd=cid<11 and 0 or 1
        local best_slot,best_n=mm.hot[sd],mm.touches[mm.hot[sd]] or 0
        for sl=sd*11+1,sd*11+10 do
            local tn=mm.touches[sl] or 0
            if tn>best_n then best_slot,best_n=sl,tn end
        end
        if best_n>=12 then mm.hot[sd]=best_slot end
    end
    mm.last_owner=owner mm.last_depth=depth mm.last_t=mm.total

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
        local function fwd_count(key)
            if not key then return 0 end
            local _,n=key:gsub("[9abc]","")
            return n
        end
        local attack=false
        if p then
            attack=line(p[2])>line(p[1])
        elseif H.live and H.live[home and "h" or "a"] then
            local lr,ls=H.live_roles(H.live[home and "h" or "a"])
            if lr and ls then attack=fwd_count(ls)>fwd_count(lr) end
        end
        local reason
        local exposed=threat>=12 and threat>=n*.28
        local stuck=own>=16 and high<=own*.18 and prog<32
        if n>=90 then
            if exposed and (attack or gap>0) then reason="protect depth"
            elseif exposed and tilt<40 and pos<43 then reason="under siege"
            elseif loss>=2 or (tracked and pressure>=48 and deep>=10 and prog<35) then reason="escape press"
            elseif tracked and crowd>=48 and own>=26 and (stuck or tilt>=54) then reason="packed centre"
            elseif stuck and deep>=own*.50 and tilt<45 then reason="build-up stalled"
            elseif stuck and own>=30 and pos>=56 and tilt>=50 then reason="sterile control"
            elseif tracked and pressure>=55 and pos<42 and tilt<40 then reason="pressure overload" end
        end
        -- Match 113: Persistent Match Memory + Sub-Tactics + Star-Team Secret Counter-Plan
        local mm=mem113_ensure()
        local s0=side-1
        local opp_side=3-side
        local own_info=home and home_info or away_info
        local opp_info=home and away_info or home_info
        local own_poss_m=100*mm.own[side]/math.max(1,mm.total)
        local h1_poss=mm.h1_done and (100*mm.h1_own[side]/math.max(1,mm.h1_total)) or own_poss_m
        local h1_gap=mm.h1_done and (mm.h1_gap_home*(home and 1 or -1)) or gap
        local opp_poss_m=100-own_poss_m
        local opp_wc=math.max(1,mm.wing[opp_side]+mm.center[opp_side])
        local opp_wing_bias=mm.wing[opp_side]/opp_wc
        local opp_cross_rate=mm.cross_like[opp_side]/math.max(1,mm.own[opp_side])
        local opp_deep_rate=mm.deep[opp_side]/math.max(1,mm.own[opp_side])
        local opp_red_rate=mm.red[opp_side]/math.max(1,mm.total)
        local opp_blue_rate=mm.blue[opp_side]/math.max(1,mm.total)
        local stars=current_ctx and current_ctx.fox_stars113
        local base_tier=((own_info and (own_info.ovr or 75)>=83) and 2 or ((own_info and (own_info.ovr or 75)>=79) and 1 or 0))
        local live_tier=stars and stars.tier and stars.tier[s0]
        local tier=math.max(base_tier,live_tier or 0)
        local is_direct_team=own_info and ((own_info.atk_style or 0)==0 or own_info.profile==3 or own_info.profile==5 or own_info.profile==6)
        local is_poss_team=own_info and (own_info.atk_style==1 or own_info.profile==1 or own_info.profile==2)
        local mode113=0
        local wanted=0
        -- Match 118: Two-leg aggregate tie context from FreeHeartEngine\match_history.tsv.
        local tie=MH.tie
        local eff_gap=tie and (home and tie.agg_diff_home or tie.agg_diff_away) or gap
        -- (0) Two-leg 2nd-leg aggregate urgency (overrides single-leg scoreline when tie differs).
        if tie and eff_gap<0 and (match_period>=2 or eff_gap<=-2) then
            wanted=2
            mode113=is_direct_team and 1 or 4
            reason="L2 chase agg"
        elseif tie and eff_gap>=1 and ((threat>=8 and threat>=n*0.24) or (match_time>=60 and pos<48) or (eff_gap>=2 and match_time>=55)) then
            wanted=1
            mode113=3
            reason="L2 protect agg"
        -- (1) Halftime / 2H Possession Pivot (fixes Osasuna spamming long ball when trailing & out-possessed!)
        elseif is_direct_team and ((match_period>=2 and eff_gap<0 and (h1_poss<47 or own_poss_m<45)) or (match_time>=38 and eff_gap<=-1 and own_poss_m<42 and mm.total>=80)) then
            wanted=2
            mode113=1
            reason="H2 poss pivot"
        -- (2) Protect Lead / Low-Block (P2) when ahead and facing sustained pressure or late 2-goal cushion
        elseif (eff_gap>=1 and threat>=10 and threat>=n*0.26 and pos<44) or (eff_gap>=2 and match_time>=65) then
            wanted=1
            mode113=3
            reason="protect P2"
        -- (3) Star-Team Secret 4th Counter-Plan (wait for real sample so resets don't thrash P3)
        elseif n>=60 and ((tier>=2 and mm.total>=150) or (tier==1 and (match_period>=2 or gap<0) and mm.total>=170)) and not s[k].human then
            local ad=current_ctx and current_ctx.fox_adapt
            local u_press=ad and ad.user_press or 0
            if opp_wing_bias>=0.57 or opp_cross_rate>=0.26 then
                mode113=5; wanted=gap>0 and 1 or 2; reason="STAR anti-wing"
            elseif opp_poss_m>=56 and opp_wing_bias<0.46 then
                mode113=6; wanted=2; reason="STAR anti-tiki"
            elseif opp_blue_rate>=0.35 or (opp_deep_rate>=0.48 and own_poss_m>=52) then
                mode113=7; wanted=2; reason="STAR anti-block"
            elseif opp_red_rate>=0.35 or u_press>=0.52 or (mm.deep_loss[side] or 0)>=3 then
                mode113=8; wanted=2; reason="STAR anti-press"
            end
        end
        -- (4) Standard tactical pivots if no higher-priority mode fired
        if mode113==0 then
            if is_poss_team and reason=="sterile control" then
                wanted=2; mode113=2
            elseif reason=="packed centre" or reason=="build-up stalled" then
                wanted=2; mode113=2
            elseif reason=="escape press" or reason=="pressure overload" then
                wanted=2; mode113=4
            elseif reason and reason~="protect depth" then
                wanted=2; mode113=4
            end
            if gap>0 and attack and mode113==0 then wanted=0; reason="hold lead" end
        end
        if not reason and not tracked and q.plan==2 and mode113==0 then wanted=2 end
        -- Match 117: Team Spirit awareness (engine readiness thresholds 60/66 at 0x1412B755D..0x1412B7582)
        local sp_s=H.spirit117 and H.spirit117[s0]
        local sp_p1=sp_s and sp_s.p1
        local sp_tgt=sp_s and (wanted==0 and sp_s.p1 or (wanted==1 and sp_s.p2 or sp_s.p3))
        if wanted>0 and sp_tgt and sp_p1 and sp_tgt<60 and sp_p1>=66 and mode113~=1 and gap>=0 then
            local alt=wanted==2 and 1 or 2
            local sp_alt=alt==1 and sp_s.p2 or sp_s.p3
            if sp_alt and sp_alt>=66 then
                wanted=alt
                reason=(reason or "tac").." [sp alt]"
            else
                wanted=0
                mode113=0
                reason="spirit guard"
            end
            sp_tgt=wanted==0 and sp_s.p1 or (wanted==1 and sp_s.p2 or sp_s.p3)
        end
        if q.vote~=wanted then q.votes=0 q.vote=wanted end
        q.votes=(q.votes or 0)+1
        q.plan=q.plan or 0
        local hold=math.max(0,(q.changed or -180)+180-r.t)
        -- Allow immediate switch on HT pivot (mode 1) or star-team counter (modes 5..8) once confirmed
        local fast=(mode113==1 or mode113>=5) and match_period>=2 and n>=60
        if wanted~=q.plan and q.votes>=(fast and 2 or 3) and (hold==0 or fast) then
            q.plan=wanted q.changed=r.t q.trigger=reason
            local sp_tag=(sp_p1 and sp_tgt) and string.format(" sp=%.0f->%.0f",sp_p1,sp_tgt) or ""
            logf("[TAC113] Team %d -> P%d (%s, mode=%s, poss=%.0f%%, h1=%.0f%%, tier=%d%s) | %s",
                team,wanted+1,reason or "base",TAC113_NAMES[mode113] or "?",own_poss_m,h1_poss,tier,sp_tag,q.stats)
        end
        mm.state[s0]={mode=mode113,reason=reason or "base",plan=q.plan,poss=own_poss_m,h1_poss=h1_poss,tier=tier,hot_opp=mm.hot[1-s0],sp_act=sp_s and sp_s.act}
        if current_ctx then
            current_ctx.fox_tactics113=current_ctx.fox_tactics113 or {}
            current_ctx.fox_tactics113[s0]=mm.state[s0]
        end
        if n<30 and not fast then q.why="reading play "..n.."/30"
        elseif wanted~=q.plan then q.why=(reason or "pressure eased")..(hold>0 and " | holding shape" or " | assessing")
        else q.why=reason or (q.plan==2 and not tracked and "holding (low tracking)" or "base shape") end
    end
    local choice=base==2 and 2 or (q.plan or 0)
    if base==1 and q.plan==0 then choice=1 end
    local why=base==2 and "chasing score" or q.why
    if H.preview then choice=2 why="manual preview" end
    local p=H.plans[team]
    local plabel=choice==1 and "protect" or (p and p[choice==2 and 2 or 1] or "live")
    local tier_tag=""
    if H.mem and H.mem.state and H.mem.state[side-1] then
        local st=H.mem.state[side-1]
        if st.tier==2 then tier_tag=" [ELITE]" elseif st.tier==1 then tier_tag=" [CONT]" end
    end
    q.label=not H.quick and "native preset control" or ("P"..(choice+1).." "..plabel..tier_tag.." | "..why)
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
        if MH.tie then gap=(side==1 and MH.tie.agg_diff_home or MH.tie.agg_diff_away) end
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
    vq_cache_maybe_expire(ctx)
    frame_counter=(frame_counter+1)%12
    -- Stagger subtasks across the 12-frame cycle so no single frame absorbs every burst:
    -- 0: stats + snapshot + organic + fluid | 1,4,7,10: R.poll | 2,5,8,11: pollShot
    -- 3: drive + applyPlayRows | 6: readSpirit117
    if frame_counter%3==1 then
        H.receiver.poll(ctx)
        return
    end
    if frame_counter%3==2 then
        if H.flow and H.flow.checkShots and H.live then H.pollShot(ctx) end
        return
    end
    if frame_counter==6 then
        if H.live then H.readSpirit117(H.live) end
        return
    end
    if frame_counter==3 then
        local pd=H.pending_drive
        if not pd or not H.live then return end
        local s=H.snapshot()
        if not s or not H.same(pd.s,s) or not H.same(H.live,s) then H.pending_drive=nil return end
        if ctx._fox_fseq then ctx._fhe_heavy_fseq=ctx._fox_fseq end
        s.clockMinute,s.clockSecond=pd.min,pd.sec
        H.live=s
        local h=H.drive(s,"h",home_id,pd.hl,H.tactic(s,"h",home_quick_preset))
        local a=H.drive(s,"a",away_id,pd.al,H.tactic(s,"a",away_quick_preset))
        H.applyPlayRows(H.flow)
        H.note=H.panel("Home  "..h.."\nAway  "..a.."\n"..pd.tele.." | Pass "..H.pass..(H.receiver.label and " "..H.receiver.label or "")
            ..(H.shots and " | Shot "..H.shots.current or ""))
        H.pending_drive=nil
        return
    end
    if frame_counter~=0 then return end
    if ctx._fox_fseq then ctx._fhe_heavy_fseq=ctx._fox_fseq end
    if not ctx.home_team or not ctx.away_team then
        H.pending_drive=nil
        H.release35() if in_active_match then clear_match_session_state() end
        return
    end
    if not in_active_match or ctx.home_team~=home_id or ctx.away_team~=away_id then
        M.set_teams(ctx,ctx.home_team,ctx.away_team)
    end
    if H.edit_mode=="paired" and (not H.plans[home_id] or not H.plans[away_id]) then H.pending_drive=nil H.applyPlayRows(nil) H.release35() H.note="Unmapped teams" return end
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
        H.pending_drive=nil
        H.applyPlayRows(nil)
        H.release35() H.live=nil H.last=nil H.flow=nil H.note="Waiting for match clock"
        if st and st.period==5 then H.note="Shootout | native control" end
        return
    end
    s=s or H.snapshot()
    if not s then
        H.pending_drive=nil
        H.release35() H.note="Waiting for verified FL27 buffers" H.last=nil H.live=nil
        H.flow=nil H.applyPlayRows(nil)
        return
    end
    if not H.same(H.last,s) then
        H.pending_drive=nil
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
    if not H.spirit117 then H.readSpirit117(s) end
    if match_state_dirty or match_time~=last_update_min or match_period~=last_update_period then
        last_update_min,last_update_period=match_time,match_period
        match_state_dirty=false
        update_organic_engine()
    end
    local hl,al,tele,hold_slot=H.fluid(s,home_mentality,away_mentality)
    if not hl then
        H.pending_drive=nil
        H.applyPlayRows(nil)
        if H.radar and (H.radar.period~=match_period or H.radar.hs~=home_score or H.radar.as~=away_score) then
            logf("[TAC113] radar reset (period %d->%d score %d-%d->%d-%d)",
                H.radar.period or -1,match_period or -1,H.radar.hs or 0,H.radar.as or 0,home_score or 0,away_score or 0)
            H.radar=nil
        end
        if H.radar and not H.flow then H.radar.last=nil end
        if not hold_slot then H.release35() end
        H.note=H.panel(tele.." | last reading") return
    end
    H.pending_drive={s=s,hl=hl,al=al,tele=tele,min=st.clock_minutes,sec=st.clock_seconds}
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
    local short_mode = (not H.ready) and "OFF" or (not engine_enabled) and "STANDBY" or (H.preview and "P3 TEST" or "AUTO")
    return string.format("FreeHeartEngine  [%s]   %d'  %d-%d  (OVR %d / %d)  |  %s\n[4] Dyn  [5] P3  [6] Presets:%s  [8] Ment:%s  [0] Duel:%s  [9] Hide",
        short_mode,match_time,home_score,away_score,home_ovr or 0,away_ovr or 0,difficulty or "?",
        H.quick and "ON" or "OFF",H.levels and "ON" or "OFF",duel_neutralizer_enabled and "ON" or "OFF")
end
if jit and jit.off then
    for _, _fn in ipairs({
        vq_cache_clear, vq_cache_maybe_expire, is_valid_mem,
        H.int, H.header, H.ref, H.playerRows123, H.player123, H.owners, H.slot,
        H.snapshot, H.same, H.roles, H.live_roles, H.mapped, H.put, H.publish35,
        H.applyPlayRows, H.readSpirit117, H.drive, H.pressure, H.observe, H.tactic,
        H.readBall, H.pollShot, H.fluid, update_organic_engine, poll_match_stats,
    }) do
        if type(_fn) == "function" then pcall(jit.off, _fn, true) end
    end
end
return M
