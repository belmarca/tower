/*
** word.h - how values are laid out in memory
** ==========================================
**
** Every value is one 64-bit word. There are no C structs: all layout is
** decided here, by the macros below.
**
** Heap objects start at addresses that are multiples of 8, so the low 3 bits
** of a pointer to one are always 000. We store a type tag in those free bits:
**
**      63                                            3 2   0
**     +-----------------------------------------------+-----+
**     |           payload (61 bits)                   | tag |
**     +-----------------------------------------------+-----+
**
**     tag   meaning     payload
**     000   fixnum      signed 61-bit integer
**     001   pair        address of 2 words: [car][cdr]
**     010   object      address of a header word, followed by fields
**     011   code        number of a code label (e.g. a return address)
**     111   constant    (), #f, #t, void
**
** 100, 101 and 110 are free.
**
** Two rules keep everything inspectable, by the user and by a future GC:
**
**   1. Registers, stack slots and fields always hold tagged values, never raw
**      bits. (Raw machine addresses fit in a fixnum; raw bytes will live
**      inside byte-string objects.)
**   2. On the stack, a word tagged `code` is always a return address. So the
**      stack can be cut into frames just by looking at tags.
*/
#ifndef WORD_H
#define WORD_H

#include <stdint.h>

typedef uint64_t word;    /* any value, or raw bits      */
typedef int64_t  sword;   /* the same bits, read as signed */


/* ---- Tags ------------------------------------------------------------- */

#define TAG_BITS      3
#define TAG_MASK      ((word)0x7)              /* ...00111 */

#define TAG_FIXNUM    ((word)0x0)
#define TAG_PAIR      ((word)0x1)
#define TAG_OBJECT    ((word)0x2)
#define TAG_CODE      ((word)0x3)
#define TAG_CONSTANT  ((word)0x7)

/* Keep only the low 3 bits. */
#define TAG_OF(w)       ((w) & TAG_MASK)
#define HAS_TAG(w, tag) (TAG_OF(w) == (tag))


/* ---- Shifted values: payload is a number, stored above the tag --------- */

/* Make room for the tag, then fill it in:   n  ->  nnn...n ttt */
#define SHIFT_IN(n, tag)  (((word)(n) << TAG_BITS) | (tag))

/* Drop the tag. Signed shift, so negative numbers stay negative. */
#define SHIFT_OUT(w)      ((sword)(w) >> TAG_BITS)


/* ---- Pointers: payload is an address, nothing is shifted --------------- */

/* The low bits of p are 000, so adding the tag just fills them in. */
#define TAG_PTR(p, tag)    ((word)(uintptr_t)(p) + (tag))

/* Subtract the tag (rather than masking) because we already know which one
** it is. The C compiler folds it into the load:  car = [reg - 1]. */
#define UNTAG_PTR(w, tag)  ((word *)(uintptr_t)((w) - (tag)))

/* Word number i of the object that w points to. Can be read or assigned. */
#define FIELD(w, tag, i)   (UNTAG_PTR(w, tag)[i])


/* ---- Constants --------------------------------------------------------- */

#define NIL    SHIFT_IN(0, TAG_CONSTANT)
#define FALSE  SHIFT_IN(1, TAG_CONSTANT)
#define TRUE   SHIFT_IN(2, TAG_CONSTANT)
#define VOID   SHIFT_IN(3, TAG_CONSTANT)
#define UNBOUND  SHIFT_IN(4, TAG_CONSTANT)     /* a global with no value yet */

#define BOOL(c)  ((c) ? TRUE : FALSE)          /* C condition -> value */


/* ---- Fixnums ----------------------------------------------------------- */

#define FIX(n)    SHIFT_IN(n, TAG_FIXNUM)      /* C integer -> value */
#define UNFIX(w)  SHIFT_OUT(w)                 /* value -> C integer */

#define FIX_MAX   (((sword)1 << 60) - 1)
#define FIX_MIN   (-FIX_MAX - 1)


/* ---- Pairs:  [car][cdr], no header ------------------------------------- */

#define PAIR_WORDS  2
#define CAR(w)      FIELD(w, TAG_PAIR, 0)
#define CDR(w)      FIELD(w, TAG_PAIR, 1)


/* ---- Objects:  [header][field 1][field 2]... ---------------------------- */

/*
** The header says what kind of object this is, and how many fields follow:
**
**      63                                    8 7        0
**     +---------------------------------------+----------+
**     |            number of fields           |   kind   |
**     +---------------------------------------+----------+
*/
#define KIND_BITS        8
#define KIND_MASK        ((word)0xFF)

#define KIND_CLOSURE     ((word)1)             /* [header][code][free vars]... */
#define KIND_VECTOR      ((word)2)             /* [header][elements]...        */

#define HEADER(kind, n)  (((word)(n) << KIND_BITS) | (kind))
#define HEADER_OF(w)     FIELD(w, TAG_OBJECT, 0)
#define KIND_OF(w)       (HEADER_OF(w) & KIND_MASK)
#define FIELD_COUNT(w)   (HEADER_OF(w) >> KIND_BITS)

/* Checks the tag first: only objects have a header to look at. */
#define HAS_KIND(w, kind)  (HAS_TAG(w, TAG_OBJECT) && KIND_OF(w) == (kind))

#define CLOSURE_CODE(w)    FIELD(w, TAG_OBJECT, 1)
#define CLOSURE_VAR(w, i)  FIELD(w, TAG_OBJECT, 2 + (i))

#endif
