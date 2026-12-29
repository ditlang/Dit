@dit_mem = internal global ptr null
@dit_cap = internal global i32 0
@dit_hp = internal global i32 0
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
  %r64 = call i64 @send(i32 %fd, ptr %tmp, i64 %nlen64, i32 0)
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
  %r = call i64 @send(i32 %fd, ptr %p, i64 %n, i32 0)
  %ri = trunc i64 %r to i32
  ret i32 %ri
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
  call i32 @putchar(i32 48)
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
  call i32 @putchar(i32 48)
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
  %t449 = load i32, ptr %s2
  %t450 = add i32 %t449, 1
  %t451 = call ptr @dit_ptr(i32 %t450)
  %t452 = load i32, ptr %t451, !tbaa !2
  %t453 = add i32 0, 1
  %t454 = add i32 %t452, %t453
  %t455 = add i32 %t448, 1
  %t456 = call ptr @dit_ptr(i32 %t455)
  store i32 %t454, ptr %t456, !tbaa !2
  %t457 = add i32 0, 0
  br label %Lwc_414
Lwe_414:
  %t458 = add i32 0, 0
  br label %Lwc_459
Lwc_459:
  %t460 = load i32, ptr %s2
  %t461 = add i32 %t460, 1
  %t462 = call ptr @dit_ptr(i32 %t461)
  %t463 = load i32, ptr %t462, !tbaa !2
  %t464 = load i32, ptr %s2
  %t465 = add i32 %t464, 2
  %t466 = call ptr @dit_ptr(i32 %t465)
  %t467 = load i32, ptr %t466, !tbaa !2
  %t468 = icmp slt i32 %t463, %t467
  %t469 = zext i1 %t468 to i32
  %t470 = icmp ne i32 %t469, 0
  br i1 %t470, label %Lwb_459, label %Lwe_459
Lwb_459:
  %t471 = load i32, ptr %s2
  %t472 = load i32, ptr %s2
  %t473 = add i32 %t472, 1
  %t474 = call ptr @dit_ptr(i32 %t473)
  %t475 = load i32, ptr %t474, !tbaa !2
  %t476 = add i32 0, 1
  %t477 = add i32 %t475, %t476
  %t478 = add i32 %t471, 1
  %t479 = call ptr @dit_ptr(i32 %t478)
  store i32 %t477, ptr %t479, !tbaa !2
  %t480 = add i32 0, 0
  %t481 = add i32 0, 0
  store i32 %t481, ptr %s3
  %t482 = add i32 0, 0
  br label %Lwc_483
Lwc_483:
  %t484 = load i32, ptr %s2
  %t485 = add i32 %t484, 1
  %t486 = call ptr @dit_ptr(i32 %t485)
  %t487 = load i32, ptr %t486, !tbaa !2
  %t488 = load i32, ptr %s2
  %t489 = add i32 %t488, 2
  %t490 = call ptr @dit_ptr(i32 %t489)
  %t491 = load i32, ptr %t490, !tbaa !2
  %t492 = icmp slt i32 %t487, %t491
  %t493 = zext i1 %t492 to i32
  %t494 = icmp ne i32 %t493, 0
  br i1 %t494, label %Lthen_494, label %Lelse_494
Lthen_494:
  %t495 = load i32, ptr %s2
  %t496 = call ptr @dit_ptr(i32 %t495)
  %t497 = load i32, ptr %t496, !tbaa !2
  %t498 = load i32, ptr %s2
  %t499 = add i32 %t498, 1
  %t500 = call ptr @dit_ptr(i32 %t499)
  %t501 = load i32, ptr %t500, !tbaa !2
  %t502 = add i32 %t497, 2
  %t503 = call ptr @dit_ptr(i32 %t502)
  %t504 = load i32, ptr %t503, !tbaa !2
  %t505 = add i32 %t504, %t501
  %t506 = call ptr @dit_ptr(i32 %t505)
  %t507 = load i32, ptr %t506, !tbaa !2
  %t508 = add i32 0, 47
  %t509 = icmp sgt i32 %t507, %t508
  %t510 = zext i1 %t509 to i32
  %t511 = icmp ne i32 %t510, 0
  br i1 %t511, label %Lthen_511, label %Lelse_511
Lthen_511:
  %t512 = load i32, ptr %s2
  %t513 = call ptr @dit_ptr(i32 %t512)
  %t514 = load i32, ptr %t513, !tbaa !2
  %t515 = load i32, ptr %s2
  %t516 = add i32 %t515, 1
  %t517 = call ptr @dit_ptr(i32 %t516)
  %t518 = load i32, ptr %t517, !tbaa !2
  %t519 = add i32 %t514, 2
  %t520 = call ptr @dit_ptr(i32 %t519)
  %t521 = load i32, ptr %t520, !tbaa !2
  %t522 = add i32 %t521, %t518
  %t523 = call ptr @dit_ptr(i32 %t522)
  %t524 = load i32, ptr %t523, !tbaa !2
  %t525 = add i32 0, 58
  %t526 = icmp slt i32 %t524, %t525
  %t527 = zext i1 %t526 to i32
  br label %Lend_511
Lelse_511:
  %t528 = add i32 0, 0
  %t529 = add i32 0, 1
  %t530 = icmp eq i32 %t528, %t529
  %t531 = zext i1 %t530 to i32
  br label %Lend_511
Lend_511:
  %t532 = phi i32 [ %t527, %Lthen_511 ], [ %t531, %Lelse_511 ]
  br label %Lend_494
Lelse_494:
  %t533 = add i32 0, 0
  %t534 = add i32 0, 1
  %t535 = icmp eq i32 %t533, %t534
  %t536 = zext i1 %t535 to i32
  br label %Lend_494
Lend_494:
  %t537 = phi i32 [ %t532, %Lend_511 ], [ %t536, %Lelse_494 ]
  %t538 = icmp ne i32 %t537, 0
  br i1 %t538, label %Lwb_483, label %Lwe_483
Lwb_483:
  %t539 = load i32, ptr %s3
  %t540 = add i32 0, 10
  %t541 = mul i32 %t539, %t540
  %t542 = load i32, ptr %s2
  %t543 = call ptr @dit_ptr(i32 %t542)
  %t544 = load i32, ptr %t543, !tbaa !2
  %t545 = load i32, ptr %s2
  %t546 = add i32 %t545, 1
  %t547 = call ptr @dit_ptr(i32 %t546)
  %t548 = load i32, ptr %t547, !tbaa !2
  %t549 = add i32 %t544, 2
  %t550 = call ptr @dit_ptr(i32 %t549)
  %t551 = load i32, ptr %t550, !tbaa !2
  %t552 = add i32 %t551, %t548
  %t553 = call ptr @dit_ptr(i32 %t552)
  %t554 = load i32, ptr %t553, !tbaa !2
  %t555 = add i32 0, 48
  %t556 = sub i32 %t554, %t555
  %t557 = add i32 %t541, %t556
  store i32 %t557, ptr %s3
  %t558 = add i32 0, 0
  %t559 = load i32, ptr %s2
  %t560 = load i32, ptr %s2
  %t561 = add i32 %t560, 1
  %t562 = call ptr @dit_ptr(i32 %t561)
  %t563 = load i32, ptr %t562, !tbaa !2
  %t564 = add i32 0, 1
  %t565 = add i32 %t563, %t564
  %t566 = add i32 %t559, 1
  %t567 = call ptr @dit_ptr(i32 %t566)
  store i32 %t565, ptr %t567, !tbaa !2
  %t568 = add i32 0, 0
  br label %Lwc_483
Lwe_483:
  %t569 = add i32 0, 0
  br label %Lwc_570
Lwc_570:
  %t571 = load i32, ptr %s2
  %t572 = add i32 %t571, 1
  %t573 = call ptr @dit_ptr(i32 %t572)
  %t574 = load i32, ptr %t573, !tbaa !2
  %t575 = load i32, ptr %s2
  %t576 = add i32 %t575, 2
  %t577 = call ptr @dit_ptr(i32 %t576)
  %t578 = load i32, ptr %t577, !tbaa !2
  %t579 = icmp slt i32 %t574, %t578
  %t580 = zext i1 %t579 to i32
  %t581 = icmp ne i32 %t580, 0
  br i1 %t581, label %Lthen_581, label %Lelse_581
Lthen_581:
  %t582 = load i32, ptr %s2
  %t583 = call ptr @dit_ptr(i32 %t582)
  %t584 = load i32, ptr %t583, !tbaa !2
  %t585 = load i32, ptr %s2
  %t586 = add i32 %t585, 1
  %t587 = call ptr @dit_ptr(i32 %t586)
  %t588 = load i32, ptr %t587, !tbaa !2
  %t589 = add i32 %t584, 2
  %t590 = call ptr @dit_ptr(i32 %t589)
  %t591 = load i32, ptr %t590, !tbaa !2
  %t592 = add i32 %t591, %t588
  %t593 = call ptr @dit_ptr(i32 %t592)
  %t594 = load i32, ptr %t593, !tbaa !2
  %t595 = add i32 0, 62
  %t596 = icmp ne i32 %t594, %t595
  %t597 = zext i1 %t596 to i32
  br label %Lend_581
Lelse_581:
  %t598 = add i32 0, 0
  %t599 = add i32 0, 1
  %t600 = icmp eq i32 %t598, %t599
  %t601 = zext i1 %t600 to i32
  br label %Lend_581
Lend_581:
  %t602 = phi i32 [ %t597, %Lthen_581 ], [ %t601, %Lelse_581 ]
  %t603 = icmp ne i32 %t602, 0
  br i1 %t603, label %Lwb_570, label %Lwe_570
Lwb_570:
  %t604 = load i32, ptr %s2
  %t605 = load i32, ptr %s2
  %t606 = add i32 %t605, 1
  %t607 = call ptr @dit_ptr(i32 %t606)
  %t608 = load i32, ptr %t607, !tbaa !2
  %t609 = add i32 0, 1
  %t610 = add i32 %t608, %t609
  %t611 = add i32 %t604, 1
  %t612 = call ptr @dit_ptr(i32 %t611)
  store i32 %t610, ptr %t612, !tbaa !2
  %t613 = add i32 0, 0
  br label %Lwc_570
Lwe_570:
  %t614 = add i32 0, 0
  %t615 = load i32, ptr %s0
  %t616 = load i32, ptr %s2
  %t617 = add i32 %t616, 1
  %t618 = call ptr @dit_ptr(i32 %t617)
  %t619 = load i32, ptr %t618, !tbaa !2
  %t620 = add i32 0, 1
  %t621 = add i32 %t619, %t620
  %t622 = add i32 %t615, 2
  %t623 = call ptr @dit_ptr(i32 %t622)
  %t624 = load i32, ptr %t623, !tbaa !2
  %t625 = add i32 %t624, %t621
  %t626 = call ptr @dit_ptr(i32 %t625)
  %t627 = load i32, ptr %t626, !tbaa !2
  store i32 %t627, ptr %s5
  %t628 = add i32 0, 0
  %t629 = load i32, ptr %s3
  %t630 = add i32 0, 0
  %t631 = icmp eq i32 %t629, %t630
  %t632 = zext i1 %t631 to i32
  %t633 = icmp ne i32 %t632, 0
  br i1 %t633, label %Lthen_633, label %Lelse_633
Lthen_633:
  %t634 = load i32, ptr %s5
  %t635 = add i32 0, 118
  %t636 = icmp eq i32 %t634, %t635
  %t637 = zext i1 %t636 to i32
  %t638 = icmp ne i32 %t637, 0
  br i1 %t638, label %Lthen_638, label %Lelse_638
Lthen_638:
  %t639 = add i32 0, 1
  store i32 %t639, ptr %s7
  %t640 = add i32 0, 0
  br label %Lend_638
Lelse_638:
  %t641 = load i32, ptr %s7
  store i32 %t641, ptr %s7
  %t642 = add i32 0, 0
  br label %Lend_638
Lend_638:
  %t643 = phi i32 [ %t640, %Lthen_638 ], [ %t642, %Lelse_638 ]
  br label %Lend_633
Lelse_633:
  %t644 = load i32, ptr %s7
  store i32 %t644, ptr %s7
  %t645 = add i32 0, 0
  br label %Lend_633
Lend_633:
  %t646 = phi i32 [ %t643, %Lend_638 ], [ %t645, %Lelse_633 ]
  %t647 = load i32, ptr %s2
  %t648 = add i32 0, 0
  %t649 = add i32 %t647, 7
  %t650 = call ptr @dit_ptr(i32 %t649)
  store i32 %t648, ptr %t650, !tbaa !2
  %t651 = add i32 0, 0
  br label %Lwc_652
Lwc_652:
  %t653 = load i32, ptr %s2
  %t654 = add i32 %t653, 1
  %t655 = call ptr @dit_ptr(i32 %t654)
  %t656 = load i32, ptr %t655, !tbaa !2
  %t657 = load i32, ptr %s2
  %t658 = add i32 %t657, 2
  %t659 = call ptr @dit_ptr(i32 %t658)
  %t660 = load i32, ptr %t659, !tbaa !2
  %t661 = icmp slt i32 %t656, %t660
  %t662 = zext i1 %t661 to i32
  %t663 = icmp ne i32 %t662, 0
  br i1 %t663, label %Lthen_663, label %Lelse_663
Lthen_663:
  %t664 = load i32, ptr %s0
  %t665 = load i32, ptr %s2
  %t666 = add i32 %t665, 1
  %t667 = call ptr @dit_ptr(i32 %t666)
  %t668 = load i32, ptr %t667, !tbaa !2
  %t669 = add i32 %t664, 2
  %t670 = call ptr @dit_ptr(i32 %t669)
  %t671 = load i32, ptr %t670, !tbaa !2
  %t672 = add i32 %t671, %t668
  %t673 = call ptr @dit_ptr(i32 %t672)
  %t674 = load i32, ptr %t673, !tbaa !2
  %t675 = add i32 0, 32
  %t676 = icmp eq i32 %t674, %t675
  %t677 = zext i1 %t676 to i32
  %t678 = icmp ne i32 %t677, 0
  br i1 %t678, label %Lthen_678, label %Lelse_678
Lthen_678:
  %t679 = add i32 0, 0
  %t680 = add i32 0, 1
  %t681 = icmp eq i32 %t679, %t680
  %t682 = zext i1 %t681 to i32
  br label %Lend_678
Lelse_678:
  %t683 = load i32, ptr %s0
  %t684 = load i32, ptr %s2
  %t685 = add i32 %t684, 1
  %t686 = call ptr @dit_ptr(i32 %t685)
  %t687 = load i32, ptr %t686, !tbaa !2
  %t688 = add i32 %t683, 2
  %t689 = call ptr @dit_ptr(i32 %t688)
  %t690 = load i32, ptr %t689, !tbaa !2
  %t691 = add i32 %t690, %t687
  %t692 = call ptr @dit_ptr(i32 %t691)
  %t693 = load i32, ptr %t692, !tbaa !2
  %t694 = add i32 0, 64
  %t695 = icmp ne i32 %t693, %t694
  %t696 = zext i1 %t695 to i32
  br label %Lend_678
Lend_678:
  %t697 = phi i32 [ %t682, %Lthen_678 ], [ %t696, %Lelse_678 ]
  br label %Lend_663
Lelse_663:
  %t698 = add i32 0, 0
  %t699 = add i32 0, 1
  %t700 = icmp eq i32 %t698, %t699
  %t701 = zext i1 %t700 to i32
  br label %Lend_663
Lend_663:
  %t702 = phi i32 [ %t697, %Lend_678 ], [ %t701, %Lelse_663 ]
  %t703 = icmp ne i32 %t702, 0
  br i1 %t703, label %Lwb_652, label %Lwe_652
Lwb_652:
  %t704 = load i32, ptr %s2
  %t705 = load i32, ptr %s2
  %t706 = add i32 %t705, 1
  %t707 = call ptr @dit_ptr(i32 %t706)
  %t708 = load i32, ptr %t707, !tbaa !2
  %t709 = add i32 0, 1
  %t710 = add i32 %t708, %t709
  %t711 = add i32 %t704, 1
  %t712 = call ptr @dit_ptr(i32 %t711)
  store i32 %t710, ptr %t712, !tbaa !2
  %t713 = add i32 0, 0
  br label %Lwc_652
Lwe_652:
  %t714 = add i32 0, 0
  br label %Lwc_715
Lwc_715:
  %t716 = load i32, ptr %s2
  %t717 = add i32 %t716, 1
  %t718 = call ptr @dit_ptr(i32 %t717)
  %t719 = load i32, ptr %t718, !tbaa !2
  %t720 = load i32, ptr %s2
  %t721 = add i32 %t720, 2
  %t722 = call ptr @dit_ptr(i32 %t721)
  %t723 = load i32, ptr %t722, !tbaa !2
  %t724 = icmp slt i32 %t719, %t723
  %t725 = zext i1 %t724 to i32
  %t726 = icmp ne i32 %t725, 0
  br i1 %t726, label %Lthen_726, label %Lelse_726
Lthen_726:
  %t727 = load i32, ptr %s0
  %t728 = load i32, ptr %s2
  %t729 = add i32 %t728, 1
  %t730 = call ptr @dit_ptr(i32 %t729)
  %t731 = load i32, ptr %t730, !tbaa !2
  %t732 = add i32 %t727, 2
  %t733 = call ptr @dit_ptr(i32 %t732)
  %t734 = load i32, ptr %t733, !tbaa !2
  %t735 = add i32 %t734, %t731
  %t736 = call ptr @dit_ptr(i32 %t735)
  %t737 = load i32, ptr %t736, !tbaa !2
  %t738 = add i32 0, 32
  %t739 = icmp ne i32 %t737, %t738
  %t740 = zext i1 %t739 to i32
  br label %Lend_726
Lelse_726:
  %t741 = add i32 0, 0
  %t742 = add i32 0, 1
  %t743 = icmp eq i32 %t741, %t742
  %t744 = zext i1 %t743 to i32
  br label %Lend_726
Lend_726:
  %t745 = phi i32 [ %t740, %Lthen_726 ], [ %t744, %Lelse_726 ]
  %t746 = icmp ne i32 %t745, 0
  br i1 %t746, label %Lwb_715, label %Lwe_715
Lwb_715:
  %t747 = load i32, ptr %s0
  %t748 = load i32, ptr %s2
  %t749 = add i32 %t748, 1
  %t750 = call ptr @dit_ptr(i32 %t749)
  %t751 = load i32, ptr %t750, !tbaa !2
  %t752 = add i32 %t747, 2
  %t753 = call ptr @dit_ptr(i32 %t752)
  %t754 = load i32, ptr %t753, !tbaa !2
  %t755 = add i32 %t754, %t751
  %t756 = call ptr @dit_ptr(i32 %t755)
  %t757 = load i32, ptr %t756, !tbaa !2
  store i32 %t757, ptr %s6
  %t758 = add i32 0, 0
  %t759 = load i32, ptr %s6
  %t760 = add i32 0, 105
  %t761 = icmp eq i32 %t759, %t760
  %t762 = zext i1 %t761 to i32
  %t763 = icmp ne i32 %t762, 0
  br i1 %t763, label %Lthen_763, label %Lelse_763
Lthen_763:
  %t764 = load i32, ptr %s2
  %t765 = load i32, ptr %s2
  %t766 = add i32 %t765, 7
  %t767 = call ptr @dit_ptr(i32 %t766)
  %t768 = load i32, ptr %t767, !tbaa !2
  %t769 = add i32 0, 1
  %t770 = add i32 %t768, %t769
  %t771 = add i32 %t764, 7
  %t772 = call ptr @dit_ptr(i32 %t771)
  store i32 %t770, ptr %t772, !tbaa !2
  %t773 = add i32 0, 0
  br label %Lend_763
Lelse_763:
  %t774 = load i32, ptr %s6
  %t775 = add i32 0, 102
  %t776 = icmp eq i32 %t774, %t775
  %t777 = zext i1 %t776 to i32
  %t778 = icmp ne i32 %t777, 0
  br i1 %t778, label %Lthen_778, label %Lelse_778
Lthen_778:
  %t779 = load i32, ptr %s2
  %t780 = load i32, ptr %s2
  %t781 = add i32 %t780, 7
  %t782 = call ptr @dit_ptr(i32 %t781)
  %t783 = load i32, ptr %t782, !tbaa !2
  %t784 = add i32 0, 2
  %t785 = add i32 %t783, %t784
  %t786 = add i32 %t779, 7
  %t787 = call ptr @dit_ptr(i32 %t786)
  store i32 %t785, ptr %t787, !tbaa !2
  %t788 = add i32 0, 0
  br label %Lend_778
Lelse_778:
  %t789 = load i32, ptr %s6
  %t790 = add i32 0, 116
  %t791 = icmp eq i32 %t789, %t790
  %t792 = zext i1 %t791 to i32
  %t793 = icmp ne i32 %t792, 0
  br i1 %t793, label %Lthen_793, label %Lelse_793
Lthen_793:
  %t794 = load i32, ptr %s2
  %t795 = load i32, ptr %s2
  %t796 = add i32 %t795, 7
  %t797 = call ptr @dit_ptr(i32 %t796)
  %t798 = load i32, ptr %t797, !tbaa !2
  %t799 = add i32 0, 4
  %t800 = add i32 %t798, %t799
  %t801 = add i32 %t794, 7
  %t802 = call ptr @dit_ptr(i32 %t801)
  store i32 %t800, ptr %t802, !tbaa !2
  %t803 = add i32 0, 0
  br label %Lend_793
Lelse_793:
  %t804 = load i32, ptr %s6
  %t805 = add i32 0, 110
  %t806 = icmp eq i32 %t804, %t805
  %t807 = zext i1 %t806 to i32
  %t808 = icmp ne i32 %t807, 0
  br i1 %t808, label %Lthen_808, label %Lelse_808
Lthen_808:
  %t809 = load i32, ptr %s2
  %t810 = load i32, ptr %s2
  %t811 = add i32 %t810, 7
  %t812 = call ptr @dit_ptr(i32 %t811)
  %t813 = load i32, ptr %t812, !tbaa !2
  %t814 = add i32 0, 8
  %t815 = add i32 %t813, %t814
  %t816 = add i32 %t809, 7
  %t817 = call ptr @dit_ptr(i32 %t816)
  store i32 %t815, ptr %t817, !tbaa !2
  %t818 = add i32 0, 0
  br label %Lend_808
Lelse_808:
  %t819 = load i32, ptr %s6
  %t820 = add i32 0, 109
  %t821 = icmp eq i32 %t819, %t820
  %t822 = zext i1 %t821 to i32
  %t823 = icmp ne i32 %t822, 0
  br i1 %t823, label %Lthen_823, label %Lelse_823
Lthen_823:
  %t824 = load i32, ptr %s2
  %t825 = load i32, ptr %s2
  %t826 = add i32 %t825, 7
  %t827 = call ptr @dit_ptr(i32 %t826)
  %t828 = load i32, ptr %t827, !tbaa !2
  %t829 = add i32 0, 16
  %t830 = add i32 %t828, %t829
  %t831 = add i32 %t824, 7
  %t832 = call ptr @dit_ptr(i32 %t831)
  store i32 %t830, ptr %t832, !tbaa !2
  %t833 = add i32 0, 0
  br label %Lend_823
Lelse_823:
  %t834 = add i32 0, 0
  br label %Lend_823
Lend_823:
  %t835 = phi i32 [ %t833, %Lthen_823 ], [ %t834, %Lelse_823 ]
  br label %Lend_808
Lend_808:
  %t836 = phi i32 [ %t818, %Lthen_808 ], [ %t835, %Lend_823 ]
  br label %Lend_793
Lend_793:
  %t837 = phi i32 [ %t803, %Lthen_793 ], [ %t836, %Lend_808 ]
  br label %Lend_778
Lend_778:
  %t838 = phi i32 [ %t788, %Lthen_778 ], [ %t837, %Lend_793 ]
  br label %Lend_763
