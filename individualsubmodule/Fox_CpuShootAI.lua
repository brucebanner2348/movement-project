-- Movement Project 2.0 | Independent submodule: Fox_CpuShootAI.lua
-- Extracted from: Fox_BallPhysics.lua :: Fox_CpuShootAI (do NOT enable alongside its parent consolidated Fox_* module)
-- Fox_CpuShootAI v0.2.5 + gate85 + range89 + angle91:
--   1) ThinkUnitShoot::[2] 0x2121A3D (18B): max shot dist^2 400.0 (20m) -> 361.0 (19m) + live stats* capture ring.
--   2) ThinkUnitShoot::[2] 0x2121CE1 (6B):  NOP `ja 0x2122431` (wide/clear-angle shots kept ON).
--   3) ThinkUnitShoot::[2] 0x2121EB4 (17B): composed/dribble-past finish scaled by Dribbling[+0x19], Balance[+0x29], Finishing[+0x1A]:
--        avg(Drib,Bal) >=85 -> 8.0m | avg>=80 OR Drib>=80 OR Fin>=88 -> 13.0m | else -> stock 20.0m.
--   4) ThinkUnitDribble::[2] 0x213027C (14B): archetype-scaled carry intensity (close control <0.20 untouched, burst >=0.45 -> 1.00):
--        elite/R9/Messi (avg>=82 OR Drib>=84 OR (Drib>=79 & Fin>=88)) -> 0.78 | tech (Drib>=78 OR avg>=75) -> 0.62 | else -> 0.42.
--   5) ThinkUnitFeint::can_feint 0x212C290 (15B): archetype-scaled feint trigger distance:
--        dribblers (Drib>=82 OR avg>=80) -> 15.0m | normal -> 10.0m | low (Drib<65) -> 6.5m.
-- H3 resolves current player via R14D and the manager. Fresh blocked-lane observations defer to normal evaluation.
-- [O] toggles all installed sites ON/OFF live (restores exact stock bytes when OFF).
local M = { version = "0.2.5" }
local safe_pcall = pcall or _G.pcall or function(f, ...) return true, f(...) end
local ffi = _G.ffi or ffi
local memory = _G.memory or memory

local HOOK1_RVA, RET1_RVA = 0x2121A3D, 0x2121A4F
local HOOK1_ORIG = "\xf3\x44\x0f\x10\x05\x2a\x0c\x48\x00\x0f\xb6\x40\x31\xf3\x0f\x10\x41\x44"

local HOOK2_RVA = 0x2121CE1
local HOOK2_ORIG = "\x0f\x87\x4a\x07\x00\x00"
local HOOK2_NOP  = "\x90\x90\x90\x90\x90\x90"

local HOOK3_RVA, RET3_RVA = 0x2121EB4, 0x2121EC5
local HOOK3_ORIG = "\xf3\x44\x0f\x10\x05\x5f\x9f\x47\x00\x44\x0f\x2f\x80\x3c\x0b\x00\x00"

local HOOK4_RVA, RET4_RVA = 0x213027C, 0x213028A
local HOOK4_ORIG = "\x41\x0f\x28\xdc\x41\x0f\x28\xd3\x48\x8b\xd6\x48\x8b\xcf"

local HOOK5_RVA, RET5_RVA = 0x212C290, 0x212C29F
local HOOK5_ORIG = "\xe8\x2b\x1a\x92\xfe\x0f\x2f\x05\x74\xbf\x45\x00\x0f\x96\xc0"

local HOOK6_RVA, RET6_RVA, DROP6_RVA = 0x212F774, 0x212F785, 0x212F828
local HOOK6_ORIG = "\xf3\x0f\x10\x0d\x88\xc6\x46\x00\x0f\x2f\xc8\x0f\x87\xa3\x00\x00\x00"

local HOOK7_RVA, RET7_RVA = 0x212F512, 0x212F525
local HOOK7_ORIG = "\xf3\x0f\x5e\x0d\x16\xf9\x40\x00\xf3\x0f\x58\x0d\x0a\xc9\x46\x00\x0f\x2f\xc1"

