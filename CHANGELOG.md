# Changelog

All notable milestones of **Dit** are recorded here. Version remains pinned at **`0.13.0-alpha`** until explicit v1.0 freeze.

## `0.13.0-alpha` (current)

### Compiler & Runtime
- Pure macOS ARM64 bootstrap (`src/dit.s`, zero C) with 256-function table (`f0..f255`) and dynamic `mmap` heap (512 MB virtual reservation + `mprotect` commit).
- Fixed-point self-hosted compiler (`compiler/ditc.dt` → portable `compiler/ditc.ll`, `stage1.ll == stage2.ll`).
- `dit llvm` parity expanded with `J` (`f64`), `U` (`u8`), `p` (`println`), `T` (`time`), and `I` (`stdin -> stdout`).
- Hardware IEEE-754 `f64` (`J`), byte-packed `u8` (`U`), Darwin `kqueue` async event loop (`o`), Linux AArch64/x86_64 zero-C `epoll` runtimes, and OS pthreads + ARM64 `ldaxr`/`stlxr` atomic mutex (`m`, `@m`).
- `--lib` (C-ABI object without `_main`/`@main`) and `--plugin` (loadable `.dylib` micro-plugin) flags.

### Standard Library & Apps
- `std/`: `string_u8.dt`, `str_utils.dt`, `utf8.dt`, `hashmap.dt` (auto-resize), `matrix.dt`, `freelist.dt`, `rc.dt`, `borrow.dt`, `typed_struct.dt`, `result_ext.dt`, `zeroize.dt`, `i64.dt`, `fixed.dt`, `float_soft.dt`, `http.dt`, `json.dt`, `task.dt`.
- `apps/todo-api/` (cross-platform HTTP/1.1 + SQLite, 35 KB binary, 1,936 KB RSS).
- `apps/pg-api/` (opt-in PostgreSQL `libpq` HTTP/1.1 API sample).
- `apps/http-client/` (HTTP/HTTPS TLS via `libcurl`, 34 KB binary).
- `apps/py-accel/` (16.5 KB `.dylib` micro-plugin, 9.3×–10.9× faster than pure Python).
- `apps/pi-sensor/` (Raspberry Pi / IoT ADC+PWM HAL sample).

### AI-Agent & Ecosystem Tooling
- Unified `./dit` CLI wrapper (`run` with auto `dit-mono` monomorphization, `build`, `check`, `check-fix`, `sandbox`, `replay`, `context`, `tokens`, `diff`, `bundle`, `step`, `fuzz`, `bench-diff`, `mcp`, `trace`, `cross`, `check-cross`, `ffi`, `mono`, `sugar`, `init/list/add/fetch/lock/verify`, `lsp`), plus `dit.ps1 embedded` on Windows.
- 6-task `benchmarks/ai-eval` expanded (**83** Dit tokens vs **112** Python / **189** Rust / **220** Go; **16.5 KB** binary).
- 1,000-iter `fuzz-all` verification pass (**0 traps**).
- Reproducible release gate (`tools/dit-release-check.sh`), cross-OS installer (`tools/install.sh`), ABI stability contract (`docs/ABI_STABILITY.md`), and production roadmap (`docs/PRODUCTION_ROADMAP.md`).
- Docs & live bidirectional playground published at `https://ditlang.github.io/`.
