# Dit Production Roadmap (`v0.13.0-alpha` → `v1.0.0`)

**Baseline saat ini:** `v0.13.0-alpha` (`157/157` tests passing, parity `80 PASS / 0 FAIL / 4 UNSUPPORTED`, fixed-point `stage1.ll == stage2.ll`).

Dokumen ini memetakan langkah konkret dan terukur agar **Dit** naik dari *alpha* menjadi bahasa **stable & production-ready** tanpa mengorbankan identitas intinya: **binary kecil (16–35 KB), RAM ~1–2 MB, cepat mendekati Rust, dan AI-agent-first**.

---

## Ringkasan Fase

| Fase | Versi Target | Fokus Utama | Status |
|---|---|---|---|
| **0** | `v0.13.0-alpha` | Bootstrap ARM64, fixed-point `ditc.ll`, dynamic heap, `J`/`U`/`o`/`m`, `--lib`/`--plugin`, AI-agent tooling, `ditlang.github.io` | Selesai (`157/157`) |
| **1** | `v0.14.0-beta.1` | First-class native types (`f64`/`f32`/`i64`/`u8`/`slice`), batas lokal & parameter lebih lega | Belum mulai |
| **2** | `v0.15.0-beta.2` | Linux & Windows parity teruji penuh di OS asli (`epoll`, threads, FFI, installer) | Belum mulai |
| **3** | `v0.16.0-rc.1` | Security audit, constant-time/zeroize crypto notes, ABI freeze, symbolic debug info | Belum mulai |
| **4** | `v1.0.0` | Spec & stdlib beku, Semantic Versioning ketat, LTS & migration guide | Belum mulai |

---

## Fase 1 — `v0.14.0-beta.1`: First-Class Types & Scalability

**Masalah yang diselesaikan:** saat ini `f64`/`u8`/`i64` masih diakses lewat opcode (`J`/`U`/`K`) dan setiap fungsi dibatasi 8 slot lokal (`0..7`) + 4 parameter (`0..3`).

- [ ] **Native types di parser & type checker** (`src/dit.s`, `compiler/ditc.dt`):
  - Naikkan `f` (`f32`), `F` (`f64`), `I` (`i64`), dan `s` (byte slice `ptr + len`) ke `cur_ptypes` dan return types.
  - Pertahankan jalur cepat `i32` (`w19..w26`); petakan float ke `s8..s15` / `d8..d15` sesuai [V1_CORE_SPECS.md](V1_CORE_SPECS.md).
- [ ] **Stack spill otomatis > 8 lokal:**
  - Slot `0..7` tetap register-allocated (`w19..w26`), slot tambahan (`8..31`) otomatis spill ke frame stack dengan alignment 16-byte.
- [ ] **Perluas `ditc.dt` parity penuh:**
  - Sinkronkan `p`, `R`, `O`, `T`, `o`, `m` di `dit llvm` (target `s0llvm`: `0 UNSUPPORTED` untuk core suite).
- [ ] **Inline `dit-mono` & `dit-sugar` opsional ke `./dit run`/`build`:**
  - Auto-detect `.dts` dan generic `c<id><...>` tanpa mengubah `.dt` kanonik.

**Exit Gate Fase 1:**
- `tests/run_parity.sh`: `0 FAIL`, fixed-point `stage1.ll == stage2.ll` tetap byte-for-byte identik.
- `tests/abi/run.sh`: PASS untuk fungsi campuran `int`/`float`/`i64` sesuai AAPCS64.
- Minimal 1 modul `std/` (mis. `std/string_u8.dt`) dimigrasikan penuh ke native byte slice `s`.

---

## Fase 2 — `v0.15.0-beta.2`: Cross-OS Runtime Parity (Linux & Windows)

**Masalah yang diselesaikan:** runtime macOS ARM64 sudah teruji penuh, sedangkan backend Linux (`epoll`) & Windows (LLVM IR + Winsock2) belum diuji langsung di OS target.

- [ ] **Uji langsung Linux ARM64 & Linux x86_64:**
  - Jalankan seluruh `make test` subset, `ditc-linux-epoll-arm64.s`, `ditc-linux-epoll-x86_64.s`, dan multi-thread `pthread` di mesin/container Linux asli.
