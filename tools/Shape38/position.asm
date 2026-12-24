push r10
lea r10, [rip+0x1f7]
pushfq
push rcx
push rdx
push r8
push r9
sub rsp, 0x50
movups [rsp],xmm0
movups [rsp+0x10],xmm1
movups [rsp+0x20],xmm2
movups [rsp+0x30],xmm3
movups [rsp+0x40],xmm4
cmp qword ptr [r10+0x18],r12
jne done
cmp dword ptr [r12+0x116c],1
jne done
mov ecx,[rsi+4]
cmp ecx,21
ja done
mov edx,[r12+0x1198]
mov r8d,ecx
shl r8,4
add r8,r10
movss xmm0,[rdi]
movss xmm1,[rdi+8]
movss [r8+0x200],xmm0
movss [r8+0x204],xmm1
mov [r8+0x208],edx
mov eax,[r10+0x10]
test eax,1
jnz done
mov r9d,edx
sub r9d,[r10+0x14]
cmp r9d,2
ja done
cmp dword ptr [r8+0x2c],0
je done
movss xmm2,[r8+0x28]
movss xmm3,[r8+0x20]
movss xmm4,[r8+0x24]
subss xmm3,xmm0
subss xmm4,xmm1
mulss xmm3,xmm2
mulss xmm4,xmm2
mov r9d,[r8+0x2c]
and r9d,0x7fffffff
movd xmm2,r9d
minss xmm3,xmm2
minss xmm4,xmm2
xorps xmm2,[r10+0x1a0]
maxss xmm3,xmm2
maxss xmm4,xmm2
addss xmm3,xmm0
addss xmm4,xmm1
ucomiss xmm0,xmm0
jp done
ucomiss xmm1,xmm1
jp done
cmp eax,[r10+0x10]
jne done
movss [rdi],xmm3
movss [rdi+8],xmm4
cmp dword ptr [r8+0x2c],0
jge done
mov [r8+0x20c],edx
done:
movups xmm0,[rsp]
movups xmm1,[rsp+0x10]
movups xmm2,[rsp+0x20]
movups xmm3,[rsp+0x30]
movups xmm4,[rsp+0x40]
add rsp,0x50
pop r9
pop r8
pop rdx
pop rcx
popfq
pop r10
mov rax,rdi
mov rcx,[rbp-1]
xor rcx,rsp
call qword ptr [rip+COOKIE]
jmp qword ptr [rip+RESUME]
