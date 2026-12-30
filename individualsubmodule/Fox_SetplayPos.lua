-- Movement Project 2.0 | Independent submodule: Fox_SetplayPos.lua
-- Extracted from: Fox_FreeHeart.lua :: Fox_SetplayPos (do NOT enable alongside its parent consolidated Fox_* module)
-- Fox_SetplayPos v0.7.4:
--   1) Keeps the v0.6.1 role planner (ctx.fox_sp_plan) for Fox_FreeHeartBundle.lua (GK_EXIT + open play + KO).
--   2) Adds the verified 0xA75030 (set_move_target) waypoint redirect cave specifically during play_state==3 GK
--      so opposing pressers actually receive tight FB-marking targets BEFORE the GK powers up / exits ps==3.
-- Does NOT overwrite ctx.fox_setplay_pos_addr (owned by Fox_FreeHeartBundle.lua for MatchRecorder v2.6).
-- [K] cycles restart mode: OVR -> PROBE -> OFF | [L] toggles open-play shapes ON/OFF.
local M={version="0.8.0-114"}
local safe_pcall=pcall or _G.pcall or function(f,...) return true,f(...) end
local ffi=_G.ffi or ffi
local memory=_G.memory or memory

local profiles={
    default={gap=1.8,reach=44,hold=180,flank=-1,tuck=0.48,block=0.10,rest=0.06,kickoff=2.0},
}
for id,p in pairs(profiles) do
    if id~="default" then
        for key,value in pairs(profiles.default) do if p[key]==nil then p[key]=value end end
    end
end

-- A75030 appends a path point. Preserve point zero and identify the path by its origin.
local HOOK_RVA,RET_RVA,MGR_RVA=0xA75030,0xA75040,0x36F3DC8
local H_ORIG="\x40\x53\x48\x83\xec\x30\xf2\x0f\x10\x02\x48\x8b\xd9\x8b\x42\x08"
local CAVE="\x9c\x41\x52\x41\x53\x48\x83\xec\x20\x0f\x11\x0c\x24\x0f\x11\x5c\x24\x10\xff\x05\xec\xfb\xff\xff\x83\x3d\xe1\xfb\xff\xff\x01\x0f\x85\x37\x02\x00\x00\x83\x3d\xe0\xfb\xff\xff\x01\x0f\x85\x2a\x02\x00\x00\x44\x8b\x1d\x2f\xfc\xff\xff\x41\xf7\xc3\x01\x00\x00\x00\x0f\x85\x16\x02\x00\x00\x4c\x8b\x15\xcb\xfb\xff\xff\x4d\x8b\x12\x4d\x85\xd2\x0f\x84\x03\x02\x00\x00\x4c\x3b\x15\xe0\xfb\xff\xff\x0f\x85\xf6\x01\x00\x00\x48\x8b\x05\xeb\xfb\xff\xff\x49\x39\x82\x58\x02\x00\x00\x0f\x85\xe2\x01\x00\x00\x41\x80\xba\x60\x02\x00\x00\x01\x0f\x85\xd4\x01\x00\x00\x49\x8b\x82\x68\x02\x00\x00\x48\x3d\x00\x00\x01\x00\x0f\x82\xc1\x01\x00\x00\x48\x3b\x05\xa6\xfb\xff\xff\x0f\x85\xb4\x01\x00\x00\x48\x8b\x40\x10\x48\x83\xc0\x08\x48\x3b\x05\x99\xfb\xff\xff\x0f\x85\x9f\x01\x00\x00\x49\x83\xba\x70\x02\x00\x00\x00\x74\x0d\x49\x39\x82\x70\x02\x00\x00\x0f\x85\x88\x01\x00\x00\x83\x3d\x89\xfb\xff\xff\x02\x72\x24\x83\xb8\x6c\x11\x00\x00\x01\x0f\x85\x72\x01\x00\x00\x8b\x80\x98\x11\x00\x00\x2b\x05\x6a\xfb\xff\xff\x83\xf8\x01\x0f\x87\x5d\x01\x00\x00\xeb\x49\x83\xb8\x6c\x11\x00\x00\x03\x0f\x85\x4e\x01\x00\x00\x83\xb8\x54\x15\x00\x00\x03\x0f\x85\x41\x01\x00\x00\x44\x8b\x90\x58\x15\x00\x00\x44\x3b\x15\x3b\xfb\xff\xff\x0f\x85\x2d\x01\x00\x00\x8b\x80\x98\x11\x00\x00\x2b\x05\x25\xfb\xff\xff\x83\xf8\x03\x0f\x87\x18\x01\x00\x00\xff\x05\xbe\xfa\xff\xff\x0f\xb6\x81\xf4\x03\x00\x00\x85\xc0\x0f\x84\x03\x01\x00\x00\x83\xf8\x14\x0f\x83\xfa\x00\x00\x00\x4c\x8d\x15\x97\xfb\xff\xff\x41\x83\x7a\x14\x00\x0f\x84\xe8\x00\x00\x00\xf3\x0f\x10\x89\x20\x01\x00\x00\xf3\x41\x0f\x5c\x0a\xf3\x0f\x59\xc9\xf3\x0f\x10\x99\x28\x01\x00\x00\xf3\x41\x0f\x5c\x5a\x04\xf3\x0f\x59\xdb\xf3\x0f\x58\xcb\x41\x0f\x2e\x4a\x10\x0f\x8a\xb6\x00\x00\x00\x76\x15\x49\x83\xc2\x18\x48\x8d\x05\x5d\xfd\xff\xff\x49\x39\xc2\x72\xb1\xe9\x9f\x00\x00\x00\x41\x8b\x42\x14\xff\xc8\x83\xf8\x15\x0f\x87\x90\x00\x00\x00\xf3\x41\x0f\x10\x42\x08\xf3\x41\x0f\x10\x5a\x0c\x80\xb9\xf4\x03\x00\x00\x01\x75\x30\xf3\x0f\x10\x89\x20\x01\x00\x00\xf3\x0f\x5c\xc8\xf3\x0f\x59\x0d\x8e\x00\x00\x00\xf3\x0f\x58\xc1\xf3\x0f\x10\x89\x28\x01\x00\x00\xf3\x0f\x5c\xcb\xf3\x0f\x59\x0d\x76\x00\x00\x00\xf3\x0f\x58\xd9\x44\x3b\x1d\x50\xfa\xff\xff\x75\x42\x83\x3d\xeb\xf9\xff\xff\x01\x75\x39\x4c\x8d\x15\x56\xfa\xff\xff\x44\x8b\x1d\x2f\xfa\xff\xff\x45\x89\x1c\x82\x83\x3d\x28\xfa\xff\xff\x02\x74\x0a\x77\x10\xff\x05\xf6\xf9\xff\xff\xeb\x0e\xff\x05\x1e\xfa\xff\xff\xeb\x06\xff\x05\x1a\xfa\xff\xff\x66\x0f\x7e\xd8\xeb\x07\xf2\x0f\x10\x02\x8b\x42\x08\x0f\x10\x0c\x24\x0f\x10\x5c\x24\x10\x48\x83\xc4\x20\x41\x5b\x41\x5a\x9d\x53\x48\x83\xec\x30\x48\x89\xcb\xff\x25\x8d\xf9\xff\xff\x8f\xc2\x75\x3c\x90\x90\x90\x90\x90\x90\x90\x90\x90"
local seq87=0
local D_EN,D_TOT,D_PS3,D_OVR_EN=0x100,0x104,0x108,0x10C
local D_RET,D_MGR,D_OVR_HITS=0x110,0x118,0x13C
local D_TBL,ENTRY_SZ,MAX_ENTRIES=0x200,24,22
local sp_page,sp_hook,sp_active,sp_tbl_dirty=nil,nil,false,false
local base=0x140000000