- [ ] **Dukungan Windows (`x86_64-pc-windows-msvc` / `mingw`):**
  - Pastikan `compiler/ditc.ll` + `dit llvm --lib` menghasilkan `.obj`/`.dll` dan lulus `apps/todo-api` + `apps/http-client`.
- [ ] **Packaging & instalasi satu perintah:**
  - Script install lintas OS (`tools/install.sh` + tarballs rilis checksummed SHA-256) tanpa membutuhkan GitHub Actions.
- [ ] **Registry & dependency pinning yang matang:**
  - Perkuat `./dit fetch` dengan verifikasi tag/commit SHA dan offline cache (`.dit/cache/`).

**Exit Gate Fase 2:**
- Laporan uji nyata tercatat untuk macOS ARM64, Linux ARM64/x86_64, dan Windows x86_64.
- Semua sample apps (`apps/todo-api`, `apps/http-client`, `apps/py-accel`) build & lulus smoke test di platform target.

---

## Fase 3 — `v0.16.0-rc.1`: Safety, Security Audit & Debuggability

**Masalah yang diselesaikan:** siap dipakai di produksi berarti error mudah dilacak, batas memori & FFI jelas, dan regresi tertangkap otomatis.

- [ ] **Memory & security hardening audit:**
  - Audit seluruh opcode berisiko (`H`, `[`, `]`, `J`, `U`, `B`/`Y`/`r`/`s`/`Q`, `o`, `m`, `--lib`/`--plugin`).
  - Tambahkan fuzz suite rutin (`./dit fuzz`) untuk semua modul inti `std/` (`hashmap`, `string_u8`, `matrix`, `freelist`, `rc`, `borrow`).
  - Tambahkan opsi zeroize eksplisit untuk buffer sensitif (penting sebelum dipakai dengan kunci/token/FFI kripto).
- [ ] **Symbolic debug info (DWARF / `.loc`):**
  - Emit mapping baris `.dt` di output assembly / LLVM IR agar `lldb`/`gdb` bisa menampilkan nama fungsi & baris sumber saat crash.
- [ ] **Freeze ABI `--lib` & `--plugin`:**
  - Dokumentasikan kontrak stabilitas simbol (`_dit_f<id>` / `dit_f<id>`), calling convention, ownership memori saat melintasi batas FFI, dan versi ABI.
- [ ] **Benchmark regression baseline:**
  - Simpan `benchmarks/baseline.json` dan jalankan `./dit bench-diff` pada setiap perubahan compiler besar.
- [ ] **AI-eval multi-task nyata:**
  - Perluas `benchmarks/ai-eval/` ke 5–10 task (CLI, parser, API, concurrency) yang mengukur total token input/output, iterasi compile, binary size, dan runtime vs Rust/Go/Python.

**Exit Gate Fase 3:**
- `tests/safety/run.sh`: `0` hole *critical/high* terbuka.
- `dit fuzz` lulus `10,000+` iterasi per modul `std/` tanpa trap tak terduga.
- Nol regresi >10% terhadap `benchmarks/baseline.json`.

---

## Fase 4 — `v1.0.0`: Stability & Production Release

- [ ] **Bekukan `SPEC.md` v1.0** (garansi backwards-compatibility `.dt` & `.dtu` di seluruh `1.x`).
- [ ] **Bekukan API publik `std/` inti** (tandai jelas modul experimental vs stable).
- [ ] **Semantic Versioning ketat:** breaking change hanya di major version (`2.0`).
- [ ] **Dokumentasi rilis & migration guide:** perbarui `https://ditlang.github.io/` dengan changelog `0.13 → 1.0`, panduan upgrade, dan *known limitations* jujur.
- [ ] **Reproducible release build:** verifikasi `stage1.ll == stage2.ll` + SHA-256 manifest untuk artefak rilis.

---

## Yang Sengaja Tidak Dikejar untuk `v1.0`

- GC penuh, dynamic typing, atau inheritance OOP (bertentangan dengan model zero-overhead Dit).
- Implementasi kriptografi/PQC (ML-KEM, ML-DSA) atau engine GPU/LLM dari nol — gunakan FFI `--lib` ke library ter-audit (`liboqs`, OpenSSL 3.5+, `sqlite3`, `libcurl`, `llama.cpp`).
- Membangun ulang ekosistem sebesar PyPI/npm; fokus pada **core kernel, micro-plugin, API ringan, dan AI-agent-verified systems code**.
