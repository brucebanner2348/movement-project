-- Movement Project 2.0 | Independent submodule: Fox_FinishingLab.lua
-- Extracted from: Fox_BallPhysics.lua :: Finishing (do NOT enable alongside its parent consolidated Fox_* module)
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


-- Fox Shoot Lab 0.1.0 (FL_2027.exe)
-- Implements:
--   1. Convex Finishing skill-gap curve (t^1.5 via sqrtss) @ 0x815CF5
--   2. Wider driven-low vs rising launch angle envelope (9..40 deg vs 20..35) @ 0x815A47
--   3. Tighter post/crossbar ball-radius safety margins (0.55x) @ 0x8ABCB6 & 0x8ABCEE
-- Key: [Y] toggles ON/OFF live. Exact original-byte verification & rollback.

local M = { version = "0.1.0" }
local ffi = _G.ffi or ffi
local memory = _G.memory or memory
local pcall = pcall or _G.pcall or function(f, ...) return true, f(...) end

local BASE = _fl27_dyn_base()
local PAGE = "\xf3\x0f\x5c\xc8\xf3\x0f\x5e\x0d\x08\x02\x00\x00\x9c\x83\x3d\xec\x01\x00\x00\x01\x75\x23\xff\x05\xe8\x01\x00\x00\x48\x83\xec\x10\xf3\x0f\x11\x04\x24\x0f\x28\xc1\xf3\x0f\x51\xc0\xf3\x0f\x59\xc8\xf3\x0f\x10\x04\x24\x48\x83\xc4\x10\x9d\xf3\x0f\x10\x67\x14\xff\x25\xeb\x01\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\xf3\x0f\x5c\xf0\x9c\x83\x3d\x74\x01\x00\x00\x01\x75\x18\xff\x05\x74\x01\x00\x00\xf3\x0f\x59\x35\x84\x01\x00\x00\xf3\x0f\x58\x35\x80\x01\x00\x00\xeb\x10\xf3\x0f\x59\x35\x6a\x01\x00\x00\xf3\x0f\x58\x35\x66\x01\x00\x00\x9d\x0f\x28\xc6\xff\x25\x78\x01\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\xf3\x0f\x10\x48\x34\x9c\x83\x3d\xf3\x00\x00\x00\x01\x75\x10\xff\x05\xf7\x00\x00\x00\xf3\x0f\x59\x0d\x0f\x01\x00\x00\xeb\x08\xf3\x0f\x59\x0d\x01\x01\x00\x00\x9d\x89\x77\x08\xff\x25\x0f\x01\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\xf3\x0f\x10\x48\x2c\x9c\x83\x3d\x73\x00\x00\x00\x01\x75\x10\xff\x05\x7b\x00\x00\x00\xf3\x0f\x59\x0d\x8f\x00\x00\x00\xeb\x08\xf3\x0f\x59\x0d\x81\x00\x00\x00\x9d\x48\x8b\x9c\x24\xe8\x00\x00\x00\xff\x25\x92\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x01\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x6c\x42\x00\x00\x70\x41\x00\x00\xa0\x41\x00\x00\xc8\x41\x00\x00\x00\x41\xc4\x96\xde\x3d\x0b\xd9\x74\x3d\x06\x5d\x81\x40\x01\x00\x00\x00\x5e\x5a\x81\x40\x01\x00\x00\x00\xc6\xbc\x8a\x40\x01\x00\x00\x00\x03\xbd\x8a\x40\x01\x00\x00\x00"
local ENVS = {
    {
        name = "fl27",
        sites = {
            {name="fin_curve",rva=0x815CF5,orig="\xf3\x0f\x5c\xc8\xf3\x0f\x5e\x0d\xfb\x55\xdb\x01\xf3\x0f\x10\x67\x14",coff=0x0,ret=0x815D06},
            {name="launch_env",rva=0x815A47,orig="\xf3\x0f\x5c\xf0\xf3\x0f\x59\x35\xb9\x63\xd8\x01\xf3\x0f\x58\x35\xc1\x63\xd8\x01\x0f\x28\xc6",coff=0x80,ret=0x815A5E},
            {name="post_margin",rva=0x8ABCB6,orig="\xf3\x0f\x10\x48\x34\xf3\x0f\x59\x0d\x95\xcc\xce\x01\x89\x77\x08",coff=0x100,ret=0x8ABCC6},
            {name="bar_margin",rva=0x8ABCEE,orig="\xf3\x0f\x10\x48\x2c\xf3\x0f\x59\x0d\x5d\xcc\xce\x01\x48\x8b\x9c\x24\xe8\x00\x00\x00",coff=0x180,ret=0x8ABD03},
        }
    },
    {
        name = "steam",
        sites = {
            {name="fin_curve",rva=0x816655,orig="\xf3\x0f\x5c\xc8\xf3\x0f\x5e\x0d\x4b\xdd\xdb\x01\xf3\x0f\x10\x67\x14",coff=0x0,ret=0x816666},
            {name="launch_env",rva=0x8163A7,orig="\xf3\x0f\x5c\xf0\xf3\x0f\x59\x35\x39\xeb\xd8\x01\xf3\x0f\x58\x35\x41\xeb\xd8\x01\x0f\x28\xc6",coff=0x80,ret=0x8163BE},
            {name="post_margin",rva=0x8AC3F6,orig="\xf3\x0f\x10\x48\x34\xf3\x0f\x59\x0d\x35\x56\xcf\x01\x89\x77\x08",coff=0x100,ret=0x8AC406},
            {name="bar_margin",rva=0x8AC42E,orig="\xf3\x0f\x10\x48\x2c\xf3\x0f\x59\x0d\xfd\x55\xcf\x01\x48\x8b\x9c\x24\xe8\x00\x00\x00",coff=0x180,ret=0x8AC443},
        }
    }
}
local SITES = ENVS[1].sites
local active_build = "fl27"

