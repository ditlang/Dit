#!/bin/sh
# tools/dit-test-targets.sh — Multi-architecture cross-compile & optional runtime test runner.
# Never claims unrun executions: reports PASS, SKIP (missing toolchain/runtime), or FAIL.
set -eu

ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
SRC="${1:-$ROOT/examples/math.dt}"
CLANG="${CLANG:-clang}"
if [ -x /opt/homebrew/opt/llvm/bin/clang ] && [ "$CLANG" = "clang" ]; then
    CLANG=/opt/homebrew/opt/llvm/bin/clang
fi

echo "=== Dit multi-target check ==="
echo "source: $SRC"
echo "clang:  $CLANG"

TMP=$(mktemp -d "${TMPDIR:-/tmp}/dit-targets.XXXXXX")
trap 'rm -rf "$TMP"' EXIT HUP INT TERM

pass=0
skip=0
fail=0

for t in \
    linux-x86_64 \
    linux-arm64 \
    linux-armv7 \
    linux-riscv64 \
    macos-arm64 \
    macos-x86_64 \
    windows-x86_64 \
    windows-mingw \
    windows-arm64 \
    android-arm64 \
    freebsd-x86_64 \
    wasm32 \
    wasi
do
    out="$TMP/${t}.o"
    if err=$(CLANG="$CLANG" sh "$ROOT/tools/dit-cross.sh" "$t" "$SRC" "$out" 2>&1); then
        sz=$(wc -c < "$out" | tr -d ' ')
        echo "  PASS  $t (${sz} B)"
        pass=$((pass + 1))
    elif echo "$err" | grep -q "not supported by"; then
        echo "  SKIP  $t (backend missing in $CLANG)"
        skip=$((skip + 1))
    else
        echo "  FAIL  $t"
        echo "$err" | sed 's/^/        /'
        fail=$((fail + 1))
    fi
done

echo "---"
echo "cross-compile: $pass PASS, $skip SKIP, $fail FAIL"

# Optional real Linux runtime check via Docker (if daemon is running)
if command -v docker >/dev/null 2>&1 && docker info >/dev/null 2>&1; then
    echo "=== Docker Linux runtime check (aarch64) ==="
    if docker run --rm --platform linux/arm64 -v "$ROOT:/src:ro" alpine:3.20 sh -c '
        apk add --no-cache clang musl-dev >/dev/null 2>&1 &&
        clang -O3 -Wno-override-module -x ir /src/compiler/ditc.ll -o /tmp/ditc &&
        printf "f0 >v@i p + #19 #23\n" | /tmp/ditc > /tmp/t.ll &&
        clang -O3 -Wno-override-module -x ir /tmp/t.ll -o /tmp/t &&
        test "$(/tmp/t)" = "42"
    '; then
        echo "  PASS  docker linux/arm64 runtime (ditc.ll -> 42)"
    else
        echo "  FAIL  docker linux/arm64 runtime"
        fail=$((fail + 1))
    fi
else
    echo "  SKIP  docker linux runtime (Docker daemon not running)"
fi

# Optional WASI runtime check via wasmtime
if command -v wasmtime >/dev/null 2>&1 && [ -f "$TMP/wasi.o" ]; then
    echo "  INFO  wasmtime found; link $TMP/wasi.o with wasi-sdk to run"
else
    echo "  SKIP  wasmtime runtime (wasmtime not installed)"
fi

[ "$fail" -eq 0 ]
