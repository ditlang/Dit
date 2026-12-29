#!/usr/bin/env python3
"""dit-axioms.py — Trusted-boundary (FFI/effects) and lightweight contract auditor for Dit.

Inspired by explicit axiom reporting and function contracts in Rattle.
Supports backwards-compatible comment annotations placed directly above `f<id>`:
  # @total                 — Assert function is pure (no @eff), no `W` loop, no direct self-recursion
  # @req <slot> <op> <val> — Precondition checked against inline t<id> assertions (e.g. # @req 0 >= 0)
  # @ens <op> <val>        — Postcondition on return value checked against t<id> (e.g. # @ens >= 0)
  # @ffi <name>            — Declare an external trusted C/FFI axiom

Also auto-detects sibling `.c` host drivers referencing `dit_f*` and reports their
non-standard `#include <...>` headers (e.g. sqlite3.h, curl/curl.h) as trusted axioms.

Exit codes:
  0 — Audit OK (no violations)
  1 — File / usage error
  4 — Contract or @total violation (with --strict)
"""
import argparse
import json
import os
import re
import sys
from typing import Any

FN_RE = re.compile(r"^f(\d+)\s+(\S*)>([^\s@]+)(?:@([a-zA-Z]+))?\s+(.*)$")
IMP_RE = re.compile(r"^u\s+(\S+)")
TEST_RE = re.compile(r"^t(\d+)\s+(\d+)(?:\s+(.*))?$")
REQ_RE = re.compile(r"^#\s*@req\s+(\d+)\s*(>=|<=|==|!=|>|<)\s*(-?\d+)\s*$")
ENS_RE = re.compile(r"^#\s*@ens\s*(>=|<=|==|!=|>|<)\s*(-?\d+)\s*$")
TOTAL_RE = re.compile(r"^#\s*@total\b")
FFI_RE = re.compile(r"^#\s*@ffi\s+(\S+)")
C_EXT_RE = re.compile(r"\bextern\b[^;\n]*\bdit_f(\d+)\b")
C_INC_RE = re.compile(r'^\s*#\s*include\s*[<"]([^>"]+)[>"]', re.MULTILINE)

STD_C_HEADERS = {
    "stdio.h", "stdlib.h", "string.h", "stdint.h", "stddef.h", "stdbool.h",
    "signal.h", "unistd.h", "errno.h", "math.h", "limits.h", "time.h",
    "sys/time.h", "sys/socket.h", "sys/types.h", "arpa/inet.h", "netinet/in.h",
    "netinet/tcp.h", "netdb.h", "fcntl.h", "winsock2.h", "ws2tcpip.h",
}

OPS = {
    ">=": lambda a, b: a >= b,
    "<=": lambda a, b: a <= b,
    "==": lambda a, b: a == b,
    "!=": lambda a, b: a != b,
    ">": lambda a, b: a > b,
    "<": lambda a, b: a < b,
}


def strip_strings(expr: str) -> str:
    out: list[str] = []
    i = 0
    in_str = False
    while i < len(expr):
        ch = expr[i]
        if in_str:
            if ch == "\\":
                i += 2
                continue
            if ch == '"':
                in_str = False
        else:
            if ch == '"':
                in_str = True
            else:
                out.append(ch)
        i += 1
    return "".join(out)


def has_while_loop(body: str) -> bool:
    code = strip_strings(body)
    return bool(re.search(r"(?:^|\s)W(?:\s|$|[<>=!])", code))


def has_direct_recursion(body: str, fid: int) -> bool:
    code = strip_strings(body)
    return bool(re.search(rf"(?:^|\s)c{fid}(?:\s|$)", code))


def extract_callees(body: str) -> set[int]:
    code = strip_strings(body)
    return {int(m.group(1)) for m in re.finditer(r"(?:^|\s)c(\d+)(?:\s|$)", code)}


def has_cycle_from(start: int, graph: dict[int, set[int]]) -> list[int] | None:
    """Return a cycle path starting/ending at `start` if `start` can reach itself."""
    stack: list[tuple[int, list[int]]] = [(n, [start, n]) for n in sorted(graph.get(start, ()))]
    visited: set[int] = set()
    while stack:
        cur, path = stack.pop()
        if cur == start:
            return path
        if cur in visited:
            continue
        visited.add(cur)
        for nxt in sorted(graph.get(cur, ())):
            stack.append((nxt, path + [nxt]))
    return None


