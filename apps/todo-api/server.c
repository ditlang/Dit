/*
 * apps/todo-api/server.c — Cross-platform HTTP/1.1 + SQLite host for Dit Todo API.
 * Calls pure Dit functions (dit_f0..dit_f3) compiled with `./dit build --lib` or `./dit llvm --lib`.
 * Persistence uses parameterized SQLite3 queries (no SQL injection).
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sqlite3.h>

#ifdef _WIN32
  #include <winsock2.h>
  #include <ws2tcpip.h>
  #pragma comment(lib, "ws2_32.lib")
  typedef SOCKET sock_t;
  #define SOCK_CLOSE closesocket
#else
  #include <unistd.h>
  #include <arpa/inet.h>
  #include <netinet/in.h>
  #include <sys/socket.h>
  typedef int sock_t;
  #define SOCK_CLOSE close
  #define INVALID_SOCKET (-1)
#endif

/* Pure Dit library functions (compiled with --lib) */
extern int dit_f0(int method_byte, int path_byte);
extern int dit_f1(int route_id);
extern int dit_f2(int ascii_byte);
extern int dit_f3(int done_flag);

static void send_json(sock_t cfd, int status, const char *body) {
    const char *reason = (status == 201) ? "Created" : (status == 404) ? "Not Found" : (status == 400) ? "Bad Request" : "OK";
    char hdr[256];
    int blen = (int)strlen(body);
    int hlen = snprintf(hdr, sizeof(hdr),
        "HTTP/1.1 %d %s\r\n"
        "Content-Type: application/json\r\n"
        "Connection: close\r\n"
        "Content-Length: %d\r\n\r\n",
        status, reason, blen);
    send(cfd, hdr, hlen, 0);
    send(cfd, body, blen, 0);
}

static size_t json_escape(const char *src, char *dst, size_t dst_sz) {
    size_t j = 0;
    for (size_t i = 0; src && src[i] && j + 2 < dst_sz; i++) {
        unsigned char c = (unsigned char)src[i];
        if (c == '"' || c == '\\') {
            dst[j++] = '\\';
            dst[j++] = (char)c;
        } else if (c < 0x20) {
            dst[j++] = ' ';
        } else {
            dst[j++] = (char)c;
        }
    }
    dst[j] = '\0';
    return j;
}

static int parse_path_id(const char *path) {
    /* Expects /todos/<id> or /todos/<id>/toggle */
    if (strncmp(path, "/todos/", 7) != 0) return -1;
    const char *p = path + 7;
    if (*p == '\0') return -1;
    int id = 0;
    int digits = 0;
    while (*p && *p != '/' && *p != ' ') {
        int d = dit_f2((unsigned char)*p);
        if (d < 0) return -1;
        id = id * 10 + d;
        digits++;
        p++;
    }
    return digits > 0 ? id : -1;
}

static void extract_title(const char *body, char *out, size_t out_sz) {
    out[0] = '\0';
    if (!body) return;
    /* Accepts JSON {"title":"..."} or plain text body */
    const char *k = strstr(body, "\"title\"");
    if (k) {
        const char *colon = strchr(k, ':');
        if (colon) {
            const char *q1 = strchr(colon, '"');
            if (q1) {
                q1++;
                size_t j = 0;
                while (q1[j] && q1[j] != '"' && j + 1 < out_sz) {
                    if (q1[j] == '\\' && q1[j + 1]) q1++;
                    out[j] = q1[j];
                    j++;
                }
                out[j] = '\0';
                return;
            }
        }
    }
    size_t len = strlen(body);
    while (len > 0 && (body[len - 1] == '\r' || body[len - 1] == '\n' || body[len - 1] == ' ')) len--;
    if (len >= out_sz) len = out_sz - 1;
    memcpy(out, body, len);
    out[len] = '\0';
}

static int init_db(sqlite3 *db) {
    const char *sql =
        "CREATE TABLE IF NOT EXISTS todos ("
        "  id INTEGER PRIMARY KEY AUTOINCREMENT,"
        "  title TEXT NOT NULL,"
        "  done INTEGER NOT NULL DEFAULT 0"
        ");";
    return sqlite3_exec(db, sql, NULL, NULL, NULL);
}

