# RFC: Local Slot Spilling (`8..31`), Native Scalar Types, and LLVM `!dbg` Metadata

**Status:** Draft (baseline `0.13.0-alpha`, target `v0.14.0-beta.1`)  
**Related files:** `src/dit.s`, `compiler/ditc.dt`, `SPEC.md`, `docs/ABI_STABILITY.md`

## 1. Problem

Currently, Dit functions support:

- **8 register-allocated local slots** (`0..7` mapped to `w19..w26`), with no stack spill path.
- **4 `i32` parameters** (`cur_ptypes` is `.space 16` at `src/dit.s:11089`).
- **Indirect scalar ops** (`J`/`U`/`K`) for `f64`, `u8`, and `i64` instead of native parameter/return types.
- **No `!dbg` metadata** in emitted LLVM IR, limiting source-level debugging (`lldb`/`gdb`).

## 2. Unambiguous Encoding for Local Slots `8..31`

### Constraint: Whitespace-Free Prefix Parsing

Dit expressions may omit whitespace between adjacent tokens. A naive two-digit decimal slot encoding (e.g. `01`, `12`) is **ambiguous** under prefix parsing:

- `+01` already parses as `+` applied to slot `0` and slot `1`.
- `L01` already parses as `L` (assign) targeting slot `0` with value from slot `1`.

Therefore, slot IDs `8..31` **cannot** reuse bare decimal digits without a delimiter or distinct sigil.

### Options

| Option | Example (slot 8, slot 31) | Pros | Cons |
|---|---|---|---|
| **A. Prefix sigil `$` + 2-digit or delimited index** | `$8`, `$31` or `$08`, `$31` | Unambiguous in whitespace-free streams (`+$08$09`, `L$08#1`); preserves `0`..`7` unchanged; trivial lexer branch | Adds 1–2 bytes per spilled reference; requires rejecting/reserving `$` in identifiers |
| **B. Extended single-char base32/lowercase table** | `g`..`z` (only 20 chars) | 1 byte per slot | Collides with existing single-char opcodes (`l`, `p`, `q`, `w`, `a`, `d`, `e`, `g`) |
| **C. Fixed-width `s<digit>` prefix** | `s08`, `s31` | Self-documenting | Collides with type token `s` (`String`/slice) if parsed in ambiguous positions |

**Recommendation:** **Option A** with fixed 2-digit decimal (`$08`..`$31`) or single-sigil hex (`$8`..`$v` rejected in favor of decimal readability). Fixed 2-digit `$08`..`$31` is unambiguously delimited even when concatenated with adjacent numeric/slot tokens (`+$080`, `L$12$08`, `+$08$09`), keeps slots `0..7` at 1 byte, and requires zero changes to existing `.dt` programs.

## 3. ARM64 Stack Frame Layout (`#80` -> `#176`)

In `src/dit.s`, function prologues/epilogues currently allocate an **80-byte** frame (`16`-byte aligned):

- `cg_fn_pro` (`src/dit.s:10794`): `stp x29, x30, [sp, #-80]!` and saves `x19..x26` at `[sp, #16..#64]`.
- `cg_fn_epi` (`src/dit.s:10798`): restores `x19..x26` and `ldp x29, x30, [sp], #80`.
- **`cg_gauss_3` (`src/dit.s:10862`)**: hardcoded closed-form Gauss loop epilogue that also executes `ldp x29, x30, [sp], #80` — **must** be updated in lockstep with `cg_fn_pro`/`cg_fn_epi` (or unified to branch to `cg_fn_epi`) to avoid frame corruption on return.

### Proposed 176-Byte Frame (`80 + 24 * 4 = 176`, `176 % 16 == 0`)

| Offset from `x29` | Size | Contents |
|---|---|---|
| `[x29, #0]` | 16 B | Saved `x29`, `x30` |
| `[x29, #16]`..`[x29, #79]` | 64 B | Saved callee-saved `x19..x26` (slots `0..7`) |
| `[x29, #80]`..`[x29, #175]` | 96 B | Spilled local slots `8..31` (24 × 4 B `i32` slots) |

