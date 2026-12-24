/* Fannkuch-redux (Computer Language Benchmarks Game): go through all
   permutations of 0..n-1, reversing prefixes of each until 0 comes first.
   Indexed access to tiny arrays of small integers. */
#include <stdbool.h>
#include <stdio.h>
#include <stdlib.h>

#define MAX_N 16

/* Reverse elements 0..last of v. */
static void reverse_prefix(long *v, long last)
{
    for (long i = 0, j = last; i < j; i++, j--) {
        long x = v[i];
        v[i] = v[j];
        v[j] = x;
    }
}

static long count_flips(long *v)
{
    long flips = 0;
    for (long first; (first = v[0]) != 0; flips++)
        reverse_prefix(v, first);
    return flips;
}

/* Move the first element of v to position r, shifting the others left. */
static void rotate_prefix(long *v, long r)
{
    long first = v[0];
    for (long i = 0; i < r; i++)
        v[i] = v[i + 1];
    v[r] = first;
}

/* Step `permutation` to the next one, in the order the benchmark prescribes.
   count[r] is the number of rotations of the prefix 0..r still to do.
   Returns false after the last permutation. */
static bool next_permutation(long *permutation, long *count, long n)
{
    for (long r = 1; r < n; r++) {
        rotate_prefix(permutation, r);
        if (--count[r] > 0) return true;
        count[r] = r + 1;
    }
    return false;
}

int main(int argc, char **argv)
{
    long n = argc > 1 ? atol(argv[1]) : 10;
    if (n < 1 || n > MAX_N) return 1;
    long permutation[MAX_N], work[MAX_N], count[MAX_N];
    for (long i = 0; i < n; i++) {
        permutation[i] = i;
        count[i] = i + 1;
    }
    long checksum = 0, most = 0;
    bool even = true;
    do {
        for (long i = 0; i < n; i++)
            work[i] = permutation[i];
        long flips = count_flips(work);
        checksum += even ? flips : -flips;
        if (flips > most) most = flips;
        even = !even;
    } while (next_permutation(permutation, count, n));
    printf("%ld\n%ld\n", checksum, most);
    return 0;
}
