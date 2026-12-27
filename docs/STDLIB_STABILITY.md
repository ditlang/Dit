# Dit Standard Library Stability Matrix

**Baseline:** `0.13.0-alpha` (transition guide to `v1.0.0`).

Companion to [ABI_STABILITY.md](ABI_STABILITY.md).

## API Freeze & Versioning Rules (SemVer 2.0)

- **`stable-candidate`:** Function IDs (`f<id>`), parameter/return arities, header slot layouts, and observable error/sentinel semantics are frozen for `v1.0.0`.
  - **Patch (`1.0.x`):** Bug fixes and performance improvements with identical behavior and layout.
  - **Minor (`1.x.0`):** Backwards-compatible additions only (new modules or new `f<id>` entries). Existing symbols may be marked deprecated, never removed.
  - **Major (`2.0.0`):** Only version allowed to introduce breaking changes to `stable-candidate` signatures, slot layouts, or behavior.
- **`experimental`:** Subject to signature, layout, or module reorganization before `v1.0.0` stabilization. No SemVer stability guarantee applies until promoted to `stable-candidate`.
- **Promotion criterion:** A module moves from `experimental` to `stable-candidate` once its header layout, `f<id>` surface, and parity tests are frozen without pending breaking revisions.

## `std/*.dt` Modules (20)

| Module | Stability | Role |
|---|---|---|
| `std/borrow.dt` | `experimental` | Runtime borrow-checker (`RefCell<T>`) with shared/exclusive state |
| `std/chan.dt` | `experimental` | Bounded FIFO ring-buffer channel primitive |
| `std/fixed.dt` | `stable-candidate` | Fixed-point arithmetic (1000x scale) |
| `std/float_soft.dt` | `stable-candidate` | Software fixed/scaled arithmetic helpers (10000x scale) |
| `std/freelist.dt` | `experimental` | O(1) free-list object pool allocator on dynamic heap |
| `std/hashmap.dt` | `stable-candidate` | Open-addressing hash map |
| `std/http.dt` | `stable-candidate` | HTTP/1.x request method, path, query, and header-end parsing |
| `std/i64.dt` | `stable-candidate` | Two-limb 64-bit integer helpers |
| `std/json.dt` | `stable-candidate` | Streaming JSON scanning/token helpers |
| `std/matrix.dt` | `experimental` | Dynamic 2D matrix container (`[rows, cols, data_ptr]`) |
| `std/rc.dt` | `experimental` | Reference-counted handle wrapper (`Rc<T>`) |
| `std/result.dt` | `stable-candidate` | Core `Result` constructor/inspector (`E <tag> <val>`) |
| `std/result_ext.dt` | `stable-candidate` | Ergonomic `Result<i32, i32>` combinators |
| `std/str_utils.dt` | `stable-candidate` | Byte-search/count utilities for `string_u8` |
| `std/string.dt` | `stable-candidate` | Slot-based mutable string buffer |
| `std/string_u8.dt` | `stable-candidate` | Byte-packed UTF-8 `u8` string buffer (`[cap, len, base_slot]`) |
| `std/task.dt` | `experimental` | Cooperative task queue helper |
| `std/typed_struct.dt` | `experimental` | Schema-tagged runtime struct container |
| `std/utf8.dt` | `stable-candidate` | UTF-8 validation, length, decode, and encode helpers |
| `std/zeroize.dt` | `stable-candidate` | Explicit memory wipe helpers (`zero_slots`, `zero_bytes`) |

## `std/hal/*.dt` Modules (7)

All `std/hal/` modules are thin stateless/state-tracking helpers paired with target MMIO (`dit_mmio_read32`/`write32`) or vendor C SDKs.

| Module | Stability | Role |
|---|---|---|
| `std/hal/adc.dt` | `experimental` | 12-bit ADC clamping and millivolt/percent scaling |
| `std/hal/gpio.dt` | `experimental` | GPIO pin state record (`dir`, `level`, `irq_edge`) |
| `std/hal/i2c.dt` | `experimental` | 7-bit I2C address framing, ACK check, length clamp |
| `std/hal/pwm.dt` | `experimental` | PWM duty permille clamp, compare value, period ticks |
| `std/hal/radio.dt` | `experimental` | BLE/Wi-Fi state-machine transitions and backoff |
| `std/hal/spi.dt` | `experimental` | SPI mode validation, active-low CS level, byte clamp |
| `std/hal/uart.dt` | `experimental` | UART baud divisor, byte clamp, frame validation |

**Summary:** 13 `stable-candidate` modules, 14 `experimental` modules (7 in `std/`, 7 in `std/hal/`).
