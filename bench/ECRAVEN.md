# ecraven's r7rs-benchmarks

Written with `TOWER_MEMORY=1200 TOWER_CORES=1 tools/r7rs-benchmarks DIRECTORY --share .1 --runs 5 --system tower,gambit,chez,bigloo --compare` on 25 December 2026, 14:52 to 15:12, main a588501,
AMD Ryzen 7 PRO 6850U, nothing else at work (load 1 to 1.5 of 16). Seconds that each program shows, so without the time to start; a tenth of the usual number of iterations, least of five runs by turns, one processor, at most 1200 MB for our heap and Gambit's.
Gambit v4.9.7-86, Chez 10.4.1 (optimize-level 2), Bigloo 4.7b. The programs are not part of this repository: https://github.com/ecraven/r7rs-benchmarks.

**Geometric means of the ratio to the fastest system of each program**, over the programs that each gets right: ours 1.09 (56 programs, itself the fastest in 34), Chez 1.68 (57; 9), Gambit 1.81 (55; 4),
Bigloo 1.98 (51; 10). Over the 49 that all four get right: 1.09, 1.72, 1.79, 1.93. Without the programs in which the fastest needs less than 0.05 s, where the clock is too coarse: 1.12 (44), 1.42 (44), 1.54 (43), 1.68 (40).

**Since this morning** (dd0d705, load 4 to 6), over the 53 programs that were right both times: ours 1.23 -> 1.09, Chez 1.61 -> 1.70, Gambit 1.70 -> 1.83, Bigloo 1.83 -> 1.93. All times are smaller, also those of the others, by
about 29%: the machine was quieter. Ours are smaller by 40%, so about 15% are ours.

What to keep in mind: where code lies in memory changes the time of a program by up to 20% ([PERFORMANCE](../docs/PERFORMANCE.md)), so small differences say nothing.
`-`: a wrong answer, an error, or more than 120 s. `earley` needs more than the 1200 MB with ours and with Gambit; Chez and Bigloo had no limit. `mperm` needs more with Gambit. Not in the table: `read0`, which nobody gets right (it
tests the syntax of R6RS, too; ours and Gambit fail the same tests as far as compared, Chez and Bigloo do not compile it).

| program | ours | Gambit | Chez | Bigloo | ours / fastest |
|---|--:|--:|--:|--:|--:|
| ack | 0.90 | 1.06 | 0.93 | 1.05 | 1.00 |
| array1 | 0.15 | 0.27 | 0.55 | 0.25 | 1.00 |
| browse | 0.11 | 0.09 | 0.10 | 0.11 | 1.17 |
| bv2string | 0.03 | 0.12 | 0.06 | 0.13 | 1.00 |
| cat | 0.13 | 0.14 | 0.15 | 0.19 | 1.00 |
| chudnovsky | 0.01 | 0.03 | 0.02 | - | 1.00 |
| compiler | 0.10 | 0.18 | 0.14 | - | 1.00 |
| conform | 0.23 | 0.19 | 0.15 | 0.14 | 1.67 |
| cpstak | 2.24 | 2.79 | 2.13 | 9.75 | 1.05 |
| ctak | 0.45 | 1.85 | 0.46 | - | 1.00 |
| deriv | 0.08 | 0.10 | 0.09 | 0.24 | 1.00 |
| destruc | 0.09 | 0.17 | 0.12 | 0.20 | 1.00 |
| diviter | 0.10 | 0.13 | 0.11 | 0.22 | 1.00 |
| divrec | 0.17 | 0.17 | 0.16 | 0.45 | 1.07 |
| dynamic | 0.11 | 0.33 | 0.14 | 0.20 | 1.00 |
| earley | - | - | 3.44 | 4.37 | - |
| equal | 0.31 | 0.26 | 0.41 | - | 1.20 |
| fft | 0.02 | 0.07 | 0.15 | 0.06 | 1.00 |
| fib | 0.22 | 0.38 | 0.52 | 0.38 | 1.00 |
| fibc | 0.03 | 0.13 | 0.03 | 6.61 | 1.00 |
| fibfp | 0.09 | 0.08 | 0.18 | 0.10 | 1.16 |
| gcbench | 0.61 | 4.49 | 0.57 | 1.41 | 1.07 |
| graphs | 0.73 | 1.95 | 0.49 | 5.40 | 1.50 |
| lattice | 0.27 | 0.41 | 0.25 | 0.20 | 1.36 |
| matrix | 0.10 | 0.13 | 0.09 | 0.23 | 1.11 |
| maze | 0.05 | 0.05 | 0.06 | 0.12 | 1.00 |
| mazefun | 0.13 | 0.18 | 0.15 | 0.17 | 1.00 |
| mbrot | 0.04 | 0.21 | 0.46 | 0.21 | 1.00 |
| mbrotZ | 0.65 | 0.59 | 0.36 | - | 1.82 |
| mperm | 0.21 | - | 0.81 | 1.09 | 1.00 |
| nboyer | 1.06 | 2.67 | 1.59 | 2.92 | 1.00 |
| nqueens | 0.35 | 0.47 | 0.34 | 0.48 | 1.04 |
| ntakl | 1.62 | 1.55 | 2.67 | 1.35 | 1.20 |
| nucleic | 0.11 | 0.10 | 0.16 | 0.10 | 1.10 |
| paraffins | 0.14 | 0.37 | 0.48 | 0.46 | 1.00 |
| parsing | 0.23 | 0.17 | 0.22 | 0.11 | 2.15 |
| peval | 0.12 | 0.15 | 0.15 | 0.12 | 1.00 |
| pi | 0.02 | 0.05 | 0.03 | - | 1.00 |
| pnpoly | 0.15 | 0.23 | 0.32 | 0.12 | 1.18 |
| primes | 0.04 | 0.07 | 0.07 | 0.15 | 1.00 |
| puzzle | 0.11 | 0.21 | 0.15 | 0.49 | 1.00 |
| quicksort | 0.35 | 0.31 | 0.28 | 0.22 | 1.61 |
| ray | 0.04 | 0.10 | 0.18 | 0.09 | 1.00 |
| read1 | 0.03 | 0.09 | 0.06 | 0.03 | 1.07 |
| sboyer | 0.62 | 0.84 | 0.75 | 0.86 | 1.00 |
| scheme | 0.21 | 0.25 | 0.22 | 0.27 | 1.00 |
| simplex | 0.09 | 0.13 | 0.16 | 0.12 | 1.00 |
| slatex | 0.25 | 0.45 | 0.33 | 0.29 | 1.00 |
| string | 0.02 | 0.06 | 0.14 | 0.03 | 1.00 |
| sum | 0.09 | 0.14 | 0.18 | 0.13 | 1.00 |
| sum1 | 0.01 | 0.04 | 0.06 | 0.01 | 1.00 |
| sumfp | 0.17 | 0.18 | 0.30 | 0.20 | 1.00 |
| tail | 0.04 | 0.19 | 0.22 | 0.10 | 1.00 |
| tak | 1.33 | 1.21 | 1.29 | 1.24 | 1.10 |
| takl | 1.62 | 1.54 | 2.72 | 1.36 | 1.19 |
| triangl | 0.11 | 0.12 | 0.14 | 0.10 | 1.05 |
| wc | 0.14 | 0.10 | 0.09 | 0.11 | 1.46 |
