#!/bin/sh
# tools/dit-release-check.sh — Reproducible release gate (no GitHub Actions required).
set -eu
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

echo "=== 1. Build native bootstrap ==="
make -C "$ROOT"

echo "=== 2. Fixed-point self-hosting (stage1.ll == stage2.ll) ==="
"$ROOT/build/dit" llvm "$ROOT/compiler/ditc.dt" > "$TMP/stage0.ll"
diff -u "$ROOT/compiler/ditc.ll" "$TMP/stage0.ll"
clang -O2 -Wno-override-module -x ir "$TMP/stage0.ll" -o "$TMP/ditc0"
"$TMP/ditc0" < "$ROOT/compiler/ditc.dt" > "$TMP/stage1.ll"
clang -O2 -Wno-override-module -x ir "$TMP/stage1.ll" -o "$TMP/ditc1"
"$TMP/ditc1" < "$ROOT/compiler/ditc.dt" > "$TMP/stage2.ll"
diff -u "$TMP/stage1.ll" "$TMP/stage2.ll"
echo "fixed-point OK"

echo "=== 3. Backend parity ==="
sh "$ROOT/tests/run_parity.sh"

echo "=== 4. Cross-OS assembly parity ==="
sh "$ROOT/tools/dit-check-cross.sh"

echo "=== 5. SHA-256 artifact checksums ==="
if command -v shasum >/dev/null 2>&1; then
    shasum -a 256 "$ROOT/build/dit" "$ROOT/build/dit-watch" "$ROOT/compiler/ditc.ll"
elif command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$ROOT/build/dit" "$ROOT/build/dit-watch" "$ROOT/compiler/ditc.ll"
fi
echo "release-check OK"
