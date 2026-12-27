/*
** canned.c - always the same answer: how fast could any server be?
** ================================================================
**
**     gcc -O2 -pthread canned.c -o canned;  ./canned port workers file
**
** Not a server, but the least that one can do with the usual system calls: accept, read, write, close, and epoll. It does
** not look at the request, and has the file in memory. What it reaches is a limit set by the system and by load.c, not
** by the language of a server. Each worker is a thread with a socket of its own for the port (SO_REUSEPORT).
*/
#define _GNU_SOURCE
#include <arpa/inet.h>
#include <pthread.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/epoll.h>
#include <sys/socket.h>
#include <unistd.h>

static int port;
static char *answer;
static size_t size;

static void *work(void *unused)
{
    int one = 1, server = socket(AF_INET, SOCK_STREAM | SOCK_NONBLOCK, 0), epoll = epoll_create1(0);
    struct sockaddr_in a = { .sin_family = AF_INET, .sin_port = htons(port), .sin_addr = { htonl(INADDR_LOOPBACK) } };
    setsockopt(server, SOL_SOCKET, SO_REUSEADDR, &one, sizeof one);
    setsockopt(server, SOL_SOCKET, SO_REUSEPORT, &one, sizeof one);
    if (bind(server, (struct sockaddr *)&a, sizeof a) || listen(server, 1024)) perror("canned"), exit(1);
    struct epoll_event e = { .events = EPOLLIN, .data.fd = server }, ready[64];
    epoll_ctl(epoll, EPOLL_CTL_ADD, server, &e);
    char request[4096];
    for (;;) {
        int n = epoll_wait(epoll, ready, 64, -1);
        for (int i = 0; i < n; i++) {
            int fd = ready[i].data.fd;
            if (fd == server) {
                while ((fd = accept4(server, NULL, NULL, 0)) >= 0) {
                    e = (struct epoll_event){ .events = EPOLLIN, .data.fd = fd };
                    epoll_ctl(epoll, EPOLL_CTL_ADD, fd, &e);
                }
                continue;
            }
            ssize_t r = read(fd, request, sizeof request - 1);
            if (r > 0) {
                request[r] = 0;
                if (write(fd, answer, size) == (ssize_t)size && !strstr(request, "Connection: close")) continue;
            }
            close(fd);
        }
    }
    return unused;
}

int main(int argc, char **argv)
{
    if (argc != 4) return 2;
    port = atoi(argv[1]);
    int workers = atoi(argv[2]);
    FILE *f = fopen(argv[3], "rb");
    if (!f) return perror(argv[3]), 1;
    fseek(f, 0, SEEK_END);
    size_t length = ftell(f);
    rewind(f);
    answer = malloc(length + 100);
    size = sprintf(answer, "HTTP/1.1 200 OK\r\nContent-Length: %zu\r\n\r\n", length);
    if (fread(answer + size, 1, length, f) != length) return 1;
    size += length;
    signal(SIGPIPE, SIG_IGN);
    pthread_t t;
    for (int i = 1; i < workers; i++) pthread_create(&t, NULL, work, NULL);
    work(NULL);
}