Lend_763:
  %t839 = phi i32 [ %t773, %Lthen_763 ], [ %t838, %Lend_778 ]
  %t840 = load i32, ptr %s2
  %t841 = load i32, ptr %s2
  %t842 = add i32 %t841, 1
  %t843 = call ptr @dit_ptr(i32 %t842)
  %t844 = load i32, ptr %t843, !tbaa !2
  %t845 = add i32 0, 1
  %t846 = add i32 %t844, %t845
  %t847 = add i32 %t840, 1
  %t848 = call ptr @dit_ptr(i32 %t847)
  store i32 %t846, ptr %t848, !tbaa !2
  %t849 = add i32 0, 0
  br label %Lwc_715
Lwe_715:
  %t850 = add i32 0, 0
  br label %Lwc_851
Lwc_851:
  %t852 = load i32, ptr %s2
  %t853 = add i32 %t852, 1
  %t854 = call ptr @dit_ptr(i32 %t853)
  %t855 = load i32, ptr %t854, !tbaa !2
  %t856 = load i32, ptr %s2
  %t857 = add i32 %t856, 2
  %t858 = call ptr @dit_ptr(i32 %t857)
  %t859 = load i32, ptr %t858, !tbaa !2
  %t860 = icmp slt i32 %t855, %t859
  %t861 = zext i1 %t860 to i32
  %t862 = icmp ne i32 %t861, 0
  br i1 %t862, label %Lthen_862, label %Lelse_862
Lthen_862:
  %t863 = load i32, ptr %s2
  %t864 = call ptr @dit_ptr(i32 %t863)
  %t865 = load i32, ptr %t864, !tbaa !2
  %t866 = load i32, ptr %s2
  %t867 = add i32 %t866, 1
  %t868 = call ptr @dit_ptr(i32 %t867)
  %t869 = load i32, ptr %t868, !tbaa !2
  %t870 = add i32 %t865, 2
  %t871 = call ptr @dit_ptr(i32 %t870)
  %t872 = load i32, ptr %t871, !tbaa !2
  %t873 = add i32 %t872, %t869
  %t874 = call ptr @dit_ptr(i32 %t873)
  %t875 = load i32, ptr %t874, !tbaa !2
  %t876 = add i32 0, 32
  %t877 = icmp eq i32 %t875, %t876
  %t878 = zext i1 %t877 to i32
  br label %Lend_862
Lelse_862:
  %t879 = add i32 0, 0
  %t880 = add i32 0, 1
  %t881 = icmp eq i32 %t879, %t880
  %t882 = zext i1 %t881 to i32
  br label %Lend_862
Lend_862:
  %t883 = phi i32 [ %t878, %Lthen_862 ], [ %t882, %Lelse_862 ]
  %t884 = icmp ne i32 %t883, 0
  br i1 %t884, label %Lwb_851, label %Lwe_851
Lwb_851:
  %t885 = load i32, ptr %s2
  %t886 = load i32, ptr %s2
  %t887 = add i32 %t886, 1
  %t888 = call ptr @dit_ptr(i32 %t887)
  %t889 = load i32, ptr %t888, !tbaa !2
  %t890 = add i32 0, 1
  %t891 = add i32 %t889, %t890
  %t892 = add i32 %t885, 1
  %t893 = call ptr @dit_ptr(i32 %t892)
  store i32 %t891, ptr %t893, !tbaa !2
  %t894 = add i32 0, 0
  br label %Lwc_851
Lwe_851:
  %t895 = add i32 0, 0
  %t896 = load i32, ptr %s2
  %t897 = add i32 0, 0
  %t898 = add i32 %t896, 3
  %t899 = call ptr @dit_ptr(i32 %t898)
  store i32 %t897, ptr %t899, !tbaa !2
  %t900 = add i32 0, 0
  %t901 = load i32, ptr %s2
  %t902 = add i32 0, 0
  %t903 = add i32 %t901, 4
  %t904 = call ptr @dit_ptr(i32 %t903)
  store i32 %t902, ptr %t904, !tbaa !2
  %t905 = add i32 0, 0
  %t906 = load i32, ptr %s2
  %t907 = add i32 0, 0
  %t908 = add i32 %t906, 5
  %t909 = call ptr @dit_ptr(i32 %t908)
  store i32 %t907, ptr %t909, !tbaa !2
  %t910 = add i32 0, 0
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
  %t911 = add i32 0, 0
  %t912 = load i32, ptr %s0
  %t913 = load i32, ptr %s3
  %t914 = call i32 @dit_f2(i32 %t912, i32 %t913, i32 0, i32 0)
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
  %t915 = add i32 0, 0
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
  %t916 = add i32 0, 0
  %t917 = load i32, ptr %s2
  %t918 = add i32 0, 0
  %t919 = call i32 @dit_f1(i32 %t917, i32 %t918, i32 0, i32 0)
  store i32 %t919, ptr %s4
  %t920 = add i32 0, 0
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
  %t921 = add i32 0, 0
  %t922 = load i32, ptr %s2
  %t923 = load i32, ptr %s4
  %t924 = call i32 @dit_f5(i32 %t922, i32 %t923, i32 0, i32 0)
  call i32 @putchar(i32 10)
  call i32 @putchar(i32 125)
  call i32 @putchar(i32 10)
  %t925 = add i32 0, 0
  br label %Lwc_926
Lwc_926:
  %t927 = load i32, ptr %s2
  %t928 = add i32 %t927, 1
  %t929 = call ptr @dit_ptr(i32 %t928)
  %t930 = load i32, ptr %t929, !tbaa !2
  %t931 = load i32, ptr %s2
  %t932 = add i32 %t931, 2
  %t933 = call ptr @dit_ptr(i32 %t932)
  %t934 = load i32, ptr %t933, !tbaa !2
  %t935 = icmp slt i32 %t930, %t934
  %t936 = zext i1 %t935 to i32
  %t937 = icmp ne i32 %t936, 0
  br i1 %t937, label %Lthen_937, label %Lelse_937
Lthen_937:
  %t938 = load i32, ptr %s2
  %t939 = call ptr @dit_ptr(i32 %t938)
  %t940 = load i32, ptr %t939, !tbaa !2
  %t941 = load i32, ptr %s2
  %t942 = add i32 %t941, 1
  %t943 = call ptr @dit_ptr(i32 %t942)
  %t944 = load i32, ptr %t943, !tbaa !2
  %t945 = add i32 %t940, 2
  %t946 = call ptr @dit_ptr(i32 %t945)
  %t947 = load i32, ptr %t946, !tbaa !2
  %t948 = add i32 %t947, %t944
  %t949 = call ptr @dit_ptr(i32 %t948)
  %t950 = load i32, ptr %t949, !tbaa !2
  %t951 = add i32 0, 102
  %t952 = icmp ne i32 %t950, %t951
  %t953 = zext i1 %t952 to i32
  br label %Lend_937
Lelse_937:
  %t954 = add i32 0, 0
  %t955 = add i32 0, 1
  %t956 = icmp eq i32 %t954, %t955
  %t957 = zext i1 %t956 to i32
  br label %Lend_937
Lend_937:
  %t958 = phi i32 [ %t953, %Lthen_937 ], [ %t957, %Lelse_937 ]
  %t959 = icmp ne i32 %t958, 0
  br i1 %t959, label %Lwb_926, label %Lwe_926
Lwb_926:
  %t960 = load i32, ptr %s2
  %t961 = load i32, ptr %s2
  %t962 = add i32 %t961, 1
  %t963 = call ptr @dit_ptr(i32 %t962)
  %t964 = load i32, ptr %t963, !tbaa !2
  %t965 = add i32 0, 1
  %t966 = add i32 %t964, %t965
  %t967 = add i32 %t960, 1
  %t968 = call ptr @dit_ptr(i32 %t967)
  store i32 %t966, ptr %t968, !tbaa !2
  %t969 = add i32 0, 0
  br label %Lwc_926
Lwe_926:
  %t970 = add i32 0, 0
  br label %Lwc_459
Lwe_459:
  %t971 = add i32 0, 0
  %t972 = load i32, ptr %s7
  %t973 = add i32 0, 1
  %t974 = icmp eq i32 %t972, %t973
  %t975 = zext i1 %t974 to i32
  %t976 = icmp ne i32 %t975, 0
  br i1 %t976, label %Lthen_976, label %Lelse_976
Lthen_976:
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
  %t977 = add i32 0, 0
  br label %Lend_976
Lelse_976:
  %t978 = add i32 0, 0
  br label %Lend_976
Lend_976:
  %t979 = phi i32 [ %t977, %Lthen_976 ], [ %t978, %Lelse_976 ]
  ret i32 %t979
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
  %t1424 = add i32 0, 81
  %t1425 = icmp eq i32 %t1423, %t1424
  %t1426 = zext i1 %t1425 to i32
  %t1427 = icmp ne i32 %t1426, 0
  br i1 %t1427, label %Lthen_1427, label %Lelse_1427
Lthen_1427:
  %t1428 = load i32, ptr %s0
  %t1429 = add i32 %t1428, 7
  %t1430 = call ptr @dit_ptr(i32 %t1429)
  %t1431 = load i32, ptr %t1430, !tbaa !2
  %t1432 = add i32 0, 8
  %t1433 = sdiv i32 %t1431, %t1432
  %t1434 = load i32, ptr %s0
  %t1435 = add i32 %t1434, 7
  %t1436 = call ptr @dit_ptr(i32 %t1435)
  %t1437 = load i32, ptr %t1436, !tbaa !2
  %t1438 = add i32 0, 8
  %t1439 = sdiv i32 %t1437, %t1438
  %t1440 = add i32 0, 2
  %t1441 = sdiv i32 %t1439, %t1440
  %t1442 = add i32 0, 2
  %t1443 = mul i32 %t1441, %t1442
  %t1444 = sub i32 %t1433, %t1443
  %t1445 = add i32 0, 0
  %t1446 = icmp eq i32 %t1444, %t1445
  %t1447 = zext i1 %t1446 to i32
  %t1448 = icmp ne i32 %t1447, 0
  br i1 %t1448, label %Lthen_1448, label %Lelse_1448
Lthen_1448:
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
  %t1449 = add i32 0, 0
  %t1450 = add i32 0, -1
  %t1451 = call i32 @dit_alloc(i32 %t1450)
  %t1452 = add i32 0, 0
  br label %Lend_1448
Lelse_1448:
  %t1453 = add i32 0, 0
  br label %Lend_1448
Lend_1448:
  %t1454 = phi i32 [ %t1452, %Lthen_1448 ], [ %t1453, %Lelse_1448 ]
  %t1455 = load i32, ptr %s0
  %t1456 = add i32 0, 0
  %t1457 = call i32 @dit_f1(i32 %t1455, i32 %t1456, i32 0, i32 0)
  store i32 %t1457, ptr %s5
  %t1458 = add i32 0, 0
  br label %Lwc_1459
Lwc_1459:
  %t1460 = load i32, ptr %s0
  %t1461 = add i32 %t1460, 1
  %t1462 = call ptr @dit_ptr(i32 %t1461)
  %t1463 = load i32, ptr %t1462, !tbaa !2
  %t1464 = load i32, ptr %s0
  %t1465 = add i32 %t1464, 2
  %t1466 = call ptr @dit_ptr(i32 %t1465)
  %t1467 = load i32, ptr %t1466, !tbaa !2
  %t1468 = icmp slt i32 %t1463, %t1467
  %t1469 = zext i1 %t1468 to i32
  %t1470 = icmp ne i32 %t1469, 0
  br i1 %t1470, label %Lthen_1470, label %Lelse_1470
Lthen_1470:
  %t1471 = load i32, ptr %s0
  %t1472 = call ptr @dit_ptr(i32 %t1471)
  %t1473 = load i32, ptr %t1472, !tbaa !2
  %t1474 = load i32, ptr %s0
  %t1475 = add i32 %t1474, 1
  %t1476 = call ptr @dit_ptr(i32 %t1475)
  %t1477 = load i32, ptr %t1476, !tbaa !2
  %t1478 = add i32 %t1473, 2
  %t1479 = call ptr @dit_ptr(i32 %t1478)
  %t1480 = load i32, ptr %t1479, !tbaa !2
  %t1481 = add i32 %t1480, %t1477
  %t1482 = call ptr @dit_ptr(i32 %t1481)
  %t1483 = load i32, ptr %t1482, !tbaa !2
  %t1484 = add i32 0, 32
  %t1485 = icmp eq i32 %t1483, %t1484
  %t1486 = zext i1 %t1485 to i32
  br label %Lend_1470
Lelse_1470:
  %t1487 = add i32 0, 0
  %t1488 = add i32 0, 1
  %t1489 = icmp eq i32 %t1487, %t1488
  %t1490 = zext i1 %t1489 to i32
  br label %Lend_1470
Lend_1470:
  %t1491 = phi i32 [ %t1486, %Lthen_1470 ], [ %t1490, %Lelse_1470 ]
  %t1492 = icmp ne i32 %t1491, 0
  br i1 %t1492, label %Lwb_1459, label %Lwe_1459
Lwb_1459:
  %t1493 = load i32, ptr %s0
  %t1494 = load i32, ptr %s0
  %t1495 = add i32 %t1494, 1
  %t1496 = call ptr @dit_ptr(i32 %t1495)
  %t1497 = load i32, ptr %t1496, !tbaa !2
  %t1498 = add i32 0, 1
  %t1499 = add i32 %t1497, %t1498
  %t1500 = add i32 %t1493, 1
  %t1501 = call ptr @dit_ptr(i32 %t1500)
  store i32 %t1499, ptr %t1501, !tbaa !2
  %t1502 = add i32 0, 0
  br label %Lwc_1459
Lwe_1459:
  %t1503 = add i32 0, 0
  %t1504 = load i32, ptr %s0
  %t1505 = add i32 0, 0
  %t1506 = call i32 @dit_f4(i32 %t1504, i32 %t1505, i32 0, i32 0)
  store i32 %t1506, ptr %s4
  %t1507 = add i32 0, 0
  %t1508 = add i32 0, 64
  %t1509 = load i32, ptr @dit_hp, !tbaa !1
  %t1510 = add i32 %t1509, %t1508
  %t1511 = add i32 %t1510, 3
  call void @dit_ensure(i32 %t1511)
  store i32 %t1511, ptr @dit_hp
  %t1512 = call ptr @dit_ptr(i32 %t1509)
  store i32 %t1508, ptr %t1512, !tbaa !2
  %t1513 = add i32 %t1509, 1
  %t1514 = add i32 0, 0
  %t1515 = call ptr @dit_ptr(i32 %t1513)
  store i32 %t1514, ptr %t1515, !tbaa !2
  %t1516 = add i32 %t1509, 2
  %t1517 = add i32 %t1509, 3
  %t1518 = call ptr @dit_ptr(i32 %t1516)
  store i32 %t1517, ptr %t1518, !tbaa !2
  store i32 %t1509, ptr %s7
  %t1519 = add i32 0, 0
  %t1520 = load i32, ptr %s0
  %t1521 = add i32 0, 0
  %t1522 = call i32 @dit_f4(i32 %t1520, i32 %t1521, i32 0, i32 0)
  store i32 %t1522, ptr %s4
  %t1523 = add i32 0, 0
  br label %Lwc_1524
Lwc_1524:
  %t1525 = load i32, ptr %s4
  %t1526 = add i32 0, 34
  %t1527 = icmp ne i32 %t1525, %t1526
  %t1528 = zext i1 %t1527 to i32
  %t1529 = icmp ne i32 %t1528, 0
  br i1 %t1529, label %Lwb_1524, label %Lwe_1524
Lwb_1524:
  %t1530 = load i32, ptr %s4
  %t1531 = add i32 0, 92
  %t1532 = icmp eq i32 %t1530, %t1531
  %t1533 = zext i1 %t1532 to i32
  %t1534 = icmp ne i32 %t1533, 0
  br i1 %t1534, label %Lthen_1534, label %Lelse_1534
Lthen_1534:
  %t1535 = load i32, ptr %s0
  %t1536 = add i32 0, 0
  %t1537 = call i32 @dit_f4(i32 %t1535, i32 %t1536, i32 0, i32 0)
  store i32 %t1537, ptr %s6
  %t1538 = add i32 0, 0
  %t1539 = load i32, ptr %s6
  %t1540 = add i32 0, 110
  %t1541 = icmp eq i32 %t1539, %t1540
  %t1542 = zext i1 %t1541 to i32
  %t1543 = icmp ne i32 %t1542, 0
  br i1 %t1543, label %Lthen_1543, label %Lelse_1543
Lthen_1543:
  %t1544 = add i32 0, 10
  store i32 %t1544, ptr %s4
  %t1545 = add i32 0, 0
  br label %Lend_1543
Lelse_1543:
  %t1546 = load i32, ptr %s6
  %t1547 = add i32 0, 114
  %t1548 = icmp eq i32 %t1546, %t1547
  %t1549 = zext i1 %t1548 to i32
  %t1550 = icmp ne i32 %t1549, 0
  br i1 %t1550, label %Lthen_1550, label %Lelse_1550
Lthen_1550:
  %t1551 = add i32 0, 13
  store i32 %t1551, ptr %s4
  %t1552 = add i32 0, 0
  br label %Lend_1550
Lelse_1550:
  %t1553 = load i32, ptr %s6
  %t1554 = add i32 0, 116
  %t1555 = icmp eq i32 %t1553, %t1554
  %t1556 = zext i1 %t1555 to i32
  %t1557 = icmp ne i32 %t1556, 0
  br i1 %t1557, label %Lthen_1557, label %Lelse_1557
Lthen_1557:
  %t1558 = add i32 0, 9
  store i32 %t1558, ptr %s4
  %t1559 = add i32 0, 0
  br label %Lend_1557
Lelse_1557:
  %t1560 = load i32, ptr %s6
  store i32 %t1560, ptr %s4
  %t1561 = add i32 0, 0
  br label %Lend_1557
Lend_1557:
  %t1562 = phi i32 [ %t1559, %Lthen_1557 ], [ %t1561, %Lelse_1557 ]
  br label %Lend_1550
Lend_1550:
  %t1563 = phi i32 [ %t1552, %Lthen_1550 ], [ %t1562, %Lend_1557 ]
  br label %Lend_1543
Lend_1543:
  %t1564 = phi i32 [ %t1545, %Lthen_1543 ], [ %t1563, %Lend_1550 ]
  br label %Lend_1534
Lelse_1534:
  %t1565 = add i32 0, 0
  br label %Lend_1534
Lend_1534:
  %t1566 = phi i32 [ %t1564, %Lend_1543 ], [ %t1565, %Lelse_1534 ]
  %t1567 = load i32, ptr %s7
  %t1568 = load i32, ptr %s4
  call void @dit_dpush(i32 %t1567, i32 %t1568)
  %t1569 = add i32 0, 0
  %t1570 = load i32, ptr %s0
  %t1571 = add i32 0, 0
  %t1572 = call i32 @dit_f4(i32 %t1570, i32 %t1571, i32 0, i32 0)
  store i32 %t1572, ptr %s4
  %t1573 = add i32 0, 0
  br label %Lwc_1524
Lwe_1524:
  %t1574 = add i32 0, 0
  %t1575 = load i32, ptr %s0
  %t1576 = add i32 0, 0
  %t1577 = call i32 @dit_f3(i32 %t1575, i32 %t1576, i32 0, i32 0)
  store i32 %t1577, ptr %s6
  %t1578 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t1579 = add i32 0, 0
  %t1580 = load i32, ptr %s0
  %t1581 = load i32, ptr %s6
  %t1582 = call i32 @dit_f5(i32 %t1580, i32 %t1581, i32 0, i32 0)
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
  %t1583 = add i32 0, 0
  %t1584 = load i32, ptr %s0
  %t1585 = load i32, ptr %s7
  %t1586 = add i32 %t1585, 1
  %t1587 = call ptr @dit_ptr(i32 %t1586)
  %t1588 = load i32, ptr %t1587, !tbaa !2
  %t1589 = call i32 @dit_f2(i32 %t1584, i32 %t1588, i32 0, i32 0)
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
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 34)
  %t1597 = add i32 0, 0
  %t1598 = add i32 0, 0
  store i32 %t1598, ptr %s4
  %t1599 = add i32 0, 0
  br label %Lwc_1600
Lwc_1600:
  %t1601 = load i32, ptr %s4
  %t1602 = load i32, ptr %s7
  %t1603 = add i32 %t1602, 1
  %t1604 = call ptr @dit_ptr(i32 %t1603)
  %t1605 = load i32, ptr %t1604, !tbaa !2
  %t1606 = icmp slt i32 %t1601, %t1605
  %t1607 = zext i1 %t1606 to i32
  %t1608 = icmp ne i32 %t1607, 0
  br i1 %t1608, label %Lwb_1600, label %Lwe_1600
Lwb_1600:
  %t1609 = load i32, ptr %s7
  %t1610 = load i32, ptr %s4
  %t1611 = add i32 %t1609, 2
  %t1612 = call ptr @dit_ptr(i32 %t1611)
  %t1613 = load i32, ptr %t1612, !tbaa !2
  %t1614 = add i32 %t1613, %t1610
  %t1615 = call ptr @dit_ptr(i32 %t1614)
  %t1616 = load i32, ptr %t1615, !tbaa !2
  store i32 %t1616, ptr %s2
  %t1617 = add i32 0, 0
  call i32 @putchar(i32 92)
  %t1618 = add i32 0, 0
  %t1619 = load i32, ptr %s2
  %t1620 = add i32 0, 16
  %t1621 = sdiv i32 %t1619, %t1620
  store i32 %t1621, ptr %s3
  %t1622 = add i32 0, 0
  %t1623 = load i32, ptr %s3
  %t1624 = add i32 0, 10
  %t1625 = icmp slt i32 %t1623, %t1624
  %t1626 = zext i1 %t1625 to i32
  %t1627 = icmp ne i32 %t1626, 0
  br i1 %t1627, label %Lthen_1627, label %Lelse_1627
Lthen_1627:
  %t1628 = load i32, ptr %s3
  %t1629 = add i32 0, 48
  %t1630 = add i32 %t1628, %t1629
  call i32 @putchar(i32 %t1630)
  %t1631 = add i32 0, 0
  br label %Lend_1627
Lelse_1627:
  %t1632 = load i32, ptr %s3
  %t1633 = add i32 0, 55
  %t1634 = add i32 %t1632, %t1633
  call i32 @putchar(i32 %t1634)
  %t1635 = add i32 0, 0
  br label %Lend_1627
Lend_1627:
  %t1636 = phi i32 [ %t1631, %Lthen_1627 ], [ %t1635, %Lelse_1627 ]
  %t1637 = load i32, ptr %s2
  %t1638 = load i32, ptr %s3
  %t1639 = add i32 0, 16
  %t1640 = mul i32 %t1638, %t1639
  %t1641 = sub i32 %t1637, %t1640
  store i32 %t1641, ptr %s3
  %t1642 = add i32 0, 0
  %t1643 = load i32, ptr %s3
  %t1644 = add i32 0, 10
  %t1645 = icmp slt i32 %t1643, %t1644
  %t1646 = zext i1 %t1645 to i32
  %t1647 = icmp ne i32 %t1646, 0
  br i1 %t1647, label %Lthen_1647, label %Lelse_1647
Lthen_1647:
  %t1648 = load i32, ptr %s3
  %t1649 = add i32 0, 48
  %t1650 = add i32 %t1648, %t1649
  call i32 @putchar(i32 %t1650)
  %t1651 = add i32 0, 0
  br label %Lend_1647
Lelse_1647:
  %t1652 = load i32, ptr %s3
  %t1653 = add i32 0, 55
  %t1654 = add i32 %t1652, %t1653
  call i32 @putchar(i32 %t1654)
  %t1655 = add i32 0, 0
  br label %Lend_1647
Lend_1647:
  %t1656 = phi i32 [ %t1651, %Lthen_1647 ], [ %t1655, %Lelse_1647 ]
  %t1657 = load i32, ptr %s4
  %t1658 = add i32 0, 1
  %t1659 = add i32 %t1657, %t1658
  store i32 %t1659, ptr %s4
  %t1660 = add i32 0, 0
  br label %Lwc_1600
