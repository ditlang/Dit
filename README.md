<div align="center">

<img src="docs/assets/dit.jpg" alt="Dit... Tolongin Dit..." width="300">

# Dit

**An ultra-compact, AI-native systems programming language — bootstrapped in pure ARM64 Assembly and self-hosted in Dit.**

[Docs &amp; Live Playground](https://ditlang.github.io/) · [Quickstart](#quickstart) · [CLI](#cli) · [AI-Agent Tools](#ai-agent-tools) · [Benchmarks](#benchmarks) · [Sample Apps](#sample-apps)

</div>

---

## What is Dit?

If **R** is for data science and **PHP** is for web apps, **Dit** is for **ultra-compact systems logic, micro-plugins, and AI-agent-verified code**.

- **Pure ARM64 bootstrap (zero C):** `build/dit` (**93 KB**) and the `kqueue` watcher `build/dit-watch` (**17 KB**) are written in pure macOS ARM64 assembly.
- **Self-hosted & portable:** `compiler/ditc.dt` compiles itself to a byte-for-byte fixed point (`stage1.ll == stage2.ll`). Its portable LLVM IR bootstrap (`compiler/ditc.ll`) targets Linux, Windows, macOS, Android, FreeBSD, and Wasm via `clang -O3` (**13 presets** in `tools/dit-cross.sh`, `10/10` local cross-compile PASS).
- **Tiny binaries & low RAM:** Standalone executables compile to **14–35 KB** with **~0.4–2 MB** RSS and throughput competitive with Rust and Blood.
- **Safe & explicit by default:** 32 local slots (`0..7` in registers, `$08..$31` spilled to `x29`-relative stack), dynamic OS heap with bounds checks, checked arithmetic (`+? -? *? /?`), move checking (`M`), RAII arena scopes (`k`), enforced effects (`@i`, `@f`, `@t`, `@n`, `@m`), lightweight contracts (`@total`/`@req`/`@ens`), and explicit FFI axiom auditing ([`docs/THREAT_MODEL.md`](docs/THREAT_MODEL.md)).

## Documentation & Playground

Full tutorials (variables, data types, control flow, arrays, structs, memory safety, concurrency, FFI), searchable sidebar navigation, interactive benchmark charts, and a live bidirectional **Dit ↔ Human** browser playground:

**https://ditlang.github.io/**

## How It Works

Dit uses three lossless views of the same program:

```text
.dtu (ultra-compact)  <── compact / expand ──>  .dt (canonical source)
                                                   ├── check [--json] / check-fix / sandbox / test
                                                   ├── compile [--lib|--plugin] | llvm [--lib]
                                                   └── render / pack --map  <──>  Rust-like view (human)
```

## Quickstart

### macOS Apple Silicon (no `clang` required)

```sh
./dit run examples/hello.dt              # check -> compile -> link -> run (auto-builds build/dit)
./dit build examples/hello.dt            # standalone native binary (16.5 KB)
./dit build --lib examples/math.dt       # C-ABI object (.o) without _main
./dit build --plugin examples/math.dt    # loadable micro-plugin (.dylib) for Python/Rust/Go/C
./dit test                               # runs all 157 end-to-end tests
```

### Linux / Windows / macOS (portable LLVM IR bootstrap)

```sh
clang -O3 -x ir compiler/ditc.ll -o ditc
printf '%s\n' 'f0 ii>i +01' | ./ditc > add.ll
clang -O3 -x ir -c add.ll -o add.o
```

### Linux ARM64 & x86_64 (zero `clang`, zero `libc`)

```sh
./ditc-linux < examples/loop.dt > loop.s     # ARM64 (compiler/ditc-linux-arm64.dt)
./ditc-x86_64 < examples/loop.dt > loop.s    # x86_64 (compiler/ditc-linux-x86_64.dt)
as -o loop.o loop.s && ld -o loop loop.o && ./loop
```

Zero-C Linux `epoll` runtimes live in `compiler/ditc-linux-epoll-arm64.s` and `compiler/ditc-linux-epoll-x86_64.s`.

## Examples

```text
# Hello World (examples/hello.dt)
f0 >v@i P"Hello, Dit!\n"

# While loop summing 1..5 -> 15 (examples/loop.dt)
f0 >v@i S L0#1 S L1#0 S W<0#6 S L1+10 L0+0#1 p 1

# Read file, stream stdin, print timestamp, bounds-checked array
f0 >v@f R"examples/hello.dt"
f0 >v@i I
f0 >v@it p T
f0 >v@i S L0 H#4 S [ 0 #42 S [ + 0 #1 #58 p + ]0 ]+ 0 #1
```

## CLI

| Command | Purpose |
|---|---|
| `./dit new api\|cli\|plugin\|iot [dir]` | Scaffold an API, CLI, native plugin, or IoT project (`dit.ps1` for Windows) |
| `./dit run <file.dt>` | Check, compile, link, and execute a native binary (auto-desugars `.dts`) |
| `./dit build [--debug] [--lib\|--plugin] <file.dt> [out]` | Build binary, `.o`, or `.dylib`/`.so` (`DIT_TARGET=os-arch` supported) |
| `./dit fmt [--native] [--check\|-w] <file.dt>` | Canonical formatter (`--native`: pure-Dit mode, zero Python/C) |
| `./dit doc [--native] <file.dt>` | Auto-generate Markdown API docs from comments (`--native`: pure-Dit mode) |
| `./dit doctor` | Check toolchain, targets, libs, and runtimes |
| `./dit embedded <target> <file.dt> <out.o>` | Build freestanding `no_std` MCU object (`thumbv6m`/`thumbv7em`/`rv32imc`) |
| `./dit check [--json] <file.dt>` | Validate syntax, types, effects, moves, and slot bounds |
| `./dit test [file.dt]` | Run inline `t<id>` assertions (or full 157-test suite) |
| `./dit trace <file.dt>` | Run with decoded compile and exit-2 trap diagnostics |
| `./dit watch <file.dt>` | Native `kqueue` hot-reload watcher |
| `./dit init \| list \| add \| fetch \| lock \| verify` | Local manifest, shallow git fetch, and SHA-256 `dit.lock` |
| `./dit sugar <file.dts>` | Lower `for`, array literals, `f64()`, and inline comments |
| `./dit mono <file.dt>` | Monomorphize generics (`A`/`B`) and traits (`T`/`I`) |
| `./dit cross <target> <file.dt> <out>` | Cross-compile via LLVM IR + `clang --target` |
| `./dit check-cross` | Verify Linux AArch64, x86_64, and `epoll` cross-assembly |
| `./dit ffi <mod.dt> <drv.c> <out> ...` | Link Dit `--lib` with C drivers or native libs (SQLite, libcurl) |
| `./dit render` / `pack` / `compact` / `expand` | Convert between `.dt`, `.dtu`, and human Rust-like code |
| `./dit map` / `show` / `guide` / `lsp` / `version` | Signatures, single fn, cheat sheet, stdio LSP, version |

## AI-Agent Tools

| Command | Purpose |
|---|---|
| `./dit check-fix <file.dt>` | JSON diagnostics with actionable `suggested_fix` hints |
| `./dit sandbox <file.dt> [--allow=..] [--deny=..] [--axioms]` | Capability effect sandbox across imports (`exit 3` on deny) + optional FFI axiom summary |
| `./dit axioms <file.dt> [--strict] [--json]` | Audit effects, `@total` cycles, MCU loop-leak warnings, `X`/`C@` FFI, and C-host axioms (`exit 4` on strict fail) |
| `./dit contracts <file.dt> [--json]` | Compact spec-only contract summary (`@total`, `@req`, `@ens`) for human/AI review |
| `./dit replay record\|verify <file.dt> <snap.json>` | Deterministic SHA-256 snapshot recording and replay |
| `./dit context <file.dt> [--budget N]` | Token-budgeted context pack with dependency signatures, contracts, and `@ffi` axioms |
| `./dit tokens [--native] <file.dt> [--json]` | Byte, function, effect, and estimated token analyzer (`--native`: pure-Dit mode) |
| `./dit diff <old.dt> <new.dt>` | Semantic diff with *effect escalation* warnings |
| `./dit bundle <entry.dt> [out.dt]` | Inline local imports into one self-contained `.dt` |
| `./dit step <file.dt> [--max-steps N]` | Step-by-step slot (`0..7`) & heap execution tracer |
| `./dit fuzz <file.dt> [--fn ID]` | Property-based fuzzer for edge-case traps |
| `./dit bench-diff <base.json> <curr.json>` | Benchmark regression guard (default `+15%` threshold) |
| `./dit agent "<prompt>\|fix\|harden" <file.dt>` | Built-in BYOK closed-loop agent harness (`check-fix`/`sandbox`/`diff`/`fuzz`/`replay`) |
| `./dit mcp` | Zero-dependency stdio JSON-RPC 2.0 MCP server |

Start with [`skills/dit/SKILL.md`](skills/dit/SKILL.md), [`docs/THREAT_MODEL.md`](docs/THREAT_MODEL.md), or `./dit guide`.

## Sample Apps

- [`apps/todo-api/todo_pure.dt`](apps/todo-api/todo_pure.dt) — **Pure-Dit** 4-worker pre-fork HTTP/1.1 + SQLite API via direct `X`/`C` FFI (**14.3 KB** stripped, **zero C wrapper**, fork-safe WAL + `busy_timeout=5000`, **56.6k req/s** `/health`)
- [`apps/todo-api/`](apps/todo-api/) — Cross-platform Todo List REST API + SQLite (`--lib` + `server.c`, **22.4 KB** Linux stripped / **35.4 KB** macOS, **~2.0 MB** RSS, graceful `SIGTERM`, `/metrics`, `TODO_LOG=1`)
- [`apps/http-client/client_pure.dt`](apps/http-client/client_pure.dt) — **Pure-Dit** HTTP/HTTPS client via direct `libcurl` FFI (**14.2 KB** stripped, **zero C wrapper**)
- [`apps/http-client/`](apps/http-client/) — Cross-platform HTTP/HTTPS (TLS) client via Dit `--lib` + `libcurl`
- [`apps/pg-api/`](apps/pg-api/) — Opt-in PostgreSQL (`libpq`) HTTP/1.1 API sample via Dit `--lib`
- [`apps/py-accel/`](apps/py-accel/) — **16.5 KB** Dit `.dylib` micro-plugin called from Python `ctypes` (**9.3×–10.9× faster** than pure Python)
- [`apps/pi-sensor/`](apps/pi-sensor/) — Raspberry Pi / IoT sensor sample using `std/hal/` ADC + PWM helpers
- [`examples/fast_api.dt`](examples/fast_api.dt) — Pure-Dit 4-worker pre-fork HTTP/1.1 JSON API (**14.2 KB** Linux / **16.6 KB** macOS, zero C)
- [`examples/sqlite_ffi.dt`](examples/sqlite_ffi.dt) — Direct `libsqlite3` FFI demo via `X` + `C!`/`C#`/`C@` (**14.2 KB**, zero C)
- [`examples/contracts.dt`](examples/contracts.dt) — Lightweight `# @total`, `# @req`, and `# @ens` contract demo

## Benchmarks

Interactive charts are available at [ditlang.github.io/#benchmarks](https://ditlang.github.io/#benchmarks). Reproduce the Linux verification suite with `bash benchmarks/linux/run_ci_check.sh`.

### Apple Silicon (macOS ARM64)

Measured using [`tools/dit-bench.py`](tools/dit-bench.py) and live loopback servers.

#### Workload A — Recursion `sum_to(10000, 0) × 5000` (best of 7)

| Compiler | Binary | Runtime | Rating |
|---|---:|---:|---:|
| `ditc` + `clang -O3` | 32.7 KB | 3.10 ms | ★★★★★ |
| Dit native (`build/dit`) | 16.5 KB | 3.11 ms | ★★★★★ |
| Rust (`-O`) | 456.1 KB | 4.05 ms | ★★★★☆ |
| Go (`1.26.4`) | 2,434.1 KB | 263.02 ms | ★★☆☆☆ |

#### Workload B — Tight `while` loop `sum(1..10000) × 500` (best of 7)

| Compiler | Binary | Runtime | Rating |
|---|---:|---:|---:|
| `ditc` + `clang -O3` | 32.7 KB | 3.12 ms | ★★★★★ |
| Rust (`-O`) | 456.1 KB | 4.23 ms | ★★★★☆ |
| Dit native (`build/dit`) | 16.5 KB | 5.58 ms | ★★★★☆ |
| Go (`1.26.4`) | 2,434.1 KB | 7.43 ms | ★★★☆☆ |

#### Workload C — Dynamic `Vec(1000)` push+sum × 200 (RAII scope `k`, median of 5)

| Compiler | Binary | Peak RSS | Runtime | Rating |
|---|---:|---:|---:|---:|
| `ditc` + `clang -O3` | 32.9 KB | 1,360 KB | 7.64 ms | ★★★★★ |
| Dit native (`tail-ext`) | 16.5 KB | 1,360 KB | 10.60 ms | ★★★★☆ |
| Rust (`-O`) | 456.4 KB | 1,648 KB | 11.52 ms | ★★★★☆ |
| Go (`1.26.4`) | 2,434.1 KB | 6,848 KB | 12.31 ms | ★★★☆☆ |

#### Workload D — Dynamic `Vec(16 → 200,000 i32)` (~800 KB, median of 5)

| Compiler | Binary | Peak RSS | Runtime | Rating |
|---|---:|---:|---:|---:|
| `ditc` + `clang -O3` | 32.9 KB | 2,160 KB | 9.88 ms | ★★★★★ |
| Rust (`-O`) | 456.4 KB | 2,384 KB | 11.12 ms | ★★★★☆ |
| Go (`1.26.4`) | 2,434.1 KB | 9,008 KB | 12.33 ms | ★★★☆☆ |
| Dit native (`tail-ext`) | 16.5 KB | 2,128 KB | 12.77 ms | ★★★★☆ |

#### Workload E — Pure-Dit HTTP/1.1 JSON API (`fast_api.dt`, 4 pre-fork workers + Keep-Alive)

| Server | Binary | 1-Conn Keep-Alive | p50 / p99 | 4-Conn Parallel | Total RSS | Rating |
|---|---:|---:|---:|---:|---:|---:|
| Dit `fast_api` (`Q` zero-copy) | 16.6 KB | 21,486 req/s | 0.040 / 0.156 ms | 26,439 req/s | 1,568 KB (4p) | ★★★★★ |
| Rust `std::net` (thr KA) | 501.6 KB | 21,706 req/s | 0.036 / 0.114 ms | 26,340 req/s | 1,552 KB (1p) | ★★★★★ |
| Go `net/http` (grtn KA) | 7,748.0 KB | 15,814 req/s | 0.058 / 0.192 ms | 16,865 req/s | 18,256 KB (1p) | ★★★☆☆ |

#### Workload F — Todo List HTTP/1.1 + SQLite (`apps/todo-api`, `:memory:`)

| Server | Binary | GET `/todos` | p50 / p99 | POST `/todos` | RSS | Rating |
|---|---:|---:|---:|---:|---:|---:|
| Rust + SQLite (`-O`) | 499.4 KB | 5,326 req/s | 0.150 / 0.516 ms | 6,290 req/s | 2,288 KB | ★★★★★ |
| Dit + SQLite (`--lib`) | 35.4 KB | 4,930 req/s | 0.164 / 0.611 ms | 6,242 req/s | 1,936 KB | ★★★★★ |
| Go `net/http` + SQLite | 7,889.5 KB | 4,159 req/s | 0.179 / 0.918 ms | 5,708 req/s | 14,656 KB | ★★★☆☆ |
| Python `http.server` + `sqlite3` | *script* | 4,111 req/s | 0.232 / 0.608 ms | 4,224 req/s | 22,368 KB | ★★☆☆☆ |

### Linux x86-64 — Dit (`697fa80`) vs Blood (`v0.0.26 --release`)

Measured on the same **Linux x86-64** host (4 cores, `clang 18.1.3`), with true peak RSS captured via `wait4` (`ru_maxrss`) for CLI workloads and `/proc/<pid>/status` for HTTP servers. All outputs verified identical.

#### CPU & Dynamic `Vec` (9 runs, stripped binaries)

| Workload | Dit Binary | Blood Binary | Dit (med / best) | Blood (med / best) | Dit Peak RSS | Blood Peak RSS |
|---|---:|---:|---:|---:|---:|---:|
| A — Recursion `sum_to(10k,0)×5k` | **14.1 KB** | 206.3 KB | **2.97 / 2.40 ms** | 35.93 / 33.76 ms | **384 KB** | 572 KB |
| B — Tight loop `sum(1..10k)×500` | **14.1 KB** | 206.3 KB | **2.63 / 2.46 ms** | 6.13 / 5.65 ms | **384 KB** | 644 KB |
| C — `Vec(1000)` push+sum × 200 | **14.2 KB** | 214.3 KB | **3.09** / 2.75 ms | **3.09 / 2.52 ms** | **384 KB** | 692 KB |
| C×10 — `Vec(1000)` push+sum × 2,000 | **14.2 KB** | 214.3 KB | 7.71 / 6.91 ms | **5.33 / 4.87 ms** | **384 KB** | 692 KB |
| D — `Vec(16 → 200k i32)` | **14.2 KB** | 214.3 KB | 5.08 / 3.47 ms | **3.97 / 3.38 ms** | **1,152 KB** | 1,548 KB |

#### Pure-Dit Servers (Zero C, 4 Pre-Fork Workers, Raw TCP Keep-Alive)

| Server | Binary | `GET /health` (1p) | `GET /health` (4p) | `POST /todos` | Total RAM (4w) |
|---|---:|---:|---:|---:|---:|
| [`examples/fast_api.dt`](examples/fast_api.dt) | **14.2 KB** | **11,290 req/s** | **47,805 req/s** | — | **2,344 KB** (`RssAnon` `1,496 KB`) |
| [`apps/todo-api/todo_pure.dt`](apps/todo-api/todo_pure.dt) | **14.3 KB** | **11,123 req/s** | **56,650 req/s** | 2,099 (1p) / 1,526 (4p) req/s* | **7,444 KB** (`RssAnon` `2,852 KB`) |

*\*1,500/1,500 SQLite rows persisted safely (0 lost writes, 0 `SQLITE_BUSY`); disk write throughput varies with VM I/O jitter.*

#### Todo API Head-to-Head (file-backed SQLite, 200 keep-alive reqs per op)

| Metric | Dit `apps/todo-api` (`server.c`) | Blood `todobackend` | Notes |
|---|---:|---:|---|
| Binary (stripped) | **22.4 KB** | 5.84 MiB | Dit links dynamic `libsqlite3.so.0` (1.5 MB shared); Blood embeds `bsqlite` + TodoMVC/HTMX UI |
| DB dir after 200 `POST` | **0.84 MiB** | 1.64 MiB | No `AUTOINCREMENT` / `sqlite_sequence` overhead in Dit |
| DB dir after 200 `DELETE` | **2.42 MiB** | 3.25 MiB | Includes WAL/journal files |
| Idle `VmRSS` / `RssAnon` | **1,980 / 328 KB** | 6,756 / 592 KB | Both keep very low private heap (`RssAnon`) |
| Peak `VmHWM` | **2,004 KB** | 6,964 KB | After full CRUD cycle |
| `POST /todos` (×200) | **89.3 ms (2,239 req/s)** | 91.7 ms (2,181 req/s) | — |
| `GET /todos` (×200) | **74.1 ms (2,701 req/s)** | 151.6 ms (1,319 req/s) | Payload: Dit 7.9 KB vs Blood 22.8 KB |
| `toggle` / `PATCH` (×200) | **76.2 ms (2,624 req/s)** | 122.3 ms (1,636 req/s) | — |
| `DELETE` (×200) | **60.1 ms (3,329 req/s)** | 89.5 ms (2,234 req/s) | — |

#### Toolchain & Disk Footprint

| Item | Dit | Blood (`v0.0.26`) |
|---|---:|---:|
| Repository size | **6.2 MB** | 316 MB (shallow clone) |
| Compiler binary (stripped) | **234 KB** (`ditc`) | 50.6 MB (`blood`, 261 MB extracted toolchain) |
| Build cache (`todobackend` + bench) | **~0 KB** | 585 MB (`BLOOD_CACHE_DIR`) |
| Cold compile peak RAM (`todobackend`) | minimal (`ditc` + `clang`) | 2.35 GiB (106.3 s) |

## Project Layout

- `src/dit.s` — pure macOS ARM64 stage-0 compiler (`f0..f255`, 32 local slots `0..7` + `$08..$31`, `J`/`U`/`o`/`m`/`k`/`K`/`Q`/`F`)
- `compiler/` — fixed-point self-hosted `ditc.dt` (with `$08..$31`, TBAA, POSIX TCP/Q with `MSG_NOSIGNAL` & 10s timeouts, and direct `X`/`C` FFI), portable `ditc.ll`, freestanding `dit_nostd.ll` + MCU linker scripts (`targets/`), Linux ARM64/x86_64 & `epoll` backends
- `std/` — `chan`, `string_u8`, `str_utils`, `utf8`, `hashmap`, `matrix`, `freelist`, `rc`, `borrow`, `typed_struct`, `result_ext`, `zeroize`, `i64`, `fixed`, `float_soft`, `http`, `http_router`, `log_json`, `rate_limit`, `crc32`, `json`, `json_fmt`, `flag`, `base64`, `hex`, `task`, plus `hal/` (`gpio`, `uart`, `i2c`, `spi`, `adc`, `pwm`, `radio`)
- `tools/` — unified CLI helpers including **9 pure-Dit CLI tools (~17 KB each)**: `dit-fmt.dt`, `dit-doc.dt`, `dit-tokens.dt`, `dit-strip.dt`, `dit-step.dt`, `dit-mcp.dt`, `dit-fuzz.dt`, `dit-sugar.dt`, `dit-bench-diff.dt`, plus `dit-axioms.py`, `dit-sandbox.py`, `dit-context.py`, `dit-cross.sh` (13 presets), `dit-test-targets.sh`, `dit-agent.py`, `dit-debug-map.py`, `dit-embedded.sh`, `dit-fmt.py`, `dit-doc.py`, `release-tarball.sh`
- `docs/` — [THREAT_MODEL.md](docs/THREAT_MODEL.md), [SPEC.md](SPEC.md), [ROADMAP.md](ROADMAP.md), [PRODUCTION_ROADMAP.md](docs/PRODUCTION_ROADMAP.md), [ENTERPRISE_SCALING.md](docs/ENTERPRISE_SCALING.md), [ABI_STABILITY.md](docs/ABI_STABILITY.md), [STDLIB_STABILITY.md](docs/STDLIB_STABILITY.md), [V1_FREEZE_CHECKLIST.md](docs/V1_FREEZE_CHECKLIST.md), [SLOT_SPILL_RFC.md](docs/SLOT_SPILL_RFC.md), [DESIGN_V1.md](docs/DESIGN_V1.md), [V1_CORE_SPECS.md](docs/V1_CORE_SPECS.md)
- `benchmarks/` — [linux/run_ci_check.sh](benchmarks/linux/run_ci_check.sh) (Linux x86-64 verification suite) and `ai-eval/` (source-bytes / est-token / binary-size eval)
- `.github/workflows/ci.yml` — automated GitHub Actions Linux x86-64 CI

## Status

Dit is an active **alpha (`v0.13.0-alpha`)** with **157/157 end-to-end tests passing** and backend parity **84 PASS, 0 FAIL, 0 UNSUPPORTED**. It is not yet recommended for production workloads.

## License

Licensed under either of:

- Apache License, Version 2.0 ([LICENSE-APACHE](LICENSE-APACHE) or https://www.apache.org/licenses/LICENSE-2.0)
- MIT License ([LICENSE-MIT](LICENSE-MIT) or https://opensource.org/licenses/MIT)

at your option (`MIT OR Apache-2.0`).

## Disclaimer

All rights and copyrights to *Adit Sopo Jarwo* belong to MD Animation (a subsidiary of PT MD Entertainment Tbk), within its production and distribution ecosystem. This project is an independent, non-affiliated open-source software endeavor and makes no claim of ownership over the character, artwork, or trademarked intellectual property referenced above.
