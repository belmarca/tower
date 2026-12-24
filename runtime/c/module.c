/*
** module.c - adding compiled code to a running program
** ====================================================
**
** A module is generated C like any other, compiled as a shared object. It
** differs in one thing: its symbols, and with them its global variables, must be
** those of the running program. So the generated macros SYM_x and GLOBAL_x go
** through the table `symbols`, and when loading the module we
**
**   1. look up each of its symbols by name, and put the one found in the table;
**   2. make the module's constants refer to those symbols too;
**   3. give the global variables that hold procedures from the start their value.
**
** From then on its constants are static data like those of the program itself.
** Modules are never unloaded.
*/
#include "runtime.h"
#include <dlfcn.h>
#include <errno.h>
#include <string.h>

static struct module *modules;

/* Is w a symbol in the static data of m? */
static int own_symbol(struct module *m, word w)
{
    if (!HAS_TAG(w, TAG_OBJECT)) return 0;
    word *p = UNTAG_PTR(w, TAG_OBJECT);
    return p >= m->data && p < m->data + m->data_size && KIND_OF(w) == KIND_SYMBOL;
}

static void link_module(struct module *m)
{
    for (long i = 0; i < m->symbols_size; i++) {
        word own = m->symbols[i], name = SYMBOL_NAME(own), value = SYMBOL_VALUE(own);
        word s = intern((const char *)STRING_BYTES(name), STRING_LENGTH(name), &vm);
        if (value != UNBOUND) STORE(SYMBOL_VALUE(s), value);
        SYMBOL_VALUE(own) = s;                          /* so that the next loop finds it */
        m->symbols[i] = s;
    }
    for (word *p = m->data, *end = p + m->data_size; p < end; )
        if (IS_HEADER(*p) && HEADER_KIND(*p) >= KIND_RAW) p += OBJECT_WORDS(*p);
        else {
            if (own_symbol(m, *p)) *p = SYMBOL_VALUE(*p);
            p++;
        }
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

/* (%load-module path): the procedure to call to run its top level, or a symbol
** saying what went wrong. */
SEGMENT(rt_load_module)
{
    POLL(rt_load_module, 1);
    char *path = c_string(a1);
    if (!path) TRAP(FALSE, intern("%load-module", 12, &vm), a1, FALSE);
    void *library = dlopen(path, RTLD_NOW | RTLD_LOCAL);
    free(path);
    struct module *m = library ? dlsym(library, "the_module") : NULL;
    if (!m) {
        const char *message = dlerror();
        RETURN(intern(message, strlen(message), &vm));
    }
    link_module(m);
    word procedure;
    OBJECT(procedure, KIND_CLOSURE, 1);
    INIT(procedure, 0, CODE(m->main));
    RETURN(procedure);
}

/* (%run-command text): run it with the shell; returns its exit status. */
SEGMENT(rt_run_command)
{
    char *command = c_string(a1);
    if (!command) TRAP(FALSE, intern("%run-command", 12, &vm), a1, FALSE);
    SAVE_REGISTERS();
    begin_blocking(&vm);
    int status = system(command);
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
