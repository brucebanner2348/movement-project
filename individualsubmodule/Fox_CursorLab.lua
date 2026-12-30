-- Movement Project 2.0 | Independent submodule: Fox_CursorLab.lua
-- Extracted from: Fox_Control.lua :: Fox_CursorLab (do NOT enable alongside its parent consolidated Fox_* module)
-- Fox_CursorLab.lua — FL27 Intelligent Cursor Switching (v0.1.3)
-- 1) Hooks 4 CursorManager hysteresis timers (0x437C99/0x437D2A/0x437D5D/0x437DA2)
--    with zero .rdata edits and exact signature + rollback guards:
--      [Y] (0x59): SMART -> INSTANT -> STOCK
-- 2) Right-Stick Manual Switching mode (XInput RS flick):
--      [I] (0x49): BALL-centered -> OFF -> PLAYER-centered
-- Exports ctx.fox_cursor_data for Fox_MatchRecorder.lua CSV telemetry.

local M = { version = "0.1.3" }
local safe_pcall = pcall or _G.pcall or function(f, ...) return true, f(...) end
local ffi = _G.ffi or ffi
local memory = _G.memory or memory

local CAVES = "\x48\x83\xec\x20\xff\x15\x1e\x03\x00\x00\x48\x83\xc4\x20\xf3\x0f\x59\x05\xf2\x02\x00\x00\xff\x05\xfc\x02\x00\x00\x49\x8b\x0c\x24\xff\x25\x0a\x03\x00\x00\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x48\x83\xec\x20\xff\x15\x9e\x02\x00\x00\x48\x83\xc4\x20\xf3\x0f\x59\x05\x76\x02\x00\x00\x33\xd2\xff\x25\x9a\x02\x00\x00\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x48\x83\xec\x20\xff\x15\x1e\x02\x00\x00\x48\x83\xc4\x20\xf3\x0f\x59\x05\xfa\x01\x00\x00\x49\x8b\x04\x24\xff\x25\x20\x02\x00\x00\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x48\x83\xec\x20\xff\x15\x9e\x01\x00\x00\x48\x83\xc4\x20\xf3\x0f\x59\x05\x7e\x01\x00\x00\x33\xd2\xff\x25\xaa\x01\x00\x00\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90"
CAVES=CAVES.."\x9c\x41\x52\x41\x53\x4c\x8b\x15\x54\x01\x00\x00\x4d\x85\xd2\x74\x77\x4c\x8d\x1c\x11\x4d\x39\xda\x75\x6e\x45\x8b\x5a\x20\x44\x3b\x1d\x4f\x01\x00\x00\x75\x61\x4c\x8b\x1d\x2a\x01\x00\x00\x4d\x8b\x1b\x4d\x85\xdb\x74\x52\x4d\x8b\x9b\x70\x02\x00\x00\x4d\x85\xdb\x74\x46\x4c\x3b\x1d\x1f\x01\x00\x00\x75\x3d\x41\x83\xbb\x6c\x11\x00\x00\x01\x75\x33\x45\x8b\x9b\x98\x11\x00\x00\x44\x2b\x1d\x0d\x01\x00\x00\x41\x83\xfb\x08\x77\x1f\x44\x8b\x1d\x08\x01\x00\x00\x41\x83\xfb\x15\x77\x12\x4c\x3b\x15\xe3\x00\x00\x00\x75\x09\x45\x89\xde\xff\x05\xf4\x00\x00\x00\x41\x5b\x41\x5a\x9d\x44\x89\x74\x0a\x2c\x49\x8b\x04\x24\x44\x89\xb4\xb0\x44\x05\x00\x00\xff\x25\xac\x00\x00\x00\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90\x90"
local DATA_INIT = "\x01\x00\x00\x00\x02\x00\x00\x00\xae\x47\x61\x3e\xcd\xcc\xcc\x3d\x29\x5c\x0f\x3e\x8f\xc2\x75\x3d\x00\x00\x00\x00\x00\x00\x00\x00\xff\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00"

local DATA_OFF = 0x300
local PAGE_SIZE = 4096

local D_PRESET, D_RS_MODE = 0x00, 0x04
local D_RETRY_S, D_TIMER_A, D_TIMER_B, D_TIMER_C = 0x08, 0x0C, 0x10, 0x14
local D_HITS, D_RS_SW, D_RS_TGT = 0x18, 0x1C, 0x20
local D_TICK_FN, D_RET_0, D_RET_1, D_RET_2, D_RET_3 = 0x28, 0x30, 0x38, 0x40, 0x48

