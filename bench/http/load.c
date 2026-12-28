/*
** load.c - a load generator for HTTP servers on this machine
** ==========================================================
**
**     gcc -O2 -pthread load.c -o load
**     ./load -p 8080 -c 32 -t 4 -s 2 '/small.txt=@www/small.txt' '/calc/1+2=3'
**
**     -p port   -c connections, for all threads together   -t threads   -s seconds   -w seconds before that, not counted
**     -k        keep the connections; otherwise each request has one of its own
**     -a 0,2,4  the processors of the threads, one each
**
** Each argument is a path and what the answer must be: a text, or @ and a file. Each connection asks for all of them in
** turn, always waiting for the answer before the next request (a closed loop, as ab and wrk have). Of every answer we
** check the status, the length and all bytes of the body, plain or in chunks; and that the connection is closed or kept,
** as we have asked for.
**
** It prints one line of JSON; `all` counts the requests of the warm-up, too. Latency is the time from the start of the request (of connect(), if the connection is
** new) to the last byte of the body, in microseconds. `busy` is the part of the time that our threads were on a
** processor: if it is close to 1, we are what limits the result, and not the server.
**
** The server closes first. We answer that with a reset, not with the usual end: after some 10^5 connections, the ordinary one would leave
** so many in TIME_WAIT that the tables of the system are full (that of its firewall, too, which then refuses connections of all other programs).
*/
#define _GNU_SOURCE
#include <arpa/inet.h>
#include <errno.h>
#include <fcntl.h>
#include <netinet/in.h>
#include <netinet/tcp.h>
#include <pthread.h>
#include <sched.h>
#include <stdarg.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <strings.h>
#include <sys/epoll.h>
#include <sys/resource.h>
#include <sys/socket.h>
#include <time.h>
#include <unistd.h>

#define HEAD_LIMIT  8192
#define BUFFER      (256 * 1024)
#define MAX_THREADS 64

struct target { char *request; size_t request_length; char *body; size_t length; const char *path; };

enum state { HEAD, BODY, CHUNK_SIZE, CHUNK, CHUNK_END, CLOSING };

struct connection {
    int fd, target;
    enum state state;
    int writing;                    /* are we waiting for room to write? */
    size_t sent;                    /* of the request */
    size_t in_head;                 /* bytes in head */
    size_t got, left;               /* of the body; left: of this chunk, if there are some */
    int last;                       /* chunk? */
    int64_t start;
    char head[HEAD_LIMIT + 1];      /* the head, or the line with the size of a chunk */
};

/* Latencies, in groups of 64 for each power of two: exact to 1.6%. */
#define BUCKETS (64 * 58)
struct worker {
    pthread_t thread;
    int id, cpu, connections, epoll;
    struct connection *c;
    char *buffer;
    int64_t count, all, errors, bytes, max;      /* all: with those of the warm-up */
    int64_t bucket[BUCKETS];
    double busy;
};

static struct target *targets;
static int target_count, port, keep_alive;
static int64_t counting_from, counting_to;

static int64_t now(void)
{
    struct timespec t;
    clock_gettime(CLOCK_MONOTONIC, &t);
    return t.tv_sec * 1000000000LL + t.tv_nsec;
}

[[noreturn]] static void die(const char *format, ...)
{
    va_list l;
    va_start(l, format);
    fputs("load: ", stderr);
    vfprintf(stderr, format, l);
    fputc('\n', stderr);
    exit(1);
}

static int bucket_of(int64_t ns)
{
    if (ns < 64) return (int)ns;
    int shift = 63 - __builtin_clzll(ns) - 6;
    return 64 * (shift + 1) + (int)((ns >> shift) - 64);
}

static double microseconds_of(int bucket)
{
    if (bucket < 64) return bucket / 1000.;
    int shift = bucket / 64 - 1;
    return (double)((int64_t)(bucket % 64 + 64) << shift) / 1000.;
}

static void failed(struct worker *w, struct connection *c, const char *what)
{
    static int said;
    w->errors++;
    if (__atomic_fetch_add(&said, 1, __ATOMIC_RELAXED) < 5)
        fprintf(stderr, "load: %s: %s (%s)\n", targets[c->target].path, what, strerror(errno));
}

static void start_request(struct worker *w, struct connection *c);

