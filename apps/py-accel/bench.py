#!/usr/bin/env python3
"""Benchmark: pure Python vs 16 KB Dit native .dylib micro-plugin loaded via ctypes."""
import ctypes
import os
import subprocess
import time

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
DT = os.path.join(ROOT, "apps", "py-accel", "math_kernel.dt")
DYLIB = os.path.join(ROOT, "build", "libdit_accel.dylib")


def py_sum_range_mod(n: int, mod: int) -> int:
    s = 0
    for i in range(1, n + 1):
        s = (s + i) % mod
    return s


def py_is_prime(n: int) -> int:
    if n < 2:
        return 0
    i = 2
    while i * i <= n:
        if n % i == 0:
            return 0
        i += 1
    return 1


def py_count_primes(limit: int) -> int:
    cnt = 0
    for i in range(2, limit + 1):
        if py_is_prime(i):
            cnt += 1
    return cnt


def main() -> int:
    if not os.path.exists(DYLIB):
        subprocess.run([os.path.join(ROOT, "dit"), "build", "--plugin", DT, DYLIB], check=True)

    lib = ctypes.CDLL(DYLIB)
    lib.dit_f0.argtypes = [ctypes.c_int, ctypes.c_int]
    lib.dit_f0.restype = ctypes.c_int
    lib.dit_f2.argtypes = [ctypes.c_int]
    lib.dit_f2.restype = ctypes.c_int

    size_kb = os.path.getsize(DYLIB) / 1024.0
    print(f"Loaded Dit plugin: {DYLIB} ({size_kb:.1f} KB)\n")

    # 1. sum_range_mod(200_000, 1_000_000)
    n, mod = 200_000, 1_000_000
    t0 = time.perf_counter()
    p_sum = py_sum_range_mod(n, mod)
    t_py_sum = (time.perf_counter() - t0) * 1000.0

    t0 = time.perf_counter()
    d_sum = lib.dit_f0(n, mod)
    t_dit_sum = (time.perf_counter() - t0) * 1000.0
    assert p_sum == d_sum, f"mismatch sum: py={p_sum} dit={d_sum}"

    # 2. count_primes(100_000)
    limit = 100_000
    t0 = time.perf_counter()
    p_pr = py_count_primes(limit)
    t_py_pr = (time.perf_counter() - t0) * 1000.0

    t0 = time.perf_counter()
    d_pr = lib.dit_f2(limit)
    t_dit_pr = (time.perf_counter() - t0) * 1000.0
    assert p_pr == d_pr, f"mismatch primes: py={p_pr} dit={d_pr}"

    print(f"sum_range_mod({n}, {mod}) = {d_sum}")
    print(f"  Python : {t_py_sum:8.2f} ms")
    print(f"  Dit    : {t_dit_sum:8.2f} ms  ({t_py_sum / t_dit_sum:.1f}x faster)")
    print(f"\ncount_primes({limit}) = {d_pr}")
    print(f"  Python : {t_py_pr:8.2f} ms")
    print(f"  Dit    : {t_dit_pr:8.2f} ms  ({t_py_pr / t_dit_pr:.1f}x faster)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