local cave = nil
local enabled = true
local active = false
local last_log = 0

local function to_num(v)
    if type(v) == "number" then return v end
    if ffi and v ~= nil then
        local ok, n = pcall(function() return tonumber(ffi.cast("uint64_t", v)) end)
        if ok and n then return n end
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
    if k == 0x59 and active then -- [Y]
        set_en(not enabled)
        log("[FoxShoot] -> " .. (enabled and "ON (skill-gap + 9-40deg + 0.55x margin)" or "OFF (stock)"))
        return true
    end
end

function M.overlay_on(ctx)
    if not active then return "" end
    local fin, ang, pst, bar = r_u32(cave + 0x204), r_u32(cave + 0x208), r_u32(cave + 0x20C), r_u32(cave + 0x210)
    local tot = fin + ang + pst + bar
    if tot >= last_log + 50 then
        last_log = tot
        log(string.format("[FoxShoot] %s fin:%d ang:%d post:%d bar:%d", enabled and "ON" or "OFF", fin, ang, pst, bar))
    end
    return string.format("Shoot Lab  [%s]   [Y] Toggle", enabled and "ON" or "OFF")
end

function M.context_reset(ctx)
    -- Counters stay valid; no game-heap pointers cached.
end

function M.init(ctx)
    if not ffi and require then
        local ok, lib = pcall(require, "ffi")
        if ok and lib then ffi = lib end
    end
    if not ffi or not memory or not memory.read or not memory.write then
        log("[FoxShoot] inactive: missing ffi/memory")
        return
    end
    local b = memory.base_address and to_num(memory.base_address) or BASE
    BASE = b
    local found = nil
    local order = (ctx and ctx.exe_name and ctx.exe_name:lower():find("pes2021", 1, true))
        and { ENVS[2], ENVS[1] } or { ENVS[1], ENVS[2] }
    for _, env in ipairs(order) do
        local ok_all = true
        for _, s in ipairs(env.sites) do
            if memory.read(BASE + s.rva, #s.orig) ~= s.orig then ok_all = false; break end
        end
        if ok_all then found = env; break end
    end
    if not found then
        log("[FoxShoot] inactive: guard mismatch (FL27/Steam10702)")
        return
    end
    SITES = found.sites
    active_build = found.name
    pcall(ffi.cdef, [[void* VirtualAlloc(void* lpAddress, size_t dwSize, uint32_t flAllocationType, uint32_t flProtect);]])
    local p = to_num(ffi.C.VirtualAlloc(nil, 4096, 0x3000, 0x40))
    if not p or p < 65536 then
        log("[FoxShoot] inactive: VirtualAlloc failed")
        return
    end
    local patched = PAGE:sub(1, #PAGE - 32)
    for _, s in ipairs(SITES) do patched = patched .. memory.pack("u64", BASE + s.ret) end
    memory.write(p, patched)
    if memory.read(p, #patched) ~= patched then
        log("[FoxShoot] inactive: cave verify failed")
        return
    end
    local applied = {}
    local ok = true
    for _, s in ipairs(SITES) do
        local nops = string.rep("\x90", #s.orig - 14)
        local jmp = "\xff\x25\x00\x00\x00\x00" .. memory.pack("u64", p + s.coff) .. nops
        memory.write(BASE + s.rva, jmp)
        if memory.read(BASE + s.rva, #jmp) ~= jmp then
            ok = false
            break
        end
        applied[#applied + 1] = s
    end
    if not ok then
        for i = #applied, 1, -1 do
            local s = applied[i]
            memory.write(BASE + s.rva, s.orig)
        end
        log("[FoxShoot] install failed, rolled back")
        return
    end
    cave = p
    active = true
    ctx.register("key_down", M.key_down)
    ctx.register("overlay_on", M.overlay_on)
    ctx.register("context_reset", M.context_reset)
    log(string.format("[FoxShoot] 0.2.0 active (build=%s cave=0x%X, [Y] toggle)", active_build, cave))
end

return M

