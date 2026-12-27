#!/bin/sh
# tools/dit-embedded.sh — Freestanding no_std compiler driver for MCUs (RP2040/STM32/ESP32-C3/C6).
# Usage:
#   sh tools/dit-embedded.sh <thumbv6m|thumbv7em|rv32imc|host> <file.dt> <out.o> [--sram 16|32|64]
set -eu

if [ "$#" -lt 3 ]; then
    echo "usage: dit-embedded.sh <thumbv6m|thumbv7em|rv32imc|host> <file.dt> <out.o> [--sram 16|32|64]" >&2
    exit 2
fi

TARGET="$1"
SRC="$2"
OUT="$3"
shift 3

SRAM_KB=16
while [ "$#" -gt 0 ]; do
    case "$1" in
        --sram) SRAM_KB="${2:?--sram requires KB value}"; shift 2 ;;
        *) echo "unknown option: $1" >&2; exit 2 ;;
    esac
done

case "$SRAM_KB" in
    16) SLOTS=4096 ;;
    32) SLOTS=8192 ;;
    64) SLOTS=16384 ;;
    *) echo "error: --sram must be 16, 32, or 64 (KB)" >&2; exit 2 ;;
esac

ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
mkdir -p "$ROOT/build"

# Ensure portable ditc exists (or use native dit llvm on macOS ARM64)
DIT_IR="$ROOT/build/emb_user.ll"
if [ "$(uname -s)" = "Darwin" ] && [ "$(uname -m)" = "arm64" ] && [ -x "$ROOT/build/dit" ]; then
    "$ROOT/build/dit" llvm "$SRC" > "$DIT_IR"
else
    DITC="$ROOT/build/ditc"
    if [ ! -x "$DITC" ]; then
        clang -O3 -Wno-override-module -x ir "$ROOT/compiler/ditc.ll" -o "$DITC"
    fi
    sed '/^[[:space:]]*#/d' "$SRC" | "$DITC" > "$DIT_IR"
fi

# Extract only user @dit_f* definitions from the emitted LLVM IR (drop OS/libc runtime & @main).
USER_FNS="$ROOT/build/emb_fns.ll"
awk '
  /^define i32 @dit_f[0-9]+/ { keep=1 }
  keep { print }
  keep && /^\}/ { keep=0; print "" }
' "$DIT_IR" > "$USER_FNS"

# Combine with freestanding no_std runtime (static SRAM arena + volatile MMIO + IRQ hook).
NOSTD_LL="$ROOT/build/emb_nostd.ll"
sed "s/4096/$SLOTS/g" "$ROOT/compiler/dit_nostd.ll" > "$NOSTD_LL"
cat "$USER_FNS" >> "$NOSTD_LL"

case "$TARGET" in
    thumbv6m)  TRIPLE="thumbv6m-none-eabi" ;;
    thumbv7em) TRIPLE="thumbv7em-none-eabihf" ;;
    rv32imc)   TRIPLE="riscv32-unknown-elf" ;;
    host)      TRIPLE="" ;;
    *) echo "error: unsupported target '$TARGET' (use thumbv6m, thumbv7em, rv32imc, or host)" >&2; exit 2 ;;
esac

if [ -n "$TRIPLE" ]; then
    clang --target="$TRIPLE" -ffreestanding -nostdlib -Os -Wno-override-module -c -x ir "$NOSTD_LL" -o "$OUT"
    echo "built no_std object ($TARGET, ${SRAM_KB}KB SRAM, linker: compiler/targets/${TARGET}.ld): $OUT"
else
    clang -ffreestanding -nostdlib -Os -Wno-override-module -c -x ir "$NOSTD_LL" -o "$OUT"
    echo "built no_std object (host, ${SRAM_KB}KB SRAM): $OUT"
fi
