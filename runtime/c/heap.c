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

struct processor *processors[MAX_PROCESSORS];
int processor_count;
void (*visit_scheduler_roots)(void (*visit)(word *));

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

/*
** Copied objects whose fields are still to be forwarded are `grey`. They are
** ranges of addresses: [copy_scan, copy_next) in the block being copied into,
** and those on the stack `grey`, from blocks filled before and large objects.
*/
struct range { word *start, *end; };

static word  *copy_scan, *copy_next, *copy_end;             /* the block being copied into */
static struct range *grey;
static size_t grey_count, grey_size;

static void push_grey(word *start, word *end)
{
    if (grey_count == grey_size) {
        grey = realloc(grey, (grey_size = 2 * grey_size + 64) * sizeof *grey);
        if (!grey) fatal("out of memory");
    }
    grey[grey_count++] = (struct range){ start, end };
}

static word *copy_words(const word *from, size_t n)
{
    if ((size_t)(copy_end - copy_next) < n) {
        if (copy_next) block[BLOCK_OF(copy_end - 1)].end = copy_next;
        if (copy_scan < copy_next) push_grey(copy_scan, copy_next);
        copy_scan = copy_next = BLOCK_START(take_blocks(1, SMALL));
        copy_end = copy_next + BLOCK_WORDS;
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
        if (!block[b].marked) { block[b].marked = 1; push_grey(p, p + (size_t)block[b].end); }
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
static void scan(word *p, word *end)
{
    while (p < end) {
        word w = *p;
        if (IS_HEADER(w) && HEADER_KIND(w) >= KIND_RAW) p += OBJECT_WORDS(w);
        else *p++ = forward(w);
    }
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
        to = BLOCK_START(b);
        push_grey(to, to + n + 2);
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

#ifdef CHECK_HEAP
/*
** For debugging: is every word of the heap valid? Objects follow each other in
** small blocks, so we can note where each one starts, and then verify that all
** pointers lead to such a place.
*/
static unsigned char *starts;                               /* a bit for each word of the heap */

static void check_word(const char *when, word *at, word w)
{
    word tag = TAG_OF(w), *p = UNTAG_PTR(w, tag);
    if ((tag != TAG_PAIR && tag != TAG_OBJECT) || !IN_HEAP(p)) return;
    size_t i = p - heap, b = BLOCK_OF(p);
    if (block[b].use == LARGE ? p == BLOCK_START(b) : block[b].use == SMALL && (starts[i / 8] >> i % 8 & 1)
        && IS_HEADER(*p) == (tag == TAG_OBJECT)) return;
    fprintf(stderr, "heap check %s collection: bad pointer %lx in word %p of block %zu (use %d)\n",
            when, (long)w, (void *)at, BLOCK_OF(at), block[BLOCK_OF(at)].use);
    abort();
}

static void check_heap(const char *when)
{
    size_t bytes = HEAP_BLOCKS * BLOCK_WORDS / 8;
    if (!starts) starts = mmap(NULL, bytes, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANONYMOUS | MAP_NORESERVE, -1, 0);
    madvise(starts, bytes, MADV_DONTNEED);
    for (int pass = 0; pass < 2; pass++)
        for (size_t b = 0; b < blocks_top; b++) {
            if (block[b].use != SMALL && block[b].use != LARGE) continue;
            word *p = BLOCK_START(b), *end = block[b].use == SMALL ? block[b].end : p + (size_t)block[b].end;
            while (p < end) {
                size_t n = IS_HEADER(*p) ? OBJECT_WORDS(*p) : PAIR_WORDS, i = p - heap;
                if (pass == 0) starts[i / 8] |= 1 << i % 8;
                else if (!IS_HEADER(*p) || HEADER_KIND(*p) < KIND_RAW)
                    for (size_t j = 0; j < n; j++) check_word(when, p + j, p[j]);
                p += n;
            }
        }
    for (int i = 0; i < processor_count; i++)
        for (word *p = processors[i]->sp; p < processors[i]->high; p++) check_word(when, p, *p);
    for (size_t i = 0; i < root_count; i++) check_word(when, roots[i], *roots[i]);
}
#else
#define check_heap(when)  ((void)0)
#endif

static void forward_place(word *place) { *place = forward(*place); }

static void collect(void)
{
    for (int i = 0; i < processor_count; i++) block[BLOCK_OF(processors[i]->low)].end = processors[i]->hp;
    check_heap("before");
    for (size_t b = 0; b < blocks_top; b++) block[b].old = 1, block[b].marked = 0;
    grey_count = 0;
    copy_scan = copy_next = copy_end = NULL;

    word *stacks = malloc(processor_count * sizeof(word));
    if (!stacks) fatal("out of memory");
    for (int i = 0; i < processor_count; i++) 
        stacks[i] = processors[i]->sp < processors[i]->high ? save_stack(processors[i]) : FALSE;
    for (int i = 0; i < processor_count; i++) {
        processors[i]->dynamic = forward(processors[i]->dynamic);
        processors[i]->thread = forward(processors[i]->thread);
    }
    for (size_t i = 0; i < root_count; i++) forward_place(roots[i]);
    if (visit_scheduler_roots) visit_scheduler_roots(forward_place);
    scan(data, data + data_size);

    /* Scan what has been copied, which may copy more, until nothing is grey. */
    for (;;)
        if (copy_scan < copy_next) {
            word *start = copy_scan;
            copy_scan = copy_next;                          /* before: `scan` may change block */
            scan(start, copy_scan);
        } else if (grey_count) {
            struct range r = grey[--grey_count];
            scan(r.start, r.end);
        } else break;

    /* Free what was not reached. */
    int dead = 0;                                           /* is the large object we are in? */
    for (size_t b = 0; b < blocks_top; b++) {
        if (!block[b].old || block[b].use == FREE) continue;
        if (block[b].use != MORE) dead = block[b].use == SMALL || !block[b].marked;
        if (dead) free_block(b);
    }

    size_t live = blocks_used;
    for (int i = 0; i < processor_count; i++) {
        new_region(processors[i]);
        if (stacks[i] != FALSE) push_underflow(processors[i], stacks[i], 0);
        block[BLOCK_OF(processors[i]->low)].end = processors[i]->hp;
    }
    if (copy_next) block[BLOCK_OF(copy_end - 1)].end = copy_next;
    check_heap("after");
    free(stacks);
    size_t minimum = MINIMUM_BLOCKS * processor_count;
    blocks_limit = blocks_used + (live > minimum ? live : minimum);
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

void let_collect(struct processor *P)
{
    if (__atomic_load_n(&P->reserve, __ATOMIC_RELAXED) == HUGE_RESERVE) {
        begin_blocking(P);
        end_blocking(P);
    }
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
    int full = blocks_used > blocks_limit;                  /* see allocate_large */
    if (full || (size_t)(P->sp - P->hp) < RESERVE + words) {
        size_t stack = P->high - P->sp;
        if (full || blocks_used + 1 > blocks_limit || stack > BLOCK_WORDS / 4)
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

/* Called by each processor's OS thread when it starts. */
void start_processor(struct processor *P)
{
    pthread_mutex_lock(&heap_lock);
    while (stop) pthread_cond_wait(&resumed, &heap_lock);
    running++;
    set_reserve(P, RESERVE_BYTES);
    new_region(P);
    P->id = processor_count;
    processors[P->id] = P;
    __atomic_store_n(&processor_count, processor_count + 1, __ATOMIC_RELEASE);
    pthread_mutex_unlock(&heap_lock);
}

void interrupt(struct processor *P) { set_reserve(P, HUGE_RESERVE); }
