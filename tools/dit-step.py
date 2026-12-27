#!/usr/bin/env python3
"""dit-step.py — Step-by-step execution tracer for core Dit (.dt) programs.

Prints function calls, slot assignments (s0..s7), heap allocations, and stdout.
Useful for debugging logic bugs beyond exit-2 safety traps.
"""
import argparse
import re
import sys

FN_RE = re.compile(r"^f(\d+)\s+([ibv]*)>([ibv])(?:@([a-zA-Z]+))?\s+(.+)$")


def tokenize(body: str) -> list[tuple[str, object]]:
    toks: list[tuple[str, object]] = []
    i, n = 0, len(body)
    while i < n:
        ch = body[i]
        if ch in " \t\r":
            i += 1
            continue
        if ch == '"':
            i += 1
            s = []
            while i < n and body[i] != '"':
                if body[i] == "\\" and i + 1 < n:
                    i += 1
                    s.append("\n" if body[i] == "n" else "\t" if body[i] == "t" else body[i])
                else:
                    s.append(body[i])
                i += 1
            i += 1
            toks.append(("str", "".join(s)))
            continue
        if ch == "#":
            i += 1
            num = ""
            if i < n and body[i] == "-":
                num = "-"
                i += 1
            while i < n and body[i].isdigit():
                num += body[i]
                i += 1
            toks.append(("num", int(num or "0")))
            continue
        if ch in "LcM":
            op = ch
            i += 1
            d = ""
            while i < n and body[i].isdigit():
                d += body[i]
                i += 1
            toks.append((op, int(d or "0")))
            continue
        if "0" <= ch <= "7":
            toks.append(("slot", int(ch)))
            i += 1
            continue
        if ch in "+-*/=!<>":
            toks.append(("op", ch))
            i += 1
            continue
        if ch in "SW~PpH[]kEed":
            toks.append((ch, ch))
            i += 1
            continue
        raise ValueError(f"unsupported token '{ch}' in dit-step")
    return toks


def parse_program(path: str) -> dict[int, dict]:
    src = open(path, "r", encoding="utf-8").read()
    fns: dict[int, dict] = {}
    arities: dict[int, int] = {}
    lines = []
    for raw in src.splitlines():
        s = raw.strip()
        if not s or s.startswith("#"):
            continue
        m = FN_RE.match(s)
        if not m:
            continue
        fid = int(m.group(1))
        arities[fid] = len(m.group(2) or "")
        lines.append((fid, m.group(2) or "", m.group(5)))

    for fid, params, body_src in lines:
        toks = tokenize(body_src)
        pos = [0]

        def parse():
            tok = toks[pos[0]]
            pos[0] += 1
            t, v = tok
            if t == "num":
                return ("num", v)
            if t in ("slot", "M"):
                return ("slot", v)
            if t == "P":
                st = toks[pos[0]]
                pos[0] += 1
                return ("P", st[1])
            if t in ("p", "H", "]", "k", "e", "d"):
                return (t, parse())
            if t in ("[", "S", "W", "E"):
                return (t, parse(), parse())
            if t == "L":
                return ("L", v, parse())
            if t == "~":
                return ("~", parse(), parse(), parse())
            if t == "op":
                return ("op", v, parse(), parse())
            if t == "c":
                ar = arities.get(int(v), 0)
                return ("c", int(v), [parse() for _ in range(ar)])
            raise ValueError(f"unexpected {tok}")

        fns[fid] = {"params": params, "body": parse()}
    return fns


def i32(x: int) -> int:
    x &= 0xFFFFFFFF
    return x - 0x100000000 if x & 0x80000000 else x


