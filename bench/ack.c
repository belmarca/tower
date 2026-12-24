/* Ackermann's function ack(3, n): calls in tail and non-tail position, and
   recursion that gets 2^(n+3) frames deep. */
#include <stdio.h>
#include <stdlib.h>

static long ack(long m, long n)
{
    if (m == 0) return n + 1;
    if (n == 0) return ack(m - 1, 1);
    return ack(m - 1, ack(m, n - 1));
}

int main(int argc, char **argv)
{
    long n = argc > 1 ? atol(argv[1]) : 12;
    printf("%ld\n", ack(3, n));
    return 0;
}
