-- Movement Project 2.0 | Independent submodule: Fox_GKLab.lua
-- Extracted from: Fox_FreeHeart.lua :: Fox_GKLab (do NOT enable alongside its parent consolidated Fox_* module)
-- Fox_GKLab.lua — Match 111 Stat-Based Goalkeeper Hooks (FL_2027.exe)
-- Original x86-64 caves assembled & Unicorn-verified. Zero downloaded code.
-- Uses normalized gk110 ratings published by Fox_FreeHeartBundle (ctx.fox_gk111_stats):
--   aware, catch, clear, ref, reach in [-1, +1] (75 -> 0.0).
-- Hotkey [B]: toggle ON / STOCK rollback.
local M = { version = "1.0.0-111" }
local ffi = _G.ffi or ffi
local has_real_pcall = pcall ~= nil or _G.pcall ~= nil
local safe_pcall = pcall or _G.pcall or function(f, ...) return true, f(...) end
local memory = _G.memory or memory

local function ensure_ffi()
    if not ffi and type(require) == "function" then
        local ok, lib = safe_pcall(require, "ffi")
        if ok and lib then ffi = lib end
    end
    if not ffi then return false end
    local need = true
    if has_real_pcall and ffi.C then
        local ok, va = safe_pcall(function() return ffi.C.VirtualAlloc end)
        if ok and va ~= nil then need = false end
    end
    if need then
        safe_pcall(function()
            ffi.cdef[[void* VirtualAlloc(void* lpAddress, size_t dwSize, uint32_t flAllocationType, uint32_t flProtect);]]
        end)
    end
    return ffi.C ~= nil
end

local function to_num(v)
    if type(v) == "number" then return v end
    if type(v) == "cdata" and ffi and ffi.cast then
        local ok, n = safe_pcall(function() return tonumber(ffi.cast("uint64_t", v)) end)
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
        local ok, info = safe_pcall(memory.get_process_info)
        if ok and info and info.base then
            local b = to_num(info.base)
            if b and b > 0x10000 then return b end
        end
        local first = ok and info and info.modules and info.modules[1]
        if first and first.start then
            local b = to_num(first.start)
            if b and b > 0x10000 then return b end
        end
    end
    return 0x140000000
end

local function clamp(x, lo, hi) if x < lo then return lo elseif x > hi then return hi else return x end end
local function valid(p) return p and p > 0x10000 and p < 0x7fffffffffff end
local function u32_b(v) return memory.pack("u32", v) end
local function f32_b(v) return memory.pack("f", v) end
local function u64_b(v) return memory.pack("u64", v) end
local function r_u32(a) local b = memory.read(a, 4); if not b or #b ~= 4 then return 0 end return memory.unpack("u32", b) or 0 end
local function r_f32(a) local b = memory.read(a, 4); if not b or #b ~= 4 then return 1.0 end return memory.unpack("f", b) or 1.0 end

-- Exact FL_2027.exe verified sites (zero overlaps with registry109)
local SITES = {
    { name = "react_main", rva = 0x586fd0,  cave = 0x000, orig = "\xf3\x0f\x5c\xf8\xf3\x41\x0f\x59\xfa\xf3\x41\x0f\x5e\xfb\xf3\x0f\x58\xf8" },
    { name = "react_min1", rva = 0x587003,  cave = 0x080, orig = "\xf3\x0f\x58\xf6\x48\x8b\x8c\x24\x50\x01\x00\x00\xf3\x41\x0f\x5e\xf1\xf3\x0f\x59\xc6" },
    { name = "react_min2", rva = 0x587035,  cave = 0x100, orig = "\xf3\x0f\x58\xf6\xf3\x41\x0f\x5e\xf1\xf3\x0f\x59\xc6\xf3\x41\x0f\x58\xc0" },
    { name = "pk1",        rva = 0x2114f62, cave = 0x180, orig = "\xf3\x0f\x59\x05\x0e\x36\x48\x00\x0f\x2f\xf0\x0f\x86\x34\xfe\xff\xff" },
    { name = "pk2",        rva = 0x2115026, cave = 0x200, orig = "\xf3\x0f\x59\x05\xfa\xd1\x47\x00\x0f\x2f\xf0\x0f\x86\x9c\x00\x00\x00" },
    { name = "keepout",    rva = 0x2115697, cave = 0x280, orig = "\x48\x8b\x0d\x2a\xe7\x5d\x01\x41\x8b\xd6\xe8\x8a\x33\x93\xfe" },
    { name = "jump",       rva = 0x75c2d5,  cave = 0x340, orig = "\x49\x8d\x8f\x98\x04\x00\x00\x44\x0f\xb7\xc5\x0f\x28\xce\xe8\x48\x75\x75\x01" },
}

