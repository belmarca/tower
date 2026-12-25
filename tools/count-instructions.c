/*
** count-instructions program argument ...: how many instructions does its first thread
** execute? Step by step with ptrace, as the kernel may not let us use the counters of the
** processor. About 30 000 a second: for small problems only. Linux.
**
** count-instructions -m program argument ...: the same from the moment when it writes a text that begins with {
** (x86-64). Until then it runs at full speed: for systems that take long to start.
*/
#include <signal.h>
#include <stdio.h>
#include <string.h>
#include <sys/ptrace.h>
#include <sys/syscall.h>
#include <sys/user.h>
#include <sys/wait.h>
#include <unistd.h>

/* Is the child, which has stopped at a system call, about to write a text that begins with { ? */
static int writes_mark(pid_t child)
{
#ifdef __x86_64__
    struct user_regs_struct r;
    if (ptrace(PTRACE_GETREGS, child, 0, &r) || r.orig_rax != SYS_write || r.rdx == 0) return 0;
    return (ptrace(PTRACE_PEEKDATA, child, r.rsi, 0) & 0xff) == '{';
#else
    return 1;
#endif
}

int main(int argc, char **argv)
{
    int status;
    long count = 0;
    int from_mark = argc > 1 && !strcmp(argv[1], "-m");
    argv += from_mark, argc -= from_mark;
    if (argc < 2) return 2;
    pid_t child = fork();
    if (child == 0) {
        ptrace(PTRACE_TRACEME, 0, 0, 0);
        execv(argv[1], argv + 1);
        _exit(127);
    }
    waitpid(child, &status, 0);
    ptrace(PTRACE_SETOPTIONS, child, 0, PTRACE_O_EXITKILL);
    while (from_mark && WIFSTOPPED(status) && !(WSTOPSIG(status) == SIGTRAP && writes_mark(child))) {
        long signal = WSTOPSIG(status) == SIGTRAP ? 0 : WSTOPSIG(status);
        if (ptrace(PTRACE_SYSCALL, child, 0, signal) || waitpid(child, &status, 0) < 0) break;
    }
    while (WIFSTOPPED(status)) {
        long signal = WSTOPSIG(status) == SIGTRAP ? 0 : WSTOPSIG(status);
        if (ptrace(PTRACE_SINGLESTEP, child, 0, signal) || waitpid(child, &status, 0) < 0) break;
        count++;
    }
    fprintf(stderr, "%ld\n", count);
    return WIFEXITED(status) ? WEXITSTATUS(status) : 1;
}