def has_loop_alloc_leak(body: str) -> bool:
    """Heuristic: returns True if H/D allocation appears inside a W loop without arena scope `k`."""
    code = strip_strings(body)
    wm = re.search(r"(?:^|\s)W(?:\s|$|[<>=!])", code)
    if not wm:
        return False
    after_w = code[wm.end():]
    has_alloc = bool(re.search(r"(?:^|\s)[HD](?:\s|#|$)", after_w))
    has_scope = bool(re.search(r"(?:^|\s)k(?:\s|$)", after_w))
    return has_alloc and not has_scope


def scan_sibling_c_hosts(dt_path: str) -> list[dict[str, Any]]:
    directory = os.path.dirname(os.path.realpath(dt_path))
    hosts: list[dict[str, Any]] = []
    if not os.path.isdir(directory):
        return hosts
    for entry in sorted(os.listdir(directory)):
        if not entry.endswith(".c"):
            continue
        c_path = os.path.join(directory, entry)
        try:
            text = open(c_path, "r", encoding="utf-8", errors="replace").read()
        except OSError:
            continue
        exports = sorted({int(m.group(1)) for m in C_EXT_RE.finditer(text)})
        if not exports:
            continue
        includes = [
            inc for inc in C_INC_RE.findall(text)
            if inc not in STD_C_HEADERS
        ]
        hosts.append({
            "file": entry,
            "calls_dit_fns": [f"f{fid}" for fid in exports],
            "external_libs": sorted(set(includes)),
        })
    return hosts


def parse_file(path: str, seen: set[str] | None = None) -> dict[str, Any]:
    if seen is None:
        seen = set()
    real = os.path.realpath(path)
    if real in seen:
        return {"functions": [], "tests": [], "effects": set(), "ffi": [], "imports": []}
    seen.add(real)
    base = os.path.dirname(real)

    functions: list[dict[str, Any]] = []
    tests: list[dict[str, Any]] = []
    effects: set[str] = set()
    ffi: list[dict[str, Any]] = []
    imports: list[str] = []

    pending_total = False
    pending_reqs: list[dict[str, Any]] = []
    pending_ens: list[dict[str, Any]] = []

    with open(real, "r", encoding="utf-8") as f:
        for lineno, raw in enumerate(f, 1):
            line = raw.strip()
            if not line:
                continue
            if line.startswith("#"):
                if TOTAL_RE.match(line):
                    pending_total = True
                elif (rm := REQ_RE.match(line)):
                    pending_reqs.append({"slot": int(rm.group(1)), "op": rm.group(2), "val": int(rm.group(3)), "line": lineno})
                elif (em := ENS_RE.match(line)):
                    pending_ens.append({"op": em.group(1), "val": int(em.group(2)), "line": lineno})
                elif (fm := FFI_RE.match(line)):
                    ffi.append({"file": os.path.basename(real), "symbol": fm.group(1), "line": lineno})
                continue

            im = IMP_RE.match(line)
            if im:
                dep = os.path.join(base, im.group(1))
                if not os.path.exists(dep):
                    dep = im.group(1)
                imports.append(im.group(1))
                if os.path.exists(dep):
                    sub = parse_file(dep, seen)
                    functions.extend(sub["functions"])
                    tests.extend(sub["tests"])
                    effects |= sub["effects"]
                    ffi.extend(sub["ffi"])
                pending_total = False
                pending_reqs = []
                pending_ens = []
                continue

            if line.startswith("X "):
                parts = line.split()
                if len(parts) >= 2:
                    entry: dict[str, Any] = {"file": os.path.basename(real), "symbol": parts[1], "line": lineno}
                    if len(parts) >= 3:
                        entry["sig"] = parts[2]
                    ffi.append(entry)
                continue

            tm = TEST_RE.match(line)
            if tm:
                tid = int(tm.group(1))
                tfn = int(tm.group(2))
                rest = (tm.group(3) or "").split()
                tests.append({"file": os.path.basename(real), "id": tid, "fn": tfn, "tokens": rest, "line": lineno})
                continue

            fnm = FN_RE.match(line)
            if fnm:
                fid = int(fnm.group(1))
                params = fnm.group(2)
                ret = fnm.group(3)
                effs = fnm.group(4) or ""
                body = fnm.group(5)
                for ch in effs:
                    effects.add(ch)
                ffi_calls = [m.group(1) for m in re.finditer(r'C@\s*"([^"]+)"', body)]
                functions.append({
                    "file": os.path.basename(real),
                    "id": fid,
                    "sig": f"{params}>{ret}" + (f"@{effs}" if effs else ""),
                    "params": params,
                    "ret": ret,
                    "effects": sorted(set(effs)),
                    "line": lineno,
                    "declared_total": pending_total,
                    "reqs": pending_reqs,
                    "ens": pending_ens,
                    "has_loop": has_while_loop(body),
                    "has_self_rec": has_direct_recursion(body, fid),
                    "callees": sorted(extract_callees(body)),
                    "has_loop_alloc_leak": has_loop_alloc_leak(body),
                    "ffi_calls": ffi_calls,
                })
                pending_total = False
                pending_reqs = []
                pending_ens = []

    return {
        "functions": functions,
        "tests": tests,
        "effects": effects,
        "ffi": ffi,
        "imports": imports,
    }


