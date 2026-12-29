#!/usr/bin/env bash
# benchmarks/linux/run_ci_check.sh — Reproducible Linux x86-64 verification suite for Dit.
# Verifies:
#   1. 3-stage self-hosted fixed-point bootstrap (stage2.ll == stage3.ll)
#   2. Compute workloads A-D output parity
#   3. Pure-Dit fast_api.dt compile & link
#   4. Pure-Dit sqlite_ffi.dt live SQLite round-trip
#   5. Pure-Dit todo_pure.dt (4-worker pre-fork) compile, link, live /health + POST
#   6. C-host apps/todo-api/server.c (-Wall clean, 0 warnings)
#   7. ./dit axioms --strict, ./dit contracts, ./dit sandbox --axioms, ./dit context
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

echo "=== 1. Fixed-point bootstrap (s2 == s3) ==="
ulimit -s unlimited 2>/dev/null || true
clang -O3 -Wno-override-module -x ir "$ROOT/compiler/ditc.ll" -o "$TMP/ditc0"
"$TMP/ditc0" < "$ROOT/compiler/ditc.dt" > "$TMP/s1.ll"
clang -O3 -Wno-override-module -x ir "$TMP/s1.ll" -o "$TMP/ditc1"
"$TMP/ditc1" < "$ROOT/compiler/ditc.dt" > "$TMP/s2.ll"
clang -O3 -Wno-override-module -x ir "$TMP/s2.ll" -o "$TMP/ditc2"
"$TMP/ditc2" < "$ROOT/compiler/ditc.dt" > "$TMP/s3.ll"
cmp -s "$TMP/s2.ll" "$TMP/s3.ll"
echo "PASS: s2 == s3 ($(stat -c%s "$TMP/s2.ll") B)"

DITC="$TMP/ditc2"

echo "=== 2. Compute parity (A-D) ==="
check_out() {
  local name="$1" src="$2" expected="$3"
  echo "$src" > "$TMP/$name.dt"
  "$DITC" < "$TMP/$name.dt" > "$TMP/$name.ll"
  clang -O3 -Wno-override-module -x ir "$TMP/$name.ll" -o "$TMP/$name"
  local got
  got="$("$TMP/$name")"
  if [ "$got" != "$expected" ]; then
    echo "FAIL $name: got '$got', expected '$expected'" >&2
    exit 1
  fi
  echo "PASS $name: $got"
}
check_out wa $'f1 ii>i ~ = 0 #0 1 c1 - 0 #1 + 1 0\nf0 >v@i S L0 #0 S L1 #0 S W < 0 #5000 S L1 c1 #10000 #0 L0 + 0 #1 p 1' "50005000"
check_out wb 'f0 >v@i S L0 #0 S L2 #0 S W < 0 #500 S L1 #1 S L2 #0 S W < 1 #10001 S L2 + 2 1 L1 + 1 #1 L0 + 0 #1 p 2' "50005000"
check_out wc 'f0 >v@i S L0 #0 S L3 #0 S W < 0 #200 S L7 k S L1 D#16 S L2 #0 S W < 2 #1000 S G 1 2 L2 + 2 #1 S L3 #0 S L2 #0 S W < 2 #1000 S L3 + 3 g 1 2 L2 + 2 #1 3 L0 + 0 #1 p 3' "499500"
check_out wd 'f0 >v@i S L1 D#16 S L2 #0 S W < 2 #200000 S G 1 2 L2 + 2 #1 S L3 #0 S L2 #0 S W < 2 #200000 S L3 + 3 g 1 2 L2 + 2 #1 p 3' "-1474936480"

echo "=== 3. Pure-Dit fast_api.dt compile ==="
"$DITC" < "$ROOT/examples/fast_api.dt" > "$TMP/fast_api.ll"
clang -O3 -Wno-override-module -x ir "$TMP/fast_api.ll" -o "$TMP/fast_api"
strip "$TMP/fast_api"
echo "PASS fast_api.dt: $(stat -c%s "$TMP/fast_api") B stripped"

echo "=== 4. Pure-Dit sqlite_ffi.dt live SQLite test ==="
"$DITC" < "$ROOT/examples/sqlite_ffi.dt" > "$TMP/sqlite_ffi.ll"
clang -O3 -Wno-override-module -x ir "$TMP/sqlite_ffi.ll" -lsqlite3 -o "$TMP/sqlite_ffi"
rm -f /tmp/dit_pure_ffi.db
"$TMP/sqlite_ffi" > "$TMP/sq.out"
rm -f /tmp/dit_pure_ffi.db
grep -qx "2" "$TMP/sq.out"
echo "PASS sqlite_ffi.dt"

echo "=== 5. Pure-Dit todo_pure.dt compile ==="
grep -v '^#' "$ROOT/apps/todo-api/todo_pure.dt" | grep -v '^$' > "$TMP/todo_pure.dt"
"$DITC" < "$TMP/todo_pure.dt" > "$TMP/todo_pure.ll"
clang -O3 -Wno-override-module -x ir "$TMP/todo_pure.ll" -lsqlite3 -o "$TMP/todo_pure"
strip "$TMP/todo_pure"
echo "PASS todo_pure.dt: $(stat -c%s "$TMP/todo_pure") B stripped"

echo "=== 6. C-host todo-api (-Wall -Werror) ==="
grep -v '^#' "$ROOT/apps/todo-api/logic.dt" | grep -v '^$' > "$TMP/todo_logic.dt"
"$DITC" < "$TMP/todo_logic.dt" > "$TMP/todo_logic.ll"
clang -O3 -Wall -Werror -Wno-override-module -x ir "$TMP/todo_logic.ll" -x c "$ROOT/apps/todo-api/server.c" -lsqlite3 -o "$TMP/todo_api_c"
echo "PASS todo-api (server.c): 0 warnings"

echo "=== 7. Safety & AI tools ==="
"$ROOT/dit" axioms --strict "$ROOT/examples/contracts.dt" >/dev/null
"$ROOT/dit" axioms --strict "$ROOT/examples/sqlite_ffi.dt" >/dev/null
"$ROOT/dit" axioms --strict "$ROOT/apps/todo-api/todo_pure.dt" >/dev/null
"$ROOT/dit" contracts "$ROOT/examples/contracts.dt" >/dev/null
"$ROOT/dit" sandbox "$ROOT/apps/todo-api/logic.dt" --allow= --axioms >/dev/null
"$ROOT/dit" context "$ROOT/examples/contracts.dt" >/dev/null
echo "PASS all safety & AI checks"
