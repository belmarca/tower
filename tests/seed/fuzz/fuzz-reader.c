/*
** fuzz-reader.c - a deterministic, mutational fuzzer for the seed's reader
**
**     fuzz-reader [iterations [first-seed]]  corpus files...
**
** Each iteration makes an input by mutating a corpus file, or at random, and
** reads all of it, with the GC running very often in one input out of four. The reader must return data or report an error; sanitizers catch the
** rest. What was read is also checked: every value must be well formed, and
** the explicit stack back where it was.
**
** Everything depends only on the seed number, which is printed on failure (see
** the handler below): run with `1 <seed>` to reproduce. The input is left in
** the file `crash`.
*/
#include <setjmp.h>
#include <signal.h>
#include <stdlib.h>
#include <stdio.h>

/* The seed calls exit() to report an error: come back here instead. */
static jmp_buf after_error;
#define exit(status) longjmp(after_error, 1)
#define main seed_main
#include "../../../seed/seed.c"
#undef main
#undef exit

static uint64_t state;
static uint64_t current;                      /* seed number of this iteration */
static unsigned char input[1 << 16];
static size_t size;

static uint32_t rnd(uint32_t n)               /* xorshift64*, 0 <= result < n */
{
    state ^= state >> 12; state ^= state << 25; state ^= state >> 27;
    return (uint32_t)((state * 2685821657736338717ull) >> 32) % n;
}

/* Called when a sanitizer finds something, or by abort(). */
static void save_input(void)
{
    FILE *f = fopen("crash", "wb");
    if (f) { fwrite(input, 1, size, f); fclose(f); }
    fprintf(stdout, "FAIL: reproduce with: fuzz-reader 1 %llu <same corpus>\n", (unsigned long long)current);
    fflush(stdout);
}
void __asan_on_error(void);
void __asan_on_error(void) { save_input(); }
static void on_abort(int signal) { (void)signal; save_input(); }

#define REQUIRE(c) do { if (!(c)) { printf("violated: %s\n", #c); abort(); } } while (0)

/* Is x something the reader may return? Uses the explicit stack, x can be deep. */
static void check_datum(word x)
{
    size_t base = stack_top - stack;
    push(x);
    while (stack_top > stack + base) {
        x = pop();
        if (IS_PAIR(x)) { push(CAR(x)); push(CDR(x)); }
        else if (IS_VECTOR(x)) { for (word i = 0; i < COUNT_OF(x); i++) push(VECTOR_REF(x, i)); }
        else if (IS_SYMBOL(x)) {
            REQUIRE(IS_STRING(SYMBOL_NAME(x)) && STRING_LENGTH(SYMBOL_NAME(x)) > 0);
            REQUIRE(*symbol_entry(STRING_BYTES(SYMBOL_NAME(x)), STRING_LENGTH(SYMBOL_NAME(x)), SYMBOL_HASH(x)) == x);
        }
        else REQUIRE(IS_FIXNUM(x) || IS_FLONUM(x) || IS_STRING(x) || x == TRUE || x == FALSE || x == NIL
                     || (IS_CHAR(x) && CHAR_CODE(x) <= CHAR_MAX_CODE));
    }
}

static const char *const tokens[] = {
    "(", ")", "[", "]", "#(", "#;", "#|", "|#", "'", "`", ",", ",@", ".", " . ", "\"", "\\", "\\x", ";", "\n", " ",
    "#\\", "#\\x", "#\\(", "#\\space", "#t", "#f", "#x", "#x-", "0", "-1", "+", "-", "...", "1e", "1e400", "1e-400",
    ".5", "-.5e-3", "+inf.0", "-nan.0", "1152921504606846975", "-1152921504606846976", "9999999999999999999",
    "\\n\"", "\\x41;", "\xce\xbb", "\xff", "\xf0\x9f", "#", "|", "define", "a", "()", "(())", "#()", "\"\"",
};

static void insert(const void *bytes, size_t n, size_t at)
{
    if (size + n > sizeof input) return;
    memmove(input + at + n, input + at, size - at);
    memcpy(input + at, bytes, n);
    size += n;
}

static void mutate(void)
{
    size_t at = rnd(size + 1), n = 1 + rnd(8);
    unsigned char bytes[64];
    const char *t = tokens[rnd(sizeof tokens / sizeof *tokens)];
    switch (rnd(7)) {
    case 0: if (at < size) input[at] = rnd(256); break;
    case 1: if (at < size) input[at] ^= 1 << rnd(8); break;
    case 2: insert(t, strlen(t), at); break;
    case 3: if (at + n <= size) { memmove(input + at, input + at + n, size - at - n); size -= n; } break;
    case 4:                                   /* copy a piece elsewhere */
        n = rnd(64);
        if (at + n <= size) { memcpy(bytes, input + at, n); insert(bytes, n, rnd(size + 1)); }
        break;
    case 5: size = at; break;                 /* truncate */
    case 6: for (n = rnd(200); n > 0; n--) insert(t, strlen(t), at); break;    /* repeat: deep nesting */
    }
}

/* Forget everything: otherwise the symbols of all inputs would accumulate. */
static void restart(void)
{
    free(heap); free(symbols); free(stack);
    heap = hp = heap_end = symbols = stack = stack_top = stack_end = NULL;
    symbol_count = symbol_capacity = 0;
    constant_count = code_count = 0;
    gc_stress = -1;
    if (setjmp(after_error)) { printf("FAIL: cannot initialize\n"); abort(); }
    initialize();
}

static void read_all(void)
{
    /* A copy of the exact size, so that ASan sees any access beyond the final 0. */
    unsigned char *text = malloc(size + 1);
    memcpy(text, input, size);
    text[size] = 0;
    stack_top = stack;
    in = (struct source){ text, text + size, 0, 1, 1 };
    if (!setjmp(after_error)) {
        word x;
        while ((x = read_datum()) != EOFVAL) {
            REQUIRE(stack_top == stack);
            check_datum(x);
        }
        REQUIRE(in.p == in.end);
    }
    free(text);
}

int main(int argc, char **argv)
{
    const long iterations = argc > 1 ? atol(argv[1]) : 100000;
    const uint64_t first = argc > 2 ? strtoull(argv[2], NULL, 10) : 1;
    long errors = 0;

    signal(SIGABRT, on_abort);
    if (!getenv("VERBOSE") && !freopen("/dev/null", "w", stderr)) return 1;
    file_names = malloc(sizeof *file_names);
    file_names[0] = "fuzz";
    file_count = 1;
    for (long i = 0; i < iterations; i++) {
        current = first + i;
        state = current * 0x9E3779B97F4A7C15ull | 1;
        if (i % 500 == 0) restart();
        gc_stress = rnd(4) == 0 ? (long)rnd(100) : -1;
        size = 0;
        if (argc > 3 && rnd(4)) {             /* a piece of a file */
            FILE *f = fopen(argv[3 + rnd(argc - 3)], "rb");
            if (!f) { printf("FAIL: cannot open corpus\n"); return 1; }
            fseek(f, 0, SEEK_END);
            long length = ftell(f);
            fseek(f, rnd(length + 1), SEEK_SET);
            size = fread(input, 1, 1 + rnd(2000), f);
            fclose(f);
        }
        else for (int k = rnd(60); k > 0; k--) {
            const char *t = tokens[rnd(sizeof tokens / sizeof *tokens)];
            insert(t, strlen(t), size);
        }
        for (int k = rnd(12); k > 0; k--) mutate();
        read_all();
        errors += in.p != in.end;
    }
    printf("fuzz-reader: %ld inputs, about %ld with errors, no failure\n", iterations, errors);
    return 0;
}