local GK_CODE = "\xf3\x0f\x5c\xf8\xf3\x41\x0f\x59\xfa\xf3\x41\x0f\x5e\xfb\xf3\x0f\x58\xf8\x83\x3d\xe7\x03\x00\x00\x00\x74\x2c\x50\x48\x83\xfe\x0b"
    .. "\x73\x10\xf3\x0f\x59\x3d\xde\x03\x00\x00\xff\x05\x08\x04\x00\x00\xeb\x14\x48\x83\xfe\x16\x73\x0e\xf3\x0f\x59\x3d\xcc\x03\x00\x00"
    .. "\xff\x05\xf2\x03\x00\x00\x58\xff\x25\x03\x04\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00"
    .. "\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00"
    .. "\xf3\x0f\x58\xf6\x48\x8b\x8c\x24\x50\x01\x00\x00\xf3\x41\x0f\x5e\xf1\x83\x3d\x68\x03\x00\x00\x00\x74\x2a\x48\x83\xfe\x0b\x73\x10"
    .. "\xf3\x0f\x59\x35\x60\x03\x00\x00\xff\x05\x8e\x03\x00\x00\xeb\x14\x48\x83\xfe\x16\x73\x0e\xf3\x0f\x59\x35\x4e\x03\x00\x00\xff\x05"
    .. "\x78\x03\x00\x00\xf3\x0f\x59\xc6\xff\x25\x8a\x03\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00"
    .. "\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00"
    .. "\xf3\x0f\x58\xf6\xf3\x41\x0f\x5e\xf1\x83\x3d\xf0\x02\x00\x00\x00\x74\x2a\x48\x83\xfe\x0b\x73\x10\xf3\x0f\x59\x35\xe8\x02\x00\x00"
    .. "\xff\x05\x16\x03\x00\x00\xeb\x14\x48\x83\xfe\x16\x73\x0e\xf3\x0f\x59\x35\xd6\x02\x00\x00\xff\x05\x00\x03\x00\x00\xf3\x0f\x59\xc6"
    .. "\xf3\x41\x0f\x58\xc0\xff\x25\x15\x03\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00"
    .. "\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00"
    .. "\xf3\x0f\x59\x05\xa8\x02\x00\x00\x83\x3d\x71\x02\x00\x00\x00\x74\x2e\x50\x41\x8b\x46\x04\x83\xf8\x0b\x73\x10\xf3\x0f\x59\x05\x6d"
    .. "\x02\x00\x00\xff\x05\x97\x02\x00\x00\xeb\x13\x83\xf8\x16\x73\x0e\xf3\x0f\x59\x05\x5c\x02\x00\x00\xff\x05\x82\x02\x00\x00\x58\x0f"
    .. "\x2f\xf0\x76\x06\xff\x25\x9e\x02\x00\x00\xff\x25\xa0\x02\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00"
    .. "\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00"
    .. "\xf3\x0f\x59\x05\x2c\x02\x00\x00\x83\x3d\xf1\x01\x00\x00\x00\x74\x2e\x50\x41\x8b\x46\x04\x83\xf8\x0b\x73\x10\xf3\x0f\x59\x05\xed"
    .. "\x01\x00\x00\xff\x05\x17\x02\x00\x00\xeb\x13\x83\xf8\x16\x73\x0e\xf3\x0f\x59\x05\xdc\x01\x00\x00\xff\x05\x02\x02\x00\x00\x58\x0f"
    .. "\x2f\xf0\x76\x06\xff\x25\x2e\x02\x00\x00\xff\x25\x30\x02\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00"
    .. "\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00"
    .. "\x48\x8b\x0d\x09\x02\x00\x00\x48\x8b\x09\x48\x85\xc9\x74\x71\x44\x89\xf2\x48\x83\xec\x20\xff\x15\xec\x01\x00\x00\x48\x83\xc4\x20"
    .. "\x83\x3d\x59\x01\x00\x00\x00\x74\x57\x41\x83\xfe\x02\x73\x51\x48\x3d\x00\x00\x01\x00\x72\x49\x51\x48\x89\xc1\x48\xc1\xe9\x2f\x48"
    .. "\x85\xc9\x59\x75\x3b\x48\x8d\x0d\x54\x01\x00\x00\x80\xb8\xde\xb6\x00\x00\x00\x74\x11\x48\x8d\x15\x3c\x01\x00\x00\x42\x8b\x14\xb2"
    .. "\x42\x89\x14\xb1\xeb\x1a\x42\x8b\x14\xb1\x85\xd2\x74\x12\xff\xca\x42\x89\x14\xb1\xff\x05\x4a\x01\x00\x00\xff\x25\xa0\x01\x00\x00"
    .. "\xff\x25\x92\x01\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00"
    .. "\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00"
    .. "\x49\x8d\x8f\x98\x04\x00\x00\x44\x0f\xb7\xc5\x0f\x28\xce\x83\x3d\xab\x00\x00\x00\x00\x74\x4c\x41\x80\x7e\x41\x00\x75\x45\x50\x41"
    .. "\x0f\xb6\x87\x58\x24\x00\x00\x85\xc0\x74\x07\x83\xf8\x0b\x74\x1b\xeb\x30\x0f\x2f\x0d\xaf\x00\x00\x00\x76\x27\xf3\x0f\x10\x0d\xa5"
    .. "\x00\x00\x00\xff\x05\xbf\x00\x00\x00\xeb\x17\x0f\x2f\x0d\x9a\x00\x00\x00\x76\x0e\xf3\x0f\x10\x0d\x90\x00\x00\x00\xff\x05\xa6\x00"
    .. "\x00\x00\x58\xff\x15\xff\x00\x00\x00\xff\x25\x01\x01\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00"
    .. "\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00"
    .. "\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00"