static void handle_client(sock_t cfd, sqlite3 *db) {
    char buf[4096];
    int n = 0;
    int expected = -1;
    while (n < (int)sizeof(buf) - 1) {
        int r = (int)recv(cfd, buf + n, sizeof(buf) - 1 - n, 0);
        if (r <= 0) break;
        n += r;
        buf[n] = '\0';
        char *sep = strstr(buf, "\r\n\r\n");
        if (sep) {
            if (expected < 0) {
                expected = 0;
                const char *cl = strstr(buf, "Content-Length:");
                if (!cl) cl = strstr(buf, "content-length:");
                if (cl && cl < sep) expected = atoi(cl + 15);
            }
            int body_got = n - (int)((sep + 4) - buf);
            if (body_got >= expected) break;
        }
    }
    if (n <= 0) return;

    char method[16] = {0}, path[256] = {0};
    if (sscanf(buf, "%15s %255s", method, path) != 2) {
        send_json(cfd, 400, "{\"error\":\"bad_request\"}\n");
        return;
    }

    int mbyte = (strcmp(method, "PATCH") == 0) ? 'T' : (unsigned char)method[0];
    if (strcmp(method, "POST") == 0 && strstr(path, "/toggle") != NULL) mbyte = 'T';
    int pbyte = (strlen(path) > 1) ? (unsigned char)path[1] : 0;

    int route = dit_f0(mbyte, pbyte);
    int status = dit_f1(route);

    if (route == 5) {
        send_json(cfd, status, "{\"status\":\"ok\",\"engine\":\"dit+sqlite\"}\n");
        return;
    }

    if (route == 1) {
        /* GET /todos */
        sqlite3_stmt *stmt = NULL;
        if (sqlite3_prepare_v2(db, "SELECT id, title, done FROM todos ORDER BY id ASC;", -1, &stmt, NULL) != SQLITE_OK) {
            send_json(cfd, 500, "{\"error\":\"db_error\"}\n");
            return;
        }
        char out[8192];
        size_t pos = 0;
        out[pos++] = '[';
        int first = 1;
        while (sqlite3_step(stmt) == SQLITE_ROW && pos + 320 < sizeof(out)) {
            int id = sqlite3_column_int(stmt, 0);
            const char *title = (const char *)sqlite3_column_text(stmt, 1);
            int done = sqlite3_column_int(stmt, 2);
            char esc[256];
            json_escape(title, esc, sizeof(esc));
            pos += snprintf(out + pos, sizeof(out) - pos,
                "%s{\"id\":%d,\"title\":\"%s\",\"done\":%s}",
                first ? "" : ",", id, esc, done ? "true" : "false");
            first = 0;
        }
        sqlite3_finalize(stmt);
        out[pos++] = ']';
        out[pos++] = '\n';
        out[pos] = '\0';
        send_json(cfd, status, out);
        return;
    }

    if (route == 2) {
        /* POST /todos */
        char *body = strstr(buf, "\r\n\r\n");
        body = body ? body + 4 : NULL;
        char title[200];
        extract_title(body, title, sizeof(title));
        if (title[0] == '\0') {
            send_json(cfd, 400, "{\"error\":\"title_required\"}\n");
            return;
        }
        sqlite3_stmt *stmt = NULL;
        if (sqlite3_prepare_v2(db, "INSERT INTO todos (title, done) VALUES (?1, 0);", -1, &stmt, NULL) != SQLITE_OK) {
            send_json(cfd, 500, "{\"error\":\"db_error\"}\n");
            return;
        }
        sqlite3_bind_text(stmt, 1, title, -1, SQLITE_TRANSIENT);
        int rc = sqlite3_step(stmt);
        sqlite3_finalize(stmt);
        if (rc != SQLITE_DONE) {
            send_json(cfd, 500, "{\"error\":\"insert_failed\"}\n");
            return;
        }
        int id = (int)sqlite3_last_insert_rowid(db);
        char esc[256], resp[384];
        json_escape(title, esc, sizeof(esc));
        snprintf(resp, sizeof(resp), "{\"id\":%d,\"title\":\"%s\",\"done\":false}\n", id, esc);
        send_json(cfd, status, resp);
        return;
    }

    if (route == 3) {
        /* POST /todos/<id>/toggle or PATCH /todos/<id> */
        int id = parse_path_id(path);
        if (id < 0) {
            send_json(cfd, 400, "{\"error\":\"invalid_id\"}\n");
            return;
        }
        sqlite3_stmt *stmt = NULL;
        if (sqlite3_prepare_v2(db, "SELECT done FROM todos WHERE id = ?1;", -1, &stmt, NULL) != SQLITE_OK) {
            send_json(cfd, 500, "{\"error\":\"db_error\"}\n");
            return;
        }
        sqlite3_bind_int(stmt, 1, id);
        if (sqlite3_step(stmt) != SQLITE_ROW) {
            sqlite3_finalize(stmt);
            send_json(cfd, 404, "{\"error\":\"not_found\"}\n");
            return;
        }
        int cur_done = sqlite3_column_int(stmt, 0);
        sqlite3_finalize(stmt);

        int next_done = dit_f3(cur_done);
        if (sqlite3_prepare_v2(db, "UPDATE todos SET done = ?1 WHERE id = ?2;", -1, &stmt, NULL) != SQLITE_OK) {
            send_json(cfd, 500, "{\"error\":\"db_error\"}\n");
            return;
        }
        sqlite3_bind_int(stmt, 1, next_done);
        sqlite3_bind_int(stmt, 2, id);
        sqlite3_step(stmt);
        sqlite3_finalize(stmt);

        char resp[128];
        snprintf(resp, sizeof(resp), "{\"id\":%d,\"done\":%s}\n", id, next_done ? "true" : "false");
        send_json(cfd, status, resp);
        return;
    }

    if (route == 4) {
        /* DELETE /todos/<id> */
        int id = parse_path_id(path);
        if (id < 0) {
            send_json(cfd, 400, "{\"error\":\"invalid_id\"}\n");
            return;
        }
        sqlite3_stmt *stmt = NULL;
        if (sqlite3_prepare_v2(db, "DELETE FROM todos WHERE id = ?1;", -1, &stmt, NULL) != SQLITE_OK) {
            send_json(cfd, 500, "{\"error\":\"db_error\"}\n");
            return;
        }
        sqlite3_bind_int(stmt, 1, id);
        sqlite3_step(stmt);
        sqlite3_finalize(stmt);
        if (sqlite3_changes(db) == 0) {
            send_json(cfd, 404, "{\"error\":\"not_found\"}\n");
            return;
        }
        char resp[96];
        snprintf(resp, sizeof(resp), "{\"deleted\":%d}\n", id);
        send_json(cfd, status, resp);
        return;
    }

    send_json(cfd, 404, "{\"error\":\"not_found\"}\n");
}

