-- Movement Project | Fox camera and command branches v2.2
-- Keep original module filename for compatibility with sider.ini.
-- No formatting hooks or keyboard shortcuts.
local M = { version = "2.2" }

local memory = _G.memory or memory
local ffi = _G.ffi or ffi
local pcall = _G.pcall or pcall or function(fn, ...)
    local ok, res = true, fn(...)
    return ok, res
end

local is_active = false
local base_addr = nil
local detected_env = "steam"
local detected_name = "Detecting..."
local node_rate_unlocked = false
local command_count = 0
local function get_base()
    if base_addr then return base_addr end
    if memory and memory.base_address then
        base_addr = memory.base_address
        return base_addr
    end
    local info = memory and memory.get_process_info and memory.get_process_info()
    if info and info.modules and #info.modules > 0 then
        base_addr = info.modules[1].start
        return base_addr
    end
    base_addr = 0x140000000
    return base_addr
end

local function numeric_address(v)
    if not v then return nil end
    if type(v) == "number" then return v end
    if ffi ~= nil then
        local ok, n = pcall(function() return tonumber(ffi.cast("uint64_t", v)) end)
        if ok and type(n) == "number" then return n end
    end
    local ok2, n2 = pcall(tonumber, v)
    if ok2 and type(n2) == "number" then return n2 end
    return nil
end

local function safe_hex(v)
    if not v then return "N/A" end
    if type(v) == "string" then return v end
    if memory and memory.hex then
        local ok, s = pcall(memory.hex, v)
        if ok and s then return tostring(s) end
    end
    local n = numeric_address(v)
    if type(n) == "number" then
        return string.format("0x%X", n)
    end
    local s = tostring(v):gsub("[uU][lL][lL]", "")
    if s:match("^0[xX]") then return s end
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
        log("[FOX-PRECISION] " .. res)
    else
        local parts = { "[FOX-PRECISION]" }
        for i = 1, #safe_args do parts[#parts + 1] = tostring(safe_args[i]) end
        log(table.concat(parts, " | "))
    end
end

-- ==============================================================================
-- 1. EXECUTABLE AUTO-DETECTION (STEAM 1.07.02 vs FL2026/FL2027/CPY)
-- ==============================================================================
local function detect_environment(base)
    local exe_hint = ""
    if sider and sider.exe_name then
        exe_hint = string.lower(sider.exe_name)
    else
        local info = memory.get_process_info and memory.get_process_info()
        if info and info.name then
            exe_hint = string.lower(info.name)
        elseif info and info.modules and #info.modules > 0 and info.modules[1].name then
            exe_hint = string.lower(info.modules[1].name)
        end
    end

    -- Probe known distinctive instruction bytes at Tactical Depth RVA & 34-Row table
    local st_depth = memory.read(base + 0x5FAA23, 5)
    local fl_depth = memory.read(base + 0x5FA5E3, 5)
    local st_tbl   = memory.read(base + 0x264AB10, 4)
    local fl_tbl   = memory.read(base + 0x2645A40, 4)

    if st_depth == "\xE8\xB8\x5C\x46\x00" or st_tbl == "\x01\x00\x00\x00" then
        return "steam", "Steam PES 2021 (PES2021.exe)"
    elseif fl_depth == "\xE8\x58\x5D\x46\x00" or fl_tbl == "\x01\x00\x00\x00" then
        return "fl26", "Football Life 2026 / 2027 (FL_2027.exe)"
    elseif string.find(exe_hint, "pes2021") then
        return "steam", "Steam PES 2021 (PES2021.exe)"
    elseif string.find(exe_hint, "fl_20") or string.find(exe_hint, "start") then
        return "fl26", "Football Life 2026 / 2027 (FL_2027.exe)"
    else
        return "steam", "Steam PES 2021 (Default Fallback)"
    end
end

