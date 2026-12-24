"""Generate guarded FL27 receiver gates. Keystone uses offsets relative to each code block."""
import struct
from keystone import Ks, KS_ARCH_X86, KS_MODE_64
ks=Ks(KS_ARCH_X86,KS_MODE_64)
# ip, original, context, candidate, skip, original branch, replay before/after, mask
sites=[
(0x2126201,'4584e40f85c00000008b8de0000000','rdi','r15d',0x2126536,0x21262ca,'','test r12b,r12b\njnz branch\nmov ecx,[rbp+0xe0]',12),
(0x212a9a6,'84c00f845b010000f30f1086ec000000','rdi','r15d',0x212ab09,0x212ab09,'test al,al\njz branch','movss xmm0,[rsi+0xec]',12),
(0x2126e90,'4403e84183fd150f876e0c0000413bf50f84650c0000','r12','r13d',0x2127b0b,0x2127b0b,'add r13d,eax\ncmp r13d,21\nja branch\ncmp esi,r13d\nje branch','',16),
(0x21286cc,'448b064183f8150f87e1020000f30f1046040f2fc70f87d3020000','r14','r8d',0x21289a3,0x21289ba,'mov r8d,[rsi]\ncmp r8d,21\nja branch\nmovss xmm0,[rsi+4]\ncomiss xmm0,xmm7\nja branch','',16)]
def code(i):
    a,h,ctx,candidate,skip,other,pre,post,mask=sites[i]
    restore='pop r11\npop r10\npop rax\npopfq'
    asm=f"""
{pre}
pushfq
push rax
push r10
push r11
lea r10,[rip+0x11111111]
mov r11d,[r10]
test r11b,1
jnz allow
cmp {candidate},21
ja allow
bt dword ptr [r10+{mask}],{candidate}
jnc allow
mov rax,[{ctx}]
mov eax,[rax]
cmp eax,21
ja allow
cmp eax,[r10+4]
jne allow
mov rax,[r10+40]
mov rax,[rax]
test rax,rax
jz allow
cmp rax,[r10+24]
jne allow
mov rax,[rax+0x270]
test rax,rax
jz allow
cmp rax,[r10+32]
jne allow
cmp dword ptr [rax+0x116c],1
jne allow
mov eax,[rax+0x1198]
sub eax,[r10+8]
cmp eax,5
ja allow
mov rax,[r10+24]
mov rax,[rax+0x2968]
test rax,rax
jz allow
mov eax,[rax+0x2601c]
cmp eax,[r10+4]
jne allow
cmp r11d,[r10]
jne allow
inc dword ptr [r10+{48+i*4}]
{restore}
jmp qword ptr [rip+0x33333333]
allow:
{restore}
{post}
jmp qword ptr [rip+0x22222222]
branch:
jmp qword ptr [rip+0x44444444]
"""
    b=bytearray(ks.asm(asm)[0])
    assert len(b)<=224,len(b)
    for num,d in [(1,1024-256*i),(2,224),(3,232),(4,240)]:
        v=bytes([17*num])*4
        assert b.count(v)==1
        idx=b.index(v)
        b[idx:idx+4]=struct.pack('<i',d-idx-4)
    return bytes(b)
def definition():
    def literal(b): return '"'+''.join('\\x%02x'%v for v in b)+'"'
    return '\n'.join('    {0x%X,%s,%s,0x%X,0x%X},'%(a,literal(bytes.fromhex(h)),literal(code(i)),skip,branch) for i,(a,h,c,k,skip,branch,*_) in enumerate(sites))
