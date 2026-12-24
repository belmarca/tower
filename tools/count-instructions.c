/*
** count-instructions program argument ...: how many instructions does its first thread
** execute? Step by step with ptrace, as the kernel may not let us use the counters of the
** processor. About 30 000 a second: for small problems only. Linux.
*/
#include <signal.h>
#include <stdio.h>
#include <sys/ptrace.h>
#include <sys/wait.h>
#include <unistd.h>

int main(int argc, char **argv)
{
    int status;
    long count = 0;
    if (argc < 2) return 2;
    pid_t child = fork();
    if (child == 0) {
        ptrace(PTRACE_TRACEME, 0, 0, 0);
        execv(argv[1], argv + 1);
        _exit(127);
    }
    waitpid(child, &status, 0);
    ptrace(PTRACE_SETOPTIONS, child, 0, PTRACE_O_EXITKILL);
    while (WIFSTOPPED(status)) {
        long signal = WSTOPSIG(status) == SIGTRAP ? 0 : WSTOPSIG(status);
        if (ptrace(PTRACE_SINGLESTEP, child, 0, signal) || waitpid(child, &status, 0) < 0) break;
        count++;
    }
    fprintf(stderr, "%ld\n", count);
    return WIFEXITED(status) ? WEXITSTATUS(status) : 1;
}
