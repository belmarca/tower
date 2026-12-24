/* An interpreter for a small stack machine: instruction dispatch in a loop. The
   program it runs counts the steps of the Collatz sequences from 1..n. */
#include <stdio.h>
#include <stdlib.h>

/* Binary operations pop the right operand first. */
enum {
    HALT,                               /* stop; the result is the top of the stack */
    PUSH,                               /* k: push the number k */
    LOAD,                               /* i: push variable i */
    STORE,                              /* i: pop into variable i */
    ADD, MULTIPLY, QUOTIENT, REMAINDER,
    EQUAL, LESS,                        /* push 1 if true, 0 if false */
    JUMP,                               /* a: continue at address a */
    JUMP_IF,                            /* a: pop; continue at address a unless it was 0 */
};

/* Variables: 0 is n, 1 is i, 2 is x, 3 is steps. */
static const long collatz[] = {
    1, 1, 3, 1,                                /*  0: push 1; store 1                                      i = 1 */
    2, 0, 2, 1, 9, 11, 66,                     /*  4: load 0; load 1; less; jump-if end                    while i <= n */
    2, 1, 3, 2,                                /* 11: load 1; store 2                                        x = i */
    2, 2, 1, 1, 8, 11, 57,                     /* 15: load 2; push 1; equal; jump-if next                    while x != 1 */
    2, 3, 1, 1, 4, 3, 3,                       /* 22: load 3; push 1; add; store 3                             steps += 1 */
    2, 2, 1, 2, 7, 11, 45,                     /* 29: load 2; push 2; remainder; jump-if odd                   if x is even */
    2, 2, 1, 2, 6, 3, 2, 10, 15,               /* 36: load 2; push 2; quotient; store 2; jump inner              x = x / 2 */
    2, 2, 1, 3, 5, 1, 1, 4, 3, 2, 10, 15,      /* 45: load 2; push 3; multiply; push 1; add; store 2; jump inner       else x = 3 x + 1 */
    2, 1, 1, 1, 4, 3, 1, 10, 4,                /* 57: load 1; push 1; add; store 1; jump loop                i += 1 */
    2, 3, 0,                                   /* 66: load 3; halt                                         return steps */
};

static long run(const long *code, long *variables)
{
    long stack[16];
    long *sp = stack;                   /* the first free element */
    const long *pc = code;
    for (;;)
        switch (*pc) {
        case HALT:
            return sp[-1];
        case PUSH:
            *sp++ = pc[1];
            pc += 2;
            break;
        case LOAD:
            *sp++ = variables[pc[1]];
            pc += 2;
            break;
        case STORE:
            variables[pc[1]] = *--sp;
            pc += 2;
            break;
        case ADD:       sp--; sp[-1] += sp[0]; pc++; break;
        case MULTIPLY:  sp--; sp[-1] *= sp[0]; pc++; break;
        case QUOTIENT:  sp--; sp[-1] /= sp[0]; pc++; break;
        case REMAINDER: sp--; sp[-1] %= sp[0]; pc++; break;
        case EQUAL:     sp--; sp[-1] = sp[-1] == sp[0]; pc++; break;
        case LESS:      sp--; sp[-1] = sp[-1] < sp[0]; pc++; break;
        case JUMP:
            pc = code + pc[1];
            break;
        case JUMP_IF:
            pc = *--sp ? code + pc[1] : pc + 2;
            break;
        default:
            fprintf(stderr, "bad instruction %ld\n", (long)(pc - code));
            exit(1);
        }
}

int main(int argc, char **argv)
{
    long variables[4] = { argc > 1 ? atol(argv[1]) : 100000 };
    printf("%ld\n", run(collatz, variables));
    return 0;
}
