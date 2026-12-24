/* Count the solutions of the n queens problem. The queens placed so far are a
   linked list, most recent column first; its nodes live on the C stack. */
#include <stdbool.h>
#include <stdio.h>
#include <stdlib.h>

struct queen {
    long row;
    const struct queen *next;
};

/* Can a queen go in `row`, one column to the right of the first of `placed`? */
static bool safe(long row, const struct queen *placed)
{
    for (long distance = 1; placed; placed = placed->next, distance++)
        if (placed->row == row
            || placed->row == row + distance
            || placed->row == row - distance)
            return false;
    return true;
}

static long count_solutions(long n, long column, const struct queen *placed)
{
    if (column == n) return 1;
    long total = 0;
    for (long row = 0; row < n; row++)
        if (safe(row, placed)) {
            struct queen queen = { row, placed };
            total += count_solutions(n, column + 1, &queen);
        }
    return total;
}

int main(int argc, char **argv)
{
    long n = argc > 1 ? atol(argv[1]) : 13;
    printf("%ld\n", count_solutions(n, 0, NULL));
    return 0;
}
