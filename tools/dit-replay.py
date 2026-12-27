#!/usr/bin/env python3
"""dit-replay.py — Deterministic snapshot recording & replay testing for Dit programs."""
import hashlib
import json
import os
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DIT_RUN = os.path.join(ROOT, "tools", "dit-run.sh")


def sha256_text(text: str) -> str:
    return hashlib.sha256(text.encode("utf-8")).hexdigest()


def run_dt(path: str) -> dict:
    src = open(path, "r", encoding="utf-8").read()
    proc = subprocess.run(["sh", DIT_RUN, path], capture_output=True, text=True)
    # Strip the leading "ok: N functions checked\n" line emitted by dit check
    out_lines = proc.stdout.splitlines(keepends=True)
    if out_lines and out_lines[0].startswith("ok: ") and "functions checked" in out_lines[0]:
        out_lines = out_lines[1:]
    stdout = "".join(out_lines)
    return {
        "file": path,
        "source_sha256": sha256_text(src),
        "exit_code": proc.returncode,
        "stdout": stdout,
        "stderr": proc.stderr,
        "output_sha256": sha256_text(stdout),
    }


def main(argv: list[str]) -> int:
    if len(argv) != 3 or argv[0] not in ("record", "verify"):
        sys.stderr.write("usage: dit-replay.py record|verify <file.dt> <snapshot.json>\n")
        return 2
    mode, dt_file, snap_path = argv
    snap = run_dt(dt_file)
    if mode == "record":
        os.makedirs(os.path.dirname(os.path.abspath(snap_path)), exist_ok=True)
        with open(snap_path, "w", encoding="utf-8") as f:
            json.dump(snap, f, indent=2)
            f.write("\n")
        print(f"replay recorded: {snap_path} (exit={snap['exit_code']}, sha256={snap['output_sha256'][:12]})")
        return 0

    with open(snap_path, "r", encoding="utf-8") as f:
        expected = json.load(f)
    ok = (
        snap["exit_code"] == expected["exit_code"]
        and snap["output_sha256"] == expected["output_sha256"]
    )
    if ok:
        print(f"replay PASS: {dt_file} matches {snap_path} (sha256={snap['output_sha256'][:12]})")
        return 0
    sys.stderr.write(f"replay FAIL: output drift for {dt_file}\n")
    sys.stderr.write(f"  expected exit={expected['exit_code']} sha256={expected['output_sha256'][:12]}\n")
    sys.stderr.write(f"  actual   exit={snap['exit_code']} sha256={snap['output_sha256'][:12]}\n")
    return 1


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
