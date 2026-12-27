/* measure N COLD PROGRAM ARGUMENT ...: run it N times without input and output; for each run a line: wall and processor time in ns,
   peak memory in KB, page faults, status. A small program for this, as the memory of the one that starts another counts as that of the
   other until exec. COLD: a file, or a list with colons, whose pages the system forgets before each run, or - for none. */
#define _GNU_SOURCE
#include <fcntl.h>
#include <spawn.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/resource.h>
#include <sys/wait.h>
#include <time.h>
#include <unistd.h>

static long now(void) { struct timespec t; clock_gettime(CLOCK_MONOTONIC, &t); return t.tv_sec * 1000000000L + t.tv_nsec; }
static long ns(struct timeval t) { return t.tv_sec * 1000000000L + t.tv_usec * 1000L; }
static void forget(const char *files) {
    char *l = strdup(files);
    for (char *f = strtok(l, ":"); f; f = strtok(NULL, ":")) {
        int fd = open(f, O_RDONLY);
        if (fd < 0) { perror(f); exit(1); }
        fsync(fd);                       /* only what is on the disk can be forgotten */
        posix_fadvise(fd, 0, 0, POSIX_FADV_DONTNEED);
        close(fd);
    }
    free(l);
}

int main(int count, char **words) {
    if (count < 4) return 2;
    for (int n = atoi(words[1]); n > 0; n--) {
        if (strcmp(words[2], "-")) forget(words[2]);
        long start = now();
        pid_t child = vfork();
        if (child < 0) { perror("vfork"); return 1; }
        if (!child) {
            int null = open("/dev/null", O_RDWR);
            dup2(null, 0); dup2(null, 1); dup2(null, 2);
            execvp(words[3], words + 3);
            _exit(127);
        }
        int status; struct rusage used;
        wait4(child, &status, 0, &used);
        long wall = now() - start;
        printf("%ld %ld %ld %ld %d\n", wall, ns(used.ru_utime) + ns(used.ru_stime), used.ru_maxrss, used.ru_minflt + used.ru_majflt,
               WIFEXITED(status) ? WEXITSTATUS(status) : 128 + WTERMSIG(status));
    }
}
