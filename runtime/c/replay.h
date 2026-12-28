/*
** replay.h - what the rest of the runtime tells replay.c, and asks from it
** ========================================================================
**
** See replay.c. Without -DREPLAY, all of this is nothing.
*/
#ifndef REPLAY_H
#define REPLAY_H

#ifdef REPLAY

/*
** Everything that is not determined by the program comes from the system, through
** calls at places that are. REPLAYED(kind, e) stands for such a call: when recording,
** the value of e goes to the log; when replaying, e is not evaluated, and the value
** comes from there. The kinds are letters, which only serve to notice that a run is
** not the same.
*/
# define REPLAYED(kind, e)  (replay_playing() ? replay_get(kind) : replay_put(kind, (e)))

int   replay_playing(void);
sword replay_get(int kind);                             /* the value of this event in the log */
sword replay_put(int kind, sword value);                /* returns value */

/* The same for a call that puts e bytes at `buffer`, if e > 0. */
# define REPLAYED_BYTES(kind, buffer, e)  replay_bytes(kind, buffer, replay_playing() ? 0 : (e))
sword replay_bytes(int kind, char *buffer, sword n);    /* returns n */

# define REPLAYED_CHANCE(kind, happens)  replay_optional(kind, happens)
# define REPLAYED_DETAIL(value)          (replay_more(value), replay_end())

/* Something that may happen at this place, or not. When recording: `happens` says so.
** If the result is true, the details follow, with replay_more. */
int   replay_optional(int kind, int happens);
sword replay_more(sword value);                         /* recorded; or if we replay, what was */

void  replay_end(void);                                 /* that was all about this event */

sword replay_transfer(int writing, int fd, char *buffer, size_t count);
_Noreturn void replay_exit(int status);                 /* unless debugging, when it is... */
int   replay_exit_stops(int status);                    /* ... a reason to stop: jump to replay_handler() */

/* A test for space has failed, for lack of fuel. What shall the segment do? */
enum { REPLAY_GO_ON = 0, REPLAY_SERVE = 1, REPLAY_YIELD = 2, REPLAY_STOP = 4 };
int   replay_event(int returning);
void  replay_observe(int returning);                    /* before a collection, a chance to look */
word  replay_handler(void);

/* The program itself wants an event: at its next test, not when a test for space happens to fail. */
void  replay_soon(void);
# define INTERRUPT(P)  replay_soon()

/* A collection finds that the program needs too much memory. A replay may collect at other
** places, so the log says when the program gets to know. */
void  replay_exhausted(void);

/* The same for the end, if that did not help. A replay goes on until then with up to twice the memory. */
int   replay_no_memory(int too_much);
# define MAY_END(too_much)  replay_no_memory(too_much)

void  replay_signal(void);                              /* called by the signal handler */
int   replay_wait(word until);                          /* all threads wait. False: a signal came */

/* Collector: it copied a small object; and it has finished. */
extern word replay_header;                              /* of the objects we want to know about, or 0 */
void  replay_copied(word *to, word *from);
void  replay_collected(word (*survivor)(word));

/* In scheduler.c, poll.c, heap.c, control.c, inspect.c */
int   others_ready(void);
void stop_others(void);
int   ask_files(int wait, word until);                 /* until: a time, or 0. -1: a signal came */
int   object_exists(word *p);
size_t heap_bytes(void);
void  keep_objects_in_place(void);
void  interrupt_later(int n);
int   interrupt_handled(void);
const struct code_info *find_code(word code);

#else

# define INTERRUPT(P)         interrupt(P)
# define MAY_END(too_much)    1
# define REPLAYED(kind, e)    (e)
# define REPLAYED_BYTES(kind, buffer, e)  (e)
# define REPLAYED_CHANCE(kind, happens)  (happens)
# define REPLAYED_DETAIL(value)  ((void)0)

#endif
#endif
