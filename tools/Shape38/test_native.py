"""Run offline with keystone-engine, unicorn and lupa. No game required."""
import struct,sys
from pathlib import Path
from keystone import Ks,KS_ARCH_X86,KS_MODE_64
from re import search
from unicorn import *
from unicorn.x86_const import *
from lupa.luajit21 import LuaRuntime
F=Path(__file__).resolve().parent
u=Uc(UC_ARCH_X86,UC_MODE_64)
c=0x100000;m=0x110000;p=0x120000;out=p+1024;D=c+512
u.mem_map(c,0x50000)
def setv(a,fmt,*v):u.mem_write(a,struct.pack('<'+fmt,*v))
def get(a,fmt):return struct.unpack('<'+fmt,u.mem_read(a,struct.calcsize('<'+fmt)))
modules=F.parents[1]/'SiderAddons/modules'
asm=(F/'position.asm').read_text(encoding='utf8')
ks=Ks(KS_ARCH_X86,KS_MODE_64)
def assemble(a,b):
    return bytes(ks.asm(asm.replace('COOKIE',hex(a)).replace('RESUME',hex(b)))[0])
length=len(assemble(1024,1024))
code=assemble(518-length,520-length)
assert length==len(code)<512
source=(modules/'FL27_ParallelMark.lua').read_bytes()
embedded=search(rb'local code=("[^"]+")',source)[1]
assert LuaRuntime(encoding=None).execute(b'return '+embedded)==code
u.mem_write(c,code)
setv(D,'QQ',c+4096,c+8192)
u.mem_write(c+4096,b'\xc3')
setv(D+0x1a0,'I',1<<31)
reg={UC_X86_REG_R12:m,UC_X86_REG_RSI:p,UC_X86_REG_RDI:out,UC_X86_REG_RBP:out+2048,UC_X86_REG_RSP:c+0x4f000,UC_X86_REG_R10:12345,UC_X86_REG_XMM0:101,UC_X86_REG_XMM1:610,UC_X86_REG_XMM2:918,UC_X86_REG_XMM3:393,UC_X86_REG_XMM4:912}
n=0
for i in list(range(22))+[22,255,4294967295]:
 for age,phase,seq,bad,lim in [(0,1,4,0,2),(1,1,6,0,-2),(2,1,4,0,-2),(3,1,2,0,2),(0,2,4,0,2),(0,1,1,0,2),(0,1,4,1,2),(0,1,4,0,0),(-1,1,4,0,2)]:
    for k,v in reg.items():u.reg_write(k,v)
    setv(D+16,'IIQ',seq,100,m+bad)
    setv(m+0x116c,'I',phase);setv(m+0x1198,'I',100+age)
    setv(p+4,'I',i)
    if i<22:
        setv(D+32+i*16,'ffff',23,-7,.5,lim);setv(D+512+i*16,'ffff',0,0,0,0)
    setv(out,'fff',5,1,6)
    u.emu_start(c,c+8192,count=200)
    assert u.reg_read(UC_X86_REG_RIP)==c+8192 and u.reg_read(UC_X86_REG_RAX)==out
    assert all(u.reg_read(k)==v for k,v in reg.items())
    active=i<22 and phase==1 and not bad and not seq%2 and 0<=age<=2 and lim
    assert get(out,'fff')==((7,1,4) if active else (5,1,6)),(i,age,get(out,'fff'))
    if i<22 and phase==1 and not bad:assert get(D+512+i*16,'ffII')==(5,6,100+age,100+age if active and lim<0 else 0)
    n+=1
print(n,'native position cases passed including freshness, control flow, bounds and registers')
src=(modules/'FL27_DfLineCap.lua').read_bytes()
L=LuaRuntime(encoding=None)
L.execute(b"memory={};ffi=require('ffi');memory.pack=function(t,v) local k=t=='f' and 'float' or 'uint64_t';return ffi.string(ffi.new(k..'[1]',v),ffi.sizeof(k)) end")
for a,xmm,off,lim in [(b'a',UC_X86_REG_XMM6,0x108,8),(b'b',UC_X86_REG_XMM2,0xe0,10)]:
    func=L.execute(src.rsplit(b'return M',1)[0]+b'return build_cave_'+a)
    b=func(lim,c+8192)
    u.mem_write(c+0x2000+1024*lim,b)
    for val in [-11,-1,0,2,5,8,10,18,32]:
        u.reg_write(xmm,struct.unpack('<I',struct.pack('<f',val))[0])
        setv(reg[UC_X86_REG_RSP]+off,'f',val)
        u.emu_start(c+0x2000+1024*lim,c+8192,count=15)
        assert get(reg[UC_X86_REG_RSP]+off,'f')[0]==min(val,lim)
print('18 FL27 cap cases passed')