def _parse_int(tok: str) -> int | None:
    if tok.startswith("#"):
        tok = tok[1:]
    try:
        return int(tok)
    except ValueError:
        return None


def verify_contracts(data: dict[str, Any]) -> tuple[list[dict[str, Any]], list[dict[str, Any]]]:
    violations: list[dict[str, Any]] = []
    warnings: list[dict[str, Any]] = []
    tests_by_fn: dict[int, list[dict[str, Any]]] = {}
    for t in data["tests"]:
        tests_by_fn.setdefault(t["fn"], []).append(t)

    declared_ffi = {x["symbol"] for x in data["ffi"]}
    sig_re = re.compile(r"^[ishHn]*>[ihv]$")
    for x in data["ffi"]:
        sig = x.get("sig")
        if sig is not None and not sig_re.match(sig):
            violations.append({
                "file": x["file"], "fn": -1, "line": x["line"], "kind": "ffi_bad_sig",
                "message": f"X {x['symbol']} has invalid FFI signature '{sig}' (expected [ishHn]*>[ihv])",
            })

    call_graph: dict[int, set[int]] = {
        fn["id"]: set(fn.get("callees", ()))
        for fn in data["functions"]
    }

    for fn in data["functions"]:
        for sym in fn.get("ffi_calls", ()):
            if sym not in declared_ffi:
                violations.append({
                    "file": fn["file"], "fn": fn["id"], "line": fn["line"], "kind": "ffi_undeclared",
                    "message": f"f{fn['id']} calls C@ \"{sym}\" without matching `X {sym}` declaration",
                })
        if fn.get("has_loop_alloc_leak"):
            warnings.append({
                "file": fn["file"], "fn": fn["id"], "line": fn["line"], "kind": "loop_alloc_leak",
                "message": f"f{fn['id']} allocates (H/D) inside W loop without arena scope `k` (risk on 24/7 MCU)",
            })

        # @total checks
        if fn["declared_total"]:
            if fn["effects"]:
                violations.append({
                    "file": fn["file"], "fn": fn["id"], "line": fn["line"], "kind": "total_effect",
                    "message": f"f{fn['id']} marked @total but declares effects @{''.join(fn['effects'])}",
                })
            if fn["has_loop"]:
                violations.append({
                    "file": fn["file"], "fn": fn["id"], "line": fn["line"], "kind": "total_loop",
                    "message": f"f{fn['id']} marked @total but contains unbounded W loop",
                })
            if fn["has_self_rec"]:
                violations.append({
                    "file": fn["file"], "fn": fn["id"], "line": fn["line"], "kind": "total_recursion",
                    "message": f"f{fn['id']} marked @total but contains direct self-recursion c{fn['id']}",
                })
            else:
                cycle = has_cycle_from(fn["id"], call_graph)
                if cycle is not None:
                    chain = " -> ".join(f"f{cid}" for cid in cycle)
                    violations.append({
                        "file": fn["file"], "fn": fn["id"], "line": fn["line"], "kind": "total_indirect_recursion",
                        "message": f"f{fn['id']} marked @total but participates in recursive cycle: {chain}",
                    })

        # Check @req / @ens against inline t<id> tests when available
        arity = len(fn["params"])
        for r in fn["reqs"]:
            if r["slot"] >= arity:
                violations.append({
                    "file": fn["file"], "fn": fn["id"], "line": r["line"], "kind": "req_arity",
                    "message": f"@req references slot {r['slot']} but f{fn['id']} only has {arity} parameter(s)",
                })
        for t in tests_by_fn.get(fn["id"], []):
            toks = t["tokens"]
            if len(toks) < arity + 1:
                continue
            args = [_parse_int(toks[i]) for i in range(arity)]
            expected = _parse_int(toks[-1])
            for r in fn["reqs"]:
                s = r["slot"]
                if s < len(args) and args[s] is not None:
                    if not OPS[r["op"]](args[s], r["val"]):
                        violations.append({
                            "file": t["file"], "fn": fn["id"], "line": t["line"], "kind": "req_violated",
                            "message": f"t{t['id']} passes arg{s}={args[s]}, violates @req {s} {r['op']} {r['val']}",
                        })
            for e in fn["ens"]:
                if expected is not None:
                    if not OPS[e["op"]](expected, e["val"]):
                        violations.append({
                            "file": t["file"], "fn": fn["id"], "line": t["line"], "kind": "ens_violated",
                            "message": f"t{t['id']} expects {expected}, violates @ens {e['op']} {e['val']}",
                        })
    return violations, warnings


