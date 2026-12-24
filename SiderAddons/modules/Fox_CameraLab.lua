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

local BASE = 0x140000000
local BC_TBL = BASE + 0x34A00C0
local BC_TBL_ORIG = "\xae\x47\x81\x3f\x5c\x8f\x66\x41\x1f\x85\x6b\x3e\x00\x00\x00\x3f\x29\x5c\x74\x42\x5c\x8f\xa2\xc0\x0a\xd7\xcf\x41\x48\xe1\x46\x42\x85\xeb\xd1\x3e\xcd\xcc\xcc\x3e\x00\x00\x80\x3f\x58\x39\x34\x3d\xcd\xcc\x4c\x3d\x52\x49\x9d\x39\x52\x49\x1d\x3a\xcd\xcc\x4c\x3d\xe7\x1d\xa7\x3c\x0a\xd7\x23\x3d\xcd\xcc\xcc\x3d\x00\x00\x00\x00\xae\x47\x8f\x41\x29\x5c\x74\x42\x00\x00\x00\x00\x00\x00\x08\x42\x19\x04\x96\x3e\xb8\x1e\x45\x3f\x29\x5c\x74\x42\x85\xeb\xf9\xc0\x0a\xd7\xdd\x41\xd7\xa3\x3e\x42\xec\x51\x38\x3e\xcd\xcc\xcc\x3e\x00\x00\x80\x3f\x8f\xc2\x75\x3d\x29\x5c\x8f\x3d\xfa\xed\x6b\x3a\xfa\xed\xeb\x3a\xcd\xcc\x4c\x3d\xe7\x1d\xa7\x3c\x0a\xd7\x23\x3d\xcd\xcc\xcc\x3d\x85\xeb\x2b\xc2\xe1\x7a\xb4\x3f\x33\x33\x18\x42\x00\x00\x00\x00\x00\x00\x08\x42\x19\x04\x96\x3e\xb8\x1e\x45\x3f\x29\x5c\x74\x42\x85\xeb\xf9\xc0\x0a\xd7\xdd\x41\xd7\xa3\x3e\x42\xec\x51\x38\x3e\xcd\xcc\xcc\x3e\x00\x00\x80\x3f\x8f\xc2\x75\x3d\x29\x5c\x8f\x3d\xfa\xed\x6b\x3a\xfa\xed\xeb\x3a\xcd\xcc\x4c\x3d\xe7\x1d\xa7\x3c\x0a\xd7\x23\x3d\xcd\xcc\xcc\x3d\x85\xeb\x2b\x42\xe1\x7a\xb4\x3f\x33\x33\x18\x42\x00\x00\x00\x00\x29\x5c\x5f\x41\x19\x04\x96\x3e\xb8\x1e\x45\x3f\x29\x5c\x74\x42\x85\xeb\xf9\xc0\x00\x00\xfa\x41\x1f\x85\x3b\x42\xec\x51\x38\x3e\xcd\xcc\xcc\x3e\x00\x00\x80\x3f\x8f\xc2\x75\x3d\x29\x5c\x8f\x3d\xfa\xed\x6b\x3a\xfa\xed\xeb\x3a\xcd\xcc\x4c\x3d\xe7\x1d\xa7\x3c\x0a\xd7\x23\x3d\xcd\xcc\xcc\x3d\x00\x00\x00\x00\x33\x33\xb3\x3f\x00\x00\x20\x42\xae\x47\x81\x3f\x9a\x99\xd9\x40\x19\x04\x96\x3e\xb8\x1e\x45\x3f\x29\x5c\x74\x42\x00\x00\xc8\xc1\x71\x3d\x03\x42\x85\xeb\x39\x42\x0a\xd7\x23\x3e\xcd\xcc\xcc\x3e\x00\x00\x80\x3f\xae\x47\x61\x3d\xb8\x1e\x85\x3d\xfa\xed\x6b\x3a\xfa\xed\xeb\x3a\xcd\xcc\x4c\x3d\xe7\x1d\xa7\x3c\x0a\xd7\x23\x3d\xcd\xcc\xcc\x3d\x00\x00\x00\x00\xc3\xf5\x60\x41\x00\x00\x82\x42"
local PAGE = "\xf3\x0f\x10\x15\x78\x01\x00\x00\x9c\xff\x05\x81\x01\x00\x00\x9d\x41\x0f\x28\xc1\xf3\x41\x0f\x5c\x46\x68\xff\x25\x80\x01\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\xf3\x0f\x59\x15\x1c\x01\x00\x00\x0f\x28\xc1\xf3\x0f\x5c\xc3\xff\x25\x33\x01\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\xf3\x0f\x59\x05\xc0\x00\x00\x00\x9c\xff\x05\xc5\x00\x00\x00\x9d\x45\x32\xed\x41\x83\x7e\x08\x05\xff\x25\xd2\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x83\xf8\x03\x75\x15\xf3\x0f\x10\x05\x5f\x00\x00\x00\x9c\xff\x05\x64\x00\x00\x00\x9d\xf3\x0f\x11\x45\xd7\xff\x25\x78\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x3d\x0a\xd7\x3e\x86\x61\x18\x40\x33\x33\xb3\x3e\x00\x00\x85\x42\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x38\x28\x8a\x40\x01\x00\x00\x00\x64\x28\x8a\x40\x01\x00\x00\x00\x98\x2a\x8a\x40\x01\x00\x00\x00\x1a\x5b\x8a\x40\x01\x00\x00\x00"
local SITES = {
    {name="flip_dur",rva=0x8A2826,orig="\xf3\x0f\x10\x15\x62\x79\xcd\x01\x41\x0f\x28\xc1\xf3\x41\x0f\x5c\x46\x68",coff=0x0},
    {name="flip_inv",rva=0x8A2855,orig="\xf3\x0f\x59\x15\x93\x90\xd6\x01\x0f\x28\xc1\xf3\x0f\x5c\xc3",coff=0x60},
    {name="loose_hold",rva=0x8A2A88,orig="\xf3\x0f\x59\x05\xe8\x5a\xcf\x01\x45\x32\xed\x41\x83\x7e\x08\x05",coff=0xC0},
    {name="bc_fov",rva=0x8A5B08,orig="\x83\xf8\x03\x75\x0d\xf3\x0f\x10\x05\x5f\x5f\xd6\x01\xf3\x0f\x11\x45\xd7",coff=0x120},
}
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
    if b ~= BASE then
        log(string.format("[FoxCam] inactive: non-FL27 base 0x%X", b or 0))
        return
    end
    for _, s in ipairs(SITES) do
        if memory.read(BASE + s.rva, #s.orig) ~= s.orig then
            log("[FoxCam] inactive: guard mismatch at " .. s.name)
            return
        end
    end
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
    memory.write(p, PAGE)
    if memory.read(p, #PAGE) ~= PAGE then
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
    log(string.format("[FoxCam] 0.2.1 active (cave=0x%X, BC tbl=%s, [V] cycles TV-PRO/TV-WIDE/CRISP/STOCK)",
        cave, tbl_ready and "ON" or "N/A"))
end

return M