local mode,open=2,true
local names={[0]="OFF","PROBE","OVR"}
local function clamp(x,a,b) return math.max(a,math.min(b,x)) end
local function dist(a,b) return math.sqrt((a.x-b.x)^2+(a.z-b.z)^2) end
local function fb(p) return p.r==2 or p.r==3 end
local function to_num(v)
    if type(v)=="number" then return v end
    if ffi and v~=nil then
        local ok,n=safe_pcall(function() return tonumber(ffi.cast("uint64_t",v)) end)
        if ok and n then return n end
    end
    return tonumber(v)
end
local sp_direct = false
local sp_b = {}
local sp_entry_buf
local function sp_probe_rwx(addr)
    if not ffi or not ffi.cast or not ffi.new or not addr or addr < 0x10000 then return false end
    local ok, res = safe_pcall(function()
        local cur = memory.read(addr, 4)
        if not cur or #cur ~= 4 then return false end
        local p = ffi.cast("uint32_t*", ffi.cast("uint64_t", addr))
        if type(p) ~= "cdata" then return false end
        return tonumber(p[0]) == memory.unpack("u32", cur)
    end)
    return ok and res == true
end
local function u32_at(a)
    if sp_direct and sp_b.page_u32 and sp_page and a >= sp_page and a < sp_page + 4096 then
        return sp_b.page_u32[(a - sp_page) * 0.25]
    end
    if not (memory and a) then return 0 end
    local b=memory.read(a,4); if not b or #b~=4 then return 0 end
    return memory.unpack("u32",b) or 0
end

local paths107={}
local fb_hist114={}  -- per-slot FB position history for drift velocity prediction
local function team_tac114(ctx,side)
    local ci=ctx and ctx.fox_cpu_info
    local info=ci and (side==0 and ci.home or ci.away) or nil
    local t113=ctx and ctx.fox_tactics113 and ctx.fox_tactics113[side] or nil
    local mode=t113 and t113.mode or 0
    local dl=info and info.def_line or 5
    local ds=info and info.def_style or 0
    local pr=info and info.pressing or 1
    local comp=info and info.compactness or 5
    local atk=info and info.atk_style or 0
    local high_press=(mode==6 or mode==8 or (ds==0 and pr==0) or dl>=7)
    local low_block=(mode==3 or (ds==1 and dl<=4 and mode~=1 and mode~=2))
    return {mode=mode,dl=dl,ds=ds,pr=pr,comp=comp,atk=atk,high_press=high_press,low_block=low_block}
end
local function fb_vel114(j,b,t)
    local prev=fb_hist114[j]
    fb_hist114[j]={x=b.x,z=b.z,t=t}
    if not prev or not t or t<=prev.t or t-prev.t>12 then return 0,0 end
    local dt=(t-prev.t)/60.0
    if dt<0.01 then return 0,0 end
    local vx=clamp((b.x-prev.x)/dt,-6.0,6.0)
    local vz=clamp((b.z-prev.z)/dt,-6.0,6.0)
    return vx,vz
