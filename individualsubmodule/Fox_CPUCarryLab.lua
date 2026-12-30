-- Movement Project 2.0 | Independent submodule: Fox_CPUCarryLab.lua
-- Extracted from: Fox_Movement.lua :: Fox_CarryLab :: Fox_CPUCarryLab.lua (do NOT enable alongside its parent consolidated Fox_* module)
-- Standalone helper preamble (extracted from Movement Project 2.0)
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

-- CPU Carry Lab 0.5.3 (merged Fox_AdaptiveCPU 0.1.1 + HoldScan/SlowTurn/SeqGear), FL27 EF263E8533D7.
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
local code="\x41\x52\x4c\x8d\x15\xde\x01\x00\x00\x9c\x41\x50\x41\x51\x50\x48\x83\xec\x10\x0f\x11\x14\x24\x45\x8b\x42\x10\x41\xf7\xc0\x01\x00\x00\x00\x0f\x85\x7e\x01\x00\x00\x4d\x8b\x4a\x08\x4d\x8b\x09\x4d\x85\xc9\x0f\x84\x6e\x01\x00\x00\xe9\xaa\x08\x00\x00\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x41\xff\x42\x40\x41\x83\x7d\x00\x04\x75\x1a\x41\x8b\x45\x08\x83\xf8\x2c\x0f\x83\xdd\x00\x00\x00\x41\xff\x84\x82\x80\x00\x00\x00\xe9\xd0\x00\x00\x00\x4d\x39\xf5\x0f\x84\xc7\x00\x00\x00\x41\x83\x7d\x00\x03\x0f\x85\xbc\x00\x00\x00\x41\x8b\x45\x08\x83\xe8\x04\x83\xf8\x02\x0f\x87\xac\x00\x00\x00\x41\xff\x42\x44\xe9\x78\x0b\x00\x00\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x45\x3b\x42\x10\x75\x3c\x45\x3b\x42\x4c\x74\x36\x45\x89\x42\x4c\x41\xff\x42\x48\x41\x83\x7a\x2c\x01\x75\x27\x41\xc7\x45\x00\x04\x00\x00\x00\x41\x89\x45\x08\x66\x41\xc7\x45\x10\x00\x00\x83\xf8\x0b\x75\x0b\x41\xc6\x45\x11\x01\x41\xff\x42\x50\xeb\x04\x41\xff\x42\x54\x0f\x10\x14\x24\x48\x83\xc4\x10\x58\x41\x59\x41\x58\x9d\x41\x5a\xff\x25\x2b\x00\x00\x00"
local hs_addr=base+0x2130d12
local hs_orig="\x83\xeb\x03\x0f\x84\xf8\x00\x00\x00\x83\xeb\x01\x0f\x84\xa8\x00\x00\x00"
local hs_code="\x41\x52\x4c\x8d\x15\xf7\x02\x00\x00\x9c\x41\x50\x41\x51\x41\x53\x50\x48\x83\xec\x20\xf3\x0f\x7f\x04\x24\xf3\x0f\x7f\x4c\x24\x10\x41\xff\x42\x70\x83\xfb\x02\x75\x09\x41\xff\x42\x74\xe9\x41\x02\x00\x00\x83\xfb\x03\x75\x06\x41\xff\x42\x78\xeb\x20\x83\xfb\x04\x75\x06\x41\xff\x42\x7c\xeb\x15\x83\xfb\x05\x75\x09\x41\xff\x82\x80\x00\x00\x00\xeb\x07\x41\xff\x82\x84\x00\x00\x00\x45\x8b\x42\x20\x41\xf7\xc0\x01\x00\x00\x00\x0f\x85\x05\x02\x00\x00\x4d\x8b\x4a\x00\x4d\x8b\x09\x4d\x85\xc9\x0f\x84\xf5\x01\x00\x00\xe9\xe1\x05\x00\x00\x90\x90\x90\x90\x90\xe9\x73\x07\x00\x00\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x48\x85\xff\x74\x0a\x8b\x87\xa0\x02\x00\x00\x41\x89\x42\x60\x41\x83\x7a\x38\x01\x75\x1d\x41\x83\x7a\x34\x01\x75\x16\x83\xfb\x04\x77\x11\x41\xff\x82\x88\x00\x00\x00\xbb\x02\x00\x00\x00\xe9\x42\x01\x00\x00\x41\x83\x7a\x40\x01\x0f\x85\xd0\x00\x00\x00\x83\xfb\x04\x0f\x82\xc7\x00\x00\x00\x41\x83\x7a\x48\x01\x75\x19\xbb\x03\x00\x00\x00\x41\xff\x82\x94\x00\x00\x00\x41\xc7\x42\x68\x03\x00\x00\x00\xe9\x0e\x01\x00\x00\x41\x83\x7a\x44\x01\x0f\x85\x9c\x00\x00\x00\x48\x85\xff\x0f\x84\x93\x00\x00\x00\xf3\x0f\x10\x87\xa0\x02\x00\x00\xf3\x41\x0f\x5c\x42\x3c\xf3\x41\x0f\x10\x4a\x58\x41\xb8\x03\x00\x00\x00\x41\x0f\x2f\x42\x54\x76\x0f\xf3\x0f\x5c\xc1\x41\xff\xc8\x75\xf0\x41\xb8\x03\x00\x00\x00\x41\x0f\x2f\x42\x6c\x73\x09\xf3\x0f\x58\xc1\x41\xff\xc8\x75\xf0\x41\x0f\x54\x82\xa0\x00\x00\x00\xf3\x41\x0f\x11\x42\x64\x41\x0f\x2f\x42\x50\x72\x1d\xbb\x03\x00\x00\x00\x41\xff\x82\x90\x00\x00\x00\x45\x89\x4a\x5c\x41\xc7\x42\x68\x02\x00\x00\x00\xe9\x88\x00\x00\x00\xe9\xad\xfe\xff\xff\x90\x90\x83\xfb\x05\x72\x15\xff\xcb\x41\xff\x82\x8c\x00\x00\x00\x45\x89\x4a\x5c\x41\xc7\x42\x68\x01\x00\x00\x00\x41\x83\xba\xb0\x00\x00\x00\x01\x75\x72\x45\x3b\x9a\xc4\x00\x00\x00\x75\x54\x45\x8b\x82\xb4\x00\x00\x00\x41\x83\xf8\x02\x72\x47\x41\x83\xf8\x06\x77\x41\x44\x89\xc8\x41\x2b\x82\xb8\x00\x00\x00\x3d\x2c\x01\x00\x00\x77\x30\x44\x39\xc3\x74\x40\x72\x29\x41\x3b\x82\xbc\x00\x00\x00\x73\x0c\x44\x89\xc3\x41\xff\x82\xc0\x00\x00\x00\xeb\x29\x41\xff\xc0\x44\x39\xc3\x76\x0c\x44\x89\xc3\x41\xff\x82\xc0\x00\x00\x00\xeb\x00\x41\x89\x9a\xb4\x00\x00\x00\x45\x89\x8a\xb8\x00\x00\x00\x45\x89\x9a\xc4\x00\x00\x00\xf3\x0f\x6f\x04\x24\xf3\x0f\x6f\x4c\x24\x10\x48\x83\xc4\x20\x58\x41\x5b\x41\x59\x41\x58\x9d\x41\x5a\x83\xeb\x03\x75\x06\xff\x25\x71\x00\x00\x00\x83\xeb\x01\x75\x06\xff\x25\x6e\x00\x00\x00\xff\x25\x70\x00\x00\x00"
local ref_guard="\x4d\x3b\x8a\x40\x01\x00\x00\x0f\x85\xb2\xf8\xff\xff\x49\x8b\x82\x60\x01\x00\x00\x49\x39\x81\x58\x02\x00\x00\x0f\x85\x9e\xf8\xff\xff\x41\x80\xb9\x60\x02\x00\x00\x01\x0f\x85\x90\xf8\xff\xff\x49\x8b\x81\x68\x02\x00\x00\x48\x3d\x00\x00\x01\x00\x0f\x82\x7d\xf8\xff\xff\x49\x3b\x82\x48\x01\x00\x00\x0f\x85\x70\xf8\xff\xff\x48\x8b\x40\x10\x48\x3d\x00\x00\x01\x00\x0f\x82\x60\xf8\xff\xff\x48\x83\xc0\x08\x49\x3b\x42\x18\x0f\x85\x52\xf8\xff\xff\x49\x83\xb9\x70\x02\x00\x00\x00\x74\x0d\x49\x39\x81\x70\x02\x00\x00\x0f\x85\x3b\xf8\xff\xff\x83\xb8\x6c\x11\x00\x00\x01\x0f\x85\x2e\xf8\xff\xff\x8b\x80\x98\x11\x00\x00\x41\x2b\x42\x14\x83\xf8\x02\x0f\x87\x1b\xf8\xff\xff\x49\x8b\x82\x68\x01\x00\x00\x49\x39\x81\x50\x29\x00\x00\x0f\x85\x07\xf8\xff\xff\x41\x80\xb9\x58\x29\x00\x00\x01\x0f\x85\xf9\xf7\xff\xff\x49\x8b\x81\x60\x29\x00\x00\x48\x3d\x00\x00\x01\x00\x0f\x82\xe6\xf7\xff\xff\x49\x3b\x82\x50\x01\x00\x00\x0f\x85\xd9\xf7\xff\xff\x48\x8b\x40\x10\x48\x3d\x00\x00\x01\x00\x0f\x82\xc9\xf7\xff\xff\x48\x83\xc0\x08\x49\x3b\x82\x58\x01\x00\x00\x0f\x85\xb8\xf7\xff\xff\x49\x83\xb9\x68\x29\x00\x00\x00\x74\x0d\x49\x39\x81\x68\x29\x00\x00\x0f\x85\xa1\xf7\xff\xff\x8b\x80\x1c\x60\x02\x00\x83\xf8\x15\x0f\x87\x92\xf7\xff\xff\x41\x3b\x42\x20\x0f\x85\x88\xf7\xff\xff\x48\x85\xf6\x0f\x84\x7f\xf7\xff\xff\x4c\x8b\x0e\x4d\x85\xc9\x0f\x84\x73\xf7\xff\xff\x41\x39\x01\x0f\x85\x6a\xf7\xff\xff\x45\x3b\x42\x10\x0f\x85\x60\xf7\xff\xff\xe9\x66\xf6\xff\xff\x4d\x3b\x8a\xd0\x00\x00\x00\x0f\x85\x02\xfc\xff\xff\x49\x8b\x82\xf0\x00\x00\x00\x49\x39\x81\x58\x02\x00\x00\x0f\x85\xee\xfb\xff\xff\x41\x80\xb9\x60\x02\x00\x00\x01\x0f\x85\xe0\xfb\xff\xff\x49\x8b\x81\x68\x02\x00\x00\x48\x3d\x00\x00\x01\x00\x0f\x82\xcd\xfb\xff\xff\x49\x3b\x82\xd8\x00\x00\x00\x0f\x85\xc0\xfb\xff\xff\x48\x8b\x40\x10\x48\x3d\x00\x00\x01\x00\x0f\x82\xb0\xfb\xff\xff\x48\x83\xc0\x08\x49\x3b\x42\x28\x0f\x85\xa2\xfb\xff\xff\x49\x83\xb9\x70\x02\x00\x00\x00\x74\x0d\x49\x39\x81\x70\x02\x00\x00\x0f\x85\x8b\xfb\xff\xff\x83\xb8\x6c\x11\x00\x00\x01\x0f\x85\x7e\xfb\xff\xff\x8b\x80\x98\x11\x00\x00\x41\x89\xc3\x41\x2b\x42\x24\x83\xf8\x02\x0f\x87\x68\xfb\xff\xff\x49\x8b\x82\xf8\x00\x00\x00\x49\x39\x81\x50\x29\x00\x00\x0f\x85\x54\xfb\xff\xff\x41\x80\xb9\x58\x29\x00\x00\x01\x0f\x85\x46\xfb\xff\xff\x49\x8b\x81\x60\x29\x00\x00\x48\x3d\x00\x00\x01\x00\x0f\x82\x33\xfb\xff\xff\x49\x3b\x82\xe0\x00\x00\x00\x0f\x85\x26\xfb\xff\xff\x48\x8b\x40\x10\x48\x3d\x00\x00\x01\x00\x0f\x82\x16\xfb\xff\xff\x48\x83\xc0\x08\x49\x3b\x82\xe8\x00\x00\x00\x0f\x85\x05\xfb\xff\xff\x49\x83\xb9\x68\x29\x00\x00\x00\x74\x0d\x49\x39\x81\x68\x29\x00\x00\x0f\x85\xee\xfa\xff\xff\x8b\x80\x1c\x60\x02\x00\x83\xf8\x15\x0f\x87\xdf\xfa\xff\xff\x41\x3b\x42\x30\x0f\x85\xd5\xfa\xff\xff\x48\x85\xf6\x0f\x84\xcc\xfa\xff\xff\x4c\x8b\x0e\x4d\x85\xc9\x0f\x84\xc0\xfa\xff\xff\x41\x39\x01\x0f\x85\xb7\xfa\xff\xff\x45\x3b\x42\x20\x0f\x85\xad\xfa\xff\xff\x45\x89\xd9\x41\x89\xc3\xe9\x18\xf9\xff\xff\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x41\x0f\x2f\x42\x4c\x0f\x8a\xec\xf9\xff\xff\x0f\x83\xcc\xf9\xff\xff\x83\xfb\x04\x0f\x82\xdd\xf9\xff\xff\x83\xfb\x05\x0f\x87\xd4\xf9\xff\xff\x41\x83\xba\xc8\x00\x00\x00\x02\x75\x3a\x0f\x2f\x05\x5c\x00\x00\x00\x77\x31\x83\xbf\xb4\x02\x00\x00\x00\x75\x28\x44\x89\xc8\x41\x2b\x82\x14\x01\x00\x00\x83\xf8\x4b\x72\x19\x45\x89\x8a\x14\x01\x00\x00\xf0\x41\xff\x82\x10\x01\x00\x00\xbb\x06\x00\x00\x00\xe9\xf7\xf9\xff\xff\x41\x83\xba\xc8\x00\x00\x00\x00\x0f\x84\x82\xf9\xff\xff\x83\xfb\x05\x0f\x84\xe0\xf9\xff\xff\xbb\x05\x00\x00\x00\xf0\x41\xff\x82\xcc\x00\x00\x00\xe9\xce\xf9\xff\xff\x00\x00\xb0\x41\x41\x8b\x42\x24\x83\xf8\x0b\x74\x09\x83\xf8\x0e\x0f\x85\x07\x01\x00\x00\xf0\x41\xff\x82\x80\x01\x00\x00\x83\xbf\xb4\x02\x00\x00\x00\x0f\x85\xad\x00\x00\x00\x4c\x8b\x4e\x30\x4d\x85\xc9\x0f\x84\xd8\x00\x00\x00\x45\x8b\x49\x08\x45\x89\x8a\x9c\x01\x00\x00\x41\x83\xe9\x01\x41\x83\xf9\x05\x0f\x87\xbf\x00\x00\x00\x41\x83\xf9\x01\x77\x0a\xf0\x41\xff\x82\xa4\x01\x00\x00\xeb\x0e\x41\x83\xf9\x02\x74\x08\xf0\x41\xff\x82\xa0\x01\x00\x00\xf3\x41\x0f\x10\x55\x0c\xf3\x41\x0f\x5c\x52\x28\x66\x41\x0f\x7e\xd1\x41\x81\xe1\xff\xff\xff\x7f\x41\x81\xf9\x00\x00\xb4\x43\x77\x3b\x83\xf8\x0b\x74\x1c\x41\x81\xf9\x00\x00\xc8\x41\x0f\x86\x4b\xf4\xff\xff\x41\x81\xf9\x00\x80\xa7\x43\x0f\x83\x3e\xf4\xff\xff\xeb\x1a\x41\x81\xf9\x00\x00\x08\x42\x0f\x86\x2f\xf4\xff\xff\x41\x81\xf9\x00\x00\xa3\x43\x0f\x83\x22\xf4\xff\xff\xf0\x41\xff\x82\x8c\x01\x00\x00\xe9\x57\xf4\xff\xff\x41\x89\x82\xc8\x01\x00\x00\x45\x8b\x4a\x20\x45\x89\x8a\xcc\x01\x00\x00\x44\x8b\x8f\xb4\x02\x00\x00\x45\x89\x8a\xa8\x01\x00\x00\x45\x8b\x4a\x14\x45\x89\x8a\xac\x01\x00\x00\xf0\x41\xff\x82\x84\x01\x00\x00\xe9\x1f\xf4\xff\xff\xf0\x41\xff\x82\x88\x01\x00\x00\xe9\x12\xf4\xff\xff\x83\xf8\x00\x0f\x85\x09\xf4\xff\xff\x41\x83\x7a\x2c\x01\x0f\x85\xfe\xf3\xff\xff\x41\x83\xba\x90\x01\x00\x00\x01\x0f\x85\xf0\xf3\xff\xff\x41\x8b\x82\xd0\x01\x00\x00\x85\xc0\x0f\x84\xe1\xf3\xff\xff\x41\x3b\x82\xd4\x01\x00\x00\x0f\x84\xd4\xf3\xff\xff\x45\x3b\x42\x10\x0f\x85\xca\xf3\xff\xff\x41\x83\xba\xd8\x01\x00\x00\x01\x75\x08\xf0\x41\xff\x82\xdc\x01\x00\x00\xf0\x41\xff\x82\xb0\x01\x00\x00\xf3\x41\x0f\x10\x92\x94\x01\x00\x00\xf3\x41\x0f\x5c\x55\x0c\xf3\x41\x0f\x59\x92\xc4\x01\x00\x00\x66\x41\x0f\x7e\xd1\x45\x89\x8a\xbc\x01\x00\x00\x41\x81\xf9\x00\x00\x00\x3f\x0f\x82\x97\x00\x00\x00\x45\x85\xc9\x0f\x88\x8e\x00\x00\x00\x41\x81\xf9\x00\x00\xf0\x41\x0f\x87\x9f\x00\x00\x00\x83\xbf\xb4\x02\x00\x00\x00\x75\x0a\xf3\x0f\x5d\x15\x9b\x00\x00\x00\xeb\x08\xf3\x0f\x5d\x15\x95\x00\x00\x00\xf3\x41\x0f\x59\x92\xc4\x01\x00\x00\xf3\x41\x0f\x58\x55\x0c\x66\x41\x0f\x7e\xd1\x41\x81\xf9\x00\x00\xb4\x43\x77\x67\x45\x3b\x42\x10\x0f\x85\x27\xf3\xff\xff\x41\x89\x82\xd4\x01\x00\x00\x45\x89\x4d\x0c\x41\x83\xba\xd8\x01\x00\x00\x01\x75\x08\xf0\x41\xff\x82\xe0\x01\x00\x00\xf0\x41\xff\x82\x98\x01\x00\x00\x83\xbf\xb4\x02\x00\x00\x00\x0f\x84\xf5\xf2\xff\xff\xf0\x41\xff\x82\xc0\x01\x00\x00\xe9\xe8\xf2\xff\xff\x45\x3b\x42\x10\x0f\x85\xde\xf2\xff\xff\x41\x89\x82\xd4\x01\x00\x00\xf0\x41\xff\x82\xb4\x01\x00\x00\xe9\xca\xf2\xff\xff\xf0\x41\xff\x82\xb8\x01\x00\x00\xe9\xbd\xf2\xff\xff\x00\x00\x90\x41\x00\x00\x10\x41\x90\x90\x90\x90\x90\x90"
local mem,hs_mem,hook,hs_hook,read
-- Read-only telemetry for MatchRecorder. Count each rejected frame once.
local diag={status="init",sent=0,checks=0}
local function status(k)
    diag.status=k
    diag[k]=(diag[k] or 0)+1
