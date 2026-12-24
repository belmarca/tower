# Benchmark results

Written by `bench/run.py`; see [README.md](README.md) for what the programs measure and for the caveats. 2026-12-24 11:01, commit 0dca27a, AMD Ryzen 7 PRO 6850U with Radeon Graphics, gcc (Debian 16.2.0-8) 16.2.0, best of 5 runs, load average at the start 2.71.

## Wall time

In parentheses: relative to the baseline, C -O2.

| program | C -O2 | C -O0 | Tower (C) | Gambit gsc |
|---|--:|--:|--:|--:|
| fib | 311 ms | 1192 ms (3.83×) | 1566 ms (5.03×) | 1069 ms (3.44×) |
| ack | 228 ms | 1961 ms (8.61×) | 981 ms (4.31×) | 1502 ms (6.59×) |
| nqueens | 440 ms | 965 ms (2.19×) | 950 ms (2.16×) | 818 ms (1.86×) |
| sieve | 244 ms | 433 ms (1.77×) | 326 ms (1.33×) | 485 ms (1.99×) |
| matmul | 231 ms | 954 ms (4.13×) | 575 ms (2.49×) | 1558 ms (6.75×) |
| nbody | 266 ms | 1176 ms (4.43×) | 1822 ms (6.86×) | 3568 ms (13.43×) |
| mandelbrot | 261 ms | 730 ms (2.80×) | 277 ms (1.06×) | 1345 ms (5.16×) |
| spectral-norm | 202 ms | 592 ms (2.93×) | 434 ms (2.15×) | 1925 ms (9.53×) |
| fannkuch | 154 ms | 383 ms (2.49×) | 265 ms (1.72×) | 432 ms (2.81×) |
| quicksort | 361 ms | 526 ms (1.46×) | 735 ms (2.03×) | 632 ms (1.75×) |
| binary-trees | 291 ms | 356 ms (1.22×) | 120 ms (0.41×) | 157 ms (0.54×) |
| binary-trees-arena | 32 ms | 81 ms (2.52×) | 120 ms (3.74×) | 157 ms (4.92×) |
| list-ops | 529 ms | 587 ms (1.11×) | 451 ms (0.85×) | 460 ms (0.87×) |
| sha256 | 270 ms | 1866 ms (6.92×) | 820 ms (3.04×) | 3085 ms (11.44×) |
| word-count | 186 ms | 426 ms (2.29×) | 664 ms (3.57×) | 2234 ms (12.00×) |
| closures | 216 ms | 599 ms (2.77×) | 393 ms (1.82×) | 428 ms (1.98×) |
| bytecode | 325 ms | 505 ms (1.56×) | 416 ms (1.28×) | 831 ms (2.56×) |
| **geometric mean of ratios** | **1.00×** | **2.66×** | **2.02×** | **3.54×** |

## User time

| program | C -O2 | C -O0 | Tower (C) | Gambit gsc |
|---|--:|--:|--:|--:|
| fib | 311 ms | 1192 ms | 1566 ms | 1065 ms |
| ack | 228 ms | 1957 ms | 977 ms | 1501 ms |
| nqueens | 438 ms | 965 ms | 946 ms | 809 ms |
| sieve | 236 ms | 425 ms | 320 ms | 477 ms |
| matmul | 227 ms | 945 ms | 571 ms | 1549 ms |
| nbody | 266 ms | 1174 ms | 1821 ms | 3567 ms |
| mandelbrot | 260 ms | 730 ms | 277 ms | 1337 ms |
| spectral-norm | 202 ms | 591 ms | 429 ms | 1917 ms |
| fannkuch | 151 ms | 382 ms | 261 ms | 427 ms |
| quicksort | 352 ms | 517 ms | 729 ms | 620 ms |
| binary-trees | 286 ms | 355 ms | 107 ms | 136 ms |
| binary-trees-arena | 28 ms | 76 ms | 107 ms | 136 ms |
| list-ops | 491 ms | 537 ms | 361 ms | 341 ms |
| sha256 | 269 ms | 1861 ms | 813 ms | 3080 ms |
| word-count | 177 ms | 421 ms | 657 ms | 2182 ms |
| closures | 208 ms | 598 ms | 392 ms | 415 ms |
| bytecode | 323 ms | 504 ms | 415 ms | 825 ms |

## Peak resident memory (MiB)

