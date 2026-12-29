#!/usr/bin/env python3
"""dit-axioms.py — Trusted-boundary (FFI/effects) and lightweight contract auditor for Dit.

Inspired by explicit axiom reporting and function contracts in Rattle.
Supports backwards-compatible comment annotations placed directly above `f<id>`:
  # @total                       — Assert function is pure (no @eff), no `W` loop, no recursion
  # @req [arg]<slot> [op n] <cmp> <val> — Precondition checked against t<id> & literal call sites
                                          (e.g. # @req 0 >= 0, # @req arg0 > 0, # @req arg1 != 0)
  # @ens [ret] [op n] <cmp> <val>       — Postcondition on return value checked against t<id>
                                          (e.g. # @ens >= 0, # @ens ret >= 0)
  # @ffi <name>                  — Declare an external trusted C/FFI axiom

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
REQ_RE = re.compile(
    r"^#\s*@req\s+(arg)?(\d+)(?:\s*([+\-*])\s*(-?\d+))?\s*(>=|<=|==|!=|>|<)\s*(-?\d+)\s*$"
)
ENS_RE = re.compile(
    r"^#\s*@ens(?:\s+(ret))?(?:\s*([+\-*])\s*(-?\d+))?\s*(>=|<=|==|!=|>|<)\s*(-?\d+)\s*$"
)
TOTAL_RE = re.compile(r"^#\s*@total\b")
FFI_RE = re.compile(r"^#\s*@ffi\s+(\S+)")
BAD_CONTRACT_RE = re.compile(r"^#\s*@(req|ens)\b")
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

ARITH_OPS = {
    "+": lambda a, b: a + b,
    "-": lambda a, b: a - b,
    "*": lambda a, b: a * b,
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


def tokenize_body(body: str) -> list[str]:
    """Split a Dit function body into tokens, collapsing string literals into a placeholder."""
    tokens: list[str] = []
    i = 0
    n = len(body)
    while i < n:
        ch = body[i]
        if ch.isspace():
            i += 1
            continue
        if ch == '"':
            i += 1
            while i < n:
                if body[i] == "\\":
                    i += 2
                    continue
                if body[i] == '"':
                    i += 1
                    break
                i += 1
            tokens.append('"<str>"')
            continue
        start = i
        while i < n and not body[i].isspace() and body[i] != '"':
            i += 1
        tokens.append(body[start:i])
    return tokens


def _is_simple_atom(tok: str) -> bool:
    if tok == '"<str>"':
        return True
    if re.fullmatch(r"#-?\d+", tok):
        return True
    if re.fullmatch(r"\d+", tok):
        return True
    return False


def extract_call_sites(body: str) -> list[dict[str, Any]]:
    """Extract call sites `c<id> ...` with leading simple-atom argument tokens."""
    toks = tokenize_body(body)
    sites: list[dict[str, Any]] = []
    for i, tok in enumerate(toks):
        m = re.fullmatch(r"c(\d+)", tok)
        if not m:
            continue
        arg_toks: list[str] = []
        j = i + 1
        while j < len(toks) and _is_simple_atom(toks[j]):
            arg_toks.append(toks[j])
            j += 1
        sites.append({"callee": int(m.group(1)), "arg_tokens": arg_toks})
    return sites


def _eval_constraint(val: int, constraint: dict[str, Any]) -> bool:
    lhs = val
    arith_op = constraint.get("arith_op")
    if arith_op is not None:
        lhs = ARITH_OPS[arith_op](lhs, constraint["arith_val"])
    return OPS[constraint["op"]](lhs, constraint["val"])


def _fmt_req(r: dict[str, Any]) -> str:
    lhs = f"arg{r['slot']}" if r.get("named", False) else str(r["slot"])
    if r.get("arith_op") is not None:
        lhs = f"{lhs} {r['arith_op']} {r['arith_val']}"
    return f"@req {lhs} {r['op']} {r['val']}"


def _fmt_ens(e: dict[str, Any]) -> str:
    lhs = "ret" if e.get("named", False) else ""
    if e.get("arith_op") is not None:
        lhs = f"{lhs or 'ret'} {e['arith_op']} {e['arith_val']}"
    return f"@ens {lhs} {e['op']} {e['val']}" if lhs else f"@ens {e['op']} {e['val']}"


def parse_file(path: str, seen: set[str] | None = None) -> dict[str, Any]:
    if seen is None:
        seen = set()
    real = os.path.realpath(path)
    if real in seen:
        return {
            "functions": [], "tests": [], "effects": set(),
            "ffi": [], "imports": [], "parse_warnings": [],
        }
    seen.add(real)
    base = os.path.dirname(real)

    functions: list[dict[str, Any]] = []
    tests: list[dict[str, Any]] = []
    effects: set[str] = set()
    ffi: list[dict[str, Any]] = []
    imports: list[str] = []
    parse_warnings: list[dict[str, Any]] = []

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
                    entry_req: dict[str, Any] = {
                        "slot": int(rm.group(2)),
                        "named": rm.group(1) == "arg",
                        "op": rm.group(5),
                        "val": int(rm.group(6)),
                        "line": lineno,
                    }
                    if rm.group(3) is not None:
                        entry_req["arith_op"] = rm.group(3)
                        entry_req["arith_val"] = int(rm.group(4))
                    pending_reqs.append(entry_req)
                elif (em := ENS_RE.match(line)):
                    entry_ens: dict[str, Any] = {
                        "named": em.group(1) == "ret",
                        "op": em.group(4),
                        "val": int(em.group(5)),
                        "line": lineno,
                    }
                    if em.group(2) is not None:
                        entry_ens["arith_op"] = em.group(2)
                        entry_ens["arith_val"] = int(em.group(3))
                    pending_ens.append(entry_ens)
                elif (fm := FFI_RE.match(line)):
                    ffi.append({"file": os.path.basename(real), "symbol": fm.group(1), "line": lineno})
                elif (bm := BAD_CONTRACT_RE.match(line)):
                    parse_warnings.append({
                        "file": os.path.basename(real),
                        "fn": -1,
                        "line": lineno,
                        "kind": "contract_parse_warning",
                        "message": f"Unrecognized @{bm.group(1)} contract syntax: {line}",
                    })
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
                    parse_warnings.extend(sub["parse_warnings"])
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
                    "call_sites": extract_call_sites(body),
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
        "parse_warnings": parse_warnings,
    }


def _parse_int(tok: str) -> int | None:
    if tok.startswith("#"):
        tok = tok[1:]
    try:
        return int(tok)
    except ValueError:
        return None


def verify_contracts(
    data: dict[str, Any],
) -> tuple[list[dict[str, Any]], list[dict[str, Any]], list[dict[str, Any]]]:
    violations: list[dict[str, Any]] = []
    warnings: list[dict[str, Any]] = list(data.get("parse_warnings", ()))
    checks: list[dict[str, Any]] = []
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
    fns_by_id: dict[int, dict[str, Any]] = {fn["id"]: fn for fn in data["functions"]}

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
            total_ok = True
            if fn["effects"]:
                total_ok = False
                msg = f"f{fn['id']} marked @total but declares effects @{''.join(fn['effects'])}"
                violations.append({
                    "file": fn["file"], "fn": fn["id"], "line": fn["line"], "kind": "total_effect",
                    "message": msg,
                })
                checks.append({
                    "file": fn["file"], "fn": fn["id"], "line": fn["line"],
                    "kind": "total_effect", "status": "fail", "message": msg,
                })
            if fn["has_loop"]:
                total_ok = False
                msg = f"f{fn['id']} marked @total but contains unbounded W loop"
                violations.append({
                    "file": fn["file"], "fn": fn["id"], "line": fn["line"], "kind": "total_loop",
                    "message": msg,
                })
                checks.append({
                    "file": fn["file"], "fn": fn["id"], "line": fn["line"],
                    "kind": "total_loop", "status": "fail", "message": msg,
                })
            if fn["has_self_rec"]:
                total_ok = False
                msg = f"f{fn['id']} marked @total but contains direct self-recursion c{fn['id']}"
                violations.append({
                    "file": fn["file"], "fn": fn["id"], "line": fn["line"], "kind": "total_recursion",
                    "message": msg,
                })
                checks.append({
                    "file": fn["file"], "fn": fn["id"], "line": fn["line"],
                    "kind": "total_recursion", "status": "fail", "message": msg,
                })
            else:
                cycle = has_cycle_from(fn["id"], call_graph)
                if cycle is not None:
                    total_ok = False
                    chain = " -> ".join(f"f{cid}" for cid in cycle)
                    msg = f"f{fn['id']} marked @total but participates in recursive cycle: {chain}"
                    violations.append({
                        "file": fn["file"], "fn": fn["id"], "line": fn["line"], "kind": "total_indirect_recursion",
                        "message": msg,
                    })
                    checks.append({
                        "file": fn["file"], "fn": fn["id"], "line": fn["line"],
                        "kind": "total_indirect_recursion", "status": "fail", "message": msg,
                    })
            if total_ok:
                checks.append({
                    "file": fn["file"], "fn": fn["id"], "line": fn["line"],
                    "kind": "total", "status": "pass",
                    "message": f"f{fn['id']} @total verified (pure, no loop, acyclic)",
                })

        # Check @req / @ens arity & inline t<id> tests when available
        arity = len(fn["params"])
        for r in fn["reqs"]:
            if r["slot"] >= arity:
                msg = f"@req references slot {r['slot']} but f{fn['id']} only has {arity} parameter(s)"
                violations.append({
                    "file": fn["file"], "fn": fn["id"], "line": r["line"], "kind": "req_arity",
                    "message": msg,
                })
                checks.append({
                    "file": fn["file"], "fn": fn["id"], "line": r["line"],
                    "kind": "req_arity", "status": "fail", "message": msg,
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
                    req_str = _fmt_req(r)
                    if not _eval_constraint(args[s], r):
                        msg = f"t{t['id']} passes arg{s}={args[s]}, violates {req_str}"
                        violations.append({
                            "file": t["file"], "fn": fn["id"], "line": t["line"], "kind": "req_violated",
                            "message": msg,
                        })
                        checks.append({
                            "file": t["file"], "fn": fn["id"], "line": t["line"],
                            "kind": "req_test", "status": "fail", "message": msg,
                        })
                    else:
                        checks.append({
                            "file": t["file"], "fn": fn["id"], "line": t["line"],
                            "kind": "req_test", "status": "pass",
                            "message": f"t{t['id']} passes arg{s}={args[s]}, satisfies {req_str}",
                        })
            for e in fn["ens"]:
                if expected is not None:
                    ens_str = _fmt_ens(e)
                    if not _eval_constraint(expected, e):
                        msg = f"t{t['id']} expects {expected}, violates {ens_str}"
                        violations.append({
                            "file": t["file"], "fn": fn["id"], "line": t["line"], "kind": "ens_violated",
                            "message": msg,
                        })
                        checks.append({
                            "file": t["file"], "fn": fn["id"], "line": t["line"],
                            "kind": "ens_test", "status": "fail", "message": msg,
                        })
                    else:
                        checks.append({
                            "file": t["file"], "fn": fn["id"], "line": t["line"],
                            "kind": "ens_test", "status": "pass",
                            "message": f"t{t['id']} expects {expected}, satisfies {ens_str}",
                        })

        # Check literal call sites (`c<id> #lit ...`) against callee @req constraints
        for site in fn.get("call_sites", ()):
            callee = fns_by_id.get(site["callee"])
            if not callee or not callee["reqs"]:
                continue
            arg_toks = site["arg_tokens"]
            for r in callee["reqs"]:
                s = r["slot"]
                if s >= len(arg_toks):
                    continue
                tok = arg_toks[s]
                req_str = _fmt_req(r)
                if re.fullmatch(r"#-?\d+", tok):
                    val = int(tok[1:])
                    if not _eval_constraint(val, r):
                        msg = f"f{fn['id']} calls c{callee['id']} with arg{s}={val}, violates {req_str}"
                        violations.append({
                            "file": fn["file"], "fn": fn["id"], "line": fn["line"],
                            "target_fn": callee["id"], "kind": "req_call_violated",
                            "message": msg,
                        })
                        checks.append({
                            "file": fn["file"], "fn": fn["id"], "line": fn["line"],
                            "target_fn": callee["id"], "kind": "req_call", "status": "fail",
                            "message": msg,
                        })
                    else:
                        checks.append({
                            "file": fn["file"], "fn": fn["id"], "line": fn["line"],
                            "target_fn": callee["id"], "kind": "req_call", "status": "pass",
                            "message": f"f{fn['id']} calls c{callee['id']} with arg{s}={val}, satisfies {req_str}",
                        })
                else:
                    checks.append({
                        "file": fn["file"], "fn": fn["id"], "line": fn["line"],
                        "target_fn": callee["id"], "kind": "req_call", "status": "unverified",
                        "message": f"f{fn['id']} calls c{callee['id']} with non-literal arg{s}={tok} ({req_str})",
                    })
    return violations, warnings, checks


def audit(path: str) -> dict[str, Any]:
    data = parse_file(path)
    c_hosts = scan_sibling_c_hosts(path)
    violations, warnings, checks = verify_contracts(data)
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
        "checks": checks,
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
                tags.append(_fmt_req(r))
            for e in fn["ens"]:
                tags.append(_fmt_ens(e))
            tag_str = f"  [{', '.join(tags)}]" if tags else ""
            lines.append(f"  f{fn['id']} {fn['sig']}{tag_str}")
        if report.get("checks"):
            lines.append("checks:")
            for c in report["checks"]:
                lines.append(f"  {c['status'].upper()} [{c['file']}:L{c['line']}] {c['message']}")
        if report.get("warnings"):
            lines.append("warnings:")
            for w in report["warnings"]:
                lines.append(f"  WARN [{w['file']}:L{w['line']}] {w['message']}")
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
    if report.get("checks"):
        passed = sum(1 for c in report["checks"] if c["status"] == "pass")
        failed = sum(1 for c in report["checks"] if c["status"] == "fail")
        unver = sum(1 for c in report["checks"] if c["status"] == "unverified")
        lines.append(f"  checks    : {passed} pass, {failed} fail, {unver} unverified")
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
