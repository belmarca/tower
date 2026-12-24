/* Arithmetic on Church numerals: the number k is a function that takes f to
   "f applied k times". Creating closures and calling through pointers.
   A closure is a struct holding a function pointer and up to two captured
   values. Closures live in an arena that is emptied after every round. */
#include <stdio.h>
#include <stdlib.h>

struct closure;

typedef union {
    long number;
    const struct closure *closure;
} value;

struct closure {
    value (*code)(const struct closure *self, value argument);
    value a, b;
};

#define ARENA_CLOSURES 100000

static struct closure arena[ARENA_CLOSURES];
static long arena_used;

static value make_closure(value (*code)(const struct closure *, value), value a, value b)
{
    if (arena_used == ARENA_CLOSURES) {
        fputs("closures: arena full\n", stderr);
        exit(1);
    }
    struct closure *c = &arena[arena_used++];
    *c = (struct closure){ code, a, b };
    return (value){ .closure = c };
}

static value call(value f, value argument)
{
    return f.closure->code(f.closure, argument);
}

static const value none;

/* zero = (lambda (f) (lambda (x) x)) */
static value zero_2(const struct closure *self, value x) { (void)self; return x; }
static value zero_1(const struct closure *self, value f) { (void)self; (void)f; return make_closure(zero_2, none, none); }
static value church_zero(void) { return make_closure(zero_1, none, none); }

/* successor a = (lambda (f) (lambda (x) (f ((a f) x)))) */
static value successor_2(const struct closure *self, value x) { return call(self->b, call(call(self->a, self->b), x)); }
static value successor_1(const struct closure *self, value f) { return make_closure(successor_2, self->a, f); }
static value church_successor(value a) { return make_closure(successor_1, a, none); }

/* add a b = (lambda (f) (lambda (x) ((a f) ((b f) x)))), which needs a closure
   with three captured values; its inner lambda captures the pair (a, b)
   through the closure of the outer one. */
static value add_2(const struct closure *self, value x)
{
    const struct closure *outer = self->a.closure;
    value f = self->b;
    value af = call(outer->a, f);
    return call(af, call(call(outer->b, f), x));
}
static value add_1(const struct closure *self, value f) { return make_closure(add_2, (value){ .closure = self }, f); }
static value church_add(value a, value b) { return make_closure(add_1, a, b); }

/* multiply a b = (lambda (f) (a (b f))) */
static value multiply_1(const struct closure *self, value f) { return call(self->a, call(self->b, f)); }
static value church_multiply(value a, value b) { return make_closure(multiply_1, a, b); }

/* power a b = (b a) */
static value church_power(value a, value b) { return call(b, a); }

static value church_from_long(long k)
{
    return k == 0 ? church_zero() : church_successor(church_from_long(k - 1));
}

static value increment(const struct closure *self, value x) { (void)self; return (value){ .number = x.number + 1 }; }

static long church_to_long(value a)
{
    return call(call(a, make_closure(increment, none, none)), (value){ .number = 0 }).number;
}

/* a b + a^b */
static long sample(value a, value b)
{
    return church_to_long(church_add(church_multiply(a, b), church_power(a, b)));
}

int main(int argc, char **argv)
{
    long n = argc > 1 ? atol(argv[1]) : 200000;
    long sum = 0;
    for (long i = 0; i < n; i++) {
        value a = church_from_long(2 + i % 5);
        value b = church_from_long(1 + i % 4);
        sum += sample(a, b);
        arena_used = 0;
    }
    printf("%ld\n", sum);
    return 0;
}