end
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
local cc_b = {}
local cc_read_raw, cc_read_into, cc_void_t
local function cc_u64_u32p(u32p, byte_off)
    local k = byte_off * 0.25
    local lo, hi = u32p[k], u32p[k + 1]
    if hi >= 2147483648 then hi = hi - 4294967296 end
    return lo + hi * 4294967296
end
local function integer(buf,off,kind)
    if not buf then return nil end
    if cc_b.tmp_u8 then
        if type(buf)=="cdata" then
            local u32p,i32p,u8p
            if buf==cc_b.ctrl_buf then i32p,u8p=cc_b.ctrl_i32,cc_b.ctrl_u8
            elseif buf==cc_b.buf then u32p,i32p,u8p=cc_b.buf_u32,cc_b.buf_i32,cc_b.buf_u8 end
            if u8p then
                if off%4==0 then
                    if kind=="i64" and u32p then return cc_u64_u32p(u32p,off)
                    elseif (not kind or kind=="i32") and i32p then return i32p[off*0.25] end
                end
                local tu=cc_b.tmp_u8
                local n=(kind=="i64") and 8 or 4
                for j=0,n-1 do tu[j]=u8p[off+j] end
                if kind=="i64" then return cc_u64_u32p(cc_b.tmp_u32,0)
                elseif kind=="f" then return cc_b.tmp_f32[0]
                else return cc_b.tmp_i32[0] end
            end
        else
            if kind=="i64" then
                local b0,b1,b2,b3,b4,b5,b6,b7=buf:byte(off+1,off+8)
                if not b7 then return nil end
                local lo=b0+b1*256+b2*65536+b3*16777216
                local hi=b4+b5*256+b6*65536+b7*16777216
                if hi>=2147483648 then hi=hi-4294967296 end
                return lo+hi*4294967296
            elseif kind=="f" then
                local b0,b1,b2,b3=buf:byte(off+1,off+4)
                if not b3 then return nil end
                local tu=cc_b.tmp_u8
                tu[0]=b0; tu[1]=b1; tu[2]=b2; tu[3]=b3
                return cc_b.tmp_f32[0]
            else
                local b0,b1,b2,b3=buf:byte(off+1,off+4)
                if not b3 then return nil end
                local v=b0+b1*256+b2*65536+b3*16777216
                if kind~="u32" and v>=2147483648 then v=v-4294967296 end
                return v
            end
        end
    end
    return tonumber(memory.unpack(kind or "i32",buf:sub(off+1,off+(kind=="i64" and 8 or 4))))
