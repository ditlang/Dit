# Dit Threat Model

> [!WARNING]
> Dit is **alpha software (`v0.13.0-alpha`)** and has **not** been security audited. Do not deploy it to untrusted or security-critical production environments without independent review and sandboxing.

This document summarizes **what Dit guarantees**, **what it does not guarantee**, and **what sits inside the trusted computing base (TCB)** — inspired by explicit threat-model reporting in verified languages such as [Rattle](https://github.com/anthropics/rattle).

---

## 1. What Dit Guarantees

Assuming the trusted base below is sound:

- **Memory bounds safety (arena heap):** Every array (`[` / `]`), struct field (`:` / `.`), and dynamic `Vec` (`G` / `g`) access checks bounds against `@dit_cap`. Out-of-bounds access terminates deterministically (`exit(2)` on hosted targets, infinite spin trap `@dit_trap` on `no_std` MCUs) rather than silently corrupting adjacent memory.
- **Explicit checked arithmetic:** `+?`, `-?`, `*?`, `/?` trap or return checked results instead of undefined signed overflow.
- **Compile-time move checking (`M`):** Use-after-move violations on local slots are rejected before code generation.
- **Capability-based effects (`@i @f @t @n @m`):** Pure functions (no `@...`) cannot invoke stdio, filesystem, clock, network, or reserved mutable-state opcodes. `./dit sandbox <file.dt> --allow=... --deny=...` enforces effect limits transitively across `u <path>` imports.
- **Fixed SRAM footprint on `no_std` MCUs:** `compiler/dit_nostd.ll` uses zero `malloc`/`realloc`/`calloc` and zero OS syscalls. All heap allocations draw from a static `[4096 x i32]` arena (16 KB default, configurable via `DIT_SRAM_SLOTS`).
- **No garbage collector:** Deterministic O(1) bulk deallocation via RAII arena scopes (`k`), eliminating GC pauses and heap fragmentation.

---

## 2. What Dit Does *Not* Guarantee

- **Resource exhaustion:** Programs can still abort on heap exhaustion (`exit(2)` / `@dit_trap`), OS stack overflow, or exceeding the `no_std` static SRAM arena. Always pair 24/7 MCU firmware with a hardware **watchdog timer (WDT)** and wrap loop bodies in arena scope `k`.
- **Termination by default:** Unless a function is annotated `# @total` and verified with `./dit axioms --strict`, functions with `W` loops or recursion may run indefinitely or block on I/O.
- **Timing / side-channel resistance:** Dit does not prove constant-time execution for cryptographic code or prevent microarchitectural side channels.
- **Memory safety inside C/FFI hosts:** Calls into C host drivers (e.g., `apps/todo-api/server.c`, `libsqlite3`, `libcurl`, `libpq`) are **outside** Dit's bounds and effect checks. One bug in C voids safety guarantees for the whole executable.
- **Hostile inputs / build environment:** Dit does not defend against malicious compiler binaries, forged `.dt.map` files, or compromised OS/toolchains.

---

## 3. Trusted Computing Base (TCB)

To trust a compiled Dit executable, you currently trust:

1. **Compiler & bootstrap:** `src/dit.s` (stage-0 ARM64 compiler) or `compiler/ditc.dt` / `compiler/ditc.ll` (self-hosted fixed-point LLVM IR compiler, verified `s2 == s3`).
2. **Backend toolchain:** `clang` / LLVM (for `dit llvm` / `ditc.ll`), system assembler (`as`), linker (`ld`), and `libc` (on hosted targets).
3. **Runtime shims:** `compiler/dit_nostd.ll` (`no_std`), `compiler/ditc-linux-epoll-*.s` (Linux epoll), and POSIX/macOS syscall glue.
4. **External FFI / C libraries:** Any linked C driver or native shared library (`.c`, `.so`, `.dylib`).

---

## 4. Auditing Trusted Boundaries (Axioms & Contracts)

Use the built-in CLI tools to inspect a program's trusted surface without reading every function body:

```sh
# List effects, @total violations, @req/@ens contracts, and linked C/FFI axioms
./dit axioms apps/todo-api/logic.dt

# Enforce @total purity and @req/@ens checks against inline t<id> tests (exit 4 on failure)
./dit axioms --strict examples/contracts.dt

# Compact spec-only contract summary for human or AI review
./dit contracts examples/contracts.dt

# Enforce capability sandbox across imports (exit 3 on violation)
./dit sandbox apps/todo-api/logic.dt --allow=
```

In JSON mode (`--json`), these commands emit structured reports suitable for CI gates and AI coding agents.
