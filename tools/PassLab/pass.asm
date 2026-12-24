mode: .long 0
aim_auto: .long 0
aim_pad: .long 0
range_pad: .long 0
speed_auto: .long 0
speed_pad: .long 0
entry_aim: .quad aim
entry_range: .quad gauge
entry_speed: .quad power
native_bonus: .float 0.25
bonus: .float 0.18
weak: .float 0.30
strong: .float 0.80
small: .float 0.12
five: .float 5
span: .float 13
one: .float 1
three: .float 3
trim: .float 0.12
cap: .float 1.5
limit: .float 110
aim_ret: .quad 0x14081a7d3
gauge_ret: .quad 0x14081a9d9
power_ret: .quad 0x1406dc144
early: .quad 0x14081a2a0
late: .quad 0x14081ae52

aim:
pushfq
push r11
movaps xmm1,xmm4
test byte ptr [rip+mode],1
jz aim_stock
cmp byte ptr [rsp+0x60],0
jne aim_stock
cmp dword ptr [rsi+8],21
ja aim_stock
mov r11,[rbp-0x20]
test r11,r11
jz aim_stock
cmp dword ptr [r11+0x116c],1
jne aim_stock
mulss xmm1,[rip+bonus]
cmp ebx,5
jne aim_finish
cmp byte ptr [rsp+0x78],0
je aim_h
lock inc dword ptr [rip+aim_auto]
jmp aim_finish
aim_h:
lock inc dword ptr [rip+aim_pad]
jmp aim_finish
aim_stock:
mulss xmm1,[rip+native_bonus]
aim_finish:
movd xmm0,eax
cvtdq2ps xmm0,xmm0
mulss xmm1,xmm4
pop r11
popfq
jmp qword ptr [rip+aim_ret]

gauge:
pushfq
push r11
test byte ptr [rip+mode],2
jz gauge_stock
cmp byte ptr [rsp+0x78],0
jne gauge_stock
cmp byte ptr [rsp+0x60],0
jne gauge_stock
cmp dword ptr [rbp-0x80],2
jne gauge_stock
cmp dword ptr [rsi+8],21
ja gauge_stock
mov r11,[rbp-0x20]
test r11,r11
jz gauge_stock
cmp dword ptr [r11+0x116c],1
jne gauge_stock
sub rsp,0x40
movups [rsp],xmm1
movups [rsp+16],xmm2
movups [rsp+32],xmm3
movups [rsp+48],xmm4
xorps xmm4,xmm4
ucomiss xmm0,xmm4
jbe gauge_reject
ucomiss xmm0,[rip+limit]
ja gauge_reject
movss xmm1,[rbp-0x74]
ucomiss xmm1,xmm4
jbe gauge_reject
ucomiss xmm1,[rip+limit]
ja gauge_reject
subss xmm1,xmm0
ucomiss xmm1,xmm4
jb shorter
movss xmm2,[rip+strong]
movaps xmm3,xmm1
jmp ramp
shorter:
movss xmm2,[rip+weak]
xorps xmm3,xmm3
subss xmm3,xmm1
ramp:
subss xmm3,[rip+five]
divss xmm3,[rip+span]
maxss xmm3,xmm4
minss xmm3,[rip+one]
movss xmm4,[rip+three]
subss xmm4,xmm3
subss xmm4,xmm3
mulss xmm3,xmm3
mulss xmm3,xmm4
subss xmm2,[rip+small]
mulss xmm2,xmm3
addss xmm2,[rip+small]
movaps xmm14,xmm11
mulss xmm14,xmm2
mulss xmm14,[rbp-0x74]
movss xmm3,[rip+one]
subss xmm3,xmm2
mulss xmm0,xmm3
addss xmm14,xmm0
lock inc dword ptr [rip+range_pad]
movups xmm1,[rsp]
movups xmm2,[rsp+16]
movups xmm3,[rsp+32]
movups xmm4,[rsp+48]
add rsp,0x40
jmp gauge_finish
gauge_reject:
movups xmm1,[rsp]
movups xmm2,[rsp+16]
movups xmm3,[rsp+32]
movups xmm4,[rsp+48]
add rsp,0x40
gauge_stock:
mulss xmm0,[rbp-0x60]
movaps xmm14,xmm11
subss xmm14,[rbp-0x60]
mulss xmm14,[rbp-0x74]
addss xmm14,xmm0
gauge_finish:
pop r11
popfq
jmp qword ptr [rip+gauge_ret]

power:
maxss xmm1,xmm8
movaps xmm8,[rsp+0xc0]
mulss xmm2,xmm1
pushfq
push r11
test byte ptr [rip+mode],2
jz power_stock
cmp ebp,21
ja power_stock
mov r11,[rsp+0x138]
cmp r11,[rip+early]
je known
cmp r11,[rip+late]
jne power_stock
known:
cmp byte ptr [rsp+0x190],0
jne power_stock
lea r11,[rsp+0x240]
cmp r11,[rsp+0x120]
jne power_stock
mov r11,[r11-0x20]
test r11,r11
jz power_stock
cmp dword ptr [r11+0x116c],1
jne power_stock
sub rsp,0x20
movups [rsp],xmm3
movups [rsp+16],xmm2
xorps xmm3,xmm3
ucomiss xmm2,xmm3
jbe power_restore
ucomiss xmm2,[rip+limit]
ja power_restore
movaps xmm3,xmm2
mulss xmm3,[rip+trim]
minss xmm3,[rip+cap]
subss xmm2,xmm3
cmp byte ptr [rsp+0x1c8],0
je power_h
lock inc dword ptr [rip+speed_auto]
jmp power_restore
power_h:
lock inc dword ptr [rip+speed_pad]
power_restore:
addss xmm12,xmm2
movups xmm2,[rsp+16]
movups xmm3,[rsp]
add rsp,0x20
jmp power_finish
power_stock:
addss xmm12,xmm2
power_finish:
pop r11
popfq
jmp qword ptr [rip+power_ret]
