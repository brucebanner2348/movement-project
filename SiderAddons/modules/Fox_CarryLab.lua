-- Fox_CarryLab.lua — Carry Lab (AnalogCarry + CPUCarryLab/AdaptiveCPU + DefenderGear)
-- Auto-bundled composite Sider module (dynamic base, Steam-safe signature guards).
-- Generated: 2026-12-24 17:41:13
-- Members: Fox_AnalogCarry.lua, Fox_CPUCarryLab.lua, Fox_DefenderGear.lua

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
-- SUBMODULE 1: Fox_AnalogCarry.lua
-- ================================================================
local function _load_sub_1()
-- Fox Analog Carry 0.4.1 (6-gear manual stick + 0.52 floor + 3-mode Blend: OFF / HYBRID 0.60L+0.40S / CLASSIC). Original game code remains on disk.
local M={version="0.4.1"}
local ffi=_G.ffi or ffi
local has_real_pcall=pcall~=nil or _G.pcall~=nil
local pcall=pcall or _G.pcall or function(f,...)return true,f(...)end
local memory=_G.memory or memory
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
    return (_fl27_dyn_base() + 0x0000000)
end

local function u32_b(v) return memory.pack("u32", v) end
local function u64_b(v) return memory.pack("u64", v) end
local function f32_b(v) return memory.pack("f", v) end

local function r_u64(a)
    local b = memory.read(a, 8)
    if not b or #b ~= 8 then return 0 end
    return to_num(memory.unpack("u64", b)) or 0
end
local function r_u32(a)
    local b = memory.read(a, 4)
    if not b or #b ~= 4 then return 0 end
    return memory.unpack("u32", b) or 0
end
local function r_i32(a)
    local b = memory.read(a, 4)
    if not b or #b ~= 4 then return 0 end
    return memory.unpack("i32", b) or 0
end
local function r_f32(a)
    local b = memory.read(a, 4)
    if not b or #b ~= 4 then return nil end
    return memory.unpack("f", b)
end



