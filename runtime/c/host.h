/*
** host.h - what host code written in C can use
** ============================================
**
** Included in front of the C code of a program that uses the host interface
** (docs/HOST.md). All names start with `host` and nothing here depends on how
** values are represented, so that it can live with the headers of any library.
*/
#ifndef HOST_H
#define HOST_H

#include <limits.h>
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
#include <stdlib.h>
#include <sys/types.h>

/* What a body returns when its result type is `bytes`. */
struct host_bytes { const void *at; size_t length; };


/* ---- For the generated functions --------------------------------------------- */

/*
** A string of the language has no terminator, but zeros up to the next multiple
** of 8. So it has to be copied only if its length is one. (0 for #f)
*/
struct host_copy { char small[64]; char *large; };
const char *host_terminate(struct host_copy *copy, const void *bytes, size_t length);
static inline void host_drop_copy(struct host_copy *copy) { if (copy->large) free(copy->large); }

/* Declare the C string `name`. The copy lasts as long as the function we are in. */
#define HOST_STRING(name, bytes, length)                                      \
    __attribute__((cleanup(host_drop_copy))) struct host_copy name##_copy;    \
    const char *name = host_terminate(&name##_copy, bytes, length)

/*
** Calling the language from C. A generated function does
**
**     if (host_enter(&c, ...)) { host_pass_...; host_run(&c); r = host_take_...; }
**     host_leave(&c, ...)
**
** After an escape or an error (see hostcall.h), what remains to be done does nothing.
*/
#define HOST_MAX_PASSED 16

struct host_where { const char *procedure, *part, *type; };    /* to say where an error is */

struct host_callback {
    struct host_call *call;                 /* the host call in progress */
    const struct host_where *where;
    uint64_t word[HOST_MAX_PASSED + 1];     /* the procedure and its arguments, then the result */
    int count;
    bool failed;
};

bool        host_enter(struct host_callback *c, const struct host_where *where, int argument, int export);
void        host_pass_int(struct host_callback *c, int64_t n);
void        host_pass_unsigned(struct host_callback *c, uint64_t n);
void        host_pass_double(struct host_callback *c, double d);
void        host_pass_bool(struct host_callback *c, bool b);
void        host_pass_char(struct host_callback *c, uint32_t code);
void        host_pass_string(struct host_callback *c, const void *s, bool maybe);
void        host_pass_pointer(struct host_callback *c, const void *p, int type, bool maybe);
void        host_run(struct host_callback *c);
int64_t     host_take_int(struct host_callback *c, int64_t low, int64_t high);
double      host_take_double(struct host_callback *c);
bool        host_take_bool(struct host_callback *c);
uint32_t    host_take_char(struct host_callback *c, uint32_t high);
void       *host_take_pointer(struct host_callback *c, int type, bool maybe);
bool        host_leave(struct host_callback *c, bool returns);

/* The compiler numbers the host types and exports of each module separately, module.c
** says from where on they count in the program. 0 is the type `pointer`, for all. */
#ifdef FOR_MODULE
static int first_host_type, first_host_export;
# define HOST_TYPE_NUMBER(n)  ((n) ? first_host_type + (n) : 0)
# define host_pass_pointer(c, p, type, maybe)    host_pass_pointer(c, p, HOST_TYPE_NUMBER(type), maybe)
# define host_take_pointer(c, type, maybe)       host_take_pointer(c, HOST_TYPE_NUMBER(type), maybe)
# define host_enter(c, where, argument, export)  host_enter(c, where, argument, first_host_export + (export))
#else
# define HOST_TYPE_NUMBER(n)  (n)
#endif

#endif
