#!/usr/bin/env python3
"""benchmarks/ai-eval/run_eval.py — Measures source bytes, est. tokens, and binary size across Dit/Rust/Go/Python."""
import json
import os
import shutil
import subprocess
import tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
DIT = os.path.join(ROOT, "build", "dit")
SDK = subprocess.check_output(["xcrun", "-sdk", "macosx", "--show-sdk-path"], text=True).strip()

TASKS = {
    "sum_1_to_5": {
        "dit": 'f0 >v@i S L0#1 S L1#0 S W<0#6 S L1+10 L0+0#1 p 1\n',
        "rust": 'fn main() {\n    let mut i = 1;\n    let mut s = 0;\n    while i < 6 {\n        s += i;\n        i += 1;\n    }\n    println!("{}", s);\n}\n',
        "go": 'package main\nimport "fmt"\nfunc main() {\n    i, s := 1, 0\n    for i < 6 {\n        s += i\n        i++\n    }\n    fmt.Println(s)\n}\n',
        "python": 'i = 1\ns = 0\nwhile i < 6:\n    s += i\n    i += 1\nprint(s)\n',
    },
    "recursive_sum": {
        "dit": 'f1 ii>i ~ = 0 #0 1 c1 - 0 #1 + 1 0\nf0 >v@i p c1 #10 #0\n',
        "rust": 'fn sum(n: i32, acc: i32) -> i32 {\n    if n == 0 { acc } else { sum(n - 1, acc + n) }\n}\nfn main() {\n    println!("{}", sum(10, 0));\n}\n',
        "go": 'package main\nimport "fmt"\nfunc sum(n, acc int32) int32 {\n    if n == 0 { return acc }\n    return sum(n-1, acc+n)\n}\nfunc main() {\n    fmt.Println(sum(10, 0))\n}\n',
        "python": 'def total(n, acc):\n    return acc if n == 0 else total(n - 1, acc + n)\nprint(total(10, 0))\n',
    },
}


def est_tokens(s: str) -> int:
    return max(1, (len(s.encode("utf-8")) + 3) // 4)


def main() -> int:
    report = {}
    with tempfile.TemporaryDirectory() as tmp:
        for task, impls in TASKS.items():
            report[task] = {}
            for lang, src in impls.items():
                entry = {"source_bytes": len(src.encode("utf-8")), "est_tokens": est_tokens(src)}
                if lang == "dit" and os.path.exists(DIT):
                    p = os.path.join(tmp, f"{task}.dt")
                    s = os.path.join(tmp, f"{task}.s")
                    o = os.path.join(tmp, f"{task}.o")
                    b = os.path.join(tmp, f"{task}_dit")
                    open(p, "w").write(src)
                    with open(s, "w") as f:
                        subprocess.run([DIT, "compile", p], check=True, stdout=f)
                    subprocess.run(["as", "-arch", "arm64", "-o", o, s], check=True)
                    subprocess.run(["ld", "-arch", "arm64", "-dead_strip", "-lSystem", "-syslibroot", SDK, "-e", "_main", "-o", b, o], check=True)
                    subprocess.run(["strip", "-x", b], check=False)
                    entry["binary_kb"] = round(os.path.getsize(b) / 1024.0, 1)
                elif lang == "rust" and shutil.which("rustc"):
                    p = os.path.join(tmp, f"{task}.rs")
                    b = os.path.join(tmp, f"{task}_rs")
                    open(p, "w").write(src)
                    subprocess.run(["rustc", "-O", p, "-o", b], check=True)
                    entry["binary_kb"] = round(os.path.getsize(b) / 1024.0, 1)
                elif lang == "go" and shutil.which("go"):
                    p = os.path.join(tmp, f"{task}.go")
                    b = os.path.join(tmp, f"{task}_go")
                    open(p, "w").write(src)
                    subprocess.run(["go", "build", "-o", b, p], check=True)
                    entry["binary_kb"] = round(os.path.getsize(b) / 1024.0, 1)
                report[task][lang] = entry
    print(json.dumps(report, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
