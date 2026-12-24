/* Sort an array of n pseudo random integers with a hand-written quicksort. */
#include <stdbool.h>
#include <stdio.h>
#include <stdlib.h>

/* The "minimal standard" generator of Park and Miller. */
static long next_random(long x) { return x * 16807 % 2147483647; }

/* Sort elements low..high of v. */
static void quicksort(long *v, long low, long high)
{
    if (low >= high) return;
    long pivot = v[(low + high) / 2];
    long i = low, j = high;
    for (;;) {
        while (v[i] < pivot) i++;
        while (v[j] > pivot) j--;
        if (i >= j) break;
        long x = v[i];
        v[i++] = v[j];
        v[j--] = x;
    }
    if (i == j) {
        i++;
        j--;
    }
    quicksort(v, low, j);
    quicksort(v, i, high);
}

static bool sorted(const long *v, long n)
{
    for (long i = 1; i < n; i++)
        if (v[i - 1] > v[i]) return false;
    return true;
}

/* Depends on the order of the elements. */
static long checksum(const long *v, long n)
{
    long sum = 0;
    for (long i = 0; i < n; i++)
        sum = (sum * 31 + v[i]) % 1000000007;
    return sum;
}

int main(int argc, char **argv)
{
    long n = argc > 1 ? atol(argv[1]) : 5000000;
    long *v = malloc(n * sizeof *v);
    for (long i = 0, x = 42; i < n; i++, x = next_random(x))
        v[i] = x;
    quicksort(v, 0, n - 1);
    puts(sorted(v, n) ? "sorted" : "NOT SORTED");
    printf("%ld\n", checksum(v, n));
    free(v);
    return 0;
}