local TICK_FN_RVA = 0x1E532D0
local MGR_GLOBAL_RVA = 0x36F3DC8

local HOOKS = {
    { name="retry",   rva=0x437C99, ret=0x437CAA, coff=0x000, ret_d=D_RET_0, orig="\xe8\x32\xb6\xa1\x01\xf3\x0f\x59\x05\xa2\xa6\x13\x02\x49\x8b\x0c\x24" },
    { name="timer_a", rva=0x437D2A, ret=0x437D39, coff=0x080, ret_d=D_RET_1, orig="\xe8\xa1\xb5\xa1\x01\xf3\x0f\x59\x05\x41\x08\x16\x02\x33\xd2" },
    { name="timer_b", rva=0x437D5D, ret=0x437D6E, coff=0x100, ret_d=D_RET_2, orig="\xe8\x6e\xb5\xa1\x01\x49\x8b\x04\x24\xf3\x0f\x59\x05\x2a\x90\x15\x02" },
    { name="timer_c", rva=0x437DA2, ret=0x437DB1, coff=0x180, ret_d=D_RET_3, orig="\xe8\x29\xb5\xa1\x01\xf3\x0f\x59\x05\x51\x04\x15\x02\x33\xd2" },
    { name="manual pick", rva=0x437e32, ret=0x437e43, coff=0x200, ret_d=0x50, orig="\x44\x89\x74\x0a\x2c\x49\x8b\x04\x24\x44\x89\xb4\xb0\x44\x05\x00\x00" },
}

local PRESETS = {
    [0] = { name="STOCK",   retry=0.80, ta=0.20, tb=0.30, tc=0.10 },
    [1] = { name="SMART",   retry=0.22, ta=0.10, tb=0.14, tc=0.06 },
    [2] = { name="INSTANT", retry=0.10, ta=0.05, tb=0.08, tc=0.04 },
}
local RS_NAMES = { [0]="OFF", [1]="PLAYER", [2]="BALL" }

local base = 0x140000000
local data_addr = nil
local active = false
local preset = 1  -- SMART
local rs_mode = 2 -- BALL-centered

-- XInput state for RS flick
local xinput, pad_buf = nil, nil
local pad_ok = false
local rs_armed = true
local last_rs_ms = 0
local get_tick_ms = function() return 0 end

local function to_num(v)
    if type(v) == "number" then return v end
    if ffi and v ~= nil then
        local ok, n = safe_pcall(function() return tonumber(ffi.cast("uint64_t", v)) end)
        if ok and n then return n end
    end
    return tonumber(v)
end

local function u32_at(a)
    local b = memory.read(a, 4); if not b or #b ~= 4 then return 0 end
    return memory.unpack("u32", b) or 0
end
local diag = {flicks=0, observed=0, status="idle", peak=0, rx=0, ry=0}
local pending
diag.superseded,diag.expired,diag.cancelled,diag.assisted=0,0,0,0
local function close_request(reason)
    if pending then
        memory.write(data_addr+0x60,memory.pack("u64",0))
        if reason=="superseded" then diag.superseded=diag.superseded+1
        elseif reason=="unconfirmed" then diag.expired=diag.expired+1
        elseif reason=="observed" then diag.observed=diag.observed+1
        else diag.cancelled=diag.cancelled+1 end
    end
    if pending and log then
        log(string.format("[Cursor107] %d->%d retry=%d assisted=%d end=%s",pending.origin,pending.target,
            pending.retried and 1 or 0,u32_at(data_addr+0x7c)-pending.assists,reason))
    end
    pending=nil diag.pending107=nil diag.status=reason
end
local function reset_rs()
    close_request("idle")
    rs_armed=false
end
local function valid(p) return p and p>=65536 and p<0x7ffffffff000 end
local function ptr(p)
    local b=memory.read(p,8)
    if b and #b==8 then return tonumber(memory.unpack("i64",b)) end
end
-- Inline 40-byte wrappers, as in MatchRecorder and CarryLab.
local function body(m,off,vt,bias)
    local w=m+off
    -- Snapshot the header only. Check the live link and cached result separately.
    local h=memory.read(w,24)
    local link
    if h and #h==24 then
        if tonumber(memory.unpack("i64",h:sub(1,8)))~=base+vt or h:byte(9)~=1 then return end
        link=tonumber(memory.unpack("i64",h:sub(17,24)))
    else
        if ptr(w)~=base+vt then return end
        local flag=memory.read(w+8,1)
        if not flag or flag:byte(1)~=1 then return end
        link=ptr(w+16)
    end
    if not valid(link) then return end
    local b=ptr(link+16)
    if not valid(b) then return end
    local cached=ptr(w+24)
    if cached==0 or cached==b+bias then return b+bias end