static void drop(struct worker *w, struct connection *c)
{
    static const struct linger reset = { .l_onoff = 1 };
    if (c->fd >= 0) setsockopt(c->fd, SOL_SOCKET, SO_LINGER, &reset, sizeof reset), close(c->fd);
    c->fd = -1;
}

static void retry(struct worker *w, struct connection *c, const char *what)
{
    failed(w, c, what);
    drop(w, c);
    if (w->errors > 1000) die("too many errors");
    start_request(w, c);
}

static void send_request(struct worker *w, struct connection *c)
{
    struct target *t = &targets[c->target];
    while (c->sent < t->request_length) {
        ssize_t n = send(c->fd, t->request + c->sent, t->request_length - c->sent, MSG_NOSIGNAL);
        if (n < 0 && errno != EAGAIN && errno != ENOTCONN) return retry(w, c, "sending");
        if (n < 0) break;
        c->sent += n;
    }
    int writing = c->sent < t->request_length;
    if (writing != c->writing) {
        struct epoll_event e = { .events = writing ? EPOLLOUT : EPOLLIN, .data.ptr = c };
        epoll_ctl(w->epoll, EPOLL_CTL_MOD, c->fd, &e);
        c->writing = writing;
    }
}

static void start_request(struct worker *w, struct connection *c)
{
    static const int yes = 1;
    c->state = HEAD;
    c->sent = c->got = c->left = c->in_head = 0;
    c->start = now();
    if (c->start >= counting_to) return drop(w, c);
    if (c->fd < 0) {
        c->fd = socket(AF_INET, SOCK_STREAM | SOCK_NONBLOCK | SOCK_CLOEXEC, 0);
        if (c->fd < 0) die("socket: %s", strerror(errno));
        setsockopt(c->fd, IPPROTO_TCP, TCP_NODELAY, &yes, sizeof yes);
        struct sockaddr_in server = { .sin_family = AF_INET, .sin_port = htons(port), .sin_addr = { htonl(INADDR_LOOPBACK) } };
        if (connect(c->fd, (struct sockaddr *)&server, sizeof server) && errno != EINPROGRESS) die("connect: %s", strerror(errno));
        struct epoll_event e = { .events = EPOLLIN, .data.ptr = c };
        epoll_ctl(w->epoll, EPOLL_CTL_ADD, c->fd, &e);
        c->writing = 0;
    }
    send_request(w, c);
}

/* The whole answer is there. */
static void done(struct worker *w, struct connection *c)
{
    int64_t t = now(), took = t - c->start;
    w->all++;
    if (c->start >= counting_from && t < counting_to) {
        w->count++;
        w->bytes += targets[c->target].length;
        w->bucket[bucket_of(took)]++;
        if (took > w->max) w->max = took;
    }
    c->target = (c->target + 1) % target_count;
    if (keep_alive) start_request(w, c);
    else c->state = CLOSING;
}

static char *header(char *head, const char *name)
{
    size_t n = strlen(name);
    for (char *l = strstr(head, "\r\n"); l; l = strstr(l + 2, "\r\n"))
        if (!strncasecmp(l + 2, name, n) && l[2 + n] == ':') return l + 3 + n + strspn(l + 3 + n, " \t");
    return NULL;
}

/* What the head says; NULL, or what is wrong with it. */
static const char *read_head(struct connection *c)
{
    struct target *t = &targets[c->target];
    int status = 0;
    if (sscanf(c->head, "HTTP/1.%*d %d", &status) != 1 || status != 200) return "status is not 200";
    char *length = header(c->head, "Content-Length"), *chunked = header(c->head, "Transfer-Encoding");
    char *connection = header(c->head, "Connection");
    if (keep_alive && connection && !strncasecmp(connection, "close", 5)) return "the server wants to close the connection";
    if (chunked && !strncasecmp(chunked, "chunked", 7)) return c->state = CHUNK_SIZE, NULL;
    if (!length) return "neither Content-Length nor chunks";
    if (strtoull(length, NULL, 10) != t->length) return "wrong Content-Length";
    c->left = t->length;
    c->state = BODY;
    return NULL;
}