local CAVE1_OFF, CAVE3_OFF, CAVE4_OFF, CAVE5_OFF, CAVE6_OFF, CAVE7_OFF = 0x200, 0x300, 0x500, 0x680, 0x800, 0x900
local D_H6DATA, D_H6_CALLS, D_H6_BOOST = 0x780, 0x7A0, 0x7A4
local CAVE6 = "\x83\x3d\x39\xf8\xff\xff\x00\x0f\x84\xab\x00\x00\x00\xff\x05\x8d\xff\xff\xff\x50\x51\x52\x4d\x85\xff\x0f\x84\x69\x00\x00\x00\x49\x8b\x07\x48\x85\xc0\x0f\x84\x5d\x00\x00\x00\x8b\x00\x83\xf8\x15\x0f\x87\x52\x00\x00\x00\x48\x8b\x0d\x63\xf9\xff\xff\x48\x8b\x09\x48\x85\xc9\x0f\x84\x3f\x00\x00\x00\x6b\xc0\x28\x48\x8b\x8c\x01\xf8\x25\x00\x00\x48\x85\xc9\x0f\x84\x2b\x00\x00\x00\x48\x83\xc1\x70\x0f\xb6\x51\x19\x0f\xb6\x41\x29\x01\xd0\xd1\xe8\x83\xfa\x52\x0f\x83\x1f\x00\x00\x00\x83\xf8\x50\x0f\x83\x16\x00\x00\x00\x83\xfa\x41\x0f\x82\x1a\x00\x00\x00\xf3\x0f\x10\x0d\xf8\xfe\xff\xff\xe9\x15\x00\x00\x00\xf3\x0f\x10\x0d\xe7\xfe\xff\xff\xe9\x08\x00\x00\x00\xf3\x0f\x10\x0d\xe2\xfe\xff\xff\xff\x05\xf4\xfe\xff\xff\x5a\x59\x58\xe9\x08\x00\x00\x00\xf3\x0f\x10\x0d\xc0\xfe\xff\xff\x0f\x2f\xc8\x0f\x87\x06\x00\x00\x00\xff\x25\xd9\xfe\xff\xff\xff\x25\xdb\xfe\xff\xff"
local CAVE7 = "\xf3\x0f\x5e\x0d\x88\xfe\xff\xff\x83\x3d\x31\xf7\xff\xff\x00\x0f\x84\x0d\x00\x00\x00\xf3\x0f\x58\x0d\x7b\xfe\xff\xff\xe9\x08\x00\x00\x00\xf3\x0f\x58\x0d\x6a\xfe\xff\xff\x0f\x2f\xc1\xff\x25\x85\xfe\xff\xff"
local CAVE1 = "\x9c\xff\x05\x3d\xfe\xff\xff\x52\x41\x52\x48\x85\xc0\x74\x33\x48\x8b\x15\x42\xfe\xff\xff\x48\x39\xd0\x74\x27\x48\x89\x05\x36\xfe\xff\xff\x8b\x15\x38\xfe\xff\xff\x83\xe2\x1f\x4c\x8d\x15\x4e\xfe\xff\xff\x49\x89\x04\xd2\xff\x05\x24\xfe\xff\xff\xff\x05\x22\xfe\xff\xff\x41\x5a\x5a\x83\x3d\xf4\xfd\xff\xff\x00\x75\x0b\xf3\x44\x0f\x10\x05\xf5\xfd\xff\xff\xeb\x09\xeb\x17\x90\x90\x90\x90\x90\x90\x90\x9d\x0f\xb6\x40\x31\xf3\x0f\x10\x41\x44\xff\x25\xde\xfd\xff\xff\xe9\x95\x09\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00"
local CAVE3 = "\x9c\x50\x51\x52\xf3\x44\x0f\x10\x05\x73\xfe\xff\xff\x83\x3d\x2c\xfd\xff\xff\x00\x0f\x84\x2c\x01\x00\x00\x41\x83\xfe\x15\x0f\x87\x22\x01\x00\x00\x48\x8b\x0d\x75\xfe\xff\xff\x48\x8b\x09\x48\x85\xc9\x0f\x84\x0f\x01\x00\x00\x41\x6b\xc6\x28\x48\x8b\x8c\x01\xf8\x25\x00\x00\x48\x85\xc9\x0f\x84\xfa\x00\x00\x00\x48\x83\xc1\x70\x44\x89\x35\x51\xfe\xff\xff\x0f\xb6\x51\x19\x0f\xb6\x41\x29\x01\xd0\xd1\xe8\x83\xf8\x55\x73\x1b\x83\xf8\x50\x73\x0b\x83\xfa\x50\x73\x06\x80\x79\x1a\x58\x72\x1a\xf3\x44\x0f\x10\x05\x03\xfe\xff\xff\xeb\x09\xf3\x44\x0f\x10\x05\xfc\xfd\xff\xff\xff\x05\xd6\xfc\xff\xff\xf3\x44\x0f\x11\x05\x11\xfe\xff\xff\x44\x39\x35\x12\xfe\xff\xff\x0f\x85\x9e\x00\x00\x00\x48\x8b\x0d\xf1\xfd\xff\xff\x48\x8b\x09\x48\x85\xc9\x0f\x84\x8b\x00\x00\x00\x48\x83\xb9\x70\x02\x00\x00\x00\x74\x09\x48\x8b\x89\x70\x02\x00\x00\xeb\x33\x48\x3b\x0d\x2b\x09\x00\x00\x75\x6f\x80\xb9\x60\x02\x00\x00\x01\x75\x66\x48\x8b\x89\x68\x02\x00\x00\x48\x81\xf9\x00\x00\x01\x00\x72\x56\x48\x3b\x0d\x11\x09\x00\x00\x75\x4d\x48\x8b\x49\x10\x48\x83\xc1\x08\x48\x3b\x0d\xb0\xfd\xff\xff\x75\x3c\x83\xb9\x6c\x11\x00\x00\x01\x75\x33\x8b\x81\x98\x11\x00\x00\x2b\x05\xa1\xfd\xff\xff\x83\xf8\x02\x77\x22\x44\x39\x35\x89\xfd\xff\xff\x75\x19\x48\x8b\x44\x24\x10\x44\x0f\x2f\x80\x3c\x0b\x00\x00\x76\x0a\xff\x05\x82\xfd\xff\xff\x45\x0f\x57\xc0\x5a\x59\x58\x9d\x44\x0f\x2f\x80\x3c\x0b\x00\x00\xf3\x44\x0f\x10\x05\x25\xfd\xff\xff\xff\x25\x0f\xfc\xff\xff\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00"
local CAVE4 = "\x9c\x83\x3d\x38\xfb\xff\xff\x00\x0f\x84\xe8\x00\x00\x00\xff\x05\x9c\xfc\xff\xff\x44\x0f\x2f\x25\x7c\xfc\xff\xff\x0f\x82\xd4\x00\x00\x00\x44\x0f\x2f\x25\x72\xfc\xff\xff\x0f\x82\x1c\x00\x00\x00\x44\x0f\x2f\x25\x5c\xfc\xff\xff\x0f\x84\xb8\x00\x00\x00\xf3\x44\x0f\x10\x25\x4d\xfc\xff\xff\xe9\xa4\x00\x00\x00\x50\x51\x52\x41\x83\xfe\x15\x0f\x87\x6f\x00\x00\x00\x48\x8b\x0d\x40\xfc\xff\xff\x48\x8b\x09\x48\x85\xc9\x0f\x84\x5c\x00\x00\x00\x41\x6b\xc6\x28\x48\x8b\x8c\x01\xf8\x25\x00\x00\x48\x85\xc9\x0f\x84\x47\x00\x00\x00\x48\x83\xc1\x70\x0f\xb6\x51\x19\x0f\xb6\x41\x29\x01\xd0\xd1\xe8\x83\xf8\x52\x0f\x83\x4a\x00\x00\x00\x83\xfa\x54\x0f\x83\x41\x00\x00\x00\x83\xfa\x4f\x0f\x82\x0a\x00\x00\x00\x80\x79\x1a\x58\x0f\x83\x2e\x00\x00\x00\x83\xfa\x4e\x0f\x83\x17\x00\x00\x00\x83\xf8\x4b\x0f\x83\x0e\x00\x00\x00\xf3\x44\x0f\x10\x25\x07\xfc\xff\xff\xe9\x17\x00\x00\x00\xf3\x44\x0f\x10\x25\xf5\xfb\xff\xff\xe9\x09\x00\x00\x00\xf3\x44\x0f\x10\x25\xe3\xfb\xff\xff\x5a\x59\x58\xff\x05\x76\xfa\xff\xff\x9d\x41\x0f\x28\xdc\x41\x0f\x28\xd3\x48\x8b\xd6\x48\x8b\xcf\xff\x25\x6d\xfa\xff\xff"
local CAVE5 = "\xff\x15\x72\xfb\xff\xff\x83\x3d\xb3\xf9\xff\xff\x00\x0f\x84\x69\x00\x00\x00\xff\x05\x4f\xfb\xff\xff\x50\x51\x52\x41\x83\xfe\x15\x0f\x87\x53\x00\x00\x00\x48\x8b\x0d\xf3\xfa\xff\xff\x48\x8b\x09\x48\x85\xc9\x0f\x84\x40\x00\x00\x00\x41\x6b\xc6\x28\x48\x8b\x8c\x01\xf8\x25\x00\x00\x48\x85\xc9\x0f\x84\x2b\x00\x00\x00\x48\x83\xc1\x70\x0f\xb6\x51\x19\x0f\xb6\x41\x29\x01\xd0\xd1\xe8\x83\xfa\x52\x0f\x83\x30\x00\x00\x00\x83\xf8\x50\x0f\x83\x27\x00\x00\x00\x83\xfa\x41\x0f\x82\x0f\x00\x00\x00\x5a\x59\x58\x0f\x2f\x05\xdd\xfa\xff\xff\xe9\x1f\x00\x00\x00\x5a\x59\x58\x0f\x2f\x05\xd2\xfa\xff\xff\xe9\x10\x00\x00\x00\x5a\x59\x58\xff\x05\xcc\xfa\xff\xff\x0f\x2f\x05\xb5\xfa\xff\xff\x0f\x96\xc0\xff\x25\xc0\xfa\xff\xff"

