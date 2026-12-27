#!/bin/sh
# tools/install.sh — Cross-OS installer for Dit (no GitHub Actions required).
# macOS ARM64: builds native build/dit + build/dit-watch via make (as/ld).
# Linux / other: compiles portable self-hosted compiler/ditc.ll via clang -O3.
set -eu

PREFIX="${PREFIX:-/usr/local/bin}"
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
OS=$(uname -s)
ARCH=$(uname -m)

echo "Installing Dit (0.13.0-alpha) on $OS/$ARCH -> $PREFIX"
if [ "$OS" = "Darwin" ] && [ "$ARCH" = "arm64" ]; then
    make -C "$ROOT"
    install -d "$PREFIX"
    install -m 0755 "$ROOT/build/dit" "$PREFIX/dit-bin"
    install -m 0755 "$ROOT/build/dit-watch" "$PREFIX/dit-watch"
    echo "Installed native dit-bin and dit-watch to $PREFIX"
    echo "Tip: run '$ROOT/dit new api my-api' to scaffold an API project."
elif command -v clang >/dev/null 2>&1; then
    mkdir -p "$ROOT/build"
    clang -O3 -Wno-override-module -x ir "$ROOT/compiler/ditc.ll" -o "$ROOT/build/ditc"
    install -d "$PREFIX"
    install -m 0755 "$ROOT/build/ditc" "$PREFIX/ditc"
    echo "Installed portable self-hosted ditc to $PREFIX/ditc"
    echo "Tip: run '$ROOT/dit new api my-api' (uses ditc + clang automatically on $OS/$ARCH)."
else
    echo "error: clang is required to bootstrap compiler/ditc.ll on $OS/$ARCH" >&2
    exit 1
fi
