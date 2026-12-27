#!/usr/bin/env python3
"""dit-tokens.py — Compact byte & estimated token cost analyzer for Dit sources."""
import argparse
import json
import os
import re
import sys

FN_RE = re.compile(r"^f(\d+)\s+\S*>[^\s@]+(?:@([a-zA-Z]+))?\s")


def analyze(path: str) -> dict:
    raw = open(path, "r", encoding="utf-8").read()
    lines = raw.splitlines()
    code_bytes = 0
    fn_count = 0
    effects: set[str] = set()
    for ln in lines:
        s = ln.strip()
        if not s or s.startswith("#"):
            continue
        code_bytes += len(s)
        m = FN_RE.match(s)
        if m:
            fn_count += 1
            for ch in (m.group(2) or ""):
                effects.add(ch)
    total_bytes = len(raw.encode("utf-8"))
    est_tokens = max(1, (total_bytes + 3) // 4)
    return {
        "file": path,
        "bytes": total_bytes,
        "code_bytes": code_bytes,
        "lines": len(lines),
        "functions": fn_count,
        "effects": sorted(effects),
        "est_tokens": est_tokens,
    }


def main(argv: list[str]) -> int:
    ap = argparse.ArgumentParser(prog="dit-tokens")
    ap.add_argument("file")
    ap.add_argument("--json", action="store_true")
    args = ap.parse_args(argv)
    if not os.path.exists(args.file):
        sys.stderr.write(f"dit-tokens: file not found: {args.file}\n")
        return 1
    res = analyze(args.file)
    if args.json:
        print(json.dumps(res))
    else:
        effs = ",".join(res["effects"]) or "pure"
        print(
            f"{res['file']}: {res['bytes']} B ({res['code_bytes']} B code), "
            f"{res['lines']} lines, {res['functions']} fns, effects={effs}, ~{res['est_tokens']} tokens"
        )
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
