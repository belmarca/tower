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
#include <unistd.h>
#include "runtime.h"

#ifdef EXPLORE
#define HEAP_BLOCKS  ((size_t)1 << 9)                       /* 512 MB: nothing explored needs more, unless it is stuck */
#else
#define HEAP_BLOCKS  ((size_t)1 << 16)                      /* 64 GB of addresses, not of memory */
#endif

enum { FREE, SMALL, LARGE, MORE };

static struct {
    unsigned char use;                                      /* FREE... */
    unsigned char marked;                                   /* large: reached by this collection */
    unsigned char dirty;                                    /* free, but still holding memory */
    word *end;                                              /* small: end of its objects; large: number of words */
} block[HEAP_BLOCKS];

/*
** What the collection in progress does with the objects of a block: nothing, as they are copies already;
** copy them; or mark them, as they are large. Nothing is looked up more often. So there is a byte for each block
** of all addresses, not just of the heap: static data stay where they are, too, and nobody has to ask first whether
** something is in the heap. The table is as large as a few of its pages, as the system makes the others only when they are written.
*/
enum { STAYS, MOVES, MARKS };
#define ADDRESS_BITS  48
#define BLOCK_SHIFT   __builtin_ctzl(BLOCK_BYTES)
static unsigned char *fates;                                /* for address 0 on */
static unsigned char *fate;                                 /* for block 0 on */
#define FATE_OF(w)    (fates[(word)(w) >> BLOCK_SHIFT])     /* w: a pointer, with its tag or without */

static word  *heap;                                         /* address of block 0 */
static size_t blocks_used, blocks_limit;                    /* collect when used reaches limit */
static size_t blocks_top;                                   /* no block beyond was ever used */
static size_t first_free;                                   /* no free block before this one */

#define MINIMUM_BLOCKS  4                                   /* for each processor, never collect more often than every... */
#define USUAL_BLOCKS    16                                  /* and hardly ever more often than every...: see `space` */

/*
** A program that needs too much memory gets an error, which it can handle like others:
** the system would kill it, or somebody else. We never use more than `most_blocks`. As the
** next collection may have to copy everything, only half of them can be filled, with
** a reserve. What survives a collection may take 3/4 of that, and the rest is for whoever handles
** the error. If that does not free anything, there is another error when half of the
** rest is gone, and so on:
**
**     | what survives without an error | 1st error ... | 2nd ... | ... | last error | regions |
**     0                       may_survive()                         most_alive()   most_blocks / 2
**
** After each collection at least `spare` blocks can be allocated before the next one: whoever handles
** an error has that much, and a program that lives on just below the end does not copy everything
** for a few objects only. If the last error did not help either, the program ends: there is no room
** to raise another one.
*/
static size_t most_blocks;
static size_t enough;                                       /* error if more survives; rises only with an error */
static size_t spare;                                        /* so we copy at most 16 times what is allocated */

static pthread_mutex_t heap_lock = PTHREAD_MUTEX_INITIALIZER;   /* protects all of the above */

struct processor *processors[MAX_PROCESSORS];
int processor_count;
void (*visit_scheduler_roots)(void (*visit)(word *));

#define BLOCK_START(b)   (heap + (b) * BLOCK_WORDS)
#define IN_HEAP(p)       ((word)((char *)(p) - (char *)heap) < HEAP_BLOCKS * BLOCK_BYTES)
#define BLOCK_OF(p)      ((word)((char *)(p) - (char *)heap) / BLOCK_BYTES)

/* What can be alive, so that each processor has a region besides, and there is room for two times
** `spare`: until we see that it is too much, and after the last error. (However small the limit
** is, they must be able to do something.) */
static size_t most_alive(void)
{
    size_t half = most_blocks / 2, needed = processor_count + 2 * spare, least = 2 * processor_count;
    return half > needed + least ? half - needed : least;
}

static size_t may_survive(void) { return most_alive() - most_alive() / 4; }

static void *reserve(size_t bytes)                          /* addresses; memory comes when it is written */
{
    void *p = mmap(NULL, bytes, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANONYMOUS | MAP_NORESERVE, -1, 0);
    if (p == MAP_FAILED) fatal("cannot reserve address space for the heap");
    return p;
}

