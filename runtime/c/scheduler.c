/*
** scheduler.c - green threads on several cores
** ============================================
**
** A green thread is a record of the language (lib/threads.scm), whose first
** field, `resume`, says how to go on: a continuation, or for a new thread a
** closure to call. Everything else about threads (join, mutexes, channels...)
** is written in the language, with these operations:
**
**     (%suspend f)   save the stack in the current thread, then call (f thread).
**                    If f returns, the thread just goes on. Otherwise f has put
**                    the thread where somebody will find it, and calls:
**     (%schedule)    abandon the stack and run some other thread
**     (%ready! t)    let t run again
**     (%yield)       let others run
**     (%sleep ns)    let others run for some time
**
** Saving the stack makes it an object of the heap. From then on any processor
** can run the thread, even before the one that saved it has called %schedule.
**
** There is a processor (an OS thread) for each core, started when the first
** green thread is. Each has a queue of threads ready to run; when it is empty,
** the processor steals from the others, and when nothing is found, sleeps.
*/
#define _GNU_SOURCE
#include <time.h>
#include <unistd.h>
#include "runtime.h"
#include "explore.h"

/* The fields of threads: see lib/threads.scm. */
#define THREAD_RESUME(t)     RECORD_REF(t, 1)
#define THREAD_SLOT(t)       RECORD_REF(t, 2)
#define THREAD_PENDING(t)    RECORD_REF(t, 7)
#define THREAD_WAITS_FOR(t)  RECORD_REF(t, 8)

/*
** What THREAD_RESUME can be:
**
**     #f              the thread is running, or has ended
**     a closure       it is new: call this
**     a continuation  return to it
**     a vector        [continuation, host call]: it waits inside a callback, on the
**                     C stack of that call
*/


/* ---- Queues ------------------------------------------------------------------------ */

/*
** The threads ready to run on a processor: slots head..tail-1, modulo the size.
** Only the owner adds, at the tail. Everybody takes from the head, by moving it
** with compare-and-swap. A slot is not reused before the head has passed it, so
** if the swap succeeds, what was read before from the slot was good.
*/
#define QUEUE_SIZE 256

struct queue {
    _Alignas(64) size_t head;
    _Alignas(64) size_t tail;
    word slot[QUEUE_SIZE];
};

static struct queue *queues;                            /* one for each processor */

/* Threads that did not fit in the queue of their processor; the first is the oldest. */
static word  *overflow;
static size_t overflow_first, overflow_count, overflow_size;
#define OVERFLOW(i)  overflow[(overflow_first + (i)) % overflow_size]
static pthread_mutex_t overflow_lock = PTHREAD_MUTEX_INITIALIZER;

/*
** Only one processor can continue a thread suspended inside a callback (see
** hostcall.h). Such a thread resumes with a vector #(continuation host-call), and
** instead of a queue goes to the list `ready` of that processor.
*/
struct host_call *waits_in(word thread)
{
    word resume = THREAD_RESUME(thread);
    return IS_VECTOR(resume) ? (struct host_call *)AT_ADDRESS(VECTOR_REF(resume, 1)) : NULL;
}

/* May be used by an OS thread that is not a processor. */
static void push_ready(struct host_call *h)
{
    struct host_call **ready = &h->processor->ready;        /* h may be gone as soon as it is in the list */
    h->next_ready = __atomic_load_n(ready, __ATOMIC_RELAXED);
    while (!__atomic_compare_exchange_n(ready, &h->next_ready, h, 0, __ATOMIC_ACQ_REL, __ATOMIC_RELAXED)) ;
}

static void push_overflow(word thread)
{
    pthread_mutex_lock(&overflow_lock);
    if (overflow_count == overflow_size) {
        size_t size = 2 * overflow_size + 1024;
        word *larger = malloc(size * sizeof(word));
        if (!larger) fatal("out of memory");
        for (size_t i = 0; i < overflow_count; i++) larger[i] = OVERFLOW(i);
        free(overflow);
        overflow = larger, overflow_first = 0, overflow_size = size;
    }
    OVERFLOW(overflow_count) = thread;
    __atomic_store_n(&overflow_count, overflow_count + 1, __ATOMIC_RELEASE);
    pthread_mutex_unlock(&overflow_lock);
}

