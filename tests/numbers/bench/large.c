/* The same computations as large.scm, with GMP: gcc -O2 large.c -lgmp -o large-gmp */
#include <gmp.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
static mpz_t r, f, g;
static char *s;
static void product_of(mpz_t r, unsigned long a, unsigned long b)
{
    if (a == b) { mpz_set_ui(r, a); return; }
    unsigned long m = (a + b) / 2;
    mpz_t x; mpz_init(x);
    product_of(r, a, m); product_of(x, m + 1, b); mpz_mul(r, r, x);
    mpz_clear(x);
}
static void product(void) { product_of(r, 1, 100000); }
static void simple(void) { mpz_set_ui(r, 1); for (int i = 1; i <= 20000; i++) mpz_mul_ui(r, r, i); }
static void fib_of(mpz_t a, long n)
{
    mpz_t b, c, d; mpz_inits(b, c, d, NULL); mpz_set_ui(a, 0); mpz_set_ui(b, 1);
    for (int bit = 63 - __builtin_clzl(n); bit >= 0; bit--) {
        mpz_mul_2exp(c, b, 1); mpz_sub(c, c, a); mpz_mul(c, c, a);
        mpz_mul(d, a, a); mpz_mul(a, b, b); mpz_add(d, d, a);
        if (n >> bit & 1) { mpz_set(a, d); mpz_add(b, c, d); } else { mpz_swap(a, c); mpz_swap(b, d); }
    }
    mpz_clears(b, c, d, NULL);
}
static void fib(void) { fib_of(r, 10000000); }
static void print_f(void) { free(s); s = mpz_get_str(NULL, 10, f); }
static void print_g(void) { free(s); s = mpz_get_str(NULL, 10, g); }
static void read_f(void) { mpz_set_str(r, s, 10); }
static void pidigits(void)
{
    mpz_t n1, n2, d, t, q3, q4; mpz_inits(n1, n2, d, t, q3, q4, NULL);
    mpz_set_ui(n1, 1); mpz_set_ui(d, 1);
    unsigned long sum = 0;
    for (int i = 0, k = 1; i < 3000;) {
        int k2 = 2 * k + 1;
        mpz_addmul_ui(n2, n1, 2); mpz_mul_ui(n2, n2, k2); mpz_mul_ui(d, d, k2); mpz_mul_ui(n1, n1, k++);
        if (mpz_cmp(n1, n2) > 0) continue;
        mpz_mul_ui(t, n1, 3); mpz_add(t, t, n2); mpz_tdiv_q(q3, t, d);
        mpz_add(t, t, n1); mpz_tdiv_q(q4, t, d);
        if (mpz_cmp(q3, q4)) continue;
        i++; sum = (sum * 10 + mpz_get_ui(q3)) % 1000000007;
        mpz_submul(n2, q3, d); mpz_mul_ui(n2, n2, 10); mpz_mul_ui(n1, n1, 10);
    }
    mpz_set_ui(r, sum);
    mpz_clears(n1, n2, d, t, q3, q4, NULL);
}
static void rsa(int bits, int reps)
{
    mpz_t m, e; mpz_inits(m, e, NULL);
    mpz_ui_pow_ui(m, 3, bits * 1000 / 1585); mpz_add_ui(m, m, 2);
    mpz_ui_pow_ui(e, 2, bits - 1); mpz_sub_ui(e, e, 12345);
    mpz_set_ui(r, 7);
    for (int i = 0; i < reps; i++) { mpz_add_ui(r, r, i); mpz_powm(r, r, e, m); }
    mpz_clears(m, e, NULL);
}
static void rsa_2048(void) { rsa(2048, 10); }
static void rsa_4096(void) { rsa(4096, 3); }
static void timed(const char *name, void (*run)(void), int text)
{
    double best = 1e30;
    for (int i = 0; i < 3; i++) {
        struct timespec a, b;
        clock_gettime(CLOCK_MONOTONIC, &a); run(); clock_gettime(CLOCK_MONOTONIC, &b);
        double t = (b.tv_sec - a.tv_sec) * 1e3 + (b.tv_nsec - a.tv_nsec) / 1e6;
        if (t < best) best = t;
    }
    printf("%s %.3f %lu\n", name, best, text ? strlen(s) : mpz_fdiv_ui(r, 1000000007));
}
int main(void)
{
    mpz_inits(r, f, g, NULL);
    product_of(f, 1, 100000); fib_of(g, 10000000);
    timed("factorial-20000-simple", simple, 0);
    timed("factorial-100000", product, 0);
    timed("factorial-100000-print", print_f, 1);
    timed("factorial-100000-read", read_f, 0);
    timed("fibonacci-10M", fib, 0);
    timed("fibonacci-10M-print", print_g, 1);
    timed("pidigits-3000", pidigits, 0);
    timed("rsa-2048-10x", rsa_2048, 0);
    timed("rsa-4096-3x", rsa_4096, 0);
}
