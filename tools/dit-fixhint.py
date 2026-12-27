#!/usr/bin/env python3
"""dit-fixhint.py — Enriches `dit check --json` errors with actionable AI-agent repair hints."""
import json
import os
import re
import subprocess
import sys

DIT = os.environ.get("DIT", os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "build", "dit"))


def suggest_fix(err: str, line_text: str) -> str:
    m = re.search(r"missing required effect @([iftnm])", err)
    if m:
        eff = m.group(1)
        return f"Add '{eff}' to the function effect tag after '>ret' (for example '@{eff}')."
    if "use after move" in err:
        return "Re-assign the slot with L<slot> <expr> before reading it again, or remove the earlier M<slot>."
    if "return type mismatch" in err:
        return "Match the body expression type to the declared '>ret' type (use 'v' for void P/p/L/W/[, 'i' for i32, 'b' for comparisons)."
    if "operand type mismatch" in err:
        return "Ensure operator arguments match expected types (comparisons require 'i', '~'/'W' conditions require 'b')."
    if "slot" in err and "bound" in err:
        return "Use local slots 0..7 only. Store extra values on the heap with H / [ / ]."
    if "invalid effect" in err:
        return "Valid effect tags are @i (stdio), @f (fs), @t (clock), @n (net/kqueue), and @m (threads/atomics)."
    if "syntax error" in err:
        return "Check prefix arity (S=2, L=2, W=2, ~=3, J=4, U=4, o=3, m=3) and ensure comments start with '#'."
    return "Run './dit guide' or './dit trace <file.dt>' for opcode signatures and diagnostics."


def main(argv: list[str]) -> int:
    if len(argv) != 1:
        sys.stderr.write("usage: dit-fixhint.py <file.dt>\n")
        return 2
    path = argv[0]
    if not os.path.exists(path):
        print(json.dumps({"ok": False, "error": "file not found", "file": path}))
        return 1
    lines = open(path, "r", encoding="utf-8").read().splitlines()
    proc = subprocess.run([DIT, "check", "--json", path], capture_output=True, text=True)
    raw = (proc.stdout or proc.stderr).strip()
    try:
        data = json.loads(raw)
    except json.JSONDecodeError:
        print(json.dumps({"ok": False, "raw": raw, "suggested_fix": "Verify compiler binary with 'make'."}))
        return proc.returncode or 1

    if data.get("ok"):
        print(json.dumps({**data, "file": path, "suggested_fix": None}))
        return 0

    err_msg = data.get("error", "")
    lineno = int(data.get("line") or 0)
    src_line = lines[lineno - 1] if 1 <= lineno <= len(lines) else ""
    out = {
        **data,
        "file": path,
        "source_line": src_line,
        "suggested_fix": suggest_fix(err_msg, src_line),
    }
    print(json.dumps(out))
    return proc.returncode or 1


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