/* Returns true if another processor must be told, with wake_all. */
static int push(struct processor *P, word thread)
{
    if (EXPLORING) return push_overflow(thread), 0;     /* for rt_made_ready */
    struct host_call *h = waits_in(thread);
    if (h) {
        struct processor *owner = h->processor;
        push_ready(h);
        return owner != P;
    }
    struct queue *q = &queues[P->id];
    size_t head = __atomic_load_n(&q->head, __ATOMIC_ACQUIRE);
    if (q->tail - head < QUEUE_SIZE) {
        __atomic_store_n(&q->slot[q->tail % QUEUE_SIZE], thread, __ATOMIC_RELAXED);
        __atomic_store_n(&q->tail, q->tail + 1, __ATOMIC_RELEASE);
    } else
        push_overflow(thread);
    return 0;
}

/* Take a thread from q; 0 if there is none. */
static word take(struct queue *q)
{
    size_t head = __atomic_load_n(&q->head, __ATOMIC_ACQUIRE);
    for (;;) {
        if (head == __atomic_load_n(&q->tail, __ATOMIC_ACQUIRE)) return 0;
        word thread = __atomic_load_n(&q->slot[head % QUEUE_SIZE], __ATOMIC_RELAXED);
        if (__atomic_compare_exchange_n(&q->head, &head, head + 1, 0, __ATOMIC_ACQ_REL, __ATOMIC_ACQUIRE))
            return thread;
    }
}

/* Take one of the overflow, and move up to `more` others to our queue, where there must be room. */
static word take_overflow(struct processor *P, int more)
{
    word thread = 0;
    if (__atomic_load_n(&overflow_count, __ATOMIC_ACQUIRE) == 0) return 0;
    pthread_mutex_lock(&overflow_lock);
    for (int i = 0; i <= more && overflow_count; i++) {
        word t = OVERFLOW(0);
        overflow_first = (overflow_first + 1) % overflow_size;
        __atomic_store_n(&overflow_count, overflow_count - 1, __ATOMIC_RELEASE);
        if (thread) {
            struct queue *q = &queues[P->id];
            __atomic_store_n(&q->slot[q->tail % QUEUE_SIZE], t, __ATOMIC_RELAXED);
            __atomic_store_n(&q->tail, q->tail + 1, __ATOMIC_RELEASE);
        } else
            thread = t;
    }
    pthread_mutex_unlock(&overflow_lock);
    return thread;
}

/* Is there something in q? */
static int occupied(struct queue *q)
{
    return __atomic_load_n(&q->head, __ATOMIC_ACQUIRE) != __atomic_load_n(&q->tail, __ATOMIC_ACQUIRE);
}

/* Take half of what another processor has. */
static word steal_from(struct processor *P, struct queue *victim)
{
    word thread = take(victim);
    size_t more = (__atomic_load_n(&victim->tail, __ATOMIC_RELAXED) - __atomic_load_n(&victim->head, __ATOMIC_RELAXED)) / 2;
    for (size_t i = 0; thread && i < more && i < QUEUE_SIZE / 2; i++) {
        word t = take(victim);
        if (!t) break;
        push(P, t);
    }
    return thread;
}


/* ---- Sleeping threads ------------------------------------------------------------------ */

/* A binary heap: the first to wake up is at 0. Protected by idle_lock, except
** next_wake: the time of the first, or a time that never comes. Each thread knows
** its place, in its slot, so that a timer that is no longer needed can be removed. */
static struct sleeper { word when, thread; } *sleepers;
static size_t sleeper_count, sleeper_size;
#define NEVER  (~(word)0)
static word next_wake = NEVER;

