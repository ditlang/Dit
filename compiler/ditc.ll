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
  %t0 = add i32 0, 256
  %t1 = call i32 @dit_alloc(i32 %t0)
  store i32 %t1, ptr %s3
  %t2 = add i32 0, 0
  %t3 = add i32 0, 0
  store i32 %t3, ptr %s4
  %t4 = add i32 0, 0
  br label %Lwc_5
Lwc_5:
  %t6 = load i32, ptr %s4
  %t7 = add i32 0, 256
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
  %t20 = add i32 0, 65536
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
  %t374 = add i32 0, 256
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
  %t269 = load i32, ptr %s0
  %t270 = add i32 0, 0
  %t271 = call i32 @dit_f1(i32 %t269, i32 %t270, i32 0, i32 0)
  br label %Lend_264
Lelse_264:
  %t272 = load i32, ptr %s2
  %t273 = add i32 0, 76
  %t274 = icmp eq i32 %t272, %t273
  %t275 = zext i1 %t274 to i32
  %t276 = icmp ne i32 %t275, 0
  br i1 %t276, label %Lthen_276, label %Lelse_276
Lthen_276:
  %t277 = load i32, ptr %s0
  %t278 = add i32 0, 0
  %t279 = call i32 @dit_f4(i32 %t277, i32 %t278, i32 0, i32 0)
  store i32 %t279, ptr %s4
  %t280 = add i32 0, 0
  %t281 = load i32, ptr %s4
  %t282 = add i32 0, 36
  %t283 = icmp eq i32 %t281, %t282
  %t284 = zext i1 %t283 to i32
  %t285 = icmp ne i32 %t284, 0
  br i1 %t285, label %Lthen_285, label %Lelse_285
Lthen_285:
  %t286 = load i32, ptr %s0
  %t287 = add i32 0, 0
  %t288 = call i32 @dit_f10(i32 %t286, i32 %t287, i32 0, i32 0)
  br label %Lend_285
Lelse_285:
  %t289 = add i32 0, -1
  br label %Lend_285