**Addressing rule:** Spilled slot `k` (`8 <= k <= 31`) is addressed strictly via the frame pointer **`x29`**:

```asm
; load slot k (8..31)
ldr w0, [x29, #(80 + (k - 8) * 4)]
; store slot k (8..31)
str w0, [x29, #(80 + (k - 8) * 4)]
```

Using `x29`-relative offsets ensures temporary expression pushes (`str w0, [sp, #-16]!`) never shift or corrupt spilled slot addressing.

## 4. Native Type Promotion into `cur_ptypes`

Current state: `cur_ptypes: .space 16` (`src/dit.s:11089`).

Plan for promoting native types without regressing the `i32` fast path:

1. **Type tags:** Promote `f` (`f32`), `F` (`f64`), `I` (`i64`), and `s` (byte slice `ptr + len`) into `cur_ptypes` and function return-type tracking.
2. **Register mapping (AAPCS64):**
   - `i32` / `b` / `u32`: keep fast path in `w19..w26` (spilled `8..31` as 4-byte `w` slots).
   - `i64` / `u64`: `x19..x26` (8-byte spill stride when spilled; align 8-byte slots or allocate pairs).
   - `f32` / `f64`: callee-saved SIMD/FP registers `s8..s15` / `d8..d15`, matching `docs/ABI_STABILITY.md` preservation guarantees (never clobber `x18`).
   - `s` (byte slice): `(ptr, len)` pair with ABI note documenting arena growth invalidation (`dit_mem`).
3. **Compatibility:** Preserve `--lib` / `--plugin` `dit_f<id>` symbol naming; keep existing `i32`-only signatures identical.
4. **Verification:** Expand `tests/abi/` for mixed `int`/`float`/`i64` AAPCS64 calls and keep `tests/run_parity.sh` at `0 FAIL`.

## 5. LLVM IR `!dbg` Metadata Plan

When `--debug` is passed to `dit llvm` (or `dit compile --debug`), emit minimal DWARF v4/v5 debug metadata keyed to `.dt` source lines:

1. Module-level metadata nodes:
   - `!llvm.dbg.cu = !{!0}` (`!DICompileUnit` referencing the `.dt` file and directory).
   - `!llvm.module.flags` with `"Dwarf Version"` (`i32 4`) and `"Debug Info Version"` (`i32 3`).
2. Per-function `!DISubprogram` attached to each `define ... @dit_f<id>(...) !dbg !<sp>`.
3. Per-instruction `!DILocation(line: <dt_line>, column: <dt_col>, scope: !<sp>)` mapping back to the canonical `.dt` line (and optional `.dt.map` symbol name when present).
4. Zero overhead when `--debug` is omitted: emitted IR must remain byte-for-byte identical so fixed-point `stage1.ll == stage2.ll` is unaffected.

## 6. Acceptance Criteria

- [ ] Lexer/parser accepts `$08`..`$31` without ambiguity in whitespace-free tests (`+$08$09`, `L$08#42`, `L01` unchanged).
- [ ] `cg_fn_pro`, `cg_fn_epi`, and `cg_gauss_3` all use the `#176` frame (or share one epilogue).
- [ ] Spill tests with recursive calls and nested binary ops (stack pushes via `[sp, #-16]!`) pass with intact `x29`-relative slots.
- [ ] `cur_ptypes` handles `f`/`F`/`I`/`s` alongside `i`/`b`/`u`/`U` with `tests/run_parity.sh` at `0 FAIL`.
- [ ] `dit llvm --debug` produces valid `!dbg` metadata accepted by `clang` and visible as `.dt` function/line frames in `lldb`.
- [ ] Default (non-`--debug`) fixed-point `stage1.ll == stage2.ll` remains byte-for-byte identical.