def audit(path: str) -> dict[str, Any]:
    data = parse_file(path)
    c_hosts = scan_sibling_c_hosts(path)
    violations, warnings = verify_contracts(data)
    tcb = ["dit compiler (src/dit.s or compiler/ditc.ll)", "OS/CPU hardware"]
    if c_hosts or data["ffi"]:
        tcb.append("C/FFI host code (outside Dit bounds & effect checks)")
    return {
        "ok": len(violations) == 0,
        "file": path,
        "effects": sorted(data["effects"]),
        "imports": data["imports"],
        "ffi_declared": data["ffi"],
        "c_hosts": c_hosts,
        "trusted_base": tcb,
        "functions": data["functions"],
        "violations": violations,
        "warnings": warnings,
    }


def format_report(report: dict[str, Any], contracts_only: bool = False) -> str:
    lines: list[str] = []
    if contracts_only:
        lines.append(f"contracts: {report['file']}")
        for fn in report["functions"]:
            tags: list[str] = []
            if fn["declared_total"]:
                tags.append("@total")
            elif not fn["effects"] and not fn["has_loop"] and not fn["has_self_rec"]:
                tags.append("pure-acyclic")
            for r in fn["reqs"]:
                tags.append(f"@req {r['slot']} {r['op']} {r['val']}")
            for e in fn["ens"]:
                tags.append(f"@ens {e['op']} {e['val']}")
            tag_str = f"  [{', '.join(tags)}]" if tags else ""
            lines.append(f"  f{fn['id']} {fn['sig']}{tag_str}")
        if report["violations"]:
            lines.append("violations:")
            for v in report["violations"]:
                lines.append(f"  FAIL [{v['file']}:L{v['line']}] {v['message']}")
        return "\n".join(lines)

    eff_str = ",".join(report["effects"]) if report["effects"] else "pure"
    lines.append(f"axioms: {report['file']}")
    lines.append(f"  effects   : {eff_str}")
    lines.append(f"  functions : {len(report['functions'])} ({sum(1 for f in report['functions'] if f['declared_total'])} @total)")
    if report["ffi_declared"]:
        syms = ", ".join(
            f"{x['symbol']}:{x['sig']}" if x.get("sig") else x["symbol"]
            for x in report["ffi_declared"]
        )
        lines.append(f"  @ffi      : {syms}")
    if report["c_hosts"]:
        for h in report["c_hosts"]:
            libs = f", libs=[{', '.join(h['external_libs'])}]" if h["external_libs"] else ""
            lines.append(f"  c-host    : {h['file']} (calls {', '.join(h['calls_dit_fns'])}{libs})")
    if not report["ffi_declared"] and not report["c_hosts"]:
        lines.append("  c-host    : none (self-contained Dit)")
    if report.get("warnings"):
        lines.append("  warnings:")
        for w in report["warnings"]:
            lines.append(f"    WARN [{w['file']}:L{w['line']}] {w['message']}")
    if report["violations"]:
        lines.append("  violations:")
        for v in report["violations"]:
            lines.append(f"    FAIL [{v['file']}:L{v['line']}] {v['message']}")
    else:
        lines.append("  status    : ok")
    return "\n".join(lines)


def main(argv: list[str]) -> int:
    ap = argparse.ArgumentParser(prog="dit-axioms")
    ap.add_argument("file")
    ap.add_argument("--contracts", action="store_true", help="Print compact spec-only contract summary")
    ap.add_argument("--strict", action="store_true", help="Exit 4 on any @total/@req/@ens violation")
    ap.add_argument("--json", action="store_true", help="Emit JSON report")
    args = ap.parse_args(argv)

    if not os.path.exists(args.file):
        sys.stderr.write(f"dit-axioms: file not found: {args.file}\n")
        return 1

    report = audit(args.file)
    if args.json:
        print(json.dumps(report, indent=2))
    else:
        print(format_report(report, contracts_only=args.contracts))

    if args.strict and not report["ok"]:
        return 4
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
