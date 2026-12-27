#!/usr/bin/env python3
"""dit-bundle.py — Inline local `u <path> [+offset]` imports into one self-contained .dt file."""
import argparse
import os
import re
import sys

IMP_RE = re.compile(r"^u\s+(\S+)(?:\s+\+(\d+))?$")
FN_DEF_RE = re.compile(r"^f(\d+)(\s+.+)$")
CALL_RE = re.compile(r"\bc(\d+)\b")


def bundle_file(path: str, offset: int, seen: set[tuple[str, int]], out_lines: list[str]) -> None:
    real = os.path.realpath(path)
    key = (real, offset)
    if key in seen:
        return
    seen.add(key)
    base = os.path.dirname(real)
    with open(real, "r", encoding="utf-8") as f:
        for raw in f:
            line = raw.strip()
            if not line or line.startswith("#"):
                continue
            im = IMP_RE.match(line)
            if im:
                dep_path = os.path.join(base, im.group(1))
                if not os.path.exists(dep_path):
                    dep_path = im.group(1)
                dep_off = offset + int(im.group(2) or 0)
                bundle_file(dep_path, dep_off, seen, out_lines)
                continue
            fm = FN_DEF_RE.match(line)
            if fm:
                fid = int(fm.group(1)) + offset
                rest = fm.group(2)
                if offset:
                    rest = CALL_RE.sub(lambda m: f"c{int(m.group(1)) + offset}", rest)
                out_lines.append(f"f{fid}{rest}")
                continue
            out_lines.append(line)


def main(argv: list[str]) -> int:
    ap = argparse.ArgumentParser(prog="dit-bundle")
    ap.add_argument("entry")
    ap.add_argument("output", nargs="?", default=None)
    args = ap.parse_args(argv)
    if not os.path.exists(args.entry):
        sys.stderr.write(f"dit-bundle: file not found: {args.entry}\n")
        return 1
    out_lines: list[str] = [f"# Bundled by dit-bundle from {args.entry}"]
    bundle_file(args.entry, 0, set(), out_lines)
    text = "\n".join(out_lines) + "\n"
    if args.output:
        with open(args.output, "w", encoding="utf-8") as f:
            f.write(text)
        print(f"bundled -> {args.output} ({len(out_lines) - 1} lines)")
    else:
        sys.stdout.write(text)
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