end
local function num(p)
    if cc_read_raw and cc_b.buf_i32 then
        if cc_read_raw(p,4) then return cc_b.buf_i32[0] end
        return nil
    end
    return integer(read(p,4),0)
end
local function ptr(p)
    if cc_read_raw and cc_b.buf_u32 then
        if cc_read_raw(p,8) then return cc_u64_u32p(cc_b.buf_u32,0) end
        return nil
    end
    return integer(read(p,8),0,"i64")
end
local function valid(v) return v and v>=65536 and v<0x7ffffffff000 end
local cc_b_m, cc_b_cache, cc_b_uses = nil, {}, 0
local function body(m,off,vt,bias,team,records,roffs)
    local a=records or read(m+off,40)
    local at=roffs or 0
    if not a or integer(a,at,"i64")~=base+vt then return nil end
    local link=integer(a,at+16,"i64")
    if not valid(link) then return nil end
    if m~=cc_b_m or cc_b_uses>=400 then cc_b_m=m cc_b_cache={} cc_b_uses=0 end
    cc_b_uses=cc_b_uses+1
    local b=cc_b_cache[link]
    if not b then
        b=ptr(link+16)
        if not valid(b) then return nil end
        cc_b_cache[link]=b
    end
    local r=b+bias
    local cached=integer(a,at+24,"i64")
    if cached~=0 and cached~=r then cc_b_cache[link]=nil return nil end
    if team then
        local w=integer(a,at+32,"i64")
        if w~=0 and w~=b+0xc148 then cc_b_cache[link]=nil return nil end
        if a:byte(at+9)~=1 and cached~=r and w==0 then cc_b_cache[link]=nil return nil end
    elseif a:byte(at+9)~=1 then cc_b_cache[link]=nil return nil end
    return r,link
end
local function vec(p)
    if not p then return end
    if cc_read_raw and cc_b.buf_f32 then
        if not cc_read_raw(p,12) then return end
        local pf=cc_b.buf_f32
        local x,y,z=pf[0],pf[1],pf[2]
        if math.abs(x)<70 and math.abs(z)<50 and math.abs(y)<50 then return x,z,y end
        return
    end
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
    local dir
    if cc_read_raw and cc_b.buf_u8 then
        if cc_read_raw(r+0x254,1) then dir=cc_b.buf_u8[0] end
    else
        local d=read(r+0x254,1)
        dir=d and d:byte(1)
    end
    return {r=r,w=r-4+0xc148,dir=dir,level=bounded(num(r+0xb8a4),4),
        plan=bounded(num(r+0x8e08),2)}
end
local function setup()
    if not ensure_ffi() then return false end
    pcall(ffi.cdef,[[int __stdcall ReadProcessMemory(void*, const void*, void*, size_t, size_t*);]])
    local rpm=ffi.C.ReadProcessMemory
    local proc=ffi.cast("void*",-1)
    local buf=ffi.new("uint8_t[3072]")
    local n=ffi.new("size_t[1]")
    local ctrl_buf=ffi.new("uint8_t[2784]")
    local tmp_buf=ffi.new("uint8_t[8]")
    cc_void_t=ffi.typeof and ffi.typeof("void*") or "void*"
    if type(buf)=="cdata" then
        cc_b.buf=buf
        cc_b.buf_u8=ffi.cast("const uint8_t*",buf)
        cc_b.buf_i32=ffi.cast("const int32_t*",buf)
        cc_b.buf_u32=ffi.cast("const uint32_t*",buf)
        cc_b.buf_f32=ffi.cast("const float*",buf)
        cc_b.ctrl_buf=ctrl_buf
        cc_b.ctrl_u8=ffi.cast("const uint8_t*",ctrl_buf)
        cc_b.ctrl_i32=ffi.cast("const int32_t*",ctrl_buf)
        cc_b.tmp_buf=tmp_buf
        cc_b.tmp_u8=ffi.cast("uint8_t*",tmp_buf)
        cc_b.tmp_i32=ffi.cast("const int32_t*",tmp_buf)
        cc_b.tmp_u32=ffi.cast("const uint32_t*",tmp_buf)
        cc_b.tmp_f32=ffi.cast("const float*",tmp_buf)
        cc_b.ctrl_cb={fseq=nil,m=nil,c=nil}
    end
    cc_read_into=function(p,dst,len)
        if valid(p) and len>0 and rpm(proc,ffi.cast(cc_void_t,p),dst,len,n)~=0 and n[0]==len then
            return dst
        end
    end
    cc_read_raw=function(p,len)
        if valid(p) and len>0 and len<=3072 and rpm(proc,ffi.cast(cc_void_t,p),buf,len,n)~=0 and n[0]==len then
            return buf
        end
    end
    read=function(p,len)
        if cc_read_raw(p,len) then return ffi.string(buf,len) end
    end
    if jit and jit.off then
        pcall(jit.off,cc_read_into,true)
        pcall(jit.off,cc_read_raw,true)
        pcall(jit.off,read,true)
    end
    return read(base+0x7a4e50,5)=="\xe8\x0b\xfc\x00\x00"
end
local function controllers(m, ctx_opt)
    local c=body(m,0x168,0x2597558,4)
    if not c then return end
    local fseq=ctx_opt and ctx_opt._fox_fseq
    if cc_read_into and cc_b.ctrl_buf then
        local cb=cc_b.ctrl_cb
        if not fseq or cb.fseq~=fseq or cb.m~=m or cb.c~=c then
            if not cc_read_into(c,cc_b.ctrl_buf,24*116) then return end
            cb.fseq,cb.m,cb.c=fseq,m,c
        end
        local u8,i32=cc_b.ctrl_u8,cc_b.ctrl_i32
        local skip={}
        for j=0,23 do
            local off=j*116
            local side=u8[off]
            if u8[off+13]==0 and (u8[off+3]~=0 or i32[off*0.25+4]~=-1) then
                if side==0 or side==2 then
                    skip[side==0 and "home" or "away"]=true
                elseif side~=1 then return end
            end
        end
        return skip
    end
    local cb=ctx_opt and ctx_opt._fox_ctrl_raw
    local b
    if fseq and cb and cb.fseq==fseq and cb.m==m and cb.c==c then
        b=cb.b
    else
        b=read(c,24*116)
        if not b then return end
        if fseq and ctx_opt then ctx_opt._fox_ctrl_raw={fseq=fseq,m=m,c=c,b=b} end
    end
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
-- Require a forward lane, a clear first touch and room to stay on the pitch.
local function lane90(x,z,ux,uz,sign,opps,look_m,h_ticks)
    look_m=look_m or 8.0
    h_ticks=h_ticks or 20
    if ux*sign<0.68 or x*sign< -32 or x*sign>32 or math.abs(z+uz*math.min(9,look_m*0.8))>32 then return false end
    for _,p in ipairs(opps) do
        for k=0,(p.vx and 2 or 0) do
            local tp=k==0 and 0 or (k==1 and h_ticks*0.55 or h_ticks)
            local px=(p.vx and (p.x+p.vx*tp) or p.x)
            local pz=(p.vz and (p.z+p.vz*tp) or p.z)
            local dx,dz=px-x,pz-z
            local ahead=dx*ux+dz*uz
            local min_r=k==0 and 3.6 or 3.1
            if dx*dx+dz*dz<min_r^2 or (ahead>=0 and ahead<look_m and math.abs(dx*uz-dz*ux)<2.6+0.09*ahead) then return false end
        end
    end
    return true
end
-- A small diagonal towards the inside channel on an already forward carry.
local function inside93(x,z,ux,uz,sign,opps,held)
    local depth=x*sign
    if depth<6 or depth>(held and 41 or 38) or math.abs(z)<13.5 or math.abs(z)>33 or ux*sign<0.84 then return end
    local side=z>0 and 1 or -1
    if uz*side< -0.46 or uz*side>0.24 then return end
    local yaw=(math.atan2(ux,uz)*180/math.pi)%360
    local step=math.abs(z)>=20 and 19 or 16
    local target=yaw+side*sign*step
    if held then
        if math.abs(yaw-held.yaw)>20 then return end
        -- Refresh the bearing while keeping the original inward direction.
        target=held.target+math.max(-6,math.min(6,target-held.target))
        -- After a marginal native rejection, test a shallower diagonal against the same defenders.
        target=target-side*sign*(held.trim or 0)
    end
    local dx,dz=math.sin(math.rad(target)),math.cos(math.rad(target))
    if dz*side>=-0.06 then return end
    for _,p in ipairs(opps) do
        for k=0,(p.vx and 1 or 0) do
            local tp=k==0 and 0 or 20
            local px=p.vx and (p.x+p.vx*tp) or p.x
            local pz=p.vz and (p.z+p.vz*tp) or p.z
            local a,b=px-x,pz-z
            local along=a*dx+b*dz
            local straight=a*sign
            if a*a+b*b<(k==0 and 3.3 or 2.9)^2 or (along>0 and along<9.5 and math.abs(a*dz-b*dx)<2.6+0.11*along)
                or (straight>0 and straight<8.5 and math.abs(b)<2.4) then return end
        end
    end
    return target