end
local function sp_wr_u64(u32p, idx, v)
    u32p[idx] = v % 4294967296
    u32p[idx + 1] = math.floor(v / 4294967296)
end
local function clear_gk_bridge()
    if not (sp_active and sp_page and sp_tbl_dirty) then return end
    paths107={}
    seq87=(seq87+2)%0x40000000
    if sp_direct and sp_b.page_u32 then
        local su = sp_b.page_u32
        su[D_OVR_EN * 0.25] = 0
        su[90] = seq87 + 1
        ffi.fill(sp_b.tbl_dst, ENTRY_SZ * MAX_ENTRIES, 0)
        su[90] = seq87
    else
        memory.write(sp_page+D_OVR_EN,memory.pack("u32",0))
        memory.write(sp_page+0x168,memory.pack("u32",seq87+1))
        memory.write(sp_page+D_TBL,string.rep("\x00",ENTRY_SZ*MAX_ENTRIES))
        memory.write(sp_page+0x168,memory.pack("u32",seq87))
    end
    sp_tbl_dirty=false
end

-- Read the per-slot native redirect stamp before publishing the next table.
-- Count only stamps newer than the previous sample and associated with a runner.
local runner96={}
local function push_gk_bridge(f,pairs_list,channel)
    if not (sp_active and sp_page and mode==2 and #pairs_list>0) then return clear_gk_bridge() end
    if not f.m or not f.mi or not f.miLink or f.miLink<65536 or f.miLink>=0x7ffffffff000 then return clear_gk_bridge() end
    local chunks = (not sp_direct) and {} or nil
    local count = 0
    paths107={}
    for _,pr in ipairs(pairs_list) do
        local i=pr[1]
        local valid=type(i)=="number" and i>=0 and i<=21 and math.floor(i)==i
        local p=valid and f.pos[i]
        local air=channel==2 and f.airMarker100==i and pr[8]
        -- Accept the same narrow origin check for an isolated runner or spare cover player.
        local localCover=channel==2 and not air and (pr[8] or f.space103==i or f.fill91==i)
        -- Squared origin tolerance. Allow 60 cm only with at least 2.25 m separation.
        local radius=air and 0.36 or (channel and 0.49 or 1.44)
        local safe=p and (not p.slot100 or p.slot100==i) and pr[6]==1 and not f.skip[i] and not f.skip[i<11 and "home" or "away"]
        -- If two players could own the same origin, leave the game in control.
        if safe then
            for k=0,21 do
                if k~=i then
                    local gap=dist(p,f.pos[k])
                    if gap<(air and 1.8 or (localCover and 2.25 or 2.6)) then safe=false break end
                    if localCover and gap<2.6 then radius=0.25 end
                    if air and gap<2.25 then radius=0.16 end
                end
            end
        end
        if safe then
            paths107[i]=true
            if sp_direct and sp_b.entry_f32 then
                if count >= MAX_ENTRIES then return clear_gk_bridge() end
                local k = count * 6
                local ef, eu = sp_b.entry_f32, sp_b.entry_u32
                ef[k], ef[k+1], ef[k+2], ef[k+3], ef[k+4] = p.x, p.z, pr[4], pr[5], radius
                eu[k+5] = i + 1
            else
                chunks[#chunks+1]=memory.pack("f",p.x)..memory.pack("f",p.z)
                    ..memory.pack("f",pr[4])..memory.pack("f",pr[5])
                    ..memory.pack("f",radius)..memory.pack("u32",i+1)
            end
            count = count + 1
            local at=u32_at(sp_page+0x180+i*4)
            if at>0 and at<=f.t and f.t-at<=3 then pr[7]=at end
            if channel==2 and pr[8] and runner96.game==f.mi then
                runner96.sent=runner96.sent+1
                runner96.pending[i]={t=f.t,stamp=at}
            end
        end
    end
    if count==0 or count>MAX_ENTRIES then return clear_gk_bridge() end
    seq87=(seq87+2)%0x40000000
    sp_tbl_dirty=true
    if sp_direct and sp_b.page_u32 then
        if count < MAX_ENTRIES then
            ffi.fill(sp_entry_buf + count * ENTRY_SZ, ENTRY_SZ, 0)
        end
        local su = sp_b.page_u32
        su[90] = seq87 + 1
        sp_wr_u64(su, 80, f.m); sp_wr_u64(su, 82, f.miLink); sp_wr_u64(su, 84, f.mi); sp_wr_u64(su, 86, base + 0x25969b8)
        su[88], su[89] = f.t, channel or f.restartSide
        local copy_n = (count < MAX_ENTRIES) and ((count + 1) * ENTRY_SZ) or (count * ENTRY_SZ)
        ffi.copy(sp_b.tbl_dst, sp_entry_buf, copy_n)
        su[90] = seq87
        su[D_OVR_EN * 0.25] = 1
    else
        local function q(x) return memory.pack("u64",x) end
        local function u(x) return memory.pack("u32",x) end
        local meta=q(f.m)..q(f.miLink)..q(f.mi)..q(base+0x25969b8)..u(f.t)..u(channel or f.restartSide)
        memory.write(sp_page+0x168,u(seq87+1))
        memory.write(sp_page+0x140,meta)
        memory.write(sp_page+D_TBL,table.concat(chunks)..(#chunks<MAX_ENTRIES and string.rep("\0",ENTRY_SZ) or ""))
        memory.write(sp_page+0x168,u(seq87))
        memory.write(sp_page+D_OVR_EN,u(1))
    end
end

-- Reserve one goal-side marker per runner and keep the keeper's central lane clear.
local cornerPlan110
local function air110(p)
    local a=p and p.skill103 and p.skill103.aerial
    if type(a)=="number" and a>=-1 and a<=1 then return a end
end
local function corner109(f,ks,free,put,d)
    if not (ks==0 or ks==1) or not f.sign or math.abs(f.z)<30 or f.y>0.6 then return end
    local sign=ks==0 and f.sign or -f.sign
    if f.x*sign<49 then return end
    local atk,def=ks*11,(1-ks)*11
    for i=0,21 do
        local p=f.pos[i]
        if not p or (p.slot100 and p.slot100~=i) or type(p.r)~="number"
            or type(p.x)~="number" or type(p.z)~="number"
            or not (math.abs(p.x)<=60 and math.abs(p.z)<=42) then return end
    end
    local runners,used,reserved={},{},{}
    local function gap(p,x,z) return math.sqrt((p.x-x)^2+(p.z-z)^2) end
    local function space(i,x,z)
        if x*sign>50.3 and math.abs(z)<2.2 then return false end
        for k=def,def+10 do
            local p=reserved[k] or f.pos[k]
            if k~=i and gap(p,x,z)<1.85 then return false end
        end
        return true
    end
    for j=atk+1,atk+10 do
        local q=f.pos[j]
        if j~=f.id and q.x*sign>=36 and math.abs(q.z)<=18 and gap(q,f.x,f.z)>6 then
            local air=air110(q) or 0
            runners[#runners+1]={j=j,rank=q.x*sign-0.6*math.abs(q.z)+1.4*air}
        end
    end
    table.sort(runners,function(a,b)return a.rank>b.rank or (a.rank==b.rank and a.j<b.j) end)
    d.corner109=0
    -- Reserve close existing defenders, including a user already covering a run.
    for _,r in ipairs(runners) do
        local q=f.pos[r.j]
        local near,best=nil,2.15
        for i=def+1,def+10 do
            local p=f.pos[i]
            local g=gap(p,q.x,q.z)
            if not used[i] and g<best and (p.x-q.x)*sign>=-0.35 then near,best=i,g end
        end
        if near then used[near]=true r.covered=true end
    end
    -- One absolute off-ball destination per corner, with no incremental drift.
    local flank=f.z>0 and 1 or -1
    local keeper=f.pos[def]
    local function room(j,x,z)
        if x*sign>48.5 or gap(keeper,x,z)<3.2 then return end
        local nearest=8
        for k=atk+1,atk+10 do
            if k~=j and gap(f.pos[k],x,z)<3.0 then return end
        end
        for k=def+1,def+10 do
            nearest=math.min(nearest,gap(f.pos[k],x,z))
        end
        if nearest>=1.65 then return nearest end
    end
    local function offer()
        if keeper.r~=0 or keeper.x*sign<43 or not f.skip or not f.t then return end
        local manual=(f.skip.home and 1 or 0)+(f.skip.away and 2 or 0)
        for i=0,21 do if f.skip[i] then manual=manual+2^(i+2) end end
        local plan=cornerPlan110
        if not plan or plan.mi~=f.mi or plan.m~=f.m or plan.ks~=ks or plan.sign~=sign
            or plan.flank~=flank or f.t<plan.t or f.t-plan.t>6 then
            plan={t=f.t,mi=f.mi,m=f.m,ks=ks,sign=sign,flank=flank,controller=f.controller,manual=manual}
            cornerPlan110=plan
        end
        plan.t=f.t
        if plan.controller~=f.controller or plan.manual~=manual or f.skip[ks==0 and "home" or "away"] then plan.stop=true end
        if plan.stop then return end
        if not plan.j then
            local rank=-100
            for _,r in ipairs(runners) do
                local j=r.j
                local q=f.pos[j]
                local ability=air110(q)
                if ability and q.r>0 and free(j) and not f.skip[j] and q.x*sign<=48.5 and gap(q,keeper.x,keeper.z)>=3.2 then
                    local closest,opponent=100,nil
                    for k=def+1,def+10 do
                        local p=f.pos[k]
                        local dist=gap(p,q.x,q.z)
                        if dist<closest then closest,opponent=dist,air110(p) end
                    end
                    if opponent then
                        for _,pocket in ipairs({{46.8,5.3*flank},{46.8,-5.3*flank},{41.5,0}}) do
                            local x,z=sign*pocket[1],pocket[2]
                            local len=gap(q,x,z)
                            if len>0.5 and len<=6.5 then
                                local scale=math.min(1,1.8/len)
                                local tx,tz=q.x+(x-q.x)*scale,q.z+(z-q.z)*scale
                                local space=room(j,tx,tz)
                                if space and space>=math.min(3.2,closest-0.2) then
                                    local score=math.min(space,5)+1.45*(ability-opponent)
                                        +0.20*math.min(8,gap(keeper,tx,tz))-0.23*len
                                    if score>rank then rank=score plan.j=j plan.x=tx plan.z=tz end
                                end
                            end
                        end
                    end
                end
            end
        end
        local j=plan.j
        if not j then return end
        local q=f.pos[j]
        local distance=gap(q,plan.x,plan.z)
        if j==f.id or q.r<=0 or not air110(q) or f.skip[j] or not free(j)
            or distance>1.80001 or distance<=0.28 or gap(q,f.x,f.z)<=6 or q.x*sign>48.5
            or gap(q,keeper.x,keeper.z)<3.2 or not room(j,plan.x,plan.z) then plan.stop=true return end
        if put(j,plan.x,plan.z,0.70,1.8,"runner110") then d.runner110=j end
    end
    offer()
    -- Match 114: rest-defence edge-of-box screen against counters on cleared corners
    local atk_screen=nil
    local atk_sc_best=1e5
    for j=atk+1,atk+10 do
        local q=f.pos[j]
        if j~=f.id and q.r>0 and q.r<=6 and q.x*sign>=20 and q.x*sign<=39 and free(j) then
            local sc=math.abs(q.x*sign-31)+math.abs(q.z)*0.5
            if sc<atk_sc_best then atk_screen=j atk_sc_best=sc end
        end
    end
    if atk_screen then
        put(atk_screen,sign*31.5,clamp(f.pos[atk_screen].z*0.35,-8,8),0.58,2.8,"co_rest114")
    end
    -- Zonal + man-mark hybrid driven by team defensive style (low block packs 6-yd zone; press marks tighter)
    local def_tac114=team_tac114(f.ctx114,1-ks)
    if def_tac114.low_block or def_tac114.mode==5 then
        local z_slot,z_best=nil,1e5
        local zx,zz=sign*46.8,flank*3.8
        for i=def+1,def+10 do
            local p=f.pos[i]
            if not used[i] and p.r>0 and p.r<=5 and free(i) then
                local g=gap(p,zx,zz)
                if g<7.5 and g<z_best then z_slot=i z_best=g end
            end
        end
        if z_slot and space(z_slot,zx,zz) then
            if put(z_slot,zx,zz,0.80,2.8,"co_zone114") then
                used[z_slot]=true reserved[z_slot]={x=zx,z=zz}
                d.corner109=d.corner109+1
            end
        end
    end
    for _,r in ipairs(runners) do
        if d.corner109>=5 then break end
        if not r.covered then
            local q=f.pos[r.j]
            local x=sign*math.min(50.1,q.x*sign+1.15)
            local z=q.z*0.94+(f.z>0 and 0.32 or -0.32)
            local best,score=nil,100
            for i=def+1,def+10 do
                local p=f.pos[i]
                if not used[i] and p.r>0 and p.r<=8 and p.x*sign>=34 and free(i)
                    and not (p.x*sign>49 and math.abs(p.z)<4.5) then
                    local g=gap(p,x,z)
                    local a=p.skill103
                    local threat=math.max(0,air110(q) or 0)
                    local cost=g-0.48*(a and a.mark or 0)-(0.48+0.75*threat)*(air110(p) or 0)
                    if g>0.35 and g<=7.5 and cost<score and space(i,x,z) then best,score=i,cost end
                end
            end
            if best then
                local p=f.pos[best]
                local k=math.min(1,3.25/gap(p,x,z))
                local tx,tz=p.x+(x-p.x)*k,p.z+(z-p.z)*k
                if space(best,tx,tz) and put(best,tx,tz,0.82,3.25,"corner109") then
                    used[best]=true reserved[best]={x=tx,z=tz}
                    d.corner109=d.corner109+1
                end
            end
        end
    end
end
local function policy(ctx,f,eligible,steer)
    f.ctx114=ctx
    local d={kind="OTHER",mode=mode,op=open and 1 or 0,n=0,pairs={},mask=0,t=f.t,game=f.mi,fk114=0,th114=0}
    local function profile(s) return profiles[s==0 and ctx.home_team or ctx.away_team] or profiles.default end
    local function free(i)
        return type(i)=="number" and i>=0 and i<=21 and i==math.floor(i)
            and f.pos[i] and eligible(f,i,"setplay") and not f.out[i]
    end
    local function put(i,x,z,w,limit,tag)
        if not free(i) then return end
        if steer(f,i,x,z,w,limit,tag) then
            d.mask=d.mask+2^i
            d.n=d.n+1
            return true
        end
    end
    local ks=f.restartSide
    local setup=f.pstate==3
    if not setup or f.restart~=4 or mode~=2 or (f.guard109 and not f.guard109.corner) then cornerPlan110=nil end
    local lock=f.spLock
    if lock and (lock.mode~=mode or lock.t>f.t or f.t-lock.t>(setup and 6 or 12)) then lock=nil end
    if setup then
        if f.restart==3 and (ks==0 or ks==1) and (f.id==ks*11 or f.id==255)
            and f.x*(ks==0 and f.sign or -f.sign)<-38 and math.abs(f.z)<16 and f.y<0.5 then
            d.kind="GK"
            if not lock or lock.side~=ks or lock.released then lock={side=ks,marks={},mode=mode} end
            lock.untilTick=f.t+profile(1-ks).hold
        else
            lock=nil
            if f.restart==4 then d.kind="CORNER"
                if mode==2 and (not f.guard109 or f.guard109.corner) then corner109(f,ks,free,put,d) end
            elseif f.restart==5 then
                d.kind="FK"
                if mode==2 and (ks==0 or ks==1) then
                    local atk_s=ks==0 and f.sign or -f.sign
                    local def_s=-atk_s
                    local def_tac=team_tac114(ctx,1-ks)
                    local ball_depth=f.x*atk_s
                    if ball_depth>8 then
                        -- Attacking FK in opp half: line-height hold/drop scaled by def_line + rest-defence screen
                        local line_x=def_tac.dl>=7 and clamp(ball_depth-3.5,14,34) or clamp(ball_depth+1.5,18,40)
                        for i=(1-ks)*11+1,(1-ks)*11+10 do
                            local p=f.pos[i]
                            if p.r==1 and free(i) and math.abs(p.x*atk_s-line_x)<=9 then
                                if put(i,atk_s*line_x,clamp(p.z*0.92,-19,19),0.62,2.2,"fk_line114") then d.fk114=d.fk114+1 end
                            end
                        end
                        -- Rest-defence shield for attacking team (prevent 3v1 counters on cleared FKs)
                        local rd_n=0
                        for i=ks*11+1,ks*11+10 do
                            local p=f.pos[i]
                            if rd_n<2 and i~=f.id and (p.r==1 or p.r==2 or p.r==3 or p.r==4) and p.x*atk_s<ball_depth-10 and free(i) then
                                local rx=atk_s*math.min(ball_depth-14,12)
                                if put(i,rx,clamp(p.z*0.65,-14,14),0.52,2.4,"fk_rest114") then rd_n=rd_n+1 d.fk114=d.fk114+1 end
                            end
                        end
                    end
                end
            elseif f.restart==6 then d.kind="PK"
            elseif f.restart==2 then
                d.kind="THROW"
                if mode==2 and (ks==0 or ks==1) and math.abs(f.z)>30 then
                    local atk_s=ks==0 and f.sign or -f.sign
                    local side_z=f.z>0 and 1 or -1
                    -- Ball-side short triangle support for the throw-in team
                    local sup,sup_d=nil,1e5
                    for i=ks*11+1,ks*11+10 do
                        local p=f.pos[i]
                        if i~=f.id and p.r>=4 and p.r<=10 and free(i) then
                            local g=dist(p,{x=f.x,z=f.z})
                            if g>=5.5 and g<=18 and g<sup_d then sup=i sup_d=g end
                        end
                    end
                    if sup then
                        local tx=clamp(f.x+atk_s*4.5,-48,48)
                        local tz=side_z*27.5
                        if put(sup,tx,tz,0.68,2.8,"th_sup114") then d.th114=d.th114+1 end
                    end
                    -- Weak-side FB tucks inside for rest-defence
                    for i=ks*11+1,ks*11+10 do
                        local p=f.pos[i]
                        if fb(p) and p.z*side_z<-12 and free(i) then
                            if put(i,p.x-atk_s*2.0,p.z*0.76,0.50,2.2,"th_tuck114") then d.th114=d.th114+1 end
                        end
                    end
                    -- Defending ball-side MF steps close to contest the bounce pass
                    local df,df_d=nil,1e5
                    for i=(1-ks)*11+1,(1-ks)*11+10 do
                        local p=f.pos[i]
                        if p.r>=4 and p.r<=10 and free(i) then
                            local g=dist(p,{x=f.x,z=f.z})
                            if g>=4.5 and g<=16 and g<df_d then df=i df_d=g end
                        end
                    end
                    if df then
                        local tx=clamp(f.x+atk_s*3.5,-48,48)
                        local tz=side_z*24.8
                        if put(df,tx,tz,0.64,2.6,"th_mark114") then d.th114=d.th114+1 end
                    end
                end
            elseif f.restart==1 and math.abs(f.x)<0.45 and math.abs(f.z)<0.45 and (ks==0 or ks==1) and f.id~=255 and f.side==ks then
                d.kind="KO"
                if mode==2 then
                    for i=0,21 do
                        local p=f.pos[i]
                        local side=math.floor(i/11)
                        local sign=side==0 and f.sign or -f.sign
                        local tt=team_tac114(ctx,side)
                        local ko_off=tt.high_press and 2.8 or (tt.low_block and 1.1 or profile(side).kickoff)
                        local ax=-p.x*sign
                        if ax>4 and ax<18 and free(i) then
                            local depth=math.max(2,ax-ko_off)
                            local z=p.z*0.96
                            if side~=ks then depth=math.max(depth,math.sqrt(math.max(0,9.3^2-z^2))) end
                            put(i,-sign*depth,z,0.8,2.4,"sp_ko")
                        end
                    end
                end
            end
        end
    else
        d.kind="OPEN"
        if lock then
            ks=lock.side
            if f.t>lock.untilTick or (f.side and f.side~=ks) or f.x*(ks==0 and f.sign or -f.sign)>-12 then
                lock=nil
            else lock.kick=lock.kick or f.t lock.released=true d.kind="GK_EXIT" end
        end
    end
    if lock and mode>0 then
        lock.t=f.t
        local ds=1-ks
        local prof=profile(ds)
        local ds_tac=team_tac114(ctx,ds)
        -- Low-block sides (e.g. Osasuna P1, Getafe) hold compact mid-block instead of chasing 25m wide
        local skip_fb_press=ds_tac.low_block and ds_tac.mode~=1 and ds_tac.mode~=6
        local eff_reach=ds_tac.high_press and (prof.reach+6) or prof.reach
        local eff_gap=ds_tac.high_press and 1.35 or prof.gap
        local lane_tuck=ds_tac.high_press and 1.85 or 1.45
        local attack=ks==0 and f.sign or -f.sign
        local used={}
        local function candidate(i,j,retained)
            local p,b=f.pos[i],f.pos[j]
            if used[i] or not free(i) or (f.skip and f.skip[i]) or p.r<4 or p.z*b.z < -24 then return end
            local gap=dist(p,b)
            if gap>eff_reach+(retained and 12 or 0) then return end
            for a=ks*11+1,ks*11+10 do
                local other=f.pos[a]
                if a~=j and dist(p,other)<(other.r==1 and 4.8 or 2.2) then return end
            end
            local wide=p.r==6 or p.r==7 or p.r==9 or p.r==10
            local fwd=p.r>=9
            -- Strongly prefer box-edge wingers/forwards over deep CMFs (fixes GK#4 p6->p10 swap!)
            local depth_pen=math.max(0,(p.x*attack)-(-22.0))*1.4
            local role_pen=wide and 0 or (fwd and 2.5 or (p.r==4 and 8.0 or 6.5))
            return gap+role_pen+depth_pen+(p.z*b.z<0 and 7 or 0)-(retained and 8.0 or 0)
        end
        for j=ks*11+1,ks*11+10 do
            local b=f.pos[j]
            local i=lock.marks[j]
            if skip_fb_press or not fb(b) or math.abs(b.z)<10 or b.x*attack>0 or f.id==j then
                lock.marks[j]=nil
            else
                if i and not candidate(i,j,true) then i=nil end
                local covered=false
                for a=ds*11+1,ds*11+10 do
                    if a~=i and dist(f.pos[a],b)<2.6 then covered=true end
                end
                if covered then i=nil
                elseif not i then
                    local best=1e6
                    for a=ds*11+1,ds*11+10 do
                        local score=candidate(a,j,false)
                        if score and score<best then i=a best=score end
                    end
                end
                lock.marks[j]=i
                if i then
                    used[i]=true
                    local vx,vz=fb_vel114(j,b,f.t)
                    local gap=dist(f.pos[i],b)
                    -- Extrapolate FB drift & step inside GK->FB passing lane instead of lagging behind!
                    local dt_pred=clamp(gap/18.0,0.25,1.25)
                    local px_fb=b.x+vx*dt_pred
                    local pz_fb=b.z+vz*dt_pred
                    local sgn_z=(pz_fb>0) and 1 or -1
                    -- Slightly goal-side & tucked inward toward GK pass lane
                    local x=px_fb-attack*math.max(0.4,eff_gap*0.45)
                    local z=clamp(pz_fb-sgn_z*lane_tuck,-32.5,32.5)
                    x=clamp(x,-51,51)
                    if setup and math.abs(z)<20.5 then x=attack*math.max(-35.7,x*attack) end
                    local applied=mode==2 and put(i,x,z,1,52,"gk_fb")
                    d.pairs[#d.pairs+1]={i,j,gap,x,z,applied and 1 or 0}
                end
            end
        end
    else lock=nil end
    if setup and d.kind=="GK" and #d.pairs>0 then
        f.gkPairs123=d.pairs
    elseif not setup and lock and d.kind=="GK_EXIT" and f.t<=lock.kick+150 and f.y<2.8 and #d.pairs>0 then
        -- Extended 2.5s GK_EXIT hold until pressers arrive or ball clears midfield
        local keep={}
        for _,pr in ipairs(d.pairs) do
            if pr[3]>=2.2 then keep[#keep+1]=pr end
        end
        if #keep>0 then f.gkPairs123=keep f.gkChannel123=3 else clear_gk_bridge() end
    elseif setup or lock then
        clear_gk_bridge()
    end
    if not setup and open and f.side~=nil and not lock then
        for s=0,1 do
            local prof=profile(s)
            local plan=f.tm[s].plan
            local atk=s==0 and f.sign or -f.sign
            if plan==0 and s==f.side and f.x*atk> -10 then
                local chosen,back=nil,{}
                for i=s*11+1,s*11+10 do
                    local p=f.pos[i]
                    if fb(p) and p.z*atk*prof.flank>15 and (f.x-p.x)*atk>4 and free(i) then chosen=i
                    elseif p.r==1 or fb(p) then back[#back+1]=i end
                end
                if chosen and #back==3 then
                    local b=f.pos[chosen]
                    if put(chosen,b.x+atk*3,b.z*prof.tuck,0.75,8,"sp_fb") then
                        d.fb=chosen
                        for _,i in ipairs(back) do
                            local p=f.pos[i]
                            if math.abs(p.z)>11 then put(i,p.x,p.z*0.82,0.55,3,"sp_back") end
                        end
                    end
                end
            elseif (plan==1 or plan==2) and s~=f.side then
                for i=s*11+1,s*11+10 do
                    local p=f.pos[i]
                    if p.r<8 and math.abs(p.z-f.z)>15 then
                        put(i,p.x,clamp(p.z+(f.z-p.z)*(plan==1 and prof.block or prof.rest),-31,31),0.45,2.5,"sp_block")
                    end
                end
            end
        end
    end
    f.spLock=lock
    f.ctx114=nil
    return d
end

function M.key_down(ctx,k)
    if k==0x4b then
        cornerPlan110=nil
        mode=(mode+2)%3
        if sp_active and sp_page then
            memory.write(sp_page+D_EN,memory.pack("u32",(mode>0) and 1 or 0))
            if mode~=2 then clear_gk_bridge() end
        end
    elseif k==0x4c then open=not open clear_gk_bridge()
    else return end
    if ctx.fox_sp_clear then ctx.fox_sp_clear() end
    log("[SetplayPos] K "..names[mode].." L "..(open and "ON" or "OFF"))
    return true
end

function M.overlay_on(ctx)
    local d=ctx.fox_sp_diag or {}
    local gka=sp_active and sp_page and u32_at(sp_page+D_OVR_HITS) or 0
    return string.format("SetplayPos %s K:%s L:%s | %s pairs:%d gkA:%d fk:%d th:%d | sp:%d op:%d",
        M.version,names[mode],open and "ON" or "OFF",
        d.kind or "waiting",d.pairs and #d.pairs or 0,gka,d.fk114 or 0,d.th114 or 0,d.hits or 0,d.opHits or 0)
end

local function install_gk_bridge()
    if not ffi and require then
        local ok,lib=safe_pcall(require,"ffi")
        if ok and lib then ffi=lib end
    end
    if not (ffi and memory and memory.read and memory.write) then return false end
    safe_pcall(ffi.cdef,"void* VirtualAlloc(void* lpAddress, size_t dwSize, uint32_t flAllocationType, uint32_t flProtect);")
    if memory.base_address then
        local ok,b=safe_pcall(memory.base_address)
        local n=ok and to_num(b) or nil
        if n and n>0x10000 then base=n end
    end
    sp_hook=base+HOOK_RVA
    if memory.read(sp_hook,#H_ORIG)~=H_ORIG then
        log("[SetplayPos] gk bridge skipped: sig mismatch at 0xA75030")
        return false
    end
    local p=to_num(ffi.C.VirtualAlloc(nil,4096,0x3000,0x40))
    if not p or p<0x10000 then return false end
    local data=memory.pack("u32",1)..memory.pack("u32",0)..memory.pack("u32",0)..memory.pack("u32",0)
        ..memory.pack("u64",base+RET_RVA)..memory.pack("u64",base+MGR_RVA)
    memory.write(p+0x500,CAVE)
    memory.write(p+D_EN,data)
    memory.write(p+D_TBL,string.rep("\x00",ENTRY_SZ*MAX_ENTRIES))
    if memory.read(p+0x500,#CAVE)~=CAVE or memory.read(p+D_EN,#data)~=data then
        log("[SetplayPos] gk bridge verify failed")
        return false
    end
    local jmp="\xff\x25\x00\x00\x00\x00"..memory.pack("u64",p+0x500)..string.rep("\x90",#H_ORIG-14)
    memory.write(sp_hook,jmp)
    if memory.read(sp_hook,#jmp)~=jmp then
        memory.write(sp_hook,H_ORIG)
        return false
    end
    sp_page,sp_active=p,true
    if sp_probe_rwx(p + D_OVR_EN) then
        sp_entry_buf = ffi.new("uint8_t[?]", ENTRY_SZ * MAX_ENTRIES)
        if type(sp_entry_buf) == "cdata" then
            sp_b.page_u32 = ffi.cast("uint32_t*", ffi.cast("uint64_t", p))
            sp_b.tbl_dst = ffi.cast("void*", ffi.cast("uint64_t", p + D_TBL))
            sp_b.entry_f32 = ffi.cast("float*", sp_entry_buf)
            sp_b.entry_u32 = ffi.cast("uint32_t*", sp_entry_buf)
            sp_direct = true
        end
    end
    return true
end

function M.init(ctx)
    local ok_br=install_gk_bridge()
    ctx.fox_sp_plan=policy
    ctx.fox_publish123=push_gk_bridge
    ctx.fox_cancel89=clear_gk_bridge
    ctx.fox_cancel107=function(i)
        -- Packed paths share one enabled flag. Cancel only if this slot is present.
        if paths107[i] then clear_gk_bridge() end
    end
    ctx.fox_support89=function(f,list)
        if not open or f.pstate~=1 or f.spLock or not sp_page then
            runner96.pending={}
            return clear_gk_bridge()
        end
        if runner96.game~=f.mi or f.t<(runner96.t or 0) then
            runner96={game=f.mi,sent=0,hits=0,pending={}}
        end
        for i,v in pairs(runner96.pending) do
            local at=u32_at(sp_page+0x180+i*4)
            if at~=v.stamp and at==v.t and at<=f.t and f.t-v.t<=3 then
                runner96.hits=runner96.hits+1
            end
        end
        runner96.pending={} runner96.t=f.t
        if not f.side then
            local flight={}
            if f.loose and f.touch and f.touch>=0 and f.touch<=21 and f.touch==math.floor(f.touch) and f.speed<=0.76 and f.y<=5.5 then
                for _,pr in ipairs(list) do
                    local i=pr[1]
                    if (f.y<=1.6 or (f.airMarker100==i and f.speed<=0.405)) and pr[8]
                        and f.out[i] and f.out[i][5]=="runner95" and math.floor(i/11)~=math.floor(f.touch/11) then
                        flight[#flight+1]=pr
                    end
                end
            end
            list=flight
        end
        push_gk_bridge(f,list,2)
        f.path96,f.hit96=runner96.sent,runner96.hits
    end
    ctx.fox_gk87=ok_br and sp_page or nil
    ctx.fox_sp_version=M.version
    if jit and jit.off then
        for _, _fn in ipairs({ u32_at, sp_wr_u64, clear_gk_bridge, push_gk_bridge, team_tac114, fb_vel114, corner109, policy, ctx.fox_support89 }) do
            if type(_fn) == "function" then safe_pcall(jit.off, _fn, true) end
        end
    end
    ctx.register("key_down",M.key_down)
    ctx.register("overlay_on",M.overlay_on)
    log(string.format("[SetplayPos] v%s role planner (cover103) | gk_bridge=%s (0xA75030) | K restart L open play",
        M.version,ok_br and "ON" or "OFF"))
end
return M
