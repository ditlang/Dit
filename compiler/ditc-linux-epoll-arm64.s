// compiler/ditc-linux-epoll-arm64.s — Zero-C Linux AArch64 epoll runtime for Dit `o` opcode
// ABI: _dit_epoll_op(w0=op, w1=a, w2=b) -> w0
//   op 0: epoll_create1(0) -> epfd (or -1)
//   op 1: epoll_ctl(epfd=a, EPOLL_CTL_ADD, fd=b, EPOLLIN|EPOLLET) -> 0 (or -1)
//   op 2: epoll_ctl(epfd=a, EPOLL_CTL_ADD, fd=b, EPOLLOUT|EPOLLET) -> 0 (or -1)
//   op 3: epoll_pwait(epfd=a, &ev, 1, timeout_ms=b, NULL, 0) -> ready fd, 0 timeout, or -1

.equ SYS_EPOLL_CREATE1, 20
.equ SYS_EPOLL_CTL,     21
.equ SYS_EPOLL_PWAIT,   22
.equ EPOLL_CTL_ADD,     1
.equ EPOLLIN_ET,        0x80000001
.equ EPOLLOUT_ET,       0x80000004

.text
.global _dit_epoll_op
_dit_epoll_op:
    cbnz    w0, .Lep_not0
    mov     x0, #0
    mov     x8, #SYS_EPOLL_CREATE1
    svc     #0
    cmp     x0, #0
    b.lt    .Lep_err
    ret
.Lep_not0:
    cmp     w0, #3
    b.eq    .Lep_wait
    cmp     w0, #1
    b.eq    .Lep_add_in
    cmp     w0, #2
    b.ne    .Lep_err
    movz    w9, #0x0004
    movk    w9, #0x8000, lsl #16
    b       .Lep_ctl
.Lep_add_in:
    movz    w9, #0x0001
    movk    w9, #0x8000, lsl #16
.Lep_ctl:
    sub     sp, sp, #16
    str     w9, [sp, #0]            // events
    str     wzr, [sp, #4]           // arm64 padding
    sxtw    x10, w2
    str     x10, [sp, #8]           // data.u64 = fd
    mov     w0, w1                  // epfd
    mov     w1, #EPOLL_CTL_ADD
    mov     w2, w2                  // target fd
    mov     x3, sp
    mov     x8, #SYS_EPOLL_CTL
    svc     #0
    add     sp, sp, #16
    cmp     x0, #0
    b.lt    .Lep_err
    mov     w0, #0
    ret
.Lep_wait:
    sub     sp, sp, #16
    sxtw    x3, w2                  // timeout_ms (read before overwriting w2)
    mov     w0, w1                  // epfd
    mov     x1, sp                  // &ev
    mov     w2, #1                  // maxevents
    mov     x4, #0                  // sigmask = NULL
    mov     x5, #0                  // sigsetsize = 0
    mov     x8, #SYS_EPOLL_PWAIT
    svc     #0
    cmp     x0, #0
    b.lt    .Lep_werr
    cbz     x0, .Lep_wto
    ldr     w0, [sp, #8]            // ready fd (data.u64 low 32 bits)
    add     sp, sp, #16
    ret
.Lep_wto:
    add     sp, sp, #16
    mov     w0, #0
    ret
.Lep_werr:
    add     sp, sp, #16
.Lep_err:
    mov     w0, #-1
    ret
