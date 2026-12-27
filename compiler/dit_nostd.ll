; compiler/dit_nostd.ll — Freestanding no_std runtime for Dit (0.13.0-alpha)
; Zero OS, zero malloc/realloc/mmap/calloc, zero syscalls, zero libc.
; Fixed-buffer static SRAM arena (default: 4096 x i32 = 16 KB; configurable via DIT_SRAM_SLOTS).
; Volatile MMIO intrinsics guarantee hardware register reads/writes are never optimized away.

@dit_mem = internal global [4096 x i32] zeroinitializer
@dit_hp = internal global i32 0
@dit_cap = internal constant i32 4096
@dit_irq_count = internal global i32 0

define internal void @dit_trap() noreturn noinline {
entry:
  br label %spin
spin:
  br label %spin
}

define internal void @dit_ensure(i32 %need) alwaysinline {
entry:
  %neg = icmp slt i32 %need, 0
  %cap = load i32, ptr @dit_cap
  %over = icmp sgt i32 %need, %cap
  %bad = or i1 %neg, %over
  br i1 %bad, label %trap, label %ok
trap:
  call void @dit_trap()
  unreachable
ok:
  ret void
}

define internal ptr @dit_ptr(i32 %idx) alwaysinline {
entry:
  %cap = load i32, ptr @dit_cap
  %oob = icmp uge i32 %idx, %cap
  br i1 %oob, label %trap, label %ok
trap:
  call void @dit_trap()
  unreachable
ok:
  %p = getelementptr [4096 x i32], ptr @dit_mem, i32 0, i32 %idx
  ret ptr %p
}

define internal i32 @dit_alloc(i32 %n) {
entry:
  %neg = icmp slt i32 %n, 0
  br i1 %neg, label %trap, label %ok
trap:
  call void @dit_trap()
  unreachable
ok:
  %hp = load i32, ptr @dit_hp
  %cap = load i32, ptr @dit_cap
  %rem = sub i32 %cap, %hp
  %over = icmp sgt i32 %n, %rem
  br i1 %over, label %trap, label %bump
bump:
  %nhp = add i32 %hp, %n
  store i32 %nhp, ptr @dit_hp
  ret i32 %hp
}

define internal i32 @dit_muldiv64(i32 %a, i32 %b, i32 %c) {
entry:
  %z = icmp eq i32 %c, 0
  br i1 %z, label %trap, label %ok
trap:
  call void @dit_trap()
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

; Volatile MMIO access — never eliminated or reordered by LLVM optimizer.
define i32 @dit_mmio_read32(i32 %addr) {
entry:
  %p = inttoptr i32 %addr to ptr
  %v = load volatile i32, ptr %p, align 4
  ret i32 %v
}

define void @dit_mmio_write32(i32 %addr, i32 %val) {
entry:
  %p = inttoptr i32 %addr to ptr
  store volatile i32 %val, ptr %p, align 4
  ret void
}

; Minimal interrupt handler entry point (override or call from MCU vector table).
define void @dit_irq_handler() {
entry:
  %c = load volatile i32, ptr @dit_irq_count
  %c1 = add i32 %c, 1
  store volatile i32 %c1, ptr @dit_irq_count
  ret void
}

define i32 @dit_irq_pending() {
entry:
  %c = load volatile i32, ptr @dit_irq_count
  ret i32 %c
}
