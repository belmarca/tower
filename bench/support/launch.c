/* Run a command and measure it:

       launch CPU SECONDS RESULT command arg...

   Pins the command to one CPU, kills it after SECONDS, and writes one line to
   the file RESULT:

       wait-status timed-out wall-ns user-us system-us peak-rss-KiB

   This is a separate small program because Linux counts the memory of the
   process that calls exec towards the peak of the new program: started from
   Python, nothing would seem to use less than Python does. */
#define _GNU_SOURCE
#include <sched.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <sys/resource.h>
#include <sys/wait.h>
#include <time.h>
#include <unistd.h>

static volatile sig_atomic_t child, timed_out;

static void on_alarm(int signal)
{
    (void)signal;
    timed_out = 1;
    kill(-child, SIGKILL);
}

static long long now(void)
{
    struct timespec t;
    clock_gettime(CLOCK_MONOTONIC, &t);
    return t.tv_sec * 1000000000LL + t.tv_nsec;
}

int main(int argc, char **argv)
{
    if (argc < 5) {
        fputs("usage: launch CPU SECONDS RESULT command arg...\n", stderr);
        return 2;
    }
    cpu_set_t cpus;
    CPU_ZERO(&cpus);
    CPU_SET(atoi(argv[1]), &cpus);
    if (sched_setaffinity(0, sizeof cpus, &cpus)) perror("launch: sched_setaffinity");

    long long start = now();
    child = fork();
    if (child < 0) {
        perror("launch: fork");
        return 2;
    }
    if (child == 0) {
        setpgid(0, 0);
        execvp(argv[4], argv + 4);
        perror(argv[4]);
        _exit(127);
    }
    setpgid(child, child);
    struct sigaction action = { .sa_handler = on_alarm, .sa_flags = SA_RESTART };
    sigaction(SIGALRM, &action, NULL);
    alarm(atoi(argv[2]));

    int status;
    struct rusage usage;
    if (wait4(child, &status, 0, &usage) < 0) {
        perror("launch: wait4");
        return 2;
    }
    long long wall = now() - start;
    alarm(0);

    FILE *result = fopen(argv[3], "w");
    if (!result) {
        perror(argv[3]);
        return 2;
    }
    fprintf(result, "%d %d %lld %lld %lld %ld\n", status, (int)timed_out, wall,
            usage.ru_utime.tv_sec * 1000000LL + usage.ru_utime.tv_usec,
            usage.ru_stime.tv_sec * 1000000LL + usage.ru_stime.tv_usec,
            usage.ru_maxrss);
    return fclose(result) != 0;
}
