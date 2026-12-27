#!/usr/bin/env python3
"""dit-context.py — Token-budgeted AI-agent context packer for Dit files."""
import argparse
import os
import re
import sys

FN_SIG_RE = re.compile(r"^(f\d+\s+\S*>[^\s]+)")
IMP_RE = re.compile(r"^u\s+(\S+)")
TEST_RE = re.compile(r"^t\d+\s")


def est_tokens(text: str) -> int:
    # Conservative ~4 chars/token heuristic for compact ASCII code
    return max(1, (len(text) + 3) // 4)


def pack_context(path: str, budget: int) -> str:
    base = os.path.dirname(os.path.abspath(path))
    raw_lines = open(path, "r", encoding="utf-8").read().splitlines()
    imports: list[str] = []
    dep_sigs: list[str] = []
    fn_lines: list[str] = []
    tests: list[str] = []

    for raw in raw_lines:
        line = raw.strip()
        if not line or line.startswith("#"):
            continue
        im = IMP_RE.match(line)
        if im:
            imports.append(line)
            dep = os.path.join(base, im.group(1))
            if not os.path.exists(dep):
                dep = im.group(1)
            if os.path.exists(dep):
                sigs = []
                for dl in open(dep, "r", encoding="utf-8").read().splitlines():
                    sm = FN_SIG_RE.match(dl.strip())
                    if sm:
                        sigs.append(sm.group(1))
                if sigs:
                    dep_sigs.append(f"  {im.group(1)}: " + ", ".join(sigs))
            continue
        if TEST_RE.match(line):
            tests.append(line)
        elif line.startswith("f"):
            fn_lines.append(line)

    sections = [
        f"# Dit Context: {path}",
        "## Functions\n" + ("\n".join(fn_lines) or "(none)"),
    ]
    if imports:
        sections.append("## Imports\n" + "\n".join(imports))
    if dep_sigs:
        sections.append("## Dependency Signatures\n" + "\n".join(dep_sigs))
    if tests:
        sections.append("## Tests\n" + "\n".join(tests))

    out_parts: list[str] = []
    used = 0
    truncated = False
    for sec in sections:
        cost = est_tokens(sec)
        if used + cost <= budget or not out_parts:
            out_parts.append(sec)
            used += cost
        else:
            truncated = True
    body = "\n\n".join(out_parts)
    if truncated:
        body += f"\n\n# truncated to stay within ~{budget} token budget"
    footer = f"\n\n# est_tokens={est_tokens(body)} budget={budget}\n"
    return body + footer


def main(argv: list[str]) -> int:
    ap = argparse.ArgumentParser(prog="dit-context")
    ap.add_argument("file")
    ap.add_argument("--budget", type=int, default=500, help="Approximate token budget (default: 500)")
    args = ap.parse_args(argv)
    if not os.path.exists(args.file):
        sys.stderr.write(f"dit-context: file not found: {args.file}\n")
        return 1
    sys.stdout.write(pack_context(args.file, max(32, args.budget)))
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
