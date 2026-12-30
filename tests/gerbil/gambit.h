/*
** gambit.h -- what C code written for Gambit says about Scheme values, in terms of ours. For the C in Gerbil's library (std/os, std/net/ssl ...),
** that convert.py turns into procedures of (tower host). Only what that code uses is here. The names are Gambit's: see its include/gambit.h;
** nothing was copied. What looks into Gambit's memory itself (std/debug/heap) cannot work and does not compile.
*/
#include <stdlib.h>
#include <string.h>
#include <errno.h>
#include "word.h"

#define ___SCMOBJ            word
#define ___U8                unsigned char
#define ___S64               int64_t
#define ___CAST(type, x)     ((type)(x))
#define ___NO_ERR            0
#define ___FIX(n)            FIX(n)
#define ___INT(w)            UNFIX(w)
#define ___FIXNUMP(w)        IS_FIXNUM(w)
#define ___CHR(c)            (((word)(c) << 8) | CHAR_BYTE)
#define ___BOOLEAN(x)        ((x) ? TRUE : FALSE)
#define ___FAL               FALSE
#define ___TRU               TRUE
#define ___NUL               NIL
#define ___VOID              VOID
#define ___F64UNBOX(w)       (IS_FIXNUM(w) ? (double)UNFIX(w) : flonum_value(w))
#define ___EXT(name)         name
#define ___release_scmobj(w) ((void)(w))
#ifndef ___LITTLE_ENDIAN
# define ___LITTLE_ENDIAN    1
#endif

/* The bytes in a u8vector, or in a vector of numbers: a record of its type and its bytes (gambit-library.scm). */
static inline unsigned char *gambit_bytes(word w)
{
    return IS_STRING(w) ? STRING_BYTES(w) : STRING_BYTES(RECORD_REF(w, 2));
}
#define ___BODY_AS(w, tag)   gambit_bytes(w)
#define ___U8VECTORSIZE(w)   STRING_LENGTH(w)
#define ___tSUBTYPED         0
#define ___tS64VECTOR        0
#define ___FOREIGN_PTR_FIELD(w) ((void *)(uintptr_t)UNFIX(RECORD_REF(w, 1)))     /* a value of (tower host) */

/* nonnull-UTF-8-string-list: the strings, each with a zero byte after it, as a new array for C. It is freed when the variable goes out of scope. */
__attribute__((unused)) static char **gambit_strings(const unsigned char *bytes, size_t length)
{
    size_t count = 0;
    for (size_t i = 0; i < length; i++) count += !bytes[i];
    char **all = malloc((count + 1) * sizeof *all + length);
    if (!all) abort();
    char *p = memcpy(all + count + 1, bytes, length);
    for (size_t i = 0; i < count; i++) all[i] = p, p += strlen(p) + 1;
    all[count] = NULL;
    return all;
}
__attribute__((unused)) static void gambit_free_strings(char ***all) { free(*all); }
