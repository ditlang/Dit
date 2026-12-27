/*
 * apps/http-client/client.c — Lightweight cross-platform HTTP/HTTPS client via libcurl.
 * Calls pure Dit logic (dit_f0 classify_scheme, dit_f1 status_class, dit_f2 is_ok_status).
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <curl/curl.h>

extern int dit_f0(int b0, int b4);
extern int dit_f1(int code);
extern int dit_f2(int code);

static size_t write_cb(void *ptr, size_t size, size_t nmemb, void *stream) {
    return fwrite(ptr, size, nmemb, (FILE *)stream);
}

int main(int argc, char **argv) {
    if (argc < 2) {
        fprintf(stderr, "usage: http-client <http://...|https://...>\n");
        return 2;
    }
    const char *url = argv[1];
    size_t len = strlen(url);
    int b0 = len > 0 ? (unsigned char)url[0] : 0;
    int b4 = len > 4 ? (unsigned char)url[4] : 0;
    int scheme = dit_f0(b0, b4);
    if (scheme == 0) {
        fprintf(stderr, "http-client: unsupported URL scheme (only http:// and https://)\n");
        return 2;
    }

    curl_global_init(CURL_GLOBAL_DEFAULT);
    CURL *c = curl_easy_init();
    if (!c) {
        curl_global_cleanup();
        return 1;
    }
    curl_easy_setopt(c, CURLOPT_URL, url);
    curl_easy_setopt(c, CURLOPT_FOLLOWLOCATION, 1L);
    curl_easy_setopt(c, CURLOPT_TIMEOUT, 15L);
    curl_easy_setopt(c, CURLOPT_WRITEFUNCTION, write_cb);
    curl_easy_setopt(c, CURLOPT_WRITEDATA, stdout);

    CURLcode res = curl_easy_perform(c);
    long code = 0;
    curl_easy_getinfo(c, CURLINFO_RESPONSE_CODE, &code);
    curl_easy_cleanup(c);
    curl_global_cleanup();

    if (res != CURLE_OK) {
        fprintf(stderr, "http-client: %s\n", curl_easy_strerror(res));
        return 1;
    }
    int ok = dit_f2((int)code);
    fprintf(stderr, "[dit-http] scheme=%s status=%ld class=%dxx ok=%d\n",
            scheme == 2 ? "https" : "http", code, dit_f1((int)code), ok);
    return ok ? 0 : 1;
}
