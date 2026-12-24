-- Fox_PhysicsLab.lua — Physics Lab (BallPhysics + PassLab + ShootLab + CameraLab)
-- Auto-bundled composite Sider module (dynamic base, Steam-safe signature guards).
-- Generated: 2026-12-24 17:41:13
-- Members: Fox_BallPhysics.lua, Fox_PassLab.lua, Fox_ShootLab.lua, Fox_CameraLab.lua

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
-- SUBMODULE 1: Fox_BallPhysics.lua
-- ================================================================
local function _load_sub_1()
-- Fox Ball Physics 0.1.0 (Dynamic smooth aero + smooth knuckle + dual-regime turf roll)
-- Hotkey [U]: FULL (Aero+Roll) -> AERO only -> OFF (Stock)
-- Dual-build: FL_2027.exe & PES2021.exe Steam 1.07.02. Signature-verified, zero .rdata edits.
local M = { version = "0.1.0" }
local ffi = _G.ffi or ffi
local has_real_pcall = pcall ~= nil or _G.pcall ~= nil
local pcall = pcall or _G.pcall or function(f, ...) return true, f(...) end
local memory = _G.memory or memory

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

local function valid(p) return p and p > 0x10000 and p < 0x7fffffffffff end
local function u32_b(v) return memory.pack("u32", v) end
local function u64_b(v) return memory.pack("u64", v) end
local function r_u32(a) local b = memory.read(a, 4); if not b or #b ~= 4 then return 0 end return memory.unpack("u32", b) or 0 end
local function r_f32(a) local b = memory.read(a, 4); if not b or #b ~= 4 then return 0 end return memory.unpack("f", b) or 0 end

local base = get_base()
local env_builds = {
    { name = "fl27",  aero = 0x874470, roll = 0x877327, roll_ret = 0x877393, spin = 0x349F780 },
    { name = "steam", aero = 0x874D50, roll = 0x877C07, roll_ret = 0x877C73, spin = 0x34AD780 },
}

