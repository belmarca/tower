# Benchmark results

Written by `bench/run.py`; see [README.md](README.md) for what the programs measure and for the caveats. 2026-12-24 02:41, commit 4919285, AMD Ryzen 7 PRO 6850U with Radeon Graphics, gcc (Debian 16.2.0-8) 16.2.0, best of 3 runs, load average at the start 0.7.

## Wall time

In parentheses: relative to the baseline, C -O2.

| program | C -O2 | C -O0 | Gambit gsc | Guile |
|---|--:|--:|--:|--:|
| fib | 313 ms | 1199 ms (3.82×) | 1048 ms (3.34×) | 3805 ms (12.14×) |
| ack | 229 ms | 2002 ms (8.73×) | 1513 ms (6.60×) | 1906 ms (8.31×) |
| nqueens | 443 ms | 973 ms (2.20×) | 825 ms (1.86×) | 1608 ms (3.63×) |
| sieve | 248 ms | 439 ms (1.77×) | 497 ms (2.01×) | 623 ms (2.52×) |
| matmul | 232 ms | 958 ms (4.14×) | 1556 ms (6.72×) | 25013 ms (108.00×) |
| nbody | 267 ms | 1183 ms (4.43×) | 3587 ms (13.44×) | 33684 ms (126.20×) |
| mandelbrot | 262 ms | 731 ms (2.79×) | 1350 ms (5.15×) | 21976 ms (83.82×) |
| spectral-norm | 202 ms | 594 ms (2.93×) | 1920 ms (9.48×) | 21981 ms (108.57×) |
| fannkuch | 154 ms | 381 ms (2.48×) | 431 ms (2.80×) | 915 ms (5.95×) |
| quicksort | 359 ms | 525 ms (1.46×) | 629 ms (1.75×) | 1727 ms (4.81×) |
| binary-trees | 293 ms | 357 ms (1.22×) | 155 ms (0.53×) | 382 ms (1.30×) |
| binary-trees-arena | 31 ms | 79 ms (2.54×) | 155 ms (4.95×) | 382 ms (12.22×) |
| list-ops | 519 ms | 583 ms (1.12×) | 439 ms (0.85×) | 709 ms (1.37×) |
| sha256 | 269 ms | 1868 ms (6.94×) | 3102 ms (11.51×) | 16948 ms (62.92×) |
| word-count | 187 ms | 417 ms (2.23×) | 2297 ms (12.29×) | 4093 ms (21.90×) |
| closures | 228 ms | 635 ms (2.79×) | 469 ms (2.06×) | 2152 ms (9.45×) |
| bytecode | 335 ms | 537 ms (1.60×) | 919 ms (2.74×) | 2050 ms (6.12×) |
| **geometric mean of ratios** | **1.00×** | **2.67×** | **3.55×** | **12.71×** |

## User time

| program | C -O2 | C -O0 | Gambit gsc | Guile |
|---|--:|--:|--:|--:|
| fib | 310 ms | 1198 ms | 1046 ms | 3799 ms |
| ack | 226 ms | 2001 ms | 1512 ms | 1894 ms |
| nqueens | 440 ms | 973 ms | 820 ms | 1563 ms |
| sieve | 243 ms | 434 ms | 488 ms | 618 ms |
| matmul | 223 ms | 953 ms | 1550 ms | 24200 ms |
| nbody | 267 ms | 1179 ms | 3582 ms | 29838 ms |
| mandelbrot | 262 ms | 728 ms | 1346 ms | 19275 ms |
| spectral-norm | 198 ms | 593 ms | 1914 ms | 19520 ms |
| fannkuch | 154 ms | 380 ms | 431 ms | 910 ms |
| quicksort | 356 ms | 517 ms | 625 ms | 1716 ms |
| binary-trees | 289 ms | 355 ms | 133 ms | 355 ms |
| binary-trees-arena | 27 ms | 77 ms | 133 ms | 355 ms |
| list-ops | 479 ms | 542 ms | 351 ms | 621 ms |
| sha256 | 269 ms | 1866 ms | 3100 ms | 15521 ms |
| word-count | 175 ms | 401 ms | 2253 ms | 4063 ms |
| closures | 227 ms | 634 ms | 457 ms | 1823 ms |
| bytecode | 331 ms | 537 ms | 917 ms | 2046 ms |

## Peak resident memory (MiB)

