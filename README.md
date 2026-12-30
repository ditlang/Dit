<div align="center">

<img src="docs/assets/dit.jpg" alt="Dit... Tolongin Dit..." width="280">

# Dit

**Minimal binaries. Fast execution. Built for humans and AI agents.**

Dit is a self-hosted, LLVM-powered systems programming language designed for low-memory servers, edge/IoT devices, and AI-assisted development — targeting **x86_64, ARM64, RISC-V, ARM Thumb, and WebAssembly** from one compact toolchain.

[Docs & Playground](https://ditlang.github.io/) · [Quickstart](#quickstart) · [CLI](#cli) · [AI Tools](#ai-agent-tools) · [Benchmarks](#benchmarks) · [Docs Index](#documentation)

</div>

---

## Why Dit?

Dit is built for developers who want **small binaries, low memory use, and clear safety guarantees** — easy for both humans and AI coding agents to read and verify.

- **Tiny binaries & RAM:** Standalone binaries compile to **14–35 KB** with **~0.4–2 MB** RSS and throughput competitive with Rust and Blood.
- **Self-hosted & multi-platform:** Originally bootstrapped in ARM64 assembly, `ditc` now compiles itself cleanly (`stage1.ll == stage2.ll`) with support for up to **8,192 functions**, a **1 MiB source buffer**, and native bitwise/unsigned ops (`%`, `&`, `|`, `X`, `j`, `y`, `z`, `h`, `A`, `a`, `u`). Via LLVM IR (`clang -O3`), it runs on **Linux, macOS, Windows, Android, FreeBSD, and WebAssembly**.
- **Zero-C bootstrap & runtimes:** Pure macOS ARM64 compiler (`build/dit`, **93 KB**) and `kqueue` watcher (**17 KB**), plus Linux ARM64/x86_64 `epoll` assembly runtimes.
- **Explicit safety & contracts:** Checked arithmetic (`+? -? *? /?`), move checking (`M`), RAII arena scopes (`k`), enforced effects (`@i`, `@f`, `@t`, `@n`, `@m`), `@total`/`@req`/`@ens` contracts, and FFI axiom auditing ([`docs/THREAT_MODEL.md`](docs/THREAT_MODEL.md)).

Dit uses three lossless views of the same source:

```text
.dtu (ultra-compact) <── compact / expand ──> .dt (canonical source)
                                                ├── check / sandbox / axioms / test
                                                ├── compile [--lib|--plugin] | llvm [--lib]
                                                └── render / pack --map <──> Rust-like view
```

## Quickstart

### macOS Apple Silicon (no `clang` required)

```sh
./dit run examples/hello.dt              # check -> compile -> link -> run
./dit build examples/hello.dt            # standalone native binary (16.5 KB)
./dit build --lib examples/math.dt       # C-ABI object (.o)
./dit build --plugin examples/math.dt    # loadable micro-plugin (.dylib)
./dit test                               # run all 157 end-to-end tests
```

### Linux / Windows / macOS (portable LLVM IR)

```sh
clang -O3 -x ir compiler/ditc.ll -o ditc
printf '%s\n' 'f0 ii>i +01' | ./ditc > add.ll
clang -O3 -x ir -c add.ll -o add.o
```

### Linux ARM64 & x86_64 (zero `clang`, zero `libc`)

```sh
./ditc-linux < examples/loop.dt > loop.s     # compiler/ditc-linux-arm64.dt
./ditc-x86_64 < examples/loop.dt > loop.s    # compiler/ditc-linux-x86_64.dt
as -o loop.o loop.s && ld -o loop loop.o && ./loop
```

### Examples

```text
# Hello World (examples/hello.dt)
f0 >v@i P"Hello, Dit!\n"

# While loop summing 1..5 -> 15 (examples/loop.dt)
f0 >v@i S L0#1 S L1#0 S W<0#6 S L1+10 L0+0#1 p 1

# File read, stdin stream, timestamp, bounds-checked array
f0 >v@f R"examples/hello.dt"
f0 >v@i I
f0 >v@it p T
f0 >v@i S L0 H#4 S [ 0 #42 S [ + 0 #1 #58 p + ]0 ]+ 0 #1
```

## CLI

| Command | Purpose |
|---|---|
| `./dit new api\|cli\|plugin\|iot [dir]` | Scaffold a project (`dit.ps1` on Windows) |
| `./dit run <file.dt>` / `build [--lib\|--plugin]` | Run or build binary, `.o`, or `.dylib`/`.so` |
| `./dit check [--json]` / `test` / `trace` | Validate types/effects/moves, run tests, decode traps |
| `./dit fmt [--native]` / `doc [--native]` | Formatter and Markdown doc generator (pure-Dit mode supported) |
| `./dit embedded <target> <file.dt> <out.o>` | Freestanding `no_std` MCU object (`thumbv6m`/`thumbv7em`/`rv32imc`) |
| `./dit cross <target> <file.dt> <out>` / `check-cross` | Cross-compile via LLVM IR (13 presets) & verify asm |
| `./dit ffi <mod.dt> <drv.c> <out> ...` | Link Dit `--lib` with C drivers or native libs |
| `./dit sugar` / `mono` / `render` / `pack` / `compact` / `expand` | Desugar `.dts`, monomorphize generics, convert views |
| `./dit init\|list\|add\|fetch\|lock\|verify` | Local manifest & SHA-256 `dit.lock` |
| `./dit watch` / `doctor` / `lsp` / `map` / `show` / `guide` | Watcher, toolchain check, stdio LSP, helpers |

## AI-Agent Tools

| Command | Purpose |
|---|---|
| `./dit check-fix <file.dt>` | JSON diagnostics with `suggested_fix` hints |
| `./dit sandbox <file.dt> [--allow=..] [--deny=..] [--axioms]` | Capability effect sandbox across imports (`exit 3` on deny) |
| `./dit axioms <file.dt> [--strict] [--json]` | Audit effects, `@total` cycles, MCU loop-leaks, `X`/`C@` FFI (`exit 4` on strict fail) |
| `./dit contracts <file.dt> [--json]` | Compact spec-only `@total`/`@req`/`@ens` summary |
| `./dit context <file.dt> [--budget N]` | Token-budgeted context pack with signatures, contracts & `@ffi` axioms |
| `./dit tokens [--native]` / `diff <old> <new>` | Token analyzer and semantic diff with effect-escalation warnings |
| `./dit replay record\|verify` / `step` / `fuzz` / `bench-diff` | Deterministic replay, slot tracer, fuzzer, regression guard |
| `./dit bundle` / `agent` / `mcp` | Single-file bundler, BYOK agent loop, stdio JSON-RPC MCP server |

Start with [`skills/dit/SKILL.md`](skills/dit/SKILL.md), [`docs/THREAT_MODEL.md`](docs/THREAT_MODEL.md), or `./dit guide`.

## Sample Apps

| Path | Description |
|---|---|
| [`apps/todo-api/todo_pure.dt`](apps/todo-api/todo_pure.dt) | **Pure-Dit** 4-worker pre-fork HTTP/1.1 + SQLite API via `X`/`C` FFI (**14.3 KB** stripped, zero C, WAL + `busy_timeout=5000`) |
| [`apps/todo-api/`](apps/todo-api/) | Cross-platform Todo REST API + SQLite (`--lib` + `server.c`, **22.4 KB** Linux / **35.4 KB** macOS, `/metrics`, `SIGTERM`) |
| [`apps/http-client/client_pure.dt`](apps/http-client/client_pure.dt) | **Pure-Dit** HTTP/HTTPS client via `libcurl` FFI (**14.2 KB** stripped, zero C) |
| [`apps/http-client/`](apps/http-client/) · [`apps/pg-api/`](apps/pg-api/) | Cross-platform TLS client (`libcurl`) and PostgreSQL (`libpq`) API samples |
| [`apps/py-accel/`](apps/py-accel/) · [`apps/pi-sensor/`](apps/pi-sensor/) | **16.5 KB** Python `ctypes` micro-plugin (9.3×–10.9× faster) and Raspberry Pi HAL sample |
| [`examples/fast_api.dt`](examples/fast_api.dt) | Pure-Dit 4-worker HTTP/1.1 JSON API (**14.2 KB** Linux / **16.6 KB** macOS, zero C) |
| [`examples/sqlite_ffi.dt`](examples/sqlite_ffi.dt) · [`examples/contracts.dt`](examples/contracts.dt) | Direct `libsqlite3` FFI demo and `# @total` / `@req` / `@ens` contract demo |

## Benchmarks

Interactive charts: [ditlang.github.io/#benchmarks](https://ditlang.github.io/#benchmarks). Reproduce Linux checks with `bash benchmarks/linux/run_ci_check.sh`.

### Linux x86-64 — Dit (`697fa80`) vs Blood (`v0.0.26 --release`)

Measured on the same 4-core host (`clang 18.1.3`), peak RSS via `wait4` (`ru_maxrss`) for CLI and `/proc/<pid>/status` for servers.

| Workload (9 runs, stripped) | Dit Bin | Blood Bin | Dit (med / best) | Blood (med / best) | Dit RSS | Blood RSS |
|---|---:|---:|---:|---:|---:|---:|
| A — Recursion `sum_to(10k,0)×5k` | **14.1 KB** | 206.3 KB | **2.97 / 2.40 ms** | 35.93 / 33.76 ms | **384 KB** | 572 KB |
| B — Loop `sum(1..10k)×500` | **14.1 KB** | 206.3 KB | **2.63 / 2.46 ms** | 6.13 / 5.65 ms | **384 KB** | 644 KB |
| C — `Vec(1000)` × 200 | **14.2 KB** | 214.3 KB | **3.09** / 2.75 ms | **3.09 / 2.52 ms** | **384 KB** | 692 KB |
| C×10 — `Vec(1000)` × 2,000 | **14.2 KB** | 214.3 KB | 7.71 / 6.91 ms | **5.33 / 4.87 ms** | **384 KB** | 692 KB |
| D — `Vec(16 → 200k i32)` | **14.2 KB** | 214.3 KB | 5.08 / 3.47 ms | **3.97 / 3.38 ms** | **1,152 KB** | 1,548 KB |

**Pure-Dit 4-worker servers (zero C, raw TCP keep-alive):**

| Server | Binary | `/health` (1p / 4p) | `POST /todos` | Total RAM (4w) |
|---|---:|---:|---:|---:|
| [`fast_api.dt`](examples/fast_api.dt) | **14.2 KB** | **11,290 / 47,805 req/s** | — | **2,344 KB** (`RssAnon` `1,496 KB`) |
| [`todo_pure.dt`](apps/todo-api/todo_pure.dt) | **14.3 KB** | **11,123 / 56,650 req/s** | 2,099 (1p) / 1,526 (4p) req/s* | **7,444 KB** (`RssAnon` `2,852 KB`) |

*\*1,500/1,500 SQLite rows persisted safely (0 lost writes, 0 `SQLITE_BUSY`); disk writes vary with VM I/O jitter.*

**Todo API head-to-head (file SQLite, 200 keep-alive reqs per op):**

| Metric | Dit `server.c` | Blood `todobackend` | Notes |
|---|---:|---:|---|
| Binary (stripped) | **22.4 KB** | 5.84 MiB | Dit links dynamic `libsqlite3.so.0` (1.5 MB shared); Blood embeds `bsqlite` + UI |
| Idle `VmRSS` / Peak `VmHWM` | **1,980 / 2,004 KB** | 6,756 / 6,964 KB | Private `RssAnon`: Dit `328 KB` vs Blood `592 KB` |
| DB dir (`POST` / `DEL`) | **0.84 / 2.42 MiB** | 1.64 / 3.25 MiB | Includes WAL/journal files |
| `POST` / `GET` / `PATCH` / `DEL` | **2,239 / 2,701 / 2,624 / 3,329 req/s** | 2,181 / 1,319 / 1,636 / 2,234 req/s | `GET` payload: Dit 7.9 KB vs Blood 22.8 KB |

**Toolchain & disk footprint:** repo **6.2 MB** vs **316 MB** (shallow clone) · compiler **234 KB** (`ditc`) vs **50.6 MB** (`blood`, 261 MB toolchain) · cache **~0 KB** vs **585 MB** · Blood cold compile peak **2.35 GiB (106.3 s)**.

### Apple Silicon (macOS ARM64)

Measured with [`tools/dit-bench.py`](tools/dit-bench.py).

| Workload | `ditc` + `clang -O3` | Dit native (`build/dit`) | Rust (`-O`) | Go (`1.26.4`) |
|---|---:|---:|---:|---:|
| A — Recursion `sum_to(10k,0)×5k` | **3.10 ms** (32.7 KB) | 3.11 ms (16.5 KB) | 4.05 ms (456 KB) | 263.02 ms (2.4 MB) |
| B — Loop `sum(1..10k)×500` | **3.12 ms** (32.7 KB) | 5.58 ms (16.5 KB) | 4.23 ms (456 KB) | 7.43 ms (2.4 MB) |
| C — `Vec(1000)` × 200 | **7.64 ms** (1.36 MB RSS) | 10.60 ms (1.36 MB RSS) | 11.52 ms (1.65 MB RSS) | 12.31 ms (6.85 MB RSS) |
| D — `Vec(16 → 200k i32)` | **9.88 ms** (2.16 MB RSS) | 12.77 ms (2.13 MB RSS) | 11.12 ms (2.38 MB RSS) | 12.33 ms (9.01 MB RSS) |
| E — HTTP/1.1 `fast_api` (4c KA) | — | **26,439 req/s** (16.6 KB, 1.57 MB) | 26,340 req/s (502 KB, 1.55 MB) | 16,865 req/s (7.7 MB, 18.3 MB) |
| F — Todo API SQLite (GET / POST) | — | 4,930 / 6,242 req/s (35.4 KB, 1.94 MB) | **5,326 / 6,290 req/s** (499 KB, 2.29 MB) | 4,159 / 5,708 req/s (7.9 MB, 14.7 MB) |

## Documentation

| Category | Docs |
|---|---|
| Core | [SPEC.md](SPEC.md) · [ROADMAP.md](ROADMAP.md) · [CHANGELOG.md](CHANGELOG.md) · [docs/DESIGN_V1.md](docs/DESIGN_V1.md) · [docs/SEMANTICS_V1.md](docs/SEMANTICS_V1.md) |
| Safety & Security | [docs/THREAT_MODEL.md](docs/THREAT_MODEL.md) · [docs/MEMORY_SAFETY_V1.md](docs/MEMORY_SAFETY_V1.md) |
| Stability & ABI | [docs/ABI_STABILITY.md](docs/ABI_STABILITY.md) · [docs/C_ABI_V1.md](docs/C_ABI_V1.md) · [docs/STDLIB_STABILITY.md](docs/STDLIB_STABILITY.md) · [docs/V1_FREEZE_CHECKLIST.md](docs/V1_FREEZE_CHECKLIST.md) |
| Compiler & Parity | [docs/V1_CORE_SPECS.md](docs/V1_CORE_SPECS.md) · [docs/TYPED_IR_V1.md](docs/TYPED_IR_V1.md) · [docs/BACKEND_PARITY.md](docs/BACKEND_PARITY.md) |

## Project Layout

```text
src/dit.s              # Pure macOS ARM64 stage-0 compiler
compiler/              # Self-hosted ditc.dt, portable ditc.ll, dit_nostd.ll, Linux asm/epoll
std/                   # Core stdlib (string, hashmap, http, json, crypto, hal/, ...)
tools/                 # Pure-Dit CLI tools (*.dt), Python AI/safety tools, cross-compile scripts
apps/ & examples/      # Pure-Dit APIs, SQLite/libcurl FFI demos, contracts, micro-plugins
docs/ & tests/         # Specs, stability contracts, parity/ABI/safety test suites
benchmarks/            # Linux CI check (run_ci_check.sh) & AI token/size eval
.github/workflows/     # GitHub Actions Linux x86-64 CI
```

## Status

Active **alpha (`v0.13.0-alpha`)** — **157/157 end-to-end tests passing**, backend parity **84 PASS / 0 FAIL / 0 UNSUPPORTED**. Not yet recommended for production workloads.

## License

Licensed under either of:

- Apache License, Version 2.0 ([LICENSE-APACHE](LICENSE-APACHE) or https://www.apache.org/licenses/LICENSE-2.0)
- MIT License ([LICENSE-MIT](LICENSE-MIT) or https://opensource.org/licenses/MIT)

at your option (`MIT OR Apache-2.0`).

## Disclaimer

All rights and copyrights to *Adit Sopo Jarwo* belong to MD Animation (a subsidiary of PT MD Entertainment Tbk), within its production and distribution ecosystem. This project is an independent, non-affiliated open-source software endeavor and makes no claim of ownership over the character, artwork, or trademarked intellectual property referenced above.