local sites={{(_fl27_dyn_base() + 0x07b39db),"\x4c\x8d\x4c\x24\x30\x4c\x8b\xc6\x48\x8b\xd3\x48\x8b\xcf\xe8\x02\xcc\xff\xff",0},{(_fl27_dyn_base() + 0x07b4b72),"\x41\x80\xfc\x02\x74\x2c\x42\x8d\x04\x31\x99\x2b\xc2\xd1\xf8",1376},{(_fl27_dyn_base() + 0x084eae0),"\x4c\x8b\xb4\x24\xf0\x00\x00\x00\x48\x8d\x8b\x90\x00\x00\x00",1588}}
local bytes="\x4c\x8d\x4c\x24\x30\x49\x89\xf0\x48\x89\xda\x48\x89\xf9\x48\xb8\xf0\x05\x7b\x40\x01\x00\x00\x00\xff\xd0\x41\x54\x48\x83\xec\x48\x4c\x8d\x25\x09\x04\x00\x00\x0f\xb6\x83\x58\x24\x00\x00\x83\xf8\x15\x0f\x87\xde\x03\x00\x00\x41\x3b\x04\x24\x0f\x85\x73\x03\x00\x00\x41\x83\x7c\x24\x04\x00\x0f\x8e\x67\x03\x00\x00\x41\xff\x4c\x24\x04\x80\xbb\xc8\x0a\x00\x00\x04\x0f\x85\x55\x03\x00\x00\x0f\xb7\x93\xe0\x0a\x00\x00\x66\x3b\x93\x50\x3b\x00\x00\x0f\x85\x41\x03\x00\x00\x81\xfa\x4c\x02\x00\x00\x0f\x82\x35\x03\x00\x00\x81\xfa\x81\x02\x00\x00\x0f\x87\x29\x03\x00\x00\x89\xd1\x83\xe1\x3f\x49\x0f\xa3\x4c\x24\x50\x0f\x83\x18\x03\x00\x00\x48\x83\xbb\x08\x0a\x00\x00\x00\x0f\x84\x6b\x03\x00\x00\xf3\x0f\x10\x86\xe4\x05\x00\x00\x41\x0f\x2e\x44\x24\x60\x0f\x82\xf6\x02\x00\x00\x41\x0f\x2e\x44\x24\x64\x0f\x87\xea\x02\x00\x00\xf3\x41\x0f\x11\x44\x24\x20\xf3\x0f\x10\x8c\x24\x88\x00\x00\x00\xf3\x41\x0f\x11\x4c\x24\x24\xf3\x41\x0f\x10\x94\x24\xc8\x00\x00\x00\x0f\x57\xdb\x0f\x2e\xcb\x0f\x82\xbd\x02\x00\x00\x41\x0f\x2e\x8c\x24\x98\x00\x00\x00\x0f\x87\xae\x02\x00\x00\x0f\x2e\xd3\x0f\x82\xa5\x02\x00\x00\x41\x0f\x2e\x94\x24\x98\x00\x00\x00\x0f\x87\x96\x02\x00\x00\xf3\x0f\x5c\xca\x41\x0f\x54\x8c\x24\x80\x00\x00\x00\x41\x0f\x2e\x8c\x24\xb8\x00\x00\x00\x76\x0f\x41\x0f\x2e\x8c\x24\xbc\x00\x00\x00\x0f\x82\x6f\x02\x00\x00\xf3\x0f\x10\x4b\x20\x0f\x2e\xcb\x0f\x82\x61\x02\x00\x00\x41\x0f\x2e\x8c\x24\x98\x00\x00\x00\x0f\x87\x52\x02\x00\x00\xf3\x0f\x5c\xd1\x41\x0f\x2e\x94\x24\x9c\x00\x00\x00\x76\x0a\xf3\x41\x0f\x5c\x94\x24\x98\x00\x00\x00\x41\x0f\x2e\x94\x24\xa0\x00\x00\x00\x73\x0a\xf3\x41\x0f\x58\x94\x24\x98\x00\x00\x00\x0f\x28\xda\x41\x0f\x54\x9c\x24\x80\x00\x00\x00\x41\x0f\x2e\x9c\x24\xa8\x00\x00\x00\x0f\x87\x09\x02\x00\x00\xf3\x41\x0f\x11\x54\x24\x38\x41\xff\x44\x24\x28\x49\x39\x5c\x24\x08\x75\x07\x41\x89\x54\x24\x10\xeb\x1c\x49\x89\x5c\x24\x08\x41\x89\x54\x24\x10\x41\xc7\x44\x24\x14\x00\x00\x00\x00\x41\xc7\x44\x24\x18\x00\x00\x00\x00\x48\x8b\x8b\x08\x0a\x00\x00\x31\xd2\x45\x31\xc0\x48\xb8\x30\x33\xaf\x41\x01\x00\x00\x00\xff\xd0\x41\x0f\x2e\x44\x24\x68\x0f\x82\xff\x00\x00\x00\x41\x0f\x2e\x44\x24\x6c\x0f\x87\xf3\x00\x00\x00\xf3\x41\x0f\x10\x4c\x24\x18\xf3\x0f\x5c\xc8\x41\x0f\x54\x8c\x24\x80\x00\x00\x00\x41\x0f\x2e\x4c\x24\x70\x76\x07\xf3\x41\x0f\x11\x44\x24\x14\xf3\x41\x0f\x10\x54\x24\x20\xf3\x41\x0f\x5c\x54\x24\x78\xf3\x41\x0f\x59\x54\x24\x7c\x0f\x57\xdb\xf3\x0f\x5f\xd3\xf3\x41\x0f\x5d\x54\x24\x74\xf3\x41\x0f\x59\x94\x24\xc4\x00\x00\x00\xf3\x41\x0f\x58\x94\x24\xc0\x00\x00\x00\xf3\x41\x0f\x10\x5c\x24\x38\x41\x0f\x54\x9c\x24\x80\x00\x00\x00\xf3\x41\x0f\x5c\x9c\x24\xd0\x00\x00\x00\xf3\x41\x0f\x59\x9c\x24\xd4\x00\x00\x00\x0f\x57\xe4\xf3\x0f\x5f\xdc\xf3\x41\x0f\x5d\x5c\x24\x74\xf3\x41\x0f\x10\x64\x24\x74\xf3\x0f\x5c\xe2\xf3\x0f\x59\xe3\xf3\x0f\x58\xd4\xf3\x41\x0f\x5d\x54\x24\x74\xf3\x41\x0f\x59\x54\x24\x14\xf3\x0f\x5c\xd0\xf3\x41\x0f\x5f\x94\x24\x90\x00\x00\x00\xf3\x41\x0f\x5d\x94\x24\x94\x00\x00\x00\xf3\x0f\x58\xd0\xf3\x41\x0f\x5d\x54\x24\x14\xf3\x41\x0f\x11\x54\x24\x18\x0f\x2e\xd0\x74\x17\x0f\x28\xca\x48\x89\xd9\x48\xb8\x60\x4e\x6f\x40\x01\x00\x00\x00\xff\xd0\x41\xff\x44\x24\x2c\x83\xbb\xd8\x04\x00\x00\x00\x0f\x85\x04\x01\x00\x00\xf3\x0f\x10\x4b\x20\xf3\x41\x0f\x10\x54\x24\x38\x0f\x28\xda\x41\x0f\x54\x9c\x24\x80\x00\x00\x00\x41\x0f\x2e\x9c\x24\xa4\x00\x00\x00\x0f\x82\xdd\x00\x00\x00\x41\x0f\x2e\x9c\x24\xa8\x00\x00\x00\x0f\x87\xce\x00\x00\x00\xf3\x41\x0f\x59\x94\x24\xac\x00\x00\x00\xf3\x41\x0f\x5d\x94\x24\xb0\x00\x00\x00\xf3\x41\x0f\x5f\x94\x24\xb4\x00\x00\x00\xf3\x41\x0f\x11\x54\x24\x34\xf3\x0f\x58\xd1\x41\xb9\x01\x00\x00\x00\x31\xc0\x48\x89\x44\x24\x20\x48\x89\x44\x24\x28\x48\x89\x44\x24\x30\x48\x8d\x8b\xd0\x04\x00\x00\x48\xb8\xa0\x35\xeb\x41\x01\x00\x00\x00\xff\xd0\x48\x8d\x8b\xd0\x04\x00\x00\x48\xb8\xe0\x3a\xeb\x41\x01\x00\x00\x00\xff\xd0\x41\xff\x44\x24\x30\xeb\x61\x49\x39\x5c\x24\x08\x75\x5a\x49\xc7\x44\x24\x08\x00\x00\x00\x00\x0f\xb7\x93\xe0\x0a\x00\x00\x41\x3b\x54\x24\x10\x75\x43\x80\xbb\xc8\x0a\x00\x00\x04\x75\x3a\xf3\x41\x0f\x10\x4c\x24\x14\x41\x0f\x2e\x4c\x24\x68\x72\x2b\xf3\x0f\x10\x83\x58\x37\x00\x00\x41\x0f\x2e\x44\x24\x18\x75\x1b\x7a\x19\x48\x83\xbb\x08\x0a\x00\x00\x00\x74\x0f\x48\x89\xd9\x48\xb8\x60\x4e\x6f\x40\x01\x00\x00\x00\xff\xd0\x48\x83\xc4\x48\x41\x5c\x48\xb8\xee\x39\x7b\x40\x01\x00\x00\x00\xff\xe0\x90\x90\x90\x90\x90\x90\x90\x90\x90\xff\xff\xff\xff\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x02\x50\x03\x02\x04\x44\x00\x24\x00\x00\x00\x00\x00\x00\x00\x00\x29\x5c\x0f\x3e\x66\x66\x86\x3f\xb8\x1e\x05\x3f\x9a\x99\xb9\x3f\x17\xb7\x51\x39\x00\x00\x80\x3f\x9a\x99\x19\x3f\x00\x00\x20\x40\xff\xff\xff\x7f\xff\xff\xff\x7f\xff\xff\xff\x7f\xff\xff\xff\x7f\xec\x51\x38\xbd\x6f\x12\x03\x3d\x00\x00\xb4\x43\x00\x00\x34\x43\x00\x00\x34\xc3\x00\x00\x80\x3f\x00\x00\x00\x42\x0a\xd7\xa3\x3e\xcd\xcc\xcc\x3f\xcd\xcc\xcc\xbf\x00\x00\xc0\x41\x00\x00\xa8\x43\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x40\x41\x00\x00\x80\x3d\x00\x00\x00\x00\x00\x00\x00\x00\xff\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\xff\x00\x00\x00\x00\x00\x00\x00\xcd\xcc\xcc\x3d\x00\x00\x40\x3f\x66\x66\x7e\x3f\x00\x00\x00\x00\x00\x00\xa0\x40\x00\x00\xa0\x42\x5c\x8f\xc2\x3e\x00\x00\x60\x41\x00\x00\x60\xc1\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x4c\x8d\x15\xc9\xfe\xff\xff\x49\xbb\x55\x4e\x7a\x40\x01\x00\x00\x00\x4c\x39\x5c\x24\x58\x0f\x85\x8f\x00\x00\x00\x80\xbc\x24\x80\x00\x00\x00\x00\x0f\x85\x81\x00\x00\x00\x41\x83\xba\xf4\x00\x00\x00\x00\x7e\x77\x41\x0f\xb6\x87\x58\x24\x00\x00\x83\xf8\x15\x77\x6a\x41\x3b\x82\xf0\x00\x00\x00\x75\x61\x41\x80\xbf\xc8\x0a\x00\x00\x04\x75\x57\x41\xff\x8a\xf4\x00\x00\x00\x41\xff\x82\xe8\x00\x00\x00\x0f\x28\xcf\x4c\x89\xf9\x48\xb8\xc0\x7b\x6e\x40\x01\x00\x00\x00\xff\xd0\x4c\x8d\x15\x55\xfe\xff\xff\xf3\x0f\x59\xf6\xf3\x41\x0f\x59\xb2\xf8\x00\x00\x00\xf3\x41\x0f\x59\x82\xfc\x00\x00\x00\xf3\x41\x0f\x58\x82\x00\x01\x00\x00\xf3\x0f\x58\xc6\x49\xbb\x1c\x4c\x7b\x40\x01\x00\x00\x00\x41\xff\xe3\x41\x80\xfc\x02\x74\x16\x42\x8d\x04\x31\x99\x29\xd0\xd1\xf8\x49\xbb\x81\x4b\x7b\x40\x01\x00\x00\x00\x41\xff\xe3\x49\xbb\xa4\x4b\x7b\x40\x01\x00\x00\x00\x41\xff\xe3\x4c\x8b\xb4\x24\xf0\x00\x00\x00\x48\x8d\x8b\x90\x00\x00\x00\x9c\x41\x52\x41\x53\x48\x83\xec\x30\x0f\x11\x44\x24\x20\x0f\x11\x0c\x24\x0f\x11\x54\x24\x10\x4c\x8d\x15\xcf\xfd\xff\xff\x44\x0f\xb6\x9f\x58\x24\x00\x00\x41\x83\xfb\x15\x0f\x87\x67\x01\x00\x00\x45\x3b\x9a\xe0\x00\x00\x00\x0f\x85\x5a\x01\x00\x00\x49\xbb\x8e\x80\x79\x40\x01\x00\x00\x00\x4c\x39\x9c\x24\x10\x01\x00\x00\x75\x28\x4c\x8d\x9c\x24\xd0\x02\x00\x00\x4d\x39\xde\x0f\x85\x35\x01\x00\x00\x41\x83\xba\x04\x01\x00\x00\x00\x0f\x8e\x27\x01\x00\x00\x41\xff\x8a\x04\x01\x00\x00\xeb\x3e\x49\xbb\x46\xed\x84\x40\x01\x00\x00\x00\x4c\x39\x9c\x24\x10\x01\x00\x00\x0f\x85\x06\x01\x00\x00\x4c\x8d\x9c\x24\xa0\x01\x00\x00\x4d\x39\xde\x0f\x85\xf5\x00\x00\x00\x41\x83\xba\x20\x01\x00\x00\x00\x0f\x8e\xe7\x00\x00\x00\x41\xff\x8a\x20\x01\x00\x00\xf3\x41\x0f\x10\x06\x0f\x57\xd2\x0f\x2e\xc2\x0f\x82\xcf\x00\x00\x00\x41\x0f\x2e\x82\x98\x00\x00\x00\x0f\x87\xc1\x00\x00\x00\xf3\x41\x0f\x10\x8a\xe4\x00\x00\x00\x0f\x2e\xca\x0f\x82\xaf\x00\x00\x00\x41\x0f\x2e\x8a\x98\x00\x00\x00\x0f\x87\xa1\x00\x00\x00\xf3\x0f\x5c\xc8\x41\x0f\x2e\x8a\x9c\x00\x00\x00\x76\x09\xf3\x41\x0f\x5c\x8a\x98\x00\x00\x00\x41\x0f\x2e\x8a\xa0\x00\x00\x00\x73\x09\xf3\x41\x0f\x58\x8a\x98\x00\x00\x00\x0f\x28\xd1\x41\x0f\x54\x92\x80\x00\x00\x00\x41\x0f\x2e\x92\x08\x01\x00\x00\x72\x62\x41\x0f\x2e\x92\x0c\x01\x00\x00\x77\x58\xf3\x41\x0f\x59\x8a\x10\x01\x00\x00\xf3\x41\x0f\x5d\x8a\x14\x01\x00\x00\xf3\x41\x0f\x5f\x8a\x18\x01\x00\x00\xf3\x0f\x58\xc1\x41\x0f\x2e\x82\x98\x00\x00\x00\x72\x09\xf3\x41\x0f\x5c\x82\x98\x00\x00\x00\x0f\x57\xd2\x0f\x2e\xc2\x73\x09\xf3\x41\x0f\x58\x82\x98\x00\x00\x00\xf3\x41\x0f\x11\x06\x41\xff\x82\xec\x00\x00\x00\xf3\x41\x0f\x11\x8a\x1c\x01\x00\x00\x0f\x10\x0c\x24\x0f\x10\x54\x24\x10\x0f\x10\x44\x24\x20\x48\x83\xc4\x30\x41\x5b\x41\x5a\x9d\xff\x25\x00\x00\x00\x00\xef\xea\x84\x40\x01\x00\x00\x00\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\xf3\x44\x0f\x5e\xc9\x50\x83\x3d\x0f\x01\x00\x00\x00\x0f\x84\xe8\x00\x00\x00\x58\x48\x83\xec\x10\x0f\x11\x14\x24\x0f\x57\xc9\xf3\x44\x0f\x5f\xc9\xf3\x44\x0f\x5d\xc8\x50\x48\xb8\x87\x51\xaf\x41\x01\x00\x00\x00\x48\x39\x84\x24\xe0\x01\x00\x00\x75\x2b\x48\x2b\x84\x24\x80\x02\x00\x00\x3d\x06\xc9\x43\x01\x74\x5c\x3d\x5a\x38\x34\x01\x74\x55\x3d\x12\x35\x34\x01\x74\x4e\x3d\x2c\xe5\x34\x01\x74\x47\x3d\x91\xe4\x34\x01\x74\x40\x58\xff\x05\xb4\x00\x00\x00\x41\x0f\x28\xc9\xf3\x0f\x59\x0d\x94\x00\x00\x00\xf3\x0f\x58\x0d\x90\x00\x00\x00\xf3\x41\x0f\x59\xc9\xf3\x0f\x58\x0d\x87\x00\x00\x00\x41\x0f\x28\xd1\xf3\x41\x0f\x59\xd1\xf3\x41\x0f\x59\xd1\xf3\x0f\x59\xd1\x44\x0f\x28\xca\xeb\x2c\x58\xff\x05\x70\x00\x00\x00\x41\x0f\x28\xc9\xf3\x41\x0f\x59\xc9\x0f\x28\xd1\xf3\x0f\x58\xd1\xf3\x0f\x58\xd1\xf3\x41\x0f\x59\xc9\xf3\x0f\x5c\xd1\xf3\x0f\x5c\xd1\x44\x0f\x28\xca\x0f\x10\x14\x24\x48\x83\xc4\x10\xf3\x41\x0f\x5c\xc1\xf3\x46\x0f\x11\x0c\x83\xf3\x0f\x11\x04\x93\xff\x25\x00\x00\x00\x00\x1a\xee\xae\x41\x01\x00\x00\x00\x58\xff\x05\x26\x00\x00\x00\xeb\xd9\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x00\x00\xc0\x40\x00\x00\x70\xc1\x00\x00\x20\x41\x01\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\xcd\xcc\xcc\x3e\x9a\x99\x19\x3f\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\xf3\x44\x0f\x5e\xc9\x50\x83\x3d\xbf\xff\xff\xff\x00\x0f\x84\x05\x01\x00\x00\x58\x48\x83\xec\x10\x0f\x11\x14\x24\x0f\x57\xc9\xf3\x44\x0f\x5f\xc9\xf3\x44\x0f\x5d\xc8\x50\x48\xb8\x87\x51\xaf\x41\x01\x00\x00\x00\x48\x39\x84\x24\xe0\x01\x00\x00\x75\x2b\x48\x2b\x84\x24\x80\x02\x00\x00\x3d\x06\xc9\x43\x01\x74\x46\x3d\x5a\x38\x34\x01\x74\x3f\x3d\x12\x35\x34\x01\x74\x38\x3d\x2c\xe5\x34\x01\x74\x31\x3d\x91\xe4\x34\x01\x74\x2a\x58\xff\x05\x60\xff\xff\xff\x41\x0f\x28\xc9\xf3\x41\x0f\x59\xc9\x0f\x28\xd1\xf3\x0f\x58\xd1\xf3\x0f\x58\xd1\xf3\x41\x0f\x59\xc9\xf3\x0f\x5c\xd1\xf3\x0f\x5c\xd1\xeb\x3a\x58\xff\x05\x3a\xff\xff\xff\x41\x0f\x28\xc9\xf3\x0f\x59\x0d\x1a\xff\xff\xff\xf3\x0f\x58\x0d\x16\xff\xff\xff\xf3\x41\x0f\x59\xc9\xf3\x0f\x58\x0d\x0d\xff\xff\xff\x41\x0f\x28\xd1\xf3\x41\x0f\x59\xd1\xf3\x41\x0f\x59\xd1\xf3\x0f\x59\xd1\x83\x3d\xf8\xfe\xff\xff\x01\x75\x18\xf3\x0f\x59\x15\xfa\xfe\xff\xff\x41\x0f\x28\xc9\xf3\x0f\x59\x0d\xf2\xfe\xff\xff\xf3\x0f\x58\xd1\x44\x0f\x28\xca\x0f\x10\x14\x24\x48\x83\xc4\x10\xf3\x41\x0f\x5c\xc1\xf3\x46\x0f\x11\x0c\x83\xf3\x0f\x11\x04\x93\xff\x25\x00\x00\x00\x00\x1a\xee\xae\x41\x01\x00\x00\x00\x58\xeb\xdf"
local guards={{0x7b05f0,"\x48\x8b\xc4\x55\x53\x56\x57\x41\x54\x41"},{0x1af3330,"\x40\x53\x48\x83\xec\x50\x44\x88\x44\x24"},{0x6f4e60,"\xf3\x0f\x11\x89\x58\x37\x00\x00\x41\x83"},{0x1eb35a0,"\x48\x89\x5c\x24\x08\x57\x48\x83\xec\x60"},{0x1eb3ae0,"\x83\x79\x08\x01\x75\x07\xc7\x41\x08\x02"},{0x7b39ee,"\xe9\xf9\x00\x00\x00\x4c\x8d\x4c\x24\x30"},{0x7b3aec,"\x48\x8b\xd3\x48\x8b\xcf\xe8\x19\x15\x01"},{0x7a4e3d,"\x48\x8b\x4d\x5f\x44\x8b\xc0\x44\x0f\xb6\xce\xc6\x44\x24\x20\x00\x49\x8b\xd7\xe8\x0b\xfc\x00\x00"},{0x7b4a60,"\x48\x89\x5c\x24\x08\x48\x89\x6c\x24\x10\x48\x89\x74\x24\x18\x48\x89\x7c\x24\x20\x41\x54\x41\x56\x41\x57\x48\x83\xec\x40\x48\x8b\x8a\x08\x0a\x00\x00\x45\x0f\xb6\xe1\x0f\x29\x74\x24\x30\x41\x0f\xb6\xf0\x0f\x29\x7c\x24\x20\x4c\x8b\xfa\xe8\xe1\xe6\x33\x01\xba\x17\x00\x00\x00\x49\x8b\xcf\x0f\x28\xf8\xe8\xb1\x1b\xf3\xff\xba\x19\x00\x00\x00\x49\x8b\xcf\x8b\xe8\xe8\xa2\x1b\xf3\xff\x49\x8b\x97\xb8\x0a\x00\x00\x49\x8d\x8f\xb8\x0a\x00\x00\x44\x8b\xf0\xff\x52\x08\x49\x8b\x97\xb8\x0a\x00\x00\x49\x8d\x8f\xb8\x0a\x00\x00\x8b\xd8\xff\x12\x48\x8b\x0d\xdd\xf2\xf3\x02\x8b\xd3\xe8\xfe\x3e\x29\x00\x48\x85\xc0\x74\x21\x48\x8b\xc8\xe8\xc1\x36\x2a\x00\x3c\x14\x77\x15\x8d\x48\xec\x83\xc5\xec\x0f\xb6\xc0\x40\x02\xf1\x03\xe8\x41\x83\xc6\xec\x44\x03\xf0\x0f\x28\xcf\x49\x8b\xcf\xe8\x9d\x30\xf3\xff\xf3\x0f\x10\x05\x01\x73\xde\x01\xf3\x0f\x10\x15\x99\xfd\xe0\x01\xf3\x0f\x10\x0d\xe1\x62\xdb\x01\xf3\x0f\x10\x1d\xb9\x67\xe1\x01\x40\x0f\xb6\xce\x8d\x04\x29\x99\x2b\xc2\xd1\xf8\x66\x0f\x6e\xf0\x0f\x5b\xf6\x0f\x2f\xc6\x72\x05\x0f\x57\xf6\xeb\x12\x0f\x2f\xf2\x72\x05\x0f\x28\xf1\xeb\x08\xf3\x0f\x5c\xf0\xf3\x0f\x5e\xf3"},{0x7b4b81,"\x66\x0f\x6e\xf0\x0f\x5b\xf6\x0f\x2f\xc6\x72\x05\x0f\x57\xf6\xeb\x12\x0f\x2f\xf2\x72\x05\x0f\x28\xf1\xeb\x08\xf3\x0f\x5c\xf0\xf3\x0f\x5e\xf3\x80\xbc\x24\x80\x00\x00\x00\x00\x74\x19\x0f\x28\xcf\x49\x8b\xcf\xe8\x07\x30\xf3\xff\xf3\x0f\x58\x05\x93\x6c\xe3\x01\xf3\x0f\x59\xf6\xeb\x49\xf3\x0f\x59\xf6\x41\x80\xfc\x02\x74\x15\xf3\x0f\x59\x35\x9f\x39\xde\x01\xf3\x0f\x58\x35\x43\x65\xdf\x01\x0f\x28\xc6\xeb\x36\x0f\x28\xcf\x49\x8b\xcf\xe8\xcf\x2f\xf3\xff\xf3\x0f\x59\x05\xdb\x71\xde\x01\x0f\x28\xce\xf3\x0f\x59\x0d\x2c\x6c\xe3\x01\xf3\x0f\x58\x0d\x18\x65\xdf\x01\xf3\x0f\x58\xc1\xf3\x0f\x59\x35\xe8\x35\xdd\x01\xf3\x0f\x58\xc6\x48\x8b\x5c\x24\x60\x48\x8b\x6c\x24\x68\x48\x8b\x74\x24\x70\x48\x8b\x7c\x24\x78\x0f\x28\x74\x24\x30\x0f\x28\x7c\x24\x20\x48\x83\xc4\x40\x41\x5f\x41\x5e\x41\x5c\xc3"},{0x6e7bc0,"\xf3\x0f\x10\x05\xb0\x63\xef\x01\x0f\x2f\xc1\x72\x05\x0f\x57\xc9\xeb\x1f\x0f\x2f\x0d\xa7\x63\xef\x01\x72\x0a\xf3\x0f\x10\x0d\x39\x32\xe8\x01\xeb\x0c\xf3\x0f\x5c\xc8\xf3\x0f\x5e\x0d\x27\xce\xef\x01\xf3\x0f\x59\x0d\x47\x95\xea\x01\xf3\x48\x0f\x2c\xc1\x83\xf8\x1e\x7e\x07\xb8\x1e\x00\x00\x00\xeb\x07\x33\xc9\x85\xc0\x0f\x48\xc1\x48\x8d\x0d\x78\xbb\xef\x01\xf3\x0f\x10\x04\x81\xf3\x0f\x59"},{0x797ff9,"\x48\x89\x84\x24\xc8\x01\x00\x00"},{0x79800f,"\x8b\x7b\x14\x8b\xd7\x48\x8b\xce\xe8\x54\x4f\x2d\x00\x4c\x8b\xc0"},{0x84eae0,"\x4c\x8b\xb4\x24\xf0\x00\x00\x00\x48\x8d\x8b\x90\x00\x00\x00\x49\x3b\xce\x74\x05\x41\x8b\x06\x89\x01\xf3\x41\x0f\x10\x0e\xf3\x0f\x5c\xce"},{0x84ecbd,"\x8b\xf8\x48\x8b\xf2\x48\x8b\xe9\x49\x8d\x43\x20\x49\x89\x43\xf0\xf3\x41\x0f\x10\x01\xf3\x41\x0f\x11\x43\x20\x48"},{0x84ed2b,"\x48\x8d\x84\x24\x88\x00\x00\x00\x48\x89\x44\x24\x20\x4c\x8b\xc7\x48\x8b\xd6\x48\x8b\xcd\xe8\xea\xfb\xff\xff"},{0x798001,"\xf3\x0f\x10\x43\x0c\xf3\x0f\x11\x84\x24\xb8\x01\x00\x00"},{0x798071,"\x48\x8d\x84\x24\xb8\x01\x00\x00\x48\x89\x44\x24\x20\x4c\x8b\xc6\x49\x8b\xd5\x48\x8d\x4c\x24\x70\xe8\xa2\x68\x0b\x00"},{0x84e930,"\x48\x8b\xc4\x48\x89\x58\x10\x55\x56\x57\x41\x54\x41\x55\x41\x56\x41\x57\x48\x81\xec\x90\x00\x00\x00\x49\x8b\xf0\x0f\x29\x70\xb8\x48\x8b\xfa"}}
local data,enabled,last,prev,noted=nil,true,-1,nil,0
local blend_data,blend_mode,blend_site=nil,0,nil
local blend_names={[0]="OFF",[1]="HYBRID",[2]="CLASSIC"}
local blend_orig="\xf3\x44\x0f\x5e\xc9\xf3\x41\x0f\x5c\xc1\xf3\x46\x0f\x11\x0c\x83\xf3\x0f\x11\x04\x93"
local blend_guards={{0x1aee840,"\x4c\x8b\xdc\x49\x89\x5b\x20\x55\x56\x57\x49\x8d\xab\x38\xff\xff\xff\x48\x81\xec\xb0\x01\x00\x00"},{0x1af5100,"\x4c\x8b\xdc\x57\x48\x81\xec\x90\x00\x00\x00\x41\x0f\x29\x73\xe8"},{0x1af5182,"\xe8\xb9\x96\xff\xff"},{0x6b887c,"\xe8\x7f\xc8\x43\x01"},{0x7b1928,"\xe8\xd3\x37\x34\x01"},{0x7b1c70,"\xe8\x8b\x34\x34\x01"},{0x7a6c56,"\xe8\xa5\xe4\x34\x01"},{0x7a6cf1,"\xe8\x0a\xe4\x34\x01"}}
local function body(m,o,vt,bias)
    local p=m+o
    if r_u64(p)~=(_fl27_dyn_base() + 0x0000000)+vt then return end
    local a=r_u64(p+16)
    if a<65536 then return end
    local b=r_u64(a+16)
    if b>=65536 then return b+bias end