local AERO_ORIG = "\x4c\x8b\xdc\x49\x89\x5b\x08\x49\x89\x73\x10\x57\x48\x81\xec\xd0\x00\x00\x00"
local ROLL_ORIG = "\x48\x3b\xf0\x74\x67\xf3\x44\x0f\x11\x3e\xf3\x0f\x11\x6e\x04\xf3\x44\x0f\x11\x5e\x08"
local CODE = "\x83\x3d\xf9\x06\x00\x00\x00\x0f\x85\x19\x00\x00\x00\x4c\x8b\xdc\x49\x89\x5b\x08\x49\x89\x73\x10\x57\x48\x81\xec\xd0\x00\x00\x00\xff\x25\xe2\x06\x00\x00\x53\x56\x57\x48\x83\xec\x70\x0f\x11\x34\x24\x0f\x11\x7c\x24\x10\x44\x0f\x11\x44\x24\x20\x44\x0f\x11\x4c\x24\x30\x44\x0f\x11\x54\x24\x40\x44\x0f\x11\x5c\x24\x50\x48\x89\xcf\x4c\x89\xcb\x48\x8b\xb4\x24\xb8\x00\x00\x00\x4c\x8b\x94\x24\xb0\x00\x00\x00\x45\x0f\xb6\xd8\x0f\x28\xf9\xff\x05\xaf\x06\x00\x00\xc7\x07\x00\x00\x00\x00\xc7\x47\x04\x0a\xe8\x1c\xc1\xc7\x47\x08\x00\x00\x00\x00\xf3\x44\x0f\x10\x43\x0c\xf3\x44\x0f\x10\x4b\x10\xf3\x44\x0f\x10\x53\x14\x41\x0f\x28\xf0\xf3\x41\x0f\x59\xf0\x41\x0f\x28\xc1\xf3\x41\x0f\x59\xc1\xf3\x0f\x58\xf0\x41\x0f\x28\xc2\xf3\x41\x0f\x59\xc2\xf3\x0f\x58\xf0\xf3\x0f\x51\xf6\x0f\x2f\x35\x93\x06\x00\x00\x0f\x82\x88\x02\x00\x00\x0f\x28\xc6\xf3\x0f\x59\x05\x86\x06\x00\x00\x0f\x28\xd8\xf3\x0f\x5c\x05\x7f\x06\x00\x00\xf3\x0f\x59\x05\x7b\x06\x00\x00\xf3\x0f\x5f\x05\x4f\x06\x00\x00\xf3\x0f\x5d\x05\x4b\x06\x00\x00\xf3\x0f\x10\x0d\x47\x06\x00\x00\x0f\x28\xd0\xf3\x0f\x59\x15\x40\x06\x00\x00\xf3\x0f\x5c\xca\xf3\x0f\x59\xc8\xf3\x0f\x59\xc8\xf3\x0f\x5c\x1d\x50\x06\x00\x00\xf3\x0f\x59\x1d\x4c\x06\x00\x00\xf3\x0f\x5f\x1d\x10\x06\x00\x00\xf3\x0f\x5d\x1d\x0c\x06\x00\x00\xf3\x0f\x59\x1d\x38\x06\x00\x00\xf3\x0f\x59\x0d\x24\x06\x00\x00\xf3\x0f\x10\x05\x18\x06\x00\x00\xf3\x0f\x5c\xc1\xf3\x0f\x58\xc3\xf3\x0f\x11\x05\xd0\x05\x00\x00\xf3\x0f\x59\x05\x14\x06\x00\x00\xf3\x0f\x59\x06\xf3\x0f\x59\xc6\x0f\x28\xc8\xf3\x41\x0f\x59\xc8\xf3\x0f\x11\x0f\x0f\x28\xd0\xf3\x41\x0f\x59\xd1\xf3\x0f\x58\x15\xc4\x05\x00\x00\xf3\x0f\x11\x57\x04\x0f\x28\xd8\xf3\x41\x0f\x59\xda\xf3\x0f\x11\x5f\x08\x80\x7b\x74\x00\x0f\x84\xd5\x00\x00\x00\xf3\x0f\x58\x7b\x28\xf3\x0f\x11\x7b\x28\xf3\x0f\x59\x3d\xc6\x05\x00\x00\xf3\x0f\x2c\xc7\x85\xc0\x0f\x88\xb7\x00\x00\x00\x66\x0f\x6e\xc0\x0f\x5b\xc0\xf3\x0f\x5c\xf8\xf3\x0f\x10\x05\x6f\x05\x00\x00\x0f\x28\xcf\xf3\x0f\x59\x0d\x68\x05\x00\x00\xf3\x0f\x5c\xc1\xf3\x0f\x59\xc7\xf3\x0f\x59\xc7\x31\xd2\xb9\x06\x00\x00\x00\xf7\xf1\x89\xd1\x8d\x42\x01\x83\xf8\x06\x0f\x82\x02\x00\x00\x00\x31\xc0\x8d\x0c\x49\x8d\x04\x40\x48\x8b\x15\x02\x05\x00\x00\xf3\x44\x0f\x10\x1a\xf3\x0f\x10\x5c\x8b\x2c\xf3\x0f\x10\x4c\x83\x2c\xf3\x0f\x5c\xcb\xf3\x0f\x59\xc8\xf3\x0f\x58\xd9\xf3\x41\x0f\x59\xdb\xf3\x0f\x10\x64\x8b\x30\xf3\x0f\x10\x4c\x83\x30\xf3\x0f\x5c\xcc\xf3\x0f\x59\xc8\xf3\x0f\x58\xe1\xf3\x41\x0f\x59\xe3\xf3\x0f\x10\x6c\x8b\x34\xf3\x0f\x10\x4c\x83\x34\xf3\x0f\x5c\xcd\xf3\x0f\x59\xc8\xf3\x0f\x58\xe9\xf3\x41\x0f\x59\xeb\xff\x05\xac\x04\x00\x00\xe9\x11\x00\x00\x00\xf3\x41\x0f\x10\x1a\xf3\x41\x0f\x10\x62\x04\xf3\x41\x0f\x10\x6a\x08\x45\x84\xdb\x0f\x85\x10\x00\x00\x00\x0f\x28\xfe\xf3\x0f\x5d\x3d\xe2\x04\x00\x00\xe9\x38\x00\x00\x00\xf3\x0f\x10\x86\x40\x02\x00\x00\xf3\x0f\x5e\x05\xa5\x04\x00\x00\x0f\x2f\xc6\x0f\x83\x93\x00\x00\x00\xf3\x0f\x10\x8e\x3c\x02\x00\x00\xf3\x0f\x5e\x0d\x8c\x04\x00\x00\x0f\x28\xfe\xf3\x0f\x5d\xf9\xf3\x0f\x59\xbe\x44\x02\x00\x00\xf3\x0f\x59\xbe\x00\x02\x00\x00\xf3\x0f\x59\x3d\x99\x04\x00\x00\x0f\x28\xc4\xf3\x41\x0f\x59\xc2\x0f\x28\xcd\xf3\x41\x0f\x59\xc9\xf3\x0f\x5c\xc1\xf3\x0f\x59\xc7\xf3\x0f\x58\x07\xf3\x0f\x11\x07\x0f\x28\xc5\xf3\x41\x0f\x59\xc0\x0f\x28\xcb\xf3\x41\x0f\x59\xca\xf3\x0f\x5c\xc1\xf3\x0f\x59\xc7\xf3\x0f\x58\x47\x04\xf3\x0f\x11\x47\x04\x0f\x28\xc3\xf3\x41\x0f\x59\xc1\x0f\x28\xcc\xf3\x41\x0f\x59\xc8\xf3\x0f\x5c\xc1\xf3\x0f\x59\xc7\xf3\x0f\x58\x47\x08\xf3\x0f\x11\x47\x08\x48\x89\xf8\x0f\x10\x34\x24\x0f\x10\x7c\x24\x10\x44\x0f\x10\x44\x24\x20\x44\x0f\x10\x4c\x24\x30\x44\x0f\x10\x54\x24\x40\x44\x0f\x10\x5c\x24\x50\x48\x83\xc4\x70\x5f\x5e\x5b\xc3\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x48\x3b\xf0\x0f\x84\x1a\x02\x00\x00\xf3\x44\x0f\x11\x3e\xf3\x0f\x11\x6e\x04\xf3\x44\x0f\x11\x5e\x08\x83\x3d\x60\x02\x00\x00\x02\x0f\x85\xfd\x01\x00\x00\x45\x84\xed\x0f\x85\xf4\x01\x00\x00\x50\x51\x52\x48\x83\xec\x60\x0f\x11\x04\x24\x0f\x11\x4c\x24\x10\x0f\x11\x54\x24\x20\x0f\x11\x5c\x24\x30\x0f\x11\x64\x24\x40\x0f\x11\x6c\x24\x50\x0f\x28\xc5\x0f\x54\x05\xb3\x02\x00\x00\x0f\x2f\x05\xc0\x02\x00\x00\x0f\x83\x95\x01\x00\x00\xf3\x0f\x10\x84\x24\xd4\x00\x00\x00\x0f\x54\x05\x96\x02\x00\x00\x0f\x2f\x05\x9f\x02\x00\x00\x0f\x83\x78\x01\x00\x00\xf3\x0f\x10\x9d\x80\x00\x00\x00\x0f\x2f\x1d\x96\x02\x00\x00\x0f\x86\x63\x01\x00\x00\x0f\x2f\x1d\x8d\x02\x00\x00\x0f\x83\x56\x01\x00\x00\xf3\x0f\x11\x1d\x0b\x02\x00\x00\xf3\x0f\x10\xa4\x24\xd0\x00\x00\x00\xf3\x0f\x10\xac\x24\xd8\x00\x00\x00\x0f\x28\xd4\xf3\x0f\x59\xd4\x0f\x28\xc5\xf3\x0f\x59\xc5\xf3\x0f\x58\xd0\xf3\x0f\x51\xd2\x0f\x2f\x15\x5c\x02\x00\x00\x0f\x82\xd6\x00\x00\x00\x44\x89\xf0\x83\xf8\x05\x0f\x86\x05\x00\x00\x00\xb8\x01\x00\x00\x00\x89\x05\xbb\x01\x00\x00\x8d\x04\x40\x48\x8d\x0d\x39\x02\x00\x00\x0f\x28\xca\xf3\x0f\x59\x0d\x22\x02\x00\x00\xf3\x0f\x10\x05\xaa\x01\x00\x00\xf3\x0f\x5c\xc1\xf3\x0f\x5f\x05\x9a\x01\x00\x00\xf3\x0f\x5d\x05\x96\x01\x00\x00\xf3\x0f\x59\xc0\xf3\x0f\x10\x4c\x81\x04\xf3\x0f\x5c\x0c\x81\xf3\x0f\x59\xc8\xf3\x0f\x58\x0c\x81\xf3\x0f\x59\x0d\x86\x01\x00\x00\xf3\x0f\x10\x44\x81\x08\xf3\x0f\x59\xc2\xf3\x0f\x58\xc8\xf3\x0f\x59\xcb\x0f\x28\xc2\xf3\x0f\x5c\xc1\x0f\x2f\x05\xca\x01\x00\x00\x0f\x82\x48\x00\x00\x00\xf3\x0f\x11\x05\x38\x01\x00\x00\xf3\x0f\x5e\xc2\xf3\x0f\x59\xe0\xf3\x0f\x59\xe8\xf3\x0f\x11\x26\xf3\x0f\x11\x6e\x08\xf3\x0f\x10\x46\x04\x0f\x54\x05\x73\x01\x00\x00\x0f\x2f\x05\x84\x01\x00\x00\x0f\x83\x07\x00\x00\x00\xc7\x46\x04\x00\x00\x00\x00\xff\x05\xf1\x00\x00\x00\xe9\x43\x00\x00\x00\xc7\x06\x00\x00\x00\x00\xc7\x46\x08\x00\x00\x00\x00\xf3\x0f\x10\x46\x04\x0f\x54\x05\x3b\x01\x00\x00\x0f\x2f\x05\x4c\x01\x00\x00\x0f\x83\x07\x00\x00\x00\xc7\x46\x04\x00\x00\x00\x00\xc7\x05\xc1\x00\x00\x00\x00\x00\x00\x00\xff\x05\xb3\x00\x00\x00\xff\x05\xa9\x00\x00\x00\x0f\x10\x04\x24\x0f\x10\x4c\x24\x10\x0f\x10\x54\x24\x20\x0f\x10\x5c\x24\x30\x0f\x10\x64\x24\x40\x0f\x10\x6c\x24\x50\x48\x83\xc4\x60\x5a\x59\x58\xff\x25\x67\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00"
local DATA_INIT = "\x02\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x80\x3f\x00\x00\x40\x40\x00\x00\x00\x40\x0a\xe8\x1c\xc1\x0a\xe8\x1c\x41\x0a\xd7\x23\x3c\x66\x66\x66\x40\x00\x00\x28\x42\xd9\x89\x1d\x3d\x66\x66\xe6\x3e\x71\x3d\x8a\x3e\x00\x00\xb4\x42\xcd\xcc\xcc\x3c\x8f\xc2\x75\x3c\x83\x89\x64\xbd\x00\x00\x20\x40\x8e\xe3\xbc\x41\x16\x9b\x4f\x3c\x00\x00\x00\x00\xff\xff\xff\x7f\xff\xff\xff\x7f\xff\xff\xff\x7f\xff\xff\xff\x7f\x9a\x99\x59\x3f\x33\x33\xb3\x3e\xcd\xcc\x4c\x3d\x17\xb7\xd1\x38\xcd\xcc\xcc\x3d\xab\xaa\x2a\x3e\x8f\xc2\xf5\x3d\x6f\x12\x83\x3a\xe1\x7a\x14\x3e\x5c\x8f\x82\x3e\xcd\xcc\x8c\x3e\x9a\x99\x19\x3e\x14\xae\x87\x3e\x3d\x0a\x97\x3e\x0a\xd7\x23\x3e\x29\x5c\x8f\x3e\x0a\xd7\xa3\x3e\xae\x47\xe1\x3d\x14\xae\x47\x3e\xae\x47\x61\x3e\x14\xae\x47\x3e\xc3\xf5\xa8\x3e\xec\x51\xb8\x3e\x29\x5c\x0f\x3e\x48\xe1\x7a\x3e\x14\xae\x87\x3e\x00\x00\x00\x00\x00\x00\x00\x00"

