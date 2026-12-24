/* Sieve of Eratosthenes over a byte array: count the primes below n. */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static long count_primes(long n)
{
    unsigned char *flags = malloc(n);
    memset(flags, 1, n);
    for (long p = 2; p * p < n; p++)
        if (flags[p])
            for (long i = p * p; i < n; i += p)
                flags[i] = 0;
    long count = 0;
    for (long i = 2; i < n; i++)
        count += flags[i];
    free(flags);
    return count;
}

int main(int argc, char **argv)
{
    long n = argc > 1 ? atol(argv[1]) : 50000000;
    printf("%ld\n", count_primes(n));
    return 0;
}