end
local function point(m,i)
    local p
    if i==nil then
        p=body(m,0x28,0x259afb0,4)
    else
        p=body(m,0x1dc0+i*40,0x259b150,4)
    end
    if not p then return end
    local v=memory.read(p+(i==nil and 0x88 or 0x55c),12)
    if not v or #v~=12 then return end
    local x=memory.unpack("f",v:sub(1,4))
    local z=memory.unpack("f",v:sub(9,12))
    if x and z and math.abs(x)<70 and math.abs(z)<50 then return x,z end
end
-- Match the single-human rule in CarryLab. Do not guess in multiplayer.
local function controller(m)
    local c=body(m,0x168,0x2597558,4)
    local b=c and memory.read(c,24*116)
    if not b or #b~=24*116 then return end
    local slot,id
    for j=0,23 do
        local k=j*116
        local side=b:byte(k+1)
        if b:byte(k+14)==0 and (b:byte(k+4)~=0 or b:sub(k+17,k+20)~="\255\255\255\255") then
            if side==0 or side==2 then
                if slot then return end
                id=memory.unpack("i32",b:sub(k+33,k+36))
                if not id or id<0 or id>21 or side~=(id<11 and 0 or 2) then return end
                slot=c+k
            elseif side~=1 then return end
        end
    end
    return slot,id
end
local function live(m)
    if not valid(m) or ptr(base+MGR_GLOBAL_RVA)~=m then return end
    local mi=body(m,0x258,0x25969b8,8)
    return mi and u32_at(mi+0x116c)==1
end

local function apply_preset(p)
    local cfg = PRESETS[p]
    if not data_addr or not cfg then return end
    memory.write(data_addr + D_PRESET, memory.pack("u32", p))
    memory.write(data_addr + D_RETRY_S, memory.pack("f", cfg.retry))
    memory.write(data_addr + D_TIMER_A, memory.pack("f", cfg.ta))
    memory.write(data_addr + D_TIMER_B, memory.pack("f", cfg.tb))
    memory.write(data_addr + D_TIMER_C, memory.pack("f", cfg.tc))
end

local function setup_xinput()
    if not ffi then return false end
    safe_pcall(ffi.cdef, "unsigned long __stdcall GetTickCount(void);")
    safe_pcall(ffi.cdef, "unsigned long __stdcall XInputGetState(unsigned long, void*);")
    safe_pcall(ffi.cdef, "void* VirtualAlloc(void* lpAddress, size_t dwSize, uint32_t flAllocationType, uint32_t flProtect);")
    local function tick120() return tonumber(ffi.C.GetTickCount()) end
    get_tick_ms = function()
        local ok, t = safe_pcall(tick120)
        return (ok and t) or 0
    end
    local ok, lib = safe_pcall(ffi.load, "xinput1_4")
    if not ok or not lib then ok, lib = safe_pcall(ffi.load, "xinput1_3") end
    if ok and lib then
        xinput = lib
        pad_buf = ffi.new("uint8_t[16]")
        return true
    end
    return false
end

