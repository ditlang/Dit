#!/usr/bin/env python3
"""dit-sugar.py — Ergonomic front-end preprocessor for Dit (.dts / .dt).

Zero external dependencies. Lowers human/agent-friendly conveniences into
canonical Dit (.dt) accepted by dit check, dit compile, dit llvm, and ditc:

  - Inline comments: `// ...` and `; ...` (preserves string literals "...")
  - For range loops: `for <slot> in <start>..<end> { <body> }` (supports 0..7 and $08..$31)
  - Array literals:  `let <slot> = [a, b, c]` -> H#n + indexed writes (supports 0..7 and $08..$31)
  - If / else:       `if <cond> { <then> } else { <else> }` -> `~ <cond> <then> <else>`
  - Scalar let:      `let <slot> = <expr>` -> `L<slot> <expr>`
  - Named let:       `let <name> = <expr>` (auto-maps to free slots 4..7, then $08..$31)
  - Float64 literal: `f64(<int>.<frac>, <dst_slot>)` -> exact IEEE-754 J ops
"""
import re
import sys

SLOT_PAT = r"(?:[0-7]|\$(?:0[89]|[12][0-9]|3[01]))"
FOR_RE = re.compile(rf"\bfor\s+({SLOT_PAT})\s+in\s+([^\s.]+)\.\.(\S+)\s*\{{([^{{}}]*)\}}")
ARR_RE = re.compile(rf"\blet\s+({SLOT_PAT})\s*=\s*\[([^\[\]]*)\]")
IF_RE = re.compile(r"\bif\s+([^\{]+?)\s*\{([^{}]*)\}\s*else\s*\{([^{}]*)\}")
LET_SCALAR_RE = re.compile(rf"\blet\s+({SLOT_PAT})\s*=\s*([^\s\[;][^\n;]*?)(?=\s*(?:\bS\b|$))")
NAMED_LET_RE = re.compile(r"\blet\s+([a-zA-Z_][a-zA-Z0-9_]*)\s*=\s*([^;\n]+?)(?=\s*(?:\bS\b|$))")
F64_RE = re.compile(r"\bf64\(\s*(-?\d+)\.(\d+)\s*,\s*(\d+)\s*\)")


def fmt_slot(idx: int) -> str:
    return str(idx) if idx <= 7 else f"${idx:02d}"


def num_lit(tok: str) -> str:
    if tok.isdigit() or (tok.startswith("-") and tok[1:].isdigit()):
        return f"#{tok}"
    return tok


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


def lower_if(m: re.Match[str]) -> str:
    cond, then_b, else_b = m.group(1).strip(), m.group(2).strip(), m.group(3).strip()
    return f"~ {cond} {then_b} {else_b}"


def lower_let_scalar(m: re.Match[str]) -> str:
    slot, expr = m.group(1), num_lit(m.group(2).strip())
    return f"L{slot} {expr}"


def lower_named_lets(line: str) -> str:
    if not re.search(r"\blet\s+[a-zA-Z_]", line):
        return line
    names: dict[str, str] = {}
    next_slot = 4  # Keep parameter slots 0..3 untouched; spills into $08..$31 automatically.

    def repl_named(m: re.Match[str]) -> str:
        nonlocal next_slot
        name = m.group(1)
        expr = m.group(2).strip()
        if name not in names:
            if next_slot > 31:
                raise ValueError("dit-sugar: exceeded 32 local slots (0..7 + $08..$31)")
            names[name] = fmt_slot(next_slot)
            next_slot += 1
        # Replace previously bound names inside RHS
        for k, s in names.items():
            expr = re.sub(rf"\b{re.escape(k)}\b", s, expr)
        expr = num_lit(expr)
        return f"L{names[name]} {expr}"

    out = NAMED_LET_RE.sub(repl_named, line)
    for k, s in names.items():
        # Replace remaining references outside double-quoted strings.
        parts = re.split(r'("(?:\\.|[^"\\])*")', out)
        for i in range(0, len(parts), 2):
            parts[i] = re.sub(rf"\b{re.escape(k)}\b", s, parts[i])
        out = "".join(parts)
    return out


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
            line = IF_RE.sub(lower_if, line)
            line = lower_named_lets(line)
            line = LET_SCALAR_RE.sub(lower_let_scalar, line)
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