end
-- A close-control specialist can beat a marker without being a sprinter.
local function feint103(a,d,pace,acc)
    local control,tight,balance=a:byte(25),a:byte(26),a:byte(42)
    if math.min(control,tight,balance)<30 or math.max(control,tight,balance)>99 then
        return d>=73 and math.floor((d+pace+acc)/3+0.5)>=71
    end
    local technique=0.46*d+0.24*tight+0.16*control+0.14*balance
    return technique>=73 and d>=65
end
local function choose(x,z,ux,uz,speed,sign,d,pace,acc,opps,technical,look_m,h_ticks)
    local score=math.floor((d+pace+acc)/3+0.5)
    if technical==nil then technical=d>=73 and score>=71 end
    local tier=score>=88 and 4 or score>=83 and 3 or score>=78 and 2 or 1
    if x*sign< -24 or x*sign>38 or speed<0.020 or ux*sign<0.04 then return 0 end
    local close,marked,blocked,race,nearest=0,0,false,true,999
    local base_sp=({8.8,8.5,8.2,8.0})[tier]
    local space=look_m and math.max(base_sp,math.min(13.0,look_m)) or base_sp
    local ht=h_ticks or 22
    -- Split first-step ability from maximum speed while keeping the lane and race checks.
    local start=math.max(0.024,math.min(0.041,0.030+(75-acc)*0.00032))
    local step=4.2
    local gx,gz=x+step*ux,z+step*uz
    if math.abs(gx)>49 or math.abs(gz)>32 then return 0 end
    local velocity=math.min(8.5,math.max(5.4,speed*58)+0.032*(acc-60))
    for _,p in ipairs(opps) do
        local dx,dz=p.x-x,p.z-z
        local a,l=ux*dx+uz*dz,math.abs(dx*uz-dz*ux)
        local gap=dist(dx,dz)
        nearest=math.min(nearest,gap)
        if gap<4.5 then close=close+1 end
        if gap>=1.4 and gap<=5.35 and a>=0.4 and l<=3.0 then marked=marked+1 end
        if a>=0 and a<space and l<2.7+a*0.11 then blocked=true end
        if p.vx then
            local px,pz=p.x+p.vx*ht,p.z+p.vz*ht
            local fa,fl=ux*(px-x)+uz*(pz-z),math.abs((px-x)*uz-(pz-z)*ux)
            if fa>=0 and fa<space and fl<2.55+fa*0.10 then blocked=true end
        end
        -- Estimate the race at the projected next touch, with defender velocity accounted for.
        local rx=p.vx and (p.x+p.vx*ht*0.5) or p.x
        local rz=p.vz and (p.z+p.vz*ht*0.5) or p.z
        if dist(rx-gx,rz-gz)/8.3 < step/velocity+0.06 then race=false end
    end
    if marked==1 and nearest>=1.4 and close<=1 and technical and speed<0.145 then return 11 end
    if not blocked and race and close==0 and speed>=start and lane90(x,z,ux,uz,sign,opps,look_m,ht) then return 14 end
    return 0
end
local prev,lastTry,lastTick,matchPtr,summary,seenSeq
local pending91,lastNative91
local inward95,token95=nil,0
local function drop95()
    if inward95 then diag.cutCancel95=(diag.cutCancel95 or 0)+1 end
    inward95=nil
end
local function renew95(id,t,x,z,vx,vz,speed,sign,opp,fresh,ready,turning)
    local p=inward95
    if p and num(mem+0x1d4)==p.token then
        -- Native acknowledgment covers both a write and an already-inward command.
        -- Retry the latter only while the runner is still tracking straight.
        local already=num(mem+0x1b4)
        if not already or not p.already or already<=p.already or not p.applied or num(mem+0x198)~=p.applied
            or p.retried or vz*(z>0 and 1 or -1)< -speed*0.12 then
            inward95=nil
            return
        end
        token95=token95%0x3fffffff+1
        p.token,p.retried,p.trim=token95,true,0
    end
    if p and t-p.born>((x*sign<32 and p.x*sign<32) and 24 or 18) then
        diag.cutExpire95=(diag.cutExpire95 or 0)+1
        inward95=nil
        return
    end
    if not ready or not opp or speed<0.018 or speed>=0.21 then drop95() return end
    if p then
        if p.id~=id or sign~=p.sign or p.z*z<=0 or t<=p.born or dist(x-p.x,z-p.z)>3.2 then
            drop95() return
        end
        -- No replay of an old native command. Test the lane again against all 11 opponents.
        local wide=num(mem+0x1b8)
        if wide and p.wide and wide>p.wide and num(mem+0x1d0)==p.token then
            p.wide=wide
            local delta=integer(read(mem+0x1bc,4),0,"f")
            if delta and delta>30 and delta<=38 then p.trim=math.min(9,(p.trim or 0)+delta-29) end
        end
        local target=inside93(x,z,vx/speed,vz/speed,sign,opp,p)
        if not target then drop95() return end
        if turning then return end -- wait without publishing an out-of-reach touch or an unfinished turn
        return target,true
    end
    if fresh then
        token95=token95%0x3fffffff+1
        inward95={id=id,sign=sign,x=x,z=z,born=t,token=token95,
            already=num(mem+0x1b4),applied=num(mem+0x198),wide=num(mem+0x1b8),
            yaw=(math.atan2(vx,vz)*180/math.pi)%360,target=fresh}
        diag.cutStart95=(diag.cutStart95 or 0)+1
        return fresh,false
    end
end
local hs_active,hs_until,hs_last_end,hs_turn,hs_prev_ang,hs_prev_id=false,-1,-1000,0,nil,nil
local sideways96,settle99=false,-1
local st_hold_until,st_last_seen_tick=-1,-1000
local clear32,clear64=pack(0),q(0)
local cc_rwx = { mem = false, hs = false, u32 = nil, u64 = nil, f32 = nil, clean = false }
local function cc_probe_rwx(addr)
    if not ffi or not ffi.cast or not addr or addr < 0x10000 then return false end
    local ok, res = pcall(function()
        local cur = read(addr, 4)
        if not cur or #cur ~= 4 then return false end
        local p = ffi.cast("uint32_t*", ffi.cast("uint64_t", addr))
        if type(p) ~= "cdata" then return false end
        return tonumber(p[0]) == integer(cur, 0, "u32")
    end)
    return ok and res == true
end
local function hs_reset_state()
    hs_active=false hs_until=-1 hs_last_end=-1000 hs_turn=0 hs_prev_ang=nil hs_prev_id=nil
    st_hold_until=-1 st_last_seen_tick=-1000
    if hs_mem then
        if cc_rwx.hs and cc_b.hs_u32 then
            cc_b.hs_u32[45]=0; cc_b.hs_u32[46]=0
        else
            memory.write(hs_mem+0xb4,clear64)
        end
    end
end
local function hs_clear_emit()
    if hs_mem then
        if cc_rwx.hs and cc_b.hs_u32 then
            local hu=cc_b.hs_u32
            hu[10]=0; hu[11]=0
            hu[13]=0
            hu[17]=0; hu[18]=0
        else
            memory.write(hs_mem+0x28,clear64)
            memory.write(hs_mem+0x34,clear32)
            memory.write(hs_mem+0x44,clear64)
        end
    end
end
-- Sample counter differences only across a contiguous emitted fake window.
-- Native observations and sent commands have different semantics.
local window105
local function finish105(reason)
    local w=window105
    window105=nil
    if not w or not mem or not log then return end
    local function diff(off)
        local v=num(mem+off)
        return v and w[off] and v-w[off] or -1
    end
    log(string.format("[Feint105] slot=%d first=%d last=%d frames=%d early=%d checks=%d busy=%d state=%d heading=%d sent=%d observed=%d calls=%d carries=%d end=%s",
        w.id,w.first,w.last,w.frames,w.early,diff(0x180),diff(0x184),diff(0x188),diff(0x18c),diff(0x50),diff(0xac),diff(0x40),diff(0x44),reason))
end
local function track105(id,t,active,early)
    if window105 and (not active or id~=window105.id or t-window105.last>2) then
        finish105(id~=window105.id and "switch" or "closed")
    end
    if not active then return end
    if not window105 then
        window105={id=id,first=t,frames=0,early=0}
        for _,off in ipairs({0x180,0x184,0x188,0x18c,0x50,0xac,0x40,0x44}) do window105[off]=num(mem+off) end
    end
    window105.last=t
    window105.frames=window105.frames+1
    if early then window105.early=window105.early+1 end
end
local function reset()
    window105=nil
    diag.request=0
    diag.scan103=nil
    diag.pauseStarts95,diag.pauseTicks95,diag.pauseOpen95,diag.pauseLen95=0,0,0,nil
    inward95=nil pending91=nil lastNative91=nil opp_vel116={}
    prev=nil lastTry=-1000 lastTick=nil matchPtr=nil summary=-1
    hs_reset_state()
    if mem then
        if cc_rwx.mem and cc_b.mem_u32 then
            cc_b.mem_u32[6]=0; cc_b.mem_u32[7]=0
        else
            memory.write(mem+0x18,clear64)
        end
    end
    hs_clear_emit()
    cc_rwx.clean = true