local function do_rs_switch(rx,ry,now,ctx,retry)
    local m=ptr(base+MGR_GLOBAL_RVA)
    if not live(m) then return "not_live" end
    local slot,id=controller(m)
    if not slot then return "no_single_slot" end
    local first=id<11 and 0 or 11
    local ox,oz
    if rs_mode==2 then ox,oz=point(m) else ox,oz=point(m,id) end
    if not ox then return "no_origin" end
    local mag=math.sqrt(rx*rx+ry*ry)
    local best,score=nil,math.huge
    for i=first+1,first+10 do
        if i~=id then
            local x,z=point(m,i)
            if x then
                local vx,vz=x-ox,z-oz
                local d=math.sqrt(vx*vx+vz*vz)
                if d>1.2 then
                    local dot=(vx*rx+vz*ry)/(mag*d)
                    local v=d/(0.35+0.65*math.max(dot,0))
                    if dot>=0.42 and v<score then best,score=i,v end
                end
            end
        end
    end
    if not best then return "no_target" end
    local s2,id2=controller(m)
    if s2~=slot or id2~=id or not live(m) then return "changed" end
    local mi=body(m,0x258,0x25969b8,8)
    if not mi or u32_at(mi+0x116c)~=1 then return "changed" end
    local tick=u32_at(mi+0x1198)
    if retry then
        if not pending or pending.slot~=slot or pending.mi~=mi or pending.mgr~=m
           or pending.origin~=id or pending.target~=best or pending.retried
           or tick-pending.tick<7 or tick-pending.tick>10 or now-pending.at>220
           or u32_at(data_addr+0x7c)~=pending.assists then return "skip" end
        -- Never overwrite ownership or count a second flick. Disarm before refreshing.
        pending.retried=true
        memory.write(data_addr+0x60,memory.pack("u64",0))
        if ctx and ctx.fox_handoff107 then ctx.fox_handoff107(m,mi,tick,best) end
        memory.write(data_addr+0x70,memory.pack("u32",tick))
        memory.write(data_addr+0x60,memory.pack("u64",slot))
        memory.write(slot+0x2c,memory.pack("u32",best))
        pending.tick=tick
        diag.retries107=(diag.retries107 or 0)+1
        return "refreshed"
    end
    if pending then close_request("superseded") end
    local assists=u32_at(data_addr+0x7c)
    if ctx and ctx.fox_handoff107 then ctx.fox_handoff107(m,mi,tick,best) end
    -- Publish the validated slot last. Only the native candidate and its cache can be changed.
    memory.write(data_addr+0x68,memory.pack("u64",mi)..memory.pack("u32",tick)..memory.pack("u32",id)..memory.pack("u32",best))
    memory.write(data_addr+0x60,memory.pack("u64",slot))
    memory.write(slot+0x2c,memory.pack("u32",best))
    memory.write(data_addr+D_RS_SW,memory.pack("u32",u32_at(data_addr+D_RS_SW)+1))
    memory.write(data_addr+D_RS_TGT,memory.pack("u32",best))
    pending={mgr=m,slot=slot,target=best,at=now,origin=id,mi=mi,tick=tick,rx=rx,ry=ry,assists=assists}
    diag.pending107=pending
    return "requested"
end
local function observe(now,ctx)
    if not pending then return end
    if not live(pending.mgr) or body(pending.mgr,0x258,0x25969b8,8)~=pending.mi then close_request("stoppage") return end
    if now-pending.at>500 or now<pending.at then close_request("unconfirmed") return end
    local slot,id=controller(pending.mgr)
    if slot~=pending.slot then close_request("changed")
    elseif id==pending.target then close_request("observed")
    elseif id~=pending.origin then close_request("redirected")
    elseif not pending.retried and now-pending.at<=220 then
        local age=u32_at(pending.mi+0x1198)-pending.tick
        if age>=7 and age<=10 and not pending.checked107 then
            pending.checked107=true
            do_rs_switch(pending.rx,pending.ry,now,ctx,true)
        end
    end
end

local function i16_at(b, o)
    local v = b[o] + b[o + 1] * 256
    if v >= 32768 then v = v - 65536 end
    return v
end

local function input120() return xinput.XInputGetState(0, ffi.cast("void*", pad_buf)) end
local function poll_rs(ctx)
    if not active or not data_addr or rs_mode == 0 or not xinput or not pad_buf then return end
    local ok, res = safe_pcall(input120)
    if not ok or res ~= 0 then pad_ok=false if pending then close_request("disconnect") end return end
    pad_ok = true
    local rx = i16_at(pad_buf, 12) / 32767.0
    local ry = i16_at(pad_buf, 14) / 32767.0
    local mag = math.sqrt(rx * rx + ry * ry)
    local now = get_tick_ms()
    observe(now,ctx)
    diag.assisted=u32_at(data_addr+0x7c)
    diag.peak=math.max(diag.peak,mag)
    if mag <= 0.30 then
        rs_armed = true
        return
    end
    if rs_armed and mag >= 0.62 and (now - last_rs_ms) >= 180 then
        rs_armed = false
        last_rs_ms = now
        diag.flicks=diag.flicks+1
        diag.rx,diag.ry=rx,ry
        local result=do_rs_switch(rx,ry,now,ctx)
        if not pending or result=="requested" then diag.status=result end
    end
end

function M.display_frame(ctx)
    local ok=safe_pcall(poll_rs,ctx)
    if not ok then close_request("read_error") end
    diag.pad=pad_ok and 1 or 0
