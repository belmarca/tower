/*
** files.c - the file system, and other programs, for lib/files.scm
** ================================================================
**
** In an archive, and in a file of its own: programs that use none of this do not
** contain it. What can fail returns -errno, for which %error-text (system.c) has words.
*/
#define _GNU_SOURCE
#include <dirent.h>
#include <errno.h>
#include <fcntl.h>
#include <limits.h>
#include <signal.h>
#include <spawn.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <sys/syscall.h>
#include <sys/wait.h>
#include <unistd.h>
#include "runtime.h"

#define FAIL(name, a, b)  TRAP(FALSE, intern(name, sizeof name - 1, &vm), a, b)
#define RESULT(call)      RETURN(FIX((call) < 0 ? -errno : 0))

/* A new string with the bytes at p; there must be room for it. */
#define NEW_STRING(s, p, bytes)                                             \
    do {                                                                    \
        size_t n_ = BYTES_TO_WORDS(bytes);                                  \
        OBJECT(s, KIND_STRING, n_);                                         \
        HEADER_OF(s) = HEADER(KIND_STRING, bytes);                          \
        if (n_) OBJECT_FIELD(s, n_) = 0;                                    \
        memcpy(STRING_BYTES(s), p, bytes);                                  \
    } while (0)

/* (%change-files what path to): 0 delete the file, 1 or the empty directory; 2 make a directory; 3 rename */
SEGMENT(rt_change_files)
{
    char path[PATH_BYTES], to[PATH_BYTES];
    if (!IS_FIXNUM(a1)) FAIL("%change-files", a1, a2);
    int error = c_path(a2, path);
    if (error) RETURN(FIX(error));
    switch (UNFIX(a1)) {
    case 0: RESULT(unlink(path));
    case 1: RESULT(rmdir(path));
    case 2: RESULT(mkdir(path, 0777));
    default:
        error = c_path(a3, to);
        if (error) RETURN(FIX(error));
        RESULT(rename(path, to));
    }
}

/* (%file-status path what): 0 the type: 0 file, 1 directory, 2 other; 1 the size;
** 2 when it was changed, in microseconds since 1970 */
SEGMENT(rt_file_status)
{
    char path[PATH_BYTES];
    struct stat s;
    int error = c_path(a1, path);
    if (error) RETURN(FIX(error));
    if (stat(path, &s) < 0) RETURN(FIX(-errno));
    if (a2 == FIX(0)) RETURN(FIX(S_ISREG(s.st_mode) ? 0 : S_ISDIR(s.st_mode) ? 1 : 2));
    if (a2 == FIX(1)) RETURN(FIX(s.st_size));
    sword t = (sword)s.st_mtim.tv_sec * 1000000 + s.st_mtim.tv_nsec / 1000;
    RETURN(FIX(t < 0 ? 0 : t));
}

/* (%open-directory path): something for %next-entry */
SEGMENT(rt_open_directory)
{
    char path[PATH_BYTES];
    int error = c_path(a1, path);
    if (error) RETURN(FIX(error));
    DIR *d = opendir(path);
    RETURN(FIX(d ? (sword)(uintptr_t)d : -errno));
}

/* (%next-entry directory): a name; or how reading ended, 0 or an error, and then it is closed */
SEGMENT(rt_next_entry)
{
    POLL_MORE(rt_next_entry, 1, 2 + BYTES_TO_WORDS(NAME_MAX + 1));
    DIR *d = (DIR *)(uintptr_t)UNFIX(a1);
    errno = 0;
    struct dirent *e = readdir(d);
    if (!e) {
        int error = errno;
        closedir(d);
        RETURN(FIX(-error));
    }
    word s;
    NEW_STRING(s, e->d_name, strnlen(e->d_name, NAME_MAX));
    RETURN(s);
}

/* (%real-path path): absolute, without symbolic links */
SEGMENT(rt_real_path)
{
    POLL_MORE(rt_real_path, 1, 2 + BYTES_TO_WORDS(PATH_MAX));
    char path[PATH_BYTES], real[PATH_MAX];
    int error = c_path(a1, path);
    if (error) RETURN(FIX(error));
    if (!realpath(path, real)) RETURN(FIX(-errno));
    word s;
    NEW_STRING(s, real, strlen(real));
    RETURN(s);
}

