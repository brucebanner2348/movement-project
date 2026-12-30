-- FL27 EF263E8533D7. Standalone Sider recorder. No game writes.
-- v1.3: adds animation-mod telemetry (p*_y height for sink/float checks,
--       ball_touch event, pot_owner, ball_spd) + PhysProfile/stamina hook
--       (set cfg.stamina_off once PlayerMatch stamina float offset is locked).
local M={version="1.3"}
-- Edit these switches to change capture. Any track can be disabled.
local cfg={enabled=true, stride=6, stoppage_stride=2, stop_minute=0, positions=true, ball=true,
           roles=true, tactics=true, anim_diag=true, stamina_off=nil,
           build_tag="mp1.2_raw19_18+optAv2+phys0.1",
           flush_rows=10, limit_matches=100}
local ffi=_G.ffi or ffi
local guard=pcall or _G.pcall or function(f,...) return true,f(...) end
local base=0x140000000
local ENVS={
    fl27={label="FL27",mgr=0x36f3dc8,check=0x7a4e50,i35=0x4f86d7,
        ball_vt=0x259afb0,state_vt=0x25969b8,ai_vt=0x259d590,slot_vt=0x2596cd8,pm_vt=0x259b150},
    steam={label="Steam10702",mgr=0x3702208,check=0x7a5700,i35=0x4f9007,
        ball_vt=0x25a4090,state_vt=0x259fa98,ai_vt=0x25a6670,slot_vt=0x259fdb8,pm_vt=0x25a4230},
}
local env=ENVS.fl27
local dir,read,session,slots,dead
local next_file,started=1,0
local function integer(buf,off,kind)
    if not buf then return nil end
    return tonumber(memory.unpack(kind or "i32",buf:sub(off+1,off+(kind=="i64" and 8 or 4))))
end
local function num(p) return integer(read(p,4),0) end
local function flt(p) return integer(read(p,4),0,"f") end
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
local function metres(x) return x and (string.format("%.2f",x):gsub(",",".")) or "" end
local function bounded(v,max)
    if v and v>=0 and v<=max then return v end
end
local function team(m,i)
    local r=body(m,0x1910+40*i,env.slot_vt,4,true)
    if not r then return {} end
    local d=read(r+0x254,1)
    return {r=r,w=r-4+0xc148,dir=d and d:byte(1),level=bounded(num(r+0xb8a4),4),
        plan=bounded(num(r+0x8e08),2)}
end
local function roles(t)
    if not cfg.roles or not t.r or not t.plan then return {} end
    for _,rel in ipairs({0x8c8,0x28}) do
        local off=0x8e08+rel+t.plan*132
        local r=read(t.r+off,132)
        if r and r==read(t.w+off,132) then
            local a,gk={},0
            for j=0,10 do
                local n=bounded(integer(r,j*12),12)
                if not n then break end
                a[j]=n
                if n==0 then gk=gk+1 end
            end
            if gk==1 and a[10] then return a end
        end
    end
    return {}
end
local function find_slots()
    local a=base+env.i35
    local j=read(a,7)
    if not j or j:byte(1)~=233 or j:sub(6)~="\x90\x90" then return end
    local c=a+5+integer(j,1)
    if read(c,17)=="\x48\x8b\x8f\x50\x6d\x00\x00\x41\x83\xbf\x6c\x11\x00\x00\x01\x75\x66"
        and read(c+119,5)=="\xe9"..memory.pack("i32",a+7-c-124) then return c+128 end
end
local function target(f,i)
    if not slots or not f[i].w then return nil end
    local raw=read(slots+24*i,24)
    if not raw or integer(raw,0,"i64")~=f[i].w or integer(raw,8,"i64")~=f.mi then return nil end
    local age=f.tick-integer(raw,16)
    if age>=0 and age<=72 then return bounded(integer(raw,20),4) end
