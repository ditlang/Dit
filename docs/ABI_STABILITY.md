# Dit C-ABI Stability Contract (`--lib` & `--plugin`)

**Baseline:** `0.13.0-alpha` (frozen target for `v1.0.0`).

## 1. Exported Symbol Naming

- Functions declared in `.dt` as `f<id>` export:
  - **Mach-O (macOS):** `_dit_f<id>` (C name: `dit_f<id>`)
  - **ELF (Linux) / LLVM IR:** `dit_f<id>`
- When compiled with **`--lib`** or **`--plugin`**, Dit suppresses `_main` / `@main` emission so host applications never suffer symbol collisions.

## 2. Calling Convention

- **Native ARM64 (`src/dit.s`):** AAPCS64 register arguments `w0..w3` (up to 4 `i32` parameters), return value in `w0`.
- **LLVM IR (`dit llvm --lib` / `compiler/ditc.ll`):** Uniform 4-parameter `(i32 %p0, i32 %p1, i32 %p2, i32 %p3)` signature.
- **No `x18` clobber:** Safe on macOS Darwin (reserved platform register).
- **Callee-saved preservation:** `x19..x28` preserved across calls.

## 3. Memory Ownership Across FFI Boundaries

- Dit's dynamic arena (`dit_mem`) may move or commit pages on growth; **never retain interior pointers** into `dit_mem` inside external C/Rust/Go libraries past a synchronous call.
- External libraries (e.g., `sqlite3*`, `CURL*`, `SSL*`) must own their allocations on their own heap behind opaque handles.
- For sensitive buffers (tokens, keys, passwords), call `std/zeroize.dt` before exiting scope `k`.

## 4. Compatibility Policy

- Additive CLI flags and new `std/` modules are backwards-compatible.
- Breaking changes to `dit_f<id>` calling convention require a major version bump (`v2.0`).
