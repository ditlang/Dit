#!/usr/bin/env python3
"""dit-sugar.py — Ergonomic front-end preprocessor for Dit (.dts / .dt).

Zero external dependencies. Lowers human/agent-friendly conveniences into
canonical Dit (.dt) accepted by dit check, dit compile, dit llvm, and ditc:

  - Inline comments: `// ...` and `; ...` (preserves string literals "...")
  - For range loops: `for <slot> in <start>..<end> { <body> }`
  - Array literals:  `let <slot> = [a, b, c]` -> H#n + indexed writes
  - Float64 literal: `f64(<int>.<frac>, <dst_slot>)` -> exact IEEE-754 J ops
"""
import re
import sys

FOR_RE = re.compile(r"\bfor\s+([0-7])\s+in\s+([^\s.]+)\.\.(\S+)\s*\{([^{}]*)\}")
ARR_RE = re.compile(r"\blet\s+([0-7])\s*=\s*\[([^\[\]]*)\]")
F64_RE = re.compile(r"\bf64\(\s*(-?\d+)\.(\d+)\s*,\s*(\d+)\s*\)")


def strip_inline_comments(line: str) -> str:
    if line.lstrip().startswith("#"):
        return line
    out: list[str] = []
    in_str = False
    esc = False
    i = 0
    n = len(line)
    while i < n:
        ch = line[i]
        if in_str:
            out.append(ch)
            if esc:
                esc = False
            elif ch == "\\":
                esc = True
            elif ch == '"':
                in_str = False
            i += 1
            continue
        if ch == '"':
            in_str = True
            out.append(ch)
            i += 1
            continue
        if ch == ";" or (ch == "/" and i + 1 < n and line[i + 1] == "/"):
            break
        out.append(ch)
        i += 1
    return "".join(out).rstrip()


def lower_f64(m: re.Match[str]) -> str:
    whole_s, frac_s, dst_s = m.group(1), m.group(2), m.group(3)
    sign = -1 if whole_s.startswith("-") else 1
    whole = abs(int(whole_s))
    scale = 10 ** len(frac_s)
    num = sign * (whole * scale + int(frac_s))
    dst = int(dst_s)
    tmp = dst + 2
    return (
        f"S J#0 #{num} #0 #{dst} "
        f"S J#0 #{scale} #0 #{tmp} "
        f"J#5 #{dst} #{tmp} #{dst}"
    )


def lower_array(m: re.Match[str]) -> str:
    slot = m.group(1)
    raw_items = [x.strip() for x in m.group(2).split(",") if x.strip()]
    if not raw_items:
        return f"L{slot} H#0"
    parts = [f"L{slot} H#{len(raw_items)}"]
    for idx, item in enumerate(raw_items):
        val = item if item.startswith("#") or item.isdigit() else item
        if val.isdigit() or (val.startswith("-") and val[1:].isdigit()):
            val = f"#{val}"
        parts.append(f"[ + {slot} #{idx} {val}")
    return "S " * (len(parts) - 1) + " ".join(parts)


def lower_for(m: re.Match[str]) -> str:
    slot, start, end, body = m.group(1), m.group(2), m.group(3), m.group(4).strip()
    if start.isdigit() or (start.startswith("-") and start[1:].isdigit()):
        start = f"#{start}"
    if end.isdigit() or (end.startswith("-") and end[1:].isdigit()):
        end = f"#{end}"
    return f"S L{slot} {start} W < {slot} {end} S {body} L{slot} + {slot} #1"


def desugar(source: str) -> str:
    lines: list[str] = []
    for raw in source.splitlines():
        line = strip_inline_comments(raw)
        if not line.strip() or line.lstrip().startswith("#"):
            lines.append(line)
            continue
        prev = None
        while prev != line:
            prev = line
            line = F64_RE.sub(lower_f64, line)
            line = ARR_RE.sub(lower_array, line)
            line = FOR_RE.sub(lower_for, line)
        lines.append(line)
    return "\n".join(lines) + "\n"


def main(argv: list[str]) -> int:
    if len(argv) != 2:
        sys.stderr.write("usage: dit-sugar.py <file.dts|file.dt>\n")
        return 2
    with open(argv[1], "r", encoding="utf-8") as f:
        src = f.read()
    sys.stdout.write(desugar(src))
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv))