end
local function idle()
    finish105(diag.status)
    diag.request=0
    drop95()
    pending91=nil
    prev=nil hs_active=false hs_turn=0 hs_prev_ang=nil hs_prev_id=nil
    if not cc_rwx.clean then
        if cc_rwx.mem and cc_b.mem_u32 then
            cc_b.mem_u32[6]=0; cc_b.mem_u32[7]=0
        else
            memory.write(mem+0x18,clear64)
        end
        hs_clear_emit()
        cc_rwx.clean = true
    end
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
local opp_vel116={}
local opp_pool_a, opp_pool_b, opp_flip = {}, {}, false
local function read_opps(m,side,x,z,t)
    opp_flip = not opp_flip
    local opp,min_d,n_close=(opp_flip and opp_pool_a or opp_pool_b),999,0
    local n=0
    local pm_recs=read(m+0x1dc0,22*40)
    for i=(1-side)*11,(1-side)*11+10 do
        local p=body(m,0x1dc0+40*i,0x259b150,4,false,pm_recs,pm_recs and 40*i)
        if not p then return nil,nil,0 end
        local px,pz=vec(p+0x55c)
        if not px then return nil,nil,0 end
        local pv=opp_vel116[i]
        local vx,vz=nil,nil
        if pv and t and t>pv.t and t-pv.t<=12 then
            local dt=t-pv.t
            local rx,rz=(px-pv.x)/dt,(pz-pv.z)/dt
            if rx*rx+rz*rz<=0.22^2 then vx,vz=rx,rz end
        end
        if t then
            if pv then pv.x,pv.z,pv.t=px,pz,t else opp_vel116[i]={x=px,z=pz,t=t} end
        end
        n=n+1
        local row=opp[n]
        if row then row.x,row.z,row.vx,row.vz=px,pz,vx,vz else opp[n]={x=px,z=pz,vx=vx,vz=vz} end
        local gd=dist(px-x,pz-z)
        if gd<min_d then min_d=gd end
        -- A second defender 7–8.5 m away only matters if closing during the scan.
        if gd<=6.8 then n_close=n_close+1 end
    end
    for k=n+1,#opp do opp[k]=nil end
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
    local pat_ang_stock = memory.pack("f", 90.0)..memory.pack("f", 112.5)..memory.pack("f", 125.0)..memory.pack("f", 75.0)..memory.pack("f", 90.0)..memory.pack("f", 100.0)
    local pat_ang_live  = memory.pack("f", 100.0)..memory.pack("f", 122.0)..memory.pack("f", 135.0)..memory.pack("f", 75.0)..memory.pack("f", 90.0)..memory.pack("f", 100.0)
    local obj, is, ia, matched_ang
    for _, idx in ipairs({60, 58, 59, 61, 62, 63}) do
        local e2 = ptr(tbl + idx * 8)
        local o2 = valid(e2) and ptr(e2 + 8)
        local r2 = valid(o2) and read(o2, 0x140)
        if r2 then
            local s2 = r2:find(pat_safe, 1, true)
            local a2 = r2:find(pat_ang_live, 1, true)
            local pa = pat_ang_live
            if not a2 then a2 = r2:find(pat_ang_stock, 1, true); pa = pat_ang_stock end
            if s2 and a2 then obj, is, ia, matched_ang = o2, s2, a2, pa break end
        end
    end
    if not obj then
        log("[CPUCarry/Adapt] tackle.o fingerprint not matched; using FHE+CarryLab adaptation only")
        return false
    end
    tk.safe_addr = obj + is - 1
    tk.ang_addr = obj + ia - 1
    tk.orig_safe = pat_safe
    tk.orig_ang = matched_ang
    tk.mod_safe = memory.pack("f", 0.18)..memory.pack("f", 0.30)..memory.pack("f", 0.18)..memory.pack("f", 0.34)..memory.pack("f", 0.18)
    tk.mod_ang = memory.pack("f", 112.0)..memory.pack("f", 132.0)..memory.pack("f", 142.0)..memory.pack("f", 94.0)..memory.pack("f", 112.0)..memory.pack("f", 124.0)
    tk.ready = true
    log(string.format("[CPUCarry/Adapt] tackle.o verified safe=0x%X ang=0x%X (%s)", tk.safe_addr, tk.ang_addr, matched_ang == pat_ang_live and "live-ang" or "stock-ang"))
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
    local dna = ctx and ctx.fhe_dna and ctx.fhe_dna[cpu_side]
    local dna_bonus = 0.0
    if dna then
        dna_bonus = (dna.press - 0.5) * 0.22 - (dna.cover - 0.5) * 0.10 + math.max(0, (dna.level or 2) - 2) * 0.06
    end
    local rugged = clamp(base_r + (1 - press) * 0.24 + (dstyle == 0 and 0.14 or 0) + (comp / 10) * 0.12 + dna_bonus, 0, 1)
    return tech, rugged
end
-- Sample both fields together, with the original scalar reads as fallback.
local function playTick120(mi)
    if not mi then return end
    if cc_read_raw and cc_b.buf_i32 then
        if cc_read_raw(mi+0x116c,48) then
            return cc_b.buf_i32[0],cc_b.buf_i32[11]
        end
    end
    return num(mi+0x116c),num(mi+0x1198)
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
    local phase120,t=playTick120(mi)
    if phase120 ~= 1 then
        restore_tackle()
        ast.tackle_state = "PAUSED"
        return
    end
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
    local skip = controllers(m, ctx)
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
        local pm_recs = read(m + 0x1dc0, 22 * 40)
        local pm = body(m, 0x1dc0 + owner * 40, 0x259b150, 4, false, pm_recs, pm_recs and owner * 40)
        local cx, cz
        if pm then cx, cz = vec(pm + 0x55c) end
        if cx and cz then
            for i = def_side * 11, def_side * 11 + 10 do
                local dm = body(m, 0x1dc0 + i * 40, 0x259b150, 4, false, pm_recs, pm_recs and i * 40)
                local dx, dz
                if dm then dx, dz = vec(dm + 0x55c) end
                if dx and dz then
                    local gd = dist(dx - cx, dz - cz)
                    if gd < min_opp_d then min_opp_d = gd end
                    if gd <= 6.8 then swarm = swarm + 1 end
                end
            end
            if min_opp_d < 3.4 or swarm >= 3 then press_sample = 1.0
            elseif min_opp_d < 6.2 then press_sample = (6.2 - min_opp_d) / 2.8 end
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

    local live_swarm = (swarm >= 3) and 0.35 or ((swarm >= 2 and min_opp_d < 4.8) and 0.28 or ((swarm == 1 and min_opp_d < 4.2) and 0.15 or 0.0))
    local raw_desp = 0.38 * ast.user_press + 0.24 * ast.mid_trap + live_swarm
    if mid_zone and cpu_owns then raw_desp = raw_desp + 0.12 end
    ast.desp = clamp(raw_desp * (0.85 + 0.30 * tech), 0, 1)

    ast.press_react = clamp(0.55 * ast.tempo + 0.45 * ast.user_press, 0, 1)
    ast.wing_react = clamp(0.55 * ast.wing_bias + 0.45 * ast.danger_run, 0, 1)

    local want_tackle = false
    if (user_owns or owner == 255) and outside_pen_box and not in_pen_box then
        if (rugged >= 0.34) and (ast.user_press >= 0.18 or ast.danger_run >= 0.20 or ast.tempo >= 0.30 or ast.desp >= 0.18) then
            ast.rugged_tackle = clamp(rugged * (0.48 + 0.32 * ast.danger_run + 0.25 * ast.user_press), 0, 1)
            want_tackle = ast.rugged_tackle >= 0.26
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

-- La pausa: vary the safe scanning window using the team's tempo and
-- this carrier's current control, tight possession, passing and awareness.
local function pausePlan95(ctx,m,side,id)
    local team=ctx.fhe_dna and ctx.fhe_dna[side]
    local bias=({0.15,-0.04,-0.14,0,-0.17,0.03})[team and team.profile or 4] or 0
    local tempo=team and team.direct or 0.5
    local skill=0.5
    local info=body(m,0x25e0+40*id,0x259b070,8)
    local a=valid(info) and read(info+0x70,44)
    if a and body(m,0x25e0+40*id,0x259b070,8)==info then
        local first,tight,pass,readPlay=a:byte(25),a:byte(26),a:byte(28),a:byte(21)
        if math.min(first,tight,pass,readPlay)>=30 and math.max(first,tight,pass,readPlay)<=99 then
            skill=math.max(0,math.min(1,(0.25*first+0.35*tight+0.25*pass+0.15*readPlay-58)/34))
        end
    end
    local t113=ctx and ctx.fox_tactics113 and ctx.fox_tactics113[side]
    local mode113=t113 and t113.mode or 0
    local p113=0
    if mode113==1 then p113=0.18        -- H2_POSS_PIVOT: Osasuna holds ball instead of rushing long balls!
    elseif mode113==8 then p113=0.09    -- ANTI_PRESS: calmer triangles under heavy press
    elseif mode113==2 or mode113==7 then p113=-0.10 end -- OVERLOAD/ANTI_LOWBLOCK: brisker ball speed
    local stars=ctx and ctx.fox_stars113
    local is_star=stars and stars.star_slots and stars.star_slots[side] and stars.star_slots[side][id]
    if is_star then p113=p113+0.07 end  -- Star ball-carriers show calmer composure under pressure
    local patience=math.max(0,math.min(1,0.5+bias+0.52*(0.5-tempo)+0.64*(skill-0.5)+p113))
    return 10-math.floor(patience*4+0.5),60-math.floor(patience*28+0.5),5+math.floor(10*patience+0.5),patience
end
local rvis116={[0]=0.95,[1]=1.02,[2]=1.14,[3]=1.14,[4]=1.22,[5]=1.28,[6]=1.22,[7]=1.22,[8]=1.35,[9]=1.28,[10]=1.28,[11]=1.32,[12]=1.20}
local function cc_wr_u64(u32p, idx, v)
    u32p[idx] = v % 4294967296
    u32p[idx + 1] = math.floor(v / 4294967296)