end
local function owner(ctx)
    if not enabled or ctx.fhe_coach37 or not ctx.home_team or not ctx.away_team then return end
    local m=r_u64((_fl27_dyn_base() + 0x36f3dc8))
    if m<65536 then return end
    local mi=body(m,0x258,0x25969b8,8)
    if not mi or r_i32(mi+0x116c)~=1 then return end
    local tick=r_i32(mi+0x1198)
    local ai=body(m,0x2950,0x259d590,8)
    local c=body(m,0x168,0x2597558,4)
    if not ai or not c then return end
    local raw=memory.read(ai+0x2601c,4)
    if not raw or #raw~=4 then return end
    local id=memory.unpack("i32",raw)
    if id~=-1 and id~=255 and (id<0 or id>21) then return end
    local b=memory.read(c,24*116)
    if not b or #b~=24*116 then return end
    local assigned,humans=nil,0
    for j=0,23 do
        local off=j*116
        local side=b:byte(off+1)
        if (side==0 or side==2) and b:byte(off+14)==0
            and (b:byte(off+4)~=0 or b:sub(off+17,off+20)~="\xff\xff\xff\xff") then
            humans=humans+1
            local player=memory.unpack("i32",b:sub(off+33,off+36))
            if player>=0 and player<=21 and side==(player<11 and 0 or 2) then assigned=player end
        end
    end
    if assigned and humans==1 and r_i32(mi+0x1198)==tick then
        local free=id==255 or id==-1
        return assigned,tick,id==assigned,free or ((id<11)==(assigned<11))
    end
end
-- This build is for a single human using XInput slot 0, as in the recorded match.
local xi,pad
local function setup_input()
    ffi.cdef[[unsigned long __stdcall XInputGetState(unsigned long, void *);]]
    xi=ffi.load("xinput1_4")
    pad=ffi.new("int16_t[8]")
    return xi.XInputGetState~=nil
end
local function read_input()
    if xi.XInputGetState(0,pad)~=0 then return end
    local x,y,rx,ry=pad[4],pad[5],pad[6],pad[7]
    if rx*rx+ry*ry>7800*7800 then return end
    local t=math.min(1,math.sqrt(x*x+y*y)/32767)
    local angle=t>0.15 and (math.atan2(x,-y)*(180/math.pi))%360 or 0
    return math.max(0,(t-0.15)/0.85),angle
end
local low,launch,oldangle,hold,bursts,brakes
bursts,brakes=0,0
local reception=true -- T isolates the two directional first-touch queries
local owned,previousAngle,grace
local seenP,seenT=0,0
local function clear_requests()
    memory.write(data+4,u32_b(0))
    memory.write(data+244,u32_b(0))
    memory.write(data+260,u32_b(0))
    memory.write(data+288,u32_b(0))
end
local function release()
    clear_requests()
    memory.write(data,u32_b(255))
    memory.write(data+224,u32_b(255))
    memory.write(data+240,u32_b(255))
    last,prev,low,launch,oldangle,hold=-1,nil,nil,nil,nil,nil
    previousAngle,owned,grace=nil,nil,nil
end
local function update(ctx)
    local id,t,possess,friendly=owner(ctx)
    if not id then if last~=-1 then release() end return end
    if id==last and t==prev and owned==possess then return end
    if last~=id or not prev or t<prev or t-prev>2 then
        release()
        last=id
    end
    clear_requests()
    if owned~=possess then
        -- Keep native pace through the handoff, including late player switches.
        grace=t+4
        owned,low,launch,oldangle,hold=possess,nil,nil,nil,nil
    end
    local tilt,angle=read_input()
    if not tilt then release() return end
    local stable=previousAngle and prev and t==prev+1 and math.abs((angle-previousAngle+180)%360-180)<=12
    prev=t
    previousAngle=tilt>=0.32 and angle or nil
    -- Only the selected human can submit a reception target. Never edit the ball.
    if reception and friendly and previousAngle and stable and (not possess or t<grace) then
        memory.write(data+224,u32_b(id)..f32_b(angle))
        memory.write(data+260,u32_b(2))
        memory.write(data+288,u32_b(2))
    end
    if not possess then
        memory.write(data,u32_b(255))
        return
    end
    if tilt>0 then
        memory.write(data+240,u32_b(id))
        memory.write(data+244,u32_b(2))
    end
    if tilt<=0.24 then low=t launch=nil end
    if tilt==0 then
        if oldangle then brakes=brakes+1 end
        oldangle,hold=nil,nil
        memory.write(data+4,u32_b(0))
        return
    end
    -- Do not carry an animation slowdown into a hard cut or a first touch.
    if oldangle and math.abs((angle-oldangle+180)%360-180)>20 then
        hold=t+2
        launch,low=nil,nil
    end
    oldangle=angle
    if t<grace or (hold and t<hold) then memory.write(data+4,u32_b(0)) return end
    if low and t-low<=5 and tilt>=0.80 then
        launch,low=t,nil
        bursts=bursts+1
    end
    -- Full tilt keeps 0.1 cruise rates. A quick push from rest returns to
    -- native speed for four ticks and settles back over the following four.
    local burst=launch and math.max(0,math.min(1,(launch+7-t)/4)) or 0
    burst=burst*math.min(1,tilt/0.80)
    -- 6-gear manual analog curve with gentle detent plateaus inside [0.52, 1.45]:
    -- G1(0.00-0.16):0.530-0.560 G2(0.16-0.34):0.560-0.650 G3(0.34-0.54):0.650-0.750
    -- G4(0.54-0.74):0.750-0.860 G5(0.74-0.92):0.860-0.935 G6(0.92-1.00):0.935-0.952
    local gears={0.00,0.530, 0.16,0.560, 0.34,0.650, 0.54,0.750, 0.74,0.860, 0.92,0.935, 1.00,0.952}
    local jog=0.952
    for gi=1,11,2 do
        local t0,v0,t1,v1=gears[gi],gears[gi+1],gears[gi+2],gears[gi+3]
        if tilt<=t1 then
            local u=math.max(0,math.min(1,(tilt-t0)/(t1-t0)))
            -- Soft detent: slight plateau near gear center, strictly monotonic (slope >= 0.45)
            local s=u+0.09*math.sin(2*math.pi*u)
            jog=v0+(v1-v0)*math.max(0,math.min(1,s))
            break
        end
    end
    local sprint=0.72+0.28*(tilt^1.3)
    jog=jog+(1-jog)*burst
    sprint=sprint+(1-sprint)*burst
    memory.write(data+4,u32_b(0))
    memory.write(data+192,f32_b(jog)..f32_b(sprint-jog)..f32_b(angle)..f32_b(tilt))
    memory.write(data,u32_b(id))
    memory.write(data+4,u32_b(2))
end
function M.display_frame(ctx)
    update(ctx)
    local n=r_u32(data+40)
    local k=r_u32(data+232)
    local h=r_u32(data+236)
    if n>=noted+120 or (noted==0 and n>0) or (seenP==0 and k>0) or (seenT==0 and h>0) then
        seenP,seenT=k,h
        noted=n
        log(string.format("Analog Carry samples %d pace %d turns %d | predictions %d touch biases %d | pushes %d releases %d | blend C:%d Q:%d",n,r_u32(data+44),r_u32(data+48),r_u32(data+232),r_u32(data+236),bursts,brakes,blend_data and r_u32(blend_data+16) or 0,blend_data and r_u32(blend_data+20) or 0))
    end
end
function M.key_down(ctx,k)
    if k==0x54 then
        reception=not reception
        -- Clear only the two pending reception packets, even between updates.
        memory.write(data+260,u32_b(0))
        memory.write(data+288,u32_b(0))
        memory.write(data+224,u32_b(255))
        return true
    end
    if k==0x41 then enabled=not enabled release() return true end
    if k==0x42 and blend_data then
        blend_mode=(blend_mode+1)%3
        memory.write(blend_data+12,u32_b(blend_mode))
        log(string.format("Analog Carry Blend mode -> %s",blend_names[blend_mode]))
        return true
    end
end
local dt18_ac = { logged = false, label = "" }
local function dt18_obj_ac(idx)
    if idx < 0 or idx >= 234 then return nil end
    local mgr = r_u64((_fl27_dyn_base() + 0x37f4808))
    if mgr < 65536 then return nil end
    local tbl = r_u64(mgr)
    if tbl < 65536 then return nil end
    local ent = r_u64(tbl + idx * 8)
    if ent < 65536 then return nil end
    local obj = r_u64(ent + 8)
    if obj < 65536 then return nil end
    return obj
end
local function poll_dt18_ac() do return "" end -- crash test: dt18 readout off
    local dr = dt18_obj_ac(42) -- player/dribble
    local pg = dt18_obj_ac(53) -- player/passget
    if not dr or not pg then return "" end
    local runA = r_f32(dr + 0x10)
    local stopA = r_f32(dr + 0x14)
    local keepT = r_f32(dr + 0x38)
    local bb = memory.read(dr + 0x09, 1)
    local jb = memory.read(dr + 0x35, 1)
    local nt = r_f32(pg + 0x70)
    if not runA or not stopA or not keepT or not nt then return "" end
    dt18_ac.label = string.format("dr=%.0f/%.0f keep=%.2fs nt=%.0f", runA, stopA, keepT, nt)
    if not dt18_ac.logged then
        dt18_ac.logged = true
        log(string.format("Analog Carry live dt18: dribble run->dash=%.1f stop->dash=%.1f stickKeep=%.2fs burst=%d slowJog=%d | passget neutralTrapAutoFront=%.1f",
            runA, stopA, keepT, bb and bb:byte(1) or -1, jb and jb:byte(1) or -1, nt))
    end
    return dt18_ac.label
end
function M.overlay_on(ctx)
    local status=xi.XInputGetState(0,pad)==0 and "Pad 1" or "Pad 1 disconnected"
    local bs=blend_site and blend_names[blend_mode] or "N/A"
    local dt=poll_dt18_ac()
    return string.format("Analog Carry 0.4.1 | A %s | B Blend %s | T receive %s | %s%s | samples %d | pace %d | turns %d | pred %d touch %d | push %d rel %d | C:%d Q:%d",enabled and "ON" or "OFF",bs,reception and "ON" or "OFF",status,dt~="" and (" | "..dt) or "",r_u32(data+40),r_u32(data+44),r_u32(data+48),r_u32(data+232),r_u32(data+236),bursts,brakes,blend_data and r_u32(blend_data+16) or 0,blend_data and r_u32(blend_data+20) or 0)
