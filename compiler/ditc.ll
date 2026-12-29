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
  ret i32 -1
}
define internal i32 @dit_tcp_accept(i32 %fd) {
  ret i32 -1
}
define internal i32 @dit_tcp_recv(i32 %fd, i32 %buf, i32 %max) {
  ret i32 -1
}
define internal i32 @dit_tcp_send(i32 %fd, i32 %buf, i32 %len) {
  ret i32 -1
}
define internal i32 @dit_fd_close(i32 %fd) {
  ret i32 -1
}
define internal i32 @dit_fork() {
  ret i32 -1
}
define internal i32 @dit_qsend(i32 %fd, i32 %len) {
  ret i32 0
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
  %t20 = add i32 0, 32768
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
  %t1508 = add i32 0, 0
  store i32 %t1508, ptr %s7
  %t1509 = add i32 0, 0
  %t1510 = load i32, ptr %s0
  %t1511 = add i32 0, 0
  %t1512 = call i32 @dit_f4(i32 %t1510, i32 %t1511, i32 0, i32 0)
  store i32 %t1512, ptr %s4
  %t1513 = add i32 0, 0
  br label %Lwc_1514
Lwc_1514:
  %t1515 = load i32, ptr %s4
  %t1516 = add i32 0, 34
  %t1517 = icmp ne i32 %t1515, %t1516
  %t1518 = zext i1 %t1517 to i32
  %t1519 = icmp ne i32 %t1518, 0
  br i1 %t1519, label %Lwb_1514, label %Lwe_1514
Lwb_1514:
  %t1520 = load i32, ptr %s4
  %t1521 = add i32 0, 92
  %t1522 = icmp eq i32 %t1520, %t1521
  %t1523 = zext i1 %t1522 to i32
  %t1524 = icmp ne i32 %t1523, 0
  br i1 %t1524, label %Lthen_1524, label %Lelse_1524
Lthen_1524:
  %t1525 = load i32, ptr %s0
  %t1526 = add i32 0, 0
  %t1527 = call i32 @dit_f4(i32 %t1525, i32 %t1526, i32 0, i32 0)
  store i32 %t1527, ptr %s6
  %t1528 = add i32 0, 0
  %t1529 = add i32 0, 0
  br label %Lend_1524
Lelse_1524:
  %t1530 = add i32 0, 0
  br label %Lend_1524
Lend_1524:
  %t1531 = phi i32 [ %t1529, %Lthen_1524 ], [ %t1530, %Lelse_1524 ]
  %t1532 = load i32, ptr %s7
  %t1533 = add i32 0, 1
  %t1534 = add i32 %t1532, %t1533
  store i32 %t1534, ptr %s7
  %t1535 = add i32 0, 0
  %t1536 = load i32, ptr %s0
  %t1537 = add i32 0, 0
  %t1538 = call i32 @dit_f4(i32 %t1536, i32 %t1537, i32 0, i32 0)
  store i32 %t1538, ptr %s4
  %t1539 = add i32 0, 0
  br label %Lwc_1514
Lwe_1514:
  %t1540 = add i32 0, 0
  %t1541 = load i32, ptr %s0
  %t1542 = add i32 0, 0
  %t1543 = call i32 @dit_f3(i32 %t1541, i32 %t1542, i32 0, i32 0)
  store i32 %t1543, ptr %s3
  %t1544 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t1545 = add i32 0, 0
  %t1546 = load i32, ptr %s0
  %t1547 = load i32, ptr %s3
  %t1548 = call i32 @dit_f5(i32 %t1546, i32 %t1547, i32 0, i32 0)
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
  %t1549 = add i32 0, 0
  %t1550 = load i32, ptr %s0
  %t1551 = load i32, ptr %s5
  %t1552 = call i32 @dit_f5(i32 %t1550, i32 %t1551, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t1553 = add i32 0, 0
  %t1554 = load i32, ptr %s0
  %t1555 = load i32, ptr %s7
  %t1556 = call i32 @dit_f2(i32 %t1554, i32 %t1555, i32 0, i32 0)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t1557 = add i32 0, 0
  %t1558 = load i32, ptr %s3
  br label %Lend_1427
Lelse_1427:
  %t1559 = load i32, ptr %s2
  %t1560 = add i32 0, 73
  %t1561 = icmp eq i32 %t1559, %t1560
  %t1562 = zext i1 %t1561 to i32
  %t1563 = icmp ne i32 %t1562, 0
  br i1 %t1563, label %Lthen_1563, label %Lelse_1563
Lthen_1563:
  %t1564 = load i32, ptr %s0
  %t1565 = add i32 %t1564, 7
  %t1566 = call ptr @dit_ptr(i32 %t1565)
  %t1567 = load i32, ptr %t1566, !tbaa !2
  %t1568 = load i32, ptr %s0
  %t1569 = add i32 %t1568, 7
  %t1570 = call ptr @dit_ptr(i32 %t1569)
  %t1571 = load i32, ptr %t1570, !tbaa !2
  %t1572 = add i32 0, 2
  %t1573 = sdiv i32 %t1571, %t1572
  %t1574 = add i32 0, 2
  %t1575 = mul i32 %t1573, %t1574
  %t1576 = sub i32 %t1567, %t1575
  %t1577 = add i32 0, 0
  %t1578 = icmp eq i32 %t1576, %t1577
  %t1579 = zext i1 %t1578 to i32
  %t1580 = icmp ne i32 %t1579, 0
  br i1 %t1580, label %Lthen_1580, label %Lelse_1580
Lthen_1580:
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
  %t1581 = add i32 0, 0
  %t1582 = add i32 0, -1
  %t1583 = call i32 @dit_alloc(i32 %t1582)
  %t1584 = add i32 0, 0
  br label %Lend_1580
Lelse_1580:
  %t1585 = add i32 0, 0
  br label %Lend_1580
Lend_1580:
  %t1586 = phi i32 [ %t1584, %Lthen_1580 ], [ %t1585, %Lelse_1580 ]
  %t1587 = load i32, ptr %s0
  %t1588 = add i32 0, 0
  %t1589 = call i32 @dit_f3(i32 %t1587, i32 %t1588, i32 0, i32 0)
  store i32 %t1589, ptr %s4
  %t1590 = add i32 0, 0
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
  %t1591 = add i32 0, 0
  %t1592 = load i32, ptr %s0
  %t1593 = load i32, ptr %s4
  %t1594 = call i32 @dit_f2(i32 %t1592, i32 %t1593, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t1595 = add i32 0, 0
  call i32 @putchar(i32 76)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 95)
  %t1596 = add i32 0, 0
  %t1597 = load i32, ptr %s0
  %t1598 = load i32, ptr %s4
  %t1599 = call i32 @dit_f2(i32 %t1597, i32 %t1598, i32 0, i32 0)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  %t1600 = add i32 0, 0
  %t1601 = load i32, ptr %s0
  %t1602 = add i32 0, 0
  %t1603 = call i32 @dit_f3(i32 %t1601, i32 %t1602, i32 0, i32 0)
  store i32 %t1603, ptr %s5
  %t1604 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t1605 = add i32 0, 0
  %t1606 = load i32, ptr %s0
  %t1607 = load i32, ptr %s5
  %t1608 = call i32 @dit_f5(i32 %t1606, i32 %t1607, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t1609 = add i32 0, 0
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
  %t1610 = add i32 0, 0
  %t1611 = load i32, ptr %s0
  %t1612 = add i32 0, 0
  %t1613 = call i32 @dit_f3(i32 %t1611, i32 %t1612, i32 0, i32 0)
  store i32 %t1613, ptr %s6
  %t1614 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t1615 = add i32 0, 0
  %t1616 = load i32, ptr %s0
  %t1617 = load i32, ptr %s6
  %t1618 = call i32 @dit_f5(i32 %t1616, i32 %t1617, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t1619 = add i32 0, 0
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
  %t1620 = add i32 0, 0
  %t1621 = load i32, ptr %s0
  %t1622 = load i32, ptr %s5
  %t1623 = call i32 @dit_f5(i32 %t1621, i32 %t1622, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 45)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 10)
  %t1624 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  %t1625 = add i32 0, 0
  %t1626 = load i32, ptr %s0
  %t1627 = load i32, ptr %s6
  %t1628 = call i32 @dit_f5(i32 %t1626, i32 %t1627, i32 0, i32 0)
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
  %t1629 = add i32 0, 0
  %t1630 = load i32, ptr %s0
  %t1631 = load i32, ptr %s4
  %t1632 = call i32 @dit_f2(i32 %t1630, i32 %t1631, i32 0, i32 0)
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
  %t1633 = add i32 0, 0
  %t1634 = load i32, ptr %s0
  %t1635 = load i32, ptr %s4
  %t1636 = call i32 @dit_f2(i32 %t1634, i32 %t1635, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t1637 = add i32 0, 0
  call i32 @putchar(i32 76)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 95)
  %t1638 = add i32 0, 0
  %t1639 = load i32, ptr %s0
  %t1640 = load i32, ptr %s4
  %t1641 = call i32 @dit_f2(i32 %t1639, i32 %t1640, i32 0, i32 0)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  %t1642 = add i32 0, 0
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
  %t1643 = add i32 0, 0
  %t1644 = load i32, ptr %s0
  %t1645 = load i32, ptr %s5
  %t1646 = call i32 @dit_f5(i32 %t1644, i32 %t1645, i32 0, i32 0)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t1647 = add i32 0, 0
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
  %t1648 = add i32 0, 0
  %t1649 = load i32, ptr %s0
  %t1650 = load i32, ptr %s4
  %t1651 = call i32 @dit_f2(i32 %t1649, i32 %t1650, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t1652 = add i32 0, 0
  call i32 @putchar(i32 76)
  call i32 @putchar(i32 119)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 95)
  %t1653 = add i32 0, 0
  %t1654 = load i32, ptr %s0
  %t1655 = load i32, ptr %s4
  %t1656 = call i32 @dit_f2(i32 %t1654, i32 %t1655, i32 0, i32 0)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  %t1657 = add i32 0, 0
  %t1658 = load i32, ptr %s0
  %t1659 = add i32 0, 4
  %t1660 = add i32 %t1658, 4
  %t1661 = call ptr @dit_ptr(i32 %t1660)
  store i32 %t1659, ptr %t1661, !tbaa !2
  %t1662 = add i32 0, 0
  %t1663 = load i32, ptr %s0
  %t1664 = load i32, ptr %s4
  %t1665 = add i32 %t1663, 5
  %t1666 = call ptr @dit_ptr(i32 %t1665)
  store i32 %t1664, ptr %t1666, !tbaa !2
  %t1667 = add i32 0, 0
  %t1668 = load i32, ptr %s0
  %t1669 = add i32 0, 0
  %t1670 = call i32 @dit_f3(i32 %t1668, i32 %t1669, i32 0, i32 0)
  store i32 %t1670, ptr %s3
  %t1671 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t1672 = add i32 0, 0
  %t1673 = load i32, ptr %s0
  %t1674 = load i32, ptr %s3
  %t1675 = call i32 @dit_f5(i32 %t1673, i32 %t1674, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t1676 = add i32 0, 0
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
  %t1677 = add i32 0, 0
  %t1678 = load i32, ptr %s3
  br label %Lend_1563
Lelse_1563:
  %t1679 = load i32, ptr %s2
  %t1680 = add i32 0, 82
  %t1681 = icmp eq i32 %t1679, %t1680
  %t1682 = zext i1 %t1681 to i32
  %t1683 = icmp ne i32 %t1682, 0
  br i1 %t1683, label %Lthen_1683, label %Lelse_1683
Lthen_1683:
  %t1684 = load i32, ptr %s0
  %t1685 = add i32 %t1684, 7
  %t1686 = call ptr @dit_ptr(i32 %t1685)
  %t1687 = load i32, ptr %t1686, !tbaa !2
  %t1688 = add i32 0, 2
  %t1689 = sdiv i32 %t1687, %t1688
  %t1690 = load i32, ptr %s0
  %t1691 = add i32 %t1690, 7
  %t1692 = call ptr @dit_ptr(i32 %t1691)
  %t1693 = load i32, ptr %t1692, !tbaa !2
  %t1694 = add i32 0, 2
  %t1695 = sdiv i32 %t1693, %t1694
  %t1696 = add i32 0, 2
  %t1697 = sdiv i32 %t1695, %t1696
  %t1698 = add i32 0, 2
  %t1699 = mul i32 %t1697, %t1698
  %t1700 = sub i32 %t1689, %t1699
  %t1701 = add i32 0, 0
  %t1702 = icmp eq i32 %t1700, %t1701
  %t1703 = zext i1 %t1702 to i32
  %t1704 = icmp ne i32 %t1703, 0
  br i1 %t1704, label %Lthen_1704, label %Lelse_1704
Lthen_1704:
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
  %t1705 = add i32 0, 0
  %t1706 = add i32 0, -1
  %t1707 = call i32 @dit_alloc(i32 %t1706)
  %t1708 = add i32 0, 0
  br label %Lend_1704
Lelse_1704:
  %t1709 = add i32 0, 0
  br label %Lend_1704
Lend_1704:
  %t1710 = phi i32 [ %t1708, %Lthen_1704 ], [ %t1709, %Lelse_1704 ]
  %t1711 = load i32, ptr %s0
  %t1712 = add i32 0, 0
  %t1713 = call i32 @dit_f3(i32 %t1711, i32 %t1712, i32 0, i32 0)
  store i32 %t1713, ptr %s6
  %t1714 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t1715 = add i32 0, 0
  %t1716 = load i32, ptr %s0
  %t1717 = load i32, ptr %s6
  %t1718 = call i32 @dit_f5(i32 %t1716, i32 %t1717, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t1719 = add i32 0, 0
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
  %t1720 = add i32 0, 0
  %t1721 = add i32 0, 0
  store i32 %t1721, ptr %s7
  %t1722 = add i32 0, 0
  %t1723 = load i32, ptr %s0
  %t1724 = add i32 0, 0
  %t1725 = call i32 @dit_f4(i32 %t1723, i32 %t1724, i32 0, i32 0)
  store i32 %t1725, ptr %s4
  %t1726 = add i32 0, 0
  %t1727 = load i32, ptr %s0
  %t1728 = add i32 0, 0
  %t1729 = call i32 @dit_f4(i32 %t1727, i32 %t1728, i32 0, i32 0)
  store i32 %t1729, ptr %s4
  %t1730 = add i32 0, 0
  br label %Lwc_1731
Lwc_1731:
  %t1732 = load i32, ptr %s4
  %t1733 = add i32 0, 34
  %t1734 = icmp ne i32 %t1732, %t1733
  %t1735 = zext i1 %t1734 to i32
  %t1736 = icmp ne i32 %t1735, 0
  br i1 %t1736, label %Lwb_1731, label %Lwe_1731
Lwb_1731:
  %t1737 = load i32, ptr %s4
  %t1738 = add i32 0, 92
  %t1739 = icmp eq i32 %t1737, %t1738
  %t1740 = zext i1 %t1739 to i32
  %t1741 = icmp ne i32 %t1740, 0
  br i1 %t1741, label %Lthen_1741, label %Lelse_1741
Lthen_1741:
  %t1742 = load i32, ptr %s0
  %t1743 = add i32 0, 0
  %t1744 = call i32 @dit_f4(i32 %t1742, i32 %t1743, i32 0, i32 0)
  store i32 %t1744, ptr %s5
  %t1745 = add i32 0, 0
  %t1746 = load i32, ptr %s5
  %t1747 = add i32 0, 110
  %t1748 = icmp eq i32 %t1746, %t1747
  %t1749 = zext i1 %t1748 to i32
  %t1750 = icmp ne i32 %t1749, 0
  br i1 %t1750, label %Lthen_1750, label %Lelse_1750
Lthen_1750:
  %t1751 = add i32 0, 10
  store i32 %t1751, ptr %s4
  %t1752 = add i32 0, 0
  br label %Lend_1750
Lelse_1750:
  %t1753 = load i32, ptr %s5
  %t1754 = add i32 0, 116
  %t1755 = icmp eq i32 %t1753, %t1754
  %t1756 = zext i1 %t1755 to i32
  %t1757 = icmp ne i32 %t1756, 0
  br i1 %t1757, label %Lthen_1757, label %Lelse_1757
Lthen_1757:
  %t1758 = add i32 0, 9
  store i32 %t1758, ptr %s4
  %t1759 = add i32 0, 0
  br label %Lend_1757
Lelse_1757:
  %t1760 = load i32, ptr %s5
  store i32 %t1760, ptr %s4
  %t1761 = add i32 0, 0
  br label %Lend_1757
Lend_1757:
  %t1762 = phi i32 [ %t1759, %Lthen_1757 ], [ %t1761, %Lelse_1757 ]
  br label %Lend_1750
Lend_1750:
  %t1763 = phi i32 [ %t1752, %Lthen_1750 ], [ %t1762, %Lend_1757 ]
  br label %Lend_1741
Lelse_1741:
  %t1764 = load i32, ptr %s4
  store i32 %t1764, ptr %s4
  %t1765 = add i32 0, 0
  br label %Lend_1741
Lend_1741:
  %t1766 = phi i32 [ %t1763, %Lend_1750 ], [ %t1765, %Lelse_1741 ]
  %t1767 = load i32, ptr %s7
  %t1768 = add i32 0, 255
  %t1769 = icmp slt i32 %t1767, %t1768
  %t1770 = zext i1 %t1769 to i32
  %t1771 = icmp ne i32 %t1770, 0
  br i1 %t1771, label %Lthen_1771, label %Lelse_1771
Lthen_1771:
  %t1772 = load i32, ptr %s0
  %t1773 = add i32 0, 0
  %t1774 = call i32 @dit_f3(i32 %t1772, i32 %t1773, i32 0, i32 0)
  store i32 %t1774, ptr %s5
  %t1775 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t1776 = add i32 0, 0
  %t1777 = load i32, ptr %s0
  %t1778 = load i32, ptr %s5
  %t1779 = call i32 @dit_f5(i32 %t1777, i32 %t1778, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t1780 = add i32 0, 0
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
  %t1781 = add i32 0, 0
  %t1782 = load i32, ptr %s0
  %t1783 = load i32, ptr %s6
  %t1784 = call i32 @dit_f5(i32 %t1782, i32 %t1783, i32 0, i32 0)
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
  %t1785 = add i32 0, 0
  %t1786 = load i32, ptr %s0
  %t1787 = load i32, ptr %s7
  %t1788 = call i32 @dit_f2(i32 %t1786, i32 %t1787, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t1789 = add i32 0, 0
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
  %t1790 = add i32 0, 0
  %t1791 = load i32, ptr %s0
  %t1792 = load i32, ptr %s4
  %t1793 = call i32 @dit_f2(i32 %t1791, i32 %t1792, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  %t1794 = add i32 0, 0
  %t1795 = load i32, ptr %s0
  %t1796 = load i32, ptr %s5
  %t1797 = call i32 @dit_f5(i32 %t1795, i32 %t1796, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t1798 = add i32 0, 0
  %t1799 = load i32, ptr %s7
  %t1800 = add i32 0, 1
  %t1801 = add i32 %t1799, %t1800
  store i32 %t1801, ptr %s7
  %t1802 = add i32 0, 0
  %t1803 = add i32 0, 0
  br label %Lend_1771
Lelse_1771:
  %t1804 = add i32 0, 0
  br label %Lend_1771
Lend_1771:
  %t1805 = phi i32 [ %t1803, %Lthen_1771 ], [ %t1804, %Lelse_1771 ]
  %t1806 = load i32, ptr %s0
  %t1807 = add i32 0, 0
  %t1808 = call i32 @dit_f4(i32 %t1806, i32 %t1807, i32 0, i32 0)
  store i32 %t1808, ptr %s4
  %t1809 = add i32 0, 0
  br label %Lwc_1731
Lwe_1731:
  %t1810 = add i32 0, 0
  %t1811 = load i32, ptr %s0
  %t1812 = add i32 0, 0
  %t1813 = call i32 @dit_f3(i32 %t1811, i32 %t1812, i32 0, i32 0)
  store i32 %t1813, ptr %s5
  %t1814 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t1815 = add i32 0, 0
  %t1816 = load i32, ptr %s0
  %t1817 = load i32, ptr %s5
  %t1818 = call i32 @dit_f5(i32 %t1816, i32 %t1817, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t1819 = add i32 0, 0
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
  %t1820 = add i32 0, 0
  %t1821 = load i32, ptr %s0
  %t1822 = load i32, ptr %s6
  %t1823 = call i32 @dit_f5(i32 %t1821, i32 %t1822, i32 0, i32 0)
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
  %t1824 = add i32 0, 0
  %t1825 = load i32, ptr %s0
  %t1826 = load i32, ptr %s7
  %t1827 = call i32 @dit_f2(i32 %t1825, i32 %t1826, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t1828 = add i32 0, 0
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
  %t1829 = add i32 0, 0
  %t1830 = load i32, ptr %s0
  %t1831 = load i32, ptr %s5
  %t1832 = call i32 @dit_f5(i32 %t1830, i32 %t1831, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t1833 = add i32 0, 0
  %t1834 = load i32, ptr %s0
  %t1835 = add i32 0, 0
  %t1836 = call i32 @dit_f3(i32 %t1834, i32 %t1835, i32 0, i32 0)
  store i32 %t1836, ptr %s4
  %t1837 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t1838 = add i32 0, 0
  %t1839 = load i32, ptr %s0
  %t1840 = load i32, ptr %s4
  %t1841 = call i32 @dit_f5(i32 %t1839, i32 %t1840, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t1842 = add i32 0, 0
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
  %t1843 = add i32 0, 0
  %t1844 = load i32, ptr %s0
  %t1845 = load i32, ptr %s6
  %t1846 = call i32 @dit_f5(i32 %t1844, i32 %t1845, i32 0, i32 0)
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
  %t1847 = add i32 0, 0
  %t1848 = load i32, ptr %s0
  %t1849 = add i32 0, 0
  %t1850 = call i32 @dit_f3(i32 %t1848, i32 %t1849, i32 0, i32 0)
  store i32 %t1850, ptr %s5
  %t1851 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t1852 = add i32 0, 0
  %t1853 = load i32, ptr %s0
  %t1854 = load i32, ptr %s5
  %t1855 = call i32 @dit_f5(i32 %t1853, i32 %t1854, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t1856 = add i32 0, 0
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
  %t1857 = add i32 0, 0
  %t1858 = load i32, ptr %s0
  %t1859 = load i32, ptr %s4
  %t1860 = call i32 @dit_f5(i32 %t1858, i32 %t1859, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 10)
  %t1861 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  %t1862 = add i32 0, 0
  %t1863 = load i32, ptr %s0
  %t1864 = load i32, ptr %s5
  %t1865 = call i32 @dit_f5(i32 %t1863, i32 %t1864, i32 0, i32 0)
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
  %t1866 = add i32 0, 0
  %t1867 = load i32, ptr %s0
  %t1868 = load i32, ptr %s5
  %t1869 = call i32 @dit_f2(i32 %t1867, i32 %t1868, i32 0, i32 0)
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
  %t1870 = add i32 0, 0
  %t1871 = load i32, ptr %s0
  %t1872 = load i32, ptr %s5
  %t1873 = call i32 @dit_f2(i32 %t1871, i32 %t1872, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t1874 = add i32 0, 0
  call i32 @putchar(i32 76)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 102)
  call i32 @putchar(i32 95)
  %t1875 = add i32 0, 0
  %t1876 = load i32, ptr %s0
  %t1877 = load i32, ptr %s5
  %t1878 = call i32 @dit_f2(i32 %t1876, i32 %t1877, i32 0, i32 0)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  %t1879 = add i32 0, 0
  %t1880 = load i32, ptr %s0
  %t1881 = add i32 0, 0
  %t1882 = call i32 @dit_f3(i32 %t1880, i32 %t1881, i32 0, i32 0)
  store i32 %t1882, ptr %s6
  %t1883 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t1884 = add i32 0, 0
  %t1885 = load i32, ptr %s0
  %t1886 = load i32, ptr %s6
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
  %t1889 = add i32 0, 0
  %t1890 = load i32, ptr %s0
  %t1891 = load i32, ptr %s4
  %t1892 = call i32 @dit_f5(i32 %t1890, i32 %t1891, i32 0, i32 0)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t1893 = add i32 0, 0
  %t1894 = load i32, ptr %s0
  %t1895 = add i32 0, 0
  %t1896 = call i32 @dit_f3(i32 %t1894, i32 %t1895, i32 0, i32 0)
  store i32 %t1896, ptr %s7
  %t1897 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t1898 = add i32 0, 0
  %t1899 = load i32, ptr %s0
  %t1900 = load i32, ptr %s7
  %t1901 = call i32 @dit_f5(i32 %t1899, i32 %t1900, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t1902 = add i32 0, 0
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
  %t1903 = add i32 0, 0
  %t1904 = load i32, ptr %s0
  %t1905 = load i32, ptr %s6
  %t1906 = call i32 @dit_f5(i32 %t1904, i32 %t1905, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 45)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 10)
  %t1907 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  %t1908 = add i32 0, 0
  %t1909 = load i32, ptr %s0
  %t1910 = load i32, ptr %s7
  %t1911 = call i32 @dit_f5(i32 %t1909, i32 %t1910, i32 0, i32 0)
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
  %t1912 = add i32 0, 0
  %t1913 = load i32, ptr %s0
  %t1914 = load i32, ptr %s5
  %t1915 = call i32 @dit_f2(i32 %t1913, i32 %t1914, i32 0, i32 0)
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
  %t1916 = add i32 0, 0
  %t1917 = load i32, ptr %s0
  %t1918 = load i32, ptr %s5
  %t1919 = call i32 @dit_f2(i32 %t1917, i32 %t1918, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t1920 = add i32 0, 0
  call i32 @putchar(i32 76)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 95)
  %t1921 = add i32 0, 0
  %t1922 = load i32, ptr %s0
  %t1923 = load i32, ptr %s5
  %t1924 = call i32 @dit_f2(i32 %t1922, i32 %t1923, i32 0, i32 0)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  %t1925 = add i32 0, 0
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
  %t1926 = add i32 0, 0
  %t1927 = load i32, ptr %s0
  %t1928 = load i32, ptr %s6
  %t1929 = call i32 @dit_f5(i32 %t1927, i32 %t1928, i32 0, i32 0)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t1930 = add i32 0, 0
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
  %t1931 = add i32 0, 0
  %t1932 = load i32, ptr %s0
  %t1933 = load i32, ptr %s5
  %t1934 = call i32 @dit_f2(i32 %t1932, i32 %t1933, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t1935 = add i32 0, 0
  call i32 @putchar(i32 76)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 99)
  call i32 @putchar(i32 95)
  %t1936 = add i32 0, 0
  %t1937 = load i32, ptr %s0
  %t1938 = load i32, ptr %s5
  %t1939 = call i32 @dit_f2(i32 %t1937, i32 %t1938, i32 0, i32 0)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  %t1940 = add i32 0, 0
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
  %t1941 = add i32 0, 0
  %t1942 = load i32, ptr %s0
  %t1943 = load i32, ptr %s4
  %t1944 = call i32 @dit_f5(i32 %t1942, i32 %t1943, i32 0, i32 0)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t1945 = add i32 0, 0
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
  %t1946 = add i32 0, 0
  %t1947 = load i32, ptr %s0
  %t1948 = load i32, ptr %s5
  %t1949 = call i32 @dit_f2(i32 %t1947, i32 %t1948, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t1950 = add i32 0, 0
  call i32 @putchar(i32 76)
  call i32 @putchar(i32 119)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 95)
  %t1951 = add i32 0, 0
  %t1952 = load i32, ptr %s0
  %t1953 = load i32, ptr %s5
  %t1954 = call i32 @dit_f2(i32 %t1952, i32 %t1953, i32 0, i32 0)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  %t1955 = add i32 0, 0
  %t1956 = load i32, ptr %s0
  %t1957 = add i32 0, 4
  %t1958 = add i32 %t1956, 4
  %t1959 = call ptr @dit_ptr(i32 %t1958)
  store i32 %t1957, ptr %t1959, !tbaa !2
  %t1960 = add i32 0, 0
  %t1961 = load i32, ptr %s0
  %t1962 = load i32, ptr %s5
  %t1963 = add i32 %t1961, 5
  %t1964 = call ptr @dit_ptr(i32 %t1963)
  store i32 %t1962, ptr %t1964, !tbaa !2
  %t1965 = add i32 0, 0
  %t1966 = load i32, ptr %s0
  %t1967 = add i32 0, 0
  %t1968 = call i32 @dit_f3(i32 %t1966, i32 %t1967, i32 0, i32 0)
  store i32 %t1968, ptr %s3
  %t1969 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t1970 = add i32 0, 0
  %t1971 = load i32, ptr %s0
  %t1972 = load i32, ptr %s3
  %t1973 = call i32 @dit_f5(i32 %t1971, i32 %t1972, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t1974 = add i32 0, 0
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
  %t1975 = add i32 0, 0
  %t1976 = load i32, ptr %s3
  br label %Lend_1683
Lelse_1683:
  %t1977 = load i32, ptr %s2
  %t1978 = add i32 0, 79
  %t1979 = icmp eq i32 %t1977, %t1978
  %t1980 = zext i1 %t1979 to i32
  %t1981 = icmp ne i32 %t1980, 0
  br i1 %t1981, label %Lthen_1981, label %Lelse_1981
Lthen_1981:
  %t1982 = load i32, ptr %s0
  %t1983 = add i32 %t1982, 7
  %t1984 = call ptr @dit_ptr(i32 %t1983)
  %t1985 = load i32, ptr %t1984, !tbaa !2
  %t1986 = add i32 0, 2
  %t1987 = sdiv i32 %t1985, %t1986
  %t1988 = load i32, ptr %s0
  %t1989 = add i32 %t1988, 7
  %t1990 = call ptr @dit_ptr(i32 %t1989)
  %t1991 = load i32, ptr %t1990, !tbaa !2
  %t1992 = add i32 0, 2
  %t1993 = sdiv i32 %t1991, %t1992
  %t1994 = add i32 0, 2
  %t1995 = sdiv i32 %t1993, %t1994
  %t1996 = add i32 0, 2
  %t1997 = mul i32 %t1995, %t1996
  %t1998 = sub i32 %t1987, %t1997
  %t1999 = add i32 0, 0
  %t2000 = icmp eq i32 %t1998, %t1999
  %t2001 = zext i1 %t2000 to i32
  %t2002 = icmp ne i32 %t2001, 0
  br i1 %t2002, label %Lthen_2002, label %Lelse_2002
Lthen_2002:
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
  %t2003 = add i32 0, 0
  %t2004 = add i32 0, -1
  %t2005 = call i32 @dit_alloc(i32 %t2004)
  %t2006 = add i32 0, 0
  br label %Lend_2002
Lelse_2002:
  %t2007 = add i32 0, 0
  br label %Lend_2002
Lend_2002:
  %t2008 = phi i32 [ %t2006, %Lthen_2002 ], [ %t2007, %Lelse_2002 ]
  %t2009 = load i32, ptr %s0
  %t2010 = add i32 0, 0
  %t2011 = call i32 @dit_f3(i32 %t2009, i32 %t2010, i32 0, i32 0)
  store i32 %t2011, ptr %s6
  %t2012 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t2013 = add i32 0, 0
  %t2014 = load i32, ptr %s0
  %t2015 = load i32, ptr %s6
  %t2016 = call i32 @dit_f5(i32 %t2014, i32 %t2015, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t2017 = add i32 0, 0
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
  %t2018 = add i32 0, 0
  %t2019 = add i32 0, 0
  store i32 %t2019, ptr %s7
  %t2020 = add i32 0, 0
  %t2021 = load i32, ptr %s0
  %t2022 = add i32 0, 0
  %t2023 = call i32 @dit_f4(i32 %t2021, i32 %t2022, i32 0, i32 0)
  store i32 %t2023, ptr %s4
  %t2024 = add i32 0, 0
  %t2025 = load i32, ptr %s0
  %t2026 = add i32 0, 0
  %t2027 = call i32 @dit_f4(i32 %t2025, i32 %t2026, i32 0, i32 0)
  store i32 %t2027, ptr %s4
  %t2028 = add i32 0, 0
  br label %Lwc_2029
Lwc_2029:
  %t2030 = load i32, ptr %s4
  %t2031 = add i32 0, 34
  %t2032 = icmp ne i32 %t2030, %t2031
  %t2033 = zext i1 %t2032 to i32
  %t2034 = icmp ne i32 %t2033, 0
  br i1 %t2034, label %Lwb_2029, label %Lwe_2029
Lwb_2029:
  %t2035 = load i32, ptr %s4
  %t2036 = add i32 0, 92
  %t2037 = icmp eq i32 %t2035, %t2036
  %t2038 = zext i1 %t2037 to i32
  %t2039 = icmp ne i32 %t2038, 0
  br i1 %t2039, label %Lthen_2039, label %Lelse_2039
Lthen_2039:
  %t2040 = load i32, ptr %s0
  %t2041 = add i32 0, 0
  %t2042 = call i32 @dit_f4(i32 %t2040, i32 %t2041, i32 0, i32 0)
  store i32 %t2042, ptr %s5
  %t2043 = add i32 0, 0
  %t2044 = load i32, ptr %s5
  %t2045 = add i32 0, 110
  %t2046 = icmp eq i32 %t2044, %t2045
  %t2047 = zext i1 %t2046 to i32
  %t2048 = icmp ne i32 %t2047, 0
  br i1 %t2048, label %Lthen_2048, label %Lelse_2048
Lthen_2048:
  %t2049 = add i32 0, 10
  store i32 %t2049, ptr %s4
  %t2050 = add i32 0, 0
  br label %Lend_2048
Lelse_2048:
  %t2051 = load i32, ptr %s5
  %t2052 = add i32 0, 116
  %t2053 = icmp eq i32 %t2051, %t2052
  %t2054 = zext i1 %t2053 to i32
  %t2055 = icmp ne i32 %t2054, 0
  br i1 %t2055, label %Lthen_2055, label %Lelse_2055
Lthen_2055:
  %t2056 = add i32 0, 9
  store i32 %t2056, ptr %s4
  %t2057 = add i32 0, 0
  br label %Lend_2055
Lelse_2055:
  %t2058 = load i32, ptr %s5
  store i32 %t2058, ptr %s4
  %t2059 = add i32 0, 0
  br label %Lend_2055
Lend_2055:
  %t2060 = phi i32 [ %t2057, %Lthen_2055 ], [ %t2059, %Lelse_2055 ]
  br label %Lend_2048
Lend_2048:
  %t2061 = phi i32 [ %t2050, %Lthen_2048 ], [ %t2060, %Lend_2055 ]
  br label %Lend_2039
Lelse_2039:
  %t2062 = load i32, ptr %s4
  store i32 %t2062, ptr %s4
  %t2063 = add i32 0, 0
  br label %Lend_2039
Lend_2039:
  %t2064 = phi i32 [ %t2061, %Lend_2048 ], [ %t2063, %Lelse_2039 ]
  %t2065 = load i32, ptr %s7
  %t2066 = add i32 0, 255
  %t2067 = icmp slt i32 %t2065, %t2066
  %t2068 = zext i1 %t2067 to i32
  %t2069 = icmp ne i32 %t2068, 0
  br i1 %t2069, label %Lthen_2069, label %Lelse_2069
Lthen_2069:
  %t2070 = load i32, ptr %s0
  %t2071 = add i32 0, 0
  %t2072 = call i32 @dit_f3(i32 %t2070, i32 %t2071, i32 0, i32 0)
  store i32 %t2072, ptr %s5
  %t2073 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t2074 = add i32 0, 0
  %t2075 = load i32, ptr %s0
  %t2076 = load i32, ptr %s5
  %t2077 = call i32 @dit_f5(i32 %t2075, i32 %t2076, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t2078 = add i32 0, 0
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
  %t2079 = add i32 0, 0
  %t2080 = load i32, ptr %s0
  %t2081 = load i32, ptr %s6
  %t2082 = call i32 @dit_f5(i32 %t2080, i32 %t2081, i32 0, i32 0)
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
  %t2083 = add i32 0, 0
  %t2084 = load i32, ptr %s0
  %t2085 = load i32, ptr %s7
  %t2086 = call i32 @dit_f2(i32 %t2084, i32 %t2085, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t2087 = add i32 0, 0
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
  %t2088 = add i32 0, 0
  %t2089 = load i32, ptr %s0
  %t2090 = load i32, ptr %s4
  %t2091 = call i32 @dit_f2(i32 %t2089, i32 %t2090, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  %t2092 = add i32 0, 0
  %t2093 = load i32, ptr %s0
  %t2094 = load i32, ptr %s5
  %t2095 = call i32 @dit_f5(i32 %t2093, i32 %t2094, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t2096 = add i32 0, 0
  %t2097 = load i32, ptr %s7
  %t2098 = add i32 0, 1
  %t2099 = add i32 %t2097, %t2098
  store i32 %t2099, ptr %s7
  %t2100 = add i32 0, 0
  %t2101 = add i32 0, 0
  br label %Lend_2069
Lelse_2069:
  %t2102 = add i32 0, 0
  br label %Lend_2069
Lend_2069:
  %t2103 = phi i32 [ %t2101, %Lthen_2069 ], [ %t2102, %Lelse_2069 ]
  %t2104 = load i32, ptr %s0
  %t2105 = add i32 0, 0
  %t2106 = call i32 @dit_f4(i32 %t2104, i32 %t2105, i32 0, i32 0)
  store i32 %t2106, ptr %s4
  %t2107 = add i32 0, 0
  br label %Lwc_2029
Lwe_2029:
  %t2108 = add i32 0, 0
  %t2109 = load i32, ptr %s0
  %t2110 = add i32 0, 0
  %t2111 = call i32 @dit_f3(i32 %t2109, i32 %t2110, i32 0, i32 0)
  store i32 %t2111, ptr %s5
  %t2112 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t2113 = add i32 0, 0
  %t2114 = load i32, ptr %s0
  %t2115 = load i32, ptr %s5
  %t2116 = call i32 @dit_f5(i32 %t2114, i32 %t2115, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t2117 = add i32 0, 0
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
  %t2118 = add i32 0, 0
  %t2119 = load i32, ptr %s0
  %t2120 = load i32, ptr %s6
  %t2121 = call i32 @dit_f5(i32 %t2119, i32 %t2120, i32 0, i32 0)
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
  %t2122 = add i32 0, 0
  %t2123 = load i32, ptr %s0
  %t2124 = load i32, ptr %s7
  %t2125 = call i32 @dit_f2(i32 %t2123, i32 %t2124, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t2126 = add i32 0, 0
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
  %t2127 = add i32 0, 0
  %t2128 = load i32, ptr %s0
  %t2129 = load i32, ptr %s5
  %t2130 = call i32 @dit_f5(i32 %t2128, i32 %t2129, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t2131 = add i32 0, 0
  br label %Lwc_2132
Lwc_2132:
  %t2133 = load i32, ptr %s0
  %t2134 = add i32 %t2133, 1
  %t2135 = call ptr @dit_ptr(i32 %t2134)
  %t2136 = load i32, ptr %t2135, !tbaa !2
  %t2137 = load i32, ptr %s0
  %t2138 = add i32 %t2137, 2
  %t2139 = call ptr @dit_ptr(i32 %t2138)
  %t2140 = load i32, ptr %t2139, !tbaa !2
  %t2141 = icmp slt i32 %t2136, %t2140
  %t2142 = zext i1 %t2141 to i32
  %t2143 = icmp ne i32 %t2142, 0
  br i1 %t2143, label %Lthen_2143, label %Lelse_2143
Lthen_2143:
  %t2144 = load i32, ptr %s0
  %t2145 = call ptr @dit_ptr(i32 %t2144)
  %t2146 = load i32, ptr %t2145, !tbaa !2
  %t2147 = load i32, ptr %s0
  %t2148 = add i32 %t2147, 1
  %t2149 = call ptr @dit_ptr(i32 %t2148)
  %t2150 = load i32, ptr %t2149, !tbaa !2
  %t2151 = add i32 %t2146, 2
  %t2152 = call ptr @dit_ptr(i32 %t2151)
  %t2153 = load i32, ptr %t2152, !tbaa !2
  %t2154 = add i32 %t2153, %t2150
  %t2155 = call ptr @dit_ptr(i32 %t2154)
  %t2156 = load i32, ptr %t2155, !tbaa !2
  %t2157 = add i32 0, 32
  %t2158 = icmp eq i32 %t2156, %t2157
  %t2159 = zext i1 %t2158 to i32
  br label %Lend_2143
Lelse_2143:
  %t2160 = add i32 0, 0
  %t2161 = add i32 0, 1
  %t2162 = icmp eq i32 %t2160, %t2161
  %t2163 = zext i1 %t2162 to i32
  br label %Lend_2143
Lend_2143:
  %t2164 = phi i32 [ %t2159, %Lthen_2143 ], [ %t2163, %Lelse_2143 ]
  %t2165 = icmp ne i32 %t2164, 0
  br i1 %t2165, label %Lwb_2132, label %Lwe_2132
Lwb_2132:
  %t2166 = load i32, ptr %s0
  %t2167 = load i32, ptr %s0
  %t2168 = add i32 %t2167, 1
  %t2169 = call ptr @dit_ptr(i32 %t2168)
  %t2170 = load i32, ptr %t2169, !tbaa !2
  %t2171 = add i32 0, 1
  %t2172 = add i32 %t2170, %t2171
  %t2173 = add i32 %t2166, 1
  %t2174 = call ptr @dit_ptr(i32 %t2173)
  store i32 %t2172, ptr %t2174, !tbaa !2
  %t2175 = add i32 0, 0
  br label %Lwc_2132
Lwe_2132:
  %t2176 = add i32 0, 0
  %t2177 = load i32, ptr %s0
  %t2178 = add i32 0, 0
  %t2179 = call i32 @dit_f3(i32 %t2177, i32 %t2178, i32 0, i32 0)
  store i32 %t2179, ptr %s4
  %t2180 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t2181 = add i32 0, 0
  %t2182 = load i32, ptr %s0
  %t2183 = load i32, ptr %s4
  %t2184 = call i32 @dit_f5(i32 %t2182, i32 %t2183, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t2185 = add i32 0, 0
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
  %t2186 = add i32 0, 0
  %t2187 = load i32, ptr %s0
  %t2188 = load i32, ptr %s6
  %t2189 = call i32 @dit_f5(i32 %t2187, i32 %t2188, i32 0, i32 0)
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
  %t2190 = add i32 0, 0
  %t2191 = load i32, ptr %s0
  %t2192 = add i32 0, 0
  %t2193 = call i32 @dit_f3(i32 %t2191, i32 %t2192, i32 0, i32 0)
  store i32 %t2193, ptr %s5
  %t2194 = add i32 0, 0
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
  %t2195 = add i32 0, 0
  %t2196 = load i32, ptr %s0
  %t2197 = load i32, ptr %s5
  %t2198 = call i32 @dit_f2(i32 %t2196, i32 %t2197, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t2199 = add i32 0, 0
  call i32 @putchar(i32 76)
  call i32 @putchar(i32 119)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 95)
  %t2200 = add i32 0, 0
  %t2201 = load i32, ptr %s0
  %t2202 = load i32, ptr %s5
  %t2203 = call i32 @dit_f2(i32 %t2201, i32 %t2202, i32 0, i32 0)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  %t2204 = add i32 0, 0
  %t2205 = load i32, ptr %s0
  %t2206 = add i32 0, 0
  %t2207 = call i32 @dit_f3(i32 %t2205, i32 %t2206, i32 0, i32 0)
  store i32 %t2207, ptr %s6
  %t2208 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t2209 = add i32 0, 0
  %t2210 = load i32, ptr %s0
  %t2211 = load i32, ptr %s6
  %t2212 = call i32 @dit_f5(i32 %t2210, i32 %t2211, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t2213 = add i32 0, 0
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
  %t2214 = add i32 0, 0
  %t2215 = load i32, ptr %s0
  %t2216 = load i32, ptr %s4
  %t2217 = call i32 @dit_f5(i32 %t2215, i32 %t2216, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 110)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 10)
  %t2218 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  %t2219 = add i32 0, 0
  %t2220 = load i32, ptr %s0
  %t2221 = load i32, ptr %s6
  %t2222 = call i32 @dit_f5(i32 %t2220, i32 %t2221, i32 0, i32 0)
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
  %t2223 = add i32 0, 0
  %t2224 = load i32, ptr %s0
  %t2225 = load i32, ptr %s5
  %t2226 = call i32 @dit_f2(i32 %t2224, i32 %t2225, i32 0, i32 0)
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
  %t2227 = add i32 0, 0
  %t2228 = load i32, ptr %s0
  %t2229 = load i32, ptr %s5
  %t2230 = call i32 @dit_f2(i32 %t2228, i32 %t2229, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t2231 = add i32 0, 0
  call i32 @putchar(i32 76)
  call i32 @putchar(i32 119)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 95)
  %t2232 = add i32 0, 0
  %t2233 = load i32, ptr %s0
  %t2234 = load i32, ptr %s5
  %t2235 = call i32 @dit_f2(i32 %t2233, i32 %t2234, i32 0, i32 0)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  %t2236 = add i32 0, 0
  %t2237 = load i32, ptr %s0
  %t2238 = add i32 0, 0
  %t2239 = call i32 @dit_f4(i32 %t2237, i32 %t2238, i32 0, i32 0)
  store i32 %t2239, ptr %s6
  %t2240 = add i32 0, 0
  %t2241 = load i32, ptr %s0
  %t2242 = add i32 0, 0
  %t2243 = call i32 @dit_f4(i32 %t2241, i32 %t2242, i32 0, i32 0)
  store i32 %t2243, ptr %s6
  %t2244 = add i32 0, 0
  br label %Lwc_2245
Lwc_2245:
  %t2246 = load i32, ptr %s6
  %t2247 = add i32 0, 34
  %t2248 = icmp ne i32 %t2246, %t2247
  %t2249 = zext i1 %t2248 to i32
  %t2250 = icmp ne i32 %t2249, 0
  br i1 %t2250, label %Lwb_2245, label %Lwe_2245
Lwb_2245:
  %t2251 = load i32, ptr %s6
  %t2252 = add i32 0, 92
  %t2253 = icmp eq i32 %t2251, %t2252
  %t2254 = zext i1 %t2253 to i32
  %t2255 = icmp ne i32 %t2254, 0
  br i1 %t2255, label %Lthen_2255, label %Lelse_2255
Lthen_2255:
  %t2256 = load i32, ptr %s0
  %t2257 = add i32 0, 0
  %t2258 = call i32 @dit_f4(i32 %t2256, i32 %t2257, i32 0, i32 0)
  store i32 %t2258, ptr %s7
  %t2259 = add i32 0, 0
  %t2260 = load i32, ptr %s7
  %t2261 = add i32 0, 110
  %t2262 = icmp eq i32 %t2260, %t2261
  %t2263 = zext i1 %t2262 to i32
  %t2264 = icmp ne i32 %t2263, 0
  br i1 %t2264, label %Lthen_2264, label %Lelse_2264
Lthen_2264:
  %t2265 = add i32 0, 10
  store i32 %t2265, ptr %s6
  %t2266 = add i32 0, 0
  br label %Lend_2264
Lelse_2264:
  %t2267 = load i32, ptr %s7
  %t2268 = add i32 0, 116
  %t2269 = icmp eq i32 %t2267, %t2268
  %t2270 = zext i1 %t2269 to i32
  %t2271 = icmp ne i32 %t2270, 0
  br i1 %t2271, label %Lthen_2271, label %Lelse_2271
Lthen_2271:
  %t2272 = add i32 0, 9
  store i32 %t2272, ptr %s6
  %t2273 = add i32 0, 0
  br label %Lend_2271
Lelse_2271:
  %t2274 = load i32, ptr %s7
  store i32 %t2274, ptr %s6
  %t2275 = add i32 0, 0
  br label %Lend_2271
Lend_2271:
  %t2276 = phi i32 [ %t2273, %Lthen_2271 ], [ %t2275, %Lelse_2271 ]
  br label %Lend_2264
Lend_2264:
  %t2277 = phi i32 [ %t2266, %Lthen_2264 ], [ %t2276, %Lend_2271 ]
  br label %Lend_2255
Lelse_2255:
  %t2278 = load i32, ptr %s6
  store i32 %t2278, ptr %s6
  %t2279 = add i32 0, 0
  br label %Lend_2255
Lend_2255:
  %t2280 = phi i32 [ %t2277, %Lend_2264 ], [ %t2279, %Lelse_2255 ]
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
  %t2281 = add i32 0, 0
  %t2282 = load i32, ptr %s0
  %t2283 = load i32, ptr %s6
  %t2284 = call i32 @dit_f2(i32 %t2282, i32 %t2283, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 112)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 114)
  call i32 @putchar(i32 32)
  %t2285 = add i32 0, 0
  %t2286 = load i32, ptr %s0
  %t2287 = load i32, ptr %s4
  %t2288 = call i32 @dit_f5(i32 %t2286, i32 %t2287, i32 0, i32 0)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t2289 = add i32 0, 0
  %t2290 = load i32, ptr %s0
  %t2291 = add i32 0, 0
  %t2292 = call i32 @dit_f4(i32 %t2290, i32 %t2291, i32 0, i32 0)
  store i32 %t2292, ptr %s6
  %t2293 = add i32 0, 0
  br label %Lwc_2245
Lwe_2245:
  %t2294 = add i32 0, 0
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
  %t2295 = add i32 0, 0
  %t2296 = load i32, ptr %s0
  %t2297 = load i32, ptr %s4
  %t2298 = call i32 @dit_f5(i32 %t2296, i32 %t2297, i32 0, i32 0)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t2299 = add i32 0, 0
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
  %t2300 = add i32 0, 0
  %t2301 = load i32, ptr %s0
  %t2302 = load i32, ptr %s5
  %t2303 = call i32 @dit_f2(i32 %t2301, i32 %t2302, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t2304 = add i32 0, 0
  call i32 @putchar(i32 76)
  call i32 @putchar(i32 119)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 95)
  %t2305 = add i32 0, 0
  %t2306 = load i32, ptr %s0
  %t2307 = load i32, ptr %s5
  %t2308 = call i32 @dit_f2(i32 %t2306, i32 %t2307, i32 0, i32 0)
  call i32 @putchar(i32 58)
  call i32 @putchar(i32 10)
  %t2309 = add i32 0, 0
  %t2310 = load i32, ptr %s0
  %t2311 = add i32 0, 4
  %t2312 = add i32 %t2310, 4
  %t2313 = call ptr @dit_ptr(i32 %t2312)
  store i32 %t2311, ptr %t2313, !tbaa !2
  %t2314 = add i32 0, 0
  %t2315 = load i32, ptr %s0
  %t2316 = load i32, ptr %s5
  %t2317 = add i32 %t2315, 5
  %t2318 = call ptr @dit_ptr(i32 %t2317)
  store i32 %t2316, ptr %t2318, !tbaa !2
  %t2319 = add i32 0, 0
  %t2320 = load i32, ptr %s0
  %t2321 = add i32 0, 0
  %t2322 = call i32 @dit_f3(i32 %t2320, i32 %t2321, i32 0, i32 0)
  store i32 %t2322, ptr %s3
  %t2323 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t2324 = add i32 0, 0
  %t2325 = load i32, ptr %s0
  %t2326 = load i32, ptr %s3
  %t2327 = call i32 @dit_f5(i32 %t2325, i32 %t2326, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t2328 = add i32 0, 0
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
  %t2329 = add i32 0, 0
  %t2330 = load i32, ptr %s3
  br label %Lend_1981
Lelse_1981:
  %t2331 = load i32, ptr %s2
  %t2332 = add i32 0, 80
  %t2333 = icmp eq i32 %t2331, %t2332
  %t2334 = zext i1 %t2333 to i32
  %t2335 = icmp ne i32 %t2334, 0
  br i1 %t2335, label %Lthen_2335, label %Lelse_2335
Lthen_2335:
  %t2336 = load i32, ptr %s0
  %t2337 = add i32 %t2336, 7
  %t2338 = call ptr @dit_ptr(i32 %t2337)
  %t2339 = load i32, ptr %t2338, !tbaa !2
  %t2340 = load i32, ptr %s0
  %t2341 = add i32 %t2340, 7
  %t2342 = call ptr @dit_ptr(i32 %t2341)
  %t2343 = load i32, ptr %t2342, !tbaa !2
  %t2344 = add i32 0, 2
  %t2345 = sdiv i32 %t2343, %t2344
  %t2346 = add i32 0, 2
  %t2347 = mul i32 %t2345, %t2346
  %t2348 = sub i32 %t2339, %t2347
  %t2349 = add i32 0, 0
  %t2350 = icmp eq i32 %t2348, %t2349
  %t2351 = zext i1 %t2350 to i32
  %t2352 = icmp ne i32 %t2351, 0
  br i1 %t2352, label %Lthen_2352, label %Lelse_2352
Lthen_2352:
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
  %t2353 = add i32 0, 0
  %t2354 = add i32 0, -1
  %t2355 = call i32 @dit_alloc(i32 %t2354)
  %t2356 = add i32 0, 0
  br label %Lend_2352
Lelse_2352:
  %t2357 = add i32 0, 0
  br label %Lend_2352
Lend_2352:
  %t2358 = phi i32 [ %t2356, %Lthen_2352 ], [ %t2357, %Lelse_2352 ]
  %t2359 = load i32, ptr %s0
  %t2360 = add i32 0, 0
  %t2361 = call i32 @dit_f4(i32 %t2359, i32 %t2360, i32 0, i32 0)
  store i32 %t2361, ptr %s4
  %t2362 = add i32 0, 0
  %t2363 = load i32, ptr %s0
  %t2364 = add i32 0, 0
  %t2365 = call i32 @dit_f4(i32 %t2363, i32 %t2364, i32 0, i32 0)
  store i32 %t2365, ptr %s4
  %t2366 = add i32 0, 0
  br label %Lwc_2367
Lwc_2367:
  %t2368 = load i32, ptr %s4
  %t2369 = add i32 0, 34
  %t2370 = icmp ne i32 %t2368, %t2369
  %t2371 = zext i1 %t2370 to i32
  %t2372 = icmp ne i32 %t2371, 0
  br i1 %t2372, label %Lwb_2367, label %Lwe_2367
Lwb_2367:
  %t2373 = load i32, ptr %s4
  %t2374 = add i32 0, 92
  %t2375 = icmp eq i32 %t2373, %t2374
  %t2376 = zext i1 %t2375 to i32
  %t2377 = icmp ne i32 %t2376, 0
  br i1 %t2377, label %Lthen_2377, label %Lelse_2377
Lthen_2377:
  %t2378 = load i32, ptr %s0
  %t2379 = add i32 0, 0
  %t2380 = call i32 @dit_f4(i32 %t2378, i32 %t2379, i32 0, i32 0)
  store i32 %t2380, ptr %s5
  %t2381 = add i32 0, 0
  %t2382 = load i32, ptr %s5
  %t2383 = add i32 0, 110
  %t2384 = icmp eq i32 %t2382, %t2383
  %t2385 = zext i1 %t2384 to i32
  %t2386 = icmp ne i32 %t2385, 0
  br i1 %t2386, label %Lthen_2386, label %Lelse_2386
Lthen_2386:
  %t2387 = add i32 0, 10
  store i32 %t2387, ptr %s4
  %t2388 = add i32 0, 0
  br label %Lend_2386
Lelse_2386:
  %t2389 = load i32, ptr %s5
  %t2390 = add i32 0, 116
  %t2391 = icmp eq i32 %t2389, %t2390
  %t2392 = zext i1 %t2391 to i32
  %t2393 = icmp ne i32 %t2392, 0
  br i1 %t2393, label %Lthen_2393, label %Lelse_2393
Lthen_2393:
  %t2394 = add i32 0, 9
  store i32 %t2394, ptr %s4
  %t2395 = add i32 0, 0
  br label %Lend_2393
Lelse_2393:
  %t2396 = load i32, ptr %s5
  store i32 %t2396, ptr %s4
  %t2397 = add i32 0, 0
  br label %Lend_2393
Lend_2393:
  %t2398 = phi i32 [ %t2395, %Lthen_2393 ], [ %t2397, %Lelse_2393 ]
  br label %Lend_2386
Lend_2386:
  %t2399 = phi i32 [ %t2388, %Lthen_2386 ], [ %t2398, %Lend_2393 ]
  br label %Lend_2377
Lelse_2377:
  %t2400 = load i32, ptr %s4
  store i32 %t2400, ptr %s4
  %t2401 = add i32 0, 0
  br label %Lend_2377
Lend_2377:
  %t2402 = phi i32 [ %t2399, %Lend_2386 ], [ %t2401, %Lelse_2377 ]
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
  %t2403 = add i32 0, 0
  %t2404 = load i32, ptr %s0
  %t2405 = load i32, ptr %s4
  %t2406 = call i32 @dit_f2(i32 %t2404, i32 %t2405, i32 0, i32 0)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t2407 = add i32 0, 0
  %t2408 = load i32, ptr %s0
  %t2409 = add i32 0, 0
  %t2410 = call i32 @dit_f4(i32 %t2408, i32 %t2409, i32 0, i32 0)
  store i32 %t2410, ptr %s4
  %t2411 = add i32 0, 0
  br label %Lwc_2367
Lwe_2367:
  %t2412 = add i32 0, 0
  %t2413 = load i32, ptr %s0
  %t2414 = add i32 0, 0
  %t2415 = call i32 @dit_f3(i32 %t2413, i32 %t2414, i32 0, i32 0)
  store i32 %t2415, ptr %s3
  %t2416 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t2417 = add i32 0, 0
  %t2418 = load i32, ptr %s0
  %t2419 = load i32, ptr %s3
  %t2420 = call i32 @dit_f5(i32 %t2418, i32 %t2419, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t2421 = add i32 0, 0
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
  %t2422 = add i32 0, 0
  %t2423 = load i32, ptr %s3
  br label %Lend_2335
Lelse_2335:
  %t2424 = load i32, ptr %s2
  %t2425 = add i32 0, 72
  %t2426 = icmp eq i32 %t2424, %t2425
  %t2427 = zext i1 %t2426 to i32
  %t2428 = icmp ne i32 %t2427, 0
  br i1 %t2428, label %Lthen_2428, label %Lelse_2428
Lthen_2428:
  %t2429 = load i32, ptr %s0
  %t2430 = add i32 0, 0
  %t2431 = call i32 @dit_f1(i32 %t2429, i32 %t2430, i32 0, i32 0)
  store i32 %t2431, ptr %s5
  %t2432 = add i32 0, 0
  %t2433 = load i32, ptr %s0
  %t2434 = add i32 0, 0
  %t2435 = call i32 @dit_f3(i32 %t2433, i32 %t2434, i32 0, i32 0)
  store i32 %t2435, ptr %s3
  %t2436 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t2437 = add i32 0, 0
  %t2438 = load i32, ptr %s0
  %t2439 = load i32, ptr %s3
  %t2440 = call i32 @dit_f5(i32 %t2438, i32 %t2439, i32 0, i32 0)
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
  %t2441 = add i32 0, 0
  %t2442 = load i32, ptr %s0
  %t2443 = load i32, ptr %s5
  %t2444 = call i32 @dit_f5(i32 %t2442, i32 %t2443, i32 0, i32 0)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t2445 = add i32 0, 0
  %t2446 = load i32, ptr %s3
  br label %Lend_2428
Lelse_2428:
  %t2447 = load i32, ptr %s2
  %t2448 = add i32 0, 91
  %t2449 = icmp eq i32 %t2447, %t2448
  %t2450 = zext i1 %t2449 to i32
  %t2451 = icmp ne i32 %t2450, 0
  br i1 %t2451, label %Lthen_2451, label %Lelse_2451
Lthen_2451:
  %t2452 = load i32, ptr %s0
  %t2453 = add i32 0, 0
  %t2454 = call i32 @dit_f1(i32 %t2452, i32 %t2453, i32 0, i32 0)
  store i32 %t2454, ptr %s5
  %t2455 = add i32 0, 0
  %t2456 = load i32, ptr %s0
  %t2457 = add i32 0, 0
  %t2458 = call i32 @dit_f1(i32 %t2456, i32 %t2457, i32 0, i32 0)
  store i32 %t2458, ptr %s6
  %t2459 = add i32 0, 0
  %t2460 = load i32, ptr %s0
  %t2461 = load i32, ptr %s5
  %t2462 = add i32 %t2460, 6
  %t2463 = call ptr @dit_ptr(i32 %t2462)
  store i32 %t2461, ptr %t2463, !tbaa !2
  %t2464 = add i32 0, 0
  %t2465 = load i32, ptr %s0
  %t2466 = load i32, ptr %s6
  %t2467 = call i32 @dit_f8(i32 %t2465, i32 %t2466, i32 0, i32 0)
  %t2468 = load i32, ptr %s0
  %t2469 = add i32 0, 0
  %t2470 = call i32 @dit_f3(i32 %t2468, i32 %t2469, i32 0, i32 0)
  store i32 %t2470, ptr %s3
  %t2471 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t2472 = add i32 0, 0
  %t2473 = load i32, ptr %s0
  %t2474 = load i32, ptr %s3
  %t2475 = call i32 @dit_f5(i32 %t2473, i32 %t2474, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t2476 = add i32 0, 0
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
  %t2477 = add i32 0, 0
  %t2478 = load i32, ptr %s3
  br label %Lend_2451
Lelse_2451:
  %t2479 = load i32, ptr %s2
  %t2480 = add i32 0, 93
  %t2481 = icmp eq i32 %t2479, %t2480
  %t2482 = zext i1 %t2481 to i32
  %t2483 = icmp ne i32 %t2482, 0
  br i1 %t2483, label %Lthen_2483, label %Lelse_2483
Lthen_2483:
  %t2484 = load i32, ptr %s0
  %t2485 = add i32 0, 0
  %t2486 = call i32 @dit_f1(i32 %t2484, i32 %t2485, i32 0, i32 0)
  store i32 %t2486, ptr %s5
  %t2487 = add i32 0, 0
  %t2488 = load i32, ptr %s0
  %t2489 = load i32, ptr %s5
  %t2490 = call i32 @dit_f7(i32 %t2488, i32 %t2489, i32 0, i32 0)
  br label %Lend_2483
Lelse_2483:
  %t2491 = load i32, ptr %s2
  %t2492 = add i32 0, 101
  %t2493 = icmp eq i32 %t2491, %t2492
  %t2494 = zext i1 %t2493 to i32
  %t2495 = icmp ne i32 %t2494, 0
  br i1 %t2495, label %Lthen_2495, label %Lelse_2495
Lthen_2495:
  %t2496 = load i32, ptr %s0
  %t2497 = add i32 0, 0
  %t2498 = call i32 @dit_f1(i32 %t2496, i32 %t2497, i32 0, i32 0)
  store i32 %t2498, ptr %s5
  %t2499 = add i32 0, 0
  %t2500 = load i32, ptr %s0
  %t2501 = load i32, ptr %s5
  %t2502 = call i32 @dit_f7(i32 %t2500, i32 %t2501, i32 0, i32 0)
  br label %Lend_2495
Lelse_2495:
  %t2503 = load i32, ptr %s2
  %t2504 = add i32 0, 58
  %t2505 = icmp eq i32 %t2503, %t2504
  %t2506 = zext i1 %t2505 to i32
  %t2507 = icmp ne i32 %t2506, 0
  br i1 %t2507, label %Lthen_2507, label %Lelse_2507
Lthen_2507:
  %t2508 = load i32, ptr %s0
  %t2509 = add i32 0, 0
  %t2510 = call i32 @dit_f4(i32 %t2508, i32 %t2509, i32 0, i32 0)
  %t2511 = add i32 0, 48
  %t2512 = sub i32 %t2510, %t2511
  store i32 %t2512, ptr %s4
  %t2513 = add i32 0, 0
  %t2514 = load i32, ptr %s0
  %t2515 = add i32 0, 0
  %t2516 = call i32 @dit_f1(i32 %t2514, i32 %t2515, i32 0, i32 0)
  store i32 %t2516, ptr %s5
  %t2517 = add i32 0, 0
  %t2518 = load i32, ptr %s0
  %t2519 = add i32 0, 0
  %t2520 = call i32 @dit_f1(i32 %t2518, i32 %t2519, i32 0, i32 0)
  store i32 %t2520, ptr %s6
  %t2521 = add i32 0, 0
  %t2522 = load i32, ptr %s0
  %t2523 = load i32, ptr %s4
  %t2524 = add i32 %t2522, 6
  %t2525 = call ptr @dit_ptr(i32 %t2524)
  store i32 %t2523, ptr %t2525, !tbaa !2
  %t2526 = add i32 0, 0
  %t2527 = load i32, ptr %s0
  %t2528 = load i32, ptr %s5
  %t2529 = call i32 @dit_f9(i32 %t2527, i32 %t2528, i32 0, i32 0)
  store i32 %t2529, ptr %s5
  %t2530 = add i32 0, 0
  %t2531 = load i32, ptr %s0
  %t2532 = load i32, ptr %s5
  %t2533 = add i32 %t2531, 6
  %t2534 = call ptr @dit_ptr(i32 %t2533)
  store i32 %t2532, ptr %t2534, !tbaa !2
  %t2535 = add i32 0, 0
  %t2536 = load i32, ptr %s0
  %t2537 = load i32, ptr %s6
  %t2538 = call i32 @dit_f8(i32 %t2536, i32 %t2537, i32 0, i32 0)
  %t2539 = load i32, ptr %s0
  %t2540 = add i32 0, 0
  %t2541 = call i32 @dit_f3(i32 %t2539, i32 %t2540, i32 0, i32 0)
  store i32 %t2541, ptr %s3
  %t2542 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t2543 = add i32 0, 0
  %t2544 = load i32, ptr %s0
  %t2545 = load i32, ptr %s3
  %t2546 = call i32 @dit_f5(i32 %t2544, i32 %t2545, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t2547 = add i32 0, 0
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
  %t2548 = add i32 0, 0
  %t2549 = load i32, ptr %s3
  br label %Lend_2507
Lelse_2507:
  %t2550 = load i32, ptr %s2
  %t2551 = add i32 0, 46
  %t2552 = icmp eq i32 %t2550, %t2551
  %t2553 = zext i1 %t2552 to i32
  %t2554 = icmp ne i32 %t2553, 0
  br i1 %t2554, label %Lthen_2554, label %Lelse_2554
Lthen_2554:
  %t2555 = load i32, ptr %s0
  %t2556 = add i32 0, 0
  %t2557 = call i32 @dit_f4(i32 %t2555, i32 %t2556, i32 0, i32 0)
  %t2558 = add i32 0, 48
  %t2559 = sub i32 %t2557, %t2558
  store i32 %t2559, ptr %s4
  %t2560 = add i32 0, 0
  %t2561 = load i32, ptr %s0
  %t2562 = add i32 0, 0
  %t2563 = call i32 @dit_f1(i32 %t2561, i32 %t2562, i32 0, i32 0)
  store i32 %t2563, ptr %s5
  %t2564 = add i32 0, 0
  %t2565 = load i32, ptr %s0
  %t2566 = load i32, ptr %s4
  %t2567 = add i32 %t2565, 6
  %t2568 = call ptr @dit_ptr(i32 %t2567)
  store i32 %t2566, ptr %t2568, !tbaa !2
  %t2569 = add i32 0, 0
  %t2570 = load i32, ptr %s0
  %t2571 = load i32, ptr %s5
  %t2572 = call i32 @dit_f9(i32 %t2570, i32 %t2571, i32 0, i32 0)
  store i32 %t2572, ptr %s5
  %t2573 = add i32 0, 0
  %t2574 = load i32, ptr %s0
  %t2575 = load i32, ptr %s5
  %t2576 = call i32 @dit_f7(i32 %t2574, i32 %t2575, i32 0, i32 0)
  br label %Lend_2554
Lelse_2554:
  %t2577 = load i32, ptr %s2
  %t2578 = add i32 0, 86
  %t2579 = icmp eq i32 %t2577, %t2578
  %t2580 = zext i1 %t2579 to i32
  %t2581 = icmp ne i32 %t2580, 0
  br i1 %t2581, label %Lthen_2581, label %Lelse_2581
Lthen_2581:
  %t2582 = load i32, ptr %s0
  %t2583 = add i32 0, 0
  %t2584 = call i32 @dit_f1(i32 %t2582, i32 %t2583, i32 0, i32 0)
  store i32 %t2584, ptr %s5
  %t2585 = add i32 0, 0
  %t2586 = load i32, ptr %s0
  %t2587 = add i32 0, 0
  %t2588 = call i32 @dit_f3(i32 %t2586, i32 %t2587, i32 0, i32 0)
  store i32 %t2588, ptr %s3
  %t2589 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t2590 = add i32 0, 0
  %t2591 = load i32, ptr %s0
  %t2592 = load i32, ptr %s3
  %t2593 = call i32 @dit_f5(i32 %t2591, i32 %t2592, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t2594 = add i32 0, 0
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
  %t2595 = add i32 0, 0
  %t2596 = load i32, ptr %s0
  %t2597 = add i32 0, 0
  %t2598 = call i32 @dit_f3(i32 %t2596, i32 %t2597, i32 0, i32 0)
  store i32 %t2598, ptr %s4
  %t2599 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t2600 = add i32 0, 0
  %t2601 = load i32, ptr %s0
  %t2602 = load i32, ptr %s4
  %t2603 = call i32 @dit_f5(i32 %t2601, i32 %t2602, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t2604 = add i32 0, 0
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t2605 = add i32 0, 0
  %t2606 = load i32, ptr %s0
  %t2607 = load i32, ptr %s3
  %t2608 = call i32 @dit_f5(i32 %t2606, i32 %t2607, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  %t2609 = add i32 0, 0
  %t2610 = load i32, ptr %s0
  %t2611 = load i32, ptr %s5
  %t2612 = call i32 @dit_f5(i32 %t2610, i32 %t2611, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t2613 = add i32 0, 0
  %t2614 = load i32, ptr %s0
  %t2615 = add i32 0, 2
  %t2616 = add i32 %t2614, 6
  %t2617 = call ptr @dit_ptr(i32 %t2616)
  store i32 %t2615, ptr %t2617, !tbaa !2
  %t2618 = add i32 0, 0
  %t2619 = load i32, ptr %s0
  %t2620 = load i32, ptr %s4
  %t2621 = call i32 @dit_f9(i32 %t2619, i32 %t2620, i32 0, i32 0)
  store i32 %t2621, ptr %s4
  %t2622 = add i32 0, 0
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
  %t2623 = add i32 0, 0
  %t2624 = load i32, ptr %s0
  %t2625 = load i32, ptr %s4
  %t2626 = call i32 @dit_f5(i32 %t2624, i32 %t2625, i32 0, i32 0)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t2627 = add i32 0, 0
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
  %t2628 = add i32 0, 0
  %t2629 = load i32, ptr %s0
  %t2630 = load i32, ptr %s4
  %t2631 = call i32 @dit_f5(i32 %t2629, i32 %t2630, i32 0, i32 0)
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
  %t2632 = add i32 0, 0
  %t2633 = load i32, ptr %s0
  %t2634 = load i32, ptr %s3
  %t2635 = add i32 %t2633, 6
  %t2636 = call ptr @dit_ptr(i32 %t2635)
  store i32 %t2634, ptr %t2636, !tbaa !2
  %t2637 = add i32 0, 0
  %t2638 = load i32, ptr %s0
  %t2639 = load i32, ptr %s5
  %t2640 = call i32 @dit_f8(i32 %t2638, i32 %t2639, i32 0, i32 0)
  %t2641 = load i32, ptr %s0
  %t2642 = add i32 0, 1
  %t2643 = add i32 %t2641, 6
  %t2644 = call ptr @dit_ptr(i32 %t2643)
  store i32 %t2642, ptr %t2644, !tbaa !2
  %t2645 = add i32 0, 0
  %t2646 = load i32, ptr %s0
  %t2647 = load i32, ptr %s3
  %t2648 = call i32 @dit_f9(i32 %t2646, i32 %t2647, i32 0, i32 0)
  store i32 %t2648, ptr %s6
  %t2649 = add i32 0, 0
  %t2650 = load i32, ptr %s0
  %t2651 = add i32 0, 0
  %t2652 = call i32 @dit_f3(i32 %t2650, i32 %t2651, i32 0, i32 0)
  store i32 %t2652, ptr %s7
  %t2653 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t2654 = add i32 0, 0
  %t2655 = load i32, ptr %s0
  %t2656 = load i32, ptr %s7
  %t2657 = call i32 @dit_f5(i32 %t2655, i32 %t2656, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t2658 = add i32 0, 0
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
  %t2659 = add i32 0, 0
  %t2660 = load i32, ptr %s0
  %t2661 = load i32, ptr %s6
  %t2662 = add i32 %t2660, 6
  %t2663 = call ptr @dit_ptr(i32 %t2662)
  store i32 %t2661, ptr %t2663, !tbaa !2
  %t2664 = add i32 0, 0
  %t2665 = load i32, ptr %s0
  %t2666 = load i32, ptr %s7
  %t2667 = call i32 @dit_f8(i32 %t2665, i32 %t2666, i32 0, i32 0)
  %t2668 = load i32, ptr %s3
  br label %Lend_2581
Lelse_2581:
  %t2669 = load i32, ptr %s2
  %t2670 = add i32 0, 94
  %t2671 = icmp eq i32 %t2669, %t2670
  %t2672 = zext i1 %t2671 to i32
  %t2673 = icmp ne i32 %t2672, 0
  br i1 %t2673, label %Lthen_2673, label %Lelse_2673
Lthen_2673:
  %t2674 = load i32, ptr %s0
  %t2675 = add i32 0, 0
  %t2676 = call i32 @dit_f1(i32 %t2674, i32 %t2675, i32 0, i32 0)
  store i32 %t2676, ptr %s5
  %t2677 = add i32 0, 0
  %t2678 = load i32, ptr %s0
  %t2679 = add i32 0, 0
  %t2680 = call i32 @dit_f1(i32 %t2678, i32 %t2679, i32 0, i32 0)
  store i32 %t2680, ptr %s6
  %t2681 = add i32 0, 0
  %t2682 = load i32, ptr %s0
  %t2683 = add i32 0, 1
  %t2684 = add i32 %t2682, 6
  %t2685 = call ptr @dit_ptr(i32 %t2684)
  store i32 %t2683, ptr %t2685, !tbaa !2
  %t2686 = add i32 0, 0
  %t2687 = load i32, ptr %s0
  %t2688 = load i32, ptr %s5
  %t2689 = call i32 @dit_f9(i32 %t2687, i32 %t2688, i32 0, i32 0)
  store i32 %t2689, ptr %s4
  %t2690 = add i32 0, 0
  %t2691 = load i32, ptr %s0
  %t2692 = load i32, ptr %s4
  %t2693 = call i32 @dit_f7(i32 %t2691, i32 %t2692, i32 0, i32 0)
  store i32 %t2693, ptr %s7
  %t2694 = add i32 0, 0
  %t2695 = load i32, ptr %s0
  %t2696 = add i32 0, 0
  %t2697 = call i32 @dit_f3(i32 %t2695, i32 %t2696, i32 0, i32 0)
  store i32 %t2697, ptr %s3
  %t2698 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t2699 = add i32 0, 0
  %t2700 = load i32, ptr %s0
  %t2701 = load i32, ptr %s3
  %t2702 = call i32 @dit_f5(i32 %t2700, i32 %t2701, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t2703 = add i32 0, 0
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t2704 = add i32 0, 0
  %t2705 = load i32, ptr %s0
  %t2706 = load i32, ptr %s5
  %t2707 = call i32 @dit_f5(i32 %t2705, i32 %t2706, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  %t2708 = add i32 0, 0
  %t2709 = load i32, ptr %s0
  %t2710 = load i32, ptr %s7
  %t2711 = call i32 @dit_f5(i32 %t2709, i32 %t2710, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t2712 = add i32 0, 0
  %t2713 = load i32, ptr %s0
  %t2714 = add i32 0, 2
  %t2715 = add i32 %t2713, 6
  %t2716 = call ptr @dit_ptr(i32 %t2715)
  store i32 %t2714, ptr %t2716, !tbaa !2
  %t2717 = add i32 0, 0
  %t2718 = load i32, ptr %s0
  %t2719 = load i32, ptr %s3
  %t2720 = call i32 @dit_f9(i32 %t2718, i32 %t2719, i32 0, i32 0)
  store i32 %t2720, ptr %s3
  %t2721 = add i32 0, 0
  %t2722 = load i32, ptr %s0
  %t2723 = load i32, ptr %s3
  %t2724 = add i32 %t2722, 6
  %t2725 = call ptr @dit_ptr(i32 %t2724)
  store i32 %t2723, ptr %t2725, !tbaa !2
  %t2726 = add i32 0, 0
  %t2727 = load i32, ptr %s0
  %t2728 = load i32, ptr %s6
  %t2729 = call i32 @dit_f8(i32 %t2727, i32 %t2728, i32 0, i32 0)
  %t2730 = load i32, ptr %s0
  %t2731 = add i32 0, 1
  %t2732 = add i32 %t2730, 6
  %t2733 = call ptr @dit_ptr(i32 %t2732)
  store i32 %t2731, ptr %t2733, !tbaa !2
  %t2734 = add i32 0, 0
  %t2735 = load i32, ptr %s0
  %t2736 = load i32, ptr %s7
  %t2737 = call i32 @dit_f9(i32 %t2735, i32 %t2736, i32 0, i32 0)
  store i32 %t2737, ptr %s7
  %t2738 = add i32 0, 0
  %t2739 = load i32, ptr %s0
  %t2740 = load i32, ptr %s4
  %t2741 = add i32 %t2739, 6
  %t2742 = call ptr @dit_ptr(i32 %t2741)
  store i32 %t2740, ptr %t2742, !tbaa !2
  %t2743 = add i32 0, 0
  %t2744 = load i32, ptr %s0
  %t2745 = load i32, ptr %s7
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
  br label %Lend_2673
Lelse_2673:
  %t2758 = load i32, ptr %s2
  %t2759 = add i32 0, 69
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
  %t2768 = add i32 0, 0
  %t2769 = call i32 @dit_f1(i32 %t2767, i32 %t2768, i32 0, i32 0)
  store i32 %t2769, ptr %s6
  %t2770 = add i32 0, 0
  %t2771 = load i32, ptr %s0
  %t2772 = add i32 0, 0
  %t2773 = call i32 @dit_f3(i32 %t2771, i32 %t2772, i32 0, i32 0)
  store i32 %t2773, ptr %s3
  %t2774 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t2775 = add i32 0, 0
  %t2776 = load i32, ptr %s0
  %t2777 = load i32, ptr %s3
  %t2778 = call i32 @dit_f5(i32 %t2776, i32 %t2777, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t2779 = add i32 0, 0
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
  %t2780 = add i32 0, 0
  %t2781 = load i32, ptr %s0
  %t2782 = add i32 0, 2
  %t2783 = add i32 %t2781, 6
  %t2784 = call ptr @dit_ptr(i32 %t2783)
  store i32 %t2782, ptr %t2784, !tbaa !2
  %t2785 = add i32 0, 0
  %t2786 = load i32, ptr %s0
  %t2787 = load i32, ptr %s3
  %t2788 = call i32 @dit_f9(i32 %t2786, i32 %t2787, i32 0, i32 0)
  store i32 %t2788, ptr %s4
  %t2789 = add i32 0, 0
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
  %t2790 = add i32 0, 0
  %t2791 = load i32, ptr %s0
  %t2792 = load i32, ptr %s4
  %t2793 = call i32 @dit_f5(i32 %t2791, i32 %t2792, i32 0, i32 0)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t2794 = add i32 0, 0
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
  %t2795 = add i32 0, 0
  %t2796 = load i32, ptr %s0
  %t2797 = load i32, ptr %s4
  %t2798 = call i32 @dit_f5(i32 %t2796, i32 %t2797, i32 0, i32 0)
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
  %t2799 = add i32 0, 0
  %t2800 = load i32, ptr %s0
  %t2801 = load i32, ptr %s3
  %t2802 = add i32 %t2800, 6
  %t2803 = call ptr @dit_ptr(i32 %t2802)
  store i32 %t2801, ptr %t2803, !tbaa !2
  %t2804 = add i32 0, 0
  %t2805 = load i32, ptr %s0
  %t2806 = load i32, ptr %s5
  %t2807 = call i32 @dit_f8(i32 %t2805, i32 %t2806, i32 0, i32 0)
  %t2808 = load i32, ptr %s0
  %t2809 = add i32 0, 1
  %t2810 = add i32 %t2808, 6
  %t2811 = call ptr @dit_ptr(i32 %t2810)
  store i32 %t2809, ptr %t2811, !tbaa !2
  %t2812 = add i32 0, 0
  %t2813 = load i32, ptr %s0
  %t2814 = load i32, ptr %s3
  %t2815 = call i32 @dit_f9(i32 %t2813, i32 %t2814, i32 0, i32 0)
  store i32 %t2815, ptr %s4
  %t2816 = add i32 0, 0
  %t2817 = load i32, ptr %s0
  %t2818 = load i32, ptr %s4
  %t2819 = add i32 %t2817, 6
  %t2820 = call ptr @dit_ptr(i32 %t2819)
  store i32 %t2818, ptr %t2820, !tbaa !2
  %t2821 = add i32 0, 0
  %t2822 = load i32, ptr %s0
  %t2823 = load i32, ptr %s6
  %t2824 = call i32 @dit_f8(i32 %t2822, i32 %t2823, i32 0, i32 0)
  %t2825 = load i32, ptr %s3
  br label %Lend_2762
Lelse_2762:
  %t2826 = load i32, ptr %s2
  %t2827 = add i32 0, 68
  %t2828 = icmp eq i32 %t2826, %t2827
  %t2829 = zext i1 %t2828 to i32
  %t2830 = icmp ne i32 %t2829, 0
  br i1 %t2830, label %Lthen_2830, label %Lelse_2830
Lthen_2830:
  %t2831 = load i32, ptr %s0
  %t2832 = add i32 0, 0
  %t2833 = call i32 @dit_f1(i32 %t2831, i32 %t2832, i32 0, i32 0)
  store i32 %t2833, ptr %s5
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
  %t2844 = add i32 0, 0
  %t2845 = load i32, ptr %s0
  %t2846 = add i32 0, 0
  %t2847 = call i32 @dit_f3(i32 %t2845, i32 %t2846, i32 0, i32 0)
  store i32 %t2847, ptr %s4
  %t2848 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t2849 = add i32 0, 0
  %t2850 = load i32, ptr %s0
  %t2851 = load i32, ptr %s4
  %t2852 = call i32 @dit_f5(i32 %t2850, i32 %t2851, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t2853 = add i32 0, 0
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t2854 = add i32 0, 0
  %t2855 = load i32, ptr %s0
  %t2856 = load i32, ptr %s3
  %t2857 = call i32 @dit_f5(i32 %t2855, i32 %t2856, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  %t2858 = add i32 0, 0
  %t2859 = load i32, ptr %s0
  %t2860 = load i32, ptr %s5
  %t2861 = call i32 @dit_f5(i32 %t2859, i32 %t2860, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t2862 = add i32 0, 0
  %t2863 = load i32, ptr %s0
  %t2864 = add i32 0, 3
  %t2865 = add i32 %t2863, 6
  %t2866 = call ptr @dit_ptr(i32 %t2865)
  store i32 %t2864, ptr %t2866, !tbaa !2
  %t2867 = add i32 0, 0
  %t2868 = load i32, ptr %s0
  %t2869 = load i32, ptr %s4
  %t2870 = call i32 @dit_f9(i32 %t2868, i32 %t2869, i32 0, i32 0)
  store i32 %t2870, ptr %s4
  %t2871 = add i32 0, 0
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
  %t2872 = add i32 0, 0
  %t2873 = load i32, ptr %s0
  %t2874 = load i32, ptr %s4
  %t2875 = call i32 @dit_f5(i32 %t2873, i32 %t2874, i32 0, i32 0)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t2876 = add i32 0, 0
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
  %t2877 = add i32 0, 0
  %t2878 = load i32, ptr %s0
  %t2879 = load i32, ptr %s4
  %t2880 = call i32 @dit_f5(i32 %t2878, i32 %t2879, i32 0, i32 0)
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
  %t2881 = add i32 0, 0
  %t2882 = load i32, ptr %s0
  %t2883 = load i32, ptr %s3
  %t2884 = add i32 %t2882, 6
  %t2885 = call ptr @dit_ptr(i32 %t2884)
  store i32 %t2883, ptr %t2885, !tbaa !2
  %t2886 = add i32 0, 0
  %t2887 = load i32, ptr %s0
  %t2888 = load i32, ptr %s5
  %t2889 = call i32 @dit_f8(i32 %t2887, i32 %t2888, i32 0, i32 0)
  %t2890 = load i32, ptr %s0
  %t2891 = add i32 0, 1
  %t2892 = add i32 %t2890, 6
  %t2893 = call ptr @dit_ptr(i32 %t2892)
  store i32 %t2891, ptr %t2893, !tbaa !2
  %t2894 = add i32 0, 0
  %t2895 = load i32, ptr %s0
  %t2896 = load i32, ptr %s3
  %t2897 = call i32 @dit_f9(i32 %t2895, i32 %t2896, i32 0, i32 0)
  store i32 %t2897, ptr %s6
  %t2898 = add i32 0, 0
  %t2899 = load i32, ptr %s0
  %t2900 = add i32 0, 0
  %t2901 = call i32 @dit_f3(i32 %t2899, i32 %t2900, i32 0, i32 0)
  store i32 %t2901, ptr %s7
  %t2902 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t2903 = add i32 0, 0
  %t2904 = load i32, ptr %s0
  %t2905 = load i32, ptr %s7
  %t2906 = call i32 @dit_f5(i32 %t2904, i32 %t2905, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t2907 = add i32 0, 0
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
  %t2908 = add i32 0, 0
  %t2909 = load i32, ptr %s0
  %t2910 = load i32, ptr %s6
  %t2911 = add i32 %t2909, 6
  %t2912 = call ptr @dit_ptr(i32 %t2911)
  store i32 %t2910, ptr %t2912, !tbaa !2
  %t2913 = add i32 0, 0
  %t2914 = load i32, ptr %s0
  %t2915 = load i32, ptr %s7
  %t2916 = call i32 @dit_f8(i32 %t2914, i32 %t2915, i32 0, i32 0)
  %t2917 = load i32, ptr %s0
  %t2918 = add i32 0, 2
  %t2919 = add i32 %t2917, 6
  %t2920 = call ptr @dit_ptr(i32 %t2919)
  store i32 %t2918, ptr %t2920, !tbaa !2
  %t2921 = add i32 0, 0
  %t2922 = load i32, ptr %s0
  %t2923 = load i32, ptr %s3
  %t2924 = call i32 @dit_f9(i32 %t2922, i32 %t2923, i32 0, i32 0)
  store i32 %t2924, ptr %s6
  %t2925 = add i32 0, 0
  %t2926 = load i32, ptr %s0
  %t2927 = add i32 0, 3
  %t2928 = add i32 %t2926, 6
  %t2929 = call ptr @dit_ptr(i32 %t2928)
  store i32 %t2927, ptr %t2929, !tbaa !2
  %t2930 = add i32 0, 0
  %t2931 = load i32, ptr %s0
  %t2932 = load i32, ptr %s3
  %t2933 = call i32 @dit_f9(i32 %t2931, i32 %t2932, i32 0, i32 0)
  store i32 %t2933, ptr %s7
  %t2934 = add i32 0, 0
  %t2935 = load i32, ptr %s0
  %t2936 = load i32, ptr %s6
  %t2937 = add i32 %t2935, 6
  %t2938 = call ptr @dit_ptr(i32 %t2937)
  store i32 %t2936, ptr %t2938, !tbaa !2
  %t2939 = add i32 0, 0
  %t2940 = load i32, ptr %s0
  %t2941 = load i32, ptr %s7
  %t2942 = call i32 @dit_f8(i32 %t2940, i32 %t2941, i32 0, i32 0)
  %t2943 = load i32, ptr %s3
  br label %Lend_2830
Lelse_2830:
  %t2944 = load i32, ptr %s2
  %t2945 = add i32 0, 71
  %t2946 = icmp eq i32 %t2944, %t2945
  %t2947 = zext i1 %t2946 to i32
  %t2948 = icmp ne i32 %t2947, 0
  br i1 %t2948, label %Lthen_2948, label %Lelse_2948
Lthen_2948:
  %t2949 = load i32, ptr %s0
  %t2950 = add i32 0, 0
  %t2951 = call i32 @dit_f1(i32 %t2949, i32 %t2950, i32 0, i32 0)
  store i32 %t2951, ptr %s5
  %t2952 = add i32 0, 0
  %t2953 = load i32, ptr %s0
  %t2954 = add i32 0, 0
  %t2955 = call i32 @dit_f1(i32 %t2953, i32 %t2954, i32 0, i32 0)
  store i32 %t2955, ptr %s6
  %t2956 = add i32 0, 0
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
  %t2957 = add i32 0, 0
  %t2958 = load i32, ptr %s0
  %t2959 = load i32, ptr %s5
  %t2960 = call i32 @dit_f5(i32 %t2958, i32 %t2959, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t2961 = add i32 0, 0
  %t2962 = load i32, ptr %s0
  %t2963 = load i32, ptr %s6
  %t2964 = call i32 @dit_f5(i32 %t2962, i32 %t2963, i32 0, i32 0)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t2965 = add i32 0, 0
  %t2966 = load i32, ptr %s0
  %t2967 = add i32 0, 0
  %t2968 = call i32 @dit_f3(i32 %t2966, i32 %t2967, i32 0, i32 0)
  store i32 %t2968, ptr %s3
  %t2969 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t2970 = add i32 0, 0
  %t2971 = load i32, ptr %s0
  %t2972 = load i32, ptr %s3
  %t2973 = call i32 @dit_f5(i32 %t2971, i32 %t2972, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t2974 = add i32 0, 0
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
  %t2975 = add i32 0, 0
  %t2976 = load i32, ptr %s3
  br label %Lend_2948
Lelse_2948:
  %t2977 = load i32, ptr %s2
  %t2978 = add i32 0, 103
  %t2979 = icmp eq i32 %t2977, %t2978
  %t2980 = zext i1 %t2979 to i32
  %t2981 = icmp ne i32 %t2980, 0
  br i1 %t2981, label %Lthen_2981, label %Lelse_2981
Lthen_2981:
  %t2982 = load i32, ptr %s0
  %t2983 = add i32 0, 0
  %t2984 = call i32 @dit_f1(i32 %t2982, i32 %t2983, i32 0, i32 0)
  store i32 %t2984, ptr %s5
  %t2985 = add i32 0, 0
  %t2986 = load i32, ptr %s0
  %t2987 = add i32 0, 0
  %t2988 = call i32 @dit_f1(i32 %t2986, i32 %t2987, i32 0, i32 0)
  store i32 %t2988, ptr %s6
  %t2989 = add i32 0, 0
  %t2990 = load i32, ptr %s0
  %t2991 = add i32 0, 2
  %t2992 = add i32 %t2990, 6
  %t2993 = call ptr @dit_ptr(i32 %t2992)
  store i32 %t2991, ptr %t2993, !tbaa !2
  %t2994 = add i32 0, 0
  %t2995 = load i32, ptr %s0
  %t2996 = load i32, ptr %s5
  %t2997 = call i32 @dit_f9(i32 %t2995, i32 %t2996, i32 0, i32 0)
  store i32 %t2997, ptr %s4
  %t2998 = add i32 0, 0
  %t2999 = load i32, ptr %s0
  %t3000 = load i32, ptr %s4
  %t3001 = call i32 @dit_f7(i32 %t2999, i32 %t3000, i32 0, i32 0)
  store i32 %t3001, ptr %s4
  %t3002 = add i32 0, 0
  %t3003 = load i32, ptr %s0
  %t3004 = add i32 0, 0
  %t3005 = call i32 @dit_f3(i32 %t3003, i32 %t3004, i32 0, i32 0)
  store i32 %t3005, ptr %s5
  %t3006 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t3007 = add i32 0, 0
  %t3008 = load i32, ptr %s0
  %t3009 = load i32, ptr %s5
  %t3010 = call i32 @dit_f5(i32 %t3008, i32 %t3009, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t3011 = add i32 0, 0
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3012 = add i32 0, 0
  %t3013 = load i32, ptr %s0
  %t3014 = load i32, ptr %s4
  %t3015 = call i32 @dit_f5(i32 %t3013, i32 %t3014, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  %t3016 = add i32 0, 0
  %t3017 = load i32, ptr %s0
  %t3018 = load i32, ptr %s6
  %t3019 = call i32 @dit_f5(i32 %t3017, i32 %t3018, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t3020 = add i32 0, 0
  %t3021 = load i32, ptr %s0
  %t3022 = load i32, ptr %s5
  %t3023 = call i32 @dit_f7(i32 %t3021, i32 %t3022, i32 0, i32 0)
  br label %Lend_2981
Lelse_2981:
  %t3024 = load i32, ptr %s2
  %t3025 = add i32 0, 108
  %t3026 = icmp eq i32 %t3024, %t3025
  %t3027 = zext i1 %t3026 to i32
  %t3028 = icmp ne i32 %t3027, 0
  br i1 %t3028, label %Lthen_3028, label %Lelse_3028
Lthen_3028:
  %t3029 = load i32, ptr %s0
  %t3030 = add i32 0, 0
  %t3031 = call i32 @dit_f1(i32 %t3029, i32 %t3030, i32 0, i32 0)
  store i32 %t3031, ptr %s5
  %t3032 = add i32 0, 0
  %t3033 = load i32, ptr %s0
  %t3034 = add i32 0, 1
  %t3035 = add i32 %t3033, 6
  %t3036 = call ptr @dit_ptr(i32 %t3035)
  store i32 %t3034, ptr %t3036, !tbaa !2
  %t3037 = add i32 0, 0
  %t3038 = load i32, ptr %s0
  %t3039 = load i32, ptr %s5
  %t3040 = call i32 @dit_f9(i32 %t3038, i32 %t3039, i32 0, i32 0)
  store i32 %t3040, ptr %s4
  %t3041 = add i32 0, 0
  %t3042 = load i32, ptr %s0
  %t3043 = load i32, ptr %s4
  %t3044 = call i32 @dit_f7(i32 %t3042, i32 %t3043, i32 0, i32 0)
  br label %Lend_3028
Lelse_3028:
  %t3045 = load i32, ptr %s2
  %t3046 = add i32 0, 100
  %t3047 = icmp eq i32 %t3045, %t3046
  %t3048 = zext i1 %t3047 to i32
  %t3049 = icmp ne i32 %t3048, 0
  br i1 %t3049, label %Lthen_3049, label %Lelse_3049
Lthen_3049:
  %t3050 = load i32, ptr %s0
  %t3051 = add i32 0, 0
  %t3052 = call i32 @dit_f1(i32 %t3050, i32 %t3051, i32 0, i32 0)
  store i32 %t3052, ptr %s5
  %t3053 = add i32 0, 0
  %t3054 = load i32, ptr %s0
  %t3055 = add i32 0, 1
  %t3056 = add i32 %t3054, 6
  %t3057 = call ptr @dit_ptr(i32 %t3056)
  store i32 %t3055, ptr %t3057, !tbaa !2
  %t3058 = add i32 0, 0
  %t3059 = load i32, ptr %s0
  %t3060 = load i32, ptr %s5
  %t3061 = call i32 @dit_f9(i32 %t3059, i32 %t3060, i32 0, i32 0)
  store i32 %t3061, ptr %s4
  %t3062 = add i32 0, 0
  %t3063 = load i32, ptr %s0
  %t3064 = load i32, ptr %s4
  %t3065 = call i32 @dit_f7(i32 %t3063, i32 %t3064, i32 0, i32 0)
  br label %Lend_3049
Lelse_3049:
  %t3066 = load i32, ptr %s2
  %t3067 = add i32 0, 107
  %t3068 = icmp eq i32 %t3066, %t3067
  %t3069 = zext i1 %t3068 to i32
  %t3070 = icmp ne i32 %t3069, 0
  br i1 %t3070, label %Lthen_3070, label %Lelse_3070
Lthen_3070:
  %t3071 = load i32, ptr %s0
  %t3072 = add i32 0, 0
  %t3073 = call i32 @dit_f3(i32 %t3071, i32 %t3072, i32 0, i32 0)
  store i32 %t3073, ptr %s4
  %t3074 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t3075 = add i32 0, 0
  %t3076 = load i32, ptr %s0
  %t3077 = load i32, ptr %s4
  %t3078 = call i32 @dit_f5(i32 %t3076, i32 %t3077, i32 0, i32 0)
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
  %t3079 = add i32 0, 0
  %t3080 = load i32, ptr %s0
  %t3081 = add i32 0, 0
  %t3082 = call i32 @dit_f1(i32 %t3080, i32 %t3081, i32 0, i32 0)
  store i32 %t3082, ptr %s3
  %t3083 = add i32 0, 0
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
  %t3084 = add i32 0, 0
  %t3085 = load i32, ptr %s0
  %t3086 = load i32, ptr %s4
  %t3087 = call i32 @dit_f5(i32 %t3085, i32 %t3086, i32 0, i32 0)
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
  %t3088 = add i32 0, 0
  %t3089 = load i32, ptr %s3
  br label %Lend_3070
Lelse_3070:
  %t3090 = load i32, ptr %s2
  %t3091 = add i32 0, 75
  %t3092 = icmp eq i32 %t3090, %t3091
  %t3093 = zext i1 %t3092 to i32
  %t3094 = icmp ne i32 %t3093, 0
  br i1 %t3094, label %Lthen_3094, label %Lelse_3094
Lthen_3094:
  %t3095 = load i32, ptr %s0
  %t3096 = add i32 0, 0
  %t3097 = call i32 @dit_f1(i32 %t3095, i32 %t3096, i32 0, i32 0)
  store i32 %t3097, ptr %s4
  %t3098 = add i32 0, 0
  %t3099 = load i32, ptr %s0
  %t3100 = add i32 0, 0
  %t3101 = call i32 @dit_f1(i32 %t3099, i32 %t3100, i32 0, i32 0)
  store i32 %t3101, ptr %s5
  %t3102 = add i32 0, 0
  %t3103 = load i32, ptr %s0
  %t3104 = add i32 0, 0
  %t3105 = call i32 @dit_f1(i32 %t3103, i32 %t3104, i32 0, i32 0)
  store i32 %t3105, ptr %s6
  %t3106 = add i32 0, 0
  %t3107 = load i32, ptr %s0
  %t3108 = add i32 0, 0
  %t3109 = call i32 @dit_f3(i32 %t3107, i32 %t3108, i32 0, i32 0)
  store i32 %t3109, ptr %s3
  %t3110 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t3111 = add i32 0, 0
  %t3112 = load i32, ptr %s0
  %t3113 = load i32, ptr %s3
  %t3114 = call i32 @dit_f5(i32 %t3112, i32 %t3113, i32 0, i32 0)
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
  %t3115 = add i32 0, 0
  %t3116 = load i32, ptr %s0
  %t3117 = load i32, ptr %s4
  %t3118 = call i32 @dit_f5(i32 %t3116, i32 %t3117, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3119 = add i32 0, 0
  %t3120 = load i32, ptr %s0
  %t3121 = load i32, ptr %s5
  %t3122 = call i32 @dit_f5(i32 %t3120, i32 %t3121, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3123 = add i32 0, 0
  %t3124 = load i32, ptr %s0
  %t3125 = load i32, ptr %s6
  %t3126 = call i32 @dit_f5(i32 %t3124, i32 %t3125, i32 0, i32 0)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t3127 = add i32 0, 0
  %t3128 = load i32, ptr %s3
  br label %Lend_3094
Lelse_3094:
  %t3129 = load i32, ptr %s2
  %t3130 = add i32 0, 74
  %t3131 = icmp eq i32 %t3129, %t3130
  %t3132 = zext i1 %t3131 to i32
  %t3133 = icmp ne i32 %t3132, 0
  br i1 %t3133, label %Lthen_3133, label %Lelse_3133
Lthen_3133:
  %t3134 = load i32, ptr %s0
  %t3135 = add i32 0, 0
  %t3136 = call i32 @dit_f1(i32 %t3134, i32 %t3135, i32 0, i32 0)
  store i32 %t3136, ptr %s4
  %t3137 = add i32 0, 0
  %t3138 = load i32, ptr %s0
  %t3139 = add i32 0, 0
  %t3140 = call i32 @dit_f1(i32 %t3138, i32 %t3139, i32 0, i32 0)
  store i32 %t3140, ptr %s5
  %t3141 = add i32 0, 0
  %t3142 = load i32, ptr %s0
  %t3143 = add i32 0, 0
  %t3144 = call i32 @dit_f1(i32 %t3142, i32 %t3143, i32 0, i32 0)
  store i32 %t3144, ptr %s6
  %t3145 = add i32 0, 0
  %t3146 = load i32, ptr %s0
  %t3147 = add i32 0, 0
  %t3148 = call i32 @dit_f1(i32 %t3146, i32 %t3147, i32 0, i32 0)
  store i32 %t3148, ptr %s7
  %t3149 = add i32 0, 0
  %t3150 = load i32, ptr %s0
  %t3151 = add i32 0, 0
  %t3152 = call i32 @dit_f3(i32 %t3150, i32 %t3151, i32 0, i32 0)
  store i32 %t3152, ptr %s3
  %t3153 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t3154 = add i32 0, 0
  %t3155 = load i32, ptr %s0
  %t3156 = load i32, ptr %s3
  %t3157 = call i32 @dit_f5(i32 %t3155, i32 %t3156, i32 0, i32 0)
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
  %t3158 = add i32 0, 0
  %t3159 = load i32, ptr %s0
  %t3160 = load i32, ptr %s4
  %t3161 = call i32 @dit_f5(i32 %t3159, i32 %t3160, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3162 = add i32 0, 0
  %t3163 = load i32, ptr %s0
  %t3164 = load i32, ptr %s5
  %t3165 = call i32 @dit_f5(i32 %t3163, i32 %t3164, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3166 = add i32 0, 0
  %t3167 = load i32, ptr %s0
  %t3168 = load i32, ptr %s6
  %t3169 = call i32 @dit_f5(i32 %t3167, i32 %t3168, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3170 = add i32 0, 0
  %t3171 = load i32, ptr %s0
  %t3172 = load i32, ptr %s7
  %t3173 = call i32 @dit_f5(i32 %t3171, i32 %t3172, i32 0, i32 0)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t3174 = add i32 0, 0
  %t3175 = load i32, ptr %s3
  br label %Lend_3133
Lelse_3133:
  %t3176 = load i32, ptr %s2
  %t3177 = add i32 0, 85
  %t3178 = icmp eq i32 %t3176, %t3177
  %t3179 = zext i1 %t3178 to i32
  %t3180 = icmp ne i32 %t3179, 0
  br i1 %t3180, label %Lthen_3180, label %Lelse_3180
Lthen_3180:
  %t3181 = load i32, ptr %s0
  %t3182 = add i32 0, 0
  %t3183 = call i32 @dit_f1(i32 %t3181, i32 %t3182, i32 0, i32 0)
  store i32 %t3183, ptr %s4
  %t3184 = add i32 0, 0
  %t3185 = load i32, ptr %s0
  %t3186 = add i32 0, 0
  %t3187 = call i32 @dit_f1(i32 %t3185, i32 %t3186, i32 0, i32 0)
  store i32 %t3187, ptr %s5
  %t3188 = add i32 0, 0
  %t3189 = load i32, ptr %s0
  %t3190 = add i32 0, 0
  %t3191 = call i32 @dit_f1(i32 %t3189, i32 %t3190, i32 0, i32 0)
  store i32 %t3191, ptr %s6
  %t3192 = add i32 0, 0
  %t3193 = load i32, ptr %s0
  %t3194 = add i32 0, 0
  %t3195 = call i32 @dit_f1(i32 %t3193, i32 %t3194, i32 0, i32 0)
  store i32 %t3195, ptr %s7
  %t3196 = add i32 0, 0
  %t3197 = load i32, ptr %s0
  %t3198 = add i32 0, 0
  %t3199 = call i32 @dit_f3(i32 %t3197, i32 %t3198, i32 0, i32 0)
  store i32 %t3199, ptr %s3
  %t3200 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t3201 = add i32 0, 0
  %t3202 = load i32, ptr %s0
  %t3203 = load i32, ptr %s3
  %t3204 = call i32 @dit_f5(i32 %t3202, i32 %t3203, i32 0, i32 0)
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
  %t3205 = add i32 0, 0
  %t3206 = load i32, ptr %s0
  %t3207 = load i32, ptr %s4
  %t3208 = call i32 @dit_f5(i32 %t3206, i32 %t3207, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3209 = add i32 0, 0
  %t3210 = load i32, ptr %s0
  %t3211 = load i32, ptr %s5
  %t3212 = call i32 @dit_f5(i32 %t3210, i32 %t3211, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3213 = add i32 0, 0
  %t3214 = load i32, ptr %s0
  %t3215 = load i32, ptr %s6
  %t3216 = call i32 @dit_f5(i32 %t3214, i32 %t3215, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3217 = add i32 0, 0
  %t3218 = load i32, ptr %s0
  %t3219 = load i32, ptr %s7
  %t3220 = call i32 @dit_f5(i32 %t3218, i32 %t3219, i32 0, i32 0)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t3221 = add i32 0, 0
  %t3222 = load i32, ptr %s3
  br label %Lend_3180
Lelse_3180:
  %t3223 = load i32, ptr %s2
  %t3224 = add i32 0, 99
  %t3225 = icmp eq i32 %t3223, %t3224
  %t3226 = zext i1 %t3225 to i32
  %t3227 = icmp ne i32 %t3226, 0
  br i1 %t3227, label %Lthen_3227, label %Lelse_3227
Lthen_3227:
  %t3228 = add i32 0, 0
  store i32 %t3228, ptr %s4
  %t3229 = add i32 0, 0
  br label %Lwc_3230
Lwc_3230:
  %t3231 = load i32, ptr %s0
  %t3232 = add i32 %t3231, 1
  %t3233 = call ptr @dit_ptr(i32 %t3232)
  %t3234 = load i32, ptr %t3233, !tbaa !2
  %t3235 = load i32, ptr %s0
  %t3236 = add i32 %t3235, 2
  %t3237 = call ptr @dit_ptr(i32 %t3236)
  %t3238 = load i32, ptr %t3237, !tbaa !2
  %t3239 = icmp slt i32 %t3234, %t3238
  %t3240 = zext i1 %t3239 to i32
  %t3241 = icmp ne i32 %t3240, 0
  br i1 %t3241, label %Lthen_3241, label %Lelse_3241
Lthen_3241:
  %t3242 = load i32, ptr %s0
  %t3243 = call ptr @dit_ptr(i32 %t3242)
  %t3244 = load i32, ptr %t3243, !tbaa !2
  %t3245 = load i32, ptr %s0
  %t3246 = add i32 %t3245, 1
  %t3247 = call ptr @dit_ptr(i32 %t3246)
  %t3248 = load i32, ptr %t3247, !tbaa !2
  %t3249 = add i32 %t3244, 2
  %t3250 = call ptr @dit_ptr(i32 %t3249)
  %t3251 = load i32, ptr %t3250, !tbaa !2
  %t3252 = add i32 %t3251, %t3248
  %t3253 = call ptr @dit_ptr(i32 %t3252)
  %t3254 = load i32, ptr %t3253, !tbaa !2
  %t3255 = add i32 0, 47
  %t3256 = icmp sgt i32 %t3254, %t3255
  %t3257 = zext i1 %t3256 to i32
  %t3258 = icmp ne i32 %t3257, 0
  br i1 %t3258, label %Lthen_3258, label %Lelse_3258
Lthen_3258:
  %t3259 = load i32, ptr %s0
  %t3260 = call ptr @dit_ptr(i32 %t3259)
  %t3261 = load i32, ptr %t3260, !tbaa !2
  %t3262 = load i32, ptr %s0
  %t3263 = add i32 %t3262, 1
  %t3264 = call ptr @dit_ptr(i32 %t3263)
  %t3265 = load i32, ptr %t3264, !tbaa !2
  %t3266 = add i32 %t3261, 2
  %t3267 = call ptr @dit_ptr(i32 %t3266)
  %t3268 = load i32, ptr %t3267, !tbaa !2
  %t3269 = add i32 %t3268, %t3265
  %t3270 = call ptr @dit_ptr(i32 %t3269)
  %t3271 = load i32, ptr %t3270, !tbaa !2
  %t3272 = add i32 0, 58
  %t3273 = icmp slt i32 %t3271, %t3272
  %t3274 = zext i1 %t3273 to i32
  br label %Lend_3258
Lelse_3258:
  %t3275 = add i32 0, 0
  %t3276 = add i32 0, 1
  %t3277 = icmp eq i32 %t3275, %t3276
  %t3278 = zext i1 %t3277 to i32
  br label %Lend_3258
Lend_3258:
  %t3279 = phi i32 [ %t3274, %Lthen_3258 ], [ %t3278, %Lelse_3258 ]
  br label %Lend_3241
Lelse_3241:
  %t3280 = add i32 0, 0
  %t3281 = add i32 0, 1
  %t3282 = icmp eq i32 %t3280, %t3281
  %t3283 = zext i1 %t3282 to i32
  br label %Lend_3241
Lend_3241:
  %t3284 = phi i32 [ %t3279, %Lend_3258 ], [ %t3283, %Lelse_3241 ]
  %t3285 = icmp ne i32 %t3284, 0
  br i1 %t3285, label %Lwb_3230, label %Lwe_3230
Lwb_3230:
  %t3286 = load i32, ptr %s4
  %t3287 = add i32 0, 10
  %t3288 = mul i32 %t3286, %t3287
  %t3289 = load i32, ptr %s0
  %t3290 = call ptr @dit_ptr(i32 %t3289)
  %t3291 = load i32, ptr %t3290, !tbaa !2
  %t3292 = load i32, ptr %s0
  %t3293 = add i32 %t3292, 1
  %t3294 = call ptr @dit_ptr(i32 %t3293)
  %t3295 = load i32, ptr %t3294, !tbaa !2
  %t3296 = add i32 %t3291, 2
  %t3297 = call ptr @dit_ptr(i32 %t3296)
  %t3298 = load i32, ptr %t3297, !tbaa !2
  %t3299 = add i32 %t3298, %t3295
  %t3300 = call ptr @dit_ptr(i32 %t3299)
  %t3301 = load i32, ptr %t3300, !tbaa !2
  %t3302 = add i32 0, 48
  %t3303 = sub i32 %t3301, %t3302
  %t3304 = add i32 %t3288, %t3303
  store i32 %t3304, ptr %s4
  %t3305 = add i32 0, 0
  %t3306 = load i32, ptr %s0
  %t3307 = load i32, ptr %s0
  %t3308 = add i32 %t3307, 1
  %t3309 = call ptr @dit_ptr(i32 %t3308)
  %t3310 = load i32, ptr %t3309, !tbaa !2
  %t3311 = add i32 0, 1
  %t3312 = add i32 %t3310, %t3311
  %t3313 = add i32 %t3306, 1
  %t3314 = call ptr @dit_ptr(i32 %t3313)
  store i32 %t3312, ptr %t3314, !tbaa !2
  %t3315 = add i32 0, 0
  br label %Lwc_3230
Lwe_3230:
  %t3316 = add i32 0, 0
  %t3317 = load i32, ptr %s4
  %t3318 = add i32 0, 256
  %t3319 = icmp slt i32 %t3317, %t3318
  %t3320 = zext i1 %t3319 to i32
  %t3321 = icmp ne i32 %t3320, 0
  br i1 %t3321, label %Lthen_3321, label %Lelse_3321
Lthen_3321:
  %t3322 = load i32, ptr %s4
  %t3323 = call ptr @dit_ptr(i32 %t3322)
  %t3324 = load i32, ptr %t3323, !tbaa !2
  br label %Lend_3321
Lelse_3321:
  %t3325 = add i32 0, 2
  br label %Lend_3321
Lend_3321:
  %t3326 = phi i32 [ %t3324, %Lthen_3321 ], [ %t3325, %Lelse_3321 ]
  store i32 %t3326, ptr %s2
  %t3327 = add i32 0, 0
  %t3328 = load i32, ptr %s2
  %t3329 = add i32 0, 0
  %t3330 = icmp sgt i32 %t3328, %t3329
  %t3331 = zext i1 %t3330 to i32
  %t3332 = icmp ne i32 %t3331, 0
  br i1 %t3332, label %Lthen_3332, label %Lelse_3332
Lthen_3332:
  %t3333 = load i32, ptr %s0
  %t3334 = add i32 0, 0
  %t3335 = call i32 @dit_f1(i32 %t3333, i32 %t3334, i32 0, i32 0)
  br label %Lend_3332
Lelse_3332:
  %t3336 = add i32 0, -1
  br label %Lend_3332
Lend_3332:
  %t3337 = phi i32 [ %t3335, %Lthen_3332 ], [ %t3336, %Lelse_3332 ]
  store i32 %t3337, ptr %s1
  %t3338 = add i32 0, 0
  %t3339 = load i32, ptr %s2
  %t3340 = add i32 0, 1
  %t3341 = icmp sgt i32 %t3339, %t3340
  %t3342 = zext i1 %t3341 to i32
  %t3343 = icmp ne i32 %t3342, 0
  br i1 %t3343, label %Lthen_3343, label %Lelse_3343
Lthen_3343:
  %t3344 = load i32, ptr %s0
  %t3345 = add i32 0, 0
  %t3346 = call i32 @dit_f1(i32 %t3344, i32 %t3345, i32 0, i32 0)
  br label %Lend_3343
Lelse_3343:
  %t3347 = add i32 0, -1
  br label %Lend_3343
Lend_3343:
  %t3348 = phi i32 [ %t3346, %Lthen_3343 ], [ %t3347, %Lelse_3343 ]
  store i32 %t3348, ptr %s5
  %t3349 = add i32 0, 0
  %t3350 = load i32, ptr %s2
  %t3351 = add i32 0, 2
  %t3352 = icmp sgt i32 %t3350, %t3351
  %t3353 = zext i1 %t3352 to i32
  %t3354 = icmp ne i32 %t3353, 0
  br i1 %t3354, label %Lthen_3354, label %Lelse_3354
Lthen_3354:
  %t3355 = load i32, ptr %s0
  %t3356 = add i32 0, 0
  %t3357 = call i32 @dit_f1(i32 %t3355, i32 %t3356, i32 0, i32 0)
  br label %Lend_3354
Lelse_3354:
  %t3358 = add i32 0, -1
  br label %Lend_3354
Lend_3354:
  %t3359 = phi i32 [ %t3357, %Lthen_3354 ], [ %t3358, %Lelse_3354 ]
  store i32 %t3359, ptr %s6
  %t3360 = add i32 0, 0
  %t3361 = load i32, ptr %s2
  %t3362 = add i32 0, 3
  %t3363 = icmp sgt i32 %t3361, %t3362
  %t3364 = zext i1 %t3363 to i32
  %t3365 = icmp ne i32 %t3364, 0
  br i1 %t3365, label %Lthen_3365, label %Lelse_3365
Lthen_3365:
  %t3366 = load i32, ptr %s0
  %t3367 = add i32 0, 0
  %t3368 = call i32 @dit_f1(i32 %t3366, i32 %t3367, i32 0, i32 0)
  br label %Lend_3365
Lelse_3365:
  %t3369 = add i32 0, -1
  br label %Lend_3365
Lend_3365:
  %t3370 = phi i32 [ %t3368, %Lthen_3365 ], [ %t3369, %Lelse_3365 ]
  store i32 %t3370, ptr %s7
  %t3371 = add i32 0, 0
  %t3372 = load i32, ptr %s0
  %t3373 = add i32 0, 0
  %t3374 = call i32 @dit_f3(i32 %t3372, i32 %t3373, i32 0, i32 0)
  store i32 %t3374, ptr %s3
  %t3375 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t3376 = add i32 0, 0
  %t3377 = load i32, ptr %s0
  %t3378 = load i32, ptr %s3
  %t3379 = call i32 @dit_f5(i32 %t3377, i32 %t3378, i32 0, i32 0)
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
  %t3380 = add i32 0, 0
  %t3381 = load i32, ptr %s0
  %t3382 = load i32, ptr %s4
  %t3383 = call i32 @dit_f2(i32 %t3381, i32 %t3382, i32 0, i32 0)
  call i32 @putchar(i32 40)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3384 = add i32 0, 0
  %t3385 = load i32, ptr %s1
  %t3386 = add i32 0, 0
  %t3387 = icmp slt i32 %t3385, %t3386
  %t3388 = zext i1 %t3387 to i32
  %t3389 = icmp ne i32 %t3388, 0
  br i1 %t3389, label %Lthen_3389, label %Lelse_3389
Lthen_3389:
  call i32 @putchar(i32 48)
  %t3390 = add i32 0, 0
  br label %Lend_3389
Lelse_3389:
  %t3391 = load i32, ptr %s0
  %t3392 = load i32, ptr %s1
  %t3393 = call i32 @dit_f5(i32 %t3391, i32 %t3392, i32 0, i32 0)
  br label %Lend_3389
Lend_3389:
  %t3394 = phi i32 [ %t3390, %Lthen_3389 ], [ %t3393, %Lelse_3389 ]
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3395 = add i32 0, 0
  %t3396 = load i32, ptr %s5
  %t3397 = add i32 0, 0
  %t3398 = icmp slt i32 %t3396, %t3397
  %t3399 = zext i1 %t3398 to i32
  %t3400 = icmp ne i32 %t3399, 0
  br i1 %t3400, label %Lthen_3400, label %Lelse_3400
Lthen_3400:
  call i32 @putchar(i32 48)
  %t3401 = add i32 0, 0
  br label %Lend_3400
Lelse_3400:
  %t3402 = load i32, ptr %s0
  %t3403 = load i32, ptr %s5
  %t3404 = call i32 @dit_f5(i32 %t3402, i32 %t3403, i32 0, i32 0)
  br label %Lend_3400
Lend_3400:
  %t3405 = phi i32 [ %t3401, %Lthen_3400 ], [ %t3404, %Lelse_3400 ]
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3406 = add i32 0, 0
  %t3407 = load i32, ptr %s6
  %t3408 = add i32 0, 0
  %t3409 = icmp slt i32 %t3407, %t3408
  %t3410 = zext i1 %t3409 to i32
  %t3411 = icmp ne i32 %t3410, 0
  br i1 %t3411, label %Lthen_3411, label %Lelse_3411
Lthen_3411:
  call i32 @putchar(i32 48)
  %t3412 = add i32 0, 0
  br label %Lend_3411
Lelse_3411:
  %t3413 = load i32, ptr %s0
  %t3414 = load i32, ptr %s6
  %t3415 = call i32 @dit_f5(i32 %t3413, i32 %t3414, i32 0, i32 0)
  br label %Lend_3411
Lend_3411:
  %t3416 = phi i32 [ %t3412, %Lthen_3411 ], [ %t3415, %Lelse_3411 ]
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3417 = add i32 0, 0
  %t3418 = load i32, ptr %s7
  %t3419 = add i32 0, 0
  %t3420 = icmp slt i32 %t3418, %t3419
  %t3421 = zext i1 %t3420 to i32
  %t3422 = icmp ne i32 %t3421, 0
  br i1 %t3422, label %Lthen_3422, label %Lelse_3422
Lthen_3422:
  call i32 @putchar(i32 48)
  %t3423 = add i32 0, 0
  br label %Lend_3422
Lelse_3422:
  %t3424 = load i32, ptr %s0
  %t3425 = load i32, ptr %s7
  %t3426 = call i32 @dit_f5(i32 %t3424, i32 %t3425, i32 0, i32 0)
  br label %Lend_3422
Lend_3422:
  %t3427 = phi i32 [ %t3423, %Lthen_3422 ], [ %t3426, %Lelse_3422 ]
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t3428 = add i32 0, 0
  %t3429 = load i32, ptr %s3
  br label %Lend_3227
Lelse_3227:
  %t3430 = add i32 0, 0
  store i32 %t3430, ptr %s4
  %t3431 = add i32 0, 0
  %t3432 = load i32, ptr %s0
  %t3433 = add i32 %t3432, 1
  %t3434 = call ptr @dit_ptr(i32 %t3433)
  %t3435 = load i32, ptr %t3434, !tbaa !2
  %t3436 = load i32, ptr %s0
  %t3437 = add i32 %t3436, 2
  %t3438 = call ptr @dit_ptr(i32 %t3437)
  %t3439 = load i32, ptr %t3438, !tbaa !2
  %t3440 = icmp slt i32 %t3435, %t3439
  %t3441 = zext i1 %t3440 to i32
  %t3442 = icmp ne i32 %t3441, 0
  br i1 %t3442, label %Lthen_3442, label %Lelse_3442
Lthen_3442:
  %t3443 = load i32, ptr %s0
  %t3444 = call ptr @dit_ptr(i32 %t3443)
  %t3445 = load i32, ptr %t3444, !tbaa !2
  %t3446 = load i32, ptr %s0
  %t3447 = add i32 %t3446, 1
  %t3448 = call ptr @dit_ptr(i32 %t3447)
  %t3449 = load i32, ptr %t3448, !tbaa !2
  %t3450 = add i32 %t3445, 2
  %t3451 = call ptr @dit_ptr(i32 %t3450)
  %t3452 = load i32, ptr %t3451, !tbaa !2
  %t3453 = add i32 %t3452, %t3449
  %t3454 = call ptr @dit_ptr(i32 %t3453)
  %t3455 = load i32, ptr %t3454, !tbaa !2
  %t3456 = add i32 0, 63
  %t3457 = icmp eq i32 %t3455, %t3456
  %t3458 = zext i1 %t3457 to i32
  %t3459 = icmp ne i32 %t3458, 0
  br i1 %t3459, label %Lthen_3459, label %Lelse_3459
Lthen_3459:
  %t3460 = add i32 0, 1
  store i32 %t3460, ptr %s4
  %t3461 = add i32 0, 0
  %t3462 = load i32, ptr %s0
  %t3463 = load i32, ptr %s0
  %t3464 = add i32 %t3463, 1
  %t3465 = call ptr @dit_ptr(i32 %t3464)
  %t3466 = load i32, ptr %t3465, !tbaa !2
  %t3467 = add i32 0, 1
  %t3468 = add i32 %t3466, %t3467
  %t3469 = add i32 %t3462, 1
  %t3470 = call ptr @dit_ptr(i32 %t3469)
  store i32 %t3468, ptr %t3470, !tbaa !2
  %t3471 = add i32 0, 0
  br label %Lend_3459
Lelse_3459:
  %t3472 = add i32 0, 0
  store i32 %t3472, ptr %s4
  %t3473 = add i32 0, 0
  br label %Lend_3459
Lend_3459:
  %t3474 = phi i32 [ %t3471, %Lthen_3459 ], [ %t3473, %Lelse_3459 ]
  br label %Lend_3442
Lelse_3442:
  %t3475 = add i32 0, 0
  store i32 %t3475, ptr %s4
  %t3476 = add i32 0, 0
  br label %Lend_3442
Lend_3442:
  %t3477 = phi i32 [ %t3474, %Lend_3459 ], [ %t3476, %Lelse_3442 ]
  %t3478 = load i32, ptr %s0
  %t3479 = add i32 0, 0
  %t3480 = call i32 @dit_f1(i32 %t3478, i32 %t3479, i32 0, i32 0)
  store i32 %t3480, ptr %s5
  %t3481 = add i32 0, 0
  %t3482 = load i32, ptr %s0
  %t3483 = add i32 0, 0
  %t3484 = call i32 @dit_f1(i32 %t3482, i32 %t3483, i32 0, i32 0)
  store i32 %t3484, ptr %s6
  %t3485 = add i32 0, 0
  %t3486 = load i32, ptr %s0
  %t3487 = add i32 0, 0
  %t3488 = call i32 @dit_f3(i32 %t3486, i32 %t3487, i32 0, i32 0)
  store i32 %t3488, ptr %s3
  %t3489 = add i32 0, 0
  %t3490 = load i32, ptr %s4
  %t3491 = add i32 0, 1
  %t3492 = icmp eq i32 %t3490, %t3491
  %t3493 = zext i1 %t3492 to i32
  %t3494 = icmp ne i32 %t3493, 0
  br i1 %t3494, label %Lthen_3494, label %Lelse_3494
Lthen_3494:
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t3495 = add i32 0, 0
  %t3496 = load i32, ptr %s0
  %t3497 = load i32, ptr %s3
  %t3498 = call i32 @dit_f5(i32 %t3496, i32 %t3497, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t3499 = add i32 0, 0
  %t3500 = load i32, ptr %s2
  %t3501 = add i32 0, 43
  %t3502 = icmp eq i32 %t3500, %t3501
  %t3503 = zext i1 %t3502 to i32
  %t3504 = icmp ne i32 %t3503, 0
  br i1 %t3504, label %Lthen_3504, label %Lelse_3504
Lthen_3504:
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
  %t3505 = add i32 0, 0
  br label %Lend_3504
Lelse_3504:
  %t3506 = load i32, ptr %s2
  %t3507 = add i32 0, 45
  %t3508 = icmp eq i32 %t3506, %t3507
  %t3509 = zext i1 %t3508 to i32
  %t3510 = icmp ne i32 %t3509, 0
  br i1 %t3510, label %Lthen_3510, label %Lelse_3510
Lthen_3510:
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
  %t3511 = add i32 0, 0
  br label %Lend_3510
Lelse_3510:
  %t3512 = load i32, ptr %s2
  %t3513 = add i32 0, 42
  %t3514 = icmp eq i32 %t3512, %t3513
  %t3515 = zext i1 %t3514 to i32
  %t3516 = icmp ne i32 %t3515, 0
  br i1 %t3516, label %Lthen_3516, label %Lelse_3516
Lthen_3516:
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
  %t3517 = add i32 0, 0
  br label %Lend_3516
Lelse_3516:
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
  %t3518 = add i32 0, 0
  br label %Lend_3516
Lend_3516:
  %t3519 = phi i32 [ %t3517, %Lthen_3516 ], [ %t3518, %Lelse_3516 ]
  br label %Lend_3510
Lend_3510:
  %t3520 = phi i32 [ %t3511, %Lthen_3510 ], [ %t3519, %Lend_3516 ]
  br label %Lend_3504
Lend_3504:
  %t3521 = phi i32 [ %t3505, %Lthen_3504 ], [ %t3520, %Lend_3510 ]
  %t3522 = load i32, ptr %s0
  %t3523 = load i32, ptr %s5
  %t3524 = call i32 @dit_f5(i32 %t3522, i32 %t3523, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3525 = add i32 0, 0
  %t3526 = load i32, ptr %s0
  %t3527 = load i32, ptr %s6
  %t3528 = call i32 @dit_f5(i32 %t3526, i32 %t3527, i32 0, i32 0)
  call i32 @putchar(i32 41)
  call i32 @putchar(i32 10)
  %t3529 = add i32 0, 0
  %t3530 = load i32, ptr %s3
  br label %Lend_3494
Lelse_3494:
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t3531 = add i32 0, 0
  %t3532 = load i32, ptr %s0
  %t3533 = load i32, ptr %s3
  %t3534 = call i32 @dit_f5(i32 %t3532, i32 %t3533, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t3535 = add i32 0, 0
  %t3536 = load i32, ptr %s2
  %t3537 = add i32 0, 43
  %t3538 = icmp eq i32 %t3536, %t3537
  %t3539 = zext i1 %t3538 to i32
  %t3540 = icmp ne i32 %t3539, 0
  br i1 %t3540, label %Lthen_3540, label %Lelse_3540
Lthen_3540:
  call i32 @putchar(i32 97)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3541 = add i32 0, 0
  br label %Lend_3540
Lelse_3540:
  %t3542 = load i32, ptr %s2
  %t3543 = add i32 0, 45
  %t3544 = icmp eq i32 %t3542, %t3543
  %t3545 = zext i1 %t3544 to i32
  %t3546 = icmp ne i32 %t3545, 0
  br i1 %t3546, label %Lthen_3546, label %Lelse_3546
Lthen_3546:
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 98)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3547 = add i32 0, 0
  br label %Lend_3546
Lelse_3546:
  %t3548 = load i32, ptr %s2
  %t3549 = add i32 0, 42
  %t3550 = icmp eq i32 %t3548, %t3549
  %t3551 = zext i1 %t3550 to i32
  %t3552 = icmp ne i32 %t3551, 0
  br i1 %t3552, label %Lthen_3552, label %Lelse_3552
Lthen_3552:
  call i32 @putchar(i32 109)
  call i32 @putchar(i32 117)
  call i32 @putchar(i32 108)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3553 = add i32 0, 0
  br label %Lend_3552
Lelse_3552:
  %t3554 = load i32, ptr %s2
  %t3555 = add i32 0, 47
  %t3556 = icmp eq i32 %t3554, %t3555
  %t3557 = zext i1 %t3556 to i32
  %t3558 = icmp ne i32 %t3557, 0
  br i1 %t3558, label %Lthen_3558, label %Lelse_3558
Lthen_3558:
  call i32 @putchar(i32 115)
  call i32 @putchar(i32 100)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 118)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 32)
  %t3559 = add i32 0, 0
  br label %Lend_3558
Lelse_3558:
  %t3560 = load i32, ptr %s2
  %t3561 = add i32 0, 61
  %t3562 = icmp eq i32 %t3560, %t3561
  %t3563 = zext i1 %t3562 to i32
  %t3564 = icmp ne i32 %t3563, 0
  br i1 %t3564, label %Lthen_3564, label %Lelse_3564
Lthen_3564:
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
  %t3565 = add i32 0, 0
  br label %Lend_3564
Lelse_3564:
  %t3566 = load i32, ptr %s2
  %t3567 = add i32 0, 33
  %t3568 = icmp eq i32 %t3566, %t3567
  %t3569 = zext i1 %t3568 to i32
  %t3570 = icmp ne i32 %t3569, 0
  br i1 %t3570, label %Lthen_3570, label %Lelse_3570
Lthen_3570:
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
  %t3571 = add i32 0, 0
  br label %Lend_3570
Lelse_3570:
  %t3572 = load i32, ptr %s2
  %t3573 = add i32 0, 60
  %t3574 = icmp eq i32 %t3572, %t3573
  %t3575 = zext i1 %t3574 to i32
  %t3576 = icmp ne i32 %t3575, 0
  br i1 %t3576, label %Lthen_3576, label %Lelse_3576
Lthen_3576:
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
  %t3577 = add i32 0, 0
  br label %Lend_3576
Lelse_3576:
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
  %t3578 = add i32 0, 0
  br label %Lend_3576
Lend_3576:
  %t3579 = phi i32 [ %t3577, %Lthen_3576 ], [ %t3578, %Lelse_3576 ]
  br label %Lend_3570
Lend_3570:
  %t3580 = phi i32 [ %t3571, %Lthen_3570 ], [ %t3579, %Lend_3576 ]
  br label %Lend_3564
Lend_3564:
  %t3581 = phi i32 [ %t3565, %Lthen_3564 ], [ %t3580, %Lend_3570 ]
  br label %Lend_3558
Lend_3558:
  %t3582 = phi i32 [ %t3559, %Lthen_3558 ], [ %t3581, %Lend_3564 ]
  br label %Lend_3552
Lend_3552:
  %t3583 = phi i32 [ %t3553, %Lthen_3552 ], [ %t3582, %Lend_3558 ]
  br label %Lend_3546
Lend_3546:
  %t3584 = phi i32 [ %t3547, %Lthen_3546 ], [ %t3583, %Lend_3552 ]
  br label %Lend_3540
Lend_3540:
  %t3585 = phi i32 [ %t3541, %Lthen_3540 ], [ %t3584, %Lend_3546 ]
  %t3586 = load i32, ptr %s0
  %t3587 = load i32, ptr %s5
  %t3588 = call i32 @dit_f5(i32 %t3586, i32 %t3587, i32 0, i32 0)
  call i32 @putchar(i32 44)
  call i32 @putchar(i32 32)
  %t3589 = add i32 0, 0
  %t3590 = load i32, ptr %s0
  %t3591 = load i32, ptr %s6
  %t3592 = call i32 @dit_f5(i32 %t3590, i32 %t3591, i32 0, i32 0)
  call i32 @putchar(i32 10)
  %t3593 = add i32 0, 0
  %t3594 = load i32, ptr %s2
  %t3595 = add i32 0, 61
  %t3596 = icmp eq i32 %t3594, %t3595
  %t3597 = zext i1 %t3596 to i32
  %t3598 = icmp ne i32 %t3597, 0
  br i1 %t3598, label %Lthen_3598, label %Lelse_3598
Lthen_3598:
  %t3599 = add i32 0, 1
  %t3600 = add i32 0, 1
  %t3601 = icmp eq i32 %t3599, %t3600
  %t3602 = zext i1 %t3601 to i32
  br label %Lend_3598
Lelse_3598:
  %t3603 = load i32, ptr %s2
  %t3604 = add i32 0, 33
  %t3605 = icmp eq i32 %t3603, %t3604
  %t3606 = zext i1 %t3605 to i32
  %t3607 = icmp ne i32 %t3606, 0
  br i1 %t3607, label %Lthen_3607, label %Lelse_3607
Lthen_3607:
  %t3608 = add i32 0, 1
  %t3609 = add i32 0, 1
  %t3610 = icmp eq i32 %t3608, %t3609
  %t3611 = zext i1 %t3610 to i32
  br label %Lend_3607
Lelse_3607:
  %t3612 = load i32, ptr %s2
  %t3613 = add i32 0, 60
  %t3614 = icmp eq i32 %t3612, %t3613
  %t3615 = zext i1 %t3614 to i32
  %t3616 = icmp ne i32 %t3615, 0
  br i1 %t3616, label %Lthen_3616, label %Lelse_3616
Lthen_3616:
  %t3617 = add i32 0, 1
  %t3618 = add i32 0, 1
  %t3619 = icmp eq i32 %t3617, %t3618
  %t3620 = zext i1 %t3619 to i32
  br label %Lend_3616
Lelse_3616:
  %t3621 = load i32, ptr %s2
  %t3622 = add i32 0, 62
  %t3623 = icmp eq i32 %t3621, %t3622
  %t3624 = zext i1 %t3623 to i32
  br label %Lend_3616
Lend_3616:
  %t3625 = phi i32 [ %t3620, %Lthen_3616 ], [ %t3624, %Lelse_3616 ]
  br label %Lend_3607
Lend_3607:
  %t3626 = phi i32 [ %t3611, %Lthen_3607 ], [ %t3625, %Lend_3616 ]
  br label %Lend_3598
Lend_3598:
  %t3627 = phi i32 [ %t3602, %Lthen_3598 ], [ %t3626, %Lend_3607 ]
  %t3628 = icmp ne i32 %t3627, 0
  br i1 %t3628, label %Lthen_3628, label %Lelse_3628
Lthen_3628:
  %t3629 = load i32, ptr %s0
  %t3630 = add i32 0, 0
  %t3631 = call i32 @dit_f3(i32 %t3629, i32 %t3630, i32 0, i32 0)
  store i32 %t3631, ptr %s7
  %t3632 = add i32 0, 0
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 32)
  %t3633 = add i32 0, 0
  %t3634 = load i32, ptr %s0
  %t3635 = load i32, ptr %s7
  %t3636 = call i32 @dit_f5(i32 %t3634, i32 %t3635, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 61)
  call i32 @putchar(i32 32)
  %t3637 = add i32 0, 0
  call i32 @putchar(i32 122)
  call i32 @putchar(i32 101)
  call i32 @putchar(i32 120)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 49)
  call i32 @putchar(i32 32)
  %t3638 = add i32 0, 0
  %t3639 = load i32, ptr %s0
  %t3640 = load i32, ptr %s3
  %t3641 = call i32 @dit_f5(i32 %t3639, i32 %t3640, i32 0, i32 0)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 116)
  call i32 @putchar(i32 111)
  call i32 @putchar(i32 32)
  call i32 @putchar(i32 105)
  call i32 @putchar(i32 51)
  call i32 @putchar(i32 50)
  call i32 @putchar(i32 10)
  %t3642 = add i32 0, 0
  %t3643 = load i32, ptr %s7
  br label %Lend_3628
Lelse_3628:
  %t3644 = load i32, ptr %s3
  br label %Lend_3628
Lend_3628:
  %t3645 = phi i32 [ %t3643, %Lthen_3628 ], [ %t3644, %Lelse_3628 ]
  br label %Lend_3494
Lend_3494:
  %t3646 = phi i32 [ %t3530, %Lend_3504 ], [ %t3645, %Lend_3628 ]
  br label %Lend_3227
Lend_3227:
  %t3647 = phi i32 [ %t3429, %Lend_3422 ], [ %t3646, %Lend_3494 ]
  br label %Lend_3180
Lend_3180:
  %t3648 = phi i32 [ %t3222, %Lthen_3180 ], [ %t3647, %Lend_3227 ]
  br label %Lend_3133
Lend_3133:
  %t3649 = phi i32 [ %t3175, %Lthen_3133 ], [ %t3648, %Lend_3180 ]
  br label %Lend_3094
Lend_3094:
  %t3650 = phi i32 [ %t3128, %Lthen_3094 ], [ %t3649, %Lend_3133 ]
  br label %Lend_3070
Lend_3070:
  %t3651 = phi i32 [ %t3089, %Lthen_3070 ], [ %t3650, %Lend_3094 ]
  br label %Lend_3049
Lend_3049:
  %t3652 = phi i32 [ %t3065, %Lthen_3049 ], [ %t3651, %Lend_3070 ]
  br label %Lend_3028
Lend_3028:
  %t3653 = phi i32 [ %t3044, %Lthen_3028 ], [ %t3652, %Lend_3049 ]
  br label %Lend_2981
Lend_2981:
  %t3654 = phi i32 [ %t3023, %Lthen_2981 ], [ %t3653, %Lend_3028 ]
  br label %Lend_2948
Lend_2948:
  %t3655 = phi i32 [ %t2976, %Lthen_2948 ], [ %t3654, %Lend_2981 ]
  br label %Lend_2830
Lend_2830:
  %t3656 = phi i32 [ %t2943, %Lthen_2830 ], [ %t3655, %Lend_2948 ]
  br label %Lend_2762
Lend_2762:
  %t3657 = phi i32 [ %t2825, %Lthen_2762 ], [ %t3656, %Lend_2830 ]
  br label %Lend_2673
Lend_2673:
  %t3658 = phi i32 [ %t2757, %Lthen_2673 ], [ %t3657, %Lend_2762 ]
  br label %Lend_2581
Lend_2581:
  %t3659 = phi i32 [ %t2668, %Lthen_2581 ], [ %t3658, %Lend_2673 ]
  br label %Lend_2554
Lend_2554:
  %t3660 = phi i32 [ %t2576, %Lthen_2554 ], [ %t3659, %Lend_2581 ]
  br label %Lend_2507
Lend_2507:
  %t3661 = phi i32 [ %t2549, %Lthen_2507 ], [ %t3660, %Lend_2554 ]
  br label %Lend_2495
Lend_2495:
  %t3662 = phi i32 [ %t2502, %Lthen_2495 ], [ %t3661, %Lend_2507 ]
  br label %Lend_2483
Lend_2483:
  %t3663 = phi i32 [ %t2490, %Lthen_2483 ], [ %t3662, %Lend_2495 ]
  br label %Lend_2451
Lend_2451:
  %t3664 = phi i32 [ %t2478, %Lthen_2451 ], [ %t3663, %Lend_2483 ]
  br label %Lend_2428
Lend_2428:
  %t3665 = phi i32 [ %t2446, %Lthen_2428 ], [ %t3664, %Lend_2451 ]
  br label %Lend_2335
Lend_2335:
  %t3666 = phi i32 [ %t2423, %Lwe_2367 ], [ %t3665, %Lend_2428 ]
  br label %Lend_1981
Lend_1981:
  %t3667 = phi i32 [ %t2330, %Lwe_2245 ], [ %t3666, %Lend_2335 ]
  br label %Lend_1683
Lend_1683:
  %t3668 = phi i32 [ %t1976, %Lwe_1731 ], [ %t3667, %Lend_1981 ]
  br label %Lend_1563
Lend_1563:
  %t3669 = phi i32 [ %t1678, %Lend_1580 ], [ %t3668, %Lend_1683 ]
  br label %Lend_1427
Lend_1427:
  %t3670 = phi i32 [ %t1558, %Lwe_1514 ], [ %t3669, %Lend_1563 ]
  br label %Lend_1322
Lend_1322:
  %t3671 = phi i32 [ %t1422, %Lwe_1382 ], [ %t3670, %Lend_1427 ]
  br label %Lend_1256
Lend_1256:
  %t3672 = phi i32 [ %t1317, %Lend_1277 ], [ %t3671, %Lend_1322 ]
  br label %Lend_1190
Lend_1190:
  %t3673 = phi i32 [ %t1251, %Lend_1211 ], [ %t3672, %Lend_1256 ]
  br label %Lend_1147
Lend_1147:
  %t3674 = phi i32 [ %t1185, %Lend_1168 ], [ %t3673, %Lend_1190 ]
  br label %Lend_1081
Lend_1081:
  %t3675 = phi i32 [ %t1142, %Lend_1102 ], [ %t3674, %Lend_1147 ]
  br label %Lend_1015
Lend_1015:
  %t3676 = phi i32 [ %t1076, %Lend_1036 ], [ %t3675, %Lend_1081 ]
  br label %Lend_965
Lend_965:
  %t3677 = phi i32 [ %t1010, %Lend_986 ], [ %t3676, %Lend_1015 ]
  br label %Lend_915
Lend_915:
  %t3678 = phi i32 [ %t960, %Lend_936 ], [ %t3677, %Lend_965 ]
  br label %Lend_865
Lend_865:
  %t3679 = phi i32 [ %t910, %Lend_886 ], [ %t3678, %Lend_915 ]
  br label %Lend_813
Lend_813:
  %t3680 = phi i32 [ %t860, %Lend_834 ], [ %t3679, %Lend_865 ]
  br label %Lend_770
Lend_770:
  %t3681 = phi i32 [ %t808, %Lend_791 ], [ %t3680, %Lend_813 ]
  br label %Lend_713
Lend_713:
  %t3682 = phi i32 [ %t765, %Lend_734 ], [ %t3681, %Lend_770 ]
  br label %Lend_665
Lend_665:
  %t3683 = phi i32 [ %t708, %Lend_682 ], [ %t3682, %Lend_713 ]
  br label %Lend_617
Lend_617:
  %t3684 = phi i32 [ %t660, %Lend_634 ], [ %t3683, %Lend_665 ]
  br label %Lend_578
Lend_578:
  %t3685 = phi i32 [ %t612, %Lend_595 ], [ %t3684, %Lend_617 ]
  br label %Lend_489
Lend_489:
  %t3686 = phi i32 [ %t573, %Lthen_489 ], [ %t3685, %Lend_578 ]
  br label %Lend_328
Lend_328:
  %t3687 = phi i32 [ %t484, %Lthen_328 ], [ %t3686, %Lend_489 ]
  br label %Lend_276
Lend_276:
  %t3688 = phi i32 [ %t323, %Lend_305 ], [ %t3687, %Lend_328 ]
  br label %Lend_264
Lend_264:
  %t3689 = phi i32 [ %t271, %Lthen_264 ], [ %t3688, %Lend_276 ]
  br label %Lend_231
Lend_231:
  %t3690 = phi i32 [ %t259, %Lend_249 ], [ %t3689, %Lend_264 ]
  br label %Lend_208
Lend_208:
  %t3691 = phi i32 [ %t226, %Lthen_208 ], [ %t3690, %Lend_231 ]
  br label %Lend_190
Lend_190:
  %t3692 = phi i32 [ %t203, %Lthen_190 ], [ %t3691, %Lend_208 ]
  br label %Lend_53
Lend_53:
  %t3693 = phi i32 [ %t175, %Lwe_93 ], [ %t3692, %Lend_190 ]
  ret i32 %t3693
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
