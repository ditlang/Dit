#!/usr/bin/env python3
"""dit-bench-diff.py — Compare two benchmark JSON snapshots and flag regressions.

Expected JSON format: {"metric_name": numeric_value, ...} (lower is better by default).
Exits 0 if no metric regressed beyond --threshold%, 1 if any regression detected.
"""
import argparse
import json
import sys


def main(argv: list[str]) -> int:
    ap = argparse.ArgumentParser(prog="dit-bench-diff")
    ap.add_argument("baseline")
    ap.add_argument("current")
    ap.add_argument("--threshold", type=float, default=15.0, help="Max allowed regression percent (default: 15)")
    args = ap.parse_args(argv)

    base = json.load(open(args.baseline, "r", encoding="utf-8"))
    curr = json.load(open(args.current, "r", encoding="utf-8"))

    regressions = 0
    for key, bval in sorted(base.items()):
        if key not in curr:
            continue
        cval = curr[key]
        if not isinstance(bval, (int, float)) or not isinstance(cval, (int, float)) or bval <= 0:
            continue
        pct = ((cval - bval) / bval) * 100.0
        status = "OK"
        if pct > args.threshold:
            status = "REGRESSION"
            regressions += 1
        elif pct < -args.threshold:
            status = "FASTER"
        print(f"{key:24s} {bval:8.2f} -> {cval:8.2f} ({pct:+6.1f}%) [{status}]")

    if regressions:
        sys.stderr.write(f"bench-diff: {regressions} regression(s) above +{args.threshold:.1f}%\n")
        return 1
    print("bench-diff ok: no regressions detected")
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
