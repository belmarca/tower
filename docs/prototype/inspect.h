/*
** inspect.h - what the running program knows about itself
** =======================================================
**
** The compiler describes each program in two tables, defined before vm.h is
** included. They cost nothing until somebody looks at them.
**
**   PROGRAM_LABELS(PROC, BACK)
**     PROC(label, name, parameters, free variables, source)
**     BACK(label, procedure's label, names of the values saved on the stack)
**
**   PROGRAM_GLOBALS(GLOBAL)
**     GLOBAL(C name, Scheme name)
*/
#ifndef INSPECT_H
#define INSPECT_H

#include <stdio.h>
#include <stdlib.h>
#include "word.h"

/* ---- Tables ------------------------------------------------------------ */

/* Label numbers: L_sum, L_sum_1, ... */
#define PROC_NUMBER(label, name, params, free, source)  L_##label,
#define BACK_NUMBER(label, proc, saved)                 L_##label,
enum { PROGRAM_LABELS(PROC_NUMBER, BACK_NUMBER) L_COUNT };

/* Which procedure does a label belong to? */
#define PROC_OWNER(label, name, params, free, source)   L_##label,
#define BACK_OWNER(label, proc, saved)                  L_##proc,
static const int label_owner[] = { PROGRAM_LABELS(PROC_OWNER, BACK_OWNER) };

/* Text, one row per label. Names are separated by spaces. */
enum { INFO_NAME, INFO_VARS, INFO_FREE, INFO_SOURCE, INFO_COLUMNS };
#define PROC_INFO(label, name, params, free, source)    { name, params, free, source },
#define BACK_INFO(label, proc, saved)                   { "", saved, "", "" },
static const char *const label_info[][INFO_COLUMNS] =
    { PROGRAM_LABELS(PROC_INFO, BACK_INFO) };

/* Global variables: G_sum, ... */
#define GLOBAL_NUMBER(c_name, name)  G_##c_name,
#define GLOBAL_NAME(c_name, name)    name,
#define GLOBAL_UNBOUND(c_name, name) UNBOUND,
enum { PROGRAM_GLOBALS(GLOBAL_NUMBER) G_COUNT };
static const char *const global_names[] = { PROGRAM_GLOBALS(GLOBAL_NAME) };
static word globals[] = { PROGRAM_GLOBALS(GLOBAL_UNBOUND) };


/* ---- Printing ---------------------------------------------------------- */

#define PRINT_DEPTH   8                        /* so that cyclic or huge  */
#define PRINT_LENGTH  20                       /* data is still printable */

static void print_value(FILE *out, word x, int depth)
{
    if (HAS_TAG(x, TAG_FIXNUM)) fprintf(out, "%lld", (long long)UNFIX(x));
    else if (x == NIL)          fprintf(out, "()");
    else if (x == TRUE)         fprintf(out, "#t");
    else if (x == FALSE)        fprintf(out, "#f");
    else if (x == VOID)         fprintf(out, "#!void");
    else if (x == UNBOUND)      fprintf(out, "#!unbound");
    else if (HAS_KIND(x, KIND_CLOSURE))
        fprintf(out, "#<procedure %s>",
                label_info[SHIFT_OUT(CLOSURE_CODE(x))][INFO_NAME]);
    else if (HAS_TAG(x, TAG_PAIR)) {
        if (depth == 0) { fprintf(out, "(...)"); return; }
        fprintf(out, "(");
        for (int n = 0; ; n++) {
            if (n == PRINT_LENGTH) { fprintf(out, "..."); break; }
            print_value(out, CAR(x), depth - 1);
            x = CDR(x);
            if (x == NIL) break;
            fprintf(out, " ");
            if (!HAS_TAG(x, TAG_PAIR)) {
                fprintf(out, ". ");
                print_value(out, x, depth - 1);
                break;
            }
        }
        fprintf(out, ")");
    }
    else fprintf(out, "#<unknown %llx>", (unsigned long long)x);
}

/* Print " a = 1, b = 2" given "a b" and the first of the values. */
static void print_bindings(FILE *out, const char *names, const word *values)
{
    const char *comma = "";
    while (*names) {
        int length = 0;
        while (names[length] && names[length] != ' ') length++;
        fprintf(out, "%s %.*s = ", comma, length, names);
        print_value(out, *values++, PRINT_DEPTH);
        names += length;
        while (*names == ' ') names++;
        comma = ",";
    }
}


/* ---- Procedures -------------------------------------------------------- */

static inline void describe_procedure(FILE *out, word f)
{
    const char *const *info = label_info[SHIFT_OUT(CLOSURE_CODE(f))];
    fprintf(out, "%s\n  parameters: (%s)\n  source:     %s\n  captured:  ",
            info[INFO_NAME], info[INFO_VARS], info[INFO_SOURCE]);
    print_bindings(out, info[INFO_FREE], &CLOSURE_VAR(f, 0));
    fprintf(out, "\n");
}


/* ---- The stack --------------------------------------------------------- */

/*
** A frame is the values a procedure saved, then the address to return to:
**
**     ... | saved 1 | saved 2 | return address | saved 1 | return address |
**           \________ older frame ___________/   \___ newest frame _____/
*/
#define BACKTRACE_FRAMES  5

static void backtrace(FILE *out, const word *stack, const word *sp, sword pc)
{
    int frames = 0;
    fprintf(out, "  in %s\n", label_info[label_owner[pc]][INFO_NAME]);
    while (sp > stack && !HAS_TAG(sp[-1], TAG_CODE)) sp--;  /* unfinished frame */
    while (sp > stack) {
        sword label = SHIFT_OUT(*--sp);
        while (sp > stack && !HAS_TAG(sp[-1], TAG_CODE)) sp--;
        if (frames++ < BACKTRACE_FRAMES) {
            fprintf(out, "  called from %s:", label_info[label_owner[label]][INFO_NAME]);
            print_bindings(out, label_info[label][INFO_VARS], sp);
            fprintf(out, "\n");
        }
    }
    if (frames > BACKTRACE_FRAMES)
        fprintf(out, "  ... and %d more\n", frames - BACKTRACE_FRAMES);
}

/* Later this should call a handler written in the language, not exit. */
static _Noreturn void runtime_error(const char *message, word culprit,
                                    const word *stack, const word *sp, sword pc)
{
    fflush(stdout);
    fprintf(stderr, "error: %s: ", message);
    print_value(stderr, culprit, PRINT_DEPTH);
    fprintf(stderr, "\n");
    backtrace(stderr, stack, sp, pc);
    exit(70);
}

#endif
