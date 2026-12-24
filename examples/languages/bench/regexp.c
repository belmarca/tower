// Count the dates in a text, by hand: see regexp.scm.
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static char *text;
static long size = 2000000;

static void make_text(void) {
    text = malloc(size);
    memset(text, ' ', size);
    long r = 12345;
    for (long i = 0; i < size - 12; ) {
        char *p = text + i;
        r = (r * 1103515245 + 12345) & 2147483647;
#define DIGIT(k) (48 + (r >> (k)) % 10)
        switch ((r >> 16) % 8) {
        case 0: p[0] = DIGIT(4); p[1] = DIGIT(7); p[2] = '-'; p[3] = DIGIT(9); p[4] = '-'; p[5] = DIGIT(12); i += 7; break;
        case 1: case 2: p[0] = DIGIT(4); p[1] = DIGIT(7); p[2] = DIGIT(11); i += 4; break;
        default: p[0] = 49 + DIGIT(3); p[1] = 49 + DIGIT(8); p[2] = '-'; p[3] = 49 + DIGIT(13); i += 5;
        }
    }
}

static int digit_at(const char *s, long n, long i) { return i < n && s[i] >= '0' && s[i] <= '9'; }
static int dash_at(const char *s, long n, long i) { return i < n && s[i] == '-'; }
static long one_or_two(const char *s, long n, long i) {
    return !digit_at(s, n, i) ? -1 : digit_at(s, n, i + 1) ? i + 2 : i + 1;
}

static long find_date(const char *s, long n, long i) {
    for (; i < n; i++) {
        long j = i;
        while (digit_at(s, n, j)) j++;
        if (j == i || !dash_at(s, n, j) || (j = one_or_two(s, n, j + 1)) < 0) continue;
        if (dash_at(s, n, j) && (j = one_or_two(s, n, j + 1)) >= 0) return j;
    }
    return -1;
}

int main(void) {
    make_text();
    long count = 0;
    for (int round = 0; round < 10; round++)
        for (long i = 0; (i = find_date(text, size, i)) >= 0; ) count++;
    printf("%ld\n", count);
}
