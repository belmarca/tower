// The lines of format.scm, with printf.
#include <stdio.h>

int main(void) {
    static const long list[] = {1, 22, 333};
    for (long i = 0; i < 200000; i++) {
        printf("%s %8ld: (", "item", i);
        for (int k = 0; k < 3; k++) printf(" %4ld", list[k]);
        printf("), done\n");
    }
}
