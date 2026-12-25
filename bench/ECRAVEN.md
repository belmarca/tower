# ecraven's r7rs-benchmarks

Written with `tools/r7rs-benchmarks DIRECTORY --share .1 --runs 5 --compare` on 25 December 2026, 07:10 to 07:30, main dd0d705, AMD Ryzen 7 PRO 6850U, with a few other
jobs of low priority on the 16 processors (load 4 to 6), which all four systems met alike. Seconds that each program shows, so without the time to start; a tenth of the usual number of iterations, least of five runs by turns, one processor, at most 1200 MB for our heap.
Gambit v4.9.7-86, Chez 10.4.1 (optimize-level 2), Bigloo 4.7b. The programs are not part of this repository: https://github.com/ecraven/r7rs-benchmarks.

**Geometric means of the ratio to the fastest system of each program:** ours 1.22 (itself the fastest in 25 programs), Chez 1.60 (12), Gambit 1.70 (5), Bigloo 1.82 (12).

What to keep in mind: where code lies in memory changes the time of a program by up to 20% ([PERFORMANCE](../docs/PERFORMANCE.md)), so small differences say nothing. Ten programs run for less than 0.1 s here.
Not in the table: `compiler`, `earley` and `mbrotZ` (they need more memory or time than was allowed here). `-`: a wrong answer, an error, or more than 100 s; mperm needs more than
the 1200 MB with ours.

| program | ours | Gambit | Chez | Bigloo | ours / fastest |
|---|--:|--:|--:|--:|--:|
| ack | 1.10 | 1.22 | 1.05 | 1.28 | 1.05 |
| array1 | 0.20 | 0.32 | 0.64 | 0.27 | 1.00 |
| browse | 0.27 | 0.11 | 0.12 | 0.14 | 2.45 |
| bv2string | 0.03 | 0.16 | 0.08 | 0.16 | 1.00 |
| cat | 0.21 | 0.18 | 0.18 | 0.23 | 1.17 |
| chudnovsky | 0.02 | 0.03 | 0.02 | - | 1.00 |
| conform | 0.32 | 0.25 | 0.20 | 0.19 | 1.68 |
| cpstak | 2.86 | 3.71 | 2.79 | 12.55 | 1.03 |
| ctak | 1.31 | 2.61 | 0.68 | - | 1.93 |
| deriv | 0.14 | 0.16 | 0.13 | 0.37 | 1.08 |
| destruc | 0.15 | 0.25 | 0.18 | 0.30 | 1.00 |
| diviter | 0.14 | 0.19 | 0.16 | 0.34 | 1.00 |
| divrec | 0.22 | 0.29 | 0.23 | 0.67 | 1.00 |
| dynamic | 0.23 | 0.53 | 0.25 | 0.30 | 1.00 |
| equal | 0.77 | 0.39 | 0.61 | - | 1.97 |
| fft | 0.04 | 0.10 | 0.32 | 0.09 | 1.00 |
| fib | 0.32 | 0.55 | 0.77 | 0.54 | 1.00 |
| fibc | 0.08 | 0.16 | 0.04 | 9.47 | 2.00 |
| fibfp | 0.13 | 0.12 | 0.24 | 0.14 | 1.08 |
| gcbench | 1.08 | 5.57 | 0.74 | 1.68 | 1.46 |
| graphs | 1.09 | 2.63 | 0.66 | 7.56 | 1.65 |
| lattice | 0.36 | 0.54 | 0.34 | 0.26 | 1.38 |
| matrix | 0.18 | 0.19 | 0.13 | 0.35 | 1.38 |
| maze | 0.07 | 0.06 | 0.08 | 0.16 | 1.17 |
| mazefun | 0.18 | 0.25 | 0.22 | 0.24 | 1.00 |
| mbrot | 0.06 | 0.29 | 0.68 | 0.29 | 1.00 |
| mperm | - | - | 1.12 | 1.43 | - |
| nboyer | 1.75 | 3.41 | 2.52 | 3.90 | 1.00 |
| nqueens | 0.48 | 0.59 | 0.44 | 0.63 | 1.09 |
| ntakl | 2.41 | 2.14 | 3.73 | 1.86 | 1.30 |
| nucleic | 0.16 | 0.16 | 0.24 | 0.15 | 1.07 |
| paraffins | 0.32 | 0.50 | 0.68 | 0.65 | 1.00 |
| parsing | 0.37 | 0.25 | 0.31 | 0.16 | 2.31 |
| peval | 0.17 | 0.23 | 0.22 | 0.18 | 1.00 |
| pi | 0.03 | 0.07 | 0.04 | - | 1.00 |
| pnpoly | 0.20 | 0.31 | 0.44 | 0.17 | 1.18 |
| primes | 0.06 | 0.09 | 0.10 | 0.22 | 1.00 |
| puzzle | 0.19 | 0.30 | 0.21 | 0.75 | 1.00 |
| quicksort | 0.54 | 0.44 | 0.41 | 0.31 | 1.74 |
| ray | 0.07 | 0.14 | 0.27 | 0.13 | 1.00 |
| read1 | 0.10 | 0.13 | 0.09 | 0.04 | 2.50 |
| sboyer | 1.11 | 1.16 | 1.13 | 1.21 | 1.00 |
| scheme | 0.34 | 0.34 | 0.29 | 0.39 | 1.17 |
| simplex | 0.16 | 0.18 | 0.24 | 0.18 | 1.00 |
| slatex | 0.36 | 0.57 | 0.44 | 0.36 | 1.00 |
| string | 0.03 | 0.11 | 0.21 | 0.04 | 1.00 |
| sum | 0.12 | 0.19 | 0.25 | 0.19 | 1.00 |
| sum1 | 0.07 | 0.05 | 0.08 | 0.02 | 3.50 |
| sumfp | 0.24 | 0.25 | 0.41 | 0.28 | 1.00 |
| tail | 0.07 | 0.27 | 0.31 | 0.15 | 1.00 |
| tak | 2.00 | 1.82 | 1.88 | 1.77 | 1.13 |
| takl | 2.55 | 2.22 | 3.87 | 1.88 | 1.36 |
| triangl | 0.16 | 0.17 | 0.20 | 0.14 | 1.14 |
| wc | 0.21 | 0.14 | 0.13 | 0.15 | 1.62 |
