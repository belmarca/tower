# Benchmark results

Written by `bench/run.py`; see [README.md](README.md) for what the programs measure and for the caveats. 2026-12-27 01:42, commit d5c5467, AMD Ryzen 7 PRO 6850U with Radeon Graphics, gcc (Debian 16.2.0-8) 16.2.0, best of 5 runs, load average at the start 0.66.

## Wall time

In parentheses: relative to the baseline, C -O2.

| program | C -O2 | C -O0 | Tower (C) | Tower, --whole | Gambit gsc |
|---|--:|--:|--:|--:|--:|
| fib | 310 ms | 1188 ms (3.83×) | 559 ms (1.80×) | 560 ms (1.80×) | 1066 ms (3.44×) |
| ack | 228 ms | 1960 ms (8.60×) | 459 ms (2.01×) | 461 ms (2.02×) | 1487 ms (6.53×) |
| nqueens | 440 ms | 966 ms (2.20×) | 566 ms (1.29×) | 557 ms (1.27×) | 814 ms (1.85×) |
| sieve | 240 ms | 428 ms (1.78×) | 301 ms (1.25×) | 299 ms (1.25×) | 475 ms (1.98×) |
| matmul | 228 ms | 944 ms (4.14×) | 426 ms (1.87×) | 427 ms (1.87×) | 1550 ms (6.80×) |
| nbody | 263 ms | 1167 ms (4.43×) | 468 ms (1.78×) | 476 ms (1.81×) | 3540 ms (13.44×) |
| mandelbrot | 259 ms | 724 ms (2.80×) | 264 ms (1.02×) | 264 ms (1.02×) | 1333 ms (5.15×) |
| spectral-norm | 201 ms | 587 ms (2.92×) | 300 ms (1.49×) | 290 ms (1.44×) | 1905 ms (9.48×) |
| fannkuch | 152 ms | 379 ms (2.49×) | 208 ms (1.37×) | 211 ms (1.39×) | 427 ms (2.81×) |
| quicksort | 358 ms | 521 ms (1.46×) | 407 ms (1.14×) | 405 ms (1.13×) | 623 ms (1.74×) |
| binary-trees | 285 ms | 353 ms (1.24×) | 60 ms (0.21×) | 61 ms (0.21×) | 151 ms (0.53×) |
| binary-trees-arena | 31 ms | 81 ms (2.57×) | 60 ms (1.92×) | 61 ms (1.94×) | 151 ms (4.80×) |
| list-ops | 516 ms | 572 ms (1.11×) | 166 ms (0.32×) | 179 ms (0.35×) | 446 ms (0.86×) |
| sha256 | 267 ms | 1852 ms (6.93×) | 759 ms (2.84×) | 762 ms (2.85×) | 3030 ms (11.34×) |
| word-count | 182 ms | 410 ms (2.26×) | 496 ms (2.73×) | 499 ms (2.75×) | 2200 ms (12.12×) |
| closures | 214 ms | 594 ms (2.77×) | 377 ms (1.76×) | 391 ms (1.83×) | 426 ms (1.99×) |
| bytecode | 321 ms | 500 ms (1.56×) | 495 ms (1.54×) | 424 ms (1.32×) | 823 ms (2.56×) |
| **geometric mean of ratios** | **1.00×** | **2.67×** | **1.30×** | **1.30×** | **3.53×** |

## User time

| program | C -O2 | C -O0 | Tower (C) | Tower, --whole | Gambit gsc |
|---|--:|--:|--:|--:|--:|
| fib | 307 ms | 1187 ms | 559 ms | 555 ms | 1063 ms |
| ack | 224 ms | 1959 ms | 457 ms | 459 ms | 1473 ms |
| nqueens | 439 ms | 963 ms | 565 ms | 553 ms | 809 ms |
| sieve | 232 ms | 424 ms | 290 ms | 292 ms | 463 ms |
| matmul | 220 ms | 937 ms | 422 ms | 423 ms | 1546 ms |
| nbody | 263 ms | 1167 ms | 463 ms | 473 ms | 3540 ms |
| mandelbrot | 259 ms | 724 ms | 260 ms | 264 ms | 1330 ms |
| spectral-norm | 201 ms | 586 ms | 300 ms | 286 ms | 1897 ms |
| fannkuch | 149 ms | 375 ms | 208 ms | 211 ms | 424 ms |
| quicksort | 346 ms | 515 ms | 400 ms | 393 ms | 615 ms |
| binary-trees | 273 ms | 348 ms | 52 ms | 55 ms | 134 ms |
| binary-trees-arena | 28 ms | 74 ms | 52 ms | 55 ms | 134 ms |
| list-ops | 472 ms | 524 ms | 130 ms | 131 ms | 321 ms |
| sha256 | 267 ms | 1850 ms | 755 ms | 762 ms | 3030 ms |
| word-count | 171 ms | 398 ms | 484 ms | 477 ms | 2156 ms |
| closures | 210 ms | 593 ms | 368 ms | 383 ms | 410 ms |
| bytecode | 317 ms | 497 ms | 491 ms | 421 ms | 818 ms |

## Peak resident memory (MiB)