end
-- Track API. Each enabled track declares its numeric columns, then appends
-- one value or an empty field per column. Add independent tracks here.
local cols={"period","minute","second","tick","home","away","home_goals","away_goals","home_dir","coach","regular"}
local tracks={}
local function add(row,v) row[#row+1]=v or "" end
local function track(on,keys,fn)
    if not on then return end
    for _,k in ipairs(keys) do add(cols,k) end
    add(tracks,fn)
end
track(cfg.tactics,{"home_M","away_M","home_P","away_P","home_target","away_target"},function(f,row)
    for i=0,1 do add(row,f[i].level) end
    for i=0,1 do add(row,f[i].plan and f[i].plan+1) end
    for i=0,1 do add(row,f[i].target) end
end)
track(cfg.ball,{"owner","ball_x","ball_z","ball_y"},function(f,row)
    local ai=body(f.m,0x2950,env.ai_vt,8)
    local b=body(f.m,0x28,env.ball_vt,4)
    local id=ai and num(ai+0x2601c)
    local x,z,y=vec(b and b+0x88)
    f.ai,f.b,f.bx,f.bz,f.by=ai,b,x,z,y
    add(row,id==255 and id or bounded(id,21))
    add(row,metres(x)) add(row,metres(z)) add(row,metres(y))
end)
local pcols={}
for i=0,21 do
    if cfg.roles then add(pcols,"p"..i.."_role") end
    add(pcols,"p"..i.."_x") add(pcols,"p"..i.."_z")
    if cfg.anim_diag then add(pcols,"p"..i.."_y") end
    if cfg.stamina_off then add(pcols,"p"..i.."_stam") end
end
track(cfg.positions,pcols,function(f,row)
    for i=0,1 do
        local a=roles(f[i])
        for j=0,10 do
            local p=body(f.m,0x1dc0+(i*11+j)*40,env.pm_vt,4)
            local x,z,y=vec(p and p+0x55c)
            if cfg.roles then add(row,a[j]) end
            add(row,metres(x)) add(row,metres(z))
            if cfg.anim_diag then add(row,metres(y)) end
            if cfg.stamina_off then
                local sv=p and flt(p+cfg.stamina_off)
                add(row,(sv and sv>=0 and sv<=1.01) and metres(sv) or "")
            end
            if x then f.count=f.count+1 end
        end
    end
end)
-- Animation & loose-ball diagnostic track (zero overhead, reuses f.ai/f.b)
track(cfg.anim_diag,{"pot_owner","ball_touch","ball_spd"},function(f,row)
    local pot=f.ai and num(f.ai+0x2483c)
    local touch=f.b and num(f.b+0x290c)
    local spd=""
    if session and session.bx and f.bx and f.tick and session.last and f.tick>session.last then
        local dt=f.tick-session.last
        local dx,dz=f.bx-session.bx,f.bz-session.bz
        spd=metres(math.sqrt(dx*dx+dz*dz)/dt)
    end
    add(row,pot==255 and pot or bounded(pot,21))
    add(row,touch or "")
    add(row,spd)
end)
-- Preserve existing column offsets. State 1 is the previous open-play filter.
add(cols,"play_state")
add(cols,"sample_frame")
local frame=0
local function finish(why)
    if not session then return end
    local s=session
    session=nil
    s.file:write(string.format("#%s,%d,%d,%d\n",why,s.rows,s.missed,s.partial))
    s.file:close()
    log(string.format("Recorder %s %s rows=%d retries=%d partial=%d",s.name,why,s.rows,s.missed,s.partial))
end
local function prepare_output(ctx)
    local root=ctx.sider_dir:gsub("[\\/]+$","")
    if root=="" then return false,"empty Sider directory" end
    local folder=root.."\\MatchRecorder"
    guard(ffi.cdef,[[int __stdcall CreateDirectoryA(const char*, void*);]])
    guard(ffi.cdef,[[unsigned long __stdcall GetLastError(void);]])
    guard(ffi.cdef,[[unsigned long __stdcall GetFileAttributesA(const char*);]])
    local C=ffi.C
    if C.CreateDirectoryA(folder,nil)==0 then
        local err=tonumber(C.GetLastError())
        if err~=183 then return false,"CreateDirectory failed (Win32 "..err.."): "..folder end
    end
    local attrs=tonumber(C.GetFileAttributesA(folder))
    if attrs==4294967295 or math.floor(attrs/16)%2~=1 then
        return false,"Not a directory: "..folder
    end
    dir=folder.."\\"
    log("Recorder output directory: "..dir)
    return true
end
local function start(f)
    if started>=cfg.limit_matches then dead=true log("Recorder session limit reached") return end
    while next_file<=99999 do
        local name=string.format("match-%05d.csv",next_file)
        next_file=next_file+1
        local path=dir..name
        local old=io.open(path,"rb")
        if old then old:close()
        else
            local h,err=io.open(path,"wb")
            if not h then
                dead=true
                log("Recorder could not create output: "..path.." | "..tostring(err))
                return
            end
            started=started+1
            session={file=h,name=name,mi=f.mi,m=f.m,home=f.home,away=f.away,rows=0,missed=0,partial=0}
            -- Metadata comment line records exact build tag & stamina probe offset
            h:write(string.format("#meta,ver=%s,build=%s,stamina_off=%s\n",M.version,cfg.build_tag,tostring(cfg.stamina_off or "none")))
            if not h:write(table.concat(cols,",").."\n") then finish("disk") dead=true return end
            h:flush()
            slots=cfg.tactics and find_slots()
            log("Recorder started "..name.." FHE targets "..(slots and "available" or "unavailable"))
            return
        end
    end
    dead=true log("Recorder filename limit reached in "..dir)
end
local function sample(ctx)
    if dead then return end
    if not ctx.home_team or not ctx.away_team then finish("end") return end
    local m=ptr(base+env.mgr)
    if not valid(m) then return end
    local mi=body(m,0x258,env.state_vt,8)
    if not mi then return end
    local state=num(mi+0x116c)
    if state==nil then return end
    frame=frame+1
    local tick=num(mi+0x1198)
    if not tick or tick<1 then return end
    if session and (session.mi~=mi or session.m~=m or session.home~=ctx.home_team or session.away~=ctx.away_team) then finish("changed") end
    local frozen=session and session.last==tick and state==session.state
    if frozen and (state==1 or frame-session.probe<cfg.stoppage_stride) then return end
    if frozen then session.probe=frame end
    local st=match.stats()
    if not st or not st.period or st.period<1 or st.period>4 or not st.clock_minutes then return end
    if cfg.stop_minute>0 and st.clock_minutes>=cfg.stop_minute then finish("limit") return end
    if session and session.last and tick<session.last and st.period<=session.period then finish("restart") end
    local f={mi=mi,m=m,tick=tick,home=ctx.home_team,away=ctx.away_team,count=0}
    f[0],f[1]=team(m,0),team(m,1)
    if not f[0].r or not f[1].r or f[0].r==f[1].r then return end
    if not session then start(f) end
    local s=session
    if not s then return end
    local sig={st.period,st.home_score or -1,st.away_score or -1}
    if cfg.tactics then
        for i=0,1 do
            local t=f[i]
            if state==1 then t.target=target(f,i) end
            add(sig,t.level) add(sig,t.plan) add(sig,t.target)
        end
    end
    local key=table.concat(sig,":")
    local regular=not s.due or tick>=s.due or st.period~=s.period or state~=s.state or frozen
    if not regular and key==s.key then return end
    local a,b=f[0].dir,f[1].dir
    local sign=(a==1 and b==255 and 1) or (a==255 and b==1 and -1) or ""
    local row={st.period,st.clock_minutes,st.clock_seconds or -1,tick,f.home,f.away,st.home_score or -1,
        st.away_score or -1,sign,ctx.fhe_coach37 and 1 or 0,regular and 1 or 0}
    for _,fn in ipairs(tracks) do fn(f,row) end
    add(row,state)
    local snapshot
    if state~=1 then snapshot=table.concat(row,",") end
    add(row,frame)
    if #row~=#cols then finish("schema") dead=true return end
    if tick~=num(mi+0x1198) or num(mi+0x116c)~=state or m~=ptr(base+env.mgr) or
       (cfg.positions and f.count==0) then s.missed=s.missed+1 return end
    if frozen and snapshot==s.snapshot then return end
    if not s.file:write(table.concat(row,",").."\n") then finish("disk") dead=true return end
    if cfg.positions and f.count<22 then s.partial=s.partial+1 end
    s.rows,s.last,s.key,s.period=s.rows+1,tick,key,st.period
    s.state,s.probe,s.snapshot=state,frame,snapshot
    s.bx,s.bz=f.bx,f.bz
    if regular then s.due=tick+(state==1 and cfg.stride or cfg.stoppage_stride) end
    if s.rows==1 or s.rows%cfg.flush_rows==0 or not regular then s.file:flush() end
end
function M.display_frame(ctx)
    if dead then return end
    local ok,err=guard(sample,ctx)
    if not ok then dead=true finish("error") log("Recorder stopped "..tostring(err)) end
end
function M.set_teams(ctx,h,a) finish("teams") end
function M.overlay_on(ctx)
    if dead then return "Match Recorder | stopped (see sider.log)" end
    if not session then return "Match Recorder | waiting for play" end
    return string.format("Match Recorder v%s | %s | %d samples | %d partial | %d retries",M.version,session.name,session.rows,session.partial,session.missed)
end
local function setup(ctx)
    if not ffi and require then ffi=require("ffi") end
    if not ffi then return false end
    guard(ffi.cdef,[[int __stdcall ReadProcessMemory(void*, const void*, void*, size_t, size_t*);]])
    local rpm=ffi.C.ReadProcessMemory
    local proc=ffi.cast("void*",-1)
    local buf=ffi.new("uint8_t[256]")
    local n=ffi.new("size_t[1]")
    read=function(p,len)
        if valid(p) and len>0 and len<=256 and rpm(proc,ffi.cast("void*",p),buf,len,n)~=0 and n[0]==len then
            return ffi.string(buf,len)
        end
        return nil
    end
    if read(base,2)~="MZ" then return false end
    local order=(ctx and ctx.exe_name and ctx.exe_name:lower():find("pes2021",1,true)) and {"steam","fl27"} or {"fl27","steam"}
    for _,k in ipairs(order) do
        local c=ENVS[k]
        if read(base+c.check,5)=="\xe8\x0b\xfc\x00\x00" then env=c return true end
    end
    return false
end
function M.init(ctx)
    if not cfg.enabled then return end
    if not io or not io.open or not match or not match.stats or not ctx.sider_dir then log("Recorder APIs unavailable") return end
    local ok,ready=guard(setup,ctx)
    if not ok or not ready then log("Recorder inactive, FL27/Steam10702 build or read API unavailable") return end
    local path_ok,created,reason=guard(prepare_output,ctx)
    if not path_ok or not created then
        dead=true
        log("Recorder output setup failed: "..tostring(path_ok and reason or created))
    end
    ctx.register("set_teams",M.set_teams)
    ctx.register("display_frame",M.display_frame)
    ctx.register("overlay_on",M.overlay_on)
    if not dead then log("Match Recorder v"..M.version.." ready ["..env.label.."] (anim_diag + stamina hook)") end
end
return M