local D_MODE, D_AERO_RET, D_ROLL_RET, D_SPIN_PTR = 0x00, 0x08, 0x10, 0x18
local D_AERO_CALLS, D_KNUCK_HITS, D_ROLL_HITS, D_STOP_HITS = 0x20, 0x24, 0x28, 0x2C
local D_LAST_CD, D_LAST_VH, D_LAST_PITCH, D_LAST_DT = 0x30, 0x34, 0x38, 0x3C

local mode = 2 -- 2=FULL, 1=AERO only, 0=OFF
local mode_names = { [0] = "OFF", [1] = "AERO", [2] = "FULL" }
local page, data_addr, active_build = nil, nil, nil
local aero_addr, roll_addr = nil, nil
local last_log_calls = 0

local function counters()
    if not data_addr then return "inactive" end
    return string.format("aero:%d knuck:%d roll:%d stop:%d cd:%.3f vh:%.2f p:%d",
        r_u32(data_addr + D_AERO_CALLS),
        r_u32(data_addr + D_KNUCK_HITS),
        r_u32(data_addr + D_ROLL_HITS),
        r_u32(data_addr + D_STOP_HITS),
        r_f32(data_addr + D_LAST_CD),
        r_f32(data_addr + D_LAST_VH),
        r_u32(data_addr + D_LAST_PITCH))
end

local function uninstall()
    if aero_addr then memory.write(aero_addr, AERO_ORIG) end
    if roll_addr then memory.write(roll_addr, ROLL_ORIG) end
    aero_addr, roll_addr, data_addr, page = nil, nil, nil, nil
end

local function maybe_log()
    if not data_addr then return end
    local ac = r_u32(data_addr + D_AERO_CALLS)
    if ac >= last_log_calls + 1800 then
        last_log_calls = ac
        log("[BallPhys] 0.1.0 " .. mode_names[mode] .. " | " .. counters())
    end
end

function M.overlay_on()
    maybe_log()
    return string.format("BallPhysics 0.1.0 | U:%s | %s", mode_names[mode], counters())
end

function M.key_down(ctx, k)
    if not data_addr or k ~= 0x55 then return end -- [U]
    log("[BallPhys] before toggle (" .. mode_names[mode] .. "): " .. counters())
    if mode == 2 then mode = 1 elseif mode == 1 then mode = 0 else mode = 2 end
    memory.write(data_addr + D_MODE, u32_b(mode))
    log("[BallPhys] mode -> " .. mode_names[mode])
    return true
end

function M.after_set_conditions(ctx)
    if data_addr then
        log("[BallPhys] reset (" .. active_build .. " " .. mode_names[mode] .. ") " .. counters())
        memory.write(data_addr + D_AERO_CALLS, string.rep("\0", 16))
        last_log_calls = 0
    end
end

