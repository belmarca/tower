// The program of small.scm in C: lists from malloc, freed after each round; the closures by hand.
#include <stdio.h>
#include <stdlib.h>

static long fib(long n) { return n < 2 ? n : fib(n - 1) + fib(n - 2); }

typedef struct list { long head; struct list *tail; } list;

static list *cons(long x, list *l) { list *p = malloc(sizeof *p); p->head = x; p->tail = l; return p; }
static list *iota(long i, long n) { return i == n ? NULL : cons(i, iota(i + 1, n)); }
static list *map(long (*f)(void *, long), void *data, list *l) {
    if (!l) return NULL;
    long x = f(data, l->head);
    return cons(x, map(f, data, l->tail));
}
static void release(list *l) { while (l) { list *next = l->tail; free(l); l = next; } }

static long triple_plus(void *rounds, long x) { return x * 3 + *(long *)rounds; }
static long note_odd(void *n, long x) { if (x % 2 == 1) ++*(long *)n; return 0; }

int main(void) {
    printf("%ld\n", fib(32));
    long sum = 0;
    for (long rounds = 3000; rounds > 0; rounds--) {
        list *numbers = iota(0, 1000), *l = map(triple_plus, &rounds, numbers);
        long odd = 0;
        list *ignored = map(note_odd, &odd, l);
        for (list *p = l; p; p = p->tail) sum += p->head;
        sum += odd;
        release(numbers); release(l); release(ignored);
    }
    printf("%ld\n", sum);
}