void heap_init(void)
{
    char *p = reserve((HEAP_BLOCKS + 1) * BLOCK_BYTES);
    heap = (word *)(((uintptr_t)p + BLOCK_BYTES - 1) & ~(uintptr_t)(BLOCK_BYTES - 1));
    fates = reserve((size_t)1 << (ADDRESS_BITS - BLOCK_SHIFT));
    fate = &FATE_OF(heap);
    blocks_limit = MINIMUM_BLOCKS;
    char *s = getenv("TOWER_MEMORY");
    size_t megabytes = s ? strtoul(s, NULL, 10) : 0;
    if (!megabytes) megabytes = (size_t)sysconf(_SC_PHYS_PAGES) / 2 * (size_t)sysconf(_SC_PAGESIZE) >> 20;
    most_blocks = (megabytes << 20) / BLOCK_BYTES;
    if (most_blocks > HEAP_BLOCKS) most_blocks = HEAP_BLOCKS;
    if (most_blocks < 16 * MINIMUM_BLOCKS) most_blocks = 16 * MINIMUM_BLOCKS;
    size_t least = ((size_t)4 << 20) / BLOCK_BYTES;         /* the report of an error takes that much */
    spare = most_blocks / 32 > least ? most_blocks / 32 : least;
    enough = may_survive();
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
        block[b + i].use = i ? MORE : use;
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
** Several OS threads collect together: the processor that started the collection
** and those that stopped for it. Each is a `worker`, with a block of its own to
** copy into. Copied objects whose fields are still to be forwarded are `grey`:
** they are ranges of addresses, [scan, next) in the block being copied into, and
** those on the worker's stack `grey`. Workers with nothing left take ranges from
** `shared`, where others put some when they see that somebody is hungry.
*/
struct range { word *start, *end; };
struct ranges { struct range *at; size_t count, size; };

#define WAITING 16

struct worker {
    word *scan, *next, *end;                                /* the block being copied into */
    struct ranges grey;
    struct ranges holes;                                    /* room left in others, where something did not fit */
    word *waiting[WAITING];                                 /* grey words whose objects are on their way to the cache, */
    unsigned turn;                                          /* the oldest of them: see `scan_words` */
};

static pthread_mutex_t collect_lock = PTHREAD_MUTEX_INITIALIZER;    /* for the following, and taking blocks */
static struct ranges shared;
static int working;                                         /* workers that may still find grey objects */
static int hungry;                                          /* workers looking at `shared` */
static int alone;                                           /* only one worker, also if others wake up: no need for atomic operations */

static void push_range(struct ranges *r, word *start, word *end)
{
    if (r->count == r->size) {
        r->at = realloc(r->at, (r->size = 2 * r->size + 64) * sizeof *r->at);
        if (!r->at) fatal("out of memory");
    }
    r->at[r->count++] = (struct range){ start, end };
}

static void push_grey(struct worker *w, word *start, word *end)
{
    if (__atomic_load_n(&hungry, __ATOMIC_RELAXED)) {
        pthread_mutex_lock(&collect_lock);
        push_range(&shared, start, end);
        pthread_mutex_unlock(&collect_lock);
    } else
        push_range(&w->grey, start, end);
}

/* The fields of a large object: in several ranges, for several workers. */
#define RANGE_WORDS 8192
static void push_large(struct worker *w, word *p, size_t words)
{
    if (HEADER_IS_RAW(*p)) return;
    for (size_t i = 0; i < words; i += RANGE_WORDS)
        push_grey(w, p + i, p + (words - i < RANGE_WORDS ? words : i + RANGE_WORDS));
}

/*
** Large objects, like pieces of a deep stack, often do not fit into what is left of a block. We come
** back to that for smaller ones: otherwise the copy could take much more room than the original.
*/
static void change_block(struct worker *w, size_t n)
{
    if (w->next) block[BLOCK_OF(w->end - 1)].end = w->next;
    if (w->scan < w->next) push_grey(w, w->scan, w->next);
    if ((size_t)(w->end - w->next) >= BLOCK_WORDS / 64) push_range(&w->holes, w->next, w->end);
    for (size_t i = w->holes.count; i-- > 0; ) {
        struct range hole = w->holes.at[i];
        if ((size_t)(hole.end - hole.start) < n) continue;
        w->holes.at[i] = w->holes.at[--w->holes.count];
        w->scan = w->next = hole.start, w->end = hole.end;
        return;
    }
    pthread_mutex_lock(&collect_lock);
    w->scan = w->next = BLOCK_START(take_blocks(1, SMALL));
    pthread_mutex_unlock(&collect_lock);
    w->end = w->next + BLOCK_WORDS;
}

/* gcc finds the following too large to put into `scan`. */
#define ALWAYS_INLINE  inline __attribute__((always_inline))

/*
** Where we copy to: the fields of the worker, in registers while we scan. Whoever may change block writes them
** back before (`make_room`). Objects end at `limit` at the latest: SLACK words before the end, see `copy_words`.
*/
struct space { word *next, *limit; };
#define SLACK        7
#define SPACE_OF(w)  { (w)->next, (w)->end ? (w)->end - SLACK : NULL }

static ALWAYS_INLINE void make_room(struct worker *w, struct space *s, size_t n)
{
    if (LIKELY(s->next + n <= s->limit)) return;
    w->next = s->next;
    change_block(w, n + SLACK);
    *s = (struct space)SPACE_OF(w);
}

/* One instruction to load, one to store. */
static ALWAYS_INLINE void copy_two(word *to, const word *from) { memcpy(to, from, 2 * sizeof(word)); }

/*
** Most objects have so few words that a call of memcpy, or even a loop, would take longer than to copy them. So we copy four
** words, or eight, also if the object has less: what follows it there is ours, and still empty, and it does no harm to have
** read what follows it here. (But the sanitizers would complain.)
*/
#if defined __SANITIZE_THREAD__ || defined __SANITIZE_ADDRESS__
#define UP_TO(m, n)  0
#else
#define UP_TO(m, n)  LIKELY((n) <= (m))
#endif
static ALWAYS_INLINE void copy_words(word *to, const word *from, size_t n)
{
    if (UP_TO(4, n)) { copy_two(to, from), copy_two(to + 2, from + 2); return; }
    if (UP_TO(8, n)) { copy_two(to, from), copy_two(to + 2, from + 2), copy_two(to + 4, from + 4), copy_two(to + 6, from + 6); return; }
    if (n > 32) { memcpy(to, from, n * sizeof(word)); return; }
    if (n % 2) *to++ = *from++, n--;
#pragma GCC novector
    for (size_t i = 0; i < n; i += 2) copy_two(to + i, from + i);
}

/* The object that v points to is large: it stays, but is scanned, too. */
static __attribute__((noinline)) void mark_large(struct worker *w, word v)
{
    word *p = UNTAG_PTR(v, TAG_OF(v));
    size_t b = BLOCK_OF(p);
    if (!__atomic_exchange_n(&block[b].marked, 1, __ATOMIC_RELAXED)) push_large(w, p, (size_t)block[b].end);
}

/* Does what the pointer v leads to move? If it is large, it is only marked. */
static ALWAYS_INLINE int moves(struct worker *w, word v)
{
    unsigned f = FATE_OF(v);
    if (f == MOVES) return 1;
    if (UNLIKELY(f == MARKS)) mark_large(w, v);
    return 0;
}

/*
** Copying. The first word of an object that has moved says where to: for a pair it is MOVED_TO(address); for
** others, the new value, as a pointer cannot be mistaken for a header.
**
** Two workers may come to the same object. Both copy it, then try to put the new
** address in the old object. The one who is late takes back its copy. A worker that is `alone` need not ask: the
** following is compiled twice, for this case and for the other.
*/
static ALWAYS_INLINE int claim(word *p, word *first, word moved, int alone)
{
    if (alone) { *p = moved; return 1; }
    return __atomic_compare_exchange_n(p, first, moved, 0, __ATOMIC_ACQ_REL, __ATOMIC_ACQUIRE);
}

static ALWAYS_INLINE word copy_object(struct worker *w, struct space *s, word *p, int alone)
{
    word first = __atomic_load_n(p, __ATOMIC_ACQUIRE);
    if (!IS_HEADER(first)) return first;
    size_t n = HEADER_COUNT(first);
    if (HEADER_KIND(first) == KIND_STRING) n = BYTES_TO_WORDS(n);
    make_room(w, s, 1 + n);
    word *to = s->next, v = TAG_PTR(to, TAG_OBJECT);
    to[0] = first;
    copy_words(to + 1, p + 1, n);
    if (!claim(p, &first, v, alone)) return first;
    s->next = to + 1 + n;
#ifdef REPLAY
    if (UNLIKELY(replay_header) && first == replay_header) replay_copied(to, p);
#endif
    return v;
}

/*
** After a pair comes what is in its cdr, if that is a pair: so lists lie in order, and next to each other are
** pairs that programs read one after the other. We stop at the end of a block, as others may already
** be scanning the pairs in there.
*/
static ALWAYS_INLINE word copy_list(struct worker *w, struct space *s, word *p, int alone)
{
    word first = __atomic_load_n(p, __ATOMIC_ACQUIRE);
    if (IS_MOVED(first)) return TAG_PTR(MOVED_ADDRESS(first), TAG_PAIR);
    make_room(w, s, PAIR_WORDS);
    word *start = s->next, *to = start, *last = s->limit - PAIR_WORDS;
    for (;;) {
        word rest = p[1];
        to[0] = first, to[1] = rest;
        if (!claim(p, &first, MOVED_TO(to), alone)) break;
#ifdef REPLAY
        if (UNLIKELY(replay_header)) replay_copied(to, p);
#endif
        to += PAIR_WORDS;
        if (!IS_PAIR(rest) || to > last || !moves(w, rest)) goto done;
        p = UNTAG_PTR(rest, TAG_PAIR);
        first = __atomic_load_n(p, __ATOMIC_ACQUIRE);
        if (IS_MOVED(first)) break;
        to[-1] = TAG_PTR(to, TAG_PAIR);                     /* the cdr before */
    }
    /* Somebody else has copied p. */
    if (to == start) return TAG_PTR(MOVED_ADDRESS(first), TAG_PAIR);
    to[-1] = TAG_PTR(MOVED_ADDRESS(first), TAG_PAIR);
  done:
    s->next = to;
    return TAG_PTR(start, TAG_PAIR);
}

static ALWAYS_INLINE word copy(struct worker *w, struct space *s, word v, int alone)
{
    return IS_PAIR(v) ? copy_list(w, s, UNTAG_PTR(v, TAG_PAIR), alone) : copy_object(w, s, UNTAG_PTR(v, TAG_OBJECT), alone);
}

/* Is v a pair or an object? One instruction, `bt`: see FLONUM_TAGS. */
#define POINTER_TAGS   ((uint32_t)0x06060606)
#define IS_POINTER(v)  ((POINTER_TAGS >> ((v) & 31)) & 1)

/* The new value of word v. */
static word forward(struct worker *w, word v)
{
    if (!IS_POINTER(v) || !moves(w, v)) return v;
    struct space s = SPACE_OF(w);
    v = copy(w, &s, v, alone);
    w->next = s.next;
    return v;
}

/*
** Forward all words from p to end: whole objects, or fields of one; returns where it stopped, which may be
** beyond the end, if there is a string. The collector spends most of its time here. If gcc does not put `copy` into it, it takes 1.2 to 1.5 times as long.
**
** Much of that is waiting for memory. So we ask for the object that a word points to, let the word wait in a
** queue, and copy meanwhile what the oldest word there points to.
**
** A worker that is alone goes on with what it has copied meanwhile, and then with what the youngest word in the queue points to.
** Others come back for that, to see if somebody is hungry (`work_on`).
*/
static ALWAYS_INLINE word *scan_words(struct worker *w, word *p, word *end, int alone)
{
    struct space s = SPACE_OF(w);
    unsigned turn = w->turn;
    for (;;) {
        if (UNLIKELY(p >= end)) {
            if (!alone) break;
            if (w->scan == s.next) {
                word **youngest = &w->waiting[(turn + WAITING - 1) % WAITING], *place = *youngest;
                if (!place) break;
                turn = youngest - w->waiting;
                *youngest = NULL;
                *place = copy(w, &s, *place, 1);
            }
            p = w->scan, end = w->scan = s.next;
            continue;
        }
        word v = *p;
        if (IS_POINTER(v)) {
            if (moves(w, v)) {
                __builtin_prefetch((void *)v);
                word **oldest = &w->waiting[turn], *place = *oldest;
                turn = (turn + 1) % WAITING;
                *oldest = p;
                if (LIKELY(place != NULL)) *place = copy(w, &s, *place, alone);
            }
        } else if (UNLIKELY(HEADER_IS_RAW(v))) {
            p += OBJECT_WORDS(v);
            continue;
        }
        p++;
    }
    w->turn = turn;
    w->next = s.next;
    return p;
}

/* This one has scanned more at the end than it was asked for: where it stopped means nothing. */
static __attribute__((noinline)) void scan_alone(struct worker *w, word *p, word *end) { scan_words(w, p, end, 1); }
static __attribute__((noinline)) word *scan_with_others(struct worker *w, word *p, word *end) { return scan_words(w, p, end, 0); }

/* Nothing else is grey: copy what the youngest word in the queue points to. Was there one? */
static int copy_waiting(struct worker *w)
{
    for (int i = 0; i < WAITING; i++) {
        w->turn = (w->turn + WAITING - 1) % WAITING;
        word **youngest = &w->waiting[w->turn], *place = *youngest;
        if (!place) continue;
        *youngest = NULL;
        *place = forward(w, *place);
        return 1;
    }
    return 0;
}

/* Take a range from the shared ones, waiting for some as long as others work. */
static int take_shared(struct range *r)
{
    int found = 0;
    pthread_mutex_lock(&collect_lock);
    working--;
    __atomic_add_fetch(&hungry, 1, __ATOMIC_RELAXED);
    while (!(found = shared.count > 0) && working > 0) {
        pthread_mutex_unlock(&collect_lock);
        for (int i = 0; i < 32; i++) PAUSE();
        pthread_mutex_lock(&collect_lock);
    }
    if (found) *r = shared.at[--shared.count], working++;
    __atomic_sub_fetch(&hungry, 1, __ATOMIC_RELAXED);
    pthread_mutex_unlock(&collect_lock);
    return found;
}

/*
** Give some of our work to those who have none: another range, or else the second half of this one. It must not
** begin inside of a string, as only headers tell what is no pointer: so we walk to the middle.
*/
#define PIECE  64                                           /* words we scan before looking if somebody is hungry */
static void share(struct worker *w, struct range *r)
{
    struct range given;
    if (w->grey.count) given = w->grey.at[--w->grey.count];
    else if (r->end - r->start > PIECE) {
        word *middle = r->start;
        while (middle < r->start + (r->end - r->start) / 2)
            middle += HEADER_IS_RAW(*middle) ? OBJECT_WORDS(*middle) : 1;
        if (middle == r->end) return;
        given = (struct range){ middle, r->end };
        r->end = middle;
    } else return;
    pthread_mutex_lock(&collect_lock);
    push_range(&shared, given.start, given.end);
    pthread_mutex_unlock(&collect_lock);
}

/* Scan what is grey, which may copy more, until nobody has anything left. */
static void work_on(struct worker *w)
{
    struct range r;
    for (;;) {
        if (w->scan < w->next) {
            r = (struct range){ w->scan, w->next };
            w->scan = w->next;                              /* before scanning: it may change block */
        } else if (w->grey.count)
            r = w->grey.at[--w->grey.count];
        else if (copy_waiting(w))
            continue;
        else if (!take_shared(&r))
            break;
        if (alone) scan_alone(w, r.start, r.end);
        else while (r.start < r.end) {
            if (UNLIKELY(__atomic_load_n(&hungry, __ATOMIC_RELAXED))) share(w, &r);
            r.start = scan_with_others(w, r.start, r.end - r.start < PIECE ? r.end : r.start + PIECE);
        }
    }
    if (w->next) block[BLOCK_OF(w->end - 1)].end = w->next;
    w->scan = w->next = w->end = NULL;
    w->holes.count = 0;
}

static void new_region(struct processor *P)
{
    size_t b = take_blocks(1, SMALL);
    __atomic_store_n(&P->low, BLOCK_START(b), __ATOMIC_RELAXED);     /* host_enter may be looking if there is one */
    P->hp = P->low;
    P->high = P->sp = P->low + BLOCK_WORDS;
    block[b].end = P->low;                                  /* no objects yet: see close_region */
}

/* Make a region look like any block, full of objects: the space between heap
** and stack becomes a string, and the stack a continuation, which we return
** (#f if the stack is empty). */
static word close_region(struct processor *P)
{
    P->allocated += P->hp - P->low;
    word stack = P->sp < P->high ? capture(P) : FALSE;
    if (P->hp < P->high) *P->hp = HEADER(KIND_STRING, (P->high - P->hp - 1) * sizeof(word));
    block[BLOCK_OF(P->low)].end = P->low + BLOCK_WORDS;
    return stack;
}

/*
** The stack leads to frames that are still in older continuations, each time from some place in them on. What is before that place has been
** returned to: nobody needs it, but it would be copied with the rest, and with it all that it refers to; for as long as
** the frames below wait, and that may be as long as the program runs. So put the frames that are left behind those of the stack, in an object of
** their own. That is no more work than to copy them where they are. Only a very deep stack stays as it is.
*/
static word without_old_frames(word stack)
{
    word *from = STACK_IMAGE(stack), *to = NULL, *p = NULL;
    size_t n = IMAGE_WORDS(stack), b = 0;
    for (;;) {
        word *last = from + n - UNDERFLOW_WORDS;
        int leads_on = n >= UNDERFLOW_WORDS && last[0] == CODE(rt_underflow);
        size_t offset = leads_on ? UNFIX(last[2]) : 0, rest = leads_on ? IMAGE_WORDS(last[1]) - offset : 0;
        if (!to) {
            if (offset == 0 || n + rest > BLOCK_WORDS / 2) return stack;
            b = take_blocks(1, SMALL);
            to = BLOCK_START(b), p = to + 2;
        }
        leads_on = offset > 0 && (size_t)(p - to) + n + rest <= BLOCK_WORDS / 2;
        if (leads_on) n -= UNDERFLOW_WORDS;
        memcpy(p, from, n * sizeof(word));
        p += n;
        if (!leads_on) break;
        from = STACK_IMAGE(last[1]) + offset, n = rest;
    }
    to[0] = HEADER(KIND_CONTINUATION, p - to - 1);
    to[1] = OBJECT_FIELD(stack, 1);
    block[b].end = p;
    return TAG_PTR(to, TAG_OBJECT);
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
    if (w == UNUSED) fprintf(stderr, "heap check %s collection: an unused register was saved, in word %p\n", when, (void *)at), abort();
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
                else
                    for (size_t j = 0; j < n; j++)          /* raw contents may be a part only: see RECORD_DOUBLE */
                        if (HEADER_IS_RAW(p[j])) j += OBJECT_WORDS(p[j]) - 1;
                        else check_word(when, p + j, p[j]);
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

static _Thread_local struct worker worker;
static int collecting, helpers;                             /* protected by heap_lock */
static pthread_cond_t stopped = PTHREAD_COND_INITIALIZER, resumed = PTHREAD_COND_INITIALIZER;

/* We write only what changes: a thread that calls C may be looking at the state of its call meanwhile (host_enter). */
static void forward_place(word *place)
{
    word v = forward(&worker, *place);
    if (v != *place) *place = v;
}
static void scan_static(word *start, word *end)
{
    if (alone) scan_alone(&worker, start, end); else scan_with_others(&worker, start, end);
}

/* When everything reachable has been copied: the new value of object v, or 0 if it was not reached. */
static word survivor(word v)
{
    word *p = UNTAG_PTR(v, TAG_OBJECT);
    if (!IN_HEAP(p) || fate[BLOCK_OF(p)] == STAYS) return v;
    if (block[BLOCK_OF(p)].use == LARGE) return block[BLOCK_OF(p)].marked ? v : 0;
    return IS_HEADER(*p) ? 0 : *p;
}

#ifdef REPLAY
/* The same for any value. */
static word new_value(word v)
{
    if (TAG_OF(v) == TAG_OBJECT) return survivor(v);
    if (TAG_OF(v) != TAG_PAIR) return v;
    word *p = UNTAG_PTR(v, TAG_PAIR);
    if (!IN_HEAP(p) || fate[BLOCK_OF(p)] == STAYS) return v;
    return IS_MOVED(*p) ? TAG_PTR(MOVED_ADDRESS(*p), TAG_PAIR) : 0;
}
#endif

/* All other processors are stopped, and we, P, hold heap_lock. */
static void collect(struct processor *P, int nobody_helps)
{
    word *stacks = malloc(processor_count * sizeof(word));
    if (!stacks) fatal("out of memory");
    for (int i = 0; i < processor_count; i++) {
        stacks[i] = close_region(processors[i]);
        if (stacks[i] != FALSE) stacks[i] = without_old_frames(stacks[i]);
    }
    check_heap("before");
    for (size_t b = 0; b < blocks_top; b++) {
        block[b].marked = 0;
        fate[b] = block[b].use == SMALL ? MOVES : block[b].use == LARGE ? MARKS : STAYS;
    }
    alone = nobody_helps;

    for (int i = 0; i < processor_count; i++) {
        forward_place(&stacks[i]);
        forward_place(&processors[i]->dynamic);
        forward_place(&processors[i]->thread);
    }
    for (size_t i = 0; i < root_count; i++) forward_place(roots[i]);
    if (visit_scheduler_roots) visit_scheduler_roots(forward_place);
    host_visit_roots(forward_place);
    scan_static(__start_tower_data, __stop_tower_data);
    for (word *s = __start_tower_symbols; s < __stop_tower_symbols; s += 1 + SYMBOL_FIELDS) forward_place(s + 1);     /* the value */
    visit_modules(scan_static);

    /* Let the others help. */
    working = 1;
    collecting = 1;
    pthread_cond_broadcast(&resumed);
    pthread_mutex_unlock(&heap_lock);
    work_on(&worker);
    pthread_mutex_lock(&heap_lock);
    collecting = 0;
    while (helpers) pthread_cond_wait(&stopped, &heap_lock);
    host_values_survive(survivor);
#ifdef REPLAY
    replay_collected(new_value);
#endif

    /* Free what was not reached. */
    int dead = 0;                                           /* is the large object we are in? */
    for (size_t b = 0; b < blocks_top; b++) {
        if (block[b].use == FREE) continue;
        if (block[b].use != MORE) dead = fate[b] == MOVES || (fate[b] == MARKS && !block[b].marked);
        if (dead) free_block(b);
        fate[b] = STAYS;
    }

    size_t live = blocks_used;
    for (int i = 0; i < processor_count; i++) {
        new_region(processors[i]);
        if (stacks[i] != FALSE) push_underflow(processors[i], stacks[i], 0);
    }
    check_heap("after");
    free(stacks);
    /* Collect again when twice as much has been allocated as is alive now; or if that is not much, up to
    ** four times as much: more will have died, so less is copied. Programs that hardly need
    ** any memory still get the minimum. */
    size_t space = 4 * live, least = MINIMUM_BLOCKS * processor_count, usual = USUAL_BLOCKS * processor_count;
    if (space > usual) space = usual;
    if (space < least) space = least;
    if (space < 2 * live) space = 2 * live;
    blocks_limit = blocks_used + space;
    size_t most = most_alive(), may = may_survive();
    if (live > most && enough >= most && MAY_END(live > most_blocks)) fatal(NO_MEMORY);     /* after the last error */
    size_t next = live > most ? most : live > may ? live + (most - live) / 2 : may;
    if (live > enough) {
        enough = next;
#ifdef REPLAY
        replay_exhausted();
#else
        P->exhausted = 1;
#endif
    } else if (enough > next) enough = next;                  /* some of it has died */
    /* Collect before everything is full, so that there is an error first; but what is left
    ** must be used, also if that takes a collection for every few blocks. */
    size_t last = enough + (most - enough) / 2;
    if (last < blocks_used + spare) last = blocks_used + spare;
    if (blocks_limit > last) blocks_limit = last;
    /* Until the end of the next collection we will need this much: what is allocated before it, and
    ** what it copies. If it was more before, it may soon be more again, and memory from the system
    ** is slower than copying to it: so give back what is too much little by little. For each processor two blocks more, as
    ** a region and a copy end somewhere in a block: else a small heap would give some back each time, and ask for them again. */
    static size_t kept;
    size_t needed = blocks_limit - blocks_used + live + 2 * processor_count + 1;
    kept -= kept / 8;
    if (kept < needed) kept = needed;
    release_memory(kept);
}


/* ---- Stopping the world ----------------------------------------------------------------- */

/*
** `running` counts the processors that may be touching the heap. To collect,
** a processor raises `stop`, sets everybody's reserve to HUGE so that their
** next space test fails, and waits until it is the only one running.
*/
#define HUGE_RESERVE  ((word)1 << 62)

static int running, stop;

static void set_reserve(struct processor *P, word n) { __atomic_store_n(&P->reserve, n, __ATOMIC_RELAXED); }

/* Call with heap_lock. Until the end of the collection, if there is one, help. */
static void wait_while_stopped(void)
{
    while (stop) {
        if (!collecting || alone) { pthread_cond_wait(&resumed, &heap_lock); continue; }
        helpers++;
        pthread_mutex_unlock(&heap_lock);
        pthread_mutex_lock(&collect_lock);
        working++;
        pthread_mutex_unlock(&collect_lock);
        work_on(&worker);
        pthread_mutex_lock(&heap_lock);
        if (--helpers == 0) pthread_cond_signal(&stopped);
        while (collecting) pthread_cond_wait(&resumed, &heap_lock);
    }
}

void begin_blocking(struct processor *P)
{
    (void)P;
    pthread_mutex_lock(&heap_lock);
    running--;
    pthread_cond_signal(&stopped);
    pthread_mutex_unlock(&heap_lock);
}

/* We may just have hidden the sign that somebody wants something of P. */
void look_again(struct processor *P)
{
    __atomic_thread_fence(__ATOMIC_SEQ_CST);
    if (__atomic_load_n(&P->preempt, __ATOMIC_RELAXED) || P->exhausted || signals_pending() || interruption_pending(P)) interrupt(P);
}

void end_blocking(struct processor *P)
{
    pthread_mutex_lock(&heap_lock);
    wait_while_stopped();
    running++;
    set_reserve(P, RESERVE_BYTES);
    pthread_mutex_unlock(&heap_lock);
    look_again(P);
}

void let_collect(struct processor *P)
{
    if (__atomic_load_n(&P->reserve, __ATOMIC_RELAXED) == HUGE_RESERVE) {
        begin_blocking(P);
        end_blocking(P);
    }
}

static struct { size_t collections, blocks_copied, most_blocks; word stopping, collecting, longest; } statistics;

size_t collection_count(void) { return statistics.collections; }
word collecting_ns(void) { return statistics.collecting; }
size_t heap_in_use(void) { return __atomic_load_n(&blocks_used, __ATOMIC_RELAXED) * BLOCK_BYTES; }

/* What others have in their regions is only as new as their last visit to the runtime. */
size_t bytes_allocated(word *hp)
{
    size_t words = 0;
    pthread_mutex_lock(&heap_lock);
    for (int i = 0; i < processor_count; i++) {
        struct processor *P = processors[i];
        words += P->allocated + ((P == &vm ? hp : P->hp) - P->low);
    }
    pthread_mutex_unlock(&heap_lock);
    return words * sizeof(word);
}

void print_statistics(void)
{
    fprintf(stderr, "collections: %zu, %.1f ms (longest %.2f ms, waiting for others to stop %.1f ms); "
            "copied %zu MB; at most %zu MB in use; %d processors\n",
            statistics.collections, statistics.collecting / 1e6, statistics.longest / 1e6, statistics.stopping / 1e6,
            statistics.blocks_copied * BLOCK_BYTES >> 20, statistics.most_blocks * BLOCK_BYTES >> 20, processor_count);
}

static void stop_and_collect(struct processor *P)
{
    word start = clock_ns(), ready;
    if (blocks_used > statistics.most_blocks) statistics.most_blocks = blocks_used;
    stop = 1;
    for (int i = 0; i < processor_count; i++) set_reserve(processors[i], HUGE_RESERVE);
    int nobody_helps = running == 1;                        /* all others sleep, or wait for something */
    while (running > 1) pthread_cond_wait(&stopped, &heap_lock);
    ready = clock_ns();
    collect(P, nobody_helps);
    statistics.collections++;
    statistics.blocks_copied += blocks_used - processor_count;
    statistics.stopping += ready - start;
    word all = clock_ns() - start;
    statistics.collecting += all;
    if (all > statistics.longest) statistics.longest = all;
    for (int i = 0; i < processor_count; i++) set_reserve(processors[i], RESERVE_BYTES);
    stop = 0;
    pthread_cond_broadcast(&resumed);
}

void enter_runtime(struct processor *P, size_t words)
{
    pthread_mutex_lock(&heap_lock);
    set_reserve(P, RESERVE_BYTES);
    if (stop) {                                             /* somebody else is collecting */
        running--;
        pthread_cond_signal(&stopped);
        wait_while_stopped();
        running++;
    }
    int full = blocks_used > blocks_limit;                  /* see allocate_large */
    if (full || (size_t)(P->sp - P->hp) < RESERVE + words) {
        if (full || blocks_used + 1 > blocks_limit)
            stop_and_collect(P);
        else {                                              /* go on in a new region */
            word stack = close_region(P);
            new_region(P);
            if (stack != FALSE) push_underflow(P, stack, 0);
        }
    }
    pthread_mutex_unlock(&heap_lock);
    if ((size_t)(P->sp - P->hp) < RESERVE + words) fatal("object too large for a region");
    host_release_values();
}

/* Will the collector leave this object where it is? */
int never_moves(word object)
{
    word *p = UNTAG_PTR(object, TAG_OBJECT);
    return !IN_HEAP(p) || block[BLOCK_OF(p)].use == LARGE;
}

/* May we allocate something large? If not, collect at the next space test: then ask again. */
int room_for(struct processor *P, size_t words)
{
    pthread_mutex_lock(&heap_lock);
    int ok = blocks_used + words / BLOCK_WORDS < most_alive();
#ifdef REPLAY
    ok = !REPLAYED_CHANCE('m', !ok);
    if (!ok) replay_end();
#endif
    if (!ok) blocks_limit = 0, set_reserve(P, HUGE_RESERVE);
    pthread_mutex_unlock(&heap_lock);
    return ok;
}

word *allocate_large(struct processor *P, size_t words)
{
    size_t n = (words + BLOCK_WORDS - 1) / BLOCK_WORDS;
    pthread_mutex_lock(&heap_lock);
    size_t b = take_blocks(n, LARGE);
    block[b].end = (word *)words;
    P->allocated += words;
    if (blocks_used > blocks_limit) set_reserve(P, HUGE_RESERVE);   /* collect soon */
    pthread_mutex_unlock(&heap_lock);
    return BLOCK_START(b);
}

/*
** Called by each processor's OS thread when it starts. If there is a collection,
** we only wait for its end: it does not know about us yet, and may be copying
** as if it were `alone`, without atomic operations. Were we to help, there could be
** two copies of one object.
*/
void start_processor(struct processor *P)
{
    pthread_mutex_lock(&heap_lock);
    while (stop) pthread_cond_wait(&resumed, &heap_lock);
    running++;
    set_reserve(P, RESERVE_BYTES);
    new_region(P);
    pthread_attr_t usual;
    size_t c_stack = 0;                                     /* how large is it? The main one is like the others */
    if (!pthread_attr_init(&usual)) pthread_attr_getstacksize(&usual, &c_stack);
    P->direct_bytes = (c_stack < MAX_C_STACK ? c_stack : MAX_C_STACK) / 16 & ~(size_t)7;
    P->id = processor_count;
    P->open_end = OPEN_END(P->id);
    processors[P->id] = P;
    __atomic_store_n(&processor_count, processor_count + 1, __ATOMIC_RELEASE);
    if (enough > may_survive()) enough = may_survive();     /* less, now that there is one more */
    if (blocks_limit > most_alive()) blocks_limit = most_alive();
    pthread_mutex_unlock(&heap_lock);
}

#ifdef REPLAY
/* Has the object at p been allocated? */
int object_exists(word *p)
{
    if (!IN_HEAP(p)) return 1;
    size_t b = BLOCK_OF(p);
    return (block[b].use == SMALL && !(p >= vm.hp && p < vm.sp && p >= vm.low && p < vm.low + BLOCK_WORDS)) || block[b].use == LARGE;
}

size_t heap_bytes(void) { return blocks_used * BLOCK_BYTES; }

/* While a debugger looks around, objects shall stay where they are, if possible. */
void keep_objects_in_place(void) { blocks_limit += ((size_t)1 << 30) / BLOCK_BYTES; }
#endif

void interrupt(struct processor *P) { set_reserve(P, HUGE_RESERVE); }
