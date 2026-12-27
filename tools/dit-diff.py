#!/usr/bin/env python3
"""dit-diff.py — Semantic diff for two Dit (.dt) files per function ID, signature, and effects.

Flags capability/effect escalations (e.g. pure -> @n) clearly for human and AI code reviews.
"""
import argparse
import json
import re
import sys

FN_RE = re.compile(r"^f(\d+)\s+([A-Za-z]*)>([A-Za-z]+)(?:@([a-zA-Z]+))?\s+(.+)$")


def parse_fns(path: str) -> dict[int, dict]:
    fns: dict[int, dict] = {}
    with open(path, "r", encoding="utf-8") as f:
        for raw in f:
            line = raw.strip()
            if not line or line.startswith("#"):
                continue
            m = FN_RE.match(line)
            if m:
                fid = int(m.group(1))
                fns[fid] = {
                    "id": fid,
                    "params": m.group(2) or "",
                    "ret": m.group(3),
                    "effects": "".join(sorted(set(m.group(4) or ""))),
                    "body": m.group(5).strip(),
                }
    return fns


def main(argv: list[str]) -> int:
    ap = argparse.ArgumentParser(prog="dit-diff")
    ap.add_argument("old_file")
    ap.add_argument("new_file")
    ap.add_argument("--json", action="store_true")
    args = ap.parse_args(argv)

    old_fns = parse_fns(args.old_file)
    new_fns = parse_fns(args.new_file)
    all_ids = sorted(set(old_fns) | set(new_fns))

    changes: list[dict] = []
    escalations: list[dict] = []
    for fid in all_ids:
        o = old_fns.get(fid)
        n = new_fns.get(fid)
        if o is None and n is not None:
            changes.append({"fn": fid, "kind": "added", "effects": n["effects"]})
            if n["effects"]:
                escalations.append({"fn": fid, "added_effects": n["effects"]})
        elif n is None and o is not None:
            changes.append({"fn": fid, "kind": "removed"})
        elif o != n:
            added_eff = "".join(sorted(set(n["effects"]) - set(o["effects"])))
            removed_eff = "".join(sorted(set(o["effects"]) - set(n["effects"])))
            rec = {
                "fn": fid,
                "kind": "changed",
                "sig_changed": (o["params"], o["ret"]) != (n["params"], n["ret"]),
                "added_effects": added_eff,
                "removed_effects": removed_eff,
            }
            changes.append(rec)
            if added_eff:
                escalations.append({"fn": fid, "added_effects": added_eff})

    result = {"changes": changes, "effect_escalations": escalations}
    if args.json:
        print(json.dumps(result))
    else:
        if not changes:
            print("dit-diff: no semantic changes")
        for c in changes:
            if c["kind"] == "added":
                eff = f" @{c['effects']}" if c.get("effects") else ""
                print(f"+ f{c['fn']} added{eff}")
            elif c["kind"] == "removed":
                print(f"- f{c['fn']} removed")
            else:
                notes = []
                if c["sig_changed"]:
                    notes.append("signature changed")
                if c["added_effects"]:
                    notes.append(f"ADDED EFFECT @{c['added_effects']}")
                if c["removed_effects"]:
                    notes.append(f"removed effect @{c['removed_effects']}")
                tail = f" ({', '.join(notes)})" if notes else " (body changed)"
                print(f"~ f{c['fn']} changed{tail}")
        if escalations:
            print(f"WARNING: {len(escalations)} effect escalation(s) detected")
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