end
local function cc_publish_all(m, ml, al, ai, t, mi, id, hs_emit, run90, st_vel_ang, st_vel_valid, st_force_3, request, yaw, emit, cut93, tok95, held95, side_sign)
    cc_rwx.clean = false
    if hs_mem then
        hs_seq=hs_seq+2
        if cc_rwx.hs and cc_b.hs_u32 then
            local hu, hf = cc_b.hs_u32, cc_b.hs_f32
            hu[8] = hs_seq - 1
            cc_wr_u64(hu, 52, m); cc_wr_u64(hu, 54, ml); cc_wr_u64(hu, 56, al)
            cc_wr_u64(hu, 58, ai); cc_wr_u64(hu, 60, base + 0x25969b8); cc_wr_u64(hu, 62, base + 0x259d590)
            hu[50] = run90
            hu[9] = t
            cc_wr_u64(hu, 10, mi)
            hu[12] = id; hu[13] = hs_emit; hu[14] = hs_enabled and 1 or 0
            hf[15] = st_vel_ang
            hu[16] = st_enabled and 1 or 0; hu[17] = st_vel_valid; hu[18] = st_force_3
            hu[8] = hs_seq
        else
            local refs=q(m)..q(ml)..q(al)..q(ai)..q(base+0x25969b8)..q(base+0x259d590)
            memory.write(hs_mem+0x20,pack(hs_seq-1))
            memory.write(hs_mem+0xd0,refs)
            memory.write(hs_mem+0xc8,pack(run90))
            memory.write(hs_mem+0x24,pack(t)..q(mi)..pack(id)..pack(hs_emit)..pack(hs_enabled and 1 or 0)
                ..memory.pack("f",st_vel_ang)..pack(st_enabled and 1 or 0)..pack(st_vel_valid)..pack(st_force_3))
            memory.write(hs_mem+0x20,pack(hs_seq))
        end
    end
    seq=seq+2
    if cc_rwx.mem and cc_b.mem_u32 then
        local mu, mf = cc_b.mem_u32, cc_b.mem_f32
        mu[4] = seq - 1
        cc_wr_u64(mu, 80, m); cc_wr_u64(mu, 82, ml); cc_wr_u64(mu, 84, al)
        cc_wr_u64(mu, 86, ai); cc_wr_u64(mu, 88, base + 0x25969b8); cc_wr_u64(mu, 90, base + 0x259d590)
        mu[100] = cut93 and 1 or 0
        mf[101] = cut93 or 0
        mf[113] = side_sign
        mu[116] = tok95
        mu[118] = held95 and 1 or 0
        mu[5] = t
        cc_wr_u64(mu, 6, mi)
        mu[8] = id; mu[9] = request
        mf[10] = yaw
        mu[11] = emit
        mu[4] = seq
    else
        local refs=q(m)..q(ml)..q(al)..q(ai)..q(base+0x25969b8)..q(base+0x259d590)
        memory.write(mem+16,pack(seq-1))
        memory.write(mem+0x140,refs)
        memory.write(mem+0x190,pack(cut93 and 1 or 0)..memory.pack("f",cut93 or 0))
        memory.write(mem+0x1c4,memory.pack("f",side_sign))
        memory.write(mem+0x1d0,pack(tok95))
        memory.write(mem+0x1d8,pack(held95 and 1 or 0))
        memory.write(mem+20,pack(t)..q(mi)..pack(id)..pack(request)..memory.pack("f",yaw)..pack(emit))
        memory.write(mem+16,pack(seq))
    end