end
function M.init(ctx)
    if get_base()~=(_fl27_dyn_base() + 0x0000000) then log("Analog Carry inactive: signature") return end
    for _,v in ipairs(sites) do
        if memory.read(v[1],#v[2])~=v[2] then log("Analog Carry inactive: site busy") return end
    end
    for _,g in ipairs(guards) do
        if memory.read((_fl27_dyn_base() + 0x0000000)+g[1],#g[2])~=g[2] then log("Analog Carry inactive: build") return end
    end
    if not ensure_ffi() then log("Analog Carry inactive: no FFI") return end
    local ok,available=pcall(setup_input)
    if not ok or not available then log("Analog Carry inactive: XInput unavailable") return end
    local p=to_num(ffi.C.VirtualAlloc(nil,4096,0x3000,0x40))
    if not p or p<65536 then return end
    memory.write(p,bytes)
    if memory.read(p,#bytes)~=bytes then log("Analog Carry inactive: payload") return end
    data=p+1072
    local function install()
        for _,v in ipairs(sites) do
            if memory.read(v[1],#v[2])~=v[2] then return false end
            v[4]="\xff\x25\0\0\0\0"..u64_b(p+v[3])
            memory.write(v[1],v[4])
            if memory.read(v[1],14)~=v[4] then return false end
        end
        return true
    end
    local ok,applied=pcall(install)
    if not ok or not applied then
        for i=#sites,1,-1 do
            local v=sites[i]
            if v[4] and memory.read(v[1],14)==v[4] then memory.write(v[1],v[2]:sub(1,14)) end
        end
        log("Analog Carry inactive: install failed")
        return
    end
    local b_ok=(memory.read((_fl27_dyn_base() + 0x1aeee05),#blend_orig)==blend_orig)
    if b_ok then
        for _,g in ipairs(blend_guards) do
            if memory.read((_fl27_dyn_base() + 0x0000000)+g[1],#g[2])~=g[2] then b_ok=false break end
        end
    end
    if b_ok then
        local b_jmp="\xff\x25\0\0\0\0"..u64_b(p+2400)..string.rep("\x90",7)
        memory.write((_fl27_dyn_base() + 0x1aeee05),b_jmp)
        if memory.read((_fl27_dyn_base() + 0x1aeee05),#b_jmp)==b_jmp then
            blend_data=p+2336
            blend_site=(_fl27_dyn_base() + 0x1aeee05)
            memory.write(blend_data+12,u32_b(blend_mode))
        else
            memory.write((_fl27_dyn_base() + 0x1aeee05),blend_orig)
        end
    end
    ctx.register("display_frame",M.display_frame)
    ctx.register("overlay_on",M.overlay_on)
    ctx.register("key_down",M.key_down)
    pcall(poll_dt18_ac)
    log(string.format("Analog Carry 0.4.1 (6-gear, 0.52 floor) active | XInput 0 | Blend %s",blend_site and blend_names[blend_mode] or "inactive"))
end
return M

end
local _ok_1, _mod_1 = _safe_call(_load_sub_1)
if not _ok_1 then log('[Fox_CarryLab.lua] Failed to load Fox_AnalogCarry: ' .. tostring(_mod_1)) end

-- ================================================================
-- SUBMODULE 2: Fox_CPUCarryLab.lua
-- ================================================================
local function _load_sub_2()
-- CPU Carry Lab 0.5.0 (merged Fox_AdaptiveCPU 0.1.1 + HoldScan/SlowTurn/SeqGear), FL27 EF263E8533D7.
-- Keys: K carry mode | J HoldScan | L ST+SG/ST/OFF | F Adaptive CPU ON/OFF | G outside-box Tackle ON/OFF.
-- HoldScan + SlowTurn + SeqGear share 0x2130D12 (disjoint from 0x2130E7D):
-- HoldScan -> sub=2; SlowTurn steps down before cuts; SeqGear caps upward shifts to +1 gear per 10t.
local M={}
local base = _fl27_dyn_base()
local ffi=_G.ffi or ffi
local memory=_G.memory or memory
local pcall=pcall or _G.pcall or function(f,...) return true,f(...) end
local addr=base+0x2130e7d
local orig="\x41\x0f\x11\x45\x00\xf2\x41\x0f\x10\x4e\x10\xf2\x41\x0f\x11\x4d\x10\x41\x8b\x46\x18\x41\x89\x45\x18"
local code="\x41\x52\x4c\x8d\x15\xde\x01\x00\x00\x9c\x41\x50\x41\x51\x50\x48\x83\xec\x10\x0f\x11\x14\x24\x45\x8b\x42\x10\x41\xf7\xc0\x01\x00\x00\x00\x0f\x85\x7e\x01\x00\x00\x4d\x8b\x4a\x08\x4d\x8b\x09\x4d\x85\xc9\x0f\x84\x6e\x01\x00\x00\x49\x8b\x81\x70\x02\x00\x00\x48\x85\xc0\x0f\x84\x5e\x01\x00\x00\x49\x3b\x42\x18\x0f\x85\x54\x01\x00\x00\x83\xb8\x6c\x11\x00\x00\x01\x0f\x85\x47\x01\x00\x00\x8b\x80\x98\x11\x00\x00\x41\x2b\x42\x14\x83\xf8\x02\x0f\x87\x34\x01\x00\x00\x48\x8b\x06\x8b\x00\x83\xf8\x15\x0f\x87\x26\x01\x00\x00\x41\x3b\x42\x20\x0f\x85\x1c\x01\x00\x00\x4d\x8b\x89\x68\x29\x00\x00\x4d\x85\xc9\x0f\x84\x0c\x01\x00\x00\x41\x39\x81\x1c\x60\x02\x00\x0f\x85\xff\x00\x00\x00\x45\x3b\x42\x10\x0f\x85\xf5\x00\x00\x00\x41\xff\x42\x40\x41\x83\x7d\x00\x04\x75\x1a\x41\x8b\x45\x08\x83\xf8\x2c\x0f\x83\xdd\x00\x00\x00\x41\xff\x84\x82\x80\x00\x00\x00\xe9\xd0\x00\x00\x00\x4d\x39\xf5\x0f\x84\xc7\x00\x00\x00\x41\x83\x7d\x00\x03\x0f\x85\xbc\x00\x00\x00\x41\x8b\x45\x08\x83\xe8\x04\x83\xf8\x02\x0f\x87\xac\x00\x00\x00\x41\xff\x42\x44\x83\xbf\xb4\x02\x00\x00\x00\x0f\x85\x9b\x00\x00\x00\x4c\x8b\x4e\x30\x4d\x85\xc9\x0f\x84\x8e\x00\x00\x00\x41\x83\x79\x08\x03\x0f\x85\x83\x00\x00\x00\x41\x8b\x42\x24\x83\xf8\x0b\x74\x05\x83\xf8\x0e\x75\x75\xf3\x41\x0f\x10\x55\x0c\xf3\x41\x0f\x5c\x52\x28\x66\x41\x0f\x7e\xd1\x41\x81\xe1\xff\xff\xff\x7f\x41\x81\xf9\x00\x00\xc8\x41\x76\x12\x41\x81\xf9\x00\x80\xa7\x43\x72\x4b\x41\x81\xf9\x00\x00\xb4\x43\x77\x42\x45\x3b\x42\x10\x75\x3c\x45\x3b\x42\x4c\x74\x36\x45\x89\x42\x4c\x41\xff\x42\x48\x41\x83\x7a\x2c\x01\x75\x27\x41\xc7\x45\x00\x04\x00\x00\x00\x41\x89\x45\x08\x66\x41\xc7\x45\x10\x00\x00\x83\xf8\x0b\x75\x0b\x41\xc6\x45\x11\x01\x41\xff\x42\x50\xeb\x04\x41\xff\x42\x54\x0f\x10\x14\x24\x48\x83\xc4\x10\x58\x41\x59\x41\x58\x9d\x41\x5a\xff\x25\x2b\x00\x00\x00"
local hs_addr=base+0x2130d12
local hs_orig="\x83\xeb\x03\x0f\x84\xf8\x00\x00\x00\x83\xeb\x01\x0f\x84\xa8\x00\x00\x00"
local hs_code="\x41\x52\x4c\x8d\x15\xf7\x02\x00\x00\x9c\x41\x50\x41\x51\x41\x53\x50\x48\x83\xec\x20\xf3\x0f\x7f\x04\x24\xf3\x0f\x7f\x4c\x24\x10\x41\xff\x42\x70\x83\xfb\x02\x75\x09\x41\xff\x42\x74\xe9\x41\x02\x00\x00\x83\xfb\x03\x75\x06\x41\xff\x42\x78\xeb\x20\x83\xfb\x04\x75\x06\x41\xff\x42\x7c\xeb\x15\x83\xfb\x05\x75\x09\x41\xff\x82\x80\x00\x00\x00\xeb\x07\x41\xff\x82\x84\x00\x00\x00\x45\x8b\x42\x20\x41\xf7\xc0\x01\x00\x00\x00\x0f\x85\x05\x02\x00\x00\x4d\x8b\x4a\x00\x4d\x8b\x09\x4d\x85\xc9\x0f\x84\xf5\x01\x00\x00\x49\x8b\x81\x70\x02\x00\x00\x48\x85\xc0\x0f\x84\xe5\x01\x00\x00\x49\x3b\x42\x28\x0f\x85\xdb\x01\x00\x00\x83\xb8\x6c\x11\x00\x00\x01\x0f\x85\xce\x01\x00\x00\x8b\x80\x98\x11\x00\x00\x41\x89\xc1\x41\x2b\x42\x24\x83\xf8\x02\x0f\x87\xb8\x01\x00\x00\x48\x85\xf6\x0f\x84\xaf\x01\x00\x00\x48\x8b\x06\x48\x85\xc0\x0f\x84\xa3\x01\x00\x00\x8b\x00\x41\x89\xc3\x41\x3b\x42\x30\x0f\x85\x94\x01\x00\x00\x45\x3b\x42\x20\x0f\x85\x8a\x01\x00\x00\x48\x85\xff\x74\x0a\x8b\x87\xa0\x02\x00\x00\x41\x89\x42\x60\x41\x83\x7a\x38\x01\x75\x1d\x41\x83\x7a\x34\x01\x75\x16\x83\xfb\x04\x77\x11\x41\xff\x82\x88\x00\x00\x00\xbb\x02\x00\x00\x00\xe9\x42\x01\x00\x00\x41\x83\x7a\x40\x01\x0f\x85\xd0\x00\x00\x00\x83\xfb\x04\x0f\x82\xc7\x00\x00\x00\x41\x83\x7a\x48\x01\x75\x19\xbb\x03\x00\x00\x00\x41\xff\x82\x94\x00\x00\x00\x41\xc7\x42\x68\x03\x00\x00\x00\xe9\x0e\x01\x00\x00\x41\x83\x7a\x44\x01\x0f\x85\x9c\x00\x00\x00\x48\x85\xff\x0f\x84\x93\x00\x00\x00\xf3\x0f\x10\x87\xa0\x02\x00\x00\xf3\x41\x0f\x5c\x42\x3c\xf3\x41\x0f\x10\x4a\x58\x41\xb8\x03\x00\x00\x00\x41\x0f\x2f\x42\x54\x76\x0f\xf3\x0f\x5c\xc1\x41\xff\xc8\x75\xf0\x41\xb8\x03\x00\x00\x00\x41\x0f\x2f\x42\x6c\x73\x09\xf3\x0f\x58\xc1\x41\xff\xc8\x75\xf0\x41\x0f\x54\x82\xa0\x00\x00\x00\xf3\x41\x0f\x11\x42\x64\x41\x0f\x2f\x42\x50\x72\x1d\xbb\x03\x00\x00\x00\x41\xff\x82\x90\x00\x00\x00\x45\x89\x4a\x5c\x41\xc7\x42\x68\x02\x00\x00\x00\xe9\x88\x00\x00\x00\x41\x0f\x2f\x42\x4c\x72\x1a\x83\xfb\x05\x72\x15\xff\xcb\x41\xff\x82\x8c\x00\x00\x00\x45\x89\x4a\x5c\x41\xc7\x42\x68\x01\x00\x00\x00\x41\x83\xba\xb0\x00\x00\x00\x01\x75\x72\x45\x3b\x9a\xc4\x00\x00\x00\x75\x54\x45\x8b\x82\xb4\x00\x00\x00\x41\x83\xf8\x02\x72\x47\x41\x83\xf8\x06\x77\x41\x44\x89\xc8\x41\x2b\x82\xb8\x00\x00\x00\x3d\x2c\x01\x00\x00\x77\x30\x44\x39\xc3\x74\x40\x72\x29\x41\x3b\x82\xbc\x00\x00\x00\x73\x0c\x44\x89\xc3\x41\xff\x82\xc0\x00\x00\x00\xeb\x29\x41\xff\xc0\x44\x39\xc3\x76\x0c\x44\x89\xc3\x41\xff\x82\xc0\x00\x00\x00\xeb\x00\x41\x89\x9a\xb4\x00\x00\x00\x45\x89\x8a\xb8\x00\x00\x00\x45\x89\x9a\xc4\x00\x00\x00\xf3\x0f\x6f\x04\x24\xf3\x0f\x6f\x4c\x24\x10\x48\x83\xc4\x20\x58\x41\x5b\x41\x59\x41\x58\x9d\x41\x5a\x83\xeb\x03\x75\x06\xff\x25\x71\x00\x00\x00\x83\xeb\x01\x75\x06\xff\x25\x6e\x00\x00\x00\xff\x25\x70\x00\x00\x00"
local mem,hs_mem,hook,hs_hook,read
local DEFAULT_MODE=3 -- Both at module load and on each new fixture
local mode,seq,hs_seq=DEFAULT_MODE,0,0
local hs_enabled=true
local st_enabled,sg_enabled=true,true
local ST_MOD_DEG,ST_SHARP_DEG,ST_RELEASE_DEG,SG_STEP_CD=32.0,55.0,22.0,10
local modes={[0]="Trace","Body fake","Burst","Both"}
local function ensure_ffi()
    if not ffi and require then ffi=require("ffi") end
    if not ffi then return false end
    pcall(ffi.cdef,[[void* VirtualAlloc(void*,size_t,uint32_t,uint32_t);]])
    return true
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

local function bounded(v,max)
    if v and v>=0 and v<=max then return v end
end
local function team(m,i)
    local r=body(m,0x1910+40*i,0x2596cd8,4,true)
    if not r then return {} end
    local d=read(r+0x254,1)
    return {r=r,w=r-4+0xc148,dir=d and d:byte(1),level=bounded(num(r+0xb8a4),4),
        plan=bounded(num(r+0x8e08),2)}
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
    return read(base+0x7a4e50,5)=="\xe8\x0b\xfc\x00\x00"
end
local function controllers(m)
    local c=body(m,0x168,0x2597558,4)
    local b=c and read(c,24*116)
    if not b then return end
    local skip={}
    for j=0,23 do
        local off=j*116
        local side=b:byte(off+1)
        if b:byte(off+14)==0 and (b:byte(off+4)~=0 or integer(b,off+16)~=-1) then
            if side==0 or side==2 then
                skip[side==0 and "home" or "away"]=true
            elseif side~=1 then return end
        end
    end
    return skip
end

local function pack(x) return memory.pack("u32",x) end
local function q(x) return memory.pack("u64",x) end
local function dist(x,z) return math.sqrt(x*x+z*z) end
-- These are local experimental values. No assumption that a modder's grades are stock.
local function choose(x,z,ux,uz,speed,sign,d,pace,acc,opps)
    local score=math.floor((d+pace+acc)/3+0.5)
    local tier=score>=88 and 4 or score>=83 and 3 or score>=78 and 2 or 1
    if x*sign< -14 or x*sign>36 or speed<0.035 or ux*sign<0.18 then return 0 end
    local close,marked,blocked,race=0,false,false,true
    local space=({15,12,10,8})[tier]
    local step=4.8
    local gx,gz=x+step*ux,z+step*uz
    if math.abs(gx)>49 or math.abs(gz)>32 then return 0 end
    local velocity=math.min(8.5,math.max(4.3,speed*54)+0.035*(acc-60))
    for _,p in ipairs(opps) do
        local dx,dz=p.x-x,p.z-z
        local a,l=ux*dx+uz*dz,math.abs(dx*uz-dz*ux)
        local gap=dist(dx,dz)
        if gap<3.6 then close=close+1 end
        if gap>=1.45 and gap<=3.7 and a>=0.55 and l>=0.6 and l<=2.6 then marked=true end
        if a>=0 and a<space and l<2.7+a*0.12 then blocked=true end
        -- Estimate the race at the projected next touch, with a conservative rival speed.
        if dist(p.x-gx,p.z-gz)/8.3 < step/velocity+0.12 then race=false end
    end
    if marked and close<=1 and d>=83 and score>=80 and speed<0.134 then return 11 end
    if not blocked and race and close==0 and speed>=0.079 and ux*sign>0.5 then return 14 end
    return 0
end
local prev,lastTry,lastTick,matchPtr,summary,seenSeq
local hs_active,hs_until,hs_last_end,hs_turn,hs_prev_ang,hs_prev_id=false,-1,-1000,0,nil,nil
local st_hold_until,st_last_seen_tick=-1,-1000
local function hs_reset_state()
    hs_active=false hs_until=-1 hs_last_end=-1000 hs_turn=0 hs_prev_ang=nil hs_prev_id=nil
    st_hold_until=-1 st_last_seen_tick=-1000
    if hs_mem then memory.write(hs_mem+0xb4,pack(0)..pack(0)) end
end
local function hs_clear_emit()
    if hs_mem then
        memory.write(hs_mem+0x34,pack(0))
        memory.write(hs_mem+0x44,pack(0)..pack(0))
    end
end
local function reset()
    prev=nil lastTry=-1000 lastTick=nil matchPtr=nil summary=-1
    hs_reset_state()
    if mem then memory.write(mem+0x18,q(0)) end
    hs_clear_emit()
end
local function idle()
    prev=nil hs_active=false hs_turn=0 hs_prev_ang=nil hs_prev_id=nil
    memory.write(mem+0x18,q(0))
    hs_clear_emit()
end
local function hs_counters()
    if not hs_mem then return "HS/ST/SG n/a" end
    local a=read(hs_mem+0x5c,60)
    local sg=read(hs_mem+0xb4,16)
    if not a or not sg then return "HS/ST/SG ?" end
    local des=integer(a,4,"f") or 0
    local dlt=integer(a,8,"f") or 0
    return string.format("HS %s hold:%d | ST %s m:%d s:%d h:%d (d:%.0f° des:%.0f°) | SG %s g:%d c:%d | b2:%d b3:%d b4:%d b5:%d b6:%d",
        hs_enabled and "ON" or "OFF",integer(a,44),
        st_enabled and "ON" or "OFF",integer(a,48),integer(a,52),integer(a,56),dlt,des,
        sg_enabled and "ON" or "OFF",integer(sg,0),integer(sg,12),
        integer(a,24),integer(a,28),integer(a,32),integer(a,36),integer(a,40))
end
local function counters()
    if not mem then return "inactive" end
    local a=read(mem+0x40,240)
    if not a then return "unavailable" end
    local function v(i) return integer(a,i) end
    local function native(i) return v(64+4*i) end
    return string.format("calls %d carries %d | native fake %d scissors %d burst %d | eligible %d | sent F %d B %d | %s",
        v(0),v(4),native(11),native(8)+native(9),native(14),v(8),v(16),v(20),hs_counters())
end
local function read_opps(m,side,x,z)
    local opp,min_d,n_close={},999,0
    for i=(1-side)*11,(1-side)*11+10 do
        local p=body(m,0x1dc0+40*i,0x259b150,4)
        if not p then return nil,nil,0 end
        local px,pz=vec(p+0x55c)
        if not px then return nil,nil,0 end
        opp[#opp+1]={x=px,z=pz}
        local gd=dist(px-x,pz-z)
        if gd<min_d then min_d=gd end
        if gd<=8.5 then n_close=n_close+1 end
    end
    return opp,min_d,n_close
end

-- === Merged Fox_AdaptiveCPU subsystem (0.1.1, multi-return vec() bug fixed) ===
local ADAPT_CONST_RVA = 0x37F4808
local adapt_enabled = true
local tackle_enabled = true
local adapt_match_ptr = nil
local adapt_last_tick = -1
local adapt_last_log_tick = -1000
local adapt_prev_owner = -1
local adapt_prev_bx, adapt_prev_bz = nil, nil
local adapt_prev_ux, adapt_prev_uz, adapt_prev_ut = nil, nil
local ast = {
    user_press = 0.0, mid_trap = 0.0, wing_bias = 0.5, danger_run = 0.0, tempo = 0.0,
    cpu_turnovers = 0, mid_turnovers = 0, desp = 0.0, press_react = 0.0, wing_react = 0.0,
    rugged_tackle = 0.0, swarm = 0, mid_zone = false, cpu_has_ball = false,
    tech = 0.5, rugged = 0.5, tackle_state = "IDLE",
}
local tk = {
    ready = false, scanned = false, active = false,
    safe_addr = nil, ang_addr = nil, orig_safe = nil, orig_ang = nil, mod_safe = nil, mod_ang = nil,
}
local function clamp(v, lo, hi)
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end
local function restore_tackle()
    if tk.active and tk.safe_addr and tk.orig_safe then memory.write(tk.safe_addr, tk.orig_safe) end
    if tk.active and tk.ang_addr and tk.orig_ang then memory.write(tk.ang_addr, tk.orig_ang) end
    tk.active = false
end
local function adapt_reset_state(ctx)
    restore_tackle()
    adapt_match_ptr = nil adapt_last_tick = -1 adapt_last_log_tick = -1000
    adapt_prev_owner = -1 adapt_prev_bx = nil adapt_prev_bz = nil
    adapt_prev_ux = nil adapt_prev_uz = nil adapt_prev_ut = nil
    ast.user_press = 0.0 ast.mid_trap = 0.0 ast.wing_bias = 0.5 ast.danger_run = 0.0 ast.tempo = 0.0
    ast.cpu_turnovers = 0 ast.mid_turnovers = 0 ast.desp = 0.0 ast.press_react = 0.0 ast.wing_react = 0.0
    ast.rugged_tackle = 0.0 ast.swarm = 0 ast.mid_zone = false ast.cpu_has_ball = false
    ast.tackle_state = "IDLE"
    if ctx then ctx.fox_adapt = nil end
end
local function scan_tackle_cfg()
    if tk.scanned then return tk.ready end
    tk.scanned = true
    local mgr = ptr(base + ADAPT_CONST_RVA)
    if not valid(mgr) then return false end
    local tbl = ptr(mgr)
    if not valid(tbl) then return false end
    local pat_safe = memory.pack("f", 0.40)..memory.pack("f", 0.50)..memory.pack("f", 0.40)..memory.pack("f", 0.50)..memory.pack("f", 0.30)
    local pat_ang = memory.pack("f", 90.0)..memory.pack("f", 112.5)..memory.pack("f", 125.0)..memory.pack("f", 75.0)..memory.pack("f", 90.0)..memory.pack("f", 100.0)
    local obj, is, ia
    for _, idx in ipairs({60, 58, 59, 61, 62, 63}) do
        local e2 = ptr(tbl + idx * 8)
        local o2 = valid(e2) and ptr(e2 + 8)
        local r2 = valid(o2) and read(o2, 0x140)
        if r2 then
            local s2 = r2:find(pat_safe, 1, true)
            local a2 = r2:find(pat_ang, 1, true)
            if s2 and a2 then obj, is, ia = o2, s2, a2 break end
        end
    end
    if not obj then
        log("[CPUCarry/Adapt] tackle.o fingerprint not matched; using FHE+CarryLab adaptation only")
        return false
    end
    tk.safe_addr = obj + is - 1
    tk.ang_addr = obj + ia - 1
    tk.orig_safe = pat_safe
    tk.orig_ang = pat_ang
    tk.mod_safe = memory.pack("f", 0.24)..memory.pack("f", 0.40)..memory.pack("f", 0.24)..memory.pack("f", 0.42)..memory.pack("f", 0.22)
    tk.mod_ang = memory.pack("f", 108.0)..memory.pack("f", 128.0)..memory.pack("f", 140.0)..memory.pack("f", 92.0)..memory.pack("f", 108.0)..memory.pack("f", 120.0)
    tk.ready = true
    log(string.format("[CPUCarry/Adapt] tackle.o verified safe=0x%X ang=0x%X", tk.safe_addr, tk.ang_addr))
    return true
end
local function set_tackle_active(want)
    if not tk.ready or not tackle_enabled then
        if tk.active then restore_tackle() end
        return
    end
    if want and not tk.active then
        if read(tk.safe_addr, #tk.orig_safe) == tk.orig_safe and read(tk.ang_addr, #tk.orig_ang) == tk.orig_ang then
            memory.write(tk.safe_addr, tk.mod_safe)
            memory.write(tk.ang_addr, tk.mod_ang)
            if read(tk.safe_addr, #tk.mod_safe) == tk.mod_safe and read(tk.ang_addr, #tk.mod_ang) == tk.mod_ang then
                tk.active = true
            else
                restore_tackle()
            end
        end
    elseif not want and tk.active then
        restore_tackle()
    end
end
local function cpu_caps(ctx, cpu_side)
    local info_tbl = ctx and ctx.fox_cpu_info
    local info = info_tbl and (cpu_side == 0 and info_tbl.home or info_tbl.away)
    if not info then return 0.50, 0.45 end
    local ovr = info.ovr or 75
    local prof = info.profile or 4
    local press = info.pressing or 0
    local dstyle = info.def_style or 0
    local comp = info.compactness or 5
    local tech = clamp((ovr - 66) / 26 + (prof == 1 and 0.22 or 0) - (prof == 6 and 0.18 or 0), 0, 1)
    local base_r = (prof == 6 and 0.52) or (prof == 2 and 0.48) or (prof == 5 and 0.44)
        or (prof == 3 and 0.30) or (prof == 1 and 0.10) or 0.22
    local rugged = clamp(base_r + (1 - press) * 0.24 + (dstyle == 0 and 0.14 or 0) + (comp / 10) * 0.12, 0, 1)
    return tech, rugged
end
local function adapt_update(ctx)
    if not adapt_enabled then
        restore_tackle()
        if ctx then ctx.fox_adapt = nil end
        return
    end
    local m = ptr(base + 0x36f3dc8)
    if not valid(m) or not ctx or not ctx.home_team or not ctx.away_team then
        adapt_reset_state(ctx)
        return
    end
    local mi = body(m, 0x258, 0x25969b8, 8)
    if not mi or num(mi + 0x116c) ~= 1 then
        restore_tackle()
        ast.tackle_state = "PAUSED"
        return
    end
    local t = num(mi + 0x1198)
    if not t or t < 1 then return end
    if mi ~= adapt_match_ptr or (adapt_last_tick > 0 and t < adapt_last_tick) then
        adapt_reset_state(ctx)
        adapt_match_ptr = mi
        scan_tackle_cfg()
    end
    if t == adapt_last_tick or (adapt_last_tick > 0 and t - adapt_last_tick < 6) then return end
    adapt_last_tick = t

    local ai = body(m, 0x2950, 0x259d590, 8)
    local ball = body(m, 0x28, 0x259afb0, 4)
    if not ai or not ball then return end
    local bx, bz = vec(ball + 0x88)
    if not bx or not bz then return end
    local owner = num(ai + 0x2601c)
    if not owner or (owner ~= 255 and (owner < 0 or owner > 21)) then return end
    local skip = controllers(m)
    if not skip then return end
    local human = { [0] = skip.home and true or false, [1] = skip.away and true or false }

    local mid_zone = math.abs(bx) <= 24.0
    local in_pen_box = math.abs(bx) >= 35.5 and math.abs(bz) <= 21.5
    local outside_pen_box = math.abs(bx) >= 16.0 and math.abs(bx) < 35.5

    ast.mid_zone = mid_zone
    local cpu_side = (human[0] and not human[1]) and 1 or ((human[1] and not human[0]) and 0 or -1)
    local owner_side = owner ~= 255 and (owner < 11 and 0 or 1) or -1
    local cpu_owns = (owner_side >= 0 and not human[owner_side])
    local user_owns = (owner_side >= 0 and human[owner_side])
    ast.cpu_has_ball = cpu_owns

    local alpha = 0.08
    local slow_alpha = 0.025

    if adapt_prev_owner >= 0 and adapt_prev_owner <= 21 and owner_side >= 0 then
        local prev_side = adapt_prev_owner < 11 and 0 or 1
        if (not human[prev_side]) and human[owner_side] then
            ast.cpu_turnovers = ast.cpu_turnovers + 1
            if math.abs(adapt_prev_bx or bx) <= 24.0 then
                ast.mid_turnovers = ast.mid_turnovers + 1
            end
            ast.mid_trap = clamp(ast.mid_turnovers / math.max(1, ast.cpu_turnovers), 0, 1)
        end
    end

    local swarm, min_opp_d, danger_sample, press_sample = 0, 99.0, 0.0, 0.0
    if cpu_owns then
        local def_side = 1 - owner_side
        local pm = body(m, 0x1dc0 + owner * 40, 0x259b150, 4)
        local cx, cz
        if pm then cx, cz = vec(pm + 0x55c) end
        if cx and cz then
            for i = def_side * 11, def_side * 11 + 10 do
                local dm = body(m, 0x1dc0 + i * 40, 0x259b150, 4)
                local dx, dz
                if dm then dx, dz = vec(dm + 0x55c) end
                if dx and dz then
                    local gd = dist(dx - cx, dz - cz)
                    if gd < min_opp_d then min_opp_d = gd end
                    if gd <= 8.5 then swarm = swarm + 1 end
                end
            end
            if min_opp_d < 4.5 or swarm >= 2 then press_sample = 1.0
            elseif min_opp_d < 6.8 then press_sample = (6.8 - min_opp_d) / 2.3 end
        end
        ast.user_press = ast.user_press * (1 - alpha) + press_sample * alpha
        adapt_prev_ux, adapt_prev_uz, adapt_prev_ut = nil, nil, nil
    elseif user_owns then
        local wing_s = math.abs(bz) > 15.0 and 1.0 or (math.abs(bz) < 11.0 and 0.0 or 0.5)
        ast.wing_bias = ast.wing_bias * (1 - slow_alpha) + wing_s * slow_alpha
        local pm = body(m, 0x1dc0 + owner * 40, 0x259b150, 4)
        local ux, uz
        if pm then ux, uz = vec(pm + 0x55c) end
        if ux and uz and adapt_prev_ux and adapt_prev_uz and adapt_prev_ut and t > adapt_prev_ut and (t - adapt_prev_ut) <= 18 then
            local dt_s = (t - adapt_prev_ut) / 60.0
            local spd = dist(ux - adapt_prev_ux, uz - adapt_prev_uz) / math.max(0.05, dt_s)
            local fwd = (ux - adapt_prev_ux) / math.max(0.05, dt_s)
            local tempo_sample = clamp(spd / 7.5, 0, 1)
            ast.tempo = ast.tempo * (1 - alpha) + tempo_sample * alpha
            if outside_pen_box and spd >= 4.6 then
                danger_sample = clamp((spd - 3.6) / 3.4, 0, 1)
                if math.abs(uz) > 14.0 then danger_sample = clamp(danger_sample + 0.15, 0, 1) end
            end
            if math.abs(fwd) > 4.0 and outside_pen_box then
                ast.user_press = clamp(ast.user_press * 0.985 + 0.015 * clamp(spd / 7.0, 0, 1), 0, 1)
            end
        end
        ast.danger_run = ast.danger_run * (1 - 0.18) + danger_sample * 0.18
        if ux and uz then
            adapt_prev_ux, adapt_prev_uz, adapt_prev_ut = ux, uz, t
        else
            adapt_prev_ux, adapt_prev_uz, adapt_prev_ut = nil, nil, nil
        end
    else
        ast.danger_run = ast.danger_run * 0.85
        adapt_prev_ux, adapt_prev_uz, adapt_prev_ut = nil, nil, nil
    end

    ast.swarm = swarm
    adapt_prev_owner = owner
    adapt_prev_bx, adapt_prev_bz = bx, bz

    local ref_side = cpu_owns and owner_side or (cpu_side >= 0 and cpu_side or 1)
    local tech, rugged = cpu_caps(ctx, ref_side)
    ast.tech = tech
    ast.rugged = rugged

    local live_swarm = (swarm >= 2) and 0.45 or ((swarm == 1 and min_opp_d < 5.0) and 0.25 or 0.0)
    local raw_desp = 0.45 * ast.user_press + 0.30 * ast.mid_trap + live_swarm
    if mid_zone and cpu_owns then raw_desp = raw_desp + 0.20 end
    ast.desp = clamp(raw_desp * (0.85 + 0.30 * tech), 0, 1)

    ast.press_react = clamp(0.55 * ast.tempo + 0.45 * ast.user_press, 0, 1)
    ast.wing_react = clamp(0.55 * ast.wing_bias + 0.45 * ast.danger_run, 0, 1)

    local want_tackle = false
    if user_owns and outside_pen_box and not in_pen_box then
        if (rugged >= 0.42) and (ast.user_press >= 0.32 or ast.danger_run >= 0.30 or ast.tempo >= 0.55) then
            ast.rugged_tackle = clamp(rugged * (0.45 + 0.35 * ast.danger_run + 0.25 * ast.user_press), 0, 1)
            want_tackle = ast.rugged_tackle >= 0.36
        else
            ast.rugged_tackle = 0.0
        end
    else
        ast.rugged_tackle = 0.0
    end

    set_tackle_active(want_tackle)
    ast.tackle_state = (not tackle_enabled or not tk.ready) and "N/A"
        or (in_pen_box and "BOX-SAFE")
        or (tk.active and "ACTIVE")
        or "IDLE"

    ctx.fox_adapt = {
        desperation = ast.desp, press_react = ast.press_react, wing_react = ast.wing_react,
        rugged_tackle = ast.rugged_tackle, user_press = ast.user_press, mid_trap = ast.mid_trap,
        wing_bias = ast.wing_bias, danger_run = ast.danger_run, swarm = ast.swarm,
        mid_zone = ast.mid_zone, cpu_has_ball = ast.cpu_has_ball, tech = tech, rugged = rugged,
    }

    if t - adapt_last_log_tick >= 540 then
        adapt_last_log_tick = t
        log(string.format(
            "[FoxAdapt] press=%.2f trap=%.2f wing=%.2f run=%.2f tempo=%.2f | swarm=%d desp=%.2f rug=%.2f tech=%.2f | tackle=%s",
            ast.user_press, ast.mid_trap, ast.wing_bias, ast.danger_run, ast.tempo,
            ast.swarm, ast.desp, ast.rugged, ast.tech, ast.tackle_state
        ))
    end
end

local function frame(ctx)
    local m=ptr(base+0x36f3dc8)
    if not valid(m) or not ctx.home_team or not ctx.away_team then return idle() end
    local mi=body(m,0x258,0x25969b8,8)
    if not mi or num(mi+0x116c)~=1 or ptr(m+0x270)~=mi then return idle() end
    local t=num(mi+0x1198)
    if not t or t<1 then return idle() end
    if mi~=matchPtr or (lastTick and t<lastTick) then reset() matchPtr=mi end
    if t==lastTick then return end
    lastTick=t
    if num(mem+0x4c)==seq and seq~=0 and seq~=seenSeq then lastTry=t seenSeq=seq end
    local ai=body(m,0x2950,0x259d590,8)
    local ball=body(m,0x28,0x259afb0,4)
    if not ai or not ball or ptr(m+0x2968)~=ai then return idle() end
    local id=num(ai+0x2601c)
    if not id or id<0 or id>21 then return idle() end
    local side=id<11 and 0 or 1
    local skip=controllers(m)
    if not skip or skip[side==0 and "home" or "away"] then return idle() end
    local tm=team(m,side)
    if tm.dir~=1 and tm.dir~=255 then return idle() end
    local pm=body(m,0x1dc0+id*40,0x259b150,4)
    if not pm then return idle() end
    local x,z=vec(pm+0x55c)
    local bx,bz,by=vec(ball+0x88)
    if not x or not bx or by>0.6 or by<0 or dist(bx-x,bz-z)>1.9 then return idle() end
    local request,yaw,hs_emit=0,0,0
    local st_vel_ang,st_vel_valid,st_force_3=0,0,0
    local old=prev
    if not old or old.id~=id or t-old.t>2 or t-old.t<1 then
        prev={id=id,t=t,x=x,z=z,since=t}
        hs_active=false hs_turn=0 hs_prev_ang=nil hs_prev_id=id st_hold_until=-1
        if hs_mem then memory.write(hs_mem+0xb4,pack(0)) end
    else
        local dx,dz=x-old.x,z-old.z
        local dt=t-old.t
        local vx,vz=dx/dt,dz/dt
        if old.vx then vx=old.vx*.65+vx*.35 vz=old.vz*.65+vz*.35 end
        local speed=dist(vx,vz)
        prev={id=id,t=t,x=x,z=z,since=old.since,vx=vx,vz=vz}
        if hs_mem and st_enabled and speed>=0.025 then
            st_vel_ang=(math.atan2(vx,vz)*180/math.pi)%360
            st_vel_valid=1
            local st_tk=num(hs_mem+0x5c)
            local st_kind=num(hs_mem+0x68)
            if st_tk and st_tk~=st_last_seen_tick and st_tk>=t-2 and st_kind==2 then
                st_last_seen_tick=st_tk
                st_hold_until=t+12
            end
            if t<st_hold_until then
                local des=integer(read(hs_mem+0x60,4),0,"f")
                local da=des and math.abs((des-st_vel_ang+180)%360-180) or 0
                if da<ST_RELEASE_DEG or speed<0.02 then st_hold_until=-1 else st_force_3=1 end
            end
        else
            st_hold_until=-1
        end
        -- Track cumulative heading turn while walking/jogging to spot circling.
        if hs_prev_id~=id then hs_turn=0 hs_prev_ang=nil hs_prev_id=id end
        if speed>=0.015 then
            local ang=math.atan2(vx,vz)
            if hs_prev_ang then
                local da=math.abs((ang-hs_prev_ang+math.pi)%(2*math.pi)-math.pi)
                hs_turn=hs_turn+math.deg(da)
            end
            hs_prev_ang=ang
        end
        local need_carry=(t-old.since>=9 and t-lastTry>=180 and speed>0.03 and speed<0.21)
        local need_hs=(hs_mem and hs_enabled and (hs_active or (t-old.since>=12 and t-hs_last_end>=54 and speed<=0.105)))
        local opp,min_d,n_close=nil,nil,0
        if need_carry or need_hs then
            opp,min_d,n_close=read_opps(m,side,x,z)
            if not opp then return idle() end
        end
        -- HoldScan: cancel immediately when outnumbered (n_close>=2), midfield-pressed, or FoxAdapt high desperation.
        local ad=ctx and ctx.fox_adapt
        local urgent=(n_close>=2) or (math.abs(x)<=24 and min_d and min_d<6.0) or (ad and ad.desperation>=0.45)
        if hs_mem and hs_enabled and not urgent then
            if hs_active then
                if t>=hs_until or (min_d and min_d<4.5) or speed>0.135 then
                    hs_active=false hs_last_end=t hs_turn=0
                else
                    hs_emit=1
                end
            elseif need_hs and min_d and min_d>=5.5 then
                if (hs_turn>=35 and speed<=0.105) or (speed>=0.015 and speed<=0.082 and min_d>=6.0 and math.abs(x)<=40) then
                    hs_active=true
                    local base_h=math.abs(x)>15 and 42 or 34
                    if ad and ad.user_press>=0.35 then base_h=math.abs(x)>15 and 28 or 22 end
                    hs_until=t+base_h
                    hs_emit=1
                end
            end
        else
            if hs_active then hs_active=false hs_last_end=t hs_turn=0 end
        end
        if need_carry and hs_emit==0 then
            local info=ptr(m+0x25f8+40*id)
            local a=valid(info) and read(info+0x70,41)
            if a and ptr(m+0x25f8+40*id)==info then
                local d,v,b=a:byte(24),a:byte(40),a:byte(41)
                if math.min(d,v,b)>=30 and math.max(d,v,b)<=99 then
                    yaw=(math.atan2(vx,vz)*180/math.pi)%360
                    request=choose(x,z,vx/speed,vz/speed,speed,tm.dir==1 and 1 or -1,d,v,b,opp)
                end
            end
        end
    end
    if num(mi+0x1198)~=t or num(ai+0x2601c)~=id or num(mi+0x116c)~=1 then return idle() end
    if hs_mem then
        hs_seq=hs_seq+2
        memory.write(hs_mem+0x20,pack(hs_seq-1))
        memory.write(hs_mem+0x24,pack(t)..q(mi)..pack(id)..pack(hs_emit)..pack(hs_enabled and 1 or 0)
            ..memory.pack("f",st_vel_ang)..pack(st_enabled and 1 or 0)..pack(st_vel_valid)..pack(st_force_3))
        memory.write(hs_mem+0x20,pack(hs_seq))
    end
    if (mode==1 and request==14) or (mode==2 and request==11) then request=0 end
    local emit=(mode==3 or mode==1 and request==11 or mode==2 and request==14) and 1 or 0
    seq=seq+2
    memory.write(mem+16,pack(seq-1))
    memory.write(mem+20,pack(t)..q(mi)..pack(id)..pack(request)..memory.pack("f",yaw)..pack(emit))
    memory.write(mem+16,pack(seq))
    if t-summary>=540 then summary=t log("[CPUCarry] "..modes[mode].." "..counters()) end
end
function M.context_reset(ctx)
    adapt_reset_state(ctx)
    reset()
end
function M.display_frame(ctx)
    if adapt_enabled then
        local aok,aerr=pcall(adapt_update,ctx)
        if not aok then
            restore_tackle()
            if ctx then ctx.fox_adapt=nil end
            adapt_enabled=false
            log("[FoxAdapt] disabled on error: "..tostring(aerr))
        end
    end
    if not mem then return end
    local ok,e=pcall(frame,ctx)
    if not ok then idle() mem=nil hs_mem=nil log("[CPUCarry] disabled "..tostring(e)) end
end
function M.key_down(ctx,k)
    if k==0x46 then -- [F] Adaptive CPU ON/OFF
        adapt_enabled=not adapt_enabled
        if not adapt_enabled then adapt_reset_state(ctx) end
        log("[FoxAdapt] Adaptive CPU -> "..(adapt_enabled and "ON" or "OFF"))
        return true
    elseif k==0x47 then -- [G] Desperate Tackle (outside box) ON/OFF
        tackle_enabled=not tackle_enabled
        if not tackle_enabled then restore_tackle() end
        log("[FoxAdapt] Desperate Tackle (outside box) -> "..(tackle_enabled and "ON" or "OFF"))
        return
    end
    if not mem then return end
    if k==0x4b then
        log("[CPUCarry] "..modes[mode].." "..counters())
        mode=(mode+1)%4 reset()
        memory.write(mem+0x40,string.rep("\0",240))
    elseif k==0x4a and hs_mem then
        log("[CPUCarry] HoldScan before toggle: "..hs_counters())
        hs_enabled=not hs_enabled
        hs_reset_state()
        memory.write(hs_mem+0x38,pack(hs_enabled and 1 or 0))
        hs_clear_emit()
        memory.write(hs_mem+0x70,string.rep("\0",40))
        log("[CPUCarry] HoldScan -> "..(hs_enabled and "ON" or "OFF"))
    elseif k==0x4c and hs_mem then
        log("[CPUCarry] ST/SG before toggle: "..hs_counters())
        if st_enabled and sg_enabled then
            sg_enabled=false
        elseif st_enabled and not sg_enabled then
            st_enabled=false sg_enabled=false
        else
            st_enabled=true sg_enabled=true
        end
        st_hold_until=-1 st_last_seen_tick=-1000
        memory.write(hs_mem+0x40,pack(st_enabled and 1 or 0)..pack(0)..pack(0))
        memory.write(hs_mem+0xb0,pack(sg_enabled and 1 or 0)..pack(0)..pack(0))
        memory.write(hs_mem+0x70,string.rep("\0",40))
        memory.write(hs_mem+0xc0,pack(0))
        log(string.format("[CPUCarry] ST:%s SG:%s",st_enabled and "ON" or "OFF",sg_enabled and "ON" or "OFF"))
    end
end
function M.overlay_on() return string.format("CPU Carry Lab 0.5.0 | K %s | J HS:%s | L ST:%s/SG:%s | F Adapt:%s G Tk:%s(%s) p:%.2f d:%.2f | %s",modes[mode],hs_enabled and "ON" or "OFF",st_enabled and "ON" or "OFF",sg_enabled and "ON" or "OFF",adapt_enabled and "ON" or "OFF",tackle_enabled and "ON" or "OFF",ast.tackle_state,ast.user_press,ast.desp,counters()) end
function M.init(ctx)
    local ok,ready=pcall(setup)
    if not ok or not ready or read(addr,#orig)~=orig or read(base+0x2130e55,4)~="\x41\x0f\x10\x06" then
        log("[CPUCarry] incompatible or occupied site") return
    end
    local p=tonumber(ffi.cast("uint64_t",ffi.C.VirtualAlloc(nil,4096,0x3000,0x40)))
    if not valid(p) then return end
    local bytes=orig..code..string.rep("\0",512-#orig-#code)..q(addr+#orig)..q(base+0x36f3dc8)
    memory.write(p,bytes)
    if read(p,#bytes)~=bytes then return end
    hook="\xff\x25\0\0\0\0"..q(p)..string.rep("\x90",#orig-14)
    mem=p+512
    -- Install HoldScan + SlowTurn hook at 0x2130D12 (18B, disjoint from 0x2130E7D) in same RWX page (p+1024 / hs_mem p+1792)
    if read(hs_addr,#hs_orig)==hs_orig then
        local f=function(x) return memory.pack("f",x) end
        local hs_hdr=q(base+0x36f3dc8)..q(base+0x2130e13)..q(base+0x2130dcc)..q(hs_addr+#hs_orig)
            ..pack(0)..pack(0)..q(0)..pack(0)..pack(0)..pack(hs_enabled and 1 or 0)..f(0)
            ..pack(st_enabled and 1 or 0)..pack(0)..pack(0)..f(ST_MOD_DEG)..f(ST_SHARP_DEG)
            ..f(180.0)..f(360.0)..pack(0)..f(0)..f(0)..pack(0)..f(-180.0)
            ..string.rep("\0",48)
            ..pack(0x7fffffff)..pack(0)..pack(0)..pack(0)
            ..pack(sg_enabled and 1 or 0)..pack(0)..pack(0)..pack(SG_STEP_CD)..pack(0)..pack(0)
        local hs_bytes=hs_code..string.rep("\0",768-#hs_code)..hs_hdr
        memory.write(p+1024,hs_bytes)
        if read(p+1024,#hs_bytes)==hs_bytes then
            hs_hook="\xff\x25\0\0\0\0"..q(p+1024)..string.rep("\x90",#hs_orig-14)
            hs_mem=p+1792
            memory.write(hs_addr,hs_hook)
            if read(hs_addr,#hs_hook)~=hs_hook then hs_mem=nil log("[CPUCarry] HoldScan/SlowTurn patch failed") end
        end
    else
        log("[CPUCarry] HoldScan/SlowTurn site mismatch (0x2130D12), running carry lab only")
    end
    reset()
    memory.write(addr,hook)
    if read(addr,#hook)~=hook then mem=nil return end
    ctx.register("display_frame",M.display_frame)
    -- Keep the handlers reachable through the shared Sider context.
    M.set_teams=function()
        adapt_reset_state(ctx)
        reset() mode=DEFAULT_MODE
        memory.write(p+512+64,string.rep("\0",240))
        if hs_mem then memory.write(hs_mem+0x70,string.rep("\0",40)) memory.write(hs_mem+0xc0,pack(0)) end
    end
    ctx._fox_CPUCarryLab_handlers=M
    ctx.register("context_reset",M.context_reset)
    ctx.register("set_teams",M.set_teams)
    ctx.register("overlay_on",M.overlay_on)
    ctx.register("key_down",M.key_down)
    log("[CPUCarry] 0.5.0 Both + AdaptiveCPU + HoldScan + SlowTurn + SeqGear "..(hs_mem and "active" or "off").." | K mode, J HS, L ST/SG, F Adapt, G Tk")
end
return M

end
local _ok_2, _mod_2 = _safe_call(_load_sub_2)
if not _ok_2 then log('[Fox_CarryLab.lua] Failed to load Fox_CPUCarryLab: ' .. tostring(_mod_2)) end

-- ================================================================
-- SUBMODULE 3: Fox_DefenderGear.lua
-- ================================================================
local function _load_sub_3()
-- Fox_DefenderGear.lua v0.1.0 - Sequential manual-gear movement governor for off-ball defenders
-- Enforces 1 -> 2 -> 3 -> 4 -> 3 -> 2 -> 1 gear transitions (no skipping!) on target lead distance,
-- letting FL_2027.exe play real Walk -> Jog -> Run -> Dash animations with zero foot sliding.
-- Does NOT modify FL_2027.exe on disk, dt18, FHE, or ParallelMark (0x9575F9).
--
-- Hook: FL_2027.exe + 0x957608 (15B epilogue right after ParallelMark's 0x9575F9 hook -> 0x957617)
--       Registers verified: rdi = float[3]* target, [rsi+4] = pid (0..21), r12 = MatchInfo*
-- Controls:
--   [F8] Toggle DefenderGear ON / OFF (passthru to native targets when OFF)
--   [F7] Cycle feel preset: Standard (10t) -> Heavy (14t) -> Crisp (7t)

local M = { version = "0.1.0" }

local ffi = _G.ffi or ffi
local memory = _G.memory or memory
local pcall = pcall or _G.pcall or function(fn, ...) return true, fn(...) end

local HOOK_RVA = 0x957608
local RET_RVA  = 0x957617
local ORIG_15  = "\x0f\x28\xb4\x24\xb0\x00\x00\x00\x48\x81\xc4\xc8\x00\x00\x00"
local ENV_CFGS = {
    fl27 = {
        label = "FL27", hook = 0x957608, ret = 0x957617,
        mgr = 0x36f3dc8, check = 0x7a4e50,
        ball_vt = 0x259afb0, state_vt = 0x25969b8, ai_vt = 0x259d590,
        owners_vt = 0x2597558, slot_vt = 0x2596cd8, pm_vt = 0x259b150,
    },
    steam = {
        label = "Steam10702", hook = 0x957ca8, ret = 0x957cb7,
        mgr = 0x3702208, check = 0x7a5700,
        ball_vt = 0x25a4090, state_vt = 0x259fa98, ai_vt = 0x25a6670,
        owners_vt = 0x25a0638, slot_vt = 0x259fdb8, pm_vt = 0x25a4230,
    },
}
local ec = ENV_CFGS.fl27
local CAVE_CODE = "\x41\x52\x4c\x8d\x15\xf7\x01\x00\x00\x9c\x50\x51\x52\x41\x50\x41\x51\x48\x83\xec\x20\x0f\x11\x04\x24\x0f\x11\x4c\x24\x10\x4d\x39\x22\x0f\x85\xb3\x00\x00\x00\x41\x83\xbc\x24\x6c\x11\x00\x00\x01\x0f\x85\xa4\x00\x00\x00\x8b\x4e\x04\x83\xf9\x15\x0f\x87\x98\x00\x00\x00\x41\x8b\x94\x24\x98\x11\x00\x00\x44\x8b\xc1\x49\xc1\xe0\x04\x4d\x01\xd0\xf3\x0f\x10\x07\xf3\x0f\x10\x4f\x08\xf3\x41\x0f\x11\x80\x00\x02\x00\x00\xf3\x41\x0f\x11\x88\x04\x02\x00\x00\x41\x89\x90\x08\x02\x00\x00\x41\xff\x80\x0c\x02\x00\x00\x41\x8b\x42\x10\xa8\x01\x0f\x85\x51\x00\x00\x00\x44\x8b\xca\x45\x2b\x4a\x14\x41\x83\xf9\x03\x0f\x87\x40\x00\x00\x00\x41\x83\x78\x28\x00\x0f\x84\x35\x00\x00\x00\xf3\x41\x0f\x10\x40\x20\xf3\x41\x0f\x10\x48\x24\x0f\x2e\xc0\x0f\x8a\x20\x00\x00\x00\x0f\x2e\xc9\x0f\x8a\x17\x00\x00\x00\x41\x3b\x42\x10\x0f\x85\x0d\x00\x00\x00\xf3\x0f\x11\x07\xf3\x0f\x11\x4f\x08\x41\x89\x50\x2c\x0f\x10\x04\x24\x0f\x10\x4c\x24\x10\x48\x83\xc4\x20\x41\x59\x41\x58\x5a\x59\x58\x9d\x41\x5a\x0f\x28\xb4\x24\xb0\x00\x00\x00\x48\x81\xc4\xc8\x00\x00\x00\xff\x25\x02\x01\x00\x00"

local DATA_OFF   = 0x200 -- relative to cave base
local OUT_OFF    = 0x020 -- relative to data base (22 * 16B)
local RAW_OFF    = 0x200 -- relative to data base (22 * 16B)

local VK_F7 = 0x76
local VK_F8 = 0x77

local PRESETS = {
    { name = "Standard", dwell_up = 10, dwell_down = 10, duel_m = 3.0 },
    { name = "Heavy",    dwell_up = 14, dwell_down = 13, duel_m = 2.6 },
    { name = "Crisp",    dwell_up = 7,  dwell_down = 7,  duel_m = 3.4 },
}

-- Distance-to-gear thresholds with hysteresis (no boundary buzz)
local UP_DIST   = { 2.0, 4.3, 8.0 } -- 1->2, 2->3, 3->4
local DOWN_DIST = { 1.5, 3.6, 7.0 } -- 2->1, 3->2, 4->3
-- Upshift leash (meters from player along true target vector)
local LEASH = { 1.6, 3.4, 6.2, 999.0 }
-- Downshift coast runway (meters along current heading when v > 0.9 m/s)
local COAST = { 0.0, 1.4, 2.8, 4.5 }

local base = 0
local cave = nil
local data = nil
local patch = nil
local hooked = false
local enabled = true
local faulted = false
local preset_idx = 1
local seq = 0
local rpm_read = nil
local note = "init"

local st = {}        -- per pid state: gear, changed, px, pz, vx, vz, last_t
local last_mi = 0
local last_tick = nil
local last_sign = nil
local last_log = 0
local stats = {
    active = 0, overrides = 0, ups = 0, downs = 0, skips = 0,
    g = { 0, 0, 0, 0 }, raw_hits = 0, exempt = 0,
}

local function logf(fmt, ...)
    if log then log("[Fox-DefGear] " .. string.format(fmt, ...)) end
end

local function ensure_ffi()
    if not ffi and require then
        local ok, lib = pcall(require, "ffi")
        if ok and lib then ffi = lib end
    end
    if not ffi then return false end
    pcall(function()
        if not ffi.C or not pcall(function() return ffi.C.VirtualAlloc end) then
            ffi.cdef[[void* VirtualAlloc(void* lpAddress, size_t dwSize, uint32_t flAllocationType, uint32_t flProtect);]]
        end
        ffi.cdef[[int __stdcall ReadProcessMemory(void*, const void*, void*, size_t, size_t*);]]
    end)
    return ffi.C ~= nil
end

local function to_num(v)
    if type(v) == "number" then return v end
    if ffi and v ~= nil then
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

local function valid(p) return p and p >= 65536 and p < 0x7ffffffff000 end
local function u32_b(v) return memory.pack("u32", v) end
local function u64_b(v) return memory.pack("u64", v) end
local function f32_b(v) return memory.pack("f", v) end

local function safe_read(a, len)
    if not rpm_read then
        if not ensure_ffi() then return nil end
        local rpm, proc = ffi.C.ReadProcessMemory, ffi.cast("void*", -1)
        local buf, n = ffi.new("uint8_t[3072]"), ffi.new("size_t[1]")
        rpm_read = function(p, l)
            if not valid(p) or l < 1 or l > 3072 then return nil end
            if rpm(proc, ffi.cast("void*", p), buf, l, n) == 0 or tonumber(n[0]) ~= l then return nil end
            return ffi.string(buf, l)
        end
    end
    return rpm_read(a, len)
end

local function r_i64(a)
    local b = safe_read(a, 8)
    if not b then return 0 end
    return to_num(memory.unpack("i64", b)) or 0
end
local function r_u64(a)
    local b = safe_read(a, 8)
    if not b then return 0 end
    return to_num(memory.unpack("u64", b)) or 0
end
local function r_u32(a)
    local b = safe_read(a, 4)
    if not b then return 0 end
    return memory.unpack("u32", b) or 0
end
local function r_i32(a)
    local b = safe_read(a, 4)
    if not b then return 0 end
    return memory.unpack("i32", b) or 0
end
local function unp(b, off, fmt)
    local sz = (fmt == "i64") and 8 or 4
    return memory.unpack(fmt, string.sub(b, off + 1, off + sz))
end

local function body(m, off, vt, bias, is_team)
    local a = safe_read(m + off, 40)
    if not a or to_num(unp(a, 0, "i64")) ~= base + vt then return nil end
    local link = to_num(unp(a, 16, "i64"))
    if not valid(link) then return nil end
    local b = r_u64(link + 16)
    if not valid(b) then return nil end
    local r = b + bias
    local cached = to_num(unp(a, 24, "i64"))
    if cached ~= 0 and cached ~= r then return nil end
    if is_team then
        local w = to_num(unp(a, 32, "i64"))
        if w ~= 0 and w ~= b + 0xc148 then return nil end
        if a:byte(9) ~= 1 and cached ~= r and w == 0 then return nil end
    elseif a:byte(9) ~= 1 then return nil end
    return r
end

local function vec_xz(p)
    local raw = safe_read(p, 12)
    if not raw then return nil end
    local x, y, z = unp(raw, 0, "f"), unp(raw, 4, "f"), unp(raw, 8, "f")
    if math.abs(x) < 70 and math.abs(z) < 50 and math.abs(y) < 50 then return x, z, y end
end

local function bounded(v, mx)
    if v and v >= 0 and v <= mx then return v end
end

local function read_team(m, side)
    local r = body(m, 0x1910 + 40 * side, ec.slot_vt, 4, true)
    if not r then return nil end
    local d = safe_read(r + 0x254, 1)
    local plan = bounded(r_i32(r + 0x8e08), 2)
    local dir = d and d:byte(1)
    if not plan or (dir ~= 1 and dir ~= 255) then return nil end
    local w = r - 4 + 0xc148
    local arr = nil
    for _, rel in ipairs({ 0x8c8, 0x28 }) do
        local off = 0x8e08 + rel + plan * 132
        local rb = safe_read(r + off, 132)
        if rb and rb == safe_read(w + off, 132) then
            local a, gk = {}, 0
            for j = 0, 10 do
                local n = bounded(unp(rb, j * 4 * 3, "i32"), 12)
                if not n then break end
                a[j] = n
                if n == 0 then gk = gk + 1 end
            end
            if gk == 1 and a[10] then arr = a; break end
        end
    end
    return { dir = dir, roles = arr }
end

local function read_humans(m)
    local c = body(m, 0x168, ec.owners_vt, 4)
    local b = c and safe_read(c, 24 * 116)
    if not b then return nil end
    local skip = {}
    for j = 0, 23 do
        local off = j * 116
        local side = b:byte(off + 1)
        if b:byte(off + 14) == 0 and (b:byte(off + 4) ~= 0 or unp(b, off + 16, "i32") ~= -1) then
            if side == 0 or side == 2 then
                local pid = unp(b, off + 32, "i32")
                if pid < 0 or pid > 21 or side ~= (pid < 11 and 0 or 2) then
                    skip[side == 0 and "home" or "away"] = true
                else
                    skip[pid] = true
                end
            elseif side ~= 1 then return nil end
        end
    end
    return skip
end

local function clear_outputs()
    if not data then return end
    seq = (seq + 2) % 0x40000000
    memory.write(data + 0x10, u32_b(seq + 1))
    memory.write(data + OUT_OFF, string.rep("\0", 22 * 16))
    memory.write(data + 0x10, u32_b(seq))
end

local function reset_state(reason)
    st = {}
    last_tick = nil
    last_sign = nil
    stats.active = 0
    stats.overrides = 0
    stats.g = { 0, 0, 0, 0 }
    clear_outputs()
    if reason then note = reason end
end

local function speed_to_gear(v)
    if v < 1.3 then return 1 end
    if v < 3.4 then return 2 end
    if v < 5.8 then return 3 end
    return 4
end

local function desired_gear(cur, dist)
    local g = cur
    while g < 4 and dist >= UP_DIST[g] do g = g + 1 end
    while g > 1 and dist <= DOWN_DIST[g - 1] do g = g - 1 end
    return g
end

local function clamp(v, lo, hi)
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

local function step_frame(ctx)
    if not (ctx and ctx.home_team and ctx.away_team) then
        if last_mi ~= 0 then last_mi = 0; reset_state("Waiting for match") end
        return
    end
    local m = r_u64(base + ec.mgr)
    if not valid(m) then reset_state("No manager"); return end
    local mi = body(m, 0x258, ec.state_vt, 8)
    if not mi then reset_state("No MatchInfo"); return end
    if mi ~= last_mi then
        last_mi = mi
        reset_state("New match")
        memory.write(data, u64_b(mi))
    end
    if r_i32(mi + 0x116c) ~= 1 then
        clear_outputs()
        note = "Paused / set piece"
        return
    end
    local tick = r_i32(mi + 0x1198)
    if last_tick and (tick < last_tick or tick - last_tick > 18) then
        reset_state("Time jump")
    end
    if last_tick == tick then return end

    local ai = body(m, 0x2950, ec.ai_vt, 8)
    local ball = body(m, 0x28, ec.ball_vt, 4)
    if not ai or not ball then clear_outputs(); return end
    local bx, bz = vec_xz(ball + 0x88)
    local owner = r_i32(ai + 0x2601c)
    local skip = read_humans(m)
    local t0, t1 = read_team(m, 0), read_team(m, 1)
    if not bx or not skip or not t0 or not t1 or not t0.roles or not t1.roles then
        clear_outputs(); return
    end
    local sign = t0.dir == 1 and 1 or -1
    if (t1.dir == 1 and 1 or -1) ~= -sign then clear_outputs(); return end
    if last_sign and last_sign ~= sign then reset_state("Halftime flip") end
    last_sign = sign

    local raw_buf = safe_read(data + RAW_OFF, 22 * 16)
    if not raw_buf then clear_outputs(); return end
    if r_i32(mi + 0x1198) ~= tick or r_i32(mi + 0x116c) ~= 1 or r_u64(base + ec.mgr) ~= m then
        clear_outputs(); return
    end

    local pr = PRESETS[preset_idx]
    local entries = {}
    local active_n, ov_n, ex_n, total_hits = 0, 0, 0, 0
    local g_cnt = { 0, 0, 0, 0 }

    for pid = 0, 21 do
        local s = pid < 11 and 0 or 1
        local slot = pid - s * 11
        local role = (s == 0 and t0.roles or t1.roles)[slot] or -1
        local is_def = (role == 1 or role == 2 or role == 3 or role == 4) -- CB, LB, RB, DMF
        local pm = body(m, 0x1dc0 + 40 * pid, ec.pm_vt, 4)
        local px, pz
        if pm then px, pz = vec_xz(pm + 0x55c) end
        local tx = unp(raw_buf, pid * 16, "f")
        local tz = unp(raw_buf, pid * 16 + 4, "f")
        local seen_t = unp(raw_buf, pid * 16 + 8, "u32")
        local hits = unp(raw_buf, pid * 16 + 12, "u32")
        total_hits = total_hits + hits

        local out_blob = nil
        local side_skip = (s == 0 and skip.home or skip.away)
        local is_human = skip[pid] or side_skip
        local ball_d = (px and pz) and math.sqrt((px - bx) ^ 2 + (pz - bz) ^ 2) or 999.0

        if is_def and px and not is_human and pid ~= owner and ball_d > pr.duel_m
            and seen_t > 0 and tick >= seen_t and (tick - seen_t) <= 6
            and math.abs(tx) < 55 and math.abs(tz) < 37 then
            local rec = st[pid]
            local speed, vx, vz = 0.0, 0.0, 0.0
            if rec and rec.last_t and tick > rec.last_t and (tick - rec.last_t) <= 12 then
                local dt_s = (tick - rec.last_t) / 54.0
                local dx, dz = px - rec.px, pz - rec.pz
                local dp = math.sqrt(dx * dx + dz * dz)
                if dp < 3.0 then
                    vx, vz = dx / dt_s, dz / dt_s
                    speed = math.sqrt(vx * vx + vz * vz)
                else
                    rec = nil -- teleport / kickoff
                end
            else
                rec = nil
            end

            if not rec then
                local g0 = speed_to_gear(speed)
                rec = { gear = g0, changed = tick, px = px, pz = pz, vx = vx, vz = vz, last_t = tick }
                st[pid] = rec
            else
                rec.px, rec.pz, rec.vx, rec.vz, rec.last_t = px, pz, vx, vz, tick
            end

            local rdx, rdz = tx - px, tz - pz
            local rdist = math.sqrt(rdx * rdx + rdz * rdz)
            local want = desired_gear(rec.gear, rdist)
            local old_g = rec.gear
            if want > rec.gear and (tick - rec.changed) >= pr.dwell_up then
                rec.gear = rec.gear + 1
                rec.changed = tick
                stats.ups = stats.ups + 1
            elseif want < rec.gear and (tick - rec.changed) >= pr.dwell_down then
                rec.gear = rec.gear - 1
                rec.changed = tick
                stats.downs = stats.downs + 1
            end
            if math.abs(rec.gear - old_g) > 1 then
                stats.skips = stats.skips + 1
            end

            active_n = active_n + 1
            g_cnt[rec.gear] = g_cnt[rec.gear] + 1

            local ox, oz = nil, nil
            if rec.gear < want and rdist > LEASH[rec.gear] then
                -- Upshift ramp: leash target distance along true direction so engine steps Walk->Jog->Run->Dash
                local sc = LEASH[rec.gear] / rdist
                ox = px + rdx * sc
                oz = pz + rdz * sc
            elseif rec.gear > want and speed > 0.9 and COAST[rec.gear] > 0 then
                -- Downshift coast: short runway along current heading to prevent slam braking
                local sc = COAST[rec.gear] / speed
                ox = px + vx * sc
                oz = pz + vz * sc
            end
            if ox and oz then
                ox = clamp(ox, -52.0, 52.0)
                oz = clamp(oz, -33.5, 33.5)
                out_blob = f32_b(ox) .. f32_b(oz) .. u32_b(1) .. u32_b(0)
                ov_n = ov_n + 1
            end
        else
            if is_def then ex_n = ex_n + 1 end
            st[pid] = nil
        end
        entries[pid + 1] = out_blob or "\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0"
    end

    seq = (seq + 2) % 0x40000000
    memory.write(data + 0x10, u32_b(seq + 1))
    memory.write(data + 0x14, u32_b(tick))
    memory.write(data + OUT_OFF, table.concat(entries))
    memory.write(data + 0x10, u32_b(seq))

    last_tick = tick
    stats.active = active_n
    stats.overrides = ov_n
    stats.exempt = ex_n
    stats.g = g_cnt
    stats.raw_hits = total_hits

    note = string.format("%s | D:%d ov:%d ex:%d | G1:%d G2:%d G3:%d G4:%d | up:%d dn:%d skip:%d | hits:%d",
        pr.name, active_n, ov_n, ex_n, g_cnt[1], g_cnt[2], g_cnt[3], g_cnt[4],
        stats.ups, stats.downs, stats.skips, total_hits)

    if total_hits > 0 and (last_log == 0 or tick >= last_log + 2000 or tick < last_log) then
        last_log = tick
        logf("tick %d | %s", tick, note)
    end
end

local function install(ctx)
    local order = (ctx and ctx.exe_name and ctx.exe_name:lower():find("pes2021", 1, true))
        and { "steam", "fl27" } or { "fl27", "steam" }
    local matched = nil
    for _, k in ipairs(order) do
        local c = ENV_CFGS[k]
        if safe_read(base + c.hook, #ORIG_15) == ORIG_15 and safe_read(base + c.check, 5) == "\xe8\x0b\xfc\x00\x00" then
            ec = c; HOOK_RVA = c.hook; RET_RVA = c.ret; matched = k; break
        end
    end
    if not matched then
        note = "Guard mismatch (FL27/Steam10702)"
        logf("OFF: %s", note)
        return false
    end
    local addr = base + HOOK_RVA
    if not ensure_ffi() then
        note = "FFI unavailable"
        return false
    end
    local p = to_num(ffi.C.VirtualAlloc(nil, 4096, 0x3000, 0x40))
    if not valid(p) then
        note = "VirtualAlloc failed"
        return false
    end
    cave = p
    data = p + DATA_OFF
    local header = u64_b(0) .. u64_b(base + RET_RVA) .. u32_b(0) .. u32_b(0) .. u64_b(0)
        .. string.rep("\0", 22 * 16)
        .. string.rep("\0", 0x80)
        .. string.rep("\0", 22 * 16)
    memory.write(cave, CAVE_CODE .. string.rep("\0", DATA_OFF - #CAVE_CODE) .. header)
    if safe_read(cave, #CAVE_CODE) ~= CAVE_CODE then
        note = "Cave verify failed"
        return false
    end
    patch = "\xff\x25\x00\x00\x00\x00" .. u64_b(cave) .. "\x90"
    memory.write(addr, patch)
    if safe_read(addr, #ORIG_15) ~= patch then
        pcall(memory.write, addr, ORIG_15)
        note = "Hook write failed"
        return false
    end
    hooked = true
    note = "Waiting for open play"
    logf("Active v%s [%s] | hook +0x%X -> cave 0x%X | preset=%s", M.version, ec.label, HOOK_RVA, cave, PRESETS[preset_idx].name)
    return true
end

function M.display_frame(ctx)
    if not hooked or not enabled or faulted then return end
    local ok, err = pcall(step_frame, ctx)
    if not ok then
        faulted = true
        pcall(clear_outputs)
        note = "Paused (error): " .. tostring(err)
        logf("ERROR: %s", tostring(err))
    end
end

function M.key_down(ctx, key)
    if key == VK_F8 then
        enabled = not enabled
        faulted = false
        if not enabled then reset_state("OFF (native targets)") else reset_state("ON (waiting)") end
        return true
    elseif key == VK_F7 then
        preset_idx = (preset_idx % #PRESETS) + 1
        reset_state("Preset: " .. PRESETS[preset_idx].name)
        return true
    end
end

function M.overlay_on(ctx)
    return string.format("DefenderGear v%s | F8 %s | F7 %s | %s",
        M.version, enabled and "ON" or "OFF", PRESETS[preset_idx].name, note)
end

function M.init(ctx)
    base = get_base()
    if base ~= 0x140000000 then
        logf("OFF: unexpected base 0x%X", base)
        return
    end
    if not install(ctx) then return end
    ctx.register("display_frame", M.display_frame)
    ctx.register("key_down", M.key_down)
    ctx.register("overlay_on", M.overlay_on)
end

return M

end
local _ok_3, _mod_3 = _safe_call(_load_sub_3)
if not _ok_3 then log('[Fox_CarryLab.lua] Failed to load Fox_DefenderGear: ' .. tostring(_mod_3)) end

local function _dispatch(evt, ...)
    local list = _hooks[evt]
    if not list then return end
    for i = 1, #list do
        local ok, err = _safe_call(list[i].fn, ...)
        if not ok then log('[Fox_CarryLab.lua:' .. list[i].tag .. ':' .. evt .. '] ' .. tostring(err)) end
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
        local ok, err = _call_init(_mod_1.init, ctx, 'Fox_AnalogCarry')
        if not ok then log('[Fox_CarryLab.lua] init error in Fox_AnalogCarry: ' .. tostring(err)) end
    end
    if _ok_2 and type(_mod_2) == 'table' and type(_mod_2.init) == 'function' then
        local ok, err = _call_init(_mod_2.init, ctx, 'Fox_CPUCarryLab')
        if not ok then log('[Fox_CarryLab.lua] init error in Fox_CPUCarryLab: ' .. tostring(err)) end
    end
    if _ok_3 and type(_mod_3) == 'table' and type(_mod_3.init) == 'function' then
        local ok, err = _call_init(_mod_3.init, ctx, 'Fox_DefenderGear')
        if not ok then log('[Fox_CarryLab.lua] init error in Fox_DefenderGear: ' .. tostring(err)) end
    end
    ctx.register('display_frame', _bundle.display_frame)
    ctx.register('key_down', _bundle.key_down)
    ctx.register('overlay_on', _bundle.overlay_on)
    ctx.register('set_teams', _bundle.set_teams)
    ctx.register('context_reset', _bundle.context_reset)
    ctx.register('after_set_conditions', _bundle.after_set_conditions)
    log('[Fox_CarryLab.lua] Ready (3 submodules)')
end

return _bundle
