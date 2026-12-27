#!/usr/bin/env python3
"""Quick live benchmark for Dit (native, ditc+clang-O3) vs Rust (-O) vs Go."""
import os, re, shutil, statistics, subprocess, tempfile, time

ROOT = os.getcwd()
DIT = os.path.join(ROOT, "build/dit")
SDK = subprocess.check_output(["xcrun", "-sdk", "macosx", "--show-sdk-path"], text=True).strip()
HAS_RUST = shutil.which("rustc") is not None
HAS_GO = shutil.which("go") is not None

def run_best(cmd, runs=7):
    best = float("inf")
    for _ in range(runs):
        t0 = time.perf_counter()
        subprocess.run(cmd, check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        dt = (time.perf_counter() - t0) * 1000.0
        if dt < best:
            best = dt
    return best

def run_rss_and_med(cmd, runs=5):
    times, rsses = [], []
    for _ in range(runs):
        t0 = time.perf_counter()
        r = subprocess.run(["/usr/bin/time", "-l"] + cmd, check=True, stdout=subprocess.DEVNULL, stderr=subprocess.PIPE, text=True)
        dt = (time.perf_counter() - t0) * 1000.0
        m = re.search(r"(\d+)\s+maximum resident set size", r.stderr)
        times.append(dt)
        if m:
            rsses.append(int(m.group(1)) / 1024.0)
    return statistics.median(times), (statistics.median(rsses) if rsses else 0.0)

def compile_dit_native(src_path, out_path):
    s_path = out_path + ".s"
    o_path = out_path + ".o"
    with open(s_path, "w") as f:
        subprocess.run([DIT, "compile", src_path], check=True, stdout=f)
    subprocess.run(["as", "-arch", "arm64", "-o", o_path, s_path], check=True)
    subprocess.run(["ld", "-arch", "arm64", "-dead_strip", "-lSystem", "-syslibroot", SDK, "-e", "_main", "-o", out_path, o_path], check=True)
    subprocess.run(["strip", "-x", out_path], check=False)

def compile_ditc(ditc_bin, src_path, out_path):
    ll_path = out_path + ".ll"
    with open(src_path) as fin, open(ll_path, "w") as fout:
        subprocess.run([ditc_bin], check=True, stdin=fin, stdout=fout)
    subprocess.run(["clang", "-O3", "-Wno-override-module", "-x", "ir", ll_path, "-o", out_path], check=True)
    subprocess.run(["strip", "-x", out_path], check=False)

with tempfile.TemporaryDirectory() as tmp:
    ditc = os.path.join(tmp, "ditc")
    subprocess.run(["clang", "-O3", "-Wno-override-module", "-x", "ir", os.path.join(ROOT, "compiler/ditc.ll"), "-o", ditc], check=True)

    # Workload A: Recursion sum_to(10000, 0) x 5000
    wa_dt = os.path.join(tmp, "wa.dt")
    open(wa_dt, "w").write("f1 ii>i ~ = 0 #0 1 c1 - 0 #1 + 1 0\nf0 >v@i S L0 #0 S L1 #0 S W < 0 #5000 S L1 c1 #10000 #0 L0 + 0 #1 p 1\n")
    wa_nat = os.path.join(tmp, "wa_nat"); compile_dit_native(wa_dt, wa_nat)
    wa_dc = os.path.join(tmp, "wa_dc"); compile_ditc(ditc, wa_dt, wa_dc)
    print("=== Workload A: Recursion sum_to(10000, 0) x 5000 (best of 7) ===")
    print(f"  Dit native: {os.path.getsize(wa_nat)/1024:6.1f} KB | {run_best([wa_nat]):6.2f} ms")
    print(f"  ditc+O3   : {os.path.getsize(wa_dc)/1024:6.1f} KB | {run_best([wa_dc]):6.2f} ms")
    if HAS_RUST:
        wa_rs = os.path.join(tmp, "wa.rs"); wa_rs_b = os.path.join(tmp, "wa_rs")
        open(wa_rs, "w").write("fn s(n:i32,a:i32)->i32{if n==0{a}else{s(n-1,a+n)}}\nfn main(){let mut r=0;for _ in 0..5000{r=s(10000,0);}println!(\"{}\",r);}\n")
        subprocess.run(["rustc", "-O", wa_rs, "-o", wa_rs_b], check=True)
        print(f"  Rust (-O) : {os.path.getsize(wa_rs_b)/1024:6.1f} KB | {run_best([wa_rs_b]):6.2f} ms")
    if HAS_GO:
        wa_go = os.path.join(tmp, "wa.go"); wa_go_b = os.path.join(tmp, "wa_go")
        open(wa_go, "w").write("package main\nimport \"fmt\"\nfunc s(n,a int32) int32 { if n==0 { return a }; return s(n-1,a+n) }\nfunc main(){ var r int32; for i:=0;i<5000;i++ { r=s(10000,0) }; fmt.Println(r) }\n")
        subprocess.run(["go", "build", "-o", wa_go_b, wa_go], check=True)
        print(f"  Go        : {os.path.getsize(wa_go_b)/1024:6.1f} KB | {run_best([wa_go_b]):6.2f} ms")

    # Workload B: Tight while loop sum(1..10000) x 500
    wb_dt = os.path.join(tmp, "wb.dt")
    open(wb_dt, "w").write("f0 >v@i S L0 #0 S L2 #0 S W < 0 #500 S L1 #1 S L2 #0 S W < 1 #10001 S L2 + 2 1 L1 + 1 #1 L0 + 0 #1 p 2\n")
    wb_nat = os.path.join(tmp, "wb_nat"); compile_dit_native(wb_dt, wb_nat)
    wb_dc = os.path.join(tmp, "wb_dc"); compile_ditc(ditc, wb_dt, wb_dc)
    print("\n=== Workload B: Tight while loop sum(1..10000) x 500 (best of 7) ===")
    print(f"  Dit native: {os.path.getsize(wb_nat)/1024:6.1f} KB | {run_best([wb_nat]):6.2f} ms")
    print(f"  ditc+O3   : {os.path.getsize(wb_dc)/1024:6.1f} KB | {run_best([wb_dc]):6.2f} ms")
    if HAS_RUST:
        wb_rs = os.path.join(tmp, "wb.rs"); wb_rs_b = os.path.join(tmp, "wb_rs")
        open(wb_rs, "w").write("fn main(){let mut s=0i32;for _ in 0..500{let mut i=1i32;s=0;while i<10001{s+=i;i+=1;}}println!(\"{}\",s);}\n")
        subprocess.run(["rustc", "-O", wb_rs, "-o", wb_rs_b], check=True)
        print(f"  Rust (-O) : {os.path.getsize(wb_rs_b)/1024:6.1f} KB | {run_best([wb_rs_b]):6.2f} ms")
    if HAS_GO:
        wb_go = os.path.join(tmp, "wb.go"); wb_go_b = os.path.join(tmp, "wb_go")
        open(wb_go, "w").write("package main\nimport \"fmt\"\nfunc main(){ var s int32; for k:=0;k<500;k++ { i:=int32(1); s=0; for i<10001 { s+=i; i++ } }; fmt.Println(s) }\n")
        subprocess.run(["go", "build", "-o", wb_go_b, wb_go], check=True)
        print(f"  Go        : {os.path.getsize(wb_go_b)/1024:6.1f} KB | {run_best([wb_go_b]):6.2f} ms")

    # Workload C: Dynamic Vec(1000) push+sum x 200 (RAII scope k)
    wc_dt = os.path.join(tmp, "wc.dt")
    open(wc_dt, "w").write("f0 >v@i S L0 #0 S L3 #0 S W < 0 #200 S L7 k S L1 D#16 S L2 #0 S W < 2 #1000 S G 1 2 L2 + 2 #1 S L3 #0 S L2 #0 S W < 2 #1000 S L3 + 3 g 1 2 L2 + 2 #1 3 L0 + 0 #1 p 3\n")
    wc_nat = os.path.join(tmp, "wc_nat"); compile_dit_native(wc_dt, wc_nat)
    wc_dc = os.path.join(tmp, "wc_dc"); compile_ditc(ditc, wc_dt, wc_dc)
    print("\n=== Workload C: Dynamic Vec(1000) push+sum x 200 (median of 5, Peak RSS) ===")
    t, r = run_rss_and_med([wc_nat]); print(f"  Dit native: {os.path.getsize(wc_nat)/1024:6.1f} KB | {t:6.2f} ms | {r:7.0f} KB RSS")
    t, r = run_rss_and_med([wc_dc]);  print(f"  ditc+O3   : {os.path.getsize(wc_dc)/1024:6.1f} KB | {t:6.2f} ms | {r:7.0f} KB RSS")
    if HAS_RUST:
        wc_rs = os.path.join(tmp, "wc.rs"); wc_rs_b = os.path.join(tmp, "wc_rs")
        open(wc_rs, "w").write("fn main(){let mut s=0i32;for _ in 0..200{let mut v=Vec::with_capacity(16);for i in 0..1000i32{v.push(i);}s=0;for x in &v{s+=*x;}}println!(\"{}\",s);}\n")
        subprocess.run(["rustc", "-O", wc_rs, "-o", wc_rs_b], check=True)
        t, r = run_rss_and_med([wc_rs_b]); print(f"  Rust (-O) : {os.path.getsize(wc_rs_b)/1024:6.1f} KB | {t:6.2f} ms | {r:7.0f} KB RSS")
    if HAS_GO:
        wc_go = os.path.join(tmp, "wc.go"); wc_go_b = os.path.join(tmp, "wc_go")
        open(wc_go, "w").write("package main\nimport \"fmt\"\nfunc main(){ var s int32; for k:=0;k<200;k++ { v:=make([]int32,0,16); for i:=int32(0);i<1000;i++ { v=append(v,i) }; s=0; for _,x:=range v { s+=x } }; fmt.Println(s) }\n")
        subprocess.run(["go", "build", "-o", wc_go_b, wc_go], check=True)
        t, r = run_rss_and_med([wc_go_b]); print(f"  Go        : {os.path.getsize(wc_go_b)/1024:6.1f} KB | {t:6.2f} ms | {r:7.0f} KB RSS")

    # Workload D: Dynamic Vec(16 -> 200,000 i32) (~800 KB)
    wd_dt = os.path.join(tmp, "wd.dt")
    open(wd_dt, "w").write("f0 >v@i S L0 D#16 S L1 #0 S W < 1 #200000 S G 0 1 L1 + 1 #1 S L2 #0 S L1 #0 S W < 1 #200000 S L2 + 2 g 0 1 L1 + 1 #1 p 2\n")
    wd_nat = os.path.join(tmp, "wd_nat"); compile_dit_native(wd_dt, wd_nat)
    wd_dc = os.path.join(tmp, "wd_dc"); compile_ditc(ditc, wd_dt, wd_dc)
    print("\n=== Workload D: Dynamic Vec(16 -> 200,000 i32) (~800 KB, median of 5, Peak RSS) ===")
    t, r = run_rss_and_med([wd_nat]); print(f"  Dit native: {os.path.getsize(wd_nat)/1024:6.1f} KB | {t:6.2f} ms | {r:7.0f} KB RSS")
    t, r = run_rss_and_med([wd_dc]);  print(f"  ditc+O3   : {os.path.getsize(wd_dc)/1024:6.1f} KB | {t:6.2f} ms | {r:7.0f} KB RSS")
    if HAS_RUST:
        wd_rs = os.path.join(tmp, "wd.rs"); wd_rs_b = os.path.join(tmp, "wd_rs")
        open(wd_rs, "w").write("fn main(){let mut v=Vec::with_capacity(16);for i in 0..200000i32{v.push(i);}let mut s=0i32;for x in &v{s=s.wrapping_add(*x);}println!(\"{}\",s);}\n")
        subprocess.run(["rustc", "-O", wd_rs, "-o", wd_rs_b], check=True)
        t, r = run_rss_and_med([wd_rs_b]); print(f"  Rust (-O) : {os.path.getsize(wd_rs_b)/1024:6.1f} KB | {t:6.2f} ms | {r:7.0f} KB RSS")
    if HAS_GO:
        wd_go = os.path.join(tmp, "wd.go"); wd_go_b = os.path.join(tmp, "wd_go")
        open(wd_go, "w").write("package main\nimport \"fmt\"\nfunc main(){ v:=make([]int32,0,16); for i:=int32(0);i<200000;i++ { v=append(v,i) }; var s int32; for _,x:=range v { s+=x }; fmt.Println(s) }\n")
        subprocess.run(["go", "build", "-o", wd_go_b, wd_go], check=True)
        t, r = run_rss_and_med([wd_go_b]); print(f"  Go        : {os.path.getsize(wd_go_b)/1024:6.1f} KB | {t:6.2f} ms | {r:7.0f} KB RSS")
