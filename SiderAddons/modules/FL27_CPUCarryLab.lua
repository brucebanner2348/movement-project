-- CPU Carry Lab 0.2.0, isolated FL27 EF263E8533D7 trial. K cycles carry modes, J toggles HoldScan.
-- Trace mode passes every request through. Counts are requests, not completed actions.
-- HoldScan (0x2130D12, disjoint from 0x2130E7D) converts unpressed slow/jog circling (ebx=3/4) to native STOP/HOLD (ebx=2).
local M={}
local base=0x140000000
local ffi=_G.ffi or ffi
local memory=_G.memory or memory
local pcall=pcall or _G.pcall or function(f,...) return true,f(...) end
local addr=base+0x2130e7d
local orig="\x41\x0f\x11\x45\x00\xf2\x41\x0f\x10\x4e\x10\xf2\x41\x0f\x11\x4d\x10\x41\x8b\x46\x18\x41\x89\x45\x18"
local code="\x41\x52\x4c\x8d\x15\xde\x01\x00\x00\x9c\x41\x50\x41\x51\x50\x48\x83\xec\x10\x0f\x11\x14\x24\x45\x8b\x42\x10\x41\xf7\xc0\x01\x00\x00\x00\x0f\x85\x7e\x01\x00\x00\x4d\x8b\x4a\x08\x4d\x8b\x09\x4d\x85\xc9\x0f\x84\x6e\x01\x00\x00\x49\x8b\x81\x70\x02\x00\x00\x48\x85\xc0\x0f\x84\x5e\x01\x00\x00\x49\x3b\x42\x18\x0f\x85\x54\x01\x00\x00\x83\xb8\x6c\x11\x00\x00\x01\x0f\x85\x47\x01\x00\x00\x8b\x80\x98\x11\x00\x00\x41\x2b\x42\x14\x83\xf8\x02\x0f\x87\x34\x01\x00\x00\x48\x8b\x06\x8b\x00\x83\xf8\x15\x0f\x87\x26\x01\x00\x00\x41\x3b\x42\x20\x0f\x85\x1c\x01\x00\x00\x4d\x8b\x89\x68\x29\x00\x00\x4d\x85\xc9\x0f\x84\x0c\x01\x00\x00\x41\x39\x81\x1c\x60\x02\x00\x0f\x85\xff\x00\x00\x00\x45\x3b\x42\x10\x0f\x85\xf5\x00\x00\x00\x41\xff\x42\x40\x41\x83\x7d\x00\x04\x75\x1a\x41\x8b\x45\x08\x83\xf8\x2c\x0f\x83\xdd\x00\x00\x00\x41\xff\x84\x82\x80\x00\x00\x00\xe9\xd0\x00\x00\x00\x4d\x39\xf5\x0f\x84\xc7\x00\x00\x00\x41\x83\x7d\x00\x03\x0f\x85\xbc\x00\x00\x00\x41\x8b\x45\x08\x83\xe8\x04\x83\xf8\x02\x0f\x87\xac\x00\x00\x00\x41\xff\x42\x44\x83\xbf\xb4\x02\x00\x00\x00\x0f\x85\x9b\x00\x00\x00\x4c\x8b\x4e\x30\x4d\x85\xc9\x0f\x84\x8e\x00\x00\x00\x41\x83\x79\x08\x03\x0f\x85\x83\x00\x00\x00\x41\x8b\x42\x24\x83\xf8\x0b\x74\x05\x83\xf8\x0e\x75\x75\xf3\x41\x0f\x10\x55\x0c\xf3\x41\x0f\x5c\x52\x28\x66\x41\x0f\x7e\xd1\x41\x81\xe1\xff\xff\xff\x7f\x41\x81\xf9\x00\x00\xc8\x41\x76\x12\x41\x81\xf9\x00\x80\xa7\x43\x72\x4b\x41\x81\xf9\x00\x00\xb4\x43\x77\x42\x45\x3b\x42\x10\x75\x3c\x45\x3b\x42\x4c\x74\x36\x45\x89\x42\x4c\x41\xff\x42\x48\x41\x83\x7a\x2c\x01\x75\x27\x41\xc7\x45\x00\x04\x00\x00\x00\x41\x89\x45\x08\x66\x41\xc7\x45\x10\x00\x00\x83\xf8\x0b\x75\x0b\x41\xc6\x45\x11\x01\x41\xff\x42\x50\xeb\x04\x41\xff\x42\x54\x0f\x10\x14\x24\x48\x83\xc4\x10\x58\x41\x59\x41\x58\x9d\x41\x5a\xff\x25\x2b\x00\x00\x00"
local hs_addr=base+0x2130d12
local hs_orig="\x83\xeb\x03\x0f\x84\xf8\x00\x00\x00\x83\xeb\x01\x0f\x84\xa8\x00\x00\x00"
local hs_code="\x41\x52\x4c\x8d\x15\xf7\x01\x00\x00\x9c\x41\x50\x41\x51\x50\x41\xff\x42\x40\x83\xfb\x02\x75\x09\x41\xff\x42\x44\xe9\xd3\x00\x00\x00\x83\xfb\x03\x75\x06\x41\xff\x42\x48\xeb\x14\x83\xfb\x04\x75\x06\x41\xff\x42\x4c\xeb\x09\x41\xff\x42\x50\xe9\xb4\x00\x00\x00\x41\x83\x7a\x38\x01\x0f\x85\xa9\x00\x00\x00\x41\x83\x7a\x34\x01\x0f\x85\x9e\x00\x00\x00\x45\x8b\x42\x20\x41\xf7\xc0\x01\x00\x00\x00\x0f\x85\x8d\x00\x00\x00\x4d\x8b\x4a\x00\x4d\x8b\x09\x4d\x85\xc9\x0f\x84\x7d\x00\x00\x00\x49\x8b\x81\x70\x02\x00\x00\x48\x85\xc0\x0f\x84\x6d\x00\x00\x00\x49\x3b\x42\x28\x0f\x85\x63\x00\x00\x00\x83\xb8\x6c\x11\x00\x00\x01\x0f\x85\x56\x00\x00\x00\x8b\x80\x98\x11\x00\x00\x41\x2b\x42\x24\x83\xf8\x02\x0f\x87\x43\x00\x00\x00\x48\x85\xf6\x0f\x84\x3a\x00\x00\x00\x48\x8b\x06\x48\x85\xc0\x0f\x84\x2e\x00\x00\x00\x8b\x00\x41\x3b\x42\x30\x0f\x85\x22\x00\x00\x00\x45\x3b\x42\x20\x0f\x85\x18\x00\x00\x00\x41\xff\x42\x54\x83\xfb\x03\x75\x06\x41\xff\x42\x58\xeb\x04\x41\xff\x42\x5c\xbb\x02\x00\x00\x00\x58\x41\x59\x41\x58\x9d\x41\x5a\x83\xeb\x03\x75\x06\xff\x25\x09\x01\x00\x00\x83\xeb\x01\x75\x06\xff\x25\x06\x01\x00\x00\xff\x25\xf0\x00\x00\x00"
local mem,hs_mem,hook,hs_hook,read
local DEFAULT_MODE=3 -- Both at module load and on each new fixture
local mode,seq,hs_seq=DEFAULT_MODE,0,0
local hs_enabled=true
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
local function hs_reset_state()
    hs_active=false hs_until=-1 hs_last_end=-1000 hs_turn=0 hs_prev_ang=nil hs_prev_id=nil