int main(int argc, char **argv) {
    int port = (argc > 1) ? atoi(argv[1]) : 8080;
    const char *db_path = getenv("TODO_DB");
    if (!db_path || !db_path[0]) db_path = "todos.db";

#ifdef _WIN32
    WSADATA wsa;
    if (WSAStartup(MAKEWORD(2, 2), &wsa) != 0) return 1;
#endif

    sqlite3 *db = NULL;
    if (sqlite3_open(db_path, &db) != SQLITE_OK) {
        fprintf(stderr, "todo-api: failed to open sqlite db '%s'\n", db_path);
        return 1;
    }
    if (init_db(db) != SQLITE_OK) {
        fprintf(stderr, "todo-api: failed to initialize schema\n");
        sqlite3_close(db);
        return 1;
    }

    sock_t sfd = socket(AF_INET, SOCK_STREAM, 0);
    if (sfd == INVALID_SOCKET) {
        fprintf(stderr, "todo-api: socket() failed\n");
        sqlite3_close(db);
        return 1;
    }
    int yes = 1;
    setsockopt(sfd, SOL_SOCKET, SO_REUSEADDR, (const char *)&yes, sizeof(yes));

    struct sockaddr_in addr;
    memset(&addr, 0, sizeof(addr));
    addr.sin_family = AF_INET;
    addr.sin_addr.s_addr = htonl(INADDR_LOOPBACK);
    addr.sin_port = htons((unsigned short)port);

    if (bind(sfd, (struct sockaddr *)&addr, sizeof(addr)) != 0 || listen(sfd, 16) != 0) {
        fprintf(stderr, "todo-api: bind/listen on 127.0.0.1:%d failed\n", port);
        SOCK_CLOSE(sfd);
        sqlite3_close(db);
        return 1;
    }

    fprintf(stdout, "todo-api listening on http://127.0.0.1:%d (db=%s)\n", port, db_path);
    fflush(stdout);

    for (;;) {
        sock_t cfd = accept(sfd, NULL, NULL);
        if (cfd == INVALID_SOCKET) continue;
        handle_client(cfd, db);
        SOCK_CLOSE(cfd);
    }

    SOCK_CLOSE(sfd);
    sqlite3_close(db);
#ifdef _WIN32
    WSACleanup();
#endif
    return 0;
}