static void set_next_wake(void)
{
    __atomic_store_n(&next_wake, sleeper_count ? sleepers[0].when : NEVER, __ATOMIC_RELAXED);
}
static int somebody_wakes(word time) { return __atomic_load_n(&next_wake, __ATOMIC_RELAXED) <= time; }

static void place(size_t i, struct sleeper s)
{
    sleepers[i] = s;
    STORE(THREAD_SLOT(s.thread), FIX(i));
}

/* Put s at i, where there is a hole, or closer to the first. */
static void move_up(size_t i, struct sleeper s)
{
    for (; i > 0 && sleepers[(i - 1) / 2].when > s.when; i = (i - 1) / 2) place(i, sleepers[(i - 1) / 2]);
    place(i, s);
}

static void add_sleeper(word when, word thread)
{
    if (sleeper_count == sleeper_size) {
        sleepers = realloc(sleepers, (sleeper_size = 2 * sleeper_size + 64) * sizeof *sleepers);
        if (!sleepers) fatal("out of memory");
    }
    move_up(sleeper_count++, (struct sleeper){ when, thread });
    set_next_wake();
}

static word remove_sleeper(size_t i)
{
    word thread = sleepers[i].thread;
    size_t n = --sleeper_count;
    struct sleeper last = sleepers[n];
    if (i < n) {
        for (size_t child; (child = 2 * i + 1) < n; i = child) {
            if (child + 1 < n && sleepers[child + 1].when < sleepers[child].when) child++;
            if (last.when <= sleepers[child].when) break;
            place(i, sleepers[child]);
        }
        move_up(i, last);
    }
    STORE(THREAD_SLOT(thread), FALSE);
    set_next_wake();
    return thread;
}


/* ---- Finding something to do --------------------------------------------------------------- */

/*
** A processor with an empty queue first searches: it looks at the queues of the
** others for some microseconds. If it finds nothing it sleeps, that is, becomes
** idle. Waking up an idle processor takes a system call, so we only do it if
** nobody is searching.
*/
static pthread_mutex_t idle_lock = PTHREAD_MUTEX_INITIALIZER;
static pthread_cond_t  work;                            /* signaled when there is some */
static int idle, searching;                             /* numbers of processors */

/* Call after adding a thread to a queue. */
void wake_somebody(void)
{
    /* Either we see that a processor is idle or searching, or it sees the thread
    ** we added when it looks at the queues one last time: hence this fence, and
    ** its counterparts in search() and next_thread(). */
    __atomic_thread_fence(__ATOMIC_SEQ_CST);
    if (__atomic_load_n(&searching, __ATOMIC_RELAXED) || !__atomic_load_n(&idle, __ATOMIC_RELAXED)) return;
    pthread_mutex_lock(&idle_lock);
    pthread_cond_signal(&work);
    pthread_mutex_unlock(&idle_lock);
}

static void wake_all(void)
{
    pthread_mutex_lock(&idle_lock);
    pthread_cond_broadcast(&work);
    pthread_mutex_unlock(&idle_lock);
}

/*
** For poll.c, whose OS thread is not a processor, so the collector does not stop
** it: it must not look into objects. If the thread waits inside a callback, h is
** its host call; poll.c asked for it, with waits_in, when the wait began.
*/
void lock_scheduler(void)           { pthread_mutex_lock(&idle_lock); }
void unlock_scheduler(void)         { pthread_mutex_unlock(&idle_lock); }
void push_from_outside(word thread, struct host_call *h)    /* the scheduler is locked */
{
    if (h) {
        push_ready(h);
        pthread_cond_broadcast(&work);                      /* only one processor will do */
    } else
        push_overflow(thread);
}

