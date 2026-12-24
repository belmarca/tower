// The program of the stack machine of vm.scm, by hand.
#include <stdio.h>

int main(void) {
    long steps = 0;
    for (long i = 1; i <= 300000; i++)
        for (long x = i; x != 1; steps++) x = x % 2 == 0 ? x / 2 : x * 3 + 1;
    printf("%ld\n", steps);
}
