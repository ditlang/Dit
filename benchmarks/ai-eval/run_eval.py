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
    "clamp_range": {
        "dit": 'f1 iii>i ~ < 0 1 1 ~ > 0 2 2 0\nf0 >v@i p c1 #150 #0 #100\n',
        "rust": 'fn clamp(x: i32, lo: i32, hi: i32) -> i32 {\n    if x < lo { lo } else if x > hi { hi } else { x }\n}\nfn main() {\n    println!("{}", clamp(150, 0, 100));\n}\n',
        "go": 'package main\nimport "fmt"\nfunc clamp(x, lo, hi int32) int32 {\n    if x < lo { return lo }\n    if x > hi { return hi }\n    return x\n}\nfunc main() {\n    fmt.Println(clamp(150, 0, 100))\n}\n',
        "python": 'def clamp(x, lo, hi):\n    return lo if x < lo else hi if x > hi else x\nprint(clamp(150, 0, 100))\n',
    },
    "http_route_code": {
        "dit": 'f1 ii>i ~ = 0 #71 ~ = 1 #104 #200 #404 #404\nf0 >v@i p c1 #71 #104\n',
        "rust": 'fn route(method: u8, path: u8) -> i32 {\n    if method == b\'G\' && path == b\'h\' { 200 } else { 404 }\n}\nfn main() {\n    println!("{}", route(b\'G\', b\'h\'));\n}\n',
        "go": 'package main\nimport "fmt"\nfunc route(method, path byte) int {\n    if method == \'G\' && path == \'h\' { return 200 }\n    return 404\n}\nfunc main() {\n    fmt.Println(route(\'G\', \'h\'))\n}\n',
        "python": 'def route(method, path):\n    return 200 if method == ord("G") and path == ord("h") else 404\nprint(route(ord("G"), ord("h")))\n',
    },
    "mul_div_safe": {
        "dit": 'f0 >v@i p K #1000000 #1000000 #1000\n',
        "rust": 'fn main() {\n    let r = ((1_000_000i64 * 1_000_000i64) / 1_000i64) as i32;\n    println!("{}", r);\n}\n',
        "go": 'package main\nimport "fmt"\nfunc main() {\n    r := int32((int64(1000000) * int64(1000000)) / int64(1000))\n    fmt.Println(r)\n}\n',
        "python": 'print((1_000_000 * 1_000_000) // 1_000)\n',
    },
    "heap_array_sum": {
        "dit": 'f0 >v@i S L0 H#2 S [ 0 #19 S [ + 0 #1 #23 p + ] 0 ] + 0 #1\n',
        "rust": 'fn main() {\n    let a = [19i32, 23i32];\n    println!("{}", a[0] + a[1]);\n}\n',
        "go": 'package main\nimport "fmt"\nfunc main() {\n    a := []int32{19, 23}\n    fmt.Println(a[0] + a[1])\n}\n',
        "python": 'a = [19, 23]\nprint(a[0] + a[1])\n',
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