local GK_DATA = "\x01\x00\x00\x00\x00\x00\x00\x00\x00\x00\x80\x3f\x00\x00\x80\x3f\x00\x00\x80\x3f\x00\x00\x80\x3f\x48\x00\x00\x00\x48\x00\x00\x00"
    .. "\x00\x00\x00\x00\x00\x00\x00\x00\xec\x51\x38\x3e\xec\x51\x38\x3e\xcd\xcc\x4c\x3e\x00\x00\x80\x3e\x00\x00\x00\x00\x00\x00\x00\x00"
    .. "\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00"
    .. "\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00"
    .. "\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00"
    .. "\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00"

-- Data offsets relative to data_addr = page + 0x400
local D_EN, D_REACT_H, D_REACT_A, D_PK_H, D_PK_A = 0x00, 0x08, 0x0C, 0x10, 0x14
local D_KO_MAX_H, D_KO_MAX_A, D_KO_REM_H, D_KO_REM_A = 0x18, 0x1C, 0x20, 0x24
local D_JCAP_H, D_JCAP_A = 0x28, 0x2C
local D_REACT_HITS, D_MINWAIT_HITS, D_PK_HITS, D_KO_HITS, D_JCAPS = 0x38, 0x3C, 0x40, 0x44, 0x48
local D_RET_RM = 0x50

local enabled = 1
local base = get_base()
local page, data_addr = nil, nil
local installed_sites = {}
local last_sig = { [0] = "", [1] = "" }
local last_profile = {}
local gk_ctx = nil

local function compute_profile(g)
    if type(g) ~= "table" then
        return 1.0, 1.0, 72, 0.18
    end
    local ref = clamp(tonumber(g.ref) or 0, -1, 1)
    local aware = clamp(tonumber(g.aware) or 0, -1, 1)
    local reach = clamp(tonumber(g.reach) or 0, -1, 1)
    local react_m = clamp(1.00 - 0.30 * ref - 0.15 * aware, 0.52, 1.38)
    local pk_m = clamp(1.00 - 0.32 * ref - 0.14 * aware, 0.50, 1.38)
    local ko_t = math.floor(clamp(72 + 42 * aware + 30 * reach, 24, 150) + 0.5)
    local jcap = clamp(0.18 + 0.08 * reach, 0.10, 0.28)
    return react_m, pk_m, ko_t, jcap
end

local function push_side(side, g)
    if not data_addr then return end
    -- The source table can change in place. Only reuse exact numeric inputs.
    local prior = last_profile[side]
    local numeric = type(g) == "table" and type(g.ref) == "number"
        and type(g.aware) == "number" and type(g.reach) == "number"
    if numeric and prior and prior.ref == g.ref and prior.aware == g.aware and prior.reach == g.reach then return end
    local react_m, pk_m, ko_t, jcap = compute_profile(g)
    local sig = string.format("%.3f|%.3f|%d|%.3f", react_m, pk_m, ko_t, jcap)
    last_profile[side] = numeric and {ref=g.ref, aware=g.aware, reach=g.reach} or nil
    if last_sig[side] == sig then return end
    last_sig[side] = sig
    if side == 0 then
        memory.write(data_addr + D_REACT_H, f32_b(react_m))
        memory.write(data_addr + D_PK_H, f32_b(pk_m))
        memory.write(data_addr + D_KO_MAX_H, u32_b(ko_t))
        memory.write(data_addr + D_JCAP_H, f32_b(jcap))
    else
        memory.write(data_addr + D_REACT_A, f32_b(react_m))
        memory.write(data_addr + D_PK_A, f32_b(pk_m))
        memory.write(data_addr + D_KO_MAX_A, u32_b(ko_t))
        memory.write(data_addr + D_JCAP_A, f32_b(jcap))
    end
end

