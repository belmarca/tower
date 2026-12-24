// The program of brainfuck.scm, as one would translate it to C.
#include <stdio.h>
#include <string.h>

static unsigned char tape[30000];

static void squares(void) {
    unsigned char *p = tape;
    memset(tape, 0, sizeof tape);
    *p += 4;
    while (*p) {
        p += 1;
        *p += 5;
        p -= 1;
        *p -= 1;
    }
    p += 1;
    while (*p) {
        p -= 1;
        *p += 5;
        p += 1;
        *p -= 1;
    }
    *p += 1;
    p -= 1;
    *p += 1;
    while (*p) {
        p += 1;
        while (*p) {
            p += 1;
            *p += 1;
            p += 1;
            *p += 1;
            p -= 2;
            *p -= 1;
        }
        *p += 2;
        p += 2;
        while (*p) {
            p -= 2;
            *p += 1;
            p += 2;
            *p -= 1;
        }
        p += 3;
        while (*p) {
            *p -= 1;
        }
        *p += 2;
        p += 1;
        while (*p) {
            *p -= 1;
        }
        *p += 1;
        p += 3;
        *p += 1;
        while (*p) {
            while (*p) {
                *p -= 1;
            }
            *p += 6;
            p += 3;
        }
        p -= 3;
        while (*p) {
            while (*p) {
                p -= 1;
                *p += 8;
                p -= 1;
                *p += 2;
                p += 2;
                *p -= 1;
            }
            *p += 1;
            p -= 1;
            putchar_unlocked(*p);
            p -= 1;
            while (*p) {
                p += 1;
                *p -= 4;
                p -= 1;
                *p -= 1;
            }
            p -= 1;
        }
        p -= 2;
        while (*p) {
            p += 5;
            while (*p) {
                p += 3;
                while (*p) {
                    *p -= 1;
                }
                *p += 9;
                p -= 1;
                while (*p) {
                    p += 1;
                    *p -= 1;
                    p -= 1;
                    *p -= 1;
                }
                *p += 9;
                p += 1;
                while (*p) {
                    *p -= 1;
                    while (*p) {
                        p -= 1;
                        *p -= 1;
                        p += 1;
                        *p -= 1;
                    }
                    *p += 1;
                    while (*p) {
                        p -= 3;
                    }
                }
                p -= 1;
                while (*p) {
                    p += 1;
                    *p += 1;
                    p -= 1;
                    *p -= 1;
                }
                p += 1;
            }
            p -= 2;
            *p -= 1;
        }
        p -= 2;
        *p -= 1;
    }

}

int main(void) {
    for (int i = 0; i < 100; i++) squares();
}
