#!/usr/bin/env python3
"""dit-debug-map.py — Inject DWARF .file/.loc directives per Dit function into assembly.

Usage:
  dit-debug-map.py <source.dt> <input.s> [output.s]
Maps each `_dit_f<id>:` or `dit_f<id>:` label to its exact 1-indexed line in <source.dt>
so lldb/gdb resolves function crashes & breakpoints back to the .dt source line.
"""
import os
import re
import sys

DEF_RE = re.compile(r"^\s*f(\d+)\b")
LBL_RE = re.compile(r"^(_?dit_f(\d+):)\s*$")


def build_line_map(src_path: str) -> dict[int, int]:
    mapping: dict[int, int] = {}
    with open(src_path, "r", encoding="utf-8") as f:
        for lineno, line in enumerate(f, 1):
            m = DEF_RE.match(line)
            if m:
                mapping[int(m.group(1))] = lineno
    return mapping


def annotate_asm(src_path: str, asm_text: str, line_map: dict[int, int]) -> str:
    abs_src = os.path.abspath(src_path).replace("\\", "\\\\").replace('"', '\\"')
    out = [f'    .file 1 "{abs_src}"\n']
    for line in asm_text.splitlines(keepends=True):
        out.append(line)
        m = LBL_RE.match(line.strip())
        if m:
            fid = int(m.group(2))
            if fid in line_map:
                out.append(f"    .loc 1 {line_map[fid]} 0\n")
    return "".join(out)


def main(argv: list[str]) -> int:
    if len(argv) < 2:
        sys.stderr.write("usage: dit-debug-map.py <source.dt> <input.s> [output.s]\n")
        return 2
    src_path = argv[0]
    in_s = argv[1]
    out_s = argv[2] if len(argv) >= 3 else in_s
    line_map = build_line_map(src_path)
    asm_text = open(in_s, "r", encoding="utf-8").read()
    annotated = annotate_asm(src_path, asm_text, line_map)
    with open(out_s, "w", encoding="utf-8") as f:
        f.write(annotated)
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
