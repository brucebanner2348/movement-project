-- Fox_PassGuide.lua | FL27 Option A Prototype (eFootball-style native d2_manual_cursor / d2_manual_pass / d2_target)
-- Read/guard-only patch on 0x20CB491 (75 2A -> EB 2A) + optional Pad 0 Directional Guide flag (CursorMgr+0x68+7).
-- Pairs with LiveCPK eFootball-style FTEX textures under livecpk\root\Asset\model\game2d\.
-- Controls in Sider overlay: [G] Toggle Render Gate (0x20CB491) | [H] Toggle Pad 0 Guide Flag (0xA6E690)

local M = { version = "0.1" }
local memory = _G.memory or memory

local BASE = 0x140000000
local MGR_PTR_RVA = 0x36F3DC8
local GATE_JMP_RVA = 0x20CB492
local GATE_PRE_RVA = 0x20CB48B
local GATE_PRE_SIG = "\xe8\x00\x32\x9a\xfe\x85\xc0" -- call 0xA6E690; test eax, eax (7 bytes)
local GATE_ORIG = "\x75\x2a"                        -- jne +0x2a
local GATE_PATCH = "\xeb\x2a"                       -- jmp +0x2a

local render_gate_unlocked = false
local render_gate_ready = false
local pad0_flag_forced = false
local pad0_orig_val = nil
local last_status = "Initializing..."

local function logf(fmt, ...)
    if log then
        log("[Fox_PassGuide] " .. string.format(fmt, ...))
    end
end

local function r_u64(addr)
    local b = memory.read(addr, 8)
    if not b or #b < 8 then return nil end
    local v = tonumber(memory.unpack("i64", b))
    if not v or v < 0x10000 or v > 0x7FFFFFFFFFFF then return nil end
    return v
end

local function r_i32(addr)
    local b = memory.read(addr, 4)
    if not b or #b < 4 then return nil end
    return memory.unpack("i32", b)
end

local function r_f32(addr)
    local b = memory.read(addr, 4)
    if not b or #b < 4 then return nil end
    return memory.unpack("f", b)
end

local function r_u8(addr)
    local b = memory.read(addr, 1)
    if not b or #b < 1 then return nil end
    return string.byte(b, 1)
end

local function resolve_ref(wrap, body_off)
    local res = r_u64(wrap + 0x10)
    if not res then return nil end
    local body = r_u64(res + 0x10)
    if not body then return nil end
    return body + body_off
end

local function set_render_gate(unlock)
    if not render_gate_ready then return false end
    local target = unlock and GATE_PATCH or GATE_ORIG
    memory.write(BASE + GATE_JMP_RVA, target)
    local ok = (memory.read(BASE + GATE_JMP_RVA, 2) == target)
    if ok then
        render_gate_unlocked = unlock
        last_status = unlock and "Render gate UNLOCKED (0x20CB492)" or "Render gate STOCK (0x20CB492)"
        logf("%s", last_status)
    else
        last_status = "Render gate write failed"
        logf("%s", last_status)
    end
    return ok
end

local function set_pad0_guide_flag(force_on)
    local mgr = r_u64(BASE + MGR_PTR_RVA)
    if not mgr then
        last_status = "MatchManager not live yet"
        return false
    end
    local cm = r_u64(mgr + 0x180)
    if not cm then
        last_status = "CursorManager (+0x180) empty"
        return false
    end
    local flag_addr = cm + 0x68 + 7
    local cur = r_u8(flag_addr)
    if cur == nil then
        last_status = "CursorMgr flag unreadable"
        return false
    end
    if force_on then
        if pad0_orig_val == nil then pad0_orig_val = cur end
        memory.write(flag_addr, "\x01")
        pad0_flag_forced = (r_u8(flag_addr) == 1)
        last_status = pad0_flag_forced and string.format("Pad 0 guide flag FORCED ON (was %d)", pad0_orig_val) or "Pad 0 write failed"
    else
        local restore = (pad0_orig_val ~= nil) and pad0_orig_val or 0
        memory.write(flag_addr, string.char(restore))
        pad0_flag_forced = false
        last_status = string.format("Pad 0 guide flag RESTORED (%d)", restore)
    end
    logf("%s", last_status)
    return true