local D_ENABLED, D_HITS, D_R9_HITS, D_DRIB_HITS = 0x40, 0x44, 0x68, 0x6C
local D_FLOATS, D_ARCH = 0x180, 0x1D0
local D_FEINT_CALLS, D_FEINT_BOOST = 0x1E8, 0x1EC
-- H8 observes the B54/B3C/B44 gate. CarryLab owns the dispatch site.
local diag={}
diag.g = "\x49\x8b\x4f\x28\xf3\x0f\x10\x81\x54\x0b\x00\x00\x0f\x2f\x81\x3c\x0b\x00\x00\x76\x0d\x83\xb9\x44\x0b\x00\x00\x00\x0f\x84\x08\xff\xff\xff"
diag.c8 = "\xf0\xff\x05\x79\xff\xff\xff\x49\x8b\x4f\x28\xf3\x0f\x10\x81\x54\x0b\x00\x00\x0f\x2f\x81\x3c\x0b\x00\x00\x76\x09\x83\xb9\x44\x0b\x00\x00\x00\x74\x06\xff\x25\x75\xff\xff\xff\x9c\xf0\xff\x05\x51\xff\xff\xff\x9d\xff\x25\x6e\xff\xff\xff"
local PAGE_SIZE = 4096

local base = 0x140000000
local page_addr = nil
local h1_addr, h2_addr, h3_addr, h4_addr, h5_addr, h6_addr, h7_addr = nil, nil, nil, nil, nil, nil, nil
local enabled, active = true, false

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

