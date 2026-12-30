/*
** module.c - adding compiled code to a running program
** ====================================================
**
** A module is generated C like any other, compiled separately. It differs in one
** thing: its symbols, and with them its global variables, must be those of the
** running program. So the generated macros SHARED_SYM and SHARED_GLOBAL go through the
** table `symbols`, and when linking the module we
**
**   1. look up each of its symbols by name, and put the one found in the table;
**      if there is none, that of the module becomes the one for all;
**   2. make the module's constants refer to those symbols too;
**   3. give the global variables that hold procedures from the start their value.
**
** From then on its constants are static data like those of the program itself.
** Modules are never unloaded.
**
** They come in groups: a program and the modules it uses, in the order in which
** they must run, listed in `linked_modules`. A group is a shared object, loaded
** by `tower run` and the REPL; or part of the executable, whose main program is
** then just the library. See docs/MODULES.md.
*/
#include "runtime.h"
#include <dlfcn.h>
#include <errno.h>
#include <pthread.h>
#include <signal.h>
#include <string.h>
#include <sys/wait.h>
#include <unistd.h>

static struct module *modules;                          /* all, the last one first */
extern struct module *const linked_modules[] __attribute__((weak));     /* those in the executable, if any */
#ifdef GENERATIONAL                 /* modules for the other collector have this name, too: so the linker refuses them */
struct module *const modules_of_other_collector[] __asm__(OTHER_MODULES) = { 0 };
#endif

/*
** The compiler numbers the host types of a module from 1, and its exports from 0,
** without knowing about others. The runtime needs numbers that are unique in the
** program: a module that knows how many it has gets them from the end of the
** tables. (A program, or what is typed into the REPL, uses those at the start.)
*/
static void number_host_objects(struct module *m)
{
    static int types = HOST_TYPES, exports = HOST_TYPES;
    if (!m->first_host_type) return;
    types -= m->host_types;
    exports -= m->host_exports;
    if (types <= 0 || exports < 0) fatal("the modules have too many host types or procedures for the host");
    *m->first_host_type = types - 1;
    *m->first_host_export = exports;
}

/* Is w one of the symbols of m itself? */
static int own_symbol(struct module *m, word w)
{
    if (!HAS_TAG(w, TAG_OBJECT)) return 0;
    word *p = UNTAG_PTR(w, TAG_OBJECT);
    return p >= m->own && p < m->own + m->own_size;
}

/* Static symbols have a procedure as their value, or none; after `link_module', perhaps another symbol. */
static int own_symbol_replaced(word s) { return HAS_KIND(SYMBOL_VALUE(s), KIND_SYMBOL); }

static void link_words(struct module *m, word *p, word *end)
{
    while (p < end)
        if (HEADER_IS_RAW(*p)) p += OBJECT_WORDS(*p);
        else {
            if (own_symbol(m, *p) && own_symbol_replaced(*p)) *p = SYMBOL_VALUE(*p);
            p++;
        }
}

static void link_module(struct module *m)
{
    for (long i = 0; i < m->symbols_size; i++) {
        word own = m->symbols[i], value = SYMBOL_VALUE(own), s = intern_static(own);
        if (s == own) continue;
        if (value != UNBOUND) STORE(SYMBOL_VALUE(s), value);        /* interned symbols do not move, and what the value is does not either */
        SYMBOL_VALUE(own) = s;                          /* so that the next loop finds it */
        m->symbols[i] = s;
    }
    link_words(m, m->data, m->data + m->data_size);
    link_words(m, m->info, m->info + m->info_size);
    number_host_objects(m);
    m->next = modules;
    __atomic_store_n(&modules, m, __ATOMIC_RELEASE);
}

static int linked(struct module *wanted)
{
    for (struct module *m = modules; m; m = m->next) if (m == wanted) return 1;
    return 0;
}

/* For the collector: what can refer to the heap. Not the strings and the descriptions of procedures: they were most of what it went through here
** in each collection, 12 MB in a large program. */
void visit_modules(void (*visit)(word *start, word *end))
{
    for (struct module *m = modules; m; m = m->next) {
        visit(m->data, m->data + m->data_size);
        visit(m->own, m->own + m->own_size);
        visit(m->symbols, m->symbols + m->symbols_size);
    }
}

#ifdef GENERATIONAL
/* The values of all symbols that modules mention, their own among them. The symbols do not move. */
void visit_module_values(void (*visit)(word *))
{
    for (struct module *m = modules; m; m = m->next)
        for (long i = 0; i < m->symbols_size; i++) visit((word *)&SYMBOL_VALUE(m->symbols[i]));
}
#endif

/* For inspect.c. */
const struct code_info *find_module_code(word code)
{
    for (struct module *m = modules; m; m = m->next)
        for (long i = 0; i < m->code_size; i++)
            if (CODE(m->code[i].code) == code) return &m->code[i];
    return NULL;
}

/* The bytes of a string as a C string, to be freed; NULL if it is not a string. */
static char *c_string(word s)
{
    if (!IS_STRING(s)) return NULL;
    char *copy = malloc(STRING_LENGTH(s) + 1);
    if (!copy) fatal("out of memory");
    memcpy(copy, STRING_BYTES(s), STRING_LENGTH(s));
    copy[STRING_LENGTH(s)] = 0;
    return copy;
}

#define NAME_OF(macro)    NAME_OF_(macro)
#define NAME_OF_(name)    #name

/* What a main program returns to. (Most never do, but call `exit`.) The library, as
** the main program of an executable made of modules, does: then their turn comes. */
SEGMENT(rt_end)
{
    static struct module *const *next;                      /* only the main thread comes here */
    if (!next && linked_modules) {
        /* The main program first: it refers to its own symbols without the table, unless the library has them. */
        for (next = linked_modules; next[1]; next++) {}
        link_module(*next);
        for (struct module *const *other = linked_modules; other < next; other++) link_module(*other);
        next = linked_modules;
    }
    if (!next || !*next) exit(0);                           /* host code may have things to do then */
    segment run = (*next++)->main;                          /* it will return to us again: sp stays */
    JUMP0(run, FALSE);
}