-- ==============================================================================
-- 2. NATIVE THROTTLE BYPASS BRANCHES (WIDE CAM + MATCH COMMAND POLLING)
-- ==============================================================================
local UNTHROTTLE_BRANCHES = {
    steam = {
        wide_cam = { rva = 0x11A4FDD, orig = "\x74\x12", mod = "\xEB\x12", desc = "Steam Wide Cam 60Hz Lock" },
        cmd_buff = { rva = 0x11A5012, orig = "\x75\x04", mod = "\xEB\x04", desc = "Steam Match Command Buffer Unthrottle" },
        cmd_poll = { rva = 0x11A50AE, orig = "\x75\x04", mod = "\xEB\x04", desc = "Steam Match Command 60Hz Force Poll" },
    },
    fl26 = {
        wide_cam = { rva = 0x11A50C0, orig = "\x75\x04", mod = "\xEB\x04", desc = "FL Wide Cam 60Hz Lock" },
        cmd_buff = { rva = 0x11A515B, orig = "\x75\x04", mod = "\xEB\x04", desc = "FL Match Command Buffer Unthrottle" },
        cmd_poll = { rva = 0x11A51F4, orig = "\x75\x04", mod = "\xEB\x04", desc = "FL Match Command 60Hz Force Poll" },
    },
}
local function patch_branch_with_fallback(base, hook, sig_orig, sig_mod, sig_offset)
    local addr = base + hook.rva
    local cur = memory.read(addr, #hook.orig)
    if cur == hook.orig then
        memory.write(addr, hook.mod)
        return true, addr, "applied"
    elseif cur == hook.mod then
        return true, addr, "already"
    end
    if sig_orig and memory.search then
        local found = memory.search(sig_orig, base + 0x1190000, base + 0x11C0000)
        if found then
            local b_addr = found + (sig_offset or 0)
            memory.write(b_addr, hook.mod)
            return true, b_addr, "applied_aob"
        end
        found = sig_mod and memory.search(sig_mod, base + 0x1190000, base + 0x11C0000)
        if found then
            return true, found + (sig_offset or 0), "already"
        end
    end
    return false, addr, "skipped"
end

local function apply_wide_camera_unlock()
    local base = get_base()
    local branches = UNTHROTTLE_BRANCHES[detected_env]
    if not branches or not branches.wide_cam then return end

    local ok, addr, state = patch_branch_with_fallback(
        base, branches.wide_cam,
        "\x84\xC0\x74\x12\x44\x88\x75\x90",
        "\x84\xC0\xEB\x12\x44\x88\x75\x90", 2
    )
    node_rate_unlocked = ok
    if state == "applied" or state == "applied_aob" then
        logf("Wide Camera 60Hz Node Lock APPLIED at %s (Bypassed 30Hz throttle)", safe_hex(addr))
    elseif state == "already" then
        logf("Wide Camera 60Hz Node Lock already ACTIVE at %s", safe_hex(addr))
    else
        logf("Wide Camera branch unavailable")
    end
end

local function apply_command_unthrottle()
    local base = get_base()
    local branches = UNTHROTTLE_BRANCHES[detected_env]
    if not branches then return end

    local count = 0

    -- 1. Match Command Buffer Unthrottle (Bypasses LowLoadMode command buffering delays)
    if branches.cmd_buff then
        local ok, addr, state = patch_branch_with_fallback(
            base, branches.cmd_buff,
            "\x84\xC0\x75\x04\x32\xC9\xEB\x13\x44\x88\x75\x98",
            "\x84\xC0\xEB\x04\x32\xC9\xEB\x13\x44\x88\x75\x98", 2
        )
        if ok then
            count = count + 1
            logf("Match Command Buffering Unthrottle %s at %s", (state == "already") and "already ACTIVE" or "APPLIED", safe_hex(addr))
        end
    end

    -- 2. Force Set Match Command Hz Direct Poll (Bypasses 30Hz polling frequency drops)
    if branches.cmd_poll then
        local ok, addr, state = patch_branch_with_fallback(
            base, branches.cmd_poll,
            "\x84\xC0\x75\x04\x32\xC9\xEB\x13\x44\x88\x75\xB0",
            "\x84\xC0\xEB\x04\x32\xC9\xEB\x13\x44\x88\x75\xB0", 2
        )
        if ok then
            count = count + 1
            logf("Match Command 60Hz Direct Poll %s at %s", (state == "already") and "already ACTIVE" or "APPLIED", safe_hex(addr))
        end
    end

    command_count = count
    is_active = true
    logf("Command Polling & Buffering Unthrottle status (%d/2 branches active)", count)
end

function M.overlay_on(ctx)
    return string.format("Fox 2.2 | Camera %s | Command branches %d/2 | Native number formatting",
        node_rate_unlocked and "active" or "unavailable", command_count)
end
function M.init(ctx)
    local base=get_base()
    detected_env,detected_name=detect_environment(base)
    apply_wide_camera_unlock()
    apply_command_unthrottle()
    ctx.register("overlay_on",M.overlay_on)
    logf("Fox 2.2 | %s | Original number formatting", detected_name)
end
return M
