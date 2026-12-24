/* Write a text of n pseudo random words into a byte array, then cut it into
   words and count each in an open addressing hash table with string keys. */
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

/* The "minimal standard" generator of Park and Miller. */
static long next_random(long x) { return x * 16807 % 2147483647; }

#define MAX_WORD_LENGTH 6

/* Append word number k to the text at p: k in base 26, at least two letters,
   and a space. Returns the position after it. */
static char *write_word(char *p, long k)
{
    *p++ = 'a' + k % 26;
    *p++ = 'a' + k / 26 % 26;
    for (k /= 676; k; k /= 26)
        *p++ = 'a' + k % 26;
    *p++ = ' ';
    return p;
}

/* Word numbers are products of two random numbers, so that some words are much
   more frequent than others. */
static char *make_text(long n, long size)
{
    char *text = malloc(size), *p = text;
    memset(text, ' ', size);
    for (long i = 0, x = 42; i < n; i++) {
        long y = next_random(x), z = next_random(y);
        p = write_word(p, (y % 400) * (z % 400));
        x = z;
    }
    return text;
}

struct entry {
    char *word;                         /* NULL if the entry is free */
    size_t length;
    uint64_t hash;
    long count;
};

struct table {
    struct entry *entries;
    size_t capacity;                    /* a power of two */
    size_t used;
};

static void table_init(struct table *table, size_t capacity)
{
    table->entries = calloc(capacity, sizeof *table->entries);
    table->capacity = capacity;
    table->used = 0;
}

static void table_free(struct table *table)
{
    for (size_t i = 0; i < table->capacity; i++)
        free(table->entries[i].word);
    free(table->entries);
}

static uint64_t hash_bytes(const char *s, size_t length)
{
    uint64_t h = 5381;
    for (size_t i = 0; i < length; i++)
        h = h * 33 + (unsigned char)s[i];
    return h;
}

/* The entry for a word, or the free entry where it belongs. */
static struct entry *table_find(const struct table *table, const char *word,
                                size_t length, uint64_t hash)
{
    size_t mask = table->capacity - 1;
    for (size_t i = hash & mask;; i = (i + 1) & mask) {
        struct entry *e = &table->entries[i];
        if (!e->word
            || (e->hash == hash && e->length == length && !memcmp(e->word, word, length)))
            return e;
    }
}

static void table_grow(struct table *table)
{
    struct table bigger;
    table_init(&bigger, 2 * table->capacity);
    bigger.used = table->used;
    for (size_t i = 0; i < table->capacity; i++) {
        const struct entry *e = &table->entries[i];
        if (e->word) *table_find(&bigger, e->word, e->length, e->hash) = *e;
    }
    free(table->entries);
    *table = bigger;
}

static void table_count(struct table *table, const char *word, size_t length)
{
    uint64_t hash = hash_bytes(word, length);
    struct entry *e = table_find(table, word, length, hash);
    if (!e->word) {
        if (2 * (table->used + 1) > table->capacity) {
            table_grow(table);
            e = table_find(table, word, length, hash);
        }
        e->word = malloc(length);
        memcpy(e->word, word, length);
        e->length = length;
        e->hash = hash;
        table->used++;
    }
    e->count++;
}

static bool is_letter(char c) { return c >= 'a' && c <= 'z'; }

static void count_words(struct table *table, const char *text, long size)
{
    const char *end = text + size;
    for (const char *p = text; p < end;)
        if (is_letter(*p)) {
            const char *word = p;
            while (p < end && is_letter(*p)) p++;
            table_count(table, word, p - word);
        } else {
            p++;
        }
}

/* Print the numbers of words and of distinct words, the highest count, and a
   checksum over words and counts. */
static void print_summary(const struct table *table)
{
    long words = 0, different = 0, highest = 0, checksum = 0;
    for (size_t i = 0; i < table->capacity; i++) {
        const struct entry *e = &table->entries[i];
        if (!e->word) continue;
        long sum = 0;
        for (size_t k = 0; k < e->length; k++)
            sum += (unsigned char)e->word[k];
        words += e->count;
        different++;
        if (e->count > highest) highest = e->count;
        checksum += e->count * e->count * sum;
    }
    printf("%ld\n%ld\n%ld\n%ld\n", words, different, highest, checksum);
}

int main(int argc, char **argv)
{
    long n = argc > 1 ? atol(argv[1]) : 6000000;
    long size = n * (MAX_WORD_LENGTH + 1);
    char *text = make_text(n, size);
    struct table table;
    table_init(&table, 16);
    count_words(&table, text, size);
    print_summary(&table);
    table_free(&table);
    free(text);
    return 0;
}