function M.init(ctx)
    if not ensure_ffi() then log("[BallPhys] ffi unavailable") return end
    local found = nil
    for _, b in ipairs(env_builds) do
        local a_raw = memory.read(base + b.aero, #AERO_ORIG)
        local r_raw = memory.read(base + b.roll, #ROLL_ORIG)
        if a_raw == AERO_ORIG and r_raw == ROLL_ORIG then
            found = b
            break
        end
    end
    if not found then
        log("[BallPhys] signature mismatch or occupied site (base=0x" .. string.format("%x", base) .. ")")
        return
    end
    local p = to_num(ffi.C.VirtualAlloc(nil, 4096, 0x3000, 0x40))
    if not valid(p) then log("[BallPhys] VirtualAlloc failed") return end

    local d = DATA_INIT
    -- Patch runtime pointers at D_AERO_RET (0x08), D_ROLL_RET (0x10), D_SPIN_PTR (0x18)
    d = d:sub(1, D_AERO_RET) .. u64_b(base + found.aero + #AERO_ORIG)
        .. u64_b(base + found.roll_ret)
        .. u64_b(base + found.spin)
        .. d:sub(D_SPIN_PTR + 9)
    assert(#CODE == 0x700 and #d == 272)
    local blob = CODE .. d
    memory.write(p, blob)
    if memory.read(p, #blob) ~= blob then
        log("[BallPhys] cave write verify failed")
        return
    end

    local aero_hook = "\xff\x25\x00\x00\x00\x00" .. u64_b(p + 0x000) .. string.rep("\x90", #AERO_ORIG - 14)
    local roll_hook = "\xff\x25\x00\x00\x00\x00" .. u64_b(p + 0x480) .. string.rep("\x90", #ROLL_ORIG - 14)
    assert(#aero_hook == #AERO_ORIG and #roll_hook == #ROLL_ORIG)

    aero_addr = base + found.aero
    roll_addr = base + found.roll
    memory.write(aero_addr, aero_hook)
    memory.write(roll_addr, roll_hook)
    if memory.read(aero_addr, #aero_hook) ~= aero_hook or memory.read(roll_addr, #roll_hook) ~= roll_hook then
        uninstall()
        log("[BallPhys] hook install verify failed, rolled back")
        return
    end

    page, data_addr, active_build = p, p + 0x700, found.name
    ctx.register("key_down", M.key_down)
    ctx.register("overlay_on", M.overlay_on)
    ctx.register("after_set_conditions", M.after_set_conditions)
    log(string.format("[BallPhys] 0.1.0 %s FULL active (build=%s aero=0x%x roll=0x%x cave=0x%x) | [U] FULL/AERO/OFF",
        "installed", active_build, aero_addr, roll_addr, p))
end

return M

end
local _ok_1, _mod_1 = _safe_call(_load_sub_1)
if not _ok_1 then log('[Fox_PhysicsLab.lua] Failed to load Fox_BallPhysics: ' .. tostring(_mod_1)) end

-- ================================================================
-- SUBMODULE 2: Fox_PassLab.lua
-- ================================================================
local function _load_sub_2()
-- FL27 Pass Lab 0.1. Ground passes only. P selects the comparison in this overlay.
-- Runtime sites and source in tools/PassLab. No changes to ball.o or ball integration.
local M={version="0.1"}
local ffi=_G.ffi or ffi
local memory=_G.memory or memory
local base = _fl27_dyn_base()
local code="\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x88\x00\x00\x00\x00\x00\x00\x00\xf9\x00\x00\x00\x00\x00\x00\x00\x84\x02\x00\x00\x00\x00\x00\x00\x00\x00\x80\x3e\xec\x51\x38\x3e\x9a\x99\x99\x3e\xcd\xcc\x4c\x3f\x8f\xc2\xf5\x3d\x00\x00\xa0\x40\x00\x00\x50\x41\x00\x00\x80\x3f\x00\x00\x40\x40\x8f\xc2\xf5\x3d\x00\x00\xc0\x3f\x00\x00\xdc\x42\xd3\xa7\x81\x40\x01\x00\x00\x00\xd9\xa9\x81\x40\x01\x00\x00\x00\x44\xc1\x6d\x40\x01\x00\x00\x00\xa0\xa2\x81\x40\x01\x00\x00\x00\x52\xae\x81\x40\x01\x00\x00\x00\x9c\x41\x53\x0f\x28\xcc\xf6\x05\x6b\xff\xff\xff\x01\x74\x46\x80\x7c\x24\x60\x00\x75\x3f\x83\x7e\x08\x15\x77\x39\x4c\x8b\x5d\xe0\x4d\x85\xdb\x74\x30\x41\x83\xbb\x6c\x11\x00\x00\x01\x75\x26\xf3\x0f\x59\x0d\x75\xff\xff\xff\x83\xfb\x05\x75\x21\x80\x7c\x24\x78\x00\x74\x09\xf0\xff\x05\x32\xff\xff\xff\xeb\x11\xf0\xff\x05\x2d\xff\xff\xff\xeb\x08\xf3\x0f\x59\x0d\x4b\xff\xff\xff\x66\x0f\x6e\xc0\x0f\x5b\xc0\xf3\x0f\x59\xcc\x41\x5b\x9d\xff\x25\x67\xff\xff\xff\x9c\x41\x53\xf6\x05\xfd\xfe\xff\xff\x02\x0f\x84\x58\x01\x00\x00\x80\x7c\x24\x78\x00\x0f\x85\x4d\x01\x00\x00\x80\x7c\x24\x60\x00\x0f\x85\x42\x01\x00\x00\x83\x7d\x80\x02\x0f\x85\x38\x01\x00\x00\x83\x7e\x08\x15\x0f\x87\x2e\x01\x00\x00\x4c\x8b\x5d\xe0\x4d\x85\xdb\x0f\x84\x21\x01\x00\x00\x41\x83\xbb\x6c\x11\x00\x00\x01\x0f\x85\x13\x01\x00\x00\x48\x83\xec\x40\x0f\x11\x0c\x24\x0f\x11\x54\x24\x10\x0f\x11\x5c\x24\x20\x0f\x11\x64\x24\x30\x0f\x57\xe4\x0f\x2e\xc4\x0f\x86\xd9\x00\x00\x00\x0f\x2e\x05\xe4\xfe\xff\xff\x0f\x87\xcc\x00\x00\x00\xf3\x0f\x10\x4d\x8c\x0f\x2e\xcc\x0f\x86\xbe\x00\x00\x00\x0f\x2e\x0d\xc9\xfe\xff\xff\x0f\x87\xb1\x00\x00\x00\xf3\x0f\x5c\xc8\x0f\x2e\xcc\x72\x0d\xf3\x0f\x10\x15\x92\xfe\xff\xff\x0f\x28\xd9\xeb\x0f\xf3\x0f\x10\x15\x81\xfe\xff\xff\x0f\x57\xdb\xf3\x0f\x5c\xd9\xf3\x0f\x5c\x1d\x7e\xfe\xff\xff\xf3\x0f\x5e\x1d\x7a\xfe\xff\xff\xf3\x0f\x5f\xdc\xf3\x0f\x5d\x1d\x72\xfe\xff\xff\xf3\x0f\x10\x25\x6e\xfe\xff\xff\xf3\x0f\x5c\xe3\xf3\x0f\x5c\xe3\xf3\x0f\x59\xdb\xf3\x0f\x59\xdc\xf3\x0f\x5c\x15\x46\xfe\xff\xff\xf3\x0f\x59\xd3\xf3\x0f\x58\x15\x3a\xfe\xff\xff\x45\x0f\x28\xf3\xf3\x44\x0f\x59\xf2\xf3\x44\x0f\x59\x75\x8c\xf3\x0f\x10\x1d\x2f\xfe\xff\xff\xf3\x0f\x5c\xda\xf3\x0f\x59\xc3\xf3\x44\x0f\x58\xf0\xf0\xff\x05\xdb\xfd\xff\xff\x0f\x10\x0c\x24\x0f\x10\x54\x24\x10\x0f\x10\x5c\x24\x20\x0f\x10\x64\x24\x30\x48\x83\xc4\x40\xeb\x31\x0f\x10\x0c\x24\x0f\x10\x54\x24\x10\x0f\x10\x5c\x24\x20\x0f\x10\x64\x24\x30\x48\x83\xc4\x40\xf3\x0f\x59\x45\xa0\x45\x0f\x28\xf3\xf3\x44\x0f\x5c\x75\xa0\xf3\x44\x0f\x59\x75\x8c\xf3\x44\x0f\x58\xf0\x41\x5b\x9d\xff\x25\xe4\xfd\xff\xff\xf3\x41\x0f\x5f\xc8\x44\x0f\x28\x84\x24\xc0\x00\x00\x00\xf3\x0f\x59\xd1\x9c\x41\x53\xf6\x05\x60\xfd\xff\xff\x02\x0f\x84\xbd\x00\x00\x00\x83\xfd\x15\x0f\x87\xb4\x00\x00\x00\x4c\x8b\x9c\x24\x38\x01\x00\x00\x4c\x3b\x1d\xba\xfd\xff\xff\x74\x0d\x4c\x3b\x1d\xb9\xfd\xff\xff\x0f\x85\x96\x00\x00\x00\x80\xbc\x24\x90\x01\x00\x00\x00\x0f\x85\x88\x00\x00\x00\x4c\x8d\x9c\x24\x40\x02\x00\x00\x4c\x3b\x9c\x24\x20\x01\x00\x00\x75\x76\x4d\x8b\x5b\xe0\x4d\x85\xdb\x74\x6d\x41\x83\xbb\x6c\x11\x00\x00\x01\x75\x63\x48\x83\xec\x20\x0f\x11\x1c\x24\x0f\x11\x54\x24\x10\x0f\x57\xdb\x0f\x2e\xd3\x76\x3a\x0f\x2e\x15\x40\xfd\xff\xff\x77\x31\x0f\x28\xda\xf3\x0f\x59\x1d\x2b\xfd\xff\xff\xf3\x0f\x5d\x1d\x27\xfd\xff\xff\xf3\x0f\x5c\xd3\x80\xbc\x24\xc8\x01\x00\x00\x00\x74\x09\xf0\xff\x05\xca\xfc\xff\xff\xeb\x07\xf0\xff\x05\xc5\xfc\xff\xff\xf3\x44\x0f\x58\xe2\x0f\x10\x54\x24\x10\x0f\x10\x1c\x24\x48\x83\xc4\x20\xeb\x05\xf3\x44\x0f\x58\xe2\x41\x5b\x9d\xff\x25\xff\xfc\xff\xff"
local ENVS={
    {
        name="fl27",
        sites={
            {0x81a7bd,"\x0f\x28\xcc\xf3\x0f\x59\x0d\x60\x7a\xd7\x01\x66\x0f\x6e\xc0\x0f\x5b\xc0\xf3\x0f\x59\xcc",136},
            {0x81a9bf,"\xf3\x0f\x59\x45\xa0\x45\x0f\x28\xf3\xf3\x44\x0f\x5c\x75\xa0\xf3\x44\x0f\x59\x75\x8c\xf3\x44\x0f\x58\xf0",249},
            {0x6dc12d,"\xf3\x41\x0f\x5f\xc8\x44\x0f\x28\x84\x24\xc0\x00\x00\x00\xf3\x0f\x59\xd1\xf3\x44\x0f\x58\xe2",644},
        },
        rets={0x81a7d3,0x81a9d9,0x6dc144,0x81a2a0,0x81ae52},
    },
    {
        name="steam",
        sites={
            {0x81b11d,"\x0f\x28\xcc\xf3\x0f\x59\x0d\xd0\x01\xd8\x01\x66\x0f\x6e\xc0\x0f\x5b\xc0\xf3\x0f\x59\xcc",136},
            {0x81b31f,"\xf3\x0f\x59\x45\xa0\x45\x0f\x28\xf3\xf3\x44\x0f\x5c\x75\xa0\xf3\x44\x0f\x59\x75\x8c\xf3\x44\x0f\x58\xf0",249},
            {0x6dc9fd,"\xf3\x41\x0f\x5f\xc8\x44\x0f\x28\x84\x24\xc0\x00\x00\x00\xf3\x0f\x59\xd1\xf3\x44\x0f\x58\xe2",644},
        },
        rets={0x81b133,0x81b339,0x6dca14,0x81ac00,0x81b7b2},
    },
}
local sites=ENVS[1].sites
local active_build="fl27"
local guards={
    {0x819207,"\x55\x56\x57\x41\x54\x41\x55\x41\x56\x41\x57\x48\x8d\xa8\xf8\xfe\xff\xff\x48\x81\xec\xd0\x01\x00\x00"},
    {0x8192ae,"\x48\x8b\x81\x70\x02\x00\x00\x48\x8b\x0d\x4c\xb5\xfd\x02\x48\x89\x45\xe0"},
    {0x8194ab,"\x40\x32\xff\x41\xf6\x85\x14\x2d\x00\x00\x01\x40\x88\x7c\x24\x50\x75\x0b\x83\x7e\x08\x15\x77\x05\x45\x85\xe4\x75\x0e\x40\xb7\x01\x89\x45\x80\x40\x88\x7c\x24\x50"},
    {0x819691,"\x41\x83\xfc\x02\x75\x2d\x0f\x57\xc9\x0f\x28\xc6\xf3\x0f\x5c\xc7\xf3\x0f\x5a\xc8\xf3\x0f\x10\x83\x84\x00\x00\x00\x41\x0f\x54\xce\x66\x0f\x5a\xd1\x0f\x2f\xc2\x76\x0a\x41\x0f\x28\xd8"},
    {0x81a235,"\x80\x7c\x24\x68\x00\x44\x0f\xb6\x4c\x24\x50\x75\x2c\x45\x84\xc9"},
    {0x81a29b,"\xe8\x90\x18\xec\xff"},
    {0x81ae4d,"\xe8\xde\x0c\xec\xff"},
    {0x81a924,"\x0f\xb6\x7c\x24\x50\x44\x0f\x28\xe8\xf3\x0f\x11\x45\x84\x49\x8b\xcf\x40\x84\xff\x0f\x84\x81\x00\x00\x00"},
    {0x6dbb30,"\x48\x8b\xc4\x44\x88\x48\x20\x41\x55\x41\x56\x48\x81\xec\x18\x01\x00\x00\x44\x0f\x29\xa0\x58\xff\xff\xff\x4c\x8b\xe9\x48\x8b\x0d\xb4\x8c\x11\x03\x48\x89\x68\xe8\x48\x89\x70\xe0\x41\x0f\xb6\xf0\x48\x89\x78\xd8\x4c\x89\x60\xd0\x4c\x89\x78\xc8\x48\x63\xea\xba\x31\x00"},
    {0x6dc105,"\xf3\x0f\x58\xd0\x44\x0f\x28\x8c\x24\xb0\x00\x00\x00\x0f\x28\xbc\x24\xd0\x00\x00\x00\xf3\x0f\x59\xc8\xf3\x41\x0f\x58\xc8\xf3\x44\x0f\x59\xc0\xf3\x44\x0f\x58\xc3"},
    {0x6dc1d9,"\x48\x8b\xac\x24\x10\x01\x00\x00"},
    {0x2592228,"\x00\x00\x80\x3e"},
    {0x81a83a,"\x40\xfe\xc7\x40\x0f\xb6\xdf\x83\xfb\x0b\x0f\x82\xc6\xfd\xff\xff"},
}
local p
local labels={[0]="Native","Aim","Power","Both"}
local mode=3
local function report(s) if log then log("[PassLab] "..s) end end
local function put(a,s)
    memory.write(a,s)
    return memory.read(a,#s)==s
end
local function set_mode(n)
    if not put(p,memory.pack("u32",n)) then return false end
    mode=n
    return true
end
local function stats()
    local b=memory.read(p+4,20)
    if not b or #b~=20 then return "no counts" end
    local function count(i) return memory.unpack("u32",b:sub(i*4+1,i*4+4)) end
    return string.format("aim auto/pad %d/%d | power auto/pad %d/%d | gauge %d",count(0),count(1),count(3),count(4),count(2))
end
local dt18_pl = { logged = false, label = "" }
local function pl_u64(a)
    local b = memory.read(a, 8)
    if not b or #b ~= 8 then return 0 end
    return tonumber(memory.unpack("u64", b)) or 0
end
local function pl_f32(a)
    local b = memory.read(a, 4)
    if not b or #b ~= 4 then return nil end
    return memory.unpack("f", b)
end
local function dt18_obj_pl(idx)
    if idx < 0 or idx >= 234 then return nil end
    local mgr = pl_u64(base + 0x37f4808)
    if mgr < 65536 then return nil end
    local tbl = pl_u64(mgr)
    if tbl < 65536 then return nil end
    local ent = pl_u64(tbl + idx * 8)
    if ent < 65536 then return nil end
    local obj = pl_u64(ent + 8)
    if obj < 65536 then return nil end
    return obj
end
local function poll_dt18_pl() do return "" end -- crash test: dt18 readout off
    local gp = dt18_obj_pl(49) -- player/grounderpass
    local tp = dt18_obj_pl(61) -- player/throughpass
    if not gp or not tp then return "" end
    local mbt = pl_f32(gp + 0x84)
    local mba = pl_f32(gp + 0x80)
    local pfm = pl_f32(tp + 0x130)
    if not mbt or not pfm then return "" end
    dt18_pl.label = string.format("dt18 mb=%.1f tpM=%.2fs", mbt, pfm)
    if not dt18_pl.logged then
        dt18_pl.logged = true
        report(string.format("Live dt18: grounderpass manualBlendThreshold=%.2f maxAdd=%.2f | throughpass passFrameMargin=%.3fs", mbt, mba or 0, pfm))
    end
    return dt18_pl.label
end
function M.overlay_on()
    local dt = poll_dt18_pl()
    return "Pass Lab 0.1 | P "..labels[mode].." | "..stats()..(dt ~= "" and (" | "..dt) or "")
end
function M.key_down(ctx,k)
    if k==0x50 then
        report(M.overlay_on())
        if set_mode((mode+1)%4) then put(p+4,string.rep("\0",20)) end
        return true
    end
end
local function setup(ctx)
    if not ffi and require then ffi=require("ffi") end
    if not ffi or not memory then return false end
    if memory.base_address then base=tonumber(memory.base_address) or base end
    local found=nil
    local order=(ctx and ctx.exe_name and ctx.exe_name:lower():find("pes2021",1,true)) and {ENVS[2],ENVS[1]} or {ENVS[1],ENVS[2]}
    for _,env in ipairs(order) do
        local ok_all=true
        for _,v in ipairs(env.sites) do
            if memory.read(base+v[1],#v[2])~=v[2] then ok_all=false; break end
        end
        if ok_all then found=env; break end
    end
    if not found then return false end
    if found.name=="fl27" then
        for _,g in ipairs(guards) do
            if memory.read(base+g[1],#g[2])~=g[2] then return false end
        end
    end
    sites=found.sites
    active_build=found.name
    if pcall then
        pcall(ffi.cdef,[[void* VirtualAlloc(void*,size_t,uint32_t,uint32_t);]])
    else ffi.cdef[[void* VirtualAlloc(void*,size_t,uint32_t,uint32_t);]] end
    p=tonumber(ffi.cast("uint64_t",ffi.C.VirtualAlloc(nil,4096,0x3000,0x40)))
    local ptrs=""
    for _,r in ipairs(found.rets) do ptrs=ptrs..memory.pack("u64",base+r) end
    local patched=code:sub(1,0x60)..ptrs..code:sub(0x89)
    if not p or p<65536 or not put(p,patched) then return false end
    -- All three routines start in native mode. Arm only after the last check.
    for _,v in ipairs(sites) do
        if memory.read(base+v[1],#v[2])~=v[2] then return false end
        v[4]="\xff\x25\0\0\0\0"..memory.pack("u64",p+v[3])..string.rep("\x90",#v[2]-14)
        if not put(base+v[1],v[4]) then return false end
    end
    return set_mode(3)
end
local function revert()
    for i=#sites,1,-1 do
        local v=sites[i]
        if v[4] and memory.read(base+v[1],#v[4])==v[4] then
            if not put(base+v[1],v[2]) then report("Restore failed. Restart the game.") end
        end
    end
end
function M.init(ctx)
    local ok,ready
    if pcall then ok,ready=pcall(setup,ctx) else ok,ready=true,setup(ctx) end
    if not ok or not ready then
        revert()
        report("Inactive. Check FL27/Steam10702 version, site conflict or memory access.")
        return
    end
    ctx.register("overlay_on",M.overlay_on)
    ctx.register("key_down",M.key_down)
    -- Keep the handlers reachable through the shared Sider context.
    M.set_teams=function()
        report(M.overlay_on())
        dt18_pl.logged=false
        if pcall then pcall(poll_dt18_pl) else poll_dt18_pl() end
        set_mode(3)
        put(p+4,string.rep("\0",20))
    end
    ctx._fox_PassLab_handlers=M
    ctx.register("set_teams",M.set_teams)
    if pcall then pcall(poll_dt18_pl) else poll_dt18_pl() end
    report("0.1 Both ("..active_build.."). P cycles Native, Aim, Power, Both")
end
return M


end
local _ok_2, _mod_2 = _safe_call(_load_sub_2)
if not _ok_2 then log('[Fox_PhysicsLab.lua] Failed to load Fox_PassLab: ' .. tostring(_mod_2)) end

-- ================================================================
-- SUBMODULE 3: Fox_ShootLab.lua
-- ================================================================
local function _load_sub_3()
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
local PAGE = "\xf3\x0f\x5c\xc8\xf3\x0f\x5e\x0d\x08\x02\x00\x00\x9c\x83\x3d\xec\x01\x00\x00\x01\x75\x23\xff\x05\xe8\x01\x00\x00\x48\x83\xec\x10\xf3\x0f\x11\x04\x24\x0f\x28\xc1\xf3\x0f\x51\xc0\xf3\x0f\x59\xc8\xf3\x0f\x10\x04\x24\x48\x83\xc4\x10\x9d\xf3\x0f\x10\x67\x14\xff\x25\xeb\x01\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\xf3\x0f\x5c\xf0\x9c\x83\x3d\x74\x01\x00\x00\x01\x75\x18\xff\x05\x74\x01\x00\x00\xf3\x0f\x59\x35\x84\x01\x00\x00\xf3\x0f\x58\x35\x80\x01\x00\x00\xeb\x10\xf3\x0f\x59\x35\x6a\x01\x00\x00\xf3\x0f\x58\x35\x66\x01\x00\x00\x9d\x0f\x28\xc6\xff\x25\x78\x01\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\xf3\x0f\x10\x48\x34\x9c\x83\x3d\xf3\x00\x00\x00\x01\x75\x10\xff\x05\xf7\x00\x00\x00\xf3\x0f\x59\x0d\x0f\x01\x00\x00\xeb\x08\xf3\x0f\x59\x0d\x01\x01\x00\x00\x9d\x89\x77\x08\xff\x25\x0f\x01\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\xf3\x0f\x10\x48\x2c\x9c\x83\x3d\x73\x00\x00\x00\x01\x75\x10\xff\x05\x7b\x00\x00\x00\xf3\x0f\x59\x0d\x8f\x00\x00\x00\xeb\x08\xf3\x0f\x59\x0d\x81\x00\x00\x00\x9d\x48\x8b\x9c\x24\xe8\x00\x00\x00\xff\x25\x92\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x01\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x6c\x42\x00\x00\x70\x41\x00\x00\xa0\x41\x00\x00\xf8\x41\x00\x00\x10\x41\xc4\x96\xde\x3d\x0b\xd9\x74\x3d\x06\x5d\x81\x40\x01\x00\x00\x00\x5e\x5a\x81\x40\x01\x00\x00\x00\xc6\xbc\x8a\x40\x01\x00\x00\x00\x03\xbd\x8a\x40\x01\x00\x00\x00"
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
    return string.format("ShootLab 0.1.0 | Y %s | fin:%d ang:%d post:%d bar:%d", enabled and "ON" or "OFF", fin, ang, pst, bar)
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
    log(string.format("[FoxShoot] 0.1.0 active (build=%s cave=0x%X, [Y] toggle)", active_build, cave))
end

return M

end
local _ok_3, _mod_3 = _safe_call(_load_sub_3)
if not _ok_3 then log('[Fox_PhysicsLab.lua] Failed to load Fox_ShootLab: ' .. tostring(_mod_3)) end

-- ================================================================
-- SUBMODULE 4: Fox_CameraLab.lua
-- ================================================================
local function _load_sub_4()
-- Fox Camera Lab 0.2.1 (FL_2027.exe) — Broadcast & Live Broadcast Edition
-- Disjoint from camera.lua (FanView 0x8A1AA2 & DynWide angle 0x8A1FC2 untouched).
-- 1. Hooks Broadcast mode-3 branch + FOV/distance clamp (0x8A5B08, stock 63.0; preserves 0x8A5B1A target).
-- 2. Scales private Broadcast .data table (0x1434A00C0, 5 rows x 0x58, single EXE xref)
--    pan/follow damping offsets (+0x2C, +0x30, +0x3C, +0x44, +0x48) for smoother fast-ball tracking.
-- 3. Hooks possession-flip blend (0x8A2826+0x8A2855) and loose-ball hold timer (0x8A2A88).
-- Key [V] cycles live: TV-PRO -> TV-WIDE -> CRISP -> STOCK.

local M = { version = "0.2.1" }
local ffi = _G.ffi or ffi
local memory = _G.memory or memory
local pcall = pcall or _G.pcall or function(f, ...) return true, f(...) end

local BASE = _fl27_dyn_base()
local BC_TBL = BASE + 0x34A00C0
local BC_TBL_ORIG = "\xae\x47\x81\x3f\x5c\x8f\x66\x41\x1f\x85\x6b\x3e\x00\x00\x00\x3f\x29\x5c\x74\x42\x5c\x8f\xa2\xc0\x0a\xd7\xcf\x41\x48\xe1\x46\x42\x85\xeb\xd1\x3e\xcd\xcc\xcc\x3e\x00\x00\x80\x3f\x58\x39\x34\x3d\xcd\xcc\x4c\x3d\x52\x49\x9d\x39\x52\x49\x1d\x3a\xcd\xcc\x4c\x3d\xe7\x1d\xa7\x3c\x0a\xd7\x23\x3d\xcd\xcc\xcc\x3d\x00\x00\x00\x00\xae\x47\x8f\x41\x29\x5c\x74\x42\x00\x00\x00\x00\x00\x00\x08\x42\x19\x04\x96\x3e\xb8\x1e\x45\x3f\x29\x5c\x74\x42\x85\xeb\xf9\xc0\x0a\xd7\xdd\x41\xd7\xa3\x3e\x42\xec\x51\x38\x3e\xcd\xcc\xcc\x3e\x00\x00\x80\x3f\x8f\xc2\x75\x3d\x29\x5c\x8f\x3d\xfa\xed\x6b\x3a\xfa\xed\xeb\x3a\xcd\xcc\x4c\x3d\xe7\x1d\xa7\x3c\x0a\xd7\x23\x3d\xcd\xcc\xcc\x3d\x85\xeb\x2b\xc2\xe1\x7a\xb4\x3f\x33\x33\x18\x42\x00\x00\x00\x00\x00\x00\x08\x42\x19\x04\x96\x3e\xb8\x1e\x45\x3f\x29\x5c\x74\x42\x85\xeb\xf9\xc0\x0a\xd7\xdd\x41\xd7\xa3\x3e\x42\xec\x51\x38\x3e\xcd\xcc\xcc\x3e\x00\x00\x80\x3f\x8f\xc2\x75\x3d\x29\x5c\x8f\x3d\xfa\xed\x6b\x3a\xfa\xed\xeb\x3a\xcd\xcc\x4c\x3d\xe7\x1d\xa7\x3c\x0a\xd7\x23\x3d\xcd\xcc\xcc\x3d\x85\xeb\x2b\x42\xe1\x7a\xb4\x3f\x33\x33\x18\x42\x00\x00\x00\x00\x29\x5c\x5f\x41\x19\x04\x96\x3e\xb8\x1e\x45\x3f\x29\x5c\x74\x42\x85\xeb\xf9\xc0\x00\x00\xfa\x41\x1f\x85\x3b\x42\xec\x51\x38\x3e\xcd\xcc\xcc\x3e\x00\x00\x80\x3f\x8f\xc2\x75\x3d\x29\x5c\x8f\x3d\xfa\xed\x6b\x3a\xfa\xed\xeb\x3a\xcd\xcc\x4c\x3d\xe7\x1d\xa7\x3c\x0a\xd7\x23\x3d\xcd\xcc\xcc\x3d\x00\x00\x00\x00\x33\x33\xb3\x3f\x00\x00\x20\x42\xae\x47\x81\x3f\x9a\x99\xd9\x40\x19\x04\x96\x3e\xb8\x1e\x45\x3f\x29\x5c\x74\x42\x00\x00\xc8\xc1\x71\x3d\x03\x42\x85\xeb\x39\x42\x0a\xd7\x23\x3e\xcd\xcc\xcc\x3e\x00\x00\x80\x3f\xae\x47\x61\x3d\xb8\x1e\x85\x3d\xfa\xed\x6b\x3a\xfa\xed\xeb\x3a\xcd\xcc\x4c\x3d\xe7\x1d\xa7\x3c\x0a\xd7\x23\x3d\xcd\xcc\xcc\x3d\x00\x00\x00\x00\xc3\xf5\x60\x41\x00\x00\x82\x42"
local PAGE = "\xf3\x0f\x10\x15\x78\x01\x00\x00\x9c\xff\x05\x81\x01\x00\x00\x9d\x41\x0f\x28\xc1\xf3\x41\x0f\x5c\x46\x68\xff\x25\x80\x01\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\xf3\x0f\x59\x15\x1c\x01\x00\x00\x0f\x28\xc1\xf3\x0f\x5c\xc3\xff\x25\x33\x01\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\xf3\x0f\x59\x05\xc0\x00\x00\x00\x9c\xff\x05\xc5\x00\x00\x00\x9d\x45\x32\xed\x41\x83\x7e\x08\x05\xff\x25\xd2\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x83\xf8\x03\x75\x15\xf3\x0f\x10\x05\x5f\x00\x00\x00\x9c\xff\x05\x64\x00\x00\x00\x9d\xf3\x0f\x11\x45\xd7\xff\x25\x78\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x3d\x0a\xd7\x3e\x86\x61\x18\x40\x33\x33\xb3\x3e\x00\x00\x85\x42\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x38\x28\x8a\x40\x01\x00\x00\x00\x64\x28\x8a\x40\x01\x00\x00\x00\x98\x2a\x8a\x40\x01\x00\x00\x00\x1a\x5b\x8a\x40\x01\x00\x00\x00"
local ENVS = {
    {
        name = "fl27",
        bc_tbl_rva = 0x34A00C0,
        sites = {
            {name="flip_dur",rva=0x8A2826,orig="\xf3\x0f\x10\x15\x62\x79\xcd\x01\x41\x0f\x28\xc1\xf3\x41\x0f\x5c\x46\x68",coff=0x0,ret=0x8A2838},
            {name="flip_inv",rva=0x8A2855,orig="\xf3\x0f\x59\x15\x93\x90\xd6\x01\x0f\x28\xc1\xf3\x0f\x5c\xc3",coff=0x60,ret=0x8A2864},
            {name="loose_hold",rva=0x8A2A88,orig="\xf3\x0f\x59\x05\xe8\x5a\xcf\x01\x45\x32\xed\x41\x83\x7e\x08\x05",coff=0xC0,ret=0x8A2A98},
            {name="bc_fov",rva=0x8A5B08,orig="\x83\xf8\x03\x75\x0d\xf3\x0f\x10\x05\x5f\x5f\xd6\x01\xf3\x0f\x11\x45\xd7",coff=0x120,ret=0x8A5B1A},
        }
    },
    {
        name = "steam",
        bc_tbl_rva = 0x34AE0C0,
        sites = {
            {name="flip_dur",rva=0x8A2F66,orig="\xf3\x0f\x10\x15\x22\x02\xce\x01\x41\x0f\x28\xc1\xf3\x41\x0f\x5c\x46\x68",coff=0x0,ret=0x8A2F78},
            {name="flip_inv",rva=0x8A2F95,orig="\xf3\x0f\x59\x15\x33\x1a\xd7\x01\x0f\x28\xc1\xf3\x0f\x5c\xc3",coff=0x60,ret=0x8A2FA4},
            {name="loose_hold",rva=0x8A31C8,orig="\xf3\x0f\x59\x05\x88\xe4\xcf\x01\x45\x32\xed\x41\x83\x7e\x08\x05",coff=0xC0,ret=0x8A31D8},
            {name="bc_fov",rva=0x8A6248,orig="\x83\xf8\x03\x75\x0d\xf3\x0f\x10\x05\xff\xe8\xd6\x01\xf3\x0f\x11\x45\xd7",coff=0x120,ret=0x8A625A},
        }
    }
}
local SITES = ENVS[1].sites
local active_build = "fl27"
local PAN_OFFS = { 0x2C, 0x30, 0x3C, 0x44, 0x48 }

local PROFILES = {
    { name = "TV-PRO",  fov = 66.5, pan = 1.28, dur = 0.42, hold = 0.35 },
    { name = "TV-WIDE", fov = 69.0, pan = 1.42, dur = 0.34, hold = 0.22 },
    { name = "CRISP",   fov = 65.0, pan = 1.55, dur = 0.30, hold = 0.18 },
    { name = "STOCK",   fov = 63.0, pan = 1.00, dur = 0.60, hold = 0.20 },
}

local cave = nil
local mode = 1
local active = false
local tbl_ready = false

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

local function apply_bc_table(scale)
    if not tbl_ready then return end
    for row = 0, 4 do
        local rbase = row * 0x58
        for _, off in ipairs(PAN_OFFS) do
            local pos = rbase + off
            local orig_v = memory.unpack("f", BC_TBL_ORIG:sub(pos + 1, pos + 4))
            if orig_v and orig_v > 0 then
                local nv = orig_v * scale
                memory.write(BC_TBL + pos, memory.pack("f", nv))
            end
        end
    end
end

local function apply_mode(idx)
    mode = idx
    if not cave then return end
    local pr = PROFILES[mode]
    local data = memory.pack("f", pr.dur) .. memory.pack("f", 1.0 / pr.dur)
        .. memory.pack("f", pr.hold) .. memory.pack("f", pr.fov)
    memory.write(cave + 0x180, data)
    apply_bc_table(pr.pan)
    log(string.format("[FoxCam] %s (bc_fov=%.1f pan=x%.2f flip=%.2fs hold=%.2fs tbl=%s)",
        pr.name, pr.fov, pr.pan, pr.dur, pr.hold, tbl_ready and "ON" or "N/A"))
end

function M.key_down(ctx, k)
    if k == 0x56 and active then -- [V]
        apply_mode((mode % #PROFILES) + 1)
        return true
    end
end

function M.overlay_on(ctx)
    if not active then return "" end
    local pr = PROFILES[mode]
    return string.format("CameraLab 0.2.1 | V %s | bc_fov:%.1f pan:x%.2f flip:%.2fs hold:%.2fs | bc:%d fl:%d hl:%d",
        pr.name, pr.fov, pr.pan, pr.dur, pr.hold, r_u32(cave + 0x198), r_u32(cave + 0x190), r_u32(cave + 0x194))
end

function M.context_reset(ctx)
    -- No game-heap pointers cached; static .data table stays valid across fixtures.
end

function M.init(ctx)
    if not ffi and require then
        local ok, lib = pcall(require, "ffi")
        if ok and lib then ffi = lib end
    end
    if not ffi or not memory or not memory.read or not memory.write then
        log("[FoxCam] inactive: missing ffi/memory")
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
        log("[FoxCam] inactive: guard mismatch (FL27/Steam10702)")
        return
    end
    SITES = found.sites
    BC_TBL = BASE + found.bc_tbl_rva
    active_build = found.name
    if memory.read(BC_TBL, #BC_TBL_ORIG) == BC_TBL_ORIG then
        tbl_ready = true
    else
        log("[FoxCam] note: BC table signature mismatch; skipping pan-rate scaling")
    end
    pcall(ffi.cdef, [[void* VirtualAlloc(void* lpAddress, size_t dwSize, uint32_t flAllocationType, uint32_t flProtect);]])
    local p = to_num(ffi.C.VirtualAlloc(nil, 4096, 0x3000, 0x40))
    if not p or p < 65536 then
        log("[FoxCam] inactive: VirtualAlloc failed")
        return
    end
    local patched = PAGE:sub(1, #PAGE - 32)
    for _, s in ipairs(SITES) do patched = patched .. memory.pack("u64", BASE + s.ret) end
    memory.write(p, patched)
    if memory.read(p, #patched) ~= patched then
        log("[FoxCam] inactive: cave verify failed")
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
        log("[FoxCam] install failed, rolled back")
        return
    end
    cave = p
    active = true
    apply_mode(1)
    ctx.register("key_down", M.key_down)
    ctx.register("overlay_on", M.overlay_on)
    ctx.register("context_reset", M.context_reset)
    log(string.format("[FoxCam] 0.2.1 active (build=%s cave=0x%X, BC tbl=%s, [V] cycles TV-PRO/TV-WIDE/CRISP/STOCK)",
        active_build, cave, tbl_ready and "ON" or "N/A"))
end

return M

end
local _ok_4, _mod_4 = _safe_call(_load_sub_4)
if not _ok_4 then log('[Fox_PhysicsLab.lua] Failed to load Fox_CameraLab: ' .. tostring(_mod_4)) end

local function _dispatch(evt, ...)
    local list = _hooks[evt]
    if not list then return end
    for i = 1, #list do
        local ok, err = _safe_call(list[i].fn, ...)
        if not ok then log('[Fox_PhysicsLab.lua:' .. list[i].tag .. ':' .. evt .. '] ' .. tostring(err)) end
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
        local ok, err = _call_init(_mod_1.init, ctx, 'Fox_BallPhysics')
        if not ok then log('[Fox_PhysicsLab.lua] init error in Fox_BallPhysics: ' .. tostring(err)) end
    end
    if _ok_2 and type(_mod_2) == 'table' and type(_mod_2.init) == 'function' then
        local ok, err = _call_init(_mod_2.init, ctx, 'Fox_PassLab')
        if not ok then log('[Fox_PhysicsLab.lua] init error in Fox_PassLab: ' .. tostring(err)) end
    end
    if _ok_3 and type(_mod_3) == 'table' and type(_mod_3.init) == 'function' then
        local ok, err = _call_init(_mod_3.init, ctx, 'Fox_ShootLab')
        if not ok then log('[Fox_PhysicsLab.lua] init error in Fox_ShootLab: ' .. tostring(err)) end
    end
    if _ok_4 and type(_mod_4) == 'table' and type(_mod_4.init) == 'function' then
        local ok, err = _call_init(_mod_4.init, ctx, 'Fox_CameraLab')
        if not ok then log('[Fox_PhysicsLab.lua] init error in Fox_CameraLab: ' .. tostring(err)) end
    end
    ctx.register('display_frame', _bundle.display_frame)
    ctx.register('key_down', _bundle.key_down)
    ctx.register('overlay_on', _bundle.overlay_on)
    ctx.register('set_teams', _bundle.set_teams)
    ctx.register('context_reset', _bundle.context_reset)
    ctx.register('after_set_conditions', _bundle.after_set_conditions)
    log('[Fox_PhysicsLab.lua] Ready (4 submodules)')
end

return _bundle
