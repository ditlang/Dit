#!/bin/sh
# Cross-target LLVM IR compilation helper for Dit (.dt) programs.
# Emits a relocatable object file (.o) or WebAssembly object (.wasm) via clang.
set -eu

list_targets() {
    cat <<'EOF'
Built-in target presets (or pass any raw LLVM target triple):
  linux-x86_64     x86_64-unknown-linux-gnu      (.o)
  linux-arm64      aarch64-unknown-linux-gnu     (.o)
  linux-armv7      armv7-unknown-linux-gnueabihf (.o)
  linux-riscv64    riscv64-unknown-linux-gnu     (.o)
  macos-arm64      arm64-apple-darwin            (.o)
  macos-x86_64     x86_64-apple-darwin           (.o)
  windows-x86_64   x86_64-pc-windows-msvc        (.obj)
  windows-mingw    x86_64-w64-mingw32            (.o)
  windows-arm64    aarch64-pc-windows-msvc       (.obj)
  android-arm64    aarch64-linux-android24       (.o)
  freebsd-x86_64   x86_64-unknown-freebsd        (.o)
  wasm32           wasm32-unknown-unknown        (.wasm)
  wasi             wasm32-unknown-wasi           (.wasm)
EOF
}

usage() {
    echo "usage: dit-cross.sh <target|--list> <file.dt> [output]" >&2
    list_targets >&2
    exit 1
}

if [ "${1:-}" = "--list" ] || [ "${1:-}" = "list" ]; then
    list_targets
    exit 0
fi

[ $# -ge 2 ] || usage
[ $# -le 3 ] || usage

TARGET=$1
FILE=$2
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
DIT=${DIT:-"$ROOT/build/dit"}
DITC=${DITC:-"$ROOT/build/ditc"}
CLANG=${CLANG:-clang}

case "$TARGET" in
    wasm32)
        TRIPLE="wasm32-unknown-unknown"
        EXT=".wasm"
        ;;
    wasi|wasm32-wasi)
        TRIPLE="wasm32-unknown-wasi"
        EXT=".wasm"
        ;;
    linux-arm64|linux-aarch64)
        TRIPLE="aarch64-unknown-linux-gnu"
        EXT=".o"
        ;;
    linux-armv7|linux-arm32|armv7-linux)
        TRIPLE="armv7-unknown-linux-gnueabihf"
        EXT=".o"
        ;;
    linux-x86_64|linux-amd64)
        TRIPLE="x86_64-unknown-linux-gnu"
        EXT=".o"
        ;;
    linux-riscv64|riscv64-linux)
        TRIPLE="riscv64-unknown-linux-gnu"
        EXT=".o"
        ;;
    macos-arm64|darwin-arm64)
        TRIPLE="arm64-apple-darwin"
        EXT=".o"
        ;;
    macos-x86_64|darwin-x86_64)
        TRIPLE="x86_64-apple-darwin"
        EXT=".o"
        ;;
    windows-x86_64|win64)
        TRIPLE="x86_64-pc-windows-msvc"
        EXT=".obj"
        ;;
    windows-mingw|mingw64)
        TRIPLE="x86_64-w64-mingw32"
        EXT=".o"
        ;;
    windows-arm64|win-arm64)
        TRIPLE="aarch64-pc-windows-msvc"
        EXT=".obj"
        ;;
    android-arm64)
        TRIPLE="aarch64-linux-android24"
        EXT=".o"
        ;;
    freebsd-x86_64)
        TRIPLE="x86_64-unknown-freebsd"
        EXT=".o"
        ;;
    wasm32*)
        TRIPLE=$TARGET
        EXT=".wasm"
        ;;
    *)
        TRIPLE=$TARGET
        EXT=".o"
        ;;
esac

if [ $# -eq 3 ]; then
    OUT=$3
else
    base=$(basename "$FILE" .dt)
    OUT="${base}-${TARGET}${EXT}"
fi

if [ ! -f "$FILE" ]; then
    echo "dit-cross: input file not found: $FILE" >&2
    exit 1
fi

if [ ! -x "$DIT" ] && [ ! -x "$DITC" ]; then
    echo "dit-cross: dit compiler not found or not executable: $DIT (run 'make' or build compiler/ditc.ll)" >&2
    exit 1
fi

if ! command -v "$CLANG" >/dev/null 2>&1; then
    echo "dit-cross: clang not found: $CLANG (set CLANG=... to a suitable LLVM clang)" >&2
    exit 1
fi

OUT_DIR=$(dirname "$OUT")
mkdir -p "$OUT_DIR"

TMP_LL=$(mktemp "${TMPDIR:-/tmp}/dit-cross.XXXXXX")
TMP_ERR=$(mktemp "${TMPDIR:-/tmp}/dit-cross-err.XXXXXX")
trap 'rm -f "$TMP_LL" "$TMP_ERR"' EXIT HUP INT TERM

if [ -x "$DIT" ]; then
    if ! "$DIT" llvm "$FILE" > "$TMP_LL"; then
        echo "dit-cross: failed to generate LLVM IR for $FILE" >&2
        exit 1
    fi
elif [ -x "$DITC" ]; then
    if ! sed '/^[[:space:]]*#/d' "$FILE" | "$DITC" > "$TMP_LL"; then
        echo "dit-cross: ditc failed to generate LLVM IR for $FILE" >&2
        exit 1
    fi
else
    echo "dit-cross: neither $DIT nor $DITC found (run 'make' or build compiler/ditc.ll)" >&2
    exit 1
fi

if ! "$CLANG" -O3 --target="$TRIPLE" -x ir -c "$TMP_LL" -o "$OUT" 2>"$TMP_ERR"; then
    cat "$TMP_ERR" >&2
    if grep -q "No available targets are compatible with triple" "$TMP_ERR"; then
        echo "dit-cross: target '$TRIPLE' is not supported by $CLANG" >&2
        echo "dit-cross: check available targets with: $CLANG -print-targets" >&2
        case "$TRIPLE" in
            wasm32*|riscv*)
                echo "dit-cross: hint: Apple clang omits $TRIPLE; install Homebrew LLVM (CLANG=/opt/homebrew/opt/llvm/bin/clang)" >&2
                ;;
        esac
    else
        echo "dit-cross: compilation failed for target '$TRIPLE'" >&2
    fi
    rm -f "$OUT"
    exit 1
fi

# Surface non-fatal warnings only if they aren't the expected module triple override.
if grep -vqE "overriding the module target triple|-Woverride-module|^1 warning generated\.$" "$TMP_ERR" 2>/dev/null; then
    cat "$TMP_ERR" >&2
fi

echo "dit-cross: wrote $OUT ($TRIPLE)"