/* n more bytes have arrived. Returns what is wrong, or NULL. */
static const char *receive(struct worker *w, struct connection *c, const char *p, size_t n)
{
    struct target *t = &targets[c->target];
    for (;;) {
        if (c->state == HEAD || c->state == CHUNK_SIZE || c->state == CHUNK_END) {
            /* Collect it in c->head until it is whole: the head, or a line. */
            size_t have = c->in_head;
            const char *end = c->state == HEAD ? "\r\n\r\n" : "\r\n";
            if (!n) return NULL;
            size_t take = n < HEAD_LIMIT - have ? n : HEAD_LIMIT - have;
            memcpy(c->head + have, p, take);
            c->head[have + take] = 0;
            size_t from = have > 3 ? have - 3 : 0;
            char *stop = memmem(c->head + from, have + take - from, end, strlen(end));
            if (!stop) {
                if (have + take == HEAD_LIMIT) return "head too long";
                c->in_head += take;
                return NULL;
            }
            size_t used = stop + strlen(end) - c->head - have;
            p += used, n -= used;
            stop[2] = 0;
            c->in_head = 0;
            if (c->state == HEAD) {
                const char *wrong = read_head(c);
                if (wrong) return wrong;
                if (c->state == BODY && c->left == 0) goto complete;
            } else if (c->state == CHUNK_SIZE) {
                c->left = strtoull(c->head, NULL, 16);
                c->state = c->left ? CHUNK : CHUNK_END;
                c->last = c->left == 0;
                if (c->last && c->got != t->length) return "wrong length of all chunks";
            } else if (c->last) goto complete;
            else c->state = CHUNK_SIZE;
        } else if (c->state == BODY || c->state == CHUNK) {
            if (!n) return NULL;
            size_t take = n < c->left ? n : c->left;
            if (c->got + take > t->length || memcmp(p, t->body + c->got, take)) return "wrong body";
            c->got += take, c->left -= take, p += take, n -= take;
            if (c->left) return NULL;
            if (c->state == BODY) goto complete;
            c->state = CHUNK_END;
        } else return n ? "more than the answer" : NULL;
    }
complete:
    if (n) return "more than the answer";
    done(w, c);
    return NULL;
}

static void readable(struct worker *w, struct connection *c)
{
    for (;;) {
        ssize_t n = recv(c->fd, w->buffer, BUFFER, 0);
        if (n < 0 && errno == EAGAIN) return;
        if (n <= 0 && c->state == CLOSING) return drop(w, c), start_request(w, c);
        if (n <= 0) return errno = n ? errno : 0, retry(w, c, "the connection has ended too soon");
        const char *wrong = receive(w, c, w->buffer, n);
        if (wrong) return errno = 0, retry(w, c, wrong);
        if (c->fd < 0 || c->state == HEAD || (n < BUFFER && c->state != CLOSING)) return;
    }
}

static void *work(void *argument)
{
    struct worker *w = argument;
    if (w->cpu >= 0) {
        cpu_set_t set;
        CPU_ZERO(&set);
        CPU_SET(w->cpu, &set);
        if (pthread_setaffinity_np(pthread_self(), sizeof set, &set)) die("no processor %d", w->cpu);
    }
    w->epoll = epoll_create1(0);
    w->buffer = malloc(BUFFER);
    w->c = calloc(w->connections, sizeof *w->c);
    for (int i = 0; i < w->connections; i++) {
        w->c[i].fd = -1;
        w->c[i].target = (w->id + i) % target_count;
        start_request(w, &w->c[i]);
    }
    struct epoll_event e[64];
    struct rusage before, after;
    int64_t t, from = 0;
    while ((t = now()) < counting_to) {
        if (!from && t >= counting_from) from = t, getrusage(RUSAGE_THREAD, &before);
        int n = epoll_wait(w->epoll, e, 64, 10);
        for (int i = 0; i < n; i++) {
            struct connection *c = e[i].data.ptr;
            if (c->fd < 0) continue;
            if (c->writing) send_request(w, c); else readable(w, c);
        }
    }
    getrusage(RUSAGE_THREAD, &after);
#define SECONDS(r)  (r.ru_utime.tv_sec + r.ru_stime.tv_sec + (r.ru_utime.tv_usec + r.ru_stime.tv_usec) / 1e6)
    w->busy = from ? (SECONDS(after) - SECONDS(before)) / ((t - from) / 1e9) : 0;
    /* An answer that does not come has no latency, but it must not be overlooked. */
    for (int i = 0; i < w->connections; i++)
        if (w->c[i].fd >= 0 && w->c[i].state != CLOSING && t - w->c[i].start > 1000000000) failed(w, &w->c[i], "no answer within a second");
    return NULL;
}