end
local function hs_clear_emit()
    if hs_mem then memory.write(hs_mem+0x34,pack(0)) end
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
    if not hs_mem then return "HS n/a" end
    local a=read(hs_mem+0x40,32)
    if not a then return "HS ?" end
    return string.format("HS %s | c:%d b2:%d b3:%d b4:%d b56:%d | hold:%d (3->%d 4->%d)",
        hs_enabled and "ON" or "OFF",
        integer(a,0),integer(a,4),integer(a,8),integer(a,12),integer(a,16),
        integer(a,20),integer(a,24),integer(a,28))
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
    local opp,min_d={},999
    for i=(1-side)*11,(1-side)*11+10 do
        local p=body(m,0x1dc0+40*i,0x259b150,4)
        if not p then return nil,nil end
        local px,pz=vec(p+0x55c)
        if not px then return nil,nil end
        opp[#opp+1]={x=px,z=pz}
        local gd=dist(px-x,pz-z)
        if gd<min_d then min_d=gd end
    end
    return opp,min_d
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
    local old=prev
    if not old or old.id~=id or t-old.t>2 or t-old.t<1 then
        prev={id=id,t=t,x=x,z=z,since=t}
        hs_active=false hs_turn=0 hs_prev_ang=nil hs_prev_id=id
    else
        local dx,dz=x-old.x,z-old.z
        local dt=t-old.t
        local vx,vz=dx/dt,dz/dt
        if old.vx then vx=old.vx*.65+vx*.35 vz=old.vz*.65+vz*.35 end
        local speed=dist(vx,vz)
        prev={id=id,t=t,x=x,z=z,since=old.since,vx=vx,vz=vz}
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
        local opp,min_d
        if need_carry or need_hs then
            opp,min_d=read_opps(m,side,x,z)
            if not opp then return idle() end
        end
        -- HoldScan: convert unpressed circling/meandering into a crisp plant-and-scan hold (sub=2).
        if hs_mem and hs_enabled then
            if hs_active then
                if t>=hs_until or (min_d and min_d<4.0) or speed>0.135 then
                    hs_active=false hs_last_end=t hs_turn=0
                else
                    hs_emit=1
                end
            elseif need_hs and min_d and min_d>=5.0 then
                if (hs_turn>=35 and speed<=0.105) or (speed>=0.015 and speed<=0.082 and min_d>=5.5 and math.abs(x)<=40) then
                    hs_active=true
                    hs_until=t+(math.abs(x)>15 and 42 or 34)
                    hs_emit=1
                end
            end
        else
            hs_active=false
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
        memory.write(hs_mem+0x24,pack(t)..q(mi)..pack(id)..pack(hs_emit)..pack(hs_enabled and 1 or 0))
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
function M.display_frame(ctx)
    if not mem then return end
    local ok,e=pcall(frame,ctx)
    if not ok then idle() mem=nil hs_mem=nil log("[CPUCarry] disabled "..tostring(e)) end
end
function M.key_down(ctx,k)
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
        memory.write(hs_mem+0x40,string.rep("\0",32))
        log("[CPUCarry] HoldScan -> "..(hs_enabled and "ON" or "OFF"))
    end
end
function M.overlay_on() return "CPU Carry Lab | K "..modes[mode].." | J "..(hs_enabled and "HoldScan ON" or "HoldScan OFF").." | "..counters() end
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
    -- Install HoldScan hook at 0x2130D12 (18B, disjoint from 0x2130E7D) in same RWX page (p+1024 / hs_mem p+1536)
    if read(hs_addr,#hs_orig)==hs_orig then
        local hs_hdr=q(base+0x36f3dc8)..q(hs_addr+#hs_orig)..q(base+0x2130e13)..q(base+0x2130dcc)
            ..pack(0)..pack(0)..q(0)..pack(0)..pack(0)..pack(hs_enabled and 1 or 0)..pack(0)
            ..string.rep("\0",32)
        local hs_bytes=hs_code..string.rep("\0",512-#hs_code)..hs_hdr
        memory.write(p+1024,hs_bytes)
        if read(p+1024,#hs_bytes)==hs_bytes then
            hs_hook="\xff\x25\0\0\0\0"..q(p+1024)..string.rep("\x90",#hs_orig-14)
            hs_mem=p+1536
            memory.write(hs_addr,hs_hook)
            if read(hs_addr,#hs_hook)~=hs_hook then hs_mem=nil log("[CPUCarry] HoldScan patch failed") end
        end
    else
        log("[CPUCarry] HoldScan site mismatch (0x2130D12), running carry lab only")
    end
    reset()
    memory.write(addr,hook)
    if read(addr,#hook)~=hook then mem=nil return end
    ctx.register("display_frame",M.display_frame)
    -- Keep the handlers reachable through the shared Sider context.
    M.set_teams=function()
        reset() mode=DEFAULT_MODE
        memory.write(p+512+64,string.rep("\0",240))
        if hs_mem then memory.write(hs_mem+0x40,string.rep("\0",32)) end
    end
    ctx._fl27_CPUCarryLab_handlers=M
    ctx.register("set_teams",M.set_teams)
    ctx.register("overlay_on",M.overlay_on)
    ctx.register("key_down",M.key_down)
    log("[CPUCarry] 0.2.0 Both + HoldScan "..(hs_mem and "active" or "off").." | K mode, J HoldScan")
end
return M