local sites
function M.key_down(ctx,k)
    if not active or k~=0x4F then return end
    local old,new=enabled and 3 or 2,enabled and 2 or 3
    for _,v in ipairs(sites) do
        if memory.read(v[1],#v[old])~=v[old] then log("[CpuShootAI] toggle refused, site changed") return true end
    end
    for i,v in ipairs(sites) do
        memory.write(v[1],v[new])
        if memory.read(v[1],#v[new])~=v[new] then
            for j=i,1,-1 do local u=sites[j] memory.write(u[1],u[old]) end
            log("[CpuShootAI] toggle rolled back") return true
        end
    end
    enabled=not enabled
    memory.write(page_addr+0x1b4,memory.pack("i32",-1))
    memory.write(page_addr+D_ENABLED,memory.pack("u32",enabled and 1 or 0))
    log("[CpuShootAI] "..(enabled and "ON" or "OFF (stock)"))
    return true
end
-- Use a finite segment toward goal. Ignore the GK, players behind the ball and user input.
-- FreeHeart supplies normalized live ratings. Standalone callers retain the original gates.
local function skill103(p,k)
    return p and p.skill103 and p.skill103[k] or 0
end
local function blocked(f)
    if not enabled or f.pstate~=1 or not f.side or f.skip[f.id] or f.skip[f.side==0 and "home" or "away"] then return end
    local gx=(f.side==0 and f.sign or -f.sign)*52.5-f.x
    local gz=-f.z
    local d2=gx*gx+gz*gz
    if d2<13*13 or d2>20*20 or f.y>1.2 or f.id%11==0 then return end
    local central=math.abs(f.z)<8.5
    local first=(1-f.side)*11
    local shooter=f.pos[f.id]
    local rvis116={[0]=0.90,[1]=0.95,[2]=1.00,[3]=1.00,[4]=1.05,[5]=1.15,[6]=1.15,[7]=1.15,[8]=1.32,[9]=1.20,[10]=1.20,[11]=1.30,[12]=1.25}
    local sh_rm=rvis116[shooter and shooter.r or -1] or 1.15
    local sh_sk=0.40*skill103(shooter,"angle")+0.35*skill103(shooter,"shot110")+0.25*skill103(shooter,"pass")
    local h_t=math.max(12,math.min(38,(16+10*sh_sk)*sh_rm))
    local vels=f.vel116
    local crowded=0
    local function lane_hit(px,pz,rad2_far,rad2_mid)
        local dx,dz=px-f.x,pz-f.z
        local ahead=dx*gx+dz*gz
        local cross=dx*gz-dz*gx
        if ahead>0 and ahead*ahead<=9*d2 and cross*cross<=rad2_far*d2 and d2>=256 then return 2 end
        if central and ahead>0 and ahead*ahead<36*d2 then
            if cross*cross<rad2_mid*d2 then return 2 end
            if cross*cross<9*d2 then return 1 end
        end
        return 0
    end
    for j=first+1,first+10 do
        local p=f.pos[j]
        local hit=lane_hit(p.x,p.z,0.64,1.1)
        local v=vels and vels[j]
        if hit<2 and v then
            local h1=lane_hit(p.x+v.x*h_t*0.55,p.z+v.z*h_t*0.55,0.60,1.05)
            local h2=lane_hit(p.x+v.x*h_t,p.z+v.z*h_t,0.56,1.00)
            if h1>hit then hit=h1 end
            if h2>hit then hit=h2 end
        end
        if hit==2 then return f.id end
        if hit==1 then crowded=crowded+1 end
    end
    if not central or (crowded<1 and d2<16*16) then return end
    -- Only defer a marginal central chance if a free, more advanced receiver has a clear lane.
    local dir=gx>0 and 1 or -1
    for k=f.side*11+1,f.side*11+10 do
        local q=f.pos[k]
        local dx,dz=q.x-f.x,q.z-f.z
        local len=dx*dx+dz*dz
        local player=f.pos[f.id]
        local margin=1.5+0.52*(skill103(player,"finish")-skill103(q,"finish"))-0.32*skill103(player,"pass")
        if k~=f.id and dx*dir>math.max(1.0,margin) and len>=16 and len<=324 and math.abs(q.z)<17
            and (gx-dx)^2+q.z^2<d2 and math.abs(dz)>3 then
            local ok=true
            local ahead=0
            for j=first,first+10 do
                local p=f.pos[j]
                if (p.x-q.x)*dir>=0 then ahead=ahead+1 end
                local x,z=p.x-f.x,p.z-f.z
                local dot=x*dx+z*dz
                if (p.x-q.x)^2+(p.z-q.z)^2<9 or (dot>0 and dot<len and (x*dz-z*dx)^2<1.44*len) then ok=false break end
            end
            if ok and ahead>=2 then return f.id end
        end
    end
end
local function angleChance(f)
    if not enabled or f.pstate~=1 or not f.side or f.id%11==0 or f.y>1.2 or f.skip[f.id]
        or f.skip[f.side==0 and "home" or "away"] then return end
    local sign=f.side==0 and f.sign or -f.sign
    local gx,gz=52.5-f.x*sign,-f.z
    local d2=gx*gx+gz*gz
    -- Scale the extra angle allowance only. Never extend the native hook's tested range.
    local player=f.pos[f.id]
    local angle=skill103(player,"angle")
    local h=player.skill103
    local reach=23.5+math.min(0,3.6*angle)
    if h and h.shot110 then
        -- Foot accuracy represents versatility across angles. The striking
        -- foot is not known during selection.
        reach=math.min(23.5,22.1+2.2*angle+1.2*h.shot110+0.55*h.weak110-0.85*(f.load110 or 0))
    end
    if d2<8*8 or d2>reach^2 or math.abs(gz)<8.5 or gx<4.8 or math.abs(gz)>gx*2.05 then return end
    -- Either post may present an open shooting lane, even if the middle is covered.
    local radius=0.95-0.10*skill103(player,"shot110")+0.09*(f.load110 or 0)
    local rvis116={[0]=0.90,[1]=0.95,[2]=1.00,[3]=1.00,[4]=1.05,[5]=1.15,[6]=1.15,[7]=1.15,[8]=1.32,[9]=1.20,[10]=1.20,[11]=1.30,[12]=1.25}
    local sh_rm=rvis116[player and player.r or -1] or 1.15
    local h_t=math.max(12,math.min(36,(16+9*skill103(player,"angle"))*sh_rm))
    local vels=f.vel116
    local function openLane(offset)
        local z=gz+offset
        local len=gx*gx+z*z
        for j=(1-f.side)*11+1,(1-f.side)*11+10 do
            local p=f.pos[j]
            local v=vels and vels[j]
            for k=0,(v and 2 or 0) do
                local t_p=k==0 and 0 or (k==1 and h_t*0.55 or h_t)
                local px=v and (p.x+v.x*t_p) or p.x
                local pz=v and (p.z+v.z*t_p) or p.z
                local dx,dz=(px-f.x)*sign,pz-f.z
                local dot=dx*gx+dz*z
                local r_eff=k==0 and radius or (radius*0.92)
                if dx*dx+dz*dz<1.6^2 or (dot>0 and dot<len and (dx*z-dz*gx)^2<r_eff^2*len) then return false end
            end
        end
        return true
    end
    if not (openLane(0) or openLane(2.85) or openLane(-2.85)) then return end
    return f.id
end
local lastBlock,control92
local noTarget120=memory.pack("i32",-1)
local central120,wide120=memory.pack("f",144.0),memory.pack("f",0)
local function lane(f)
    local cpu=enabled and f.pstate==1 and f.side and f.id and f.id>=0 and f.id<22 and f.id%11~=0
        and not f.skip[f.id] and not f.skip[f.side==0 and "home" or "away"]
    if not cpu then control92=nil
    elseif not control92 or control92.id~=f.id or control92.mi~=f.mi or f.t<control92.t or f.t-control92.t>6 then
        control92={id=f.id,mi=f.mi,t=f.t,start=f.t}
    else control92.t=f.t end
    local angle=angleChance(f)
    local pid=not angle and blocked(f)
    -- Settle marginal central receptions for 5 to 13 ticks, depending on control and finishing.
    local settle=cpu and math.floor(9.5-4*skill103(f.pos[f.id],"settle")) or 9
    if cpu and f.pos[f.id].skill103 then
        settle=math.min(14,math.max(4,math.floor(settle+0.5+2*(f.load110 or 0)-1.5*skill103(f.pos[f.id],"shot110"))))
    end
    if cpu and not pid and not angle and f.t-control92.start<settle and f.y<0.65 and math.abs(f.z)<8.5 then
        local role=f.pos[f.id].r
        local gx=52.5-f.x*(f.side==0 and f.sign or -f.sign)
        local d2=gx*gx+f.z*f.z
        if (role==11 or role==12) and d2>14^2 and d2<=19^2 and gx>0 then
            local free=true
            for j=(1-f.side)*11,(1-f.side)*11+10 do
                local p=f.pos[j]
                if (p.x-f.x)^2+(p.z-f.z)^2<3.6^2 then free=false break end
            end
            if free then pid=f.id end
        end
    end
    if cpu and (pid or angle) and f.pos[f.id].skill103 then f.shot110=true end
    if pid or angle or lastBlock then
        memory.write(page_addr+0xc00,noTarget120)
        memory.write(page_addr+0x1b4,noTarget120)
        if pid or angle then
            memory.write(page_addr+0xd00,memory.pack("u64",f.m or 0)..memory.pack("u64",f.miLink or 0))
            memory.write(page_addr+0x1cc,math.abs(f.z)<8.5 and central120 or wide120)
            memory.write(page_addr+0x1b8,memory.pack("u64",f.mi)..memory.pack("u32",f.t))
            local target=memory.pack("i32",pid or angle)
            if pid then memory.write(page_addr+0x1b4,target) end
            memory.write(page_addr+0xc00,target)
        end
    end
    lastBlock=pid or angle
end

function M.overlay_on(ctx)
    if not active or not page_addr then return "CpuShootAI [OFF]" end
    return string.format("CpuShootAI %s | O:%s | h:%d r9:%d dr:%d ft:%d/%d sp:%d/%d",
        M.version, enabled and "ON" or "STOCK",
        u32_at(page_addr + D_HITS), u32_at(page_addr + D_R9_HITS), u32_at(page_addr + D_DRIB_HITS),
        u32_at(page_addr + D_FEINT_BOOST), u32_at(page_addr + D_FEINT_CALLS),
        u32_at(page_addr + D_H6_BOOST), u32_at(page_addr + D_H6_CALLS))
end

local function make_jmp(dst, orig_len)
    return "\xff\x25\x00\x00\x00\x00" .. memory.pack("u64", dst) .. string.rep("\x90", orig_len - 14)
end

function M.init(ctx)
    if not ffi and require then
        local ok, lib = safe_pcall(require, "ffi")
        if ok and lib then ffi = lib end
    end
    if not ffi or not memory or not memory.read or not memory.write then return end
    safe_pcall(ffi.cdef, "void* VirtualAlloc(void* lpAddress, size_t dwSize, uint32_t flAllocationType, uint32_t flProtect);")
    if memory.base_address then
        local ok, b = safe_pcall(memory.base_address)
        local n = ok and to_num(b) or nil
        if n and n > 0x10000 then base = n end
    end
    h1_addr, h2_addr = base + HOOK1_RVA, base + HOOK2_RVA
    h3_addr, h4_addr, h5_addr = base + HOOK3_RVA, base + HOOK4_RVA, base + HOOK5_RVA
    h6_addr, h7_addr = base + HOOK6_RVA, base + HOOK7_RVA
    local ok1 = (memory.read(h1_addr, #HOOK1_ORIG) == HOOK1_ORIG)
    local ok2 = (memory.read(h2_addr, #HOOK2_ORIG) == HOOK2_ORIG)
    local ok3 = (memory.read(h3_addr, #HOOK3_ORIG) == HOOK3_ORIG)
    local ok4 = (memory.read(h4_addr, #HOOK4_ORIG) == HOOK4_ORIG)
    local ok5 = (memory.read(h5_addr, #HOOK5_ORIG) == HOOK5_ORIG)
    local ok6 = (memory.read(h6_addr, #HOOK6_ORIG) == HOOK6_ORIG)
    local ok7 = (memory.read(h7_addr, #HOOK7_ORIG) == HOOK7_ORIG)
    local h8=base+0x212F52B
    local gateOK=memory.read(h8,#diag.g)==diag.g
    if not (ok1 and ok2 and ok3 and ok4 and ok5 and ok6 and ok7) then
        log(string.format("[CpuShootAI] inactive: sig h1=%s h2=%s h3=%s h4=%s h5=%s h6=%s h7=%s",
            tostring(ok1), tostring(ok2), tostring(ok3), tostring(ok4), tostring(ok5), tostring(ok6), tostring(ok7)))
        return
    end
    local p = to_num(ffi.C.VirtualAlloc(nil, PAGE_SIZE, 0x3000, 0x40))
    if not p or p < 0x10000 then return end

    local hdr = memory.pack("u32", 1) .. memory.pack("u32", 0)       -- 0x40 ENABLED, 0x44 HITS
        .. memory.pack("f", 361.0) .. memory.pack("f", 400.0)        -- 0x48 DIST_ON (19m), 0x4C DIST_STOCK (20m)
        .. memory.pack("u64", base + RET1_RVA)                       -- 0x50 RET1
        .. memory.pack("u64", 0)                                     -- 0x58 LAST_STATS
        .. memory.pack("u32", 0) .. memory.pack("u32", 0)            -- 0x60 RING_IDX, 0x64 RING_CNT
        .. memory.pack("u32", 0) .. memory.pack("u32", 0)            -- 0x68 R9_HITS, 0x6C DRIB_HITS
        .. memory.pack("u64", base + RET3_RVA)                       -- 0x70 RET3
        .. memory.pack("u64", base + RET4_RVA)                       -- 0x78 RET4
    local floats = memory.pack("f", 20.0) .. memory.pack("f", 13.0) .. memory.pack("f", 8.0)   -- 0x180..0x188 R9
        .. memory.pack("f", 0.10) .. memory.pack("f", 0.55) .. memory.pack("f", 1.00)          -- 0x18C..0x194 DRIB
        .. memory.pack("f", 0.15) .. memory.pack("f", 0.45)                                    -- 0x198..0x19C THR

    floats=floats..memory.pack("u64",base+0x36f3dc8)..memory.pack("i32",-1)..memory.pack("f",0)..memory.pack("u32",0)..memory.pack("i32",-1)
    -- Match, stamp, H3 counter, H1 counter and poor-lane squared range.
    floats=floats..string.rep("\0",20)..memory.pack("f",144.0)
    local arch = memory.pack("f", 0.98) .. memory.pack("f", 0.85) .. memory.pack("f", 0.58) -- 0x1D0..0x1D8 Drib carry tiers (counter sprint tuned)
        .. memory.pack("f", 15.0) .. memory.pack("f", 10.0) .. memory.pack("f", 6.5)        -- 0x1DC..0x1E4 Feint dist tiers
        .. memory.pack("u32", 0) .. memory.pack("u32", 0)                                   -- 0x1E8..0x1EC Feint calls/boost
        .. memory.pack("u64", base + RET5_RVA) .. memory.pack("u64", base + 0xA4DCC0)       -- 0x1F0..0x1F8 RET5, nearest_fn
    local h6data = memory.pack("f", 12.0) .. memory.pack("f", 1.0) .. memory.pack("f", 2.2) .. memory.pack("f", 3.8) -- 0x780..0x78C
        .. memory.pack("f", 100.0) .. memory.pack("f", 40.0) .. memory.pack("f", 72.0) .. memory.pack("u32", 0)           -- 0x790..0x79C
        .. memory.pack("u32", 0) .. memory.pack("u32", 0)                                                                  -- 0x7A0..0x7A4
        .. memory.pack("u64", base + RET6_RVA) .. memory.pack("u64", base + DROP6_RVA)                                     -- 0x7A8..0x7B0
        .. memory.pack("u64", base + RET7_RVA)                                                                             -- 0x7B8
    memory.write(p + D_ENABLED, hdr)
    memory.write(p + D_FLOATS, floats)
    memory.write(p + D_ARCH, arch)
    memory.write(p + D_H6DATA, h6data)
    local angle90="\xff\xff\xff\xff\x00\x00\x00\x00\x00\x10\x0a\x44\xf3\x44\x0f\x10\x05\x33\xf4\xff\xff\x44\x3b\x35\xe4\xff\xff\xff\x0f\x85\x40\xf6\xff\xff\x52\x48\x8b\x15\x76\xf5\xff\xff\x48\x8b\x12\x48\x85\xd2\x0f\x84\xad\x00\x00\x00\x48\x83\xba\x70\x02\x00\x00\x00\x74\x09\x48\x8b\x92\x70\x02\x00\x00\xeb\x3b\x48\x3b\x15\xb0\x00\x00\x00\x0f\x85\x8d\x00\x00\x00\x80\xba\x60\x02\x00\x00\x01\x0f\x85\x80\x00\x00\x00\x48\x8b\x92\x68\x02\x00\x00\x48\x81\xfa\x00\x00\x01\x00\x72\x70\x48\x3b\x15\x8e\x00\x00\x00\x75\x67\x48\x8b\x52\x10\x48\x83\xc2\x08\x48\x3b\x15\x2d\xf5\xff\xff\x75\x56\x83\xba\x6c\x11\x00\x00\x01\x75\x4d\x8b\x92\x98\x11\x00\x00\x2b\x15\x1e\xf5\xff\xff\x83\xfa\x02\x77\x3c\x44\x3b\x35\x52\xff\xff\xff\x75\x33\x44\x3b\x35\xfd\xf4\xff\xff\x74\x12\xf3\x44\x0f\x10\x05\x46\xff\xff\xff\xf0\xff\x05\x3b\xff\xff\xff\xeb\x18\x83\x3d\xfa\xf4\xff\xff\x00\x74\x0f\xf3\x44\x0f\x10\x05\xef\xf4\xff\xff\xff\x05\xe5\xf4\xff\xff\x5a\xe9\x79\xf5\xff\xff\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00"
    memory.write(p+0xc00,angle90)
    if memory.read(p+0xc00,#angle90)~=angle90 then return end
    memory.write(p + CAVE1_OFF, CAVE1)
    memory.write(p + CAVE3_OFF, CAVE3)
    memory.write(p + CAVE4_OFF, CAVE4)
    memory.write(p + CAVE5_OFF, CAVE5)
    memory.write(p + CAVE6_OFF, CAVE6)
    memory.write(p + CAVE7_OFF, CAVE7)
    if memory.read(p + D_ENABLED, #hdr) ~= hdr or memory.read(p + D_FLOATS, #floats) ~= floats
        or memory.read(p + D_ARCH, #arch) ~= arch or memory.read(p + D_H6DATA, #h6data) ~= h6data
        or memory.read(p + CAVE1_OFF, #CAVE1) ~= CAVE1 or memory.read(p + CAVE3_OFF, #CAVE3) ~= CAVE3
        or memory.read(p + CAVE4_OFF, #CAVE4) ~= CAVE4 or memory.read(p + CAVE5_OFF, #CAVE5) ~= CAVE5
        or memory.read(p + CAVE6_OFF, #CAVE6) ~= CAVE6 or memory.read(p + CAVE7_OFF, #CAVE7) ~= CAVE7 then
        log("[CpuShootAI] cave verify failed"); return
    end

    local exits=""
    for _,rva in ipairs({0x212F54D,0x212F455}) do
        exits=exits..memory.pack("u64",base+rva)
    end
    for _,block in ipairs({{0x980,string.rep("\0",28)},{0x9A0,exits},{0xA00,diag.c8}}) do
        memory.write(p+block[1],block[2])
        if memory.read(p+block[1],#block[2])~=block[2] then
            log("[CpuShootAI] gate85 verify failed") gateOK=false
        end
    end
    local j8=make_jmp(p+0xA00,#diag.g)
    local j1 = make_jmp(p + CAVE1_OFF, #HOOK1_ORIG)
    local j3 = make_jmp(p + CAVE3_OFF, #HOOK3_ORIG)
    local j4 = make_jmp(p + CAVE4_OFF, #HOOK4_ORIG)
    local j5 = make_jmp(p + CAVE5_OFF, #HOOK5_ORIG)
    local j6 = make_jmp(p + CAVE6_OFF, #HOOK6_ORIG)
    local j7 = make_jmp(p + CAVE7_OFF, #HOOK7_ORIG)

    local function rollback()
        memory.write(h1_addr, HOOK1_ORIG)
        memory.write(h2_addr, HOOK2_ORIG)
        memory.write(h3_addr, HOOK3_ORIG)
        memory.write(h4_addr, HOOK4_ORIG)
        memory.write(h5_addr, HOOK5_ORIG)
        memory.write(h6_addr, HOOK6_ORIG)
        memory.write(h7_addr, HOOK7_ORIG)
    end
    memory.write(h1_addr, j1)
    if memory.read(h1_addr, #j1) ~= j1 then rollback(); return end
    memory.write(h2_addr, HOOK2_NOP)
    if memory.read(h2_addr, #HOOK2_NOP) ~= HOOK2_NOP then rollback(); return end
    memory.write(h3_addr, j3)
    if memory.read(h3_addr, #j3) ~= j3 then rollback(); return end
    memory.write(h4_addr, j4)
    if memory.read(h4_addr, #j4) ~= j4 then rollback(); return end
    memory.write(h5_addr, j5)
    if memory.read(h5_addr, #j5) ~= j5 then rollback(); return end
    memory.write(h6_addr, j6)
    if memory.read(h6_addr, #j6) ~= j6 then rollback(); return end
    memory.write(h7_addr, j7)
    if memory.read(h7_addr, #j7) ~= j7 then rollback(); return end

    page_addr, active = p, true
    sites={{h1_addr,HOOK1_ORIG,j1},{h2_addr,HOOK2_ORIG,HOOK2_NOP},{h3_addr,HOOK3_ORIG,j3},{h4_addr,HOOK4_ORIG,j4},{h5_addr,HOOK5_ORIG,j5},{h6_addr,HOOK6_ORIG,j6},{h7_addr,HOOK7_ORIG,j7}}
    ctx.fox_cpu_gate85=nil
    if gateOK and memory.read(h8,#diag.g)==diag.g then
        memory.write(h8,j8)
        if memory.read(h8,#j8)==j8 then
            sites[#sites+1]={h8,diag.g,j8}
            ctx.fox_cpu_gate85=p+0x980
        else
            memory.write(h8,diag.g)
            if memory.read(h8,#diag.g)~=diag.g then
                log("[CpuShootAI] H8 restore failed") rollback() active=false return
            end
        end
    end
    log("[CpuShootAI] H8 gate "..(ctx.fox_cpu_gate85 and "active" or "skipped").." | modes via CarryLab")
    ctx.fox_shot_lane=lane
    ctx.fox_range89=p+0x1c8
    ctx.fox_angle90=p+0xc04
    ctx.fox_cpu_version=M.version
    ctx.fox_cpu_shoot_addr = p
    _G.FoxCpuShootAIAddr = p
    ctx.register("key_down", M.key_down)
    ctx.register("overlay_on", M.overlay_on)
    log(string.format("[CpuShootAI] v%s ACTIVE h1=0x%x h2=0x%x(WIDE) h3=0x%x h4=0x%x(ARCH) h5=0x%x(FEINT) h6=0x%x(SPRINT) h7=0x%x(TURN) | [O] ON/OFF",
        M.version, h1_addr, h2_addr, h3_addr, h4_addr, h5_addr, h6_addr, h7_addr))
end

return M
