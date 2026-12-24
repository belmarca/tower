/*
** What the compiler's output should look like. Written by hand for now.
*/
#define PROGRAM_LABELS(PROC, BACK)                                            \
    PROC(start, "start", "", "", "")                                          \
    BACK(start_1, start, "")                                                  \
    BACK(start_2, start, "")                                                  \
    BACK(start_3, start, "")                                                  \
    BACK(start_4, start, "")                                                  \
    BACK(start_5, start, "")                                                  \
    BACK(start_6, start, "")                                                  \
    PROC(loop, "loop", "n", "", "(if (= n 0) n (loop (- n 1)))")              \
    PROC(sum, "sum", "n", "", "(if (= n 0) 0 (+ n (sum (- n 1))))")           \
    BACK(sum_1, sum, "n")                                                     \
    PROC(make_adder, "make-adder", "k", "", "(lambda (x) (+ x k))")           \
    PROC(adder, "adder", "x", "k", "(+ x k)")                                 \
    PROC(map, "map", "f xs", "",                                              \
         "(if (null? xs) '() (cons (f (car xs)) (map f (cdr xs))))")          \
    BACK(map_1, map, "f xs")                                                  \
    BACK(map_2, map, "head")

#define PROGRAM_GLOBALS(GLOBAL)                                               \
    GLOBAL(loop, "loop")                                                      \
    GLOBAL(sum, "sum")                                                        \
    GLOBAL(make_adder, "make-adder")                                          \
    GLOBAL(map, "map")

#include "vm.h"

PROGRAM

/* (define (loop n) (if (= n 0) n (loop (- n 1)))) */
PROCEDURE(loop, 1)                        /* r1 = n */
    NUM_EQ(val, r1, FIX(0));
    JUMP_IF_FALSE(val, loop_else);
    RETURN(r1);
BLOCK(loop_else)
    SUB(r1, r1, FIX(1));
    TAIL_CALL(GLOBAL(loop), 1);

/* (define (sum n) (if (= n 0) 0 (+ n (sum (- n 1))))) */
PROCEDURE(sum, 1)                         /* r1 = n */
    NUM_EQ(val, r1, FIX(0));
    JUMP_IF_FALSE(val, sum_else);
    RETURN(FIX(0));
BLOCK(sum_else)
    PUSH(r1);
    SUB(r1, r1, FIX(1));
    CALL(GLOBAL(sum), 1, sum_1);
RETURN_POINT(sum_1)                       /* val = (sum (- n 1)) */
    POP(r1);
    ADD(val, r1, val);
    RETURN(val);

/* (define (make-adder k) (lambda (x) (+ x k))) */
PROCEDURE(make_adder, 1)                  /* r1 = k */
    CLOSURE_1(val, adder, r1);
    RETURN(val);
PROCEDURE(adder, 1)                       /* r1 = x, self holds k */
    ADD(val, r1, CLOSURE_VAR(self, 0));
    RETURN(val);

/* (define (map f xs)
**   (if (null? xs) '() (cons (f (car xs)) (map f (cdr xs))))) */
PROCEDURE(map, 2)                         /* r1 = f, r2 = xs */
    JUMP_IF_FALSE(BOOL(r2 == NIL), map_else);
    RETURN(NIL);
BLOCK(map_else)
    PUSH(r1);
    PUSH(r2);
    GET_CAR(r1, r2);
    CALL(STACK(1), 1, map_1);             /* f */
RETURN_POINT(map_1)                       /* val = (f (car xs)) */
    POP(r2);
    POP(r1);
    PUSH(val);
    GET_CDR(r2, r2);
    CALL(GLOBAL(map), 2, map_2);
RETURN_POINT(map_2)                       /* val = (map f (cdr xs)) */
    POP(r1);
    CONS(val, r1, val);
    RETURN(val);

PROCEDURE(start, 0)
    CLOSURE_0(GLOBAL(loop), loop);
    CLOSURE_0(GLOBAL(sum), sum);
    CLOSURE_0(GLOBAL(make_adder), make_adder);
    CLOSURE_0(GLOBAL(map), map);
    r1 = FIX(100000000);
    CALL(GLOBAL(loop), 1, start_1);
RETURN_POINT(start_1)
    printf("(loop 100000000) = "); print_value(stdout, val, PRINT_DEPTH);
    r1 = FIX(1000000);
    CALL(GLOBAL(sum), 1, start_2);
RETURN_POINT(start_2)
    printf("\n(sum 1000000) = "); print_value(stdout, val, PRINT_DEPTH);
    r1 = FIX(-10);
    CALL(GLOBAL(make_adder), 1, start_3);
RETURN_POINT(start_3)
    printf("\n\n(describe (make-adder -10))\n");
    describe_procedure(stdout, val);
    r1 = val;                             /* (map (make-adder -10) '(1 2 3)) */
    CONS(r2, FIX(3), NIL);
    CONS(r2, FIX(2), r2);
    CONS(r2, FIX(1), r2);
    CALL(GLOBAL(map), 2, start_4);
RETURN_POINT(start_4)
    printf("\n(map (make-adder -10) '(1 2 3)) = "); print_value(stdout, val, PRINT_DEPTH);

    /* Redefine sum while keeping the old one: it now calls the new one. */
    val = GLOBAL(sum);
    GLOBAL(sum) = GLOBAL(loop);
    r1 = FIX(10);
    CALL(val, 1, start_5);
RETURN_POINT(start_5)
    printf("\n(old-sum 10), after (set! sum loop) = "); print_value(stdout, val, PRINT_DEPTH);

    /* (map (make-adder 1) '(1 2 #t)) is a type error, three calls deep. */
    printf("\n\n");
    CLOSURE_1(r1, adder, FIX(1));
    CONS(r2, TRUE, NIL);
    CONS(r2, FIX(2), r2);
    CONS(r2, FIX(1), r2);
    CALL(GLOBAL(map), 2, start_6);
RETURN_POINT(start_6)
    HALT;

END_PROGRAM
