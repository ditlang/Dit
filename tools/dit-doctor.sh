#!/bin/sh
# tools/dit-doctor.sh — Environment diagnostics for Dit (POSIX sh, zero Python).
set -eu

ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
OS=$(uname -s)
ARCH=$(uname -m)

ok_count=0
warn_count=0
miss_count=0

ok() {
    ok_count=$((ok_count + 1))
    printf '[OK]   %-22s %s\n' "$1" "$2"
}

warn() {
    warn_count=$((warn_count + 1))
    printf '[WARN] %-22s %s\n' "$1" "$2"
}

miss() {
    miss_count=$((miss_count + 1))
    printf '[MISS] %-22s %s\n' "$1" "$2"
}

has_header() {
    hdr="$1"
    for dir in /usr/include /usr/local/include /opt/homebrew/include; do
        [ -f "$dir/$hdr" ] && return 0
    done
    if command -v xcrun >/dev/null 2>&1; then
        sdk=$(xcrun --show-sdk-path 2>/dev/null || true)
        [ -n "$sdk" ] && [ -f "$sdk/usr/include/$hdr" ] && return 0
    fi
    return 1
}

check_target() {
    label="$1"
    pattern="$2"
    if printf '%s\n' "$targets" | grep -qE "$pattern"; then
        ok "backend $label" "available"
    else
        warn "backend $label" "not in clang -print-targets"
    fi
}

echo "Dit Doctor ($ROOT)"
echo ""

# 1. Host OS / arch
ok "platform" "$OS / $ARCH"

# 2. Core binaries
if [ -x "$ROOT/build/dit" ]; then
    ver=$("$ROOT/build/dit" version 2>/dev/null | head -n 1 || true)
    ok "build/dit" "${ver:-present}"
else
    miss "build/dit" "missing (run: make)"
fi

if [ -x "$ROOT/build/dit-watch" ]; then
    ok "build/dit-watch" "present"
else
    warn "build/dit-watch" "missing (run: make)"
fi

# 3. Compiler IR artifacts
if [ -f "$ROOT/compiler/ditc.ll" ]; then
    ok "compiler/ditc.ll" "present"
else
    miss "compiler/ditc.ll" "missing"
fi

if [ -f "$ROOT/compiler/dit_nostd.ll" ]; then
    ok "compiler/dit_nostd.ll" "present"
else
    warn "compiler/dit_nostd.ll" "missing"
fi

# 4. Clang & backends
if command -v clang >/dev/null 2>&1; then
    cver=$(clang --version 2>/dev/null | head -n 1 || true)
    ok "clang" "${cver:-present}"
    targets=$(clang -print-targets 2>/dev/null || true)
    check_target "aarch64" '^[[:space:]]*aarch64([[:space:]]|$)'
    check_target "x86_64"  '^[[:space:]]*x86[-_]64([[:space:]]|$)'
    check_target "armv7"   '^[[:space:]]*(armv7|arm)([[:space:]]|$)'
    check_target "riscv"   '^[[:space:]]*riscv(32|64)?([[:space:]]|$)'
    check_target "wasm32"  '^[[:space:]]*wasm32([[:space:]]|$)'
else
    miss "clang" "not found in PATH"
fi

# 5. Optional native libraries
if command -v pkg-config >/dev/null 2>&1 && pkg-config --exists sqlite3 2>/dev/null; then
    ok "sqlite3" "found via pkg-config ($(pkg-config --modversion sqlite3 2>/dev/null || echo unknown))"
elif has_header "sqlite3.h"; then
    ok "sqlite3" "header found (sqlite3.h)"
else
    warn "sqlite3" "not found (optional)"
fi

if command -v pg_config >/dev/null 2>&1; then
    ok "libpq" "found via pg_config ($(pg_config --version 2>/dev/null || echo unknown))"
elif command -v pkg-config >/dev/null 2>&1 && pkg-config --exists libpq 2>/dev/null; then
    ok "libpq" "found via pkg-config ($(pkg-config --modversion libpq 2>/dev/null || echo unknown))"
elif has_header "libpq-fe.h" || has_header "postgresql/libpq-fe.h"; then
    ok "libpq" "header found (libpq-fe.h)"
else
    warn "libpq" "not found (optional)"
fi

if command -v curl-config >/dev/null 2>&1; then
    ok "libcurl" "found via curl-config ($(curl-config --version 2>/dev/null || echo unknown))"
elif command -v pkg-config >/dev/null 2>&1 && pkg-config --exists libcurl 2>/dev/null; then
    ok "libcurl" "found via pkg-config ($(pkg-config --modversion libcurl 2>/dev/null || echo unknown))"
elif has_header "curl/curl.h"; then
    ok "libcurl" "header found (curl/curl.h)"
else
    warn "libcurl" "not found (optional)"
fi

# 6. Optional runtimes
for rt in docker wasmtime python3; do
    if command -v "$rt" >/dev/null 2>&1; then
        rver=$("$rt" --version 2>/dev/null | head -n 1 || true)
        ok "$rt" "${rver:-present}"
    else
        warn "$rt" "not found (optional)"
    fi
done

# 7. Pure-Dit tools count
dt_count=0
for f in "$ROOT"/tools/dit-*.dt; do
    [ -f "$f" ] && dt_count=$((dt_count + 1))
done
if [ "$dt_count" -gt 0 ]; then
    ok "pure-Dit tools" "$dt_count in tools/dit-*.dt"
else
    warn "pure-Dit tools" "none found in tools/dit-*.dt"
fi

echo ""
echo "Summary: $ok_count ok, $warn_count warning(s), $miss_count missing"
if [ "$miss_count" -gt 0 ]; then
    exit 1
fi
