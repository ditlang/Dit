# Dit Micro-to-Enterprise Scaling Architecture

Goal: keep micro binaries (**16–35 KB**) and RAM (**~1–2 MB**) untouched while enabling enterprise workloads via **opt-in modules** and incremental compiler scaling.

## 1. Opt-In Enterprise HTTP Kit (`apps/todo-api/server.c`)
- **Graceful shutdown**: `SIGTERM` / `SIGINT` handler wakes `accept()` cleanly, closes socket, finalizes prepared SQLite statements, and closes DB.
- **Prometheus `/metrics`**: plain-text counters (`dit_http_requests_total`, `dit_http_errors_total`, `dit_db_ops_total`) with zero external deps.
- **Structured JSON request log**: opt-in via `TODO_LOG=1` (zero runtime overhead when disabled).
- **Socket receive timeout**: `SO_RCVTIMEO = 10s` on POSIX to prevent idle clients stalling workers.

## 2. Compiler Scaling Plan (Zero-Bloat, ABI-Safe)
- **Register fast path preserved**: local slots `0..7` remain in `w19..w26` (ARM64) and params `0..3` remain in `w0..w3`.
- **Automatic stack spill (`8..31`)**: allocate a 16-byte-aligned frame only for functions that reference slot `>= 8`, so micro functions pay **0 bytes** of extra prologue/epilogue.
- **First-class native types**: promote `i64`, `f64`, `f32`, and byte-slice `s` (`ptr + len`) into `cur_ptypes` after verifying `tests/run_parity.sh` (`84/84`) and `stage1.ll == stage2.ll`.

## 3. Enterprise Library Boundaries (Link Only When Needed)
- **Database**: SQLite (built into `apps/todo-api`) and opt-in PostgreSQL via `./dit ffi ... -lpq`.
- **TLS / Crypto**: opt-in `libcurl` (`apps/http-client`) or OpenSSL 3.5+ via `--lib`, plus `std/zeroize.dt` for explicit secret wiping.
- **Cross-OS CLI**: `./dit` (macOS ARM64 native + Linux portable `ditc.ll`) and `dit.ps1` (Windows native PowerShell wrapper).
