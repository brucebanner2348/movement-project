"""Exercise the exact native gates in a sandbox against the original instruction sequences."""
import sys,struct
from pathlib import Path

from unicorn import *
from unicorn.x86_const import *
import filters
# Requires unicorn and keystone-engine. Test the exact bytes embedded in FHE.
src=(Path(__file__).resolve().parents[2]/'SiderAddons/modules/FreeHeartEngine_Organic.lua').read_text(encoding='utf8')
assert filters.definition() in src
def test(i):
    a,h,ctx,cand,skip,branch,*_=filters.sites[i]
    orig=bytes.fromhex(h); end=a+len(orig)
    B=0x100000; m=B+0x10000;mi=B+0x20000;ai=B+0x30000
    cxt=B+0x70000; pair=cxt+2048; Data=B+1024
    cc=B+256*i
    u=Uc(UC_ARCH_X86,UC_MODE_64);u.mem_map(B,0x100000);u.mem_map(0x2100000,0x40000)
    def put(x,f,*v):u.mem_write(x,struct.pack('<'+f,*v))
    u.mem_write(a,orig);u.mem_write(cc,filters.code(i));put(cc+224,'QQQ',end,skip,branch)
    put(Data+40,'Q',B+2048);put(B+2048,'Q',m);put(m+0x270,'Q',mi);put(m+0x2968,'Q',ai)
    put(cxt,'Q',cxt+512);put(pair+0xec,'f',3.0)
    ptrs={'rdi':UC_X86_REG_RDI,'r12':UC_X86_REG_R12,'r14':UC_X86_REG_R14}
    n=0
    regs=[UC_X86_REG_RAX,UC_X86_REG_RBX,UC_X86_REG_RCX,UC_X86_REG_RDX,UC_X86_REG_RSI,UC_X86_REG_RDI,UC_X86_REG_RBP,UC_X86_REG_RSP,UC_X86_REG_R8,UC_X86_REG_R9,UC_X86_REG_R10,UC_X86_REG_R11,UC_X86_REG_R12,UC_X86_REG_R13,UC_X86_REG_R14,UC_X86_REG_R15,UC_X86_REG_XMM0,UC_X86_REG_XMM7,UC_X86_REG_EFLAGS]
    def run(start):
        for k,v in initial.items():u.reg_write(k,v)
        u.emu_start(start,0,count=120)
        return u.reg_read(UC_X86_REG_RIP),[u.reg_read(k) for k in regs]
    def stop(u,x,size,unused):
        if x in [end,skip,branch]:u.emu_stop()
    u.hook_add(UC_HOOK_CODE,stop)
    for actor in (6,16):
      for slot in list(range(22))+[255]:
       for special in (False,True):
        initial={k:456 for k in regs}
        initial.update({UC_X86_REG_RAX:(0 if special else 1) if i==1 else 0,UC_X86_REG_EFLAGS:0x202,
        UC_X86_REG_RSP:B+0x90000,UC_X86_REG_RBP:pair+512,UC_X86_REG_RSI:actor if i==2 else pair,
        UC_X86_REG_R12:int(special),UC_X86_REG_R13:slot,UC_X86_REG_R15:slot,UC_X86_REG_XMM7:0x41800000,
        ptrs[ctx]:cxt})
        put(cxt+512,'I',actor);put(pair,'If',slot,17 if special else 5)
        put(pair+512+0xe0,'I',actor//11)
        old,ref=run(a)
        for age,phase,owner,seq,mask,match,who in [(0,1,actor,8,0,mi,actor),(1,1,actor,8,1,mi,actor),
                (5,1,actor,8,1,mi,actor),(6,1,actor,8,1,mi,actor),(-1,1,actor,8,1,mi,actor),
                (0,2,actor,8,1,mi,actor),(1,1,actor+1,8,1,mi,actor),(1,1,actor,9,1,mi,actor),
                (1,1,actor,8,1,mi+4,actor),(1,1,actor,8,1,mi,actor+1)]:
            put(mi+0x1198,'I',100+age);put(mi+0x116c,'I',phase);put(ai+0x2601c,'I',owner)
            bits=(1<<slot) if slot<22 and mask else 0
            put(Data,'IIIIIIQQ',seq,who,100,bits if i<2 else 0,bits if i>=2 else 0,0,m,match)
            result,outregs=run(cc)
            veto=slot<22 and mask and 0<=age<=5 and phase==1 and owner==actor==who and seq%2==0 and match==mi and (i==0 or old==end)
            assert result==(skip if veto else old),(i,slot,hex(result),hex(old),veto)
            if not veto: assert ref==outregs,(i,slot,[(k,v,w) for k,v,w in zip(regs,ref,outregs) if v!=w])
            else:assert all(outregs[regs.index(k)]==initial[k] for k in (UC_X86_REG_RSP,UC_X86_REG_R10,UC_X86_REG_R11,UC_X86_REG_RAX))
            n+=1
    print(hex(a),n,'native comparison cases passed')
for i in range(4):test(i)