Lwe_1600:
  %t1661 = add i32 0, 0
  call i32 @putchar(i32 34)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  %t1662 = add i32 0, 0
  %t1663 = load i32, ptr %s0
  %t1664 = load i32, ptr %s6
  %t1665 = call i32 @dit_f5(i32 %t1663, i32 %t1664, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t1666 = add i32 0, 0
  %t1667 = load i32, ptr %s0
  %t1668 = add i32 0, 0
  %t1669 = call i32 @dit_f3(i32 %t1667, i32 %t1668, i32 0, i32 0)
  store i32 %t1669, ptr %s3
  %t1670 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t1671 = add i32 0, 0
  %t1672 = load i32, ptr %s0
  %t1673 = load i32, ptr %s3
  %t1674 = call i32 @dit_f5(i32 %t1672, i32 %t1673, i32 0, i32 0)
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
  %t1675 = add i32 0, 0
  %t1676 = load i32, ptr %s0
  %t1677 = load i32, ptr %s5
  %t1678 = call i32 @dit_f5(i32 %t1676, i32 %t1677, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  %t1679 = add i32 0, 0
  %t1680 = load i32, ptr %s0
  %t1681 = load i32, ptr %s6
  %t1682 = call i32 @dit_f5(i32 %t1680, i32 %t1681, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t1683 = add i32 0, 0
  %t1684 = load i32, ptr %s0
  %t1685 = load i32, ptr %s7
  %t1686 = add i32 %t1685, 1
  %t1687 = call ptr @dit_ptr(i32 %t1686)
  %t1688 = load i32, ptr %t1687, !tbaa !2
  %t1689 = call i32 @dit_f2(i32 %t1684, i32 %t1688, i32 0, i32 0)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t1690 = add i32 0, 0
  %t1691 = load i32, ptr %s3
  br label %Lend_1427
Lelse_1427:
  %t1692 = load i32, ptr %s2
  %t1693 = add i32 0, 73
  %t1694 = icmp eq i32 %t1692, %t1693
  %t1695 = zext i1 %t1694 to i32
  %t1696 = icmp ne i32 %t1695, 0
  br i1 %t1696, label %Lthen_1696, label %Lelse_1696
Lthen_1696:
  %t1697 = load i32, ptr %s0
  %t1698 = add i32 %t1697, 7
  %t1699 = call ptr @dit_ptr(i32 %t1698)
  %t1700 = load i32, ptr %t1699, !tbaa !2
  %t1701 = load i32, ptr %s0
  %t1702 = add i32 %t1701, 7
  %t1703 = call ptr @dit_ptr(i32 %t1702)
  %t1704 = load i32, ptr %t1703, !tbaa !2
  %t1705 = add i32 0, 2
  %t1706 = sdiv i32 %t1704, %t1705
  %t1707 = add i32 0, 2
  %t1708 = mul i32 %t1706, %t1707
  %t1709 = sub i32 %t1700, %t1708
  %t1710 = add i32 0, 0
  %t1711 = icmp eq i32 %t1709, %t1710
  %t1712 = zext i1 %t1711 to i32
  %t1713 = icmp ne i32 %t1712, 0
  br i1 %t1713, label %Lthen_1713, label %Lelse_1713
Lthen_1713:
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
  %t1714 = add i32 0, 0
  %t1715 = add i32 0, -1
  %t1716 = call i32 @dit_alloc(i32 %t1715)
  %t1717 = add i32 0, 0
  br label %Lend_1713
Lelse_1713:
  %t1718 = add i32 0, 0
  br label %Lend_1713
Lend_1713:
  %t1719 = phi i32 [ %t1717, %Lthen_1713 ], [ %t1718, %Lelse_1713 ]
  %t1720 = load i32, ptr %s0
  %t1721 = add i32 0, 0
  %t1722 = call i32 @dit_f3(i32 %t1720, i32 %t1721, i32 0, i32 0)
  store i32 %t1722, ptr %s4
  %t1723 = add i32 0, 0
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
  %t1724 = add i32 0, 0
  %t1725 = load i32, ptr %s0
  %t1726 = load i32, ptr %s4
  %t1727 = call i32 @dit_f2(i32 %t1725, i32 %t1726, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t1728 = add i32 0, 0
  call i32 @putchar(i32 76)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 95)
  %t1729 = add i32 0, 0
  %t1730 = load i32, ptr %s0
  %t1731 = load i32, ptr %s4
  %t1732 = call i32 @dit_f2(i32 %t1730, i32 %t1731, i32 0, i32 0)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  %t1733 = add i32 0, 0
  %t1734 = load i32, ptr %s0
  %t1735 = add i32 0, 0
  %t1736 = call i32 @dit_f3(i32 %t1734, i32 %t1735, i32 0, i32 0)
  store i32 %t1736, ptr %s5
  %t1737 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t1738 = add i32 0, 0
  %t1739 = load i32, ptr %s0
  %t1740 = load i32, ptr %s5
  %t1741 = call i32 @dit_f5(i32 %t1739, i32 %t1740, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t1742 = add i32 0, 0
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
  %t1743 = add i32 0, 0
  %t1744 = load i32, ptr %s0
  %t1745 = add i32 0, 0
  %t1746 = call i32 @dit_f3(i32 %t1744, i32 %t1745, i32 0, i32 0)
  store i32 %t1746, ptr %s6
  %t1747 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t1748 = add i32 0, 0
  %t1749 = load i32, ptr %s0
  %t1750 = load i32, ptr %s6
  %t1751 = call i32 @dit_f5(i32 %t1749, i32 %t1750, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t1752 = add i32 0, 0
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
  %t1753 = add i32 0, 0
  %t1754 = load i32, ptr %s0
  %t1755 = load i32, ptr %s5
  %t1756 = call i32 @dit_f5(i32 %t1754, i32 %t1755, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 45)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 10)
  %t1757 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  %t1758 = add i32 0, 0
  %t1759 = load i32, ptr %s0
  %t1760 = load i32, ptr %s6
  %t1761 = call i32 @dit_f5(i32 %t1759, i32 %t1760, i32 0, i32 0)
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
  %t1762 = add i32 0, 0
  %t1763 = load i32, ptr %s0
  %t1764 = load i32, ptr %s4
  %t1765 = call i32 @dit_f2(i32 %t1763, i32 %t1764, i32 0, i32 0)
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
  %t1766 = add i32 0, 0
  %t1767 = load i32, ptr %s0
  %t1768 = load i32, ptr %s4
  %t1769 = call i32 @dit_f2(i32 %t1767, i32 %t1768, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t1770 = add i32 0, 0
  call i32 @putchar(i32 76)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 95)
  %t1771 = add i32 0, 0
  %t1772 = load i32, ptr %s0
  %t1773 = load i32, ptr %s4
  %t1774 = call i32 @dit_f2(i32 %t1772, i32 %t1773, i32 0, i32 0)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  %t1775 = add i32 0, 0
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
  %t1776 = add i32 0, 0
  %t1777 = load i32, ptr %s0
  %t1778 = load i32, ptr %s5
  %t1779 = call i32 @dit_f5(i32 %t1777, i32 %t1778, i32 0, i32 0)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t1780 = add i32 0, 0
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
  %t1781 = add i32 0, 0
  %t1782 = load i32, ptr %s0
  %t1783 = load i32, ptr %s4
  %t1784 = call i32 @dit_f2(i32 %t1782, i32 %t1783, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t1785 = add i32 0, 0
  call i32 @putchar(i32 76)
  call i32 @putchar(i32 119)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 95)
  %t1786 = add i32 0, 0
  %t1787 = load i32, ptr %s0
  %t1788 = load i32, ptr %s4
  %t1789 = call i32 @dit_f2(i32 %t1787, i32 %t1788, i32 0, i32 0)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  %t1790 = add i32 0, 0
  %t1791 = load i32, ptr %s0
  %t1792 = add i32 0, 4
  %t1793 = add i32 %t1791, 4
  %t1794 = call ptr @dit_ptr(i32 %t1793)
  store i32 %t1792, ptr %t1794, !tbaa !2
  %t1795 = add i32 0, 0
  %t1796 = load i32, ptr %s0
  %t1797 = load i32, ptr %s4
  %t1798 = add i32 %t1796, 5
  %t1799 = call ptr @dit_ptr(i32 %t1798)
  store i32 %t1797, ptr %t1799, !tbaa !2
  %t1800 = add i32 0, 0
  %t1801 = load i32, ptr %s0
  %t1802 = add i32 0, 0
  %t1803 = call i32 @dit_f3(i32 %t1801, i32 %t1802, i32 0, i32 0)
  store i32 %t1803, ptr %s3
  %t1804 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t1805 = add i32 0, 0
  %t1806 = load i32, ptr %s0
  %t1807 = load i32, ptr %s3
  %t1808 = call i32 @dit_f5(i32 %t1806, i32 %t1807, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t1809 = add i32 0, 0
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
  %t1810 = add i32 0, 0
  %t1811 = load i32, ptr %s3
  br label %Lend_1696
Lelse_1696:
  %t1812 = load i32, ptr %s2
  %t1813 = add i32 0, 82
  %t1814 = icmp eq i32 %t1812, %t1813
  %t1815 = zext i1 %t1814 to i32
  %t1816 = icmp ne i32 %t1815, 0
  br i1 %t1816, label %Lthen_1816, label %Lelse_1816
Lthen_1816:
  %t1817 = load i32, ptr %s0
  %t1818 = add i32 %t1817, 7
  %t1819 = call ptr @dit_ptr(i32 %t1818)
  %t1820 = load i32, ptr %t1819, !tbaa !2
  %t1821 = add i32 0, 2
  %t1822 = sdiv i32 %t1820, %t1821
  %t1823 = load i32, ptr %s0
  %t1824 = add i32 %t1823, 7
  %t1825 = call ptr @dit_ptr(i32 %t1824)
  %t1826 = load i32, ptr %t1825, !tbaa !2
  %t1827 = add i32 0, 2
  %t1828 = sdiv i32 %t1826, %t1827
  %t1829 = add i32 0, 2
  %t1830 = sdiv i32 %t1828, %t1829
  %t1831 = add i32 0, 2
  %t1832 = mul i32 %t1830, %t1831
  %t1833 = sub i32 %t1822, %t1832
  %t1834 = add i32 0, 0
  %t1835 = icmp eq i32 %t1833, %t1834
  %t1836 = zext i1 %t1835 to i32
  %t1837 = icmp ne i32 %t1836, 0
  br i1 %t1837, label %Lthen_1837, label %Lelse_1837
Lthen_1837:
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
  %t1838 = add i32 0, 0
  %t1839 = add i32 0, -1
  %t1840 = call i32 @dit_alloc(i32 %t1839)
  %t1841 = add i32 0, 0
  br label %Lend_1837
Lelse_1837:
  %t1842 = add i32 0, 0
  br label %Lend_1837
Lend_1837:
  %t1843 = phi i32 [ %t1841, %Lthen_1837 ], [ %t1842, %Lelse_1837 ]
  %t1844 = load i32, ptr %s0
  %t1845 = add i32 0, 0
  %t1846 = call i32 @dit_f3(i32 %t1844, i32 %t1845, i32 0, i32 0)
  store i32 %t1846, ptr %s6
  %t1847 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t1848 = add i32 0, 0
  %t1849 = load i32, ptr %s0
  %t1850 = load i32, ptr %s6
  %t1851 = call i32 @dit_f5(i32 %t1849, i32 %t1850, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t1852 = add i32 0, 0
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
  %t1853 = add i32 0, 0
  %t1854 = add i32 0, 0
  store i32 %t1854, ptr %s7
  %t1855 = add i32 0, 0
  %t1856 = load i32, ptr %s0
  %t1857 = add i32 0, 0
  %t1858 = call i32 @dit_f4(i32 %t1856, i32 %t1857, i32 0, i32 0)
  store i32 %t1858, ptr %s4
  %t1859 = add i32 0, 0
  %t1860 = load i32, ptr %s0
  %t1861 = add i32 0, 0
  %t1862 = call i32 @dit_f4(i32 %t1860, i32 %t1861, i32 0, i32 0)
  store i32 %t1862, ptr %s4
  %t1863 = add i32 0, 0
  br label %Lwc_1864
Lwc_1864:
  %t1865 = load i32, ptr %s4
  %t1866 = add i32 0, 34
  %t1867 = icmp ne i32 %t1865, %t1866
  %t1868 = zext i1 %t1867 to i32
  %t1869 = icmp ne i32 %t1868, 0
  br i1 %t1869, label %Lwb_1864, label %Lwe_1864
Lwb_1864:
  %t1870 = load i32, ptr %s4
  %t1871 = add i32 0, 92
  %t1872 = icmp eq i32 %t1870, %t1871
  %t1873 = zext i1 %t1872 to i32
  %t1874 = icmp ne i32 %t1873, 0
  br i1 %t1874, label %Lthen_1874, label %Lelse_1874
Lthen_1874:
  %t1875 = load i32, ptr %s0
  %t1876 = add i32 0, 0
  %t1877 = call i32 @dit_f4(i32 %t1875, i32 %t1876, i32 0, i32 0)
  store i32 %t1877, ptr %s5
  %t1878 = add i32 0, 0
  %t1879 = load i32, ptr %s5
  %t1880 = add i32 0, 110
  %t1881 = icmp eq i32 %t1879, %t1880
  %t1882 = zext i1 %t1881 to i32
  %t1883 = icmp ne i32 %t1882, 0
  br i1 %t1883, label %Lthen_1883, label %Lelse_1883
Lthen_1883:
  %t1884 = add i32 0, 10
  store i32 %t1884, ptr %s4
  %t1885 = add i32 0, 0
  br label %Lend_1883
Lelse_1883:
  %t1886 = load i32, ptr %s5
  %t1887 = add i32 0, 116
  %t1888 = icmp eq i32 %t1886, %t1887
  %t1889 = zext i1 %t1888 to i32
  %t1890 = icmp ne i32 %t1889, 0
  br i1 %t1890, label %Lthen_1890, label %Lelse_1890
Lthen_1890:
  %t1891 = add i32 0, 9
  store i32 %t1891, ptr %s4
  %t1892 = add i32 0, 0
  br label %Lend_1890
Lelse_1890:
  %t1893 = load i32, ptr %s5
  store i32 %t1893, ptr %s4
  %t1894 = add i32 0, 0
  br label %Lend_1890
Lend_1890:
  %t1895 = phi i32 [ %t1892, %Lthen_1890 ], [ %t1894, %Lelse_1890 ]
  br label %Lend_1883
Lend_1883:
  %t1896 = phi i32 [ %t1885, %Lthen_1883 ], [ %t1895, %Lend_1890 ]
  br label %Lend_1874
Lelse_1874:
  %t1897 = load i32, ptr %s4
  store i32 %t1897, ptr %s4
  %t1898 = add i32 0, 0
  br label %Lend_1874
Lend_1874:
  %t1899 = phi i32 [ %t1896, %Lend_1883 ], [ %t1898, %Lelse_1874 ]
  %t1900 = load i32, ptr %s7
  %t1901 = add i32 0, 255
  %t1902 = icmp slt i32 %t1900, %t1901
  %t1903 = zext i1 %t1902 to i32
  %t1904 = icmp ne i32 %t1903, 0
  br i1 %t1904, label %Lthen_1904, label %Lelse_1904
Lthen_1904:
  %t1905 = load i32, ptr %s0
  %t1906 = add i32 0, 0
  %t1907 = call i32 @dit_f3(i32 %t1905, i32 %t1906, i32 0, i32 0)
  store i32 %t1907, ptr %s5
  %t1908 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t1909 = add i32 0, 0
  %t1910 = load i32, ptr %s0
  %t1911 = load i32, ptr %s5
  %t1912 = call i32 @dit_f5(i32 %t1910, i32 %t1911, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t1913 = add i32 0, 0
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
  %t1914 = add i32 0, 0
  %t1915 = load i32, ptr %s0
  %t1916 = load i32, ptr %s6
  %t1917 = call i32 @dit_f5(i32 %t1915, i32 %t1916, i32 0, i32 0)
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
  %t1918 = add i32 0, 0
  %t1919 = load i32, ptr %s0
  %t1920 = load i32, ptr %s7
  %t1921 = call i32 @dit_f2(i32 %t1919, i32 %t1920, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t1922 = add i32 0, 0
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
  %t1923 = add i32 0, 0
  %t1924 = load i32, ptr %s0
  %t1925 = load i32, ptr %s4
  %t1926 = call i32 @dit_f2(i32 %t1924, i32 %t1925, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  %t1927 = add i32 0, 0
  %t1928 = load i32, ptr %s0
  %t1929 = load i32, ptr %s5
  %t1930 = call i32 @dit_f5(i32 %t1928, i32 %t1929, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t1931 = add i32 0, 0
  %t1932 = load i32, ptr %s7
  %t1933 = add i32 0, 1
  %t1934 = add i32 %t1932, %t1933
  store i32 %t1934, ptr %s7
  %t1935 = add i32 0, 0
  %t1936 = add i32 0, 0
  br label %Lend_1904
Lelse_1904:
  %t1937 = add i32 0, 0
  br label %Lend_1904
Lend_1904:
  %t1938 = phi i32 [ %t1936, %Lthen_1904 ], [ %t1937, %Lelse_1904 ]
  %t1939 = load i32, ptr %s0
  %t1940 = add i32 0, 0
  %t1941 = call i32 @dit_f4(i32 %t1939, i32 %t1940, i32 0, i32 0)
  store i32 %t1941, ptr %s4
  %t1942 = add i32 0, 0
  br label %Lwc_1864
Lwe_1864:
  %t1943 = add i32 0, 0
  %t1944 = load i32, ptr %s0
  %t1945 = add i32 0, 0
  %t1946 = call i32 @dit_f3(i32 %t1944, i32 %t1945, i32 0, i32 0)
  store i32 %t1946, ptr %s5
  %t1947 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t1948 = add i32 0, 0
  %t1949 = load i32, ptr %s0
  %t1950 = load i32, ptr %s5
  %t1951 = call i32 @dit_f5(i32 %t1949, i32 %t1950, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t1952 = add i32 0, 0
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
  %t1953 = add i32 0, 0
  %t1954 = load i32, ptr %s0
  %t1955 = load i32, ptr %s6
  %t1956 = call i32 @dit_f5(i32 %t1954, i32 %t1955, i32 0, i32 0)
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
  %t1957 = add i32 0, 0
  %t1958 = load i32, ptr %s0
  %t1959 = load i32, ptr %s7
  %t1960 = call i32 @dit_f2(i32 %t1958, i32 %t1959, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t1961 = add i32 0, 0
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
  %t1962 = add i32 0, 0
  %t1963 = load i32, ptr %s0
  %t1964 = load i32, ptr %s5
  %t1965 = call i32 @dit_f5(i32 %t1963, i32 %t1964, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t1966 = add i32 0, 0
  %t1967 = load i32, ptr %s0
  %t1968 = add i32 0, 0
  %t1969 = call i32 @dit_f3(i32 %t1967, i32 %t1968, i32 0, i32 0)
  store i32 %t1969, ptr %s4
  %t1970 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t1971 = add i32 0, 0
  %t1972 = load i32, ptr %s0
  %t1973 = load i32, ptr %s4
  %t1974 = call i32 @dit_f5(i32 %t1972, i32 %t1973, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t1975 = add i32 0, 0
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
  %t1976 = add i32 0, 0
  %t1977 = load i32, ptr %s0
  %t1978 = load i32, ptr %s6
  %t1979 = call i32 @dit_f5(i32 %t1977, i32 %t1978, i32 0, i32 0)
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
  %t1980 = add i32 0, 0
  %t1981 = load i32, ptr %s0
  %t1982 = add i32 0, 0
  %t1983 = call i32 @dit_f3(i32 %t1981, i32 %t1982, i32 0, i32 0)
  store i32 %t1983, ptr %s5
  %t1984 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t1985 = add i32 0, 0
  %t1986 = load i32, ptr %s0
  %t1987 = load i32, ptr %s5
  %t1988 = call i32 @dit_f5(i32 %t1986, i32 %t1987, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t1989 = add i32 0, 0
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
  %t1990 = add i32 0, 0
  %t1991 = load i32, ptr %s0
  %t1992 = load i32, ptr %s4
  %t1993 = call i32 @dit_f5(i32 %t1991, i32 %t1992, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 10)
  %t1994 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  %t1995 = add i32 0, 0
  %t1996 = load i32, ptr %s0
  %t1997 = load i32, ptr %s5
  %t1998 = call i32 @dit_f5(i32 %t1996, i32 %t1997, i32 0, i32 0)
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
  %t1999 = add i32 0, 0
  %t2000 = load i32, ptr %s0
  %t2001 = load i32, ptr %s5
  %t2002 = call i32 @dit_f2(i32 %t2000, i32 %t2001, i32 0, i32 0)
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
  %t2003 = add i32 0, 0
  %t2004 = load i32, ptr %s0
  %t2005 = load i32, ptr %s5
  %t2006 = call i32 @dit_f2(i32 %t2004, i32 %t2005, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t2007 = add i32 0, 0
  call i32 @putchar(i32 76)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 95)
  %t2008 = add i32 0, 0
  %t2009 = load i32, ptr %s0
  %t2010 = load i32, ptr %s5
  %t2011 = call i32 @dit_f2(i32 %t2009, i32 %t2010, i32 0, i32 0)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  %t2012 = add i32 0, 0
  %t2013 = load i32, ptr %s0
  %t2014 = add i32 0, 0
  %t2015 = call i32 @dit_f3(i32 %t2013, i32 %t2014, i32 0, i32 0)
  store i32 %t2015, ptr %s6
  %t2016 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t2017 = add i32 0, 0
  %t2018 = load i32, ptr %s0
  %t2019 = load i32, ptr %s6
  %t2020 = call i32 @dit_f5(i32 %t2018, i32 %t2019, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t2021 = add i32 0, 0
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
  %t2022 = add i32 0, 0
  %t2023 = load i32, ptr %s0
  %t2024 = load i32, ptr %s4
  %t2025 = call i32 @dit_f5(i32 %t2023, i32 %t2024, i32 0, i32 0)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t2026 = add i32 0, 0
  %t2027 = load i32, ptr %s0
  %t2028 = add i32 0, 0
  %t2029 = call i32 @dit_f3(i32 %t2027, i32 %t2028, i32 0, i32 0)
  store i32 %t2029, ptr %s7
  %t2030 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t2031 = add i32 0, 0
  %t2032 = load i32, ptr %s0
  %t2033 = load i32, ptr %s7
  %t2034 = call i32 @dit_f5(i32 %t2032, i32 %t2033, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t2035 = add i32 0, 0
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
  %t2036 = add i32 0, 0
  %t2037 = load i32, ptr %s0
  %t2038 = load i32, ptr %s6
  %t2039 = call i32 @dit_f5(i32 %t2037, i32 %t2038, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 45)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 10)
  %t2040 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  %t2041 = add i32 0, 0
  %t2042 = load i32, ptr %s0
  %t2043 = load i32, ptr %s7
  %t2044 = call i32 @dit_f5(i32 %t2042, i32 %t2043, i32 0, i32 0)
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
  %t2045 = add i32 0, 0
  %t2046 = load i32, ptr %s0
  %t2047 = load i32, ptr %s5
  %t2048 = call i32 @dit_f2(i32 %t2046, i32 %t2047, i32 0, i32 0)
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
  %t2049 = add i32 0, 0
  %t2050 = load i32, ptr %s0
  %t2051 = load i32, ptr %s5
  %t2052 = call i32 @dit_f2(i32 %t2050, i32 %t2051, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t2053 = add i32 0, 0
  call i32 @putchar(i32 76)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 95)
  %t2054 = add i32 0, 0
  %t2055 = load i32, ptr %s0
  %t2056 = load i32, ptr %s5
  %t2057 = call i32 @dit_f2(i32 %t2055, i32 %t2056, i32 0, i32 0)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  %t2058 = add i32 0, 0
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
  %t2059 = add i32 0, 0
  %t2060 = load i32, ptr %s0
  %t2061 = load i32, ptr %s6
  %t2062 = call i32 @dit_f5(i32 %t2060, i32 %t2061, i32 0, i32 0)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t2063 = add i32 0, 0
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
  %t2064 = add i32 0, 0
  %t2065 = load i32, ptr %s0
  %t2066 = load i32, ptr %s5
  %t2067 = call i32 @dit_f2(i32 %t2065, i32 %t2066, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t2068 = add i32 0, 0
  call i32 @putchar(i32 76)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 95)
  %t2069 = add i32 0, 0
  %t2070 = load i32, ptr %s0
  %t2071 = load i32, ptr %s5
  %t2072 = call i32 @dit_f2(i32 %t2070, i32 %t2071, i32 0, i32 0)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  %t2073 = add i32 0, 0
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
  %t2074 = add i32 0, 0
  %t2075 = load i32, ptr %s0
  %t2076 = load i32, ptr %s4
  %t2077 = call i32 @dit_f5(i32 %t2075, i32 %t2076, i32 0, i32 0)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t2078 = add i32 0, 0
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
  %t2079 = add i32 0, 0
  %t2080 = load i32, ptr %s0
  %t2081 = load i32, ptr %s5
  %t2082 = call i32 @dit_f2(i32 %t2080, i32 %t2081, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t2083 = add i32 0, 0
  call i32 @putchar(i32 76)
  call i32 @putchar(i32 119)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 95)
  %t2084 = add i32 0, 0
  %t2085 = load i32, ptr %s0
  %t2086 = load i32, ptr %s5
  %t2087 = call i32 @dit_f2(i32 %t2085, i32 %t2086, i32 0, i32 0)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  %t2088 = add i32 0, 0
  %t2089 = load i32, ptr %s0
  %t2090 = add i32 0, 4
  %t2091 = add i32 %t2089, 4
  %t2092 = call ptr @dit_ptr(i32 %t2091)
  store i32 %t2090, ptr %t2092, !tbaa !2
  %t2093 = add i32 0, 0
  %t2094 = load i32, ptr %s0
  %t2095 = load i32, ptr %s5
  %t2096 = add i32 %t2094, 5
  %t2097 = call ptr @dit_ptr(i32 %t2096)
  store i32 %t2095, ptr %t2097, !tbaa !2
  %t2098 = add i32 0, 0
  %t2099 = load i32, ptr %s0
  %t2100 = add i32 0, 0
  %t2101 = call i32 @dit_f3(i32 %t2099, i32 %t2100, i32 0, i32 0)
  store i32 %t2101, ptr %s3
  %t2102 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t2103 = add i32 0, 0
  %t2104 = load i32, ptr %s0
  %t2105 = load i32, ptr %s3
  %t2106 = call i32 @dit_f5(i32 %t2104, i32 %t2105, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t2107 = add i32 0, 0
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
  %t2108 = add i32 0, 0
  %t2109 = load i32, ptr %s3
  br label %Lend_1816
Lelse_1816:
  %t2110 = load i32, ptr %s2
  %t2111 = add i32 0, 79
  %t2112 = icmp eq i32 %t2110, %t2111
  %t2113 = zext i1 %t2112 to i32
  %t2114 = icmp ne i32 %t2113, 0
  br i1 %t2114, label %Lthen_2114, label %Lelse_2114
Lthen_2114:
  %t2115 = load i32, ptr %s0
  %t2116 = add i32 %t2115, 7
  %t2117 = call ptr @dit_ptr(i32 %t2116)
  %t2118 = load i32, ptr %t2117, !tbaa !2
  %t2119 = add i32 0, 2
  %t2120 = sdiv i32 %t2118, %t2119
  %t2121 = load i32, ptr %s0
  %t2122 = add i32 %t2121, 7
  %t2123 = call ptr @dit_ptr(i32 %t2122)
  %t2124 = load i32, ptr %t2123, !tbaa !2
  %t2125 = add i32 0, 2
  %t2126 = sdiv i32 %t2124, %t2125
  %t2127 = add i32 0, 2
  %t2128 = sdiv i32 %t2126, %t2127
  %t2129 = add i32 0, 2
  %t2130 = mul i32 %t2128, %t2129
  %t2131 = sub i32 %t2120, %t2130
  %t2132 = add i32 0, 0
  %t2133 = icmp eq i32 %t2131, %t2132
  %t2134 = zext i1 %t2133 to i32
  %t2135 = icmp ne i32 %t2134, 0
  br i1 %t2135, label %Lthen_2135, label %Lelse_2135
Lthen_2135:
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
  %t2136 = add i32 0, 0
  %t2137 = add i32 0, -1
  %t2138 = call i32 @dit_alloc(i32 %t2137)
  %t2139 = add i32 0, 0
  br label %Lend_2135
Lelse_2135:
  %t2140 = add i32 0, 0
  br label %Lend_2135
Lend_2135:
  %t2141 = phi i32 [ %t2139, %Lthen_2135 ], [ %t2140, %Lelse_2135 ]
  %t2142 = load i32, ptr %s0
  %t2143 = add i32 0, 0
  %t2144 = call i32 @dit_f3(i32 %t2142, i32 %t2143, i32 0, i32 0)
  store i32 %t2144, ptr %s6
  %t2145 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t2146 = add i32 0, 0
  %t2147 = load i32, ptr %s0
  %t2148 = load i32, ptr %s6
  %t2149 = call i32 @dit_f5(i32 %t2147, i32 %t2148, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t2150 = add i32 0, 0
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
  %t2151 = add i32 0, 0
  %t2152 = add i32 0, 0
  store i32 %t2152, ptr %s7
  %t2153 = add i32 0, 0
  %t2154 = load i32, ptr %s0
  %t2155 = add i32 0, 0
  %t2156 = call i32 @dit_f4(i32 %t2154, i32 %t2155, i32 0, i32 0)
  store i32 %t2156, ptr %s4
  %t2157 = add i32 0, 0
  %t2158 = load i32, ptr %s0
  %t2159 = add i32 0, 0
  %t2160 = call i32 @dit_f4(i32 %t2158, i32 %t2159, i32 0, i32 0)
  store i32 %t2160, ptr %s4
  %t2161 = add i32 0, 0
  br label %Lwc_2162
Lwc_2162:
  %t2163 = load i32, ptr %s4
  %t2164 = add i32 0, 34
  %t2165 = icmp ne i32 %t2163, %t2164
  %t2166 = zext i1 %t2165 to i32
  %t2167 = icmp ne i32 %t2166, 0
  br i1 %t2167, label %Lwb_2162, label %Lwe_2162
Lwb_2162:
  %t2168 = load i32, ptr %s4
  %t2169 = add i32 0, 92
  %t2170 = icmp eq i32 %t2168, %t2169
  %t2171 = zext i1 %t2170 to i32
  %t2172 = icmp ne i32 %t2171, 0
  br i1 %t2172, label %Lthen_2172, label %Lelse_2172
Lthen_2172:
  %t2173 = load i32, ptr %s0
  %t2174 = add i32 0, 0
  %t2175 = call i32 @dit_f4(i32 %t2173, i32 %t2174, i32 0, i32 0)
  store i32 %t2175, ptr %s5
  %t2176 = add i32 0, 0
  %t2177 = load i32, ptr %s5
  %t2178 = add i32 0, 110
  %t2179 = icmp eq i32 %t2177, %t2178
  %t2180 = zext i1 %t2179 to i32
  %t2181 = icmp ne i32 %t2180, 0
  br i1 %t2181, label %Lthen_2181, label %Lelse_2181
Lthen_2181:
  %t2182 = add i32 0, 10
  store i32 %t2182, ptr %s4
  %t2183 = add i32 0, 0
  br label %Lend_2181
Lelse_2181:
  %t2184 = load i32, ptr %s5
  %t2185 = add i32 0, 116
  %t2186 = icmp eq i32 %t2184, %t2185
  %t2187 = zext i1 %t2186 to i32
  %t2188 = icmp ne i32 %t2187, 0
  br i1 %t2188, label %Lthen_2188, label %Lelse_2188
Lthen_2188:
  %t2189 = add i32 0, 9
  store i32 %t2189, ptr %s4
  %t2190 = add i32 0, 0
  br label %Lend_2188
Lelse_2188:
  %t2191 = load i32, ptr %s5
  store i32 %t2191, ptr %s4
  %t2192 = add i32 0, 0
  br label %Lend_2188
Lend_2188:
  %t2193 = phi i32 [ %t2190, %Lthen_2188 ], [ %t2192, %Lelse_2188 ]
  br label %Lend_2181
Lend_2181:
  %t2194 = phi i32 [ %t2183, %Lthen_2181 ], [ %t2193, %Lend_2188 ]
  br label %Lend_2172
Lelse_2172:
  %t2195 = load i32, ptr %s4
  store i32 %t2195, ptr %s4
  %t2196 = add i32 0, 0
  br label %Lend_2172
Lend_2172:
  %t2197 = phi i32 [ %t2194, %Lend_2181 ], [ %t2196, %Lelse_2172 ]
  %t2198 = load i32, ptr %s7
  %t2199 = add i32 0, 255
  %t2200 = icmp slt i32 %t2198, %t2199
  %t2201 = zext i1 %t2200 to i32
  %t2202 = icmp ne i32 %t2201, 0
  br i1 %t2202, label %Lthen_2202, label %Lelse_2202
Lthen_2202:
  %t2203 = load i32, ptr %s0
  %t2204 = add i32 0, 0
  %t2205 = call i32 @dit_f3(i32 %t2203, i32 %t2204, i32 0, i32 0)
  store i32 %t2205, ptr %s5
  %t2206 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t2207 = add i32 0, 0
  %t2208 = load i32, ptr %s0
  %t2209 = load i32, ptr %s5
  %t2210 = call i32 @dit_f5(i32 %t2208, i32 %t2209, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t2211 = add i32 0, 0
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
  %t2212 = add i32 0, 0
  %t2213 = load i32, ptr %s0
  %t2214 = load i32, ptr %s6
  %t2215 = call i32 @dit_f5(i32 %t2213, i32 %t2214, i32 0, i32 0)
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
  %t2216 = add i32 0, 0
  %t2217 = load i32, ptr %s0
  %t2218 = load i32, ptr %s7
  %t2219 = call i32 @dit_f2(i32 %t2217, i32 %t2218, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t2220 = add i32 0, 0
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
  %t2221 = add i32 0, 0
  %t2222 = load i32, ptr %s0
  %t2223 = load i32, ptr %s4
  %t2224 = call i32 @dit_f2(i32 %t2222, i32 %t2223, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  %t2225 = add i32 0, 0
  %t2226 = load i32, ptr %s0
  %t2227 = load i32, ptr %s5
  %t2228 = call i32 @dit_f5(i32 %t2226, i32 %t2227, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t2229 = add i32 0, 0
  %t2230 = load i32, ptr %s7
  %t2231 = add i32 0, 1
  %t2232 = add i32 %t2230, %t2231
  store i32 %t2232, ptr %s7
  %t2233 = add i32 0, 0
  %t2234 = add i32 0, 0
  br label %Lend_2202
Lelse_2202:
  %t2235 = add i32 0, 0
  br label %Lend_2202
Lend_2202:
  %t2236 = phi i32 [ %t2234, %Lthen_2202 ], [ %t2235, %Lelse_2202 ]
  %t2237 = load i32, ptr %s0
  %t2238 = add i32 0, 0
  %t2239 = call i32 @dit_f4(i32 %t2237, i32 %t2238, i32 0, i32 0)
  store i32 %t2239, ptr %s4
  %t2240 = add i32 0, 0
  br label %Lwc_2162
Lwe_2162:
  %t2241 = add i32 0, 0
  %t2242 = load i32, ptr %s0
  %t2243 = add i32 0, 0
  %t2244 = call i32 @dit_f3(i32 %t2242, i32 %t2243, i32 0, i32 0)
  store i32 %t2244, ptr %s5
  %t2245 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t2246 = add i32 0, 0
  %t2247 = load i32, ptr %s0
  %t2248 = load i32, ptr %s5
  %t2249 = call i32 @dit_f5(i32 %t2247, i32 %t2248, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t2250 = add i32 0, 0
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
  %t2251 = add i32 0, 0
  %t2252 = load i32, ptr %s0
  %t2253 = load i32, ptr %s6
  %t2254 = call i32 @dit_f5(i32 %t2252, i32 %t2253, i32 0, i32 0)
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
  %t2255 = add i32 0, 0
  %t2256 = load i32, ptr %s0
  %t2257 = load i32, ptr %s7
  %t2258 = call i32 @dit_f2(i32 %t2256, i32 %t2257, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t2259 = add i32 0, 0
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
  %t2260 = add i32 0, 0
  %t2261 = load i32, ptr %s0
  %t2262 = load i32, ptr %s5
  %t2263 = call i32 @dit_f5(i32 %t2261, i32 %t2262, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t2264 = add i32 0, 0
  br label %Lwc_2265
Lwc_2265:
  %t2266 = load i32, ptr %s0
  %t2267 = add i32 %t2266, 1
  %t2268 = call ptr @dit_ptr(i32 %t2267)
  %t2269 = load i32, ptr %t2268, !tbaa !2
  %t2270 = load i32, ptr %s0
  %t2271 = add i32 %t2270, 2
  %t2272 = call ptr @dit_ptr(i32 %t2271)
  %t2273 = load i32, ptr %t2272, !tbaa !2
  %t2274 = icmp slt i32 %t2269, %t2273
  %t2275 = zext i1 %t2274 to i32
  %t2276 = icmp ne i32 %t2275, 0
  br i1 %t2276, label %Lthen_2276, label %Lelse_2276
Lthen_2276:
  %t2277 = load i32, ptr %s0
  %t2278 = call ptr @dit_ptr(i32 %t2277)
  %t2279 = load i32, ptr %t2278, !tbaa !2
  %t2280 = load i32, ptr %s0
  %t2281 = add i32 %t2280, 1
  %t2282 = call ptr @dit_ptr(i32 %t2281)
  %t2283 = load i32, ptr %t2282, !tbaa !2
  %t2284 = add i32 %t2279, 2
  %t2285 = call ptr @dit_ptr(i32 %t2284)
  %t2286 = load i32, ptr %t2285, !tbaa !2
  %t2287 = add i32 %t2286, %t2283
  %t2288 = call ptr @dit_ptr(i32 %t2287)
  %t2289 = load i32, ptr %t2288, !tbaa !2
  %t2290 = add i32 0, 32
  %t2291 = icmp eq i32 %t2289, %t2290
  %t2292 = zext i1 %t2291 to i32
  br label %Lend_2276
Lelse_2276:
  %t2293 = add i32 0, 0
  %t2294 = add i32 0, 1
  %t2295 = icmp eq i32 %t2293, %t2294
  %t2296 = zext i1 %t2295 to i32
  br label %Lend_2276
Lend_2276:
  %t2297 = phi i32 [ %t2292, %Lthen_2276 ], [ %t2296, %Lelse_2276 ]
  %t2298 = icmp ne i32 %t2297, 0
  br i1 %t2298, label %Lwb_2265, label %Lwe_2265
Lwb_2265:
  %t2299 = load i32, ptr %s0
  %t2300 = load i32, ptr %s0
  %t2301 = add i32 %t2300, 1
  %t2302 = call ptr @dit_ptr(i32 %t2301)
  %t2303 = load i32, ptr %t2302, !tbaa !2
  %t2304 = add i32 0, 1
  %t2305 = add i32 %t2303, %t2304
  %t2306 = add i32 %t2299, 1
  %t2307 = call ptr @dit_ptr(i32 %t2306)
  store i32 %t2305, ptr %t2307, !tbaa !2
  %t2308 = add i32 0, 0
  br label %Lwc_2265
Lwe_2265:
  %t2309 = add i32 0, 0
  %t2310 = load i32, ptr %s0
  %t2311 = add i32 0, 0
  %t2312 = call i32 @dit_f3(i32 %t2310, i32 %t2311, i32 0, i32 0)
  store i32 %t2312, ptr %s4
  %t2313 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t2314 = add i32 0, 0
  %t2315 = load i32, ptr %s0
  %t2316 = load i32, ptr %s4
  %t2317 = call i32 @dit_f5(i32 %t2315, i32 %t2316, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t2318 = add i32 0, 0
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
  %t2319 = add i32 0, 0
  %t2320 = load i32, ptr %s0
  %t2321 = load i32, ptr %s6
  %t2322 = call i32 @dit_f5(i32 %t2320, i32 %t2321, i32 0, i32 0)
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
  %t2323 = add i32 0, 0
  %t2324 = load i32, ptr %s0
  %t2325 = add i32 0, 0
  %t2326 = call i32 @dit_f3(i32 %t2324, i32 %t2325, i32 0, i32 0)
  store i32 %t2326, ptr %s5
  %t2327 = add i32 0, 0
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
  %t2328 = add i32 0, 0
  %t2329 = load i32, ptr %s0
  %t2330 = load i32, ptr %s5
  %t2331 = call i32 @dit_f2(i32 %t2329, i32 %t2330, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t2332 = add i32 0, 0
  call i32 @putchar(i32 76)
  call i32 @putchar(i32 119)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 95)
  %t2333 = add i32 0, 0
  %t2334 = load i32, ptr %s0
  %t2335 = load i32, ptr %s5
  %t2336 = call i32 @dit_f2(i32 %t2334, i32 %t2335, i32 0, i32 0)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  %t2337 = add i32 0, 0
  %t2338 = load i32, ptr %s0
  %t2339 = add i32 0, 0
  %t2340 = call i32 @dit_f3(i32 %t2338, i32 %t2339, i32 0, i32 0)
  store i32 %t2340, ptr %s6
  %t2341 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t2342 = add i32 0, 0
  %t2343 = load i32, ptr %s0
  %t2344 = load i32, ptr %s6
  %t2345 = call i32 @dit_f5(i32 %t2343, i32 %t2344, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t2346 = add i32 0, 0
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
  %t2347 = add i32 0, 0
  %t2348 = load i32, ptr %s0
  %t2349 = load i32, ptr %s4
  %t2350 = call i32 @dit_f5(i32 %t2348, i32 %t2349, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 10)
  %t2351 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  %t2352 = add i32 0, 0
  %t2353 = load i32, ptr %s0
  %t2354 = load i32, ptr %s6
  %t2355 = call i32 @dit_f5(i32 %t2353, i32 %t2354, i32 0, i32 0)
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
  %t2356 = add i32 0, 0
  %t2357 = load i32, ptr %s0
  %t2358 = load i32, ptr %s5
  %t2359 = call i32 @dit_f2(i32 %t2357, i32 %t2358, i32 0, i32 0)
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
  %t2360 = add i32 0, 0
  %t2361 = load i32, ptr %s0
  %t2362 = load i32, ptr %s5
  %t2363 = call i32 @dit_f2(i32 %t2361, i32 %t2362, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t2364 = add i32 0, 0
  call i32 @putchar(i32 76)
  call i32 @putchar(i32 119)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 95)
  %t2365 = add i32 0, 0
  %t2366 = load i32, ptr %s0
  %t2367 = load i32, ptr %s5
  %t2368 = call i32 @dit_f2(i32 %t2366, i32 %t2367, i32 0, i32 0)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  %t2369 = add i32 0, 0
  %t2370 = load i32, ptr %s0
  %t2371 = add i32 0, 0
  %t2372 = call i32 @dit_f4(i32 %t2370, i32 %t2371, i32 0, i32 0)
  store i32 %t2372, ptr %s6
  %t2373 = add i32 0, 0
  %t2374 = load i32, ptr %s0
  %t2375 = add i32 0, 0
  %t2376 = call i32 @dit_f4(i32 %t2374, i32 %t2375, i32 0, i32 0)
  store i32 %t2376, ptr %s6
  %t2377 = add i32 0, 0
  br label %Lwc_2378
Lwc_2378:
  %t2379 = load i32, ptr %s6
  %t2380 = add i32 0, 34
  %t2381 = icmp ne i32 %t2379, %t2380
  %t2382 = zext i1 %t2381 to i32
  %t2383 = icmp ne i32 %t2382, 0
  br i1 %t2383, label %Lwb_2378, label %Lwe_2378
Lwb_2378:
  %t2384 = load i32, ptr %s6
  %t2385 = add i32 0, 92
  %t2386 = icmp eq i32 %t2384, %t2385
  %t2387 = zext i1 %t2386 to i32
  %t2388 = icmp ne i32 %t2387, 0
  br i1 %t2388, label %Lthen_2388, label %Lelse_2388
Lthen_2388:
  %t2389 = load i32, ptr %s0
  %t2390 = add i32 0, 0
  %t2391 = call i32 @dit_f4(i32 %t2389, i32 %t2390, i32 0, i32 0)
  store i32 %t2391, ptr %s7
  %t2392 = add i32 0, 0
  %t2393 = load i32, ptr %s7
  %t2394 = add i32 0, 110
  %t2395 = icmp eq i32 %t2393, %t2394
  %t2396 = zext i1 %t2395 to i32
  %t2397 = icmp ne i32 %t2396, 0
  br i1 %t2397, label %Lthen_2397, label %Lelse_2397
Lthen_2397:
  %t2398 = add i32 0, 10
  store i32 %t2398, ptr %s6
  %t2399 = add i32 0, 0
  br label %Lend_2397
Lelse_2397:
  %t2400 = load i32, ptr %s7
  %t2401 = add i32 0, 116
  %t2402 = icmp eq i32 %t2400, %t2401
  %t2403 = zext i1 %t2402 to i32
  %t2404 = icmp ne i32 %t2403, 0
  br i1 %t2404, label %Lthen_2404, label %Lelse_2404
Lthen_2404:
  %t2405 = add i32 0, 9
  store i32 %t2405, ptr %s6
  %t2406 = add i32 0, 0
  br label %Lend_2404
Lelse_2404:
  %t2407 = load i32, ptr %s7
  store i32 %t2407, ptr %s6
  %t2408 = add i32 0, 0
  br label %Lend_2404
Lend_2404:
  %t2409 = phi i32 [ %t2406, %Lthen_2404 ], [ %t2408, %Lelse_2404 ]
  br label %Lend_2397
Lend_2397:
  %t2410 = phi i32 [ %t2399, %Lthen_2397 ], [ %t2409, %Lend_2404 ]
  br label %Lend_2388
Lelse_2388:
  %t2411 = load i32, ptr %s6
  store i32 %t2411, ptr %s6
  %t2412 = add i32 0, 0
  br label %Lend_2388
Lend_2388:
  %t2413 = phi i32 [ %t2410, %Lend_2397 ], [ %t2412, %Lelse_2388 ]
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
  %t2414 = add i32 0, 0
  %t2415 = load i32, ptr %s0
  %t2416 = load i32, ptr %s6
  %t2417 = call i32 @dit_f2(i32 %t2415, i32 %t2416, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  %t2418 = add i32 0, 0
  %t2419 = load i32, ptr %s0
  %t2420 = load i32, ptr %s4
  %t2421 = call i32 @dit_f5(i32 %t2419, i32 %t2420, i32 0, i32 0)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t2422 = add i32 0, 0
  %t2423 = load i32, ptr %s0
  %t2424 = add i32 0, 0
  %t2425 = call i32 @dit_f4(i32 %t2423, i32 %t2424, i32 0, i32 0)
  store i32 %t2425, ptr %s6
  %t2426 = add i32 0, 0
  br label %Lwc_2378
Lwe_2378:
  %t2427 = add i32 0, 0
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
  %t2428 = add i32 0, 0
  %t2429 = load i32, ptr %s0
  %t2430 = load i32, ptr %s4
  %t2431 = call i32 @dit_f5(i32 %t2429, i32 %t2430, i32 0, i32 0)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t2432 = add i32 0, 0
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
  %t2433 = add i32 0, 0
  %t2434 = load i32, ptr %s0
  %t2435 = load i32, ptr %s5
  %t2436 = call i32 @dit_f2(i32 %t2434, i32 %t2435, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t2437 = add i32 0, 0
  call i32 @putchar(i32 76)
  call i32 @putchar(i32 119)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 95)
  %t2438 = add i32 0, 0
  %t2439 = load i32, ptr %s0
  %t2440 = load i32, ptr %s5
  %t2441 = call i32 @dit_f2(i32 %t2439, i32 %t2440, i32 0, i32 0)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  %t2442 = add i32 0, 0
  %t2443 = load i32, ptr %s0
  %t2444 = add i32 0, 4
  %t2445 = add i32 %t2443, 4
  %t2446 = call ptr @dit_ptr(i32 %t2445)
  store i32 %t2444, ptr %t2446, !tbaa !2
  %t2447 = add i32 0, 0
  %t2448 = load i32, ptr %s0
  %t2449 = load i32, ptr %s5
  %t2450 = add i32 %t2448, 5
  %t2451 = call ptr @dit_ptr(i32 %t2450)
  store i32 %t2449, ptr %t2451, !tbaa !2
  %t2452 = add i32 0, 0
  %t2453 = load i32, ptr %s0
  %t2454 = add i32 0, 0
  %t2455 = call i32 @dit_f3(i32 %t2453, i32 %t2454, i32 0, i32 0)
  store i32 %t2455, ptr %s3
  %t2456 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t2457 = add i32 0, 0
  %t2458 = load i32, ptr %s0
  %t2459 = load i32, ptr %s3
  %t2460 = call i32 @dit_f5(i32 %t2458, i32 %t2459, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t2461 = add i32 0, 0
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
  %t2462 = add i32 0, 0
  %t2463 = load i32, ptr %s3
  br label %Lend_2114
Lelse_2114:
  %t2464 = load i32, ptr %s2
  %t2465 = add i32 0, 80
  %t2466 = icmp eq i32 %t2464, %t2465
  %t2467 = zext i1 %t2466 to i32
  %t2468 = icmp ne i32 %t2467, 0
  br i1 %t2468, label %Lthen_2468, label %Lelse_2468
Lthen_2468:
  %t2469 = load i32, ptr %s0
  %t2470 = add i32 %t2469, 7
  %t2471 = call ptr @dit_ptr(i32 %t2470)
  %t2472 = load i32, ptr %t2471, !tbaa !2
  %t2473 = load i32, ptr %s0
  %t2474 = add i32 %t2473, 7
  %t2475 = call ptr @dit_ptr(i32 %t2474)
  %t2476 = load i32, ptr %t2475, !tbaa !2
  %t2477 = add i32 0, 2
  %t2478 = sdiv i32 %t2476, %t2477
  %t2479 = add i32 0, 2
  %t2480 = mul i32 %t2478, %t2479
  %t2481 = sub i32 %t2472, %t2480
  %t2482 = add i32 0, 0
  %t2483 = icmp eq i32 %t2481, %t2482
  %t2484 = zext i1 %t2483 to i32
  %t2485 = icmp ne i32 %t2484, 0
  br i1 %t2485, label %Lthen_2485, label %Lelse_2485
Lthen_2485:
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
  %t2486 = add i32 0, 0
  %t2487 = add i32 0, -1
  %t2488 = call i32 @dit_alloc(i32 %t2487)
  %t2489 = add i32 0, 0
  br label %Lend_2485
Lelse_2485:
  %t2490 = add i32 0, 0
  br label %Lend_2485
Lend_2485:
  %t2491 = phi i32 [ %t2489, %Lthen_2485 ], [ %t2490, %Lelse_2485 ]
  %t2492 = load i32, ptr %s0
  %t2493 = add i32 0, 0
  %t2494 = call i32 @dit_f4(i32 %t2492, i32 %t2493, i32 0, i32 0)
  store i32 %t2494, ptr %s4
  %t2495 = add i32 0, 0
  %t2496 = load i32, ptr %s0
  %t2497 = add i32 0, 0
  %t2498 = call i32 @dit_f4(i32 %t2496, i32 %t2497, i32 0, i32 0)
  store i32 %t2498, ptr %s4
  %t2499 = add i32 0, 0
  br label %Lwc_2500
Lwc_2500:
  %t2501 = load i32, ptr %s4
  %t2502 = add i32 0, 34
  %t2503 = icmp ne i32 %t2501, %t2502
  %t2504 = zext i1 %t2503 to i32
  %t2505 = icmp ne i32 %t2504, 0
  br i1 %t2505, label %Lwb_2500, label %Lwe_2500
Lwb_2500:
  %t2506 = load i32, ptr %s4
  %t2507 = add i32 0, 92
  %t2508 = icmp eq i32 %t2506, %t2507
  %t2509 = zext i1 %t2508 to i32
  %t2510 = icmp ne i32 %t2509, 0
  br i1 %t2510, label %Lthen_2510, label %Lelse_2510
Lthen_2510:
  %t2511 = load i32, ptr %s0
  %t2512 = add i32 0, 0
  %t2513 = call i32 @dit_f4(i32 %t2511, i32 %t2512, i32 0, i32 0)
  store i32 %t2513, ptr %s5
  %t2514 = add i32 0, 0
  %t2515 = load i32, ptr %s5
  %t2516 = add i32 0, 110
  %t2517 = icmp eq i32 %t2515, %t2516
  %t2518 = zext i1 %t2517 to i32
  %t2519 = icmp ne i32 %t2518, 0
  br i1 %t2519, label %Lthen_2519, label %Lelse_2519
Lthen_2519:
  %t2520 = add i32 0, 10
  store i32 %t2520, ptr %s4
  %t2521 = add i32 0, 0
  br label %Lend_2519
Lelse_2519:
  %t2522 = load i32, ptr %s5
  %t2523 = add i32 0, 116
  %t2524 = icmp eq i32 %t2522, %t2523
  %t2525 = zext i1 %t2524 to i32
  %t2526 = icmp ne i32 %t2525, 0
  br i1 %t2526, label %Lthen_2526, label %Lelse_2526
Lthen_2526:
  %t2527 = add i32 0, 9
  store i32 %t2527, ptr %s4
  %t2528 = add i32 0, 0
  br label %Lend_2526
Lelse_2526:
  %t2529 = load i32, ptr %s5
  store i32 %t2529, ptr %s4
  %t2530 = add i32 0, 0
  br label %Lend_2526
Lend_2526:
  %t2531 = phi i32 [ %t2528, %Lthen_2526 ], [ %t2530, %Lelse_2526 ]
  br label %Lend_2519
Lend_2519:
  %t2532 = phi i32 [ %t2521, %Lthen_2519 ], [ %t2531, %Lend_2526 ]
  br label %Lend_2510
Lelse_2510:
  %t2533 = load i32, ptr %s4
  store i32 %t2533, ptr %s4
  %t2534 = add i32 0, 0
  br label %Lend_2510
Lend_2510:
  %t2535 = phi i32 [ %t2532, %Lend_2519 ], [ %t2534, %Lelse_2510 ]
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
  %t2536 = add i32 0, 0
  %t2537 = load i32, ptr %s0
  %t2538 = load i32, ptr %s4
  %t2539 = call i32 @dit_f2(i32 %t2537, i32 %t2538, i32 0, i32 0)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t2540 = add i32 0, 0
  %t2541 = load i32, ptr %s0
  %t2542 = add i32 0, 0
  %t2543 = call i32 @dit_f4(i32 %t2541, i32 %t2542, i32 0, i32 0)
  store i32 %t2543, ptr %s4
  %t2544 = add i32 0, 0
  br label %Lwc_2500
Lwe_2500:
  %t2545 = add i32 0, 0
  %t2546 = load i32, ptr %s0
  %t2547 = add i32 0, 0
  %t2548 = call i32 @dit_f3(i32 %t2546, i32 %t2547, i32 0, i32 0)
  store i32 %t2548, ptr %s3
  %t2549 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t2550 = add i32 0, 0
  %t2551 = load i32, ptr %s0
  %t2552 = load i32, ptr %s3
  %t2553 = call i32 @dit_f5(i32 %t2551, i32 %t2552, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t2554 = add i32 0, 0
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
  %t2555 = add i32 0, 0
  %t2556 = load i32, ptr %s3
  br label %Lend_2468
Lelse_2468:
  %t2557 = load i32, ptr %s2
  %t2558 = add i32 0, 72
  %t2559 = icmp eq i32 %t2557, %t2558
  %t2560 = zext i1 %t2559 to i32
  %t2561 = icmp ne i32 %t2560, 0
  br i1 %t2561, label %Lthen_2561, label %Lelse_2561
Lthen_2561:
  %t2562 = load i32, ptr %s0
  %t2563 = add i32 0, 0
  %t2564 = call i32 @dit_f1(i32 %t2562, i32 %t2563, i32 0, i32 0)
  store i32 %t2564, ptr %s5
  %t2565 = add i32 0, 0
  %t2566 = load i32, ptr %s0
  %t2567 = add i32 0, 0
  %t2568 = call i32 @dit_f3(i32 %t2566, i32 %t2567, i32 0, i32 0)
  store i32 %t2568, ptr %s3
  %t2569 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t2570 = add i32 0, 0
  %t2571 = load i32, ptr %s0
  %t2572 = load i32, ptr %s3
  %t2573 = call i32 @dit_f5(i32 %t2571, i32 %t2572, i32 0, i32 0)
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
  %t2574 = add i32 0, 0
  %t2575 = load i32, ptr %s0
  %t2576 = load i32, ptr %s5
  %t2577 = call i32 @dit_f5(i32 %t2575, i32 %t2576, i32 0, i32 0)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t2578 = add i32 0, 0
  %t2579 = load i32, ptr %s3
  br label %Lend_2561
Lelse_2561:
  %t2580 = load i32, ptr %s2
  %t2581 = add i32 0, 91
  %t2582 = icmp eq i32 %t2580, %t2581
  %t2583 = zext i1 %t2582 to i32
  %t2584 = icmp ne i32 %t2583, 0
  br i1 %t2584, label %Lthen_2584, label %Lelse_2584
Lthen_2584:
  %t2585 = load i32, ptr %s0
  %t2586 = add i32 0, 0
  %t2587 = call i32 @dit_f1(i32 %t2585, i32 %t2586, i32 0, i32 0)
  store i32 %t2587, ptr %s5
  %t2588 = add i32 0, 0
  %t2589 = load i32, ptr %s0
  %t2590 = add i32 0, 0
  %t2591 = call i32 @dit_f1(i32 %t2589, i32 %t2590, i32 0, i32 0)
  store i32 %t2591, ptr %s6
  %t2592 = add i32 0, 0
  %t2593 = load i32, ptr %s0
  %t2594 = load i32, ptr %s5
  %t2595 = add i32 %t2593, 6
  %t2596 = call ptr @dit_ptr(i32 %t2595)
  store i32 %t2594, ptr %t2596, !tbaa !2
  %t2597 = add i32 0, 0
  %t2598 = load i32, ptr %s0
  %t2599 = load i32, ptr %s6
  %t2600 = call i32 @dit_f8(i32 %t2598, i32 %t2599, i32 0, i32 0)
  %t2601 = load i32, ptr %s0
  %t2602 = add i32 0, 0
  %t2603 = call i32 @dit_f3(i32 %t2601, i32 %t2602, i32 0, i32 0)
  store i32 %t2603, ptr %s3
  %t2604 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t2605 = add i32 0, 0
  %t2606 = load i32, ptr %s0
  %t2607 = load i32, ptr %s3
  %t2608 = call i32 @dit_f5(i32 %t2606, i32 %t2607, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t2609 = add i32 0, 0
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
  %t2610 = add i32 0, 0
  %t2611 = load i32, ptr %s3
  br label %Lend_2584
Lelse_2584:
  %t2612 = load i32, ptr %s2
  %t2613 = add i32 0, 93
  %t2614 = icmp eq i32 %t2612, %t2613
  %t2615 = zext i1 %t2614 to i32
  %t2616 = icmp ne i32 %t2615, 0
  br i1 %t2616, label %Lthen_2616, label %Lelse_2616
Lthen_2616:
  %t2617 = load i32, ptr %s0
  %t2618 = add i32 0, 0
  %t2619 = call i32 @dit_f1(i32 %t2617, i32 %t2618, i32 0, i32 0)
  store i32 %t2619, ptr %s5
  %t2620 = add i32 0, 0
  %t2621 = load i32, ptr %s0
  %t2622 = load i32, ptr %s5
  %t2623 = call i32 @dit_f7(i32 %t2621, i32 %t2622, i32 0, i32 0)
  br label %Lend_2616
Lelse_2616:
  %t2624 = load i32, ptr %s2
  %t2625 = add i32 0, 101
  %t2626 = icmp eq i32 %t2624, %t2625
  %t2627 = zext i1 %t2626 to i32
  %t2628 = icmp ne i32 %t2627, 0
  br i1 %t2628, label %Lthen_2628, label %Lelse_2628
Lthen_2628:
  %t2629 = load i32, ptr %s0
  %t2630 = add i32 0, 0
  %t2631 = call i32 @dit_f1(i32 %t2629, i32 %t2630, i32 0, i32 0)
  store i32 %t2631, ptr %s5
  %t2632 = add i32 0, 0
  %t2633 = load i32, ptr %s0
  %t2634 = load i32, ptr %s5
  %t2635 = call i32 @dit_f7(i32 %t2633, i32 %t2634, i32 0, i32 0)
  br label %Lend_2628
Lelse_2628:
  %t2636 = load i32, ptr %s2
  %t2637 = add i32 0, 58
  %t2638 = icmp eq i32 %t2636, %t2637
  %t2639 = zext i1 %t2638 to i32
  %t2640 = icmp ne i32 %t2639, 0
  br i1 %t2640, label %Lthen_2640, label %Lelse_2640
Lthen_2640:
  %t2641 = load i32, ptr %s0
  %t2642 = add i32 0, 0
  %t2643 = call i32 @dit_f4(i32 %t2641, i32 %t2642, i32 0, i32 0)
  %t2644 = add i32 0, 48
  %t2645 = sub i32 %t2643, %t2644
  store i32 %t2645, ptr %s4
  %t2646 = add i32 0, 0
  %t2647 = load i32, ptr %s0
  %t2648 = add i32 0, 0
  %t2649 = call i32 @dit_f1(i32 %t2647, i32 %t2648, i32 0, i32 0)
  store i32 %t2649, ptr %s5
  %t2650 = add i32 0, 0
  %t2651 = load i32, ptr %s0
  %t2652 = add i32 0, 0
  %t2653 = call i32 @dit_f1(i32 %t2651, i32 %t2652, i32 0, i32 0)
  store i32 %t2653, ptr %s6
  %t2654 = add i32 0, 0
  %t2655 = load i32, ptr %s0
  %t2656 = load i32, ptr %s4
  %t2657 = add i32 %t2655, 6
  %t2658 = call ptr @dit_ptr(i32 %t2657)
  store i32 %t2656, ptr %t2658, !tbaa !2
  %t2659 = add i32 0, 0
  %t2660 = load i32, ptr %s0
  %t2661 = load i32, ptr %s5
  %t2662 = call i32 @dit_f9(i32 %t2660, i32 %t2661, i32 0, i32 0)
  store i32 %t2662, ptr %s5
  %t2663 = add i32 0, 0
  %t2664 = load i32, ptr %s0
  %t2665 = load i32, ptr %s5
  %t2666 = add i32 %t2664, 6
  %t2667 = call ptr @dit_ptr(i32 %t2666)
  store i32 %t2665, ptr %t2667, !tbaa !2
  %t2668 = add i32 0, 0
  %t2669 = load i32, ptr %s0
  %t2670 = load i32, ptr %s6
  %t2671 = call i32 @dit_f8(i32 %t2669, i32 %t2670, i32 0, i32 0)
  %t2672 = load i32, ptr %s0
  %t2673 = add i32 0, 0
  %t2674 = call i32 @dit_f3(i32 %t2672, i32 %t2673, i32 0, i32 0)
  store i32 %t2674, ptr %s3
  %t2675 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t2676 = add i32 0, 0
  %t2677 = load i32, ptr %s0
  %t2678 = load i32, ptr %s3
  %t2679 = call i32 @dit_f5(i32 %t2677, i32 %t2678, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t2680 = add i32 0, 0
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
  %t2681 = add i32 0, 0
  %t2682 = load i32, ptr %s3
  br label %Lend_2640
Lelse_2640:
  %t2683 = load i32, ptr %s2
  %t2684 = add i32 0, 46
  %t2685 = icmp eq i32 %t2683, %t2684
  %t2686 = zext i1 %t2685 to i32
  %t2687 = icmp ne i32 %t2686, 0
  br i1 %t2687, label %Lthen_2687, label %Lelse_2687
Lthen_2687:
  %t2688 = load i32, ptr %s0
  %t2689 = add i32 0, 0
  %t2690 = call i32 @dit_f4(i32 %t2688, i32 %t2689, i32 0, i32 0)
  %t2691 = add i32 0, 48
  %t2692 = sub i32 %t2690, %t2691
  store i32 %t2692, ptr %s4
  %t2693 = add i32 0, 0
  %t2694 = load i32, ptr %s0
  %t2695 = add i32 0, 0
  %t2696 = call i32 @dit_f1(i32 %t2694, i32 %t2695, i32 0, i32 0)
  store i32 %t2696, ptr %s5
  %t2697 = add i32 0, 0
  %t2698 = load i32, ptr %s0
  %t2699 = load i32, ptr %s4
  %t2700 = add i32 %t2698, 6
  %t2701 = call ptr @dit_ptr(i32 %t2700)
  store i32 %t2699, ptr %t2701, !tbaa !2
  %t2702 = add i32 0, 0
  %t2703 = load i32, ptr %s0
  %t2704 = load i32, ptr %s5
  %t2705 = call i32 @dit_f9(i32 %t2703, i32 %t2704, i32 0, i32 0)
  store i32 %t2705, ptr %s5
  %t2706 = add i32 0, 0
  %t2707 = load i32, ptr %s0
  %t2708 = load i32, ptr %s5
  %t2709 = call i32 @dit_f7(i32 %t2707, i32 %t2708, i32 0, i32 0)
  br label %Lend_2687
Lelse_2687:
  %t2710 = load i32, ptr %s2
  %t2711 = add i32 0, 86
  %t2712 = icmp eq i32 %t2710, %t2711
  %t2713 = zext i1 %t2712 to i32
  %t2714 = icmp ne i32 %t2713, 0
  br i1 %t2714, label %Lthen_2714, label %Lelse_2714
Lthen_2714:
  %t2715 = load i32, ptr %s0
  %t2716 = add i32 0, 0
  %t2717 = call i32 @dit_f1(i32 %t2715, i32 %t2716, i32 0, i32 0)
  store i32 %t2717, ptr %s5
  %t2718 = add i32 0, 0
  %t2719 = load i32, ptr %s0
  %t2720 = add i32 0, 0
  %t2721 = call i32 @dit_f3(i32 %t2719, i32 %t2720, i32 0, i32 0)
  store i32 %t2721, ptr %s3
  %t2722 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t2723 = add i32 0, 0
  %t2724 = load i32, ptr %s0
  %t2725 = load i32, ptr %s3
  %t2726 = call i32 @dit_f5(i32 %t2724, i32 %t2725, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t2727 = add i32 0, 0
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
  %t2728 = add i32 0, 0
  %t2729 = load i32, ptr %s0
  %t2730 = add i32 0, 0
  %t2731 = call i32 @dit_f3(i32 %t2729, i32 %t2730, i32 0, i32 0)
  store i32 %t2731, ptr %s4
  %t2732 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t2733 = add i32 0, 0
  %t2734 = load i32, ptr %s0
  %t2735 = load i32, ptr %s4
  %t2736 = call i32 @dit_f5(i32 %t2734, i32 %t2735, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t2737 = add i32 0, 0
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t2738 = add i32 0, 0
  %t2739 = load i32, ptr %s0
  %t2740 = load i32, ptr %s3
  %t2741 = call i32 @dit_f5(i32 %t2739, i32 %t2740, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  %t2742 = add i32 0, 0
  %t2743 = load i32, ptr %s0
  %t2744 = load i32, ptr %s5
  %t2745 = call i32 @dit_f5(i32 %t2743, i32 %t2744, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t2746 = add i32 0, 0
  %t2747 = load i32, ptr %s0
  %t2748 = add i32 0, 2
  %t2749 = add i32 %t2747, 6
  %t2750 = call ptr @dit_ptr(i32 %t2749)
  store i32 %t2748, ptr %t2750, !tbaa !2
  %t2751 = add i32 0, 0
  %t2752 = load i32, ptr %s0
  %t2753 = load i32, ptr %s4
  %t2754 = call i32 @dit_f9(i32 %t2752, i32 %t2753, i32 0, i32 0)
  store i32 %t2754, ptr %s4
  %t2755 = add i32 0, 0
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
  %t2756 = add i32 0, 0
  %t2757 = load i32, ptr %s0
  %t2758 = load i32, ptr %s4
  %t2759 = call i32 @dit_f5(i32 %t2757, i32 %t2758, i32 0, i32 0)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t2760 = add i32 0, 0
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
  %t2761 = add i32 0, 0
  %t2762 = load i32, ptr %s0
  %t2763 = load i32, ptr %s4
  %t2764 = call i32 @dit_f5(i32 %t2762, i32 %t2763, i32 0, i32 0)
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
  %t2765 = add i32 0, 0
  %t2766 = load i32, ptr %s0
  %t2767 = load i32, ptr %s3
  %t2768 = add i32 %t2766, 6
  %t2769 = call ptr @dit_ptr(i32 %t2768)
  store i32 %t2767, ptr %t2769, !tbaa !2
  %t2770 = add i32 0, 0
  %t2771 = load i32, ptr %s0
  %t2772 = load i32, ptr %s5
  %t2773 = call i32 @dit_f8(i32 %t2771, i32 %t2772, i32 0, i32 0)
  %t2774 = load i32, ptr %s0
  %t2775 = add i32 0, 1
  %t2776 = add i32 %t2774, 6
  %t2777 = call ptr @dit_ptr(i32 %t2776)
  store i32 %t2775, ptr %t2777, !tbaa !2
  %t2778 = add i32 0, 0
  %t2779 = load i32, ptr %s0
  %t2780 = load i32, ptr %s3
  %t2781 = call i32 @dit_f9(i32 %t2779, i32 %t2780, i32 0, i32 0)
  store i32 %t2781, ptr %s6
  %t2782 = add i32 0, 0
  %t2783 = load i32, ptr %s0
  %t2784 = add i32 0, 0
  %t2785 = call i32 @dit_f3(i32 %t2783, i32 %t2784, i32 0, i32 0)
  store i32 %t2785, ptr %s7
  %t2786 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t2787 = add i32 0, 0
  %t2788 = load i32, ptr %s0
  %t2789 = load i32, ptr %s7
  %t2790 = call i32 @dit_f5(i32 %t2788, i32 %t2789, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t2791 = add i32 0, 0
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
  %t2792 = add i32 0, 0
  %t2793 = load i32, ptr %s0
  %t2794 = load i32, ptr %s6
  %t2795 = add i32 %t2793, 6
  %t2796 = call ptr @dit_ptr(i32 %t2795)
  store i32 %t2794, ptr %t2796, !tbaa !2
  %t2797 = add i32 0, 0
  %t2798 = load i32, ptr %s0
  %t2799 = load i32, ptr %s7
  %t2800 = call i32 @dit_f8(i32 %t2798, i32 %t2799, i32 0, i32 0)
  %t2801 = load i32, ptr %s3
  br label %Lend_2714
Lelse_2714:
  %t2802 = load i32, ptr %s2
  %t2803 = add i32 0, 94
  %t2804 = icmp eq i32 %t2802, %t2803
  %t2805 = zext i1 %t2804 to i32
  %t2806 = icmp ne i32 %t2805, 0
  br i1 %t2806, label %Lthen_2806, label %Lelse_2806
Lthen_2806:
  %t2807 = load i32, ptr %s0
  %t2808 = add i32 0, 0
  %t2809 = call i32 @dit_f1(i32 %t2807, i32 %t2808, i32 0, i32 0)
  store i32 %t2809, ptr %s5
  %t2810 = add i32 0, 0
  %t2811 = load i32, ptr %s0
  %t2812 = add i32 0, 0
  %t2813 = call i32 @dit_f1(i32 %t2811, i32 %t2812, i32 0, i32 0)
  store i32 %t2813, ptr %s6
  %t2814 = add i32 0, 0
  %t2815 = load i32, ptr %s0
  %t2816 = add i32 0, 1
  %t2817 = add i32 %t2815, 6
  %t2818 = call ptr @dit_ptr(i32 %t2817)
  store i32 %t2816, ptr %t2818, !tbaa !2
  %t2819 = add i32 0, 0
  %t2820 = load i32, ptr %s0
  %t2821 = load i32, ptr %s5
  %t2822 = call i32 @dit_f9(i32 %t2820, i32 %t2821, i32 0, i32 0)
  store i32 %t2822, ptr %s4
  %t2823 = add i32 0, 0
  %t2824 = load i32, ptr %s0
  %t2825 = load i32, ptr %s4
  %t2826 = call i32 @dit_f7(i32 %t2824, i32 %t2825, i32 0, i32 0)
  store i32 %t2826, ptr %s7
  %t2827 = add i32 0, 0
  %t2828 = load i32, ptr %s0
  %t2829 = add i32 0, 0
  %t2830 = call i32 @dit_f3(i32 %t2828, i32 %t2829, i32 0, i32 0)
  store i32 %t2830, ptr %s3
  %t2831 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t2832 = add i32 0, 0
  %t2833 = load i32, ptr %s0
  %t2834 = load i32, ptr %s3
  %t2835 = call i32 @dit_f5(i32 %t2833, i32 %t2834, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t2836 = add i32 0, 0
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t2837 = add i32 0, 0
  %t2838 = load i32, ptr %s0
  %t2839 = load i32, ptr %s5
  %t2840 = call i32 @dit_f5(i32 %t2838, i32 %t2839, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  %t2841 = add i32 0, 0
  %t2842 = load i32, ptr %s0
  %t2843 = load i32, ptr %s7
  %t2844 = call i32 @dit_f5(i32 %t2842, i32 %t2843, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t2845 = add i32 0, 0
  %t2846 = load i32, ptr %s0
  %t2847 = add i32 0, 2
  %t2848 = add i32 %t2846, 6
  %t2849 = call ptr @dit_ptr(i32 %t2848)
  store i32 %t2847, ptr %t2849, !tbaa !2
  %t2850 = add i32 0, 0
  %t2851 = load i32, ptr %s0
  %t2852 = load i32, ptr %s3
  %t2853 = call i32 @dit_f9(i32 %t2851, i32 %t2852, i32 0, i32 0)
  store i32 %t2853, ptr %s3
  %t2854 = add i32 0, 0
  %t2855 = load i32, ptr %s0
  %t2856 = load i32, ptr %s3
  %t2857 = add i32 %t2855, 6
  %t2858 = call ptr @dit_ptr(i32 %t2857)
  store i32 %t2856, ptr %t2858, !tbaa !2
  %t2859 = add i32 0, 0
  %t2860 = load i32, ptr %s0
  %t2861 = load i32, ptr %s6
  %t2862 = call i32 @dit_f8(i32 %t2860, i32 %t2861, i32 0, i32 0)
  %t2863 = load i32, ptr %s0
  %t2864 = add i32 0, 1
  %t2865 = add i32 %t2863, 6
  %t2866 = call ptr @dit_ptr(i32 %t2865)
  store i32 %t2864, ptr %t2866, !tbaa !2
  %t2867 = add i32 0, 0
  %t2868 = load i32, ptr %s0
  %t2869 = load i32, ptr %s7
  %t2870 = call i32 @dit_f9(i32 %t2868, i32 %t2869, i32 0, i32 0)
  store i32 %t2870, ptr %s7
  %t2871 = add i32 0, 0
  %t2872 = load i32, ptr %s0
  %t2873 = load i32, ptr %s4
  %t2874 = add i32 %t2872, 6
  %t2875 = call ptr @dit_ptr(i32 %t2874)
  store i32 %t2873, ptr %t2875, !tbaa !2
  %t2876 = add i32 0, 0
  %t2877 = load i32, ptr %s0
  %t2878 = load i32, ptr %s7
  %t2879 = call i32 @dit_f8(i32 %t2877, i32 %t2878, i32 0, i32 0)
  %t2880 = load i32, ptr %s0
  %t2881 = add i32 0, 0
  %t2882 = call i32 @dit_f3(i32 %t2880, i32 %t2881, i32 0, i32 0)
  store i32 %t2882, ptr %s3
  %t2883 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t2884 = add i32 0, 0
  %t2885 = load i32, ptr %s0
  %t2886 = load i32, ptr %s3
  %t2887 = call i32 @dit_f5(i32 %t2885, i32 %t2886, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t2888 = add i32 0, 0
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
  %t2889 = add i32 0, 0
  %t2890 = load i32, ptr %s3
  br label %Lend_2806
Lelse_2806:
  %t2891 = load i32, ptr %s2
  %t2892 = add i32 0, 69
  %t2893 = icmp eq i32 %t2891, %t2892
  %t2894 = zext i1 %t2893 to i32
  %t2895 = icmp ne i32 %t2894, 0
  br i1 %t2895, label %Lthen_2895, label %Lelse_2895
Lthen_2895:
  %t2896 = load i32, ptr %s0
  %t2897 = add i32 0, 0
  %t2898 = call i32 @dit_f1(i32 %t2896, i32 %t2897, i32 0, i32 0)
  store i32 %t2898, ptr %s5
  %t2899 = add i32 0, 0
  %t2900 = load i32, ptr %s0
  %t2901 = add i32 0, 0
  %t2902 = call i32 @dit_f1(i32 %t2900, i32 %t2901, i32 0, i32 0)
  store i32 %t2902, ptr %s6
  %t2903 = add i32 0, 0
  %t2904 = load i32, ptr %s0
  %t2905 = add i32 0, 0
  %t2906 = call i32 @dit_f3(i32 %t2904, i32 %t2905, i32 0, i32 0)
  store i32 %t2906, ptr %s3
  %t2907 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t2908 = add i32 0, 0
  %t2909 = load i32, ptr %s0
  %t2910 = load i32, ptr %s3
  %t2911 = call i32 @dit_f5(i32 %t2909, i32 %t2910, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t2912 = add i32 0, 0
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
  %t2913 = add i32 0, 0
  %t2914 = load i32, ptr %s0
  %t2915 = add i32 0, 2
  %t2916 = add i32 %t2914, 6
  %t2917 = call ptr @dit_ptr(i32 %t2916)
  store i32 %t2915, ptr %t2917, !tbaa !2
  %t2918 = add i32 0, 0
  %t2919 = load i32, ptr %s0
  %t2920 = load i32, ptr %s3
  %t2921 = call i32 @dit_f9(i32 %t2919, i32 %t2920, i32 0, i32 0)
  store i32 %t2921, ptr %s4
  %t2922 = add i32 0, 0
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
  %t2923 = add i32 0, 0
  %t2924 = load i32, ptr %s0
  %t2925 = load i32, ptr %s4
  %t2926 = call i32 @dit_f5(i32 %t2924, i32 %t2925, i32 0, i32 0)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t2927 = add i32 0, 0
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
  %t2928 = add i32 0, 0
  %t2929 = load i32, ptr %s0
  %t2930 = load i32, ptr %s4
  %t2931 = call i32 @dit_f5(i32 %t2929, i32 %t2930, i32 0, i32 0)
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
  %t2932 = add i32 0, 0
  %t2933 = load i32, ptr %s0
  %t2934 = load i32, ptr %s3
  %t2935 = add i32 %t2933, 6
  %t2936 = call ptr @dit_ptr(i32 %t2935)
  store i32 %t2934, ptr %t2936, !tbaa !2
  %t2937 = add i32 0, 0
  %t2938 = load i32, ptr %s0
  %t2939 = load i32, ptr %s5
  %t2940 = call i32 @dit_f8(i32 %t2938, i32 %t2939, i32 0, i32 0)
  %t2941 = load i32, ptr %s0
  %t2942 = add i32 0, 1
  %t2943 = add i32 %t2941, 6
  %t2944 = call ptr @dit_ptr(i32 %t2943)
  store i32 %t2942, ptr %t2944, !tbaa !2
  %t2945 = add i32 0, 0
  %t2946 = load i32, ptr %s0
  %t2947 = load i32, ptr %s3
  %t2948 = call i32 @dit_f9(i32 %t2946, i32 %t2947, i32 0, i32 0)
  store i32 %t2948, ptr %s4
  %t2949 = add i32 0, 0
  %t2950 = load i32, ptr %s0
  %t2951 = load i32, ptr %s4
  %t2952 = add i32 %t2950, 6
  %t2953 = call ptr @dit_ptr(i32 %t2952)
  store i32 %t2951, ptr %t2953, !tbaa !2
  %t2954 = add i32 0, 0
  %t2955 = load i32, ptr %s0
  %t2956 = load i32, ptr %s6
  %t2957 = call i32 @dit_f8(i32 %t2955, i32 %t2956, i32 0, i32 0)
  %t2958 = load i32, ptr %s3
  br label %Lend_2895
Lelse_2895:
  %t2959 = load i32, ptr %s2
  %t2960 = add i32 0, 68
  %t2961 = icmp eq i32 %t2959, %t2960
  %t2962 = zext i1 %t2961 to i32
  %t2963 = icmp ne i32 %t2962, 0
  br i1 %t2963, label %Lthen_2963, label %Lelse_2963
Lthen_2963:
  %t2964 = load i32, ptr %s0
  %t2965 = add i32 0, 0
  %t2966 = call i32 @dit_f1(i32 %t2964, i32 %t2965, i32 0, i32 0)
  store i32 %t2966, ptr %s5
  %t2967 = add i32 0, 0
  %t2968 = load i32, ptr %s0
  %t2969 = add i32 0, 0
  %t2970 = call i32 @dit_f3(i32 %t2968, i32 %t2969, i32 0, i32 0)
  store i32 %t2970, ptr %s3
  %t2971 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t2972 = add i32 0, 0
  %t2973 = load i32, ptr %s0
  %t2974 = load i32, ptr %s3
  %t2975 = call i32 @dit_f5(i32 %t2973, i32 %t2974, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t2976 = add i32 0, 0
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
  %t2977 = add i32 0, 0
  %t2978 = load i32, ptr %s0
  %t2979 = add i32 0, 0
  %t2980 = call i32 @dit_f3(i32 %t2978, i32 %t2979, i32 0, i32 0)
  store i32 %t2980, ptr %s4
  %t2981 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t2982 = add i32 0, 0
  %t2983 = load i32, ptr %s0
  %t2984 = load i32, ptr %s4
  %t2985 = call i32 @dit_f5(i32 %t2983, i32 %t2984, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t2986 = add i32 0, 0
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t2987 = add i32 0, 0
  %t2988 = load i32, ptr %s0
  %t2989 = load i32, ptr %s3
  %t2990 = call i32 @dit_f5(i32 %t2988, i32 %t2989, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  %t2991 = add i32 0, 0
  %t2992 = load i32, ptr %s0
  %t2993 = load i32, ptr %s5
  %t2994 = call i32 @dit_f5(i32 %t2992, i32 %t2993, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t2995 = add i32 0, 0
  %t2996 = load i32, ptr %s0
  %t2997 = add i32 0, 3
  %t2998 = add i32 %t2996, 6
  %t2999 = call ptr @dit_ptr(i32 %t2998)
  store i32 %t2997, ptr %t2999, !tbaa !2
  %t3000 = add i32 0, 0
  %t3001 = load i32, ptr %s0
  %t3002 = load i32, ptr %s4
  %t3003 = call i32 @dit_f9(i32 %t3001, i32 %t3002, i32 0, i32 0)
  store i32 %t3003, ptr %s4
  %t3004 = add i32 0, 0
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
  %t3005 = add i32 0, 0
  %t3006 = load i32, ptr %s0
  %t3007 = load i32, ptr %s4
  %t3008 = call i32 @dit_f5(i32 %t3006, i32 %t3007, i32 0, i32 0)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t3009 = add i32 0, 0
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
  %t3010 = add i32 0, 0
  %t3011 = load i32, ptr %s0
  %t3012 = load i32, ptr %s4
  %t3013 = call i32 @dit_f5(i32 %t3011, i32 %t3012, i32 0, i32 0)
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
  %t3014 = add i32 0, 0
  %t3015 = load i32, ptr %s0
  %t3016 = load i32, ptr %s3
  %t3017 = add i32 %t3015, 6
  %t3018 = call ptr @dit_ptr(i32 %t3017)
  store i32 %t3016, ptr %t3018, !tbaa !2
  %t3019 = add i32 0, 0
  %t3020 = load i32, ptr %s0
  %t3021 = load i32, ptr %s5
  %t3022 = call i32 @dit_f8(i32 %t3020, i32 %t3021, i32 0, i32 0)
  %t3023 = load i32, ptr %s0
  %t3024 = add i32 0, 1
  %t3025 = add i32 %t3023, 6
  %t3026 = call ptr @dit_ptr(i32 %t3025)
  store i32 %t3024, ptr %t3026, !tbaa !2
  %t3027 = add i32 0, 0
  %t3028 = load i32, ptr %s0
  %t3029 = load i32, ptr %s3
  %t3030 = call i32 @dit_f9(i32 %t3028, i32 %t3029, i32 0, i32 0)
  store i32 %t3030, ptr %s6
  %t3031 = add i32 0, 0
  %t3032 = load i32, ptr %s0
  %t3033 = add i32 0, 0
  %t3034 = call i32 @dit_f3(i32 %t3032, i32 %t3033, i32 0, i32 0)
  store i32 %t3034, ptr %s7
  %t3035 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t3036 = add i32 0, 0
  %t3037 = load i32, ptr %s0
  %t3038 = load i32, ptr %s7
  %t3039 = call i32 @dit_f5(i32 %t3037, i32 %t3038, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t3040 = add i32 0, 0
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
  %t3041 = add i32 0, 0
  %t3042 = load i32, ptr %s0
  %t3043 = load i32, ptr %s6
  %t3044 = add i32 %t3042, 6
  %t3045 = call ptr @dit_ptr(i32 %t3044)
  store i32 %t3043, ptr %t3045, !tbaa !2
  %t3046 = add i32 0, 0
  %t3047 = load i32, ptr %s0
  %t3048 = load i32, ptr %s7
  %t3049 = call i32 @dit_f8(i32 %t3047, i32 %t3048, i32 0, i32 0)
  %t3050 = load i32, ptr %s0
  %t3051 = add i32 0, 2
  %t3052 = add i32 %t3050, 6
  %t3053 = call ptr @dit_ptr(i32 %t3052)
  store i32 %t3051, ptr %t3053, !tbaa !2
  %t3054 = add i32 0, 0
  %t3055 = load i32, ptr %s0
  %t3056 = load i32, ptr %s3
  %t3057 = call i32 @dit_f9(i32 %t3055, i32 %t3056, i32 0, i32 0)
  store i32 %t3057, ptr %s6
  %t3058 = add i32 0, 0
  %t3059 = load i32, ptr %s0
  %t3060 = add i32 0, 3
  %t3061 = add i32 %t3059, 6
  %t3062 = call ptr @dit_ptr(i32 %t3061)
  store i32 %t3060, ptr %t3062, !tbaa !2
  %t3063 = add i32 0, 0
  %t3064 = load i32, ptr %s0
  %t3065 = load i32, ptr %s3
  %t3066 = call i32 @dit_f9(i32 %t3064, i32 %t3065, i32 0, i32 0)
  store i32 %t3066, ptr %s7
  %t3067 = add i32 0, 0
  %t3068 = load i32, ptr %s0
  %t3069 = load i32, ptr %s6
  %t3070 = add i32 %t3068, 6
  %t3071 = call ptr @dit_ptr(i32 %t3070)
  store i32 %t3069, ptr %t3071, !tbaa !2
  %t3072 = add i32 0, 0
  %t3073 = load i32, ptr %s0
  %t3074 = load i32, ptr %s7
  %t3075 = call i32 @dit_f8(i32 %t3073, i32 %t3074, i32 0, i32 0)
  %t3076 = load i32, ptr %s3
  br label %Lend_2963
Lelse_2963:
  %t3077 = load i32, ptr %s2
  %t3078 = add i32 0, 71
  %t3079 = icmp eq i32 %t3077, %t3078
  %t3080 = zext i1 %t3079 to i32
  %t3081 = icmp ne i32 %t3080, 0
  br i1 %t3081, label %Lthen_3081, label %Lelse_3081
Lthen_3081:
  %t3082 = load i32, ptr %s0
  %t3083 = add i32 0, 0
  %t3084 = call i32 @dit_f1(i32 %t3082, i32 %t3083, i32 0, i32 0)
  store i32 %t3084, ptr %s5
  %t3085 = add i32 0, 0
  %t3086 = load i32, ptr %s0
  %t3087 = add i32 0, 0
  %t3088 = call i32 @dit_f1(i32 %t3086, i32 %t3087, i32 0, i32 0)
  store i32 %t3088, ptr %s6
  %t3089 = add i32 0, 0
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
  %t3090 = add i32 0, 0
  %t3091 = load i32, ptr %s0
  %t3092 = load i32, ptr %s5
  %t3093 = call i32 @dit_f5(i32 %t3091, i32 %t3092, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3094 = add i32 0, 0
  %t3095 = load i32, ptr %s0
  %t3096 = load i32, ptr %s6
  %t3097 = call i32 @dit_f5(i32 %t3095, i32 %t3096, i32 0, i32 0)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t3098 = add i32 0, 0
  %t3099 = load i32, ptr %s0
  %t3100 = add i32 0, 0
  %t3101 = call i32 @dit_f3(i32 %t3099, i32 %t3100, i32 0, i32 0)
  store i32 %t3101, ptr %s3
  %t3102 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t3103 = add i32 0, 0
  %t3104 = load i32, ptr %s0
  %t3105 = load i32, ptr %s3
  %t3106 = call i32 @dit_f5(i32 %t3104, i32 %t3105, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t3107 = add i32 0, 0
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
  %t3108 = add i32 0, 0
  %t3109 = load i32, ptr %s3
  br label %Lend_3081
Lelse_3081:
  %t3110 = load i32, ptr %s2
  %t3111 = add i32 0, 103
  %t3112 = icmp eq i32 %t3110, %t3111
  %t3113 = zext i1 %t3112 to i32
  %t3114 = icmp ne i32 %t3113, 0
  br i1 %t3114, label %Lthen_3114, label %Lelse_3114
Lthen_3114:
  %t3115 = load i32, ptr %s0
  %t3116 = add i32 0, 0
  %t3117 = call i32 @dit_f1(i32 %t3115, i32 %t3116, i32 0, i32 0)
  store i32 %t3117, ptr %s5
  %t3118 = add i32 0, 0
  %t3119 = load i32, ptr %s0
  %t3120 = add i32 0, 0
  %t3121 = call i32 @dit_f1(i32 %t3119, i32 %t3120, i32 0, i32 0)
  store i32 %t3121, ptr %s6
  %t3122 = add i32 0, 0
  %t3123 = load i32, ptr %s0
  %t3124 = add i32 0, 2
  %t3125 = add i32 %t3123, 6
  %t3126 = call ptr @dit_ptr(i32 %t3125)
  store i32 %t3124, ptr %t3126, !tbaa !2
  %t3127 = add i32 0, 0
  %t3128 = load i32, ptr %s0
  %t3129 = load i32, ptr %s5
  %t3130 = call i32 @dit_f9(i32 %t3128, i32 %t3129, i32 0, i32 0)
  store i32 %t3130, ptr %s4
  %t3131 = add i32 0, 0
  %t3132 = load i32, ptr %s0
  %t3133 = load i32, ptr %s4
  %t3134 = call i32 @dit_f7(i32 %t3132, i32 %t3133, i32 0, i32 0)
  store i32 %t3134, ptr %s4
  %t3135 = add i32 0, 0
  %t3136 = load i32, ptr %s0
  %t3137 = add i32 0, 0
  %t3138 = call i32 @dit_f3(i32 %t3136, i32 %t3137, i32 0, i32 0)
  store i32 %t3138, ptr %s5
  %t3139 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t3140 = add i32 0, 0
  %t3141 = load i32, ptr %s0
  %t3142 = load i32, ptr %s5
  %t3143 = call i32 @dit_f5(i32 %t3141, i32 %t3142, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t3144 = add i32 0, 0
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3145 = add i32 0, 0
  %t3146 = load i32, ptr %s0
  %t3147 = load i32, ptr %s4
  %t3148 = call i32 @dit_f5(i32 %t3146, i32 %t3147, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  %t3149 = add i32 0, 0
  %t3150 = load i32, ptr %s0
  %t3151 = load i32, ptr %s6
  %t3152 = call i32 @dit_f5(i32 %t3150, i32 %t3151, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t3153 = add i32 0, 0
  %t3154 = load i32, ptr %s0
  %t3155 = load i32, ptr %s5
  %t3156 = call i32 @dit_f7(i32 %t3154, i32 %t3155, i32 0, i32 0)
  br label %Lend_3114
Lelse_3114:
  %t3157 = load i32, ptr %s2
  %t3158 = add i32 0, 108
  %t3159 = icmp eq i32 %t3157, %t3158
  %t3160 = zext i1 %t3159 to i32
  %t3161 = icmp ne i32 %t3160, 0
  br i1 %t3161, label %Lthen_3161, label %Lelse_3161
Lthen_3161:
  %t3162 = load i32, ptr %s0
  %t3163 = add i32 0, 0
  %t3164 = call i32 @dit_f1(i32 %t3162, i32 %t3163, i32 0, i32 0)
  store i32 %t3164, ptr %s5
  %t3165 = add i32 0, 0
  %t3166 = load i32, ptr %s0
  %t3167 = add i32 0, 1
  %t3168 = add i32 %t3166, 6
  %t3169 = call ptr @dit_ptr(i32 %t3168)
  store i32 %t3167, ptr %t3169, !tbaa !2
  %t3170 = add i32 0, 0
  %t3171 = load i32, ptr %s0
  %t3172 = load i32, ptr %s5
  %t3173 = call i32 @dit_f9(i32 %t3171, i32 %t3172, i32 0, i32 0)
  store i32 %t3173, ptr %s4
  %t3174 = add i32 0, 0
  %t3175 = load i32, ptr %s0
  %t3176 = load i32, ptr %s4
  %t3177 = call i32 @dit_f7(i32 %t3175, i32 %t3176, i32 0, i32 0)
  br label %Lend_3161
Lelse_3161:
  %t3178 = load i32, ptr %s2
  %t3179 = add i32 0, 100
  %t3180 = icmp eq i32 %t3178, %t3179
  %t3181 = zext i1 %t3180 to i32
  %t3182 = icmp ne i32 %t3181, 0
  br i1 %t3182, label %Lthen_3182, label %Lelse_3182
Lthen_3182:
  %t3183 = load i32, ptr %s0
  %t3184 = add i32 0, 0
  %t3185 = call i32 @dit_f1(i32 %t3183, i32 %t3184, i32 0, i32 0)
  store i32 %t3185, ptr %s5
  %t3186 = add i32 0, 0
  %t3187 = load i32, ptr %s0
  %t3188 = add i32 0, 1
  %t3189 = add i32 %t3187, 6
  %t3190 = call ptr @dit_ptr(i32 %t3189)
  store i32 %t3188, ptr %t3190, !tbaa !2
  %t3191 = add i32 0, 0
  %t3192 = load i32, ptr %s0
  %t3193 = load i32, ptr %s5
  %t3194 = call i32 @dit_f9(i32 %t3192, i32 %t3193, i32 0, i32 0)
  store i32 %t3194, ptr %s4
  %t3195 = add i32 0, 0
  %t3196 = load i32, ptr %s0
  %t3197 = load i32, ptr %s4
  %t3198 = call i32 @dit_f7(i32 %t3196, i32 %t3197, i32 0, i32 0)
  br label %Lend_3182
Lelse_3182:
  %t3199 = load i32, ptr %s2
  %t3200 = add i32 0, 107
  %t3201 = icmp eq i32 %t3199, %t3200
  %t3202 = zext i1 %t3201 to i32
  %t3203 = icmp ne i32 %t3202, 0
  br i1 %t3203, label %Lthen_3203, label %Lelse_3203
Lthen_3203:
  %t3204 = load i32, ptr %s0
  %t3205 = add i32 0, 0
  %t3206 = call i32 @dit_f3(i32 %t3204, i32 %t3205, i32 0, i32 0)
  store i32 %t3206, ptr %s4
  %t3207 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t3208 = add i32 0, 0
  %t3209 = load i32, ptr %s0
  %t3210 = load i32, ptr %s4
  %t3211 = call i32 @dit_f5(i32 %t3209, i32 %t3210, i32 0, i32 0)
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
  %t3212 = add i32 0, 0
  %t3213 = load i32, ptr %s0
  %t3214 = add i32 0, 0
  %t3215 = call i32 @dit_f1(i32 %t3213, i32 %t3214, i32 0, i32 0)
  store i32 %t3215, ptr %s3
  %t3216 = add i32 0, 0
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
  %t3217 = add i32 0, 0
  %t3218 = load i32, ptr %s0
  %t3219 = load i32, ptr %s4
  %t3220 = call i32 @dit_f5(i32 %t3218, i32 %t3219, i32 0, i32 0)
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
  %t3221 = add i32 0, 0
  %t3222 = load i32, ptr %s3
  br label %Lend_3203
Lelse_3203:
  %t3223 = load i32, ptr %s2
  %t3224 = add i32 0, 75
  %t3225 = icmp eq i32 %t3223, %t3224
  %t3226 = zext i1 %t3225 to i32
  %t3227 = icmp ne i32 %t3226, 0
  br i1 %t3227, label %Lthen_3227, label %Lelse_3227
Lthen_3227:
  %t3228 = load i32, ptr %s0
  %t3229 = add i32 0, 0
  %t3230 = call i32 @dit_f1(i32 %t3228, i32 %t3229, i32 0, i32 0)
  store i32 %t3230, ptr %s4
  %t3231 = add i32 0, 0
  %t3232 = load i32, ptr %s0
  %t3233 = add i32 0, 0
  %t3234 = call i32 @dit_f1(i32 %t3232, i32 %t3233, i32 0, i32 0)
  store i32 %t3234, ptr %s5
  %t3235 = add i32 0, 0
  %t3236 = load i32, ptr %s0
  %t3237 = add i32 0, 0
  %t3238 = call i32 @dit_f1(i32 %t3236, i32 %t3237, i32 0, i32 0)
  store i32 %t3238, ptr %s6
  %t3239 = add i32 0, 0
  %t3240 = load i32, ptr %s0
  %t3241 = add i32 0, 0
  %t3242 = call i32 @dit_f3(i32 %t3240, i32 %t3241, i32 0, i32 0)
  store i32 %t3242, ptr %s3
  %t3243 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t3244 = add i32 0, 0
  %t3245 = load i32, ptr %s0
  %t3246 = load i32, ptr %s3
  %t3247 = call i32 @dit_f5(i32 %t3245, i32 %t3246, i32 0, i32 0)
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
  %t3248 = add i32 0, 0
  %t3249 = load i32, ptr %s0
  %t3250 = load i32, ptr %s4
  %t3251 = call i32 @dit_f5(i32 %t3249, i32 %t3250, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3252 = add i32 0, 0
  %t3253 = load i32, ptr %s0
  %t3254 = load i32, ptr %s5
  %t3255 = call i32 @dit_f5(i32 %t3253, i32 %t3254, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3256 = add i32 0, 0
  %t3257 = load i32, ptr %s0
  %t3258 = load i32, ptr %s6
  %t3259 = call i32 @dit_f5(i32 %t3257, i32 %t3258, i32 0, i32 0)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t3260 = add i32 0, 0
  %t3261 = load i32, ptr %s3
  br label %Lend_3227
Lelse_3227:
  %t3262 = load i32, ptr %s2
  %t3263 = add i32 0, 74
  %t3264 = icmp eq i32 %t3262, %t3263
  %t3265 = zext i1 %t3264 to i32
  %t3266 = icmp ne i32 %t3265, 0
  br i1 %t3266, label %Lthen_3266, label %Lelse_3266
Lthen_3266:
  %t3267 = load i32, ptr %s0
  %t3268 = add i32 0, 0
  %t3269 = call i32 @dit_f1(i32 %t3267, i32 %t3268, i32 0, i32 0)
  store i32 %t3269, ptr %s4
  %t3270 = add i32 0, 0
  %t3271 = load i32, ptr %s0
  %t3272 = add i32 0, 0
  %t3273 = call i32 @dit_f1(i32 %t3271, i32 %t3272, i32 0, i32 0)
  store i32 %t3273, ptr %s5
  %t3274 = add i32 0, 0
  %t3275 = load i32, ptr %s0
  %t3276 = add i32 0, 0
  %t3277 = call i32 @dit_f1(i32 %t3275, i32 %t3276, i32 0, i32 0)
  store i32 %t3277, ptr %s6
  %t3278 = add i32 0, 0
  %t3279 = load i32, ptr %s0
  %t3280 = add i32 0, 0
  %t3281 = call i32 @dit_f1(i32 %t3279, i32 %t3280, i32 0, i32 0)
  store i32 %t3281, ptr %s7
  %t3282 = add i32 0, 0
  %t3283 = load i32, ptr %s0
  %t3284 = add i32 0, 0
  %t3285 = call i32 @dit_f3(i32 %t3283, i32 %t3284, i32 0, i32 0)
  store i32 %t3285, ptr %s3
  %t3286 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t3287 = add i32 0, 0
  %t3288 = load i32, ptr %s0
  %t3289 = load i32, ptr %s3
  %t3290 = call i32 @dit_f5(i32 %t3288, i32 %t3289, i32 0, i32 0)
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
  %t3291 = add i32 0, 0
  %t3292 = load i32, ptr %s0
  %t3293 = load i32, ptr %s4
  %t3294 = call i32 @dit_f5(i32 %t3292, i32 %t3293, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3295 = add i32 0, 0
  %t3296 = load i32, ptr %s0
  %t3297 = load i32, ptr %s5
  %t3298 = call i32 @dit_f5(i32 %t3296, i32 %t3297, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3299 = add i32 0, 0
  %t3300 = load i32, ptr %s0
  %t3301 = load i32, ptr %s6
  %t3302 = call i32 @dit_f5(i32 %t3300, i32 %t3301, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3303 = add i32 0, 0
  %t3304 = load i32, ptr %s0
  %t3305 = load i32, ptr %s7
  %t3306 = call i32 @dit_f5(i32 %t3304, i32 %t3305, i32 0, i32 0)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t3307 = add i32 0, 0
  %t3308 = load i32, ptr %s3
  br label %Lend_3266
Lelse_3266:
  %t3309 = load i32, ptr %s2
  %t3310 = add i32 0, 85
  %t3311 = icmp eq i32 %t3309, %t3310
  %t3312 = zext i1 %t3311 to i32
  %t3313 = icmp ne i32 %t3312, 0
  br i1 %t3313, label %Lthen_3313, label %Lelse_3313
Lthen_3313:
  %t3314 = load i32, ptr %s0
  %t3315 = add i32 0, 0
  %t3316 = call i32 @dit_f1(i32 %t3314, i32 %t3315, i32 0, i32 0)
  store i32 %t3316, ptr %s4
  %t3317 = add i32 0, 0
  %t3318 = load i32, ptr %s0
  %t3319 = add i32 0, 0
  %t3320 = call i32 @dit_f1(i32 %t3318, i32 %t3319, i32 0, i32 0)
  store i32 %t3320, ptr %s5
  %t3321 = add i32 0, 0
  %t3322 = load i32, ptr %s0
  %t3323 = add i32 0, 0
  %t3324 = call i32 @dit_f1(i32 %t3322, i32 %t3323, i32 0, i32 0)
  store i32 %t3324, ptr %s6
  %t3325 = add i32 0, 0
  %t3326 = load i32, ptr %s0
  %t3327 = add i32 0, 0
  %t3328 = call i32 @dit_f1(i32 %t3326, i32 %t3327, i32 0, i32 0)
  store i32 %t3328, ptr %s7
  %t3329 = add i32 0, 0
  %t3330 = load i32, ptr %s0
  %t3331 = add i32 0, 0
  %t3332 = call i32 @dit_f3(i32 %t3330, i32 %t3331, i32 0, i32 0)
  store i32 %t3332, ptr %s3
  %t3333 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t3334 = add i32 0, 0
  %t3335 = load i32, ptr %s0
  %t3336 = load i32, ptr %s3
  %t3337 = call i32 @dit_f5(i32 %t3335, i32 %t3336, i32 0, i32 0)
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
  %t3338 = add i32 0, 0
  %t3339 = load i32, ptr %s0
  %t3340 = load i32, ptr %s4
  %t3341 = call i32 @dit_f5(i32 %t3339, i32 %t3340, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3342 = add i32 0, 0
  %t3343 = load i32, ptr %s0
  %t3344 = load i32, ptr %s5
  %t3345 = call i32 @dit_f5(i32 %t3343, i32 %t3344, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3346 = add i32 0, 0
  %t3347 = load i32, ptr %s0
  %t3348 = load i32, ptr %s6
  %t3349 = call i32 @dit_f5(i32 %t3347, i32 %t3348, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3350 = add i32 0, 0
  %t3351 = load i32, ptr %s0
  %t3352 = load i32, ptr %s7
  %t3353 = call i32 @dit_f5(i32 %t3351, i32 %t3352, i32 0, i32 0)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t3354 = add i32 0, 0
  %t3355 = load i32, ptr %s3
  br label %Lend_3313
Lelse_3313:
  %t3356 = load i32, ptr %s2
  %t3357 = add i32 0, 99
  %t3358 = icmp eq i32 %t3356, %t3357
  %t3359 = zext i1 %t3358 to i32
  %t3360 = icmp ne i32 %t3359, 0
  br i1 %t3360, label %Lthen_3360, label %Lelse_3360
Lthen_3360:
  %t3361 = add i32 0, 0
  store i32 %t3361, ptr %s4
  %t3362 = add i32 0, 0
  br label %Lwc_3363
Lwc_3363:
  %t3364 = load i32, ptr %s0
  %t3365 = add i32 %t3364, 1
  %t3366 = call ptr @dit_ptr(i32 %t3365)
  %t3367 = load i32, ptr %t3366, !tbaa !2
  %t3368 = load i32, ptr %s0
  %t3369 = add i32 %t3368, 2
  %t3370 = call ptr @dit_ptr(i32 %t3369)
  %t3371 = load i32, ptr %t3370, !tbaa !2
  %t3372 = icmp slt i32 %t3367, %t3371
  %t3373 = zext i1 %t3372 to i32
  %t3374 = icmp ne i32 %t3373, 0
  br i1 %t3374, label %Lthen_3374, label %Lelse_3374
Lthen_3374:
  %t3375 = load i32, ptr %s0
  %t3376 = call ptr @dit_ptr(i32 %t3375)
  %t3377 = load i32, ptr %t3376, !tbaa !2
  %t3378 = load i32, ptr %s0
  %t3379 = add i32 %t3378, 1
  %t3380 = call ptr @dit_ptr(i32 %t3379)
  %t3381 = load i32, ptr %t3380, !tbaa !2
  %t3382 = add i32 %t3377, 2
  %t3383 = call ptr @dit_ptr(i32 %t3382)
  %t3384 = load i32, ptr %t3383, !tbaa !2
  %t3385 = add i32 %t3384, %t3381
  %t3386 = call ptr @dit_ptr(i32 %t3385)
  %t3387 = load i32, ptr %t3386, !tbaa !2
  %t3388 = add i32 0, 47
  %t3389 = icmp sgt i32 %t3387, %t3388
  %t3390 = zext i1 %t3389 to i32
  %t3391 = icmp ne i32 %t3390, 0
  br i1 %t3391, label %Lthen_3391, label %Lelse_3391
Lthen_3391:
  %t3392 = load i32, ptr %s0
  %t3393 = call ptr @dit_ptr(i32 %t3392)
  %t3394 = load i32, ptr %t3393, !tbaa !2
  %t3395 = load i32, ptr %s0
  %t3396 = add i32 %t3395, 1
  %t3397 = call ptr @dit_ptr(i32 %t3396)
  %t3398 = load i32, ptr %t3397, !tbaa !2
  %t3399 = add i32 %t3394, 2
  %t3400 = call ptr @dit_ptr(i32 %t3399)
  %t3401 = load i32, ptr %t3400, !tbaa !2
  %t3402 = add i32 %t3401, %t3398
  %t3403 = call ptr @dit_ptr(i32 %t3402)
  %t3404 = load i32, ptr %t3403, !tbaa !2
  %t3405 = add i32 0, 58
  %t3406 = icmp slt i32 %t3404, %t3405
  %t3407 = zext i1 %t3406 to i32
  br label %Lend_3391
Lelse_3391:
  %t3408 = add i32 0, 0
  %t3409 = add i32 0, 1
  %t3410 = icmp eq i32 %t3408, %t3409
  %t3411 = zext i1 %t3410 to i32
  br label %Lend_3391
Lend_3391:
  %t3412 = phi i32 [ %t3407, %Lthen_3391 ], [ %t3411, %Lelse_3391 ]
  br label %Lend_3374
Lelse_3374:
  %t3413 = add i32 0, 0
  %t3414 = add i32 0, 1
  %t3415 = icmp eq i32 %t3413, %t3414
  %t3416 = zext i1 %t3415 to i32
  br label %Lend_3374
Lend_3374:
  %t3417 = phi i32 [ %t3412, %Lend_3391 ], [ %t3416, %Lelse_3374 ]
  %t3418 = icmp ne i32 %t3417, 0
  br i1 %t3418, label %Lwb_3363, label %Lwe_3363
Lwb_3363:
  %t3419 = load i32, ptr %s4
  %t3420 = add i32 0, 10
  %t3421 = mul i32 %t3419, %t3420
  %t3422 = load i32, ptr %s0
  %t3423 = call ptr @dit_ptr(i32 %t3422)
  %t3424 = load i32, ptr %t3423, !tbaa !2
  %t3425 = load i32, ptr %s0
  %t3426 = add i32 %t3425, 1
  %t3427 = call ptr @dit_ptr(i32 %t3426)
  %t3428 = load i32, ptr %t3427, !tbaa !2
  %t3429 = add i32 %t3424, 2
  %t3430 = call ptr @dit_ptr(i32 %t3429)
  %t3431 = load i32, ptr %t3430, !tbaa !2
  %t3432 = add i32 %t3431, %t3428
  %t3433 = call ptr @dit_ptr(i32 %t3432)
  %t3434 = load i32, ptr %t3433, !tbaa !2
  %t3435 = add i32 0, 48
  %t3436 = sub i32 %t3434, %t3435
  %t3437 = add i32 %t3421, %t3436
  store i32 %t3437, ptr %s4
  %t3438 = add i32 0, 0
  %t3439 = load i32, ptr %s0
  %t3440 = load i32, ptr %s0
  %t3441 = add i32 %t3440, 1
  %t3442 = call ptr @dit_ptr(i32 %t3441)
  %t3443 = load i32, ptr %t3442, !tbaa !2
  %t3444 = add i32 0, 1
  %t3445 = add i32 %t3443, %t3444
  %t3446 = add i32 %t3439, 1
  %t3447 = call ptr @dit_ptr(i32 %t3446)
  store i32 %t3445, ptr %t3447, !tbaa !2
  %t3448 = add i32 0, 0
  br label %Lwc_3363
Lwe_3363:
  %t3449 = add i32 0, 0
  %t3450 = load i32, ptr %s4
  %t3451 = add i32 0, 256
  %t3452 = icmp slt i32 %t3450, %t3451
  %t3453 = zext i1 %t3452 to i32
  %t3454 = icmp ne i32 %t3453, 0
  br i1 %t3454, label %Lthen_3454, label %Lelse_3454
Lthen_3454:
  %t3455 = load i32, ptr %s4
  %t3456 = call ptr @dit_ptr(i32 %t3455)
  %t3457 = load i32, ptr %t3456, !tbaa !2
  br label %Lend_3454
Lelse_3454:
  %t3458 = add i32 0, 2
  br label %Lend_3454
Lend_3454:
  %t3459 = phi i32 [ %t3457, %Lthen_3454 ], [ %t3458, %Lelse_3454 ]
  store i32 %t3459, ptr %s2
  %t3460 = add i32 0, 0
  %t3461 = load i32, ptr %s2
  %t3462 = add i32 0, 0
  %t3463 = icmp sgt i32 %t3461, %t3462
  %t3464 = zext i1 %t3463 to i32
  %t3465 = icmp ne i32 %t3464, 0
  br i1 %t3465, label %Lthen_3465, label %Lelse_3465
Lthen_3465:
  %t3466 = load i32, ptr %s0
  %t3467 = add i32 0, 0
  %t3468 = call i32 @dit_f1(i32 %t3466, i32 %t3467, i32 0, i32 0)
  br label %Lend_3465
Lelse_3465:
  %t3469 = add i32 0, -1
  br label %Lend_3465
Lend_3465:
  %t3470 = phi i32 [ %t3468, %Lthen_3465 ], [ %t3469, %Lelse_3465 ]
  store i32 %t3470, ptr %s1
  %t3471 = add i32 0, 0
  %t3472 = load i32, ptr %s2
  %t3473 = add i32 0, 1
  %t3474 = icmp sgt i32 %t3472, %t3473
  %t3475 = zext i1 %t3474 to i32
  %t3476 = icmp ne i32 %t3475, 0
  br i1 %t3476, label %Lthen_3476, label %Lelse_3476
Lthen_3476:
  %t3477 = load i32, ptr %s0
  %t3478 = add i32 0, 0
  %t3479 = call i32 @dit_f1(i32 %t3477, i32 %t3478, i32 0, i32 0)
  br label %Lend_3476
Lelse_3476:
  %t3480 = add i32 0, -1
  br label %Lend_3476
Lend_3476:
  %t3481 = phi i32 [ %t3479, %Lthen_3476 ], [ %t3480, %Lelse_3476 ]
  store i32 %t3481, ptr %s5
  %t3482 = add i32 0, 0
  %t3483 = load i32, ptr %s2
  %t3484 = add i32 0, 2
  %t3485 = icmp sgt i32 %t3483, %t3484
  %t3486 = zext i1 %t3485 to i32
  %t3487 = icmp ne i32 %t3486, 0
  br i1 %t3487, label %Lthen_3487, label %Lelse_3487
Lthen_3487:
  %t3488 = load i32, ptr %s0
  %t3489 = add i32 0, 0
  %t3490 = call i32 @dit_f1(i32 %t3488, i32 %t3489, i32 0, i32 0)
  br label %Lend_3487
Lelse_3487:
  %t3491 = add i32 0, -1
  br label %Lend_3487
Lend_3487:
  %t3492 = phi i32 [ %t3490, %Lthen_3487 ], [ %t3491, %Lelse_3487 ]
  store i32 %t3492, ptr %s6
  %t3493 = add i32 0, 0
  %t3494 = load i32, ptr %s2
  %t3495 = add i32 0, 3
  %t3496 = icmp sgt i32 %t3494, %t3495
  %t3497 = zext i1 %t3496 to i32
  %t3498 = icmp ne i32 %t3497, 0
  br i1 %t3498, label %Lthen_3498, label %Lelse_3498
Lthen_3498:
  %t3499 = load i32, ptr %s0
  %t3500 = add i32 0, 0
  %t3501 = call i32 @dit_f1(i32 %t3499, i32 %t3500, i32 0, i32 0)
  br label %Lend_3498
Lelse_3498:
  %t3502 = add i32 0, -1
  br label %Lend_3498
Lend_3498:
  %t3503 = phi i32 [ %t3501, %Lthen_3498 ], [ %t3502, %Lelse_3498 ]
  store i32 %t3503, ptr %s7
  %t3504 = add i32 0, 0
  %t3505 = load i32, ptr %s0
  %t3506 = add i32 0, 0
  %t3507 = call i32 @dit_f3(i32 %t3505, i32 %t3506, i32 0, i32 0)
  store i32 %t3507, ptr %s3
  %t3508 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t3509 = add i32 0, 0
  %t3510 = load i32, ptr %s0
  %t3511 = load i32, ptr %s3
  %t3512 = call i32 @dit_f5(i32 %t3510, i32 %t3511, i32 0, i32 0)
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
  %t3513 = add i32 0, 0
  %t3514 = load i32, ptr %s0
  %t3515 = load i32, ptr %s4
  %t3516 = call i32 @dit_f2(i32 %t3514, i32 %t3515, i32 0, i32 0)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3517 = add i32 0, 0
  %t3518 = load i32, ptr %s1
  %t3519 = add i32 0, 0
  %t3520 = icmp slt i32 %t3518, %t3519
  %t3521 = zext i1 %t3520 to i32
  %t3522 = icmp ne i32 %t3521, 0
  br i1 %t3522, label %Lthen_3522, label %Lelse_3522
Lthen_3522:
  call i32 @putchar(i32 48)
  %t3523 = add i32 0, 0
  br label %Lend_3522
Lelse_3522:
  %t3524 = load i32, ptr %s0
  %t3525 = load i32, ptr %s1
  %t3526 = call i32 @dit_f5(i32 %t3524, i32 %t3525, i32 0, i32 0)
  br label %Lend_3522
Lend_3522:
  %t3527 = phi i32 [ %t3523, %Lthen_3522 ], [ %t3526, %Lelse_3522 ]
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3528 = add i32 0, 0
  %t3529 = load i32, ptr %s5
  %t3530 = add i32 0, 0
  %t3531 = icmp slt i32 %t3529, %t3530
  %t3532 = zext i1 %t3531 to i32
  %t3533 = icmp ne i32 %t3532, 0
  br i1 %t3533, label %Lthen_3533, label %Lelse_3533
Lthen_3533:
  call i32 @putchar(i32 48)
  %t3534 = add i32 0, 0
  br label %Lend_3533
Lelse_3533:
  %t3535 = load i32, ptr %s0
  %t3536 = load i32, ptr %s5
  %t3537 = call i32 @dit_f5(i32 %t3535, i32 %t3536, i32 0, i32 0)
  br label %Lend_3533
Lend_3533:
  %t3538 = phi i32 [ %t3534, %Lthen_3533 ], [ %t3537, %Lelse_3533 ]
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3539 = add i32 0, 0
  %t3540 = load i32, ptr %s6
  %t3541 = add i32 0, 0
  %t3542 = icmp slt i32 %t3540, %t3541
  %t3543 = zext i1 %t3542 to i32
  %t3544 = icmp ne i32 %t3543, 0
  br i1 %t3544, label %Lthen_3544, label %Lelse_3544
Lthen_3544:
  call i32 @putchar(i32 48)
  %t3545 = add i32 0, 0
  br label %Lend_3544
Lelse_3544:
  %t3546 = load i32, ptr %s0
  %t3547 = load i32, ptr %s6
  %t3548 = call i32 @dit_f5(i32 %t3546, i32 %t3547, i32 0, i32 0)
  br label %Lend_3544
Lend_3544:
  %t3549 = phi i32 [ %t3545, %Lthen_3544 ], [ %t3548, %Lelse_3544 ]
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3550 = add i32 0, 0
  %t3551 = load i32, ptr %s7
  %t3552 = add i32 0, 0
  %t3553 = icmp slt i32 %t3551, %t3552
  %t3554 = zext i1 %t3553 to i32
  %t3555 = icmp ne i32 %t3554, 0
  br i1 %t3555, label %Lthen_3555, label %Lelse_3555
Lthen_3555:
  call i32 @putchar(i32 48)
  %t3556 = add i32 0, 0
  br label %Lend_3555
Lelse_3555:
  %t3557 = load i32, ptr %s0
  %t3558 = load i32, ptr %s7
  %t3559 = call i32 @dit_f5(i32 %t3557, i32 %t3558, i32 0, i32 0)
  br label %Lend_3555
Lend_3555:
  %t3560 = phi i32 [ %t3556, %Lthen_3555 ], [ %t3559, %Lelse_3555 ]
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t3561 = add i32 0, 0
  %t3562 = load i32, ptr %s3
  br label %Lend_3360
Lelse_3360:
  %t3563 = add i32 0, 0
  store i32 %t3563, ptr %s4
  %t3564 = add i32 0, 0
  %t3565 = load i32, ptr %s0
  %t3566 = add i32 %t3565, 1
  %t3567 = call ptr @dit_ptr(i32 %t3566)
  %t3568 = load i32, ptr %t3567, !tbaa !2
  %t3569 = load i32, ptr %s0
  %t3570 = add i32 %t3569, 2
  %t3571 = call ptr @dit_ptr(i32 %t3570)
  %t3572 = load i32, ptr %t3571, !tbaa !2
  %t3573 = icmp slt i32 %t3568, %t3572
  %t3574 = zext i1 %t3573 to i32
  %t3575 = icmp ne i32 %t3574, 0
  br i1 %t3575, label %Lthen_3575, label %Lelse_3575
Lthen_3575:
  %t3576 = load i32, ptr %s0
  %t3577 = call ptr @dit_ptr(i32 %t3576)
  %t3578 = load i32, ptr %t3577, !tbaa !2
  %t3579 = load i32, ptr %s0
  %t3580 = add i32 %t3579, 1
  %t3581 = call ptr @dit_ptr(i32 %t3580)
  %t3582 = load i32, ptr %t3581, !tbaa !2
  %t3583 = add i32 %t3578, 2
  %t3584 = call ptr @dit_ptr(i32 %t3583)
  %t3585 = load i32, ptr %t3584, !tbaa !2
  %t3586 = add i32 %t3585, %t3582
  %t3587 = call ptr @dit_ptr(i32 %t3586)
  %t3588 = load i32, ptr %t3587, !tbaa !2
  %t3589 = add i32 0, 63
  %t3590 = icmp eq i32 %t3588, %t3589
  %t3591 = zext i1 %t3590 to i32
  %t3592 = icmp ne i32 %t3591, 0
  br i1 %t3592, label %Lthen_3592, label %Lelse_3592
Lthen_3592:
  %t3593 = add i32 0, 1
  store i32 %t3593, ptr %s4
  %t3594 = add i32 0, 0
  %t3595 = load i32, ptr %s0
  %t3596 = load i32, ptr %s0
  %t3597 = add i32 %t3596, 1
  %t3598 = call ptr @dit_ptr(i32 %t3597)
  %t3599 = load i32, ptr %t3598, !tbaa !2
  %t3600 = add i32 0, 1
  %t3601 = add i32 %t3599, %t3600
  %t3602 = add i32 %t3595, 1
  %t3603 = call ptr @dit_ptr(i32 %t3602)
  store i32 %t3601, ptr %t3603, !tbaa !2
  %t3604 = add i32 0, 0
  br label %Lend_3592
Lelse_3592:
  %t3605 = add i32 0, 0
  store i32 %t3605, ptr %s4
  %t3606 = add i32 0, 0
  br label %Lend_3592
Lend_3592:
  %t3607 = phi i32 [ %t3604, %Lthen_3592 ], [ %t3606, %Lelse_3592 ]
  br label %Lend_3575
Lelse_3575:
  %t3608 = add i32 0, 0
  store i32 %t3608, ptr %s4
  %t3609 = add i32 0, 0
  br label %Lend_3575
Lend_3575:
  %t3610 = phi i32 [ %t3607, %Lend_3592 ], [ %t3609, %Lelse_3575 ]
  %t3611 = load i32, ptr %s0
  %t3612 = add i32 0, 0
  %t3613 = call i32 @dit_f1(i32 %t3611, i32 %t3612, i32 0, i32 0)
  store i32 %t3613, ptr %s5
  %t3614 = add i32 0, 0
  %t3615 = load i32, ptr %s0
  %t3616 = add i32 0, 0
  %t3617 = call i32 @dit_f1(i32 %t3615, i32 %t3616, i32 0, i32 0)
  store i32 %t3617, ptr %s6
  %t3618 = add i32 0, 0
  %t3619 = load i32, ptr %s0
  %t3620 = add i32 0, 0
  %t3621 = call i32 @dit_f3(i32 %t3619, i32 %t3620, i32 0, i32 0)
  store i32 %t3621, ptr %s3
  %t3622 = add i32 0, 0
  %t3623 = load i32, ptr %s4
  %t3624 = add i32 0, 1
  %t3625 = icmp eq i32 %t3623, %t3624
  %t3626 = zext i1 %t3625 to i32
  %t3627 = icmp ne i32 %t3626, 0
  br i1 %t3627, label %Lthen_3627, label %Lelse_3627
Lthen_3627:
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t3628 = add i32 0, 0
  %t3629 = load i32, ptr %s0
  %t3630 = load i32, ptr %s3
  %t3631 = call i32 @dit_f5(i32 %t3629, i32 %t3630, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t3632 = add i32 0, 0
  %t3633 = load i32, ptr %s2
  %t3634 = add i32 0, 43
  %t3635 = icmp eq i32 %t3633, %t3634
  %t3636 = zext i1 %t3635 to i32
  %t3637 = icmp ne i32 %t3636, 0
  br i1 %t3637, label %Lthen_3637, label %Lelse_3637
Lthen_3637:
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
  %t3638 = add i32 0, 0
  br label %Lend_3637
Lelse_3637:
  %t3639 = load i32, ptr %s2
  %t3640 = add i32 0, 45
  %t3641 = icmp eq i32 %t3639, %t3640
  %t3642 = zext i1 %t3641 to i32
  %t3643 = icmp ne i32 %t3642, 0
  br i1 %t3643, label %Lthen_3643, label %Lelse_3643
Lthen_3643:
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
  %t3644 = add i32 0, 0
  br label %Lend_3643
Lelse_3643:
  %t3645 = load i32, ptr %s2
  %t3646 = add i32 0, 42
  %t3647 = icmp eq i32 %t3645, %t3646
  %t3648 = zext i1 %t3647 to i32
  %t3649 = icmp ne i32 %t3648, 0
  br i1 %t3649, label %Lthen_3649, label %Lelse_3649
Lthen_3649:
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
  %t3650 = add i32 0, 0
  br label %Lend_3649
Lelse_3649:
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
  %t3651 = add i32 0, 0
  br label %Lend_3649
Lend_3649:
  %t3652 = phi i32 [ %t3650, %Lthen_3649 ], [ %t3651, %Lelse_3649 ]
  br label %Lend_3643
Lend_3643:
  %t3653 = phi i32 [ %t3644, %Lthen_3643 ], [ %t3652, %Lend_3649 ]
  br label %Lend_3637
Lend_3637:
  %t3654 = phi i32 [ %t3638, %Lthen_3637 ], [ %t3653, %Lend_3643 ]
  %t3655 = load i32, ptr %s0
  %t3656 = load i32, ptr %s5
  %t3657 = call i32 @dit_f5(i32 %t3655, i32 %t3656, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3658 = add i32 0, 0
  %t3659 = load i32, ptr %s0
  %t3660 = load i32, ptr %s6
  %t3661 = call i32 @dit_f5(i32 %t3659, i32 %t3660, i32 0, i32 0)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t3662 = add i32 0, 0
  %t3663 = load i32, ptr %s3
  br label %Lend_3627
Lelse_3627:
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t3664 = add i32 0, 0
  %t3665 = load i32, ptr %s0
  %t3666 = load i32, ptr %s3
  %t3667 = call i32 @dit_f5(i32 %t3665, i32 %t3666, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t3668 = add i32 0, 0
  %t3669 = load i32, ptr %s2
  %t3670 = add i32 0, 43
  %t3671 = icmp eq i32 %t3669, %t3670
  %t3672 = zext i1 %t3671 to i32
  %t3673 = icmp ne i32 %t3672, 0
  br i1 %t3673, label %Lthen_3673, label %Lelse_3673
Lthen_3673:
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3674 = add i32 0, 0
  br label %Lend_3673
Lelse_3673:
  %t3675 = load i32, ptr %s2
  %t3676 = add i32 0, 45
  %t3677 = icmp eq i32 %t3675, %t3676
  %t3678 = zext i1 %t3677 to i32
  %t3679 = icmp ne i32 %t3678, 0
  br i1 %t3679, label %Lthen_3679, label %Lelse_3679
Lthen_3679:
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3680 = add i32 0, 0
  br label %Lend_3679
Lelse_3679:
  %t3681 = load i32, ptr %s2
  %t3682 = add i32 0, 42
  %t3683 = icmp eq i32 %t3681, %t3682
  %t3684 = zext i1 %t3683 to i32
  %t3685 = icmp ne i32 %t3684, 0
  br i1 %t3685, label %Lthen_3685, label %Lelse_3685
Lthen_3685:
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3686 = add i32 0, 0
  br label %Lend_3685
Lelse_3685:
  %t3687 = load i32, ptr %s2
  %t3688 = add i32 0, 47
  %t3689 = icmp eq i32 %t3687, %t3688
  %t3690 = zext i1 %t3689 to i32
  %t3691 = icmp ne i32 %t3690, 0
  br i1 %t3691, label %Lthen_3691, label %Lelse_3691
Lthen_3691:
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3692 = add i32 0, 0
  br label %Lend_3691
Lelse_3691:
  %t3693 = load i32, ptr %s2
  %t3694 = add i32 0, 61
  %t3695 = icmp eq i32 %t3693, %t3694
  %t3696 = zext i1 %t3695 to i32
  %t3697 = icmp ne i32 %t3696, 0
  br i1 %t3697, label %Lthen_3697, label %Lelse_3697
Lthen_3697:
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
  %t3698 = add i32 0, 0
  br label %Lend_3697
Lelse_3697:
  %t3699 = load i32, ptr %s2
  %t3700 = add i32 0, 33
  %t3701 = icmp eq i32 %t3699, %t3700
  %t3702 = zext i1 %t3701 to i32
  %t3703 = icmp ne i32 %t3702, 0
  br i1 %t3703, label %Lthen_3703, label %Lelse_3703
Lthen_3703:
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
  %t3704 = add i32 0, 0
  br label %Lend_3703
Lelse_3703:
  %t3705 = load i32, ptr %s2
  %t3706 = add i32 0, 60
  %t3707 = icmp eq i32 %t3705, %t3706
  %t3708 = zext i1 %t3707 to i32
  %t3709 = icmp ne i32 %t3708, 0
  br i1 %t3709, label %Lthen_3709, label %Lelse_3709
Lthen_3709:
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
  %t3710 = add i32 0, 0
  br label %Lend_3709
Lelse_3709:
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
  %t3711 = add i32 0, 0
  br label %Lend_3709
Lend_3709:
  %t3712 = phi i32 [ %t3710, %Lthen_3709 ], [ %t3711, %Lelse_3709 ]
  br label %Lend_3703
Lend_3703:
  %t3713 = phi i32 [ %t3704, %Lthen_3703 ], [ %t3712, %Lend_3709 ]
  br label %Lend_3697
Lend_3697:
  %t3714 = phi i32 [ %t3698, %Lthen_3697 ], [ %t3713, %Lend_3703 ]
  br label %Lend_3691
Lend_3691:
  %t3715 = phi i32 [ %t3692, %Lthen_3691 ], [ %t3714, %Lend_3697 ]
  br label %Lend_3685
Lend_3685:
  %t3716 = phi i32 [ %t3686, %Lthen_3685 ], [ %t3715, %Lend_3691 ]
  br label %Lend_3679
Lend_3679:
  %t3717 = phi i32 [ %t3680, %Lthen_3679 ], [ %t3716, %Lend_3685 ]
  br label %Lend_3673
Lend_3673:
  %t3718 = phi i32 [ %t3674, %Lthen_3673 ], [ %t3717, %Lend_3679 ]
  %t3719 = load i32, ptr %s0
  %t3720 = load i32, ptr %s5
  %t3721 = call i32 @dit_f5(i32 %t3719, i32 %t3720, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  %t3722 = add i32 0, 0
  %t3723 = load i32, ptr %s0
  %t3724 = load i32, ptr %s6
  %t3725 = call i32 @dit_f5(i32 %t3723, i32 %t3724, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t3726 = add i32 0, 0
  %t3727 = load i32, ptr %s2
  %t3728 = add i32 0, 61
  %t3729 = icmp eq i32 %t3727, %t3728
  %t3730 = zext i1 %t3729 to i32
  %t3731 = icmp ne i32 %t3730, 0
  br i1 %t3731, label %Lthen_3731, label %Lelse_3731
Lthen_3731:
  %t3732 = add i32 0, 1
  %t3733 = add i32 0, 1
  %t3734 = icmp eq i32 %t3732, %t3733
  %t3735 = zext i1 %t3734 to i32
  br label %Lend_3731
Lelse_3731:
  %t3736 = load i32, ptr %s2
  %t3737 = add i32 0, 33
  %t3738 = icmp eq i32 %t3736, %t3737
  %t3739 = zext i1 %t3738 to i32
  %t3740 = icmp ne i32 %t3739, 0
  br i1 %t3740, label %Lthen_3740, label %Lelse_3740
Lthen_3740:
  %t3741 = add i32 0, 1
  %t3742 = add i32 0, 1
  %t3743 = icmp eq i32 %t3741, %t3742
  %t3744 = zext i1 %t3743 to i32
  br label %Lend_3740
Lelse_3740:
  %t3745 = load i32, ptr %s2
  %t3746 = add i32 0, 60
  %t3747 = icmp eq i32 %t3745, %t3746
  %t3748 = zext i1 %t3747 to i32
  %t3749 = icmp ne i32 %t3748, 0
  br i1 %t3749, label %Lthen_3749, label %Lelse_3749
Lthen_3749:
  %t3750 = add i32 0, 1
  %t3751 = add i32 0, 1
  %t3752 = icmp eq i32 %t3750, %t3751
  %t3753 = zext i1 %t3752 to i32
  br label %Lend_3749
Lelse_3749:
  %t3754 = load i32, ptr %s2
  %t3755 = add i32 0, 62
  %t3756 = icmp eq i32 %t3754, %t3755
  %t3757 = zext i1 %t3756 to i32
  br label %Lend_3749
Lend_3749:
  %t3758 = phi i32 [ %t3753, %Lthen_3749 ], [ %t3757, %Lelse_3749 ]
  br label %Lend_3740
Lend_3740:
  %t3759 = phi i32 [ %t3744, %Lthen_3740 ], [ %t3758, %Lend_3749 ]
  br label %Lend_3731
Lend_3731:
  %t3760 = phi i32 [ %t3735, %Lthen_3731 ], [ %t3759, %Lend_3740 ]
  %t3761 = icmp ne i32 %t3760, 0
  br i1 %t3761, label %Lthen_3761, label %Lelse_3761
Lthen_3761:
  %t3762 = load i32, ptr %s0
  %t3763 = add i32 0, 0
  %t3764 = call i32 @dit_f3(i32 %t3762, i32 %t3763, i32 0, i32 0)
  store i32 %t3764, ptr %s7
  %t3765 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t3766 = add i32 0, 0
  %t3767 = load i32, ptr %s0
  %t3768 = load i32, ptr %s7
  %t3769 = call i32 @dit_f5(i32 %t3767, i32 %t3768, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t3770 = add i32 0, 0
  call i32 @putchar(i32 122)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 120)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  %t3771 = add i32 0, 0
  %t3772 = load i32, ptr %s0
  %t3773 = load i32, ptr %s3
  %t3774 = call i32 @dit_f5(i32 %t3772, i32 %t3773, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 10)
  %t3775 = add i32 0, 0
  %t3776 = load i32, ptr %s7
  br label %Lend_3761
Lelse_3761:
  %t3777 = load i32, ptr %s3
  br label %Lend_3761
Lend_3761:
  %t3778 = phi i32 [ %t3776, %Lthen_3761 ], [ %t3777, %Lelse_3761 ]
  br label %Lend_3627
Lend_3627:
  %t3779 = phi i32 [ %t3663, %Lend_3637 ], [ %t3778, %Lend_3761 ]
  br label %Lend_3360
Lend_3360:
  %t3780 = phi i32 [ %t3562, %Lend_3555 ], [ %t3779, %Lend_3627 ]
  br label %Lend_3313
Lend_3313:
  %t3781 = phi i32 [ %t3355, %Lthen_3313 ], [ %t3780, %Lend_3360 ]
  br label %Lend_3266
Lend_3266:
  %t3782 = phi i32 [ %t3308, %Lthen_3266 ], [ %t3781, %Lend_3313 ]
  br label %Lend_3227
Lend_3227:
  %t3783 = phi i32 [ %t3261, %Lthen_3227 ], [ %t3782, %Lend_3266 ]
  br label %Lend_3203
Lend_3203:
  %t3784 = phi i32 [ %t3222, %Lthen_3203 ], [ %t3783, %Lend_3227 ]
  br label %Lend_3182
Lend_3182:
  %t3785 = phi i32 [ %t3198, %Lthen_3182 ], [ %t3784, %Lend_3203 ]
  br label %Lend_3161
Lend_3161:
  %t3786 = phi i32 [ %t3177, %Lthen_3161 ], [ %t3785, %Lend_3182 ]
  br label %Lend_3114
Lend_3114:
  %t3787 = phi i32 [ %t3156, %Lthen_3114 ], [ %t3786, %Lend_3161 ]
  br label %Lend_3081
Lend_3081:
  %t3788 = phi i32 [ %t3109, %Lthen_3081 ], [ %t3787, %Lend_3114 ]
  br label %Lend_2963
Lend_2963:
  %t3789 = phi i32 [ %t3076, %Lthen_2963 ], [ %t3788, %Lend_3081 ]
  br label %Lend_2895
Lend_2895:
  %t3790 = phi i32 [ %t2958, %Lthen_2895 ], [ %t3789, %Lend_2963 ]
  br label %Lend_2806
Lend_2806:
  %t3791 = phi i32 [ %t2890, %Lthen_2806 ], [ %t3790, %Lend_2895 ]
  br label %Lend_2714
Lend_2714:
  %t3792 = phi i32 [ %t2801, %Lthen_2714 ], [ %t3791, %Lend_2806 ]
  br label %Lend_2687
Lend_2687:
  %t3793 = phi i32 [ %t2709, %Lthen_2687 ], [ %t3792, %Lend_2714 ]
  br label %Lend_2640
Lend_2640:
  %t3794 = phi i32 [ %t2682, %Lthen_2640 ], [ %t3793, %Lend_2687 ]
  br label %Lend_2628
Lend_2628:
  %t3795 = phi i32 [ %t2635, %Lthen_2628 ], [ %t3794, %Lend_2640 ]
  br label %Lend_2616
Lend_2616:
  %t3796 = phi i32 [ %t2623, %Lthen_2616 ], [ %t3795, %Lend_2628 ]
  br label %Lend_2584
Lend_2584:
  %t3797 = phi i32 [ %t2611, %Lthen_2584 ], [ %t3796, %Lend_2616 ]
  br label %Lend_2561
Lend_2561:
  %t3798 = phi i32 [ %t2579, %Lthen_2561 ], [ %t3797, %Lend_2584 ]
  br label %Lend_2468
Lend_2468:
  %t3799 = phi i32 [ %t2556, %Lwe_2500 ], [ %t3798, %Lend_2561 ]
  br label %Lend_2114
Lend_2114:
  %t3800 = phi i32 [ %t2463, %Lwe_2378 ], [ %t3799, %Lend_2468 ]
  br label %Lend_1816
Lend_1816:
  %t3801 = phi i32 [ %t2109, %Lwe_1864 ], [ %t3800, %Lend_2114 ]
  br label %Lend_1696
Lend_1696:
  %t3802 = phi i32 [ %t1811, %Lend_1713 ], [ %t3801, %Lend_1816 ]
  br label %Lend_1427
Lend_1427:
  %t3803 = phi i32 [ %t1691, %Lwe_1600 ], [ %t3802, %Lend_1696 ]
  br label %Lend_1322
Lend_1322:
  %t3804 = phi i32 [ %t1422, %Lwe_1382 ], [ %t3803, %Lend_1427 ]
  br label %Lend_1256
Lend_1256:
  %t3805 = phi i32 [ %t1317, %Lend_1277 ], [ %t3804, %Lend_1322 ]
  br label %Lend_1190
Lend_1190:
  %t3806 = phi i32 [ %t1251, %Lend_1211 ], [ %t3805, %Lend_1256 ]
  br label %Lend_1147
Lend_1147:
  %t3807 = phi i32 [ %t1185, %Lend_1168 ], [ %t3806, %Lend_1190 ]
  br label %Lend_1081
Lend_1081:
  %t3808 = phi i32 [ %t1142, %Lend_1102 ], [ %t3807, %Lend_1147 ]
  br label %Lend_1015
Lend_1015:
  %t3809 = phi i32 [ %t1076, %Lend_1036 ], [ %t3808, %Lend_1081 ]
  br label %Lend_965
Lend_965:
  %t3810 = phi i32 [ %t1010, %Lend_986 ], [ %t3809, %Lend_1015 ]
  br label %Lend_915
Lend_915:
  %t3811 = phi i32 [ %t960, %Lend_936 ], [ %t3810, %Lend_965 ]
  br label %Lend_865
Lend_865:
  %t3812 = phi i32 [ %t910, %Lend_886 ], [ %t3811, %Lend_915 ]
  br label %Lend_813
Lend_813:
  %t3813 = phi i32 [ %t860, %Lend_834 ], [ %t3812, %Lend_865 ]
  br label %Lend_770
Lend_770:
  %t3814 = phi i32 [ %t808, %Lend_791 ], [ %t3813, %Lend_813 ]
  br label %Lend_713
Lend_713:
  %t3815 = phi i32 [ %t765, %Lend_734 ], [ %t3814, %Lend_770 ]
  br label %Lend_665
Lend_665:
  %t3816 = phi i32 [ %t708, %Lend_682 ], [ %t3815, %Lend_713 ]
  br label %Lend_617
Lend_617:
  %t3817 = phi i32 [ %t660, %Lend_634 ], [ %t3816, %Lend_665 ]
  br label %Lend_578
Lend_578:
  %t3818 = phi i32 [ %t612, %Lend_595 ], [ %t3817, %Lend_617 ]
  br label %Lend_489
Lend_489:
  %t3819 = phi i32 [ %t573, %Lthen_489 ], [ %t3818, %Lend_578 ]
  br label %Lend_328
Lend_328:
  %t3820 = phi i32 [ %t484, %Lthen_328 ], [ %t3819, %Lend_489 ]
  br label %Lend_276
Lend_276:
  %t3821 = phi i32 [ %t323, %Lend_305 ], [ %t3820, %Lend_328 ]
  br label %Lend_264
Lend_264:
  %t3822 = phi i32 [ %t271, %Lthen_264 ], [ %t3821, %Lend_276 ]
  br label %Lend_231
Lend_231:
  %t3823 = phi i32 [ %t259, %Lend_249 ], [ %t3822, %Lend_264 ]
  br label %Lend_208
Lend_208:
  %t3824 = phi i32 [ %t226, %Lthen_208 ], [ %t3823, %Lend_231 ]
  br label %Lend_190
Lend_190:
  %t3825 = phi i32 [ %t203, %Lthen_190 ], [ %t3824, %Lend_208 ]
  br label %Lend_53
Lend_53:
  %t3826 = phi i32 [ %t175, %Lwe_93 ], [ %t3825, %Lend_190 ]
  ret i32 %t3826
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

define i32 @main() {
  call i32 @dit_f0(i32 0, i32 0, i32 0, i32 0)
  ret i32 0
}