/* Threads whose time has come go to our queue. */
static void wake_sleepers(struct processor *P)
{
    if (__atomic_load_n(&next_wake, __ATOMIC_RELAXED) == NEVER) return;
#ifdef REPLAY
    if (replay_playing()) {
        if (!replay_optional('Z', 0)) return;
        for (int n = (int)replay_more(0); n > 0; n--) push(P, remove_sleeper(0));
        replay_end();
        return;
    }
#endif
    word t = clock_ns();
    if (!REPLAYED_CHANCE('Z', somebody_wakes(t))) return;
    int woken = 0, elsewhere = 0;
    pthread_mutex_lock(&idle_lock);
    for (; sleeper_count && sleepers[0].when <= t; woken++) elsewhere |= push(P, remove_sleeper(0));
    pthread_mutex_unlock(&idle_lock);
    REPLAYED_DETAIL(woken);
    if (elsewhere) wake_all();
    if (woken > 1) wake_somebody();
}

/* A thread that waited inside a callback on P and can go on, or 0. */
static word take_ready(struct processor *P)
{
    if (!P->ready_first && __atomic_load_n(&P->ready, __ATOMIC_RELAXED))
        for (struct host_call *h = __atomic_exchange_n(&P->ready, NULL, __ATOMIC_ACQ_REL), *next; h; h = next) {
            next = h->next_ready;                           /* reverse them */
            h->next_ready = P->ready_first;
            P->ready_first = h;
        }
    struct host_call *h = P->ready_first;
    if (!h) return 0;
    P->ready_first = h->next_ready;
    return h->thread;
}

/*
** What P can run without asking others. Our queue may never be empty, so now and
** then something else goes first. Most turns are short, and then the overflow,
** which has a lock, can wait for 64 of them. But if threads compute, each turn is
** a whole time slice, and those that poll.c woke up are in the overflow: we look
** there sooner, and take as many as we have room for.
*/
static word own_thread(struct processor *P)
{
    wake_sleepers(P);
    unsigned turn = P->turn++;
    word thread = 0;
    if (turn % 2) thread = take_ready(P);
    else if (turn % (P->interrupted ? 4 : 64) == 0) {
        struct queue *q = &queues[P->id];
        size_t used = q->tail - __atomic_load_n(&q->head, __ATOMIC_ACQUIRE);        /* others only take from it */
        thread = take_overflow(P, (QUEUE_SIZE - used) / 2);
    }
    P->interrupted = 0;
#ifdef REPLAY
    if (turn % 64 == 0) poll_files(0, 0);
#endif
    if (!thread) thread = take(&queues[P->id]);
    if (!thread) thread = take_overflow(P, QUEUE_SIZE / 2);
    return thread ? thread : take_ready(P);
}

/*
** Look for something to steal, but only take what has been waiting since the
** last time we looked. Threads that communicate wake each other up all the time;
** the one that is ready will run in a moment, where its data is. Moving it to
** another processor would only slow it down.
*/
#define ROUNDS  20
#define PAUSES  128                                     /* between rounds; 2 to 5 microseconds */

static word search(struct processor *P)
{
    size_t seen[MAX_PROCESSORS];
    word thread = 0;
    __atomic_add_fetch(&searching, 1, __ATOMIC_SEQ_CST);
    for (int round = 0; round < ROUNDS && !thread; round++) {
        int n = __atomic_load_n(&processor_count, __ATOMIC_ACQUIRE);
        for (int i = 1; i < n && !thread; i++) {
            int v = (P->id + i) % n;
            size_t head = __atomic_load_n(&queues[v].head, __ATOMIC_ACQUIRE);
            if (round && seen[v] == head && occupied(&queues[v])) thread = steal_from(P, &queues[v]);
            seen[v] = head;
        }
        if (!thread) {
            for (int i = 0; i < PAUSES; i++) PAUSE();
            let_collect(P);
            thread = own_thread(P);
        }
    }
    int others = __atomic_sub_fetch(&searching, 1, __ATOMIC_SEQ_CST);
    if (thread && !others) wake_somebody();             /* there may be more where this came from */
    return thread;
}

