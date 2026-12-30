@dit_mem = internal global ptr null
@dit_cap = internal global i32 0
@dit_hp = internal global i32 0
@dit_h = internal global [16 x ptr] zeroinitializer
@dit_fa = internal global [6 x i64] zeroinitializer
@dit_mr = internal constant [2 x i8] c"r\00"
@dit_mw = internal constant [2 x i8] c"w\00"
!0 = !{!"dit_root"}
!1 = !{!3, !3, i64 0}
!2 = !{!4, !4, i64 0}
!3 = !{!"dit_meta", !0, i64 0}
!4 = !{!"dit_data", !0, i64 0}
declare i32 @getchar()
declare i32 @putchar(i32)
declare ptr @calloc(i64, i64)
declare ptr @realloc(ptr, i64)
declare void @exit(i32)
declare ptr @fopen(ptr, ptr)
declare i32 @fgetc(ptr)
declare i32 @fputc(i32, ptr)
declare i32 @fclose(ptr)
declare i64 @time(ptr)
declare i32 @socket(i32, i32, i32)
declare i32 @setsockopt(i32, i32, i32, ptr, i32)
declare i32 @bind(i32, ptr, i32)
declare i32 @listen(i32, i32)
declare i32 @accept(i32, ptr, ptr)
declare i64 @recv(i32, ptr, i64, i32)
declare i64 @send(i32, ptr, i64, i32)
declare i32 @close(i32)
declare i32 @fork()
declare void @llvm.trap()
declare { i32, i1 } @llvm.sadd.with.overflow.i32(i32, i32)
declare { i32, i1 } @llvm.ssub.with.overflow.i32(i32, i32)
declare { i32, i1 } @llvm.smul.with.overflow.i32(i32, i32)
declare double @llvm.sqrt.f64(double)
define internal void @dit_ensure(i32 %need) {
entry:
  %neg = icmp slt i32 %need, 0
  %big = icmp sgt i32 %need, 1073741824
  %bad = or i1 %neg, %big
  br i1 %bad, label %oob, label %chk
chk:
  %cap = load i32, ptr @dit_cap, !tbaa !1
  %ok = icmp ule i32 %need, %cap
  br i1 %ok, label %ret, label %grow_init
grow_init:
  %z = icmp eq i32 %cap, 0
  %base = select i1 %z, i32 65536, i32 %cap
  br label %gloop
gloop:
  %nc = phi i32 [ %base, %grow_init ], [ %nc2, %gstep ]
  %enough = icmp uge i32 %nc, %need
  br i1 %enough, label %alloc, label %gstep
gstep:
  %nc_dbl = shl i32 %nc, 1
  %over = icmp sgt i32 %nc_dbl, 1073741824
  %ov_neg = icmp sle i32 %nc_dbl, 0
  %clamp = or i1 %over, %ov_neg
  %nc2 = select i1 %clamp, i32 1073741824, i32 %nc_dbl
  br label %gloop
alloc:
  %nc64 = zext i32 %nc to i64
  %old = load ptr, ptr @dit_mem, !tbaa !1
  %isnull = icmp eq ptr %old, null
  br i1 %isnull, label %do_calloc, label %do_realloc
do_calloc:
  %p1 = call ptr @calloc(i64 %nc64, i64 4)
  br label %chk_ptr
do_realloc:
  %bytes = shl i64 %nc64, 2
  %p2 = call ptr @realloc(ptr %old, i64 %bytes)
  br label %chk_ptr
chk_ptr:
  %np = phi ptr [ %p1, %do_calloc ], [ %p2, %do_realloc ]
  %fail = icmp eq ptr %np, null
  br i1 %fail, label %oob, label %done
done:
  store ptr %np, ptr @dit_mem, !tbaa !1
  store i32 %nc, ptr @dit_cap, !tbaa !1
  br label %ret
oob:
  call void @exit(i32 2)
  unreachable
ret:
  ret void
}
define internal ptr @dit_ptr(i32 %idx) alwaysinline {
entry:
  %cap0 = load i32, ptr @dit_cap, !tbaa !1
  %z = icmp eq i32 %cap0, 0
  br i1 %z, label %init, label %chk
init:
  call void @dit_ensure(i32 65536)
  br label %chk
chk:
  %cap = load i32, ptr @dit_cap, !tbaa !1
  %oob = icmp uge i32 %idx, %cap
  br i1 %oob, label %trap, label %ok
trap:
  call void @exit(i32 2)
  unreachable
ok:
  %m = load ptr, ptr @dit_mem, !tbaa !1
  %p = getelementptr i32, ptr %m, i32 %idx
  ret ptr %p
}
define internal i32 @dit_alloc(i32 %n) {
entry:
  %neg = icmp slt i32 %n, 0
  br i1 %neg, label %trap, label %ok
trap:
  call void @exit(i32 2)
  unreachable
ok:
  %hp = load i32, ptr @dit_hp, !tbaa !1
  %hp64 = zext i32 %hp to i64
  %n64 = zext i32 %n to i64
  %need64 = add i64 %hp64, %n64
  %big = icmp ugt i64 %need64, 1073741824
  br i1 %big, label %trap, label %grow
grow:
  %need = trunc i64 %need64 to i32
  call void @dit_ensure(i32 %need)
  store i32 %need, ptr @dit_hp, !tbaa !1
  ret i32 %hp
}
define internal void @dit_pi_rec(i32 %u) {
  %gt = icmp uge i32 %u, 10
  br i1 %gt, label %r, label %p
r: %q = udiv i32 %u, 10
  call void @dit_pi_rec(i32 %q)
  br label %p
p: %m = urem i32 %u, 10
  %c = add i32 %m, 48
  call i32 @putchar(i32 %c)
  ret void
}
define internal void @dit_println(i32 %v) {
  %neg = icmp slt i32 %v, 0
  br i1 %neg, label %n, label %pos
n: call i32 @putchar(i32 45)
  %nv = sub i32 0, %v
  br label %go
pos: br label %go
go: %u = phi i32 [ %nv, %n ], [ %v, %pos ]
  call void @dit_pi_rec(i32 %u)
  call i32 @putchar(i32 10)
  ret void
}
define internal i32 @dit_cadd(i32 %a, i32 %b) {
  %r = call { i32, i1 } @llvm.sadd.with.overflow.i32(i32 %a, i32 %b)
  %ov = extractvalue { i32, i1 } %r, 1
  br i1 %ov, label %t, label %ok
t: tail call void @llvm.trap()
  unreachable
ok: %v = extractvalue { i32, i1 } %r, 0
  ret i32 %v
}
define internal i32 @dit_csub(i32 %a, i32 %b) {
  %r = call { i32, i1 } @llvm.ssub.with.overflow.i32(i32 %a, i32 %b)
  %ov = extractvalue { i32, i1 } %r, 1
  br i1 %ov, label %t, label %ok
t: tail call void @llvm.trap()
  unreachable
ok: %v = extractvalue { i32, i1 } %r, 0
  ret i32 %v
}
define internal i32 @dit_cmul(i32 %a, i32 %b) {
  %r = call { i32, i1 } @llvm.smul.with.overflow.i32(i32 %a, i32 %b)
  %ov = extractvalue { i32, i1 } %r, 1
  br i1 %ov, label %t, label %ok
t: tail call void @llvm.trap()
  unreachable
ok: %v = extractvalue { i32, i1 } %r, 0
  ret i32 %v
}
define internal i32 @dit_cdiv(i32 %a, i32 %b) {
  %z = icmp eq i32 %b, 0
  br i1 %z, label %t, label %ok
t: tail call void @llvm.trap()
  unreachable
ok: %v = sdiv i32 %a, %b
  ret i32 %v
}
define internal void @dit_dgrow(i32 %v, i32 %cap, i32 %len, i32 %ptr) noinline cold {
entry:
  %zcap = icmp eq i32 %cap, 0
  %bcap = select i1 %zcap, i32 1, i32 %cap
  %ncap = shl i32 %bcap, 1
  %hp = load i32, ptr @dit_hp, !tbaa !1
  %end = add i32 %ptr, %cap
  %attail = icmp eq i32 %end, %hp
  br i1 %attail, label %tail, label %realloc_copy
tail:
  %nhp_t = add i32 %ptr, %ncap
  call void @dit_ensure(i32 %nhp_t)
  store i32 %nhp_t, ptr @dit_hp, !tbaa !1
  %pc_t = call ptr @dit_ptr(i32 %v)
  store i32 %ncap, ptr %pc_t, !tbaa !2
  ret void
realloc_copy:
  %nptr = call i32 @dit_alloc(i32 %ncap)
  br label %loop
loop:
  %i = phi i32 [ 0, %realloc_copy ], [ %i1, %copy ]
  %done = icmp uge i32 %i, %len
  br i1 %done, label %gdone, label %copy
copy:
  %si = add i32 %ptr, %i
  %sp = call ptr @dit_ptr(i32 %si)
  %el = load i32, ptr %sp, !tbaa !2
  %di = add i32 %nptr, %i
  %dp = call ptr @dit_ptr(i32 %di)
  store i32 %el, ptr %dp, !tbaa !2
  %i1 = add i32 %i, 1
  br label %loop
gdone:
  %pc2 = call ptr @dit_ptr(i32 %v)
  store i32 %ncap, ptr %pc2, !tbaa !2
  %pi = add i32 %v, 2
  %pp2 = call ptr @dit_ptr(i32 %pi)
  store i32 %nptr, ptr %pp2, !tbaa !2
  ret void
}
define internal void @dit_dpush(i32 %v, i32 %val) alwaysinline {
entry:
  %pc = call ptr @dit_ptr(i32 %v)
  %cap = load i32, ptr %pc, !tbaa !2
  %li = add i32 %v, 1
  %pl = call ptr @dit_ptr(i32 %li)
  %len = load i32, ptr %pl, !tbaa !2
  %pi = add i32 %v, 2
  %pp = call ptr @dit_ptr(i32 %pi)
  %ptr = load i32, ptr %pp, !tbaa !2
  %full = icmp uge i32 %len, %cap
  br i1 %full, label %grow, label %store
grow:
  call void @dit_dgrow(i32 %v, i32 %cap, i32 %len, i32 %ptr)
  %pp2 = call ptr @dit_ptr(i32 %pi)
  %nptr = load i32, ptr %pp2, !tbaa !2
  br label %store
store:
  %ap = phi i32 [ %ptr, %entry ], [ %nptr, %grow ]
  %wi = add i32 %ap, %len
  %wp = call ptr @dit_ptr(i32 %wi)
  store i32 %val, ptr %wp, !tbaa !2
  %len1 = add i32 %len, 1
  %pl2 = call ptr @dit_ptr(i32 %li)
  store i32 %len1, ptr %pl2, !tbaa !2
  ret void
}
define internal i32 @dit_muldiv64(i32 %a, i32 %b, i32 %c) {
  %z = icmp eq i32 %c, 0
  br i1 %z, label %trap, label %ok
trap:
  call void @exit(i32 2)
  unreachable
ok:
  %la = sext i32 %a to i64
  %lb = sext i32 %b to i64
  %lc = sext i32 %c to i64
  %p = mul i64 %la, %lb
  %q = sdiv i64 %p, %lc
  %r = trunc i64 %q to i32
  ret i32 %r
}
define internal i32 @dit_f64_op(i32 %op, i32 %a, i32 %b, i32 %dst) {
entry:
  %c0 = load i32, ptr @dit_cap, !tbaa !1
  %z0 = icmp eq i32 %c0, 0
  br i1 %z0, label %init, label %go
init:
  call void @dit_ensure(i32 65536)
  br label %go
go:
  %is0 = icmp eq i32 %op, 0
  br i1 %is0, label %op0, label %op1_chk
op0:
  %pd0 = call ptr @dit_ptr(i32 %dst)
  %d1_0 = add i32 %dst, 1
  %pd0b = call ptr @dit_ptr(i32 %d1_0)
  %fv0 = sitofp i32 %a to double
  store double %fv0, ptr %pd0, align 4
  ret i32 0
op1_chk:
  %pa = call ptr @dit_ptr(i32 %a)
  %a1 = add i32 %a, 1
  %pab = call ptr @dit_ptr(i32 %a1)
  %d0 = load double, ptr %pa, align 4
  %is1 = icmp eq i32 %op, 1
  br i1 %is1, label %op1, label %op6_chk
op1:
  %iv = fptosi double %d0 to i32
  ret i32 %iv
op6_chk:
  %is6 = icmp eq i32 %op, 6
  br i1 %is6, label %op6, label %bin
op6:
  %pd6 = call ptr @dit_ptr(i32 %dst)
  %d1_6 = add i32 %dst, 1
  %pd6b = call ptr @dit_ptr(i32 %d1_6)
  %sq = call double @llvm.sqrt.f64(double %d0)
  store double %sq, ptr %pd6, align 4
  ret i32 0
bin:
  %pb = call ptr @dit_ptr(i32 %b)
  %b1 = add i32 %b, 1
  %pbb = call ptr @dit_ptr(i32 %b1)
  %d1 = load double, ptr %pb, align 4
  %is7 = icmp eq i32 %op, 7
  br i1 %is7, label %op7, label %arith
op7:
  %lt = fcmp olt double %d0, %d1
  %lti = zext i1 %lt to i32
  ret i32 %lti
arith:
  %pd = call ptr @dit_ptr(i32 %dst)
  %d1_d = add i32 %dst, 1
  %pdb = call ptr @dit_ptr(i32 %d1_d)
  %is2 = icmp eq i32 %op, 2
  br i1 %is2, label %op2, label %op3_chk
op2:
  %r2 = fadd double %d0, %d1
  store double %r2, ptr %pd, align 4
  ret i32 0
op3_chk:
  %is3 = icmp eq i32 %op, 3
  br i1 %is3, label %op3, label %op4_chk
op3:
  %r3 = fsub double %d0, %d1
  store double %r3, ptr %pd, align 4
  ret i32 0
op4_chk:
  %is4 = icmp eq i32 %op, 4
  br i1 %is4, label %op4, label %op5_chk
op4:
  %r4 = fmul double %d0, %d1
  store double %r4, ptr %pd, align 4
  ret i32 0
op5_chk:
  %is5 = icmp eq i32 %op, 5
  br i1 %is5, label %op5, label %bad
op5:
  %r5 = fdiv double %d0, %d1
  store double %r5, ptr %pd, align 4
  ret i32 0
bad:
  call void @exit(i32 2)
  unreachable
}
define internal i32 @dit_u8_op(i32 %op, i32 %base, i32 %off, i32 %val) {
entry:
  %neg = icmp slt i32 %off, 0
  br i1 %neg, label %trap, label %chk_init
chk_init:
  %c0 = load i32, ptr @dit_cap, !tbaa !1
  %z0 = icmp eq i32 %c0, 0
  br i1 %z0, label %init, label %chk
init:
  call void @dit_ensure(i32 65536)
  br label %chk
chk:
  %cap = load i32, ptr @dit_cap, !tbaa !1
  %cap64 = zext i32 %cap to i64
  %capb = shl i64 %cap64, 2
  %base64 = zext i32 %base to i64
  %off64 = zext i32 %off to i64
  %b4 = shl i64 %base64, 2
  %idx = add i64 %b4, %off64
  %oob = icmp uge i64 %idx, %capb
  br i1 %oob, label %trap, label %ok
trap:
  call void @exit(i32 2)
  unreachable
ok:
  %m = load ptr, ptr @dit_mem, !tbaa !1
  %p = getelementptr i8, ptr %m, i64 %idx
  %isst = icmp eq i32 %op, 0
  br i1 %isst, label %st, label %ld
st:
  %vb = trunc i32 %val to i8
  store i8 %vb, ptr %p
  ret i32 0
ld:
  %rv = load i8, ptr %p
  %ri = zext i8 %rv to i32
  ret i32 %ri
}
define internal i32 @dit_kqueue_op(i32 %op, i32 %a, i32 %b) {
  ret i32 -1
}
define internal i32 @dit_thr_op(i32 %op, i32 %a, i32 %b) {
  ret i32 -1
}
define internal i32 @dit_net_probe() {
  ret i32 0
}
define internal void @dit_http_serve(i32 %port) {
  ret void
}
define internal i32 @dit_tcp_listen(i32 %port) {
entry:
  %fd = call i32 @socket(i32 2, i32 1, i32 0)
  %bad = icmp slt i32 %fd, 0
  br i1 %bad, label %fail, label %opt
opt:
  %one = alloca i32
  store i32 1, ptr %one
  %so = call i32 @setsockopt(i32 %fd, i32 1, i32 2, ptr %one, i32 4)
  %addr = alloca [16 x i8]
  store [16 x i8] zeroinitializer, ptr %addr
  store i16 2, ptr %addr
  %p0 = lshr i32 %port, 8
  %p1 = and i32 %p0, 255
  %p2 = shl i32 %port, 8
  %p3 = and i32 %p2, 65280
  %pbe32 = or i32 %p1, %p3
  %pbe = trunc i32 %pbe32 to i16
  %pp = getelementptr i8, ptr %addr, i32 2
  store i16 %pbe, ptr %pp
  %br = call i32 @bind(i32 %fd, ptr %addr, i32 16)
  %bbad = icmp slt i32 %br, 0
  br i1 %bbad, label %close_fail, label %lst
lst:
  %lr = call i32 @listen(i32 %fd, i32 128)
  %lbad = icmp slt i32 %lr, 0
  br i1 %lbad, label %close_fail, label %ok
ok:
  ret i32 %fd
close_fail:
  %cr = call i32 @close(i32 %fd)
  ret i32 -1
fail:
  ret i32 -1
}
define internal i32 @dit_tcp_accept(i32 %fd) {
entry:
  %cfd = call i32 @accept(i32 %fd, ptr null, ptr null)
  %bad = icmp slt i32 %cfd, 0
  br i1 %bad, label %fail, label %opt
opt:
  %one = alloca i32
  store i32 1, ptr %one
  %so = call i32 @setsockopt(i32 %cfd, i32 6, i32 1, ptr %one, i32 4)
  %tv = alloca [16 x i8]
  store [16 x i8] zeroinitializer, ptr %tv
  store i64 10, ptr %tv
  %tr = call i32 @setsockopt(i32 %cfd, i32 1, i32 20, ptr %tv, i32 16)
  %ts = call i32 @setsockopt(i32 %cfd, i32 1, i32 21, ptr %tv, i32 16)
  ret i32 %cfd
fail:
  ret i32 -1
}
define internal i32 @dit_tcp_recv(i32 %fd, i32 %buf, i32 %max) {
entry:
  %neg = icmp sle i32 %max, 0
  br i1 %neg, label %zero, label %do_alloc
zero:
  ret i32 0
do_alloc:
  %clamp = icmp sgt i32 %max, 4096
  %nmax = select i1 %clamp, i32 4096, i32 %max
  %tmp = alloca [4096 x i8]
  %nmax64 = zext i32 %nmax to i64
  %got64 = call i64 @recv(i32 %fd, ptr %tmp, i64 %nmax64, i32 0)
  %got = trunc i64 %got64 to i32
  %bad = icmp sle i32 %got, 0
  br i1 %bad, label %ret_got, label %loop
loop:
  %i = phi i32 [ 0, %do_alloc ], [ %i1, %copy ]
  %done = icmp sge i32 %i, %got
  br i1 %done, label %ret_got, label %copy
copy:
  %bp = getelementptr i8, ptr %tmp, i32 %i
  %b = load i8, ptr %bp
  %bz = zext i8 %b to i32
  %idx = add i32 %buf, %i
  %dp = call ptr @dit_ptr(i32 %idx)
  store i32 %bz, ptr %dp, !tbaa !2
  %i1 = add i32 %i, 1
  br label %loop
ret_got:
  ret i32 %got
}
define internal i32 @dit_tcp_send(i32 %fd, i32 %buf, i32 %len) {
entry:
  %neg = icmp sle i32 %len, 0
  br i1 %neg, label %zero, label %do_alloc
zero:
  ret i32 0
do_alloc:
  %clamp = icmp sgt i32 %len, 4096
  %nlen = select i1 %clamp, i32 4096, i32 %len
  %tmp = alloca [4096 x i8]
  br label %loop
loop:
  %i = phi i32 [ 0, %do_alloc ], [ %i1, %copy ]
  %done = icmp sge i32 %i, %nlen
  br i1 %done, label %do_send, label %copy
copy:
  %idx = add i32 %buf, %i
  %sp = call ptr @dit_ptr(i32 %idx)
  %v = load i32, ptr %sp, !tbaa !2
  %vt = trunc i32 %v to i8
  %bp = getelementptr i8, ptr %tmp, i32 %i
  store i8 %vt, ptr %bp
  %i1 = add i32 %i, 1
  br label %loop
do_send:
  %nlen64 = zext i32 %nlen to i64
  %r64 = call i64 @send(i32 %fd, ptr %tmp, i64 %nlen64, i32 16384)
  %r = trunc i64 %r64 to i32
  ret i32 %r
}
define internal i32 @dit_fd_close(i32 %fd) {
  %r = call i32 @close(i32 %fd)
  ret i32 %r
}
define internal i32 @dit_fork() {
  %r = call i32 @fork()
  ret i32 %r
}
define internal i32 @dit_qsend(i32 %fd, ptr %p, i32 %len) {
  %n = zext i32 %len to i64
  %r = call i64 @send(i32 %fd, ptr %p, i64 %n, i32 16384)
  %ri = trunc i64 %r to i32
  ret i32 %ri
}
define internal i32 @dit_ffi_set(i32 %idx, i32 %kind, i32 %val) {
entry:
  %ib = icmp uge i32 %idx, 6
  br i1 %ib, label %tr, label %ok
tr:
  call void @exit(i32 2)
  unreachable
ok:
  %ap = getelementptr [6 x i64], ptr @dit_fa, i32 0, i32 %idx
  %k1 = icmp eq i32 %kind, 1
  br i1 %k1, label %hv, label %c2
hv:
  %hb1 = icmp uge i32 %val, 16
  br i1 %hb1, label %tr, label %h1
h1:
  %p1 = getelementptr [16 x ptr], ptr @dit_h, i32 0, i32 %val
  %v1 = load ptr, ptr %p1
  %i1 = ptrtoint ptr %v1 to i64
  store i64 %i1, ptr %ap
  ret i32 0
c2:
  %k2 = icmp eq i32 %kind, 2
  br i1 %k2, label %ha, label %c3
ha:
  %hb2 = icmp uge i32 %val, 16
  br i1 %hb2, label %tr, label %h2
h2:
  %p2 = getelementptr [16 x ptr], ptr @dit_h, i32 0, i32 %val
  %i2 = ptrtoint ptr %p2 to i64
  store i64 %i2, ptr %ap
  ret i32 0
c3:
  %k3 = icmp eq i32 %kind, 3
  %iv = sext i32 %val to i64
  %fv = select i1 %k3, i64 0, i64 %iv
  store i64 %fv, ptr %ap
  ret i32 0
}
define internal i32 @dit_ffi_str(i32 %idx, ptr %p) {
  %ib = icmp uge i32 %idx, 6
  br i1 %ib, label %tr, label %ok
tr:
  call void @exit(i32 2)
  unreachable
ok:
  %ap = getelementptr [6 x i64], ptr @dit_fa, i32 0, i32 %idx
  %pi = ptrtoint ptr %p to i64
  store i64 %pi, ptr %ap
  ret i32 0
}
define internal i32 @dit_ffi_save(i32 %slot, i64 %rv) {
  %ng = icmp slt i32 %slot, 0
  br i1 %ng, label %dn, label %ck
ck:
  %bd = icmp uge i32 %slot, 16
  br i1 %bd, label %tr, label %st
tr:
  call void @exit(i32 2)
  unreachable
st:
  %hp = getelementptr [16 x ptr], ptr @dit_h, i32 0, i32 %slot
  %p = inttoptr i64 %rv to ptr
  store ptr %p, ptr %hp
  br label %dn
dn:
  %r = trunc i64 %rv to i32
  ret i32 %r
}

define i32 @dit_f0(i32 %p0, i32 %p1, i32 %p2, i32 %p3) {
entry:
  %s0 = alloca i32
  store i32 %p0, ptr %s0
  %s1 = alloca i32
  store i32 %p1, ptr %s1
  %s2 = alloca i32
  store i32 %p2, ptr %s2
  %s3 = alloca i32
  store i32 %p3, ptr %s3
  %s4 = alloca i32
  %s5 = alloca i32
  %s6 = alloca i32
  %s7 = alloca i32
  %s8 = alloca i32
  %s9 = alloca i32
  %s10 = alloca i32
  %s11 = alloca i32
  %s12 = alloca i32
  %s13 = alloca i32
  %s14 = alloca i32
  %s15 = alloca i32
  %s16 = alloca i32
  %s17 = alloca i32
  %s18 = alloca i32
  %s19 = alloca i32
  %s20 = alloca i32
  %s21 = alloca i32
  %s22 = alloca i32
  %s23 = alloca i32
  %s24 = alloca i32
  %s25 = alloca i32
  %s26 = alloca i32
  %s27 = alloca i32
  %s28 = alloca i32
  %s29 = alloca i32
  %s30 = alloca i32
  %s31 = alloca i32
  %t0 = add i32 0, 8192
  %t1 = call i32 @dit_alloc(i32 %t0)
  store i32 %t1, ptr %s3
  %t2 = add i32 0, 0
  %t3 = add i32 0, 0
  store i32 %t3, ptr %s4
  %t4 = add i32 0, 0
  br label %Lwc_5
Lwc_5:
  %t6 = load i32, ptr %s4
  %t7 = add i32 0, 8192
  %t8 = icmp slt i32 %t6, %t7
  %t9 = zext i1 %t8 to i32
  %t10 = icmp ne i32 %t9, 0
  br i1 %t10, label %Lwb_5, label %Lwe_5
Lwb_5:
  %t11 = load i32, ptr %s4
  %t12 = add i32 0, 2
  %t13 = call ptr @dit_ptr(i32 %t11)
  store i32 %t12, ptr %t13, !tbaa !2
  %t14 = add i32 0, 0
  %t15 = load i32, ptr %s4
  %t16 = add i32 0, 1
  %t17 = add i32 %t15, %t16
  store i32 %t17, ptr %s4
  %t18 = add i32 0, 0
  br label %Lwc_5
Lwe_5:
  %t19 = add i32 0, 0
  %t20 = add i32 0, 1048576
  %t21 = load i32, ptr @dit_hp, !tbaa !1
  %t22 = add i32 %t21, %t20
  %t23 = add i32 %t22, 3
  call void @dit_ensure(i32 %t23)
  store i32 %t23, ptr @dit_hp
  %t24 = call ptr @dit_ptr(i32 %t21)
  store i32 %t20, ptr %t24, !tbaa !2
  %t25 = add i32 %t21, 1
  %t26 = add i32 0, 0
  %t27 = call ptr @dit_ptr(i32 %t25)
  store i32 %t26, ptr %t27, !tbaa !2
  %t28 = add i32 %t21, 2
  %t29 = add i32 %t21, 3
  %t30 = call ptr @dit_ptr(i32 %t28)
  store i32 %t29, ptr %t30, !tbaa !2
  store i32 %t21, ptr %s0
  %t31 = add i32 0, 0
  %t32 = call i32 @getchar()
  store i32 %t32, ptr %s1
  %t33 = add i32 0, 0
  br label %Lwc_34
Lwc_34:
  %t35 = load i32, ptr %s1
  %t36 = add i32 0, -1
  %t37 = icmp ne i32 %t35, %t36
  %t38 = zext i1 %t37 to i32
  %t39 = icmp ne i32 %t38, 0
  br i1 %t39, label %Lwb_34, label %Lwe_34
Lwb_34:
  %t40 = load i32, ptr %s0
  %t41 = load i32, ptr %s1
  call void @dit_dpush(i32 %t40, i32 %t41)
  %t42 = add i32 0, 0
  %t43 = call i32 @getchar()
  store i32 %t43, ptr %s1
  %t44 = add i32 0, 0
  br label %Lwc_34
Lwe_34:
  %t45 = add i32 0, 0
  %t46 = add i32 0, 8
  %t47 = call i32 @dit_alloc(i32 %t46)
  store i32 %t47, ptr %s2
  %t48 = add i32 0, 0
  %t49 = load i32, ptr %s2
  %t50 = load i32, ptr %s0
  %t51 = call ptr @dit_ptr(i32 %t49)
  store i32 %t50, ptr %t51, !tbaa !2
  %t52 = add i32 0, 0
  %t53 = load i32, ptr %s2
  %t54 = add i32 0, 0
  %t55 = add i32 %t53, 1
  %t56 = call ptr @dit_ptr(i32 %t55)
  store i32 %t54, ptr %t56, !tbaa !2
  %t57 = add i32 0, 0
  %t58 = load i32, ptr %s2
  %t59 = load i32, ptr %s0
  %t60 = add i32 %t59, 1
  %t61 = call ptr @dit_ptr(i32 %t60)
  %t62 = load i32, ptr %t61, !tbaa !2
  %t63 = add i32 %t58, 2
  %t64 = call ptr @dit_ptr(i32 %t63)
  store i32 %t62, ptr %t64, !tbaa !2
  %t65 = add i32 0, 0
  %t66 = load i32, ptr %s2
  %t67 = add i32 0, 0
  %t68 = add i32 %t66, 3
  %t69 = call ptr @dit_ptr(i32 %t68)
  store i32 %t67, ptr %t69, !tbaa !2
  %t70 = add i32 0, 0
  %t71 = load i32, ptr %s2
  %t72 = add i32 0, 0
  %t73 = add i32 %t71, 4
  %t74 = call ptr @dit_ptr(i32 %t73)
  store i32 %t72, ptr %t74, !tbaa !2
  %t75 = add i32 0, 0
  %t76 = load i32, ptr %s2
  %t77 = add i32 0, 0
  %t78 = add i32 %t76, 5
  %t79 = call ptr @dit_ptr(i32 %t78)
  store i32 %t77, ptr %t79, !tbaa !2
  %t80 = add i32 0, 0
  %t81 = load i32, ptr %s2
  %t82 = add i32 0, 0
  %t83 = add i32 %t81, 6
  %t84 = call ptr @dit_ptr(i32 %t83)
  store i32 %t82, ptr %t84, !tbaa !2
  %t85 = add i32 0, 0
  %t86 = load i32, ptr %s2
  %t87 = add i32 0, 0
  %t88 = add i32 %t86, 7
  %t89 = call ptr @dit_ptr(i32 %t88)
  store i32 %t87, ptr %t89, !tbaa !2
  %t90 = add i32 0, 0
  %t91 = add i32 0, 0
  store i32 %t91, ptr %s1
  %t92 = add i32 0, 0
  %t93 = add i32 0, 1
  store i32 %t93, ptr %s5
  %t94 = add i32 0, 0
  br label %Lwc_95
Lwc_95:
  %t96 = load i32, ptr %s1
  %t97 = load i32, ptr %s2
  %t98 = add i32 %t97, 2
  %t99 = call ptr @dit_ptr(i32 %t98)
  %t100 = load i32, ptr %t99, !tbaa !2
  %t101 = icmp slt i32 %t96, %t100
  %t102 = zext i1 %t101 to i32
  %t103 = icmp ne i32 %t102, 0
  br i1 %t103, label %Lwb_95, label %Lwe_95
Lwb_95:
  %t104 = load i32, ptr %s0
  %t105 = load i32, ptr %s1
  %t106 = add i32 %t104, 2
  %t107 = call ptr @dit_ptr(i32 %t106)
  %t108 = load i32, ptr %t107, !tbaa !2
  %t109 = add i32 %t108, %t105
  %t110 = call ptr @dit_ptr(i32 %t109)
  %t111 = load i32, ptr %t110, !tbaa !2
  store i32 %t111, ptr %s6
  %t112 = add i32 0, 0
  %t113 = load i32, ptr %s5
  %t114 = add i32 0, 1
  %t115 = icmp eq i32 %t113, %t114
  %t116 = zext i1 %t115 to i32
  %t117 = icmp ne i32 %t116, 0
  br i1 %t117, label %Lthen_117, label %Lelse_117
Lthen_117:
  %t118 = load i32, ptr %s6
  %t119 = add i32 0, 102
  %t120 = icmp eq i32 %t118, %t119
  %t121 = zext i1 %t120 to i32
  br label %Lend_117
Lelse_117:
  %t122 = add i32 0, 0
  %t123 = add i32 0, 1
  %t124 = icmp eq i32 %t122, %t123
  %t125 = zext i1 %t124 to i32
  br label %Lend_117
Lend_117:
  %t126 = phi i32 [ %t121, %Lthen_117 ], [ %t125, %Lelse_117 ]
  %t127 = icmp ne i32 %t126, 0
  br i1 %t127, label %Lthen_127, label %Lelse_127
Lthen_127:
  %t128 = load i32, ptr %s1
  %t129 = add i32 0, 1
  %t130 = add i32 %t128, %t129
  store i32 %t130, ptr %s1
  %t131 = add i32 0, 0
  %t132 = load i32, ptr %s1
  %t133 = load i32, ptr %s2
  %t134 = add i32 %t133, 2
  %t135 = call ptr @dit_ptr(i32 %t134)
  %t136 = load i32, ptr %t135, !tbaa !2
  %t137 = icmp slt i32 %t132, %t136
  %t138 = zext i1 %t137 to i32
  %t139 = icmp ne i32 %t138, 0
  br i1 %t139, label %Lthen_139, label %Lelse_139
Lthen_139:
  %t140 = load i32, ptr %s0
  %t141 = load i32, ptr %s1
  %t142 = add i32 %t140, 2
  %t143 = call ptr @dit_ptr(i32 %t142)
  %t144 = load i32, ptr %t143, !tbaa !2
  %t145 = add i32 %t144, %t141
  %t146 = call ptr @dit_ptr(i32 %t145)
  %t147 = load i32, ptr %t146, !tbaa !2
  %t148 = add i32 0, 47
  %t149 = icmp sgt i32 %t147, %t148
  %t150 = zext i1 %t149 to i32
  %t151 = icmp ne i32 %t150, 0
  br i1 %t151, label %Lthen_151, label %Lelse_151
Lthen_151:
  %t152 = load i32, ptr %s0
  %t153 = load i32, ptr %s1
  %t154 = add i32 %t152, 2
  %t155 = call ptr @dit_ptr(i32 %t154)
  %t156 = load i32, ptr %t155, !tbaa !2
  %t157 = add i32 %t156, %t153
  %t158 = call ptr @dit_ptr(i32 %t157)
  %t159 = load i32, ptr %t158, !tbaa !2
  %t160 = add i32 0, 58
  %t161 = icmp slt i32 %t159, %t160
  %t162 = zext i1 %t161 to i32
  br label %Lend_151
Lelse_151:
  %t163 = add i32 0, 0
  %t164 = add i32 0, 1
  %t165 = icmp eq i32 %t163, %t164
  %t166 = zext i1 %t165 to i32
  br label %Lend_151
Lend_151:
  %t167 = phi i32 [ %t162, %Lthen_151 ], [ %t166, %Lelse_151 ]
  br label %Lend_139
Lelse_139:
  %t168 = add i32 0, 0
  %t169 = add i32 0, 1
  %t170 = icmp eq i32 %t168, %t169
  %t171 = zext i1 %t170 to i32
  br label %Lend_139
Lend_139:
  %t172 = phi i32 [ %t167, %Lend_151 ], [ %t171, %Lelse_139 ]
  %t173 = icmp ne i32 %t172, 0
  br i1 %t173, label %Lthen_173, label %Lelse_173
Lthen_173:
  %t174 = add i32 0, 0
  store i32 %t174, ptr %s3
  %t175 = add i32 0, 0
  br label %Lwc_176
Lwc_176:
  %t177 = load i32, ptr %s1
  %t178 = load i32, ptr %s2
  %t179 = add i32 %t178, 2
  %t180 = call ptr @dit_ptr(i32 %t179)
  %t181 = load i32, ptr %t180, !tbaa !2
  %t182 = icmp slt i32 %t177, %t181
  %t183 = zext i1 %t182 to i32
  %t184 = icmp ne i32 %t183, 0
  br i1 %t184, label %Lthen_184, label %Lelse_184
Lthen_184:
  %t185 = load i32, ptr %s0
  %t186 = load i32, ptr %s1
  %t187 = add i32 %t185, 2
  %t188 = call ptr @dit_ptr(i32 %t187)
  %t189 = load i32, ptr %t188, !tbaa !2
  %t190 = add i32 %t189, %t186
  %t191 = call ptr @dit_ptr(i32 %t190)
  %t192 = load i32, ptr %t191, !tbaa !2
  %t193 = add i32 0, 47
  %t194 = icmp sgt i32 %t192, %t193
  %t195 = zext i1 %t194 to i32
  %t196 = icmp ne i32 %t195, 0
  br i1 %t196, label %Lthen_196, label %Lelse_196
Lthen_196:
  %t197 = load i32, ptr %s0
  %t198 = load i32, ptr %s1
  %t199 = add i32 %t197, 2
  %t200 = call ptr @dit_ptr(i32 %t199)
  %t201 = load i32, ptr %t200, !tbaa !2
  %t202 = add i32 %t201, %t198
  %t203 = call ptr @dit_ptr(i32 %t202)
  %t204 = load i32, ptr %t203, !tbaa !2
  %t205 = add i32 0, 58
  %t206 = icmp slt i32 %t204, %t205
  %t207 = zext i1 %t206 to i32
  br label %Lend_196
Lelse_196:
  %t208 = add i32 0, 0
  %t209 = add i32 0, 1
  %t210 = icmp eq i32 %t208, %t209
  %t211 = zext i1 %t210 to i32
  br label %Lend_196
Lend_196:
  %t212 = phi i32 [ %t207, %Lthen_196 ], [ %t211, %Lelse_196 ]
  br label %Lend_184
Lelse_184:
  %t213 = add i32 0, 0
  %t214 = add i32 0, 1
  %t215 = icmp eq i32 %t213, %t214
  %t216 = zext i1 %t215 to i32
  br label %Lend_184
Lend_184:
  %t217 = phi i32 [ %t212, %Lend_196 ], [ %t216, %Lelse_184 ]
  %t218 = icmp ne i32 %t217, 0
  br i1 %t218, label %Lwb_176, label %Lwe_176
Lwb_176:
  %t219 = load i32, ptr %s3
  %t220 = add i32 0, 10
  %t221 = mul i32 %t219, %t220
  %t222 = load i32, ptr %s0
  %t223 = load i32, ptr %s1
  %t224 = add i32 %t222, 2
  %t225 = call ptr @dit_ptr(i32 %t224)
  %t226 = load i32, ptr %t225, !tbaa !2
  %t227 = add i32 %t226, %t223
  %t228 = call ptr @dit_ptr(i32 %t227)
  %t229 = load i32, ptr %t228, !tbaa !2
  %t230 = add i32 0, 48
  %t231 = sub i32 %t229, %t230
  %t232 = add i32 %t221, %t231
  store i32 %t232, ptr %s3
  %t233 = add i32 0, 0
  %t234 = load i32, ptr %s1
  %t235 = add i32 0, 1
  %t236 = add i32 %t234, %t235
  store i32 %t236, ptr %s1
  %t237 = add i32 0, 0
  br label %Lwc_176
Lwe_176:
  %t238 = add i32 0, 0
  br label %Lwc_239
Lwc_239:
  %t240 = load i32, ptr %s1
  %t241 = load i32, ptr %s2
  %t242 = add i32 %t241, 2
  %t243 = call ptr @dit_ptr(i32 %t242)
  %t244 = load i32, ptr %t243, !tbaa !2
  %t245 = icmp slt i32 %t240, %t244
  %t246 = zext i1 %t245 to i32
  %t247 = icmp ne i32 %t246, 0
  br i1 %t247, label %Lthen_247, label %Lelse_247
Lthen_247:
  %t248 = load i32, ptr %s0
  %t249 = load i32, ptr %s1
  %t250 = add i32 %t248, 2
  %t251 = call ptr @dit_ptr(i32 %t250)
  %t252 = load i32, ptr %t251, !tbaa !2
  %t253 = add i32 %t252, %t249
  %t254 = call ptr @dit_ptr(i32 %t253)
  %t255 = load i32, ptr %t254, !tbaa !2
  %t256 = add i32 0, 32
  %t257 = icmp eq i32 %t255, %t256
  %t258 = zext i1 %t257 to i32
  br label %Lend_247
Lelse_247:
  %t259 = add i32 0, 0
  %t260 = add i32 0, 1
  %t261 = icmp eq i32 %t259, %t260
  %t262 = zext i1 %t261 to i32
  br label %Lend_247
Lend_247:
  %t263 = phi i32 [ %t258, %Lthen_247 ], [ %t262, %Lelse_247 ]
  %t264 = icmp ne i32 %t263, 0
  br i1 %t264, label %Lwb_239, label %Lwe_239
Lwb_239:
  %t265 = load i32, ptr %s1
  %t266 = add i32 0, 1
  %t267 = add i32 %t265, %t266
  store i32 %t267, ptr %s1
  %t268 = add i32 0, 0
  br label %Lwc_239
Lwe_239:
  %t269 = add i32 0, 0
  %t270 = add i32 0, 0
  store i32 %t270, ptr %s4
  %t271 = add i32 0, 0
  br label %Lwc_272
Lwc_272:
  %t273 = load i32, ptr %s1
  %t274 = load i32, ptr %s2
  %t275 = add i32 %t274, 2
  %t276 = call ptr @dit_ptr(i32 %t275)
  %t277 = load i32, ptr %t276, !tbaa !2
  %t278 = icmp slt i32 %t273, %t277
  %t279 = zext i1 %t278 to i32
  %t280 = icmp ne i32 %t279, 0
  br i1 %t280, label %Lthen_280, label %Lelse_280
Lthen_280:
  %t281 = load i32, ptr %s0
  %t282 = load i32, ptr %s1
  %t283 = add i32 %t281, 2
  %t284 = call ptr @dit_ptr(i32 %t283)
  %t285 = load i32, ptr %t284, !tbaa !2
  %t286 = add i32 %t285, %t282
  %t287 = call ptr @dit_ptr(i32 %t286)
  %t288 = load i32, ptr %t287, !tbaa !2
  %t289 = add i32 0, 62
  %t290 = icmp eq i32 %t288, %t289
  %t291 = zext i1 %t290 to i32
  %t292 = icmp ne i32 %t291, 0
  br i1 %t292, label %Lthen_292, label %Lelse_292
Lthen_292:
  %t293 = add i32 0, 0
  %t294 = add i32 0, 1
  %t295 = icmp eq i32 %t293, %t294
  %t296 = zext i1 %t295 to i32
  br label %Lend_292
Lelse_292:
  %t297 = load i32, ptr %s0
  %t298 = load i32, ptr %s1
  %t299 = add i32 %t297, 2
  %t300 = call ptr @dit_ptr(i32 %t299)
  %t301 = load i32, ptr %t300, !tbaa !2
  %t302 = add i32 %t301, %t298
  %t303 = call ptr @dit_ptr(i32 %t302)
  %t304 = load i32, ptr %t303, !tbaa !2
  %t305 = add i32 0, 10
  %t306 = icmp eq i32 %t304, %t305
  %t307 = zext i1 %t306 to i32
  %t308 = icmp ne i32 %t307, 0
  br i1 %t308, label %Lthen_308, label %Lelse_308
Lthen_308:
  %t309 = add i32 0, 0
  %t310 = add i32 0, 1
  %t311 = icmp eq i32 %t309, %t310
  %t312 = zext i1 %t311 to i32
  br label %Lend_308
Lelse_308:
  %t313 = add i32 0, 0
  %t314 = add i32 0, 0
  %t315 = icmp eq i32 %t313, %t314
  %t316 = zext i1 %t315 to i32
  br label %Lend_308
Lend_308:
  %t317 = phi i32 [ %t312, %Lthen_308 ], [ %t316, %Lelse_308 ]
  br label %Lend_292
Lend_292:
  %t318 = phi i32 [ %t296, %Lthen_292 ], [ %t317, %Lend_308 ]
  br label %Lend_280
Lelse_280:
  %t319 = add i32 0, 0
  %t320 = add i32 0, 1
  %t321 = icmp eq i32 %t319, %t320
  %t322 = zext i1 %t321 to i32
  br label %Lend_280
Lend_280:
  %t323 = phi i32 [ %t318, %Lend_292 ], [ %t322, %Lelse_280 ]
  %t324 = icmp ne i32 %t323, 0
  br i1 %t324, label %Lwb_272, label %Lwe_272
Lwb_272:
  %t325 = load i32, ptr %s0
  %t326 = load i32, ptr %s1
  %t327 = add i32 %t325, 2
  %t328 = call ptr @dit_ptr(i32 %t327)
  %t329 = load i32, ptr %t328, !tbaa !2
  %t330 = add i32 %t329, %t326
  %t331 = call ptr @dit_ptr(i32 %t330)
  %t332 = load i32, ptr %t331, !tbaa !2
  %t333 = add i32 0, 32
  %t334 = icmp eq i32 %t332, %t333
  %t335 = zext i1 %t334 to i32
  %t336 = icmp ne i32 %t335, 0
  br i1 %t336, label %Lthen_336, label %Lelse_336
Lthen_336:
  %t337 = load i32, ptr %s4
  br label %Lend_336
Lelse_336:
  %t338 = load i32, ptr %s4
  %t339 = add i32 0, 1
  %t340 = add i32 %t338, %t339
  br label %Lend_336
Lend_336:
  %t341 = phi i32 [ %t337, %Lthen_336 ], [ %t340, %Lelse_336 ]
  store i32 %t341, ptr %s4
  %t342 = add i32 0, 0
  %t343 = load i32, ptr %s1
  %t344 = add i32 0, 1
  %t345 = add i32 %t343, %t344
  store i32 %t345, ptr %s1
  %t346 = add i32 0, 0
  br label %Lwc_272
Lwe_272:
  %t347 = add i32 0, 0
  %t348 = load i32, ptr %s1
  %t349 = load i32, ptr %s2
  %t350 = add i32 %t349, 2
  %t351 = call ptr @dit_ptr(i32 %t350)
  %t352 = load i32, ptr %t351, !tbaa !2
  %t353 = icmp slt i32 %t348, %t352
  %t354 = zext i1 %t353 to i32
  %t355 = icmp ne i32 %t354, 0
  br i1 %t355, label %Lthen_355, label %Lelse_355
Lthen_355:
  %t356 = load i32, ptr %s0
  %t357 = load i32, ptr %s1
  %t358 = add i32 %t356, 2
  %t359 = call ptr @dit_ptr(i32 %t358)
  %t360 = load i32, ptr %t359, !tbaa !2
  %t361 = add i32 %t360, %t357
  %t362 = call ptr @dit_ptr(i32 %t361)
  %t363 = load i32, ptr %t362, !tbaa !2
  %t364 = add i32 0, 62
  %t365 = icmp eq i32 %t363, %t364
  %t366 = zext i1 %t365 to i32
  br label %Lend_355
Lelse_355:
  %t367 = add i32 0, 0
  %t368 = add i32 0, 1
  %t369 = icmp eq i32 %t367, %t368
  %t370 = zext i1 %t369 to i32
  br label %Lend_355
Lend_355:
  %t371 = phi i32 [ %t366, %Lthen_355 ], [ %t370, %Lelse_355 ]
  %t372 = icmp ne i32 %t371, 0
  br i1 %t372, label %Lthen_372, label %Lelse_372
Lthen_372:
  %t373 = load i32, ptr %s3
  %t374 = add i32 0, 8192
  %t375 = icmp slt i32 %t373, %t374
  %t376 = zext i1 %t375 to i32
  %t377 = icmp ne i32 %t376, 0
  br i1 %t377, label %Lthen_377, label %Lelse_377
Lthen_377:
  %t378 = load i32, ptr %s4
  %t379 = add i32 0, 5
  %t380 = icmp slt i32 %t378, %t379
  %t381 = zext i1 %t380 to i32
  br label %Lend_377
Lelse_377:
  %t382 = add i32 0, 0
  %t383 = add i32 0, 1
  %t384 = icmp eq i32 %t382, %t383
  %t385 = zext i1 %t384 to i32
  br label %Lend_377
Lend_377:
  %t386 = phi i32 [ %t381, %Lthen_377 ], [ %t385, %Lelse_377 ]
  %t387 = icmp ne i32 %t386, 0
  br i1 %t387, label %Lthen_387, label %Lelse_387
Lthen_387:
  %t388 = load i32, ptr %s3
  %t389 = load i32, ptr %s4
  %t390 = call ptr @dit_ptr(i32 %t388)
  store i32 %t389, ptr %t390, !tbaa !2
  %t391 = add i32 0, 0
  br label %Lend_387
Lelse_387:
  %t392 = add i32 0, 0
  br label %Lend_387
Lend_387:
  %t393 = phi i32 [ %t391, %Lthen_387 ], [ %t392, %Lelse_387 ]
  br label %Lend_372
Lelse_372:
  %t394 = add i32 0, 0
  br label %Lend_372
Lend_372:
  %t395 = phi i32 [ %t393, %Lend_387 ], [ %t394, %Lelse_372 ]
  br label %Lend_173
Lelse_173:
  %t396 = add i32 0, 0
  br label %Lend_173
Lend_173:
  %t397 = phi i32 [ %t395, %Lend_372 ], [ %t396, %Lelse_173 ]
  %t398 = add i32 0, 0
  store i32 %t398, ptr %s5
  %t399 = add i32 0, 0
  br label %Lend_127
Lelse_127:
  %t400 = load i32, ptr %s6
  %t401 = add i32 0, 10
  %t402 = icmp eq i32 %t400, %t401
  %t403 = zext i1 %t402 to i32
  store i32 %t403, ptr %s5
  %t404 = add i32 0, 0
  %t405 = load i32, ptr %s1
  %t406 = add i32 0, 1
  %t407 = add i32 %t405, %t406
  store i32 %t407, ptr %s1
  %t408 = add i32 0, 0
  br label %Lend_127
Lend_127:
  %t409 = phi i32 [ %t399, %Lend_173 ], [ %t408, %Lelse_127 ]
  br label %Lwc_95
Lwe_95:
  %t410 = add i32 0, 0
  %t411 = add i32 0, 0
  store i32 %t411, ptr %s7
  %t412 = add i32 0, 0
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 91)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 120)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 93)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 122)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 122)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 91)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 120)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 93)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 122)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 122)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 91)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 120)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 56)
  call i32 @putchar(i32 93)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 34)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 92)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 34)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 119)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 91)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 120)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 56)
  call i32 @putchar(i32 93)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 34)
  call i32 @putchar(i32 119)
  call i32 @putchar(i32 92)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 34)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 33)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 33)
  call i32 @putchar(i32 123)
  call i32 @putchar(i32 33)
  call i32 @putchar(i32 34)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 34)
  call i32 @putchar(i32 125)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 33)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 33)
  call i32 @putchar(i32 123)
  call i32 @putchar(i32 33)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 33)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 125)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 33)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 33)
  call i32 @putchar(i32 123)
  call i32 @putchar(i32 33)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 33)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 125)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 33)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 33)
  call i32 @putchar(i32 123)
  call i32 @putchar(i32 33)
  call i32 @putchar(i32 34)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 34)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 33)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 125)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 33)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 33)
  call i32 @putchar(i32 123)
  call i32 @putchar(i32 33)
  call i32 @putchar(i32 34)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 34)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 33)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 125)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 120)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 107)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 107)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 107)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 46)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 123)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 125)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 46)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 46)
  call i32 @putchar(i32 119)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 46)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 119)
  call i32 @putchar(i32 46)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 123)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 125)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 46)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 46)
  call i32 @putchar(i32 119)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 46)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 119)
  call i32 @putchar(i32 46)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 123)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 125)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 46)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 46)
  call i32 @putchar(i32 119)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 46)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 119)
  call i32 @putchar(i32 46)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 46)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 113)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 46)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 123)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 121)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 55)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 55)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 56)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 107)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 107)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 33)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 33)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 107)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 107)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 119)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 119)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 122)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 113)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 122)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 53)
  call i32 @putchar(i32 53)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 91)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 119)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 93)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 91)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 93)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 55)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 55)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 56)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 55)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 55)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 56)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 122)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 120)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 33)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 33)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 113)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 107)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 121)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 121)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 107)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 107)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 91)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 93)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 91)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 93)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 113)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 33)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 33)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 33)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 33)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 120)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 125)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 120)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 119)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 121)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 123)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 121)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 33)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 33)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 122)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 113)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 122)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 107)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 53)
  call i32 @putchar(i32 53)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 107)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 107)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 33)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 33)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 120)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 107)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 120)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 107)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 33)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 33)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 120)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 125)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 123)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 121)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 107)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 120)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 107)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 33)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 33)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 122)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 120)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 122)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 120)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 55)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 55)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 56)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 119)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 119)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 33)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 33)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 125)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 123)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 113)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 113)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 56)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 125)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 123)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 53)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 91)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 93)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 91)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 93)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 125)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 123)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 123)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 125)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 46)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 46)
  call i32 @putchar(i32 119)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 46)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 119)
  call i32 @putchar(i32 46)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 120)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 123)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 125)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 107)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 46)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 107)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 120)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 123)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 125)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 125)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 123)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 123)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 125)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 46)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 46)
  call i32 @putchar(i32 119)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 46)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 119)
  call i32 @putchar(i32 46)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 120)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 123)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 125)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 107)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 46)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 107)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 120)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 123)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 125)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 125)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 123)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 123)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 125)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 46)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 46)
  call i32 @putchar(i32 119)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 46)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 119)
  call i32 @putchar(i32 46)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 120)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 123)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 125)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 107)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 46)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 107)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 120)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 123)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 125)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 125)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 123)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 122)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 113)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 122)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 107)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 46)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 107)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 125)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 119)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 123)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 121)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 122)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 113)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 122)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 33)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 33)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 113)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 121)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 33)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 33)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 33)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 33)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 121)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 91)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 121)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 93)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 91)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 121)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 93)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 121)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 121)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 33)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 33)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 33)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 33)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 33)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 33)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 33)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 33)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 125)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 119)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 121)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 123)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 121)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 33)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 33)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 33)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 33)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 33)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 33)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 119)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 119)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 119)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 33)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 33)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 91)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 121)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 93)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 91)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 119)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 93)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 119)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 119)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 119)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 119)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 33)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 33)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 33)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 33)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 125)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 123)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 122)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 113)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 122)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 107)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 120)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 107)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 120)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 120)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 120)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 113)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 113)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 125)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 123)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 121)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 33)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 33)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 122)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 113)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 122)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 53)
  call i32 @putchar(i32 53)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 113)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 107)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 107)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 113)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 107)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 107)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 113)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 113)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 46)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 113)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 46)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 113)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 55)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 113)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 55)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 55)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 55)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 55)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 122)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 120)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 113)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 107)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 107)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 113)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 107)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 107)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 113)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 53)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 107)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 53)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 107)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 53)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 113)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 53)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 53)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 53)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 53)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 53)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 53)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 120)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 125)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 56)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 123)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 121)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 107)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 107)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 33)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 33)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 122)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 113)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 122)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 107)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 53)
  call i32 @putchar(i32 53)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 107)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 107)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 33)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 33)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 122)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 120)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 122)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 120)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 122)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 120)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 120)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 120)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 107)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 120)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 107)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 33)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 33)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 56)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 120)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 113)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 56)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 56)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 56)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 122)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 120)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 56)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 125)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 107)
  call i32 @putchar(i32 113)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 123)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 45)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 125)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 123)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 45)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 125)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 123)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 125)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 123)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 125)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 123)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 121)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 107)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 107)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 91)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 120)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 56)
  call i32 @putchar(i32 93)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 91)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 120)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 56)
  call i32 @putchar(i32 93)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 122)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 122)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 56)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 53)
  call i32 @putchar(i32 53)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 56)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 53)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 56)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 56)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 56)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 107)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 107)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 45)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 45)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 125)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 123)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 121)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 107)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 91)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 120)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 56)
  call i32 @putchar(i32 93)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 91)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 120)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 56)
  call i32 @putchar(i32 93)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 122)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 122)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 107)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 107)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 45)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 125)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 120)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 123)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 121)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 120)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 122)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 122)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 120)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 57)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 120)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 57)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 120)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 91)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 57)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 120)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 56)
  call i32 @putchar(i32 93)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 120)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 122)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 120)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 120)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 120)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 91)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 93)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 91)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 121)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 93)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 121)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 121)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 56)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 56)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 122)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 122)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 120)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 56)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 120)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 120)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 122)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 33)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 33)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 125)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 123)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 121)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 122)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 122)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 57)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 57)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 91)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 57)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 120)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 56)
  call i32 @putchar(i32 93)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 91)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 93)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 91)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 121)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 93)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 121)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 121)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 120)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 120)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 33)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 33)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 56)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 56)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 56)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 122)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 120)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 56)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 125)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 123)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 125)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 107)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 123)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 107)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 125)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 113)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 123)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 122)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 120)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 56)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 125)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 120)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 107)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 123)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 121)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 120)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 107)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 120)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 107)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 91)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 120)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 93)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 120)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 107)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 113)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 107)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 107)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 91)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 120)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 93)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 107)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 113)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 107)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 107)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 91)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 120)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 93)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 107)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 113)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 107)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 120)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 107)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 125)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 120)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 123)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 120)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 107)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 120)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 107)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 91)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 120)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 93)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 120)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 125)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 123)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 107)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 107)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 120)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 91)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 120)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 93)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 125)
  call i32 @putchar(i32 10)
  %t413 = add i32 0, 0
  br label %Lwc_414
Lwc_414:
  %t415 = load i32, ptr %s2
  %t416 = add i32 %t415, 1
  %t417 = call ptr @dit_ptr(i32 %t416)
  %t418 = load i32, ptr %t417, !tbaa !2
  %t419 = load i32, ptr %s2
  %t420 = add i32 %t419, 2
  %t421 = call ptr @dit_ptr(i32 %t420)
  %t422 = load i32, ptr %t421, !tbaa !2
  %t423 = icmp slt i32 %t418, %t422
  %t424 = zext i1 %t423 to i32
  %t425 = icmp ne i32 %t424, 0
  br i1 %t425, label %Lthen_425, label %Lelse_425
Lthen_425:
  %t426 = load i32, ptr %s2
  %t427 = call ptr @dit_ptr(i32 %t426)
  %t428 = load i32, ptr %t427, !tbaa !2
  %t429 = load i32, ptr %s2
  %t430 = add i32 %t429, 1
  %t431 = call ptr @dit_ptr(i32 %t430)
  %t432 = load i32, ptr %t431, !tbaa !2
  %t433 = add i32 %t428, 2
  %t434 = call ptr @dit_ptr(i32 %t433)
  %t435 = load i32, ptr %t434, !tbaa !2
  %t436 = add i32 %t435, %t432
  %t437 = call ptr @dit_ptr(i32 %t436)
  %t438 = load i32, ptr %t437, !tbaa !2
  %t439 = add i32 0, 102
  %t440 = icmp ne i32 %t438, %t439
  %t441 = zext i1 %t440 to i32
  br label %Lend_425
Lelse_425:
  %t442 = add i32 0, 0
  %t443 = add i32 0, 1
  %t444 = icmp eq i32 %t442, %t443
  %t445 = zext i1 %t444 to i32
  br label %Lend_425
Lend_425:
  %t446 = phi i32 [ %t441, %Lthen_425 ], [ %t445, %Lelse_425 ]
  %t447 = icmp ne i32 %t446, 0
  br i1 %t447, label %Lwb_414, label %Lwe_414
Lwb_414:
  %t448 = load i32, ptr %s2
  %t449 = call ptr @dit_ptr(i32 %t448)
  %t450 = load i32, ptr %t449, !tbaa !2
  %t451 = load i32, ptr %s2
  %t452 = add i32 %t451, 1
  %t453 = call ptr @dit_ptr(i32 %t452)
  %t454 = load i32, ptr %t453, !tbaa !2
  %t455 = add i32 %t450, 2
  %t456 = call ptr @dit_ptr(i32 %t455)
  %t457 = load i32, ptr %t456, !tbaa !2
  %t458 = add i32 %t457, %t454
  %t459 = call ptr @dit_ptr(i32 %t458)
  %t460 = load i32, ptr %t459, !tbaa !2
  %t461 = add i32 0, 88
  %t462 = icmp eq i32 %t460, %t461
  %t463 = zext i1 %t462 to i32
  %t464 = icmp ne i32 %t463, 0
  br i1 %t464, label %Lthen_464, label %Lelse_464
Lthen_464:
  %t465 = load i32, ptr %s2
  %t466 = load i32, ptr %s2
  %t467 = add i32 %t466, 1
  %t468 = call ptr @dit_ptr(i32 %t467)
  %t469 = load i32, ptr %t468, !tbaa !2
  %t470 = add i32 0, 1
  %t471 = add i32 %t469, %t470
  %t472 = add i32 %t465, 1
  %t473 = call ptr @dit_ptr(i32 %t472)
  store i32 %t471, ptr %t473, !tbaa !2
  %t474 = add i32 0, 0
  br label %Lwc_475
Lwc_475:
  %t476 = load i32, ptr %s2
  %t477 = add i32 %t476, 1
  %t478 = call ptr @dit_ptr(i32 %t477)
  %t479 = load i32, ptr %t478, !tbaa !2
  %t480 = load i32, ptr %s2
  %t481 = add i32 %t480, 2
  %t482 = call ptr @dit_ptr(i32 %t481)
  %t483 = load i32, ptr %t482, !tbaa !2
  %t484 = icmp slt i32 %t479, %t483
  %t485 = zext i1 %t484 to i32
  %t486 = icmp ne i32 %t485, 0
  br i1 %t486, label %Lthen_486, label %Lelse_486
Lthen_486:
  %t487 = load i32, ptr %s2
  %t488 = call ptr @dit_ptr(i32 %t487)
  %t489 = load i32, ptr %t488, !tbaa !2
  %t490 = load i32, ptr %s2
  %t491 = add i32 %t490, 1
  %t492 = call ptr @dit_ptr(i32 %t491)
  %t493 = load i32, ptr %t492, !tbaa !2
  %t494 = add i32 %t489, 2
  %t495 = call ptr @dit_ptr(i32 %t494)
  %t496 = load i32, ptr %t495, !tbaa !2
  %t497 = add i32 %t496, %t493
  %t498 = call ptr @dit_ptr(i32 %t497)
  %t499 = load i32, ptr %t498, !tbaa !2
  %t500 = add i32 0, 32
  %t501 = icmp eq i32 %t499, %t500
  %t502 = zext i1 %t501 to i32
  br label %Lend_486
Lelse_486:
  %t503 = add i32 0, 0
  %t504 = add i32 0, 1
  %t505 = icmp eq i32 %t503, %t504
  %t506 = zext i1 %t505 to i32
  br label %Lend_486
Lend_486:
  %t507 = phi i32 [ %t502, %Lthen_486 ], [ %t506, %Lelse_486 ]
  %t508 = icmp ne i32 %t507, 0
  br i1 %t508, label %Lwb_475, label %Lwe_475
Lwb_475:
  %t509 = load i32, ptr %s2
  %t510 = load i32, ptr %s2
  %t511 = add i32 %t510, 1
  %t512 = call ptr @dit_ptr(i32 %t511)
  %t513 = load i32, ptr %t512, !tbaa !2
  %t514 = add i32 0, 1
  %t515 = add i32 %t513, %t514
  %t516 = add i32 %t509, 1
  %t517 = call ptr @dit_ptr(i32 %t516)
  store i32 %t515, ptr %t517, !tbaa !2
  %t518 = add i32 0, 0
  br label %Lwc_475
Lwe_475:
  %t519 = add i32 0, 0
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  %t520 = add i32 0, 0
  br label %Lwc_521
Lwc_521:
  %t522 = load i32, ptr %s2
  %t523 = add i32 %t522, 1
  %t524 = call ptr @dit_ptr(i32 %t523)
  %t525 = load i32, ptr %t524, !tbaa !2
  %t526 = load i32, ptr %s2
  %t527 = add i32 %t526, 2
  %t528 = call ptr @dit_ptr(i32 %t527)
  %t529 = load i32, ptr %t528, !tbaa !2
  %t530 = icmp slt i32 %t525, %t529
  %t531 = zext i1 %t530 to i32
  %t532 = icmp ne i32 %t531, 0
  br i1 %t532, label %Lthen_532, label %Lelse_532
Lthen_532:
  %t533 = load i32, ptr %s2
  %t534 = call ptr @dit_ptr(i32 %t533)
  %t535 = load i32, ptr %t534, !tbaa !2
  %t536 = load i32, ptr %s2
  %t537 = add i32 %t536, 1
  %t538 = call ptr @dit_ptr(i32 %t537)
  %t539 = load i32, ptr %t538, !tbaa !2
  %t540 = add i32 %t535, 2
  %t541 = call ptr @dit_ptr(i32 %t540)
  %t542 = load i32, ptr %t541, !tbaa !2
  %t543 = add i32 %t542, %t539
  %t544 = call ptr @dit_ptr(i32 %t543)
  %t545 = load i32, ptr %t544, !tbaa !2
  %t546 = add i32 0, 32
  %t547 = icmp eq i32 %t545, %t546
  %t548 = zext i1 %t547 to i32
  %t549 = icmp ne i32 %t548, 0
  br i1 %t549, label %Lthen_549, label %Lelse_549
Lthen_549:
  %t550 = add i32 0, 0
  br label %Lend_549
Lelse_549:
  %t551 = load i32, ptr %s2
  %t552 = call ptr @dit_ptr(i32 %t551)
  %t553 = load i32, ptr %t552, !tbaa !2
  %t554 = load i32, ptr %s2
  %t555 = add i32 %t554, 1
  %t556 = call ptr @dit_ptr(i32 %t555)
  %t557 = load i32, ptr %t556, !tbaa !2
  %t558 = add i32 %t553, 2
  %t559 = call ptr @dit_ptr(i32 %t558)
  %t560 = load i32, ptr %t559, !tbaa !2
  %t561 = add i32 %t560, %t557
  %t562 = call ptr @dit_ptr(i32 %t561)
  %t563 = load i32, ptr %t562, !tbaa !2
  %t564 = add i32 0, 10
  %t565 = icmp eq i32 %t563, %t564
  %t566 = zext i1 %t565 to i32
  %t567 = icmp ne i32 %t566, 0
  br i1 %t567, label %Lthen_567, label %Lelse_567
Lthen_567:
  %t568 = add i32 0, 0
  br label %Lend_567
Lelse_567:
  %t569 = add i32 0, 1
  br label %Lend_567
Lend_567:
  %t570 = phi i32 [ %t568, %Lthen_567 ], [ %t569, %Lelse_567 ]
  br label %Lend_549
Lend_549:
  %t571 = phi i32 [ %t550, %Lthen_549 ], [ %t570, %Lend_567 ]
  br label %Lend_532
Lelse_532:
  %t572 = add i32 0, 0
  br label %Lend_532
Lend_532:
  %t573 = phi i32 [ %t571, %Lend_549 ], [ %t572, %Lelse_532 ]
  %t574 = icmp ne i32 %t573, 0
  br i1 %t574, label %Lwb_521, label %Lwe_521
Lwb_521:
  %t575 = load i32, ptr %s2
  %t576 = call ptr @dit_ptr(i32 %t575)
  %t577 = load i32, ptr %t576, !tbaa !2
  %t578 = load i32, ptr %s2
  %t579 = add i32 %t578, 1
  %t580 = call ptr @dit_ptr(i32 %t579)
  %t581 = load i32, ptr %t580, !tbaa !2
  %t582 = add i32 %t577, 2
  %t583 = call ptr @dit_ptr(i32 %t582)
  %t584 = load i32, ptr %t583, !tbaa !2
  %t585 = add i32 %t584, %t581
  %t586 = call ptr @dit_ptr(i32 %t585)
  %t587 = load i32, ptr %t586, !tbaa !2
  call i32 @putchar(i32 %t587)
  %t588 = add i32 0, 0
  %t589 = load i32, ptr %s2
  %t590 = load i32, ptr %s2
  %t591 = add i32 %t590, 1
  %t592 = call ptr @dit_ptr(i32 %t591)
  %t593 = load i32, ptr %t592, !tbaa !2
  %t594 = add i32 0, 1
  %t595 = add i32 %t593, %t594
  %t596 = add i32 %t589, 1
  %t597 = call ptr @dit_ptr(i32 %t596)
  store i32 %t595, ptr %t597, !tbaa !2
  %t598 = add i32 0, 0
  br label %Lwc_521
Lwe_521:
  %t599 = add i32 0, 0
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 46)
  call i32 @putchar(i32 46)
  call i32 @putchar(i32 46)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t600 = add i32 0, 0
  br label %Lend_464
Lelse_464:
  %t601 = load i32, ptr %s2
  %t602 = load i32, ptr %s2
  %t603 = add i32 %t602, 1
  %t604 = call ptr @dit_ptr(i32 %t603)
  %t605 = load i32, ptr %t604, !tbaa !2
  %t606 = add i32 0, 1
  %t607 = add i32 %t605, %t606
  %t608 = add i32 %t601, 1
  %t609 = call ptr @dit_ptr(i32 %t608)
  store i32 %t607, ptr %t609, !tbaa !2
  %t610 = add i32 0, 0
  br label %Lend_464
Lend_464:
  %t611 = phi i32 [ %t600, %Lwe_521 ], [ %t610, %Lelse_464 ]
  br label %Lwc_414
Lwe_414:
  %t612 = add i32 0, 0
  br label %Lwc_613
Lwc_613:
  %t614 = load i32, ptr %s2
  %t615 = add i32 %t614, 1
  %t616 = call ptr @dit_ptr(i32 %t615)
  %t617 = load i32, ptr %t616, !tbaa !2
  %t618 = load i32, ptr %s2
  %t619 = add i32 %t618, 2
  %t620 = call ptr @dit_ptr(i32 %t619)
  %t621 = load i32, ptr %t620, !tbaa !2
  %t622 = icmp slt i32 %t617, %t621
  %t623 = zext i1 %t622 to i32
  %t624 = icmp ne i32 %t623, 0
  br i1 %t624, label %Lwb_613, label %Lwe_613
Lwb_613:
  %t625 = load i32, ptr %s2
  %t626 = load i32, ptr %s2
  %t627 = add i32 %t626, 1
  %t628 = call ptr @dit_ptr(i32 %t627)
  %t629 = load i32, ptr %t628, !tbaa !2
  %t630 = add i32 0, 1
  %t631 = add i32 %t629, %t630
  %t632 = add i32 %t625, 1
  %t633 = call ptr @dit_ptr(i32 %t632)
  store i32 %t631, ptr %t633, !tbaa !2
  %t634 = add i32 0, 0
  %t635 = add i32 0, 0
  store i32 %t635, ptr %s3
  %t636 = add i32 0, 0
  br label %Lwc_637
Lwc_637:
  %t638 = load i32, ptr %s2
  %t639 = add i32 %t638, 1
  %t640 = call ptr @dit_ptr(i32 %t639)
  %t641 = load i32, ptr %t640, !tbaa !2
  %t642 = load i32, ptr %s2
  %t643 = add i32 %t642, 2
  %t644 = call ptr @dit_ptr(i32 %t643)
  %t645 = load i32, ptr %t644, !tbaa !2
  %t646 = icmp slt i32 %t641, %t645
  %t647 = zext i1 %t646 to i32
  %t648 = icmp ne i32 %t647, 0
  br i1 %t648, label %Lthen_648, label %Lelse_648
Lthen_648:
  %t649 = load i32, ptr %s2
  %t650 = call ptr @dit_ptr(i32 %t649)
  %t651 = load i32, ptr %t650, !tbaa !2
  %t652 = load i32, ptr %s2
  %t653 = add i32 %t652, 1
  %t654 = call ptr @dit_ptr(i32 %t653)
  %t655 = load i32, ptr %t654, !tbaa !2
  %t656 = add i32 %t651, 2
  %t657 = call ptr @dit_ptr(i32 %t656)
  %t658 = load i32, ptr %t657, !tbaa !2
  %t659 = add i32 %t658, %t655
  %t660 = call ptr @dit_ptr(i32 %t659)
  %t661 = load i32, ptr %t660, !tbaa !2
  %t662 = add i32 0, 47
  %t663 = icmp sgt i32 %t661, %t662
  %t664 = zext i1 %t663 to i32
  %t665 = icmp ne i32 %t664, 0
  br i1 %t665, label %Lthen_665, label %Lelse_665
Lthen_665:
  %t666 = load i32, ptr %s2
  %t667 = call ptr @dit_ptr(i32 %t666)
  %t668 = load i32, ptr %t667, !tbaa !2
  %t669 = load i32, ptr %s2
  %t670 = add i32 %t669, 1
  %t671 = call ptr @dit_ptr(i32 %t670)
  %t672 = load i32, ptr %t671, !tbaa !2
  %t673 = add i32 %t668, 2
  %t674 = call ptr @dit_ptr(i32 %t673)
  %t675 = load i32, ptr %t674, !tbaa !2
  %t676 = add i32 %t675, %t672
  %t677 = call ptr @dit_ptr(i32 %t676)
  %t678 = load i32, ptr %t677, !tbaa !2
  %t679 = add i32 0, 58
  %t680 = icmp slt i32 %t678, %t679
  %t681 = zext i1 %t680 to i32
  br label %Lend_665
Lelse_665:
  %t682 = add i32 0, 0
  %t683 = add i32 0, 1
  %t684 = icmp eq i32 %t682, %t683
  %t685 = zext i1 %t684 to i32
  br label %Lend_665
Lend_665:
  %t686 = phi i32 [ %t681, %Lthen_665 ], [ %t685, %Lelse_665 ]
  br label %Lend_648
Lelse_648:
  %t687 = add i32 0, 0
  %t688 = add i32 0, 1
  %t689 = icmp eq i32 %t687, %t688
  %t690 = zext i1 %t689 to i32
  br label %Lend_648
Lend_648:
  %t691 = phi i32 [ %t686, %Lend_665 ], [ %t690, %Lelse_648 ]
  %t692 = icmp ne i32 %t691, 0
  br i1 %t692, label %Lwb_637, label %Lwe_637
Lwb_637:
  %t693 = load i32, ptr %s3
  %t694 = add i32 0, 10
  %t695 = mul i32 %t693, %t694
  %t696 = load i32, ptr %s2
  %t697 = call ptr @dit_ptr(i32 %t696)
  %t698 = load i32, ptr %t697, !tbaa !2
  %t699 = load i32, ptr %s2
  %t700 = add i32 %t699, 1
  %t701 = call ptr @dit_ptr(i32 %t700)
  %t702 = load i32, ptr %t701, !tbaa !2
  %t703 = add i32 %t698, 2
  %t704 = call ptr @dit_ptr(i32 %t703)
  %t705 = load i32, ptr %t704, !tbaa !2
  %t706 = add i32 %t705, %t702
  %t707 = call ptr @dit_ptr(i32 %t706)
  %t708 = load i32, ptr %t707, !tbaa !2
  %t709 = add i32 0, 48
  %t710 = sub i32 %t708, %t709
  %t711 = add i32 %t695, %t710
  store i32 %t711, ptr %s3
  %t712 = add i32 0, 0
  %t713 = load i32, ptr %s2
  %t714 = load i32, ptr %s2
  %t715 = add i32 %t714, 1
  %t716 = call ptr @dit_ptr(i32 %t715)
  %t717 = load i32, ptr %t716, !tbaa !2
  %t718 = add i32 0, 1
  %t719 = add i32 %t717, %t718
  %t720 = add i32 %t713, 1
  %t721 = call ptr @dit_ptr(i32 %t720)
  store i32 %t719, ptr %t721, !tbaa !2
  %t722 = add i32 0, 0
  br label %Lwc_637
Lwe_637:
  %t723 = add i32 0, 0
  br label %Lwc_724
Lwc_724:
  %t725 = load i32, ptr %s2
  %t726 = add i32 %t725, 1
  %t727 = call ptr @dit_ptr(i32 %t726)
  %t728 = load i32, ptr %t727, !tbaa !2
  %t729 = load i32, ptr %s2
  %t730 = add i32 %t729, 2
  %t731 = call ptr @dit_ptr(i32 %t730)
  %t732 = load i32, ptr %t731, !tbaa !2
  %t733 = icmp slt i32 %t728, %t732
  %t734 = zext i1 %t733 to i32
  %t735 = icmp ne i32 %t734, 0
  br i1 %t735, label %Lthen_735, label %Lelse_735
Lthen_735:
  %t736 = load i32, ptr %s2
  %t737 = call ptr @dit_ptr(i32 %t736)
  %t738 = load i32, ptr %t737, !tbaa !2
  %t739 = load i32, ptr %s2
  %t740 = add i32 %t739, 1
  %t741 = call ptr @dit_ptr(i32 %t740)
  %t742 = load i32, ptr %t741, !tbaa !2
  %t743 = add i32 %t738, 2
  %t744 = call ptr @dit_ptr(i32 %t743)
  %t745 = load i32, ptr %t744, !tbaa !2
  %t746 = add i32 %t745, %t742
  %t747 = call ptr @dit_ptr(i32 %t746)
  %t748 = load i32, ptr %t747, !tbaa !2
  %t749 = add i32 0, 62
  %t750 = icmp ne i32 %t748, %t749
  %t751 = zext i1 %t750 to i32
  br label %Lend_735
Lelse_735:
  %t752 = add i32 0, 0
  %t753 = add i32 0, 1
  %t754 = icmp eq i32 %t752, %t753
  %t755 = zext i1 %t754 to i32
  br label %Lend_735
Lend_735:
  %t756 = phi i32 [ %t751, %Lthen_735 ], [ %t755, %Lelse_735 ]
  %t757 = icmp ne i32 %t756, 0
  br i1 %t757, label %Lwb_724, label %Lwe_724
Lwb_724:
  %t758 = load i32, ptr %s2
  %t759 = load i32, ptr %s2
  %t760 = add i32 %t759, 1
  %t761 = call ptr @dit_ptr(i32 %t760)
  %t762 = load i32, ptr %t761, !tbaa !2
  %t763 = add i32 0, 1
  %t764 = add i32 %t762, %t763
  %t765 = add i32 %t758, 1
  %t766 = call ptr @dit_ptr(i32 %t765)
  store i32 %t764, ptr %t766, !tbaa !2
  %t767 = add i32 0, 0
  br label %Lwc_724
Lwe_724:
  %t768 = add i32 0, 0
  %t769 = load i32, ptr %s0
  %t770 = load i32, ptr %s2
  %t771 = add i32 %t770, 1
  %t772 = call ptr @dit_ptr(i32 %t771)
  %t773 = load i32, ptr %t772, !tbaa !2
  %t774 = add i32 0, 1
  %t775 = add i32 %t773, %t774
  %t776 = add i32 %t769, 2
  %t777 = call ptr @dit_ptr(i32 %t776)
  %t778 = load i32, ptr %t777, !tbaa !2
  %t779 = add i32 %t778, %t775
  %t780 = call ptr @dit_ptr(i32 %t779)
  %t781 = load i32, ptr %t780, !tbaa !2
  store i32 %t781, ptr %s5
  %t782 = add i32 0, 0
  %t783 = load i32, ptr %s3
  %t784 = add i32 0, 0
  %t785 = icmp eq i32 %t783, %t784
  %t786 = zext i1 %t785 to i32
  %t787 = icmp ne i32 %t786, 0
  br i1 %t787, label %Lthen_787, label %Lelse_787
Lthen_787:
  %t788 = load i32, ptr %s5
  %t789 = add i32 0, 118
  %t790 = icmp eq i32 %t788, %t789
  %t791 = zext i1 %t790 to i32
  %t792 = icmp ne i32 %t791, 0
  br i1 %t792, label %Lthen_792, label %Lelse_792
Lthen_792:
  %t793 = add i32 0, 1
  store i32 %t793, ptr %s7
  %t794 = add i32 0, 0
  br label %Lend_792
Lelse_792:
  %t795 = load i32, ptr %s7
  store i32 %t795, ptr %s7
  %t796 = add i32 0, 0
  br label %Lend_792
Lend_792:
  %t797 = phi i32 [ %t794, %Lthen_792 ], [ %t796, %Lelse_792 ]
  br label %Lend_787
Lelse_787:
  %t798 = load i32, ptr %s7
  store i32 %t798, ptr %s7
  %t799 = add i32 0, 0
  br label %Lend_787
Lend_787:
  %t800 = phi i32 [ %t797, %Lend_792 ], [ %t799, %Lelse_787 ]
  %t801 = load i32, ptr %s2
  %t802 = add i32 0, 0
  %t803 = add i32 %t801, 7
  %t804 = call ptr @dit_ptr(i32 %t803)
  store i32 %t802, ptr %t804, !tbaa !2
  %t805 = add i32 0, 0
  br label %Lwc_806
Lwc_806:
  %t807 = load i32, ptr %s2
  %t808 = add i32 %t807, 1
  %t809 = call ptr @dit_ptr(i32 %t808)
  %t810 = load i32, ptr %t809, !tbaa !2
  %t811 = load i32, ptr %s2
  %t812 = add i32 %t811, 2
  %t813 = call ptr @dit_ptr(i32 %t812)
  %t814 = load i32, ptr %t813, !tbaa !2
  %t815 = icmp slt i32 %t810, %t814
  %t816 = zext i1 %t815 to i32
  %t817 = icmp ne i32 %t816, 0
  br i1 %t817, label %Lthen_817, label %Lelse_817
Lthen_817:
  %t818 = load i32, ptr %s0
  %t819 = load i32, ptr %s2
  %t820 = add i32 %t819, 1
  %t821 = call ptr @dit_ptr(i32 %t820)
  %t822 = load i32, ptr %t821, !tbaa !2
  %t823 = add i32 %t818, 2
  %t824 = call ptr @dit_ptr(i32 %t823)
  %t825 = load i32, ptr %t824, !tbaa !2
  %t826 = add i32 %t825, %t822
  %t827 = call ptr @dit_ptr(i32 %t826)
  %t828 = load i32, ptr %t827, !tbaa !2
  %t829 = add i32 0, 32
  %t830 = icmp eq i32 %t828, %t829
  %t831 = zext i1 %t830 to i32
  %t832 = icmp ne i32 %t831, 0
  br i1 %t832, label %Lthen_832, label %Lelse_832
Lthen_832:
  %t833 = add i32 0, 0
  %t834 = add i32 0, 1
  %t835 = icmp eq i32 %t833, %t834
  %t836 = zext i1 %t835 to i32
  br label %Lend_832
Lelse_832:
  %t837 = load i32, ptr %s0
  %t838 = load i32, ptr %s2
  %t839 = add i32 %t838, 1
  %t840 = call ptr @dit_ptr(i32 %t839)
  %t841 = load i32, ptr %t840, !tbaa !2
  %t842 = add i32 %t837, 2
  %t843 = call ptr @dit_ptr(i32 %t842)
  %t844 = load i32, ptr %t843, !tbaa !2
  %t845 = add i32 %t844, %t841
  %t846 = call ptr @dit_ptr(i32 %t845)
  %t847 = load i32, ptr %t846, !tbaa !2
  %t848 = add i32 0, 64
  %t849 = icmp ne i32 %t847, %t848
  %t850 = zext i1 %t849 to i32
  br label %Lend_832
Lend_832:
  %t851 = phi i32 [ %t836, %Lthen_832 ], [ %t850, %Lelse_832 ]
  br label %Lend_817
Lelse_817:
  %t852 = add i32 0, 0
  %t853 = add i32 0, 1
  %t854 = icmp eq i32 %t852, %t853
  %t855 = zext i1 %t854 to i32
  br label %Lend_817
Lend_817:
  %t856 = phi i32 [ %t851, %Lend_832 ], [ %t855, %Lelse_817 ]
  %t857 = icmp ne i32 %t856, 0
  br i1 %t857, label %Lwb_806, label %Lwe_806
Lwb_806:
  %t858 = load i32, ptr %s2
  %t859 = load i32, ptr %s2
  %t860 = add i32 %t859, 1
  %t861 = call ptr @dit_ptr(i32 %t860)
  %t862 = load i32, ptr %t861, !tbaa !2
  %t863 = add i32 0, 1
  %t864 = add i32 %t862, %t863
  %t865 = add i32 %t858, 1
  %t866 = call ptr @dit_ptr(i32 %t865)
  store i32 %t864, ptr %t866, !tbaa !2
  %t867 = add i32 0, 0
  br label %Lwc_806
Lwe_806:
  %t868 = add i32 0, 0
  br label %Lwc_869
Lwc_869:
  %t870 = load i32, ptr %s2
  %t871 = add i32 %t870, 1
  %t872 = call ptr @dit_ptr(i32 %t871)
  %t873 = load i32, ptr %t872, !tbaa !2
  %t874 = load i32, ptr %s2
  %t875 = add i32 %t874, 2
  %t876 = call ptr @dit_ptr(i32 %t875)
  %t877 = load i32, ptr %t876, !tbaa !2
  %t878 = icmp slt i32 %t873, %t877
  %t879 = zext i1 %t878 to i32
  %t880 = icmp ne i32 %t879, 0
  br i1 %t880, label %Lthen_880, label %Lelse_880
Lthen_880:
  %t881 = load i32, ptr %s0
  %t882 = load i32, ptr %s2
  %t883 = add i32 %t882, 1
  %t884 = call ptr @dit_ptr(i32 %t883)
  %t885 = load i32, ptr %t884, !tbaa !2
  %t886 = add i32 %t881, 2
  %t887 = call ptr @dit_ptr(i32 %t886)
  %t888 = load i32, ptr %t887, !tbaa !2
  %t889 = add i32 %t888, %t885
  %t890 = call ptr @dit_ptr(i32 %t889)
  %t891 = load i32, ptr %t890, !tbaa !2
  %t892 = add i32 0, 32
  %t893 = icmp ne i32 %t891, %t892
  %t894 = zext i1 %t893 to i32
  br label %Lend_880
Lelse_880:
  %t895 = add i32 0, 0
  %t896 = add i32 0, 1
  %t897 = icmp eq i32 %t895, %t896
  %t898 = zext i1 %t897 to i32
  br label %Lend_880
Lend_880:
  %t899 = phi i32 [ %t894, %Lthen_880 ], [ %t898, %Lelse_880 ]
  %t900 = icmp ne i32 %t899, 0
  br i1 %t900, label %Lwb_869, label %Lwe_869
Lwb_869:
  %t901 = load i32, ptr %s0
  %t902 = load i32, ptr %s2
  %t903 = add i32 %t902, 1
  %t904 = call ptr @dit_ptr(i32 %t903)
  %t905 = load i32, ptr %t904, !tbaa !2
  %t906 = add i32 %t901, 2
  %t907 = call ptr @dit_ptr(i32 %t906)
  %t908 = load i32, ptr %t907, !tbaa !2
  %t909 = add i32 %t908, %t905
  %t910 = call ptr @dit_ptr(i32 %t909)
  %t911 = load i32, ptr %t910, !tbaa !2
  store i32 %t911, ptr %s6
  %t912 = add i32 0, 0
  %t913 = load i32, ptr %s6
  %t914 = add i32 0, 105
  %t915 = icmp eq i32 %t913, %t914
  %t916 = zext i1 %t915 to i32
  %t917 = icmp ne i32 %t916, 0
  br i1 %t917, label %Lthen_917, label %Lelse_917
Lthen_917:
  %t918 = load i32, ptr %s2
  %t919 = load i32, ptr %s2
  %t920 = add i32 %t919, 7
  %t921 = call ptr @dit_ptr(i32 %t920)
  %t922 = load i32, ptr %t921, !tbaa !2
  %t923 = add i32 0, 1
  %t924 = add i32 %t922, %t923
  %t925 = add i32 %t918, 7
  %t926 = call ptr @dit_ptr(i32 %t925)
  store i32 %t924, ptr %t926, !tbaa !2
  %t927 = add i32 0, 0
  br label %Lend_917
Lelse_917:
  %t928 = load i32, ptr %s6
  %t929 = add i32 0, 102
  %t930 = icmp eq i32 %t928, %t929
  %t931 = zext i1 %t930 to i32
  %t932 = icmp ne i32 %t931, 0
  br i1 %t932, label %Lthen_932, label %Lelse_932
Lthen_932:
  %t933 = load i32, ptr %s2
  %t934 = load i32, ptr %s2
  %t935 = add i32 %t934, 7
  %t936 = call ptr @dit_ptr(i32 %t935)
  %t937 = load i32, ptr %t936, !tbaa !2
  %t938 = add i32 0, 2
  %t939 = add i32 %t937, %t938
  %t940 = add i32 %t933, 7
  %t941 = call ptr @dit_ptr(i32 %t940)
  store i32 %t939, ptr %t941, !tbaa !2
  %t942 = add i32 0, 0
  br label %Lend_932
Lelse_932:
  %t943 = load i32, ptr %s6
  %t944 = add i32 0, 116
  %t945 = icmp eq i32 %t943, %t944
  %t946 = zext i1 %t945 to i32
  %t947 = icmp ne i32 %t946, 0
  br i1 %t947, label %Lthen_947, label %Lelse_947
Lthen_947:
  %t948 = load i32, ptr %s2
  %t949 = load i32, ptr %s2
  %t950 = add i32 %t949, 7
  %t951 = call ptr @dit_ptr(i32 %t950)
  %t952 = load i32, ptr %t951, !tbaa !2
  %t953 = add i32 0, 4
  %t954 = add i32 %t952, %t953
  %t955 = add i32 %t948, 7
  %t956 = call ptr @dit_ptr(i32 %t955)
  store i32 %t954, ptr %t956, !tbaa !2
  %t957 = add i32 0, 0
  br label %Lend_947
Lelse_947:
  %t958 = load i32, ptr %s6
  %t959 = add i32 0, 110
  %t960 = icmp eq i32 %t958, %t959
  %t961 = zext i1 %t960 to i32
  %t962 = icmp ne i32 %t961, 0
  br i1 %t962, label %Lthen_962, label %Lelse_962
Lthen_962:
  %t963 = load i32, ptr %s2
  %t964 = load i32, ptr %s2
  %t965 = add i32 %t964, 7
  %t966 = call ptr @dit_ptr(i32 %t965)
  %t967 = load i32, ptr %t966, !tbaa !2
  %t968 = add i32 0, 8
  %t969 = add i32 %t967, %t968
  %t970 = add i32 %t963, 7
  %t971 = call ptr @dit_ptr(i32 %t970)
  store i32 %t969, ptr %t971, !tbaa !2
  %t972 = add i32 0, 0
  br label %Lend_962
Lelse_962:
  %t973 = load i32, ptr %s6
  %t974 = add i32 0, 109
  %t975 = icmp eq i32 %t973, %t974
  %t976 = zext i1 %t975 to i32
  %t977 = icmp ne i32 %t976, 0
  br i1 %t977, label %Lthen_977, label %Lelse_977
Lthen_977:
  %t978 = load i32, ptr %s2
  %t979 = load i32, ptr %s2
  %t980 = add i32 %t979, 7
  %t981 = call ptr @dit_ptr(i32 %t980)
  %t982 = load i32, ptr %t981, !tbaa !2
  %t983 = add i32 0, 16
  %t984 = add i32 %t982, %t983
  %t985 = add i32 %t978, 7
  %t986 = call ptr @dit_ptr(i32 %t985)
  store i32 %t984, ptr %t986, !tbaa !2
  %t987 = add i32 0, 0
  br label %Lend_977
Lelse_977:
  %t988 = add i32 0, 0
  br label %Lend_977
Lend_977:
  %t989 = phi i32 [ %t987, %Lthen_977 ], [ %t988, %Lelse_977 ]
  br label %Lend_962
Lend_962:
  %t990 = phi i32 [ %t972, %Lthen_962 ], [ %t989, %Lend_977 ]
  br label %Lend_947
Lend_947:
  %t991 = phi i32 [ %t957, %Lthen_947 ], [ %t990, %Lend_962 ]
  br label %Lend_932
Lend_932:
  %t992 = phi i32 [ %t942, %Lthen_932 ], [ %t991, %Lend_947 ]
  br label %Lend_917
Lend_917:
  %t993 = phi i32 [ %t927, %Lthen_917 ], [ %t992, %Lend_932 ]
  %t994 = load i32, ptr %s2
  %t995 = load i32, ptr %s2
  %t996 = add i32 %t995, 1
  %t997 = call ptr @dit_ptr(i32 %t996)
  %t998 = load i32, ptr %t997, !tbaa !2
  %t999 = add i32 0, 1
  %t1000 = add i32 %t998, %t999
  %t1001 = add i32 %t994, 1
  %t1002 = call ptr @dit_ptr(i32 %t1001)
  store i32 %t1000, ptr %t1002, !tbaa !2
  %t1003 = add i32 0, 0
  br label %Lwc_869
Lwe_869:
  %t1004 = add i32 0, 0
  br label %Lwc_1005
Lwc_1005:
  %t1006 = load i32, ptr %s2
  %t1007 = add i32 %t1006, 1
  %t1008 = call ptr @dit_ptr(i32 %t1007)
  %t1009 = load i32, ptr %t1008, !tbaa !2
  %t1010 = load i32, ptr %s2
  %t1011 = add i32 %t1010, 2
  %t1012 = call ptr @dit_ptr(i32 %t1011)
  %t1013 = load i32, ptr %t1012, !tbaa !2
  %t1014 = icmp slt i32 %t1009, %t1013
  %t1015 = zext i1 %t1014 to i32
  %t1016 = icmp ne i32 %t1015, 0
  br i1 %t1016, label %Lthen_1016, label %Lelse_1016
Lthen_1016:
  %t1017 = load i32, ptr %s2
  %t1018 = call ptr @dit_ptr(i32 %t1017)
  %t1019 = load i32, ptr %t1018, !tbaa !2
  %t1020 = load i32, ptr %s2
  %t1021 = add i32 %t1020, 1
  %t1022 = call ptr @dit_ptr(i32 %t1021)
  %t1023 = load i32, ptr %t1022, !tbaa !2
  %t1024 = add i32 %t1019, 2
  %t1025 = call ptr @dit_ptr(i32 %t1024)
  %t1026 = load i32, ptr %t1025, !tbaa !2
  %t1027 = add i32 %t1026, %t1023
  %t1028 = call ptr @dit_ptr(i32 %t1027)
  %t1029 = load i32, ptr %t1028, !tbaa !2
  %t1030 = add i32 0, 32
  %t1031 = icmp eq i32 %t1029, %t1030
  %t1032 = zext i1 %t1031 to i32
  br label %Lend_1016
Lelse_1016:
  %t1033 = add i32 0, 0
  %t1034 = add i32 0, 1
  %t1035 = icmp eq i32 %t1033, %t1034
  %t1036 = zext i1 %t1035 to i32
  br label %Lend_1016
Lend_1016:
  %t1037 = phi i32 [ %t1032, %Lthen_1016 ], [ %t1036, %Lelse_1016 ]
  %t1038 = icmp ne i32 %t1037, 0
  br i1 %t1038, label %Lwb_1005, label %Lwe_1005
Lwb_1005:
  %t1039 = load i32, ptr %s2
  %t1040 = load i32, ptr %s2
  %t1041 = add i32 %t1040, 1
  %t1042 = call ptr @dit_ptr(i32 %t1041)
  %t1043 = load i32, ptr %t1042, !tbaa !2
  %t1044 = add i32 0, 1
  %t1045 = add i32 %t1043, %t1044
  %t1046 = add i32 %t1039, 1
  %t1047 = call ptr @dit_ptr(i32 %t1046)
  store i32 %t1045, ptr %t1047, !tbaa !2
  %t1048 = add i32 0, 0
  br label %Lwc_1005
Lwe_1005:
  %t1049 = add i32 0, 0
  %t1050 = load i32, ptr %s2
  %t1051 = add i32 0, 0
  %t1052 = add i32 %t1050, 3
  %t1053 = call ptr @dit_ptr(i32 %t1052)
  store i32 %t1051, ptr %t1053, !tbaa !2
  %t1054 = add i32 0, 0
  %t1055 = load i32, ptr %s2
  %t1056 = add i32 0, 0
  %t1057 = add i32 %t1055, 4
  %t1058 = call ptr @dit_ptr(i32 %t1057)
  store i32 %t1056, ptr %t1058, !tbaa !2
  %t1059 = add i32 0, 0
  %t1060 = load i32, ptr %s2
  %t1061 = add i32 0, 0
  %t1062 = add i32 %t1060, 5
  %t1063 = call ptr @dit_ptr(i32 %t1062)
  store i32 %t1061, ptr %t1063, !tbaa !2
  %t1064 = add i32 0, 0
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 102)
  %t1065 = add i32 0, 0
  %t1066 = load i32, ptr %s0
  %t1067 = load i32, ptr %s3
  %t1068 = call i32 @dit_f2(i32 %t1066, i32 %t1067, i32 0, i32 0)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 123)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 121)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  %t1069 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 53)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 55)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 56)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 57)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 53)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 55)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 56)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 57)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 53)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 55)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 56)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 57)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 10)
  %t1070 = add i32 0, 0
  %t1071 = load i32, ptr %s2
  %t1072 = add i32 0, 0
  %t1073 = call i32 @dit_f1(i32 %t1071, i32 %t1072, i32 0, i32 0)
  store i32 %t1073, ptr %s4
  %t1074 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t1075 = add i32 0, 0
  %t1076 = load i32, ptr %s2
  %t1077 = load i32, ptr %s4
  %t1078 = call i32 @dit_f5(i32 %t1076, i32 %t1077, i32 0, i32 0)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 125)
  call i32 @putchar(i32 10)
  %t1079 = add i32 0, 0
  br label %Lwc_1080
Lwc_1080:
  %t1081 = load i32, ptr %s2
  %t1082 = add i32 %t1081, 1
  %t1083 = call ptr @dit_ptr(i32 %t1082)
  %t1084 = load i32, ptr %t1083, !tbaa !2
  %t1085 = load i32, ptr %s2
  %t1086 = add i32 %t1085, 2
  %t1087 = call ptr @dit_ptr(i32 %t1086)
  %t1088 = load i32, ptr %t1087, !tbaa !2
  %t1089 = icmp slt i32 %t1084, %t1088
  %t1090 = zext i1 %t1089 to i32
  %t1091 = icmp ne i32 %t1090, 0
  br i1 %t1091, label %Lthen_1091, label %Lelse_1091
Lthen_1091:
  %t1092 = load i32, ptr %s2
  %t1093 = call ptr @dit_ptr(i32 %t1092)
  %t1094 = load i32, ptr %t1093, !tbaa !2
  %t1095 = load i32, ptr %s2
  %t1096 = add i32 %t1095, 1
  %t1097 = call ptr @dit_ptr(i32 %t1096)
  %t1098 = load i32, ptr %t1097, !tbaa !2
  %t1099 = add i32 %t1094, 2
  %t1100 = call ptr @dit_ptr(i32 %t1099)
  %t1101 = load i32, ptr %t1100, !tbaa !2
  %t1102 = add i32 %t1101, %t1098
  %t1103 = call ptr @dit_ptr(i32 %t1102)
  %t1104 = load i32, ptr %t1103, !tbaa !2
  %t1105 = add i32 0, 102
  %t1106 = icmp ne i32 %t1104, %t1105
  %t1107 = zext i1 %t1106 to i32
  br label %Lend_1091
Lelse_1091:
  %t1108 = add i32 0, 0
  %t1109 = add i32 0, 1
  %t1110 = icmp eq i32 %t1108, %t1109
  %t1111 = zext i1 %t1110 to i32
  br label %Lend_1091
Lend_1091:
  %t1112 = phi i32 [ %t1107, %Lthen_1091 ], [ %t1111, %Lelse_1091 ]
  %t1113 = icmp ne i32 %t1112, 0
  br i1 %t1113, label %Lwb_1080, label %Lwe_1080
Lwb_1080:
  %t1114 = load i32, ptr %s2
  %t1115 = load i32, ptr %s2
  %t1116 = add i32 %t1115, 1
  %t1117 = call ptr @dit_ptr(i32 %t1116)
  %t1118 = load i32, ptr %t1117, !tbaa !2
  %t1119 = add i32 0, 1
  %t1120 = add i32 %t1118, %t1119
  %t1121 = add i32 %t1114, 1
  %t1122 = call ptr @dit_ptr(i32 %t1121)
  store i32 %t1120, ptr %t1122, !tbaa !2
  %t1123 = add i32 0, 0
  br label %Lwc_1080
Lwe_1080:
  %t1124 = add i32 0, 0
  br label %Lwc_613
Lwe_613:
  %t1125 = add i32 0, 0
  %t1126 = load i32, ptr %s7
  %t1127 = add i32 0, 1
  %t1128 = icmp eq i32 %t1126, %t1127
  %t1129 = zext i1 %t1128 to i32
  %t1130 = icmp ne i32 %t1129, 0
  br i1 %t1130, label %Lthen_1130, label %Lelse_1130
Lthen_1130:
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 123)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 125)
  call i32 @putchar(i32 10)
  %t1131 = add i32 0, 0
  br label %Lend_1130
Lelse_1130:
  %t1132 = add i32 0, 0
  br label %Lend_1130
Lend_1130:
  %t1133 = phi i32 [ %t1131, %Lthen_1130 ], [ %t1132, %Lelse_1130 ]
  ret i32 %t1133
}

define i32 @dit_f1(i32 %p0, i32 %p1, i32 %p2, i32 %p3) {
entry:
  %s0 = alloca i32
  store i32 %p0, ptr %s0
  %s1 = alloca i32
  store i32 %p1, ptr %s1
  %s2 = alloca i32
  store i32 %p2, ptr %s2
  %s3 = alloca i32
  store i32 %p3, ptr %s3
  %s4 = alloca i32
  %s5 = alloca i32
  %s6 = alloca i32
  %s7 = alloca i32
  %s8 = alloca i32
  %s9 = alloca i32
  %s10 = alloca i32
  %s11 = alloca i32
  %s12 = alloca i32
  %s13 = alloca i32
  %s14 = alloca i32
  %s15 = alloca i32
  %s16 = alloca i32
  %s17 = alloca i32
  %s18 = alloca i32
  %s19 = alloca i32
  %s20 = alloca i32
  %s21 = alloca i32
  %s22 = alloca i32
  %s23 = alloca i32
  %s24 = alloca i32
  %s25 = alloca i32
  %s26 = alloca i32
  %s27 = alloca i32
  %s28 = alloca i32
  %s29 = alloca i32
  %s30 = alloca i32
  %s31 = alloca i32
  br label %Lwc_0
Lwc_0:
  %t1 = load i32, ptr %s0
  %t2 = add i32 %t1, 1
  %t3 = call ptr @dit_ptr(i32 %t2)
  %t4 = load i32, ptr %t3, !tbaa !2
  %t5 = load i32, ptr %s0
  %t6 = add i32 %t5, 2
  %t7 = call ptr @dit_ptr(i32 %t6)
  %t8 = load i32, ptr %t7, !tbaa !2
  %t9 = icmp slt i32 %t4, %t8
  %t10 = zext i1 %t9 to i32
  %t11 = icmp ne i32 %t10, 0
  br i1 %t11, label %Lthen_11, label %Lelse_11
Lthen_11:
  %t12 = load i32, ptr %s0
  %t13 = call ptr @dit_ptr(i32 %t12)
  %t14 = load i32, ptr %t13, !tbaa !2
  %t15 = load i32, ptr %s0
  %t16 = add i32 %t15, 1
  %t17 = call ptr @dit_ptr(i32 %t16)
  %t18 = load i32, ptr %t17, !tbaa !2
  %t19 = add i32 %t14, 2
  %t20 = call ptr @dit_ptr(i32 %t19)
  %t21 = load i32, ptr %t20, !tbaa !2
  %t22 = add i32 %t21, %t18
  %t23 = call ptr @dit_ptr(i32 %t22)
  %t24 = load i32, ptr %t23, !tbaa !2
  %t25 = add i32 0, 32
  %t26 = icmp eq i32 %t24, %t25
  %t27 = zext i1 %t26 to i32
  br label %Lend_11
Lelse_11:
  %t28 = add i32 0, 0
  %t29 = add i32 0, 1
  %t30 = icmp eq i32 %t28, %t29
  %t31 = zext i1 %t30 to i32
  br label %Lend_11
Lend_11:
  %t32 = phi i32 [ %t27, %Lthen_11 ], [ %t31, %Lelse_11 ]
  %t33 = icmp ne i32 %t32, 0
  br i1 %t33, label %Lwb_0, label %Lwe_0
Lwb_0:
  %t34 = load i32, ptr %s0
  %t35 = load i32, ptr %s0
  %t36 = add i32 %t35, 1
  %t37 = call ptr @dit_ptr(i32 %t36)
  %t38 = load i32, ptr %t37, !tbaa !2
  %t39 = add i32 0, 1
  %t40 = add i32 %t38, %t39
  %t41 = add i32 %t34, 1
  %t42 = call ptr @dit_ptr(i32 %t41)
  store i32 %t40, ptr %t42, !tbaa !2
  %t43 = add i32 0, 0
  br label %Lwc_0
Lwe_0:
  %t44 = add i32 0, 0
  %t45 = load i32, ptr %s0
  %t46 = add i32 0, 0
  %t47 = call i32 @dit_f4(i32 %t45, i32 %t46, i32 0, i32 0)
  store i32 %t47, ptr %s2
  %t48 = add i32 0, 0
  %t49 = load i32, ptr %s2
  %t50 = add i32 0, 35
  %t51 = icmp eq i32 %t49, %t50
  %t52 = zext i1 %t51 to i32
  %t53 = icmp ne i32 %t52, 0
  br i1 %t53, label %Lthen_53, label %Lelse_53
Lthen_53:
  %t54 = load i32, ptr %s0
  %t55 = add i32 0, 0
  %t56 = call i32 @dit_f3(i32 %t54, i32 %t55, i32 0, i32 0)
  store i32 %t56, ptr %s3
  %t57 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t58 = add i32 0, 0
  %t59 = load i32, ptr %s0
  %t60 = load i32, ptr %s3
  %t61 = call i32 @dit_f5(i32 %t59, i32 %t60, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  %t62 = add i32 0, 0
  %t63 = load i32, ptr %s0
  %t64 = call ptr @dit_ptr(i32 %t63)
  %t65 = load i32, ptr %t64, !tbaa !2
  %t66 = load i32, ptr %s0
  %t67 = add i32 %t66, 1
  %t68 = call ptr @dit_ptr(i32 %t67)
  %t69 = load i32, ptr %t68, !tbaa !2
  %t70 = add i32 %t65, 2
  %t71 = call ptr @dit_ptr(i32 %t70)
  %t72 = load i32, ptr %t71, !tbaa !2
  %t73 = add i32 %t72, %t69
  %t74 = call ptr @dit_ptr(i32 %t73)
  %t75 = load i32, ptr %t74, !tbaa !2
  %t76 = add i32 0, 45
  %t77 = icmp eq i32 %t75, %t76
  %t78 = zext i1 %t77 to i32
  %t79 = icmp ne i32 %t78, 0
  br i1 %t79, label %Lthen_79, label %Lelse_79
Lthen_79:
  call i32 @putchar(i32 45)
  %t80 = add i32 0, 0
  %t81 = load i32, ptr %s0
  %t82 = load i32, ptr %s0
  %t83 = add i32 %t82, 1
  %t84 = call ptr @dit_ptr(i32 %t83)
  %t85 = load i32, ptr %t84, !tbaa !2
  %t86 = add i32 0, 1
  %t87 = add i32 %t85, %t86
  %t88 = add i32 %t81, 1
  %t89 = call ptr @dit_ptr(i32 %t88)
  store i32 %t87, ptr %t89, !tbaa !2
  %t90 = add i32 0, 0
  br label %Lend_79
Lelse_79:
  %t91 = add i32 0, 0
  br label %Lend_79
Lend_79:
  %t92 = phi i32 [ %t90, %Lthen_79 ], [ %t91, %Lelse_79 ]
  br label %Lwc_93
Lwc_93:
  %t94 = load i32, ptr %s0
  %t95 = add i32 %t94, 1
  %t96 = call ptr @dit_ptr(i32 %t95)
  %t97 = load i32, ptr %t96, !tbaa !2
  %t98 = load i32, ptr %s0
  %t99 = add i32 %t98, 2
  %t100 = call ptr @dit_ptr(i32 %t99)
  %t101 = load i32, ptr %t100, !tbaa !2
  %t102 = icmp slt i32 %t97, %t101
  %t103 = zext i1 %t102 to i32
  %t104 = icmp ne i32 %t103, 0
  br i1 %t104, label %Lthen_104, label %Lelse_104
Lthen_104:
  %t105 = load i32, ptr %s0
  %t106 = call ptr @dit_ptr(i32 %t105)
  %t107 = load i32, ptr %t106, !tbaa !2
  %t108 = load i32, ptr %s0
  %t109 = add i32 %t108, 1
  %t110 = call ptr @dit_ptr(i32 %t109)
  %t111 = load i32, ptr %t110, !tbaa !2
  %t112 = add i32 %t107, 2
  %t113 = call ptr @dit_ptr(i32 %t112)
  %t114 = load i32, ptr %t113, !tbaa !2
  %t115 = add i32 %t114, %t111
  %t116 = call ptr @dit_ptr(i32 %t115)
  %t117 = load i32, ptr %t116, !tbaa !2
  %t118 = add i32 0, 47
  %t119 = icmp sgt i32 %t117, %t118
  %t120 = zext i1 %t119 to i32
  %t121 = icmp ne i32 %t120, 0
  br i1 %t121, label %Lthen_121, label %Lelse_121
Lthen_121:
  %t122 = load i32, ptr %s0
  %t123 = call ptr @dit_ptr(i32 %t122)
  %t124 = load i32, ptr %t123, !tbaa !2
  %t125 = load i32, ptr %s0
  %t126 = add i32 %t125, 1
  %t127 = call ptr @dit_ptr(i32 %t126)
  %t128 = load i32, ptr %t127, !tbaa !2
  %t129 = add i32 %t124, 2
  %t130 = call ptr @dit_ptr(i32 %t129)
  %t131 = load i32, ptr %t130, !tbaa !2
  %t132 = add i32 %t131, %t128
  %t133 = call ptr @dit_ptr(i32 %t132)
  %t134 = load i32, ptr %t133, !tbaa !2
  %t135 = add i32 0, 58
  %t136 = icmp slt i32 %t134, %t135
  %t137 = zext i1 %t136 to i32
  br label %Lend_121
Lelse_121:
  %t138 = add i32 0, 0
  %t139 = add i32 0, 1
  %t140 = icmp eq i32 %t138, %t139
  %t141 = zext i1 %t140 to i32
  br label %Lend_121
Lend_121:
  %t142 = phi i32 [ %t137, %Lthen_121 ], [ %t141, %Lelse_121 ]
  br label %Lend_104
Lelse_104:
  %t143 = add i32 0, 0
  %t144 = add i32 0, 1
  %t145 = icmp eq i32 %t143, %t144
  %t146 = zext i1 %t145 to i32
  br label %Lend_104
Lend_104:
  %t147 = phi i32 [ %t142, %Lend_121 ], [ %t146, %Lelse_104 ]
  %t148 = icmp ne i32 %t147, 0
  br i1 %t148, label %Lwb_93, label %Lwe_93
Lwb_93:
  %t149 = load i32, ptr %s0
  %t150 = call ptr @dit_ptr(i32 %t149)
  %t151 = load i32, ptr %t150, !tbaa !2
  %t152 = load i32, ptr %s0
  %t153 = add i32 %t152, 1
  %t154 = call ptr @dit_ptr(i32 %t153)
  %t155 = load i32, ptr %t154, !tbaa !2
  %t156 = add i32 %t151, 2
  %t157 = call ptr @dit_ptr(i32 %t156)
  %t158 = load i32, ptr %t157, !tbaa !2
  %t159 = add i32 %t158, %t155
  %t160 = call ptr @dit_ptr(i32 %t159)
  %t161 = load i32, ptr %t160, !tbaa !2
  call i32 @putchar(i32 %t161)
  %t162 = add i32 0, 0
  %t163 = load i32, ptr %s0
  %t164 = load i32, ptr %s0
  %t165 = add i32 %t164, 1
  %t166 = call ptr @dit_ptr(i32 %t165)
  %t167 = load i32, ptr %t166, !tbaa !2
  %t168 = add i32 0, 1
  %t169 = add i32 %t167, %t168
  %t170 = add i32 %t163, 1
  %t171 = call ptr @dit_ptr(i32 %t170)
  store i32 %t169, ptr %t171, !tbaa !2
  %t172 = add i32 0, 0
  br label %Lwc_93
Lwe_93:
  %t173 = add i32 0, 0
  call i32 @putchar(i32 10)
  %t174 = add i32 0, 0
  %t175 = load i32, ptr %s3
  br label %Lend_53
Lelse_53:
  %t176 = load i32, ptr %s2
  %t177 = add i32 0, 47
  %t178 = icmp sgt i32 %t176, %t177
  %t179 = zext i1 %t178 to i32
  %t180 = icmp ne i32 %t179, 0
  br i1 %t180, label %Lthen_180, label %Lelse_180
Lthen_180:
  %t181 = load i32, ptr %s2
  %t182 = add i32 0, 56
  %t183 = icmp slt i32 %t181, %t182
  %t184 = zext i1 %t183 to i32
  br label %Lend_180
Lelse_180:
  %t185 = add i32 0, 0
  %t186 = add i32 0, 1
  %t187 = icmp eq i32 %t185, %t186
  %t188 = zext i1 %t187 to i32
  br label %Lend_180
Lend_180:
  %t189 = phi i32 [ %t184, %Lthen_180 ], [ %t188, %Lelse_180 ]
  %t190 = icmp ne i32 %t189, 0
  br i1 %t190, label %Lthen_190, label %Lelse_190
Lthen_190:
  %t191 = load i32, ptr %s0
  %t192 = add i32 0, 0
  %t193 = call i32 @dit_f3(i32 %t191, i32 %t192, i32 0, i32 0)
  store i32 %t193, ptr %s3
  %t194 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t195 = add i32 0, 0
  %t196 = load i32, ptr %s0
  %t197 = load i32, ptr %s3
  %t198 = call i32 @dit_f5(i32 %t196, i32 %t197, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 115)
  %t199 = add i32 0, 0
  %t200 = load i32, ptr %s2
  call i32 @putchar(i32 %t200)
  %t201 = add i32 0, 0
  call i32 @putchar(i32 10)
  %t202 = add i32 0, 0
  %t203 = load i32, ptr %s3
  br label %Lend_190
Lelse_190:
  %t204 = load i32, ptr %s2
  %t205 = add i32 0, 36
  %t206 = icmp eq i32 %t204, %t205
  %t207 = zext i1 %t206 to i32
  %t208 = icmp ne i32 %t207, 0
  br i1 %t208, label %Lthen_208, label %Lelse_208
Lthen_208:
  %t209 = load i32, ptr %s0
  %t210 = add i32 0, 0
  %t211 = call i32 @dit_f10(i32 %t209, i32 %t210, i32 0, i32 0)
  store i32 %t211, ptr %s4
  %t212 = add i32 0, 0
  %t213 = load i32, ptr %s0
  %t214 = add i32 0, 0
  %t215 = call i32 @dit_f3(i32 %t213, i32 %t214, i32 0, i32 0)
  store i32 %t215, ptr %s3
  %t216 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t217 = add i32 0, 0
  %t218 = load i32, ptr %s0
  %t219 = load i32, ptr %s3
  %t220 = call i32 @dit_f5(i32 %t218, i32 %t219, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 115)
  %t221 = add i32 0, 0
  %t222 = load i32, ptr %s0
  %t223 = load i32, ptr %s4
  %t224 = call i32 @dit_f2(i32 %t222, i32 %t223, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t225 = add i32 0, 0
  %t226 = load i32, ptr %s3
  br label %Lend_208
Lelse_208:
  %t227 = load i32, ptr %s2
  %t228 = add i32 0, 77
  %t229 = icmp eq i32 %t227, %t228
  %t230 = zext i1 %t229 to i32
  %t231 = icmp ne i32 %t230, 0
  br i1 %t231, label %Lthen_231, label %Lelse_231
Lthen_231:
  %t232 = load i32, ptr %s0
  %t233 = add i32 0, 0
  %t234 = call i32 @dit_f4(i32 %t232, i32 %t233, i32 0, i32 0)
  store i32 %t234, ptr %s4
  %t235 = add i32 0, 0
  %t236 = load i32, ptr %s0
  %t237 = add i32 0, 0
  %t238 = call i32 @dit_f3(i32 %t236, i32 %t237, i32 0, i32 0)
  store i32 %t238, ptr %s3
  %t239 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t240 = add i32 0, 0
  %t241 = load i32, ptr %s0
  %t242 = load i32, ptr %s3
  %t243 = call i32 @dit_f5(i32 %t241, i32 %t242, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 115)
  %t244 = add i32 0, 0
  %t245 = load i32, ptr %s4
  %t246 = add i32 0, 36
  %t247 = icmp eq i32 %t245, %t246
  %t248 = zext i1 %t247 to i32
  %t249 = icmp ne i32 %t248, 0
  br i1 %t249, label %Lthen_249, label %Lelse_249
Lthen_249:
  %t250 = load i32, ptr %s0
  %t251 = load i32, ptr %s0
  %t252 = add i32 0, 0
  %t253 = call i32 @dit_f10(i32 %t251, i32 %t252, i32 0, i32 0)
  %t254 = call i32 @dit_f2(i32 %t250, i32 %t253, i32 0, i32 0)
  br label %Lend_249
Lelse_249:
  %t255 = load i32, ptr %s4
  call i32 @putchar(i32 %t255)
  %t256 = add i32 0, 0
  br label %Lend_249
Lend_249:
  %t257 = phi i32 [ %t254, %Lthen_249 ], [ %t256, %Lelse_249 ]
  call i32 @putchar(i32 10)
  %t258 = add i32 0, 0
  %t259 = load i32, ptr %s3
  br label %Lend_231
Lelse_231:
  %t260 = load i32, ptr %s2
  %t261 = add i32 0, 83
  %t262 = icmp eq i32 %t260, %t261
  %t263 = zext i1 %t262 to i32
  %t264 = icmp ne i32 %t263, 0
  br i1 %t264, label %Lthen_264, label %Lelse_264
Lthen_264:
  %t265 = load i32, ptr %s0
  %t266 = add i32 0, 0
  %t267 = call i32 @dit_f1(i32 %t265, i32 %t266, i32 0, i32 0)
  store i32 %t267, ptr %s3
  %t268 = add i32 0, 0
  br label %Lwc_269
Lwc_269:
  %t270 = load i32, ptr %s0
  %t271 = add i32 %t270, 1
  %t272 = call ptr @dit_ptr(i32 %t271)
  %t273 = load i32, ptr %t272, !tbaa !2
  %t274 = load i32, ptr %s0
  %t275 = add i32 %t274, 2
  %t276 = call ptr @dit_ptr(i32 %t275)
  %t277 = load i32, ptr %t276, !tbaa !2
  %t278 = icmp slt i32 %t273, %t277
  %t279 = zext i1 %t278 to i32
  %t280 = icmp ne i32 %t279, 0
  br i1 %t280, label %Lthen_280, label %Lelse_280
Lthen_280:
  %t281 = load i32, ptr %s0
  %t282 = call ptr @dit_ptr(i32 %t281)
  %t283 = load i32, ptr %t282, !tbaa !2
  %t284 = load i32, ptr %s0
  %t285 = add i32 %t284, 1
  %t286 = call ptr @dit_ptr(i32 %t285)
  %t287 = load i32, ptr %t286, !tbaa !2
  %t288 = add i32 %t283, 2
  %t289 = call ptr @dit_ptr(i32 %t288)
  %t290 = load i32, ptr %t289, !tbaa !2
  %t291 = add i32 %t290, %t287
  %t292 = call ptr @dit_ptr(i32 %t291)
  %t293 = load i32, ptr %t292, !tbaa !2
  %t294 = add i32 0, 32
  %t295 = icmp eq i32 %t293, %t294
  %t296 = zext i1 %t295 to i32
  br label %Lend_280
Lelse_280:
  %t297 = add i32 0, 0
  %t298 = add i32 0, 1
  %t299 = icmp eq i32 %t297, %t298
  %t300 = zext i1 %t299 to i32
  br label %Lend_280
Lend_280:
  %t301 = phi i32 [ %t296, %Lthen_280 ], [ %t300, %Lelse_280 ]
  %t302 = icmp ne i32 %t301, 0
  br i1 %t302, label %Lwb_269, label %Lwe_269
Lwb_269:
  %t303 = load i32, ptr %s0
  %t304 = load i32, ptr %s0
  %t305 = add i32 %t304, 1
  %t306 = call ptr @dit_ptr(i32 %t305)
  %t307 = load i32, ptr %t306, !tbaa !2
  %t308 = add i32 0, 1
  %t309 = add i32 %t307, %t308
  %t310 = add i32 %t303, 1
  %t311 = call ptr @dit_ptr(i32 %t310)
  store i32 %t309, ptr %t311, !tbaa !2
  %t312 = add i32 0, 0
  br label %Lwc_269
Lwe_269:
  %t313 = add i32 0, 0
  br label %Lwc_314
Lwc_314:
  %t315 = load i32, ptr %s0
  %t316 = add i32 %t315, 1
  %t317 = call ptr @dit_ptr(i32 %t316)
  %t318 = load i32, ptr %t317, !tbaa !2
  %t319 = load i32, ptr %s0
  %t320 = add i32 %t319, 2
  %t321 = call ptr @dit_ptr(i32 %t320)
  %t322 = load i32, ptr %t321, !tbaa !2
  %t323 = icmp slt i32 %t318, %t322
  %t324 = zext i1 %t323 to i32
  %t325 = icmp ne i32 %t324, 0
  br i1 %t325, label %Lthen_325, label %Lelse_325
Lthen_325:
  %t326 = load i32, ptr %s0
  %t327 = call ptr @dit_ptr(i32 %t326)
  %t328 = load i32, ptr %t327, !tbaa !2
  %t329 = load i32, ptr %s0
  %t330 = add i32 %t329, 1
  %t331 = call ptr @dit_ptr(i32 %t330)
  %t332 = load i32, ptr %t331, !tbaa !2
  %t333 = add i32 %t328, 2
  %t334 = call ptr @dit_ptr(i32 %t333)
  %t335 = load i32, ptr %t334, !tbaa !2
  %t336 = add i32 %t335, %t332
  %t337 = call ptr @dit_ptr(i32 %t336)
  %t338 = load i32, ptr %t337, !tbaa !2
  %t339 = add i32 0, 83
  %t340 = icmp eq i32 %t338, %t339
  %t341 = zext i1 %t340 to i32
  br label %Lend_325
Lelse_325:
  %t342 = add i32 0, 0
  %t343 = add i32 0, 1
  %t344 = icmp eq i32 %t342, %t343
  %t345 = zext i1 %t344 to i32
  br label %Lend_325
Lend_325:
  %t346 = phi i32 [ %t341, %Lthen_325 ], [ %t345, %Lelse_325 ]
  %t347 = icmp ne i32 %t346, 0
  br i1 %t347, label %Lwb_314, label %Lwe_314
Lwb_314:
  %t348 = load i32, ptr %s0
  %t349 = load i32, ptr %s0
  %t350 = add i32 %t349, 1
  %t351 = call ptr @dit_ptr(i32 %t350)
  %t352 = load i32, ptr %t351, !tbaa !2
  %t353 = add i32 0, 1
  %t354 = add i32 %t352, %t353
  %t355 = add i32 %t348, 1
  %t356 = call ptr @dit_ptr(i32 %t355)
  store i32 %t354, ptr %t356, !tbaa !2
  %t357 = add i32 0, 0
  %t358 = load i32, ptr %s0
  %t359 = add i32 0, 0
  %t360 = call i32 @dit_f1(i32 %t358, i32 %t359, i32 0, i32 0)
  store i32 %t360, ptr %s3
  %t361 = add i32 0, 0
  br label %Lwc_362
Lwc_362:
  %t363 = load i32, ptr %s0
  %t364 = add i32 %t363, 1
  %t365 = call ptr @dit_ptr(i32 %t364)
  %t366 = load i32, ptr %t365, !tbaa !2
  %t367 = load i32, ptr %s0
  %t368 = add i32 %t367, 2
  %t369 = call ptr @dit_ptr(i32 %t368)
  %t370 = load i32, ptr %t369, !tbaa !2
  %t371 = icmp slt i32 %t366, %t370
  %t372 = zext i1 %t371 to i32
  %t373 = icmp ne i32 %t372, 0
  br i1 %t373, label %Lthen_373, label %Lelse_373
Lthen_373:
  %t374 = load i32, ptr %s0
  %t375 = call ptr @dit_ptr(i32 %t374)
  %t376 = load i32, ptr %t375, !tbaa !2
  %t377 = load i32, ptr %s0
  %t378 = add i32 %t377, 1
  %t379 = call ptr @dit_ptr(i32 %t378)
  %t380 = load i32, ptr %t379, !tbaa !2
  %t381 = add i32 %t376, 2
  %t382 = call ptr @dit_ptr(i32 %t381)
  %t383 = load i32, ptr %t382, !tbaa !2
  %t384 = add i32 %t383, %t380
  %t385 = call ptr @dit_ptr(i32 %t384)
  %t386 = load i32, ptr %t385, !tbaa !2
  %t387 = add i32 0, 32
  %t388 = icmp eq i32 %t386, %t387
  %t389 = zext i1 %t388 to i32
  br label %Lend_373
Lelse_373:
  %t390 = add i32 0, 0
  %t391 = add i32 0, 1
  %t392 = icmp eq i32 %t390, %t391
  %t393 = zext i1 %t392 to i32
  br label %Lend_373
Lend_373:
  %t394 = phi i32 [ %t389, %Lthen_373 ], [ %t393, %Lelse_373 ]
  %t395 = icmp ne i32 %t394, 0
  br i1 %t395, label %Lwb_362, label %Lwe_362
Lwb_362:
  %t396 = load i32, ptr %s0
  %t397 = load i32, ptr %s0
  %t398 = add i32 %t397, 1
  %t399 = call ptr @dit_ptr(i32 %t398)
  %t400 = load i32, ptr %t399, !tbaa !2
  %t401 = add i32 0, 1
  %t402 = add i32 %t400, %t401
  %t403 = add i32 %t396, 1
  %t404 = call ptr @dit_ptr(i32 %t403)
  store i32 %t402, ptr %t404, !tbaa !2
  %t405 = add i32 0, 0
  br label %Lwc_362
Lwe_362:
  %t406 = add i32 0, 0
  br label %Lwc_314
Lwe_314:
  %t407 = add i32 0, 0
  %t408 = load i32, ptr %s0
  %t409 = add i32 0, 0
  %t410 = call i32 @dit_f1(i32 %t408, i32 %t409, i32 0, i32 0)
  br label %Lend_264
Lelse_264:
  %t411 = load i32, ptr %s2
  %t412 = add i32 0, 76
  %t413 = icmp eq i32 %t411, %t412
  %t414 = zext i1 %t413 to i32
  %t415 = icmp ne i32 %t414, 0
  br i1 %t415, label %Lthen_415, label %Lelse_415
Lthen_415:
  %t416 = load i32, ptr %s0
  %t417 = add i32 0, 0
  %t418 = call i32 @dit_f4(i32 %t416, i32 %t417, i32 0, i32 0)
  store i32 %t418, ptr %s4
  %t419 = add i32 0, 0
  %t420 = load i32, ptr %s4
  %t421 = add i32 0, 36
  %t422 = icmp eq i32 %t420, %t421
  %t423 = zext i1 %t422 to i32
  %t424 = icmp ne i32 %t423, 0
  br i1 %t424, label %Lthen_424, label %Lelse_424
Lthen_424:
  %t425 = load i32, ptr %s0
  %t426 = add i32 0, 0
  %t427 = call i32 @dit_f10(i32 %t425, i32 %t426, i32 0, i32 0)
  br label %Lend_424
Lelse_424:
  %t428 = add i32 0, -1
  br label %Lend_424
Lend_424:
  %t429 = phi i32 [ %t427, %Lthen_424 ], [ %t428, %Lelse_424 ]
  store i32 %t429, ptr %s6
  %t430 = add i32 0, 0
  %t431 = load i32, ptr %s0
  %t432 = add i32 0, 0
  %t433 = call i32 @dit_f1(i32 %t431, i32 %t432, i32 0, i32 0)
  store i32 %t433, ptr %s5
  %t434 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t435 = add i32 0, 0
  %t436 = load i32, ptr %s0
  %t437 = load i32, ptr %s5
  %t438 = call i32 @dit_f5(i32 %t436, i32 %t437, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 115)
  %t439 = add i32 0, 0
  %t440 = load i32, ptr %s4
  %t441 = add i32 0, 36
  %t442 = icmp eq i32 %t440, %t441
  %t443 = zext i1 %t442 to i32
  %t444 = icmp ne i32 %t443, 0
  br i1 %t444, label %Lthen_444, label %Lelse_444
Lthen_444:
  %t445 = load i32, ptr %s0
  %t446 = load i32, ptr %s6
  %t447 = call i32 @dit_f2(i32 %t445, i32 %t446, i32 0, i32 0)
  br label %Lend_444
Lelse_444:
  %t448 = load i32, ptr %s4
  call i32 @putchar(i32 %t448)
  %t449 = add i32 0, 0
  br label %Lend_444
Lend_444:
  %t450 = phi i32 [ %t447, %Lthen_444 ], [ %t449, %Lelse_444 ]
  call i32 @putchar(i32 10)
  %t451 = add i32 0, 0
  %t452 = load i32, ptr %s0
  %t453 = add i32 0, 0
  %t454 = call i32 @dit_f3(i32 %t452, i32 %t453, i32 0, i32 0)
  store i32 %t454, ptr %s3
  %t455 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t456 = add i32 0, 0
  %t457 = load i32, ptr %s0
  %t458 = load i32, ptr %s3
  %t459 = call i32 @dit_f5(i32 %t457, i32 %t458, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t460 = add i32 0, 0
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 10)
  %t461 = add i32 0, 0
  %t462 = load i32, ptr %s3
  br label %Lend_415
Lelse_415:
  %t463 = load i32, ptr %s2
  %t464 = add i32 0, 126
  %t465 = icmp eq i32 %t463, %t464
  %t466 = zext i1 %t465 to i32
  %t467 = icmp ne i32 %t466, 0
  br i1 %t467, label %Lthen_467, label %Lelse_467
Lthen_467:
  %t468 = load i32, ptr %s0
  %t469 = add i32 0, 0
  %t470 = call i32 @dit_f1(i32 %t468, i32 %t469, i32 0, i32 0)
  store i32 %t470, ptr %s3
  %t471 = add i32 0, 0
  %t472 = load i32, ptr %s0
  %t473 = add i32 0, 0
  %t474 = call i32 @dit_f3(i32 %t472, i32 %t473, i32 0, i32 0)
  store i32 %t474, ptr %s4
  %t475 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t476 = add i32 0, 0
  %t477 = load i32, ptr %s0
  %t478 = load i32, ptr %s4
  %t479 = call i32 @dit_f5(i32 %t477, i32 %t478, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t480 = add i32 0, 0
  %t481 = load i32, ptr %s0
  %t482 = load i32, ptr %s3
  %t483 = call i32 @dit_f5(i32 %t481, i32 %t482, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 10)
  %t484 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  %t485 = add i32 0, 0
  %t486 = load i32, ptr %s0
  %t487 = load i32, ptr %s4
  %t488 = call i32 @dit_f5(i32 %t486, i32 %t487, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 76)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 95)
  %t489 = add i32 0, 0
  %t490 = load i32, ptr %s0
  %t491 = load i32, ptr %s4
  %t492 = call i32 @dit_f2(i32 %t490, i32 %t491, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 76)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 95)
  %t493 = add i32 0, 0
  %t494 = load i32, ptr %s0
  %t495 = load i32, ptr %s4
  %t496 = call i32 @dit_f2(i32 %t494, i32 %t495, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t497 = add i32 0, 0
  call i32 @putchar(i32 76)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 95)
  %t498 = add i32 0, 0
  %t499 = load i32, ptr %s0
  %t500 = load i32, ptr %s4
  %t501 = call i32 @dit_f2(i32 %t499, i32 %t500, i32 0, i32 0)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  %t502 = add i32 0, 0
  %t503 = load i32, ptr %s0
  %t504 = add i32 0, 1
  %t505 = add i32 %t503, 4
  %t506 = call ptr @dit_ptr(i32 %t505)
  store i32 %t504, ptr %t506, !tbaa !2
  %t507 = add i32 0, 0
  %t508 = load i32, ptr %s0
  %t509 = load i32, ptr %s4
  %t510 = add i32 %t508, 5
  %t511 = call ptr @dit_ptr(i32 %t510)
  store i32 %t509, ptr %t511, !tbaa !2
  %t512 = add i32 0, 0
  %t513 = load i32, ptr %s0
  %t514 = add i32 0, 0
  %t515 = call i32 @dit_f1(i32 %t513, i32 %t514, i32 0, i32 0)
  store i32 %t515, ptr %s5
  %t516 = add i32 0, 0
  %t517 = add i32 0, 2
  %t518 = call i32 @dit_alloc(i32 %t517)
  store i32 %t518, ptr %s7
  %t519 = add i32 0, 0
  %t520 = load i32, ptr %s7
  %t521 = load i32, ptr %s0
  %t522 = add i32 %t521, 4
  %t523 = call ptr @dit_ptr(i32 %t522)
  %t524 = load i32, ptr %t523, !tbaa !2
  %t525 = add i32 0, 100000
  %t526 = mul i32 %t524, %t525
  %t527 = load i32, ptr %s0
  %t528 = add i32 %t527, 5
  %t529 = call ptr @dit_ptr(i32 %t528)
  %t530 = load i32, ptr %t529, !tbaa !2
  %t531 = add i32 %t526, %t530
  %t532 = call ptr @dit_ptr(i32 %t520)
  store i32 %t531, ptr %t532, !tbaa !2
  %t533 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 76)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 95)
  %t534 = add i32 0, 0
  %t535 = load i32, ptr %s0
  %t536 = load i32, ptr %s4
  %t537 = call i32 @dit_f2(i32 %t535, i32 %t536, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t538 = add i32 0, 0
  call i32 @putchar(i32 76)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 95)
  %t539 = add i32 0, 0
  %t540 = load i32, ptr %s0
  %t541 = load i32, ptr %s4
  %t542 = call i32 @dit_f2(i32 %t540, i32 %t541, i32 0, i32 0)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  %t543 = add i32 0, 0
  %t544 = load i32, ptr %s0
  %t545 = add i32 0, 2
  %t546 = add i32 %t544, 4
  %t547 = call ptr @dit_ptr(i32 %t546)
  store i32 %t545, ptr %t547, !tbaa !2
  %t548 = add i32 0, 0
  %t549 = load i32, ptr %s0
  %t550 = load i32, ptr %s4
  %t551 = add i32 %t549, 5
  %t552 = call ptr @dit_ptr(i32 %t551)
  store i32 %t550, ptr %t552, !tbaa !2
  %t553 = add i32 0, 0
  %t554 = load i32, ptr %s0
  %t555 = add i32 0, 0
  %t556 = call i32 @dit_f1(i32 %t554, i32 %t555, i32 0, i32 0)
  store i32 %t556, ptr %s6
  %t557 = add i32 0, 0
  %t558 = load i32, ptr %s7
  %t559 = load i32, ptr %s0
  %t560 = add i32 %t559, 4
  %t561 = call ptr @dit_ptr(i32 %t560)
  %t562 = load i32, ptr %t561, !tbaa !2
  %t563 = add i32 0, 100000
  %t564 = mul i32 %t562, %t563
  %t565 = load i32, ptr %s0
  %t566 = add i32 %t565, 5
  %t567 = call ptr @dit_ptr(i32 %t566)
  %t568 = load i32, ptr %t567, !tbaa !2
  %t569 = add i32 %t564, %t568
  %t570 = add i32 %t558, 1
  %t571 = call ptr @dit_ptr(i32 %t570)
  store i32 %t569, ptr %t571, !tbaa !2
  %t572 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 76)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 95)
  %t573 = add i32 0, 0
  %t574 = load i32, ptr %s0
  %t575 = load i32, ptr %s4
  %t576 = call i32 @dit_f2(i32 %t574, i32 %t575, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t577 = add i32 0, 0
  call i32 @putchar(i32 76)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 95)
  %t578 = add i32 0, 0
  %t579 = load i32, ptr %s0
  %t580 = load i32, ptr %s4
  %t581 = call i32 @dit_f2(i32 %t579, i32 %t580, i32 0, i32 0)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  %t582 = add i32 0, 0
  %t583 = load i32, ptr %s0
  %t584 = add i32 0, 3
  %t585 = add i32 %t583, 4
  %t586 = call ptr @dit_ptr(i32 %t585)
  store i32 %t584, ptr %t586, !tbaa !2
  %t587 = add i32 0, 0
  %t588 = load i32, ptr %s0
  %t589 = load i32, ptr %s4
  %t590 = add i32 %t588, 5
  %t591 = call ptr @dit_ptr(i32 %t590)
  store i32 %t589, ptr %t591, !tbaa !2
  %t592 = add i32 0, 0
  %t593 = load i32, ptr %s0
  %t594 = add i32 0, 0
  %t595 = call i32 @dit_f3(i32 %t593, i32 %t594, i32 0, i32 0)
  store i32 %t595, ptr %s3
  %t596 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t597 = add i32 0, 0
  %t598 = load i32, ptr %s0
  %t599 = load i32, ptr %s3
  %t600 = call i32 @dit_f5(i32 %t598, i32 %t599, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 91)
  call i32 @putchar(i32 32)
  %t601 = add i32 0, 0
  %t602 = load i32, ptr %s0
  %t603 = load i32, ptr %s5
  %t604 = call i32 @dit_f5(i32 %t602, i32 %t603, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  %t605 = add i32 0, 0
  %t606 = load i32, ptr %s0
  %t607 = load i32, ptr %s7
  %t608 = call ptr @dit_ptr(i32 %t607)
  %t609 = load i32, ptr %t608, !tbaa !2
  %t610 = call i32 @dit_f6(i32 %t606, i32 %t609, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 93)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 91)
  call i32 @putchar(i32 32)
  %t611 = add i32 0, 0
  %t612 = load i32, ptr %s0
  %t613 = load i32, ptr %s6
  %t614 = call i32 @dit_f5(i32 %t612, i32 %t613, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  %t615 = add i32 0, 0
  %t616 = load i32, ptr %s0
  %t617 = load i32, ptr %s7
  %t618 = add i32 %t617, 1
  %t619 = call ptr @dit_ptr(i32 %t618)
  %t620 = load i32, ptr %t619, !tbaa !2
  %t621 = call i32 @dit_f6(i32 %t616, i32 %t620, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 93)
  call i32 @putchar(i32 10)
  %t622 = add i32 0, 0
  %t623 = load i32, ptr %s3
  br label %Lend_467
Lelse_467:
  %t624 = load i32, ptr %s2
  %t625 = add i32 0, 87
  %t626 = icmp eq i32 %t624, %t625
  %t627 = zext i1 %t626 to i32
  %t628 = icmp ne i32 %t627, 0
  br i1 %t628, label %Lthen_628, label %Lelse_628
Lthen_628:
  %t629 = load i32, ptr %s0
  %t630 = add i32 0, 0
  %t631 = call i32 @dit_f3(i32 %t629, i32 %t630, i32 0, i32 0)
  store i32 %t631, ptr %s4
  %t632 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 76)
  call i32 @putchar(i32 119)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 95)
  %t633 = add i32 0, 0
  %t634 = load i32, ptr %s0
  %t635 = load i32, ptr %s4
  %t636 = call i32 @dit_f2(i32 %t634, i32 %t635, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t637 = add i32 0, 0
  call i32 @putchar(i32 76)
  call i32 @putchar(i32 119)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 95)
  %t638 = add i32 0, 0
  %t639 = load i32, ptr %s0
  %t640 = load i32, ptr %s4
  %t641 = call i32 @dit_f2(i32 %t639, i32 %t640, i32 0, i32 0)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  %t642 = add i32 0, 0
  %t643 = load i32, ptr %s0
  %t644 = add i32 0, 0
  %t645 = call i32 @dit_f1(i32 %t643, i32 %t644, i32 0, i32 0)
  store i32 %t645, ptr %s5
  %t646 = add i32 0, 0
  %t647 = load i32, ptr %s0
  %t648 = add i32 0, 0
  %t649 = call i32 @dit_f3(i32 %t647, i32 %t648, i32 0, i32 0)
  store i32 %t649, ptr %s6
  %t650 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t651 = add i32 0, 0
  %t652 = load i32, ptr %s0
  %t653 = load i32, ptr %s6
  %t654 = call i32 @dit_f5(i32 %t652, i32 %t653, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t655 = add i32 0, 0
  %t656 = load i32, ptr %s0
  %t657 = load i32, ptr %s5
  %t658 = call i32 @dit_f5(i32 %t656, i32 %t657, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 10)
  %t659 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  %t660 = add i32 0, 0
  %t661 = load i32, ptr %s0
  %t662 = load i32, ptr %s6
  %t663 = call i32 @dit_f5(i32 %t661, i32 %t662, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 76)
  call i32 @putchar(i32 119)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 95)
  %t664 = add i32 0, 0
  %t665 = load i32, ptr %s0
  %t666 = load i32, ptr %s4
  %t667 = call i32 @dit_f2(i32 %t665, i32 %t666, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 76)
  call i32 @putchar(i32 119)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 95)
  %t668 = add i32 0, 0
  %t669 = load i32, ptr %s0
  %t670 = load i32, ptr %s4
  %t671 = call i32 @dit_f2(i32 %t669, i32 %t670, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t672 = add i32 0, 0
  call i32 @putchar(i32 76)
  call i32 @putchar(i32 119)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 95)
  %t673 = add i32 0, 0
  %t674 = load i32, ptr %s0
  %t675 = load i32, ptr %s4
  %t676 = call i32 @dit_f2(i32 %t674, i32 %t675, i32 0, i32 0)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  %t677 = add i32 0, 0
  %t678 = load i32, ptr %s0
  %t679 = add i32 0, 0
  %t680 = call i32 @dit_f1(i32 %t678, i32 %t679, i32 0, i32 0)
  store i32 %t680, ptr %s5
  %t681 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 76)
  call i32 @putchar(i32 119)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 95)
  %t682 = add i32 0, 0
  %t683 = load i32, ptr %s0
  %t684 = load i32, ptr %s4
  %t685 = call i32 @dit_f2(i32 %t683, i32 %t684, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t686 = add i32 0, 0
  call i32 @putchar(i32 76)
  call i32 @putchar(i32 119)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 95)
  %t687 = add i32 0, 0
  %t688 = load i32, ptr %s0
  %t689 = load i32, ptr %s4
  %t690 = call i32 @dit_f2(i32 %t688, i32 %t689, i32 0, i32 0)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  %t691 = add i32 0, 0
  %t692 = load i32, ptr %s0
  %t693 = add i32 0, 4
  %t694 = add i32 %t692, 4
  %t695 = call ptr @dit_ptr(i32 %t694)
  store i32 %t693, ptr %t695, !tbaa !2
  %t696 = add i32 0, 0
  %t697 = load i32, ptr %s0
  %t698 = load i32, ptr %s4
  %t699 = add i32 %t697, 5
  %t700 = call ptr @dit_ptr(i32 %t699)
  store i32 %t698, ptr %t700, !tbaa !2
  %t701 = add i32 0, 0
  %t702 = load i32, ptr %s0
  %t703 = add i32 0, 0
  %t704 = call i32 @dit_f3(i32 %t702, i32 %t703, i32 0, i32 0)
  store i32 %t704, ptr %s3
  %t705 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t706 = add i32 0, 0
  %t707 = load i32, ptr %s0
  %t708 = load i32, ptr %s3
  %t709 = call i32 @dit_f5(i32 %t707, i32 %t708, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t710 = add i32 0, 0
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 10)
  %t711 = add i32 0, 0
  %t712 = load i32, ptr %s3
  br label %Lend_628
Lelse_628:
  %t713 = load i32, ptr %s2
  %t714 = add i32 0, 113
  %t715 = icmp eq i32 %t713, %t714
  %t716 = zext i1 %t715 to i32
  %t717 = icmp ne i32 %t716, 0
  br i1 %t717, label %Lthen_717, label %Lelse_717
Lthen_717:
  %t718 = load i32, ptr %s0
  %t719 = add i32 %t718, 7
  %t720 = call ptr @dit_ptr(i32 %t719)
  %t721 = load i32, ptr %t720, !tbaa !2
  %t722 = load i32, ptr %s0
  %t723 = add i32 %t722, 7
  %t724 = call ptr @dit_ptr(i32 %t723)
  %t725 = load i32, ptr %t724, !tbaa !2
  %t726 = add i32 0, 2
  %t727 = sdiv i32 %t725, %t726
  %t728 = add i32 0, 2
  %t729 = mul i32 %t727, %t728
  %t730 = sub i32 %t721, %t729
  %t731 = add i32 0, 0
  %t732 = icmp eq i32 %t730, %t731
  %t733 = zext i1 %t732 to i32
  %t734 = icmp ne i32 %t733, 0
  br i1 %t734, label %Lthen_734, label %Lelse_734
Lthen_734:
  call i32 @putchar(i32 69)
  call i32 @putchar(i32 82)
  call i32 @putchar(i32 82)
  call i32 @putchar(i32 79)
  call i32 @putchar(i32 82)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 113)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 10)
  %t735 = add i32 0, 0
  %t736 = add i32 0, -1
  %t737 = call i32 @dit_alloc(i32 %t736)
  %t738 = add i32 0, 0
  br label %Lend_734
Lelse_734:
  %t739 = add i32 0, 0
  br label %Lend_734
Lend_734:
  %t740 = phi i32 [ %t738, %Lthen_734 ], [ %t739, %Lelse_734 ]
  %t741 = load i32, ptr %s0
  %t742 = add i32 0, 0
  %t743 = call i32 @dit_f3(i32 %t741, i32 %t742, i32 0, i32 0)
  store i32 %t743, ptr %s3
  %t744 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t745 = add i32 0, 0
  %t746 = load i32, ptr %s0
  %t747 = load i32, ptr %s3
  %t748 = call i32 @dit_f5(i32 %t746, i32 %t747, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t749 = add i32 0, 0
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t750 = add i32 0, 0
  %t751 = load i32, ptr %s3
  br label %Lend_717
Lelse_717:
  %t752 = load i32, ptr %s2
  %t753 = add i32 0, 119
  %t754 = icmp eq i32 %t752, %t753
  %t755 = zext i1 %t754 to i32
  %t756 = icmp ne i32 %t755, 0
  br i1 %t756, label %Lthen_756, label %Lelse_756
Lthen_756:
  %t757 = load i32, ptr %s0
  %t758 = add i32 %t757, 7
  %t759 = call ptr @dit_ptr(i32 %t758)
  %t760 = load i32, ptr %t759, !tbaa !2
  %t761 = load i32, ptr %s0
  %t762 = add i32 %t761, 7
  %t763 = call ptr @dit_ptr(i32 %t762)
  %t764 = load i32, ptr %t763, !tbaa !2
  %t765 = add i32 0, 2
  %t766 = sdiv i32 %t764, %t765
  %t767 = add i32 0, 2
  %t768 = mul i32 %t766, %t767
  %t769 = sub i32 %t760, %t768
  %t770 = add i32 0, 0
  %t771 = icmp eq i32 %t769, %t770
  %t772 = zext i1 %t771 to i32
  %t773 = icmp ne i32 %t772, 0
  br i1 %t773, label %Lthen_773, label %Lelse_773
Lthen_773:
  call i32 @putchar(i32 69)
  call i32 @putchar(i32 82)
  call i32 @putchar(i32 82)
  call i32 @putchar(i32 79)
  call i32 @putchar(i32 82)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 113)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 10)
  %t774 = add i32 0, 0
  %t775 = add i32 0, -1
  %t776 = call i32 @dit_alloc(i32 %t775)
  %t777 = add i32 0, 0
  br label %Lend_773
Lelse_773:
  %t778 = add i32 0, 0
  br label %Lend_773
Lend_773:
  %t779 = phi i32 [ %t777, %Lthen_773 ], [ %t778, %Lelse_773 ]
  %t780 = load i32, ptr %s0
  %t781 = add i32 0, 0
  %t782 = call i32 @dit_f1(i32 %t780, i32 %t781, i32 0, i32 0)
  store i32 %t782, ptr %s5
  %t783 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t784 = add i32 0, 0
  %t785 = load i32, ptr %s0
  %t786 = load i32, ptr %s5
  %t787 = call i32 @dit_f5(i32 %t785, i32 %t786, i32 0, i32 0)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t788 = add i32 0, 0
  %t789 = load i32, ptr %s0
  %t790 = add i32 0, 0
  %t791 = call i32 @dit_f3(i32 %t789, i32 %t790, i32 0, i32 0)
  store i32 %t791, ptr %s3
  %t792 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t793 = add i32 0, 0
  %t794 = load i32, ptr %s0
  %t795 = load i32, ptr %s3
  %t796 = call i32 @dit_f5(i32 %t794, i32 %t795, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t797 = add i32 0, 0
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 10)
  %t798 = add i32 0, 0
  %t799 = load i32, ptr %s3
  br label %Lend_756
Lelse_756:
  %t800 = load i32, ptr %s2
  %t801 = add i32 0, 112
  %t802 = icmp eq i32 %t800, %t801
  %t803 = zext i1 %t802 to i32
  %t804 = icmp ne i32 %t803, 0
  br i1 %t804, label %Lthen_804, label %Lelse_804
Lthen_804:
  %t805 = load i32, ptr %s0
  %t806 = add i32 %t805, 7
  %t807 = call ptr @dit_ptr(i32 %t806)
  %t808 = load i32, ptr %t807, !tbaa !2
  %t809 = load i32, ptr %s0
  %t810 = add i32 %t809, 7
  %t811 = call ptr @dit_ptr(i32 %t810)
  %t812 = load i32, ptr %t811, !tbaa !2
  %t813 = add i32 0, 2
  %t814 = sdiv i32 %t812, %t813
  %t815 = add i32 0, 2
  %t816 = mul i32 %t814, %t815
  %t817 = sub i32 %t808, %t816
  %t818 = add i32 0, 0
  %t819 = icmp eq i32 %t817, %t818
  %t820 = zext i1 %t819 to i32
  %t821 = icmp ne i32 %t820, 0
  br i1 %t821, label %Lthen_821, label %Lelse_821
Lthen_821:
  call i32 @putchar(i32 69)
  call i32 @putchar(i32 82)
  call i32 @putchar(i32 82)
  call i32 @putchar(i32 79)
  call i32 @putchar(i32 82)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 113)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 10)
  %t822 = add i32 0, 0
  %t823 = add i32 0, -1
  %t824 = call i32 @dit_alloc(i32 %t823)
  %t825 = add i32 0, 0
  br label %Lend_821
Lelse_821:
  %t826 = add i32 0, 0
  br label %Lend_821
Lend_821:
  %t827 = phi i32 [ %t825, %Lthen_821 ], [ %t826, %Lelse_821 ]
  %t828 = load i32, ptr %s0
  %t829 = add i32 0, 0
  %t830 = call i32 @dit_f1(i32 %t828, i32 %t829, i32 0, i32 0)
  store i32 %t830, ptr %s5
  %t831 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t832 = add i32 0, 0
  %t833 = load i32, ptr %s0
  %t834 = load i32, ptr %s5
  %t835 = call i32 @dit_f5(i32 %t833, i32 %t834, i32 0, i32 0)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t836 = add i32 0, 0
  %t837 = load i32, ptr %s0
  %t838 = add i32 0, 0
  %t839 = call i32 @dit_f3(i32 %t837, i32 %t838, i32 0, i32 0)
  store i32 %t839, ptr %s3
  %t840 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t841 = add i32 0, 0
  %t842 = load i32, ptr %s0
  %t843 = load i32, ptr %s3
  %t844 = call i32 @dit_f5(i32 %t842, i32 %t843, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t845 = add i32 0, 0
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 10)
  %t846 = add i32 0, 0
  %t847 = load i32, ptr %s3
  br label %Lend_804
Lelse_804:
  %t848 = load i32, ptr %s2
  %t849 = add i32 0, 84
  %t850 = icmp eq i32 %t848, %t849
  %t851 = zext i1 %t850 to i32
  %t852 = icmp ne i32 %t851, 0
  br i1 %t852, label %Lthen_852, label %Lelse_852
Lthen_852:
  %t853 = load i32, ptr %s0
  %t854 = add i32 %t853, 7
  %t855 = call ptr @dit_ptr(i32 %t854)
  %t856 = load i32, ptr %t855, !tbaa !2
  %t857 = add i32 0, 4
  %t858 = sdiv i32 %t856, %t857
  %t859 = load i32, ptr %s0
  %t860 = add i32 %t859, 7
  %t861 = call ptr @dit_ptr(i32 %t860)
  %t862 = load i32, ptr %t861, !tbaa !2
  %t863 = add i32 0, 4
  %t864 = sdiv i32 %t862, %t863
  %t865 = add i32 0, 2
  %t866 = sdiv i32 %t864, %t865
  %t867 = add i32 0, 2
  %t868 = mul i32 %t866, %t867
  %t869 = sub i32 %t858, %t868
  %t870 = add i32 0, 0
  %t871 = icmp eq i32 %t869, %t870
  %t872 = zext i1 %t871 to i32
  %t873 = icmp ne i32 %t872, 0
  br i1 %t873, label %Lthen_873, label %Lelse_873
Lthen_873:
  call i32 @putchar(i32 69)
  call i32 @putchar(i32 82)
  call i32 @putchar(i32 82)
  call i32 @putchar(i32 79)
  call i32 @putchar(i32 82)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 113)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 10)
  %t874 = add i32 0, 0
  %t875 = add i32 0, -1
  %t876 = call i32 @dit_alloc(i32 %t875)
  %t877 = add i32 0, 0
  br label %Lend_873
Lelse_873:
  %t878 = add i32 0, 0
  br label %Lend_873
Lend_873:
  %t879 = phi i32 [ %t877, %Lthen_873 ], [ %t878, %Lelse_873 ]
  %t880 = load i32, ptr %s0
  %t881 = add i32 0, 0
  %t882 = call i32 @dit_f3(i32 %t880, i32 %t881, i32 0, i32 0)
  store i32 %t882, ptr %s4
  %t883 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t884 = add i32 0, 0
  %t885 = load i32, ptr %s0
  %t886 = load i32, ptr %s4
  %t887 = call i32 @dit_f5(i32 %t885, i32 %t886, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t888 = add i32 0, 0
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t889 = add i32 0, 0
  %t890 = load i32, ptr %s0
  %t891 = add i32 0, 0
  %t892 = call i32 @dit_f3(i32 %t890, i32 %t891, i32 0, i32 0)
  store i32 %t892, ptr %s3
  %t893 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t894 = add i32 0, 0
  %t895 = load i32, ptr %s0
  %t896 = load i32, ptr %s3
  %t897 = call i32 @dit_f5(i32 %t895, i32 %t896, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t898 = add i32 0, 0
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 32)
  %t899 = add i32 0, 0
  %t900 = load i32, ptr %s0
  %t901 = load i32, ptr %s4
  %t902 = call i32 @dit_f5(i32 %t900, i32 %t901, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 10)
  %t903 = add i32 0, 0
  %t904 = load i32, ptr %s3
  br label %Lend_852
Lelse_852:
  %t905 = load i32, ptr %s2
  %t906 = add i32 0, 78
  %t907 = icmp eq i32 %t905, %t906
  %t908 = zext i1 %t907 to i32
  %t909 = icmp ne i32 %t908, 0
  br i1 %t909, label %Lthen_909, label %Lelse_909
Lthen_909:
  %t910 = load i32, ptr %s0
  %t911 = add i32 %t910, 7
  %t912 = call ptr @dit_ptr(i32 %t911)
  %t913 = load i32, ptr %t912, !tbaa !2
  %t914 = add i32 0, 8
  %t915 = sdiv i32 %t913, %t914
  %t916 = load i32, ptr %s0
  %t917 = add i32 %t916, 7
  %t918 = call ptr @dit_ptr(i32 %t917)
  %t919 = load i32, ptr %t918, !tbaa !2
  %t920 = add i32 0, 8
  %t921 = sdiv i32 %t919, %t920
  %t922 = add i32 0, 2
  %t923 = sdiv i32 %t921, %t922
  %t924 = add i32 0, 2
  %t925 = mul i32 %t923, %t924
  %t926 = sub i32 %t915, %t925
  %t927 = add i32 0, 0
  %t928 = icmp eq i32 %t926, %t927
  %t929 = zext i1 %t928 to i32
  %t930 = icmp ne i32 %t929, 0
  br i1 %t930, label %Lthen_930, label %Lelse_930
Lthen_930:
  call i32 @putchar(i32 69)
  call i32 @putchar(i32 82)
  call i32 @putchar(i32 82)
  call i32 @putchar(i32 79)
  call i32 @putchar(i32 82)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 113)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 10)
  %t931 = add i32 0, 0
  %t932 = add i32 0, -1
  %t933 = call i32 @dit_alloc(i32 %t932)
  %t934 = add i32 0, 0
  br label %Lend_930
Lelse_930:
  %t935 = add i32 0, 0
  br label %Lend_930
Lend_930:
  %t936 = phi i32 [ %t934, %Lthen_930 ], [ %t935, %Lelse_930 ]
  %t937 = load i32, ptr %s0
  %t938 = add i32 0, 0
  %t939 = call i32 @dit_f3(i32 %t937, i32 %t938, i32 0, i32 0)
  store i32 %t939, ptr %s3
  %t940 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t941 = add i32 0, 0
  %t942 = load i32, ptr %s0
  %t943 = load i32, ptr %s3
  %t944 = call i32 @dit_f5(i32 %t942, i32 %t943, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t945 = add i32 0, 0
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t946 = add i32 0, 0
  %t947 = load i32, ptr %s3
  br label %Lend_909
Lelse_909:
  %t948 = load i32, ptr %s2
  %t949 = add i32 0, 90
  %t950 = icmp eq i32 %t948, %t949
  %t951 = zext i1 %t950 to i32
  %t952 = icmp ne i32 %t951, 0
  br i1 %t952, label %Lthen_952, label %Lelse_952
Lthen_952:
  %t953 = load i32, ptr %s0
  %t954 = add i32 %t953, 7
  %t955 = call ptr @dit_ptr(i32 %t954)
  %t956 = load i32, ptr %t955, !tbaa !2
  %t957 = add i32 0, 8
  %t958 = sdiv i32 %t956, %t957
  %t959 = load i32, ptr %s0
  %t960 = add i32 %t959, 7
  %t961 = call ptr @dit_ptr(i32 %t960)
  %t962 = load i32, ptr %t961, !tbaa !2
  %t963 = add i32 0, 8
  %t964 = sdiv i32 %t962, %t963
  %t965 = add i32 0, 2
  %t966 = sdiv i32 %t964, %t965
  %t967 = add i32 0, 2
  %t968 = mul i32 %t966, %t967
  %t969 = sub i32 %t958, %t968
  %t970 = add i32 0, 0
  %t971 = icmp eq i32 %t969, %t970
  %t972 = zext i1 %t971 to i32
  %t973 = icmp ne i32 %t972, 0
  br i1 %t973, label %Lthen_973, label %Lelse_973
Lthen_973:
  call i32 @putchar(i32 69)
  call i32 @putchar(i32 82)
  call i32 @putchar(i32 82)
  call i32 @putchar(i32 79)
  call i32 @putchar(i32 82)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 113)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 10)
  %t974 = add i32 0, 0
  %t975 = add i32 0, -1
  %t976 = call i32 @dit_alloc(i32 %t975)
  %t977 = add i32 0, 0
  br label %Lend_973
Lelse_973:
  %t978 = add i32 0, 0
  br label %Lend_973
Lend_973:
  %t979 = phi i32 [ %t977, %Lthen_973 ], [ %t978, %Lelse_973 ]
  %t980 = load i32, ptr %s0
  %t981 = add i32 0, 0
  %t982 = call i32 @dit_f1(i32 %t980, i32 %t981, i32 0, i32 0)
  store i32 %t982, ptr %s5
  %t983 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t984 = add i32 0, 0
  %t985 = load i32, ptr %s0
  %t986 = load i32, ptr %s5
  %t987 = call i32 @dit_f5(i32 %t985, i32 %t986, i32 0, i32 0)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t988 = add i32 0, 0
  %t989 = load i32, ptr %s0
  %t990 = add i32 0, 0
  %t991 = call i32 @dit_f3(i32 %t989, i32 %t990, i32 0, i32 0)
  store i32 %t991, ptr %s3
  %t992 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t993 = add i32 0, 0
  %t994 = load i32, ptr %s0
  %t995 = load i32, ptr %s3
  %t996 = call i32 @dit_f5(i32 %t994, i32 %t995, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t997 = add i32 0, 0
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 10)
  %t998 = add i32 0, 0
  %t999 = load i32, ptr %s3
  br label %Lend_952
Lelse_952:
  %t1000 = load i32, ptr %s2
  %t1001 = add i32 0, 66
  %t1002 = icmp eq i32 %t1000, %t1001
  %t1003 = zext i1 %t1002 to i32
  %t1004 = icmp ne i32 %t1003, 0
  br i1 %t1004, label %Lthen_1004, label %Lelse_1004
Lthen_1004:
  %t1005 = load i32, ptr %s0
  %t1006 = add i32 %t1005, 7
  %t1007 = call ptr @dit_ptr(i32 %t1006)
  %t1008 = load i32, ptr %t1007, !tbaa !2
  %t1009 = add i32 0, 8
  %t1010 = sdiv i32 %t1008, %t1009
  %t1011 = load i32, ptr %s0
  %t1012 = add i32 %t1011, 7
  %t1013 = call ptr @dit_ptr(i32 %t1012)
  %t1014 = load i32, ptr %t1013, !tbaa !2
  %t1015 = add i32 0, 8
  %t1016 = sdiv i32 %t1014, %t1015
  %t1017 = add i32 0, 2
  %t1018 = sdiv i32 %t1016, %t1017
  %t1019 = add i32 0, 2
  %t1020 = mul i32 %t1018, %t1019
  %t1021 = sub i32 %t1010, %t1020
  %t1022 = add i32 0, 0
  %t1023 = icmp eq i32 %t1021, %t1022
  %t1024 = zext i1 %t1023 to i32
  %t1025 = icmp ne i32 %t1024, 0
  br i1 %t1025, label %Lthen_1025, label %Lelse_1025
Lthen_1025:
  call i32 @putchar(i32 69)
  call i32 @putchar(i32 82)
  call i32 @putchar(i32 82)
  call i32 @putchar(i32 79)
  call i32 @putchar(i32 82)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 113)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 10)
  %t1026 = add i32 0, 0
  %t1027 = add i32 0, -1
  %t1028 = call i32 @dit_alloc(i32 %t1027)
  %t1029 = add i32 0, 0
  br label %Lend_1025
Lelse_1025:
  %t1030 = add i32 0, 0
  br label %Lend_1025
Lend_1025:
  %t1031 = phi i32 [ %t1029, %Lthen_1025 ], [ %t1030, %Lelse_1025 ]
  %t1032 = load i32, ptr %s0
  %t1033 = add i32 0, 0
  %t1034 = call i32 @dit_f1(i32 %t1032, i32 %t1033, i32 0, i32 0)
  store i32 %t1034, ptr %s5
  %t1035 = add i32 0, 0
  %t1036 = load i32, ptr %s0
  %t1037 = add i32 0, 0
  %t1038 = call i32 @dit_f3(i32 %t1036, i32 %t1037, i32 0, i32 0)
  store i32 %t1038, ptr %s3
  %t1039 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t1040 = add i32 0, 0
  %t1041 = load i32, ptr %s0
  %t1042 = load i32, ptr %s3
  %t1043 = call i32 @dit_f5(i32 %t1041, i32 %t1042, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t1044 = add i32 0, 0
  %t1045 = load i32, ptr %s0
  %t1046 = load i32, ptr %s5
  %t1047 = call i32 @dit_f5(i32 %t1045, i32 %t1046, i32 0, i32 0)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t1048 = add i32 0, 0
  %t1049 = load i32, ptr %s3
  br label %Lend_1004
Lelse_1004:
  %t1050 = load i32, ptr %s2
  %t1051 = add i32 0, 89
  %t1052 = icmp eq i32 %t1050, %t1051
  %t1053 = zext i1 %t1052 to i32
  %t1054 = icmp ne i32 %t1053, 0
  br i1 %t1054, label %Lthen_1054, label %Lelse_1054
Lthen_1054:
  %t1055 = load i32, ptr %s0
  %t1056 = add i32 %t1055, 7
  %t1057 = call ptr @dit_ptr(i32 %t1056)
  %t1058 = load i32, ptr %t1057, !tbaa !2
  %t1059 = add i32 0, 8
  %t1060 = sdiv i32 %t1058, %t1059
  %t1061 = load i32, ptr %s0
  %t1062 = add i32 %t1061, 7
  %t1063 = call ptr @dit_ptr(i32 %t1062)
  %t1064 = load i32, ptr %t1063, !tbaa !2
  %t1065 = add i32 0, 8
  %t1066 = sdiv i32 %t1064, %t1065
  %t1067 = add i32 0, 2
  %t1068 = sdiv i32 %t1066, %t1067
  %t1069 = add i32 0, 2
  %t1070 = mul i32 %t1068, %t1069
  %t1071 = sub i32 %t1060, %t1070
  %t1072 = add i32 0, 0
  %t1073 = icmp eq i32 %t1071, %t1072
  %t1074 = zext i1 %t1073 to i32
  %t1075 = icmp ne i32 %t1074, 0
  br i1 %t1075, label %Lthen_1075, label %Lelse_1075
Lthen_1075:
  call i32 @putchar(i32 69)
  call i32 @putchar(i32 82)
  call i32 @putchar(i32 82)
  call i32 @putchar(i32 79)
  call i32 @putchar(i32 82)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 113)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 10)
  %t1076 = add i32 0, 0
  %t1077 = add i32 0, -1
  %t1078 = call i32 @dit_alloc(i32 %t1077)
  %t1079 = add i32 0, 0
  br label %Lend_1075
Lelse_1075:
  %t1080 = add i32 0, 0
  br label %Lend_1075
Lend_1075:
  %t1081 = phi i32 [ %t1079, %Lthen_1075 ], [ %t1080, %Lelse_1075 ]
  %t1082 = load i32, ptr %s0
  %t1083 = add i32 0, 0
  %t1084 = call i32 @dit_f1(i32 %t1082, i32 %t1083, i32 0, i32 0)
  store i32 %t1084, ptr %s5
  %t1085 = add i32 0, 0
  %t1086 = load i32, ptr %s0
  %t1087 = add i32 0, 0
  %t1088 = call i32 @dit_f3(i32 %t1086, i32 %t1087, i32 0, i32 0)
  store i32 %t1088, ptr %s3
  %t1089 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t1090 = add i32 0, 0
  %t1091 = load i32, ptr %s0
  %t1092 = load i32, ptr %s3
  %t1093 = call i32 @dit_f5(i32 %t1091, i32 %t1092, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t1094 = add i32 0, 0
  %t1095 = load i32, ptr %s0
  %t1096 = load i32, ptr %s5
  %t1097 = call i32 @dit_f5(i32 %t1095, i32 %t1096, i32 0, i32 0)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t1098 = add i32 0, 0
  %t1099 = load i32, ptr %s3
  br label %Lend_1054
Lelse_1054:
  %t1100 = load i32, ptr %s2
  %t1101 = add i32 0, 120
  %t1102 = icmp eq i32 %t1100, %t1101
  %t1103 = zext i1 %t1102 to i32
  %t1104 = icmp ne i32 %t1103, 0
  br i1 %t1104, label %Lthen_1104, label %Lelse_1104
Lthen_1104:
  %t1105 = load i32, ptr %s0
  %t1106 = add i32 %t1105, 7
  %t1107 = call ptr @dit_ptr(i32 %t1106)
  %t1108 = load i32, ptr %t1107, !tbaa !2
  %t1109 = add i32 0, 8
  %t1110 = sdiv i32 %t1108, %t1109
  %t1111 = load i32, ptr %s0
  %t1112 = add i32 %t1111, 7
  %t1113 = call ptr @dit_ptr(i32 %t1112)
  %t1114 = load i32, ptr %t1113, !tbaa !2
  %t1115 = add i32 0, 8
  %t1116 = sdiv i32 %t1114, %t1115
  %t1117 = add i32 0, 2
  %t1118 = sdiv i32 %t1116, %t1117
  %t1119 = add i32 0, 2
  %t1120 = mul i32 %t1118, %t1119
  %t1121 = sub i32 %t1110, %t1120
  %t1122 = add i32 0, 0
  %t1123 = icmp eq i32 %t1121, %t1122
  %t1124 = zext i1 %t1123 to i32
  %t1125 = icmp ne i32 %t1124, 0
  br i1 %t1125, label %Lthen_1125, label %Lelse_1125
Lthen_1125:
  call i32 @putchar(i32 69)
  call i32 @putchar(i32 82)
  call i32 @putchar(i32 82)
  call i32 @putchar(i32 79)
  call i32 @putchar(i32 82)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 113)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 10)
  %t1126 = add i32 0, 0
  %t1127 = add i32 0, -1
  %t1128 = call i32 @dit_alloc(i32 %t1127)
  %t1129 = add i32 0, 0
  br label %Lend_1125
Lelse_1125:
  %t1130 = add i32 0, 0
  br label %Lend_1125
Lend_1125:
  %t1131 = phi i32 [ %t1129, %Lthen_1125 ], [ %t1130, %Lelse_1125 ]
  %t1132 = load i32, ptr %s0
  %t1133 = add i32 0, 0
  %t1134 = call i32 @dit_f1(i32 %t1132, i32 %t1133, i32 0, i32 0)
  store i32 %t1134, ptr %s5
  %t1135 = add i32 0, 0
  %t1136 = load i32, ptr %s0
  %t1137 = add i32 0, 0
  %t1138 = call i32 @dit_f3(i32 %t1136, i32 %t1137, i32 0, i32 0)
  store i32 %t1138, ptr %s3
  %t1139 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t1140 = add i32 0, 0
  %t1141 = load i32, ptr %s0
  %t1142 = load i32, ptr %s3
  %t1143 = call i32 @dit_f5(i32 %t1141, i32 %t1142, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t1144 = add i32 0, 0
  %t1145 = load i32, ptr %s0
  %t1146 = load i32, ptr %s5
  %t1147 = call i32 @dit_f5(i32 %t1145, i32 %t1146, i32 0, i32 0)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t1148 = add i32 0, 0
  %t1149 = load i32, ptr %s3
  br label %Lend_1104
Lelse_1104:
  %t1150 = load i32, ptr %s2
  %t1151 = add i32 0, 109
  %t1152 = icmp eq i32 %t1150, %t1151
  %t1153 = zext i1 %t1152 to i32
  %t1154 = icmp ne i32 %t1153, 0
  br i1 %t1154, label %Lthen_1154, label %Lelse_1154
Lthen_1154:
  %t1155 = load i32, ptr %s0
  %t1156 = add i32 %t1155, 7
  %t1157 = call ptr @dit_ptr(i32 %t1156)
  %t1158 = load i32, ptr %t1157, !tbaa !2
  %t1159 = add i32 0, 16
  %t1160 = sdiv i32 %t1158, %t1159
  %t1161 = load i32, ptr %s0
  %t1162 = add i32 %t1161, 7
  %t1163 = call ptr @dit_ptr(i32 %t1162)
  %t1164 = load i32, ptr %t1163, !tbaa !2
  %t1165 = add i32 0, 16
  %t1166 = sdiv i32 %t1164, %t1165
  %t1167 = add i32 0, 2
  %t1168 = sdiv i32 %t1166, %t1167
  %t1169 = add i32 0, 2
  %t1170 = mul i32 %t1168, %t1169
  %t1171 = sub i32 %t1160, %t1170
  %t1172 = add i32 0, 0
  %t1173 = icmp eq i32 %t1171, %t1172
  %t1174 = zext i1 %t1173 to i32
  %t1175 = icmp ne i32 %t1174, 0
  br i1 %t1175, label %Lthen_1175, label %Lelse_1175
Lthen_1175:
  call i32 @putchar(i32 69)
  call i32 @putchar(i32 82)
  call i32 @putchar(i32 82)
  call i32 @putchar(i32 79)
  call i32 @putchar(i32 82)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 113)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 10)
  %t1176 = add i32 0, 0
  %t1177 = add i32 0, -1
  %t1178 = call i32 @dit_alloc(i32 %t1177)
  %t1179 = add i32 0, 0
  br label %Lend_1175
Lelse_1175:
  %t1180 = add i32 0, 0
  br label %Lend_1175
Lend_1175:
  %t1181 = phi i32 [ %t1179, %Lthen_1175 ], [ %t1180, %Lelse_1175 ]
  %t1182 = load i32, ptr %s0
  %t1183 = add i32 0, 0
  %t1184 = call i32 @dit_f1(i32 %t1182, i32 %t1183, i32 0, i32 0)
  store i32 %t1184, ptr %s5
  %t1185 = add i32 0, 0
  %t1186 = load i32, ptr %s0
  %t1187 = add i32 0, 0
  %t1188 = call i32 @dit_f1(i32 %t1186, i32 %t1187, i32 0, i32 0)
  store i32 %t1188, ptr %s6
  %t1189 = add i32 0, 0
  %t1190 = load i32, ptr %s0
  %t1191 = add i32 0, 0
  %t1192 = call i32 @dit_f1(i32 %t1190, i32 %t1191, i32 0, i32 0)
  store i32 %t1192, ptr %s7
  %t1193 = add i32 0, 0
  %t1194 = load i32, ptr %s0
  %t1195 = add i32 0, 0
  %t1196 = call i32 @dit_f3(i32 %t1194, i32 %t1195, i32 0, i32 0)
  store i32 %t1196, ptr %s3
  %t1197 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t1198 = add i32 0, 0
  %t1199 = load i32, ptr %s0
  %t1200 = load i32, ptr %s3
  %t1201 = call i32 @dit_f5(i32 %t1199, i32 %t1200, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t1202 = add i32 0, 0
  %t1203 = load i32, ptr %s0
  %t1204 = load i32, ptr %s5
  %t1205 = call i32 @dit_f5(i32 %t1203, i32 %t1204, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t1206 = add i32 0, 0
  %t1207 = load i32, ptr %s0
  %t1208 = load i32, ptr %s6
  %t1209 = call i32 @dit_f5(i32 %t1207, i32 %t1208, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t1210 = add i32 0, 0
  %t1211 = load i32, ptr %s0
  %t1212 = load i32, ptr %s7
  %t1213 = call i32 @dit_f5(i32 %t1211, i32 %t1212, i32 0, i32 0)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t1214 = add i32 0, 0
  %t1215 = load i32, ptr %s3
  br label %Lend_1154
Lelse_1154:
  %t1216 = load i32, ptr %s2
  %t1217 = add i32 0, 111
  %t1218 = icmp eq i32 %t1216, %t1217
  %t1219 = zext i1 %t1218 to i32
  %t1220 = icmp ne i32 %t1219, 0
  br i1 %t1220, label %Lthen_1220, label %Lelse_1220
Lthen_1220:
  %t1221 = load i32, ptr %s0
  %t1222 = add i32 %t1221, 7
  %t1223 = call ptr @dit_ptr(i32 %t1222)
  %t1224 = load i32, ptr %t1223, !tbaa !2
  %t1225 = add i32 0, 8
  %t1226 = sdiv i32 %t1224, %t1225
  %t1227 = load i32, ptr %s0
  %t1228 = add i32 %t1227, 7
  %t1229 = call ptr @dit_ptr(i32 %t1228)
  %t1230 = load i32, ptr %t1229, !tbaa !2
  %t1231 = add i32 0, 8
  %t1232 = sdiv i32 %t1230, %t1231
  %t1233 = add i32 0, 2
  %t1234 = sdiv i32 %t1232, %t1233
  %t1235 = add i32 0, 2
  %t1236 = mul i32 %t1234, %t1235
  %t1237 = sub i32 %t1226, %t1236
  %t1238 = add i32 0, 0
  %t1239 = icmp eq i32 %t1237, %t1238
  %t1240 = zext i1 %t1239 to i32
  %t1241 = icmp ne i32 %t1240, 0
  br i1 %t1241, label %Lthen_1241, label %Lelse_1241
Lthen_1241:
  call i32 @putchar(i32 69)
  call i32 @putchar(i32 82)
  call i32 @putchar(i32 82)
  call i32 @putchar(i32 79)
  call i32 @putchar(i32 82)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 113)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 10)
  %t1242 = add i32 0, 0
  %t1243 = add i32 0, -1
  %t1244 = call i32 @dit_alloc(i32 %t1243)
  %t1245 = add i32 0, 0
  br label %Lend_1241
Lelse_1241:
  %t1246 = add i32 0, 0
  br label %Lend_1241
Lend_1241:
  %t1247 = phi i32 [ %t1245, %Lthen_1241 ], [ %t1246, %Lelse_1241 ]
  %t1248 = load i32, ptr %s0
  %t1249 = add i32 0, 0
  %t1250 = call i32 @dit_f1(i32 %t1248, i32 %t1249, i32 0, i32 0)
  store i32 %t1250, ptr %s5
  %t1251 = add i32 0, 0
  %t1252 = load i32, ptr %s0
  %t1253 = add i32 0, 0
  %t1254 = call i32 @dit_f1(i32 %t1252, i32 %t1253, i32 0, i32 0)
  store i32 %t1254, ptr %s6
  %t1255 = add i32 0, 0
  %t1256 = load i32, ptr %s0
  %t1257 = add i32 0, 0
  %t1258 = call i32 @dit_f1(i32 %t1256, i32 %t1257, i32 0, i32 0)
  store i32 %t1258, ptr %s7
  %t1259 = add i32 0, 0
  %t1260 = load i32, ptr %s0
  %t1261 = add i32 0, 0
  %t1262 = call i32 @dit_f3(i32 %t1260, i32 %t1261, i32 0, i32 0)
  store i32 %t1262, ptr %s3
  %t1263 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t1264 = add i32 0, 0
  %t1265 = load i32, ptr %s0
  %t1266 = load i32, ptr %s3
  %t1267 = call i32 @dit_f5(i32 %t1265, i32 %t1266, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 107)
  call i32 @putchar(i32 113)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t1268 = add i32 0, 0
  %t1269 = load i32, ptr %s0
  %t1270 = load i32, ptr %s5
  %t1271 = call i32 @dit_f5(i32 %t1269, i32 %t1270, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t1272 = add i32 0, 0
  %t1273 = load i32, ptr %s0
  %t1274 = load i32, ptr %s6
  %t1275 = call i32 @dit_f5(i32 %t1273, i32 %t1274, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t1276 = add i32 0, 0
  %t1277 = load i32, ptr %s0
  %t1278 = load i32, ptr %s7
  %t1279 = call i32 @dit_f5(i32 %t1277, i32 %t1278, i32 0, i32 0)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t1280 = add i32 0, 0
  %t1281 = load i32, ptr %s3
  br label %Lend_1220
Lelse_1220:
  %t1282 = load i32, ptr %s2
  %t1283 = add i32 0, 70
  %t1284 = icmp eq i32 %t1282, %t1283
  %t1285 = zext i1 %t1284 to i32
  %t1286 = icmp ne i32 %t1285, 0
  br i1 %t1286, label %Lthen_1286, label %Lelse_1286
Lthen_1286:
  %t1287 = load i32, ptr %s0
  %t1288 = add i32 %t1287, 7
  %t1289 = call ptr @dit_ptr(i32 %t1288)
  %t1290 = load i32, ptr %t1289, !tbaa !2
  %t1291 = add i32 0, 8
  %t1292 = sdiv i32 %t1290, %t1291
  %t1293 = load i32, ptr %s0
  %t1294 = add i32 %t1293, 7
  %t1295 = call ptr @dit_ptr(i32 %t1294)
  %t1296 = load i32, ptr %t1295, !tbaa !2
  %t1297 = add i32 0, 8
  %t1298 = sdiv i32 %t1296, %t1297
  %t1299 = add i32 0, 2
  %t1300 = sdiv i32 %t1298, %t1299
  %t1301 = add i32 0, 2
  %t1302 = mul i32 %t1300, %t1301
  %t1303 = sub i32 %t1292, %t1302
  %t1304 = add i32 0, 0
  %t1305 = icmp eq i32 %t1303, %t1304
  %t1306 = zext i1 %t1305 to i32
  %t1307 = icmp ne i32 %t1306, 0
  br i1 %t1307, label %Lthen_1307, label %Lelse_1307
Lthen_1307:
  call i32 @putchar(i32 69)
  call i32 @putchar(i32 82)
  call i32 @putchar(i32 82)
  call i32 @putchar(i32 79)
  call i32 @putchar(i32 82)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 113)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 10)
  %t1308 = add i32 0, 0
  %t1309 = add i32 0, -1
  %t1310 = call i32 @dit_alloc(i32 %t1309)
  %t1311 = add i32 0, 0
  br label %Lend_1307
Lelse_1307:
  %t1312 = add i32 0, 0
  br label %Lend_1307
Lend_1307:
  %t1313 = phi i32 [ %t1311, %Lthen_1307 ], [ %t1312, %Lelse_1307 ]
  %t1314 = load i32, ptr %s0
  %t1315 = add i32 0, 0
  %t1316 = call i32 @dit_f3(i32 %t1314, i32 %t1315, i32 0, i32 0)
  store i32 %t1316, ptr %s3
  %t1317 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t1318 = add i32 0, 0
  %t1319 = load i32, ptr %s0
  %t1320 = load i32, ptr %s3
  %t1321 = call i32 @dit_f5(i32 %t1319, i32 %t1320, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t1322 = add i32 0, 0
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 107)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t1323 = add i32 0, 0
  %t1324 = load i32, ptr %s3
  br label %Lend_1286
Lelse_1286:
  %t1325 = load i32, ptr %s2
  %t1326 = add i32 0, 114
  %t1327 = icmp eq i32 %t1325, %t1326
  %t1328 = zext i1 %t1327 to i32
  %t1329 = icmp ne i32 %t1328, 0
  br i1 %t1329, label %Lthen_1329, label %Lelse_1329
Lthen_1329:
  %t1330 = load i32, ptr %s0
  %t1331 = add i32 %t1330, 7
  %t1332 = call ptr @dit_ptr(i32 %t1331)
  %t1333 = load i32, ptr %t1332, !tbaa !2
  %t1334 = add i32 0, 8
  %t1335 = sdiv i32 %t1333, %t1334
  %t1336 = load i32, ptr %s0
  %t1337 = add i32 %t1336, 7
  %t1338 = call ptr @dit_ptr(i32 %t1337)
  %t1339 = load i32, ptr %t1338, !tbaa !2
  %t1340 = add i32 0, 8
  %t1341 = sdiv i32 %t1339, %t1340
  %t1342 = add i32 0, 2
  %t1343 = sdiv i32 %t1341, %t1342
  %t1344 = add i32 0, 2
  %t1345 = mul i32 %t1343, %t1344
  %t1346 = sub i32 %t1335, %t1345
  %t1347 = add i32 0, 0
  %t1348 = icmp eq i32 %t1346, %t1347
  %t1349 = zext i1 %t1348 to i32
  %t1350 = icmp ne i32 %t1349, 0
  br i1 %t1350, label %Lthen_1350, label %Lelse_1350
Lthen_1350:
  call i32 @putchar(i32 69)
  call i32 @putchar(i32 82)
  call i32 @putchar(i32 82)
  call i32 @putchar(i32 79)
  call i32 @putchar(i32 82)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 113)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 10)
  %t1351 = add i32 0, 0
  %t1352 = add i32 0, -1
  %t1353 = call i32 @dit_alloc(i32 %t1352)
  %t1354 = add i32 0, 0
  br label %Lend_1350
Lelse_1350:
  %t1355 = add i32 0, 0
  br label %Lend_1350
Lend_1350:
  %t1356 = phi i32 [ %t1354, %Lthen_1350 ], [ %t1355, %Lelse_1350 ]
  %t1357 = load i32, ptr %s0
  %t1358 = add i32 0, 0
  %t1359 = call i32 @dit_f1(i32 %t1357, i32 %t1358, i32 0, i32 0)
  store i32 %t1359, ptr %s4
  %t1360 = add i32 0, 0
  %t1361 = load i32, ptr %s0
  %t1362 = add i32 0, 0
  %t1363 = call i32 @dit_f1(i32 %t1361, i32 %t1362, i32 0, i32 0)
  store i32 %t1363, ptr %s5
  %t1364 = add i32 0, 0
  %t1365 = load i32, ptr %s0
  %t1366 = add i32 0, 0
  %t1367 = call i32 @dit_f1(i32 %t1365, i32 %t1366, i32 0, i32 0)
  store i32 %t1367, ptr %s6
  %t1368 = add i32 0, 0
  %t1369 = load i32, ptr %s0
  %t1370 = add i32 0, 0
  %t1371 = call i32 @dit_f3(i32 %t1369, i32 %t1370, i32 0, i32 0)
  store i32 %t1371, ptr %s3
  %t1372 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t1373 = add i32 0, 0
  %t1374 = load i32, ptr %s0
  %t1375 = load i32, ptr %s3
  %t1376 = call i32 @dit_f5(i32 %t1374, i32 %t1375, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t1377 = add i32 0, 0
  %t1378 = load i32, ptr %s0
  %t1379 = load i32, ptr %s4
  %t1380 = call i32 @dit_f5(i32 %t1378, i32 %t1379, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t1381 = add i32 0, 0
  %t1382 = load i32, ptr %s0
  %t1383 = load i32, ptr %s5
  %t1384 = call i32 @dit_f5(i32 %t1382, i32 %t1383, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t1385 = add i32 0, 0
  %t1386 = load i32, ptr %s0
  %t1387 = load i32, ptr %s6
  %t1388 = call i32 @dit_f5(i32 %t1386, i32 %t1387, i32 0, i32 0)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t1389 = add i32 0, 0
  %t1390 = load i32, ptr %s3
  br label %Lend_1329
Lelse_1329:
  %t1391 = load i32, ptr %s2
  %t1392 = add i32 0, 115
  %t1393 = icmp eq i32 %t1391, %t1392
  %t1394 = zext i1 %t1393 to i32
  %t1395 = icmp ne i32 %t1394, 0
  br i1 %t1395, label %Lthen_1395, label %Lelse_1395
Lthen_1395:
  %t1396 = load i32, ptr %s0
  %t1397 = add i32 %t1396, 7
  %t1398 = call ptr @dit_ptr(i32 %t1397)
  %t1399 = load i32, ptr %t1398, !tbaa !2
  %t1400 = add i32 0, 8
  %t1401 = sdiv i32 %t1399, %t1400
  %t1402 = load i32, ptr %s0
  %t1403 = add i32 %t1402, 7
  %t1404 = call ptr @dit_ptr(i32 %t1403)
  %t1405 = load i32, ptr %t1404, !tbaa !2
  %t1406 = add i32 0, 8
  %t1407 = sdiv i32 %t1405, %t1406
  %t1408 = add i32 0, 2
  %t1409 = sdiv i32 %t1407, %t1408
  %t1410 = add i32 0, 2
  %t1411 = mul i32 %t1409, %t1410
  %t1412 = sub i32 %t1401, %t1411
  %t1413 = add i32 0, 0
  %t1414 = icmp eq i32 %t1412, %t1413
  %t1415 = zext i1 %t1414 to i32
  %t1416 = icmp ne i32 %t1415, 0
  br i1 %t1416, label %Lthen_1416, label %Lelse_1416
Lthen_1416:
  call i32 @putchar(i32 69)
  call i32 @putchar(i32 82)
  call i32 @putchar(i32 82)
  call i32 @putchar(i32 79)
  call i32 @putchar(i32 82)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 113)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 10)
  %t1417 = add i32 0, 0
  %t1418 = add i32 0, -1
  %t1419 = call i32 @dit_alloc(i32 %t1418)
  %t1420 = add i32 0, 0
  br label %Lend_1416
Lelse_1416:
  %t1421 = add i32 0, 0
  br label %Lend_1416
Lend_1416:
  %t1422 = phi i32 [ %t1420, %Lthen_1416 ], [ %t1421, %Lelse_1416 ]
  %t1423 = load i32, ptr %s0
  %t1424 = add i32 0, 0
  %t1425 = call i32 @dit_f1(i32 %t1423, i32 %t1424, i32 0, i32 0)
  store i32 %t1425, ptr %s4
  %t1426 = add i32 0, 0
  %t1427 = load i32, ptr %s0
  %t1428 = add i32 0, 0
  %t1429 = call i32 @dit_f1(i32 %t1427, i32 %t1428, i32 0, i32 0)
  store i32 %t1429, ptr %s5
  %t1430 = add i32 0, 0
  %t1431 = load i32, ptr %s0
  %t1432 = add i32 0, 0
  %t1433 = call i32 @dit_f1(i32 %t1431, i32 %t1432, i32 0, i32 0)
  store i32 %t1433, ptr %s6
  %t1434 = add i32 0, 0
  %t1435 = load i32, ptr %s0
  %t1436 = add i32 0, 0
  %t1437 = call i32 @dit_f3(i32 %t1435, i32 %t1436, i32 0, i32 0)
  store i32 %t1437, ptr %s3
  %t1438 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t1439 = add i32 0, 0
  %t1440 = load i32, ptr %s0
  %t1441 = load i32, ptr %s3
  %t1442 = call i32 @dit_f5(i32 %t1440, i32 %t1441, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t1443 = add i32 0, 0
  %t1444 = load i32, ptr %s0
  %t1445 = load i32, ptr %s4
  %t1446 = call i32 @dit_f5(i32 %t1444, i32 %t1445, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t1447 = add i32 0, 0
  %t1448 = load i32, ptr %s0
  %t1449 = load i32, ptr %s5
  %t1450 = call i32 @dit_f5(i32 %t1448, i32 %t1449, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t1451 = add i32 0, 0
  %t1452 = load i32, ptr %s0
  %t1453 = load i32, ptr %s6
  %t1454 = call i32 @dit_f5(i32 %t1452, i32 %t1453, i32 0, i32 0)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t1455 = add i32 0, 0
  %t1456 = load i32, ptr %s3
  br label %Lend_1395
Lelse_1395:
  %t1457 = load i32, ptr %s2
  %t1458 = add i32 0, 98
  %t1459 = icmp eq i32 %t1457, %t1458
  %t1460 = zext i1 %t1459 to i32
  %t1461 = icmp ne i32 %t1460, 0
  br i1 %t1461, label %Lthen_1461, label %Lelse_1461
Lthen_1461:
  %t1462 = load i32, ptr %s0
  %t1463 = add i32 0, 0
  %t1464 = call i32 @dit_f1(i32 %t1462, i32 %t1463, i32 0, i32 0)
  store i32 %t1464, ptr %s5
  %t1465 = add i32 0, 0
  br label %Lwc_1466
Lwc_1466:
  %t1467 = load i32, ptr %s0
  %t1468 = add i32 %t1467, 1
  %t1469 = call ptr @dit_ptr(i32 %t1468)
  %t1470 = load i32, ptr %t1469, !tbaa !2
  %t1471 = load i32, ptr %s0
  %t1472 = add i32 %t1471, 2
  %t1473 = call ptr @dit_ptr(i32 %t1472)
  %t1474 = load i32, ptr %t1473, !tbaa !2
  %t1475 = icmp slt i32 %t1470, %t1474
  %t1476 = zext i1 %t1475 to i32
  %t1477 = icmp ne i32 %t1476, 0
  br i1 %t1477, label %Lthen_1477, label %Lelse_1477
Lthen_1477:
  %t1478 = load i32, ptr %s0
  %t1479 = call ptr @dit_ptr(i32 %t1478)
  %t1480 = load i32, ptr %t1479, !tbaa !2
  %t1481 = load i32, ptr %s0
  %t1482 = add i32 %t1481, 1
  %t1483 = call ptr @dit_ptr(i32 %t1482)
  %t1484 = load i32, ptr %t1483, !tbaa !2
  %t1485 = add i32 %t1480, 2
  %t1486 = call ptr @dit_ptr(i32 %t1485)
  %t1487 = load i32, ptr %t1486, !tbaa !2
  %t1488 = add i32 %t1487, %t1484
  %t1489 = call ptr @dit_ptr(i32 %t1488)
  %t1490 = load i32, ptr %t1489, !tbaa !2
  %t1491 = add i32 0, 32
  %t1492 = icmp eq i32 %t1490, %t1491
  %t1493 = zext i1 %t1492 to i32
  br label %Lend_1477
Lelse_1477:
  %t1494 = add i32 0, 0
  %t1495 = add i32 0, 1
  %t1496 = icmp eq i32 %t1494, %t1495
  %t1497 = zext i1 %t1496 to i32
  br label %Lend_1477
Lend_1477:
  %t1498 = phi i32 [ %t1493, %Lthen_1477 ], [ %t1497, %Lelse_1477 ]
  %t1499 = icmp ne i32 %t1498, 0
  br i1 %t1499, label %Lwb_1466, label %Lwe_1466
Lwb_1466:
  %t1500 = load i32, ptr %s0
  %t1501 = load i32, ptr %s0
  %t1502 = add i32 %t1501, 1
  %t1503 = call ptr @dit_ptr(i32 %t1502)
  %t1504 = load i32, ptr %t1503, !tbaa !2
  %t1505 = add i32 0, 1
  %t1506 = add i32 %t1504, %t1505
  %t1507 = add i32 %t1500, 1
  %t1508 = call ptr @dit_ptr(i32 %t1507)
  store i32 %t1506, ptr %t1508, !tbaa !2
  %t1509 = add i32 0, 0
  br label %Lwc_1466
Lwe_1466:
  %t1510 = add i32 0, 0
  %t1511 = load i32, ptr %s0
  %t1512 = add i32 0, 0
  %t1513 = call i32 @dit_f4(i32 %t1511, i32 %t1512, i32 0, i32 0)
  store i32 %t1513, ptr %s4
  %t1514 = add i32 0, 0
  %t1515 = add i32 0, 0
  store i32 %t1515, ptr %s7
  %t1516 = add i32 0, 0
  %t1517 = load i32, ptr %s0
  %t1518 = add i32 0, 0
  %t1519 = call i32 @dit_f4(i32 %t1517, i32 %t1518, i32 0, i32 0)
  store i32 %t1519, ptr %s4
  %t1520 = add i32 0, 0
  br label %Lwc_1521
Lwc_1521:
  %t1522 = load i32, ptr %s4
  %t1523 = add i32 0, 34
  %t1524 = icmp ne i32 %t1522, %t1523
  %t1525 = zext i1 %t1524 to i32
  %t1526 = icmp ne i32 %t1525, 0
  br i1 %t1526, label %Lwb_1521, label %Lwe_1521
Lwb_1521:
  %t1527 = load i32, ptr %s4
  %t1528 = add i32 0, 92
  %t1529 = icmp eq i32 %t1527, %t1528
  %t1530 = zext i1 %t1529 to i32
  %t1531 = icmp ne i32 %t1530, 0
  br i1 %t1531, label %Lthen_1531, label %Lelse_1531
Lthen_1531:
  %t1532 = load i32, ptr %s0
  %t1533 = add i32 0, 0
  %t1534 = call i32 @dit_f4(i32 %t1532, i32 %t1533, i32 0, i32 0)
  store i32 %t1534, ptr %s6
  %t1535 = add i32 0, 0
  %t1536 = add i32 0, 0
  br label %Lend_1531
Lelse_1531:
  %t1537 = add i32 0, 0
  br label %Lend_1531
Lend_1531:
  %t1538 = phi i32 [ %t1536, %Lthen_1531 ], [ %t1537, %Lelse_1531 ]
  %t1539 = load i32, ptr %s7
  %t1540 = add i32 0, 1
  %t1541 = add i32 %t1539, %t1540
  store i32 %t1541, ptr %s7
  %t1542 = add i32 0, 0
  %t1543 = load i32, ptr %s0
  %t1544 = add i32 0, 0
  %t1545 = call i32 @dit_f4(i32 %t1543, i32 %t1544, i32 0, i32 0)
  store i32 %t1545, ptr %s4
  %t1546 = add i32 0, 0
  br label %Lwc_1521
Lwe_1521:
  %t1547 = add i32 0, 0
  %t1548 = load i32, ptr %s0
  %t1549 = add i32 0, 0
  %t1550 = call i32 @dit_f3(i32 %t1548, i32 %t1549, i32 0, i32 0)
  store i32 %t1550, ptr %s3
  %t1551 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t1552 = add i32 0, 0
  %t1553 = load i32, ptr %s0
  %t1554 = load i32, ptr %s3
  %t1555 = call i32 @dit_f5(i32 %t1553, i32 %t1554, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  %t1556 = add i32 0, 0
  %t1557 = load i32, ptr %s0
  %t1558 = load i32, ptr %s7
  %t1559 = call i32 @dit_f2(i32 %t1557, i32 %t1558, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t1560 = add i32 0, 0
  %t1561 = load i32, ptr %s3
  br label %Lend_1461
Lelse_1461:
  %t1562 = load i32, ptr %s2
  %t1563 = add i32 0, 67
  %t1564 = icmp eq i32 %t1562, %t1563
  %t1565 = zext i1 %t1564 to i32
  %t1566 = icmp ne i32 %t1565, 0
  br i1 %t1566, label %Lthen_1566, label %Lelse_1566
Lthen_1566:
  %t1567 = load i32, ptr %s0
  %t1568 = call i32 @dit_f11(i32 %t1567, i32 0, i32 0, i32 0)
  br label %Lend_1566
Lelse_1566:
  %t1569 = load i32, ptr %s2
  %t1570 = add i32 0, 81
  %t1571 = icmp eq i32 %t1569, %t1570
  %t1572 = zext i1 %t1571 to i32
  %t1573 = icmp ne i32 %t1572, 0
  br i1 %t1573, label %Lthen_1573, label %Lelse_1573
Lthen_1573:
  %t1574 = load i32, ptr %s0
  %t1575 = add i32 %t1574, 7
  %t1576 = call ptr @dit_ptr(i32 %t1575)
  %t1577 = load i32, ptr %t1576, !tbaa !2
  %t1578 = add i32 0, 8
  %t1579 = sdiv i32 %t1577, %t1578
  %t1580 = load i32, ptr %s0
  %t1581 = add i32 %t1580, 7
  %t1582 = call ptr @dit_ptr(i32 %t1581)
  %t1583 = load i32, ptr %t1582, !tbaa !2
  %t1584 = add i32 0, 8
  %t1585 = sdiv i32 %t1583, %t1584
  %t1586 = add i32 0, 2
  %t1587 = sdiv i32 %t1585, %t1586
  %t1588 = add i32 0, 2
  %t1589 = mul i32 %t1587, %t1588
  %t1590 = sub i32 %t1579, %t1589
  %t1591 = add i32 0, 0
  %t1592 = icmp eq i32 %t1590, %t1591
  %t1593 = zext i1 %t1592 to i32
  %t1594 = icmp ne i32 %t1593, 0
  br i1 %t1594, label %Lthen_1594, label %Lelse_1594
Lthen_1594:
  call i32 @putchar(i32 69)
  call i32 @putchar(i32 82)
  call i32 @putchar(i32 82)
  call i32 @putchar(i32 79)
  call i32 @putchar(i32 82)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 113)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 10)
  %t1595 = add i32 0, 0
  %t1596 = add i32 0, -1
  %t1597 = call i32 @dit_alloc(i32 %t1596)
  %t1598 = add i32 0, 0
  br label %Lend_1594
Lelse_1594:
  %t1599 = add i32 0, 0
  br label %Lend_1594
Lend_1594:
  %t1600 = phi i32 [ %t1598, %Lthen_1594 ], [ %t1599, %Lelse_1594 ]
  %t1601 = load i32, ptr %s0
  %t1602 = add i32 0, 0
  %t1603 = call i32 @dit_f1(i32 %t1601, i32 %t1602, i32 0, i32 0)
  store i32 %t1603, ptr %s5
  %t1604 = add i32 0, 0
  br label %Lwc_1605
Lwc_1605:
  %t1606 = load i32, ptr %s0
  %t1607 = add i32 %t1606, 1
  %t1608 = call ptr @dit_ptr(i32 %t1607)
  %t1609 = load i32, ptr %t1608, !tbaa !2
  %t1610 = load i32, ptr %s0
  %t1611 = add i32 %t1610, 2
  %t1612 = call ptr @dit_ptr(i32 %t1611)
  %t1613 = load i32, ptr %t1612, !tbaa !2
  %t1614 = icmp slt i32 %t1609, %t1613
  %t1615 = zext i1 %t1614 to i32
  %t1616 = icmp ne i32 %t1615, 0
  br i1 %t1616, label %Lthen_1616, label %Lelse_1616
Lthen_1616:
  %t1617 = load i32, ptr %s0
  %t1618 = call ptr @dit_ptr(i32 %t1617)
  %t1619 = load i32, ptr %t1618, !tbaa !2
  %t1620 = load i32, ptr %s0
  %t1621 = add i32 %t1620, 1
  %t1622 = call ptr @dit_ptr(i32 %t1621)
  %t1623 = load i32, ptr %t1622, !tbaa !2
  %t1624 = add i32 %t1619, 2
  %t1625 = call ptr @dit_ptr(i32 %t1624)
  %t1626 = load i32, ptr %t1625, !tbaa !2
  %t1627 = add i32 %t1626, %t1623
  %t1628 = call ptr @dit_ptr(i32 %t1627)
  %t1629 = load i32, ptr %t1628, !tbaa !2
  %t1630 = add i32 0, 32
  %t1631 = icmp eq i32 %t1629, %t1630
  %t1632 = zext i1 %t1631 to i32
  br label %Lend_1616
Lelse_1616:
  %t1633 = add i32 0, 0
  %t1634 = add i32 0, 1
  %t1635 = icmp eq i32 %t1633, %t1634
  %t1636 = zext i1 %t1635 to i32
  br label %Lend_1616
Lend_1616:
  %t1637 = phi i32 [ %t1632, %Lthen_1616 ], [ %t1636, %Lelse_1616 ]
  %t1638 = icmp ne i32 %t1637, 0
  br i1 %t1638, label %Lwb_1605, label %Lwe_1605
Lwb_1605:
  %t1639 = load i32, ptr %s0
  %t1640 = load i32, ptr %s0
  %t1641 = add i32 %t1640, 1
  %t1642 = call ptr @dit_ptr(i32 %t1641)
  %t1643 = load i32, ptr %t1642, !tbaa !2
  %t1644 = add i32 0, 1
  %t1645 = add i32 %t1643, %t1644
  %t1646 = add i32 %t1639, 1
  %t1647 = call ptr @dit_ptr(i32 %t1646)
  store i32 %t1645, ptr %t1647, !tbaa !2
  %t1648 = add i32 0, 0
  br label %Lwc_1605
Lwe_1605:
  %t1649 = add i32 0, 0
  %t1650 = load i32, ptr %s0
  %t1651 = add i32 0, 0
  %t1652 = call i32 @dit_f4(i32 %t1650, i32 %t1651, i32 0, i32 0)
  store i32 %t1652, ptr %s4
  %t1653 = add i32 0, 0
  %t1654 = add i32 0, 64
  %t1655 = load i32, ptr @dit_hp, !tbaa !1
  %t1656 = add i32 %t1655, %t1654
  %t1657 = add i32 %t1656, 3
  call void @dit_ensure(i32 %t1657)
  store i32 %t1657, ptr @dit_hp
  %t1658 = call ptr @dit_ptr(i32 %t1655)
  store i32 %t1654, ptr %t1658, !tbaa !2
  %t1659 = add i32 %t1655, 1
  %t1660 = add i32 0, 0
  %t1661 = call ptr @dit_ptr(i32 %t1659)
  store i32 %t1660, ptr %t1661, !tbaa !2
  %t1662 = add i32 %t1655, 2
  %t1663 = add i32 %t1655, 3
  %t1664 = call ptr @dit_ptr(i32 %t1662)
  store i32 %t1663, ptr %t1664, !tbaa !2
  store i32 %t1655, ptr %s7
  %t1665 = add i32 0, 0
  %t1666 = load i32, ptr %s0
  %t1667 = add i32 0, 0
  %t1668 = call i32 @dit_f4(i32 %t1666, i32 %t1667, i32 0, i32 0)
  store i32 %t1668, ptr %s4
  %t1669 = add i32 0, 0
  br label %Lwc_1670
Lwc_1670:
  %t1671 = load i32, ptr %s4
  %t1672 = add i32 0, 34
  %t1673 = icmp ne i32 %t1671, %t1672
  %t1674 = zext i1 %t1673 to i32
  %t1675 = icmp ne i32 %t1674, 0
  br i1 %t1675, label %Lwb_1670, label %Lwe_1670
Lwb_1670:
  %t1676 = load i32, ptr %s4
  %t1677 = add i32 0, 92
  %t1678 = icmp eq i32 %t1676, %t1677
  %t1679 = zext i1 %t1678 to i32
  %t1680 = icmp ne i32 %t1679, 0
  br i1 %t1680, label %Lthen_1680, label %Lelse_1680
Lthen_1680:
  %t1681 = load i32, ptr %s0
  %t1682 = add i32 0, 0
  %t1683 = call i32 @dit_f4(i32 %t1681, i32 %t1682, i32 0, i32 0)
  store i32 %t1683, ptr %s6
  %t1684 = add i32 0, 0
  %t1685 = load i32, ptr %s6
  %t1686 = add i32 0, 110
  %t1687 = icmp eq i32 %t1685, %t1686
  %t1688 = zext i1 %t1687 to i32
  %t1689 = icmp ne i32 %t1688, 0
  br i1 %t1689, label %Lthen_1689, label %Lelse_1689
Lthen_1689:
  %t1690 = add i32 0, 10
  store i32 %t1690, ptr %s4
  %t1691 = add i32 0, 0
  br label %Lend_1689
Lelse_1689:
  %t1692 = load i32, ptr %s6
  %t1693 = add i32 0, 114
  %t1694 = icmp eq i32 %t1692, %t1693
  %t1695 = zext i1 %t1694 to i32
  %t1696 = icmp ne i32 %t1695, 0
  br i1 %t1696, label %Lthen_1696, label %Lelse_1696
Lthen_1696:
  %t1697 = add i32 0, 13
  store i32 %t1697, ptr %s4
  %t1698 = add i32 0, 0
  br label %Lend_1696
Lelse_1696:
  %t1699 = load i32, ptr %s6
  %t1700 = add i32 0, 116
  %t1701 = icmp eq i32 %t1699, %t1700
  %t1702 = zext i1 %t1701 to i32
  %t1703 = icmp ne i32 %t1702, 0
  br i1 %t1703, label %Lthen_1703, label %Lelse_1703
Lthen_1703:
  %t1704 = add i32 0, 9
  store i32 %t1704, ptr %s4
  %t1705 = add i32 0, 0
  br label %Lend_1703
Lelse_1703:
  %t1706 = load i32, ptr %s6
  store i32 %t1706, ptr %s4
  %t1707 = add i32 0, 0
  br label %Lend_1703
Lend_1703:
  %t1708 = phi i32 [ %t1705, %Lthen_1703 ], [ %t1707, %Lelse_1703 ]
  br label %Lend_1696
Lend_1696:
  %t1709 = phi i32 [ %t1698, %Lthen_1696 ], [ %t1708, %Lend_1703 ]
  br label %Lend_1689
Lend_1689:
  %t1710 = phi i32 [ %t1691, %Lthen_1689 ], [ %t1709, %Lend_1696 ]
  br label %Lend_1680
Lelse_1680:
  %t1711 = add i32 0, 0
  br label %Lend_1680
Lend_1680:
  %t1712 = phi i32 [ %t1710, %Lend_1689 ], [ %t1711, %Lelse_1680 ]
  %t1713 = load i32, ptr %s7
  %t1714 = load i32, ptr %s4
  call void @dit_dpush(i32 %t1713, i32 %t1714)
  %t1715 = add i32 0, 0
  %t1716 = load i32, ptr %s0
  %t1717 = add i32 0, 0
  %t1718 = call i32 @dit_f4(i32 %t1716, i32 %t1717, i32 0, i32 0)
  store i32 %t1718, ptr %s4
  %t1719 = add i32 0, 0
  br label %Lwc_1670
Lwe_1670:
  %t1720 = add i32 0, 0
  %t1721 = load i32, ptr %s0
  %t1722 = add i32 0, 0
  %t1723 = call i32 @dit_f3(i32 %t1721, i32 %t1722, i32 0, i32 0)
  store i32 %t1723, ptr %s6
  %t1724 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t1725 = add i32 0, 0
  %t1726 = load i32, ptr %s0
  %t1727 = load i32, ptr %s6
  %t1728 = call i32 @dit_f5(i32 %t1726, i32 %t1727, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 91)
  %t1729 = add i32 0, 0
  %t1730 = load i32, ptr %s0
  %t1731 = load i32, ptr %s7
  %t1732 = add i32 %t1731, 1
  %t1733 = call ptr @dit_ptr(i32 %t1732)
  %t1734 = load i32, ptr %t1733, !tbaa !2
  %t1735 = call i32 @dit_f2(i32 %t1730, i32 %t1734, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 120)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 56)
  call i32 @putchar(i32 93)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 91)
  %t1736 = add i32 0, 0
  %t1737 = load i32, ptr %s0
  %t1738 = load i32, ptr %s7
  %t1739 = add i32 %t1738, 1
  %t1740 = call ptr @dit_ptr(i32 %t1739)
  %t1741 = load i32, ptr %t1740, !tbaa !2
  %t1742 = call i32 @dit_f2(i32 %t1737, i32 %t1741, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 120)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 56)
  call i32 @putchar(i32 93)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 34)
  %t1743 = add i32 0, 0
  %t1744 = add i32 0, 0
  store i32 %t1744, ptr %s4
  %t1745 = add i32 0, 0
  br label %Lwc_1746
Lwc_1746:
  %t1747 = load i32, ptr %s4
  %t1748 = load i32, ptr %s7
  %t1749 = add i32 %t1748, 1
  %t1750 = call ptr @dit_ptr(i32 %t1749)
  %t1751 = load i32, ptr %t1750, !tbaa !2
  %t1752 = icmp slt i32 %t1747, %t1751
  %t1753 = zext i1 %t1752 to i32
  %t1754 = icmp ne i32 %t1753, 0
  br i1 %t1754, label %Lwb_1746, label %Lwe_1746
Lwb_1746:
  %t1755 = load i32, ptr %s7
  %t1756 = load i32, ptr %s4
  %t1757 = add i32 %t1755, 2
  %t1758 = call ptr @dit_ptr(i32 %t1757)
  %t1759 = load i32, ptr %t1758, !tbaa !2
  %t1760 = add i32 %t1759, %t1756
  %t1761 = call ptr @dit_ptr(i32 %t1760)
  %t1762 = load i32, ptr %t1761, !tbaa !2
  store i32 %t1762, ptr %s2
  %t1763 = add i32 0, 0
  call i32 @putchar(i32 92)
  %t1764 = add i32 0, 0
  %t1765 = load i32, ptr %s2
  %t1766 = add i32 0, 16
  %t1767 = sdiv i32 %t1765, %t1766
  store i32 %t1767, ptr %s3
  %t1768 = add i32 0, 0
  %t1769 = load i32, ptr %s3
  %t1770 = add i32 0, 10
  %t1771 = icmp slt i32 %t1769, %t1770
  %t1772 = zext i1 %t1771 to i32
  %t1773 = icmp ne i32 %t1772, 0
  br i1 %t1773, label %Lthen_1773, label %Lelse_1773
Lthen_1773:
  %t1774 = load i32, ptr %s3
  %t1775 = add i32 0, 48
  %t1776 = add i32 %t1774, %t1775
  call i32 @putchar(i32 %t1776)
  %t1777 = add i32 0, 0
  br label %Lend_1773
Lelse_1773:
  %t1778 = load i32, ptr %s3
  %t1779 = add i32 0, 55
  %t1780 = add i32 %t1778, %t1779
  call i32 @putchar(i32 %t1780)
  %t1781 = add i32 0, 0
  br label %Lend_1773
Lend_1773:
  %t1782 = phi i32 [ %t1777, %Lthen_1773 ], [ %t1781, %Lelse_1773 ]
  %t1783 = load i32, ptr %s2
  %t1784 = load i32, ptr %s3
  %t1785 = add i32 0, 16
  %t1786 = mul i32 %t1784, %t1785
  %t1787 = sub i32 %t1783, %t1786
  store i32 %t1787, ptr %s3
  %t1788 = add i32 0, 0
  %t1789 = load i32, ptr %s3
  %t1790 = add i32 0, 10
  %t1791 = icmp slt i32 %t1789, %t1790
  %t1792 = zext i1 %t1791 to i32
  %t1793 = icmp ne i32 %t1792, 0
  br i1 %t1793, label %Lthen_1793, label %Lelse_1793
Lthen_1793:
  %t1794 = load i32, ptr %s3
  %t1795 = add i32 0, 48
  %t1796 = add i32 %t1794, %t1795
  call i32 @putchar(i32 %t1796)
  %t1797 = add i32 0, 0
  br label %Lend_1793
Lelse_1793:
  %t1798 = load i32, ptr %s3
  %t1799 = add i32 0, 55
  %t1800 = add i32 %t1798, %t1799
  call i32 @putchar(i32 %t1800)
  %t1801 = add i32 0, 0
  br label %Lend_1793
Lend_1793:
  %t1802 = phi i32 [ %t1797, %Lthen_1793 ], [ %t1801, %Lelse_1793 ]
  %t1803 = load i32, ptr %s4
  %t1804 = add i32 0, 1
  %t1805 = add i32 %t1803, %t1804
  store i32 %t1805, ptr %s4
  %t1806 = add i32 0, 0
  br label %Lwc_1746
Lwe_1746:
  %t1807 = add i32 0, 0
  call i32 @putchar(i32 34)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  %t1808 = add i32 0, 0
  %t1809 = load i32, ptr %s0
  %t1810 = load i32, ptr %s6
  %t1811 = call i32 @dit_f5(i32 %t1809, i32 %t1810, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t1812 = add i32 0, 0
  %t1813 = load i32, ptr %s0
  %t1814 = add i32 0, 0
  %t1815 = call i32 @dit_f3(i32 %t1813, i32 %t1814, i32 0, i32 0)
  store i32 %t1815, ptr %s3
  %t1816 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t1817 = add i32 0, 0
  %t1818 = load i32, ptr %s0
  %t1819 = load i32, ptr %s3
  %t1820 = call i32 @dit_f5(i32 %t1818, i32 %t1819, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 113)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t1821 = add i32 0, 0
  %t1822 = load i32, ptr %s0
  %t1823 = load i32, ptr %s5
  %t1824 = call i32 @dit_f5(i32 %t1822, i32 %t1823, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  %t1825 = add i32 0, 0
  %t1826 = load i32, ptr %s0
  %t1827 = load i32, ptr %s6
  %t1828 = call i32 @dit_f5(i32 %t1826, i32 %t1827, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t1829 = add i32 0, 0
  %t1830 = load i32, ptr %s0
  %t1831 = load i32, ptr %s7
  %t1832 = add i32 %t1831, 1
  %t1833 = call ptr @dit_ptr(i32 %t1832)
  %t1834 = load i32, ptr %t1833, !tbaa !2
  %t1835 = call i32 @dit_f2(i32 %t1830, i32 %t1834, i32 0, i32 0)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t1836 = add i32 0, 0
  %t1837 = load i32, ptr %s3
  br label %Lend_1573
Lelse_1573:
  %t1838 = load i32, ptr %s2
  %t1839 = add i32 0, 73
  %t1840 = icmp eq i32 %t1838, %t1839
  %t1841 = zext i1 %t1840 to i32
  %t1842 = icmp ne i32 %t1841, 0
  br i1 %t1842, label %Lthen_1842, label %Lelse_1842
Lthen_1842:
  %t1843 = load i32, ptr %s0
  %t1844 = add i32 %t1843, 7
  %t1845 = call ptr @dit_ptr(i32 %t1844)
  %t1846 = load i32, ptr %t1845, !tbaa !2
  %t1847 = load i32, ptr %s0
  %t1848 = add i32 %t1847, 7
  %t1849 = call ptr @dit_ptr(i32 %t1848)
  %t1850 = load i32, ptr %t1849, !tbaa !2
  %t1851 = add i32 0, 2
  %t1852 = sdiv i32 %t1850, %t1851
  %t1853 = add i32 0, 2
  %t1854 = mul i32 %t1852, %t1853
  %t1855 = sub i32 %t1846, %t1854
  %t1856 = add i32 0, 0
  %t1857 = icmp eq i32 %t1855, %t1856
  %t1858 = zext i1 %t1857 to i32
  %t1859 = icmp ne i32 %t1858, 0
  br i1 %t1859, label %Lthen_1859, label %Lelse_1859
Lthen_1859:
  call i32 @putchar(i32 69)
  call i32 @putchar(i32 82)
  call i32 @putchar(i32 82)
  call i32 @putchar(i32 79)
  call i32 @putchar(i32 82)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 113)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 10)
  %t1860 = add i32 0, 0
  %t1861 = add i32 0, -1
  %t1862 = call i32 @dit_alloc(i32 %t1861)
  %t1863 = add i32 0, 0
  br label %Lend_1859
Lelse_1859:
  %t1864 = add i32 0, 0
  br label %Lend_1859
Lend_1859:
  %t1865 = phi i32 [ %t1863, %Lthen_1859 ], [ %t1864, %Lelse_1859 ]
  %t1866 = load i32, ptr %s0
  %t1867 = add i32 0, 0
  %t1868 = call i32 @dit_f3(i32 %t1866, i32 %t1867, i32 0, i32 0)
  store i32 %t1868, ptr %s4
  %t1869 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 76)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 95)
  %t1870 = add i32 0, 0
  %t1871 = load i32, ptr %s0
  %t1872 = load i32, ptr %s4
  %t1873 = call i32 @dit_f2(i32 %t1871, i32 %t1872, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t1874 = add i32 0, 0
  call i32 @putchar(i32 76)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 95)
  %t1875 = add i32 0, 0
  %t1876 = load i32, ptr %s0
  %t1877 = load i32, ptr %s4
  %t1878 = call i32 @dit_f2(i32 %t1876, i32 %t1877, i32 0, i32 0)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  %t1879 = add i32 0, 0
  %t1880 = load i32, ptr %s0
  %t1881 = add i32 0, 0
  %t1882 = call i32 @dit_f3(i32 %t1880, i32 %t1881, i32 0, i32 0)
  store i32 %t1882, ptr %s5
  %t1883 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t1884 = add i32 0, 0
  %t1885 = load i32, ptr %s0
  %t1886 = load i32, ptr %s5
  %t1887 = call i32 @dit_f5(i32 %t1885, i32 %t1886, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t1888 = add i32 0, 0
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t1889 = add i32 0, 0
  %t1890 = load i32, ptr %s0
  %t1891 = add i32 0, 0
  %t1892 = call i32 @dit_f3(i32 %t1890, i32 %t1891, i32 0, i32 0)
  store i32 %t1892, ptr %s6
  %t1893 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t1894 = add i32 0, 0
  %t1895 = load i32, ptr %s0
  %t1896 = load i32, ptr %s6
  %t1897 = call i32 @dit_f5(i32 %t1895, i32 %t1896, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t1898 = add i32 0, 0
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 113)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t1899 = add i32 0, 0
  %t1900 = load i32, ptr %s0
  %t1901 = load i32, ptr %s5
  %t1902 = call i32 @dit_f5(i32 %t1900, i32 %t1901, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 45)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 10)
  %t1903 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  %t1904 = add i32 0, 0
  %t1905 = load i32, ptr %s0
  %t1906 = load i32, ptr %s6
  %t1907 = call i32 @dit_f5(i32 %t1905, i32 %t1906, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 76)
  call i32 @putchar(i32 119)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 95)
  %t1908 = add i32 0, 0
  %t1909 = load i32, ptr %s0
  %t1910 = load i32, ptr %s4
  %t1911 = call i32 @dit_f2(i32 %t1909, i32 %t1910, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 76)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 95)
  %t1912 = add i32 0, 0
  %t1913 = load i32, ptr %s0
  %t1914 = load i32, ptr %s4
  %t1915 = call i32 @dit_f2(i32 %t1913, i32 %t1914, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t1916 = add i32 0, 0
  call i32 @putchar(i32 76)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 95)
  %t1917 = add i32 0, 0
  %t1918 = load i32, ptr %s0
  %t1919 = load i32, ptr %s4
  %t1920 = call i32 @dit_f2(i32 %t1918, i32 %t1919, i32 0, i32 0)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  %t1921 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t1922 = add i32 0, 0
  %t1923 = load i32, ptr %s0
  %t1924 = load i32, ptr %s5
  %t1925 = call i32 @dit_f5(i32 %t1923, i32 %t1924, i32 0, i32 0)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t1926 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 76)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 95)
  %t1927 = add i32 0, 0
  %t1928 = load i32, ptr %s0
  %t1929 = load i32, ptr %s4
  %t1930 = call i32 @dit_f2(i32 %t1928, i32 %t1929, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t1931 = add i32 0, 0
  call i32 @putchar(i32 76)
  call i32 @putchar(i32 119)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 95)
  %t1932 = add i32 0, 0
  %t1933 = load i32, ptr %s0
  %t1934 = load i32, ptr %s4
  %t1935 = call i32 @dit_f2(i32 %t1933, i32 %t1934, i32 0, i32 0)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  %t1936 = add i32 0, 0
  %t1937 = load i32, ptr %s0
  %t1938 = add i32 0, 4
  %t1939 = add i32 %t1937, 4
  %t1940 = call ptr @dit_ptr(i32 %t1939)
  store i32 %t1938, ptr %t1940, !tbaa !2
  %t1941 = add i32 0, 0
  %t1942 = load i32, ptr %s0
  %t1943 = load i32, ptr %s4
  %t1944 = add i32 %t1942, 5
  %t1945 = call ptr @dit_ptr(i32 %t1944)
  store i32 %t1943, ptr %t1945, !tbaa !2
  %t1946 = add i32 0, 0
  %t1947 = load i32, ptr %s0
  %t1948 = add i32 0, 0
  %t1949 = call i32 @dit_f3(i32 %t1947, i32 %t1948, i32 0, i32 0)
  store i32 %t1949, ptr %s3
  %t1950 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t1951 = add i32 0, 0
  %t1952 = load i32, ptr %s0
  %t1953 = load i32, ptr %s3
  %t1954 = call i32 @dit_f5(i32 %t1952, i32 %t1953, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t1955 = add i32 0, 0
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 10)
  %t1956 = add i32 0, 0
  %t1957 = load i32, ptr %s3
  br label %Lend_1842
Lelse_1842:
  %t1958 = load i32, ptr %s2
  %t1959 = add i32 0, 82
  %t1960 = icmp eq i32 %t1958, %t1959
  %t1961 = zext i1 %t1960 to i32
  %t1962 = icmp ne i32 %t1961, 0
  br i1 %t1962, label %Lthen_1962, label %Lelse_1962
Lthen_1962:
  %t1963 = load i32, ptr %s0
  %t1964 = add i32 %t1963, 7
  %t1965 = call ptr @dit_ptr(i32 %t1964)
  %t1966 = load i32, ptr %t1965, !tbaa !2
  %t1967 = add i32 0, 2
  %t1968 = sdiv i32 %t1966, %t1967
  %t1969 = load i32, ptr %s0
  %t1970 = add i32 %t1969, 7
  %t1971 = call ptr @dit_ptr(i32 %t1970)
  %t1972 = load i32, ptr %t1971, !tbaa !2
  %t1973 = add i32 0, 2
  %t1974 = sdiv i32 %t1972, %t1973
  %t1975 = add i32 0, 2
  %t1976 = sdiv i32 %t1974, %t1975
  %t1977 = add i32 0, 2
  %t1978 = mul i32 %t1976, %t1977
  %t1979 = sub i32 %t1968, %t1978
  %t1980 = add i32 0, 0
  %t1981 = icmp eq i32 %t1979, %t1980
  %t1982 = zext i1 %t1981 to i32
  %t1983 = icmp ne i32 %t1982, 0
  br i1 %t1983, label %Lthen_1983, label %Lelse_1983
Lthen_1983:
  call i32 @putchar(i32 69)
  call i32 @putchar(i32 82)
  call i32 @putchar(i32 82)
  call i32 @putchar(i32 79)
  call i32 @putchar(i32 82)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 113)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 10)
  %t1984 = add i32 0, 0
  %t1985 = add i32 0, -1
  %t1986 = call i32 @dit_alloc(i32 %t1985)
  %t1987 = add i32 0, 0
  br label %Lend_1983
Lelse_1983:
  %t1988 = add i32 0, 0
  br label %Lend_1983
Lend_1983:
  %t1989 = phi i32 [ %t1987, %Lthen_1983 ], [ %t1988, %Lelse_1983 ]
  %t1990 = load i32, ptr %s0
  %t1991 = add i32 0, 0
  %t1992 = call i32 @dit_f3(i32 %t1990, i32 %t1991, i32 0, i32 0)
  store i32 %t1992, ptr %s6
  %t1993 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t1994 = add i32 0, 0
  %t1995 = load i32, ptr %s0
  %t1996 = load i32, ptr %s6
  %t1997 = call i32 @dit_f5(i32 %t1995, i32 %t1996, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t1998 = add i32 0, 0
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 91)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 53)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 120)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 56)
  call i32 @putchar(i32 93)
  call i32 @putchar(i32 10)
  %t1999 = add i32 0, 0
  %t2000 = add i32 0, 0
  store i32 %t2000, ptr %s7
  %t2001 = add i32 0, 0
  %t2002 = load i32, ptr %s0
  %t2003 = add i32 0, 0
  %t2004 = call i32 @dit_f4(i32 %t2002, i32 %t2003, i32 0, i32 0)
  store i32 %t2004, ptr %s4
  %t2005 = add i32 0, 0
  %t2006 = load i32, ptr %s0
  %t2007 = add i32 0, 0
  %t2008 = call i32 @dit_f4(i32 %t2006, i32 %t2007, i32 0, i32 0)
  store i32 %t2008, ptr %s4
  %t2009 = add i32 0, 0
  br label %Lwc_2010
Lwc_2010:
  %t2011 = load i32, ptr %s4
  %t2012 = add i32 0, 34
  %t2013 = icmp ne i32 %t2011, %t2012
  %t2014 = zext i1 %t2013 to i32
  %t2015 = icmp ne i32 %t2014, 0
  br i1 %t2015, label %Lwb_2010, label %Lwe_2010
Lwb_2010:
  %t2016 = load i32, ptr %s4
  %t2017 = add i32 0, 92
  %t2018 = icmp eq i32 %t2016, %t2017
  %t2019 = zext i1 %t2018 to i32
  %t2020 = icmp ne i32 %t2019, 0
  br i1 %t2020, label %Lthen_2020, label %Lelse_2020
Lthen_2020:
  %t2021 = load i32, ptr %s0
  %t2022 = add i32 0, 0
  %t2023 = call i32 @dit_f4(i32 %t2021, i32 %t2022, i32 0, i32 0)
  store i32 %t2023, ptr %s5
  %t2024 = add i32 0, 0
  %t2025 = load i32, ptr %s5
  %t2026 = add i32 0, 110
  %t2027 = icmp eq i32 %t2025, %t2026
  %t2028 = zext i1 %t2027 to i32
  %t2029 = icmp ne i32 %t2028, 0
  br i1 %t2029, label %Lthen_2029, label %Lelse_2029
Lthen_2029:
  %t2030 = add i32 0, 10
  store i32 %t2030, ptr %s4
  %t2031 = add i32 0, 0
  br label %Lend_2029
Lelse_2029:
  %t2032 = load i32, ptr %s5
  %t2033 = add i32 0, 116
  %t2034 = icmp eq i32 %t2032, %t2033
  %t2035 = zext i1 %t2034 to i32
  %t2036 = icmp ne i32 %t2035, 0
  br i1 %t2036, label %Lthen_2036, label %Lelse_2036
Lthen_2036:
  %t2037 = add i32 0, 9
  store i32 %t2037, ptr %s4
  %t2038 = add i32 0, 0
  br label %Lend_2036
Lelse_2036:
  %t2039 = load i32, ptr %s5
  store i32 %t2039, ptr %s4
  %t2040 = add i32 0, 0
  br label %Lend_2036
Lend_2036:
  %t2041 = phi i32 [ %t2038, %Lthen_2036 ], [ %t2040, %Lelse_2036 ]
  br label %Lend_2029
Lend_2029:
  %t2042 = phi i32 [ %t2031, %Lthen_2029 ], [ %t2041, %Lend_2036 ]
  br label %Lend_2020
Lelse_2020:
  %t2043 = load i32, ptr %s4
  store i32 %t2043, ptr %s4
  %t2044 = add i32 0, 0
  br label %Lend_2020
Lend_2020:
  %t2045 = phi i32 [ %t2042, %Lend_2029 ], [ %t2044, %Lelse_2020 ]
  %t2046 = load i32, ptr %s7
  %t2047 = add i32 0, 255
  %t2048 = icmp slt i32 %t2046, %t2047
  %t2049 = zext i1 %t2048 to i32
  %t2050 = icmp ne i32 %t2049, 0
  br i1 %t2050, label %Lthen_2050, label %Lelse_2050
Lthen_2050:
  %t2051 = load i32, ptr %s0
  %t2052 = add i32 0, 0
  %t2053 = call i32 @dit_f3(i32 %t2051, i32 %t2052, i32 0, i32 0)
  store i32 %t2053, ptr %s5
  %t2054 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t2055 = add i32 0, 0
  %t2056 = load i32, ptr %s0
  %t2057 = load i32, ptr %s5
  %t2058 = call i32 @dit_f5(i32 %t2056, i32 %t2057, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t2059 = add i32 0, 0
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 91)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 53)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 120)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 56)
  call i32 @putchar(i32 93)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  %t2060 = add i32 0, 0
  %t2061 = load i32, ptr %s0
  %t2062 = load i32, ptr %s6
  %t2063 = call i32 @dit_f5(i32 %t2061, i32 %t2062, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t2064 = add i32 0, 0
  %t2065 = load i32, ptr %s0
  %t2066 = load i32, ptr %s7
  %t2067 = call i32 @dit_f2(i32 %t2065, i32 %t2066, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t2068 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 56)
  call i32 @putchar(i32 32)
  %t2069 = add i32 0, 0
  %t2070 = load i32, ptr %s0
  %t2071 = load i32, ptr %s4
  %t2072 = call i32 @dit_f2(i32 %t2070, i32 %t2071, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  %t2073 = add i32 0, 0
  %t2074 = load i32, ptr %s0
  %t2075 = load i32, ptr %s5
  %t2076 = call i32 @dit_f5(i32 %t2074, i32 %t2075, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t2077 = add i32 0, 0
  %t2078 = load i32, ptr %s7
  %t2079 = add i32 0, 1
  %t2080 = add i32 %t2078, %t2079
  store i32 %t2080, ptr %s7
  %t2081 = add i32 0, 0
  %t2082 = add i32 0, 0
  br label %Lend_2050
Lelse_2050:
  %t2083 = add i32 0, 0
  br label %Lend_2050
Lend_2050:
  %t2084 = phi i32 [ %t2082, %Lthen_2050 ], [ %t2083, %Lelse_2050 ]
  %t2085 = load i32, ptr %s0
  %t2086 = add i32 0, 0
  %t2087 = call i32 @dit_f4(i32 %t2085, i32 %t2086, i32 0, i32 0)
  store i32 %t2087, ptr %s4
  %t2088 = add i32 0, 0
  br label %Lwc_2010
Lwe_2010:
  %t2089 = add i32 0, 0
  %t2090 = load i32, ptr %s0
  %t2091 = add i32 0, 0
  %t2092 = call i32 @dit_f3(i32 %t2090, i32 %t2091, i32 0, i32 0)
  store i32 %t2092, ptr %s5
  %t2093 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t2094 = add i32 0, 0
  %t2095 = load i32, ptr %s0
  %t2096 = load i32, ptr %s5
  %t2097 = call i32 @dit_f5(i32 %t2095, i32 %t2096, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t2098 = add i32 0, 0
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 91)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 53)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 120)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 56)
  call i32 @putchar(i32 93)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  %t2099 = add i32 0, 0
  %t2100 = load i32, ptr %s0
  %t2101 = load i32, ptr %s6
  %t2102 = call i32 @dit_f5(i32 %t2100, i32 %t2101, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t2103 = add i32 0, 0
  %t2104 = load i32, ptr %s0
  %t2105 = load i32, ptr %s7
  %t2106 = call i32 @dit_f2(i32 %t2104, i32 %t2105, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t2107 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 56)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  %t2108 = add i32 0, 0
  %t2109 = load i32, ptr %s0
  %t2110 = load i32, ptr %s5
  %t2111 = call i32 @dit_f5(i32 %t2109, i32 %t2110, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t2112 = add i32 0, 0
  %t2113 = load i32, ptr %s0
  %t2114 = add i32 0, 0
  %t2115 = call i32 @dit_f3(i32 %t2113, i32 %t2114, i32 0, i32 0)
  store i32 %t2115, ptr %s4
  %t2116 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t2117 = add i32 0, 0
  %t2118 = load i32, ptr %s0
  %t2119 = load i32, ptr %s4
  %t2120 = call i32 @dit_f5(i32 %t2118, i32 %t2119, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t2121 = add i32 0, 0
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  %t2122 = add i32 0, 0
  %t2123 = load i32, ptr %s0
  %t2124 = load i32, ptr %s6
  %t2125 = call i32 @dit_f5(i32 %t2123, i32 %t2124, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t2126 = add i32 0, 0
  %t2127 = load i32, ptr %s0
  %t2128 = add i32 0, 0
  %t2129 = call i32 @dit_f3(i32 %t2127, i32 %t2128, i32 0, i32 0)
  store i32 %t2129, ptr %s5
  %t2130 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t2131 = add i32 0, 0
  %t2132 = load i32, ptr %s0
  %t2133 = load i32, ptr %s5
  %t2134 = call i32 @dit_f5(i32 %t2132, i32 %t2133, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t2135 = add i32 0, 0
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 113)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  %t2136 = add i32 0, 0
  %t2137 = load i32, ptr %s0
  %t2138 = load i32, ptr %s4
  %t2139 = call i32 @dit_f5(i32 %t2137, i32 %t2138, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 10)
  %t2140 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  %t2141 = add i32 0, 0
  %t2142 = load i32, ptr %s0
  %t2143 = load i32, ptr %s5
  %t2144 = call i32 @dit_f5(i32 %t2142, i32 %t2143, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 76)
  call i32 @putchar(i32 119)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 95)
  %t2145 = add i32 0, 0
  %t2146 = load i32, ptr %s0
  %t2147 = load i32, ptr %s5
  %t2148 = call i32 @dit_f2(i32 %t2146, i32 %t2147, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 76)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 95)
  %t2149 = add i32 0, 0
  %t2150 = load i32, ptr %s0
  %t2151 = load i32, ptr %s5
  %t2152 = call i32 @dit_f2(i32 %t2150, i32 %t2151, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t2153 = add i32 0, 0
  call i32 @putchar(i32 76)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 95)
  %t2154 = add i32 0, 0
  %t2155 = load i32, ptr %s0
  %t2156 = load i32, ptr %s5
  %t2157 = call i32 @dit_f2(i32 %t2155, i32 %t2156, i32 0, i32 0)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  %t2158 = add i32 0, 0
  %t2159 = load i32, ptr %s0
  %t2160 = add i32 0, 0
  %t2161 = call i32 @dit_f3(i32 %t2159, i32 %t2160, i32 0, i32 0)
  store i32 %t2161, ptr %s6
  %t2162 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t2163 = add i32 0, 0
  %t2164 = load i32, ptr %s0
  %t2165 = load i32, ptr %s6
  %t2166 = call i32 @dit_f5(i32 %t2164, i32 %t2165, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t2167 = add i32 0, 0
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  %t2168 = add i32 0, 0
  %t2169 = load i32, ptr %s0
  %t2170 = load i32, ptr %s4
  %t2171 = call i32 @dit_f5(i32 %t2169, i32 %t2170, i32 0, i32 0)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t2172 = add i32 0, 0
  %t2173 = load i32, ptr %s0
  %t2174 = add i32 0, 0
  %t2175 = call i32 @dit_f3(i32 %t2173, i32 %t2174, i32 0, i32 0)
  store i32 %t2175, ptr %s7
  %t2176 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t2177 = add i32 0, 0
  %t2178 = load i32, ptr %s0
  %t2179 = load i32, ptr %s7
  %t2180 = call i32 @dit_f5(i32 %t2178, i32 %t2179, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t2181 = add i32 0, 0
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 113)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t2182 = add i32 0, 0
  %t2183 = load i32, ptr %s0
  %t2184 = load i32, ptr %s6
  %t2185 = call i32 @dit_f5(i32 %t2183, i32 %t2184, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 45)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 10)
  %t2186 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  %t2187 = add i32 0, 0
  %t2188 = load i32, ptr %s0
  %t2189 = load i32, ptr %s7
  %t2190 = call i32 @dit_f5(i32 %t2188, i32 %t2189, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 76)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 95)
  %t2191 = add i32 0, 0
  %t2192 = load i32, ptr %s0
  %t2193 = load i32, ptr %s5
  %t2194 = call i32 @dit_f2(i32 %t2192, i32 %t2193, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 76)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 95)
  %t2195 = add i32 0, 0
  %t2196 = load i32, ptr %s0
  %t2197 = load i32, ptr %s5
  %t2198 = call i32 @dit_f2(i32 %t2196, i32 %t2197, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t2199 = add i32 0, 0
  call i32 @putchar(i32 76)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 95)
  %t2200 = add i32 0, 0
  %t2201 = load i32, ptr %s0
  %t2202 = load i32, ptr %s5
  %t2203 = call i32 @dit_f2(i32 %t2201, i32 %t2202, i32 0, i32 0)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  %t2204 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t2205 = add i32 0, 0
  %t2206 = load i32, ptr %s0
  %t2207 = load i32, ptr %s6
  %t2208 = call i32 @dit_f5(i32 %t2206, i32 %t2207, i32 0, i32 0)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t2209 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 76)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 95)
  %t2210 = add i32 0, 0
  %t2211 = load i32, ptr %s0
  %t2212 = load i32, ptr %s5
  %t2213 = call i32 @dit_f2(i32 %t2211, i32 %t2212, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t2214 = add i32 0, 0
  call i32 @putchar(i32 76)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 95)
  %t2215 = add i32 0, 0
  %t2216 = load i32, ptr %s0
  %t2217 = load i32, ptr %s5
  %t2218 = call i32 @dit_f2(i32 %t2216, i32 %t2217, i32 0, i32 0)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  %t2219 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  %t2220 = add i32 0, 0
  %t2221 = load i32, ptr %s0
  %t2222 = load i32, ptr %s4
  %t2223 = call i32 @dit_f5(i32 %t2221, i32 %t2222, i32 0, i32 0)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t2224 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 76)
  call i32 @putchar(i32 119)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 95)
  %t2225 = add i32 0, 0
  %t2226 = load i32, ptr %s0
  %t2227 = load i32, ptr %s5
  %t2228 = call i32 @dit_f2(i32 %t2226, i32 %t2227, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t2229 = add i32 0, 0
  call i32 @putchar(i32 76)
  call i32 @putchar(i32 119)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 95)
  %t2230 = add i32 0, 0
  %t2231 = load i32, ptr %s0
  %t2232 = load i32, ptr %s5
  %t2233 = call i32 @dit_f2(i32 %t2231, i32 %t2232, i32 0, i32 0)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  %t2234 = add i32 0, 0
  %t2235 = load i32, ptr %s0
  %t2236 = add i32 0, 4
  %t2237 = add i32 %t2235, 4
  %t2238 = call ptr @dit_ptr(i32 %t2237)
  store i32 %t2236, ptr %t2238, !tbaa !2
  %t2239 = add i32 0, 0
  %t2240 = load i32, ptr %s0
  %t2241 = load i32, ptr %s5
  %t2242 = add i32 %t2240, 5
  %t2243 = call ptr @dit_ptr(i32 %t2242)
  store i32 %t2241, ptr %t2243, !tbaa !2
  %t2244 = add i32 0, 0
  %t2245 = load i32, ptr %s0
  %t2246 = add i32 0, 0
  %t2247 = call i32 @dit_f3(i32 %t2245, i32 %t2246, i32 0, i32 0)
  store i32 %t2247, ptr %s3
  %t2248 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t2249 = add i32 0, 0
  %t2250 = load i32, ptr %s0
  %t2251 = load i32, ptr %s3
  %t2252 = call i32 @dit_f5(i32 %t2250, i32 %t2251, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t2253 = add i32 0, 0
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 10)
  %t2254 = add i32 0, 0
  %t2255 = load i32, ptr %s3
  br label %Lend_1962
Lelse_1962:
  %t2256 = load i32, ptr %s2
  %t2257 = add i32 0, 79
  %t2258 = icmp eq i32 %t2256, %t2257
  %t2259 = zext i1 %t2258 to i32
  %t2260 = icmp ne i32 %t2259, 0
  br i1 %t2260, label %Lthen_2260, label %Lelse_2260
Lthen_2260:
  %t2261 = load i32, ptr %s0
  %t2262 = add i32 %t2261, 7
  %t2263 = call ptr @dit_ptr(i32 %t2262)
  %t2264 = load i32, ptr %t2263, !tbaa !2
  %t2265 = add i32 0, 2
  %t2266 = sdiv i32 %t2264, %t2265
  %t2267 = load i32, ptr %s0
  %t2268 = add i32 %t2267, 7
  %t2269 = call ptr @dit_ptr(i32 %t2268)
  %t2270 = load i32, ptr %t2269, !tbaa !2
  %t2271 = add i32 0, 2
  %t2272 = sdiv i32 %t2270, %t2271
  %t2273 = add i32 0, 2
  %t2274 = sdiv i32 %t2272, %t2273
  %t2275 = add i32 0, 2
  %t2276 = mul i32 %t2274, %t2275
  %t2277 = sub i32 %t2266, %t2276
  %t2278 = add i32 0, 0
  %t2279 = icmp eq i32 %t2277, %t2278
  %t2280 = zext i1 %t2279 to i32
  %t2281 = icmp ne i32 %t2280, 0
  br i1 %t2281, label %Lthen_2281, label %Lelse_2281
Lthen_2281:
  call i32 @putchar(i32 69)
  call i32 @putchar(i32 82)
  call i32 @putchar(i32 82)
  call i32 @putchar(i32 79)
  call i32 @putchar(i32 82)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 113)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 10)
  %t2282 = add i32 0, 0
  %t2283 = add i32 0, -1
  %t2284 = call i32 @dit_alloc(i32 %t2283)
  %t2285 = add i32 0, 0
  br label %Lend_2281
Lelse_2281:
  %t2286 = add i32 0, 0
  br label %Lend_2281
Lend_2281:
  %t2287 = phi i32 [ %t2285, %Lthen_2281 ], [ %t2286, %Lelse_2281 ]
  %t2288 = load i32, ptr %s0
  %t2289 = add i32 0, 0
  %t2290 = call i32 @dit_f3(i32 %t2288, i32 %t2289, i32 0, i32 0)
  store i32 %t2290, ptr %s6
  %t2291 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t2292 = add i32 0, 0
  %t2293 = load i32, ptr %s0
  %t2294 = load i32, ptr %s6
  %t2295 = call i32 @dit_f5(i32 %t2293, i32 %t2294, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t2296 = add i32 0, 0
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 91)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 53)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 120)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 56)
  call i32 @putchar(i32 93)
  call i32 @putchar(i32 10)
  %t2297 = add i32 0, 0
  %t2298 = add i32 0, 0
  store i32 %t2298, ptr %s7
  %t2299 = add i32 0, 0
  %t2300 = load i32, ptr %s0
  %t2301 = add i32 0, 0
  %t2302 = call i32 @dit_f4(i32 %t2300, i32 %t2301, i32 0, i32 0)
  store i32 %t2302, ptr %s4
  %t2303 = add i32 0, 0
  %t2304 = load i32, ptr %s0
  %t2305 = add i32 0, 0
  %t2306 = call i32 @dit_f4(i32 %t2304, i32 %t2305, i32 0, i32 0)
  store i32 %t2306, ptr %s4
  %t2307 = add i32 0, 0
  br label %Lwc_2308
Lwc_2308:
  %t2309 = load i32, ptr %s4
  %t2310 = add i32 0, 34
  %t2311 = icmp ne i32 %t2309, %t2310
  %t2312 = zext i1 %t2311 to i32
  %t2313 = icmp ne i32 %t2312, 0
  br i1 %t2313, label %Lwb_2308, label %Lwe_2308
Lwb_2308:
  %t2314 = load i32, ptr %s4
  %t2315 = add i32 0, 92
  %t2316 = icmp eq i32 %t2314, %t2315
  %t2317 = zext i1 %t2316 to i32
  %t2318 = icmp ne i32 %t2317, 0
  br i1 %t2318, label %Lthen_2318, label %Lelse_2318
Lthen_2318:
  %t2319 = load i32, ptr %s0
  %t2320 = add i32 0, 0
  %t2321 = call i32 @dit_f4(i32 %t2319, i32 %t2320, i32 0, i32 0)
  store i32 %t2321, ptr %s5
  %t2322 = add i32 0, 0
  %t2323 = load i32, ptr %s5
  %t2324 = add i32 0, 110
  %t2325 = icmp eq i32 %t2323, %t2324
  %t2326 = zext i1 %t2325 to i32
  %t2327 = icmp ne i32 %t2326, 0
  br i1 %t2327, label %Lthen_2327, label %Lelse_2327
Lthen_2327:
  %t2328 = add i32 0, 10
  store i32 %t2328, ptr %s4
  %t2329 = add i32 0, 0
  br label %Lend_2327
Lelse_2327:
  %t2330 = load i32, ptr %s5
  %t2331 = add i32 0, 116
  %t2332 = icmp eq i32 %t2330, %t2331
  %t2333 = zext i1 %t2332 to i32
  %t2334 = icmp ne i32 %t2333, 0
  br i1 %t2334, label %Lthen_2334, label %Lelse_2334
Lthen_2334:
  %t2335 = add i32 0, 9
  store i32 %t2335, ptr %s4
  %t2336 = add i32 0, 0
  br label %Lend_2334
Lelse_2334:
  %t2337 = load i32, ptr %s5
  store i32 %t2337, ptr %s4
  %t2338 = add i32 0, 0
  br label %Lend_2334
Lend_2334:
  %t2339 = phi i32 [ %t2336, %Lthen_2334 ], [ %t2338, %Lelse_2334 ]
  br label %Lend_2327
Lend_2327:
  %t2340 = phi i32 [ %t2329, %Lthen_2327 ], [ %t2339, %Lend_2334 ]
  br label %Lend_2318
Lelse_2318:
  %t2341 = load i32, ptr %s4
  store i32 %t2341, ptr %s4
  %t2342 = add i32 0, 0
  br label %Lend_2318
Lend_2318:
  %t2343 = phi i32 [ %t2340, %Lend_2327 ], [ %t2342, %Lelse_2318 ]
  %t2344 = load i32, ptr %s7
  %t2345 = add i32 0, 255
  %t2346 = icmp slt i32 %t2344, %t2345
  %t2347 = zext i1 %t2346 to i32
  %t2348 = icmp ne i32 %t2347, 0
  br i1 %t2348, label %Lthen_2348, label %Lelse_2348
Lthen_2348:
  %t2349 = load i32, ptr %s0
  %t2350 = add i32 0, 0
  %t2351 = call i32 @dit_f3(i32 %t2349, i32 %t2350, i32 0, i32 0)
  store i32 %t2351, ptr %s5
  %t2352 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t2353 = add i32 0, 0
  %t2354 = load i32, ptr %s0
  %t2355 = load i32, ptr %s5
  %t2356 = call i32 @dit_f5(i32 %t2354, i32 %t2355, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t2357 = add i32 0, 0
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 91)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 53)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 120)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 56)
  call i32 @putchar(i32 93)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  %t2358 = add i32 0, 0
  %t2359 = load i32, ptr %s0
  %t2360 = load i32, ptr %s6
  %t2361 = call i32 @dit_f5(i32 %t2359, i32 %t2360, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t2362 = add i32 0, 0
  %t2363 = load i32, ptr %s0
  %t2364 = load i32, ptr %s7
  %t2365 = call i32 @dit_f2(i32 %t2363, i32 %t2364, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t2366 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 56)
  call i32 @putchar(i32 32)
  %t2367 = add i32 0, 0
  %t2368 = load i32, ptr %s0
  %t2369 = load i32, ptr %s4
  %t2370 = call i32 @dit_f2(i32 %t2368, i32 %t2369, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  %t2371 = add i32 0, 0
  %t2372 = load i32, ptr %s0
  %t2373 = load i32, ptr %s5
  %t2374 = call i32 @dit_f5(i32 %t2372, i32 %t2373, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t2375 = add i32 0, 0
  %t2376 = load i32, ptr %s7
  %t2377 = add i32 0, 1
  %t2378 = add i32 %t2376, %t2377
  store i32 %t2378, ptr %s7
  %t2379 = add i32 0, 0
  %t2380 = add i32 0, 0
  br label %Lend_2348
Lelse_2348:
  %t2381 = add i32 0, 0
  br label %Lend_2348
Lend_2348:
  %t2382 = phi i32 [ %t2380, %Lthen_2348 ], [ %t2381, %Lelse_2348 ]
  %t2383 = load i32, ptr %s0
  %t2384 = add i32 0, 0
  %t2385 = call i32 @dit_f4(i32 %t2383, i32 %t2384, i32 0, i32 0)
  store i32 %t2385, ptr %s4
  %t2386 = add i32 0, 0
  br label %Lwc_2308
Lwe_2308:
  %t2387 = add i32 0, 0
  %t2388 = load i32, ptr %s0
  %t2389 = add i32 0, 0
  %t2390 = call i32 @dit_f3(i32 %t2388, i32 %t2389, i32 0, i32 0)
  store i32 %t2390, ptr %s5
  %t2391 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t2392 = add i32 0, 0
  %t2393 = load i32, ptr %s0
  %t2394 = load i32, ptr %s5
  %t2395 = call i32 @dit_f5(i32 %t2393, i32 %t2394, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t2396 = add i32 0, 0
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 91)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 53)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 120)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 56)
  call i32 @putchar(i32 93)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  %t2397 = add i32 0, 0
  %t2398 = load i32, ptr %s0
  %t2399 = load i32, ptr %s6
  %t2400 = call i32 @dit_f5(i32 %t2398, i32 %t2399, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t2401 = add i32 0, 0
  %t2402 = load i32, ptr %s0
  %t2403 = load i32, ptr %s7
  %t2404 = call i32 @dit_f2(i32 %t2402, i32 %t2403, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t2405 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 56)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  %t2406 = add i32 0, 0
  %t2407 = load i32, ptr %s0
  %t2408 = load i32, ptr %s5
  %t2409 = call i32 @dit_f5(i32 %t2407, i32 %t2408, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t2410 = add i32 0, 0
  br label %Lwc_2411
Lwc_2411:
  %t2412 = load i32, ptr %s0
  %t2413 = add i32 %t2412, 1
  %t2414 = call ptr @dit_ptr(i32 %t2413)
  %t2415 = load i32, ptr %t2414, !tbaa !2
  %t2416 = load i32, ptr %s0
  %t2417 = add i32 %t2416, 2
  %t2418 = call ptr @dit_ptr(i32 %t2417)
  %t2419 = load i32, ptr %t2418, !tbaa !2
  %t2420 = icmp slt i32 %t2415, %t2419
  %t2421 = zext i1 %t2420 to i32
  %t2422 = icmp ne i32 %t2421, 0
  br i1 %t2422, label %Lthen_2422, label %Lelse_2422
Lthen_2422:
  %t2423 = load i32, ptr %s0
  %t2424 = call ptr @dit_ptr(i32 %t2423)
  %t2425 = load i32, ptr %t2424, !tbaa !2
  %t2426 = load i32, ptr %s0
  %t2427 = add i32 %t2426, 1
  %t2428 = call ptr @dit_ptr(i32 %t2427)
  %t2429 = load i32, ptr %t2428, !tbaa !2
  %t2430 = add i32 %t2425, 2
  %t2431 = call ptr @dit_ptr(i32 %t2430)
  %t2432 = load i32, ptr %t2431, !tbaa !2
  %t2433 = add i32 %t2432, %t2429
  %t2434 = call ptr @dit_ptr(i32 %t2433)
  %t2435 = load i32, ptr %t2434, !tbaa !2
  %t2436 = add i32 0, 32
  %t2437 = icmp eq i32 %t2435, %t2436
  %t2438 = zext i1 %t2437 to i32
  br label %Lend_2422
Lelse_2422:
  %t2439 = add i32 0, 0
  %t2440 = add i32 0, 1
  %t2441 = icmp eq i32 %t2439, %t2440
  %t2442 = zext i1 %t2441 to i32
  br label %Lend_2422
Lend_2422:
  %t2443 = phi i32 [ %t2438, %Lthen_2422 ], [ %t2442, %Lelse_2422 ]
  %t2444 = icmp ne i32 %t2443, 0
  br i1 %t2444, label %Lwb_2411, label %Lwe_2411
Lwb_2411:
  %t2445 = load i32, ptr %s0
  %t2446 = load i32, ptr %s0
  %t2447 = add i32 %t2446, 1
  %t2448 = call ptr @dit_ptr(i32 %t2447)
  %t2449 = load i32, ptr %t2448, !tbaa !2
  %t2450 = add i32 0, 1
  %t2451 = add i32 %t2449, %t2450
  %t2452 = add i32 %t2445, 1
  %t2453 = call ptr @dit_ptr(i32 %t2452)
  store i32 %t2451, ptr %t2453, !tbaa !2
  %t2454 = add i32 0, 0
  br label %Lwc_2411
Lwe_2411:
  %t2455 = add i32 0, 0
  %t2456 = load i32, ptr %s0
  %t2457 = add i32 0, 0
  %t2458 = call i32 @dit_f3(i32 %t2456, i32 %t2457, i32 0, i32 0)
  store i32 %t2458, ptr %s4
  %t2459 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t2460 = add i32 0, 0
  %t2461 = load i32, ptr %s0
  %t2462 = load i32, ptr %s4
  %t2463 = call i32 @dit_f5(i32 %t2461, i32 %t2462, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t2464 = add i32 0, 0
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  %t2465 = add i32 0, 0
  %t2466 = load i32, ptr %s0
  %t2467 = load i32, ptr %s6
  %t2468 = call i32 @dit_f5(i32 %t2466, i32 %t2467, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 119)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t2469 = add i32 0, 0
  %t2470 = load i32, ptr %s0
  %t2471 = add i32 0, 0
  %t2472 = call i32 @dit_f3(i32 %t2470, i32 %t2471, i32 0, i32 0)
  store i32 %t2472, ptr %s5
  %t2473 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 76)
  call i32 @putchar(i32 119)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 95)
  %t2474 = add i32 0, 0
  %t2475 = load i32, ptr %s0
  %t2476 = load i32, ptr %s5
  %t2477 = call i32 @dit_f2(i32 %t2475, i32 %t2476, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t2478 = add i32 0, 0
  call i32 @putchar(i32 76)
  call i32 @putchar(i32 119)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 95)
  %t2479 = add i32 0, 0
  %t2480 = load i32, ptr %s0
  %t2481 = load i32, ptr %s5
  %t2482 = call i32 @dit_f2(i32 %t2480, i32 %t2481, i32 0, i32 0)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  %t2483 = add i32 0, 0
  %t2484 = load i32, ptr %s0
  %t2485 = add i32 0, 0
  %t2486 = call i32 @dit_f3(i32 %t2484, i32 %t2485, i32 0, i32 0)
  store i32 %t2486, ptr %s6
  %t2487 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t2488 = add i32 0, 0
  %t2489 = load i32, ptr %s0
  %t2490 = load i32, ptr %s6
  %t2491 = call i32 @dit_f5(i32 %t2489, i32 %t2490, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t2492 = add i32 0, 0
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 113)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  %t2493 = add i32 0, 0
  %t2494 = load i32, ptr %s0
  %t2495 = load i32, ptr %s4
  %t2496 = call i32 @dit_f5(i32 %t2494, i32 %t2495, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 10)
  %t2497 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  %t2498 = add i32 0, 0
  %t2499 = load i32, ptr %s0
  %t2500 = load i32, ptr %s6
  %t2501 = call i32 @dit_f5(i32 %t2499, i32 %t2500, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 76)
  call i32 @putchar(i32 119)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 95)
  %t2502 = add i32 0, 0
  %t2503 = load i32, ptr %s0
  %t2504 = load i32, ptr %s5
  %t2505 = call i32 @dit_f2(i32 %t2503, i32 %t2504, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 76)
  call i32 @putchar(i32 119)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 95)
  %t2506 = add i32 0, 0
  %t2507 = load i32, ptr %s0
  %t2508 = load i32, ptr %s5
  %t2509 = call i32 @dit_f2(i32 %t2507, i32 %t2508, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t2510 = add i32 0, 0
  call i32 @putchar(i32 76)
  call i32 @putchar(i32 119)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 95)
  %t2511 = add i32 0, 0
  %t2512 = load i32, ptr %s0
  %t2513 = load i32, ptr %s5
  %t2514 = call i32 @dit_f2(i32 %t2512, i32 %t2513, i32 0, i32 0)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  %t2515 = add i32 0, 0
  %t2516 = load i32, ptr %s0
  %t2517 = add i32 0, 0
  %t2518 = call i32 @dit_f4(i32 %t2516, i32 %t2517, i32 0, i32 0)
  store i32 %t2518, ptr %s6
  %t2519 = add i32 0, 0
  %t2520 = load i32, ptr %s0
  %t2521 = add i32 0, 0
  %t2522 = call i32 @dit_f4(i32 %t2520, i32 %t2521, i32 0, i32 0)
  store i32 %t2522, ptr %s6
  %t2523 = add i32 0, 0
  br label %Lwc_2524
Lwc_2524:
  %t2525 = load i32, ptr %s6
  %t2526 = add i32 0, 34
  %t2527 = icmp ne i32 %t2525, %t2526
  %t2528 = zext i1 %t2527 to i32
  %t2529 = icmp ne i32 %t2528, 0
  br i1 %t2529, label %Lwb_2524, label %Lwe_2524
Lwb_2524:
  %t2530 = load i32, ptr %s6
  %t2531 = add i32 0, 92
  %t2532 = icmp eq i32 %t2530, %t2531
  %t2533 = zext i1 %t2532 to i32
  %t2534 = icmp ne i32 %t2533, 0
  br i1 %t2534, label %Lthen_2534, label %Lelse_2534
Lthen_2534:
  %t2535 = load i32, ptr %s0
  %t2536 = add i32 0, 0
  %t2537 = call i32 @dit_f4(i32 %t2535, i32 %t2536, i32 0, i32 0)
  store i32 %t2537, ptr %s7
  %t2538 = add i32 0, 0
  %t2539 = load i32, ptr %s7
  %t2540 = add i32 0, 110
  %t2541 = icmp eq i32 %t2539, %t2540
  %t2542 = zext i1 %t2541 to i32
  %t2543 = icmp ne i32 %t2542, 0
  br i1 %t2543, label %Lthen_2543, label %Lelse_2543
Lthen_2543:
  %t2544 = add i32 0, 10
  store i32 %t2544, ptr %s6
  %t2545 = add i32 0, 0
  br label %Lend_2543
Lelse_2543:
  %t2546 = load i32, ptr %s7
  %t2547 = add i32 0, 116
  %t2548 = icmp eq i32 %t2546, %t2547
  %t2549 = zext i1 %t2548 to i32
  %t2550 = icmp ne i32 %t2549, 0
  br i1 %t2550, label %Lthen_2550, label %Lelse_2550
Lthen_2550:
  %t2551 = add i32 0, 9
  store i32 %t2551, ptr %s6
  %t2552 = add i32 0, 0
  br label %Lend_2550
Lelse_2550:
  %t2553 = load i32, ptr %s7
  store i32 %t2553, ptr %s6
  %t2554 = add i32 0, 0
  br label %Lend_2550
Lend_2550:
  %t2555 = phi i32 [ %t2552, %Lthen_2550 ], [ %t2554, %Lelse_2550 ]
  br label %Lend_2543
Lend_2543:
  %t2556 = phi i32 [ %t2545, %Lthen_2543 ], [ %t2555, %Lend_2550 ]
  br label %Lend_2534
Lelse_2534:
  %t2557 = load i32, ptr %s6
  store i32 %t2557, ptr %s6
  %t2558 = add i32 0, 0
  br label %Lend_2534
Lend_2534:
  %t2559 = phi i32 [ %t2556, %Lend_2543 ], [ %t2558, %Lelse_2534 ]
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t2560 = add i32 0, 0
  %t2561 = load i32, ptr %s0
  %t2562 = load i32, ptr %s6
  %t2563 = call i32 @dit_f2(i32 %t2561, i32 %t2562, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  %t2564 = add i32 0, 0
  %t2565 = load i32, ptr %s0
  %t2566 = load i32, ptr %s4
  %t2567 = call i32 @dit_f5(i32 %t2565, i32 %t2566, i32 0, i32 0)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t2568 = add i32 0, 0
  %t2569 = load i32, ptr %s0
  %t2570 = add i32 0, 0
  %t2571 = call i32 @dit_f4(i32 %t2569, i32 %t2570, i32 0, i32 0)
  store i32 %t2571, ptr %s6
  %t2572 = add i32 0, 0
  br label %Lwc_2524
Lwe_2524:
  %t2573 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  %t2574 = add i32 0, 0
  %t2575 = load i32, ptr %s0
  %t2576 = load i32, ptr %s4
  %t2577 = call i32 @dit_f5(i32 %t2575, i32 %t2576, i32 0, i32 0)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t2578 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 76)
  call i32 @putchar(i32 119)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 95)
  %t2579 = add i32 0, 0
  %t2580 = load i32, ptr %s0
  %t2581 = load i32, ptr %s5
  %t2582 = call i32 @dit_f2(i32 %t2580, i32 %t2581, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t2583 = add i32 0, 0
  call i32 @putchar(i32 76)
  call i32 @putchar(i32 119)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 95)
  %t2584 = add i32 0, 0
  %t2585 = load i32, ptr %s0
  %t2586 = load i32, ptr %s5
  %t2587 = call i32 @dit_f2(i32 %t2585, i32 %t2586, i32 0, i32 0)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  %t2588 = add i32 0, 0
  %t2589 = load i32, ptr %s0
  %t2590 = add i32 0, 4
  %t2591 = add i32 %t2589, 4
  %t2592 = call ptr @dit_ptr(i32 %t2591)
  store i32 %t2590, ptr %t2592, !tbaa !2
  %t2593 = add i32 0, 0
  %t2594 = load i32, ptr %s0
  %t2595 = load i32, ptr %s5
  %t2596 = add i32 %t2594, 5
  %t2597 = call ptr @dit_ptr(i32 %t2596)
  store i32 %t2595, ptr %t2597, !tbaa !2
  %t2598 = add i32 0, 0
  %t2599 = load i32, ptr %s0
  %t2600 = add i32 0, 0
  %t2601 = call i32 @dit_f3(i32 %t2599, i32 %t2600, i32 0, i32 0)
  store i32 %t2601, ptr %s3
  %t2602 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t2603 = add i32 0, 0
  %t2604 = load i32, ptr %s0
  %t2605 = load i32, ptr %s3
  %t2606 = call i32 @dit_f5(i32 %t2604, i32 %t2605, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t2607 = add i32 0, 0
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 10)
  %t2608 = add i32 0, 0
  %t2609 = load i32, ptr %s3
  br label %Lend_2260
Lelse_2260:
  %t2610 = load i32, ptr %s2
  %t2611 = add i32 0, 80
  %t2612 = icmp eq i32 %t2610, %t2611
  %t2613 = zext i1 %t2612 to i32
  %t2614 = icmp ne i32 %t2613, 0
  br i1 %t2614, label %Lthen_2614, label %Lelse_2614
Lthen_2614:
  %t2615 = load i32, ptr %s0
  %t2616 = add i32 %t2615, 7
  %t2617 = call ptr @dit_ptr(i32 %t2616)
  %t2618 = load i32, ptr %t2617, !tbaa !2
  %t2619 = load i32, ptr %s0
  %t2620 = add i32 %t2619, 7
  %t2621 = call ptr @dit_ptr(i32 %t2620)
  %t2622 = load i32, ptr %t2621, !tbaa !2
  %t2623 = add i32 0, 2
  %t2624 = sdiv i32 %t2622, %t2623
  %t2625 = add i32 0, 2
  %t2626 = mul i32 %t2624, %t2625
  %t2627 = sub i32 %t2618, %t2626
  %t2628 = add i32 0, 0
  %t2629 = icmp eq i32 %t2627, %t2628
  %t2630 = zext i1 %t2629 to i32
  %t2631 = icmp ne i32 %t2630, 0
  br i1 %t2631, label %Lthen_2631, label %Lelse_2631
Lthen_2631:
  call i32 @putchar(i32 69)
  call i32 @putchar(i32 82)
  call i32 @putchar(i32 82)
  call i32 @putchar(i32 79)
  call i32 @putchar(i32 82)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 113)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 10)
  %t2632 = add i32 0, 0
  %t2633 = add i32 0, -1
  %t2634 = call i32 @dit_alloc(i32 %t2633)
  %t2635 = add i32 0, 0
  br label %Lend_2631
Lelse_2631:
  %t2636 = add i32 0, 0
  br label %Lend_2631
Lend_2631:
  %t2637 = phi i32 [ %t2635, %Lthen_2631 ], [ %t2636, %Lelse_2631 ]
  %t2638 = load i32, ptr %s0
  %t2639 = add i32 0, 0
  %t2640 = call i32 @dit_f4(i32 %t2638, i32 %t2639, i32 0, i32 0)
  store i32 %t2640, ptr %s4
  %t2641 = add i32 0, 0
  %t2642 = load i32, ptr %s0
  %t2643 = add i32 0, 0
  %t2644 = call i32 @dit_f4(i32 %t2642, i32 %t2643, i32 0, i32 0)
  store i32 %t2644, ptr %s4
  %t2645 = add i32 0, 0
  br label %Lwc_2646
Lwc_2646:
  %t2647 = load i32, ptr %s4
  %t2648 = add i32 0, 34
  %t2649 = icmp ne i32 %t2647, %t2648
  %t2650 = zext i1 %t2649 to i32
  %t2651 = icmp ne i32 %t2650, 0
  br i1 %t2651, label %Lwb_2646, label %Lwe_2646
Lwb_2646:
  %t2652 = load i32, ptr %s4
  %t2653 = add i32 0, 92
  %t2654 = icmp eq i32 %t2652, %t2653
  %t2655 = zext i1 %t2654 to i32
  %t2656 = icmp ne i32 %t2655, 0
  br i1 %t2656, label %Lthen_2656, label %Lelse_2656
Lthen_2656:
  %t2657 = load i32, ptr %s0
  %t2658 = add i32 0, 0
  %t2659 = call i32 @dit_f4(i32 %t2657, i32 %t2658, i32 0, i32 0)
  store i32 %t2659, ptr %s5
  %t2660 = add i32 0, 0
  %t2661 = load i32, ptr %s5
  %t2662 = add i32 0, 110
  %t2663 = icmp eq i32 %t2661, %t2662
  %t2664 = zext i1 %t2663 to i32
  %t2665 = icmp ne i32 %t2664, 0
  br i1 %t2665, label %Lthen_2665, label %Lelse_2665
Lthen_2665:
  %t2666 = add i32 0, 10
  store i32 %t2666, ptr %s4
  %t2667 = add i32 0, 0
  br label %Lend_2665
Lelse_2665:
  %t2668 = load i32, ptr %s5
  %t2669 = add i32 0, 116
  %t2670 = icmp eq i32 %t2668, %t2669
  %t2671 = zext i1 %t2670 to i32
  %t2672 = icmp ne i32 %t2671, 0
  br i1 %t2672, label %Lthen_2672, label %Lelse_2672
Lthen_2672:
  %t2673 = add i32 0, 9
  store i32 %t2673, ptr %s4
  %t2674 = add i32 0, 0
  br label %Lend_2672
Lelse_2672:
  %t2675 = load i32, ptr %s5
  store i32 %t2675, ptr %s4
  %t2676 = add i32 0, 0
  br label %Lend_2672
Lend_2672:
  %t2677 = phi i32 [ %t2674, %Lthen_2672 ], [ %t2676, %Lelse_2672 ]
  br label %Lend_2665
Lend_2665:
  %t2678 = phi i32 [ %t2667, %Lthen_2665 ], [ %t2677, %Lend_2672 ]
  br label %Lend_2656
Lelse_2656:
  %t2679 = load i32, ptr %s4
  store i32 %t2679, ptr %s4
  %t2680 = add i32 0, 0
  br label %Lend_2656
Lend_2656:
  %t2681 = phi i32 [ %t2678, %Lend_2665 ], [ %t2680, %Lelse_2656 ]
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t2682 = add i32 0, 0
  %t2683 = load i32, ptr %s0
  %t2684 = load i32, ptr %s4
  %t2685 = call i32 @dit_f2(i32 %t2683, i32 %t2684, i32 0, i32 0)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t2686 = add i32 0, 0
  %t2687 = load i32, ptr %s0
  %t2688 = add i32 0, 0
  %t2689 = call i32 @dit_f4(i32 %t2687, i32 %t2688, i32 0, i32 0)
  store i32 %t2689, ptr %s4
  %t2690 = add i32 0, 0
  br label %Lwc_2646
Lwe_2646:
  %t2691 = add i32 0, 0
  %t2692 = load i32, ptr %s0
  %t2693 = add i32 0, 0
  %t2694 = call i32 @dit_f3(i32 %t2692, i32 %t2693, i32 0, i32 0)
  store i32 %t2694, ptr %s3
  %t2695 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t2696 = add i32 0, 0
  %t2697 = load i32, ptr %s0
  %t2698 = load i32, ptr %s3
  %t2699 = call i32 @dit_f5(i32 %t2697, i32 %t2698, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t2700 = add i32 0, 0
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 10)
  %t2701 = add i32 0, 0
  %t2702 = load i32, ptr %s3
  br label %Lend_2614
Lelse_2614:
  %t2703 = load i32, ptr %s2
  %t2704 = add i32 0, 72
  %t2705 = icmp eq i32 %t2703, %t2704
  %t2706 = zext i1 %t2705 to i32
  %t2707 = icmp ne i32 %t2706, 0
  br i1 %t2707, label %Lthen_2707, label %Lelse_2707
Lthen_2707:
  %t2708 = load i32, ptr %s0
  %t2709 = add i32 0, 0
  %t2710 = call i32 @dit_f1(i32 %t2708, i32 %t2709, i32 0, i32 0)
  store i32 %t2710, ptr %s5
  %t2711 = add i32 0, 0
  %t2712 = load i32, ptr %s0
  %t2713 = add i32 0, 0
  %t2714 = call i32 @dit_f3(i32 %t2712, i32 %t2713, i32 0, i32 0)
  store i32 %t2714, ptr %s3
  %t2715 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t2716 = add i32 0, 0
  %t2717 = load i32, ptr %s0
  %t2718 = load i32, ptr %s3
  %t2719 = call i32 @dit_f5(i32 %t2717, i32 %t2718, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t2720 = add i32 0, 0
  %t2721 = load i32, ptr %s0
  %t2722 = load i32, ptr %s5
  %t2723 = call i32 @dit_f5(i32 %t2721, i32 %t2722, i32 0, i32 0)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t2724 = add i32 0, 0
  %t2725 = load i32, ptr %s3
  br label %Lend_2707
Lelse_2707:
  %t2726 = load i32, ptr %s2
  %t2727 = add i32 0, 91
  %t2728 = icmp eq i32 %t2726, %t2727
  %t2729 = zext i1 %t2728 to i32
  %t2730 = icmp ne i32 %t2729, 0
  br i1 %t2730, label %Lthen_2730, label %Lelse_2730
Lthen_2730:
  %t2731 = load i32, ptr %s0
  %t2732 = add i32 0, 0
  %t2733 = call i32 @dit_f1(i32 %t2731, i32 %t2732, i32 0, i32 0)
  store i32 %t2733, ptr %s5
  %t2734 = add i32 0, 0
  %t2735 = load i32, ptr %s0
  %t2736 = add i32 0, 0
  %t2737 = call i32 @dit_f1(i32 %t2735, i32 %t2736, i32 0, i32 0)
  store i32 %t2737, ptr %s6
  %t2738 = add i32 0, 0
  %t2739 = load i32, ptr %s0
  %t2740 = load i32, ptr %s5
  %t2741 = add i32 %t2739, 6
  %t2742 = call ptr @dit_ptr(i32 %t2741)
  store i32 %t2740, ptr %t2742, !tbaa !2
  %t2743 = add i32 0, 0
  %t2744 = load i32, ptr %s0
  %t2745 = load i32, ptr %s6
  %t2746 = call i32 @dit_f8(i32 %t2744, i32 %t2745, i32 0, i32 0)
  %t2747 = load i32, ptr %s0
  %t2748 = add i32 0, 0
  %t2749 = call i32 @dit_f3(i32 %t2747, i32 %t2748, i32 0, i32 0)
  store i32 %t2749, ptr %s3
  %t2750 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t2751 = add i32 0, 0
  %t2752 = load i32, ptr %s0
  %t2753 = load i32, ptr %s3
  %t2754 = call i32 @dit_f5(i32 %t2752, i32 %t2753, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t2755 = add i32 0, 0
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 10)
  %t2756 = add i32 0, 0
  %t2757 = load i32, ptr %s3
  br label %Lend_2730
Lelse_2730:
  %t2758 = load i32, ptr %s2
  %t2759 = add i32 0, 93
  %t2760 = icmp eq i32 %t2758, %t2759
  %t2761 = zext i1 %t2760 to i32
  %t2762 = icmp ne i32 %t2761, 0
  br i1 %t2762, label %Lthen_2762, label %Lelse_2762
Lthen_2762:
  %t2763 = load i32, ptr %s0
  %t2764 = add i32 0, 0
  %t2765 = call i32 @dit_f1(i32 %t2763, i32 %t2764, i32 0, i32 0)
  store i32 %t2765, ptr %s5
  %t2766 = add i32 0, 0
  %t2767 = load i32, ptr %s0
  %t2768 = load i32, ptr %s5
  %t2769 = call i32 @dit_f7(i32 %t2767, i32 %t2768, i32 0, i32 0)
  br label %Lend_2762
Lelse_2762:
  %t2770 = load i32, ptr %s2
  %t2771 = add i32 0, 101
  %t2772 = icmp eq i32 %t2770, %t2771
  %t2773 = zext i1 %t2772 to i32
  %t2774 = icmp ne i32 %t2773, 0
  br i1 %t2774, label %Lthen_2774, label %Lelse_2774
Lthen_2774:
  %t2775 = load i32, ptr %s0
  %t2776 = add i32 0, 0
  %t2777 = call i32 @dit_f1(i32 %t2775, i32 %t2776, i32 0, i32 0)
  store i32 %t2777, ptr %s5
  %t2778 = add i32 0, 0
  %t2779 = load i32, ptr %s0
  %t2780 = load i32, ptr %s5
  %t2781 = call i32 @dit_f7(i32 %t2779, i32 %t2780, i32 0, i32 0)
  br label %Lend_2774
Lelse_2774:
  %t2782 = load i32, ptr %s2
  %t2783 = add i32 0, 58
  %t2784 = icmp eq i32 %t2782, %t2783
  %t2785 = zext i1 %t2784 to i32
  %t2786 = icmp ne i32 %t2785, 0
  br i1 %t2786, label %Lthen_2786, label %Lelse_2786
Lthen_2786:
  %t2787 = load i32, ptr %s0
  %t2788 = add i32 0, 0
  %t2789 = call i32 @dit_f4(i32 %t2787, i32 %t2788, i32 0, i32 0)
  %t2790 = add i32 0, 48
  %t2791 = sub i32 %t2789, %t2790
  store i32 %t2791, ptr %s4
  %t2792 = add i32 0, 0
  %t2793 = load i32, ptr %s0
  %t2794 = add i32 0, 0
  %t2795 = call i32 @dit_f1(i32 %t2793, i32 %t2794, i32 0, i32 0)
  store i32 %t2795, ptr %s5
  %t2796 = add i32 0, 0
  %t2797 = load i32, ptr %s0
  %t2798 = add i32 0, 0
  %t2799 = call i32 @dit_f1(i32 %t2797, i32 %t2798, i32 0, i32 0)
  store i32 %t2799, ptr %s6
  %t2800 = add i32 0, 0
  %t2801 = load i32, ptr %s0
  %t2802 = load i32, ptr %s4
  %t2803 = add i32 %t2801, 6
  %t2804 = call ptr @dit_ptr(i32 %t2803)
  store i32 %t2802, ptr %t2804, !tbaa !2
  %t2805 = add i32 0, 0
  %t2806 = load i32, ptr %s0
  %t2807 = load i32, ptr %s5
  %t2808 = call i32 @dit_f9(i32 %t2806, i32 %t2807, i32 0, i32 0)
  store i32 %t2808, ptr %s5
  %t2809 = add i32 0, 0
  %t2810 = load i32, ptr %s0
  %t2811 = load i32, ptr %s5
  %t2812 = add i32 %t2810, 6
  %t2813 = call ptr @dit_ptr(i32 %t2812)
  store i32 %t2811, ptr %t2813, !tbaa !2
  %t2814 = add i32 0, 0
  %t2815 = load i32, ptr %s0
  %t2816 = load i32, ptr %s6
  %t2817 = call i32 @dit_f8(i32 %t2815, i32 %t2816, i32 0, i32 0)
  %t2818 = load i32, ptr %s0
  %t2819 = add i32 0, 0
  %t2820 = call i32 @dit_f3(i32 %t2818, i32 %t2819, i32 0, i32 0)
  store i32 %t2820, ptr %s3
  %t2821 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t2822 = add i32 0, 0
  %t2823 = load i32, ptr %s0
  %t2824 = load i32, ptr %s3
  %t2825 = call i32 @dit_f5(i32 %t2823, i32 %t2824, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t2826 = add i32 0, 0
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 10)
  %t2827 = add i32 0, 0
  %t2828 = load i32, ptr %s3
  br label %Lend_2786
Lelse_2786:
  %t2829 = load i32, ptr %s2
  %t2830 = add i32 0, 46
  %t2831 = icmp eq i32 %t2829, %t2830
  %t2832 = zext i1 %t2831 to i32
  %t2833 = icmp ne i32 %t2832, 0
  br i1 %t2833, label %Lthen_2833, label %Lelse_2833
Lthen_2833:
  %t2834 = load i32, ptr %s0
  %t2835 = add i32 0, 0
  %t2836 = call i32 @dit_f4(i32 %t2834, i32 %t2835, i32 0, i32 0)
  %t2837 = add i32 0, 48
  %t2838 = sub i32 %t2836, %t2837
  store i32 %t2838, ptr %s4
  %t2839 = add i32 0, 0
  %t2840 = load i32, ptr %s0
  %t2841 = add i32 0, 0
  %t2842 = call i32 @dit_f1(i32 %t2840, i32 %t2841, i32 0, i32 0)
  store i32 %t2842, ptr %s5
  %t2843 = add i32 0, 0
  %t2844 = load i32, ptr %s0
  %t2845 = load i32, ptr %s4
  %t2846 = add i32 %t2844, 6
  %t2847 = call ptr @dit_ptr(i32 %t2846)
  store i32 %t2845, ptr %t2847, !tbaa !2
  %t2848 = add i32 0, 0
  %t2849 = load i32, ptr %s0
  %t2850 = load i32, ptr %s5
  %t2851 = call i32 @dit_f9(i32 %t2849, i32 %t2850, i32 0, i32 0)
  store i32 %t2851, ptr %s5
  %t2852 = add i32 0, 0
  %t2853 = load i32, ptr %s0
  %t2854 = load i32, ptr %s5
  %t2855 = call i32 @dit_f7(i32 %t2853, i32 %t2854, i32 0, i32 0)
  br label %Lend_2833
Lelse_2833:
  %t2856 = load i32, ptr %s2
  %t2857 = add i32 0, 86
  %t2858 = icmp eq i32 %t2856, %t2857
  %t2859 = zext i1 %t2858 to i32
  %t2860 = icmp ne i32 %t2859, 0
  br i1 %t2860, label %Lthen_2860, label %Lelse_2860
Lthen_2860:
  %t2861 = load i32, ptr %s0
  %t2862 = add i32 0, 0
  %t2863 = call i32 @dit_f1(i32 %t2861, i32 %t2862, i32 0, i32 0)
  store i32 %t2863, ptr %s5
  %t2864 = add i32 0, 0
  %t2865 = load i32, ptr %s0
  %t2866 = add i32 0, 0
  %t2867 = call i32 @dit_f3(i32 %t2865, i32 %t2866, i32 0, i32 0)
  store i32 %t2867, ptr %s3
  %t2868 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t2869 = add i32 0, 0
  %t2870 = load i32, ptr %s0
  %t2871 = load i32, ptr %s3
  %t2872 = call i32 @dit_f5(i32 %t2870, i32 %t2871, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t2873 = add i32 0, 0
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 33)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 33)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 10)
  %t2874 = add i32 0, 0
  %t2875 = load i32, ptr %s0
  %t2876 = add i32 0, 0
  %t2877 = call i32 @dit_f3(i32 %t2875, i32 %t2876, i32 0, i32 0)
  store i32 %t2877, ptr %s4
  %t2878 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t2879 = add i32 0, 0
  %t2880 = load i32, ptr %s0
  %t2881 = load i32, ptr %s4
  %t2882 = call i32 @dit_f5(i32 %t2880, i32 %t2881, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t2883 = add i32 0, 0
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t2884 = add i32 0, 0
  %t2885 = load i32, ptr %s0
  %t2886 = load i32, ptr %s3
  %t2887 = call i32 @dit_f5(i32 %t2885, i32 %t2886, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  %t2888 = add i32 0, 0
  %t2889 = load i32, ptr %s0
  %t2890 = load i32, ptr %s5
  %t2891 = call i32 @dit_f5(i32 %t2889, i32 %t2890, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t2892 = add i32 0, 0
  %t2893 = load i32, ptr %s0
  %t2894 = add i32 0, 2
  %t2895 = add i32 %t2893, 6
  %t2896 = call ptr @dit_ptr(i32 %t2895)
  store i32 %t2894, ptr %t2896, !tbaa !2
  %t2897 = add i32 0, 0
  %t2898 = load i32, ptr %s0
  %t2899 = load i32, ptr %s4
  %t2900 = call i32 @dit_f9(i32 %t2898, i32 %t2899, i32 0, i32 0)
  store i32 %t2900, ptr %s4
  %t2901 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t2902 = add i32 0, 0
  %t2903 = load i32, ptr %s0
  %t2904 = load i32, ptr %s4
  %t2905 = call i32 @dit_f5(i32 %t2903, i32 %t2904, i32 0, i32 0)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t2906 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t2907 = add i32 0, 0
  %t2908 = load i32, ptr %s0
  %t2909 = load i32, ptr %s4
  %t2910 = call i32 @dit_f5(i32 %t2908, i32 %t2909, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 10)
  %t2911 = add i32 0, 0
  %t2912 = load i32, ptr %s0
  %t2913 = load i32, ptr %s3
  %t2914 = add i32 %t2912, 6
  %t2915 = call ptr @dit_ptr(i32 %t2914)
  store i32 %t2913, ptr %t2915, !tbaa !2
  %t2916 = add i32 0, 0
  %t2917 = load i32, ptr %s0
  %t2918 = load i32, ptr %s5
  %t2919 = call i32 @dit_f8(i32 %t2917, i32 %t2918, i32 0, i32 0)
  %t2920 = load i32, ptr %s0
  %t2921 = add i32 0, 1
  %t2922 = add i32 %t2920, 6
  %t2923 = call ptr @dit_ptr(i32 %t2922)
  store i32 %t2921, ptr %t2923, !tbaa !2
  %t2924 = add i32 0, 0
  %t2925 = load i32, ptr %s0
  %t2926 = load i32, ptr %s3
  %t2927 = call i32 @dit_f9(i32 %t2925, i32 %t2926, i32 0, i32 0)
  store i32 %t2927, ptr %s6
  %t2928 = add i32 0, 0
  %t2929 = load i32, ptr %s0
  %t2930 = add i32 0, 0
  %t2931 = call i32 @dit_f3(i32 %t2929, i32 %t2930, i32 0, i32 0)
  store i32 %t2931, ptr %s7
  %t2932 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t2933 = add i32 0, 0
  %t2934 = load i32, ptr %s0
  %t2935 = load i32, ptr %s7
  %t2936 = call i32 @dit_f5(i32 %t2934, i32 %t2935, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t2937 = add i32 0, 0
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 10)
  %t2938 = add i32 0, 0
  %t2939 = load i32, ptr %s0
  %t2940 = load i32, ptr %s6
  %t2941 = add i32 %t2939, 6
  %t2942 = call ptr @dit_ptr(i32 %t2941)
  store i32 %t2940, ptr %t2942, !tbaa !2
  %t2943 = add i32 0, 0
  %t2944 = load i32, ptr %s0
  %t2945 = load i32, ptr %s7
  %t2946 = call i32 @dit_f8(i32 %t2944, i32 %t2945, i32 0, i32 0)
  %t2947 = load i32, ptr %s3
  br label %Lend_2860
Lelse_2860:
  %t2948 = load i32, ptr %s2
  %t2949 = add i32 0, 94
  %t2950 = icmp eq i32 %t2948, %t2949
  %t2951 = zext i1 %t2950 to i32
  %t2952 = icmp ne i32 %t2951, 0
  br i1 %t2952, label %Lthen_2952, label %Lelse_2952
Lthen_2952:
  %t2953 = load i32, ptr %s0
  %t2954 = add i32 0, 0
  %t2955 = call i32 @dit_f1(i32 %t2953, i32 %t2954, i32 0, i32 0)
  store i32 %t2955, ptr %s5
  %t2956 = add i32 0, 0
  %t2957 = load i32, ptr %s0
  %t2958 = add i32 0, 0
  %t2959 = call i32 @dit_f1(i32 %t2957, i32 %t2958, i32 0, i32 0)
  store i32 %t2959, ptr %s6
  %t2960 = add i32 0, 0
  %t2961 = load i32, ptr %s0
  %t2962 = add i32 0, 1
  %t2963 = add i32 %t2961, 6
  %t2964 = call ptr @dit_ptr(i32 %t2963)
  store i32 %t2962, ptr %t2964, !tbaa !2
  %t2965 = add i32 0, 0
  %t2966 = load i32, ptr %s0
  %t2967 = load i32, ptr %s5
  %t2968 = call i32 @dit_f9(i32 %t2966, i32 %t2967, i32 0, i32 0)
  store i32 %t2968, ptr %s4
  %t2969 = add i32 0, 0
  %t2970 = load i32, ptr %s0
  %t2971 = load i32, ptr %s4
  %t2972 = call i32 @dit_f7(i32 %t2970, i32 %t2971, i32 0, i32 0)
  store i32 %t2972, ptr %s7
  %t2973 = add i32 0, 0
  %t2974 = load i32, ptr %s0
  %t2975 = add i32 0, 0
  %t2976 = call i32 @dit_f3(i32 %t2974, i32 %t2975, i32 0, i32 0)
  store i32 %t2976, ptr %s3
  %t2977 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t2978 = add i32 0, 0
  %t2979 = load i32, ptr %s0
  %t2980 = load i32, ptr %s3
  %t2981 = call i32 @dit_f5(i32 %t2979, i32 %t2980, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t2982 = add i32 0, 0
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t2983 = add i32 0, 0
  %t2984 = load i32, ptr %s0
  %t2985 = load i32, ptr %s5
  %t2986 = call i32 @dit_f5(i32 %t2984, i32 %t2985, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  %t2987 = add i32 0, 0
  %t2988 = load i32, ptr %s0
  %t2989 = load i32, ptr %s7
  %t2990 = call i32 @dit_f5(i32 %t2988, i32 %t2989, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t2991 = add i32 0, 0
  %t2992 = load i32, ptr %s0
  %t2993 = add i32 0, 2
  %t2994 = add i32 %t2992, 6
  %t2995 = call ptr @dit_ptr(i32 %t2994)
  store i32 %t2993, ptr %t2995, !tbaa !2
  %t2996 = add i32 0, 0
  %t2997 = load i32, ptr %s0
  %t2998 = load i32, ptr %s3
  %t2999 = call i32 @dit_f9(i32 %t2997, i32 %t2998, i32 0, i32 0)
  store i32 %t2999, ptr %s3
  %t3000 = add i32 0, 0
  %t3001 = load i32, ptr %s0
  %t3002 = load i32, ptr %s3
  %t3003 = add i32 %t3001, 6
  %t3004 = call ptr @dit_ptr(i32 %t3003)
  store i32 %t3002, ptr %t3004, !tbaa !2
  %t3005 = add i32 0, 0
  %t3006 = load i32, ptr %s0
  %t3007 = load i32, ptr %s6
  %t3008 = call i32 @dit_f8(i32 %t3006, i32 %t3007, i32 0, i32 0)
  %t3009 = load i32, ptr %s0
  %t3010 = add i32 0, 1
  %t3011 = add i32 %t3009, 6
  %t3012 = call ptr @dit_ptr(i32 %t3011)
  store i32 %t3010, ptr %t3012, !tbaa !2
  %t3013 = add i32 0, 0
  %t3014 = load i32, ptr %s0
  %t3015 = load i32, ptr %s7
  %t3016 = call i32 @dit_f9(i32 %t3014, i32 %t3015, i32 0, i32 0)
  store i32 %t3016, ptr %s7
  %t3017 = add i32 0, 0
  %t3018 = load i32, ptr %s0
  %t3019 = load i32, ptr %s4
  %t3020 = add i32 %t3018, 6
  %t3021 = call ptr @dit_ptr(i32 %t3020)
  store i32 %t3019, ptr %t3021, !tbaa !2
  %t3022 = add i32 0, 0
  %t3023 = load i32, ptr %s0
  %t3024 = load i32, ptr %s7
  %t3025 = call i32 @dit_f8(i32 %t3023, i32 %t3024, i32 0, i32 0)
  %t3026 = load i32, ptr %s0
  %t3027 = add i32 0, 0
  %t3028 = call i32 @dit_f3(i32 %t3026, i32 %t3027, i32 0, i32 0)
  store i32 %t3028, ptr %s3
  %t3029 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t3030 = add i32 0, 0
  %t3031 = load i32, ptr %s0
  %t3032 = load i32, ptr %s3
  %t3033 = call i32 @dit_f5(i32 %t3031, i32 %t3032, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t3034 = add i32 0, 0
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 10)
  %t3035 = add i32 0, 0
  %t3036 = load i32, ptr %s3
  br label %Lend_2952
Lelse_2952:
  %t3037 = load i32, ptr %s2
  %t3038 = add i32 0, 69
  %t3039 = icmp eq i32 %t3037, %t3038
  %t3040 = zext i1 %t3039 to i32
  %t3041 = icmp ne i32 %t3040, 0
  br i1 %t3041, label %Lthen_3041, label %Lelse_3041
Lthen_3041:
  %t3042 = load i32, ptr %s0
  %t3043 = add i32 0, 0
  %t3044 = call i32 @dit_f1(i32 %t3042, i32 %t3043, i32 0, i32 0)
  store i32 %t3044, ptr %s5
  %t3045 = add i32 0, 0
  %t3046 = load i32, ptr %s0
  %t3047 = add i32 0, 0
  %t3048 = call i32 @dit_f1(i32 %t3046, i32 %t3047, i32 0, i32 0)
  store i32 %t3048, ptr %s6
  %t3049 = add i32 0, 0
  %t3050 = load i32, ptr %s0
  %t3051 = add i32 0, 0
  %t3052 = call i32 @dit_f3(i32 %t3050, i32 %t3051, i32 0, i32 0)
  store i32 %t3052, ptr %s3
  %t3053 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t3054 = add i32 0, 0
  %t3055 = load i32, ptr %s0
  %t3056 = load i32, ptr %s3
  %t3057 = call i32 @dit_f5(i32 %t3055, i32 %t3056, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t3058 = add i32 0, 0
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 33)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 33)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 10)
  %t3059 = add i32 0, 0
  %t3060 = load i32, ptr %s0
  %t3061 = add i32 0, 2
  %t3062 = add i32 %t3060, 6
  %t3063 = call ptr @dit_ptr(i32 %t3062)
  store i32 %t3061, ptr %t3063, !tbaa !2
  %t3064 = add i32 0, 0
  %t3065 = load i32, ptr %s0
  %t3066 = load i32, ptr %s3
  %t3067 = call i32 @dit_f9(i32 %t3065, i32 %t3066, i32 0, i32 0)
  store i32 %t3067, ptr %s4
  %t3068 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3069 = add i32 0, 0
  %t3070 = load i32, ptr %s0
  %t3071 = load i32, ptr %s4
  %t3072 = call i32 @dit_f5(i32 %t3070, i32 %t3071, i32 0, i32 0)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t3073 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3074 = add i32 0, 0
  %t3075 = load i32, ptr %s0
  %t3076 = load i32, ptr %s4
  %t3077 = call i32 @dit_f5(i32 %t3075, i32 %t3076, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 10)
  %t3078 = add i32 0, 0
  %t3079 = load i32, ptr %s0
  %t3080 = load i32, ptr %s3
  %t3081 = add i32 %t3079, 6
  %t3082 = call ptr @dit_ptr(i32 %t3081)
  store i32 %t3080, ptr %t3082, !tbaa !2
  %t3083 = add i32 0, 0
  %t3084 = load i32, ptr %s0
  %t3085 = load i32, ptr %s5
  %t3086 = call i32 @dit_f8(i32 %t3084, i32 %t3085, i32 0, i32 0)
  %t3087 = load i32, ptr %s0
  %t3088 = add i32 0, 1
  %t3089 = add i32 %t3087, 6
  %t3090 = call ptr @dit_ptr(i32 %t3089)
  store i32 %t3088, ptr %t3090, !tbaa !2
  %t3091 = add i32 0, 0
  %t3092 = load i32, ptr %s0
  %t3093 = load i32, ptr %s3
  %t3094 = call i32 @dit_f9(i32 %t3092, i32 %t3093, i32 0, i32 0)
  store i32 %t3094, ptr %s4
  %t3095 = add i32 0, 0
  %t3096 = load i32, ptr %s0
  %t3097 = load i32, ptr %s4
  %t3098 = add i32 %t3096, 6
  %t3099 = call ptr @dit_ptr(i32 %t3098)
  store i32 %t3097, ptr %t3099, !tbaa !2
  %t3100 = add i32 0, 0
  %t3101 = load i32, ptr %s0
  %t3102 = load i32, ptr %s6
  %t3103 = call i32 @dit_f8(i32 %t3101, i32 %t3102, i32 0, i32 0)
  %t3104 = load i32, ptr %s3
  br label %Lend_3041
Lelse_3041:
  %t3105 = load i32, ptr %s2
  %t3106 = add i32 0, 68
  %t3107 = icmp eq i32 %t3105, %t3106
  %t3108 = zext i1 %t3107 to i32
  %t3109 = icmp ne i32 %t3108, 0
  br i1 %t3109, label %Lthen_3109, label %Lelse_3109
Lthen_3109:
  %t3110 = load i32, ptr %s0
  %t3111 = add i32 0, 0
  %t3112 = call i32 @dit_f1(i32 %t3110, i32 %t3111, i32 0, i32 0)
  store i32 %t3112, ptr %s5
  %t3113 = add i32 0, 0
  %t3114 = load i32, ptr %s0
  %t3115 = add i32 0, 0
  %t3116 = call i32 @dit_f3(i32 %t3114, i32 %t3115, i32 0, i32 0)
  store i32 %t3116, ptr %s3
  %t3117 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t3118 = add i32 0, 0
  %t3119 = load i32, ptr %s0
  %t3120 = load i32, ptr %s3
  %t3121 = call i32 @dit_f5(i32 %t3119, i32 %t3120, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t3122 = add i32 0, 0
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 33)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 33)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 10)
  %t3123 = add i32 0, 0
  %t3124 = load i32, ptr %s0
  %t3125 = add i32 0, 0
  %t3126 = call i32 @dit_f3(i32 %t3124, i32 %t3125, i32 0, i32 0)
  store i32 %t3126, ptr %s4
  %t3127 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t3128 = add i32 0, 0
  %t3129 = load i32, ptr %s0
  %t3130 = load i32, ptr %s4
  %t3131 = call i32 @dit_f5(i32 %t3129, i32 %t3130, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t3132 = add i32 0, 0
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3133 = add i32 0, 0
  %t3134 = load i32, ptr %s0
  %t3135 = load i32, ptr %s3
  %t3136 = call i32 @dit_f5(i32 %t3134, i32 %t3135, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  %t3137 = add i32 0, 0
  %t3138 = load i32, ptr %s0
  %t3139 = load i32, ptr %s5
  %t3140 = call i32 @dit_f5(i32 %t3138, i32 %t3139, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t3141 = add i32 0, 0
  %t3142 = load i32, ptr %s0
  %t3143 = add i32 0, 3
  %t3144 = add i32 %t3142, 6
  %t3145 = call ptr @dit_ptr(i32 %t3144)
  store i32 %t3143, ptr %t3145, !tbaa !2
  %t3146 = add i32 0, 0
  %t3147 = load i32, ptr %s0
  %t3148 = load i32, ptr %s4
  %t3149 = call i32 @dit_f9(i32 %t3147, i32 %t3148, i32 0, i32 0)
  store i32 %t3149, ptr %s4
  %t3150 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3151 = add i32 0, 0
  %t3152 = load i32, ptr %s0
  %t3153 = load i32, ptr %s4
  %t3154 = call i32 @dit_f5(i32 %t3152, i32 %t3153, i32 0, i32 0)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t3155 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3156 = add i32 0, 0
  %t3157 = load i32, ptr %s0
  %t3158 = load i32, ptr %s4
  %t3159 = call i32 @dit_f5(i32 %t3157, i32 %t3158, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 10)
  %t3160 = add i32 0, 0
  %t3161 = load i32, ptr %s0
  %t3162 = load i32, ptr %s3
  %t3163 = add i32 %t3161, 6
  %t3164 = call ptr @dit_ptr(i32 %t3163)
  store i32 %t3162, ptr %t3164, !tbaa !2
  %t3165 = add i32 0, 0
  %t3166 = load i32, ptr %s0
  %t3167 = load i32, ptr %s5
  %t3168 = call i32 @dit_f8(i32 %t3166, i32 %t3167, i32 0, i32 0)
  %t3169 = load i32, ptr %s0
  %t3170 = add i32 0, 1
  %t3171 = add i32 %t3169, 6
  %t3172 = call ptr @dit_ptr(i32 %t3171)
  store i32 %t3170, ptr %t3172, !tbaa !2
  %t3173 = add i32 0, 0
  %t3174 = load i32, ptr %s0
  %t3175 = load i32, ptr %s3
  %t3176 = call i32 @dit_f9(i32 %t3174, i32 %t3175, i32 0, i32 0)
  store i32 %t3176, ptr %s6
  %t3177 = add i32 0, 0
  %t3178 = load i32, ptr %s0
  %t3179 = add i32 0, 0
  %t3180 = call i32 @dit_f3(i32 %t3178, i32 %t3179, i32 0, i32 0)
  store i32 %t3180, ptr %s7
  %t3181 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t3182 = add i32 0, 0
  %t3183 = load i32, ptr %s0
  %t3184 = load i32, ptr %s7
  %t3185 = call i32 @dit_f5(i32 %t3183, i32 %t3184, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t3186 = add i32 0, 0
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 10)
  %t3187 = add i32 0, 0
  %t3188 = load i32, ptr %s0
  %t3189 = load i32, ptr %s6
  %t3190 = add i32 %t3188, 6
  %t3191 = call ptr @dit_ptr(i32 %t3190)
  store i32 %t3189, ptr %t3191, !tbaa !2
  %t3192 = add i32 0, 0
  %t3193 = load i32, ptr %s0
  %t3194 = load i32, ptr %s7
  %t3195 = call i32 @dit_f8(i32 %t3193, i32 %t3194, i32 0, i32 0)
  %t3196 = load i32, ptr %s0
  %t3197 = add i32 0, 2
  %t3198 = add i32 %t3196, 6
  %t3199 = call ptr @dit_ptr(i32 %t3198)
  store i32 %t3197, ptr %t3199, !tbaa !2
  %t3200 = add i32 0, 0
  %t3201 = load i32, ptr %s0
  %t3202 = load i32, ptr %s3
  %t3203 = call i32 @dit_f9(i32 %t3201, i32 %t3202, i32 0, i32 0)
  store i32 %t3203, ptr %s6
  %t3204 = add i32 0, 0
  %t3205 = load i32, ptr %s0
  %t3206 = add i32 0, 3
  %t3207 = add i32 %t3205, 6
  %t3208 = call ptr @dit_ptr(i32 %t3207)
  store i32 %t3206, ptr %t3208, !tbaa !2
  %t3209 = add i32 0, 0
  %t3210 = load i32, ptr %s0
  %t3211 = load i32, ptr %s3
  %t3212 = call i32 @dit_f9(i32 %t3210, i32 %t3211, i32 0, i32 0)
  store i32 %t3212, ptr %s7
  %t3213 = add i32 0, 0
  %t3214 = load i32, ptr %s0
  %t3215 = load i32, ptr %s6
  %t3216 = add i32 %t3214, 6
  %t3217 = call ptr @dit_ptr(i32 %t3216)
  store i32 %t3215, ptr %t3217, !tbaa !2
  %t3218 = add i32 0, 0
  %t3219 = load i32, ptr %s0
  %t3220 = load i32, ptr %s7
  %t3221 = call i32 @dit_f8(i32 %t3219, i32 %t3220, i32 0, i32 0)
  %t3222 = load i32, ptr %s3
  br label %Lend_3109
Lelse_3109:
  %t3223 = load i32, ptr %s2
  %t3224 = add i32 0, 71
  %t3225 = icmp eq i32 %t3223, %t3224
  %t3226 = zext i1 %t3225 to i32
  %t3227 = icmp ne i32 %t3226, 0
  br i1 %t3227, label %Lthen_3227, label %Lelse_3227
Lthen_3227:
  %t3228 = load i32, ptr %s0
  %t3229 = add i32 0, 0
  %t3230 = call i32 @dit_f1(i32 %t3228, i32 %t3229, i32 0, i32 0)
  store i32 %t3230, ptr %s5
  %t3231 = add i32 0, 0
  %t3232 = load i32, ptr %s0
  %t3233 = add i32 0, 0
  %t3234 = call i32 @dit_f1(i32 %t3232, i32 %t3233, i32 0, i32 0)
  store i32 %t3234, ptr %s6
  %t3235 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3236 = add i32 0, 0
  %t3237 = load i32, ptr %s0
  %t3238 = load i32, ptr %s5
  %t3239 = call i32 @dit_f5(i32 %t3237, i32 %t3238, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3240 = add i32 0, 0
  %t3241 = load i32, ptr %s0
  %t3242 = load i32, ptr %s6
  %t3243 = call i32 @dit_f5(i32 %t3241, i32 %t3242, i32 0, i32 0)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t3244 = add i32 0, 0
  %t3245 = load i32, ptr %s0
  %t3246 = add i32 0, 0
  %t3247 = call i32 @dit_f3(i32 %t3245, i32 %t3246, i32 0, i32 0)
  store i32 %t3247, ptr %s3
  %t3248 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t3249 = add i32 0, 0
  %t3250 = load i32, ptr %s0
  %t3251 = load i32, ptr %s3
  %t3252 = call i32 @dit_f5(i32 %t3250, i32 %t3251, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t3253 = add i32 0, 0
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 10)
  %t3254 = add i32 0, 0
  %t3255 = load i32, ptr %s3
  br label %Lend_3227
Lelse_3227:
  %t3256 = load i32, ptr %s2
  %t3257 = add i32 0, 103
  %t3258 = icmp eq i32 %t3256, %t3257
  %t3259 = zext i1 %t3258 to i32
  %t3260 = icmp ne i32 %t3259, 0
  br i1 %t3260, label %Lthen_3260, label %Lelse_3260
Lthen_3260:
  %t3261 = load i32, ptr %s0
  %t3262 = add i32 0, 0
  %t3263 = call i32 @dit_f1(i32 %t3261, i32 %t3262, i32 0, i32 0)
  store i32 %t3263, ptr %s5
  %t3264 = add i32 0, 0
  %t3265 = load i32, ptr %s0
  %t3266 = add i32 0, 0
  %t3267 = call i32 @dit_f1(i32 %t3265, i32 %t3266, i32 0, i32 0)
  store i32 %t3267, ptr %s6
  %t3268 = add i32 0, 0
  %t3269 = load i32, ptr %s0
  %t3270 = add i32 0, 2
  %t3271 = add i32 %t3269, 6
  %t3272 = call ptr @dit_ptr(i32 %t3271)
  store i32 %t3270, ptr %t3272, !tbaa !2
  %t3273 = add i32 0, 0
  %t3274 = load i32, ptr %s0
  %t3275 = load i32, ptr %s5
  %t3276 = call i32 @dit_f9(i32 %t3274, i32 %t3275, i32 0, i32 0)
  store i32 %t3276, ptr %s4
  %t3277 = add i32 0, 0
  %t3278 = load i32, ptr %s0
  %t3279 = load i32, ptr %s4
  %t3280 = call i32 @dit_f7(i32 %t3278, i32 %t3279, i32 0, i32 0)
  store i32 %t3280, ptr %s4
  %t3281 = add i32 0, 0
  %t3282 = load i32, ptr %s0
  %t3283 = add i32 0, 0
  %t3284 = call i32 @dit_f3(i32 %t3282, i32 %t3283, i32 0, i32 0)
  store i32 %t3284, ptr %s5
  %t3285 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t3286 = add i32 0, 0
  %t3287 = load i32, ptr %s0
  %t3288 = load i32, ptr %s5
  %t3289 = call i32 @dit_f5(i32 %t3287, i32 %t3288, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t3290 = add i32 0, 0
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3291 = add i32 0, 0
  %t3292 = load i32, ptr %s0
  %t3293 = load i32, ptr %s4
  %t3294 = call i32 @dit_f5(i32 %t3292, i32 %t3293, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  %t3295 = add i32 0, 0
  %t3296 = load i32, ptr %s0
  %t3297 = load i32, ptr %s6
  %t3298 = call i32 @dit_f5(i32 %t3296, i32 %t3297, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t3299 = add i32 0, 0
  %t3300 = load i32, ptr %s0
  %t3301 = load i32, ptr %s5
  %t3302 = call i32 @dit_f7(i32 %t3300, i32 %t3301, i32 0, i32 0)
  br label %Lend_3260
Lelse_3260:
  %t3303 = load i32, ptr %s2
  %t3304 = add i32 0, 108
  %t3305 = icmp eq i32 %t3303, %t3304
  %t3306 = zext i1 %t3305 to i32
  %t3307 = icmp ne i32 %t3306, 0
  br i1 %t3307, label %Lthen_3307, label %Lelse_3307
Lthen_3307:
  %t3308 = load i32, ptr %s0
  %t3309 = add i32 0, 0
  %t3310 = call i32 @dit_f1(i32 %t3308, i32 %t3309, i32 0, i32 0)
  store i32 %t3310, ptr %s5
  %t3311 = add i32 0, 0
  %t3312 = load i32, ptr %s0
  %t3313 = add i32 0, 1
  %t3314 = add i32 %t3312, 6
  %t3315 = call ptr @dit_ptr(i32 %t3314)
  store i32 %t3313, ptr %t3315, !tbaa !2
  %t3316 = add i32 0, 0
  %t3317 = load i32, ptr %s0
  %t3318 = load i32, ptr %s5
  %t3319 = call i32 @dit_f9(i32 %t3317, i32 %t3318, i32 0, i32 0)
  store i32 %t3319, ptr %s4
  %t3320 = add i32 0, 0
  %t3321 = load i32, ptr %s0
  %t3322 = load i32, ptr %s4
  %t3323 = call i32 @dit_f7(i32 %t3321, i32 %t3322, i32 0, i32 0)
  br label %Lend_3307
Lelse_3307:
  %t3324 = load i32, ptr %s2
  %t3325 = add i32 0, 100
  %t3326 = icmp eq i32 %t3324, %t3325
  %t3327 = zext i1 %t3326 to i32
  %t3328 = icmp ne i32 %t3327, 0
  br i1 %t3328, label %Lthen_3328, label %Lelse_3328
Lthen_3328:
  %t3329 = load i32, ptr %s0
  %t3330 = add i32 0, 0
  %t3331 = call i32 @dit_f1(i32 %t3329, i32 %t3330, i32 0, i32 0)
  store i32 %t3331, ptr %s5
  %t3332 = add i32 0, 0
  %t3333 = load i32, ptr %s0
  %t3334 = add i32 0, 1
  %t3335 = add i32 %t3333, 6
  %t3336 = call ptr @dit_ptr(i32 %t3335)
  store i32 %t3334, ptr %t3336, !tbaa !2
  %t3337 = add i32 0, 0
  %t3338 = load i32, ptr %s0
  %t3339 = load i32, ptr %s5
  %t3340 = call i32 @dit_f9(i32 %t3338, i32 %t3339, i32 0, i32 0)
  store i32 %t3340, ptr %s4
  %t3341 = add i32 0, 0
  %t3342 = load i32, ptr %s0
  %t3343 = load i32, ptr %s4
  %t3344 = call i32 @dit_f7(i32 %t3342, i32 %t3343, i32 0, i32 0)
  br label %Lend_3328
Lelse_3328:
  %t3345 = load i32, ptr %s2
  %t3346 = add i32 0, 107
  %t3347 = icmp eq i32 %t3345, %t3346
  %t3348 = zext i1 %t3347 to i32
  %t3349 = icmp ne i32 %t3348, 0
  br i1 %t3349, label %Lthen_3349, label %Lelse_3349
Lthen_3349:
  %t3350 = load i32, ptr %s0
  %t3351 = add i32 0, 0
  %t3352 = call i32 @dit_f3(i32 %t3350, i32 %t3351, i32 0, i32 0)
  store i32 %t3352, ptr %s4
  %t3353 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t3354 = add i32 0, 0
  %t3355 = load i32, ptr %s0
  %t3356 = load i32, ptr %s4
  %t3357 = call i32 @dit_f5(i32 %t3355, i32 %t3356, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 33)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 33)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 10)
  %t3358 = add i32 0, 0
  %t3359 = load i32, ptr %s0
  %t3360 = add i32 0, 0
  %t3361 = call i32 @dit_f1(i32 %t3359, i32 %t3360, i32 0, i32 0)
  store i32 %t3361, ptr %s3
  %t3362 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3363 = add i32 0, 0
  %t3364 = load i32, ptr %s0
  %t3365 = load i32, ptr %s4
  %t3366 = call i32 @dit_f5(i32 %t3364, i32 %t3365, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 10)
  %t3367 = add i32 0, 0
  %t3368 = load i32, ptr %s3
  br label %Lend_3349
Lelse_3349:
  %t3369 = load i32, ptr %s2
  %t3370 = add i32 0, 75
  %t3371 = icmp eq i32 %t3369, %t3370
  %t3372 = zext i1 %t3371 to i32
  %t3373 = icmp ne i32 %t3372, 0
  br i1 %t3373, label %Lthen_3373, label %Lelse_3373
Lthen_3373:
  %t3374 = load i32, ptr %s0
  %t3375 = add i32 0, 0
  %t3376 = call i32 @dit_f1(i32 %t3374, i32 %t3375, i32 0, i32 0)
  store i32 %t3376, ptr %s4
  %t3377 = add i32 0, 0
  %t3378 = load i32, ptr %s0
  %t3379 = add i32 0, 0
  %t3380 = call i32 @dit_f1(i32 %t3378, i32 %t3379, i32 0, i32 0)
  store i32 %t3380, ptr %s5
  %t3381 = add i32 0, 0
  %t3382 = load i32, ptr %s0
  %t3383 = add i32 0, 0
  %t3384 = call i32 @dit_f1(i32 %t3382, i32 %t3383, i32 0, i32 0)
  store i32 %t3384, ptr %s6
  %t3385 = add i32 0, 0
  %t3386 = load i32, ptr %s0
  %t3387 = add i32 0, 0
  %t3388 = call i32 @dit_f3(i32 %t3386, i32 %t3387, i32 0, i32 0)
  store i32 %t3388, ptr %s3
  %t3389 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t3390 = add i32 0, 0
  %t3391 = load i32, ptr %s0
  %t3392 = load i32, ptr %s3
  %t3393 = call i32 @dit_f5(i32 %t3391, i32 %t3392, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3394 = add i32 0, 0
  %t3395 = load i32, ptr %s0
  %t3396 = load i32, ptr %s4
  %t3397 = call i32 @dit_f5(i32 %t3395, i32 %t3396, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3398 = add i32 0, 0
  %t3399 = load i32, ptr %s0
  %t3400 = load i32, ptr %s5
  %t3401 = call i32 @dit_f5(i32 %t3399, i32 %t3400, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3402 = add i32 0, 0
  %t3403 = load i32, ptr %s0
  %t3404 = load i32, ptr %s6
  %t3405 = call i32 @dit_f5(i32 %t3403, i32 %t3404, i32 0, i32 0)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t3406 = add i32 0, 0
  %t3407 = load i32, ptr %s3
  br label %Lend_3373
Lelse_3373:
  %t3408 = load i32, ptr %s2
  %t3409 = add i32 0, 74
  %t3410 = icmp eq i32 %t3408, %t3409
  %t3411 = zext i1 %t3410 to i32
  %t3412 = icmp ne i32 %t3411, 0
  br i1 %t3412, label %Lthen_3412, label %Lelse_3412
Lthen_3412:
  %t3413 = load i32, ptr %s0
  %t3414 = add i32 0, 0
  %t3415 = call i32 @dit_f1(i32 %t3413, i32 %t3414, i32 0, i32 0)
  store i32 %t3415, ptr %s4
  %t3416 = add i32 0, 0
  %t3417 = load i32, ptr %s0
  %t3418 = add i32 0, 0
  %t3419 = call i32 @dit_f1(i32 %t3417, i32 %t3418, i32 0, i32 0)
  store i32 %t3419, ptr %s5
  %t3420 = add i32 0, 0
  %t3421 = load i32, ptr %s0
  %t3422 = add i32 0, 0
  %t3423 = call i32 @dit_f1(i32 %t3421, i32 %t3422, i32 0, i32 0)
  store i32 %t3423, ptr %s6
  %t3424 = add i32 0, 0
  %t3425 = load i32, ptr %s0
  %t3426 = add i32 0, 0
  %t3427 = call i32 @dit_f1(i32 %t3425, i32 %t3426, i32 0, i32 0)
  store i32 %t3427, ptr %s7
  %t3428 = add i32 0, 0
  %t3429 = load i32, ptr %s0
  %t3430 = add i32 0, 0
  %t3431 = call i32 @dit_f3(i32 %t3429, i32 %t3430, i32 0, i32 0)
  store i32 %t3431, ptr %s3
  %t3432 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t3433 = add i32 0, 0
  %t3434 = load i32, ptr %s0
  %t3435 = load i32, ptr %s3
  %t3436 = call i32 @dit_f5(i32 %t3434, i32 %t3435, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3437 = add i32 0, 0
  %t3438 = load i32, ptr %s0
  %t3439 = load i32, ptr %s4
  %t3440 = call i32 @dit_f5(i32 %t3438, i32 %t3439, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3441 = add i32 0, 0
  %t3442 = load i32, ptr %s0
  %t3443 = load i32, ptr %s5
  %t3444 = call i32 @dit_f5(i32 %t3442, i32 %t3443, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3445 = add i32 0, 0
  %t3446 = load i32, ptr %s0
  %t3447 = load i32, ptr %s6
  %t3448 = call i32 @dit_f5(i32 %t3446, i32 %t3447, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3449 = add i32 0, 0
  %t3450 = load i32, ptr %s0
  %t3451 = load i32, ptr %s7
  %t3452 = call i32 @dit_f5(i32 %t3450, i32 %t3451, i32 0, i32 0)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t3453 = add i32 0, 0
  %t3454 = load i32, ptr %s3
  br label %Lend_3412
Lelse_3412:
  %t3455 = load i32, ptr %s2
  %t3456 = add i32 0, 85
  %t3457 = icmp eq i32 %t3455, %t3456
  %t3458 = zext i1 %t3457 to i32
  %t3459 = icmp ne i32 %t3458, 0
  br i1 %t3459, label %Lthen_3459, label %Lelse_3459
Lthen_3459:
  %t3460 = load i32, ptr %s0
  %t3461 = add i32 0, 0
  %t3462 = call i32 @dit_f1(i32 %t3460, i32 %t3461, i32 0, i32 0)
  store i32 %t3462, ptr %s4
  %t3463 = add i32 0, 0
  %t3464 = load i32, ptr %s0
  %t3465 = add i32 0, 0
  %t3466 = call i32 @dit_f1(i32 %t3464, i32 %t3465, i32 0, i32 0)
  store i32 %t3466, ptr %s5
  %t3467 = add i32 0, 0
  %t3468 = load i32, ptr %s0
  %t3469 = add i32 0, 0
  %t3470 = call i32 @dit_f1(i32 %t3468, i32 %t3469, i32 0, i32 0)
  store i32 %t3470, ptr %s6
  %t3471 = add i32 0, 0
  %t3472 = load i32, ptr %s0
  %t3473 = add i32 0, 0
  %t3474 = call i32 @dit_f1(i32 %t3472, i32 %t3473, i32 0, i32 0)
  store i32 %t3474, ptr %s7
  %t3475 = add i32 0, 0
  %t3476 = load i32, ptr %s0
  %t3477 = add i32 0, 0
  %t3478 = call i32 @dit_f3(i32 %t3476, i32 %t3477, i32 0, i32 0)
  store i32 %t3478, ptr %s3
  %t3479 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t3480 = add i32 0, 0
  %t3481 = load i32, ptr %s0
  %t3482 = load i32, ptr %s3
  %t3483 = call i32 @dit_f5(i32 %t3481, i32 %t3482, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 56)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3484 = add i32 0, 0
  %t3485 = load i32, ptr %s0
  %t3486 = load i32, ptr %s4
  %t3487 = call i32 @dit_f5(i32 %t3485, i32 %t3486, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3488 = add i32 0, 0
  %t3489 = load i32, ptr %s0
  %t3490 = load i32, ptr %s5
  %t3491 = call i32 @dit_f5(i32 %t3489, i32 %t3490, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3492 = add i32 0, 0
  %t3493 = load i32, ptr %s0
  %t3494 = load i32, ptr %s6
  %t3495 = call i32 @dit_f5(i32 %t3493, i32 %t3494, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3496 = add i32 0, 0
  %t3497 = load i32, ptr %s0
  %t3498 = load i32, ptr %s7
  %t3499 = call i32 @dit_f5(i32 %t3497, i32 %t3498, i32 0, i32 0)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t3500 = add i32 0, 0
  %t3501 = load i32, ptr %s3
  br label %Lend_3459
Lelse_3459:
  %t3502 = load i32, ptr %s2
  %t3503 = add i32 0, 99
  %t3504 = icmp eq i32 %t3502, %t3503
  %t3505 = zext i1 %t3504 to i32
  %t3506 = icmp ne i32 %t3505, 0
  br i1 %t3506, label %Lthen_3506, label %Lelse_3506
Lthen_3506:
  %t3507 = add i32 0, 0
  store i32 %t3507, ptr %s4
  %t3508 = add i32 0, 0
  br label %Lwc_3509
Lwc_3509:
  %t3510 = load i32, ptr %s0
  %t3511 = add i32 %t3510, 1
  %t3512 = call ptr @dit_ptr(i32 %t3511)
  %t3513 = load i32, ptr %t3512, !tbaa !2
  %t3514 = load i32, ptr %s0
  %t3515 = add i32 %t3514, 2
  %t3516 = call ptr @dit_ptr(i32 %t3515)
  %t3517 = load i32, ptr %t3516, !tbaa !2
  %t3518 = icmp slt i32 %t3513, %t3517
  %t3519 = zext i1 %t3518 to i32
  %t3520 = icmp ne i32 %t3519, 0
  br i1 %t3520, label %Lthen_3520, label %Lelse_3520
Lthen_3520:
  %t3521 = load i32, ptr %s0
  %t3522 = call ptr @dit_ptr(i32 %t3521)
  %t3523 = load i32, ptr %t3522, !tbaa !2
  %t3524 = load i32, ptr %s0
  %t3525 = add i32 %t3524, 1
  %t3526 = call ptr @dit_ptr(i32 %t3525)
  %t3527 = load i32, ptr %t3526, !tbaa !2
  %t3528 = add i32 %t3523, 2
  %t3529 = call ptr @dit_ptr(i32 %t3528)
  %t3530 = load i32, ptr %t3529, !tbaa !2
  %t3531 = add i32 %t3530, %t3527
  %t3532 = call ptr @dit_ptr(i32 %t3531)
  %t3533 = load i32, ptr %t3532, !tbaa !2
  %t3534 = add i32 0, 47
  %t3535 = icmp sgt i32 %t3533, %t3534
  %t3536 = zext i1 %t3535 to i32
  %t3537 = icmp ne i32 %t3536, 0
  br i1 %t3537, label %Lthen_3537, label %Lelse_3537
Lthen_3537:
  %t3538 = load i32, ptr %s0
  %t3539 = call ptr @dit_ptr(i32 %t3538)
  %t3540 = load i32, ptr %t3539, !tbaa !2
  %t3541 = load i32, ptr %s0
  %t3542 = add i32 %t3541, 1
  %t3543 = call ptr @dit_ptr(i32 %t3542)
  %t3544 = load i32, ptr %t3543, !tbaa !2
  %t3545 = add i32 %t3540, 2
  %t3546 = call ptr @dit_ptr(i32 %t3545)
  %t3547 = load i32, ptr %t3546, !tbaa !2
  %t3548 = add i32 %t3547, %t3544
  %t3549 = call ptr @dit_ptr(i32 %t3548)
  %t3550 = load i32, ptr %t3549, !tbaa !2
  %t3551 = add i32 0, 58
  %t3552 = icmp slt i32 %t3550, %t3551
  %t3553 = zext i1 %t3552 to i32
  br label %Lend_3537
Lelse_3537:
  %t3554 = add i32 0, 0
  %t3555 = add i32 0, 1
  %t3556 = icmp eq i32 %t3554, %t3555
  %t3557 = zext i1 %t3556 to i32
  br label %Lend_3537
Lend_3537:
  %t3558 = phi i32 [ %t3553, %Lthen_3537 ], [ %t3557, %Lelse_3537 ]
  br label %Lend_3520
Lelse_3520:
  %t3559 = add i32 0, 0
  %t3560 = add i32 0, 1
  %t3561 = icmp eq i32 %t3559, %t3560
  %t3562 = zext i1 %t3561 to i32
  br label %Lend_3520
Lend_3520:
  %t3563 = phi i32 [ %t3558, %Lend_3537 ], [ %t3562, %Lelse_3520 ]
  %t3564 = icmp ne i32 %t3563, 0
  br i1 %t3564, label %Lwb_3509, label %Lwe_3509
Lwb_3509:
  %t3565 = load i32, ptr %s4
  %t3566 = add i32 0, 10
  %t3567 = mul i32 %t3565, %t3566
  %t3568 = load i32, ptr %s0
  %t3569 = call ptr @dit_ptr(i32 %t3568)
  %t3570 = load i32, ptr %t3569, !tbaa !2
  %t3571 = load i32, ptr %s0
  %t3572 = add i32 %t3571, 1
  %t3573 = call ptr @dit_ptr(i32 %t3572)
  %t3574 = load i32, ptr %t3573, !tbaa !2
  %t3575 = add i32 %t3570, 2
  %t3576 = call ptr @dit_ptr(i32 %t3575)
  %t3577 = load i32, ptr %t3576, !tbaa !2
  %t3578 = add i32 %t3577, %t3574
  %t3579 = call ptr @dit_ptr(i32 %t3578)
  %t3580 = load i32, ptr %t3579, !tbaa !2
  %t3581 = add i32 0, 48
  %t3582 = sub i32 %t3580, %t3581
  %t3583 = add i32 %t3567, %t3582
  store i32 %t3583, ptr %s4
  %t3584 = add i32 0, 0
  %t3585 = load i32, ptr %s0
  %t3586 = load i32, ptr %s0
  %t3587 = add i32 %t3586, 1
  %t3588 = call ptr @dit_ptr(i32 %t3587)
  %t3589 = load i32, ptr %t3588, !tbaa !2
  %t3590 = add i32 0, 1
  %t3591 = add i32 %t3589, %t3590
  %t3592 = add i32 %t3585, 1
  %t3593 = call ptr @dit_ptr(i32 %t3592)
  store i32 %t3591, ptr %t3593, !tbaa !2
  %t3594 = add i32 0, 0
  br label %Lwc_3509
Lwe_3509:
  %t3595 = add i32 0, 0
  %t3596 = load i32, ptr %s4
  %t3597 = add i32 0, 4096
  %t3598 = icmp slt i32 %t3596, %t3597
  %t3599 = zext i1 %t3598 to i32
  %t3600 = icmp ne i32 %t3599, 0
  br i1 %t3600, label %Lthen_3600, label %Lelse_3600
Lthen_3600:
  %t3601 = load i32, ptr %s4
  %t3602 = call ptr @dit_ptr(i32 %t3601)
  %t3603 = load i32, ptr %t3602, !tbaa !2
  br label %Lend_3600
Lelse_3600:
  %t3604 = add i32 0, 2
  br label %Lend_3600
Lend_3600:
  %t3605 = phi i32 [ %t3603, %Lthen_3600 ], [ %t3604, %Lelse_3600 ]
  store i32 %t3605, ptr %s2
  %t3606 = add i32 0, 0
  %t3607 = load i32, ptr %s2
  %t3608 = add i32 0, 0
  %t3609 = icmp sgt i32 %t3607, %t3608
  %t3610 = zext i1 %t3609 to i32
  %t3611 = icmp ne i32 %t3610, 0
  br i1 %t3611, label %Lthen_3611, label %Lelse_3611
Lthen_3611:
  %t3612 = load i32, ptr %s0
  %t3613 = add i32 0, 0
  %t3614 = call i32 @dit_f1(i32 %t3612, i32 %t3613, i32 0, i32 0)
  br label %Lend_3611
Lelse_3611:
  %t3615 = add i32 0, -1
  br label %Lend_3611
Lend_3611:
  %t3616 = phi i32 [ %t3614, %Lthen_3611 ], [ %t3615, %Lelse_3611 ]
  store i32 %t3616, ptr %s1
  %t3617 = add i32 0, 0
  %t3618 = load i32, ptr %s2
  %t3619 = add i32 0, 1
  %t3620 = icmp sgt i32 %t3618, %t3619
  %t3621 = zext i1 %t3620 to i32
  %t3622 = icmp ne i32 %t3621, 0
  br i1 %t3622, label %Lthen_3622, label %Lelse_3622
Lthen_3622:
  %t3623 = load i32, ptr %s0
  %t3624 = add i32 0, 0
  %t3625 = call i32 @dit_f1(i32 %t3623, i32 %t3624, i32 0, i32 0)
  br label %Lend_3622
Lelse_3622:
  %t3626 = add i32 0, -1
  br label %Lend_3622
Lend_3622:
  %t3627 = phi i32 [ %t3625, %Lthen_3622 ], [ %t3626, %Lelse_3622 ]
  store i32 %t3627, ptr %s5
  %t3628 = add i32 0, 0
  %t3629 = load i32, ptr %s2
  %t3630 = add i32 0, 2
  %t3631 = icmp sgt i32 %t3629, %t3630
  %t3632 = zext i1 %t3631 to i32
  %t3633 = icmp ne i32 %t3632, 0
  br i1 %t3633, label %Lthen_3633, label %Lelse_3633
Lthen_3633:
  %t3634 = load i32, ptr %s0
  %t3635 = add i32 0, 0
  %t3636 = call i32 @dit_f1(i32 %t3634, i32 %t3635, i32 0, i32 0)
  br label %Lend_3633
Lelse_3633:
  %t3637 = add i32 0, -1
  br label %Lend_3633
Lend_3633:
  %t3638 = phi i32 [ %t3636, %Lthen_3633 ], [ %t3637, %Lelse_3633 ]
  store i32 %t3638, ptr %s6
  %t3639 = add i32 0, 0
  %t3640 = load i32, ptr %s2
  %t3641 = add i32 0, 3
  %t3642 = icmp sgt i32 %t3640, %t3641
  %t3643 = zext i1 %t3642 to i32
  %t3644 = icmp ne i32 %t3643, 0
  br i1 %t3644, label %Lthen_3644, label %Lelse_3644
Lthen_3644:
  %t3645 = load i32, ptr %s0
  %t3646 = add i32 0, 0
  %t3647 = call i32 @dit_f1(i32 %t3645, i32 %t3646, i32 0, i32 0)
  br label %Lend_3644
Lelse_3644:
  %t3648 = add i32 0, -1
  br label %Lend_3644
Lend_3644:
  %t3649 = phi i32 [ %t3647, %Lthen_3644 ], [ %t3648, %Lelse_3644 ]
  store i32 %t3649, ptr %s7
  %t3650 = add i32 0, 0
  %t3651 = load i32, ptr %s0
  %t3652 = add i32 0, 0
  %t3653 = call i32 @dit_f3(i32 %t3651, i32 %t3652, i32 0, i32 0)
  store i32 %t3653, ptr %s3
  %t3654 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t3655 = add i32 0, 0
  %t3656 = load i32, ptr %s0
  %t3657 = load i32, ptr %s3
  %t3658 = call i32 @dit_f5(i32 %t3656, i32 %t3657, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 102)
  %t3659 = add i32 0, 0
  %t3660 = load i32, ptr %s0
  %t3661 = load i32, ptr %s4
  %t3662 = call i32 @dit_f2(i32 %t3660, i32 %t3661, i32 0, i32 0)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3663 = add i32 0, 0
  %t3664 = load i32, ptr %s1
  %t3665 = add i32 0, 0
  %t3666 = icmp slt i32 %t3664, %t3665
  %t3667 = zext i1 %t3666 to i32
  %t3668 = icmp ne i32 %t3667, 0
  br i1 %t3668, label %Lthen_3668, label %Lelse_3668
Lthen_3668:
  call i32 @putchar(i32 48)
  %t3669 = add i32 0, 0
  br label %Lend_3668
Lelse_3668:
  %t3670 = load i32, ptr %s0
  %t3671 = load i32, ptr %s1
  %t3672 = call i32 @dit_f5(i32 %t3670, i32 %t3671, i32 0, i32 0)
  br label %Lend_3668
Lend_3668:
  %t3673 = phi i32 [ %t3669, %Lthen_3668 ], [ %t3672, %Lelse_3668 ]
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3674 = add i32 0, 0
  %t3675 = load i32, ptr %s5
  %t3676 = add i32 0, 0
  %t3677 = icmp slt i32 %t3675, %t3676
  %t3678 = zext i1 %t3677 to i32
  %t3679 = icmp ne i32 %t3678, 0
  br i1 %t3679, label %Lthen_3679, label %Lelse_3679
Lthen_3679:
  call i32 @putchar(i32 48)
  %t3680 = add i32 0, 0
  br label %Lend_3679
Lelse_3679:
  %t3681 = load i32, ptr %s0
  %t3682 = load i32, ptr %s5
  %t3683 = call i32 @dit_f5(i32 %t3681, i32 %t3682, i32 0, i32 0)
  br label %Lend_3679
Lend_3679:
  %t3684 = phi i32 [ %t3680, %Lthen_3679 ], [ %t3683, %Lelse_3679 ]
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3685 = add i32 0, 0
  %t3686 = load i32, ptr %s6
  %t3687 = add i32 0, 0
  %t3688 = icmp slt i32 %t3686, %t3687
  %t3689 = zext i1 %t3688 to i32
  %t3690 = icmp ne i32 %t3689, 0
  br i1 %t3690, label %Lthen_3690, label %Lelse_3690
Lthen_3690:
  call i32 @putchar(i32 48)
  %t3691 = add i32 0, 0
  br label %Lend_3690
Lelse_3690:
  %t3692 = load i32, ptr %s0
  %t3693 = load i32, ptr %s6
  %t3694 = call i32 @dit_f5(i32 %t3692, i32 %t3693, i32 0, i32 0)
  br label %Lend_3690
Lend_3690:
  %t3695 = phi i32 [ %t3691, %Lthen_3690 ], [ %t3694, %Lelse_3690 ]
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3696 = add i32 0, 0
  %t3697 = load i32, ptr %s7
  %t3698 = add i32 0, 0
  %t3699 = icmp slt i32 %t3697, %t3698
  %t3700 = zext i1 %t3699 to i32
  %t3701 = icmp ne i32 %t3700, 0
  br i1 %t3701, label %Lthen_3701, label %Lelse_3701
Lthen_3701:
  call i32 @putchar(i32 48)
  %t3702 = add i32 0, 0
  br label %Lend_3701
Lelse_3701:
  %t3703 = load i32, ptr %s0
  %t3704 = load i32, ptr %s7
  %t3705 = call i32 @dit_f5(i32 %t3703, i32 %t3704, i32 0, i32 0)
  br label %Lend_3701
Lend_3701:
  %t3706 = phi i32 [ %t3702, %Lthen_3701 ], [ %t3705, %Lelse_3701 ]
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t3707 = add i32 0, 0
  %t3708 = load i32, ptr %s3
  br label %Lend_3506
Lelse_3506:
  %t3709 = add i32 0, 0
  store i32 %t3709, ptr %s4
  %t3710 = add i32 0, 0
  %t3711 = load i32, ptr %s0
  %t3712 = add i32 %t3711, 1
  %t3713 = call ptr @dit_ptr(i32 %t3712)
  %t3714 = load i32, ptr %t3713, !tbaa !2
  %t3715 = load i32, ptr %s0
  %t3716 = add i32 %t3715, 2
  %t3717 = call ptr @dit_ptr(i32 %t3716)
  %t3718 = load i32, ptr %t3717, !tbaa !2
  %t3719 = icmp slt i32 %t3714, %t3718
  %t3720 = zext i1 %t3719 to i32
  %t3721 = icmp ne i32 %t3720, 0
  br i1 %t3721, label %Lthen_3721, label %Lelse_3721
Lthen_3721:
  %t3722 = load i32, ptr %s0
  %t3723 = call ptr @dit_ptr(i32 %t3722)
  %t3724 = load i32, ptr %t3723, !tbaa !2
  %t3725 = load i32, ptr %s0
  %t3726 = add i32 %t3725, 1
  %t3727 = call ptr @dit_ptr(i32 %t3726)
  %t3728 = load i32, ptr %t3727, !tbaa !2
  %t3729 = add i32 %t3724, 2
  %t3730 = call ptr @dit_ptr(i32 %t3729)
  %t3731 = load i32, ptr %t3730, !tbaa !2
  %t3732 = add i32 %t3731, %t3728
  %t3733 = call ptr @dit_ptr(i32 %t3732)
  %t3734 = load i32, ptr %t3733, !tbaa !2
  %t3735 = add i32 0, 63
  %t3736 = icmp eq i32 %t3734, %t3735
  %t3737 = zext i1 %t3736 to i32
  %t3738 = icmp ne i32 %t3737, 0
  br i1 %t3738, label %Lthen_3738, label %Lelse_3738
Lthen_3738:
  %t3739 = add i32 0, 1
  store i32 %t3739, ptr %s4
  %t3740 = add i32 0, 0
  %t3741 = load i32, ptr %s0
  %t3742 = load i32, ptr %s0
  %t3743 = add i32 %t3742, 1
  %t3744 = call ptr @dit_ptr(i32 %t3743)
  %t3745 = load i32, ptr %t3744, !tbaa !2
  %t3746 = add i32 0, 1
  %t3747 = add i32 %t3745, %t3746
  %t3748 = add i32 %t3741, 1
  %t3749 = call ptr @dit_ptr(i32 %t3748)
  store i32 %t3747, ptr %t3749, !tbaa !2
  %t3750 = add i32 0, 0
  br label %Lend_3738
Lelse_3738:
  %t3751 = add i32 0, 0
  store i32 %t3751, ptr %s4
  %t3752 = add i32 0, 0
  br label %Lend_3738
Lend_3738:
  %t3753 = phi i32 [ %t3750, %Lthen_3738 ], [ %t3752, %Lelse_3738 ]
  br label %Lend_3721
Lelse_3721:
  %t3754 = add i32 0, 0
  store i32 %t3754, ptr %s4
  %t3755 = add i32 0, 0
  br label %Lend_3721
Lend_3721:
  %t3756 = phi i32 [ %t3753, %Lend_3738 ], [ %t3755, %Lelse_3721 ]
  %t3757 = load i32, ptr %s0
  %t3758 = add i32 0, 0
  %t3759 = call i32 @dit_f1(i32 %t3757, i32 %t3758, i32 0, i32 0)
  store i32 %t3759, ptr %s5
  %t3760 = add i32 0, 0
  %t3761 = load i32, ptr %s0
  %t3762 = add i32 0, 0
  %t3763 = call i32 @dit_f1(i32 %t3761, i32 %t3762, i32 0, i32 0)
  store i32 %t3763, ptr %s6
  %t3764 = add i32 0, 0
  %t3765 = load i32, ptr %s0
  %t3766 = add i32 0, 0
  %t3767 = call i32 @dit_f3(i32 %t3765, i32 %t3766, i32 0, i32 0)
  store i32 %t3767, ptr %s3
  %t3768 = add i32 0, 0
  %t3769 = load i32, ptr %s4
  %t3770 = add i32 0, 1
  %t3771 = icmp eq i32 %t3769, %t3770
  %t3772 = zext i1 %t3771 to i32
  %t3773 = icmp ne i32 %t3772, 0
  br i1 %t3773, label %Lthen_3773, label %Lelse_3773
Lthen_3773:
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t3774 = add i32 0, 0
  %t3775 = load i32, ptr %s0
  %t3776 = load i32, ptr %s3
  %t3777 = call i32 @dit_f5(i32 %t3775, i32 %t3776, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t3778 = add i32 0, 0
  %t3779 = load i32, ptr %s2
  %t3780 = add i32 0, 43
  %t3781 = icmp eq i32 %t3779, %t3780
  %t3782 = zext i1 %t3781 to i32
  %t3783 = icmp ne i32 %t3782, 0
  br i1 %t3783, label %Lthen_3783, label %Lelse_3783
Lthen_3783:
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3784 = add i32 0, 0
  br label %Lend_3783
Lelse_3783:
  %t3785 = load i32, ptr %s2
  %t3786 = add i32 0, 45
  %t3787 = icmp eq i32 %t3785, %t3786
  %t3788 = zext i1 %t3787 to i32
  %t3789 = icmp ne i32 %t3788, 0
  br i1 %t3789, label %Lthen_3789, label %Lelse_3789
Lthen_3789:
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3790 = add i32 0, 0
  br label %Lend_3789
Lelse_3789:
  %t3791 = load i32, ptr %s2
  %t3792 = add i32 0, 42
  %t3793 = icmp eq i32 %t3791, %t3792
  %t3794 = zext i1 %t3793 to i32
  %t3795 = icmp ne i32 %t3794, 0
  br i1 %t3795, label %Lthen_3795, label %Lelse_3795
Lthen_3795:
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3796 = add i32 0, 0
  br label %Lend_3795
Lelse_3795:
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3797 = add i32 0, 0
  br label %Lend_3795
Lend_3795:
  %t3798 = phi i32 [ %t3796, %Lthen_3795 ], [ %t3797, %Lelse_3795 ]
  br label %Lend_3789
Lend_3789:
  %t3799 = phi i32 [ %t3790, %Lthen_3789 ], [ %t3798, %Lend_3795 ]
  br label %Lend_3783
Lend_3783:
  %t3800 = phi i32 [ %t3784, %Lthen_3783 ], [ %t3799, %Lend_3789 ]
  %t3801 = load i32, ptr %s0
  %t3802 = load i32, ptr %s5
  %t3803 = call i32 @dit_f5(i32 %t3801, i32 %t3802, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3804 = add i32 0, 0
  %t3805 = load i32, ptr %s0
  %t3806 = load i32, ptr %s6
  %t3807 = call i32 @dit_f5(i32 %t3805, i32 %t3806, i32 0, i32 0)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t3808 = add i32 0, 0
  %t3809 = load i32, ptr %s3
  br label %Lend_3773
Lelse_3773:
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t3810 = add i32 0, 0
  %t3811 = load i32, ptr %s0
  %t3812 = load i32, ptr %s3
  %t3813 = call i32 @dit_f5(i32 %t3811, i32 %t3812, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t3814 = add i32 0, 0
  %t3815 = load i32, ptr %s2
  %t3816 = add i32 0, 43
  %t3817 = icmp eq i32 %t3815, %t3816
  %t3818 = zext i1 %t3817 to i32
  %t3819 = icmp ne i32 %t3818, 0
  br i1 %t3819, label %Lthen_3819, label %Lelse_3819
Lthen_3819:
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3820 = add i32 0, 0
  br label %Lend_3819
Lelse_3819:
  %t3821 = load i32, ptr %s2
  %t3822 = add i32 0, 45
  %t3823 = icmp eq i32 %t3821, %t3822
  %t3824 = zext i1 %t3823 to i32
  %t3825 = icmp ne i32 %t3824, 0
  br i1 %t3825, label %Lthen_3825, label %Lelse_3825
Lthen_3825:
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3826 = add i32 0, 0
  br label %Lend_3825
Lelse_3825:
  %t3827 = load i32, ptr %s2
  %t3828 = add i32 0, 42
  %t3829 = icmp eq i32 %t3827, %t3828
  %t3830 = zext i1 %t3829 to i32
  %t3831 = icmp ne i32 %t3830, 0
  br i1 %t3831, label %Lthen_3831, label %Lelse_3831
Lthen_3831:
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3832 = add i32 0, 0
  br label %Lend_3831
Lelse_3831:
  %t3833 = load i32, ptr %s2
  %t3834 = add i32 0, 47
  %t3835 = icmp eq i32 %t3833, %t3834
  %t3836 = zext i1 %t3835 to i32
  %t3837 = icmp ne i32 %t3836, 0
  br i1 %t3837, label %Lthen_3837, label %Lelse_3837
Lthen_3837:
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3838 = add i32 0, 0
  br label %Lend_3837
Lelse_3837:
  %t3839 = load i32, ptr %s2
  %t3840 = add i32 0, 37
  %t3841 = icmp eq i32 %t3839, %t3840
  %t3842 = zext i1 %t3841 to i32
  %t3843 = icmp ne i32 %t3842, 0
  br i1 %t3843, label %Lthen_3843, label %Lelse_3843
Lthen_3843:
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3844 = add i32 0, 0
  br label %Lend_3843
Lelse_3843:
  %t3845 = load i32, ptr %s2
  %t3846 = add i32 0, 38
  %t3847 = icmp eq i32 %t3845, %t3846
  %t3848 = zext i1 %t3847 to i32
  %t3849 = icmp ne i32 %t3848, 0
  br i1 %t3849, label %Lthen_3849, label %Lelse_3849
Lthen_3849:
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3850 = add i32 0, 0
  br label %Lend_3849
Lelse_3849:
  %t3851 = load i32, ptr %s2
  %t3852 = add i32 0, 124
  %t3853 = icmp eq i32 %t3851, %t3852
  %t3854 = zext i1 %t3853 to i32
  %t3855 = icmp ne i32 %t3854, 0
  br i1 %t3855, label %Lthen_3855, label %Lelse_3855
Lthen_3855:
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3856 = add i32 0, 0
  br label %Lend_3855
Lelse_3855:
  %t3857 = load i32, ptr %s2
  %t3858 = add i32 0, 88
  %t3859 = icmp eq i32 %t3857, %t3858
  %t3860 = zext i1 %t3859 to i32
  %t3861 = icmp ne i32 %t3860, 0
  br i1 %t3861, label %Lthen_3861, label %Lelse_3861
Lthen_3861:
  call i32 @putchar(i32 120)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3862 = add i32 0, 0
  br label %Lend_3861
Lelse_3861:
  %t3863 = load i32, ptr %s2
  %t3864 = add i32 0, 106
  %t3865 = icmp eq i32 %t3863, %t3864
  %t3866 = zext i1 %t3865 to i32
  %t3867 = icmp ne i32 %t3866, 0
  br i1 %t3867, label %Lthen_3867, label %Lelse_3867
Lthen_3867:
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3868 = add i32 0, 0
  br label %Lend_3867
Lelse_3867:
  %t3869 = load i32, ptr %s2
  %t3870 = add i32 0, 121
  %t3871 = icmp eq i32 %t3869, %t3870
  %t3872 = zext i1 %t3871 to i32
  %t3873 = icmp ne i32 %t3872, 0
  br i1 %t3873, label %Lthen_3873, label %Lelse_3873
Lthen_3873:
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3874 = add i32 0, 0
  br label %Lend_3873
Lelse_3873:
  %t3875 = load i32, ptr %s2
  %t3876 = add i32 0, 122
  %t3877 = icmp eq i32 %t3875, %t3876
  %t3878 = zext i1 %t3877 to i32
  %t3879 = icmp ne i32 %t3878, 0
  br i1 %t3879, label %Lthen_3879, label %Lelse_3879
Lthen_3879:
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3880 = add i32 0, 0
  br label %Lend_3879
Lelse_3879:
  %t3881 = load i32, ptr %s2
  %t3882 = add i32 0, 104
  %t3883 = icmp eq i32 %t3881, %t3882
  %t3884 = zext i1 %t3883 to i32
  %t3885 = icmp ne i32 %t3884, 0
  br i1 %t3885, label %Lthen_3885, label %Lelse_3885
Lthen_3885:
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3886 = add i32 0, 0
  br label %Lend_3885
Lelse_3885:
  %t3887 = load i32, ptr %s2
  %t3888 = add i32 0, 65
  %t3889 = icmp eq i32 %t3887, %t3888
  %t3890 = zext i1 %t3889 to i32
  %t3891 = icmp ne i32 %t3890, 0
  br i1 %t3891, label %Lthen_3891, label %Lelse_3891
Lthen_3891:
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3892 = add i32 0, 0
  br label %Lend_3891
Lelse_3891:
  %t3893 = load i32, ptr %s2
  %t3894 = add i32 0, 97
  %t3895 = icmp eq i32 %t3893, %t3894
  %t3896 = zext i1 %t3895 to i32
  %t3897 = icmp ne i32 %t3896, 0
  br i1 %t3897, label %Lthen_3897, label %Lelse_3897
Lthen_3897:
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3898 = add i32 0, 0
  br label %Lend_3897
Lelse_3897:
  %t3899 = load i32, ptr %s2
  %t3900 = add i32 0, 117
  %t3901 = icmp eq i32 %t3899, %t3900
  %t3902 = zext i1 %t3901 to i32
  %t3903 = icmp ne i32 %t3902, 0
  br i1 %t3903, label %Lthen_3903, label %Lelse_3903
Lthen_3903:
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3904 = add i32 0, 0
  br label %Lend_3903
Lelse_3903:
  %t3905 = load i32, ptr %s2
  %t3906 = add i32 0, 61
  %t3907 = icmp eq i32 %t3905, %t3906
  %t3908 = zext i1 %t3907 to i32
  %t3909 = icmp ne i32 %t3908, 0
  br i1 %t3909, label %Lthen_3909, label %Lelse_3909
Lthen_3909:
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 113)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3910 = add i32 0, 0
  br label %Lend_3909
Lelse_3909:
  %t3911 = load i32, ptr %s2
  %t3912 = add i32 0, 33
  %t3913 = icmp eq i32 %t3911, %t3912
  %t3914 = zext i1 %t3913 to i32
  %t3915 = icmp ne i32 %t3914, 0
  br i1 %t3915, label %Lthen_3915, label %Lelse_3915
Lthen_3915:
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3916 = add i32 0, 0
  br label %Lend_3915
Lelse_3915:
  %t3917 = load i32, ptr %s2
  %t3918 = add i32 0, 60
  %t3919 = icmp eq i32 %t3917, %t3918
  %t3920 = zext i1 %t3919 to i32
  %t3921 = icmp ne i32 %t3920, 0
  br i1 %t3921, label %Lthen_3921, label %Lelse_3921
Lthen_3921:
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3922 = add i32 0, 0
  br label %Lend_3921
Lelse_3921:
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3923 = add i32 0, 0
  br label %Lend_3921
Lend_3921:
  %t3924 = phi i32 [ %t3922, %Lthen_3921 ], [ %t3923, %Lelse_3921 ]
  br label %Lend_3915
Lend_3915:
  %t3925 = phi i32 [ %t3916, %Lthen_3915 ], [ %t3924, %Lend_3921 ]
  br label %Lend_3909
Lend_3909:
  %t3926 = phi i32 [ %t3910, %Lthen_3909 ], [ %t3925, %Lend_3915 ]
  br label %Lend_3903
Lend_3903:
  %t3927 = phi i32 [ %t3904, %Lthen_3903 ], [ %t3926, %Lend_3909 ]
  br label %Lend_3897
Lend_3897:
  %t3928 = phi i32 [ %t3898, %Lthen_3897 ], [ %t3927, %Lend_3903 ]
  br label %Lend_3891
Lend_3891:
  %t3929 = phi i32 [ %t3892, %Lthen_3891 ], [ %t3928, %Lend_3897 ]
  br label %Lend_3885
Lend_3885:
  %t3930 = phi i32 [ %t3886, %Lthen_3885 ], [ %t3929, %Lend_3891 ]
  br label %Lend_3879
Lend_3879:
  %t3931 = phi i32 [ %t3880, %Lthen_3879 ], [ %t3930, %Lend_3885 ]
  br label %Lend_3873
Lend_3873:
  %t3932 = phi i32 [ %t3874, %Lthen_3873 ], [ %t3931, %Lend_3879 ]
  br label %Lend_3867
Lend_3867:
  %t3933 = phi i32 [ %t3868, %Lthen_3867 ], [ %t3932, %Lend_3873 ]
  br label %Lend_3861
Lend_3861:
  %t3934 = phi i32 [ %t3862, %Lthen_3861 ], [ %t3933, %Lend_3867 ]
  br label %Lend_3855
Lend_3855:
  %t3935 = phi i32 [ %t3856, %Lthen_3855 ], [ %t3934, %Lend_3861 ]
  br label %Lend_3849
Lend_3849:
  %t3936 = phi i32 [ %t3850, %Lthen_3849 ], [ %t3935, %Lend_3855 ]
  br label %Lend_3843
Lend_3843:
  %t3937 = phi i32 [ %t3844, %Lthen_3843 ], [ %t3936, %Lend_3849 ]
  br label %Lend_3837
Lend_3837:
  %t3938 = phi i32 [ %t3838, %Lthen_3837 ], [ %t3937, %Lend_3843 ]
  br label %Lend_3831
Lend_3831:
  %t3939 = phi i32 [ %t3832, %Lthen_3831 ], [ %t3938, %Lend_3837 ]
  br label %Lend_3825
Lend_3825:
  %t3940 = phi i32 [ %t3826, %Lthen_3825 ], [ %t3939, %Lend_3831 ]
  br label %Lend_3819
Lend_3819:
  %t3941 = phi i32 [ %t3820, %Lthen_3819 ], [ %t3940, %Lend_3825 ]
  %t3942 = load i32, ptr %s0
  %t3943 = load i32, ptr %s5
  %t3944 = call i32 @dit_f5(i32 %t3942, i32 %t3943, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  %t3945 = add i32 0, 0
  %t3946 = load i32, ptr %s0
  %t3947 = load i32, ptr %s6
  %t3948 = call i32 @dit_f5(i32 %t3946, i32 %t3947, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t3949 = add i32 0, 0
  %t3950 = load i32, ptr %s2
  %t3951 = add i32 0, 61
  %t3952 = icmp eq i32 %t3950, %t3951
  %t3953 = zext i1 %t3952 to i32
  %t3954 = icmp ne i32 %t3953, 0
  br i1 %t3954, label %Lthen_3954, label %Lelse_3954
Lthen_3954:
  %t3955 = add i32 0, 1
  %t3956 = add i32 0, 1
  %t3957 = icmp eq i32 %t3955, %t3956
  %t3958 = zext i1 %t3957 to i32
  br label %Lend_3954
Lelse_3954:
  %t3959 = load i32, ptr %s2
  %t3960 = add i32 0, 33
  %t3961 = icmp eq i32 %t3959, %t3960
  %t3962 = zext i1 %t3961 to i32
  %t3963 = icmp ne i32 %t3962, 0
  br i1 %t3963, label %Lthen_3963, label %Lelse_3963
Lthen_3963:
  %t3964 = add i32 0, 1
  %t3965 = add i32 0, 1
  %t3966 = icmp eq i32 %t3964, %t3965
  %t3967 = zext i1 %t3966 to i32
  br label %Lend_3963
Lelse_3963:
  %t3968 = load i32, ptr %s2
  %t3969 = add i32 0, 60
  %t3970 = icmp eq i32 %t3968, %t3969
  %t3971 = zext i1 %t3970 to i32
  %t3972 = icmp ne i32 %t3971, 0
  br i1 %t3972, label %Lthen_3972, label %Lelse_3972
Lthen_3972:
  %t3973 = add i32 0, 1
  %t3974 = add i32 0, 1
  %t3975 = icmp eq i32 %t3973, %t3974
  %t3976 = zext i1 %t3975 to i32
  br label %Lend_3972
Lelse_3972:
  %t3977 = load i32, ptr %s2
  %t3978 = add i32 0, 97
  %t3979 = icmp eq i32 %t3977, %t3978
  %t3980 = zext i1 %t3979 to i32
  %t3981 = icmp ne i32 %t3980, 0
  br i1 %t3981, label %Lthen_3981, label %Lelse_3981
Lthen_3981:
  %t3982 = add i32 0, 1
  %t3983 = add i32 0, 1
  %t3984 = icmp eq i32 %t3982, %t3983
  %t3985 = zext i1 %t3984 to i32
  br label %Lend_3981
Lelse_3981:
  %t3986 = load i32, ptr %s2
  %t3987 = add i32 0, 117
  %t3988 = icmp eq i32 %t3986, %t3987
  %t3989 = zext i1 %t3988 to i32
  %t3990 = icmp ne i32 %t3989, 0
  br i1 %t3990, label %Lthen_3990, label %Lelse_3990
Lthen_3990:
  %t3991 = add i32 0, 1
  %t3992 = add i32 0, 1
  %t3993 = icmp eq i32 %t3991, %t3992
  %t3994 = zext i1 %t3993 to i32
  br label %Lend_3990
Lelse_3990:
  %t3995 = load i32, ptr %s2
  %t3996 = add i32 0, 62
  %t3997 = icmp eq i32 %t3995, %t3996
  %t3998 = zext i1 %t3997 to i32
  br label %Lend_3990
Lend_3990:
  %t3999 = phi i32 [ %t3994, %Lthen_3990 ], [ %t3998, %Lelse_3990 ]
  br label %Lend_3981
Lend_3981:
  %t4000 = phi i32 [ %t3985, %Lthen_3981 ], [ %t3999, %Lend_3990 ]
  br label %Lend_3972
Lend_3972:
  %t4001 = phi i32 [ %t3976, %Lthen_3972 ], [ %t4000, %Lend_3981 ]
  br label %Lend_3963
Lend_3963:
  %t4002 = phi i32 [ %t3967, %Lthen_3963 ], [ %t4001, %Lend_3972 ]
  br label %Lend_3954
Lend_3954:
  %t4003 = phi i32 [ %t3958, %Lthen_3954 ], [ %t4002, %Lend_3963 ]
  %t4004 = icmp ne i32 %t4003, 0
  br i1 %t4004, label %Lthen_4004, label %Lelse_4004
Lthen_4004:
  %t4005 = load i32, ptr %s0
  %t4006 = add i32 0, 0
  %t4007 = call i32 @dit_f3(i32 %t4005, i32 %t4006, i32 0, i32 0)
  store i32 %t4007, ptr %s7
  %t4008 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t4009 = add i32 0, 0
  %t4010 = load i32, ptr %s0
  %t4011 = load i32, ptr %s7
  %t4012 = call i32 @dit_f5(i32 %t4010, i32 %t4011, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t4013 = add i32 0, 0
  call i32 @putchar(i32 122)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 120)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  %t4014 = add i32 0, 0
  %t4015 = load i32, ptr %s0
  %t4016 = load i32, ptr %s3
  %t4017 = call i32 @dit_f5(i32 %t4015, i32 %t4016, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 10)
  %t4018 = add i32 0, 0
  %t4019 = load i32, ptr %s7
  br label %Lend_4004
Lelse_4004:
  %t4020 = load i32, ptr %s3
  br label %Lend_4004
Lend_4004:
  %t4021 = phi i32 [ %t4019, %Lthen_4004 ], [ %t4020, %Lelse_4004 ]
  br label %Lend_3773
Lend_3773:
  %t4022 = phi i32 [ %t3809, %Lend_3783 ], [ %t4021, %Lend_4004 ]
  br label %Lend_3506
Lend_3506:
  %t4023 = phi i32 [ %t3708, %Lend_3701 ], [ %t4022, %Lend_3773 ]
  br label %Lend_3459
Lend_3459:
  %t4024 = phi i32 [ %t3501, %Lthen_3459 ], [ %t4023, %Lend_3506 ]
  br label %Lend_3412
Lend_3412:
  %t4025 = phi i32 [ %t3454, %Lthen_3412 ], [ %t4024, %Lend_3459 ]
  br label %Lend_3373
Lend_3373:
  %t4026 = phi i32 [ %t3407, %Lthen_3373 ], [ %t4025, %Lend_3412 ]
  br label %Lend_3349
Lend_3349:
  %t4027 = phi i32 [ %t3368, %Lthen_3349 ], [ %t4026, %Lend_3373 ]
  br label %Lend_3328
Lend_3328:
  %t4028 = phi i32 [ %t3344, %Lthen_3328 ], [ %t4027, %Lend_3349 ]
  br label %Lend_3307
Lend_3307:
  %t4029 = phi i32 [ %t3323, %Lthen_3307 ], [ %t4028, %Lend_3328 ]
  br label %Lend_3260
Lend_3260:
  %t4030 = phi i32 [ %t3302, %Lthen_3260 ], [ %t4029, %Lend_3307 ]
  br label %Lend_3227
Lend_3227:
  %t4031 = phi i32 [ %t3255, %Lthen_3227 ], [ %t4030, %Lend_3260 ]
  br label %Lend_3109
Lend_3109:
  %t4032 = phi i32 [ %t3222, %Lthen_3109 ], [ %t4031, %Lend_3227 ]
  br label %Lend_3041
Lend_3041:
  %t4033 = phi i32 [ %t3104, %Lthen_3041 ], [ %t4032, %Lend_3109 ]
  br label %Lend_2952
Lend_2952:
  %t4034 = phi i32 [ %t3036, %Lthen_2952 ], [ %t4033, %Lend_3041 ]
  br label %Lend_2860
Lend_2860:
  %t4035 = phi i32 [ %t2947, %Lthen_2860 ], [ %t4034, %Lend_2952 ]
  br label %Lend_2833
Lend_2833:
  %t4036 = phi i32 [ %t2855, %Lthen_2833 ], [ %t4035, %Lend_2860 ]
  br label %Lend_2786
Lend_2786:
  %t4037 = phi i32 [ %t2828, %Lthen_2786 ], [ %t4036, %Lend_2833 ]
  br label %Lend_2774
Lend_2774:
  %t4038 = phi i32 [ %t2781, %Lthen_2774 ], [ %t4037, %Lend_2786 ]
  br label %Lend_2762
Lend_2762:
  %t4039 = phi i32 [ %t2769, %Lthen_2762 ], [ %t4038, %Lend_2774 ]
  br label %Lend_2730
Lend_2730:
  %t4040 = phi i32 [ %t2757, %Lthen_2730 ], [ %t4039, %Lend_2762 ]
  br label %Lend_2707
Lend_2707:
  %t4041 = phi i32 [ %t2725, %Lthen_2707 ], [ %t4040, %Lend_2730 ]
  br label %Lend_2614
Lend_2614:
  %t4042 = phi i32 [ %t2702, %Lwe_2646 ], [ %t4041, %Lend_2707 ]
  br label %Lend_2260
Lend_2260:
  %t4043 = phi i32 [ %t2609, %Lwe_2524 ], [ %t4042, %Lend_2614 ]
  br label %Lend_1962
Lend_1962:
  %t4044 = phi i32 [ %t2255, %Lwe_2010 ], [ %t4043, %Lend_2260 ]
  br label %Lend_1842
Lend_1842:
  %t4045 = phi i32 [ %t1957, %Lend_1859 ], [ %t4044, %Lend_1962 ]
  br label %Lend_1573
Lend_1573:
  %t4046 = phi i32 [ %t1837, %Lwe_1746 ], [ %t4045, %Lend_1842 ]
  br label %Lend_1566
Lend_1566:
  %t4047 = phi i32 [ %t1568, %Lthen_1566 ], [ %t4046, %Lend_1573 ]
  br label %Lend_1461
Lend_1461:
  %t4048 = phi i32 [ %t1561, %Lwe_1521 ], [ %t4047, %Lend_1566 ]
  br label %Lend_1395
Lend_1395:
  %t4049 = phi i32 [ %t1456, %Lend_1416 ], [ %t4048, %Lend_1461 ]
  br label %Lend_1329
Lend_1329:
  %t4050 = phi i32 [ %t1390, %Lend_1350 ], [ %t4049, %Lend_1395 ]
  br label %Lend_1286
Lend_1286:
  %t4051 = phi i32 [ %t1324, %Lend_1307 ], [ %t4050, %Lend_1329 ]
  br label %Lend_1220
Lend_1220:
  %t4052 = phi i32 [ %t1281, %Lend_1241 ], [ %t4051, %Lend_1286 ]
  br label %Lend_1154
Lend_1154:
  %t4053 = phi i32 [ %t1215, %Lend_1175 ], [ %t4052, %Lend_1220 ]
  br label %Lend_1104
Lend_1104:
  %t4054 = phi i32 [ %t1149, %Lend_1125 ], [ %t4053, %Lend_1154 ]
  br label %Lend_1054
Lend_1054:
  %t4055 = phi i32 [ %t1099, %Lend_1075 ], [ %t4054, %Lend_1104 ]
  br label %Lend_1004
Lend_1004:
  %t4056 = phi i32 [ %t1049, %Lend_1025 ], [ %t4055, %Lend_1054 ]
  br label %Lend_952
Lend_952:
  %t4057 = phi i32 [ %t999, %Lend_973 ], [ %t4056, %Lend_1004 ]
  br label %Lend_909
Lend_909:
  %t4058 = phi i32 [ %t947, %Lend_930 ], [ %t4057, %Lend_952 ]
  br label %Lend_852
Lend_852:
  %t4059 = phi i32 [ %t904, %Lend_873 ], [ %t4058, %Lend_909 ]
  br label %Lend_804
Lend_804:
  %t4060 = phi i32 [ %t847, %Lend_821 ], [ %t4059, %Lend_852 ]
  br label %Lend_756
Lend_756:
  %t4061 = phi i32 [ %t799, %Lend_773 ], [ %t4060, %Lend_804 ]
  br label %Lend_717
Lend_717:
  %t4062 = phi i32 [ %t751, %Lend_734 ], [ %t4061, %Lend_756 ]
  br label %Lend_628
Lend_628:
  %t4063 = phi i32 [ %t712, %Lthen_628 ], [ %t4062, %Lend_717 ]
  br label %Lend_467
Lend_467:
  %t4064 = phi i32 [ %t623, %Lthen_467 ], [ %t4063, %Lend_628 ]
  br label %Lend_415
Lend_415:
  %t4065 = phi i32 [ %t462, %Lend_444 ], [ %t4064, %Lend_467 ]
  br label %Lend_264
Lend_264:
  %t4066 = phi i32 [ %t410, %Lwe_314 ], [ %t4065, %Lend_415 ]
  br label %Lend_231
Lend_231:
  %t4067 = phi i32 [ %t259, %Lend_249 ], [ %t4066, %Lend_264 ]
  br label %Lend_208
Lend_208:
  %t4068 = phi i32 [ %t226, %Lthen_208 ], [ %t4067, %Lend_231 ]
  br label %Lend_190
Lend_190:
  %t4069 = phi i32 [ %t203, %Lthen_190 ], [ %t4068, %Lend_208 ]
  br label %Lend_53
Lend_53:
  %t4070 = phi i32 [ %t175, %Lwe_93 ], [ %t4069, %Lend_190 ]
  ret i32 %t4070
}

define i32 @dit_f2(i32 %p0, i32 %p1, i32 %p2, i32 %p3) {
entry:
  %s0 = alloca i32
  store i32 %p0, ptr %s0
  %s1 = alloca i32
  store i32 %p1, ptr %s1
  %s2 = alloca i32
  store i32 %p2, ptr %s2
  %s3 = alloca i32
  store i32 %p3, ptr %s3
  %s4 = alloca i32
  %s5 = alloca i32
  %s6 = alloca i32
  %s7 = alloca i32
  %s8 = alloca i32
  %s9 = alloca i32
  %s10 = alloca i32
  %s11 = alloca i32
  %s12 = alloca i32
  %s13 = alloca i32
  %s14 = alloca i32
  %s15 = alloca i32
  %s16 = alloca i32
  %s17 = alloca i32
  %s18 = alloca i32
  %s19 = alloca i32
  %s20 = alloca i32
  %s21 = alloca i32
  %s22 = alloca i32
  %s23 = alloca i32
  %s24 = alloca i32
  %s25 = alloca i32
  %s26 = alloca i32
  %s27 = alloca i32
  %s28 = alloca i32
  %s29 = alloca i32
  %s30 = alloca i32
  %s31 = alloca i32
  %t0 = load i32, ptr %s1
  %t1 = add i32 0, 10
  %t2 = icmp slt i32 %t0, %t1
  %t3 = zext i1 %t2 to i32
  %t4 = icmp ne i32 %t3, 0
  br i1 %t4, label %Lthen_4, label %Lelse_4
Lthen_4:
  %t5 = add i32 0, 48
  %t6 = load i32, ptr %s1
  %t7 = add i32 %t5, %t6
  call i32 @putchar(i32 %t7)
  %t8 = add i32 0, 0
  br label %Lend_4
Lelse_4:
  %t9 = load i32, ptr %s0
  %t10 = load i32, ptr %s1
  %t11 = add i32 0, 10
  %t12 = sdiv i32 %t10, %t11
  %t13 = call i32 @dit_f2(i32 %t9, i32 %t12, i32 0, i32 0)
  %t14 = add i32 0, 48
  %t15 = load i32, ptr %s1
  %t16 = load i32, ptr %s1
  %t17 = add i32 0, 10
  %t18 = sdiv i32 %t16, %t17
  %t19 = add i32 0, 10
  %t20 = mul i32 %t18, %t19
  %t21 = sub i32 %t15, %t20
  %t22 = add i32 %t14, %t21
  call i32 @putchar(i32 %t22)
  %t23 = add i32 0, 0
  br label %Lend_4
Lend_4:
  %t24 = phi i32 [ %t8, %Lthen_4 ], [ %t23, %Lelse_4 ]
  ret i32 %t24
}

define i32 @dit_f3(i32 %p0, i32 %p1, i32 %p2, i32 %p3) {
entry:
  %s0 = alloca i32
  store i32 %p0, ptr %s0
  %s1 = alloca i32
  store i32 %p1, ptr %s1
  %s2 = alloca i32
  store i32 %p2, ptr %s2
  %s3 = alloca i32
  store i32 %p3, ptr %s3
  %s4 = alloca i32
  %s5 = alloca i32
  %s6 = alloca i32
  %s7 = alloca i32
  %s8 = alloca i32
  %s9 = alloca i32
  %s10 = alloca i32
  %s11 = alloca i32
  %s12 = alloca i32
  %s13 = alloca i32
  %s14 = alloca i32
  %s15 = alloca i32
  %s16 = alloca i32
  %s17 = alloca i32
  %s18 = alloca i32
  %s19 = alloca i32
  %s20 = alloca i32
  %s21 = alloca i32
  %s22 = alloca i32
  %s23 = alloca i32
  %s24 = alloca i32
  %s25 = alloca i32
  %s26 = alloca i32
  %s27 = alloca i32
  %s28 = alloca i32
  %s29 = alloca i32
  %s30 = alloca i32
  %s31 = alloca i32
  %t0 = load i32, ptr %s0
  %t1 = add i32 %t0, 3
  %t2 = call ptr @dit_ptr(i32 %t1)
  %t3 = load i32, ptr %t2, !tbaa !2
  store i32 %t3, ptr %s2
  %t4 = add i32 0, 0
  %t5 = load i32, ptr %s0
  %t6 = load i32, ptr %s2
  %t7 = add i32 0, 1
  %t8 = add i32 %t6, %t7
  %t9 = add i32 %t5, 3
  %t10 = call ptr @dit_ptr(i32 %t9)
  store i32 %t8, ptr %t10, !tbaa !2
  %t11 = add i32 0, 0
  %t12 = load i32, ptr %s2
  ret i32 %t12
}

define i32 @dit_f4(i32 %p0, i32 %p1, i32 %p2, i32 %p3) {
entry:
  %s0 = alloca i32
  store i32 %p0, ptr %s0
  %s1 = alloca i32
  store i32 %p1, ptr %s1
  %s2 = alloca i32
  store i32 %p2, ptr %s2
  %s3 = alloca i32
  store i32 %p3, ptr %s3
  %s4 = alloca i32
  %s5 = alloca i32
  %s6 = alloca i32
  %s7 = alloca i32
  %s8 = alloca i32
  %s9 = alloca i32
  %s10 = alloca i32
  %s11 = alloca i32
  %s12 = alloca i32
  %s13 = alloca i32
  %s14 = alloca i32
  %s15 = alloca i32
  %s16 = alloca i32
  %s17 = alloca i32
  %s18 = alloca i32
  %s19 = alloca i32
  %s20 = alloca i32
  %s21 = alloca i32
  %s22 = alloca i32
  %s23 = alloca i32
  %s24 = alloca i32
  %s25 = alloca i32
  %s26 = alloca i32
  %s27 = alloca i32
  %s28 = alloca i32
  %s29 = alloca i32
  %s30 = alloca i32
  %s31 = alloca i32
  %t0 = load i32, ptr %s0
  %t1 = call ptr @dit_ptr(i32 %t0)
  %t2 = load i32, ptr %t1, !tbaa !2
  %t3 = load i32, ptr %s0
  %t4 = add i32 %t3, 1
  %t5 = call ptr @dit_ptr(i32 %t4)
  %t6 = load i32, ptr %t5, !tbaa !2
  %t7 = add i32 %t2, 2
  %t8 = call ptr @dit_ptr(i32 %t7)
  %t9 = load i32, ptr %t8, !tbaa !2
  %t10 = add i32 %t9, %t6
  %t11 = call ptr @dit_ptr(i32 %t10)
  %t12 = load i32, ptr %t11, !tbaa !2
  store i32 %t12, ptr %s2
  %t13 = add i32 0, 0
  %t14 = load i32, ptr %s0
  %t15 = load i32, ptr %s0
  %t16 = add i32 %t15, 1
  %t17 = call ptr @dit_ptr(i32 %t16)
  %t18 = load i32, ptr %t17, !tbaa !2
  %t19 = add i32 0, 1
  %t20 = add i32 %t18, %t19
  %t21 = add i32 %t14, 1
  %t22 = call ptr @dit_ptr(i32 %t21)
  store i32 %t20, ptr %t22, !tbaa !2
  %t23 = add i32 0, 0
  %t24 = load i32, ptr %s2
  ret i32 %t24
}

define i32 @dit_f5(i32 %p0, i32 %p1, i32 %p2, i32 %p3) {
entry:
  %s0 = alloca i32
  store i32 %p0, ptr %s0
  %s1 = alloca i32
  store i32 %p1, ptr %s1
  %s2 = alloca i32
  store i32 %p2, ptr %s2
  %s3 = alloca i32
  store i32 %p3, ptr %s3
  %s4 = alloca i32
  %s5 = alloca i32
  %s6 = alloca i32
  %s7 = alloca i32
  %s8 = alloca i32
  %s9 = alloca i32
  %s10 = alloca i32
  %s11 = alloca i32
  %s12 = alloca i32
  %s13 = alloca i32
  %s14 = alloca i32
  %s15 = alloca i32
  %s16 = alloca i32
  %s17 = alloca i32
  %s18 = alloca i32
  %s19 = alloca i32
  %s20 = alloca i32
  %s21 = alloca i32
  %s22 = alloca i32
  %s23 = alloca i32
  %s24 = alloca i32
  %s25 = alloca i32
  %s26 = alloca i32
  %s27 = alloca i32
  %s28 = alloca i32
  %s29 = alloca i32
  %s30 = alloca i32
  %s31 = alloca i32
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 116)
  %t0 = add i32 0, 0
  %t1 = load i32, ptr %s0
  %t2 = load i32, ptr %s1
  %t3 = call i32 @dit_f2(i32 %t1, i32 %t2, i32 0, i32 0)
  ret i32 %t3
}

define i32 @dit_f6(i32 %p0, i32 %p1, i32 %p2, i32 %p3) {
entry:
  %s0 = alloca i32
  store i32 %p0, ptr %s0
  %s1 = alloca i32
  store i32 %p1, ptr %s1
  %s2 = alloca i32
  store i32 %p2, ptr %s2
  %s3 = alloca i32
  store i32 %p3, ptr %s3
  %s4 = alloca i32
  %s5 = alloca i32
  %s6 = alloca i32
  %s7 = alloca i32
  %s8 = alloca i32
  %s9 = alloca i32
  %s10 = alloca i32
  %s11 = alloca i32
  %s12 = alloca i32
  %s13 = alloca i32
  %s14 = alloca i32
  %s15 = alloca i32
  %s16 = alloca i32
  %s17 = alloca i32
  %s18 = alloca i32
  %s19 = alloca i32
  %s20 = alloca i32
  %s21 = alloca i32
  %s22 = alloca i32
  %s23 = alloca i32
  %s24 = alloca i32
  %s25 = alloca i32
  %s26 = alloca i32
  %s27 = alloca i32
  %s28 = alloca i32
  %s29 = alloca i32
  %s30 = alloca i32
  %s31 = alloca i32
  %t0 = load i32, ptr %s1
  %t1 = add i32 0, 100000
  %t2 = sdiv i32 %t0, %t1
  store i32 %t2, ptr %s2
  %t3 = add i32 0, 0
  %t4 = load i32, ptr %s1
  %t5 = load i32, ptr %s2
  %t6 = add i32 0, 100000
  %t7 = mul i32 %t5, %t6
  %t8 = sub i32 %t4, %t7
  store i32 %t8, ptr %s3
  %t9 = add i32 0, 0
  %t10 = load i32, ptr %s2
  %t11 = add i32 0, 0
  %t12 = icmp eq i32 %t10, %t11
  %t13 = zext i1 %t12 to i32
  %t14 = icmp ne i32 %t13, 0
  br i1 %t14, label %Lthen_14, label %Lelse_14
Lthen_14:
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 121)
  %t15 = add i32 0, 0
  br label %Lend_14
Lelse_14:
  %t16 = load i32, ptr %s2
  %t17 = add i32 0, 1
  %t18 = icmp eq i32 %t16, %t17
  %t19 = zext i1 %t18 to i32
  %t20 = icmp ne i32 %t19, 0
  br i1 %t20, label %Lthen_20, label %Lelse_20
Lthen_20:
  call i32 @putchar(i32 76)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 95)
  %t21 = add i32 0, 0
  %t22 = load i32, ptr %s0
  %t23 = load i32, ptr %s3
  %t24 = call i32 @dit_f2(i32 %t22, i32 %t23, i32 0, i32 0)
  br label %Lend_20
Lelse_20:
  %t25 = load i32, ptr %s2
  %t26 = add i32 0, 2
  %t27 = icmp eq i32 %t25, %t26
  %t28 = zext i1 %t27 to i32
  %t29 = icmp ne i32 %t28, 0
  br i1 %t29, label %Lthen_29, label %Lelse_29
Lthen_29:
  call i32 @putchar(i32 76)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 95)
  %t30 = add i32 0, 0
  %t31 = load i32, ptr %s0
  %t32 = load i32, ptr %s3
  %t33 = call i32 @dit_f2(i32 %t31, i32 %t32, i32 0, i32 0)
  br label %Lend_29
Lelse_29:
  %t34 = load i32, ptr %s2
  %t35 = add i32 0, 3
  %t36 = icmp eq i32 %t34, %t35
  %t37 = zext i1 %t36 to i32
  %t38 = icmp ne i32 %t37, 0
  br i1 %t38, label %Lthen_38, label %Lelse_38
Lthen_38:
  call i32 @putchar(i32 76)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 95)
  %t39 = add i32 0, 0
  %t40 = load i32, ptr %s0
  %t41 = load i32, ptr %s3
  %t42 = call i32 @dit_f2(i32 %t40, i32 %t41, i32 0, i32 0)
  br label %Lend_38
Lelse_38:
  call i32 @putchar(i32 76)
  call i32 @putchar(i32 119)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 95)
  %t43 = add i32 0, 0
  %t44 = load i32, ptr %s0
  %t45 = load i32, ptr %s3
  %t46 = call i32 @dit_f2(i32 %t44, i32 %t45, i32 0, i32 0)
  br label %Lend_38
Lend_38:
  %t47 = phi i32 [ %t42, %Lthen_38 ], [ %t46, %Lelse_38 ]
  br label %Lend_29
Lend_29:
  %t48 = phi i32 [ %t33, %Lthen_29 ], [ %t47, %Lend_38 ]
  br label %Lend_20
Lend_20:
  %t49 = phi i32 [ %t24, %Lthen_20 ], [ %t48, %Lend_29 ]
  br label %Lend_14
Lend_14:
  %t50 = phi i32 [ %t15, %Lthen_14 ], [ %t49, %Lend_20 ]
  ret i32 %t50
}

define i32 @dit_f7(i32 %p0, i32 %p1, i32 %p2, i32 %p3) {
entry:
  %s0 = alloca i32
  store i32 %p0, ptr %s0
  %s1 = alloca i32
  store i32 %p1, ptr %s1
  %s2 = alloca i32
  store i32 %p2, ptr %s2
  %s3 = alloca i32
  store i32 %p3, ptr %s3
  %s4 = alloca i32
  %s5 = alloca i32
  %s6 = alloca i32
  %s7 = alloca i32
  %s8 = alloca i32
  %s9 = alloca i32
  %s10 = alloca i32
  %s11 = alloca i32
  %s12 = alloca i32
  %s13 = alloca i32
  %s14 = alloca i32
  %s15 = alloca i32
  %s16 = alloca i32
  %s17 = alloca i32
  %s18 = alloca i32
  %s19 = alloca i32
  %s20 = alloca i32
  %s21 = alloca i32
  %s22 = alloca i32
  %s23 = alloca i32
  %s24 = alloca i32
  %s25 = alloca i32
  %s26 = alloca i32
  %s27 = alloca i32
  %s28 = alloca i32
  %s29 = alloca i32
  %s30 = alloca i32
  %s31 = alloca i32
  %t0 = load i32, ptr %s0
  %t1 = add i32 0, 0
  %t2 = call i32 @dit_f3(i32 %t0, i32 %t1, i32 0, i32 0)
  store i32 %t2, ptr %s2
  %t3 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t4 = add i32 0, 0
  %t5 = load i32, ptr %s0
  %t6 = load i32, ptr %s2
  %t7 = call i32 @dit_f5(i32 %t5, i32 %t6, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t8 = add i32 0, 0
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t9 = add i32 0, 0
  %t10 = load i32, ptr %s0
  %t11 = load i32, ptr %s1
  %t12 = call i32 @dit_f5(i32 %t10, i32 %t11, i32 0, i32 0)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t13 = add i32 0, 0
  %t14 = load i32, ptr %s0
  %t15 = add i32 0, 0
  %t16 = call i32 @dit_f3(i32 %t14, i32 %t15, i32 0, i32 0)
  store i32 %t16, ptr %s3
  %t17 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t18 = add i32 0, 0
  %t19 = load i32, ptr %s0
  %t20 = load i32, ptr %s3
  %t21 = call i32 @dit_f5(i32 %t19, i32 %t20, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t22 = add i32 0, 0
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  %t23 = add i32 0, 0
  %t24 = load i32, ptr %s0
  %t25 = load i32, ptr %s2
  %t26 = call i32 @dit_f5(i32 %t24, i32 %t25, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 33)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 33)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 10)
  %t27 = add i32 0, 0
  %t28 = load i32, ptr %s3
  ret i32 %t28
}

define i32 @dit_f8(i32 %p0, i32 %p1, i32 %p2, i32 %p3) {
entry:
  %s0 = alloca i32
  store i32 %p0, ptr %s0
  %s1 = alloca i32
  store i32 %p1, ptr %s1
  %s2 = alloca i32
  store i32 %p2, ptr %s2
  %s3 = alloca i32
  store i32 %p3, ptr %s3
  %s4 = alloca i32
  %s5 = alloca i32
  %s6 = alloca i32
  %s7 = alloca i32
  %s8 = alloca i32
  %s9 = alloca i32
  %s10 = alloca i32
  %s11 = alloca i32
  %s12 = alloca i32
  %s13 = alloca i32
  %s14 = alloca i32
  %s15 = alloca i32
  %s16 = alloca i32
  %s17 = alloca i32
  %s18 = alloca i32
  %s19 = alloca i32
  %s20 = alloca i32
  %s21 = alloca i32
  %s22 = alloca i32
  %s23 = alloca i32
  %s24 = alloca i32
  %s25 = alloca i32
  %s26 = alloca i32
  %s27 = alloca i32
  %s28 = alloca i32
  %s29 = alloca i32
  %s30 = alloca i32
  %s31 = alloca i32
  %t0 = load i32, ptr %s0
  %t1 = add i32 0, 0
  %t2 = call i32 @dit_f3(i32 %t0, i32 %t1, i32 0, i32 0)
  store i32 %t2, ptr %s2
  %t3 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t4 = add i32 0, 0
  %t5 = load i32, ptr %s0
  %t6 = load i32, ptr %s2
  %t7 = call i32 @dit_f5(i32 %t5, i32 %t6, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t8 = add i32 0, 0
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t9 = add i32 0, 0
  %t10 = load i32, ptr %s0
  %t11 = load i32, ptr %s0
  %t12 = add i32 %t11, 6
  %t13 = call ptr @dit_ptr(i32 %t12)
  %t14 = load i32, ptr %t13, !tbaa !2
  %t15 = call i32 @dit_f5(i32 %t10, i32 %t14, i32 0, i32 0)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t16 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t17 = add i32 0, 0
  %t18 = load i32, ptr %s0
  %t19 = load i32, ptr %s1
  %t20 = call i32 @dit_f5(i32 %t18, i32 %t19, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  %t21 = add i32 0, 0
  %t22 = load i32, ptr %s0
  %t23 = load i32, ptr %s2
  %t24 = call i32 @dit_f5(i32 %t22, i32 %t23, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 33)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 33)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 10)
  %t25 = add i32 0, 0
  ret i32 %t25
}

define i32 @dit_f9(i32 %p0, i32 %p1, i32 %p2, i32 %p3) {
entry:
  %s0 = alloca i32
  store i32 %p0, ptr %s0
  %s1 = alloca i32
  store i32 %p1, ptr %s1
  %s2 = alloca i32
  store i32 %p2, ptr %s2
  %s3 = alloca i32
  store i32 %p3, ptr %s3
  %s4 = alloca i32
  %s5 = alloca i32
  %s6 = alloca i32
  %s7 = alloca i32
  %s8 = alloca i32
  %s9 = alloca i32
  %s10 = alloca i32
  %s11 = alloca i32
  %s12 = alloca i32
  %s13 = alloca i32
  %s14 = alloca i32
  %s15 = alloca i32
  %s16 = alloca i32
  %s17 = alloca i32
  %s18 = alloca i32
  %s19 = alloca i32
  %s20 = alloca i32
  %s21 = alloca i32
  %s22 = alloca i32
  %s23 = alloca i32
  %s24 = alloca i32
  %s25 = alloca i32
  %s26 = alloca i32
  %s27 = alloca i32
  %s28 = alloca i32
  %s29 = alloca i32
  %s30 = alloca i32
  %s31 = alloca i32
  %t0 = load i32, ptr %s0
  %t1 = add i32 %t0, 6
  %t2 = call ptr @dit_ptr(i32 %t1)
  %t3 = load i32, ptr %t2, !tbaa !2
  %t4 = add i32 0, 0
  %t5 = icmp eq i32 %t3, %t4
  %t6 = zext i1 %t5 to i32
  %t7 = icmp ne i32 %t6, 0
  br i1 %t7, label %Lthen_7, label %Lelse_7
Lthen_7:
  %t8 = load i32, ptr %s1
  br label %Lend_7
Lelse_7:
  %t9 = load i32, ptr %s0
  %t10 = add i32 0, 0
  %t11 = call i32 @dit_f3(i32 %t9, i32 %t10, i32 0, i32 0)
  store i32 %t11, ptr %s2
  %t12 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t13 = add i32 0, 0
  %t14 = load i32, ptr %s0
  %t15 = load i32, ptr %s2
  %t16 = call i32 @dit_f5(i32 %t14, i32 %t15, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t17 = add i32 0, 0
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t18 = add i32 0, 0
  %t19 = load i32, ptr %s0
  %t20 = load i32, ptr %s1
  %t21 = call i32 @dit_f5(i32 %t19, i32 %t20, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  %t22 = add i32 0, 0
  %t23 = load i32, ptr %s0
  %t24 = load i32, ptr %s0
  %t25 = add i32 %t24, 6
  %t26 = call ptr @dit_ptr(i32 %t25)
  %t27 = load i32, ptr %t26, !tbaa !2
  %t28 = call i32 @dit_f2(i32 %t23, i32 %t27, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t29 = add i32 0, 0
  %t30 = load i32, ptr %s2
  br label %Lend_7
Lend_7:
  %t31 = phi i32 [ %t8, %Lthen_7 ], [ %t30, %Lelse_7 ]
  ret i32 %t31
}

define i32 @dit_f10(i32 %p0, i32 %p1, i32 %p2, i32 %p3) {
entry:
  %s0 = alloca i32
  store i32 %p0, ptr %s0
  %s1 = alloca i32
  store i32 %p1, ptr %s1
  %s2 = alloca i32
  store i32 %p2, ptr %s2
  %s3 = alloca i32
  store i32 %p3, ptr %s3
  %s4 = alloca i32
  %s5 = alloca i32
  %s6 = alloca i32
  %s7 = alloca i32
  %s8 = alloca i32
  %s9 = alloca i32
  %s10 = alloca i32
  %s11 = alloca i32
  %s12 = alloca i32
  %s13 = alloca i32
  %s14 = alloca i32
  %s15 = alloca i32
  %s16 = alloca i32
  %s17 = alloca i32
  %s18 = alloca i32
  %s19 = alloca i32
  %s20 = alloca i32
  %s21 = alloca i32
  %s22 = alloca i32
  %s23 = alloca i32
  %s24 = alloca i32
  %s25 = alloca i32
  %s26 = alloca i32
  %s27 = alloca i32
  %s28 = alloca i32
  %s29 = alloca i32
  %s30 = alloca i32
  %s31 = alloca i32
  %t0 = load i32, ptr %s0
  %t1 = add i32 %t0, 1
  %t2 = call ptr @dit_ptr(i32 %t1)
  %t3 = load i32, ptr %t2, !tbaa !2
  %t4 = load i32, ptr %s0
  %t5 = add i32 %t4, 2
  %t6 = call ptr @dit_ptr(i32 %t5)
  %t7 = load i32, ptr %t6, !tbaa !2
  %t8 = icmp slt i32 %t3, %t7
  %t9 = zext i1 %t8 to i32
  %t10 = icmp ne i32 %t9, 0
  br i1 %t10, label %Lthen_10, label %Lelse_10
Lthen_10:
  %t11 = load i32, ptr %s0
  %t12 = add i32 0, 0
  %t13 = call i32 @dit_f4(i32 %t11, i32 %t12, i32 0, i32 0)
  br label %Lend_10
Lelse_10:
  %t14 = add i32 0, -1
  br label %Lend_10
Lend_10:
  %t15 = phi i32 [ %t13, %Lthen_10 ], [ %t14, %Lelse_10 ]
  store i32 %t15, ptr %s2
  %t16 = add i32 0, 0
  %t17 = load i32, ptr %s0
  %t18 = add i32 %t17, 1
  %t19 = call ptr @dit_ptr(i32 %t18)
  %t20 = load i32, ptr %t19, !tbaa !2
  %t21 = load i32, ptr %s0
  %t22 = add i32 %t21, 2
  %t23 = call ptr @dit_ptr(i32 %t22)
  %t24 = load i32, ptr %t23, !tbaa !2
  %t25 = icmp slt i32 %t20, %t24
  %t26 = zext i1 %t25 to i32
  %t27 = icmp ne i32 %t26, 0
  br i1 %t27, label %Lthen_27, label %Lelse_27
Lthen_27:
  %t28 = load i32, ptr %s0
  %t29 = add i32 0, 0
  %t30 = call i32 @dit_f4(i32 %t28, i32 %t29, i32 0, i32 0)
  br label %Lend_27
Lelse_27:
  %t31 = add i32 0, -1
  br label %Lend_27
Lend_27:
  %t32 = phi i32 [ %t30, %Lthen_27 ], [ %t31, %Lelse_27 ]
  store i32 %t32, ptr %s3
  %t33 = add i32 0, 0
  %t34 = load i32, ptr %s2
  %t35 = add i32 0, 47
  %t36 = icmp sgt i32 %t34, %t35
  %t37 = zext i1 %t36 to i32
  %t38 = icmp ne i32 %t37, 0
  br i1 %t38, label %Lthen_38, label %Lelse_38
Lthen_38:
  %t39 = load i32, ptr %s2
  %t40 = add i32 0, 58
  %t41 = icmp slt i32 %t39, %t40
  %t42 = zext i1 %t41 to i32
  br label %Lend_38
Lelse_38:
  %t43 = add i32 0, 0
  %t44 = add i32 0, 1
  %t45 = icmp eq i32 %t43, %t44
  %t46 = zext i1 %t45 to i32
  br label %Lend_38
Lend_38:
  %t47 = phi i32 [ %t42, %Lthen_38 ], [ %t46, %Lelse_38 ]
  %t48 = icmp ne i32 %t47, 0
  br i1 %t48, label %Lthen_48, label %Lelse_48
Lthen_48:
  %t49 = load i32, ptr %s3
  %t50 = add i32 0, 47
  %t51 = icmp sgt i32 %t49, %t50
  %t52 = zext i1 %t51 to i32
  %t53 = icmp ne i32 %t52, 0
  br i1 %t53, label %Lthen_53, label %Lelse_53
Lthen_53:
  %t54 = load i32, ptr %s3
  %t55 = add i32 0, 58
  %t56 = icmp slt i32 %t54, %t55
  %t57 = zext i1 %t56 to i32
  br label %Lend_53
Lelse_53:
  %t58 = add i32 0, 0
  %t59 = add i32 0, 1
  %t60 = icmp eq i32 %t58, %t59
  %t61 = zext i1 %t60 to i32
  br label %Lend_53
Lend_53:
  %t62 = phi i32 [ %t57, %Lthen_53 ], [ %t61, %Lelse_53 ]
  br label %Lend_48
Lelse_48:
  %t63 = add i32 0, 0
  %t64 = add i32 0, 1
  %t65 = icmp eq i32 %t63, %t64
  %t66 = zext i1 %t65 to i32
  br label %Lend_48
Lend_48:
  %t67 = phi i32 [ %t62, %Lend_53 ], [ %t66, %Lelse_48 ]
  %t68 = icmp ne i32 %t67, 0
  br i1 %t68, label %Lthen_68, label %Lelse_68
Lthen_68:
  %t69 = load i32, ptr %s2
  %t70 = add i32 0, 48
  %t71 = sub i32 %t69, %t70
  %t72 = add i32 0, 10
  %t73 = mul i32 %t71, %t72
  %t74 = load i32, ptr %s3
  %t75 = add i32 0, 48
  %t76 = sub i32 %t74, %t75
  %t77 = add i32 %t73, %t76
  br label %Lend_68
Lelse_68:
  %t78 = add i32 0, -1
  br label %Lend_68
Lend_68:
  %t79 = phi i32 [ %t77, %Lthen_68 ], [ %t78, %Lelse_68 ]
  store i32 %t79, ptr %s4
  %t80 = add i32 0, 0
  %t81 = load i32, ptr %s4
  %t82 = add i32 0, 7
  %t83 = icmp sgt i32 %t81, %t82
  %t84 = zext i1 %t83 to i32
  %t85 = icmp ne i32 %t84, 0
  br i1 %t85, label %Lthen_85, label %Lelse_85
Lthen_85:
  %t86 = load i32, ptr %s4
  %t87 = add i32 0, 32
  %t88 = icmp slt i32 %t86, %t87
  %t89 = zext i1 %t88 to i32
  br label %Lend_85
Lelse_85:
  %t90 = add i32 0, 0
  %t91 = add i32 0, 1
  %t92 = icmp eq i32 %t90, %t91
  %t93 = zext i1 %t92 to i32
  br label %Lend_85
Lend_85:
  %t94 = phi i32 [ %t89, %Lthen_85 ], [ %t93, %Lelse_85 ]
  %t95 = icmp ne i32 %t94, 0
  br i1 %t95, label %Lthen_95, label %Lelse_95
Lthen_95:
  %t96 = load i32, ptr %s4
  br label %Lend_95
Lelse_95:
  call i32 @putchar(i32 69)
  call i32 @putchar(i32 82)
  call i32 @putchar(i32 82)
  call i32 @putchar(i32 79)
  call i32 @putchar(i32 82)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 10)
  %t97 = add i32 0, 0
  %t98 = add i32 0, -1
  %t99 = call i32 @dit_alloc(i32 %t98)
  %t100 = add i32 0, 0
  br label %Lend_95
Lend_95:
  %t101 = phi i32 [ %t96, %Lthen_95 ], [ %t100, %Lelse_95 ]
  ret i32 %t101
}

define i32 @dit_f11(i32 %p0, i32 %p1, i32 %p2, i32 %p3) {
entry:
  %s0 = alloca i32
  store i32 %p0, ptr %s0
  %s1 = alloca i32
  store i32 %p1, ptr %s1
  %s2 = alloca i32
  store i32 %p2, ptr %s2
  %s3 = alloca i32
  store i32 %p3, ptr %s3
  %s4 = alloca i32
  %s5 = alloca i32
  %s6 = alloca i32
  %s7 = alloca i32
  %s8 = alloca i32
  %s9 = alloca i32
  %s10 = alloca i32
  %s11 = alloca i32
  %s12 = alloca i32
  %s13 = alloca i32
  %s14 = alloca i32
  %s15 = alloca i32
  %s16 = alloca i32
  %s17 = alloca i32
  %s18 = alloca i32
  %s19 = alloca i32
  %s20 = alloca i32
  %s21 = alloca i32
  %s22 = alloca i32
  %s23 = alloca i32
  %s24 = alloca i32
  %s25 = alloca i32
  %s26 = alloca i32
  %s27 = alloca i32
  %s28 = alloca i32
  %s29 = alloca i32
  %s30 = alloca i32
  %s31 = alloca i32
  %t0 = load i32, ptr %s0
  %t1 = add i32 0, 0
  %t2 = call i32 @dit_f4(i32 %t0, i32 %t1, i32 0, i32 0)
  store i32 %t2, ptr %s3
  %t3 = add i32 0, 0
  %t4 = load i32, ptr %s3
  %t5 = add i32 0, 33
  %t6 = icmp eq i32 %t4, %t5
  %t7 = zext i1 %t6 to i32
  %t8 = icmp ne i32 %t7, 0
  br i1 %t8, label %Lthen_8, label %Lelse_8
Lthen_8:
  %t9 = load i32, ptr %s0
  %t10 = add i32 0, 0
  %t11 = call i32 @dit_f1(i32 %t9, i32 %t10, i32 0, i32 0)
  store i32 %t11, ptr %s5
  %t12 = add i32 0, 0
  br label %Lwc_13
Lwc_13:
  %t14 = load i32, ptr %s0
  %t15 = add i32 %t14, 1
  %t16 = call ptr @dit_ptr(i32 %t15)
  %t17 = load i32, ptr %t16, !tbaa !2
  %t18 = load i32, ptr %s0
  %t19 = add i32 %t18, 2
  %t20 = call ptr @dit_ptr(i32 %t19)
  %t21 = load i32, ptr %t20, !tbaa !2
  %t22 = icmp slt i32 %t17, %t21
  %t23 = zext i1 %t22 to i32
  %t24 = icmp ne i32 %t23, 0
  br i1 %t24, label %Lthen_24, label %Lelse_24
Lthen_24:
  %t25 = load i32, ptr %s0
  %t26 = call ptr @dit_ptr(i32 %t25)
  %t27 = load i32, ptr %t26, !tbaa !2
  %t28 = load i32, ptr %s0
  %t29 = add i32 %t28, 1
  %t30 = call ptr @dit_ptr(i32 %t29)
  %t31 = load i32, ptr %t30, !tbaa !2
  %t32 = add i32 %t27, 2
  %t33 = call ptr @dit_ptr(i32 %t32)
  %t34 = load i32, ptr %t33, !tbaa !2
  %t35 = add i32 %t34, %t31
  %t36 = call ptr @dit_ptr(i32 %t35)
  %t37 = load i32, ptr %t36, !tbaa !2
  %t38 = add i32 0, 32
  %t39 = icmp eq i32 %t37, %t38
  %t40 = zext i1 %t39 to i32
  br label %Lend_24
Lelse_24:
  %t41 = add i32 0, 0
  %t42 = add i32 0, 1
  %t43 = icmp eq i32 %t41, %t42
  %t44 = zext i1 %t43 to i32
  br label %Lend_24
Lend_24:
  %t45 = phi i32 [ %t40, %Lthen_24 ], [ %t44, %Lelse_24 ]
  %t46 = icmp ne i32 %t45, 0
  br i1 %t46, label %Lwb_13, label %Lwe_13
Lwb_13:
  %t47 = load i32, ptr %s0
  %t48 = load i32, ptr %s0
  %t49 = add i32 %t48, 1
  %t50 = call ptr @dit_ptr(i32 %t49)
  %t51 = load i32, ptr %t50, !tbaa !2
  %t52 = add i32 0, 1
  %t53 = add i32 %t51, %t52
  %t54 = add i32 %t47, 1
  %t55 = call ptr @dit_ptr(i32 %t54)
  store i32 %t53, ptr %t55, !tbaa !2
  %t56 = add i32 0, 0
  br label %Lwc_13
Lwe_13:
  %t57 = add i32 0, 0
  %t58 = load i32, ptr %s0
  %t59 = add i32 0, 0
  %t60 = call i32 @dit_f4(i32 %t58, i32 %t59, i32 0, i32 0)
  store i32 %t60, ptr %s4
  %t61 = add i32 0, 0
  %t62 = add i32 0, 64
  %t63 = load i32, ptr @dit_hp, !tbaa !1
  %t64 = add i32 %t63, %t62
  %t65 = add i32 %t64, 3
  call void @dit_ensure(i32 %t65)
  store i32 %t65, ptr @dit_hp
  %t66 = call ptr @dit_ptr(i32 %t63)
  store i32 %t62, ptr %t66, !tbaa !2
  %t67 = add i32 %t63, 1
  %t68 = add i32 0, 0
  %t69 = call ptr @dit_ptr(i32 %t67)
  store i32 %t68, ptr %t69, !tbaa !2
  %t70 = add i32 %t63, 2
  %t71 = add i32 %t63, 3
  %t72 = call ptr @dit_ptr(i32 %t70)
  store i32 %t71, ptr %t72, !tbaa !2
  store i32 %t63, ptr %s7
  %t73 = add i32 0, 0
  %t74 = load i32, ptr %s0
  %t75 = add i32 0, 0
  %t76 = call i32 @dit_f4(i32 %t74, i32 %t75, i32 0, i32 0)
  store i32 %t76, ptr %s4
  %t77 = add i32 0, 0
  br label %Lwc_78
Lwc_78:
  %t79 = load i32, ptr %s4
  %t80 = add i32 0, 34
  %t81 = icmp ne i32 %t79, %t80
  %t82 = zext i1 %t81 to i32
  %t83 = icmp ne i32 %t82, 0
  br i1 %t83, label %Lwb_78, label %Lwe_78
Lwb_78:
  %t84 = load i32, ptr %s4
  %t85 = add i32 0, 92
  %t86 = icmp eq i32 %t84, %t85
  %t87 = zext i1 %t86 to i32
  %t88 = icmp ne i32 %t87, 0
  br i1 %t88, label %Lthen_88, label %Lelse_88
Lthen_88:
  %t89 = load i32, ptr %s0
  %t90 = add i32 0, 0
  %t91 = call i32 @dit_f4(i32 %t89, i32 %t90, i32 0, i32 0)
  store i32 %t91, ptr %s6
  %t92 = add i32 0, 0
  %t93 = load i32, ptr %s6
  %t94 = add i32 0, 110
  %t95 = icmp eq i32 %t93, %t94
  %t96 = zext i1 %t95 to i32
  %t97 = icmp ne i32 %t96, 0
  br i1 %t97, label %Lthen_97, label %Lelse_97
Lthen_97:
  %t98 = add i32 0, 10
  store i32 %t98, ptr %s4
  %t99 = add i32 0, 0
  br label %Lend_97
Lelse_97:
  %t100 = load i32, ptr %s6
  %t101 = add i32 0, 114
  %t102 = icmp eq i32 %t100, %t101
  %t103 = zext i1 %t102 to i32
  %t104 = icmp ne i32 %t103, 0
  br i1 %t104, label %Lthen_104, label %Lelse_104
Lthen_104:
  %t105 = add i32 0, 13
  store i32 %t105, ptr %s4
  %t106 = add i32 0, 0
  br label %Lend_104
Lelse_104:
  %t107 = load i32, ptr %s6
  %t108 = add i32 0, 116
  %t109 = icmp eq i32 %t107, %t108
  %t110 = zext i1 %t109 to i32
  %t111 = icmp ne i32 %t110, 0
  br i1 %t111, label %Lthen_111, label %Lelse_111
Lthen_111:
  %t112 = add i32 0, 9
  store i32 %t112, ptr %s4
  %t113 = add i32 0, 0
  br label %Lend_111
Lelse_111:
  %t114 = load i32, ptr %s6
  store i32 %t114, ptr %s4
  %t115 = add i32 0, 0
  br label %Lend_111
Lend_111:
  %t116 = phi i32 [ %t113, %Lthen_111 ], [ %t115, %Lelse_111 ]
  br label %Lend_104
Lend_104:
  %t117 = phi i32 [ %t106, %Lthen_104 ], [ %t116, %Lend_111 ]
  br label %Lend_97
Lend_97:
  %t118 = phi i32 [ %t99, %Lthen_97 ], [ %t117, %Lend_104 ]
  br label %Lend_88
Lelse_88:
  %t119 = add i32 0, 0
  br label %Lend_88
Lend_88:
  %t120 = phi i32 [ %t118, %Lend_97 ], [ %t119, %Lelse_88 ]
  %t121 = load i32, ptr %s7
  %t122 = load i32, ptr %s4
  call void @dit_dpush(i32 %t121, i32 %t122)
  %t123 = add i32 0, 0
  %t124 = load i32, ptr %s0
  %t125 = add i32 0, 0
  %t126 = call i32 @dit_f4(i32 %t124, i32 %t125, i32 0, i32 0)
  store i32 %t126, ptr %s4
  %t127 = add i32 0, 0
  br label %Lwc_78
Lwe_78:
  %t128 = add i32 0, 0
  %t129 = load i32, ptr %s7
  %t130 = add i32 0, 0
  call void @dit_dpush(i32 %t129, i32 %t130)
  %t131 = add i32 0, 0
  %t132 = load i32, ptr %s0
  %t133 = add i32 0, 0
  %t134 = call i32 @dit_f3(i32 %t132, i32 %t133, i32 0, i32 0)
  store i32 %t134, ptr %s6
  %t135 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t136 = add i32 0, 0
  %t137 = load i32, ptr %s0
  %t138 = load i32, ptr %s6
  %t139 = call i32 @dit_f5(i32 %t137, i32 %t138, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 91)
  %t140 = add i32 0, 0
  %t141 = load i32, ptr %s0
  %t142 = load i32, ptr %s7
  %t143 = add i32 %t142, 1
  %t144 = call ptr @dit_ptr(i32 %t143)
  %t145 = load i32, ptr %t144, !tbaa !2
  %t146 = call i32 @dit_f2(i32 %t141, i32 %t145, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 120)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 56)
  call i32 @putchar(i32 93)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 91)
  %t147 = add i32 0, 0
  %t148 = load i32, ptr %s0
  %t149 = load i32, ptr %s7
  %t150 = add i32 %t149, 1
  %t151 = call ptr @dit_ptr(i32 %t150)
  %t152 = load i32, ptr %t151, !tbaa !2
  %t153 = call i32 @dit_f2(i32 %t148, i32 %t152, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 120)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 56)
  call i32 @putchar(i32 93)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 34)
  %t154 = add i32 0, 0
  %t155 = add i32 0, 0
  store i32 %t155, ptr %s4
  %t156 = add i32 0, 0
  br label %Lwc_157
Lwc_157:
  %t158 = load i32, ptr %s4
  %t159 = load i32, ptr %s7
  %t160 = add i32 %t159, 1
  %t161 = call ptr @dit_ptr(i32 %t160)
  %t162 = load i32, ptr %t161, !tbaa !2
  %t163 = icmp slt i32 %t158, %t162
  %t164 = zext i1 %t163 to i32
  %t165 = icmp ne i32 %t164, 0
  br i1 %t165, label %Lwb_157, label %Lwe_157
Lwb_157:
  %t166 = load i32, ptr %s7
  %t167 = load i32, ptr %s4
  %t168 = add i32 %t166, 2
  %t169 = call ptr @dit_ptr(i32 %t168)
  %t170 = load i32, ptr %t169, !tbaa !2
  %t171 = add i32 %t170, %t167
  %t172 = call ptr @dit_ptr(i32 %t171)
  %t173 = load i32, ptr %t172, !tbaa !2
  store i32 %t173, ptr %s2
  %t174 = add i32 0, 0
  call i32 @putchar(i32 92)
  %t175 = add i32 0, 0
  %t176 = load i32, ptr %s2
  %t177 = add i32 0, 16
  %t178 = sdiv i32 %t176, %t177
  store i32 %t178, ptr %s3
  %t179 = add i32 0, 0
  %t180 = load i32, ptr %s3
  %t181 = add i32 0, 10
  %t182 = icmp slt i32 %t180, %t181
  %t183 = zext i1 %t182 to i32
  %t184 = icmp ne i32 %t183, 0
  br i1 %t184, label %Lthen_184, label %Lelse_184
Lthen_184:
  %t185 = load i32, ptr %s3
  %t186 = add i32 0, 48
  %t187 = add i32 %t185, %t186
  call i32 @putchar(i32 %t187)
  %t188 = add i32 0, 0
  br label %Lend_184
Lelse_184:
  %t189 = load i32, ptr %s3
  %t190 = add i32 0, 55
  %t191 = add i32 %t189, %t190
  call i32 @putchar(i32 %t191)
  %t192 = add i32 0, 0
  br label %Lend_184
Lend_184:
  %t193 = phi i32 [ %t188, %Lthen_184 ], [ %t192, %Lelse_184 ]
  %t194 = load i32, ptr %s2
  %t195 = load i32, ptr %s3
  %t196 = add i32 0, 16
  %t197 = mul i32 %t195, %t196
  %t198 = sub i32 %t194, %t197
  store i32 %t198, ptr %s3
  %t199 = add i32 0, 0
  %t200 = load i32, ptr %s3
  %t201 = add i32 0, 10
  %t202 = icmp slt i32 %t200, %t201
  %t203 = zext i1 %t202 to i32
  %t204 = icmp ne i32 %t203, 0
  br i1 %t204, label %Lthen_204, label %Lelse_204
Lthen_204:
  %t205 = load i32, ptr %s3
  %t206 = add i32 0, 48
  %t207 = add i32 %t205, %t206
  call i32 @putchar(i32 %t207)
  %t208 = add i32 0, 0
  br label %Lend_204
Lelse_204:
  %t209 = load i32, ptr %s3
  %t210 = add i32 0, 55
  %t211 = add i32 %t209, %t210
  call i32 @putchar(i32 %t211)
  %t212 = add i32 0, 0
  br label %Lend_204
Lend_204:
  %t213 = phi i32 [ %t208, %Lthen_204 ], [ %t212, %Lelse_204 ]
  %t214 = load i32, ptr %s4
  %t215 = add i32 0, 1
  %t216 = add i32 %t214, %t215
  store i32 %t216, ptr %s4
  %t217 = add i32 0, 0
  br label %Lwc_157
Lwe_157:
  %t218 = add i32 0, 0
  call i32 @putchar(i32 34)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  %t219 = add i32 0, 0
  %t220 = load i32, ptr %s0
  %t221 = load i32, ptr %s6
  %t222 = call i32 @dit_f5(i32 %t220, i32 %t221, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t223 = add i32 0, 0
  %t224 = load i32, ptr %s0
  %t225 = add i32 0, 0
  %t226 = call i32 @dit_f3(i32 %t224, i32 %t225, i32 0, i32 0)
  store i32 %t226, ptr %s3
  %t227 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t228 = add i32 0, 0
  %t229 = load i32, ptr %s0
  %t230 = load i32, ptr %s3
  %t231 = call i32 @dit_f5(i32 %t229, i32 %t230, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t232 = add i32 0, 0
  %t233 = load i32, ptr %s0
  %t234 = load i32, ptr %s5
  %t235 = call i32 @dit_f5(i32 %t233, i32 %t234, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  %t236 = add i32 0, 0
  %t237 = load i32, ptr %s0
  %t238 = load i32, ptr %s6
  %t239 = call i32 @dit_f5(i32 %t237, i32 %t238, i32 0, i32 0)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t240 = add i32 0, 0
  %t241 = load i32, ptr %s3
  br label %Lend_8
Lelse_8:
  %t242 = load i32, ptr %s3
  %t243 = add i32 0, 35
  %t244 = icmp eq i32 %t242, %t243
  %t245 = zext i1 %t244 to i32
  %t246 = icmp ne i32 %t245, 0
  br i1 %t246, label %Lthen_246, label %Lelse_246
Lthen_246:
  %t247 = load i32, ptr %s0
  %t248 = add i32 0, 0
  %t249 = call i32 @dit_f1(i32 %t247, i32 %t248, i32 0, i32 0)
  store i32 %t249, ptr %s4
  %t250 = add i32 0, 0
  %t251 = load i32, ptr %s0
  %t252 = add i32 0, 0
  %t253 = call i32 @dit_f1(i32 %t251, i32 %t252, i32 0, i32 0)
  store i32 %t253, ptr %s5
  %t254 = add i32 0, 0
  %t255 = load i32, ptr %s0
  %t256 = add i32 0, 0
  %t257 = call i32 @dit_f1(i32 %t255, i32 %t256, i32 0, i32 0)
  store i32 %t257, ptr %s6
  %t258 = add i32 0, 0
  %t259 = load i32, ptr %s0
  %t260 = add i32 0, 0
  %t261 = call i32 @dit_f3(i32 %t259, i32 %t260, i32 0, i32 0)
  store i32 %t261, ptr %s3
  %t262 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t263 = add i32 0, 0
  %t264 = load i32, ptr %s0
  %t265 = load i32, ptr %s3
  %t266 = call i32 @dit_f5(i32 %t264, i32 %t265, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t267 = add i32 0, 0
  %t268 = load i32, ptr %s0
  %t269 = load i32, ptr %s4
  %t270 = call i32 @dit_f5(i32 %t268, i32 %t269, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t271 = add i32 0, 0
  %t272 = load i32, ptr %s0
  %t273 = load i32, ptr %s5
  %t274 = call i32 @dit_f5(i32 %t272, i32 %t273, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t275 = add i32 0, 0
  %t276 = load i32, ptr %s0
  %t277 = load i32, ptr %s6
  %t278 = call i32 @dit_f5(i32 %t276, i32 %t277, i32 0, i32 0)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t279 = add i32 0, 0
  %t280 = load i32, ptr %s3
  br label %Lend_246
Lelse_246:
  br label %Lwc_281
Lwc_281:
  %t282 = load i32, ptr %s0
  %t283 = add i32 %t282, 1
  %t284 = call ptr @dit_ptr(i32 %t283)
  %t285 = load i32, ptr %t284, !tbaa !2
  %t286 = load i32, ptr %s0
  %t287 = add i32 %t286, 2
  %t288 = call ptr @dit_ptr(i32 %t287)
  %t289 = load i32, ptr %t288, !tbaa !2
  %t290 = icmp slt i32 %t285, %t289
  %t291 = zext i1 %t290 to i32
  %t292 = icmp ne i32 %t291, 0
  br i1 %t292, label %Lthen_292, label %Lelse_292
Lthen_292:
  %t293 = load i32, ptr %s0
  %t294 = call ptr @dit_ptr(i32 %t293)
  %t295 = load i32, ptr %t294, !tbaa !2
  %t296 = load i32, ptr %s0
  %t297 = add i32 %t296, 1
  %t298 = call ptr @dit_ptr(i32 %t297)
  %t299 = load i32, ptr %t298, !tbaa !2
  %t300 = add i32 %t295, 2
  %t301 = call ptr @dit_ptr(i32 %t300)
  %t302 = load i32, ptr %t301, !tbaa !2
  %t303 = add i32 %t302, %t299
  %t304 = call ptr @dit_ptr(i32 %t303)
  %t305 = load i32, ptr %t304, !tbaa !2
  %t306 = add i32 0, 32
  %t307 = icmp eq i32 %t305, %t306
  %t308 = zext i1 %t307 to i32
  br label %Lend_292
Lelse_292:
  %t309 = add i32 0, 0
  %t310 = add i32 0, 1
  %t311 = icmp eq i32 %t309, %t310
  %t312 = zext i1 %t311 to i32
  br label %Lend_292
Lend_292:
  %t313 = phi i32 [ %t308, %Lthen_292 ], [ %t312, %Lelse_292 ]
  %t314 = icmp ne i32 %t313, 0
  br i1 %t314, label %Lwb_281, label %Lwe_281
Lwb_281:
  %t315 = load i32, ptr %s0
  %t316 = load i32, ptr %s0
  %t317 = add i32 %t316, 1
  %t318 = call ptr @dit_ptr(i32 %t317)
  %t319 = load i32, ptr %t318, !tbaa !2
  %t320 = add i32 0, 1
  %t321 = add i32 %t319, %t320
  %t322 = add i32 %t315, 1
  %t323 = call ptr @dit_ptr(i32 %t322)
  store i32 %t321, ptr %t323, !tbaa !2
  %t324 = add i32 0, 0
  br label %Lwc_281
Lwe_281:
  %t325 = add i32 0, 0
  %t326 = load i32, ptr %s0
  %t327 = add i32 0, 0
  %t328 = call i32 @dit_f4(i32 %t326, i32 %t327, i32 0, i32 0)
  store i32 %t328, ptr %s4
  %t329 = add i32 0, 0
  %t330 = add i32 0, 32
  %t331 = load i32, ptr @dit_hp, !tbaa !1
  %t332 = add i32 %t331, %t330
  %t333 = add i32 %t332, 3
  call void @dit_ensure(i32 %t333)
  store i32 %t333, ptr @dit_hp
  %t334 = call ptr @dit_ptr(i32 %t331)
  store i32 %t330, ptr %t334, !tbaa !2
  %t335 = add i32 %t331, 1
  %t336 = add i32 0, 0
  %t337 = call ptr @dit_ptr(i32 %t335)
  store i32 %t336, ptr %t337, !tbaa !2
  %t338 = add i32 %t331, 2
  %t339 = add i32 %t331, 3
  %t340 = call ptr @dit_ptr(i32 %t338)
  store i32 %t339, ptr %t340, !tbaa !2
  store i32 %t331, ptr %s7
  %t341 = add i32 0, 0
  %t342 = load i32, ptr %s0
  %t343 = add i32 0, 0
  %t344 = call i32 @dit_f4(i32 %t342, i32 %t343, i32 0, i32 0)
  store i32 %t344, ptr %s4
  %t345 = add i32 0, 0
  br label %Lwc_346
Lwc_346:
  %t347 = load i32, ptr %s4
  %t348 = add i32 0, 34
  %t349 = icmp ne i32 %t347, %t348
  %t350 = zext i1 %t349 to i32
  %t351 = icmp ne i32 %t350, 0
  br i1 %t351, label %Lwb_346, label %Lwe_346
Lwb_346:
  %t352 = load i32, ptr %s7
  %t353 = load i32, ptr %s4
  call void @dit_dpush(i32 %t352, i32 %t353)
  %t354 = add i32 0, 0
  %t355 = load i32, ptr %s0
  %t356 = add i32 0, 0
  %t357 = call i32 @dit_f4(i32 %t355, i32 %t356, i32 0, i32 0)
  store i32 %t357, ptr %s4
  %t358 = add i32 0, 0
  br label %Lwc_346
Lwe_346:
  %t359 = add i32 0, 0
  %t360 = load i32, ptr %s0
  %t361 = add i32 0, 0
  %t362 = call i32 @dit_f1(i32 %t360, i32 %t361, i32 0, i32 0)
  store i32 %t362, ptr %s5
  %t363 = add i32 0, 0
  %t364 = load i32, ptr %s0
  %t365 = add i32 0, 0
  %t366 = call i32 @dit_f3(i32 %t364, i32 %t365, i32 0, i32 0)
  store i32 %t366, ptr %s6
  %t367 = add i32 0, 0
  %t368 = add i32 0, 0
  store i32 %t368, ptr %s4
  %t369 = add i32 0, 0
  br label %Lwc_370
Lwc_370:
  %t371 = load i32, ptr %s4
  %t372 = add i32 0, 6
  %t373 = icmp slt i32 %t371, %t372
  %t374 = zext i1 %t373 to i32
  %t375 = icmp ne i32 %t374, 0
  br i1 %t375, label %Lwb_370, label %Lwe_370
Lwb_370:
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 112)
  %t376 = add i32 0, 0
  %t377 = load i32, ptr %s0
  %t378 = load i32, ptr %s4
  %t379 = call i32 @dit_f2(i32 %t377, i32 %t378, i32 0, i32 0)
  call i32 @putchar(i32 95)
  %t380 = add i32 0, 0
  %t381 = load i32, ptr %s0
  %t382 = load i32, ptr %s6
  %t383 = call i32 @dit_f2(i32 %t381, i32 %t382, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 103)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 91)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 120)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 93)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t384 = add i32 0, 0
  %t385 = load i32, ptr %s0
  %t386 = load i32, ptr %s4
  %t387 = call i32 @dit_f2(i32 %t385, i32 %t386, i32 0, i32 0)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 97)
  %t388 = add i32 0, 0
  %t389 = load i32, ptr %s0
  %t390 = load i32, ptr %s4
  %t391 = call i32 @dit_f2(i32 %t389, i32 %t390, i32 0, i32 0)
  call i32 @putchar(i32 95)
  %t392 = add i32 0, 0
  %t393 = load i32, ptr %s0
  %t394 = load i32, ptr %s6
  %t395 = call i32 @dit_f2(i32 %t393, i32 %t394, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 112)
  %t396 = add i32 0, 0
  %t397 = load i32, ptr %s0
  %t398 = load i32, ptr %s4
  %t399 = call i32 @dit_f2(i32 %t397, i32 %t398, i32 0, i32 0)
  call i32 @putchar(i32 95)
  %t400 = add i32 0, 0
  %t401 = load i32, ptr %s0
  %t402 = load i32, ptr %s6
  %t403 = call i32 @dit_f2(i32 %t401, i32 %t402, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t404 = add i32 0, 0
  %t405 = load i32, ptr %s4
  %t406 = add i32 0, 1
  %t407 = add i32 %t405, %t406
  store i32 %t407, ptr %s4
  %t408 = add i32 0, 0
  br label %Lwc_370
Lwe_370:
  %t409 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 95)
  %t410 = add i32 0, 0
  %t411 = load i32, ptr %s0
  %t412 = load i32, ptr %s6
  %t413 = call i32 @dit_f2(i32 %t411, i32 %t412, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 46)
  call i32 @putchar(i32 46)
  call i32 @putchar(i32 46)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  %t414 = add i32 0, 0
  %t415 = add i32 0, 0
  store i32 %t415, ptr %s4
  %t416 = add i32 0, 0
  br label %Lwc_417
Lwc_417:
  %t418 = load i32, ptr %s4
  %t419 = load i32, ptr %s7
  %t420 = add i32 %t419, 1
  %t421 = call ptr @dit_ptr(i32 %t420)
  %t422 = load i32, ptr %t421, !tbaa !2
  %t423 = icmp slt i32 %t418, %t422
  %t424 = zext i1 %t423 to i32
  %t425 = icmp ne i32 %t424, 0
  br i1 %t425, label %Lwb_417, label %Lwe_417
Lwb_417:
  %t426 = load i32, ptr %s7
  %t427 = load i32, ptr %s4
  %t428 = add i32 %t426, 2
  %t429 = call ptr @dit_ptr(i32 %t428)
  %t430 = load i32, ptr %t429, !tbaa !2
  %t431 = add i32 %t430, %t427
  %t432 = call ptr @dit_ptr(i32 %t431)
  %t433 = load i32, ptr %t432, !tbaa !2
  call i32 @putchar(i32 %t433)
  %t434 = add i32 0, 0
  %t435 = load i32, ptr %s4
  %t436 = add i32 0, 1
  %t437 = add i32 %t435, %t436
  store i32 %t437, ptr %s4
  %t438 = add i32 0, 0
  br label %Lwc_417
Lwe_417:
  %t439 = add i32 0, 0
  call i32 @putchar(i32 40)
  %t440 = add i32 0, 0
  %t441 = add i32 0, 0
  store i32 %t441, ptr %s4
  %t442 = add i32 0, 0
  br label %Lwc_443
Lwc_443:
  %t444 = load i32, ptr %s4
  %t445 = add i32 0, 6
  %t446 = icmp slt i32 %t444, %t445
  %t447 = zext i1 %t446 to i32
  %t448 = icmp ne i32 %t447, 0
  br i1 %t448, label %Lwb_443, label %Lwe_443
Lwb_443:
  %t449 = load i32, ptr %s4
  %t450 = add i32 0, 0
  %t451 = icmp sgt i32 %t449, %t450
  %t452 = zext i1 %t451 to i32
  %t453 = icmp ne i32 %t452, 0
  br i1 %t453, label %Lthen_453, label %Lelse_453
Lthen_453:
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  %t454 = add i32 0, 0
  br label %Lend_453
Lelse_453:
  %t455 = add i32 0, 0
  br label %Lend_453
Lend_453:
  %t456 = phi i32 [ %t454, %Lthen_453 ], [ %t455, %Lelse_453 ]
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 97)
  %t457 = add i32 0, 0
  %t458 = load i32, ptr %s0
  %t459 = load i32, ptr %s4
  %t460 = call i32 @dit_f2(i32 %t458, i32 %t459, i32 0, i32 0)
  call i32 @putchar(i32 95)
  %t461 = add i32 0, 0
  %t462 = load i32, ptr %s0
  %t463 = load i32, ptr %s6
  %t464 = call i32 @dit_f2(i32 %t462, i32 %t463, i32 0, i32 0)
  %t465 = load i32, ptr %s4
  %t466 = add i32 0, 1
  %t467 = add i32 %t465, %t466
  store i32 %t467, ptr %s4
  %t468 = add i32 0, 0
  br label %Lwc_443
Lwe_443:
  %t469 = add i32 0, 0
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t470 = add i32 0, 0
  %t471 = load i32, ptr %s0
  %t472 = add i32 0, 0
  %t473 = call i32 @dit_f3(i32 %t471, i32 %t472, i32 0, i32 0)
  store i32 %t473, ptr %s3
  %t474 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t475 = add i32 0, 0
  %t476 = load i32, ptr %s0
  %t477 = load i32, ptr %s3
  %t478 = call i32 @dit_f5(i32 %t476, i32 %t477, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 64)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 95)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t479 = add i32 0, 0
  %t480 = load i32, ptr %s0
  %t481 = load i32, ptr %s5
  %t482 = call i32 @dit_f5(i32 %t480, i32 %t481, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 54)
  call i32 @putchar(i32 52)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 95)
  %t483 = add i32 0, 0
  %t484 = load i32, ptr %s0
  %t485 = load i32, ptr %s6
  %t486 = call i32 @dit_f2(i32 %t484, i32 %t485, i32 0, i32 0)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t487 = add i32 0, 0
  %t488 = load i32, ptr %s3
  br label %Lend_246
Lend_246:
  %t489 = phi i32 [ %t280, %Lthen_246 ], [ %t488, %Lwe_443 ]
  br label %Lend_8
Lend_8:
  %t490 = phi i32 [ %t241, %Lwe_157 ], [ %t489, %Lend_246 ]
  ret i32 %t490
}

define i32 @main() {
  call i32 @dit_f0(i32 0, i32 0, i32 0, i32 0)
  ret i32 0
}
