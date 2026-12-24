/*
** heap.c - memory and the garbage collector
** =========================================
**
** The heap is one range of addresses, reserved at startup, cut into blocks of
** 1 MB. A block is free, or used in one of three ways:
**
**     small   a processor's region (heap growing up, stack growing down),
**             or objects copied by the collector
**     large   the start of an object too big to be worth copying
**     more    the following blocks of such an object
**
** The collector stops all processors, copies every small object that can be
** reached into fresh blocks (Cheney's algorithm, so no recursion), marks the
** large ones in place, and frees the rest. It needs no maps of the stack or
** of the registers: every word there is tagged. See docs/VALUES.md.
*/
#define _GNU_SOURCE
#include <sys/mman.h>
#include "runtime.h"

#define HEAP_BLOCKS  ((size_t)1 << 16)                      /* 64 GB of addresses, not of memory */

enum { FREE, SMALL, LARGE, MORE };

static struct {
    unsigned char use;                                      /* FREE... */
    unsigned char old;                                      /* existed before the collection in progress */
    unsigned char marked;                                   /* large: reached by this collection */
    unsigned char dirty;                                    /* free, but still holding memory */
    word *end;                                              /* small: end of its objects; large: number of words */
} block[HEAP_BLOCKS];

static word  *heap;                                         /* address of block 0 */
static size_t blocks_used, blocks_limit;                    /* collect when used reaches limit */
static size_t blocks_top;                                   /* no block beyond was ever used */
static size_t first_free;                                   /* no free block before this one */

#define MINIMUM_BLOCKS  4                                   /* never collect more often than every... */

static pthread_mutex_t heap_lock = PTHREAD_MUTEX_INITIALIZER;   /* protects all of the above */

struct processor **processors;
int processor_count;

#define BLOCK_START(b)   (heap + (b) * BLOCK_WORDS)
#define IN_HEAP(p)       ((word)((char *)(p) - (char *)heap) < HEAP_BLOCKS * BLOCK_BYTES)
#define BLOCK_OF(p)      ((word)((char *)(p) - (char *)heap) / BLOCK_BYTES)

void heap_init(void)
{
    char *p = mmap(NULL, HEAP_BLOCKS * BLOCK_BYTES, PROT_READ | PROT_WRITE,
                   MAP_PRIVATE | MAP_ANONYMOUS | MAP_NORESERVE, -1, 0);
    if (p == MAP_FAILED) fatal("cannot reserve address space for the heap");
    heap = (word *)p;
    blocks_limit = MINIMUM_BLOCKS;
}


/* ---- Blocks ------------------------------------------------------------------- */

/* Find n consecutive free blocks. The caller holds heap_lock, or the world is stopped. */
static size_t take_blocks(size_t n, int use)
{
    size_t b = first_free, run = 0;
    for (; run < n; b++) {
        if (b == HEAP_BLOCKS) fatal("out of memory");
        run = block[b].use == FREE ? run + 1 : 0;
    }
    b -= n;
    if (b == first_free) first_free = b + n;
    if (b + n > blocks_top) blocks_top = b + n;
    blocks_used += n;
    for (size_t i = 0; i < n; i++)
        block[b + i].use = i ? MORE : use, block[b + i].old = 0, block[b + i].marked = 1;
    return b;
}

static void free_block(size_t b)
{
    block[b].use = FREE;
    block[b].dirty = 1;
    blocks_used--;
    if (b < first_free) first_free = b;
}

/* Give the memory of free blocks beyond the first `keep` back to the system. */
static void release_memory(size_t keep)
{
    for (size_t b = 0; b < blocks_top; b++)
        if (block[b].use == FREE && block[b].dirty) {
            if (keep) { keep--; continue; }
            madvise(BLOCK_START(b), BLOCK_BYTES, MADV_DONTNEED);
            block[b].dirty = 0;
        }
}


/* ---- Roots ----------------------------------------------------------------------- */

static word **roots;
static size_t root_count;

void add_root(word *place)
{
    roots = realloc(roots, (root_count + 1) * sizeof *roots);
    if (!roots) fatal("out of memory");
    roots[root_count++] = place;
}


/* ---- The collector ------------------------------------------------------------------ */

static word  *copy_next, *copy_end;                         /* free space in the last block copied into */
static size_t *grey;                                        /* blocks to scan: copied into, or large and marked */
static size_t grey_count, grey_size;

