#!/bin/sh
# tools/dit-fuzz-all.sh — Run property-based fuzzing across core std/ modules.
set -eu
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
ITERS=${ITERS:-100}
MAX_STEPS=${MAX_STEPS:-5000}
for spec in \
  "std/matrix.dt:0" \
  "std/rc.dt:0" \
  "std/borrow.dt:0" \
  "std/typed_struct.dt:0" \
  "std/result_ext.dt:0"
do
  file="${spec%%:*}"
  fn="${spec##*:}"
  python3 -B "$ROOT/tools/dit-fuzz.py" "$ROOT/$file" --fn "$fn" --iters "$ITERS" --max-steps "$MAX_STEPS"
done
# freelist pool_new initializes every slot up front; keep iters bounded for fast runs.
python3 -B "$ROOT/tools/dit-fuzz.py" "$ROOT/std/freelist.dt" --fn 0 --iters 20 --max-steps 2500000
echo "fuzz-all ok"
