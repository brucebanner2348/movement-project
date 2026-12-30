-- Movement Project 2.0 | Independent submodule: Fox_AgilityCurve.lua
-- Extracted from: Fox_Movement.lua :: Fox_AgilityCurve (do NOT enable alongside its parent consolidated Fox_* module)
-- Fox_AgilityCurve.lua v0.1.0 (FL_2027.exe)
-- Improves Konami's stat-to-agility curves with guarded local caves (zero .rdata edits):
--   1. MoveDivisor1 (0x7B4BD1) & MoveDivisor2 (0x81E5E6): 0.95+0.20*x^2 -> 0.86+0.30*x^2 (wider skill gap)
--   2. HeightCurve  (0x6E7BC0, 8 callers): linear 0.175*(1-t) -> convex knee 0.115*(1-t^2) (stats > raw height)
--   3. Stat23Mult   (0x6E7CB9, 5 callers): 0.975+0.025*x^2 -> 0.90+0.14*x^2 (un-flattens 2.5% -> 14% gap)
-- Hotkey: [F9] toggles ON/OFF live (OFF runs exact stock equations). Pure Lua/FFI, zero pcall dependency.

local M = { version = "0.1.0" }
local ffi = _G.ffi or ffi
local memory = _G.memory or memory

local PAGE = "\x9c\x83\x3d\xf8\x01\x00\x00\x01\x75\x18\xff\x05\xf4\x01\x00\x00\xf3\x0f\x59\x35\x08\x02\x00\x00\xf3\x0f\x58\x35\x04\x02\x00\x00\xeb\x10\xf3\x0f\x59\x35\xfe\x01\x00\x00\xf3\x0f\x58\x35\xfa\x01\x00\x00\x9d\xff\x25\x27\x02\x00\x00\x00\x00\x00\x00\x00\x00\x00\x9c\x83\x3d\xb8\x01\x00\x00\x01\x75\x18\xff\x05\xb8\x01\x00\x00\xf3\x0f\x59\x35\xc8\x01\x00\x00\xf3\x0f\x58\x35\xc4\x01\x00\x00\xeb\x10\xf3\x0f\x59\x35\xbe\x01\x00\x00\xf3\x0f\x58\x35\xba\x01\x00\x00\x9d\xff\x25\xef\x01\x00\x00\x00\x00\x00\x00\x00\x00\x00\x48\x83\xec\x10\x0f\x11\x14\x24\xf3\x0f\x5c\x0d\xa0\x01\x00\x00\xf3\x0f\x59\x0d\x9c\x01\x00\x00\x0f\x57\xd2\x0f\x5f\xca\xf3\x0f\x5d\x0d\x92\x01\x00\x00\x83\x3d\x53\x01\x00\x00\x01\x75\x20\xff\x05\x57\x01\x00\x00\xf3\x0f\x59\xc9\xf3\x0f\x10\x05\x77\x01\x00\x00\xf3\x0f\x5c\xc1\xf3\x0f\x59\x05\x6f\x01\x00\x00\xeb\x14\xf3\x0f\x10\x05\x61\x01\x00\x00\xf3\x0f\x5c\xc1\xf3\x0f\x59\x05\x5d\x01\x00\x00\x0f\x10\x14\x24\x48\x83\xc4\x10\xc3\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x9c\xf3\x0f\x59\xf6\x83\x3d\xd4\x00\x00\x00\x01\x75\x18\xff\x05\xdc\x00\x00\x00\xf3\x0f\x59\x35\x08\x01\x00\x00\xf3\x0f\x58\x35\x04\x01\x00\x00\xeb\x10\xf3\x0f\x59\x35\xfe\x00\x00\x00\xf3\x0f\x58\x35\xfa\x00\x00\x00\x9d\xff\x25\x13\x01\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x01\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x9a\x99\x99\x3e\xf6\x28\x5c\x3f\xcd\xcc\x4c\x3e\x33\x33\x73\x3f\x4c\xa6\x6a\x3f\x2c\xf6\xbf\x40\x00\x00\x80\x3f\x1f\x85\xeb\x3d\x33\x33\x33\x3e\x29\x5c\x0f\x3e\x66\x66\x66\x3f\xcd\xcc\xcc\x3c\x9a\x99\x79\x3f\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00"
local SITES = {
    { name = "md1",    rva = 0x7B4BD1, orig = "\xf3\x0f\x59\x35\x9f\x39\xde\x01\xf3\x0f\x58\x35\x43\x65\xdf\x01",    coff = 0x000, ret = 0x7B4BE1, roff = 0x260 },
    { name = "md2",    rva = 0x81E5E6, orig = "\xf3\x0f\x59\x35\x8a\x9f\xd7\x01\xf3\x0f\x58\x35\x2e\xcb\xd8\x01",    coff = 0x040, ret = 0x81E5F6, roff = 0x268 },
    { name = "height", rva = 0x6E7BC0, orig = "\xf3\x0f\x10\x05\xb0\x63\xef\x01\x0f\x2f\xc1\x72\x05\x0f\x57\xc9", coff = 0x080, ret = 0,        roff = 0 },
    { name = "stat23", rva = 0x6E7CB9, orig = "\xf3\x0f\x59\xf6\xf3\x0f\x59\x35\xbf\x35\xee\x01\xf3\x0f\x58\x35\x73\xcd\xef\x01", coff = 0x120, ret = 0x6E7CCD, roff = 0x270 },
}

