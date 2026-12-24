# make            build the compiler (build/tower-compiler) and the runtime
# make check      run the tests
# make bench      measure against C, write bench/RESULTS.md
# make clean

CC      = gcc
CFLAGS  = -std=gnu23 -O2 -Wall -Wextra -Wno-unused-parameter -Wno-maybe-musttail-local-addr
RUNTIME = heap control system

runtime: build/runtime.a

build/runtime.a: $(RUNTIME:%=build/%.o)
	rm -f $@
	ar rcs $@ $^

build/%.o: runtime/c/%.c runtime/c/word.h runtime/c/vm.h runtime/c/runtime.h | build
	$(CC) $(CFLAGS) -c $< -o $@

build:
	mkdir -p build

clean:
	rm -rf build

.PHONY: runtime clean
