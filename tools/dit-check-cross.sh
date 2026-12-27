#!/bin/sh
# dit-check-cross.sh — Verify cross-OS compilation (LLVM IR + Linux epoll AArch64/x86_64 runtimes).
set -eu
DIT=${DIT:-./build/dit}
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

echo 'f0 ii>i + 0 1' > "$TMP/mod.dt"
"$DIT" llvm --lib "$TMP/mod.dt" > "$TMP/mod.ll"

clang --target=aarch64-linux-gnu -O2 -Wno-override-module -c "$TMP/mod.ll" -o "$TMP/mod_a64.o"
clang --target=x86_64-linux-gnu -O2 -Wno-override-module -c "$TMP/mod.ll" -o "$TMP/mod_x64.o"
clang --target=aarch64-linux-gnu -c compiler/ditc-linux-epoll-arm64.s -o "$TMP/ep_a64.o"
clang --target=x86_64-linux-gnu -c compiler/ditc-linux-epoll-x86_64.s -o "$TMP/ep_x64.o"

echo "cross-parity ok: aarch64-linux-gnu + x86_64-linux-gnu + epoll runtimes assembled cleanly."
