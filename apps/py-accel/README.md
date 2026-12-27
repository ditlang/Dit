# Python Accelerator Plugin (Dit `.dylib`)

Contoh nyata *killer use case* Dit: mengompilasi kernel logika panas menjadi **micro-plugin native ~16 KB** (`.dylib`) dengan `./dit build --plugin`, lalu memanggilnya langsung dari Python via `ctypes.CDLL` tanpa Cython, PyO3, atau compiler C.

## Jalankan

```sh
./dit build --plugin apps/py-accel/math_kernel.dt build/libdit_accel.dylib
python3 -B apps/py-accel/bench.py
```

## Isi Kernel (`math_kernel.dt`)

- `dit_f0(n, mod)` — `sum(1..n) % mod`
- `dit_f1(n)` — `is_prime(n)`
- `dit_f2(limit)` — `count_primes(limit)`
