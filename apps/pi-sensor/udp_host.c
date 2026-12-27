/*
 * apps/pi-sensor/udp_host.c — Tiny cross-platform UDP telemetry + ms timer host.
 * Links against pure-Dit functions (dit_f1 sensor_mv, dit_f2 fan_duty_pm)
 * compiled via `./dit build --lib apps/pi-sensor/sensor.dt` or `./dit ffi`.
 *
 * Build:
 *   ./dit ffi apps/pi-sensor/sensor.dt apps/pi-sensor/udp_host.c build/pi_udp
 * Usage:
 *   pi_udp --dry-run <count> <interval_ms>
 *   pi_udp <host> <port> [count] [interval_ms]
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#ifdef _WIN32
#define WIN32_LEAN_AND_MEAN
#include <winsock2.h>
#include <ws2tcpip.h>
#include <windows.h>
#pragma comment(lib, "ws2_32.lib")
typedef SOCKET sock_t;
#define SOCK_INVALID INVALID_SOCKET
#define sock_close(s) closesocket(s)
static void sleep_ms(int ms) {
    if (ms > 0) Sleep((DWORD)ms);
}
#else
#include <netdb.h>
#include <sys/socket.h>
#include <sys/types.h>
#include <time.h>
#include <unistd.h>
typedef int sock_t;
#define SOCK_INVALID (-1)
#define sock_close(s) close(s)
static void sleep_ms(int ms) {
    if (ms <= 0) return;
    struct timespec ts;
    ts.tv_sec = ms / 1000;
    ts.tv_nsec = (long)(ms % 1000) * 1000000L;
    nanosleep(&ts, NULL);
}
#endif

extern int dit_f1(int raw12, int vref_mv);
extern int dit_f2(int temp_c, int warn_c, int max_c);

static int format_telemetry(char *buf, size_t cap, int raw12, int vref_mv,
                            int temp_c, int warn_c, int max_c) {
    int mv = dit_f1(raw12, vref_mv);
    int duty = dit_f2(temp_c, warn_c, max_c);
    return snprintf(buf, cap, "mv=%d duty=%d", mv, duty);
}

static int parse_nonneg(const char *s, int *out) {
    char *end = NULL;
    long v = strtol(s, &end, 10);
    if (!s[0] || (end && *end != '\0') || v < 0 || v > 2147483647L) return -1;
    *out = (int)v;
    return 0;
}

static int send_udp_loop(const char *host, const char *port, int count, int interval_ms) {
#ifdef _WIN32
    WSADATA wsa;
    if (WSAStartup(MAKEWORD(2, 2), &wsa) != 0) {
        fprintf(stderr, "udp_host: WSAStartup failed\n");
        return 1;
    }
#endif
    struct addrinfo hints;
    struct addrinfo *res = NULL;
    memset(&hints, 0, sizeof(hints));
    hints.ai_family = AF_UNSPEC;
    hints.ai_socktype = SOCK_DGRAM;

    int gai = getaddrinfo(host, port, &hints, &res);
    if (gai != 0 || !res) {
        fprintf(stderr, "udp_host: resolve %s:%s failed: %s\n", host, port, gai_strerror(gai));
#ifdef _WIN32
        WSACleanup();
#endif
        return 1;
    }

    sock_t fd = SOCK_INVALID;
    struct addrinfo *ai = NULL;
    for (ai = res; ai != NULL; ai = ai->ai_next) {
        fd = socket(ai->ai_family, ai->ai_socktype, ai->ai_protocol);
        if (fd != SOCK_INVALID) break;
    }
    if (fd == SOCK_INVALID || !ai) {
        fprintf(stderr, "udp_host: socket() failed\n");
        freeaddrinfo(res);
#ifdef _WIN32
        WSACleanup();
#endif
        return 1;
    }

    int rc = 0;
    for (int i = 0; i < count; i++) {
        char line[64];
        int n = format_telemetry(line, sizeof(line), 2048, 3300, 50, 40, 80);
        if (n < 0 || (size_t)n >= sizeof(line)) {
            rc = 1;
            break;
        }
        int sent = (int)sendto(fd, line, (size_t)n, 0, ai->ai_addr, (socklen_t)ai->ai_addrlen);
        if (sent != n) {
            fprintf(stderr, "udp_host: sendto failed\n");
            rc = 1;
            break;
        }
        printf("%s\n", line);
        if (i + 1 < count) sleep_ms(interval_ms);
    }

    sock_close(fd);
    freeaddrinfo(res);
#ifdef _WIN32
    WSACleanup();
#endif
    return rc;
}

int main(int argc, char **argv) {
    if (argc >= 2 && strcmp(argv[1], "--dry-run") == 0) {
        if (argc != 4) {
            fprintf(stderr, "usage: %s --dry-run <count> <interval_ms>\n", argv[0]);
            return 2;
        }
        int count = 0, interval_ms = 0;
        if (parse_nonneg(argv[2], &count) != 0 || parse_nonneg(argv[3], &interval_ms) != 0) {
            fprintf(stderr, "udp_host: count and interval_ms must be non-negative integers\n");
            return 2;
        }
        for (int i = 0; i < count; i++) {
            char line[64];
            int n = format_telemetry(line, sizeof(line), 2048, 3300, 50, 40, 80);
            if (n < 0 || (size_t)n >= sizeof(line)) return 1;
            printf("%s\n", line);
            if (i + 1 < count) sleep_ms(interval_ms);
        }
        return 0;
    }

    if (argc < 3 || argc > 5) {
        fprintf(stderr, "usage: %s --dry-run <count> <interval_ms>\n"
                        "       %s <host> <port> [count] [interval_ms]\n",
                argv[0], argv[0]);
        return 2;
    }
    int port_num = 0, count = 1, interval_ms = 1000;
    if (parse_nonneg(argv[2], &port_num) != 0 || port_num < 1 || port_num > 65535) {
        fprintf(stderr, "udp_host: port must be 1..65535\n");
        return 2;
    }
    if (argc >= 4 && parse_nonneg(argv[3], &count) != 0) {
        fprintf(stderr, "udp_host: count must be a non-negative integer\n");
        return 2;
    }
    if (argc >= 5 && parse_nonneg(argv[4], &interval_ms) != 0) {
        fprintf(stderr, "udp_host: interval_ms must be a non-negative integer\n");
        return 2;
    }
    return send_udp_loop(argv[1], argv[2], count, interval_ms);
}