/* Is there a thread that will go on inside a callback, once its processor has woken up? */
static int somebody_ready(void)
{
    for (int i = 0; i < processor_count; i++)
        if (__atomic_load_n(&processors[i]->ready, __ATOMIC_ACQUIRE)) return 1;
    return 0;
}

/* Why did next_thread return 0? Another processor may serve the signals before we do, so we cannot find out later. */
static _Thread_local int is_deadlock;

/* The next thread to run on P, or 0 if there are signals, or if all are waiting for each other. Our stack must be
** empty: we may have to wait, and there may be collections meanwhile. */
static word next_thread(struct processor *P)
{
    is_deadlock = 0;
#ifdef REPLAY                                           /* there are no others */
    for (;;) {
        word thread = own_thread(P);
        if (thread) return thread;
        if (signals_pending()) return 0;
        if (!sleeper_count && !threads_poll()) { is_deadlock = 1; return 0; }
        if (!replay_wait(sleeper_count ? sleepers[0].when : 0)) return 0;
    }
#endif
    for (;;) {
        word thread = own_thread(P);
        if (!thread && __atomic_load_n(&searching, __ATOMIC_RELAXED) < 2) thread = search(P);
        if (thread) return thread;
        if (signals_pending()) return 0;                /* whoever they are for may be waiting */

        begin_blocking(P);
        pthread_mutex_lock(&idle_lock);
        __atomic_store_n(&idle, idle + 1, __ATOMIC_RELAXED);
        __atomic_thread_fence(__ATOMIC_SEQ_CST);
        int deadlock = 0, found = __atomic_load_n(&overflow_count, __ATOMIC_ACQUIRE) > 0
                                  || __atomic_load_n(&vm.ready, __ATOMIC_ACQUIRE);
        for (int i = 0; i < __atomic_load_n(&processor_count, __ATOMIC_ACQUIRE) && !found; i++)
            found = occupied(&queues[i]);
        if (!found) {
            if (sleeper_count) {
                word when = sleepers[0].when;
                struct timespec t = { when / 1000000000, when % 1000000000 };
                pthread_cond_timedwait(&work, &idle_lock, &t);
            } else if (idle == __atomic_load_n(&processor_count, __ATOMIC_ACQUIRE) && !threads_poll() && !somebody_ready())
                deadlock = 1;
            else
                pthread_cond_wait(&work, &idle_lock);
        }
        __atomic_store_n(&idle, idle - 1, __ATOMIC_RELAXED);
        pthread_mutex_unlock(&idle_lock);
        end_blocking(P);
        if (deadlock) { is_deadlock = 1; return 0; }
    }
}


/* ---- Processors ------------------------------------------------------------------------------- */

#define TIME_SLICE  5000000                             /* nanoseconds */

/* An OS thread of its own: from time to time, interrupt processors that have
** something else to do. They will notice at their next test for space. */
[[maybe_unused]] static void *ticker(void *unused)
{
    struct timespec slice = { 0, TIME_SLICE };
    for (;;) {
        nanosleep(&slice, NULL);
        int due = somebody_wakes(clock_ns());
        if (signals_pending()) wake_somebody();         /* if all wait, nobody else would see them */
        for (int i = 0; i < __atomic_load_n(&processor_count, __ATOMIC_ACQUIRE); i++) {
            struct queue *q = &queues[i];
            if (due || __atomic_load_n(&overflow_count, __ATOMIC_RELAXED)
                || __atomic_load_n(&processors[i]->ready, __ATOMIC_RELAXED)
                || __atomic_load_n(&q->head, __ATOMIC_RELAXED) != __atomic_load_n(&q->tail, __ATOMIC_RELAXED)) {
                __atomic_store_n(&processors[i]->preempt, 1, __ATOMIC_RELAXED);
                interrupt(processors[i]);
            }
        }
    }
    return unused;
}

static void *run_processor(void *unused)
{
    struct processor *P = &vm;
    P->dynamic = NIL;
    P->thread = FALSE;
    start_processor(P);
    rt_schedule(P->sp, P->hp, FALSE, FALSE, FALSE, FALSE);
    return unused;
}