def run_trace(fns: dict[int, dict], max_steps: int, verbose: bool = True) -> tuple[str, int]:
    mem: dict[int, int] = {}
    hp = [0]
    steps = [0]
    out: list[str] = []

    def ev(node, slots: list[int]) -> int:
        steps[0] += 1
        if steps[0] > max_steps:
            raise RuntimeError(f"max steps ({max_steps}) reached")
        k = node[0]
        if k == "num":
            return i32(node[1])
        if k == "slot":
            return i32(slots[node[1]])
        if k == "P":
            out.append(node[1])
            if verbose:
                print(f"[{steps[0]:03d}] P {node[1]!r}")
            return 0
        if k == "p":
            v = ev(node[1], slots)
            out.append(f"{v}\n")
            if verbose:
                print(f"[{steps[0]:03d}] p -> {v}")
            return 0
        if k == "E":
            tag = ev(node[1], slots)
            val = ev(node[2], slots)
            ptr = hp[0]
            hp[0] += 2
            mem[ptr] = tag
            mem[ptr + 1] = val
            return ptr
        if k == "e":
            ptr = ev(node[1], slots)
            if ptr < 0 or ptr >= hp[0]:
                raise RuntimeError(f"TRAP exit 2: enum load OOB index {ptr} (hp={hp[0]})")
            return mem.get(ptr, 0)
        if k == "d":
            ptr = ev(node[1], slots)
            if ptr < 0 or ptr + 1 >= hp[0]:
                raise RuntimeError(f"TRAP exit 2: enum payload OOB index {ptr + 1} (hp={hp[0]})")
            return mem.get(ptr + 1, 0)
        if k == "H":
            n = ev(node[1], slots)
            if n < 0:
                raise RuntimeError(f"TRAP exit 2: negative H alloc {n}")
            base = hp[0]
            hp[0] += n
            if verbose:
                print(f"[{steps[0]:03d}] H {n} -> base={base} hp={hp[0]}")
            return base
        if k == "]":
            idx = ev(node[1], slots)
            if idx < 0 or idx >= hp[0]:
                raise RuntimeError(f"TRAP exit 2: load OOB index {idx} (hp={hp[0]})")
            return mem.get(idx, 0)
        if k == "[":
            idx = ev(node[1], slots)
            val = ev(node[2], slots)
            if idx < 0 or idx >= hp[0]:
                raise RuntimeError(f"TRAP exit 2: store OOB index {idx} (hp={hp[0]})")
            mem[idx] = val
            if verbose:
                print(f"[{steps[0]:03d}] [{idx}] = {val}")
            return 0
        if k == "k":
            saved = hp[0]
            r = ev(node[1], slots)
            hp[0] = saved
            return r
        if k == "L":
            val = ev(node[2], slots)
            slots[node[1]] = val
            if verbose:
                print(f"[{steps[0]:03d}] L{node[1]} = {val}  slots={slots[:4]}")
            return 0
        if k == "S":
            ev(node[1], slots)
            return ev(node[2], slots)
        if k == "W":
            while ev(node[1], slots):
                ev(node[2], slots)
            return 0
        if k == "~":
            return ev(node[2], slots) if ev(node[1], slots) else ev(node[3], slots)
        if k == "op":
            op = node[1]
            a = ev(node[2], slots)
            b = ev(node[3], slots)
            if op == "+": return i32(a + b)
            if op == "-": return i32(a - b)
            if op == "*": return i32(a * b)
            if op == "/":
                if b == 0:
                    raise RuntimeError("TRAP exit 2: division by zero")
                return int(a / b)
            if op == "=": return 1 if a == b else 0
            if op == "!": return 1 if a != b else 0
            if op == "<": return 1 if a < b else 0
            if op == ">": return 1 if a > b else 0
        if k == "c":
            fid = node[1]
            fn = fns[fid]
            child = [0] * 8
            for idx, arg in enumerate(node[2]):
                child[idx] = ev(arg, slots)
            if verbose:
                print(f"[{steps[0]:03d}] call f{fid}({child[:len(node[2])]})")
            return ev(fn["body"], child)
        return 0

    ev(fns[0]["body"], [0] * 8)
    return "".join(out), steps[0]


def main(argv: list[str]) -> int:
    ap = argparse.ArgumentParser(prog="dit-step")
    ap.add_argument("file")
    ap.add_argument("--max-steps", type=int, default=200)
    args = ap.parse_args(argv)
    fns = parse_program(args.file)
    try:
        stdout, nsteps = run_trace(fns, args.max_steps, verbose=True)
        print(f"--- done ({nsteps} steps) ---")
        if stdout:
            print(stdout, end="" if stdout.endswith("\n") else "\n")
        return 0
    except RuntimeError as e:
        sys.stderr.write(f"dit-step: {e}\n")
        return 2


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