local base = 0x140000000
local cave = nil
local active = false
local enabled = true
local last_log = 0

local function to_num(v)
    if type(v) == "number" then return v end
    if ffi and v ~= nil then
        return tonumber(ffi.cast("uint64_t", v))
    end
    return tonumber(v)
end

local function r_u32(a)
    local b = memory.read(a, 4)
    if not b or #b ~= 4 then return 0 end
    return memory.unpack("u32", b) or 0
end

local function set_en(v)
    enabled = v
    if cave then memory.write(cave + 0x200, memory.pack("u32", v and 1 or 0)) end
end

function M.key_down(ctx, k)
    if k == 0x78 and active then -- [F9]
        set_en(not enabled)
        if log then log("[AgilityCurve] -> " .. (enabled and "ON (0.86+0.30x^2 | knee H 0.115 | s23 0.90+0.14x^2)" or "OFF (stock)")) end
        return true
    end
end

function M.overlay_on(ctx)
    if not active then return "" end
    local m1, m2, ht, s2 = r_u32(cave + 0x204), r_u32(cave + 0x208), r_u32(cave + 0x20C), r_u32(cave + 0x210)
    local tot = m1 + m2 + ht + s2
    if tot >= last_log + 250 then
        last_log = tot
        if log then log(string.format("[AgilityCurve] %s md1:%d md2:%d h:%d s23:%d", enabled and "ON" or "OFF", m1, m2, ht, s2)) end
    end
    return string.format("Agility Curve  [%s]   [F9] Toggle", enabled and "ON" or "OFF")
end

function M.context_reset(ctx)
    -- Counters stay valid; zero heap pointers cached.
end

function M.init(ctx)
    if not ffi and require then ffi = require("ffi") end
    if not ffi or not memory or not memory.read or not memory.write then
        if log then log("[AgilityCurve] inactive: missing ffi/memory") end
        return
    end
    if memory.base_address then base = to_num(memory.base_address) or base end
    for _, s in ipairs(SITES) do
        if memory.read(base + s.rva, #s.orig) ~= s.orig then
            if log then log("[AgilityCurve] inactive: signature mismatch at " .. s.name) end
            return
        end
    end
    ffi.cdef[[void* VirtualAlloc(void* lpAddress, size_t dwSize, uint32_t flAllocationType, uint32_t flProtect);]]
    local p = to_num(ffi.C.VirtualAlloc(nil, 4096, 0x3000, 0x40))
    if not p or p < 65536 then
        if log then log("[AgilityCurve] inactive: VirtualAlloc failed") end
        return
    end
    local blob = PAGE .. memory.pack("u64", base + 0x7B4BE1) .. memory.pack("u64", base + 0x81E5F6) .. memory.pack("u64", base + 0x6E7CCD)
    memory.write(p, blob)
    if memory.read(p, #blob) ~= blob then
        if log then log("[AgilityCurve] inactive: cave verify failed") end
        return
    end
    local applied = {}
    local ok = true
    for _, s in ipairs(SITES) do
        local jmp = "\xff\x25\x00\x00\x00\x00" .. memory.pack("u64", p + s.coff) .. string.rep("\x90", #s.orig - 14)
        memory.write(base + s.rva, jmp)
        if memory.read(base + s.rva, #jmp) ~= jmp then ok = false; break end
        applied[#applied + 1] = s
    end
    if not ok then
        for i = #applied, 1, -1 do
            local s = applied[i]
            memory.write(base + s.rva, s.orig)
        end
        if log then log("[AgilityCurve] install failed, rolled back") end
        return
    end
    cave = p
    active = true
    if ctx and ctx.register then
        ctx.register("key_down", M.key_down)
        ctx.register("overlay_on", M.overlay_on)
        ctx.register("context_reset", M.context_reset)
    end
    if log then log(string.format("[AgilityCurve] v%s active (cave=0x%X, [F9] toggle)", M.version, cave)) end
end

return M