static void add_grey(size_t b)
{
    if (grey_count == grey_size) {
        grey = realloc(grey, (grey_size = 2 * grey_size + 64) * sizeof *grey);
        if (!grey) fatal("out of memory");
    }
    grey[grey_count++] = b;
}

static word *copy_words(const word *from, size_t n)
{
    if ((size_t)(copy_end - copy_next) < n) {
        if (copy_next) block[BLOCK_OF(copy_end - 1)].end = copy_next;
        size_t b = take_blocks(1, SMALL);
        copy_next = BLOCK_START(b);
        copy_end = copy_next + BLOCK_WORDS;
        add_grey(b);
    }
    word *to = copy_next;
    copy_next += n;
    memcpy(to, from, n * sizeof(word));
    return to;
}

/*
** The new value of word w. An object that has moved leaves its new address:
** a pair has MOVED in its car and the address in its cdr; for others, the
** header itself is replaced (a pointer cannot be mistaken for a header).
*/
static word forward(word w)
{
    word tag = TAG_OF(w);
    if (tag != TAG_PAIR && tag != TAG_OBJECT) return w;
    word *p = UNTAG_PTR(w, tag);
    if (!IN_HEAP(p)) return w;                              /* static data */
    size_t b = BLOCK_OF(p);
    if (block[b].use == LARGE) {
        if (!block[b].marked) { block[b].marked = 1; add_grey(b); }
        return w;
    }
    if (!block[b].old) return w;                            /* already the new address */
    if (tag == TAG_PAIR) {
        if (p[0] == MOVED) return p[1];
        word *to = copy_words(p, PAIR_WORDS);
        p[0] = MOVED;
        return p[1] = TAG_PTR(to, TAG_PAIR);
    }
    if (!IS_HEADER(p[0])) return p[0];
    word *to = copy_words(p, OBJECT_WORDS(p[0]));
    return p[0] = TAG_PTR(to, TAG_OBJECT);
}

/* Forward all words from p to end: a sequence of whole objects. */
static word *scan(word *p, word *end)
{
    while (p < end) {
        word w = *p;
        if (IS_HEADER(w) && HEADER_KIND(w) >= KIND_RAW) p += OBJECT_WORDS(w);
        else *p++ = forward(w);
    }
    return p;
}

/*
** Move the stack of a processor to the heap as a continuation, and give the
** processor a new region. What is left on the stack is an underflow frame.
*/
static word save_stack(struct processor *P)
{
    size_t n = P->high - P->sp;
    word header = HEADER(KIND_CONTINUATION, n + 1), *to;
    if (n + 2 < LARGE_WORDS) {
        to = copy_words(P->sp - 2, n + 2);                  /* the two words below sp are free */
    } else {
        size_t b = take_blocks((n + 2 + BLOCK_WORDS - 1) / BLOCK_WORDS, LARGE);
        block[b].end = (word *)(n + 2);
        add_grey(b);
        to = BLOCK_START(b);
        memcpy(to + 2, P->sp, n * sizeof(word));
    }
    to[0] = header;
    to[1] = P->dynamic;
    return TAG_PTR(to, TAG_OBJECT);
}

static void new_region(struct processor *P)
{
    size_t b = take_blocks(1, SMALL);
    P->low = P->hp = BLOCK_START(b);
    P->high = P->sp = P->low + BLOCK_WORDS;
}

void region_init(struct processor *P)
{
    pthread_mutex_lock(&heap_lock);
    new_region(P);
    pthread_mutex_unlock(&heap_lock);
}

