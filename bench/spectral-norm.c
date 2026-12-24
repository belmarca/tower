/* Spectral norm of the infinite matrix A(i,j) = 1/((i+j)(i+j+1)/2 + i + 1),
   cut to n by n, by the power method (Computer Language Benchmarks Game). */
#include <math.h>
#include <stdio.h>
#include <stdlib.h>

static double element(long i, long j)
{
    long d = i + j;
    return 1.0 / (double)(d * (d + 1) / 2 + i + 1);
}

/* out := A v */
static void multiply_A(long n, const double *v, double *out)
{
    for (long i = 0; i < n; i++) {
        double sum = 0.0;
        for (long j = 0; j < n; j++)
            sum += element(i, j) * v[j];
        out[i] = sum;
    }
}

/* out := (transpose A) v */
static void multiply_At(long n, const double *v, double *out)
{
    for (long i = 0; i < n; i++) {
        double sum = 0.0;
        for (long j = 0; j < n; j++)
            sum += element(j, i) * v[j];
        out[i] = sum;
    }
}

/* out := (transpose A) A v */
static void multiply_AtA(long n, const double *v, double *out, double *scratch)
{
    multiply_A(n, v, scratch);
    multiply_At(n, scratch, out);
}

static double dot_product(const double *a, const double *b, long n)
{
    double sum = 0.0;
    for (long i = 0; i < n; i++)
        sum += a[i] * b[i];
    return sum;
}

static double spectral_norm(long n)
{
    double *u = malloc(n * sizeof *u);
    double *v = malloc(n * sizeof *v);
    double *scratch = malloc(n * sizeof *scratch);
    for (long i = 0; i < n; i++)
        u[i] = 1.0;
    for (int i = 0; i < 10; i++) {
        multiply_AtA(n, u, v, scratch);
        multiply_AtA(n, v, u, scratch);
    }
    double norm = sqrt(dot_product(u, v, n) / dot_product(v, v, n));
    free(u);
    free(v);
    free(scratch);
    return norm;
}

int main(int argc, char **argv)
{
    long n = argc > 1 ? atol(argv[1]) : 2200;
    printf("%ld\n", (long)(1e9 * spectral_norm(n)));
    return 0;
}
