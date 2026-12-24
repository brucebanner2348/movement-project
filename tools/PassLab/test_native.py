from pathlib import Path
from keystone import Ks,KS_ARCH_X86,KS_MODE_64
import re,struct
here=Path(__file__).resolve().parent
lua=(here.parents[1]/'SiderAddons/modules/FL27_PassLab.lua').read_text()
def decode(s):return bytes.fromhex(s.replace('\\x',''))
code=bytes(Ks(KS_ARCH_X86,KS_MODE_64).asm((here/'pass.asm').read_text())[0])
assert code==decode(re.search('local code="([^"]+)"',lua)[1])
sites={}
offsets=[]
for a,b,n in re.findall(r'\{0x([0-9a-f]+),"([^"]+)",(\d+)\}',lua):
    sites[int(a,16)]=decode(b)
    offsets.append(int(n))
assert tuple(offsets)==struct.unpack_from('<3Q',code,24)
def get(addr,size):
    data=bytearray(size)
    for a,b in sites.items():
        if addr<=a<addr+size:data[a-addr:a-addr+len(b)]=b
    if addr==0x2592000:struct.pack_into('<f',data,0x228,.25)
    return bytes(data)
from unicorn import Uc,UC_ARCH_X86,UC_MODE_64
from unicorn.x86_const import *
import math
B=0x140000000; C=0x45450000; S=0x101000; T=0x104000; MI=0x106000; V=0x109000
def boot(patch):
    u=Uc(UC_ARCH_X86,UC_MODE_64)
    u.mem_map(0x100000,0x10000);u.mem_map(C,4096);u.mem_write(C,code)
    for addr in (0x81a000,0x6dc000,0x2592000):
        u.mem_map(B+addr,4096);u.mem_write(B+addr,get(addr,4096))
    if patch:
        for (a,b),off in zip(sites.items(),offsets):
            u.mem_write(B+a,b'\xff\x25'+bytes(4)+struct.pack('<Q',C+off)+b'\x90'*(len(b)-14))
    return u
old,new=boot(False),boot(True)
def word(v):return struct.unpack('<I',struct.pack('<f',v))[0]
def num(v):return struct.unpack('<f',struct.pack('<I',v&0xffffffff))[0]
def put(u,a,fmt,v):u.mem_write(a,struct.pack('<'+fmt,v))
regs=[UC_X86_REG_RSP,UC_X86_REG_RBP,UC_X86_REG_RSI,UC_X86_REG_R11,UC_X86_REG_RDI,UC_X86_REG_RAX,UC_X86_REG_RBX,UC_X86_REG_EFLAGS]+[UC_X86_REG_XMM0+i for i in range(16)]
sigs=list(sites)
count=0
def case(site,mode,auto=False,manual=False,player=7,play=1,bad=False,assist=2,d=0,w=.6,v=5,ret=0x81ae52,idx=5,no_mi=False):
    global count
    count+=1
    results=[]
    for u in (old,new):
        def reg(k,v):u.reg_write(k,v)
        def x(i,z):reg(UC_X86_REG_XMM0+i,word(z)|(0x123456+i)<<72)
        for i in range(16):x(i,i+.75)
        reg(UC_X86_REG_R11,0x123456789);reg(UC_X86_REG_RDI,123)
        reg(UC_X86_REG_RSI,V);reg(UC_X86_REG_RSP,S);reg(UC_X86_REG_RBP,S+256)
        reg(UC_X86_REG_RBX,idx);reg(UC_X86_REG_RAX,abs(idx-5))
        put(u,S+0x50,'B',manual);put(u,S+0x68,'B',auto)
        put(u,S+0xe0,'Q',MI if not no_mi else 0)
        put(u,MI+0x116c,'I',play);put(u,V+8,'I',player)
        put(u,C,'I',mode);u.mem_write(C+4,bytes(20))
        x(11,1);x(4,w)
        if site==1:
            put(u,S+0x80,'I',assist);put(u,S+0xa0,'f',.7);put(u,S+0x8c,'f',20+d)
            x(0,20)
        if site==2:
            reg(UC_X86_REG_RSP,S-0x130);reg(UC_X86_REG_RBP,player)
            put(u,S-8,'Q',B+ret);put(u,S-0x20,'Q',S+0x100+bad)
            u.mem_write(S-0x70,bytes(range(16)))
            x(1,v);x(8,v-1);x(2,.9);x(12,30)
        reg(UC_X86_REG_EFLAGS,0x247)
        addr=sigs[site];end=B+addr+len(sites[addr])
        u.emu_start(B+addr,end,count=180)
        assert u.reg_read(UC_X86_REG_RIP)==end
        results.append({r:u.reg_read(r) for r in regs})
    a,b=results
    eligible=not (manual or no_mi or player>21 or play!=1)
    changed=set()
    counts=[0]*5
    def expect(i,val):
        k=UC_X86_REG_XMM0+i
        assert math.isclose(num(b[k]),val,abs_tol=2e-5),(site,i,num(b[k]),val,mode,auto,d)
        assert a[k]>>32==b[k]>>32
        changed.add(k)
    if eligible and site==0 and mode&1:
        expect(1,w*w*.18)
        if idx==5:counts[0 if auto else 1]=1
    if eligible and site==1 and mode&2 and not auto and assist==2 and 0<20+d<=110:
        t=min(1,max(0,(abs(d)-5)/13))
        frac=.12+((.8 if d>=0 else .3)-.12)*t*t*(3-2*t)
        expect(14,20+d*frac);expect(0,20*(1-frac));counts[2]=1
    if eligible and site==2 and mode&2 and ret in (0x81a2a0,0x81ae52) and not bad and 0<v*.9<=110:
        expect(12,30+.9*v-min(1.5,v*.9*.12));counts[3 if auto else 4]=1
    for k in regs:
        if k not in changed:assert a[k]==b[k],(site,k,a[k],b[k],mode)
    assert list(struct.unpack('<5I',new.mem_read(C+4,20)))==counts,(site,counts,mode)
for mode in range(4):
 for auto in [False,True]:
    for s in [0,1,2]:
        for args in [dict(play=3),dict(player=255),dict(manual=True),dict(no_mi=True),dict(player=0),dict(player=21)]:
            case(s,mode,auto,**args)
    for idx in range(11):
        for w in [0,.1,.45,.9,1]:case(0,mode,auto,w=w,idx=idx)
    for v in (-3,0,.2,1,4,9,15,35,200):
        for ret in (0x81a2a0,0x81ae52,0x123456):
            case(2,mode,auto,ret=ret,v=v)
        case(2,mode,auto,bad=True,v=v)
    for d in (-21,-20,-19,-13,-12,-11.99,-6,-3,0,3,5,8,11.99,12,12.01,15,18,19,39,91):
        for level in range(4):case(1,mode,auto,d=d,assist=level)
for i in range(-1900,2001):case(1,3,d=i*.01)
print(count,'staged x64 cases passed, flags, registers, branches, bounds and exact stock fallback')