static void visit_threads(void (*visit)(word *))
{
    /* The processors are stopped; the lock is for the OS thread of poll.c. */
    lock_scheduler();
    visit_waiters(visit);
    for (int i = 0; i < processor_count; i++)
        for (size_t j = queues[i].head; j != queues[i].tail; j++) visit(&queues[i].slot[j % QUEUE_SIZE]);
    for (size_t i = 0; i < overflow_count; i++) visit(&OVERFLOW(i));
    for (size_t i = 0; i < sleeper_count; i++) visit(&sleepers[i].thread);
    unlock_scheduler();
}

#ifdef REPLAY
int others_ready(void) { return queues && (occupied(&queues[0]) || overflow_count || sleeper_count || vm.ready || vm.ready_first); }
#endif

/* How many processors? One for each core, unless TOWER_CORES says otherwise. */
static int cores(void)
{
#if defined(EXPLORE) || defined(REPLAY)
    return 1;
#endif
    char *s = getenv("TOWER_CORES");
    long n = s && *s ? strtol(s, NULL, 10) : sysconf(_SC_NPROCESSORS_ONLN);
    return n < 1 ? 1 : n > MAX_PROCESSORS ? MAX_PROCESSORS : (int)n;
}

/* Called once, by the first processor, when it starts the first thread. */
void start_scheduler(void)
{
    if (queues) return;
    int n = cores();
    pthread_t t;
    pthread_condattr_t a;
    pthread_condattr_init(&a);
    pthread_condattr_setclock(&a, CLOCK_MONOTONIC);
    pthread_cond_init(&work, &a);
    queues = aligned_alloc(64, n * sizeof *queues);
    if (!queues) fatal("out of memory");
    memset(queues, 0, n * sizeof *queues);
    visit_scheduler_roots = visit_threads;
#ifdef REPLAY                                           /* replay.c counts the time */
    return;
#endif
#ifndef EXPLORE                                          /* there, threads run until they wait */
    if (pthread_create(&t, NULL, ticker, NULL)) fatal("cannot start an OS thread");
#endif
    for (int i = 1; i < n; i++)
        if (pthread_create(&t, NULL, run_processor, NULL)) fatal("cannot start an OS thread");
}


/* The end of a section in which we could not be interrupted, but should have been. */
void let_in(void)
{
    vm.leaving = 0;
    INTERRUPT_SELF();
}


/* ---- The operations --------------------------------------------------------------------------------- */

/*
** Drop the stack, run another thread.
**
** If we are in a callback, the others run on another C stack, and host_wait
** returns when our thread can go on. If the next thread is one that waited inside
** a callback, it is up to host_wait, on the C stack of that callback, to return it:
** we stay here until this C stack is needed again.
*/
static word thread_to_run(void)
{
    if (vm.host) return host_wait();
    for (;;) {
        word thread = next_thread(&vm);
        struct host_call *h = thread ? waits_in(thread) : NULL;
        if (!h) return thread;
        host_continue(h);
    }
}