end
local function frame(ctx)
    local m=ptr(base+0x36f3dc8)
    if not valid(m) or not ctx.home_team or not ctx.away_team then status("context") return idle() end
    local mi,ml=body(m,0x258,0x25969b8,8)
    local phase120,t=playTick120(mi)
    if phase120~=1 then status("state") return idle() end
    -- body() validates a nonzero cache, but FL27 often leaves it empty.
    if not t or t<1 then status("tick") return idle() end
    if mi~=matchPtr or (lastTick and t<lastTick) then reset() matchPtr=mi end
    if t==lastTick then return end
    lastTick=t
    local special95=false
    local ack=num(mem+0x4c)
    if ack and ack~=0 and ack~=seenSeq then lastTry=t seenSeq=ack pending91=nil special95=true end
    if hs_mem then
        local native=num(hs_mem+0x110)
        if native and lastNative91 and native>lastNative91 then lastTry=t pending91=nil special95=true end
        lastNative91=native
    end
    local ai,al=body(m,0x2950,0x259d590,8)
    local ball=body(m,0x28,0x259afb0,4)
    if not ai or not ball then status("body") return idle() end

    local id=num(ai+0x2601c)
    if not id or id<0 or id>21 then status("owner") return idle() end
    diag.checks=diag.checks+1
    local side=id<11 and 0 or 1
    local skip=controllers(m)
    if not skip then status("pad_invalid") return idle() end
    if skip[side==0 and "home" or "away"] then status("controller") return idle() end
    local tm=team(m,side)
    if tm.dir~=1 and tm.dir~=255 then status("direction") return idle() end
    local pm=body(m,0x1dc0+id*40,0x259b150,4)
    if not pm then status("player") return idle() end
    local x,z=vec(pm+0x55c)
    local bx,bz,by=vec(ball+0x88)
    if not x or not bx or by>0.6 or by<0 or dist(bx-x,bz-z)>1.9 then status("ball") return idle() end
    local early105=false
    local request,yaw,hs_emit,run90,cut93,held95=0,0,0,0,nil,false
    local st_vel_ang,st_vel_valid,st_force_3=0,0,0
    local old=prev
    if not old or old.id~=id or t-old.t>2 or t-old.t<1 then
        drop95()
        pending91=nil
        prev={id=id,t=t,x=x,z=z,since=t}
        hs_active=false hs_turn=0 hs_prev_ang=nil hs_prev_id=id st_hold_until=-1
        if hs_mem then memory.write(hs_mem+0xb4,clear32) end
    else
        local dx,dz=x-old.x,z-old.z
        local dt=t-old.t
        local vx,vz=dx/dt,dz/dt
        if old.vx then vx=old.vx*.65+vx*.35 vz=old.vz*.65+vz*.35 end
        local speed=dist(vx,vz)
        prev={id=id,t=t,x=x,z=z,since=old.since,vx=vx,vz=vz}
        if hs_mem and st_enabled and speed>=0.018 then
            st_vel_ang=(math.atan2(vx,vz)*180/math.pi)%360
            st_vel_valid=1
            local st_tk=num(hs_mem+0x5c)
            local st_kind=num(hs_mem+0x68)
            if st_tk and st_tk~=st_last_seen_tick and st_tk>=t-2 and st_kind==2 then
                st_last_seen_tick=st_tk
                st_hold_until=t+4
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
        -- The first native carry can arrive before a third sample from the owner.
        local first108=id%11~=0 and t-old.since<=2 and t-lastTry>=72 and speed>=0.045 and speed<0.145
            and (mode==1 or mode==3) and dist(bx-x,bz-z)<=1.2
        local need_carry=(id%11~=0 and t-old.since>=3 and t-lastTry>=72 and speed>=0.020 and speed<0.21)
        local probe104=not need_carry and id%11~=0 and t-old.since>=3 and t-lastTry>=48
            and speed>=0.020 and speed<0.145
        local drive=(mode==2 or mode==3) and id%11~=0 and speed>=0.015 and speed<0.21 and t-old.since>=2
        local need_hs=(hs_mem and hs_enabled and id%11~=0 and (hs_active or (t-old.since>=4 and t-hs_last_end>=32 and speed<=0.105)))
        local opp,min_d,n_close=nil,nil,0
        if need_carry or probe104 or need_hs or drive or first108 then
            opp,min_d,n_close=read_opps(m,side,x,z,t)
            if not opp then status("opponents") return idle() end
            prev.scanOpp100=opp
        end
        -- Keep open runs, high pressure and active dribble intentions ahead of scanning.
        local ad=ctx and ctx.fox_adapt
        local clear=drive and lane90(x,z,vx/speed,vz/speed,tm.dir==1 and 1 or -1,opp)
        if clear then
            hs_turn=0
            if st_enabled and sg_enabled and speed>=0.018 and st_force_3==0 and dist(bx-x,bz-z)<=1.45 then run90=1 end
        end
        local direction=tm.dir==1 and 1 or -1
        if drive and st_force_3==0 and speed>=0.026 and dist(bx-x,bz-z)<=1.65 then
            cut93=inside93(x,z,vx/speed,vz/speed,direction,opp)
        end
        local freeAhead=need_hs and min_d and min_d>=5 and x*direction<35 and lane90(x,z,direction,0,direction,opp)
        -- Allow a sideways receiver to wait briefly for support. Never arrest
        -- a forward carry, or pause when a second nearby opponent can close.
        local settling=speed<=0.078 and vx*direction<0.30*speed and math.abs(x)<=30
        -- Ignore a brief heading wobble during a scan. A genuine first stride wins immediately.
        local soft=hs_active and (not freeAhead or sideways96) and t<settle99 and speed<0.056 and vx*direction<0.037
            and dx*direction/dt<0.045 and min_d and min_d>=5.5
        -- An unpressured sideways first touch can wait. Forecast the nearest closing
        -- defender before shortening the old 5.4 m buffer. Never stop an open run.
        local braking103=old.vx and speed+0.001<dist(old.vx,old.vz)
        local quiet=need_hs and old.scanOpp100 and speed<0.071 and not clear and not cut93
            and vx*direction<=0.018 and dx*direction/dt<=0.025 and x*direction<28 and x*direction> -31
            and (braking103 or speed<0.033 or math.abs(vz)>math.abs(vx))
        local settle104=quiet and settling and speed<=0.060 and vx*direction<=0.010
            and min_d and min_d>=4.15 and dist(bx-x,bz-z)<=1.28
        local buffer=quiet and 4.15 or 5.4
        local approaching=false
        if need_hs and opp and old.scanOpp100 then
            local pressure=0
            for k,p in ipairs(opp) do
                local last=old.scanOpp100[k]
                local d=dist(p.x-x,p.z-z)
                local closing=(last and old.x and old.z) and math.max(0,(dist(last.x-old.x,last.z-old.z)-d)/dt) or 0
                local projected=d-math.min(0.28,closing)*9
                if projected<(quiet and 3.95 or 4.7) then approaching=true break end
                if projected<6.8 then pressure=pressure+1 end
            end
            approaching=approaching or pressure>=2
        end
        local urgent=cut93 or approaching or (clear and not soft)
            or (freeAhead and not soft and (not settling or (hs_active and not sideways96))) or x*direction>=31
            or n_close>=2 or (min_d and min_d<buffer) or (ad and ad.desperation>=0.45)
        local scan=ctx.fhe_shape
        local fresh=scan and scan.game==mi and scan.owner95==id and scan.t and t>=scan.t and t-scan.t<=2
        local release=fresh and scan.open95 and scan.release95
        if release and opp then
            local j=scan.open95
            local pm=j~=id and j>=side*11+1 and j<=side*11+10 and body(m,0x1dc0+j*40,0x259b150,4)
            local rx,rz
            if pm then rx,rz=vec(pm+0x55c) end
            if not rx then release=false else
                for _,p in ipairs(opp) do
                    if dist(p.x-rx,p.z-rz)<3.8 then release=false break end
                end
            end
        end
        -- Only defer a marginal square release, never a clear progressive lane.
        if release and settle104 and not approaching and min_d>=4.8 and scan.players104 and scan.match104==m then
            local q=scan.players104[scan.open95]
            local carrier=scan.players104[id]
            if q and carrier and carrier.skill103 and (q.x-x)*direction<4.5 and q.d and q.d>=12
                and carrier.skill103.run>=0 and math.abs(x)<24 then release=false end
        end
        urgent=urgent or release or st_force_3~=0 or special95 or inward95 or pending91
            or x*direction< -32 or dist(bx-x,bz-z)>1.45
        if hs_active then
            if urgent or not need_hs or t>=hs_until or not min_d or min_d<buffer or speed>0.105 then
                if release and t<hs_until then diag.pauseOpen95=(diag.pauseOpen95 or 0)+1 end
                hs_active=false hs_last_end=t hs_turn=0
            else hs_emit=1 end
        elseif need_hs and not urgent and min_d and min_d>=buffer+0.10 and (hs_turn>=27 or speed<=0.092) then
            local wait,gap,duration,patience=pausePlan95(ctx,m,side,id)
            local scanTurn=hs_turn>=27 or (settling and patience>=0.45 and hs_turn>=19)
            local braking=old.vx and speed+0.001<dist(old.vx,old.vz)
            local slowing=speed<=0.092 and min_d>=5.5 and
                ((speed>=0.012 and (patience>=0.35 or braking)) or
                 (speed>=0.004 and braking and patience>=0.35 and vx*direction<=0.006))
            -- Give a patient receiver time to look up while settling across the pitch.
            -- A committed forward stride, new outlet or live turn still wins.
            local receive=settling and speed<=0.064 and patience>=0.38 and min_d>=5.8
                and (braking or speed<=0.025 or math.abs(vz)>0.7*speed)
            if receive then
                wait=math.max(patience>=0.8 and 6 or 7,wait-2)
                slowing=true
            elseif freeAhead and settling and patience<0.55 and not (braking and patience>=0.35 and speed<=0.035)
                then slowing=false scanTurn=false end
            if quiet and patience>=0.23 and (not freeAhead or settling) then
                -- Give a settling touch a brief window before the next native command.
                if braking103 or speed<=0.025 or min_d<5.5 then
                    slowing=true
                    wait=math.min(wait,patience>=0.65 and 4 or (patience>=0.4 and 5 or 6))
                    if min_d<5.5 then duration=math.min(duration,5+math.floor(3*patience)) end
                end
            end
            if settle104 and patience>=0.32 and (braking103 or speed<0.022) then
                slowing=true
                wait=math.min(wait,patience>=0.62 and 4 or 5)
                duration=math.min(15,duration+2)
            end
            local rec=fresh and scan.match104==m and scan.receive110
            if settling and rec and rec.id==id and t>=rec.t and t-rec.t<=7 and not approaching then
                duration=math.max(4,math.min(15,duration+math.floor(2*rec.load+0.5)))
            end
            if (scanTurn or slowing) and t-old.since>=wait and t-hs_last_end>=gap then
                if ad and ad.user_press>=0.35 then duration=math.max(4,duration-(settle104 and 1 or 3)) end
                sideways96=freeAhead and settling
                settle99=t+(settle104 and 7 or 4)+math.floor(patience*1.9)
                hs_active=true hs_until=t+duration hs_emit=1
                diag.pauseStarts95=(diag.pauseStarts95 or 0)+1
                diag.pauseLen95=duration
            end
        end
        if need_hs then
            local veto=hs_emit==1 and "hold" or (release and "outlet") or (cut93 or inward95) and "inward"
                or (min_d and min_d<buffer and "near") or (n_close>=2 and "pair") or (approaching and "closing")
                or (clear and "run") or (freeAhead and not settling and "lane") or (urgent and "priority") or "timing"
            local checks=diag.scan103 or {}
            diag.scan103=checks
            checks[veto]=(checks[veto] or 0)+1
            checks.total=(checks.total or 0)+1
            if checks.total%300==0 and log then
                log(string.format("[CPUCarry] scan103 n=%d hold=%d outlet=%d near=%d pair=%d closing=%d run=%d lane=%d inward=%d priority=%d timing=%d",
                    checks.total,checks.hold or 0,checks.outlet or 0,checks.near or 0,checks.pair or 0,checks.closing or 0,
                    checks.run or 0,checks.lane or 0,checks.inward or 0,checks.priority or 0,checks.timing or 0))
            end
        end
        if hs_emit==1 then run90=0 diag.pauseTicks95=(diag.pauseTicks95 or 0)+1 end
        -- Short decision window. Refresh heading, owner and opposition every tick.
        if (need_carry or probe104 or first108) and hs_emit==0 and st_force_3==0 then
            diag.evaluated=(diag.evaluated or 0)+1
            local info=body(m,0x25e0+40*id,0x259b070,8)
            local a=valid(info) and read(info+0x70,44)
            if a and body(m,0x25e0+40*id,0x259b070,8)==info then
                local d,v,b=a:byte(24),a:byte(40),a:byte(44) -- 17 dribbling, 27 speed, 2B acceleration
                diag.sample92={mi=mi,t=t,id=id,d=d,v=v,b=a:byte(41),acc=b,h19=a:byte(26),h1a=a:byte(27),h29=a:byte(42)}
                if math.min(d,v,b)>=30 and math.max(d,v,b)<=99 then
                    yaw=(math.atan2(vx,vz)*180/math.pi)%360
                    local technical=feint103(a,d,v,b)
                    if probe104 and (d<79 or a:byte(26)<78 or a:byte(26)>99 or cut93 or inward95) then technical=false end
                local p104=ctx and ctx.fhe_shape and ctx.fhe_shape.players104 and ctx.fhe_shape.players104[id]
                local rm116=rvis116[p104 and p104.r or -1] or 1.15
                local c_stat=math.max(-1,math.min(1,((0.40*d+0.30*a:byte(25)+0.30*a:byte(28))-75)/22))
                local look116=math.max(9.5,math.min(14.5,(10.2+2.4*c_stat)*rm116))
                local ht116=math.max(17,math.min(43,math.floor((22+10*c_stat)*rm116+0.5)))
                request=choose(x,z,vx/speed,vz/speed,speed,direction,d,v,b,opp,technical,look116,ht116)
                    if probe104 and request~=11 then request=0 end
                    if first108 then
                        local rivals=0
                        for _,p in ipairs(opp) do
                            if dist(p.x-x,p.z-z)<=5.6 then rivals=rivals+1 end
                        end
                        if request~=11 or rivals~=1 or min_d<1.65 or min_d>4.8 or d<78
                            or vx*direction<0.4*speed or cut93 or inward95 or special95 then
                            technical=false request=0
                        else early105=true end
                    end
                    -- The smoothed vector can lag the first plant of a cut. Evaluate
                    -- the current stride too, only for a close, isolated defender.
                    if request==0 and technical and not special95 and not cut93 and not inward95
                        and (mode==1 or mode==3) and dt==1 and speed<0.145
                        and min_d>=1.5 and min_d<=4.2 and dist(bx-x,bz-z)<=1.15 then
                        local stride=dist(dx,dz)
                        if stride>=0.04 and stride<0.145 and dx*direction>=0.35*stride
                            and dx*vx+dz*vz>=0.70*stride*speed then
                            local rivals=0
                            for _,p in ipairs(opp) do
                                if dist(p.x-x,p.z-z)<5.6 then rivals=rivals+1 end
                            end
                            if rivals==1 and choose(x,z,dx/stride,dz/stride,stride,direction,d,v,b,opp,true)==11 then
                                request=11 early105=true
                                yaw=(math.atan2(dx,dz)*180/math.pi)%360
                            end
                        end
                    end
                    if request==11 and dist(bx-x,bz-z)>1.45 then
                        request=0
                        if pending91 and pending91.kind==11 then pending91=nil end
                    end
                    -- Anticipate a single head-on challenge by up to 0.6 m.
                    -- Only on a clear approach, never at the expense of a run or cut.
                    if request==0 and technical and d>=79 and a:byte(26)>=78 and a:byte(26)<=99
                        and not cut93 and not inward95 and not special95 and (mode==1 or mode==3)
                        and speed>=0.065 and speed<0.145 and vx*direction>=0.4*speed
                        and min_d>5.35 and min_d<=5.95 and dist(bx-x,bz-z)<=1.35
                        and x*direction>=-24 and x*direction<=38
                        and math.abs(x+4.2*vx/speed)<=49 and math.abs(z+4.2*vz/speed)<=32 then
                        local count,front=0,false
                        for _,p in ipairs(opp) do
                            local dx,dz=p.x-x,p.z-z
                            local gap=dist(dx,dz)
                            if gap<=6.25 then count=count+1 end
                            if gap<=5.95 and dx*vx+dz*vz>=5*speed and math.abs(dx*vz-dz*vx)<=1.65*speed then front=true end
                        end
                        if count==1 and front then request=11 early105=true end
                    end
                    -- Project a closing opponent to the next command. Do not replace an open burst.
                    if request==0 and not first108 and technical and not special95 and not cut93 and not inward95
                        and not clear and (mode==1 or mode==3) and old.scanOpp100 and d>=76
                        and min_d>=1.55 and min_d<=5.9 and speed>=0.043 and speed<0.145
                        and dist(bx-x,bz-z)<=1.35 and vx*direction>=0.25*speed and x*direction>=-24 and x*direction<=38
                        and math.abs(x+4.2*vx/speed)<=49 and math.abs(z+4.2*vz/speed)<=32 then
                        local count,front=0,false
                        for k,p in ipairs(opp) do
                            local a,b=p.x-x,p.z-z
                            local last=old.scanOpp100[k]
                            if dist(a,b)<=6.1 then count=count+1 end
                            if last and dist(a,b)<=5.9 then
                                local u,v=(p.x-last.x)/dt,(p.z-last.z)/dt
                                local ax,az=a+4*(u-vx),b+4*(v-vz)
                                if u*u+v*v<=0.21^2 and dist(ax,az)>=1.45 and dist(ax,az)<=5.2
                                    and dist(a,b)-dist(ax,az)>0.21 and ax*vx+az*vz>=0.65*speed
                                    and math.abs(ax*vz-az*vx)<2.65*speed then front=true end
                            end
                        end
                        if count==1 and front then request=11 early105=true end
                    end
                    -- Keep a short same-player retry only for a timer rejection of this intent.
                    -- The engine owns the timer. Every retry uses this frame's lane and opponent tests.
                    local lastBusy=num(mem+0x1ac)
                    if pending91 and pending91.id==id and lastBusy and lastBusy>0 and
                        num(mem+0x1cc)==id and num(mem+0x1c8)==pending91.kind and
                        lastBusy>=pending91.born and t>=lastBusy and t-lastBusy<=6 and t<=pending91.untilTick then
                        pending91.retry=true
                        local feint=pending91.kind==11
                        pending91.untilTick=math.min(pending91.born+(feint and 30 or 22),math.max(pending91.untilTick,lastBusy+(feint and 16 or 10)))
                    end
                    if request==11 and pending91 and pending91.kind==11 and pending91.id==id
                        and t<=pending91.untilTick then
                        pending91.yaw=yaw
                        if not pending91.retry then pending91.untilTick=math.min(pending91.born+30,t+14) end
                    elseif request==14 or request==11 then
                        pending91={id=id,kind=request,born=t,untilTick=t+(request==11 and 14 or 15),yaw=yaw,
                            retry=request==14 and pending91 and pending91.kind==14 and pending91.retry and lastBusy and t-lastBusy<=10}
                    elseif pending91 and pending91.kind==11 and pending91.id==id and t<=pending91.untilTick
                        and technical and not cut93 and not inward95 and speed<(pending91.retry and 0.15 or 0.145)
                        and min_d>=1.4 and min_d<=5.6 and dist(bx-x,bz-z)<=1.45
                        and x*direction>=-24 and x*direction<=38 and vx*direction>=0.04*speed
                        and math.abs(x+4.2*vx/speed)<=49 and math.abs(z+4.2*vz/speed)<=32
                        and math.abs((yaw-pending91.yaw+180)%360-180)<22 then
                        local one=0
                        for _,p in ipairs(opp) do
                            local dx,dz=p.x-x,p.z-z
                            if dist(dx,dz)<=5.6 then
                                one=one+1
                                if (dx*vx+dz*vz)>0.2*speed and math.abs(dx*vz-dz*vx)<3.25*speed then request=11 end
                            end
                        end
                        if one~=1 then request=0 end
                    elseif need_carry and request==0 and pending91 and pending91.id==id and t<=pending91.untilTick and
                        pending91.kind==14 and clear and speed>=0.022 and math.abs((yaw-pending91.yaw+180)%360-180)<16 then
                        -- Revalidate the race at the next touch before retaining a previous burst.
                        local ux,uz=vx/speed,vz/speed
                        local gx,gz=x+4.2*ux,z+4.2*uz
                        local safe=true
                        for _,p in ipairs(opp) do
                            if dist(p.x-gx,p.z-gz)<8.3*(4.2/math.max(5.4,speed*58)+0.06) then safe=false break end
                        end
                        if safe then request=14 end
                    end

                end
            end
        end
        -- Resolve the original burst/feint choice before considering any retained turn.
        if cut93 and request==14 then
            if x*direction<8 then cut93=nil else request=0 pending91=nil end
        end
        cut93,held95=renew95(id,t,x,z,vx,vz,speed,direction,opp,cut93,
            drive and not special95 and request==0 and hs_emit==0
            and dist(bx-x,bz-z)<=(inward95 and 1.9 or 1.65),st_force_3~=0 or dist(bx-x,bz-z)>1.65)
    end
    if pending91 and (t>pending91.untilTick or pending91.id~=id or st_force_3~=0 or hs_emit~=0) then pending91=nil end
    if request~=0 then
        cut93=nil
        if pending91 and pending91.retry then diag.retry94=(diag.retry94 or 0)+1 end
    end
    if request==14 and run90==1 and (mode==2 or mode==3) then run90=2 end
    -- Publish the same typed links to both native consumers inside their sequence locks.
    if ptr(base+0x36f3dc8)~=m then status("changed") return idle() end
    local mi2,ml2=body(m,0x258,0x25969b8,8)
    if mi2~=mi or ml2~=ml then status("match") return idle() end
    local ai2,al2=body(m,0x2950,0x259d590,8)
    if ai2~=ai or al2~=al then status("ai") return idle() end
    if num(mi+0x1198)~=t or num(ai+0x2601c)~=id or num(mi+0x116c)~=1 then status("changed") return idle() end
    if (mode==1 and request==14) or (mode==2 and request==11) then request=0 end
    local emit=(mode==3 or mode==1 and request==11 or mode==2 and request==14) and 1 or 0
    track105(id,t,request==11 and emit==1,early105)
    if held95 then diag.cutHeld95=(diag.cutHeld95 or 0)+1 end
    if cut93 then diag.inward93=(diag.inward93 or 0)+1 end
    cc_publish_all(m, ml, al, ai, t, mi, id, hs_emit, run90, st_vel_ang, st_vel_valid, st_force_3, request, yaw, emit, cut93, cut93 and inward95.token or 0, held95, (z>0 and 1 or -1)*(tm.dir==1 and 1 or -1))
    status("sent")
    diag.request=request
    diag.lane90=(diag.lane90 or 0)+(run90>0 and 1 or 0)
    diag.fake91=(diag.fake91 or 0)+(request==11 and 1 or 0)
    diag.push90=(diag.push90 or 0)+(request==14 and 1 or 0)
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
    if not ok then status("error") diag.mem=nil diag.hs=nil idle() mem=nil hs_mem=nil log("[CPUCarry] disabled "..tostring(e)) end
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
function M.overlay_on()
    return string.format("CPU Carry  [%s]   Adapt: %s  |  Tackle: %s\n[K] Mode   [J] Shield   [L] Touch   [F] Adapt   [G] Tackle",modes[mode],adapt_enabled and "ON" or "OFF",ast.tackle_state)
