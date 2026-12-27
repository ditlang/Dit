#!/usr/bin/env python3
"""dit-doc.py — Generate concise API docs from .dt comments & signatures (like go doc).

Usage:
  dit-doc.py <file.dt>
"""
import re
import sys

DEF_RE = re.compile(r"^\s*(f\d+)\s+([ibvA-Za-z0-9@>]+)\s+")


def main(argv: list[str]) -> int:
    if len(argv) < 1:
        sys.stderr.write("usage: dit-doc.py <file.dt>\n")
        return 2
    path = argv[0]
    comments: list[str] = []
    header_done = False
    print(f"# {path}\n")
    with open(path, "r", encoding="utf-8") as f:
        for raw in f:
            s = raw.strip()
            if not s:
                if not header_done and comments:
                    for c in comments:
                        print(c)
                    print()
                    header_done = True
                comments = []
                continue
            if s.startswith("#"):
                comments.append(s[1:].lstrip())
                continue
            m = DEF_RE.match(s)
            if m:
                header_done = True
                fid, sig = m.group(1), m.group(2)
                doc = " ".join(comments) if comments else ""
                if doc:
                    print(f"- `{fid} {sig}` — {doc}")
                else:
                    print(f"- `{fid} {sig}`")
                comments = []
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