end

function M.init(ctx)
    if not memory or not memory.read or not memory.write then
        last_status = "Sider memory API unavailable"
        logf("%s", last_status)
        return
    end
    local pre = memory.read(BASE + GATE_PRE_RVA, #GATE_PRE_SIG)
    local jmp = memory.read(BASE + GATE_JMP_RVA, 2)
    if pre == GATE_PRE_SIG and (jmp == GATE_ORIG or jmp == GATE_PATCH) then
        render_gate_ready = true
        set_render_gate(true)
    else
        last_status = "Signature mismatch at 0x20CB48B/92 (wrong build?)"
        logf("%s", last_status)
    end
    if ctx and ctx.register then
        ctx.register("overlay_on", M.overlay_on)
        ctx.register("key_down", M.key_down)
    end
end

function M.key_down(ctx, vkey)
    -- [G] 0x47: Toggle 0x20CB491 render gate
    if vkey == 0x47 then
        set_render_gate(not render_gate_unlocked)
        return true
    end
    -- [H] 0x48: Toggle Pad 0 CursorMgr+0x68+7 directional guide flag
    if vkey == 0x48 then
        set_pad0_guide_flag(not pad0_flag_forced)
        return true
    end
end

function M.overlay_on(ctx)
    local mgr = r_u64(BASE + MGR_PTR_RVA)
    local info = "No active match"
    if mgr then
        local m18 = r_u64(mgr + 0x18)
        local cm = r_u64(mgr + 0x180)
        local ai = resolve_ref(mgr + 0x2950, 8)
        local owner = ai and r_i32(ai + 0x2601C) or nil
        local gate0 = cm and r_u8(cm + 0x68 + 7) or nil
        local gate1 = cm and r_u8(cm + 0x68 + 0x74 + 7) or nil
        local st = r_u64(mgr + 0x270)
        local tg_vis = st and r_u8(st + 0xE7B4 + 0x1C) or nil
        local tg_tx = st and r_f32(st + 0xE7B4 + 0x04) or nil
        local tg_tz = st and r_f32(st + 0xE7B4 + 0x0C) or nil
        if m18 then
            local f4 = r_i32(m18 + 0xF4) or -1
            local a118 = r_f32(m18 + 0x118) or 0.0
            local c_len = r_f32(m18 + 0x14C) or 0.0
            local c_ang = r_f32(m18 + 0x150) or 0.0
            local p_tgt = r_i32(m18 + 0x254) or -1
            local p_ang = r_f32(m18 + 0x258) or 0.0
            local p_vis = r_u8(m18 + 0x25C) or 0
            info = string.format(
                "Owner: %s | Pad0 Gate: %s (Pad1: %s)\n" ..
                "d2_manual_cursor (+14C/+150): len=%.3f ang=%.1f\n" ..
                "d2_manual_pass single (+F4/+118): slot=%d ang=%.1f\n" ..
                "d2_manual_pass per0 (+254/+258/+25C): slot=%d ang=%.1f vis=%d\n" ..
                "d2_training_guide (+E7B4): vis=%s tgt=(%.1f, %.1f)",
                tostring(owner or "?"), tostring(gate0 or "?"), tostring(gate1 or "?"),
                c_len, c_ang, f4, a118, p_tgt, p_ang, p_vis,
                tostring(tg_vis or "?"), tg_tx or 0.0, tg_tz or 0.0
            )
        end
    end
    return string.format(
        "=== Fox_PassGuide v%s (Option A Native eFootball Guide) ===\n" ..
        "Status: %s\n" ..
        "Render Gate [G]: %s | Pad0 Flag [H]: %s\n" ..
        "%s\n" ..
        "LiveCPK: d2_manual_cursor, d2_manual_pass, d2_target (eFootball DXT5)\n" ..
        "Controls: [G] Render Gate | [H] Pad0 Directional Guide Flag\n",
        M.version,
        last_status,
        render_gate_unlocked and "UNLOCKED" or "STOCK",
        pad0_flag_forced and "FORCED ON" or "STOCK",
        info
    )
end

return M
