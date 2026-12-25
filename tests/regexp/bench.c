/* The C side of bench.py: c engine pattern file bytes: how many matches, one after the other */
#define _GNU_SOURCE
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdint.h>
#include <regex.h>
typedef struct pcre2_code pcre2_code; typedef struct pcre2_md pcre2_md;
pcre2_code *pcre2_compile_8(const char *, size_t, uint32_t, int *, size_t *, void *);
int pcre2_jit_compile_8(pcre2_code *, uint32_t);
pcre2_md *pcre2_match_data_create_from_pattern_8(const pcre2_code *, void *);
int pcre2_match_8(const pcre2_code *, const char *, size_t, size_t, uint32_t, pcre2_md *, void *);
size_t *pcre2_get_ovector_pointer_8(pcre2_md *);
int main(int c, char **v) {
    FILE *f = fopen(v[3], "r"); fseek(f, 0, SEEK_END); long n = ftell(f); rewind(f);
    char *s = malloc(n + 1); if (fread(s, 1, n, f) != (size_t) n) return 1;
    if (c > 4 && atol(v[4]) < n) n = atol(v[4]);
    s[n] = 0; long i = 0, count = 0;
    if (!strcmp(v[1], "none")) { printf("0\n"); return 0; }
    if (!strcmp(v[1], "glibc")) {
        regex_t r; regmatch_t m[1]; if (regcomp(&r, v[2], REG_EXTENDED | REG_NEWLINE)) return 1;
        for (;;) { m[0].rm_so = 0; m[0].rm_eo = n - i; if (regexec(&r, s + i, 1, m, REG_STARTEND)) break; count++; i += m[0].rm_eo + (m[0].rm_eo == m[0].rm_so); if (i > n) break; }
    } else {
        int e; size_t o; pcre2_code *r = pcre2_compile_8(v[2], strlen(v[2]), 0, &e, &o, 0); if (!r) return 1;
        if (!strcmp(v[1], "pcre2-jit") && pcre2_jit_compile_8(r, 1)) return 2;
        pcre2_md *d = pcre2_match_data_create_from_pattern_8(r, 0); int k = 0;
        while (i <= n && (k = pcre2_match_8(r, s, n, i, 0, d, 0)) > 0) { size_t *p = pcre2_get_ovector_pointer_8(d); count++; i = p[1] + (p[1] == p[0]); }
        if (k < -1) printf("error %d ", k);
    }
    printf("%ld\n", count);
}
