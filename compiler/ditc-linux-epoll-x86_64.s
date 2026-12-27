// compiler/ditc-linux-epoll-x86_64.s — Zero-C Linux x86_64 epoll runtime for Dit `o` opcode
// ABI (SysV AMD64): _dit_epoll_op(edi=op, esi=a, edx=b) -> eax
//   op 0: epoll_create1(0) -> epfd (or -1)
//   op 1: epoll_ctl(epfd=a, EPOLL_CTL_ADD, fd=b, EPOLLIN|EPOLLET) -> 0 (or -1)
//   op 2: epoll_ctl(epfd=a, EPOLL_CTL_ADD, fd=b, EPOLLOUT|EPOLLET) -> 0 (or -1)
//   op 3: epoll_pwait(epfd=a, &ev, 1, timeout_ms=b, NULL, 0) -> ready fd, 0 timeout, or -1

.intel_syntax noprefix
.text
.global _dit_epoll_op
_dit_epoll_op:
    test    edi, edi
    jnz     .Lepx_not0
    xor     edi, edi
    mov     eax, 291                // SYS_epoll_create1
    syscall
    test    rax, rax
    js      .Lepx_err
    ret
.Lepx_not0:
    cmp     edi, 3
    je      .Lepx_wait
    cmp     edi, 1
    je      .Lepx_add_in
    cmp     edi, 2
    jne     .Lepx_err
    mov     r9d, 0x80000004         // EPOLLOUT | EPOLLET
    jmp     .Lepx_ctl
.Lepx_add_in:
    mov     r9d, 0x80000001         // EPOLLIN | EPOLLET
.Lepx_ctl:
    sub     rsp, 16
    mov     dword ptr [rsp], r9d    // events
    movsxd  rax, edx
    mov     qword ptr [rsp+4], rax  // packed data.u64 = fd
    mov     edi, esi                // epfd
    mov     esi, 1                  // EPOLL_CTL_ADD
    // edx already holds target fd
    mov     r10, rsp                // &ev
    mov     eax, 233                // SYS_epoll_ctl
    syscall
    add     rsp, 16
    test    rax, rax
    js      .Lepx_err
    xor     eax, eax
    ret
.Lepx_wait:
    sub     rsp, 16
    mov     edi, esi                // epfd
    mov     rsi, rsp                // &ev
    mov     r10d, edx               // timeout_ms
    mov     edx, 1                  // maxevents
    xor     r8d, r8d                // sigmask = NULL
    xor     r9d, r9d                // sigsetsize = 0
    mov     eax, 281                // SYS_epoll_pwait
    syscall
    test    rax, rax
    js      .Lepx_werr
    jz      .Lepx_wto
    mov     eax, dword ptr [rsp+4]  // ready fd (packed data.u64 low 32 bits)
    add     rsp, 16
    ret
.Lepx_wto:
    add     rsp, 16
    xor     eax, eax
    ret
.Lepx_werr:
    add     rsp, 16
.Lepx_err:
    mov     eax, -1
    ret