Lend_285:
  %t290 = phi i32 [ %t288, %Lthen_285 ], [ %t289, %Lelse_285 ]
  store i32 %t290, ptr %s6
  %t291 = add i32 0, 0
  %t292 = load i32, ptr %s0
  %t293 = add i32 0, 0
  %t294 = call i32 @dit_f1(i32 %t292, i32 %t293, i32 0, i32 0)
  store i32 %t294, ptr %s5
  %t295 = add i32 0, 0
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
  %t296 = add i32 0, 0
  %t297 = load i32, ptr %s0
  %t298 = load i32, ptr %s5
  %t299 = call i32 @dit_f5(i32 %t297, i32 %t298, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  call i32 @putchar(i32 115)
  %t300 = add i32 0, 0
  %t301 = load i32, ptr %s4
  %t302 = add i32 0, 36
  %t303 = icmp eq i32 %t301, %t302
  %t304 = zext i1 %t303 to i32
  %t305 = icmp ne i32 %t304, 0
  br i1 %t305, label %Lthen_305, label %Lelse_305
Lthen_305:
  %t306 = load i32, ptr %s0
  %t307 = load i32, ptr %s6
  %t308 = call i32 @dit_f2(i32 %t306, i32 %t307, i32 0, i32 0)
  br label %Lend_305
Lelse_305:
  %t309 = load i32, ptr %s4
  call i32 @putchar(i32 %t309)
  %t310 = add i32 0, 0
  br label %Lend_305
Lend_305:
  %t311 = phi i32 [ %t308, %Lthen_305 ], [ %t310, %Lelse_305 ]
  call i32 @putchar(i32 10)
  %t312 = add i32 0, 0
  %t313 = load i32, ptr %s0
  %t314 = add i32 0, 0
  %t315 = call i32 @dit_f3(i32 %t313, i32 %t314, i32 0, i32 0)
  store i32 %t315, ptr %s3
  %t316 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t317 = add i32 0, 0
  %t318 = load i32, ptr %s0
  %t319 = load i32, ptr %s3
  %t320 = call i32 @dit_f5(i32 %t318, i32 %t319, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t321 = add i32 0, 0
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
  %t322 = add i32 0, 0
  %t323 = load i32, ptr %s3
  br label %Lend_276
Lelse_276:
  %t324 = load i32, ptr %s2
  %t325 = add i32 0, 126
  %t326 = icmp eq i32 %t324, %t325
  %t327 = zext i1 %t326 to i32
  %t328 = icmp ne i32 %t327, 0
  br i1 %t328, label %Lthen_328, label %Lelse_328
Lthen_328:
  %t329 = load i32, ptr %s0
  %t330 = add i32 0, 0
  %t331 = call i32 @dit_f1(i32 %t329, i32 %t330, i32 0, i32 0)
  store i32 %t331, ptr %s3
  %t332 = add i32 0, 0
  %t333 = load i32, ptr %s0
  %t334 = add i32 0, 0
  %t335 = call i32 @dit_f3(i32 %t333, i32 %t334, i32 0, i32 0)
  store i32 %t335, ptr %s4
  %t336 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t337 = add i32 0, 0
  %t338 = load i32, ptr %s0
  %t339 = load i32, ptr %s4
  %t340 = call i32 @dit_f5(i32 %t338, i32 %t339, i32 0, i32 0)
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
  %t341 = add i32 0, 0
  %t342 = load i32, ptr %s0
  %t343 = load i32, ptr %s3
  %t344 = call i32 @dit_f5(i32 %t342, i32 %t343, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 10)
  %t345 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  %t346 = add i32 0, 0
  %t347 = load i32, ptr %s0
  %t348 = load i32, ptr %s4
  %t349 = call i32 @dit_f5(i32 %t347, i32 %t348, i32 0, i32 0)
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
  %t350 = add i32 0, 0
  %t351 = load i32, ptr %s0
  %t352 = load i32, ptr %s4
  %t353 = call i32 @dit_f2(i32 %t351, i32 %t352, i32 0, i32 0)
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
  %t354 = add i32 0, 0
  %t355 = load i32, ptr %s0
  %t356 = load i32, ptr %s4
  %t357 = call i32 @dit_f2(i32 %t355, i32 %t356, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t358 = add i32 0, 0
  call i32 @putchar(i32 76)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 104)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 95)
  %t359 = add i32 0, 0
  %t360 = load i32, ptr %s0
  %t361 = load i32, ptr %s4
  %t362 = call i32 @dit_f2(i32 %t360, i32 %t361, i32 0, i32 0)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  %t363 = add i32 0, 0
  %t364 = load i32, ptr %s0
  %t365 = add i32 0, 1
  %t366 = add i32 %t364, 4
  %t367 = call ptr @dit_ptr(i32 %t366)
  store i32 %t365, ptr %t367, !tbaa !2
  %t368 = add i32 0, 0
  %t369 = load i32, ptr %s0
  %t370 = load i32, ptr %s4
  %t371 = add i32 %t369, 5
  %t372 = call ptr @dit_ptr(i32 %t371)
  store i32 %t370, ptr %t372, !tbaa !2
  %t373 = add i32 0, 0
  %t374 = load i32, ptr %s0
  %t375 = add i32 0, 0
  %t376 = call i32 @dit_f1(i32 %t374, i32 %t375, i32 0, i32 0)
  store i32 %t376, ptr %s5
  %t377 = add i32 0, 0
  %t378 = add i32 0, 2
  %t379 = call i32 @dit_alloc(i32 %t378)
  store i32 %t379, ptr %s7
  %t380 = add i32 0, 0
  %t381 = load i32, ptr %s7
  %t382 = load i32, ptr %s0
  %t383 = add i32 %t382, 4
  %t384 = call ptr @dit_ptr(i32 %t383)
  %t385 = load i32, ptr %t384, !tbaa !2
  %t386 = add i32 0, 100000
  %t387 = mul i32 %t385, %t386
  %t388 = load i32, ptr %s0
  %t389 = add i32 %t388, 5
  %t390 = call ptr @dit_ptr(i32 %t389)
  %t391 = load i32, ptr %t390, !tbaa !2
  %t392 = add i32 %t387, %t391
  %t393 = call ptr @dit_ptr(i32 %t381)
  store i32 %t392, ptr %t393, !tbaa !2
  %t394 = add i32 0, 0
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
  %t395 = add i32 0, 0
  %t396 = load i32, ptr %s0
  %t397 = load i32, ptr %s4
  %t398 = call i32 @dit_f2(i32 %t396, i32 %t397, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t399 = add i32 0, 0
  call i32 @putchar(i32 76)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 95)
  %t400 = add i32 0, 0
  %t401 = load i32, ptr %s0
  %t402 = load i32, ptr %s4
  %t403 = call i32 @dit_f2(i32 %t401, i32 %t402, i32 0, i32 0)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  %t404 = add i32 0, 0
  %t405 = load i32, ptr %s0
  %t406 = add i32 0, 2
  %t407 = add i32 %t405, 4
  %t408 = call ptr @dit_ptr(i32 %t407)
  store i32 %t406, ptr %t408, !tbaa !2
  %t409 = add i32 0, 0
  %t410 = load i32, ptr %s0
  %t411 = load i32, ptr %s4
  %t412 = add i32 %t410, 5
  %t413 = call ptr @dit_ptr(i32 %t412)
  store i32 %t411, ptr %t413, !tbaa !2
  %t414 = add i32 0, 0
  %t415 = load i32, ptr %s0
  %t416 = add i32 0, 0
  %t417 = call i32 @dit_f1(i32 %t415, i32 %t416, i32 0, i32 0)
  store i32 %t417, ptr %s6
  %t418 = add i32 0, 0
  %t419 = load i32, ptr %s7
  %t420 = load i32, ptr %s0
  %t421 = add i32 %t420, 4
  %t422 = call ptr @dit_ptr(i32 %t421)
  %t423 = load i32, ptr %t422, !tbaa !2
  %t424 = add i32 0, 100000
  %t425 = mul i32 %t423, %t424
  %t426 = load i32, ptr %s0
  %t427 = add i32 %t426, 5
  %t428 = call ptr @dit_ptr(i32 %t427)
  %t429 = load i32, ptr %t428, !tbaa !2
  %t430 = add i32 %t425, %t429
  %t431 = add i32 %t419, 1
  %t432 = call ptr @dit_ptr(i32 %t431)
  store i32 %t430, ptr %t432, !tbaa !2
  %t433 = add i32 0, 0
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
  %t434 = add i32 0, 0
  %t435 = load i32, ptr %s0
  %t436 = load i32, ptr %s4
  %t437 = call i32 @dit_f2(i32 %t435, i32 %t436, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t438 = add i32 0, 0
  call i32 @putchar(i32 76)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 95)
  %t439 = add i32 0, 0
  %t440 = load i32, ptr %s0
  %t441 = load i32, ptr %s4
  %t442 = call i32 @dit_f2(i32 %t440, i32 %t441, i32 0, i32 0)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  %t443 = add i32 0, 0
  %t444 = load i32, ptr %s0
  %t445 = add i32 0, 3
  %t446 = add i32 %t444, 4
  %t447 = call ptr @dit_ptr(i32 %t446)
  store i32 %t445, ptr %t447, !tbaa !2
  %t448 = add i32 0, 0
  %t449 = load i32, ptr %s0
  %t450 = load i32, ptr %s4
  %t451 = add i32 %t449, 5
  %t452 = call ptr @dit_ptr(i32 %t451)
  store i32 %t450, ptr %t452, !tbaa !2
  %t453 = add i32 0, 0
  %t454 = load i32, ptr %s0
  %t455 = add i32 0, 0
  %t456 = call i32 @dit_f3(i32 %t454, i32 %t455, i32 0, i32 0)
  store i32 %t456, ptr %s3
  %t457 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t458 = add i32 0, 0
  %t459 = load i32, ptr %s0
  %t460 = load i32, ptr %s3
  %t461 = call i32 @dit_f5(i32 %t459, i32 %t460, i32 0, i32 0)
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
  %t462 = add i32 0, 0
  %t463 = load i32, ptr %s0
  %t464 = load i32, ptr %s5
  %t465 = call i32 @dit_f5(i32 %t463, i32 %t464, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  %t466 = add i32 0, 0
  %t467 = load i32, ptr %s0
  %t468 = load i32, ptr %s7
  %t469 = call ptr @dit_ptr(i32 %t468)
  %t470 = load i32, ptr %t469, !tbaa !2
  %t471 = call i32 @dit_f6(i32 %t467, i32 %t470, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 93)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 91)
  call i32 @putchar(i32 32)
  %t472 = add i32 0, 0
  %t473 = load i32, ptr %s0
  %t474 = load i32, ptr %s6
  %t475 = call i32 @dit_f5(i32 %t473, i32 %t474, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 37)
  %t476 = add i32 0, 0
  %t477 = load i32, ptr %s0
  %t478 = load i32, ptr %s7
  %t479 = add i32 %t478, 1
  %t480 = call ptr @dit_ptr(i32 %t479)
  %t481 = load i32, ptr %t480, !tbaa !2
  %t482 = call i32 @dit_f6(i32 %t477, i32 %t481, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 93)
  call i32 @putchar(i32 10)
  %t483 = add i32 0, 0
  %t484 = load i32, ptr %s3
  br label %Lend_328
Lelse_328:
  %t485 = load i32, ptr %s2
  %t486 = add i32 0, 87
  %t487 = icmp eq i32 %t485, %t486
  %t488 = zext i1 %t487 to i32
  %t489 = icmp ne i32 %t488, 0
  br i1 %t489, label %Lthen_489, label %Lelse_489
Lthen_489:
  %t490 = load i32, ptr %s0
  %t491 = add i32 0, 0
  %t492 = call i32 @dit_f3(i32 %t490, i32 %t491, i32 0, i32 0)
  store i32 %t492, ptr %s4
  %t493 = add i32 0, 0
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
  %t494 = add i32 0, 0
  %t495 = load i32, ptr %s0
  %t496 = load i32, ptr %s4
  %t497 = call i32 @dit_f2(i32 %t495, i32 %t496, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t498 = add i32 0, 0
  call i32 @putchar(i32 76)
  call i32 @putchar(i32 119)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 95)
  %t499 = add i32 0, 0
  %t500 = load i32, ptr %s0
  %t501 = load i32, ptr %s4
  %t502 = call i32 @dit_f2(i32 %t500, i32 %t501, i32 0, i32 0)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  %t503 = add i32 0, 0
  %t504 = load i32, ptr %s0
  %t505 = add i32 0, 0
  %t506 = call i32 @dit_f1(i32 %t504, i32 %t505, i32 0, i32 0)
  store i32 %t506, ptr %s5
  %t507 = add i32 0, 0
  %t508 = load i32, ptr %s0
  %t509 = add i32 0, 0
  %t510 = call i32 @dit_f3(i32 %t508, i32 %t509, i32 0, i32 0)
  store i32 %t510, ptr %s6
  %t511 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t512 = add i32 0, 0
  %t513 = load i32, ptr %s0
  %t514 = load i32, ptr %s6
  %t515 = call i32 @dit_f5(i32 %t513, i32 %t514, i32 0, i32 0)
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
  %t516 = add i32 0, 0
  %t517 = load i32, ptr %s0
  %t518 = load i32, ptr %s5
  %t519 = call i32 @dit_f5(i32 %t517, i32 %t518, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 48)
  call i32 @putchar(i32 10)
  %t520 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  %t521 = add i32 0, 0
  %t522 = load i32, ptr %s0
  %t523 = load i32, ptr %s6
  %t524 = call i32 @dit_f5(i32 %t522, i32 %t523, i32 0, i32 0)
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
  %t525 = add i32 0, 0
  %t526 = load i32, ptr %s0
  %t527 = load i32, ptr %s4
  %t528 = call i32 @dit_f2(i32 %t526, i32 %t527, i32 0, i32 0)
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
  %t529 = add i32 0, 0
  %t530 = load i32, ptr %s0
  %t531 = load i32, ptr %s4
  %t532 = call i32 @dit_f2(i32 %t530, i32 %t531, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t533 = add i32 0, 0
  call i32 @putchar(i32 76)
  call i32 @putchar(i32 119)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 95)
  %t534 = add i32 0, 0
  %t535 = load i32, ptr %s0
  %t536 = load i32, ptr %s4
  %t537 = call i32 @dit_f2(i32 %t535, i32 %t536, i32 0, i32 0)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  %t538 = add i32 0, 0
  %t539 = load i32, ptr %s0
  %t540 = add i32 0, 0
  %t541 = call i32 @dit_f1(i32 %t539, i32 %t540, i32 0, i32 0)
  store i32 %t541, ptr %s5
  %t542 = add i32 0, 0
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
  %t543 = add i32 0, 0
  %t544 = load i32, ptr %s0
  %t545 = load i32, ptr %s4
  %t546 = call i32 @dit_f2(i32 %t544, i32 %t545, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t547 = add i32 0, 0
  call i32 @putchar(i32 76)
  call i32 @putchar(i32 119)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 95)
  %t548 = add i32 0, 0
  %t549 = load i32, ptr %s0
  %t550 = load i32, ptr %s4
  %t551 = call i32 @dit_f2(i32 %t549, i32 %t550, i32 0, i32 0)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  %t552 = add i32 0, 0
  %t553 = load i32, ptr %s0
  %t554 = add i32 0, 4
  %t555 = add i32 %t553, 4
  %t556 = call ptr @dit_ptr(i32 %t555)
  store i32 %t554, ptr %t556, !tbaa !2
  %t557 = add i32 0, 0
  %t558 = load i32, ptr %s0
  %t559 = load i32, ptr %s4
  %t560 = add i32 %t558, 5
  %t561 = call ptr @dit_ptr(i32 %t560)
  store i32 %t559, ptr %t561, !tbaa !2
  %t562 = add i32 0, 0
  %t563 = load i32, ptr %s0
  %t564 = add i32 0, 0
  %t565 = call i32 @dit_f3(i32 %t563, i32 %t564, i32 0, i32 0)
  store i32 %t565, ptr %s3
  %t566 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t567 = add i32 0, 0
  %t568 = load i32, ptr %s0
  %t569 = load i32, ptr %s3
  %t570 = call i32 @dit_f5(i32 %t568, i32 %t569, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t571 = add i32 0, 0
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
  %t572 = add i32 0, 0
  %t573 = load i32, ptr %s3
  br label %Lend_489
Lelse_489:
  %t574 = load i32, ptr %s2
  %t575 = add i32 0, 113
  %t576 = icmp eq i32 %t574, %t575
  %t577 = zext i1 %t576 to i32
  %t578 = icmp ne i32 %t577, 0
  br i1 %t578, label %Lthen_578, label %Lelse_578
Lthen_578:
  %t579 = load i32, ptr %s0
  %t580 = add i32 %t579, 7
  %t581 = call ptr @dit_ptr(i32 %t580)
  %t582 = load i32, ptr %t581, !tbaa !2
  %t583 = load i32, ptr %s0
  %t584 = add i32 %t583, 7
  %t585 = call ptr @dit_ptr(i32 %t584)
  %t586 = load i32, ptr %t585, !tbaa !2
  %t587 = add i32 0, 2
  %t588 = sdiv i32 %t586, %t587
  %t589 = add i32 0, 2
  %t590 = mul i32 %t588, %t589
  %t591 = sub i32 %t582, %t590
  %t592 = add i32 0, 0
  %t593 = icmp eq i32 %t591, %t592
  %t594 = zext i1 %t593 to i32
  %t595 = icmp ne i32 %t594, 0
  br i1 %t595, label %Lthen_595, label %Lelse_595
Lthen_595:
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
  %t596 = add i32 0, 0
  %t597 = add i32 0, -1
  %t598 = call i32 @dit_alloc(i32 %t597)
  %t599 = add i32 0, 0
  br label %Lend_595
Lelse_595:
  %t600 = add i32 0, 0
  br label %Lend_595
Lend_595:
  %t601 = phi i32 [ %t599, %Lthen_595 ], [ %t600, %Lelse_595 ]
  %t602 = load i32, ptr %s0
  %t603 = add i32 0, 0
  %t604 = call i32 @dit_f3(i32 %t602, i32 %t603, i32 0, i32 0)
  store i32 %t604, ptr %s3
  %t605 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t606 = add i32 0, 0
  %t607 = load i32, ptr %s0
  %t608 = load i32, ptr %s3
  %t609 = call i32 @dit_f5(i32 %t607, i32 %t608, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t610 = add i32 0, 0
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
  %t611 = add i32 0, 0
  %t612 = load i32, ptr %s3
  br label %Lend_578
Lelse_578:
  %t613 = load i32, ptr %s2
  %t614 = add i32 0, 119
  %t615 = icmp eq i32 %t613, %t614
  %t616 = zext i1 %t615 to i32
  %t617 = icmp ne i32 %t616, 0
  br i1 %t617, label %Lthen_617, label %Lelse_617
Lthen_617:
  %t618 = load i32, ptr %s0
  %t619 = add i32 %t618, 7
  %t620 = call ptr @dit_ptr(i32 %t619)
  %t621 = load i32, ptr %t620, !tbaa !2
  %t622 = load i32, ptr %s0
  %t623 = add i32 %t622, 7
  %t624 = call ptr @dit_ptr(i32 %t623)
  %t625 = load i32, ptr %t624, !tbaa !2
  %t626 = add i32 0, 2
  %t627 = sdiv i32 %t625, %t626
  %t628 = add i32 0, 2
  %t629 = mul i32 %t627, %t628
  %t630 = sub i32 %t621, %t629
  %t631 = add i32 0, 0
  %t632 = icmp eq i32 %t630, %t631
  %t633 = zext i1 %t632 to i32
  %t634 = icmp ne i32 %t633, 0
  br i1 %t634, label %Lthen_634, label %Lelse_634
Lthen_634:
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
  %t635 = add i32 0, 0
  %t636 = add i32 0, -1
  %t637 = call i32 @dit_alloc(i32 %t636)
  %t638 = add i32 0, 0
  br label %Lend_634
Lelse_634:
  %t639 = add i32 0, 0
  br label %Lend_634
Lend_634:
  %t640 = phi i32 [ %t638, %Lthen_634 ], [ %t639, %Lelse_634 ]
  %t641 = load i32, ptr %s0
  %t642 = add i32 0, 0
  %t643 = call i32 @dit_f1(i32 %t641, i32 %t642, i32 0, i32 0)
  store i32 %t643, ptr %s5
  %t644 = add i32 0, 0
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
  %t645 = add i32 0, 0
  %t646 = load i32, ptr %s0
  %t647 = load i32, ptr %s5
  %t648 = call i32 @dit_f5(i32 %t646, i32 %t647, i32 0, i32 0)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t649 = add i32 0, 0
  %t650 = load i32, ptr %s0
  %t651 = add i32 0, 0
  %t652 = call i32 @dit_f3(i32 %t650, i32 %t651, i32 0, i32 0)
  store i32 %t652, ptr %s3
  %t653 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t654 = add i32 0, 0
  %t655 = load i32, ptr %s0
  %t656 = load i32, ptr %s3
  %t657 = call i32 @dit_f5(i32 %t655, i32 %t656, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t658 = add i32 0, 0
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
  %t659 = add i32 0, 0
  %t660 = load i32, ptr %s3
  br label %Lend_617
Lelse_617:
  %t661 = load i32, ptr %s2
  %t662 = add i32 0, 112
  %t663 = icmp eq i32 %t661, %t662
  %t664 = zext i1 %t663 to i32
  %t665 = icmp ne i32 %t664, 0
  br i1 %t665, label %Lthen_665, label %Lelse_665
Lthen_665:
  %t666 = load i32, ptr %s0
  %t667 = add i32 %t666, 7
  %t668 = call ptr @dit_ptr(i32 %t667)
  %t669 = load i32, ptr %t668, !tbaa !2
  %t670 = load i32, ptr %s0
  %t671 = add i32 %t670, 7
  %t672 = call ptr @dit_ptr(i32 %t671)
  %t673 = load i32, ptr %t672, !tbaa !2
  %t674 = add i32 0, 2
  %t675 = sdiv i32 %t673, %t674
  %t676 = add i32 0, 2
  %t677 = mul i32 %t675, %t676
  %t678 = sub i32 %t669, %t677
  %t679 = add i32 0, 0
  %t680 = icmp eq i32 %t678, %t679
  %t681 = zext i1 %t680 to i32
  %t682 = icmp ne i32 %t681, 0
  br i1 %t682, label %Lthen_682, label %Lelse_682
Lthen_682:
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
  %t683 = add i32 0, 0
  %t684 = add i32 0, -1
  %t685 = call i32 @dit_alloc(i32 %t684)
  %t686 = add i32 0, 0
  br label %Lend_682
Lelse_682:
  %t687 = add i32 0, 0
  br label %Lend_682
Lend_682:
  %t688 = phi i32 [ %t686, %Lthen_682 ], [ %t687, %Lelse_682 ]
  %t689 = load i32, ptr %s0
  %t690 = add i32 0, 0
  %t691 = call i32 @dit_f1(i32 %t689, i32 %t690, i32 0, i32 0)
  store i32 %t691, ptr %s5
  %t692 = add i32 0, 0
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
  %t693 = add i32 0, 0
  %t694 = load i32, ptr %s0
  %t695 = load i32, ptr %s5
  %t696 = call i32 @dit_f5(i32 %t694, i32 %t695, i32 0, i32 0)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t697 = add i32 0, 0
  %t698 = load i32, ptr %s0
  %t699 = add i32 0, 0
  %t700 = call i32 @dit_f3(i32 %t698, i32 %t699, i32 0, i32 0)
  store i32 %t700, ptr %s3
  %t701 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t702 = add i32 0, 0
  %t703 = load i32, ptr %s0
  %t704 = load i32, ptr %s3
  %t705 = call i32 @dit_f5(i32 %t703, i32 %t704, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t706 = add i32 0, 0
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
  %t707 = add i32 0, 0
  %t708 = load i32, ptr %s3
  br label %Lend_665
Lelse_665:
  %t709 = load i32, ptr %s2
  %t710 = add i32 0, 84
  %t711 = icmp eq i32 %t709, %t710
  %t712 = zext i1 %t711 to i32
  %t713 = icmp ne i32 %t712, 0
  br i1 %t713, label %Lthen_713, label %Lelse_713
Lthen_713:
  %t714 = load i32, ptr %s0
  %t715 = add i32 %t714, 7
  %t716 = call ptr @dit_ptr(i32 %t715)
  %t717 = load i32, ptr %t716, !tbaa !2
  %t718 = add i32 0, 4
  %t719 = sdiv i32 %t717, %t718
  %t720 = load i32, ptr %s0
  %t721 = add i32 %t720, 7
  %t722 = call ptr @dit_ptr(i32 %t721)
  %t723 = load i32, ptr %t722, !tbaa !2
  %t724 = add i32 0, 4
  %t725 = sdiv i32 %t723, %t724
  %t726 = add i32 0, 2
  %t727 = sdiv i32 %t725, %t726
  %t728 = add i32 0, 2
  %t729 = mul i32 %t727, %t728
  %t730 = sub i32 %t719, %t729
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
  call i32 @putchar(i32 116)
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
  store i32 %t743, ptr %s4
  %t744 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t745 = add i32 0, 0
  %t746 = load i32, ptr %s0
  %t747 = load i32, ptr %s4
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
  %t750 = add i32 0, 0
  %t751 = load i32, ptr %s0
  %t752 = add i32 0, 0
  %t753 = call i32 @dit_f3(i32 %t751, i32 %t752, i32 0, i32 0)
  store i32 %t753, ptr %s3
  %t754 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t755 = add i32 0, 0
  %t756 = load i32, ptr %s0
  %t757 = load i32, ptr %s3
  %t758 = call i32 @dit_f5(i32 %t756, i32 %t757, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t759 = add i32 0, 0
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
  %t760 = add i32 0, 0
  %t761 = load i32, ptr %s0
  %t762 = load i32, ptr %s4
  %t763 = call i32 @dit_f5(i32 %t761, i32 %t762, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 10)
  %t764 = add i32 0, 0
  %t765 = load i32, ptr %s3
  br label %Lend_713
Lelse_713:
  %t766 = load i32, ptr %s2
  %t767 = add i32 0, 78
  %t768 = icmp eq i32 %t766, %t767
  %t769 = zext i1 %t768 to i32
  %t770 = icmp ne i32 %t769, 0
  br i1 %t770, label %Lthen_770, label %Lelse_770
Lthen_770:
  %t771 = load i32, ptr %s0
  %t772 = add i32 %t771, 7
  %t773 = call ptr @dit_ptr(i32 %t772)
  %t774 = load i32, ptr %t773, !tbaa !2
  %t775 = add i32 0, 8
  %t776 = sdiv i32 %t774, %t775
  %t777 = load i32, ptr %s0
  %t778 = add i32 %t777, 7
  %t779 = call ptr @dit_ptr(i32 %t778)
  %t780 = load i32, ptr %t779, !tbaa !2
  %t781 = add i32 0, 8
  %t782 = sdiv i32 %t780, %t781
  %t783 = add i32 0, 2
  %t784 = sdiv i32 %t782, %t783
  %t785 = add i32 0, 2
  %t786 = mul i32 %t784, %t785
  %t787 = sub i32 %t776, %t786
  %t788 = add i32 0, 0
  %t789 = icmp eq i32 %t787, %t788
  %t790 = zext i1 %t789 to i32
  %t791 = icmp ne i32 %t790, 0
  br i1 %t791, label %Lthen_791, label %Lelse_791
Lthen_791:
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
  %t792 = add i32 0, 0
  %t793 = add i32 0, -1
  %t794 = call i32 @dit_alloc(i32 %t793)
  %t795 = add i32 0, 0
  br label %Lend_791
Lelse_791:
  %t796 = add i32 0, 0
  br label %Lend_791
Lend_791:
  %t797 = phi i32 [ %t795, %Lthen_791 ], [ %t796, %Lelse_791 ]
  %t798 = load i32, ptr %s0
  %t799 = add i32 0, 0
  %t800 = call i32 @dit_f3(i32 %t798, i32 %t799, i32 0, i32 0)
  store i32 %t800, ptr %s3
  %t801 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t802 = add i32 0, 0
  %t803 = load i32, ptr %s0
  %t804 = load i32, ptr %s3
  %t805 = call i32 @dit_f5(i32 %t803, i32 %t804, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t806 = add i32 0, 0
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
  %t807 = add i32 0, 0
  %t808 = load i32, ptr %s3
  br label %Lend_770
Lelse_770:
  %t809 = load i32, ptr %s2
  %t810 = add i32 0, 90
  %t811 = icmp eq i32 %t809, %t810
  %t812 = zext i1 %t811 to i32
  %t813 = icmp ne i32 %t812, 0
  br i1 %t813, label %Lthen_813, label %Lelse_813
Lthen_813:
  %t814 = load i32, ptr %s0
  %t815 = add i32 %t814, 7
  %t816 = call ptr @dit_ptr(i32 %t815)
  %t817 = load i32, ptr %t816, !tbaa !2
  %t818 = add i32 0, 8
  %t819 = sdiv i32 %t817, %t818
  %t820 = load i32, ptr %s0
  %t821 = add i32 %t820, 7
  %t822 = call ptr @dit_ptr(i32 %t821)
  %t823 = load i32, ptr %t822, !tbaa !2
  %t824 = add i32 0, 8
  %t825 = sdiv i32 %t823, %t824
  %t826 = add i32 0, 2
  %t827 = sdiv i32 %t825, %t826
  %t828 = add i32 0, 2
  %t829 = mul i32 %t827, %t828
  %t830 = sub i32 %t819, %t829
  %t831 = add i32 0, 0
  %t832 = icmp eq i32 %t830, %t831
  %t833 = zext i1 %t832 to i32
  %t834 = icmp ne i32 %t833, 0
  br i1 %t834, label %Lthen_834, label %Lelse_834
Lthen_834:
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
  %t835 = add i32 0, 0
  %t836 = add i32 0, -1
  %t837 = call i32 @dit_alloc(i32 %t836)
  %t838 = add i32 0, 0
  br label %Lend_834
Lelse_834:
  %t839 = add i32 0, 0
  br label %Lend_834
Lend_834:
  %t840 = phi i32 [ %t838, %Lthen_834 ], [ %t839, %Lelse_834 ]
  %t841 = load i32, ptr %s0
  %t842 = add i32 0, 0
  %t843 = call i32 @dit_f1(i32 %t841, i32 %t842, i32 0, i32 0)
  store i32 %t843, ptr %s5
  %t844 = add i32 0, 0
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
  %t845 = add i32 0, 0
  %t846 = load i32, ptr %s0
  %t847 = load i32, ptr %s5
  %t848 = call i32 @dit_f5(i32 %t846, i32 %t847, i32 0, i32 0)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t849 = add i32 0, 0
  %t850 = load i32, ptr %s0
  %t851 = add i32 0, 0
  %t852 = call i32 @dit_f3(i32 %t850, i32 %t851, i32 0, i32 0)
  store i32 %t852, ptr %s3
  %t853 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t854 = add i32 0, 0
  %t855 = load i32, ptr %s0
  %t856 = load i32, ptr %s3
  %t857 = call i32 @dit_f5(i32 %t855, i32 %t856, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t858 = add i32 0, 0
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
  %t859 = add i32 0, 0
  %t860 = load i32, ptr %s3
  br label %Lend_813
Lelse_813:
  %t861 = load i32, ptr %s2
  %t862 = add i32 0, 66
  %t863 = icmp eq i32 %t861, %t862
  %t864 = zext i1 %t863 to i32
  %t865 = icmp ne i32 %t864, 0
  br i1 %t865, label %Lthen_865, label %Lelse_865
Lthen_865:
  %t866 = load i32, ptr %s0
  %t867 = add i32 %t866, 7
  %t868 = call ptr @dit_ptr(i32 %t867)
  %t869 = load i32, ptr %t868, !tbaa !2
  %t870 = add i32 0, 8
  %t871 = sdiv i32 %t869, %t870
  %t872 = load i32, ptr %s0
  %t873 = add i32 %t872, 7
  %t874 = call ptr @dit_ptr(i32 %t873)
  %t875 = load i32, ptr %t874, !tbaa !2
  %t876 = add i32 0, 8
  %t877 = sdiv i32 %t875, %t876
  %t878 = add i32 0, 2
  %t879 = sdiv i32 %t877, %t878
  %t880 = add i32 0, 2
  %t881 = mul i32 %t879, %t880
  %t882 = sub i32 %t871, %t881
  %t883 = add i32 0, 0
  %t884 = icmp eq i32 %t882, %t883
  %t885 = zext i1 %t884 to i32
  %t886 = icmp ne i32 %t885, 0
  br i1 %t886, label %Lthen_886, label %Lelse_886
Lthen_886:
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
  %t887 = add i32 0, 0
  %t888 = add i32 0, -1
  %t889 = call i32 @dit_alloc(i32 %t888)
  %t890 = add i32 0, 0
  br label %Lend_886
Lelse_886:
  %t891 = add i32 0, 0
  br label %Lend_886
Lend_886:
  %t892 = phi i32 [ %t890, %Lthen_886 ], [ %t891, %Lelse_886 ]
  %t893 = load i32, ptr %s0
  %t894 = add i32 0, 0
  %t895 = call i32 @dit_f1(i32 %t893, i32 %t894, i32 0, i32 0)
  store i32 %t895, ptr %s5
  %t896 = add i32 0, 0
  %t897 = load i32, ptr %s0
  %t898 = add i32 0, 0
  %t899 = call i32 @dit_f3(i32 %t897, i32 %t898, i32 0, i32 0)
  store i32 %t899, ptr %s3
  %t900 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t901 = add i32 0, 0
  %t902 = load i32, ptr %s0
  %t903 = load i32, ptr %s3
  %t904 = call i32 @dit_f5(i32 %t902, i32 %t903, i32 0, i32 0)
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
  %t905 = add i32 0, 0
  %t906 = load i32, ptr %s0
  %t907 = load i32, ptr %s5
  %t908 = call i32 @dit_f5(i32 %t906, i32 %t907, i32 0, i32 0)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t909 = add i32 0, 0
  %t910 = load i32, ptr %s3
  br label %Lend_865
Lelse_865:
  %t911 = load i32, ptr %s2
  %t912 = add i32 0, 89
  %t913 = icmp eq i32 %t911, %t912
  %t914 = zext i1 %t913 to i32
  %t915 = icmp ne i32 %t914, 0
  br i1 %t915, label %Lthen_915, label %Lelse_915
Lthen_915:
  %t916 = load i32, ptr %s0
  %t917 = add i32 %t916, 7
  %t918 = call ptr @dit_ptr(i32 %t917)
  %t919 = load i32, ptr %t918, !tbaa !2
  %t920 = add i32 0, 8
  %t921 = sdiv i32 %t919, %t920
  %t922 = load i32, ptr %s0
  %t923 = add i32 %t922, 7
  %t924 = call ptr @dit_ptr(i32 %t923)
  %t925 = load i32, ptr %t924, !tbaa !2
  %t926 = add i32 0, 8
  %t927 = sdiv i32 %t925, %t926
  %t928 = add i32 0, 2
  %t929 = sdiv i32 %t927, %t928
  %t930 = add i32 0, 2
  %t931 = mul i32 %t929, %t930
  %t932 = sub i32 %t921, %t931
  %t933 = add i32 0, 0
  %t934 = icmp eq i32 %t932, %t933
  %t935 = zext i1 %t934 to i32
  %t936 = icmp ne i32 %t935, 0
  br i1 %t936, label %Lthen_936, label %Lelse_936
Lthen_936:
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
  %t937 = add i32 0, 0
  %t938 = add i32 0, -1
  %t939 = call i32 @dit_alloc(i32 %t938)
  %t940 = add i32 0, 0
  br label %Lend_936
Lelse_936:
  %t941 = add i32 0, 0
  br label %Lend_936
Lend_936:
  %t942 = phi i32 [ %t940, %Lthen_936 ], [ %t941, %Lelse_936 ]
  %t943 = load i32, ptr %s0
  %t944 = add i32 0, 0
  %t945 = call i32 @dit_f1(i32 %t943, i32 %t944, i32 0, i32 0)
  store i32 %t945, ptr %s5
  %t946 = add i32 0, 0
  %t947 = load i32, ptr %s0
  %t948 = add i32 0, 0
  %t949 = call i32 @dit_f3(i32 %t947, i32 %t948, i32 0, i32 0)
  store i32 %t949, ptr %s3
  %t950 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t951 = add i32 0, 0
  %t952 = load i32, ptr %s0
  %t953 = load i32, ptr %s3
  %t954 = call i32 @dit_f5(i32 %t952, i32 %t953, i32 0, i32 0)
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
  %t955 = add i32 0, 0
  %t956 = load i32, ptr %s0
  %t957 = load i32, ptr %s5
  %t958 = call i32 @dit_f5(i32 %t956, i32 %t957, i32 0, i32 0)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t959 = add i32 0, 0
  %t960 = load i32, ptr %s3
  br label %Lend_915
Lelse_915:
  %t961 = load i32, ptr %s2
  %t962 = add i32 0, 120
  %t963 = icmp eq i32 %t961, %t962
  %t964 = zext i1 %t963 to i32
  %t965 = icmp ne i32 %t964, 0
  br i1 %t965, label %Lthen_965, label %Lelse_965
Lthen_965:
  %t966 = load i32, ptr %s0
  %t967 = add i32 %t966, 7
  %t968 = call ptr @dit_ptr(i32 %t967)
  %t969 = load i32, ptr %t968, !tbaa !2
  %t970 = add i32 0, 8
  %t971 = sdiv i32 %t969, %t970
  %t972 = load i32, ptr %s0
  %t973 = add i32 %t972, 7
  %t974 = call ptr @dit_ptr(i32 %t973)
  %t975 = load i32, ptr %t974, !tbaa !2
  %t976 = add i32 0, 8
  %t977 = sdiv i32 %t975, %t976
  %t978 = add i32 0, 2
  %t979 = sdiv i32 %t977, %t978
  %t980 = add i32 0, 2
  %t981 = mul i32 %t979, %t980
  %t982 = sub i32 %t971, %t981
  %t983 = add i32 0, 0
  %t984 = icmp eq i32 %t982, %t983
  %t985 = zext i1 %t984 to i32
  %t986 = icmp ne i32 %t985, 0
  br i1 %t986, label %Lthen_986, label %Lelse_986
Lthen_986:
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
  %t987 = add i32 0, 0
  %t988 = add i32 0, -1
  %t989 = call i32 @dit_alloc(i32 %t988)
  %t990 = add i32 0, 0
  br label %Lend_986
Lelse_986:
  %t991 = add i32 0, 0
  br label %Lend_986
Lend_986:
  %t992 = phi i32 [ %t990, %Lthen_986 ], [ %t991, %Lelse_986 ]
  %t993 = load i32, ptr %s0
  %t994 = add i32 0, 0
  %t995 = call i32 @dit_f1(i32 %t993, i32 %t994, i32 0, i32 0)
  store i32 %t995, ptr %s5
  %t996 = add i32 0, 0
  %t997 = load i32, ptr %s0
  %t998 = add i32 0, 0
  %t999 = call i32 @dit_f3(i32 %t997, i32 %t998, i32 0, i32 0)
  store i32 %t999, ptr %s3
  %t1000 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t1001 = add i32 0, 0
  %t1002 = load i32, ptr %s0
  %t1003 = load i32, ptr %s3
  %t1004 = call i32 @dit_f5(i32 %t1002, i32 %t1003, i32 0, i32 0)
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
  %t1005 = add i32 0, 0
  %t1006 = load i32, ptr %s0
  %t1007 = load i32, ptr %s5
  %t1008 = call i32 @dit_f5(i32 %t1006, i32 %t1007, i32 0, i32 0)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t1009 = add i32 0, 0
  %t1010 = load i32, ptr %s3
  br label %Lend_965
Lelse_965:
  %t1011 = load i32, ptr %s2
  %t1012 = add i32 0, 109
  %t1013 = icmp eq i32 %t1011, %t1012
  %t1014 = zext i1 %t1013 to i32
  %t1015 = icmp ne i32 %t1014, 0
  br i1 %t1015, label %Lthen_1015, label %Lelse_1015
Lthen_1015:
  %t1016 = load i32, ptr %s0
  %t1017 = add i32 %t1016, 7
  %t1018 = call ptr @dit_ptr(i32 %t1017)
  %t1019 = load i32, ptr %t1018, !tbaa !2
  %t1020 = add i32 0, 16
  %t1021 = sdiv i32 %t1019, %t1020
  %t1022 = load i32, ptr %s0
  %t1023 = add i32 %t1022, 7
  %t1024 = call ptr @dit_ptr(i32 %t1023)
  %t1025 = load i32, ptr %t1024, !tbaa !2
  %t1026 = add i32 0, 16
  %t1027 = sdiv i32 %t1025, %t1026
  %t1028 = add i32 0, 2
  %t1029 = sdiv i32 %t1027, %t1028
  %t1030 = add i32 0, 2
  %t1031 = mul i32 %t1029, %t1030
  %t1032 = sub i32 %t1021, %t1031
  %t1033 = add i32 0, 0
  %t1034 = icmp eq i32 %t1032, %t1033
  %t1035 = zext i1 %t1034 to i32
  %t1036 = icmp ne i32 %t1035, 0
  br i1 %t1036, label %Lthen_1036, label %Lelse_1036
Lthen_1036:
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
  %t1037 = add i32 0, 0
  %t1038 = add i32 0, -1
  %t1039 = call i32 @dit_alloc(i32 %t1038)
  %t1040 = add i32 0, 0
  br label %Lend_1036
Lelse_1036:
  %t1041 = add i32 0, 0
  br label %Lend_1036
Lend_1036:
  %t1042 = phi i32 [ %t1040, %Lthen_1036 ], [ %t1041, %Lelse_1036 ]
  %t1043 = load i32, ptr %s0
  %t1044 = add i32 0, 0
  %t1045 = call i32 @dit_f1(i32 %t1043, i32 %t1044, i32 0, i32 0)
  store i32 %t1045, ptr %s5
  %t1046 = add i32 0, 0
  %t1047 = load i32, ptr %s0
  %t1048 = add i32 0, 0
  %t1049 = call i32 @dit_f1(i32 %t1047, i32 %t1048, i32 0, i32 0)
  store i32 %t1049, ptr %s6
  %t1050 = add i32 0, 0
  %t1051 = load i32, ptr %s0
  %t1052 = add i32 0, 0
  %t1053 = call i32 @dit_f1(i32 %t1051, i32 %t1052, i32 0, i32 0)
  store i32 %t1053, ptr %s7
  %t1054 = add i32 0, 0
  %t1055 = load i32, ptr %s0
  %t1056 = add i32 0, 0
  %t1057 = call i32 @dit_f3(i32 %t1055, i32 %t1056, i32 0, i32 0)
  store i32 %t1057, ptr %s3
  %t1058 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t1059 = add i32 0, 0
  %t1060 = load i32, ptr %s0
  %t1061 = load i32, ptr %s3
  %t1062 = call i32 @dit_f5(i32 %t1060, i32 %t1061, i32 0, i32 0)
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
  %t1063 = add i32 0, 0
  %t1064 = load i32, ptr %s0
  %t1065 = load i32, ptr %s5
  %t1066 = call i32 @dit_f5(i32 %t1064, i32 %t1065, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t1067 = add i32 0, 0
  %t1068 = load i32, ptr %s0
  %t1069 = load i32, ptr %s6
  %t1070 = call i32 @dit_f5(i32 %t1068, i32 %t1069, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t1071 = add i32 0, 0
  %t1072 = load i32, ptr %s0
  %t1073 = load i32, ptr %s7
  %t1074 = call i32 @dit_f5(i32 %t1072, i32 %t1073, i32 0, i32 0)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t1075 = add i32 0, 0
  %t1076 = load i32, ptr %s3
  br label %Lend_1015
Lelse_1015:
  %t1077 = load i32, ptr %s2
  %t1078 = add i32 0, 111
  %t1079 = icmp eq i32 %t1077, %t1078
  %t1080 = zext i1 %t1079 to i32
  %t1081 = icmp ne i32 %t1080, 0
  br i1 %t1081, label %Lthen_1081, label %Lelse_1081
Lthen_1081:
  %t1082 = load i32, ptr %s0
  %t1083 = add i32 %t1082, 7
  %t1084 = call ptr @dit_ptr(i32 %t1083)
  %t1085 = load i32, ptr %t1084, !tbaa !2
  %t1086 = add i32 0, 8
  %t1087 = sdiv i32 %t1085, %t1086
  %t1088 = load i32, ptr %s0
  %t1089 = add i32 %t1088, 7
  %t1090 = call ptr @dit_ptr(i32 %t1089)
  %t1091 = load i32, ptr %t1090, !tbaa !2
  %t1092 = add i32 0, 8
  %t1093 = sdiv i32 %t1091, %t1092
  %t1094 = add i32 0, 2
  %t1095 = sdiv i32 %t1093, %t1094
  %t1096 = add i32 0, 2
  %t1097 = mul i32 %t1095, %t1096
  %t1098 = sub i32 %t1087, %t1097
  %t1099 = add i32 0, 0
  %t1100 = icmp eq i32 %t1098, %t1099
  %t1101 = zext i1 %t1100 to i32
  %t1102 = icmp ne i32 %t1101, 0
  br i1 %t1102, label %Lthen_1102, label %Lelse_1102
Lthen_1102:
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
  %t1103 = add i32 0, 0
  %t1104 = add i32 0, -1
  %t1105 = call i32 @dit_alloc(i32 %t1104)
  %t1106 = add i32 0, 0
  br label %Lend_1102
Lelse_1102:
  %t1107 = add i32 0, 0
  br label %Lend_1102
Lend_1102:
  %t1108 = phi i32 [ %t1106, %Lthen_1102 ], [ %t1107, %Lelse_1102 ]
  %t1109 = load i32, ptr %s0
  %t1110 = add i32 0, 0
  %t1111 = call i32 @dit_f1(i32 %t1109, i32 %t1110, i32 0, i32 0)
  store i32 %t1111, ptr %s5
  %t1112 = add i32 0, 0
  %t1113 = load i32, ptr %s0
  %t1114 = add i32 0, 0
  %t1115 = call i32 @dit_f1(i32 %t1113, i32 %t1114, i32 0, i32 0)
  store i32 %t1115, ptr %s6
  %t1116 = add i32 0, 0
  %t1117 = load i32, ptr %s0
  %t1118 = add i32 0, 0
  %t1119 = call i32 @dit_f1(i32 %t1117, i32 %t1118, i32 0, i32 0)
  store i32 %t1119, ptr %s7
  %t1120 = add i32 0, 0
  %t1121 = load i32, ptr %s0
  %t1122 = add i32 0, 0
  %t1123 = call i32 @dit_f3(i32 %t1121, i32 %t1122, i32 0, i32 0)
  store i32 %t1123, ptr %s3
  %t1124 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t1125 = add i32 0, 0
  %t1126 = load i32, ptr %s0
  %t1127 = load i32, ptr %s3
  %t1128 = call i32 @dit_f5(i32 %t1126, i32 %t1127, i32 0, i32 0)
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
  %t1129 = add i32 0, 0
  %t1130 = load i32, ptr %s0
  %t1131 = load i32, ptr %s5
  %t1132 = call i32 @dit_f5(i32 %t1130, i32 %t1131, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t1133 = add i32 0, 0
  %t1134 = load i32, ptr %s0
  %t1135 = load i32, ptr %s6
  %t1136 = call i32 @dit_f5(i32 %t1134, i32 %t1135, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t1137 = add i32 0, 0
  %t1138 = load i32, ptr %s0
  %t1139 = load i32, ptr %s7
  %t1140 = call i32 @dit_f5(i32 %t1138, i32 %t1139, i32 0, i32 0)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t1141 = add i32 0, 0
  %t1142 = load i32, ptr %s3
  br label %Lend_1081
Lelse_1081:
  %t1143 = load i32, ptr %s2
  %t1144 = add i32 0, 70
  %t1145 = icmp eq i32 %t1143, %t1144
  %t1146 = zext i1 %t1145 to i32
  %t1147 = icmp ne i32 %t1146, 0
  br i1 %t1147, label %Lthen_1147, label %Lelse_1147
Lthen_1147:
  %t1148 = load i32, ptr %s0
  %t1149 = add i32 %t1148, 7
  %t1150 = call ptr @dit_ptr(i32 %t1149)
  %t1151 = load i32, ptr %t1150, !tbaa !2
  %t1152 = add i32 0, 8
  %t1153 = sdiv i32 %t1151, %t1152
  %t1154 = load i32, ptr %s0
  %t1155 = add i32 %t1154, 7
  %t1156 = call ptr @dit_ptr(i32 %t1155)
  %t1157 = load i32, ptr %t1156, !tbaa !2
  %t1158 = add i32 0, 8
  %t1159 = sdiv i32 %t1157, %t1158
  %t1160 = add i32 0, 2
  %t1161 = sdiv i32 %t1159, %t1160
  %t1162 = add i32 0, 2
  %t1163 = mul i32 %t1161, %t1162
  %t1164 = sub i32 %t1153, %t1163
  %t1165 = add i32 0, 0
  %t1166 = icmp eq i32 %t1164, %t1165
  %t1167 = zext i1 %t1166 to i32
  %t1168 = icmp ne i32 %t1167, 0
  br i1 %t1168, label %Lthen_1168, label %Lelse_1168
Lthen_1168:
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
  %t1169 = add i32 0, 0
  %t1170 = add i32 0, -1
  %t1171 = call i32 @dit_alloc(i32 %t1170)
  %t1172 = add i32 0, 0
  br label %Lend_1168
Lelse_1168:
  %t1173 = add i32 0, 0
  br label %Lend_1168
Lend_1168:
  %t1174 = phi i32 [ %t1172, %Lthen_1168 ], [ %t1173, %Lelse_1168 ]
  %t1175 = load i32, ptr %s0
  %t1176 = add i32 0, 0
  %t1177 = call i32 @dit_f3(i32 %t1175, i32 %t1176, i32 0, i32 0)
  store i32 %t1177, ptr %s3
  %t1178 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t1179 = add i32 0, 0
  %t1180 = load i32, ptr %s0
  %t1181 = load i32, ptr %s3
  %t1182 = call i32 @dit_f5(i32 %t1180, i32 %t1181, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t1183 = add i32 0, 0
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
  %t1184 = add i32 0, 0
  %t1185 = load i32, ptr %s3
  br label %Lend_1147
Lelse_1147:
  %t1186 = load i32, ptr %s2
  %t1187 = add i32 0, 114
  %t1188 = icmp eq i32 %t1186, %t1187
  %t1189 = zext i1 %t1188 to i32
  %t1190 = icmp ne i32 %t1189, 0
  br i1 %t1190, label %Lthen_1190, label %Lelse_1190
Lthen_1190:
  %t1191 = load i32, ptr %s0
  %t1192 = add i32 %t1191, 7
  %t1193 = call ptr @dit_ptr(i32 %t1192)
  %t1194 = load i32, ptr %t1193, !tbaa !2
  %t1195 = add i32 0, 8
  %t1196 = sdiv i32 %t1194, %t1195
  %t1197 = load i32, ptr %s0
  %t1198 = add i32 %t1197, 7
  %t1199 = call ptr @dit_ptr(i32 %t1198)
  %t1200 = load i32, ptr %t1199, !tbaa !2
  %t1201 = add i32 0, 8
  %t1202 = sdiv i32 %t1200, %t1201
  %t1203 = add i32 0, 2
  %t1204 = sdiv i32 %t1202, %t1203
  %t1205 = add i32 0, 2
  %t1206 = mul i32 %t1204, %t1205
  %t1207 = sub i32 %t1196, %t1206
  %t1208 = add i32 0, 0
  %t1209 = icmp eq i32 %t1207, %t1208
  %t1210 = zext i1 %t1209 to i32
  %t1211 = icmp ne i32 %t1210, 0
  br i1 %t1211, label %Lthen_1211, label %Lelse_1211
Lthen_1211:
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
  %t1212 = add i32 0, 0
  %t1213 = add i32 0, -1
  %t1214 = call i32 @dit_alloc(i32 %t1213)
  %t1215 = add i32 0, 0
  br label %Lend_1211
Lelse_1211:
  %t1216 = add i32 0, 0
  br label %Lend_1211
Lend_1211:
  %t1217 = phi i32 [ %t1215, %Lthen_1211 ], [ %t1216, %Lelse_1211 ]
  %t1218 = load i32, ptr %s0
  %t1219 = add i32 0, 0
  %t1220 = call i32 @dit_f1(i32 %t1218, i32 %t1219, i32 0, i32 0)
  store i32 %t1220, ptr %s4
  %t1221 = add i32 0, 0
  %t1222 = load i32, ptr %s0
  %t1223 = add i32 0, 0
  %t1224 = call i32 @dit_f1(i32 %t1222, i32 %t1223, i32 0, i32 0)
  store i32 %t1224, ptr %s5
  %t1225 = add i32 0, 0
  %t1226 = load i32, ptr %s0
  %t1227 = add i32 0, 0
  %t1228 = call i32 @dit_f1(i32 %t1226, i32 %t1227, i32 0, i32 0)
  store i32 %t1228, ptr %s6
  %t1229 = add i32 0, 0
  %t1230 = load i32, ptr %s0
  %t1231 = add i32 0, 0
  %t1232 = call i32 @dit_f3(i32 %t1230, i32 %t1231, i32 0, i32 0)
  store i32 %t1232, ptr %s3
  %t1233 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t1234 = add i32 0, 0
  %t1235 = load i32, ptr %s0
  %t1236 = load i32, ptr %s3
  %t1237 = call i32 @dit_f5(i32 %t1235, i32 %t1236, i32 0, i32 0)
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
  %t1238 = add i32 0, 0
  %t1239 = load i32, ptr %s0
  %t1240 = load i32, ptr %s4
  %t1241 = call i32 @dit_f5(i32 %t1239, i32 %t1240, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t1242 = add i32 0, 0
  %t1243 = load i32, ptr %s0
  %t1244 = load i32, ptr %s5
  %t1245 = call i32 @dit_f5(i32 %t1243, i32 %t1244, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t1246 = add i32 0, 0
  %t1247 = load i32, ptr %s0
  %t1248 = load i32, ptr %s6
  %t1249 = call i32 @dit_f5(i32 %t1247, i32 %t1248, i32 0, i32 0)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t1250 = add i32 0, 0
  %t1251 = load i32, ptr %s3
  br label %Lend_1190
Lelse_1190:
  %t1252 = load i32, ptr %s2
  %t1253 = add i32 0, 115
  %t1254 = icmp eq i32 %t1252, %t1253
  %t1255 = zext i1 %t1254 to i32
  %t1256 = icmp ne i32 %t1255, 0
  br i1 %t1256, label %Lthen_1256, label %Lelse_1256
Lthen_1256:
  %t1257 = load i32, ptr %s0
  %t1258 = add i32 %t1257, 7
  %t1259 = call ptr @dit_ptr(i32 %t1258)
  %t1260 = load i32, ptr %t1259, !tbaa !2
  %t1261 = add i32 0, 8
  %t1262 = sdiv i32 %t1260, %t1261
  %t1263 = load i32, ptr %s0
  %t1264 = add i32 %t1263, 7
  %t1265 = call ptr @dit_ptr(i32 %t1264)
  %t1266 = load i32, ptr %t1265, !tbaa !2
  %t1267 = add i32 0, 8
  %t1268 = sdiv i32 %t1266, %t1267
  %t1269 = add i32 0, 2
  %t1270 = sdiv i32 %t1268, %t1269
  %t1271 = add i32 0, 2
  %t1272 = mul i32 %t1270, %t1271
  %t1273 = sub i32 %t1262, %t1272
  %t1274 = add i32 0, 0
  %t1275 = icmp eq i32 %t1273, %t1274
  %t1276 = zext i1 %t1275 to i32
  %t1277 = icmp ne i32 %t1276, 0
  br i1 %t1277, label %Lthen_1277, label %Lelse_1277
Lthen_1277:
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
  %t1278 = add i32 0, 0
  %t1279 = add i32 0, -1
  %t1280 = call i32 @dit_alloc(i32 %t1279)
  %t1281 = add i32 0, 0
  br label %Lend_1277
Lelse_1277:
  %t1282 = add i32 0, 0
  br label %Lend_1277
Lend_1277:
  %t1283 = phi i32 [ %t1281, %Lthen_1277 ], [ %t1282, %Lelse_1277 ]
  %t1284 = load i32, ptr %s0
  %t1285 = add i32 0, 0
  %t1286 = call i32 @dit_f1(i32 %t1284, i32 %t1285, i32 0, i32 0)
  store i32 %t1286, ptr %s4
  %t1287 = add i32 0, 0
  %t1288 = load i32, ptr %s0
  %t1289 = add i32 0, 0
  %t1290 = call i32 @dit_f1(i32 %t1288, i32 %t1289, i32 0, i32 0)
  store i32 %t1290, ptr %s5
  %t1291 = add i32 0, 0
  %t1292 = load i32, ptr %s0
  %t1293 = add i32 0, 0
  %t1294 = call i32 @dit_f1(i32 %t1292, i32 %t1293, i32 0, i32 0)
  store i32 %t1294, ptr %s6
  %t1295 = add i32 0, 0
  %t1296 = load i32, ptr %s0
  %t1297 = add i32 0, 0
  %t1298 = call i32 @dit_f3(i32 %t1296, i32 %t1297, i32 0, i32 0)
  store i32 %t1298, ptr %s3
  %t1299 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t1300 = add i32 0, 0
  %t1301 = load i32, ptr %s0
  %t1302 = load i32, ptr %s3
  %t1303 = call i32 @dit_f5(i32 %t1301, i32 %t1302, i32 0, i32 0)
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
  %t1304 = add i32 0, 0
  %t1305 = load i32, ptr %s0
  %t1306 = load i32, ptr %s4
  %t1307 = call i32 @dit_f5(i32 %t1305, i32 %t1306, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t1308 = add i32 0, 0
  %t1309 = load i32, ptr %s0
  %t1310 = load i32, ptr %s5
  %t1311 = call i32 @dit_f5(i32 %t1309, i32 %t1310, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t1312 = add i32 0, 0
  %t1313 = load i32, ptr %s0
  %t1314 = load i32, ptr %s6
  %t1315 = call i32 @dit_f5(i32 %t1313, i32 %t1314, i32 0, i32 0)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t1316 = add i32 0, 0
  %t1317 = load i32, ptr %s3
  br label %Lend_1256
Lelse_1256:
  %t1318 = load i32, ptr %s2
  %t1319 = add i32 0, 98
  %t1320 = icmp eq i32 %t1318, %t1319
  %t1321 = zext i1 %t1320 to i32
  %t1322 = icmp ne i32 %t1321, 0
  br i1 %t1322, label %Lthen_1322, label %Lelse_1322
Lthen_1322:
  %t1323 = load i32, ptr %s0
  %t1324 = add i32 0, 0
  %t1325 = call i32 @dit_f1(i32 %t1323, i32 %t1324, i32 0, i32 0)
  store i32 %t1325, ptr %s5
  %t1326 = add i32 0, 0
  br label %Lwc_1327
Lwc_1327:
  %t1328 = load i32, ptr %s0
  %t1329 = add i32 %t1328, 1
  %t1330 = call ptr @dit_ptr(i32 %t1329)
  %t1331 = load i32, ptr %t1330, !tbaa !2
  %t1332 = load i32, ptr %s0
  %t1333 = add i32 %t1332, 2
  %t1334 = call ptr @dit_ptr(i32 %t1333)
  %t1335 = load i32, ptr %t1334, !tbaa !2
  %t1336 = icmp slt i32 %t1331, %t1335
  %t1337 = zext i1 %t1336 to i32
  %t1338 = icmp ne i32 %t1337, 0
  br i1 %t1338, label %Lthen_1338, label %Lelse_1338
Lthen_1338:
  %t1339 = load i32, ptr %s0
  %t1340 = call ptr @dit_ptr(i32 %t1339)
  %t1341 = load i32, ptr %t1340, !tbaa !2
  %t1342 = load i32, ptr %s0
  %t1343 = add i32 %t1342, 1
  %t1344 = call ptr @dit_ptr(i32 %t1343)
  %t1345 = load i32, ptr %t1344, !tbaa !2
  %t1346 = add i32 %t1341, 2
  %t1347 = call ptr @dit_ptr(i32 %t1346)
  %t1348 = load i32, ptr %t1347, !tbaa !2
  %t1349 = add i32 %t1348, %t1345
  %t1350 = call ptr @dit_ptr(i32 %t1349)
  %t1351 = load i32, ptr %t1350, !tbaa !2
  %t1352 = add i32 0, 32
  %t1353 = icmp eq i32 %t1351, %t1352
  %t1354 = zext i1 %t1353 to i32
  br label %Lend_1338
Lelse_1338:
  %t1355 = add i32 0, 0
  %t1356 = add i32 0, 1
  %t1357 = icmp eq i32 %t1355, %t1356
  %t1358 = zext i1 %t1357 to i32
  br label %Lend_1338
Lend_1338:
  %t1359 = phi i32 [ %t1354, %Lthen_1338 ], [ %t1358, %Lelse_1338 ]
  %t1360 = icmp ne i32 %t1359, 0
  br i1 %t1360, label %Lwb_1327, label %Lwe_1327
Lwb_1327:
  %t1361 = load i32, ptr %s0
  %t1362 = load i32, ptr %s0
  %t1363 = add i32 %t1362, 1
  %t1364 = call ptr @dit_ptr(i32 %t1363)
  %t1365 = load i32, ptr %t1364, !tbaa !2
  %t1366 = add i32 0, 1
  %t1367 = add i32 %t1365, %t1366
  %t1368 = add i32 %t1361, 1
  %t1369 = call ptr @dit_ptr(i32 %t1368)
  store i32 %t1367, ptr %t1369, !tbaa !2
  %t1370 = add i32 0, 0
  br label %Lwc_1327
Lwe_1327:
  %t1371 = add i32 0, 0
  %t1372 = load i32, ptr %s0
  %t1373 = add i32 0, 0
  %t1374 = call i32 @dit_f4(i32 %t1372, i32 %t1373, i32 0, i32 0)
  store i32 %t1374, ptr %s4
  %t1375 = add i32 0, 0
  %t1376 = add i32 0, 0
  store i32 %t1376, ptr %s7
  %t1377 = add i32 0, 0
  %t1378 = load i32, ptr %s0
  %t1379 = add i32 0, 0
  %t1380 = call i32 @dit_f4(i32 %t1378, i32 %t1379, i32 0, i32 0)
  store i32 %t1380, ptr %s4
  %t1381 = add i32 0, 0
  br label %Lwc_1382
Lwc_1382:
  %t1383 = load i32, ptr %s4
  %t1384 = add i32 0, 34
  %t1385 = icmp ne i32 %t1383, %t1384
  %t1386 = zext i1 %t1385 to i32
  %t1387 = icmp ne i32 %t1386, 0
  br i1 %t1387, label %Lwb_1382, label %Lwe_1382
Lwb_1382:
  %t1388 = load i32, ptr %s4
  %t1389 = add i32 0, 92
  %t1390 = icmp eq i32 %t1388, %t1389
  %t1391 = zext i1 %t1390 to i32
  %t1392 = icmp ne i32 %t1391, 0
  br i1 %t1392, label %Lthen_1392, label %Lelse_1392
Lthen_1392:
  %t1393 = load i32, ptr %s0
  %t1394 = add i32 0, 0
  %t1395 = call i32 @dit_f4(i32 %t1393, i32 %t1394, i32 0, i32 0)
  store i32 %t1395, ptr %s6
  %t1396 = add i32 0, 0
  %t1397 = add i32 0, 0
  br label %Lend_1392
Lelse_1392:
  %t1398 = add i32 0, 0
  br label %Lend_1392
Lend_1392:
  %t1399 = phi i32 [ %t1397, %Lthen_1392 ], [ %t1398, %Lelse_1392 ]
  %t1400 = load i32, ptr %s7
  %t1401 = add i32 0, 1
  %t1402 = add i32 %t1400, %t1401
  store i32 %t1402, ptr %s7
  %t1403 = add i32 0, 0
  %t1404 = load i32, ptr %s0
  %t1405 = add i32 0, 0
  %t1406 = call i32 @dit_f4(i32 %t1404, i32 %t1405, i32 0, i32 0)
  store i32 %t1406, ptr %s4
  %t1407 = add i32 0, 0
  br label %Lwc_1382
Lwe_1382:
  %t1408 = add i32 0, 0
  %t1409 = load i32, ptr %s0
  %t1410 = add i32 0, 0
  %t1411 = call i32 @dit_f3(i32 %t1409, i32 %t1410, i32 0, i32 0)
  store i32 %t1411, ptr %s3
  %t1412 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t1413 = add i32 0, 0
  %t1414 = load i32, ptr %s0
  %t1415 = load i32, ptr %s3
  %t1416 = call i32 @dit_f5(i32 %t1414, i32 %t1415, i32 0, i32 0)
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
  %t1417 = add i32 0, 0
  %t1418 = load i32, ptr %s0
  %t1419 = load i32, ptr %s7
  %t1420 = call i32 @dit_f2(i32 %t1418, i32 %t1419, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t1421 = add i32 0, 0
  %t1422 = load i32, ptr %s3
  br label %Lend_1322
Lelse_1322:
  %t1423 = load i32, ptr %s2
  %t1424 = add i32 0, 67
  %t1425 = icmp eq i32 %t1423, %t1424
  %t1426 = zext i1 %t1425 to i32
  %t1427 = icmp ne i32 %t1426, 0
  br i1 %t1427, label %Lthen_1427, label %Lelse_1427
Lthen_1427:
  %t1428 = load i32, ptr %s0
  %t1429 = call i32 @dit_f11(i32 %t1428, i32 0, i32 0, i32 0)
  br label %Lend_1427
Lelse_1427:
  %t1430 = load i32, ptr %s2
  %t1431 = add i32 0, 81
  %t1432 = icmp eq i32 %t1430, %t1431
  %t1433 = zext i1 %t1432 to i32
  %t1434 = icmp ne i32 %t1433, 0
  br i1 %t1434, label %Lthen_1434, label %Lelse_1434
Lthen_1434:
  %t1435 = load i32, ptr %s0
  %t1436 = add i32 %t1435, 7
  %t1437 = call ptr @dit_ptr(i32 %t1436)
  %t1438 = load i32, ptr %t1437, !tbaa !2
  %t1439 = add i32 0, 8
  %t1440 = sdiv i32 %t1438, %t1439
  %t1441 = load i32, ptr %s0
  %t1442 = add i32 %t1441, 7
  %t1443 = call ptr @dit_ptr(i32 %t1442)
  %t1444 = load i32, ptr %t1443, !tbaa !2
  %t1445 = add i32 0, 8
  %t1446 = sdiv i32 %t1444, %t1445
  %t1447 = add i32 0, 2
  %t1448 = sdiv i32 %t1446, %t1447
  %t1449 = add i32 0, 2
  %t1450 = mul i32 %t1448, %t1449
  %t1451 = sub i32 %t1440, %t1450
  %t1452 = add i32 0, 0
  %t1453 = icmp eq i32 %t1451, %t1452
  %t1454 = zext i1 %t1453 to i32
  %t1455 = icmp ne i32 %t1454, 0
  br i1 %t1455, label %Lthen_1455, label %Lelse_1455
Lthen_1455:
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
  %t1456 = add i32 0, 0
  %t1457 = add i32 0, -1
  %t1458 = call i32 @dit_alloc(i32 %t1457)
  %t1459 = add i32 0, 0
  br label %Lend_1455
Lelse_1455:
  %t1460 = add i32 0, 0
  br label %Lend_1455
Lend_1455:
  %t1461 = phi i32 [ %t1459, %Lthen_1455 ], [ %t1460, %Lelse_1455 ]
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
  %t1515 = add i32 0, 64
  %t1516 = load i32, ptr @dit_hp, !tbaa !1
  %t1517 = add i32 %t1516, %t1515
  %t1518 = add i32 %t1517, 3
  call void @dit_ensure(i32 %t1518)
  store i32 %t1518, ptr @dit_hp
  %t1519 = call ptr @dit_ptr(i32 %t1516)
  store i32 %t1515, ptr %t1519, !tbaa !2
  %t1520 = add i32 %t1516, 1
  %t1521 = add i32 0, 0
  %t1522 = call ptr @dit_ptr(i32 %t1520)
  store i32 %t1521, ptr %t1522, !tbaa !2
  %t1523 = add i32 %t1516, 2
  %t1524 = add i32 %t1516, 3
  %t1525 = call ptr @dit_ptr(i32 %t1523)
  store i32 %t1524, ptr %t1525, !tbaa !2
  store i32 %t1516, ptr %s7
  %t1526 = add i32 0, 0
  %t1527 = load i32, ptr %s0
  %t1528 = add i32 0, 0
  %t1529 = call i32 @dit_f4(i32 %t1527, i32 %t1528, i32 0, i32 0)
  store i32 %t1529, ptr %s4
  %t1530 = add i32 0, 0
  br label %Lwc_1531
Lwc_1531:
  %t1532 = load i32, ptr %s4
  %t1533 = add i32 0, 34
  %t1534 = icmp ne i32 %t1532, %t1533
  %t1535 = zext i1 %t1534 to i32
  %t1536 = icmp ne i32 %t1535, 0
  br i1 %t1536, label %Lwb_1531, label %Lwe_1531
Lwb_1531:
  %t1537 = load i32, ptr %s4
  %t1538 = add i32 0, 92
  %t1539 = icmp eq i32 %t1537, %t1538
  %t1540 = zext i1 %t1539 to i32
  %t1541 = icmp ne i32 %t1540, 0
  br i1 %t1541, label %Lthen_1541, label %Lelse_1541
Lthen_1541:
  %t1542 = load i32, ptr %s0
  %t1543 = add i32 0, 0
  %t1544 = call i32 @dit_f4(i32 %t1542, i32 %t1543, i32 0, i32 0)
  store i32 %t1544, ptr %s6
  %t1545 = add i32 0, 0
  %t1546 = load i32, ptr %s6
  %t1547 = add i32 0, 110
  %t1548 = icmp eq i32 %t1546, %t1547
  %t1549 = zext i1 %t1548 to i32
  %t1550 = icmp ne i32 %t1549, 0
  br i1 %t1550, label %Lthen_1550, label %Lelse_1550
Lthen_1550:
  %t1551 = add i32 0, 10
  store i32 %t1551, ptr %s4
  %t1552 = add i32 0, 0
  br label %Lend_1550
Lelse_1550:
  %t1553 = load i32, ptr %s6
  %t1554 = add i32 0, 114
  %t1555 = icmp eq i32 %t1553, %t1554
  %t1556 = zext i1 %t1555 to i32
  %t1557 = icmp ne i32 %t1556, 0
  br i1 %t1557, label %Lthen_1557, label %Lelse_1557
Lthen_1557:
  %t1558 = add i32 0, 13
  store i32 %t1558, ptr %s4
  %t1559 = add i32 0, 0
  br label %Lend_1557
Lelse_1557:
  %t1560 = load i32, ptr %s6
  %t1561 = add i32 0, 116
  %t1562 = icmp eq i32 %t1560, %t1561
  %t1563 = zext i1 %t1562 to i32
  %t1564 = icmp ne i32 %t1563, 0
  br i1 %t1564, label %Lthen_1564, label %Lelse_1564
Lthen_1564:
  %t1565 = add i32 0, 9
  store i32 %t1565, ptr %s4
  %t1566 = add i32 0, 0
  br label %Lend_1564
Lelse_1564:
  %t1567 = load i32, ptr %s6
  store i32 %t1567, ptr %s4
  %t1568 = add i32 0, 0
  br label %Lend_1564
Lend_1564:
  %t1569 = phi i32 [ %t1566, %Lthen_1564 ], [ %t1568, %Lelse_1564 ]
  br label %Lend_1557
Lend_1557:
  %t1570 = phi i32 [ %t1559, %Lthen_1557 ], [ %t1569, %Lend_1564 ]
  br label %Lend_1550
Lend_1550:
  %t1571 = phi i32 [ %t1552, %Lthen_1550 ], [ %t1570, %Lend_1557 ]
  br label %Lend_1541
Lelse_1541:
  %t1572 = add i32 0, 0
  br label %Lend_1541
Lend_1541:
  %t1573 = phi i32 [ %t1571, %Lend_1550 ], [ %t1572, %Lelse_1541 ]
  %t1574 = load i32, ptr %s7
  %t1575 = load i32, ptr %s4
  call void @dit_dpush(i32 %t1574, i32 %t1575)
  %t1576 = add i32 0, 0
  %t1577 = load i32, ptr %s0
  %t1578 = add i32 0, 0
  %t1579 = call i32 @dit_f4(i32 %t1577, i32 %t1578, i32 0, i32 0)
  store i32 %t1579, ptr %s4
  %t1580 = add i32 0, 0
  br label %Lwc_1531
Lwe_1531:
  %t1581 = add i32 0, 0
  %t1582 = load i32, ptr %s0
  %t1583 = add i32 0, 0
  %t1584 = call i32 @dit_f3(i32 %t1582, i32 %t1583, i32 0, i32 0)
  store i32 %t1584, ptr %s6
  %t1585 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t1586 = add i32 0, 0
  %t1587 = load i32, ptr %s0
  %t1588 = load i32, ptr %s6
  %t1589 = call i32 @dit_f5(i32 %t1587, i32 %t1588, i32 0, i32 0)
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
  %t1590 = add i32 0, 0
  %t1591 = load i32, ptr %s0
  %t1592 = load i32, ptr %s7
  %t1593 = add i32 %t1592, 1
  %t1594 = call ptr @dit_ptr(i32 %t1593)
  %t1595 = load i32, ptr %t1594, !tbaa !2
  %t1596 = call i32 @dit_f2(i32 %t1591, i32 %t1595, i32 0, i32 0)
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
  %t1597 = add i32 0, 0
  %t1598 = load i32, ptr %s0
  %t1599 = load i32, ptr %s7
  %t1600 = add i32 %t1599, 1
  %t1601 = call ptr @dit_ptr(i32 %t1600)
  %t1602 = load i32, ptr %t1601, !tbaa !2
  %t1603 = call i32 @dit_f2(i32 %t1598, i32 %t1602, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 120)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 56)
  call i32 @putchar(i32 93)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 34)
  %t1604 = add i32 0, 0
  %t1605 = add i32 0, 0
  store i32 %t1605, ptr %s4
  %t1606 = add i32 0, 0
  br label %Lwc_1607
Lwc_1607:
  %t1608 = load i32, ptr %s4
  %t1609 = load i32, ptr %s7
  %t1610 = add i32 %t1609, 1
  %t1611 = call ptr @dit_ptr(i32 %t1610)
  %t1612 = load i32, ptr %t1611, !tbaa !2
  %t1613 = icmp slt i32 %t1608, %t1612
  %t1614 = zext i1 %t1613 to i32
  %t1615 = icmp ne i32 %t1614, 0
  br i1 %t1615, label %Lwb_1607, label %Lwe_1607
Lwb_1607:
  %t1616 = load i32, ptr %s7
  %t1617 = load i32, ptr %s4
  %t1618 = add i32 %t1616, 2
  %t1619 = call ptr @dit_ptr(i32 %t1618)
  %t1620 = load i32, ptr %t1619, !tbaa !2
  %t1621 = add i32 %t1620, %t1617
  %t1622 = call ptr @dit_ptr(i32 %t1621)
  %t1623 = load i32, ptr %t1622, !tbaa !2
  store i32 %t1623, ptr %s2
  %t1624 = add i32 0, 0
  call i32 @putchar(i32 92)
  %t1625 = add i32 0, 0
  %t1626 = load i32, ptr %s2
  %t1627 = add i32 0, 16
  %t1628 = sdiv i32 %t1626, %t1627
  store i32 %t1628, ptr %s3
  %t1629 = add i32 0, 0
  %t1630 = load i32, ptr %s3
  %t1631 = add i32 0, 10
  %t1632 = icmp slt i32 %t1630, %t1631
  %t1633 = zext i1 %t1632 to i32
  %t1634 = icmp ne i32 %t1633, 0
  br i1 %t1634, label %Lthen_1634, label %Lelse_1634
Lthen_1634:
  %t1635 = load i32, ptr %s3
  %t1636 = add i32 0, 48
  %t1637 = add i32 %t1635, %t1636
  call i32 @putchar(i32 %t1637)
  %t1638 = add i32 0, 0
  br label %Lend_1634
Lelse_1634:
  %t1639 = load i32, ptr %s3
  %t1640 = add i32 0, 55
  %t1641 = add i32 %t1639, %t1640
  call i32 @putchar(i32 %t1641)
  %t1642 = add i32 0, 0
  br label %Lend_1634
Lend_1634:
  %t1643 = phi i32 [ %t1638, %Lthen_1634 ], [ %t1642, %Lelse_1634 ]
  %t1644 = load i32, ptr %s2
  %t1645 = load i32, ptr %s3
  %t1646 = add i32 0, 16
  %t1647 = mul i32 %t1645, %t1646
  %t1648 = sub i32 %t1644, %t1647
  store i32 %t1648, ptr %s3
  %t1649 = add i32 0, 0
  %t1650 = load i32, ptr %s3
  %t1651 = add i32 0, 10
  %t1652 = icmp slt i32 %t1650, %t1651
  %t1653 = zext i1 %t1652 to i32
  %t1654 = icmp ne i32 %t1653, 0
  br i1 %t1654, label %Lthen_1654, label %Lelse_1654
Lthen_1654:
  %t1655 = load i32, ptr %s3
  %t1656 = add i32 0, 48
  %t1657 = add i32 %t1655, %t1656
  call i32 @putchar(i32 %t1657)
  %t1658 = add i32 0, 0
  br label %Lend_1654
Lelse_1654:
  %t1659 = load i32, ptr %s3
  %t1660 = add i32 0, 55
  %t1661 = add i32 %t1659, %t1660
  call i32 @putchar(i32 %t1661)
  %t1662 = add i32 0, 0
  br label %Lend_1654
Lend_1654:
  %t1663 = phi i32 [ %t1658, %Lthen_1654 ], [ %t1662, %Lelse_1654 ]
  %t1664 = load i32, ptr %s4
  %t1665 = add i32 0, 1
  %t1666 = add i32 %t1664, %t1665
  store i32 %t1666, ptr %s4
  %t1667 = add i32 0, 0
  br label %Lwc_1607
Lwe_1607:
  %t1668 = add i32 0, 0
  call i32 @putchar(i32 34)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  %t1669 = add i32 0, 0
  %t1670 = load i32, ptr %s0
  %t1671 = load i32, ptr %s6
  %t1672 = call i32 @dit_f5(i32 %t1670, i32 %t1671, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t1673 = add i32 0, 0
  %t1674 = load i32, ptr %s0
  %t1675 = add i32 0, 0
  %t1676 = call i32 @dit_f3(i32 %t1674, i32 %t1675, i32 0, i32 0)
  store i32 %t1676, ptr %s3
  %t1677 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t1678 = add i32 0, 0
  %t1679 = load i32, ptr %s0
  %t1680 = load i32, ptr %s3
  %t1681 = call i32 @dit_f5(i32 %t1679, i32 %t1680, i32 0, i32 0)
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
  %t1682 = add i32 0, 0
  %t1683 = load i32, ptr %s0
  %t1684 = load i32, ptr %s5
  %t1685 = call i32 @dit_f5(i32 %t1683, i32 %t1684, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  %t1686 = add i32 0, 0
  %t1687 = load i32, ptr %s0
  %t1688 = load i32, ptr %s6
  %t1689 = call i32 @dit_f5(i32 %t1687, i32 %t1688, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t1690 = add i32 0, 0
  %t1691 = load i32, ptr %s0
  %t1692 = load i32, ptr %s7
  %t1693 = add i32 %t1692, 1
  %t1694 = call ptr @dit_ptr(i32 %t1693)
  %t1695 = load i32, ptr %t1694, !tbaa !2
  %t1696 = call i32 @dit_f2(i32 %t1691, i32 %t1695, i32 0, i32 0)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t1697 = add i32 0, 0
  %t1698 = load i32, ptr %s3
  br label %Lend_1434
Lelse_1434:
  %t1699 = load i32, ptr %s2
  %t1700 = add i32 0, 73
  %t1701 = icmp eq i32 %t1699, %t1700
  %t1702 = zext i1 %t1701 to i32
  %t1703 = icmp ne i32 %t1702, 0
  br i1 %t1703, label %Lthen_1703, label %Lelse_1703
Lthen_1703:
  %t1704 = load i32, ptr %s0
  %t1705 = add i32 %t1704, 7
  %t1706 = call ptr @dit_ptr(i32 %t1705)
  %t1707 = load i32, ptr %t1706, !tbaa !2
  %t1708 = load i32, ptr %s0
  %t1709 = add i32 %t1708, 7
  %t1710 = call ptr @dit_ptr(i32 %t1709)
  %t1711 = load i32, ptr %t1710, !tbaa !2
  %t1712 = add i32 0, 2
  %t1713 = sdiv i32 %t1711, %t1712
  %t1714 = add i32 0, 2
  %t1715 = mul i32 %t1713, %t1714
  %t1716 = sub i32 %t1707, %t1715
  %t1717 = add i32 0, 0
  %t1718 = icmp eq i32 %t1716, %t1717
  %t1719 = zext i1 %t1718 to i32
  %t1720 = icmp ne i32 %t1719, 0
  br i1 %t1720, label %Lthen_1720, label %Lelse_1720
Lthen_1720:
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
  %t1721 = add i32 0, 0
  %t1722 = add i32 0, -1
  %t1723 = call i32 @dit_alloc(i32 %t1722)
  %t1724 = add i32 0, 0
  br label %Lend_1720
Lelse_1720:
  %t1725 = add i32 0, 0
  br label %Lend_1720
Lend_1720:
  %t1726 = phi i32 [ %t1724, %Lthen_1720 ], [ %t1725, %Lelse_1720 ]
  %t1727 = load i32, ptr %s0
  %t1728 = add i32 0, 0
  %t1729 = call i32 @dit_f3(i32 %t1727, i32 %t1728, i32 0, i32 0)
  store i32 %t1729, ptr %s4
  %t1730 = add i32 0, 0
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
  %t1731 = add i32 0, 0
  %t1732 = load i32, ptr %s0
  %t1733 = load i32, ptr %s4
  %t1734 = call i32 @dit_f2(i32 %t1732, i32 %t1733, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t1735 = add i32 0, 0
  call i32 @putchar(i32 76)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 95)
  %t1736 = add i32 0, 0
  %t1737 = load i32, ptr %s0
  %t1738 = load i32, ptr %s4
  %t1739 = call i32 @dit_f2(i32 %t1737, i32 %t1738, i32 0, i32 0)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  %t1740 = add i32 0, 0
  %t1741 = load i32, ptr %s0
  %t1742 = add i32 0, 0
  %t1743 = call i32 @dit_f3(i32 %t1741, i32 %t1742, i32 0, i32 0)
  store i32 %t1743, ptr %s5
  %t1744 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t1745 = add i32 0, 0
  %t1746 = load i32, ptr %s0
  %t1747 = load i32, ptr %s5
  %t1748 = call i32 @dit_f5(i32 %t1746, i32 %t1747, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t1749 = add i32 0, 0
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
  %t1750 = add i32 0, 0
  %t1751 = load i32, ptr %s0
  %t1752 = add i32 0, 0
  %t1753 = call i32 @dit_f3(i32 %t1751, i32 %t1752, i32 0, i32 0)
  store i32 %t1753, ptr %s6
  %t1754 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t1755 = add i32 0, 0
  %t1756 = load i32, ptr %s0
  %t1757 = load i32, ptr %s6
  %t1758 = call i32 @dit_f5(i32 %t1756, i32 %t1757, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t1759 = add i32 0, 0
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
  %t1760 = add i32 0, 0
  %t1761 = load i32, ptr %s0
  %t1762 = load i32, ptr %s5
  %t1763 = call i32 @dit_f5(i32 %t1761, i32 %t1762, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 45)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 10)
  %t1764 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  %t1765 = add i32 0, 0
  %t1766 = load i32, ptr %s0
  %t1767 = load i32, ptr %s6
  %t1768 = call i32 @dit_f5(i32 %t1766, i32 %t1767, i32 0, i32 0)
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
  %t1769 = add i32 0, 0
  %t1770 = load i32, ptr %s0
  %t1771 = load i32, ptr %s4
  %t1772 = call i32 @dit_f2(i32 %t1770, i32 %t1771, i32 0, i32 0)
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
  %t1773 = add i32 0, 0
  %t1774 = load i32, ptr %s0
  %t1775 = load i32, ptr %s4
  %t1776 = call i32 @dit_f2(i32 %t1774, i32 %t1775, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t1777 = add i32 0, 0
  call i32 @putchar(i32 76)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 95)
  %t1778 = add i32 0, 0
  %t1779 = load i32, ptr %s0
  %t1780 = load i32, ptr %s4
  %t1781 = call i32 @dit_f2(i32 %t1779, i32 %t1780, i32 0, i32 0)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  %t1782 = add i32 0, 0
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
  %t1783 = add i32 0, 0
  %t1784 = load i32, ptr %s0
  %t1785 = load i32, ptr %s5
  %t1786 = call i32 @dit_f5(i32 %t1784, i32 %t1785, i32 0, i32 0)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t1787 = add i32 0, 0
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
  %t1788 = add i32 0, 0
  %t1789 = load i32, ptr %s0
  %t1790 = load i32, ptr %s4
  %t1791 = call i32 @dit_f2(i32 %t1789, i32 %t1790, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t1792 = add i32 0, 0
  call i32 @putchar(i32 76)
  call i32 @putchar(i32 119)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 95)
  %t1793 = add i32 0, 0
  %t1794 = load i32, ptr %s0
  %t1795 = load i32, ptr %s4
  %t1796 = call i32 @dit_f2(i32 %t1794, i32 %t1795, i32 0, i32 0)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  %t1797 = add i32 0, 0
  %t1798 = load i32, ptr %s0
  %t1799 = add i32 0, 4
  %t1800 = add i32 %t1798, 4
  %t1801 = call ptr @dit_ptr(i32 %t1800)
  store i32 %t1799, ptr %t1801, !tbaa !2
  %t1802 = add i32 0, 0
  %t1803 = load i32, ptr %s0
  %t1804 = load i32, ptr %s4
  %t1805 = add i32 %t1803, 5
  %t1806 = call ptr @dit_ptr(i32 %t1805)
  store i32 %t1804, ptr %t1806, !tbaa !2
  %t1807 = add i32 0, 0
  %t1808 = load i32, ptr %s0
  %t1809 = add i32 0, 0
  %t1810 = call i32 @dit_f3(i32 %t1808, i32 %t1809, i32 0, i32 0)
  store i32 %t1810, ptr %s3
  %t1811 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t1812 = add i32 0, 0
  %t1813 = load i32, ptr %s0
  %t1814 = load i32, ptr %s3
  %t1815 = call i32 @dit_f5(i32 %t1813, i32 %t1814, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t1816 = add i32 0, 0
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
  %t1817 = add i32 0, 0
  %t1818 = load i32, ptr %s3
  br label %Lend_1703
Lelse_1703:
  %t1819 = load i32, ptr %s2
  %t1820 = add i32 0, 82
  %t1821 = icmp eq i32 %t1819, %t1820
  %t1822 = zext i1 %t1821 to i32
  %t1823 = icmp ne i32 %t1822, 0
  br i1 %t1823, label %Lthen_1823, label %Lelse_1823
Lthen_1823:
  %t1824 = load i32, ptr %s0
  %t1825 = add i32 %t1824, 7
  %t1826 = call ptr @dit_ptr(i32 %t1825)
  %t1827 = load i32, ptr %t1826, !tbaa !2
  %t1828 = add i32 0, 2
  %t1829 = sdiv i32 %t1827, %t1828
  %t1830 = load i32, ptr %s0
  %t1831 = add i32 %t1830, 7
  %t1832 = call ptr @dit_ptr(i32 %t1831)
  %t1833 = load i32, ptr %t1832, !tbaa !2
  %t1834 = add i32 0, 2
  %t1835 = sdiv i32 %t1833, %t1834
  %t1836 = add i32 0, 2
  %t1837 = sdiv i32 %t1835, %t1836
  %t1838 = add i32 0, 2
  %t1839 = mul i32 %t1837, %t1838
  %t1840 = sub i32 %t1829, %t1839
  %t1841 = add i32 0, 0
  %t1842 = icmp eq i32 %t1840, %t1841
  %t1843 = zext i1 %t1842 to i32
  %t1844 = icmp ne i32 %t1843, 0
  br i1 %t1844, label %Lthen_1844, label %Lelse_1844
Lthen_1844:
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
  %t1845 = add i32 0, 0
  %t1846 = add i32 0, -1
  %t1847 = call i32 @dit_alloc(i32 %t1846)
  %t1848 = add i32 0, 0
  br label %Lend_1844
Lelse_1844:
  %t1849 = add i32 0, 0
  br label %Lend_1844
Lend_1844:
  %t1850 = phi i32 [ %t1848, %Lthen_1844 ], [ %t1849, %Lelse_1844 ]
  %t1851 = load i32, ptr %s0
  %t1852 = add i32 0, 0
  %t1853 = call i32 @dit_f3(i32 %t1851, i32 %t1852, i32 0, i32 0)
  store i32 %t1853, ptr %s6
  %t1854 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t1855 = add i32 0, 0
  %t1856 = load i32, ptr %s0
  %t1857 = load i32, ptr %s6
  %t1858 = call i32 @dit_f5(i32 %t1856, i32 %t1857, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t1859 = add i32 0, 0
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
  %t1860 = add i32 0, 0
  %t1861 = add i32 0, 0
  store i32 %t1861, ptr %s7
  %t1862 = add i32 0, 0
  %t1863 = load i32, ptr %s0
  %t1864 = add i32 0, 0
  %t1865 = call i32 @dit_f4(i32 %t1863, i32 %t1864, i32 0, i32 0)
  store i32 %t1865, ptr %s4
  %t1866 = add i32 0, 0
  %t1867 = load i32, ptr %s0
  %t1868 = add i32 0, 0
  %t1869 = call i32 @dit_f4(i32 %t1867, i32 %t1868, i32 0, i32 0)
  store i32 %t1869, ptr %s4
  %t1870 = add i32 0, 0
  br label %Lwc_1871
Lwc_1871:
  %t1872 = load i32, ptr %s4
  %t1873 = add i32 0, 34
  %t1874 = icmp ne i32 %t1872, %t1873
  %t1875 = zext i1 %t1874 to i32
  %t1876 = icmp ne i32 %t1875, 0
  br i1 %t1876, label %Lwb_1871, label %Lwe_1871
Lwb_1871:
  %t1877 = load i32, ptr %s4
  %t1878 = add i32 0, 92
  %t1879 = icmp eq i32 %t1877, %t1878
  %t1880 = zext i1 %t1879 to i32
  %t1881 = icmp ne i32 %t1880, 0
  br i1 %t1881, label %Lthen_1881, label %Lelse_1881
Lthen_1881:
  %t1882 = load i32, ptr %s0
  %t1883 = add i32 0, 0
  %t1884 = call i32 @dit_f4(i32 %t1882, i32 %t1883, i32 0, i32 0)
  store i32 %t1884, ptr %s5
  %t1885 = add i32 0, 0
  %t1886 = load i32, ptr %s5
  %t1887 = add i32 0, 110
  %t1888 = icmp eq i32 %t1886, %t1887
  %t1889 = zext i1 %t1888 to i32
  %t1890 = icmp ne i32 %t1889, 0
  br i1 %t1890, label %Lthen_1890, label %Lelse_1890
Lthen_1890:
  %t1891 = add i32 0, 10
  store i32 %t1891, ptr %s4
  %t1892 = add i32 0, 0
  br label %Lend_1890
Lelse_1890:
  %t1893 = load i32, ptr %s5
  %t1894 = add i32 0, 116
  %t1895 = icmp eq i32 %t1893, %t1894
  %t1896 = zext i1 %t1895 to i32
  %t1897 = icmp ne i32 %t1896, 0
  br i1 %t1897, label %Lthen_1897, label %Lelse_1897
Lthen_1897:
  %t1898 = add i32 0, 9
  store i32 %t1898, ptr %s4
  %t1899 = add i32 0, 0
  br label %Lend_1897
Lelse_1897:
  %t1900 = load i32, ptr %s5
  store i32 %t1900, ptr %s4
  %t1901 = add i32 0, 0
  br label %Lend_1897
Lend_1897:
  %t1902 = phi i32 [ %t1899, %Lthen_1897 ], [ %t1901, %Lelse_1897 ]
  br label %Lend_1890
Lend_1890:
  %t1903 = phi i32 [ %t1892, %Lthen_1890 ], [ %t1902, %Lend_1897 ]
  br label %Lend_1881
Lelse_1881:
  %t1904 = load i32, ptr %s4
  store i32 %t1904, ptr %s4
  %t1905 = add i32 0, 0
  br label %Lend_1881
Lend_1881:
  %t1906 = phi i32 [ %t1903, %Lend_1890 ], [ %t1905, %Lelse_1881 ]
  %t1907 = load i32, ptr %s7
  %t1908 = add i32 0, 255
  %t1909 = icmp slt i32 %t1907, %t1908
  %t1910 = zext i1 %t1909 to i32
  %t1911 = icmp ne i32 %t1910, 0
  br i1 %t1911, label %Lthen_1911, label %Lelse_1911
Lthen_1911:
  %t1912 = load i32, ptr %s0
  %t1913 = add i32 0, 0
  %t1914 = call i32 @dit_f3(i32 %t1912, i32 %t1913, i32 0, i32 0)
  store i32 %t1914, ptr %s5
  %t1915 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t1916 = add i32 0, 0
  %t1917 = load i32, ptr %s0
  %t1918 = load i32, ptr %s5
  %t1919 = call i32 @dit_f5(i32 %t1917, i32 %t1918, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t1920 = add i32 0, 0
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
  %t1921 = add i32 0, 0
  %t1922 = load i32, ptr %s0
  %t1923 = load i32, ptr %s6
  %t1924 = call i32 @dit_f5(i32 %t1922, i32 %t1923, i32 0, i32 0)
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
  %t1925 = add i32 0, 0
  %t1926 = load i32, ptr %s0
  %t1927 = load i32, ptr %s7
  %t1928 = call i32 @dit_f2(i32 %t1926, i32 %t1927, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t1929 = add i32 0, 0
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
  %t1930 = add i32 0, 0
  %t1931 = load i32, ptr %s0
  %t1932 = load i32, ptr %s4
  %t1933 = call i32 @dit_f2(i32 %t1931, i32 %t1932, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  %t1934 = add i32 0, 0
  %t1935 = load i32, ptr %s0
  %t1936 = load i32, ptr %s5
  %t1937 = call i32 @dit_f5(i32 %t1935, i32 %t1936, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t1938 = add i32 0, 0
  %t1939 = load i32, ptr %s7
  %t1940 = add i32 0, 1
  %t1941 = add i32 %t1939, %t1940
  store i32 %t1941, ptr %s7
  %t1942 = add i32 0, 0
  %t1943 = add i32 0, 0
  br label %Lend_1911
Lelse_1911:
  %t1944 = add i32 0, 0
  br label %Lend_1911
Lend_1911:
  %t1945 = phi i32 [ %t1943, %Lthen_1911 ], [ %t1944, %Lelse_1911 ]
  %t1946 = load i32, ptr %s0
  %t1947 = add i32 0, 0
  %t1948 = call i32 @dit_f4(i32 %t1946, i32 %t1947, i32 0, i32 0)
  store i32 %t1948, ptr %s4
  %t1949 = add i32 0, 0
  br label %Lwc_1871
Lwe_1871:
  %t1950 = add i32 0, 0
  %t1951 = load i32, ptr %s0
  %t1952 = add i32 0, 0
  %t1953 = call i32 @dit_f3(i32 %t1951, i32 %t1952, i32 0, i32 0)
  store i32 %t1953, ptr %s5
  %t1954 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t1955 = add i32 0, 0
  %t1956 = load i32, ptr %s0
  %t1957 = load i32, ptr %s5
  %t1958 = call i32 @dit_f5(i32 %t1956, i32 %t1957, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t1959 = add i32 0, 0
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
  %t1960 = add i32 0, 0
  %t1961 = load i32, ptr %s0
  %t1962 = load i32, ptr %s6
  %t1963 = call i32 @dit_f5(i32 %t1961, i32 %t1962, i32 0, i32 0)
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
  %t1964 = add i32 0, 0
  %t1965 = load i32, ptr %s0
  %t1966 = load i32, ptr %s7
  %t1967 = call i32 @dit_f2(i32 %t1965, i32 %t1966, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t1968 = add i32 0, 0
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
  %t1969 = add i32 0, 0
  %t1970 = load i32, ptr %s0
  %t1971 = load i32, ptr %s5
  %t1972 = call i32 @dit_f5(i32 %t1970, i32 %t1971, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t1973 = add i32 0, 0
  %t1974 = load i32, ptr %s0
  %t1975 = add i32 0, 0
  %t1976 = call i32 @dit_f3(i32 %t1974, i32 %t1975, i32 0, i32 0)
  store i32 %t1976, ptr %s4
  %t1977 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t1978 = add i32 0, 0
  %t1979 = load i32, ptr %s0
  %t1980 = load i32, ptr %s4
  %t1981 = call i32 @dit_f5(i32 %t1979, i32 %t1980, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t1982 = add i32 0, 0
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
  %t1983 = add i32 0, 0
  %t1984 = load i32, ptr %s0
  %t1985 = load i32, ptr %s6
  %t1986 = call i32 @dit_f5(i32 %t1984, i32 %t1985, i32 0, i32 0)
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
  %t1987 = add i32 0, 0
  %t1988 = load i32, ptr %s0
  %t1989 = add i32 0, 0
  %t1990 = call i32 @dit_f3(i32 %t1988, i32 %t1989, i32 0, i32 0)
  store i32 %t1990, ptr %s5
  %t1991 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t1992 = add i32 0, 0
  %t1993 = load i32, ptr %s0
  %t1994 = load i32, ptr %s5
  %t1995 = call i32 @dit_f5(i32 %t1993, i32 %t1994, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t1996 = add i32 0, 0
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
  %t1997 = add i32 0, 0
  %t1998 = load i32, ptr %s0
  %t1999 = load i32, ptr %s4
  %t2000 = call i32 @dit_f5(i32 %t1998, i32 %t1999, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 10)
  %t2001 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  %t2002 = add i32 0, 0
  %t2003 = load i32, ptr %s0
  %t2004 = load i32, ptr %s5
  %t2005 = call i32 @dit_f5(i32 %t2003, i32 %t2004, i32 0, i32 0)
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
  %t2006 = add i32 0, 0
  %t2007 = load i32, ptr %s0
  %t2008 = load i32, ptr %s5
  %t2009 = call i32 @dit_f2(i32 %t2007, i32 %t2008, i32 0, i32 0)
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
  %t2010 = add i32 0, 0
  %t2011 = load i32, ptr %s0
  %t2012 = load i32, ptr %s5
  %t2013 = call i32 @dit_f2(i32 %t2011, i32 %t2012, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t2014 = add i32 0, 0
  call i32 @putchar(i32 76)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 95)
  %t2015 = add i32 0, 0
  %t2016 = load i32, ptr %s0
  %t2017 = load i32, ptr %s5
  %t2018 = call i32 @dit_f2(i32 %t2016, i32 %t2017, i32 0, i32 0)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  %t2019 = add i32 0, 0
  %t2020 = load i32, ptr %s0
  %t2021 = add i32 0, 0
  %t2022 = call i32 @dit_f3(i32 %t2020, i32 %t2021, i32 0, i32 0)
  store i32 %t2022, ptr %s6
  %t2023 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t2024 = add i32 0, 0
  %t2025 = load i32, ptr %s0
  %t2026 = load i32, ptr %s6
  %t2027 = call i32 @dit_f5(i32 %t2025, i32 %t2026, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t2028 = add i32 0, 0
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
  %t2029 = add i32 0, 0
  %t2030 = load i32, ptr %s0
  %t2031 = load i32, ptr %s4
  %t2032 = call i32 @dit_f5(i32 %t2030, i32 %t2031, i32 0, i32 0)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t2033 = add i32 0, 0
  %t2034 = load i32, ptr %s0
  %t2035 = add i32 0, 0
  %t2036 = call i32 @dit_f3(i32 %t2034, i32 %t2035, i32 0, i32 0)
  store i32 %t2036, ptr %s7
  %t2037 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t2038 = add i32 0, 0
  %t2039 = load i32, ptr %s0
  %t2040 = load i32, ptr %s7
  %t2041 = call i32 @dit_f5(i32 %t2039, i32 %t2040, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t2042 = add i32 0, 0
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
  %t2043 = add i32 0, 0
  %t2044 = load i32, ptr %s0
  %t2045 = load i32, ptr %s6
  %t2046 = call i32 @dit_f5(i32 %t2044, i32 %t2045, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 45)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 10)
  %t2047 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  %t2048 = add i32 0, 0
  %t2049 = load i32, ptr %s0
  %t2050 = load i32, ptr %s7
  %t2051 = call i32 @dit_f5(i32 %t2049, i32 %t2050, i32 0, i32 0)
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
  %t2052 = add i32 0, 0
  %t2053 = load i32, ptr %s0
  %t2054 = load i32, ptr %s5
  %t2055 = call i32 @dit_f2(i32 %t2053, i32 %t2054, i32 0, i32 0)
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
  %t2056 = add i32 0, 0
  %t2057 = load i32, ptr %s0
  %t2058 = load i32, ptr %s5
  %t2059 = call i32 @dit_f2(i32 %t2057, i32 %t2058, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t2060 = add i32 0, 0
  call i32 @putchar(i32 76)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 95)
  %t2061 = add i32 0, 0
  %t2062 = load i32, ptr %s0
  %t2063 = load i32, ptr %s5
  %t2064 = call i32 @dit_f2(i32 %t2062, i32 %t2063, i32 0, i32 0)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  %t2065 = add i32 0, 0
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
  %t2066 = add i32 0, 0
  %t2067 = load i32, ptr %s0
  %t2068 = load i32, ptr %s6
  %t2069 = call i32 @dit_f5(i32 %t2067, i32 %t2068, i32 0, i32 0)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t2070 = add i32 0, 0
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
  %t2071 = add i32 0, 0
  %t2072 = load i32, ptr %s0
  %t2073 = load i32, ptr %s5
  %t2074 = call i32 @dit_f2(i32 %t2072, i32 %t2073, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t2075 = add i32 0, 0
  call i32 @putchar(i32 76)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 95)
  %t2076 = add i32 0, 0
  %t2077 = load i32, ptr %s0
  %t2078 = load i32, ptr %s5
  %t2079 = call i32 @dit_f2(i32 %t2077, i32 %t2078, i32 0, i32 0)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  %t2080 = add i32 0, 0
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
  %t2081 = add i32 0, 0
  %t2082 = load i32, ptr %s0
  %t2083 = load i32, ptr %s4
  %t2084 = call i32 @dit_f5(i32 %t2082, i32 %t2083, i32 0, i32 0)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t2085 = add i32 0, 0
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
  %t2086 = add i32 0, 0
  %t2087 = load i32, ptr %s0
  %t2088 = load i32, ptr %s5
  %t2089 = call i32 @dit_f2(i32 %t2087, i32 %t2088, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t2090 = add i32 0, 0
  call i32 @putchar(i32 76)
  call i32 @putchar(i32 119)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 95)
  %t2091 = add i32 0, 0
  %t2092 = load i32, ptr %s0
  %t2093 = load i32, ptr %s5
  %t2094 = call i32 @dit_f2(i32 %t2092, i32 %t2093, i32 0, i32 0)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  %t2095 = add i32 0, 0
  %t2096 = load i32, ptr %s0
  %t2097 = add i32 0, 4
  %t2098 = add i32 %t2096, 4
  %t2099 = call ptr @dit_ptr(i32 %t2098)
  store i32 %t2097, ptr %t2099, !tbaa !2
  %t2100 = add i32 0, 0
  %t2101 = load i32, ptr %s0
  %t2102 = load i32, ptr %s5
  %t2103 = add i32 %t2101, 5
  %t2104 = call ptr @dit_ptr(i32 %t2103)
  store i32 %t2102, ptr %t2104, !tbaa !2
  %t2105 = add i32 0, 0
  %t2106 = load i32, ptr %s0
  %t2107 = add i32 0, 0
  %t2108 = call i32 @dit_f3(i32 %t2106, i32 %t2107, i32 0, i32 0)
  store i32 %t2108, ptr %s3
  %t2109 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t2110 = add i32 0, 0
  %t2111 = load i32, ptr %s0
  %t2112 = load i32, ptr %s3
  %t2113 = call i32 @dit_f5(i32 %t2111, i32 %t2112, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t2114 = add i32 0, 0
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
  %t2115 = add i32 0, 0
  %t2116 = load i32, ptr %s3
  br label %Lend_1823
Lelse_1823:
  %t2117 = load i32, ptr %s2
  %t2118 = add i32 0, 79
  %t2119 = icmp eq i32 %t2117, %t2118
  %t2120 = zext i1 %t2119 to i32
  %t2121 = icmp ne i32 %t2120, 0
  br i1 %t2121, label %Lthen_2121, label %Lelse_2121
Lthen_2121:
  %t2122 = load i32, ptr %s0
  %t2123 = add i32 %t2122, 7
  %t2124 = call ptr @dit_ptr(i32 %t2123)
  %t2125 = load i32, ptr %t2124, !tbaa !2
  %t2126 = add i32 0, 2
  %t2127 = sdiv i32 %t2125, %t2126
  %t2128 = load i32, ptr %s0
  %t2129 = add i32 %t2128, 7
  %t2130 = call ptr @dit_ptr(i32 %t2129)
  %t2131 = load i32, ptr %t2130, !tbaa !2
  %t2132 = add i32 0, 2
  %t2133 = sdiv i32 %t2131, %t2132
  %t2134 = add i32 0, 2
  %t2135 = sdiv i32 %t2133, %t2134
  %t2136 = add i32 0, 2
  %t2137 = mul i32 %t2135, %t2136
  %t2138 = sub i32 %t2127, %t2137
  %t2139 = add i32 0, 0
  %t2140 = icmp eq i32 %t2138, %t2139
  %t2141 = zext i1 %t2140 to i32
  %t2142 = icmp ne i32 %t2141, 0
  br i1 %t2142, label %Lthen_2142, label %Lelse_2142
Lthen_2142:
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
  %t2143 = add i32 0, 0
  %t2144 = add i32 0, -1
  %t2145 = call i32 @dit_alloc(i32 %t2144)
  %t2146 = add i32 0, 0
  br label %Lend_2142
Lelse_2142:
  %t2147 = add i32 0, 0
  br label %Lend_2142
Lend_2142:
  %t2148 = phi i32 [ %t2146, %Lthen_2142 ], [ %t2147, %Lelse_2142 ]
  %t2149 = load i32, ptr %s0
  %t2150 = add i32 0, 0
  %t2151 = call i32 @dit_f3(i32 %t2149, i32 %t2150, i32 0, i32 0)
  store i32 %t2151, ptr %s6
  %t2152 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t2153 = add i32 0, 0
  %t2154 = load i32, ptr %s0
  %t2155 = load i32, ptr %s6
  %t2156 = call i32 @dit_f5(i32 %t2154, i32 %t2155, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t2157 = add i32 0, 0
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
  %t2158 = add i32 0, 0
  %t2159 = add i32 0, 0
  store i32 %t2159, ptr %s7
  %t2160 = add i32 0, 0
  %t2161 = load i32, ptr %s0
  %t2162 = add i32 0, 0
  %t2163 = call i32 @dit_f4(i32 %t2161, i32 %t2162, i32 0, i32 0)
  store i32 %t2163, ptr %s4
  %t2164 = add i32 0, 0
  %t2165 = load i32, ptr %s0
  %t2166 = add i32 0, 0
  %t2167 = call i32 @dit_f4(i32 %t2165, i32 %t2166, i32 0, i32 0)
  store i32 %t2167, ptr %s4
  %t2168 = add i32 0, 0
  br label %Lwc_2169
Lwc_2169:
  %t2170 = load i32, ptr %s4
  %t2171 = add i32 0, 34
  %t2172 = icmp ne i32 %t2170, %t2171
  %t2173 = zext i1 %t2172 to i32
  %t2174 = icmp ne i32 %t2173, 0
  br i1 %t2174, label %Lwb_2169, label %Lwe_2169
Lwb_2169:
  %t2175 = load i32, ptr %s4
  %t2176 = add i32 0, 92
  %t2177 = icmp eq i32 %t2175, %t2176
  %t2178 = zext i1 %t2177 to i32
  %t2179 = icmp ne i32 %t2178, 0
  br i1 %t2179, label %Lthen_2179, label %Lelse_2179
Lthen_2179:
  %t2180 = load i32, ptr %s0
  %t2181 = add i32 0, 0
  %t2182 = call i32 @dit_f4(i32 %t2180, i32 %t2181, i32 0, i32 0)
  store i32 %t2182, ptr %s5
  %t2183 = add i32 0, 0
  %t2184 = load i32, ptr %s5
  %t2185 = add i32 0, 110
  %t2186 = icmp eq i32 %t2184, %t2185
  %t2187 = zext i1 %t2186 to i32
  %t2188 = icmp ne i32 %t2187, 0
  br i1 %t2188, label %Lthen_2188, label %Lelse_2188
Lthen_2188:
  %t2189 = add i32 0, 10
  store i32 %t2189, ptr %s4
  %t2190 = add i32 0, 0
  br label %Lend_2188
Lelse_2188:
  %t2191 = load i32, ptr %s5
  %t2192 = add i32 0, 116
  %t2193 = icmp eq i32 %t2191, %t2192
  %t2194 = zext i1 %t2193 to i32
  %t2195 = icmp ne i32 %t2194, 0
  br i1 %t2195, label %Lthen_2195, label %Lelse_2195
Lthen_2195:
  %t2196 = add i32 0, 9
  store i32 %t2196, ptr %s4
  %t2197 = add i32 0, 0
  br label %Lend_2195
Lelse_2195:
  %t2198 = load i32, ptr %s5
  store i32 %t2198, ptr %s4
  %t2199 = add i32 0, 0
  br label %Lend_2195
Lend_2195:
  %t2200 = phi i32 [ %t2197, %Lthen_2195 ], [ %t2199, %Lelse_2195 ]
  br label %Lend_2188
Lend_2188:
  %t2201 = phi i32 [ %t2190, %Lthen_2188 ], [ %t2200, %Lend_2195 ]
  br label %Lend_2179
Lelse_2179:
  %t2202 = load i32, ptr %s4
  store i32 %t2202, ptr %s4
  %t2203 = add i32 0, 0
  br label %Lend_2179
Lend_2179:
  %t2204 = phi i32 [ %t2201, %Lend_2188 ], [ %t2203, %Lelse_2179 ]
  %t2205 = load i32, ptr %s7
  %t2206 = add i32 0, 255
  %t2207 = icmp slt i32 %t2205, %t2206
  %t2208 = zext i1 %t2207 to i32
  %t2209 = icmp ne i32 %t2208, 0
  br i1 %t2209, label %Lthen_2209, label %Lelse_2209
Lthen_2209:
  %t2210 = load i32, ptr %s0
  %t2211 = add i32 0, 0
  %t2212 = call i32 @dit_f3(i32 %t2210, i32 %t2211, i32 0, i32 0)
  store i32 %t2212, ptr %s5
  %t2213 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t2214 = add i32 0, 0
  %t2215 = load i32, ptr %s0
  %t2216 = load i32, ptr %s5
  %t2217 = call i32 @dit_f5(i32 %t2215, i32 %t2216, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t2218 = add i32 0, 0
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
  %t2219 = add i32 0, 0
  %t2220 = load i32, ptr %s0
  %t2221 = load i32, ptr %s6
  %t2222 = call i32 @dit_f5(i32 %t2220, i32 %t2221, i32 0, i32 0)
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
  %t2223 = add i32 0, 0
  %t2224 = load i32, ptr %s0
  %t2225 = load i32, ptr %s7
  %t2226 = call i32 @dit_f2(i32 %t2224, i32 %t2225, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t2227 = add i32 0, 0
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
  %t2228 = add i32 0, 0
  %t2229 = load i32, ptr %s0
  %t2230 = load i32, ptr %s4
  %t2231 = call i32 @dit_f2(i32 %t2229, i32 %t2230, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  %t2232 = add i32 0, 0
  %t2233 = load i32, ptr %s0
  %t2234 = load i32, ptr %s5
  %t2235 = call i32 @dit_f5(i32 %t2233, i32 %t2234, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t2236 = add i32 0, 0
  %t2237 = load i32, ptr %s7
  %t2238 = add i32 0, 1
  %t2239 = add i32 %t2237, %t2238
  store i32 %t2239, ptr %s7
  %t2240 = add i32 0, 0
  %t2241 = add i32 0, 0
  br label %Lend_2209
Lelse_2209:
  %t2242 = add i32 0, 0
  br label %Lend_2209
Lend_2209:
  %t2243 = phi i32 [ %t2241, %Lthen_2209 ], [ %t2242, %Lelse_2209 ]
  %t2244 = load i32, ptr %s0
  %t2245 = add i32 0, 0
  %t2246 = call i32 @dit_f4(i32 %t2244, i32 %t2245, i32 0, i32 0)
  store i32 %t2246, ptr %s4
  %t2247 = add i32 0, 0
  br label %Lwc_2169
Lwe_2169:
  %t2248 = add i32 0, 0
  %t2249 = load i32, ptr %s0
  %t2250 = add i32 0, 0
  %t2251 = call i32 @dit_f3(i32 %t2249, i32 %t2250, i32 0, i32 0)
  store i32 %t2251, ptr %s5
  %t2252 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t2253 = add i32 0, 0
  %t2254 = load i32, ptr %s0
  %t2255 = load i32, ptr %s5
  %t2256 = call i32 @dit_f5(i32 %t2254, i32 %t2255, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t2257 = add i32 0, 0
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
  %t2258 = add i32 0, 0
  %t2259 = load i32, ptr %s0
  %t2260 = load i32, ptr %s6
  %t2261 = call i32 @dit_f5(i32 %t2259, i32 %t2260, i32 0, i32 0)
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
  %t2262 = add i32 0, 0
  %t2263 = load i32, ptr %s0
  %t2264 = load i32, ptr %s7
  %t2265 = call i32 @dit_f2(i32 %t2263, i32 %t2264, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t2266 = add i32 0, 0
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
  %t2267 = add i32 0, 0
  %t2268 = load i32, ptr %s0
  %t2269 = load i32, ptr %s5
  %t2270 = call i32 @dit_f5(i32 %t2268, i32 %t2269, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t2271 = add i32 0, 0
  br label %Lwc_2272
Lwc_2272:
  %t2273 = load i32, ptr %s0
  %t2274 = add i32 %t2273, 1
  %t2275 = call ptr @dit_ptr(i32 %t2274)
  %t2276 = load i32, ptr %t2275, !tbaa !2
  %t2277 = load i32, ptr %s0
  %t2278 = add i32 %t2277, 2
  %t2279 = call ptr @dit_ptr(i32 %t2278)
  %t2280 = load i32, ptr %t2279, !tbaa !2
  %t2281 = icmp slt i32 %t2276, %t2280
  %t2282 = zext i1 %t2281 to i32
  %t2283 = icmp ne i32 %t2282, 0
  br i1 %t2283, label %Lthen_2283, label %Lelse_2283
Lthen_2283:
  %t2284 = load i32, ptr %s0
  %t2285 = call ptr @dit_ptr(i32 %t2284)
  %t2286 = load i32, ptr %t2285, !tbaa !2
  %t2287 = load i32, ptr %s0
  %t2288 = add i32 %t2287, 1
  %t2289 = call ptr @dit_ptr(i32 %t2288)
  %t2290 = load i32, ptr %t2289, !tbaa !2
  %t2291 = add i32 %t2286, 2
  %t2292 = call ptr @dit_ptr(i32 %t2291)
  %t2293 = load i32, ptr %t2292, !tbaa !2
  %t2294 = add i32 %t2293, %t2290
  %t2295 = call ptr @dit_ptr(i32 %t2294)
  %t2296 = load i32, ptr %t2295, !tbaa !2
  %t2297 = add i32 0, 32
  %t2298 = icmp eq i32 %t2296, %t2297
  %t2299 = zext i1 %t2298 to i32
  br label %Lend_2283
Lelse_2283:
  %t2300 = add i32 0, 0
  %t2301 = add i32 0, 1
  %t2302 = icmp eq i32 %t2300, %t2301
  %t2303 = zext i1 %t2302 to i32
  br label %Lend_2283
Lend_2283:
  %t2304 = phi i32 [ %t2299, %Lthen_2283 ], [ %t2303, %Lelse_2283 ]
  %t2305 = icmp ne i32 %t2304, 0
  br i1 %t2305, label %Lwb_2272, label %Lwe_2272
Lwb_2272:
  %t2306 = load i32, ptr %s0
  %t2307 = load i32, ptr %s0
  %t2308 = add i32 %t2307, 1
  %t2309 = call ptr @dit_ptr(i32 %t2308)
  %t2310 = load i32, ptr %t2309, !tbaa !2
  %t2311 = add i32 0, 1
  %t2312 = add i32 %t2310, %t2311
  %t2313 = add i32 %t2306, 1
  %t2314 = call ptr @dit_ptr(i32 %t2313)
  store i32 %t2312, ptr %t2314, !tbaa !2
  %t2315 = add i32 0, 0
  br label %Lwc_2272
Lwe_2272:
  %t2316 = add i32 0, 0
  %t2317 = load i32, ptr %s0
  %t2318 = add i32 0, 0
  %t2319 = call i32 @dit_f3(i32 %t2317, i32 %t2318, i32 0, i32 0)
  store i32 %t2319, ptr %s4
  %t2320 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t2321 = add i32 0, 0
  %t2322 = load i32, ptr %s0
  %t2323 = load i32, ptr %s4
  %t2324 = call i32 @dit_f5(i32 %t2322, i32 %t2323, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t2325 = add i32 0, 0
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
  %t2326 = add i32 0, 0
  %t2327 = load i32, ptr %s0
  %t2328 = load i32, ptr %s6
  %t2329 = call i32 @dit_f5(i32 %t2327, i32 %t2328, i32 0, i32 0)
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
  %t2330 = add i32 0, 0
  %t2331 = load i32, ptr %s0
  %t2332 = add i32 0, 0
  %t2333 = call i32 @dit_f3(i32 %t2331, i32 %t2332, i32 0, i32 0)
  store i32 %t2333, ptr %s5
  %t2334 = add i32 0, 0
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
  %t2335 = add i32 0, 0
  %t2336 = load i32, ptr %s0
  %t2337 = load i32, ptr %s5
  %t2338 = call i32 @dit_f2(i32 %t2336, i32 %t2337, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t2339 = add i32 0, 0
  call i32 @putchar(i32 76)
  call i32 @putchar(i32 119)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 95)
  %t2340 = add i32 0, 0
  %t2341 = load i32, ptr %s0
  %t2342 = load i32, ptr %s5
  %t2343 = call i32 @dit_f2(i32 %t2341, i32 %t2342, i32 0, i32 0)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  %t2344 = add i32 0, 0
  %t2345 = load i32, ptr %s0
  %t2346 = add i32 0, 0
  %t2347 = call i32 @dit_f3(i32 %t2345, i32 %t2346, i32 0, i32 0)
  store i32 %t2347, ptr %s6
  %t2348 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t2349 = add i32 0, 0
  %t2350 = load i32, ptr %s0
  %t2351 = load i32, ptr %s6
  %t2352 = call i32 @dit_f5(i32 %t2350, i32 %t2351, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t2353 = add i32 0, 0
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
  %t2354 = add i32 0, 0
  %t2355 = load i32, ptr %s0
  %t2356 = load i32, ptr %s4
  %t2357 = call i32 @dit_f5(i32 %t2355, i32 %t2356, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 10)
  %t2358 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  %t2359 = add i32 0, 0
  %t2360 = load i32, ptr %s0
  %t2361 = load i32, ptr %s6
  %t2362 = call i32 @dit_f5(i32 %t2360, i32 %t2361, i32 0, i32 0)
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
  %t2363 = add i32 0, 0
  %t2364 = load i32, ptr %s0
  %t2365 = load i32, ptr %s5
  %t2366 = call i32 @dit_f2(i32 %t2364, i32 %t2365, i32 0, i32 0)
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
  %t2367 = add i32 0, 0
  %t2368 = load i32, ptr %s0
  %t2369 = load i32, ptr %s5
  %t2370 = call i32 @dit_f2(i32 %t2368, i32 %t2369, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t2371 = add i32 0, 0
  call i32 @putchar(i32 76)
  call i32 @putchar(i32 119)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 95)
  %t2372 = add i32 0, 0
  %t2373 = load i32, ptr %s0
  %t2374 = load i32, ptr %s5
  %t2375 = call i32 @dit_f2(i32 %t2373, i32 %t2374, i32 0, i32 0)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  %t2376 = add i32 0, 0
  %t2377 = load i32, ptr %s0
  %t2378 = add i32 0, 0
  %t2379 = call i32 @dit_f4(i32 %t2377, i32 %t2378, i32 0, i32 0)
  store i32 %t2379, ptr %s6
  %t2380 = add i32 0, 0
  %t2381 = load i32, ptr %s0
  %t2382 = add i32 0, 0
  %t2383 = call i32 @dit_f4(i32 %t2381, i32 %t2382, i32 0, i32 0)
  store i32 %t2383, ptr %s6
  %t2384 = add i32 0, 0
  br label %Lwc_2385
Lwc_2385:
  %t2386 = load i32, ptr %s6
  %t2387 = add i32 0, 34
  %t2388 = icmp ne i32 %t2386, %t2387
  %t2389 = zext i1 %t2388 to i32
  %t2390 = icmp ne i32 %t2389, 0
  br i1 %t2390, label %Lwb_2385, label %Lwe_2385
Lwb_2385:
  %t2391 = load i32, ptr %s6
  %t2392 = add i32 0, 92
  %t2393 = icmp eq i32 %t2391, %t2392
  %t2394 = zext i1 %t2393 to i32
  %t2395 = icmp ne i32 %t2394, 0
  br i1 %t2395, label %Lthen_2395, label %Lelse_2395
Lthen_2395:
  %t2396 = load i32, ptr %s0
  %t2397 = add i32 0, 0
  %t2398 = call i32 @dit_f4(i32 %t2396, i32 %t2397, i32 0, i32 0)
  store i32 %t2398, ptr %s7
  %t2399 = add i32 0, 0
  %t2400 = load i32, ptr %s7
  %t2401 = add i32 0, 110
  %t2402 = icmp eq i32 %t2400, %t2401
  %t2403 = zext i1 %t2402 to i32
  %t2404 = icmp ne i32 %t2403, 0
  br i1 %t2404, label %Lthen_2404, label %Lelse_2404
Lthen_2404:
  %t2405 = add i32 0, 10
  store i32 %t2405, ptr %s6
  %t2406 = add i32 0, 0
  br label %Lend_2404
Lelse_2404:
  %t2407 = load i32, ptr %s7
  %t2408 = add i32 0, 116
  %t2409 = icmp eq i32 %t2407, %t2408
  %t2410 = zext i1 %t2409 to i32
  %t2411 = icmp ne i32 %t2410, 0
  br i1 %t2411, label %Lthen_2411, label %Lelse_2411
Lthen_2411:
  %t2412 = add i32 0, 9
  store i32 %t2412, ptr %s6
  %t2413 = add i32 0, 0
  br label %Lend_2411
Lelse_2411:
  %t2414 = load i32, ptr %s7
  store i32 %t2414, ptr %s6
  %t2415 = add i32 0, 0
  br label %Lend_2411
Lend_2411:
  %t2416 = phi i32 [ %t2413, %Lthen_2411 ], [ %t2415, %Lelse_2411 ]
  br label %Lend_2404
Lend_2404:
  %t2417 = phi i32 [ %t2406, %Lthen_2404 ], [ %t2416, %Lend_2411 ]
  br label %Lend_2395
Lelse_2395:
  %t2418 = load i32, ptr %s6
  store i32 %t2418, ptr %s6
  %t2419 = add i32 0, 0
  br label %Lend_2395
Lend_2395:
  %t2420 = phi i32 [ %t2417, %Lend_2404 ], [ %t2419, %Lelse_2395 ]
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
  %t2421 = add i32 0, 0
  %t2422 = load i32, ptr %s0
  %t2423 = load i32, ptr %s6
  %t2424 = call i32 @dit_f2(i32 %t2422, i32 %t2423, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  %t2425 = add i32 0, 0
  %t2426 = load i32, ptr %s0
  %t2427 = load i32, ptr %s4
  %t2428 = call i32 @dit_f5(i32 %t2426, i32 %t2427, i32 0, i32 0)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t2429 = add i32 0, 0
  %t2430 = load i32, ptr %s0
  %t2431 = add i32 0, 0
  %t2432 = call i32 @dit_f4(i32 %t2430, i32 %t2431, i32 0, i32 0)
  store i32 %t2432, ptr %s6
  %t2433 = add i32 0, 0
  br label %Lwc_2385
Lwe_2385:
  %t2434 = add i32 0, 0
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
  %t2435 = add i32 0, 0
  %t2436 = load i32, ptr %s0
  %t2437 = load i32, ptr %s4
  %t2438 = call i32 @dit_f5(i32 %t2436, i32 %t2437, i32 0, i32 0)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t2439 = add i32 0, 0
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
  %t2440 = add i32 0, 0
  %t2441 = load i32, ptr %s0
  %t2442 = load i32, ptr %s5
  %t2443 = call i32 @dit_f2(i32 %t2441, i32 %t2442, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t2444 = add i32 0, 0
  call i32 @putchar(i32 76)
  call i32 @putchar(i32 119)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 95)
  %t2445 = add i32 0, 0
  %t2446 = load i32, ptr %s0
  %t2447 = load i32, ptr %s5
  %t2448 = call i32 @dit_f2(i32 %t2446, i32 %t2447, i32 0, i32 0)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  %t2449 = add i32 0, 0
  %t2450 = load i32, ptr %s0
  %t2451 = add i32 0, 4
  %t2452 = add i32 %t2450, 4
  %t2453 = call ptr @dit_ptr(i32 %t2452)
  store i32 %t2451, ptr %t2453, !tbaa !2
  %t2454 = add i32 0, 0
  %t2455 = load i32, ptr %s0
  %t2456 = load i32, ptr %s5
  %t2457 = add i32 %t2455, 5
  %t2458 = call ptr @dit_ptr(i32 %t2457)
  store i32 %t2456, ptr %t2458, !tbaa !2
  %t2459 = add i32 0, 0
  %t2460 = load i32, ptr %s0
  %t2461 = add i32 0, 0
  %t2462 = call i32 @dit_f3(i32 %t2460, i32 %t2461, i32 0, i32 0)
  store i32 %t2462, ptr %s3
  %t2463 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t2464 = add i32 0, 0
  %t2465 = load i32, ptr %s0
  %t2466 = load i32, ptr %s3
  %t2467 = call i32 @dit_f5(i32 %t2465, i32 %t2466, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t2468 = add i32 0, 0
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
  %t2469 = add i32 0, 0
  %t2470 = load i32, ptr %s3
  br label %Lend_2121
Lelse_2121:
  %t2471 = load i32, ptr %s2
  %t2472 = add i32 0, 80
  %t2473 = icmp eq i32 %t2471, %t2472
  %t2474 = zext i1 %t2473 to i32
  %t2475 = icmp ne i32 %t2474, 0
  br i1 %t2475, label %Lthen_2475, label %Lelse_2475
Lthen_2475:
  %t2476 = load i32, ptr %s0
  %t2477 = add i32 %t2476, 7
  %t2478 = call ptr @dit_ptr(i32 %t2477)
  %t2479 = load i32, ptr %t2478, !tbaa !2
  %t2480 = load i32, ptr %s0
  %t2481 = add i32 %t2480, 7
  %t2482 = call ptr @dit_ptr(i32 %t2481)
  %t2483 = load i32, ptr %t2482, !tbaa !2
  %t2484 = add i32 0, 2
  %t2485 = sdiv i32 %t2483, %t2484
  %t2486 = add i32 0, 2
  %t2487 = mul i32 %t2485, %t2486
  %t2488 = sub i32 %t2479, %t2487
  %t2489 = add i32 0, 0
  %t2490 = icmp eq i32 %t2488, %t2489
  %t2491 = zext i1 %t2490 to i32
  %t2492 = icmp ne i32 %t2491, 0
  br i1 %t2492, label %Lthen_2492, label %Lelse_2492
Lthen_2492:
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
  %t2493 = add i32 0, 0
  %t2494 = add i32 0, -1
  %t2495 = call i32 @dit_alloc(i32 %t2494)
  %t2496 = add i32 0, 0
  br label %Lend_2492
Lelse_2492:
  %t2497 = add i32 0, 0
  br label %Lend_2492
Lend_2492:
  %t2498 = phi i32 [ %t2496, %Lthen_2492 ], [ %t2497, %Lelse_2492 ]
  %t2499 = load i32, ptr %s0
  %t2500 = add i32 0, 0
  %t2501 = call i32 @dit_f4(i32 %t2499, i32 %t2500, i32 0, i32 0)
  store i32 %t2501, ptr %s4
  %t2502 = add i32 0, 0
  %t2503 = load i32, ptr %s0
  %t2504 = add i32 0, 0
  %t2505 = call i32 @dit_f4(i32 %t2503, i32 %t2504, i32 0, i32 0)
  store i32 %t2505, ptr %s4
  %t2506 = add i32 0, 0
  br label %Lwc_2507
Lwc_2507:
  %t2508 = load i32, ptr %s4
  %t2509 = add i32 0, 34
  %t2510 = icmp ne i32 %t2508, %t2509
  %t2511 = zext i1 %t2510 to i32
  %t2512 = icmp ne i32 %t2511, 0
  br i1 %t2512, label %Lwb_2507, label %Lwe_2507
Lwb_2507:
  %t2513 = load i32, ptr %s4
  %t2514 = add i32 0, 92
  %t2515 = icmp eq i32 %t2513, %t2514
  %t2516 = zext i1 %t2515 to i32
  %t2517 = icmp ne i32 %t2516, 0
  br i1 %t2517, label %Lthen_2517, label %Lelse_2517
Lthen_2517:
  %t2518 = load i32, ptr %s0
  %t2519 = add i32 0, 0
  %t2520 = call i32 @dit_f4(i32 %t2518, i32 %t2519, i32 0, i32 0)
  store i32 %t2520, ptr %s5
  %t2521 = add i32 0, 0
  %t2522 = load i32, ptr %s5
  %t2523 = add i32 0, 110
  %t2524 = icmp eq i32 %t2522, %t2523
  %t2525 = zext i1 %t2524 to i32
  %t2526 = icmp ne i32 %t2525, 0
  br i1 %t2526, label %Lthen_2526, label %Lelse_2526
Lthen_2526:
  %t2527 = add i32 0, 10
  store i32 %t2527, ptr %s4
  %t2528 = add i32 0, 0
  br label %Lend_2526
Lelse_2526:
  %t2529 = load i32, ptr %s5
  %t2530 = add i32 0, 116
  %t2531 = icmp eq i32 %t2529, %t2530
  %t2532 = zext i1 %t2531 to i32
  %t2533 = icmp ne i32 %t2532, 0
  br i1 %t2533, label %Lthen_2533, label %Lelse_2533
Lthen_2533:
  %t2534 = add i32 0, 9
  store i32 %t2534, ptr %s4
  %t2535 = add i32 0, 0
  br label %Lend_2533
Lelse_2533:
  %t2536 = load i32, ptr %s5
  store i32 %t2536, ptr %s4
  %t2537 = add i32 0, 0
  br label %Lend_2533
Lend_2533:
  %t2538 = phi i32 [ %t2535, %Lthen_2533 ], [ %t2537, %Lelse_2533 ]
  br label %Lend_2526
Lend_2526:
  %t2539 = phi i32 [ %t2528, %Lthen_2526 ], [ %t2538, %Lend_2533 ]
  br label %Lend_2517
Lelse_2517:
  %t2540 = load i32, ptr %s4
  store i32 %t2540, ptr %s4
  %t2541 = add i32 0, 0
  br label %Lend_2517
Lend_2517:
  %t2542 = phi i32 [ %t2539, %Lend_2526 ], [ %t2541, %Lelse_2517 ]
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
  %t2543 = add i32 0, 0
  %t2544 = load i32, ptr %s0
  %t2545 = load i32, ptr %s4
  %t2546 = call i32 @dit_f2(i32 %t2544, i32 %t2545, i32 0, i32 0)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t2547 = add i32 0, 0
  %t2548 = load i32, ptr %s0
  %t2549 = add i32 0, 0
  %t2550 = call i32 @dit_f4(i32 %t2548, i32 %t2549, i32 0, i32 0)
  store i32 %t2550, ptr %s4
  %t2551 = add i32 0, 0
  br label %Lwc_2507
Lwe_2507:
  %t2552 = add i32 0, 0
  %t2553 = load i32, ptr %s0
  %t2554 = add i32 0, 0
  %t2555 = call i32 @dit_f3(i32 %t2553, i32 %t2554, i32 0, i32 0)
  store i32 %t2555, ptr %s3
  %t2556 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t2557 = add i32 0, 0
  %t2558 = load i32, ptr %s0
  %t2559 = load i32, ptr %s3
  %t2560 = call i32 @dit_f5(i32 %t2558, i32 %t2559, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t2561 = add i32 0, 0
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
  %t2562 = add i32 0, 0
  %t2563 = load i32, ptr %s3
  br label %Lend_2475
Lelse_2475:
  %t2564 = load i32, ptr %s2
  %t2565 = add i32 0, 72
  %t2566 = icmp eq i32 %t2564, %t2565
  %t2567 = zext i1 %t2566 to i32
  %t2568 = icmp ne i32 %t2567, 0
  br i1 %t2568, label %Lthen_2568, label %Lelse_2568
Lthen_2568:
  %t2569 = load i32, ptr %s0
  %t2570 = add i32 0, 0
  %t2571 = call i32 @dit_f1(i32 %t2569, i32 %t2570, i32 0, i32 0)
  store i32 %t2571, ptr %s5
  %t2572 = add i32 0, 0
  %t2573 = load i32, ptr %s0
  %t2574 = add i32 0, 0
  %t2575 = call i32 @dit_f3(i32 %t2573, i32 %t2574, i32 0, i32 0)
  store i32 %t2575, ptr %s3
  %t2576 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t2577 = add i32 0, 0
  %t2578 = load i32, ptr %s0
  %t2579 = load i32, ptr %s3
  %t2580 = call i32 @dit_f5(i32 %t2578, i32 %t2579, i32 0, i32 0)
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
  %t2581 = add i32 0, 0
  %t2582 = load i32, ptr %s0
  %t2583 = load i32, ptr %s5
  %t2584 = call i32 @dit_f5(i32 %t2582, i32 %t2583, i32 0, i32 0)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t2585 = add i32 0, 0
  %t2586 = load i32, ptr %s3
  br label %Lend_2568
Lelse_2568:
  %t2587 = load i32, ptr %s2
  %t2588 = add i32 0, 91
  %t2589 = icmp eq i32 %t2587, %t2588
  %t2590 = zext i1 %t2589 to i32
  %t2591 = icmp ne i32 %t2590, 0
  br i1 %t2591, label %Lthen_2591, label %Lelse_2591
Lthen_2591:
  %t2592 = load i32, ptr %s0
  %t2593 = add i32 0, 0
  %t2594 = call i32 @dit_f1(i32 %t2592, i32 %t2593, i32 0, i32 0)
  store i32 %t2594, ptr %s5
  %t2595 = add i32 0, 0
  %t2596 = load i32, ptr %s0
  %t2597 = add i32 0, 0
  %t2598 = call i32 @dit_f1(i32 %t2596, i32 %t2597, i32 0, i32 0)
  store i32 %t2598, ptr %s6
  %t2599 = add i32 0, 0
  %t2600 = load i32, ptr %s0
  %t2601 = load i32, ptr %s5
  %t2602 = add i32 %t2600, 6
  %t2603 = call ptr @dit_ptr(i32 %t2602)
  store i32 %t2601, ptr %t2603, !tbaa !2
  %t2604 = add i32 0, 0
  %t2605 = load i32, ptr %s0
  %t2606 = load i32, ptr %s6
  %t2607 = call i32 @dit_f8(i32 %t2605, i32 %t2606, i32 0, i32 0)
  %t2608 = load i32, ptr %s0
  %t2609 = add i32 0, 0
  %t2610 = call i32 @dit_f3(i32 %t2608, i32 %t2609, i32 0, i32 0)
  store i32 %t2610, ptr %s3
  %t2611 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t2612 = add i32 0, 0
  %t2613 = load i32, ptr %s0
  %t2614 = load i32, ptr %s3
  %t2615 = call i32 @dit_f5(i32 %t2613, i32 %t2614, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t2616 = add i32 0, 0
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
  %t2617 = add i32 0, 0
  %t2618 = load i32, ptr %s3
  br label %Lend_2591
Lelse_2591:
  %t2619 = load i32, ptr %s2
  %t2620 = add i32 0, 93
  %t2621 = icmp eq i32 %t2619, %t2620
  %t2622 = zext i1 %t2621 to i32
  %t2623 = icmp ne i32 %t2622, 0
  br i1 %t2623, label %Lthen_2623, label %Lelse_2623
Lthen_2623:
  %t2624 = load i32, ptr %s0
  %t2625 = add i32 0, 0
  %t2626 = call i32 @dit_f1(i32 %t2624, i32 %t2625, i32 0, i32 0)
  store i32 %t2626, ptr %s5
  %t2627 = add i32 0, 0
  %t2628 = load i32, ptr %s0
  %t2629 = load i32, ptr %s5
  %t2630 = call i32 @dit_f7(i32 %t2628, i32 %t2629, i32 0, i32 0)
  br label %Lend_2623
Lelse_2623:
  %t2631 = load i32, ptr %s2
  %t2632 = add i32 0, 101
  %t2633 = icmp eq i32 %t2631, %t2632
  %t2634 = zext i1 %t2633 to i32
  %t2635 = icmp ne i32 %t2634, 0
  br i1 %t2635, label %Lthen_2635, label %Lelse_2635
Lthen_2635:
  %t2636 = load i32, ptr %s0
  %t2637 = add i32 0, 0
  %t2638 = call i32 @dit_f1(i32 %t2636, i32 %t2637, i32 0, i32 0)
  store i32 %t2638, ptr %s5
  %t2639 = add i32 0, 0
  %t2640 = load i32, ptr %s0
  %t2641 = load i32, ptr %s5
  %t2642 = call i32 @dit_f7(i32 %t2640, i32 %t2641, i32 0, i32 0)
  br label %Lend_2635
Lelse_2635:
  %t2643 = load i32, ptr %s2
  %t2644 = add i32 0, 58
  %t2645 = icmp eq i32 %t2643, %t2644
  %t2646 = zext i1 %t2645 to i32
  %t2647 = icmp ne i32 %t2646, 0
  br i1 %t2647, label %Lthen_2647, label %Lelse_2647
Lthen_2647:
  %t2648 = load i32, ptr %s0
  %t2649 = add i32 0, 0
  %t2650 = call i32 @dit_f4(i32 %t2648, i32 %t2649, i32 0, i32 0)
  %t2651 = add i32 0, 48
  %t2652 = sub i32 %t2650, %t2651
  store i32 %t2652, ptr %s4
  %t2653 = add i32 0, 0
  %t2654 = load i32, ptr %s0
  %t2655 = add i32 0, 0
  %t2656 = call i32 @dit_f1(i32 %t2654, i32 %t2655, i32 0, i32 0)
  store i32 %t2656, ptr %s5
  %t2657 = add i32 0, 0
  %t2658 = load i32, ptr %s0
  %t2659 = add i32 0, 0
  %t2660 = call i32 @dit_f1(i32 %t2658, i32 %t2659, i32 0, i32 0)
  store i32 %t2660, ptr %s6
  %t2661 = add i32 0, 0
  %t2662 = load i32, ptr %s0
  %t2663 = load i32, ptr %s4
  %t2664 = add i32 %t2662, 6
  %t2665 = call ptr @dit_ptr(i32 %t2664)
  store i32 %t2663, ptr %t2665, !tbaa !2
  %t2666 = add i32 0, 0
  %t2667 = load i32, ptr %s0
  %t2668 = load i32, ptr %s5
  %t2669 = call i32 @dit_f9(i32 %t2667, i32 %t2668, i32 0, i32 0)
  store i32 %t2669, ptr %s5
  %t2670 = add i32 0, 0
  %t2671 = load i32, ptr %s0
  %t2672 = load i32, ptr %s5
  %t2673 = add i32 %t2671, 6
  %t2674 = call ptr @dit_ptr(i32 %t2673)
  store i32 %t2672, ptr %t2674, !tbaa !2
  %t2675 = add i32 0, 0
  %t2676 = load i32, ptr %s0
  %t2677 = load i32, ptr %s6
  %t2678 = call i32 @dit_f8(i32 %t2676, i32 %t2677, i32 0, i32 0)
  %t2679 = load i32, ptr %s0
  %t2680 = add i32 0, 0
  %t2681 = call i32 @dit_f3(i32 %t2679, i32 %t2680, i32 0, i32 0)
  store i32 %t2681, ptr %s3
  %t2682 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t2683 = add i32 0, 0
  %t2684 = load i32, ptr %s0
  %t2685 = load i32, ptr %s3
  %t2686 = call i32 @dit_f5(i32 %t2684, i32 %t2685, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t2687 = add i32 0, 0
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
  %t2688 = add i32 0, 0
  %t2689 = load i32, ptr %s3
  br label %Lend_2647
Lelse_2647:
  %t2690 = load i32, ptr %s2
  %t2691 = add i32 0, 46
  %t2692 = icmp eq i32 %t2690, %t2691
  %t2693 = zext i1 %t2692 to i32
  %t2694 = icmp ne i32 %t2693, 0
  br i1 %t2694, label %Lthen_2694, label %Lelse_2694
Lthen_2694:
  %t2695 = load i32, ptr %s0
  %t2696 = add i32 0, 0
  %t2697 = call i32 @dit_f4(i32 %t2695, i32 %t2696, i32 0, i32 0)
  %t2698 = add i32 0, 48
  %t2699 = sub i32 %t2697, %t2698
  store i32 %t2699, ptr %s4
  %t2700 = add i32 0, 0
  %t2701 = load i32, ptr %s0
  %t2702 = add i32 0, 0
  %t2703 = call i32 @dit_f1(i32 %t2701, i32 %t2702, i32 0, i32 0)
  store i32 %t2703, ptr %s5
  %t2704 = add i32 0, 0
  %t2705 = load i32, ptr %s0
  %t2706 = load i32, ptr %s4
  %t2707 = add i32 %t2705, 6
  %t2708 = call ptr @dit_ptr(i32 %t2707)
  store i32 %t2706, ptr %t2708, !tbaa !2
  %t2709 = add i32 0, 0
  %t2710 = load i32, ptr %s0
  %t2711 = load i32, ptr %s5
  %t2712 = call i32 @dit_f9(i32 %t2710, i32 %t2711, i32 0, i32 0)
  store i32 %t2712, ptr %s5
  %t2713 = add i32 0, 0
  %t2714 = load i32, ptr %s0
  %t2715 = load i32, ptr %s5
  %t2716 = call i32 @dit_f7(i32 %t2714, i32 %t2715, i32 0, i32 0)
  br label %Lend_2694
Lelse_2694:
  %t2717 = load i32, ptr %s2
  %t2718 = add i32 0, 86
  %t2719 = icmp eq i32 %t2717, %t2718
  %t2720 = zext i1 %t2719 to i32
  %t2721 = icmp ne i32 %t2720, 0
  br i1 %t2721, label %Lthen_2721, label %Lelse_2721
Lthen_2721:
  %t2722 = load i32, ptr %s0
  %t2723 = add i32 0, 0
  %t2724 = call i32 @dit_f1(i32 %t2722, i32 %t2723, i32 0, i32 0)
  store i32 %t2724, ptr %s5
  %t2725 = add i32 0, 0
  %t2726 = load i32, ptr %s0
  %t2727 = add i32 0, 0
  %t2728 = call i32 @dit_f3(i32 %t2726, i32 %t2727, i32 0, i32 0)
  store i32 %t2728, ptr %s3
  %t2729 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t2730 = add i32 0, 0
  %t2731 = load i32, ptr %s0
  %t2732 = load i32, ptr %s3
  %t2733 = call i32 @dit_f5(i32 %t2731, i32 %t2732, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t2734 = add i32 0, 0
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
  %t2735 = add i32 0, 0
  %t2736 = load i32, ptr %s0
  %t2737 = add i32 0, 0
  %t2738 = call i32 @dit_f3(i32 %t2736, i32 %t2737, i32 0, i32 0)
  store i32 %t2738, ptr %s4
  %t2739 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t2740 = add i32 0, 0
  %t2741 = load i32, ptr %s0
  %t2742 = load i32, ptr %s4
  %t2743 = call i32 @dit_f5(i32 %t2741, i32 %t2742, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t2744 = add i32 0, 0
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t2745 = add i32 0, 0
  %t2746 = load i32, ptr %s0
  %t2747 = load i32, ptr %s3
  %t2748 = call i32 @dit_f5(i32 %t2746, i32 %t2747, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  %t2749 = add i32 0, 0
  %t2750 = load i32, ptr %s0
  %t2751 = load i32, ptr %s5
  %t2752 = call i32 @dit_f5(i32 %t2750, i32 %t2751, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t2753 = add i32 0, 0
  %t2754 = load i32, ptr %s0
  %t2755 = add i32 0, 2
  %t2756 = add i32 %t2754, 6
  %t2757 = call ptr @dit_ptr(i32 %t2756)
  store i32 %t2755, ptr %t2757, !tbaa !2
  %t2758 = add i32 0, 0
  %t2759 = load i32, ptr %s0
  %t2760 = load i32, ptr %s4
  %t2761 = call i32 @dit_f9(i32 %t2759, i32 %t2760, i32 0, i32 0)
  store i32 %t2761, ptr %s4
  %t2762 = add i32 0, 0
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
  %t2763 = add i32 0, 0
  %t2764 = load i32, ptr %s0
  %t2765 = load i32, ptr %s4
  %t2766 = call i32 @dit_f5(i32 %t2764, i32 %t2765, i32 0, i32 0)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t2767 = add i32 0, 0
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
  %t2768 = add i32 0, 0
  %t2769 = load i32, ptr %s0
  %t2770 = load i32, ptr %s4
  %t2771 = call i32 @dit_f5(i32 %t2769, i32 %t2770, i32 0, i32 0)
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
  %t2772 = add i32 0, 0
  %t2773 = load i32, ptr %s0
  %t2774 = load i32, ptr %s3
  %t2775 = add i32 %t2773, 6
  %t2776 = call ptr @dit_ptr(i32 %t2775)
  store i32 %t2774, ptr %t2776, !tbaa !2
  %t2777 = add i32 0, 0
  %t2778 = load i32, ptr %s0
  %t2779 = load i32, ptr %s5
  %t2780 = call i32 @dit_f8(i32 %t2778, i32 %t2779, i32 0, i32 0)
  %t2781 = load i32, ptr %s0
  %t2782 = add i32 0, 1
  %t2783 = add i32 %t2781, 6
  %t2784 = call ptr @dit_ptr(i32 %t2783)
  store i32 %t2782, ptr %t2784, !tbaa !2
  %t2785 = add i32 0, 0
  %t2786 = load i32, ptr %s0
  %t2787 = load i32, ptr %s3
  %t2788 = call i32 @dit_f9(i32 %t2786, i32 %t2787, i32 0, i32 0)
  store i32 %t2788, ptr %s6
  %t2789 = add i32 0, 0
  %t2790 = load i32, ptr %s0
  %t2791 = add i32 0, 0
  %t2792 = call i32 @dit_f3(i32 %t2790, i32 %t2791, i32 0, i32 0)
  store i32 %t2792, ptr %s7
  %t2793 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t2794 = add i32 0, 0
  %t2795 = load i32, ptr %s0
  %t2796 = load i32, ptr %s7
  %t2797 = call i32 @dit_f5(i32 %t2795, i32 %t2796, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t2798 = add i32 0, 0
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
  %t2799 = add i32 0, 0
  %t2800 = load i32, ptr %s0
  %t2801 = load i32, ptr %s6
  %t2802 = add i32 %t2800, 6
  %t2803 = call ptr @dit_ptr(i32 %t2802)
  store i32 %t2801, ptr %t2803, !tbaa !2
  %t2804 = add i32 0, 0
  %t2805 = load i32, ptr %s0
  %t2806 = load i32, ptr %s7
  %t2807 = call i32 @dit_f8(i32 %t2805, i32 %t2806, i32 0, i32 0)
  %t2808 = load i32, ptr %s3
  br label %Lend_2721
Lelse_2721:
  %t2809 = load i32, ptr %s2
  %t2810 = add i32 0, 94
  %t2811 = icmp eq i32 %t2809, %t2810
  %t2812 = zext i1 %t2811 to i32
  %t2813 = icmp ne i32 %t2812, 0
  br i1 %t2813, label %Lthen_2813, label %Lelse_2813
Lthen_2813:
  %t2814 = load i32, ptr %s0
  %t2815 = add i32 0, 0
  %t2816 = call i32 @dit_f1(i32 %t2814, i32 %t2815, i32 0, i32 0)
  store i32 %t2816, ptr %s5
  %t2817 = add i32 0, 0
  %t2818 = load i32, ptr %s0
  %t2819 = add i32 0, 0
  %t2820 = call i32 @dit_f1(i32 %t2818, i32 %t2819, i32 0, i32 0)
  store i32 %t2820, ptr %s6
  %t2821 = add i32 0, 0
  %t2822 = load i32, ptr %s0
  %t2823 = add i32 0, 1
  %t2824 = add i32 %t2822, 6
  %t2825 = call ptr @dit_ptr(i32 %t2824)
  store i32 %t2823, ptr %t2825, !tbaa !2
  %t2826 = add i32 0, 0
  %t2827 = load i32, ptr %s0
  %t2828 = load i32, ptr %s5
  %t2829 = call i32 @dit_f9(i32 %t2827, i32 %t2828, i32 0, i32 0)
  store i32 %t2829, ptr %s4
  %t2830 = add i32 0, 0
  %t2831 = load i32, ptr %s0
  %t2832 = load i32, ptr %s4
  %t2833 = call i32 @dit_f7(i32 %t2831, i32 %t2832, i32 0, i32 0)
  store i32 %t2833, ptr %s7
  %t2834 = add i32 0, 0
  %t2835 = load i32, ptr %s0
  %t2836 = add i32 0, 0
  %t2837 = call i32 @dit_f3(i32 %t2835, i32 %t2836, i32 0, i32 0)
  store i32 %t2837, ptr %s3
  %t2838 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t2839 = add i32 0, 0
  %t2840 = load i32, ptr %s0
  %t2841 = load i32, ptr %s3
  %t2842 = call i32 @dit_f5(i32 %t2840, i32 %t2841, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t2843 = add i32 0, 0
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t2844 = add i32 0, 0
  %t2845 = load i32, ptr %s0
  %t2846 = load i32, ptr %s5
  %t2847 = call i32 @dit_f5(i32 %t2845, i32 %t2846, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  %t2848 = add i32 0, 0
  %t2849 = load i32, ptr %s0
  %t2850 = load i32, ptr %s7
  %t2851 = call i32 @dit_f5(i32 %t2849, i32 %t2850, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t2852 = add i32 0, 0
  %t2853 = load i32, ptr %s0
  %t2854 = add i32 0, 2
  %t2855 = add i32 %t2853, 6
  %t2856 = call ptr @dit_ptr(i32 %t2855)
  store i32 %t2854, ptr %t2856, !tbaa !2
  %t2857 = add i32 0, 0
  %t2858 = load i32, ptr %s0
  %t2859 = load i32, ptr %s3
  %t2860 = call i32 @dit_f9(i32 %t2858, i32 %t2859, i32 0, i32 0)
  store i32 %t2860, ptr %s3
  %t2861 = add i32 0, 0
  %t2862 = load i32, ptr %s0
  %t2863 = load i32, ptr %s3
  %t2864 = add i32 %t2862, 6
  %t2865 = call ptr @dit_ptr(i32 %t2864)
  store i32 %t2863, ptr %t2865, !tbaa !2
  %t2866 = add i32 0, 0
  %t2867 = load i32, ptr %s0
  %t2868 = load i32, ptr %s6
  %t2869 = call i32 @dit_f8(i32 %t2867, i32 %t2868, i32 0, i32 0)
  %t2870 = load i32, ptr %s0
  %t2871 = add i32 0, 1
  %t2872 = add i32 %t2870, 6
  %t2873 = call ptr @dit_ptr(i32 %t2872)
  store i32 %t2871, ptr %t2873, !tbaa !2
  %t2874 = add i32 0, 0
  %t2875 = load i32, ptr %s0
  %t2876 = load i32, ptr %s7
  %t2877 = call i32 @dit_f9(i32 %t2875, i32 %t2876, i32 0, i32 0)
  store i32 %t2877, ptr %s7
  %t2878 = add i32 0, 0
  %t2879 = load i32, ptr %s0
  %t2880 = load i32, ptr %s4
  %t2881 = add i32 %t2879, 6
  %t2882 = call ptr @dit_ptr(i32 %t2881)
  store i32 %t2880, ptr %t2882, !tbaa !2
  %t2883 = add i32 0, 0
  %t2884 = load i32, ptr %s0
  %t2885 = load i32, ptr %s7
  %t2886 = call i32 @dit_f8(i32 %t2884, i32 %t2885, i32 0, i32 0)
  %t2887 = load i32, ptr %s0
  %t2888 = add i32 0, 0
  %t2889 = call i32 @dit_f3(i32 %t2887, i32 %t2888, i32 0, i32 0)
  store i32 %t2889, ptr %s3
  %t2890 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t2891 = add i32 0, 0
  %t2892 = load i32, ptr %s0
  %t2893 = load i32, ptr %s3
  %t2894 = call i32 @dit_f5(i32 %t2892, i32 %t2893, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t2895 = add i32 0, 0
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
  %t2896 = add i32 0, 0
  %t2897 = load i32, ptr %s3
  br label %Lend_2813
Lelse_2813:
  %t2898 = load i32, ptr %s2
  %t2899 = add i32 0, 69
  %t2900 = icmp eq i32 %t2898, %t2899
  %t2901 = zext i1 %t2900 to i32
  %t2902 = icmp ne i32 %t2901, 0
  br i1 %t2902, label %Lthen_2902, label %Lelse_2902
Lthen_2902:
  %t2903 = load i32, ptr %s0
  %t2904 = add i32 0, 0
  %t2905 = call i32 @dit_f1(i32 %t2903, i32 %t2904, i32 0, i32 0)
  store i32 %t2905, ptr %s5
  %t2906 = add i32 0, 0
  %t2907 = load i32, ptr %s0
  %t2908 = add i32 0, 0
  %t2909 = call i32 @dit_f1(i32 %t2907, i32 %t2908, i32 0, i32 0)
  store i32 %t2909, ptr %s6
  %t2910 = add i32 0, 0
  %t2911 = load i32, ptr %s0
  %t2912 = add i32 0, 0
  %t2913 = call i32 @dit_f3(i32 %t2911, i32 %t2912, i32 0, i32 0)
  store i32 %t2913, ptr %s3
  %t2914 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t2915 = add i32 0, 0
  %t2916 = load i32, ptr %s0
  %t2917 = load i32, ptr %s3
  %t2918 = call i32 @dit_f5(i32 %t2916, i32 %t2917, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t2919 = add i32 0, 0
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
  %t2920 = add i32 0, 0
  %t2921 = load i32, ptr %s0
  %t2922 = add i32 0, 2
  %t2923 = add i32 %t2921, 6
  %t2924 = call ptr @dit_ptr(i32 %t2923)
  store i32 %t2922, ptr %t2924, !tbaa !2
  %t2925 = add i32 0, 0
  %t2926 = load i32, ptr %s0
  %t2927 = load i32, ptr %s3
  %t2928 = call i32 @dit_f9(i32 %t2926, i32 %t2927, i32 0, i32 0)
  store i32 %t2928, ptr %s4
  %t2929 = add i32 0, 0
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
  %t2930 = add i32 0, 0
  %t2931 = load i32, ptr %s0
  %t2932 = load i32, ptr %s4
  %t2933 = call i32 @dit_f5(i32 %t2931, i32 %t2932, i32 0, i32 0)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t2934 = add i32 0, 0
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
  %t2935 = add i32 0, 0
  %t2936 = load i32, ptr %s0
  %t2937 = load i32, ptr %s4
  %t2938 = call i32 @dit_f5(i32 %t2936, i32 %t2937, i32 0, i32 0)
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
  %t2939 = add i32 0, 0
  %t2940 = load i32, ptr %s0
  %t2941 = load i32, ptr %s3
  %t2942 = add i32 %t2940, 6
  %t2943 = call ptr @dit_ptr(i32 %t2942)
  store i32 %t2941, ptr %t2943, !tbaa !2
  %t2944 = add i32 0, 0
  %t2945 = load i32, ptr %s0
  %t2946 = load i32, ptr %s5
  %t2947 = call i32 @dit_f8(i32 %t2945, i32 %t2946, i32 0, i32 0)
  %t2948 = load i32, ptr %s0
  %t2949 = add i32 0, 1
  %t2950 = add i32 %t2948, 6
  %t2951 = call ptr @dit_ptr(i32 %t2950)
  store i32 %t2949, ptr %t2951, !tbaa !2
  %t2952 = add i32 0, 0
  %t2953 = load i32, ptr %s0
  %t2954 = load i32, ptr %s3
  %t2955 = call i32 @dit_f9(i32 %t2953, i32 %t2954, i32 0, i32 0)
  store i32 %t2955, ptr %s4
  %t2956 = add i32 0, 0
  %t2957 = load i32, ptr %s0
  %t2958 = load i32, ptr %s4
  %t2959 = add i32 %t2957, 6
  %t2960 = call ptr @dit_ptr(i32 %t2959)
  store i32 %t2958, ptr %t2960, !tbaa !2
  %t2961 = add i32 0, 0
  %t2962 = load i32, ptr %s0
  %t2963 = load i32, ptr %s6
  %t2964 = call i32 @dit_f8(i32 %t2962, i32 %t2963, i32 0, i32 0)
  %t2965 = load i32, ptr %s3
  br label %Lend_2902
Lelse_2902:
  %t2966 = load i32, ptr %s2
  %t2967 = add i32 0, 68
  %t2968 = icmp eq i32 %t2966, %t2967
  %t2969 = zext i1 %t2968 to i32
  %t2970 = icmp ne i32 %t2969, 0
  br i1 %t2970, label %Lthen_2970, label %Lelse_2970
Lthen_2970:
  %t2971 = load i32, ptr %s0
  %t2972 = add i32 0, 0
  %t2973 = call i32 @dit_f1(i32 %t2971, i32 %t2972, i32 0, i32 0)
  store i32 %t2973, ptr %s5
  %t2974 = add i32 0, 0
  %t2975 = load i32, ptr %s0
  %t2976 = add i32 0, 0
  %t2977 = call i32 @dit_f3(i32 %t2975, i32 %t2976, i32 0, i32 0)
  store i32 %t2977, ptr %s3
  %t2978 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t2979 = add i32 0, 0
  %t2980 = load i32, ptr %s0
  %t2981 = load i32, ptr %s3
  %t2982 = call i32 @dit_f5(i32 %t2980, i32 %t2981, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t2983 = add i32 0, 0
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
  %t2984 = add i32 0, 0
  %t2985 = load i32, ptr %s0
  %t2986 = add i32 0, 0
  %t2987 = call i32 @dit_f3(i32 %t2985, i32 %t2986, i32 0, i32 0)
  store i32 %t2987, ptr %s4
  %t2988 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t2989 = add i32 0, 0
  %t2990 = load i32, ptr %s0
  %t2991 = load i32, ptr %s4
  %t2992 = call i32 @dit_f5(i32 %t2990, i32 %t2991, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t2993 = add i32 0, 0
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t2994 = add i32 0, 0
  %t2995 = load i32, ptr %s0
  %t2996 = load i32, ptr %s3
  %t2997 = call i32 @dit_f5(i32 %t2995, i32 %t2996, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  %t2998 = add i32 0, 0
  %t2999 = load i32, ptr %s0
  %t3000 = load i32, ptr %s5
  %t3001 = call i32 @dit_f5(i32 %t2999, i32 %t3000, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t3002 = add i32 0, 0
  %t3003 = load i32, ptr %s0
  %t3004 = add i32 0, 3
  %t3005 = add i32 %t3003, 6
  %t3006 = call ptr @dit_ptr(i32 %t3005)
  store i32 %t3004, ptr %t3006, !tbaa !2
  %t3007 = add i32 0, 0
  %t3008 = load i32, ptr %s0
  %t3009 = load i32, ptr %s4
  %t3010 = call i32 @dit_f9(i32 %t3008, i32 %t3009, i32 0, i32 0)
  store i32 %t3010, ptr %s4
  %t3011 = add i32 0, 0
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
  %t3012 = add i32 0, 0
  %t3013 = load i32, ptr %s0
  %t3014 = load i32, ptr %s4
  %t3015 = call i32 @dit_f5(i32 %t3013, i32 %t3014, i32 0, i32 0)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t3016 = add i32 0, 0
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
  %t3017 = add i32 0, 0
  %t3018 = load i32, ptr %s0
  %t3019 = load i32, ptr %s4
  %t3020 = call i32 @dit_f5(i32 %t3018, i32 %t3019, i32 0, i32 0)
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
  %t3021 = add i32 0, 0
  %t3022 = load i32, ptr %s0
  %t3023 = load i32, ptr %s3
  %t3024 = add i32 %t3022, 6
  %t3025 = call ptr @dit_ptr(i32 %t3024)
  store i32 %t3023, ptr %t3025, !tbaa !2
  %t3026 = add i32 0, 0
  %t3027 = load i32, ptr %s0
  %t3028 = load i32, ptr %s5
  %t3029 = call i32 @dit_f8(i32 %t3027, i32 %t3028, i32 0, i32 0)
  %t3030 = load i32, ptr %s0
  %t3031 = add i32 0, 1
  %t3032 = add i32 %t3030, 6
  %t3033 = call ptr @dit_ptr(i32 %t3032)
  store i32 %t3031, ptr %t3033, !tbaa !2
  %t3034 = add i32 0, 0
  %t3035 = load i32, ptr %s0
  %t3036 = load i32, ptr %s3
  %t3037 = call i32 @dit_f9(i32 %t3035, i32 %t3036, i32 0, i32 0)
  store i32 %t3037, ptr %s6
  %t3038 = add i32 0, 0
  %t3039 = load i32, ptr %s0
  %t3040 = add i32 0, 0
  %t3041 = call i32 @dit_f3(i32 %t3039, i32 %t3040, i32 0, i32 0)
  store i32 %t3041, ptr %s7
  %t3042 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t3043 = add i32 0, 0
  %t3044 = load i32, ptr %s0
  %t3045 = load i32, ptr %s7
  %t3046 = call i32 @dit_f5(i32 %t3044, i32 %t3045, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t3047 = add i32 0, 0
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
  %t3048 = add i32 0, 0
  %t3049 = load i32, ptr %s0
  %t3050 = load i32, ptr %s6
  %t3051 = add i32 %t3049, 6
  %t3052 = call ptr @dit_ptr(i32 %t3051)
  store i32 %t3050, ptr %t3052, !tbaa !2
  %t3053 = add i32 0, 0
  %t3054 = load i32, ptr %s0
  %t3055 = load i32, ptr %s7
  %t3056 = call i32 @dit_f8(i32 %t3054, i32 %t3055, i32 0, i32 0)
  %t3057 = load i32, ptr %s0
  %t3058 = add i32 0, 2
  %t3059 = add i32 %t3057, 6
  %t3060 = call ptr @dit_ptr(i32 %t3059)
  store i32 %t3058, ptr %t3060, !tbaa !2
  %t3061 = add i32 0, 0
  %t3062 = load i32, ptr %s0
  %t3063 = load i32, ptr %s3
  %t3064 = call i32 @dit_f9(i32 %t3062, i32 %t3063, i32 0, i32 0)
  store i32 %t3064, ptr %s6
  %t3065 = add i32 0, 0
  %t3066 = load i32, ptr %s0
  %t3067 = add i32 0, 3
  %t3068 = add i32 %t3066, 6
  %t3069 = call ptr @dit_ptr(i32 %t3068)
  store i32 %t3067, ptr %t3069, !tbaa !2
  %t3070 = add i32 0, 0
  %t3071 = load i32, ptr %s0
  %t3072 = load i32, ptr %s3
  %t3073 = call i32 @dit_f9(i32 %t3071, i32 %t3072, i32 0, i32 0)
  store i32 %t3073, ptr %s7
  %t3074 = add i32 0, 0
  %t3075 = load i32, ptr %s0
  %t3076 = load i32, ptr %s6
  %t3077 = add i32 %t3075, 6
  %t3078 = call ptr @dit_ptr(i32 %t3077)
  store i32 %t3076, ptr %t3078, !tbaa !2
  %t3079 = add i32 0, 0
  %t3080 = load i32, ptr %s0
  %t3081 = load i32, ptr %s7
  %t3082 = call i32 @dit_f8(i32 %t3080, i32 %t3081, i32 0, i32 0)
  %t3083 = load i32, ptr %s3
  br label %Lend_2970
Lelse_2970:
  %t3084 = load i32, ptr %s2
  %t3085 = add i32 0, 71
  %t3086 = icmp eq i32 %t3084, %t3085
  %t3087 = zext i1 %t3086 to i32
  %t3088 = icmp ne i32 %t3087, 0
  br i1 %t3088, label %Lthen_3088, label %Lelse_3088
Lthen_3088:
  %t3089 = load i32, ptr %s0
  %t3090 = add i32 0, 0
  %t3091 = call i32 @dit_f1(i32 %t3089, i32 %t3090, i32 0, i32 0)
  store i32 %t3091, ptr %s5
  %t3092 = add i32 0, 0
  %t3093 = load i32, ptr %s0
  %t3094 = add i32 0, 0
  %t3095 = call i32 @dit_f1(i32 %t3093, i32 %t3094, i32 0, i32 0)
  store i32 %t3095, ptr %s6
  %t3096 = add i32 0, 0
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
  %t3097 = add i32 0, 0
  %t3098 = load i32, ptr %s0
  %t3099 = load i32, ptr %s5
  %t3100 = call i32 @dit_f5(i32 %t3098, i32 %t3099, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3101 = add i32 0, 0
  %t3102 = load i32, ptr %s0
  %t3103 = load i32, ptr %s6
  %t3104 = call i32 @dit_f5(i32 %t3102, i32 %t3103, i32 0, i32 0)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t3105 = add i32 0, 0
  %t3106 = load i32, ptr %s0
  %t3107 = add i32 0, 0
  %t3108 = call i32 @dit_f3(i32 %t3106, i32 %t3107, i32 0, i32 0)
  store i32 %t3108, ptr %s3
  %t3109 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t3110 = add i32 0, 0
  %t3111 = load i32, ptr %s0
  %t3112 = load i32, ptr %s3
  %t3113 = call i32 @dit_f5(i32 %t3111, i32 %t3112, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t3114 = add i32 0, 0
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
  %t3115 = add i32 0, 0
  %t3116 = load i32, ptr %s3
  br label %Lend_3088
Lelse_3088:
  %t3117 = load i32, ptr %s2
  %t3118 = add i32 0, 103
  %t3119 = icmp eq i32 %t3117, %t3118
  %t3120 = zext i1 %t3119 to i32
  %t3121 = icmp ne i32 %t3120, 0
  br i1 %t3121, label %Lthen_3121, label %Lelse_3121
Lthen_3121:
  %t3122 = load i32, ptr %s0
  %t3123 = add i32 0, 0
  %t3124 = call i32 @dit_f1(i32 %t3122, i32 %t3123, i32 0, i32 0)
  store i32 %t3124, ptr %s5
  %t3125 = add i32 0, 0
  %t3126 = load i32, ptr %s0
  %t3127 = add i32 0, 0
  %t3128 = call i32 @dit_f1(i32 %t3126, i32 %t3127, i32 0, i32 0)
  store i32 %t3128, ptr %s6
  %t3129 = add i32 0, 0
  %t3130 = load i32, ptr %s0
  %t3131 = add i32 0, 2
  %t3132 = add i32 %t3130, 6
  %t3133 = call ptr @dit_ptr(i32 %t3132)
  store i32 %t3131, ptr %t3133, !tbaa !2
  %t3134 = add i32 0, 0
  %t3135 = load i32, ptr %s0
  %t3136 = load i32, ptr %s5
  %t3137 = call i32 @dit_f9(i32 %t3135, i32 %t3136, i32 0, i32 0)
  store i32 %t3137, ptr %s4
  %t3138 = add i32 0, 0
  %t3139 = load i32, ptr %s0
  %t3140 = load i32, ptr %s4
  %t3141 = call i32 @dit_f7(i32 %t3139, i32 %t3140, i32 0, i32 0)
  store i32 %t3141, ptr %s4
  %t3142 = add i32 0, 0
  %t3143 = load i32, ptr %s0
  %t3144 = add i32 0, 0
  %t3145 = call i32 @dit_f3(i32 %t3143, i32 %t3144, i32 0, i32 0)
  store i32 %t3145, ptr %s5
  %t3146 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t3147 = add i32 0, 0
  %t3148 = load i32, ptr %s0
  %t3149 = load i32, ptr %s5
  %t3150 = call i32 @dit_f5(i32 %t3148, i32 %t3149, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t3151 = add i32 0, 0
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3152 = add i32 0, 0
  %t3153 = load i32, ptr %s0
  %t3154 = load i32, ptr %s4
  %t3155 = call i32 @dit_f5(i32 %t3153, i32 %t3154, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  %t3156 = add i32 0, 0
  %t3157 = load i32, ptr %s0
  %t3158 = load i32, ptr %s6
  %t3159 = call i32 @dit_f5(i32 %t3157, i32 %t3158, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t3160 = add i32 0, 0
  %t3161 = load i32, ptr %s0
  %t3162 = load i32, ptr %s5
  %t3163 = call i32 @dit_f7(i32 %t3161, i32 %t3162, i32 0, i32 0)
  br label %Lend_3121
Lelse_3121:
  %t3164 = load i32, ptr %s2
  %t3165 = add i32 0, 108
  %t3166 = icmp eq i32 %t3164, %t3165
  %t3167 = zext i1 %t3166 to i32
  %t3168 = icmp ne i32 %t3167, 0
  br i1 %t3168, label %Lthen_3168, label %Lelse_3168
Lthen_3168:
  %t3169 = load i32, ptr %s0
  %t3170 = add i32 0, 0
  %t3171 = call i32 @dit_f1(i32 %t3169, i32 %t3170, i32 0, i32 0)
  store i32 %t3171, ptr %s5
  %t3172 = add i32 0, 0
  %t3173 = load i32, ptr %s0
  %t3174 = add i32 0, 1
  %t3175 = add i32 %t3173, 6
  %t3176 = call ptr @dit_ptr(i32 %t3175)
  store i32 %t3174, ptr %t3176, !tbaa !2
  %t3177 = add i32 0, 0
  %t3178 = load i32, ptr %s0
  %t3179 = load i32, ptr %s5
  %t3180 = call i32 @dit_f9(i32 %t3178, i32 %t3179, i32 0, i32 0)
  store i32 %t3180, ptr %s4
  %t3181 = add i32 0, 0
  %t3182 = load i32, ptr %s0
  %t3183 = load i32, ptr %s4
  %t3184 = call i32 @dit_f7(i32 %t3182, i32 %t3183, i32 0, i32 0)
  br label %Lend_3168
Lelse_3168:
  %t3185 = load i32, ptr %s2
  %t3186 = add i32 0, 100
  %t3187 = icmp eq i32 %t3185, %t3186
  %t3188 = zext i1 %t3187 to i32
  %t3189 = icmp ne i32 %t3188, 0
  br i1 %t3189, label %Lthen_3189, label %Lelse_3189
Lthen_3189:
  %t3190 = load i32, ptr %s0
  %t3191 = add i32 0, 0
  %t3192 = call i32 @dit_f1(i32 %t3190, i32 %t3191, i32 0, i32 0)
  store i32 %t3192, ptr %s5
  %t3193 = add i32 0, 0
  %t3194 = load i32, ptr %s0
  %t3195 = add i32 0, 1
  %t3196 = add i32 %t3194, 6
  %t3197 = call ptr @dit_ptr(i32 %t3196)
  store i32 %t3195, ptr %t3197, !tbaa !2
  %t3198 = add i32 0, 0
  %t3199 = load i32, ptr %s0
  %t3200 = load i32, ptr %s5
  %t3201 = call i32 @dit_f9(i32 %t3199, i32 %t3200, i32 0, i32 0)
  store i32 %t3201, ptr %s4
  %t3202 = add i32 0, 0
  %t3203 = load i32, ptr %s0
  %t3204 = load i32, ptr %s4
  %t3205 = call i32 @dit_f7(i32 %t3203, i32 %t3204, i32 0, i32 0)
  br label %Lend_3189
Lelse_3189:
  %t3206 = load i32, ptr %s2
  %t3207 = add i32 0, 107
  %t3208 = icmp eq i32 %t3206, %t3207
  %t3209 = zext i1 %t3208 to i32
  %t3210 = icmp ne i32 %t3209, 0
  br i1 %t3210, label %Lthen_3210, label %Lelse_3210
Lthen_3210:
  %t3211 = load i32, ptr %s0
  %t3212 = add i32 0, 0
  %t3213 = call i32 @dit_f3(i32 %t3211, i32 %t3212, i32 0, i32 0)
  store i32 %t3213, ptr %s4
  %t3214 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t3215 = add i32 0, 0
  %t3216 = load i32, ptr %s0
  %t3217 = load i32, ptr %s4
  %t3218 = call i32 @dit_f5(i32 %t3216, i32 %t3217, i32 0, i32 0)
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
  %t3219 = add i32 0, 0
  %t3220 = load i32, ptr %s0
  %t3221 = add i32 0, 0
  %t3222 = call i32 @dit_f1(i32 %t3220, i32 %t3221, i32 0, i32 0)
  store i32 %t3222, ptr %s3
  %t3223 = add i32 0, 0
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
  %t3224 = add i32 0, 0
  %t3225 = load i32, ptr %s0
  %t3226 = load i32, ptr %s4
  %t3227 = call i32 @dit_f5(i32 %t3225, i32 %t3226, i32 0, i32 0)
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
  %t3228 = add i32 0, 0
  %t3229 = load i32, ptr %s3
  br label %Lend_3210
Lelse_3210:
  %t3230 = load i32, ptr %s2
  %t3231 = add i32 0, 75
  %t3232 = icmp eq i32 %t3230, %t3231
  %t3233 = zext i1 %t3232 to i32
  %t3234 = icmp ne i32 %t3233, 0
  br i1 %t3234, label %Lthen_3234, label %Lelse_3234
Lthen_3234:
  %t3235 = load i32, ptr %s0
  %t3236 = add i32 0, 0
  %t3237 = call i32 @dit_f1(i32 %t3235, i32 %t3236, i32 0, i32 0)
  store i32 %t3237, ptr %s4
  %t3238 = add i32 0, 0
  %t3239 = load i32, ptr %s0
  %t3240 = add i32 0, 0
  %t3241 = call i32 @dit_f1(i32 %t3239, i32 %t3240, i32 0, i32 0)
  store i32 %t3241, ptr %s5
  %t3242 = add i32 0, 0
  %t3243 = load i32, ptr %s0
  %t3244 = add i32 0, 0
  %t3245 = call i32 @dit_f1(i32 %t3243, i32 %t3244, i32 0, i32 0)
  store i32 %t3245, ptr %s6
  %t3246 = add i32 0, 0
  %t3247 = load i32, ptr %s0
  %t3248 = add i32 0, 0
  %t3249 = call i32 @dit_f3(i32 %t3247, i32 %t3248, i32 0, i32 0)
  store i32 %t3249, ptr %s3
  %t3250 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t3251 = add i32 0, 0
  %t3252 = load i32, ptr %s0
  %t3253 = load i32, ptr %s3
  %t3254 = call i32 @dit_f5(i32 %t3252, i32 %t3253, i32 0, i32 0)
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
  %t3255 = add i32 0, 0
  %t3256 = load i32, ptr %s0
  %t3257 = load i32, ptr %s4
  %t3258 = call i32 @dit_f5(i32 %t3256, i32 %t3257, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3259 = add i32 0, 0
  %t3260 = load i32, ptr %s0
  %t3261 = load i32, ptr %s5
  %t3262 = call i32 @dit_f5(i32 %t3260, i32 %t3261, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3263 = add i32 0, 0
  %t3264 = load i32, ptr %s0
  %t3265 = load i32, ptr %s6
  %t3266 = call i32 @dit_f5(i32 %t3264, i32 %t3265, i32 0, i32 0)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t3267 = add i32 0, 0
  %t3268 = load i32, ptr %s3
  br label %Lend_3234
Lelse_3234:
  %t3269 = load i32, ptr %s2
  %t3270 = add i32 0, 74
  %t3271 = icmp eq i32 %t3269, %t3270
  %t3272 = zext i1 %t3271 to i32
  %t3273 = icmp ne i32 %t3272, 0
  br i1 %t3273, label %Lthen_3273, label %Lelse_3273
Lthen_3273:
  %t3274 = load i32, ptr %s0
  %t3275 = add i32 0, 0
  %t3276 = call i32 @dit_f1(i32 %t3274, i32 %t3275, i32 0, i32 0)
  store i32 %t3276, ptr %s4
  %t3277 = add i32 0, 0
  %t3278 = load i32, ptr %s0
  %t3279 = add i32 0, 0
  %t3280 = call i32 @dit_f1(i32 %t3278, i32 %t3279, i32 0, i32 0)
  store i32 %t3280, ptr %s5
  %t3281 = add i32 0, 0
  %t3282 = load i32, ptr %s0
  %t3283 = add i32 0, 0
  %t3284 = call i32 @dit_f1(i32 %t3282, i32 %t3283, i32 0, i32 0)
  store i32 %t3284, ptr %s6
  %t3285 = add i32 0, 0
  %t3286 = load i32, ptr %s0
  %t3287 = add i32 0, 0
  %t3288 = call i32 @dit_f1(i32 %t3286, i32 %t3287, i32 0, i32 0)
  store i32 %t3288, ptr %s7
  %t3289 = add i32 0, 0
  %t3290 = load i32, ptr %s0
  %t3291 = add i32 0, 0
  %t3292 = call i32 @dit_f3(i32 %t3290, i32 %t3291, i32 0, i32 0)
  store i32 %t3292, ptr %s3
  %t3293 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t3294 = add i32 0, 0
  %t3295 = load i32, ptr %s0
  %t3296 = load i32, ptr %s3
  %t3297 = call i32 @dit_f5(i32 %t3295, i32 %t3296, i32 0, i32 0)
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
  %t3298 = add i32 0, 0
  %t3299 = load i32, ptr %s0
  %t3300 = load i32, ptr %s4
  %t3301 = call i32 @dit_f5(i32 %t3299, i32 %t3300, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3302 = add i32 0, 0
  %t3303 = load i32, ptr %s0
  %t3304 = load i32, ptr %s5
  %t3305 = call i32 @dit_f5(i32 %t3303, i32 %t3304, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3306 = add i32 0, 0
  %t3307 = load i32, ptr %s0
  %t3308 = load i32, ptr %s6
  %t3309 = call i32 @dit_f5(i32 %t3307, i32 %t3308, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3310 = add i32 0, 0
  %t3311 = load i32, ptr %s0
  %t3312 = load i32, ptr %s7
  %t3313 = call i32 @dit_f5(i32 %t3311, i32 %t3312, i32 0, i32 0)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t3314 = add i32 0, 0
  %t3315 = load i32, ptr %s3
  br label %Lend_3273
Lelse_3273:
  %t3316 = load i32, ptr %s2
  %t3317 = add i32 0, 85
  %t3318 = icmp eq i32 %t3316, %t3317
  %t3319 = zext i1 %t3318 to i32
  %t3320 = icmp ne i32 %t3319, 0
  br i1 %t3320, label %Lthen_3320, label %Lelse_3320
Lthen_3320:
  %t3321 = load i32, ptr %s0
  %t3322 = add i32 0, 0
  %t3323 = call i32 @dit_f1(i32 %t3321, i32 %t3322, i32 0, i32 0)
  store i32 %t3323, ptr %s4
  %t3324 = add i32 0, 0
  %t3325 = load i32, ptr %s0
  %t3326 = add i32 0, 0
  %t3327 = call i32 @dit_f1(i32 %t3325, i32 %t3326, i32 0, i32 0)
  store i32 %t3327, ptr %s5
  %t3328 = add i32 0, 0
  %t3329 = load i32, ptr %s0
  %t3330 = add i32 0, 0
  %t3331 = call i32 @dit_f1(i32 %t3329, i32 %t3330, i32 0, i32 0)
  store i32 %t3331, ptr %s6
  %t3332 = add i32 0, 0
  %t3333 = load i32, ptr %s0
  %t3334 = add i32 0, 0
  %t3335 = call i32 @dit_f1(i32 %t3333, i32 %t3334, i32 0, i32 0)
  store i32 %t3335, ptr %s7
  %t3336 = add i32 0, 0
  %t3337 = load i32, ptr %s0
  %t3338 = add i32 0, 0
  %t3339 = call i32 @dit_f3(i32 %t3337, i32 %t3338, i32 0, i32 0)
  store i32 %t3339, ptr %s3
  %t3340 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t3341 = add i32 0, 0
  %t3342 = load i32, ptr %s0
  %t3343 = load i32, ptr %s3
  %t3344 = call i32 @dit_f5(i32 %t3342, i32 %t3343, i32 0, i32 0)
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
  %t3345 = add i32 0, 0
  %t3346 = load i32, ptr %s0
  %t3347 = load i32, ptr %s4
  %t3348 = call i32 @dit_f5(i32 %t3346, i32 %t3347, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3349 = add i32 0, 0
  %t3350 = load i32, ptr %s0
  %t3351 = load i32, ptr %s5
  %t3352 = call i32 @dit_f5(i32 %t3350, i32 %t3351, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3353 = add i32 0, 0
  %t3354 = load i32, ptr %s0
  %t3355 = load i32, ptr %s6
  %t3356 = call i32 @dit_f5(i32 %t3354, i32 %t3355, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3357 = add i32 0, 0
  %t3358 = load i32, ptr %s0
  %t3359 = load i32, ptr %s7
  %t3360 = call i32 @dit_f5(i32 %t3358, i32 %t3359, i32 0, i32 0)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t3361 = add i32 0, 0
  %t3362 = load i32, ptr %s3
  br label %Lend_3320
Lelse_3320:
  %t3363 = load i32, ptr %s2
  %t3364 = add i32 0, 99
  %t3365 = icmp eq i32 %t3363, %t3364
  %t3366 = zext i1 %t3365 to i32
  %t3367 = icmp ne i32 %t3366, 0
  br i1 %t3367, label %Lthen_3367, label %Lelse_3367
Lthen_3367:
  %t3368 = add i32 0, 0
  store i32 %t3368, ptr %s4
  %t3369 = add i32 0, 0
  br label %Lwc_3370
Lwc_3370:
  %t3371 = load i32, ptr %s0
  %t3372 = add i32 %t3371, 1
  %t3373 = call ptr @dit_ptr(i32 %t3372)
  %t3374 = load i32, ptr %t3373, !tbaa !2
  %t3375 = load i32, ptr %s0
  %t3376 = add i32 %t3375, 2
  %t3377 = call ptr @dit_ptr(i32 %t3376)
  %t3378 = load i32, ptr %t3377, !tbaa !2
  %t3379 = icmp slt i32 %t3374, %t3378
  %t3380 = zext i1 %t3379 to i32
  %t3381 = icmp ne i32 %t3380, 0
  br i1 %t3381, label %Lthen_3381, label %Lelse_3381
Lthen_3381:
  %t3382 = load i32, ptr %s0
  %t3383 = call ptr @dit_ptr(i32 %t3382)
  %t3384 = load i32, ptr %t3383, !tbaa !2
  %t3385 = load i32, ptr %s0
  %t3386 = add i32 %t3385, 1
  %t3387 = call ptr @dit_ptr(i32 %t3386)
  %t3388 = load i32, ptr %t3387, !tbaa !2
  %t3389 = add i32 %t3384, 2
  %t3390 = call ptr @dit_ptr(i32 %t3389)
  %t3391 = load i32, ptr %t3390, !tbaa !2
  %t3392 = add i32 %t3391, %t3388
  %t3393 = call ptr @dit_ptr(i32 %t3392)
  %t3394 = load i32, ptr %t3393, !tbaa !2
  %t3395 = add i32 0, 47
  %t3396 = icmp sgt i32 %t3394, %t3395
  %t3397 = zext i1 %t3396 to i32
  %t3398 = icmp ne i32 %t3397, 0
  br i1 %t3398, label %Lthen_3398, label %Lelse_3398
Lthen_3398:
  %t3399 = load i32, ptr %s0
  %t3400 = call ptr @dit_ptr(i32 %t3399)
  %t3401 = load i32, ptr %t3400, !tbaa !2
  %t3402 = load i32, ptr %s0
  %t3403 = add i32 %t3402, 1
  %t3404 = call ptr @dit_ptr(i32 %t3403)
  %t3405 = load i32, ptr %t3404, !tbaa !2
  %t3406 = add i32 %t3401, 2
  %t3407 = call ptr @dit_ptr(i32 %t3406)
  %t3408 = load i32, ptr %t3407, !tbaa !2
  %t3409 = add i32 %t3408, %t3405
  %t3410 = call ptr @dit_ptr(i32 %t3409)
  %t3411 = load i32, ptr %t3410, !tbaa !2
  %t3412 = add i32 0, 58
  %t3413 = icmp slt i32 %t3411, %t3412
  %t3414 = zext i1 %t3413 to i32
  br label %Lend_3398
Lelse_3398:
  %t3415 = add i32 0, 0
  %t3416 = add i32 0, 1
  %t3417 = icmp eq i32 %t3415, %t3416
  %t3418 = zext i1 %t3417 to i32
  br label %Lend_3398
Lend_3398:
  %t3419 = phi i32 [ %t3414, %Lthen_3398 ], [ %t3418, %Lelse_3398 ]
  br label %Lend_3381
Lelse_3381:
  %t3420 = add i32 0, 0
  %t3421 = add i32 0, 1
  %t3422 = icmp eq i32 %t3420, %t3421
  %t3423 = zext i1 %t3422 to i32
  br label %Lend_3381
Lend_3381:
  %t3424 = phi i32 [ %t3419, %Lend_3398 ], [ %t3423, %Lelse_3381 ]
  %t3425 = icmp ne i32 %t3424, 0
  br i1 %t3425, label %Lwb_3370, label %Lwe_3370
Lwb_3370:
  %t3426 = load i32, ptr %s4
  %t3427 = add i32 0, 10
  %t3428 = mul i32 %t3426, %t3427
  %t3429 = load i32, ptr %s0
  %t3430 = call ptr @dit_ptr(i32 %t3429)
  %t3431 = load i32, ptr %t3430, !tbaa !2
  %t3432 = load i32, ptr %s0
  %t3433 = add i32 %t3432, 1
  %t3434 = call ptr @dit_ptr(i32 %t3433)
  %t3435 = load i32, ptr %t3434, !tbaa !2
  %t3436 = add i32 %t3431, 2
  %t3437 = call ptr @dit_ptr(i32 %t3436)
  %t3438 = load i32, ptr %t3437, !tbaa !2
  %t3439 = add i32 %t3438, %t3435
  %t3440 = call ptr @dit_ptr(i32 %t3439)
  %t3441 = load i32, ptr %t3440, !tbaa !2
  %t3442 = add i32 0, 48
  %t3443 = sub i32 %t3441, %t3442
  %t3444 = add i32 %t3428, %t3443
  store i32 %t3444, ptr %s4
  %t3445 = add i32 0, 0
  %t3446 = load i32, ptr %s0
  %t3447 = load i32, ptr %s0
  %t3448 = add i32 %t3447, 1
  %t3449 = call ptr @dit_ptr(i32 %t3448)
  %t3450 = load i32, ptr %t3449, !tbaa !2
  %t3451 = add i32 0, 1
  %t3452 = add i32 %t3450, %t3451
  %t3453 = add i32 %t3446, 1
  %t3454 = call ptr @dit_ptr(i32 %t3453)
  store i32 %t3452, ptr %t3454, !tbaa !2
  %t3455 = add i32 0, 0
  br label %Lwc_3370
Lwe_3370:
  %t3456 = add i32 0, 0
  %t3457 = load i32, ptr %s4
  %t3458 = add i32 0, 256
  %t3459 = icmp slt i32 %t3457, %t3458
  %t3460 = zext i1 %t3459 to i32
  %t3461 = icmp ne i32 %t3460, 0
  br i1 %t3461, label %Lthen_3461, label %Lelse_3461
Lthen_3461:
  %t3462 = load i32, ptr %s4
  %t3463 = call ptr @dit_ptr(i32 %t3462)
  %t3464 = load i32, ptr %t3463, !tbaa !2
  br label %Lend_3461
Lelse_3461:
  %t3465 = add i32 0, 2
  br label %Lend_3461
Lend_3461:
  %t3466 = phi i32 [ %t3464, %Lthen_3461 ], [ %t3465, %Lelse_3461 ]
  store i32 %t3466, ptr %s2
  %t3467 = add i32 0, 0
  %t3468 = load i32, ptr %s2
  %t3469 = add i32 0, 0
  %t3470 = icmp sgt i32 %t3468, %t3469
  %t3471 = zext i1 %t3470 to i32
  %t3472 = icmp ne i32 %t3471, 0
  br i1 %t3472, label %Lthen_3472, label %Lelse_3472
Lthen_3472:
  %t3473 = load i32, ptr %s0
  %t3474 = add i32 0, 0
  %t3475 = call i32 @dit_f1(i32 %t3473, i32 %t3474, i32 0, i32 0)
  br label %Lend_3472
Lelse_3472:
  %t3476 = add i32 0, -1
  br label %Lend_3472
Lend_3472:
  %t3477 = phi i32 [ %t3475, %Lthen_3472 ], [ %t3476, %Lelse_3472 ]
  store i32 %t3477, ptr %s1
  %t3478 = add i32 0, 0
  %t3479 = load i32, ptr %s2
  %t3480 = add i32 0, 1
  %t3481 = icmp sgt i32 %t3479, %t3480
  %t3482 = zext i1 %t3481 to i32
  %t3483 = icmp ne i32 %t3482, 0
  br i1 %t3483, label %Lthen_3483, label %Lelse_3483
Lthen_3483:
  %t3484 = load i32, ptr %s0
  %t3485 = add i32 0, 0
  %t3486 = call i32 @dit_f1(i32 %t3484, i32 %t3485, i32 0, i32 0)
  br label %Lend_3483
Lelse_3483:
  %t3487 = add i32 0, -1
  br label %Lend_3483
Lend_3483:
  %t3488 = phi i32 [ %t3486, %Lthen_3483 ], [ %t3487, %Lelse_3483 ]
  store i32 %t3488, ptr %s5
  %t3489 = add i32 0, 0
  %t3490 = load i32, ptr %s2
  %t3491 = add i32 0, 2
  %t3492 = icmp sgt i32 %t3490, %t3491
  %t3493 = zext i1 %t3492 to i32
  %t3494 = icmp ne i32 %t3493, 0
  br i1 %t3494, label %Lthen_3494, label %Lelse_3494
Lthen_3494:
  %t3495 = load i32, ptr %s0
  %t3496 = add i32 0, 0
  %t3497 = call i32 @dit_f1(i32 %t3495, i32 %t3496, i32 0, i32 0)
  br label %Lend_3494
Lelse_3494:
  %t3498 = add i32 0, -1
  br label %Lend_3494
Lend_3494:
  %t3499 = phi i32 [ %t3497, %Lthen_3494 ], [ %t3498, %Lelse_3494 ]
  store i32 %t3499, ptr %s6
  %t3500 = add i32 0, 0
  %t3501 = load i32, ptr %s2
  %t3502 = add i32 0, 3
  %t3503 = icmp sgt i32 %t3501, %t3502
  %t3504 = zext i1 %t3503 to i32
  %t3505 = icmp ne i32 %t3504, 0
  br i1 %t3505, label %Lthen_3505, label %Lelse_3505
Lthen_3505:
  %t3506 = load i32, ptr %s0
  %t3507 = add i32 0, 0
  %t3508 = call i32 @dit_f1(i32 %t3506, i32 %t3507, i32 0, i32 0)
  br label %Lend_3505
Lelse_3505:
  %t3509 = add i32 0, -1
  br label %Lend_3505
Lend_3505:
  %t3510 = phi i32 [ %t3508, %Lthen_3505 ], [ %t3509, %Lelse_3505 ]
  store i32 %t3510, ptr %s7
  %t3511 = add i32 0, 0
  %t3512 = load i32, ptr %s0
  %t3513 = add i32 0, 0
  %t3514 = call i32 @dit_f3(i32 %t3512, i32 %t3513, i32 0, i32 0)
  store i32 %t3514, ptr %s3
  %t3515 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t3516 = add i32 0, 0
  %t3517 = load i32, ptr %s0
  %t3518 = load i32, ptr %s3
  %t3519 = call i32 @dit_f5(i32 %t3517, i32 %t3518, i32 0, i32 0)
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
  %t3520 = add i32 0, 0
  %t3521 = load i32, ptr %s0
  %t3522 = load i32, ptr %s4
  %t3523 = call i32 @dit_f2(i32 %t3521, i32 %t3522, i32 0, i32 0)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3524 = add i32 0, 0
  %t3525 = load i32, ptr %s1
  %t3526 = add i32 0, 0
  %t3527 = icmp slt i32 %t3525, %t3526
  %t3528 = zext i1 %t3527 to i32
  %t3529 = icmp ne i32 %t3528, 0
  br i1 %t3529, label %Lthen_3529, label %Lelse_3529
Lthen_3529:
  call i32 @putchar(i32 48)
  %t3530 = add i32 0, 0
  br label %Lend_3529
Lelse_3529:
  %t3531 = load i32, ptr %s0
  %t3532 = load i32, ptr %s1
  %t3533 = call i32 @dit_f5(i32 %t3531, i32 %t3532, i32 0, i32 0)
  br label %Lend_3529
Lend_3529:
  %t3534 = phi i32 [ %t3530, %Lthen_3529 ], [ %t3533, %Lelse_3529 ]
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3535 = add i32 0, 0
  %t3536 = load i32, ptr %s5
  %t3537 = add i32 0, 0
  %t3538 = icmp slt i32 %t3536, %t3537
  %t3539 = zext i1 %t3538 to i32
  %t3540 = icmp ne i32 %t3539, 0
  br i1 %t3540, label %Lthen_3540, label %Lelse_3540
Lthen_3540:
  call i32 @putchar(i32 48)
  %t3541 = add i32 0, 0
  br label %Lend_3540
Lelse_3540:
  %t3542 = load i32, ptr %s0
  %t3543 = load i32, ptr %s5
  %t3544 = call i32 @dit_f5(i32 %t3542, i32 %t3543, i32 0, i32 0)
  br label %Lend_3540
Lend_3540:
  %t3545 = phi i32 [ %t3541, %Lthen_3540 ], [ %t3544, %Lelse_3540 ]
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3546 = add i32 0, 0
  %t3547 = load i32, ptr %s6
  %t3548 = add i32 0, 0
  %t3549 = icmp slt i32 %t3547, %t3548
  %t3550 = zext i1 %t3549 to i32
  %t3551 = icmp ne i32 %t3550, 0
  br i1 %t3551, label %Lthen_3551, label %Lelse_3551
Lthen_3551:
  call i32 @putchar(i32 48)
  %t3552 = add i32 0, 0
  br label %Lend_3551
Lelse_3551:
  %t3553 = load i32, ptr %s0
  %t3554 = load i32, ptr %s6
  %t3555 = call i32 @dit_f5(i32 %t3553, i32 %t3554, i32 0, i32 0)
  br label %Lend_3551
Lend_3551:
  %t3556 = phi i32 [ %t3552, %Lthen_3551 ], [ %t3555, %Lelse_3551 ]
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3557 = add i32 0, 0
  %t3558 = load i32, ptr %s7
  %t3559 = add i32 0, 0
  %t3560 = icmp slt i32 %t3558, %t3559
  %t3561 = zext i1 %t3560 to i32
  %t3562 = icmp ne i32 %t3561, 0
  br i1 %t3562, label %Lthen_3562, label %Lelse_3562
Lthen_3562:
  call i32 @putchar(i32 48)
  %t3563 = add i32 0, 0
  br label %Lend_3562
Lelse_3562:
  %t3564 = load i32, ptr %s0
  %t3565 = load i32, ptr %s7
  %t3566 = call i32 @dit_f5(i32 %t3564, i32 %t3565, i32 0, i32 0)
  br label %Lend_3562
Lend_3562:
  %t3567 = phi i32 [ %t3563, %Lthen_3562 ], [ %t3566, %Lelse_3562 ]
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t3568 = add i32 0, 0
  %t3569 = load i32, ptr %s3
  br label %Lend_3367
Lelse_3367:
  %t3570 = add i32 0, 0
  store i32 %t3570, ptr %s4
  %t3571 = add i32 0, 0
  %t3572 = load i32, ptr %s0
  %t3573 = add i32 %t3572, 1
  %t3574 = call ptr @dit_ptr(i32 %t3573)
  %t3575 = load i32, ptr %t3574, !tbaa !2
  %t3576 = load i32, ptr %s0
  %t3577 = add i32 %t3576, 2
  %t3578 = call ptr @dit_ptr(i32 %t3577)
  %t3579 = load i32, ptr %t3578, !tbaa !2
  %t3580 = icmp slt i32 %t3575, %t3579
  %t3581 = zext i1 %t3580 to i32
  %t3582 = icmp ne i32 %t3581, 0
  br i1 %t3582, label %Lthen_3582, label %Lelse_3582
Lthen_3582:
  %t3583 = load i32, ptr %s0
  %t3584 = call ptr @dit_ptr(i32 %t3583)
  %t3585 = load i32, ptr %t3584, !tbaa !2
  %t3586 = load i32, ptr %s0
  %t3587 = add i32 %t3586, 1
  %t3588 = call ptr @dit_ptr(i32 %t3587)
  %t3589 = load i32, ptr %t3588, !tbaa !2
  %t3590 = add i32 %t3585, 2
  %t3591 = call ptr @dit_ptr(i32 %t3590)
  %t3592 = load i32, ptr %t3591, !tbaa !2
  %t3593 = add i32 %t3592, %t3589
  %t3594 = call ptr @dit_ptr(i32 %t3593)
  %t3595 = load i32, ptr %t3594, !tbaa !2
  %t3596 = add i32 0, 63
  %t3597 = icmp eq i32 %t3595, %t3596
  %t3598 = zext i1 %t3597 to i32
  %t3599 = icmp ne i32 %t3598, 0
  br i1 %t3599, label %Lthen_3599, label %Lelse_3599
Lthen_3599:
  %t3600 = add i32 0, 1
  store i32 %t3600, ptr %s4
  %t3601 = add i32 0, 0
  %t3602 = load i32, ptr %s0
  %t3603 = load i32, ptr %s0
  %t3604 = add i32 %t3603, 1
  %t3605 = call ptr @dit_ptr(i32 %t3604)
  %t3606 = load i32, ptr %t3605, !tbaa !2
  %t3607 = add i32 0, 1
  %t3608 = add i32 %t3606, %t3607
  %t3609 = add i32 %t3602, 1
  %t3610 = call ptr @dit_ptr(i32 %t3609)
  store i32 %t3608, ptr %t3610, !tbaa !2
  %t3611 = add i32 0, 0
  br label %Lend_3599
Lelse_3599:
  %t3612 = add i32 0, 0
  store i32 %t3612, ptr %s4
  %t3613 = add i32 0, 0
  br label %Lend_3599
Lend_3599:
  %t3614 = phi i32 [ %t3611, %Lthen_3599 ], [ %t3613, %Lelse_3599 ]
  br label %Lend_3582
Lelse_3582:
  %t3615 = add i32 0, 0
  store i32 %t3615, ptr %s4
  %t3616 = add i32 0, 0
  br label %Lend_3582
Lend_3582:
  %t3617 = phi i32 [ %t3614, %Lend_3599 ], [ %t3616, %Lelse_3582 ]
  %t3618 = load i32, ptr %s0
  %t3619 = add i32 0, 0
  %t3620 = call i32 @dit_f1(i32 %t3618, i32 %t3619, i32 0, i32 0)
  store i32 %t3620, ptr %s5
  %t3621 = add i32 0, 0
  %t3622 = load i32, ptr %s0
  %t3623 = add i32 0, 0
  %t3624 = call i32 @dit_f1(i32 %t3622, i32 %t3623, i32 0, i32 0)
  store i32 %t3624, ptr %s6
  %t3625 = add i32 0, 0
  %t3626 = load i32, ptr %s0
  %t3627 = add i32 0, 0
  %t3628 = call i32 @dit_f3(i32 %t3626, i32 %t3627, i32 0, i32 0)
  store i32 %t3628, ptr %s3
  %t3629 = add i32 0, 0
  %t3630 = load i32, ptr %s4
  %t3631 = add i32 0, 1
  %t3632 = icmp eq i32 %t3630, %t3631
  %t3633 = zext i1 %t3632 to i32
  %t3634 = icmp ne i32 %t3633, 0
  br i1 %t3634, label %Lthen_3634, label %Lelse_3634
Lthen_3634:
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t3635 = add i32 0, 0
  %t3636 = load i32, ptr %s0
  %t3637 = load i32, ptr %s3
  %t3638 = call i32 @dit_f5(i32 %t3636, i32 %t3637, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t3639 = add i32 0, 0
  %t3640 = load i32, ptr %s2
  %t3641 = add i32 0, 43
  %t3642 = icmp eq i32 %t3640, %t3641
  %t3643 = zext i1 %t3642 to i32
  %t3644 = icmp ne i32 %t3643, 0
  br i1 %t3644, label %Lthen_3644, label %Lelse_3644
Lthen_3644:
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
  %t3645 = add i32 0, 0
  br label %Lend_3644
Lelse_3644:
  %t3646 = load i32, ptr %s2
  %t3647 = add i32 0, 45
  %t3648 = icmp eq i32 %t3646, %t3647
  %t3649 = zext i1 %t3648 to i32
  %t3650 = icmp ne i32 %t3649, 0
  br i1 %t3650, label %Lthen_3650, label %Lelse_3650
Lthen_3650:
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
  %t3651 = add i32 0, 0
  br label %Lend_3650
Lelse_3650:
  %t3652 = load i32, ptr %s2
  %t3653 = add i32 0, 42
  %t3654 = icmp eq i32 %t3652, %t3653
  %t3655 = zext i1 %t3654 to i32
  %t3656 = icmp ne i32 %t3655, 0
  br i1 %t3656, label %Lthen_3656, label %Lelse_3656
Lthen_3656:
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
  %t3657 = add i32 0, 0
  br label %Lend_3656
Lelse_3656:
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
  %t3658 = add i32 0, 0
  br label %Lend_3656
Lend_3656:
  %t3659 = phi i32 [ %t3657, %Lthen_3656 ], [ %t3658, %Lelse_3656 ]
  br label %Lend_3650
Lend_3650:
  %t3660 = phi i32 [ %t3651, %Lthen_3650 ], [ %t3659, %Lend_3656 ]
  br label %Lend_3644
Lend_3644:
  %t3661 = phi i32 [ %t3645, %Lthen_3644 ], [ %t3660, %Lend_3650 ]
  %t3662 = load i32, ptr %s0
  %t3663 = load i32, ptr %s5
  %t3664 = call i32 @dit_f5(i32 %t3662, i32 %t3663, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3665 = add i32 0, 0
  %t3666 = load i32, ptr %s0
  %t3667 = load i32, ptr %s6
  %t3668 = call i32 @dit_f5(i32 %t3666, i32 %t3667, i32 0, i32 0)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t3669 = add i32 0, 0
  %t3670 = load i32, ptr %s3
  br label %Lend_3634
Lelse_3634:
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t3671 = add i32 0, 0
  %t3672 = load i32, ptr %s0
  %t3673 = load i32, ptr %s3
  %t3674 = call i32 @dit_f5(i32 %t3672, i32 %t3673, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t3675 = add i32 0, 0
  %t3676 = load i32, ptr %s2
  %t3677 = add i32 0, 43
  %t3678 = icmp eq i32 %t3676, %t3677
  %t3679 = zext i1 %t3678 to i32
  %t3680 = icmp ne i32 %t3679, 0
  br i1 %t3680, label %Lthen_3680, label %Lelse_3680
Lthen_3680:
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3681 = add i32 0, 0
  br label %Lend_3680
Lelse_3680:
  %t3682 = load i32, ptr %s2
  %t3683 = add i32 0, 45
  %t3684 = icmp eq i32 %t3682, %t3683
  %t3685 = zext i1 %t3684 to i32
  %t3686 = icmp ne i32 %t3685, 0
  br i1 %t3686, label %Lthen_3686, label %Lelse_3686
Lthen_3686:
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3687 = add i32 0, 0
  br label %Lend_3686
Lelse_3686:
  %t3688 = load i32, ptr %s2
  %t3689 = add i32 0, 42
  %t3690 = icmp eq i32 %t3688, %t3689
  %t3691 = zext i1 %t3690 to i32
  %t3692 = icmp ne i32 %t3691, 0
  br i1 %t3692, label %Lthen_3692, label %Lelse_3692
Lthen_3692:
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3693 = add i32 0, 0
  br label %Lend_3692
Lelse_3692:
  %t3694 = load i32, ptr %s2
  %t3695 = add i32 0, 47
  %t3696 = icmp eq i32 %t3694, %t3695
  %t3697 = zext i1 %t3696 to i32
  %t3698 = icmp ne i32 %t3697, 0
  br i1 %t3698, label %Lthen_3698, label %Lelse_3698
Lthen_3698:
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3699 = add i32 0, 0
  br label %Lend_3698
Lelse_3698:
  %t3700 = load i32, ptr %s2
  %t3701 = add i32 0, 61
  %t3702 = icmp eq i32 %t3700, %t3701
  %t3703 = zext i1 %t3702 to i32
  %t3704 = icmp ne i32 %t3703, 0
  br i1 %t3704, label %Lthen_3704, label %Lelse_3704
Lthen_3704:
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
  %t3705 = add i32 0, 0
  br label %Lend_3704
Lelse_3704:
  %t3706 = load i32, ptr %s2
  %t3707 = add i32 0, 33
  %t3708 = icmp eq i32 %t3706, %t3707
  %t3709 = zext i1 %t3708 to i32
  %t3710 = icmp ne i32 %t3709, 0
  br i1 %t3710, label %Lthen_3710, label %Lelse_3710
Lthen_3710:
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
  %t3711 = add i32 0, 0
  br label %Lend_3710
Lelse_3710:
  %t3712 = load i32, ptr %s2
  %t3713 = add i32 0, 60
  %t3714 = icmp eq i32 %t3712, %t3713
  %t3715 = zext i1 %t3714 to i32
  %t3716 = icmp ne i32 %t3715, 0
  br i1 %t3716, label %Lthen_3716, label %Lelse_3716
Lthen_3716:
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
  %t3717 = add i32 0, 0
  br label %Lend_3716
Lelse_3716:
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
  %t3718 = add i32 0, 0
  br label %Lend_3716
Lend_3716:
  %t3719 = phi i32 [ %t3717, %Lthen_3716 ], [ %t3718, %Lelse_3716 ]
  br label %Lend_3710
Lend_3710:
  %t3720 = phi i32 [ %t3711, %Lthen_3710 ], [ %t3719, %Lend_3716 ]
  br label %Lend_3704
Lend_3704:
  %t3721 = phi i32 [ %t3705, %Lthen_3704 ], [ %t3720, %Lend_3710 ]
  br label %Lend_3698
Lend_3698:
  %t3722 = phi i32 [ %t3699, %Lthen_3698 ], [ %t3721, %Lend_3704 ]
  br label %Lend_3692
Lend_3692:
  %t3723 = phi i32 [ %t3693, %Lthen_3692 ], [ %t3722, %Lend_3698 ]
  br label %Lend_3686
Lend_3686:
  %t3724 = phi i32 [ %t3687, %Lthen_3686 ], [ %t3723, %Lend_3692 ]
  br label %Lend_3680
Lend_3680:
  %t3725 = phi i32 [ %t3681, %Lthen_3680 ], [ %t3724, %Lend_3686 ]
  %t3726 = load i32, ptr %s0
  %t3727 = load i32, ptr %s5
  %t3728 = call i32 @dit_f5(i32 %t3726, i32 %t3727, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  %t3729 = add i32 0, 0
  %t3730 = load i32, ptr %s0
  %t3731 = load i32, ptr %s6
  %t3732 = call i32 @dit_f5(i32 %t3730, i32 %t3731, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t3733 = add i32 0, 0
  %t3734 = load i32, ptr %s2
  %t3735 = add i32 0, 61
  %t3736 = icmp eq i32 %t3734, %t3735
  %t3737 = zext i1 %t3736 to i32
  %t3738 = icmp ne i32 %t3737, 0
  br i1 %t3738, label %Lthen_3738, label %Lelse_3738
Lthen_3738:
  %t3739 = add i32 0, 1
  %t3740 = add i32 0, 1
  %t3741 = icmp eq i32 %t3739, %t3740
  %t3742 = zext i1 %t3741 to i32
  br label %Lend_3738
Lelse_3738:
  %t3743 = load i32, ptr %s2
  %t3744 = add i32 0, 33
  %t3745 = icmp eq i32 %t3743, %t3744
  %t3746 = zext i1 %t3745 to i32
  %t3747 = icmp ne i32 %t3746, 0
  br i1 %t3747, label %Lthen_3747, label %Lelse_3747
Lthen_3747:
  %t3748 = add i32 0, 1
  %t3749 = add i32 0, 1
  %t3750 = icmp eq i32 %t3748, %t3749
  %t3751 = zext i1 %t3750 to i32
  br label %Lend_3747
Lelse_3747:
  %t3752 = load i32, ptr %s2
  %t3753 = add i32 0, 60
  %t3754 = icmp eq i32 %t3752, %t3753
  %t3755 = zext i1 %t3754 to i32
  %t3756 = icmp ne i32 %t3755, 0
  br i1 %t3756, label %Lthen_3756, label %Lelse_3756
Lthen_3756:
  %t3757 = add i32 0, 1
  %t3758 = add i32 0, 1
  %t3759 = icmp eq i32 %t3757, %t3758
  %t3760 = zext i1 %t3759 to i32
  br label %Lend_3756
Lelse_3756:
  %t3761 = load i32, ptr %s2
  %t3762 = add i32 0, 62
  %t3763 = icmp eq i32 %t3761, %t3762
  %t3764 = zext i1 %t3763 to i32
  br label %Lend_3756
Lend_3756:
  %t3765 = phi i32 [ %t3760, %Lthen_3756 ], [ %t3764, %Lelse_3756 ]
  br label %Lend_3747
Lend_3747:
  %t3766 = phi i32 [ %t3751, %Lthen_3747 ], [ %t3765, %Lend_3756 ]
  br label %Lend_3738
Lend_3738:
  %t3767 = phi i32 [ %t3742, %Lthen_3738 ], [ %t3766, %Lend_3747 ]
  %t3768 = icmp ne i32 %t3767, 0
  br i1 %t3768, label %Lthen_3768, label %Lelse_3768
Lthen_3768:
  %t3769 = load i32, ptr %s0
  %t3770 = add i32 0, 0
  %t3771 = call i32 @dit_f3(i32 %t3769, i32 %t3770, i32 0, i32 0)
  store i32 %t3771, ptr %s7
  %t3772 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t3773 = add i32 0, 0
  %t3774 = load i32, ptr %s0
  %t3775 = load i32, ptr %s7
  %t3776 = call i32 @dit_f5(i32 %t3774, i32 %t3775, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t3777 = add i32 0, 0
  call i32 @putchar(i32 122)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 120)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  %t3778 = add i32 0, 0
  %t3779 = load i32, ptr %s0
  %t3780 = load i32, ptr %s3
  %t3781 = call i32 @dit_f5(i32 %t3779, i32 %t3780, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 10)
  %t3782 = add i32 0, 0
  %t3783 = load i32, ptr %s7
  br label %Lend_3768
Lelse_3768:
  %t3784 = load i32, ptr %s3
  br label %Lend_3768
Lend_3768:
  %t3785 = phi i32 [ %t3783, %Lthen_3768 ], [ %t3784, %Lelse_3768 ]
  br label %Lend_3634
Lend_3634:
  %t3786 = phi i32 [ %t3670, %Lend_3644 ], [ %t3785, %Lend_3768 ]
  br label %Lend_3367
Lend_3367:
  %t3787 = phi i32 [ %t3569, %Lend_3562 ], [ %t3786, %Lend_3634 ]
  br label %Lend_3320
Lend_3320:
  %t3788 = phi i32 [ %t3362, %Lthen_3320 ], [ %t3787, %Lend_3367 ]
  br label %Lend_3273
Lend_3273:
  %t3789 = phi i32 [ %t3315, %Lthen_3273 ], [ %t3788, %Lend_3320 ]
  br label %Lend_3234
Lend_3234:
  %t3790 = phi i32 [ %t3268, %Lthen_3234 ], [ %t3789, %Lend_3273 ]
  br label %Lend_3210
Lend_3210:
  %t3791 = phi i32 [ %t3229, %Lthen_3210 ], [ %t3790, %Lend_3234 ]
  br label %Lend_3189
Lend_3189:
  %t3792 = phi i32 [ %t3205, %Lthen_3189 ], [ %t3791, %Lend_3210 ]
  br label %Lend_3168
Lend_3168:
  %t3793 = phi i32 [ %t3184, %Lthen_3168 ], [ %t3792, %Lend_3189 ]
  br label %Lend_3121
Lend_3121:
  %t3794 = phi i32 [ %t3163, %Lthen_3121 ], [ %t3793, %Lend_3168 ]
  br label %Lend_3088
Lend_3088:
  %t3795 = phi i32 [ %t3116, %Lthen_3088 ], [ %t3794, %Lend_3121 ]
  br label %Lend_2970
Lend_2970:
  %t3796 = phi i32 [ %t3083, %Lthen_2970 ], [ %t3795, %Lend_3088 ]
  br label %Lend_2902
Lend_2902:
  %t3797 = phi i32 [ %t2965, %Lthen_2902 ], [ %t3796, %Lend_2970 ]
  br label %Lend_2813
Lend_2813:
  %t3798 = phi i32 [ %t2897, %Lthen_2813 ], [ %t3797, %Lend_2902 ]
  br label %Lend_2721
Lend_2721:
  %t3799 = phi i32 [ %t2808, %Lthen_2721 ], [ %t3798, %Lend_2813 ]
  br label %Lend_2694
Lend_2694:
  %t3800 = phi i32 [ %t2716, %Lthen_2694 ], [ %t3799, %Lend_2721 ]
  br label %Lend_2647
Lend_2647:
  %t3801 = phi i32 [ %t2689, %Lthen_2647 ], [ %t3800, %Lend_2694 ]
  br label %Lend_2635
Lend_2635:
  %t3802 = phi i32 [ %t2642, %Lthen_2635 ], [ %t3801, %Lend_2647 ]
  br label %Lend_2623
Lend_2623:
  %t3803 = phi i32 [ %t2630, %Lthen_2623 ], [ %t3802, %Lend_2635 ]
  br label %Lend_2591
Lend_2591:
  %t3804 = phi i32 [ %t2618, %Lthen_2591 ], [ %t3803, %Lend_2623 ]
  br label %Lend_2568
Lend_2568:
  %t3805 = phi i32 [ %t2586, %Lthen_2568 ], [ %t3804, %Lend_2591 ]
  br label %Lend_2475
Lend_2475:
  %t3806 = phi i32 [ %t2563, %Lwe_2507 ], [ %t3805, %Lend_2568 ]
  br label %Lend_2121
Lend_2121:
  %t3807 = phi i32 [ %t2470, %Lwe_2385 ], [ %t3806, %Lend_2475 ]
  br label %Lend_1823
Lend_1823:
  %t3808 = phi i32 [ %t2116, %Lwe_1871 ], [ %t3807, %Lend_2121 ]
  br label %Lend_1703
Lend_1703:
  %t3809 = phi i32 [ %t1818, %Lend_1720 ], [ %t3808, %Lend_1823 ]
  br label %Lend_1434
Lend_1434:
  %t3810 = phi i32 [ %t1698, %Lwe_1607 ], [ %t3809, %Lend_1703 ]
  br label %Lend_1427
Lend_1427:
  %t3811 = phi i32 [ %t1429, %Lthen_1427 ], [ %t3810, %Lend_1434 ]
  br label %Lend_1322
Lend_1322:
  %t3812 = phi i32 [ %t1422, %Lwe_1382 ], [ %t3811, %Lend_1427 ]
  br label %Lend_1256
Lend_1256:
  %t3813 = phi i32 [ %t1317, %Lend_1277 ], [ %t3812, %Lend_1322 ]
  br label %Lend_1190
Lend_1190:
  %t3814 = phi i32 [ %t1251, %Lend_1211 ], [ %t3813, %Lend_1256 ]
  br label %Lend_1147
Lend_1147:
  %t3815 = phi i32 [ %t1185, %Lend_1168 ], [ %t3814, %Lend_1190 ]
  br label %Lend_1081
Lend_1081:
  %t3816 = phi i32 [ %t1142, %Lend_1102 ], [ %t3815, %Lend_1147 ]
  br label %Lend_1015
Lend_1015:
  %t3817 = phi i32 [ %t1076, %Lend_1036 ], [ %t3816, %Lend_1081 ]
  br label %Lend_965
Lend_965:
  %t3818 = phi i32 [ %t1010, %Lend_986 ], [ %t3817, %Lend_1015 ]
  br label %Lend_915
Lend_915:
  %t3819 = phi i32 [ %t960, %Lend_936 ], [ %t3818, %Lend_965 ]
  br label %Lend_865
Lend_865:
  %t3820 = phi i32 [ %t910, %Lend_886 ], [ %t3819, %Lend_915 ]
  br label %Lend_813
Lend_813:
  %t3821 = phi i32 [ %t860, %Lend_834 ], [ %t3820, %Lend_865 ]
  br label %Lend_770
Lend_770:
  %t3822 = phi i32 [ %t808, %Lend_791 ], [ %t3821, %Lend_813 ]
  br label %Lend_713
Lend_713:
  %t3823 = phi i32 [ %t765, %Lend_734 ], [ %t3822, %Lend_770 ]
  br label %Lend_665
Lend_665:
  %t3824 = phi i32 [ %t708, %Lend_682 ], [ %t3823, %Lend_713 ]
  br label %Lend_617
Lend_617:
  %t3825 = phi i32 [ %t660, %Lend_634 ], [ %t3824, %Lend_665 ]
  br label %Lend_578
Lend_578:
  %t3826 = phi i32 [ %t612, %Lend_595 ], [ %t3825, %Lend_617 ]
  br label %Lend_489
Lend_489:
  %t3827 = phi i32 [ %t573, %Lthen_489 ], [ %t3826, %Lend_578 ]
  br label %Lend_328
Lend_328:
  %t3828 = phi i32 [ %t484, %Lthen_328 ], [ %t3827, %Lend_489 ]
  br label %Lend_276
Lend_276:
  %t3829 = phi i32 [ %t323, %Lend_305 ], [ %t3828, %Lend_328 ]
  br label %Lend_264
Lend_264:
  %t3830 = phi i32 [ %t271, %Lthen_264 ], [ %t3829, %Lend_276 ]
  br label %Lend_231
Lend_231:
  %t3831 = phi i32 [ %t259, %Lend_249 ], [ %t3830, %Lend_264 ]
  br label %Lend_208
Lend_208:
  %t3832 = phi i32 [ %t226, %Lthen_208 ], [ %t3831, %Lend_231 ]
  br label %Lend_190
Lend_190:
  %t3833 = phi i32 [ %t203, %Lthen_190 ], [ %t3832, %Lend_208 ]
  br label %Lend_53
Lend_53:
  %t3834 = phi i32 [ %t175, %Lwe_93 ], [ %t3833, %Lend_190 ]
  ret i32 %t3834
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