| program | C -O2 | C -O0 | Tower (C) | Gambit gsc |
|---|--:|--:|--:|--:|
| fib | 1.5 | 1.5 (1.01×) | 4.2 (2.80×) | 10.2 (6.85×) |
| ack | 1.9 | 2.4 (1.31×) | 4.2 (2.25×) | 12.0 (6.44×) |
| nqueens | 1.5 | 1.5 (1.00×) | 10.2 (6.88×) | 21.6 (14.51×) |
| sieve | 48.9 | 48.8 (1.00×) | 52.3 (1.07×) | 57.9 (1.19×) |
| matmul | 16.1 | 16.2 (1.01×) | 22.2 (1.38×) | 25.2 (1.57×) |
| nbody | 1.5 | 1.9 (1.25×) | 4.3 (2.89×) | 10.2 (6.81×) |
| mandelbrot | 1.4 | 1.4 (1.00×) | 4.2 (2.94×) | 10.3 (7.16×) |
| spectral-norm | 2.0 | 2.0 (1.02×) | 4.3 (2.14×) | 10.1 (5.07×) |
| fannkuch | 1.5 | 1.5 (0.98×) | 4.2 (2.82×) | 10.1 (6.79×) |
| quicksort | 39.6 | 39.6 (1.00×) | 44.2 (1.12×) | 48.1 (1.21×) |
| binary-trees | 9.5 | 9.5 (1.00×) | 62.2 (6.55×) | 29.0 (3.06×) |
| binary-trees-arena | 7.5 | 7.5 (1.00×) | 62.2 (8.28×) | 29.0 (3.87×) |
| list-ops | 77.8 | 77.8 (1.00×) | 196.2 (2.52×) | 242.2 (3.11×) |
| sha256 | 1.6 | 1.6 (0.99×) | 4.3 (2.59×) | 10.2 (6.20×) |
| word-count | 48.2 | 48.3 (1.00×) | 100.2 (2.08×) | 98.5 (2.05×) |
| closures | 1.6 | 1.6 (0.99×) | 10.2 (6.28×) | 21.7 (13.31×) |
| bytecode | 1.4 | 1.5 (1.04×) | 4.2 (2.93×) | 10.1 (7.02×) |
| **geometric mean of ratios** | **1.00×** | **1.03×** | **2.65×** | **4.49×** |

## Build time

| program | C -O2 | C -O0 | Tower (C) | Gambit gsc |
|---|--:|--:|--:|--:|
| fib | 56 ms | 37 ms | 2922 ms | 429 ms |
| ack | 66 ms | 41 ms | 2912 ms | 408 ms |
| nqueens | 45 ms | 37 ms | 2895 ms | 481 ms |
| sieve | 57 ms | 41 ms | 2938 ms | 514 ms |
| matmul | 72 ms | 41 ms | 3066 ms | 1023 ms |
| nbody | 83 ms | 58 ms | 3052 ms | 1507 ms |
| mandelbrot | 54 ms | 43 ms | 2965 ms | 712 ms |
| spectral-norm | 70 ms | 52 ms | 3034 ms | 703 ms |
| fannkuch | 64 ms | 40 ms | 2996 ms | 625 ms |
| quicksort | 60 ms | 44 ms | 3010 ms | 692 ms |
| binary-trees | 132 ms | 46 ms | 2992 ms | 555 ms |
| binary-trees-arena | 85 ms | 42 ms | 2992 ms | 555 ms |
| list-ops | 57 ms | 45 ms | 2989 ms | 594 ms |
| sha256 | 73 ms | 45 ms | 3032 ms | 972 ms |
| word-count | 89 ms | 59 ms | 3052 ms | 867 ms |
| closures | 82 ms | 44 ms | 2972 ms | 574 ms |
| bytecode | 54 ms | 44 ms | 3029 ms | 698 ms |

## Size of the program (KiB)

| program | C -O2 | C -O0 | Tower (C) | Gambit gsc |
|---|--:|--:|--:|--:|
| fib | 16 | 16 | 510 | 9790 |
| ack | 16 | 16 | 510 | 9786 |
| nqueens | 16 | 16 | 515 | 9796 |
| sieve | 16 | 16 | 515 | 9796 |
| matmul | 16 | 16 | 554 | 9841 |
| nbody | 16 | 16 | 575 | 9907 |
| mandelbrot | 16 | 16 | 515 | 9813 |
| spectral-norm | 16 | 16 | 546 | 9818 |
| fannkuch | 16 | 16 | 526 | 9802 |
| quicksort | 16 | 16 | 529 | 9812 |
| binary-trees | 20 | 16 | 520 | 9808 |
| binary-trees-arena | 16 | 16 | 520 | 9808 |
| list-ops | 16 | 16 | 521 | 9808 |
| sha256 | 16 | 16 | 557 | 9855 |
| word-count | 16 | 16 | 564 | 9839 |
| closures | 16 | 16 | 531 | 9808 |
| bytecode | 16 | 16 | 520 | 9817 |
