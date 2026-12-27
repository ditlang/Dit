#!/bin/sh
# dit-trace.sh — Run a Dit program and print clear diagnostic hints on runtime traps / errors.
set -eu
FILE=${1:?usage: dit-trace.sh <file.dt>}
DIT=${DIT:-./build/dit}
SDK=$(xcrun -sdk macosx --show-sdk-path)
mkdir -p build

if ! "$DIT" check "$FILE"; then
    echo "[dit-trace] static check failed (exit 1) in $FILE — fix type/effect/slot error above." >&2
    exit 1
fi
"$DIT" compile "$FILE" > build/trace.s
as -arch arm64 -o build/trace.o build/trace.s
ld -arch arm64 -dead_strip -lSystem -syslibroot "$SDK" -e _main -o build/trace_bin build/trace.o

rc=0
./build/trace_bin || rc=$?
if [ "$rc" -eq 2 ]; then
    echo "[dit-trace] runtime safety trap (exit 2) in $FILE:" >&2
    echo "  possible causes: array/Vec/u8/f64 OOB index, negative H alloc, K div-by-zero, or invalid J op." >&2
    echo "  tip: ./dit build --debug $FILE build/dbg && lldb build/dbg  (or ./dit step $FILE)" >&2
elif [ "$rc" -ne 0 ]; then
    echo "[dit-trace] program exited with non-zero code $rc ($FILE)." >&2
fi
exit "$rc"
