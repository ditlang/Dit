# apps/pg-api (Opt-in PostgreSQL `libpq` Example)

Demonstrates Dit's **Lean Core, Opt-in Enterprise** pattern: PostgreSQL (`libpq`) is linked **only** when a project uses it via `./dit ffi`.

```sh
./dit check apps/pg-api/logic.dt
./dit ffi apps/pg-api/logic.dt apps/pg-api/server.c build/pg-api -lpq
DATABASE_URL="postgres://user:pass@127.0.0.1/mydb" ./build/pg-api 8080
```

> **Note:** Runtime execution requires a running PostgreSQL server and `libpq` dev headers (`brew install libpq` on macOS, `apt install libpq-dev` on Debian/Ubuntu).