| program | C -O2 | C -O0 | Tower (C) | Tower, --whole | Gambit gsc |
|---|--:|--:|--:|--:|--:|
| fib | 1.5 | 1.5 (0.98×) | 2.2 (1.46×) | 2.2 (1.46×) | 10.1 (6.79×) |
| ack | 1.8 | 2.5 (1.34×) | 3.2 (1.77×) | 3.1 (1.67×) | 12.2 (6.67×) |
| nqueens | 1.5 | 1.5 (1.00×) | 12.1 (8.14×) | 12.1 (8.08×) | 21.7 (14.56×) |
| sieve | 48.8 | 48.9 (1.00×) | 54.1 (1.11×) | 54.2 (1.11×) | 57.8 (1.18×) |
| matmul | 16.1 | 16.1 (1.00×) | 22.1 (1.37×) | 22.1 (1.37×) | 25.2 (1.56×) |
| nbody | 1.5 | 1.9 (1.27×) | 2.1 (1.39×) | 2.1 (1.41×) | 10.1 (6.76×) |
| mandelbrot | 1.5 | 1.4 (0.95×) | 2.0 (1.36×) | 2.1 (1.36×) | 10.1 (6.69×) |
| spectral-norm | 2.0 | 2.0 (1.00×) | 2.1 (1.05×) | 2.2 (1.12×) | 10.0 (5.06×) |
| fannkuch | 1.5 | 1.5 (1.00×) | 2.1 (1.42×) | 2.1 (1.47×) | 10.3 (7.08×) |
| quicksort | 39.5 | 39.6 (1.00×) | 44.4 (1.12×) | 44.4 (1.12×) | 48.6 (1.23×) |
| binary-trees | 9.4 | 9.5 (1.01×) | 29.1 (3.08×) | 29.1 (3.08×) | 29.0 (3.07×) |
| binary-trees-arena | 7.6 | 7.5 (0.99×) | 29.1 (3.82×) | 29.1 (3.82×) | 29.0 (3.81×) |
| list-ops | 77.8 | 77.9 (1.00×) | 144.9 (1.86×) | 164.1 (2.11×) | 242.2 (3.11×) |
| sha256 | 1.6 | 1.6 (1.05×) | 2.3 (1.47×) | 2.1 (1.31×) | 10.1 (6.45×) |
| word-count | 48.2 | 48.1 (1.00×) | 134.2 (2.79×) | 134.2 (2.79×) | 98.6 (2.05×) |
| closures | 1.6 | 1.6 (0.97×) | 12.2 (7.55×) | 12.0 (7.46×) | 21.8 (13.53×) |
| bytecode | 1.4 | 1.5 (1.04×) | 2.1 (1.46×) | 2.1 (1.43×) | 10.1 (7.03×) |
| **geometric mean of ratios** | **1.00×** | **1.03×** | **1.89×** | **1.89×** | **4.51×** |

## Build time

| program | C -O2 | C -O0 | Tower (C) | Tower, --whole | Gambit gsc |
|---|--:|--:|--:|--:|--:|
| fib | 67 ms | 48 ms | 392 ms | 1432 ms | 511 ms |
| ack | 58 ms | 48 ms | 318 ms | 1431 ms | 497 ms |
| nqueens | 48 ms | 35 ms | 365 ms | 1437 ms | 621 ms |
| sieve | 48 ms | 51 ms | 398 ms | 1450 ms | 649 ms |
| matmul | 64 ms | 44 ms | 605 ms | 1484 ms | 399 ms |
| nbody | 81 ms | 50 ms | 507 ms | 1445 ms | 449 ms |
| mandelbrot | 54 ms | 47 ms | 398 ms | 1463 ms | 354 ms |
| spectral-norm | 75 ms | 51 ms | 651 ms | 1469 ms | 359 ms |
| fannkuch | 67 ms | 44 ms | 318 ms | 1457 ms | 699 ms |
| quicksort | 58 ms | 49 ms | 502 ms | 1470 ms | 764 ms |
| binary-trees | 138 ms | 49 ms | 480 ms | 1447 ms | 628 ms |
| binary-trees-arena | 72 ms | 45 ms | 480 ms | 1447 ms | 628 ms |
| list-ops | 66 ms | 52 ms | 364 ms | 1438 ms | 646 ms |
| sha256 | 72 ms | 51 ms | 673 ms | 1474 ms | 997 ms |
| word-count | 82 ms | 52 ms | 462 ms | 1585 ms | 983 ms |
| closures | 68 ms | 50 ms | 356 ms | 1447 ms | 681 ms |
| bytecode | 55 ms | 41 ms | 445 ms | 1453 ms | 807 ms |

## Size of the program (KiB)

| program | C -O2 | C -O0 | Tower (C) | Tower, --whole | Gambit gsc |
|---|--:|--:|--:|--:|--:|
| fib | 16 | 16 | 407 | 439 | 9790 |
| ack | 16 | 16 | 407 | 435 | 9786 |
| nqueens | 16 | 16 | 410 | 440 | 9796 |
| sieve | 16 | 16 | 413 | 439 | 9796 |
| matmul | 16 | 16 | 436 | 455 | 9841 |
| nbody | 16 | 16 | 431 | 443 | 9907 |
| mandelbrot | 16 | 16 | 411 | 440 | 9813 |
| spectral-norm | 16 | 16 | 429 | 450 | 9818 |
| fannkuch | 16 | 16 | 425 | 442 | 9802 |
| quicksort | 16 | 16 | 429 | 450 | 9812 |
| binary-trees | 20 | 16 | 425 | 447 | 9808 |
| binary-trees-arena | 16 | 16 | 425 | 447 | 9808 |
| list-ops | 16 | 16 | 414 | 437 | 9808 |
| sha256 | 16 | 16 | 443 | 460 | 9855 |
| word-count | 16 | 16 | 457 | 472 | 9839 |
| closures | 16 | 16 | 419 | 439 | 9808 |
| bytecode | 16 | 16 | 421 | 440 | 9817 |
