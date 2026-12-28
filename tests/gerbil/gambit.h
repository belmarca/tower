/* gambit.h -- the macros that C code in Gerbil programs uses (Gambit's include/gambit.h.in, Marc Feeley), for the values of Tower: runtime/c/word.h.
   Integers there are fixnums, strings of bytes are bytevectors, and what is a pointer to the data of an object is so only until something is allocated. */
#include <errno.h>
#include <stdint.h>
#include <string.h>
typedef word ___SCMOBJ;
typedef sword ___WORD;
typedef unsigned char ___U8;
typedef int64_t ___S64;
typedef double ___F64;
#define ___FIX(n) FIX(n)
#define ___INT(w) UNFIX(w)
#define ___FIXNUMP(w) IS_FIXNUM(w)
#define ___CAST(type, x) ((type)(x))
/* An s64vector is a record of its kind and a bytevector, see gambit-vectors.scm. */
#define ___BODY_AS(w, tag) ((void *)(IS_RECORD(w) ? STRING_BYTES(RECORD_REF(w, 2)) : STRING_BYTES(w)))
#define ___tSUBTYPED 1
#define ___U8VECTORSIZE(w) STRING_LENGTH(w)
#define ___U8VECTORLENGTH(w) FIX(STRING_LENGTH(w))
#define ___F64UNBOX(w) flonum_value(w)
#define ___F64BOX(x) (x)          /* ffi.py: the procedure has a result of type double then */
#define ___FOREIGN_PTR_FIELD(w) ((void *)UNFIX(IS_FIXNUM(w) ? (w) : RECORD_REF(w, 1)))      /* a number is the address itself */
#define ___FAL FALSE
#define ___TRU TRUE
#define ___VOID VOID
#define ___CHR(c) ((word)(c) << 8 | CHAR_BYTE)
#define ___NO_ERR 0
#define ___EXT(name) name
#define ___release_scmobj(x) ((void)(x))
#if __BYTE_ORDER__ == __ORDER_LITTLE_ENDIAN__
#define ___LITTLE_ENDIAN 1
#else
#define ___BIG_ENDIAN 1
#endif
static void ___no_release(void *p) { (void)p; }   /* foreign-release! is allowed for all types */
/* A list of strings comes as their bytes, each with a 0 at its end; here is the array that C wants, with a null pointer after the last. */
#define ___STRINGS(name, bytes, size) \
    size_t name##_n = 0; for (size_t i = 0; i < size; i++) name##_n += !bytes[i]; \
    char *name[name##_n + 1]; { char *p = (char *)bytes; for (size_t i = 0; i < name##_n; i++) { name[i] = p; p += strlen(p) + 1; } } name[name##_n] = 0