/* (%load-module path): link the modules in a shared object. A list of procedures to
** call, in this order, to run them; or a symbol saying what went wrong. */
SEGMENT(rt_load_module)
{
    POLL(rt_load_module, 1);
    char *path = c_string(a1);
    if (!path) TRAP(FALSE, intern("%load-module", 12, &vm), a1, FALSE);
    void *library = dlopen(path, RTLD_NOW | RTLD_LOCAL);
    free(path);
    struct module *const *first = library ? dlsym(library, NAME_OF(linked_modules)) : NULL;
    if (library && !first && dlsym(library, OTHER_MODULES)) {
        const char *message = "it was compiled for another garbage collector than this program: see tower --gc";
        RETURN(intern(message, strlen(message), &vm));
    }
    if (!first) {
        const char *message = dlerror();
        RETURN(intern(message, strlen(message), &vm));
    }
    long count = 0;
    while (first[count]) count++;
    POLL_MORE(rt_load_module, 1, 4 * count);                /* if we start again, nothing has happened yet */
    for (long i = 0; i < count; i++)                        /* somebody may load the same file again: then it only runs again */
        if (!linked(first[i])) link_module(first[i]);
    word all = NIL;
    while (count-- > 0) {
        word run;
        OBJECT(run, CLOSURE_TAKING(0), 1);
        INIT(run, 0, ENTRY(first[count]->main));
        CONS(all, run, all);
    }
    RETURN(all);
}

/* (%run-command text): run it with the shell; returns its exit status. */
SEGMENT(rt_run_command)
{
    char *command = c_string(a1);
    if (!command) TRAP(FALSE, intern("%run-command", 12, &vm), a1, FALSE);
    SAVE_REGISTERS();
    begin_blocking(&vm);
    int status = REPLAYED('!', system(command));
    end_blocking(&vm);
    LOAD_REGISTERS();
    free(command);
    RETURN(FIX(status));
}

/* ---- Temporary directories ---------------------------------------------------------------------- */

/* They are removed when the process ends, in whatever way: also by control-C, or in the middle of our own work.
** (Only SIGKILL leaves them.) What still runs in them then, as gcc after a SIGTERM that only we got, fails soon. */
static struct directory { struct directory *next; pid_t owner; int removed; char path[]; } *directories;

/* In a signal handler too, so without malloc or fork. If somebody made a file at the same time, once more. */
static void remove_directory(struct directory *d)
{
    if (d->removed || d->owner != getpid()) return;         /* replay.c makes copies of the process */
    d->removed = 1;
    if (rmdir(d->path) == 0) return;                        /* as a rule it is empty by now, see with-directory in src/run.scm */
    pid_t child = vfork();
    if (child == 0) {
        execl("/bin/sh", "sh", "-c", "rm -rf -- \"$0\" 2>/dev/null || { sleep 1; rm -rf -- \"$0\"; }", d->path, (char *)0);
        _exit(127);
    }
    while (child > 0 && waitpid(child, NULL, 0) < 0 && errno == EINTR);
}
void remove_directories(void) { for (struct directory *d = directories; d; d = d->next) remove_directory(d); }

static void ended(int number)
{
    remove_directories();
    signal(number, SIG_DFL);
    raise(number);
}

/* (%temporary-directory prefix): make a new one that only we can use, called prefix and six characters; its
** name, a symbol, or the number of the error. */
SEGMENT(rt_temporary_directory)
{
    static const int signals[] = { SIGHUP, SIGINT, SIGQUIT, SIGPIPE, SIGTERM, SIGXCPU, SIGXFSZ };
    char *prefix = c_string(a1);
    if (!prefix) TRAP(FALSE, intern("%temporary-directory", 20, &vm), a1, FALSE);
    size_t n = strlen(prefix) + 7;
    struct directory *d = malloc(sizeof *d + n);
    if (!d) fatal("out of memory");
    *d = (struct directory){ .next = directories, .owner = getpid() };
    snprintf(d->path, n, "%sXXXXXX", prefix);
    free(prefix);
    for (size_t i = 0; !directories && i < sizeof signals / sizeof *signals; i++) {
        struct sigaction before;                            /* leave those alone that somebody ignores or handles */
        if (!sigaction(signals[i], NULL, &before) && before.sa_handler == SIG_DFL) signal(signals[i], ended);
    }
    if (!directories) atexit(remove_directories);
    sigset_t ours, before;                                  /* one that comes now waits until we know what to remove */
    sigemptyset(&ours);
    for (size_t i = 0; i < sizeof signals / sizeof *signals; i++) sigaddset(&ours, signals[i]);
    pthread_sigmask(SIG_BLOCK, &ours, &before);
    int error = mkdtemp(d->path) ? 0 : errno;
    if (!error) directories = d;
    pthread_sigmask(SIG_SETMASK, &before, NULL);
    if (error) { free(d); RETURN(FIX(-error)); }
    RETURN(intern(d->path, n - 1, &vm));
}

/* (%remove-directory symbol): one of those. */
SEGMENT(rt_remove_directory)
{
    char *name = IS_SYMBOL(a1) ? c_string(SYMBOL_NAME(a1)) : NULL;
    if (!name) TRAP(FALSE, intern("%remove-directory", 17, &vm), a1, FALSE);
    for (struct directory *d = directories; d; d = d->next)
        if (!strcmp(d->path, name)) remove_directory(d);
    free(name);
    RETURN(VOID);
}