end

function M.key_down(ctx, k)
    if not active or not data_addr then return end
    if k == 0x59 then -- [Y]
        preset = (preset + 1) % 3
        apply_preset(preset)
        log("[CursorLab] preset -> " .. PRESETS[preset].name)
        return true
    elseif k == 0x49 then -- [I]
        close_request("mode_change"); rs_armed=false
        rs_mode = (rs_mode + 1) % 3
        memory.write(data_addr + D_RS_MODE, memory.pack("u32", rs_mode))
        log("[CursorLab] RS mode -> " .. RS_NAMES[rs_mode])
        return true
    end
end

function M.overlay_on(ctx)
    if not active or not data_addr then return "CursorLab [OFF]" end
    local hits = u32_at(data_addr + D_HITS)
    local sw   = u32_at(data_addr + D_RS_SW)
    local tgt  = u32_at(data_addr + D_RS_TGT)
    local cfg  = PRESETS[preset]
    return string.format("CursorLab %s | Y:%s (r:%.2f w:%.2f s:%.2f h:%.2f) | I:RS-%s | hits:%d req:%d tgt:%d seen:%d %s",
        M.version, cfg.name, cfg.retry, cfg.ta, cfg.tb, cfg.tc, RS_NAMES[rs_mode], hits, sw, tgt, diag.observed, diag.status)
end

function M.init(ctx)
    if not ffi and require then
        local ok, lib = safe_pcall(require, "ffi")
        if ok and lib then ffi = lib end
    end
    if not ffi or not memory or not memory.read or not memory.write then
        log("[CursorLab] inactive: missing ffi/memory")
        return
    end
    if memory.base_address then
        local b = to_num(memory.base_address)
        if b and b > 0x10000 then base = b end
    end
    local has_pad = setup_xinput()
    for _, h in ipairs(HOOKS) do
        if memory.read(base + h.rva, #h.orig) ~= h.orig then
            log("[CursorLab] inactive: sig mismatch on " .. h.name .. " @ 0x" .. string.format("%x", base + h.rva))
            return
        end
    end
    local p = to_num(ffi.C.VirtualAlloc(nil, PAGE_SIZE, 0x3000, 0x40))
    if not p or p < 0x10000 then
        log("[CursorLab] inactive: VirtualAlloc failed")
        return
    end
    local d = DATA_INIT
    d = d:sub(1, D_TICK_FN) .. memory.pack("u64", base + TICK_FN_RVA) .. d:sub(D_TICK_FN + 9)
    for _, h in ipairs(HOOKS) do
        d = d:sub(1, h.ret_d) .. memory.pack("u64", base + h.ret) .. d:sub(h.ret_d + 9)
    end
    d=d:sub(1,0x58)..memory.pack("u64",base+MGR_GLOBAL_RVA)..string.rep("\0",32)
    memory.write(p, CAVES)
    memory.write(p + DATA_OFF, d)
    if memory.read(p, #CAVES) ~= CAVES or memory.read(p+DATA_OFF,#d)~=d then
        log("[CursorLab] inactive: cave verify failed")
        return
    end
    local installed = {}
    for _, h in ipairs(HOOKS) do
        local addr = base + h.rva
        local jmp = "\xff\x25\x00\x00\x00\x00" .. memory.pack("u64", p + h.coff) .. string.rep("\x90", #h.orig - 14)
        memory.write(addr, jmp)
        if memory.read(addr, #jmp) ~= jmp then
            for _, prev in ipairs(installed) do memory.write(base + prev.rva, prev.orig) end
            memory.write(addr, h.orig)
            log("[CursorLab] rollback: hook verify failed on " .. h.name)
            return
        end
        installed[#installed + 1] = h
    end
    data_addr, active = p + DATA_OFF, true
    ctx.fox_cursor_version=M.version
    ctx.register("set_teams",reset_rs)
    ctx.register("context_reset",reset_rs)
    ctx.fox_cursor_data = data_addr
    ctx.fox_cursor_diag = diag
    ctx.register("display_frame", M.display_frame)
    ctx.register("key_down", M.key_down)
    ctx.register("overlay_on", M.overlay_on)
    log(string.format("[CursorLab] v%s ACTIVE (5/5 hooks, cave=0x%x, xinput=%s) | [Y] SMART/INSTANT/STOCK | [I] RS: BALL/PLAYER/OFF",
        M.version, p, tostring(has_pad)))
end

return M