SEGMENT(rt_schedule)
{
    start_scheduler();                                  /* the only thread may be the first to wait */
    sp = vm.high;
    __atomic_store_n(&vm.thread, FALSE, __ATOMIC_RELAXED);      /* rt_poke looks at it */
    if (EXPLORING && (vm.leaving & ~MISSED) != ON_THE_WAY && vm.leaving > (HELD | MISSED))      /* HELD: see %finish-thread */
        FAILED("a thread stops while it holds interruptions back");
    if (vm.leaving & MISSED && !EXPLORING) INTERRUPT(&vm);      /* it may be a signal */
    vm.leaving = 0;
    vm.dynamic = NIL;
    LAST_STEP();
    SAVE_REGISTERS();
    a1 = thread_to_run();
    LOAD_REGISTERS();
    sp = vm.high;
    if (!a1) {
        FRAME(0, rt_schedule_again);
        if (!is_deadlock) FORWARD(rt_serve_signals);
        TRAP(FALSE, intern("deadlock", 8, &vm), FALSE, FALSE);
    }
    /* Thread a1 is ours: its stack, and what it was waiting for or 'again (see %wait in lib/threads.scm). */
    NEXT_STEP(rt_run, 1, STEP_WRITE, a1, 1, FALSE);
    a2 = THREAD_RESUME(a1);
    if (a2 == FALSE) FAILED("a thread was made ready while it was running");
    THREAD_RESUME(a1) = FALSE;                          /* do not keep an old stack alive */
    NEXT_STEP(rt_run_why, 2, STEP_WRITE, a1, 8, FALSE);
    a3 = THREAD_WAITS_FOR(a1);
    STORE(THREAD_WAITS_FOR(a1), FALSE);
    /* First we say who is running, then look whether it is to be interrupted. Those who interrupt
    ** threads do it the other way round (rt_poke), so one of us will see the other. */
    NEXT_STEP(rt_run_thread, 3, STEP_RUN, a1, 0, FALSE);
    __atomic_exchange_n(&vm.thread, a1, __ATOMIC_SEQ_CST);
    NEXT_STEP(rt_run_look, 3, STEP_LOOK, a1, 7, FALSE);
    if (IS_CLOSURE(__atomic_load_n(&THREAD_PENDING(a1), __ATOMIC_SEQ_CST))) INTERRUPT_SELF();
    if (IS_VECTOR(a2)) a2 = VECTOR_REF(a2, 0);
    if (IS_CLOSURE(a2)) {
        FRAME(0, rt_schedule_again);
        ARGC(0);
        JUMP0(CODE_OF(a2), a2);
    }
    vm.sp = sp;
    push_underflow(&vm, a2, 0);
    sp = vm.sp;
    vm.dynamic = OBJECT_FIELD(a2, 1);
    RETURN(a3 == FALSE ? VOID : a3);
}

/* What a new thread returns to. */
SEGMENT(rt_schedule_again) { FORWARD(rt_schedule); }

/* (%poke thread): if it is running, it shall look at its pending field, soon. */
SEGMENT(rt_poke)
{
    STEP(rt_poke, 1, STEP_POKE, a1, 0, FALSE);
    for (int i = 0; i < __atomic_load_n(&processor_count, __ATOMIC_ACQUIRE); i++)
        if (__atomic_load_n(&processors[i]->thread, __ATOMIC_SEQ_CST) == a1) INTERRUPT(processors[i]);
    RETURN(VOID);
}

/*
** (%suspend f)
**
** As soon as f has shown the thread to others, one of them may run it, while we
** are still on our way to %schedule. If our time slice ended just then, we would
** put the thread in our queue, and it would run twice. So as long as we are
** `leaving`, we are not interrupted.
*/
SEGMENT(rt_stay)                                        /* f returned: we go on */
{
    POP_FRAME(0);
    NEXT_STEP(rt_stay_here, 1, STEP_WRITE, vm.thread, 1, FALSE);
    if (EXPLORING && THREAD_RESUME(vm.thread) == FALSE) FAILED("a thread runs on two processors");
    THREAD_RESUME(vm.thread) = FALSE;
    NEXT_STEP(rt_stay_let_go, 1, STEP_LET_GO, vm.thread, 0, FALSE);
    LET_GO(ON_THE_WAY);
    RETURN(a1);
}

/* Save the stack in the current thread. */
#define SAVE_THREAD()                                                       \
    do {                                                                    \
        vm.sp = sp;                                                         \
        word k_ = capture(&vm), resume_ = k_;                               \
        sp = vm.sp;                                                         \
        if (CURRENT_LEVEL) {                                                \
            vm.host->thread = vm.thread;                                    \
            OBJECT(resume_, KIND_VECTOR, 2);                                \
            INIT(resume_, 0, k_);                                           \
            INIT(resume_, 1, ADDRESS(vm.host));                             \
        }                                                                   \
        STORE(THREAD_RESUME(vm.thread), resume_);                           \
    } while (0)

