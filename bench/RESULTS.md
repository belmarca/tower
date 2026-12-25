# Benchmark results

Written by `bench/run.py`; see [README.md](README.md) for what the programs measure and for the caveats. 2026-12-25 07:03, commit dd0d705, AMD Ryzen 7 PRO 6850U with Radeon Graphics, gcc (Debian 16.2.0-8) 16.2.0, best of 5 runs, load average at the start 4.42.

## Wall time

In parentheses: relative to the baseline, C -O2.

| program | C -O2 | C -O0 | Tower (C) | Tower, --whole | Gambit gsc |
|---|--:|--:|--:|--:|--:|
| fib | 343 ms | 1316 ms (3.84×) | 617 ms (1.80×) | 626 ms (1.83×) | 1148 ms (3.35×) |
| ack | 248 ms | 2186 ms (8.83×) | 626 ms (2.53×) | 615 ms (2.48×) | 1659 ms (6.70×) |
| nqueens | 474 ms | 1054 ms (2.22×) | 676 ms (1.43×) | 681 ms (1.44×) | 891 ms (1.88×) |
| sieve | 261 ms | 464 ms (1.78×) | 350 ms (1.34×) | 345 ms (1.32×) | 527 ms (2.02×) |
| matmul | 249 ms | 1026 ms (4.11×) | 625 ms (2.51×) | 623 ms (2.50×) | 1695 ms (6.80×) |
| nbody | 286 ms | 1263 ms (4.41×) | 1982 ms (6.92×) | 1947 ms (6.80×) | 3874 ms (13.53×) |
| mandelbrot | 276 ms | 776 ms (2.81×) | 291 ms (1.06×) | 289 ms (1.05×) | 1442 ms (5.22×) |
| spectral-norm | 215 ms | 644 ms (3.00×) | 442 ms (2.06×) | 451 ms (2.10×) | 2075 ms (9.66×) |
| fannkuch | 166 ms | 410 ms (2.47×) | 254 ms (1.53×) | 258 ms (1.56×) | 465 ms (2.80×) |
| quicksort | 383 ms | 567 ms (1.48×) | 629 ms (1.64×) | 626 ms (1.63×) | 677 ms (1.77×) |
| binary-trees | 312 ms | 381 ms (1.22×) | 73 ms (0.24×) | 95 ms (0.30×) | 173 ms (0.55×) |
| binary-trees-arena | 34 ms | 85 ms (2.51×) | 73 ms (2.15×) | 95 ms (2.79×) | 173 ms (5.06×) |
| list-ops | 558 ms | 620 ms (1.11×) | 285 ms (0.51×) | 270 ms (0.48×) | 480 ms (0.86×) |
| sha256 | 288 ms | 2010 ms (6.99×) | 848 ms (2.95×) | 847 ms (2.94×) | 3348 ms (11.64×) |
| word-count | 201 ms | 470 ms (2.34×) | 630 ms (3.13×) | 628 ms (3.12×) | 2412 ms (12.00×) |
| closures | 232 ms | 640 ms (2.75×) | 417 ms (1.79×) | 401 ms (1.73×) | 461 ms (1.98×) |
| bytecode | 344 ms | 546 ms (1.58×) | 513 ms (1.49×) | 463 ms (1.35×) | 892 ms (2.59×) |
| **geometric mean of ratios** | **1.00×** | **2.68×** | **1.63×** | **1.63×** | **3.56×** |

## User time

| program | C -O2 | C -O0 | Tower (C) | Tower, --whole | Gambit gsc |
|---|--:|--:|--:|--:|--:|
| fib | 340 ms | 1300 ms | 608 ms | 615 ms | 1133 ms |
| ack | 241 ms | 2159 ms | 612 ms | 605 ms | 1635 ms |
| nqueens | 466 ms | 1040 ms | 665 ms | 673 ms | 866 ms |
| sieve | 254 ms | 451 ms | 341 ms | 325 ms | 513 ms |
| matmul | 239 ms | 1010 ms | 616 ms | 613 ms | 1668 ms |
| nbody | 280 ms | 1245 ms | 1956 ms | 1926 ms | 3828 ms |
| mandelbrot | 273 ms | 769 ms | 285 ms | 276 ms | 1425 ms |
| spectral-norm | 205 ms | 638 ms | 434 ms | 444 ms | 2048 ms |
| fannkuch | 163 ms | 403 ms | 247 ms | 252 ms | 452 ms |
| quicksort | 371 ms | 551 ms | 615 ms | 611 ms | 659 ms |
| binary-trees | 299 ms | 369 ms | 65 ms | 88 ms | 146 ms |
| binary-trees-arena | 29 ms | 78 ms | 65 ms | 88 ms | 146 ms |
| list-ops | 500 ms | 567 ms | 216 ms | 213 ms | 335 ms |
| sha256 | 281 ms | 1983 ms | 832 ms | 834 ms | 3304 ms |
| word-count | 187 ms | 453 ms | 614 ms | 618 ms | 2355 ms |
| closures | 230 ms | 630 ms | 409 ms | 388 ms | 439 ms |
| bytecode | 340 ms | 539 ms | 509 ms | 455 ms | 882 ms |

## Peak resident memory (MiB)