static void add_target(char *text)
{
    char *is = strchr(text, '=');
    if (text[0] != '/' || !is) die("not /path=answer: %s", text);
    *is = 0;
    struct target *t = &targets[target_count++];
    t->path = text;
    t->body = is + 1, t->length = strlen(is + 1);
    if (is[1] == '@') {
        FILE *f = fopen(is + 2, "rb");
        if (!f) die("%s: %s", is + 2, strerror(errno));
        fseek(f, 0, SEEK_END);
        t->length = ftell(f);
        rewind(f);
        t->body = malloc(t->length + 1);
        if (fread(t->body, 1, t->length, f) != t->length) die("%s: cannot read it", is + 2);
        fclose(f);
    }
    int n = asprintf(&t->request, "GET %s HTTP/1.1\r\nHost: 127.0.0.1:%d\r\nUser-Agent: load\r\nAccept: */*\r\n%s\r\n",
                     text, port, keep_alive ? "" : "Connection: close\r\n");
    t->request_length = n;
}

static double percentile(const int64_t *bucket, int64_t count, double part)
{
    int64_t seen = 0;
    for (int i = 0; i < BUCKETS; i++) if ((seen += bucket[i]) >= count * part && seen) return microseconds_of(i);
    return 0;
}

int main(int argc, char **argv)
{
    int option, connections = 32, threads = 4, cpus[MAX_THREADS];
    double seconds = 1, warm_up = .2;
    for (int i = 0; i < MAX_THREADS; i++) cpus[i] = -1;
    while ((option = getopt(argc, argv, "p:c:t:s:w:ka:")) != -1)
        switch (option) {
        case 'p': port = atoi(optarg); break;
        case 'c': connections = atoi(optarg); break;
        case 't': threads = atoi(optarg); break;
        case 's': seconds = atof(optarg); break;
        case 'w': warm_up = atof(optarg); break;
        case 'k': keep_alive = 1; break;
        case 'a': {
            int i = 0;
            for (char *s = strtok(optarg, ","); s && i < MAX_THREADS; s = strtok(NULL, ",")) cpus[i++] = atoi(s);
            break;
        }
        default: return 2;
        }
    if (!port || optind == argc || threads < 1 || threads > MAX_THREADS || connections < threads) die("see load.c for the arguments");
    targets = calloc(argc, sizeof *targets);
    while (optind < argc) add_target(argv[optind++]);

    struct worker *w = calloc(threads, sizeof *w);
    counting_from = now() + (int64_t)(warm_up * 1e9);
    counting_to = counting_from + (int64_t)(seconds * 1e9);
    for (int i = 0; i < threads; i++) {
        w[i].id = i, w[i].cpu = cpus[i];
        w[i].connections = connections / threads + (i < connections % threads);
        if (pthread_create(&w[i].thread, NULL, work, &w[i])) die("cannot start a thread");
    }
    int64_t bucket[BUCKETS] = { 0 }, count = 0, all = 0, errors = 0, bytes = 0, max = 0;
    double busy = 0;
    for (int i = 0; i < threads; i++) {
        pthread_join(w[i].thread, NULL);
        for (int b = 0; b < BUCKETS; b++) bucket[b] += w[i].bucket[b];
        count += w[i].count, all += w[i].all, errors += w[i].errors, bytes += w[i].bytes, busy += w[i].busy / threads;
        if (w[i].max > max) max = w[i].max;
    }
    printf("{\"requests\": %ld, \"all\": %ld, \"seconds\": %g, \"rate\": %.0f, \"mb\": %.0f, \"p50\": %.1f, \"p99\": %.1f, \"max\": %.1f, "
           "\"busy\": %.2f, \"errors\": %ld}\n", (long)count, (long)all, seconds, count / seconds, bytes / seconds / 1e6,
           percentile(bucket, count, .5), percentile(bucket, count, .99), max / 1000., busy, (long)errors);
    return errors != 0;
}