/* (%start-program words output?): run the program (car words), looked up in PATH, without a
** shell. Its output goes where ours goes; or with output?, into a pipe. Returns an error, or a list
** (process ended output): the last two are file descriptors, or -1 if there is none. Something can
** be read from `ended` when the process has ended, for threads that wait. */
SEGMENT(rt_start_program)
{
    POLL(rt_start_program, 2);
    extern char **environ;
    size_t count = 0, bytes = 0;
    word l;
    for (l = a1; IS_PAIR(l); l = CDR(l)) {
        if (!IS_STRING(CAR(l))) break;
        count++;
        bytes += STRING_LENGTH(CAR(l)) + 1;
    }
    if (l != NIL || count == 0) FAIL("%start-program", a1, a2);

    /* The pointers, then the bytes they point to */
    char **words = malloc((count + 1) * sizeof(char *) + bytes);
    if (!words) RETURN(FIX(-ENOMEM));
    char *p = (char *)(words + count + 1);
    count = 0;
    for (l = a1; IS_PAIR(l); l = CDR(l)) {
        size_t n = STRING_LENGTH(CAR(l));
        if (memchr(STRING_BYTES(CAR(l)), 0, n)) { free(words); RETURN(FIX(-EINVAL)); }
        words[count++] = p;
        memcpy(p, STRING_BYTES(CAR(l)), n);
        p[n] = 0;
        p += n + 1;
    }
    words[count] = NULL;

    int ends[2] = { -1, -1 };
    if (a2 != FALSE && pipe2(ends, O_CLOEXEC) < 0) { free(words); RETURN(FIX(-errno)); }

    /* What we do about signals is not for others. */
    posix_spawnattr_t attributes;
    posix_spawn_file_actions_t actions;
    sigset_t none, usual;
    sigemptyset(&none);
    sigemptyset(&usual);
    sigaddset(&usual, SIGINT);
    sigaddset(&usual, SIGPROF);
    posix_spawnattr_init(&attributes);
    posix_spawnattr_setsigmask(&attributes, &none);
    posix_spawnattr_setsigdefault(&attributes, &usual);
    posix_spawnattr_setflags(&attributes, POSIX_SPAWN_SETSIGMASK | POSIX_SPAWN_SETSIGDEF);
    posix_spawn_file_actions_init(&actions);
    if (ends[1] >= 0) posix_spawn_file_actions_adddup2(&actions, ends[1], 1);

    pid_t process;
    int error = posix_spawnp(&process, words[0], &actions, &attributes, words, environ);
    posix_spawn_file_actions_destroy(&actions);
    posix_spawnattr_destroy(&attributes);
    free(words);
    if (ends[1] >= 0) close(ends[1]);
    if (error) {
        if (ends[0] >= 0) close(ends[0]);
        RETURN(FIX(-error));
    }
    word result;
    CONS(result, FIX(ends[0]), NIL);
    CONS(result, FIX(syscall(SYS_pidfd_open, process, 0)), result);
    CONS(result, FIX(process), result);
    RETURN(result);
}

/* (%wait-for-program process): its exit status, or like the shell, 128 + the signal that ended it */
SEGMENT(rt_wait_for_program)
{
    if (!IS_FIXNUM(a1)) FAIL("%wait-for-program", a1, FALSE);
    pid_t process = (pid_t)UNFIX(a1), ended;
    int status = 0, error;
    SAVE_REGISTERS();
    begin_blocking(&vm);
    do ended = waitpid(process, &status, 0); while (ended < 0 && errno == EINTR);
    error = errno;
    end_blocking(&vm);
    LOAD_REGISTERS();
    if (ended < 0) RETURN(FIX(-error));
    RETURN(FIX(WIFSIGNALED(status) ? 128 + WTERMSIG(status) : WEXITSTATUS(status)));
}

CHECKED(rt_change_files, 3)
CHECKED(rt_file_status, 2)
CHECKED(rt_open_directory, 1)
CHECKED(rt_next_entry, 1)
CHECKED(rt_real_path, 1)
CHECKED(rt_start_program, 2)
CHECKED(rt_wait_for_program, 1)