static void collect(void)
{
    for (size_t b = 0; b < blocks_top; b++) block[b].old = 1, block[b].marked = 0;
    grey_count = 0;
    copy_next = copy_end = NULL;

    word *stacks = malloc(processor_count * sizeof(word));
    if (!stacks) fatal("out of memory");
    for (int i = 0; i < processor_count; i++) stacks[i] = save_stack(processors[i]);
    for (int i = 0; i < processor_count; i++) {
        processors[i]->dynamic = forward(processors[i]->dynamic);
        processors[i]->thread = forward(processors[i]->thread);
    }
    for (size_t i = 0; i < root_count; i++) *roots[i] = forward(*roots[i]);
    scan(data, data + data_size);

    /* Cheney: scan what has been copied, which may copy more. */
    for (size_t g = 0; g < grey_count; g++) {
        size_t b = grey[g];
        word *p = BLOCK_START(b);
        if (block[b].use == LARGE) scan(p, p + (size_t)block[b].end);
        else
            while (p < (block[b].end = BLOCK_OF(copy_end - 1) == b ? copy_next : block[b].end))
                p = scan(p, block[b].end);
    }

    for (size_t b = 0; b < blocks_top; b++)
        if (block[b].old && block[b].use != FREE) {
            if (block[b].use == SMALL) free_block(b);
            else if (block[b].use == LARGE && !block[b].marked)
                do free_block(b++); while (b < blocks_top && block[b].use == MORE && block[b].old);
            if (block[b].use != FREE) continue;
        }

    size_t live = blocks_used;
    for (int i = 0; i < processor_count; i++) {
        new_region(processors[i]);
        push_underflow(processors[i], stacks[i], 0);
    }
    free(stacks);
    blocks_limit = blocks_used + (live > MINIMUM_BLOCKS ? live : MINIMUM_BLOCKS);
    release_memory(blocks_limit - blocks_used);
}


/* ---- Stopping the world ----------------------------------------------------------------- */

/*
** `running` counts the processors that may be touching the heap. To collect,
** a processor raises `stop`, sets everybody's reserve to HUGE so that their
** next space test fails, and waits until it is the only one running.
*/
#define HUGE_RESERVE  ((word)1 << 62)

static int running, stop;
static pthread_cond_t stopped = PTHREAD_COND_INITIALIZER, resumed = PTHREAD_COND_INITIALIZER;

static void set_reserve(struct processor *P, word n) { __atomic_store_n(&P->reserve, n, __ATOMIC_RELAXED); }

void begin_blocking(struct processor *P)
{
    (void)P;
    pthread_mutex_lock(&heap_lock);
    running--;
    pthread_cond_signal(&stopped);
    pthread_mutex_unlock(&heap_lock);
}

void end_blocking(struct processor *P)
{
    pthread_mutex_lock(&heap_lock);
    while (stop) pthread_cond_wait(&resumed, &heap_lock);
    running++;
    set_reserve(P, RESERVE_BYTES);
    pthread_mutex_unlock(&heap_lock);
}

static void stop_and_collect(void)
{
    stop = 1;
    for (int i = 0; i < processor_count; i++) set_reserve(processors[i], HUGE_RESERVE);
    while (running > 1) pthread_cond_wait(&stopped, &heap_lock);
    collect();
    for (int i = 0; i < processor_count; i++) set_reserve(processors[i], RESERVE_BYTES);
    stop = 0;
    pthread_cond_broadcast(&resumed);
}

void enter_runtime(struct processor *P, size_t words)
{
    pthread_mutex_lock(&heap_lock);
    set_reserve(P, RESERVE_BYTES);
    while (stop) {                                          /* somebody else is collecting */
        running--;
        pthread_cond_signal(&stopped);
        while (stop) pthread_cond_wait(&resumed, &heap_lock);
        running++;
    }
    if ((size_t)(P->sp - P->hp) < RESERVE + words) {
        size_t stack = P->high - P->sp;
        if (blocks_used + 1 > blocks_limit || stack > BLOCK_WORDS / 4)
            stop_and_collect();
        else {
            /* Go on in a new region, taking the (small) stack along. */
            word *old = P->sp, *old_high = P->high;
            block[BLOCK_OF(P->low)].end = P->hp;
            new_region(P);
            P->sp = P->high - (old_high - old);
            memcpy(P->sp, old, (old_high - old) * sizeof(word));
        }
    }
    pthread_mutex_unlock(&heap_lock);
    if ((size_t)(P->sp - P->hp) < RESERVE + words) fatal("object too large for a region");
}

word *allocate_large(struct processor *P, size_t words)
{
    size_t n = (words + BLOCK_WORDS - 1) / BLOCK_WORDS;
    pthread_mutex_lock(&heap_lock);
    size_t b = take_blocks(n, LARGE);
    block[b].end = (word *)words;
    if (blocks_used > blocks_limit) set_reserve(P, HUGE_RESERVE);   /* collect soon */
    pthread_mutex_unlock(&heap_lock);
    return BLOCK_START(b);
}

/* Called by each processor when it starts. */
void processor_started(struct processor *P)
{
    pthread_mutex_lock(&heap_lock);
    while (stop) pthread_cond_wait(&resumed, &heap_lock);
    running++;
    set_reserve(P, RESERVE_BYTES);
    pthread_mutex_unlock(&heap_lock);
}
