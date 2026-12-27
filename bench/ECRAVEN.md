# ecraven's r7rs-benchmarks

Written with `TOWER_MEMORY=1200 TOWER_CORES=1 tools/r7rs-benchmarks DIRECTORY --share .1 --runs 5 --system tower,gambit,chez,bigloo --compare` on 27 December 2026, 01:47 to 02:08, d5c5467,
AMD Ryzen 7 PRO 6850U, nothing else at work (load 1 to 1.9 of 16). Seconds that each program shows, so without the time to start; a tenth of the usual number of iterations, least of five runs by turns, one processor, at most 1200 MB for our heap and Gambit's.
Gambit v4.9.7-86, Chez 10.4.1 (optimize-level 2), Bigloo 4.7b. The programs are not part of this repository: https://github.com/ecraven/r7rs-benchmarks.

**Geometric means of the ratio to the fastest system of each program**, over the programs that each gets right: ours 1.09 (56 programs, itself the fastest in 33), Chez 1.79 (57; 12), Gambit 1.93 (55; 3),
Bigloo 2.06 (51; 9). Over the 49 that all four get right: 1.09, 1.79, 1.86, 2.01. Without the programs in which the fastest needs less than 0.05 s, where the clock is too coarse: 1.11 (44), 1.52 (45),
1.67 (43), 1.73 (41).

**Since 25 December** (a588501, as quiet), the time of programs of 0.05 s and more: ours 0.94, Gambit 1.00, Chez 1.00, Bigloo 1.00. Best: pnpoly 0.53, deriv 0.75, mazefun and sboyer 0.77. Worst: mbrotZ 1.14, ack
and quicksort 1.09.

What to keep in mind: where code lies in memory changes the time of a program by up to 20% ([PERFORMANCE](../docs/PERFORMANCE.md)), so small differences say nothing.
`-`: a wrong answer, an error, or more than 120 s. `earley` needs more than the 1200 MB with ours and with Gambit; Chez and Bigloo had no limit. `mperm` needs more with Gambit. Not in the table: `read0`, which nobody gets right (it
tests the syntax of R6RS, too; ours and Gambit fail the same tests as far as compared, Chez and Bigloo do not compile it).

| program | ours | Gambit | Chez | Bigloo | ours / fastest |
|---|--:|--:|--:|--:|--:|
| ack | 0.98 | 1.06 | 0.92 | 1.04 | 1.07 |
| array1 | 0.14 | 0.27 | 0.55 | 0.23 | 1.00 |
| browse | 0.10 | 0.09 | 0.10 | 0.11 | 1.11 |
| bv2string | 0.03 | 0.13 | 0.06 | 0.13 | 1.00 |
| cat | 0.13 | 0.14 | 0.15 | 0.19 | 1.00 |
| chudnovsky | 0.01 | 0.03 | 0.02 | - | 1.00 |
| compiler | 0.08 | 0.19 | 0.14 | - | 1.00 |
| conform | 0.22 | 0.19 | 0.15 | 0.14 | 1.57 |
| cpstak | 2.18 | 2.76 | 2.11 | 9.76 | 1.03 |
| ctak | 0.46 | 1.85 | 0.46 | - | 1.00 |
| deriv | 0.06 | 0.10 | 0.09 | 0.25 | 1.00 |
| destruc | 0.09 | 0.17 | 0.12 | 0.21 | 1.00 |
| diviter | 0.10 | 0.13 | 0.11 | 0.23 | 1.00 |
| divrec | 0.17 | 0.17 | 0.16 | 0.44 | 1.06 |
| dynamic | 0.10 | 0.33 | 0.14 | 0.20 | 1.00 |
| earley | - | - | 3.48 | 4.39 | - |
| equal | 0.28 | 0.27 | 0.42 | - | 1.04 |
| fft | 0.02 | 0.06 | 0.15 | 0.06 | 1.00 |
| fib | 0.22 | 0.37 | 0.51 | 0.38 | 1.00 |
| fibc | 0.04 | 0.13 | 0.03 | 6.60 | 1.33 |
| fibfp | 0.09 | 0.08 | 0.18 | 0.10 | 1.12 |
| gcbench | 0.57 | 4.49 | 0.57 | 1.41 | 1.00 |
| graphs | 0.61 | 1.93 | 0.49 | 5.35 | 1.24 |
| lattice | 0.28 | 0.41 | 0.26 | 0.19 | 1.47 |
| matrix | 0.10 | 0.13 | 0.09 | 0.22 | 1.11 |
| maze | 0.03 | 0.04 | 0.06 | 0.12 | 1.00 |
| mazefun | 0.10 | 0.18 | 0.16 | 0.16 | 1.00 |
| mbrot | 0.04 | 0.22 | 0.45 | 0.21 | 1.00 |
| mbrotZ | 0.74 | 0.59 | 0.36 | - | 2.06 |
| mperm | 0.21 | - | 0.84 | 1.09 | 1.00 |
| nboyer | 0.87 | 2.72 | 1.60 | 2.91 | 1.00 |
| nqueens | 0.36 | 0.47 | 0.34 | 0.49 | 1.06 |
| ntakl | 1.63 | 1.54 | 2.71 | 1.36 | 1.20 |
| nucleic | 0.10 | 0.10 | 0.16 | 0.10 | 1.00 |
| paraffins | 0.14 | 0.39 | 0.49 | 0.47 | 1.00 |
| parsing | 0.21 | 0.17 | 0.21 | 0.11 | 1.91 |
| peval | 0.11 | 0.15 | 0.15 | 0.12 | 1.00 |
| pi | 0.01 | 0.05 | 0.03 | - | 1.00 |
| pnpoly | 0.08 | 0.22 | 0.31 | 0.12 | 1.00 |
| primes | 0.04 | 0.06 | 0.07 | 0.15 | 1.00 |
| puzzle | 0.10 | 0.21 | 0.15 | 0.50 | 1.00 |
| quicksort | 0.38 | 0.30 | 0.28 | 0.22 | 1.73 |
| ray | 0.04 | 0.10 | 0.17 | 0.09 | 1.00 |
| read1 | 0.03 | 0.09 | 0.06 | 0.03 | 1.00 |
| sboyer | 0.48 | 0.85 | 0.75 | 0.86 | 1.00 |
| scheme | 0.22 | 0.25 | 0.21 | 0.27 | 1.05 |
| simplex | 0.08 | 0.13 | 0.16 | 0.12 | 1.00 |
| slatex | 0.25 | 0.45 | 0.33 | 0.29 | 1.00 |
| string | 0.02 | 0.07 | 0.14 | 0.03 | 1.00 |
| sum | 0.09 | 0.13 | 0.18 | 0.13 | 1.00 |
| sum1 | 0.01 | 0.04 | 0.06 | 0.01 | 1.00 |
| sumfp | 0.17 | 0.18 | 0.28 | 0.20 | 1.00 |
| tail | 0.05 | 0.20 | 0.21 | 0.10 | 1.00 |
| tak | 1.23 | 1.27 | 1.29 | 1.23 | 1.00 |
| takl | 1.62 | 1.54 | 2.72 | 1.35 | 1.20 |
| triangl | 0.11 | 0.13 | 0.14 | 0.10 | 1.10 |
| wc | 0.14 | 0.10 | 0.09 | 0.11 | 1.56 |
