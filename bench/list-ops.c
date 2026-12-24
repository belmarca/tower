/* Higher order functions on long lists: build, map, filter, reverse and fold
   a linked list of n integers, ten times over. The functions passed around
   take a `context` argument for their free variables, as is usual in C. */
#include <stdbool.h>
#include <stdio.h>
#include <stdlib.h>

struct list {
    long value;
    struct list *next;
};

static struct list *cons(long value, struct list *next)
{
    struct list *l = malloc(sizeof *l);
    l->value = value;
    l->next = next;
    return l;
}

static void free_list(struct list *l)
{
    while (l) {
        struct list *next = l->next;
        free(l);
        l = next;
    }
}

static struct list *count_up(long from, long n)
{
    struct list *l = NULL;
    for (long i = n - 1; i >= 0; i--)
        l = cons(from + i, l);
    return l;
}

static struct list *map(long (*f)(long, void *), void *context, const struct list *l)
{
    struct list *result = NULL, **end = &result;
    for (; l; l = l->next) {
        *end = cons(f(l->value, context), NULL);
        end = &(*end)->next;
    }
    return result;
}

static struct list *filter(bool (*keep)(long, void *), void *context, const struct list *l)
{
    struct list *result = NULL, **end = &result;
    for (; l; l = l->next)
        if (keep(l->value, context)) {
            *end = cons(l->value, NULL);
            end = &(*end)->next;
        }
    return result;
}

static struct list *reverse(const struct list *l)
{
    struct list *result = NULL;
    for (; l; l = l->next)
        result = cons(l->value, result);
    return result;
}

static long fold(long (*f)(long, long, void *), void *context, long acc, const struct list *l)
{
    for (; l; l = l->next)
        acc = f(acc, l->value, context);
    return acc;
}

static long triple_plus(long x, void *context) { return 3 * x + *(long *)context; }
static bool is_1_mod_4(long x, void *context) { (void)context; return (x & 3) == 1; }
static long hash_step(long acc, long x, void *context) { (void)context; return (acc * 31 + x) % 1000003; }

static long one_round(long from, long n)
{
    struct list *numbers = count_up(from, n);
    struct list *tripled = map(triple_plus, &from, numbers);
    struct list *kept = filter(is_1_mod_4, NULL, tripled);
    struct list *reversed = reverse(kept);
    long result = fold(hash_step, NULL, 0, reversed);
    free_list(numbers);
    free_list(tripled);
    free_list(kept);
    free_list(reversed);
    return result;
}

int main(int argc, char **argv)
{
    long n = argc > 1 ? atol(argv[1]) : 1000000;
    long sum = 0;
    for (long round = 0; round < 10; round++)
        sum += one_round(round, n);
    printf("%ld\n", sum);
    return 0;
}
