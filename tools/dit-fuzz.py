#!/usr/bin/env python3
"""dit-fuzz.py — Property-based fuzzer for core Dit functions (catches div-by-zero & OOB traps)."""
import argparse
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from importlib.util import module_from_spec, spec_from_file_location

_spec = spec_from_file_location("dit_step", os.path.join(os.path.dirname(os.path.abspath(__file__)), "dit-step.py"))
_mod = module_from_spec(_spec)
_spec.loader.exec_module(_mod)

EDGE_INTS = [0, 1, -1, 2, -2, 100, -100, 0x7FFFFFFF, -0x80000000]


def main(argv: list[str]) -> int:
    ap = argparse.ArgumentParser(prog="dit-fuzz")
    ap.add_argument("file")
    ap.add_argument("--fn", type=int, default=0, help="Function ID to fuzz (default: 0)")
    ap.add_argument("--iters", type=int, default=200)
    ap.add_argument("--seed", type=int, default=42)
    ap.add_argument("--max-steps", type=int, default=5000)
    args = ap.parse_args(argv)

    fns = _mod.parse_program(args.file)
    if args.fn not in fns:
        sys.stderr.write(f"dit-fuzz: f{args.fn} not found\n")
        return 1
    arity = len(fns[args.fn]["params"])
    rng = random.Random(args.seed)
    traps = 0

    for i in range(args.iters):
        if i < len(EDGE_INTS):
            inp = [EDGE_INTS[(i + j) % len(EDGE_INTS)] for j in range(arity)]
        else:
            inp = [rng.randint(-100000, 100000) for _ in range(arity)]
        wrapped = dict(fns)
        target_id = args.fn
        if target_id == 0:
            target_id = 999
            wrapped[target_id] = fns[0]
        arg_nodes = [("num", v) for v in inp]
        wrapped[0] = {"params": "", "body": ("c", target_id, arg_nodes)}
        try:
            _mod.run_trace(wrapped, max_steps=args.max_steps, verbose=False)
        except RuntimeError as e:
            traps += 1
            if traps <= 3:
                print(f"TRAP iter={i} args={inp}: {e}")

    print(f"fuzz f{args.fn}: {args.iters} inputs, {traps} trap(s)")
    return 1 if traps else 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