| program | C -O2 | C -O0 | Gambit gsc | Guile |
|---|--:|--:|--:|--:|
| fib | 1.5 | 1.5 (1.03×) | 10.0 (6.73×) | 14.1 (9.44×) |
| ack | 1.9 | 2.5 (1.32×) | 12.2 (6.54×) | 16.8 (9.00×) |
| nqueens | 1.5 | 1.5 (1.01×) | 21.7 (14.52×) | 15.4 (10.35×) |
| sieve | 48.8 | 48.9 (1.00×) | 58.0 (1.19×) | 61.6 (1.26×) |
| matmul | 16.2 | 16.2 (1.00×) | 25.3 (1.56×) | 61.3 (3.77×) |
| nbody | 1.5 | 1.8 (1.22×) | 10.4 (7.02×) | 15.9 (10.71×) |
| mandelbrot | 1.5 | 1.5 (0.97×) | 10.1 (6.59×) | 15.7 (10.25×) |
| spectral-norm | 2.0 | 2.1 (1.07×) | 10.3 (5.17×) | 15.6 (7.80×) |
| fannkuch | 1.5 | 1.5 (0.99×) | 10.3 (6.83×) | 13.8 (9.18×) |
| quicksort | 39.6 | 39.6 (1.00×) | 48.4 (1.22×) | 52.3 (1.32×) |
| binary-trees | 9.5 | 9.5 (1.00×) | 28.8 (3.04×) | 21.8 (2.30×) |
| binary-trees-arena | 7.5 | 7.6 (1.01×) | 28.8 (3.84×) | 21.8 (2.91×) |
| list-ops | 77.9 | 77.9 (1.00×) | 242.5 (3.11×) | 96.2 (1.24×) |
| sha256 | 1.6 | 1.6 (0.99×) | 10.2 (6.26×) | 15.4 (9.50×) |
| word-count | 48.2 | 48.2 (1.00×) | 98.6 (2.05×) | 72.1 (1.50×) |
| closures | 1.6 | 1.6 (0.97×) | 21.7 (13.38×) | 14.8 (9.09×) |
| bytecode | 1.5 | 1.5 (1.00×) | 10.4 (6.89×) | 14.1 (9.38×) |
| **geometric mean of ratios** | **1.00×** | **1.03×** | **4.48×** | **5.00×** |

## Build time

| program | C -O2 | C -O0 | Gambit gsc | Guile |
|---|--:|--:|--:|--:|
| fib | 54 ms | 41 ms | 489 ms | 203 ms |
| ack | 57 ms | 43 ms | 409 ms | 207 ms |
| nqueens | 42 ms | 39 ms | 466 ms | 223 ms |
| sieve | 54 ms | 44 ms | 555 ms | 225 ms |
| matmul | 66 ms | 41 ms | 1010 ms | 274 ms |
| nbody | 82 ms | 45 ms | 1484 ms | 790 ms |
| mandelbrot | 48 ms | 42 ms | 679 ms | 244 ms |
| spectral-norm | 70 ms | 51 ms | 706 ms | 277 ms |
| fannkuch | 58 ms | 39 ms | 608 ms | 295 ms |
| quicksort | 64 ms | 43 ms | 664 ms | 288 ms |
| binary-trees | 127 ms | 34 ms | 574 ms | 255 ms |
| binary-trees-arena | 75 ms | 43 ms | 574 ms | 255 ms |
| list-ops | 57 ms | 44 ms | 568 ms | 242 ms |
| sha256 | 74 ms | 39 ms | 912 ms | 481 ms |
| word-count | 85 ms | 51 ms | 881 ms | 321 ms |
| closures | 67 ms | 55 ms | 590 ms | 277 ms |
| bytecode | 53 ms | 38 ms | 740 ms | 425 ms |

## Size of the program (KiB)

| program | C -O2 | C -O0 | Gambit gsc | Guile |
|---|--:|--:|--:|--:|
| fib | 16 | 16 | 9790 | 90 |
| ack | 16 | 16 | 9786 | 90 |
| nqueens | 16 | 16 | 9796 | 91 |
| sieve | 16 | 16 | 9796 | 91 |
| matmul | 16 | 16 | 9841 | 94 |
| nbody | 16 | 16 | 9907 | 233 |
| mandelbrot | 16 | 16 | 9813 | 91 |
| spectral-norm | 16 | 16 | 9818 | 93 |
| fannkuch | 16 | 16 | 9802 | 93 |
| quicksort | 16 | 16 | 9812 | 94 |
| binary-trees | 20 | 16 | 9808 | 92 |
| binary-trees-arena | 16 | 16 | 9808 | 92 |
| list-ops | 16 | 16 | 9808 | 92 |
| sha256 | 16 | 16 | 9855 | 99 |
| word-count | 16 | 16 | 9839 | 95 |
| closures | 16 | 16 | 9808 | 94 |
| bytecode | 16 | 16 | 9817 | 93 |
