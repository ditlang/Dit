#!/usr/bin/env python3
"""dit-sandbox.py — Capability-based effect sandbox verifier for Dit.

Enforces --allow=<effs> and/or --deny=<effs> (where effs is a subset of i,f,t,n,m)
across a .dt file and its local `u <path>` imports BEFORE compiling or executing.
Exits 0 if allowed, 3 if a disallowed capability is requested, 1 on syntax/file error.
"""
import argparse
import json
import os
import re
import sys

ALL_EFFS = set("ift nm".replace(" ", ""))
FN_EFF_RE = re.compile(r"^f(\d+)\s+\S*>[^\s@]+(?:@([a-zA-Z]+))?\s")
IMP_RE = re.compile(r"^u\s+(\S+)")


def collect_effects(path: str, seen: set[str] | None = None) -> tuple[set[str], list[dict]]:
    if seen is None:
        seen = set()
    real = os.path.realpath(path)
    if real in seen:
        return set(), []
    seen.add(real)
    used: set[str] = set()
    sites: list[dict] = []
    base = os.path.dirname(real)
    with open(real, "r", encoding="utf-8") as f:
        for lineno, raw in enumerate(f, 1):
            line = raw.strip()
            if not line or line.startswith("#"):
                continue
            im = IMP_RE.match(line)
            if im:
                dep = os.path.join(base, im.group(1))
                if not os.path.exists(dep):
                    dep = im.group(1)
                if os.path.exists(dep):
                    du, ds = collect_effects(dep, seen)
                    used |= du
                    sites.extend(ds)
                continue
            fm = FN_EFF_RE.match(line)
            if fm:
                fid = int(fm.group(1))
                effs = fm.group(2) or ""
                for ch in effs:
                    used.add(ch)
                    sites.append({"file": os.path.basename(path), "fn": fid, "line": lineno, "effect": ch})
    return used, sites


def parse_eff_list(raw: str | None) -> set[str]:
    if raw is None:
        return set()
    return {c for c in raw.replace(",", "").strip().lower() if c in ALL_EFFS}


def main(argv: list[str]) -> int:
    ap = argparse.ArgumentParser(prog="dit-sandbox")
    ap.add_argument("file")
    ap.add_argument("--allow", default=None, help="Allowed effects, e.g. i,t (empty for pure)")
    ap.add_argument("--deny", default=None, help="Denied effects, e.g. n,f,m")
    ap.add_argument("--axioms", action="store_true", help="Include trusted FFI/C-host and @total/@req/@ens summary")
    ap.add_argument("--json", action="store_true")
    args = ap.parse_args(argv)

    if not os.path.exists(args.file):
        sys.stderr.write(f"dit-sandbox: file not found: {args.file}\n")
        return 1

    used, sites = collect_effects(args.file)
    violations: list[dict] = []

    if args.allow is not None:
        allowed = parse_eff_list(args.allow)
        for s in sites:
            if s["effect"] not in allowed:
                violations.append({**s, "reason": f"effect @{s['effect']} not in --allow={''.join(sorted(allowed)) or 'pure'}"})
    if args.deny is not None:
        denied = parse_eff_list(args.deny)
        for s in sites:
            if s["effect"] in denied:
                violations.append({**s, "reason": f"effect @{s['effect']} blocked by --deny={''.join(sorted(denied))}"})

    axioms_report = None
    if args.axioms:
        import importlib.util
        ax_path = os.path.join(os.path.dirname(os.path.abspath(__file__)), "dit-axioms.py")
        spec = importlib.util.spec_from_file_location("dit_axioms", ax_path)
        if spec and spec.loader:
            mod = importlib.util.module_from_spec(spec)
            spec.loader.exec_module(mod)
            axioms_report = mod.audit(args.file)

    ok = len(violations) == 0
    result = {
        "ok": ok,
        "file": args.file,
        "effects": sorted(used),
        "violations": violations,
    }
    if axioms_report is not None:
        result["axioms"] = {
            "c_hosts": axioms_report["c_hosts"],
            "ffi_declared": axioms_report["ffi_declared"],
            "trusted_base": axioms_report["trusted_base"],
            "contract_violations": axioms_report["violations"],
        }
    if args.json:
        print(json.dumps(result))
    elif ok:
        print(f"sandbox ok: {args.file} (effects={','.join(sorted(used)) or 'pure'})")
        if axioms_report is not None:
            for h in axioms_report["c_hosts"]:
                libs = f", libs=[{', '.join(h['external_libs'])}]" if h["external_libs"] else ""
                print(f"  axiom c-host: {h['file']} (calls {', '.join(h['calls_dit_fns'])}{libs})")
            for f in axioms_report["ffi_declared"]:
                print(f"  axiom @ffi: {f['symbol']}")
    else:
        for v in violations:
            sys.stderr.write(f"sandbox deny [{v['file']} f{v['fn']}:L{v['line']}]: {v['reason']}\n")
    return 0 if ok else 3


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
