-- Movement Project 2.0 | Independent submodule: Fox_DfLineCap.lua
-- Extracted from: Fox_FreeHeart.lua :: Fox_FreeHeartBundle :: Fox_DfLineCap.lua (do NOT enable alongside its parent consolidated Fox_* module)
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
    return string.format("DF Line Cap  [%s]   [F10] Cap   [F11] Hook/Stock", tag)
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
