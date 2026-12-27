# Dit v1.0 Freeze Sign-Off Checklist

**Current baseline:** `0.13.0-alpha` (do not bump until every blocking sign-off item below is checked and verified).

This checklist defines the release gate for freezing [SPEC.md](../SPEC.md) as **v1.0.0** and locking backwards compatibility across `1.x`.

## Linked Contracts & Release Scripts

- Language specification: [SPEC.md](../SPEC.md)
- C-ABI contract (`--lib` / `--plugin`): [ABI_STABILITY.md](ABI_STABILITY.md)
- Standard library stability matrix (13 `stable-candidate`, 14 `experimental`): [STDLIB_STABILITY.md](STDLIB_STABILITY.md)
- Reproducible release gate (`stage1.ll == stage2.ll`, parity, cross-OS asm, SHA-256): [tools/dit-release-check.sh](../tools/dit-release-check.sh)
- Tarball packager & checksum verification: [tools/release-tarball.sh](../tools/release-tarball.sh)

## 1. Host Build, Fixed-Point & Packaging Gate (macOS ARM64)

```sh
sh tools/dit-release-check.sh
sh tools/release-tarball.sh
```

- [ ] `stage0.ll == compiler/ditc.ll` and `stage1.ll == stage2.ll` (byte-for-byte fixed point).
- [ ] `tests/run_parity.sh` reports `0 FAIL`.
- [ ] `tools/dit-check-cross.sh` assembles `aarch64-linux-gnu`, `x86_64-linux-gnu`, and both `epoll` runtimes cleanly.
- [ ] `/tmp/dit-0.13.0-alpha-<os>-<arch>.tar.gz` passes `tar -tzf` and has a matching `.sha256`.

## 2. Linux Parity (`aarch64` & `x86_64`)

Run on native Linux hosts or containers (both `aarch64-linux-gnu` and `x86_64-linux-gnu`):

```sh
clang -O3 -Wno-override-module -x ir compiler/ditc.ll -o build/ditc
sh tools/dit-check-cross.sh
clang -c compiler/ditc-linux-epoll-arm64.s -o /tmp/ep_a64.o   # on aarch64
clang -c compiler/ditc-linux-epoll-x86_64.s -o /tmp/ep_x64.o  # on x86_64
clang -O2 -Wno-override-module -x ir compiler/ditc.ll -o /tmp/ditc_check
sed '/^[[:space:]]*#/d' examples/embedded_blink.dt | /tmp/ditc_check > /tmp/blink.ll
clang -O2 -Wno-override-module -x ir /tmp/blink.ll -o /tmp/blink && /tmp/blink
```

- [ ] `linux/aarch64`: `ditc` builds, `ditc-linux-epoll-arm64.s` links and passes runtime smoke test.
- [ ] `linux/x86_64`: `ditc` builds, `ditc-linux-epoll-x86_64.s` links and passes runtime smoke test.
- [ ] `pthread` / multi-thread runtime checks recorded with host kernel version and `clang --version`.

## 3. Windows Parity (`dit.ps1`)

Run in PowerShell on a physical Windows x86_64 host with `clang` installed:

```powershell
.\dit.ps1 help
.\dit.ps1 run examples\hello.dt
.\dit.ps1 build --lib examples\api.dt build\api.dll
.\dit.ps1 embedded host examples\embedded_blink.dt build\blink.o --sram 16
```

- [ ] `ditc.exe` bootstraps cleanly from `compiler\ditc.ll`.
- [ ] `.\dit.ps1 run examples\hello.dt` runs and exits `0`.
- [ ] `--lib` produces a loadable `.dll` / `.obj` without `@main` symbol collision.
- [ ] `embedded` emits a freestanding object with no OS/libc imports.

## 4. Physical MCU Hardware (`RP2040`, `STM32F4`, `ESP32-C3`)

Build freestanding `no_std` objects with [tools/dit-embedded.sh](../tools/dit-embedded.sh) and link with each board's linker script (`compiler/targets/<target>.ld`):

```sh
# RP2040 (ARM Cortex-M0+)
sh tools/dit-embedded.sh thumbv6m examples/embedded_blink.dt build/blink_rp2040.o --sram 16

# STM32F4 (ARM Cortex-M4F)
sh tools/dit-embedded.sh thumbv7em examples/embedded_blink.dt build/blink_stm32f4.o --sram 32

# ESP32-C3 (RISC-V RV32IMC)
sh tools/dit-embedded.sh rv32imc examples/embedded_blink.dt build/blink_esp32c3.o --sram 16
```

- [ ] **RP2040 (`thumbv6m`)**: linked, flashed, and `dit_f0` blink timing verified on hardware.
- [ ] **STM32F4 (`thumbv7em`)**: linked, flashed, and `dit_f0` blink timing verified on hardware.
- [ ] **ESP32-C3 (`rv32imc`)**: linked, flashed, and `dit_f0` blink timing verified on hardware.

## 5. Live PostgreSQL (`apps/pg-api`)

Requires a running PostgreSQL instance and `libpq` development headers (`brew install libpq` or `apt install libpq-dev`).

```sh
./dit check apps/pg-api/logic.dt
./dit ffi apps/pg-api/logic.dt apps/pg-api/server.c build/pg-api -lpq
DATABASE_URL="postgres://user:pass@127.0.0.1/mydb" ./build/pg-api 8080
```

- [ ] `apps/pg-api` compiles and links cleanly against system `libpq`.
- [ ] Live query and `/health` check pass against PostgreSQL, with clean shutdown.

## 6. Live BYOK LLM (`./dit agent`)

Credentials are read strictly from `DIT_LLM_KEY` or `OPENAI_API_KEY` and are never logged or written to disk (see [tools/dit-agent.py](../tools/dit-agent.py)).

```sh
# Dry-run fix loop against a live OpenAI-compatible endpoint
DIT_LLM_URL="https://api.openai.com/v1/chat/completions" \
DIT_LLM_MODEL="gpt-4o-mini" \
DIT_LLM_KEY="$DIT_LLM_KEY" \
./dit agent fix examples/hello.dt --dry-run --show-tokens --render

# Harden loop with property-based fuzzing
DIT_LLM_KEY="$DIT_LLM_KEY" \
./dit agent harden examples/math.dt --fuzz 0 --max-iters 3 --dry-run
```

- [ ] `fix` mode returns a verified `.dt` candidate that passes `dit-fixhint.py`, effect diff, and sandbox check.
- [ ] `harden` mode completes `dit-fuzz.py` with `0` traps.
- [ ] Zero secret leakage in stdout/stderr or generated files.

## 7. Spec & Governance Sign-Off

- [ ] All `stable-candidate` modules in [STDLIB_STABILITY.md](STDLIB_STABILITY.md) reviewed for frozen `f<id>`, arities, and slot layouts.
- [ ] Remaining `experimental` modules explicitly excluded from `1.0` SemVer stability guarantees.
- [ ] [ABI_STABILITY.md](ABI_STABILITY.md) verified against native ARM64 (`src/dit.s`) and LLVM IR (`dit llvm --lib`).
- [ ] [SPEC.md](../SPEC.md) header updated from `0.13.0-alpha` to `1.0.0` only in the final release commit.
- [ ] Tag and SHA-256 manifest published for reproducible builds.