end
function M.init(ctx)
    local ok,ready=pcall(setup)
    if not ok or not ready or read(addr,#orig)~=orig or read(base+0x2130e55,4)~="\x41\x0f\x10\x06" then
        log("[CPUCarry] incompatible or occupied site") return
    end
    local p=tonumber(ffi.cast("uint64_t",ffi.C.VirtualAlloc(nil,4096,0x3000,0x40)))
    if not valid(p) then return end
    memory.write(p+0x900,ref_guard)
    if read(p+0x900,#ref_guard)~=ref_guard then log("[CPUCarry] reference guard verification failed") return end
    local bytes=orig..code..string.rep("\0",512-#orig-#code)..q(addr+#orig)..q(base+0x36f3dc8)
    memory.write(p,bytes)
    if read(p,#bytes)~=bytes then return end
    hook="\xff\x25\0\0\0\0"..q(p)..string.rep("\x90",#orig-14)
    mem=p+512
    cc_rwx.mem=cc_probe_rwx(mem)
    if cc_rwx.mem then
        cc_b.mem_u32=ffi.cast("uint32_t*",ffi.cast("uint64_t",mem))
        cc_b.mem_f32=ffi.cast("float*",ffi.cast("uint64_t",mem))
    end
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
            cc_rwx.hs=cc_probe_rwx(hs_mem)
            if cc_rwx.hs then
                cc_b.hs_u32=ffi.cast("uint32_t*",ffi.cast("uint64_t",hs_mem))
                cc_b.hs_f32=ffi.cast("float*",ffi.cast("uint64_t",hs_mem))
            end
            memory.write(hs_addr,hs_hook)
            if read(hs_addr,#hs_hook)~=hs_hook then memory.write(hs_addr,hs_orig) hs_mem=nil cc_rwx.hs=false log("[CPUCarry] HoldScan/SlowTurn patch failed") end
        end
    else
        log("[CPUCarry] HoldScan/SlowTurn site mismatch (0x2130D12), running carry lab only")
    end
    reset()
    memory.write(addr,hook)
    if read(addr,#hook)~=hook then
        memory.write(addr,orig)
        if hs_mem and read(hs_addr,#hs_hook)==hs_hook then memory.write(hs_addr,hs_orig) end
        mem=nil hs_mem=nil log("[CPUCarry] install aborted") return
    end
    ctx.register("display_frame",M.display_frame)
    -- Keep the handlers reachable through the shared Sider context.
    M.set_teams=function()
        adapt_reset_state(ctx)
        reset() mode=DEFAULT_MODE
        memory.write(p+512+64,string.rep("\0",240))
        if hs_mem then memory.write(hs_mem+0x70,string.rep("\0",40)) memory.write(hs_mem+0xc0,pack(0)) end
    end
    diag.mem=mem
    diag.hs=hs_mem
    diag.space90=hs_mem and hs_mem+0xcc
    diag.burst91=hs_mem and hs_mem+0x110
    diag.gates91=mem+0x180
    ctx.fox_carry85=diag
    ctx._fox_CPUCarryLab_handlers=M
    ctx.register("context_reset",M.context_reset)
    ctx.register("set_teams",M.set_teams)
    ctx.register("overlay_on",M.overlay_on)
    ctx.register("key_down",M.key_down)
    if jit and jit.off then
        for _, _fn in ipairs({ cc_u64_u32p, cc_wr_u64, integer, num, ptr, vec, body, team, controllers, hs_reset_state, hs_clear_emit, reset, idle, playTick120, adapt_update, cc_publish_all, frame, M.display_frame }) do
            if type(_fn) == "function" then pcall(jit.off, _fn, true) end
        end
    end
    log("[CPUCarry] 0.5.8 pause103 Both + AdaptiveCPU + HoldScan + SlowTurn + SeqGear "..(hs_mem and "active" or "off").." | K mode, J HS, L ST/SG, F Adapt, G Tk")
end
return M