SEGMENT(rt_suspend)
{
    POLL(rt_suspend, 1);
    STEP(rt_suspend, 1, STEP_SUSPEND, vm.thread, 1, FALSE);
    if (EXPLORING && vm.leaving) FAILED("a thread waits while it holds interruptions back");
    SAVE_THREAD();
    vm.leaving = ON_THE_WAY;
    FRAME(0, rt_stay);
    ARGC(1);
    JUMP1(CODE_OF(a1), a1, vm.thread);
}

/* (%ready! thread) */
SEGMENT(rt_readyX)
{
    start_scheduler();
    if (push(&vm, a1)) wake_all();
    else wake_somebody();
    RETURN(VOID);
}

/* (%yield) */
SEGMENT(rt_yield)
{
    if (!queues) RETURN(VOID);
    POLL(rt_yield, 0);
    STEP(rt_yield, 0, STEP_SUSPEND, vm.thread, 1, FALSE);
    SAVE_THREAD();
    push(&vm, vm.thread);
    FORWARD(rt_schedule);
}

/* (%sleep-until thread nanoseconds): puts a suspended thread to sleep. */
SEGMENT(rt_sleep_until)
{
    STEP(rt_sleep_until, 2, STEP_SLEEP, a1, UNFIX(a2), FALSE);
    start_scheduler();
    pthread_mutex_lock(&idle_lock);
    add_sleeper(UNFIX(a2), a1);
    pthread_cond_signal(&work);                         /* somebody may have to wait for less long */
    pthread_mutex_unlock(&idle_lock);
    RETURN(VOID);
}

/* (%cancel-sleep thread): if it is still asleep, it will not wake up. Was it? */
SEGMENT(rt_cancel_sleep)
{
    STEP(rt_cancel_sleep, 1, STEP_CANCEL_SLEEP, a1, 0, FALSE);
    pthread_mutex_lock(&idle_lock);
    word i = THREAD_SLOT(a1);
    int asleep = IS_FIXNUM(i) && (size_t)UNFIX(i) < sleeper_count && sleepers[UNFIX(i)].thread == a1;
    if (asleep) remove_sleeper(UNFIX(i));
    pthread_mutex_unlock(&idle_lock);
    RETURN(BOOL(asleep));
}

/* (%core-count) */
SEGMENT(rt_core_count) { RETURN(FIX(cores())); }

#ifdef EXPLORE                                          /* for lib/explore.scm */

/* (%run-ready thread): a processor of its own for a thread that is ready; drops the stack. */
SEGMENT(rt_run_ready)
{
    sp = vm.high;
    vm.thread = FALSE, vm.leaving = 0;
    FORWARD(rt_run);
}

/* (%made-ready): one of the threads made ready since the last call, or #f. */
SEGMENT(rt_made_ready)
{
    word thread = take_overflow(&vm, 0);
    RETURN(thread ? thread : FALSE);
}

/* (%wake thread): if it is asleep, no longer. Was it? */
SEGMENT(rt_wake)
{
    word i = THREAD_SLOT(a1);
    int asleep = IS_FIXNUM(i) && (size_t)UNFIX(i) < sleeper_count && sleepers[UNFIX(i)].thread == a1;
    if (asleep) remove_sleeper(UNFIX(i));
    RETURN(asleep ? TRUE : FALSE);
}
CHECKED(rt_run_ready, 1)
CHECKED(rt_made_ready, 0)
CHECKED(rt_wake, 1)
#endif

CHECKED(rt_schedule, 0)
CHECKED(rt_suspend, 1)
CHECKED(rt_readyX, 1)
CHECKED(rt_yield, 0)
CHECKED(rt_sleep_until, 2)
CHECKED(rt_core_count, 0)
CHECKED(rt_cancel_sleep, 1)
CHECKED(rt_poke, 1)
