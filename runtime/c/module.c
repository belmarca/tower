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
#include <string.h>

static struct module *modules;                          /* all, the last one first */
extern struct module *const linked_modules[] __attribute__((weak));     /* those in the executable, if any */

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

/* Is w a symbol in the static data of m? */
static int own_symbol(struct module *m, word w)
{
    if (!HAS_TAG(w, TAG_OBJECT)) return 0;
    word *p = UNTAG_PTR(w, TAG_OBJECT);
    return p >= m->data && p < m->data + m->data_size && KIND_OF(w) == KIND_SYMBOL;
}

/* Static symbols have a procedure as their value, or none; after `link_module', perhaps another symbol. */
static int own_symbol_replaced(word s) { return HAS_KIND(SYMBOL_VALUE(s), KIND_SYMBOL); }

static void link_module(struct module *m)
{
    for (long i = 0; i < m->symbols_size; i++) {
        word own = m->symbols[i], value = SYMBOL_VALUE(own), s = intern_static(own);
        if (s == own) continue;
        if (value != UNBOUND) STORE(SYMBOL_VALUE(s), value);
        SYMBOL_VALUE(own) = s;                          /* so that the next loop finds it */
        m->symbols[i] = s;
    }
    for (word *p = m->data, *end = p + m->data_size; p < end; )
        if (IS_HEADER(*p) && HEADER_KIND(*p) >= KIND_RAW) p += OBJECT_WORDS(*p);
        else {
            if (own_symbol(m, *p) && own_symbol_replaced(*p)) *p = SYMBOL_VALUE(*p);
            p++;
        }
    number_host_objects(m);
    m->next = modules;
    __atomic_store_n(&modules, m, __ATOMIC_RELEASE);
}

/* For the collector. */
void visit_modules(void (*visit)(word *start, word *end))
{
    for (struct module *m = modules; m; m = m->next) {
        visit(m->data, m->data + m->data_size);
        visit(m->symbols, m->symbols + m->symbols_size);
    }
}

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
    struct module *const *first = library ? dlsym(library, "linked_modules") : NULL;
    if (!first) {
        const char *message = dlerror();
        RETURN(intern(message, strlen(message), &vm));
    }
    long count = 0;
    while (first[count]) count++;
    POLL_MORE(rt_load_module, 1, 4 * count);                /* if we start again, nothing has happened yet */
    for (long i = 0; i < count; i++) link_module(first[i]);
    word all = NIL;
    while (count-- > 0) {
        word run;
        OBJECT(run, KIND_CLOSURE, 1);
        INIT(run, 0, CODE(first[count]->main));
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

/* (%temporary-directory): make a new one that only we can use; its name, a symbol. */
SEGMENT(rt_temporary_directory)
{
    char path[4096];
    const char *parent = getenv("TMPDIR");
    snprintf(path, sizeof path, "%s/tower-XXXXXX", parent && *parent ? parent : "/tmp");
    if (!mkdtemp(path)) {
        fprintf(stderr, "fatal: cannot make a directory in %s: %s\n", parent && *parent ? parent : "/tmp", strerror(errno));
        exit(70);
    }
    RETURN(intern(path, strlen(path), &vm));
}

CHECKED(rt_load_module, 1)
CHECKED(rt_run_command, 1)
CHECKED(rt_temporary_directory, 0)