| program | C -O2 | C -O0 | Tower (C) | Tower, --whole | Gambit gsc |
|---|--:|--:|--:|--:|--:|
| fib | 1.5 | 1.5 (1.00×) | 4.1 (2.77×) | 4.0 (2.72×) | 10.2 (6.84×) |
| ack | 1.9 | 2.5 (1.32×) | 4.9 (2.59×) | 4.8 (2.57×) | 12.0 (6.37×) |
| nqueens | 1.4 | 1.5 (1.01×) | 10.2 (7.10×) | 10.2 (7.12×) | 21.5 (14.97×) |
| sieve | 48.9 | 48.8 (1.00×) | 52.1 (1.07×) | 52.1 (1.07×) | 57.9 (1.19×) |
| matmul | 16.1 | 16.1 (1.00×) | 20.1 (1.25×) | 20.2 (1.25×) | 25.3 (1.57×) |
| nbody | 1.4 | 1.9 (1.30×) | 4.1 (2.88×) | 4.1 (2.87×) | 10.3 (7.17×) |
| mandelbrot | 1.5 | 1.4 (0.96×) | 4.2 (2.77×) | 4.1 (2.72×) | 10.2 (6.80×) |
| spectral-norm | 2.0 | 2.0 (1.00×) | 4.1 (2.08×) | 4.1 (2.08×) | 10.0 (5.08×) |
| fannkuch | 1.5 | 1.4 (0.96×) | 4.1 (2.74×) | 4.1 (2.74×) | 10.2 (6.81×) |
| quicksort | 39.6 | 39.6 (1.00×) | 44.1 (1.11×) | 44.1 (1.11×) | 48.4 (1.22×) |
| binary-trees | 9.4 | 9.5 (1.00×) | 26.1 (2.77×) | 34.2 (3.62×) | 28.8 (3.05×) |
| binary-trees-arena | 7.6 | 7.6 (1.00×) | 26.1 (3.46×) | 34.2 (4.52×) | 28.8 (3.82×) |
| list-ops | 77.9 | 77.8 (1.00×) | 136.2 (1.75×) | 143.4 (1.84×) | 242.3 (3.11×) |
| sha256 | 1.6 | 1.6 (1.00×) | 4.1 (2.64×) | 4.1 (2.61×) | 10.1 (6.48×) |
| word-count | 48.1 | 48.2 (1.00×) | 100.3 (2.08×) | 100.2 (2.08×) | 98.5 (2.05×) |
| closures | 1.6 | 1.6 (1.04×) | 10.1 (6.49×) | 10.1 (6.46×) | 21.9 (14.00×) |
| bytecode | 1.5 | 1.4 (0.94×) | 4.1 (2.68×) | 4.1 (2.67×) | 10.3 (6.71×) |
| **geometric mean of ratios** | **1.00×** | **1.03×** | **2.44×** | **2.48×** | **4.51×** |

## Build time

| program | C -O2 | C -O0 | Tower (C) | Tower, --whole | Gambit gsc |
|---|--:|--:|--:|--:|--:|
| fib | 65 ms | 46 ms | 332 ms | 3196 ms | 542 ms |
| ack | 66 ms | 41 ms | 366 ms | 3215 ms | 538 ms |
| nqueens | 50 ms | 44 ms | 422 ms | 3286 ms | 631 ms |
| sieve | 52 ms | 47 ms | 319 ms | 3198 ms | 650 ms |
| matmul | 64 ms | 52 ms | 493 ms | 3587 ms | 1201 ms |
| nbody | 87 ms | 56 ms | 1174 ms | 4167 ms | 1766 ms |
| mandelbrot | 50 ms | 47 ms | 348 ms | 3235 ms | 823 ms |
| spectral-norm | 76 ms | 57 ms | 731 ms | 3652 ms | 855 ms |
| fannkuch | 69 ms | 47 ms | 378 ms | 3330 ms | 710 ms |
| quicksort | 62 ms | 40 ms | 413 ms | 3414 ms | 798 ms |
| binary-trees | 137 ms | 47 ms | 464 ms | 3324 ms | 654 ms |
| binary-trees-arena | 81 ms | 47 ms | 464 ms | 3324 ms | 654 ms |
| list-ops | 65 ms | 46 ms | 364 ms | 3261 ms | 719 ms |
| sha256 | 72 ms | 53 ms | 851 ms | 3849 ms | 1122 ms |
| word-count | 90 ms | 58 ms | 435 ms | 3665 ms | 1055 ms |
| closures | 74 ms | 47 ms | 339 ms | 3259 ms | 695 ms |
| bytecode | 54 ms | 46 ms | 537 ms | 3412 ms | 838 ms |

## Size of the program (KiB)

| program | C -O2 | C -O0 | Tower (C) | Tower, --whole | Gambit gsc |
|---|--:|--:|--:|--:|--:|
| fib | 16 | 16 | 433 | 434 | 9790 |
| ack | 16 | 16 | 433 | 434 | 9786 |
| nqueens | 16 | 16 | 440 | 439 | 9796 |
| sieve | 16 | 16 | 435 | 430 | 9796 |
| matmul | 16 | 16 | 455 | 449 | 9841 |
| nbody | 16 | 16 | 492 | 477 | 9907 |
| mandelbrot | 16 | 16 | 437 | 431 | 9813 |
| spectral-norm | 16 | 16 | 457 | 453 | 9818 |
| fannkuch | 16 | 16 | 447 | 441 | 9802 |
| quicksort | 16 | 16 | 452 | 441 | 9812 |
| binary-trees | 20 | 16 | 447 | 444 | 9808 |
| binary-trees-arena | 16 | 16 | 447 | 444 | 9808 |
| list-ops | 16 | 16 | 446 | 440 | 9808 |
| sha256 | 16 | 16 | 475 | 464 | 9855 |
| word-count | 16 | 16 | 483 | 466 | 9839 |
| closures | 16 | 16 | 447 | 442 | 9808 |
| bytecode | 16 | 16 | 450 | 440 | 9817 |
