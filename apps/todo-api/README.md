# Todo List API (Dit + SQLite, Cross-Platform)

Aplikasi sample Todo List REST API dengan **logic routing, validasi ID, status HTTP, dan transisi state ditulis murni di Dit** ([logic.dt](logic.dt)), serta host **SQLite + HTTP/1.1 portabel** ([server.c](server.c)) untuk macOS, Linux, dan Windows.

## Arsitektur

- `logic.dt` — fungsi murni Dit (`dit_f0` route, `dit_f1` HTTP status, `dit_f2` digit parser, `dit_f3` toggle state), di-build dengan flag `--lib` (tanpa `_main`).
- `server.c` — HTTP/1.1 loopback server (POSIX / Winsock2) + SQLite3 dengan *parameterized query* (aman dari SQL injection) & JSON escaping.

## Build & Jalankan

### macOS Apple Silicon (native ARM64)

```sh
./dit ffi apps/todo-api/logic.dt apps/todo-api/server.c build/todo-api -lsqlite3
TODO_DB=:memory: ./build/todo-api 8080
```

### Linux (via portable LLVM IR + `clang`)

```sh
./dit llvm --lib apps/todo-api/logic.dt > build/todo_logic.ll
clang -O2 build/todo_logic.ll apps/todo-api/server.c -lsqlite3 -o build/todo-api
./build/todo-api 8080
```

### Windows (via LLVM IR + `clang`)

```sh
clang -O2 build/todo_logic.ll apps/todo-api/server.c -lsqlite3 -lws2_32 -o build/todo-api.exe
build/todo-api.exe 8080
```

## Endpoint API

| Method | Path | Deskripsi |
|---|---|---|
| `GET` | `/health` | Health check (`{"status":"ok","engine":"dit+sqlite"}`) |
| `GET` | `/todos` | Ambil semua todo |
| `POST` | `/todos` | Buat todo (`{"title":"Belajar Dit"}` atau teks biasa) |
| `POST` / `PATCH` | `/todos/<id>/toggle` | Toggle status `done` (memakai `dit_f3`) |
| `DELETE` | `/todos/<id>` | Hapus todo |

## Contoh `curl`

```sh
curl http://127.0.0.1:8080/health
curl -X POST http://127.0.0.1:8080/todos -d '{"title":"Belajar Dit"}'
curl http://127.0.0.1:8080/todos
curl -X POST http://127.0.0.1:8080/todos/1/toggle
curl -X DELETE http://127.0.0.1:8080/todos/1
```
