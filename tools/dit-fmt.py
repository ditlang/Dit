#!/usr/bin/env python3
"""dit-fmt.py — Canonical formatter for Dit (.dt) files, inspired by gofmt.

Usage:
  dit-fmt.py [--check] [--write] <file.dt> [more.dt ...]
"""
import argparse
import re
import sys

DEF_RE = re.compile(r"^(f\d+)\s+([ibvA-Za-z0-9@>]+)\s+(.+)$")


def format_dit(text: str) -> str:
    out: list[str] = []
    prev_blank = False
    for raw in text.splitlines():
        line = raw.rstrip()
        stripped = line.strip()
        if not stripped:
            if out and not prev_blank:
                out.append("")
                prev_blank = True
            continue
        prev_blank = False
        if stripped.startswith("#"):
            out.append(stripped)
            continue
        m = DEF_RE.match(stripped)
        if m:
            fid, sig, body = m.group(1), m.group(2), m.group(3)
            # Collapse repeated spaces outside double-quoted strings.
            norm_parts: list[str] = []
            in_q = False
            esc = False
            sp = False
            for ch in body:
                if in_q:
                    norm_parts.append(ch)
                    if esc:
                        esc = False
                    elif ch == "\\":
                        esc = True
                    elif ch == '"':
                        in_q = False
                elif ch == '"':
                    in_q = True
                    sp = False
                    norm_parts.append(ch)
                elif ch in (" ", "\t"):
                    if not sp:
                        norm_parts.append(" ")
                        sp = True
                else:
                    sp = False
                    norm_parts.append(ch)
            out.append(f"{fid} {sig} {''.join(norm_parts).strip()}")
        else:
            out.append(stripped)
    while out and out[-1] == "":
        out.pop()
    return "\n".join(out) + ("\n" if out else "")


def main(argv: list[str]) -> int:
    ap = argparse.ArgumentParser(prog="dit-fmt")
    ap.add_argument("--check", action="store_true", help="Exit 1 if any file is not formatted")
    ap.add_argument("--write", "-w", action="store_true", help="Rewrite files in place")
    ap.add_argument("files", nargs="+")
    args = ap.parse_args(argv)

    dirty = 0
    for path in args.files:
        orig = open(path, "r", encoding="utf-8").read()
        fmt = format_dit(orig)
        if orig != fmt:
            dirty += 1
            if args.write:
                with open(path, "w", encoding="utf-8") as f:
                    f.write(fmt)
                print(f"formatted: {path}")
            elif args.check:
                print(f"needs fmt: {path}")
        if not args.write and not args.check:
            sys.stdout.write(fmt)
    return 1 if (args.check and dirty) else 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
