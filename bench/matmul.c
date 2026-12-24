/* Multiply two n by n matrices of doubles, stored row by row in flat arrays.
   The second matrix is transposed first, so that the inner loop is a dot
   product of two rows. */
#include <stdio.h>
#include <stdlib.h>

static double *make_matrix(long n)
{
    return malloc(n * n * sizeof(double));
}

static double *transpose(const double *m, long n)
{
    double *t = make_matrix(n);
    for (long i = 0; i < n; i++)
        for (long j = 0; j < n; j++)
            t[i * n + j] = m[j * n + i];
    return t;
}

static double dot_product(const double *a, const double *b, long n)
{
    double sum = 0.0;
    for (long k = 0; k < n; k++)
        sum += a[k] * b[k];
    return sum;
}

static double *multiply(const double *a, const double *b, long n)
{
    double *c = make_matrix(n);
    double *bt = transpose(b, n);
    for (long i = 0; i < n; i++)
        for (long j = 0; j < n; j++)
            c[i * n + j] = dot_product(a + i * n, bt + j * n, n);
    free(bt);
    return c;
}

int main(int argc, char **argv)
{
    long n = argc > 1 ? atol(argv[1]) : 700;
    double *a = make_matrix(n), *b = make_matrix(n);
    for (long i = 0; i < n; i++)
        for (long j = 0; j < n; j++) {
            a[i * n + j] = 1.0 / (double)(i + j + 1);
            b[i * n + j] = (double)(i - j);
        }
    double *c = multiply(a, b, n);
    double sum = 0.0;
    for (long i = 0; i < n * n; i++)
        sum += c[i];
    printf("%ld\n", (long)(1e6 * c[1]));
    printf("%ld\n", (long)(1e6 * sum));
    free(a);
    free(b);
    free(c);
    return 0;
}
