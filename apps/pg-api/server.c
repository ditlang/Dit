/*
 * apps/pg-api/server.c — Opt-in PostgreSQL (libpq) host skeleton for Dit --lib APIs.
 * Uses parameterized PQexecParams() (no SQL injection) and honors DATABASE_URL.
 * Build: ./dit ffi apps/pg-api/logic.dt apps/pg-api/server.c build/pg-api -lpq
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <libpq-fe.h>

extern int dit_f0(int method_byte, int path_byte);
extern int dit_f1(int route_id);
extern int dit_f2(int port);

int main(int argc, char **argv) {
    int port = (argc > 1) ? atoi(argv[1]) : 8080;
    if (!dit_f2(port)) {
        fprintf(stderr, "pg-api: invalid port %d\n", port);
        return 1;
    }
    const char *dsn = getenv("DATABASE_URL");
    if (!dsn || !dsn[0]) {
        fprintf(stderr, "pg-api: set DATABASE_URL (e.g. postgres://user:pass@127.0.0.1/db)\n");
        return 1;
    }
    PGconn *conn = PQconnectdb(dsn);
    if (PQstatus(conn) != CONNECTION_OK) {
        fprintf(stderr, "pg-api: connection failed: %s\n", PQerrorMessage(conn));
        PQfinish(conn);
        return 1;
    }
    PGresult *res = PQexecParams(
        conn,
        "SELECT 1;",
        0, NULL, NULL, NULL, NULL, 0
    );
    if (PQresultStatus(res) != PGRES_TUPLES_OK) {
        fprintf(stderr, "pg-api: query failed: %s\n", PQerrorMessage(conn));
        PQclear(res);
        PQfinish(conn);
        return 1;
    }
    int r = dit_f0('G', 'h');
    printf("pg-api ready (route=%d status=%d port=%d db=ok)\n", r, dit_f1(r), port);
    PQclear(res);
    PQfinish(conn);
    return 0;
}
