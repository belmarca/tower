/* Naive Fibonacci: procedure calls and integer arithmetic, nothing else. */
#include <stdio.h>
#include <stdlib.h>

static long fib(long n)
{
    return n < 2 ? n : fib(n - 1) + fib(n - 2);
}

int main(int argc, char **argv)
{
    long n = argc > 1 ? atol(argv[1]) : 42;
    printf("%ld\n", fib(n));
    return 0;
}
