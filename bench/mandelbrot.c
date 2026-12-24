/* Escape times of the Mandelbrot set on an n by n grid: floating point
   arithmetic in registers, no data structures. */
#include <stdio.h>
#include <stdlib.h>

#define ITERATION_LIMIT 200

static long escape_time(double cr, double ci)
{
    double zr = 0.0, zi = 0.0;
    long k;
    for (k = 0; k < ITERATION_LIMIT; k++) {
        double r2 = zr * zr, i2 = zi * zi;
        if (r2 + i2 > 4.0) break;
        zi = 2.0 * zr * zi + ci;
        zr = r2 - i2 + cr;
    }
    return k;
}

int main(int argc, char **argv)
{
    long n = argc > 1 ? atol(argv[1]) : 1200;
    double scale = 2.0 / (double)n;
    long inside = 0, total = 0;
    for (long y = 0; y < n; y++) {
        double ci = scale * (double)y - 1.0;
        for (long x = 0; x < n; x++) {
            long k = escape_time(scale * (double)x - 1.5, ci);
            if (k == ITERATION_LIMIT) inside++;
            total += k;
        }
    }
    printf("%ld\n%ld\n", inside, total);
    return 0;
}