local function reset_state()
    if not data_addr then return end
    memory.write(data_addr + D_KO_REM_H, string.rep("\0", 8))
    memory.write(data_addr + D_REACT_HITS, string.rep("\0", 20))
    last_sig[0], last_sig[1] = "", ""
    last_profile = {}
end

local function rollback_all()
    for i = #installed_sites, 1, -1 do
        local s = installed_sites[i]
        safe_pcall(memory.write, base + s.rva, s.orig)
    end
    installed_sites = {}
    data_addr, page = nil, nil
    if gk_ctx then gk_ctx.fox_gk111_data = nil end
end

local function sync_stats(ctx)
    if not data_addr then return end
    local st = ctx and ctx.fox_gk111_stats
    if st then
        push_side(0, st[0])
        push_side(1, st[1])
    end
end

function M.display_frame(ctx)
    sync_stats(ctx)
end

function M.overlay_on(ctx)
    if not data_addr then return "GK Stat Lab  [INACTIVE]" end
    sync_stats(ctx)
    return string.format(
        "GK Stat Lab  [%s]  [B] Toggle | H:%.2fx A:%.2fx | react:%d min:%d pk:%d ko:%d jcap:%d",
        enabled == 1 and "ON" or "STOCK",
        r_f32(data_addr + D_REACT_H), r_f32(data_addr + D_REACT_A),
        r_u32(data_addr + D_REACT_HITS), r_u32(data_addr + D_MINWAIT_HITS),
        r_u32(data_addr + D_PK_HITS), r_u32(data_addr + D_KO_HITS),
        r_u32(data_addr + D_JCAPS))
end

function M.key_down(ctx, k)
    if not data_addr or k ~= 0x42 then return end -- [B]
    enabled = (enabled == 1) and 0 or 1
    memory.write(data_addr + D_EN, u32_b(enabled))
    log("[GKLab] mode -> " .. (enabled == 1 and "ON" or "STOCK"))
    return true
end

function M.after_set_conditions(ctx)
    reset_state()
    sync_stats(ctx)
end

function M.set_teams(ctx)
    reset_state()
end

function M.init(ctx)
    gk_ctx = ctx
    if not ensure_ffi() then log("[GKLab] ffi unavailable") return end
    for _, s in ipairs(SITES) do
        local ok, cur = safe_pcall(memory.read, base + s.rva, #s.orig)
        if not ok or cur ~= s.orig then
            log(string.format("[GKLab] signature mismatch at %s (+0x%X), skipped", s.name, s.rva))
            return
        end
    end
    local p = to_num(ffi.C.VirtualAlloc(nil, 4096, 0x3000, 0x40))
    if not valid(p) then log("[GKLab] VirtualAlloc failed") return end

    local ptrs = u64_b(base + 0x586fe2)
        .. u64_b(base + 0x587018)
        .. u64_b(base + 0x587047)
        .. u64_b(base + 0x2114f73)
        .. u64_b(base + 0x2114da7)
        .. u64_b(base + 0x2115037)
        .. u64_b(base + 0x21150d3)
        .. u64_b(base + 0xa48a30)
        .. u64_b(base + 0x36f3dc8)
        .. u64_b(base + 0x21156a6)
        .. u64_b(base + 0x21156c2)
        .. u64_b(base + 0x1eb3830)
        .. u64_b(base + 0x75c2e8)
    assert(#ptrs == 13 * 8)
    local d = GK_DATA:sub(1, D_RET_RM) .. ptrs .. GK_DATA:sub(D_RET_RM + #ptrs + 1)
    assert(#GK_CODE == 0x400 and #d == 0xC0)
    local blob = GK_CODE .. d
    memory.write(p, blob)
    if memory.read(p, #blob) ~= blob then
        log("[GKLab] cave write verify failed")
        return
    end

    for _, s in ipairs(SITES) do
        local jmp = "\xff\x25\x00\x00\x00\x00" .. u64_b(p + s.cave) .. string.rep("\x90", #s.orig - 14)
        assert(#jmp == #s.orig)
        memory.write(base + s.rva, jmp)
        if memory.read(base + s.rva, #jmp) ~= jmp then
            rollback_all()
            log("[GKLab] hook verify failed at " .. s.name .. ", rolled back")
            return
        end
        installed_sites[#installed_sites + 1] = s
    end

    page, data_addr = p, p + 0x400
    ctx.fox_gk111_data = data_addr
    sync_stats(ctx)
    ctx.register("display_frame", M.display_frame)
    ctx.register("key_down", M.key_down)
    ctx.register("overlay_on", M.overlay_on)
    ctx.register("after_set_conditions", M.after_set_conditions)
    ctx.register("set_teams", M.set_teams)
    log(string.format("[GKLab] 1.0.0-111 ACTIVE (7/7 stat hooks, cave=0x%x) | [B] Toggle", p))
end

return M
