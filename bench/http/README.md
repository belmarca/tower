# A web server

`server.scm` is a web server in Tower: files from a directory, and a calculator. Here it is measured against gxhttpd, the server that
comes with Gerbil 0.19, and against small servers in Go (`net/http`) and Node (`node:http`). The choice of workloads follows Gerbil's
own benchmark of web servers (vyzo and contributors, GPL 3), which was read and not copied; all code here is ours.

```
bench/http/run.py --gerbil DIR                all of it, half an hour or more
bench/http/run.py --gerbil DIR --share .1     some minutes, for a first look: a pause of a collector can fill a whole measurement
bench/http/run.py --count --workers 1         system calls for each request, with strace
make check-http                               does the server work? Needs only Python
```

What is not installed is left out. `DIR` is a directory in which Gerbil 0.19 has been built with its library and tools. gxhttpd takes seconds to start, and starts 25 times or more: without it all is much faster. Nothing
is downloaded; everything runs on 127.0.0.1.

| file | |
|---|---|
| `sockets.scm` | TCP sockets for green threads, with time limits |
| `http.scm` | HTTP/1.1 and 1.0 for servers |
| `server.scm` | the program: files, calculator, log |
| `load.c` | the clients |
| `controls/` | the servers in Go and Node, and the calculator for gxhttpd |
| `canned.c` | always the same answer, in C: the least that a server must do |

## The work

| | request | answer |
|---|---|---|
| small, medium, large | `GET /small.txt` ... | a file of 1 KB, 64 KB, 1 MB |
| calc | `GET /calc/(72-9)*(8+13)+24*63` ... | `2835`: four expressions in turn |

Each of them with a new connection for each request, and with 32 connections that are kept. One worker is one processor for the
server; four are four processors, on cores of their own. The clients have the other half of the cores.

The servers do not all do the same:

| | Tower | gxhttpd | Go | Node |
|---|---|---|---|---|
| 4 workers | one process | 4 processes, `SO_REUSEPORT` | one process | 4 processes, `node:cluster` |
| a small file | opened and read each time | from its memory, up to 32 KB | opened and copied with `sendfile` | opened and read as a stream |
| a large file | `sendfile` above 16 KB | read and written in pieces | `sendfile` | read and written in pieces |
| conditional requests, ranges | the first | none | both | none |
| log, a line for each request | written 10 times a second | the same; compressed at 4 MB | 10 times a second | when the stream likes |
| time limits for slow clients | yes | yes | not set here | its defaults |

`stat` for each request tells gxhttpd whether the file has changed. So Tower does less than Go's `FileServer`: no ranges, no types guessed from the content, fewer headers looked at. gxhttpd is a server
for real use, with more to configure (handlers loaded at run time, servlets), and each request pays for some of it. Our
server is a benchmark that does its protocol properly. It is not a finished product.

## The measurement

- `load.c` keeps 32 connections busy, each waiting for its answer before it asks again. It compares every byte of every answer.
- In each of 5 rounds every system has its turn; the table has medians. Between two measurements we wait until the server is quiet:
  clients leave in the middle of an answer, and after the large files gxhttpd needs most of a second to clear up.
- `*` marks results where the clients were busy for more than 90% of the time, so that the server may be faster.
- CPU time is from `/proc`, all processes of a server together.
- gxhttpd runs as it is, and with heaps of at least 512 MB (`-:m512M`) and 256 MB (`-:m256M,l25`).

**The clock of this machine is slow, which puts Go and Node at a disadvantage.** The kernel uses the HPET here, as it does not trust the
processor's own counter. Reading the time is then a system call of 1.45 µs, instead of some 0.03 µs in the program itself. Go reads it
some 30 times for each request, Node 6 to 17 times, Tower once. For Go that is about 45 µs of each request. The tables do
not correct this. Expect Go and Node to be closer to us on a machine with a good clock.

## Results, provisional

**These numbers are disturbed**: the load average was 31 to 45 on 16 hardware threads, each measurement took only an eighth of a second, and
there were three rounds. They show an order, no more. Small and medium files are missing. To be replaced by a run of all of it on a quiet machine
(2026-12-27, Ryzen 7 PRO 6850U, gcc 16.2, Go 1.27.5, Node 24.22).

Requests/s:

| | Tower | gxhttpd | gxhttpd, 512 MB | gxhttpd, 256 MB, l25 | Go | Node |
|---|--:|--:|--:|--:|--:|--:|
| **1 worker**, new connections: large | 3048 | 304 | 360 | 408 | 1240 | 0 |
| calc | 12360 | 3136 | 4640 | 4296 | 4040 | 1032 |
| **1 worker**, kept connections: large | 2072 | 288 | 368 | 360 | 1440 | 0 |
| calc | 23368 | 8048 | 8408 | 7192 | 7552 | 2336 |
| **4 workers**, new connections: large | 3424 | 2240 | 1720 | 2016 | 3240 | 96 |
| calc | 17264 | 7720 | 12848 | 12280 | 6920 | 2528 |
| **4 workers**, kept connections: large | 1992 | 2104 | 1800 | 2216 | 3240 | 112 |
| calc | 30560 | 19888 | 28104 | 25280 | 15776 | 7784 |

A 0 means that no answer was complete within so short a time. Most memory, in MB, with 1 and 4 workers: Tower 14 and 30, Go 16 and 18, Node 102 and
468, gxhttpd 518 and 1572 (691 and 2375, 638 and 1955 with the larger heaps); for several processes, pages that they share count for each.

Where Tower lost here: large files with 4 workers and kept connections, to Go, and by a little to gxhttpd. Whether that is so on a quiet
machine, and why, is open.

## What it showed about Tower

Where time goes: the program itself needs some 12000 instructions for a small file and a new connection, 5 to 12 µs of
some 75. The rest is the kernel: accept, read, open, read the file, send, close.

Two causes were in the runtime. The changes help every program with sockets and threads.

- **Closing a file held the lock of the scheduler.** The kernel needs tens of microseconds to close a socket, as it sends a packet;
  meanwhile no processor could look for work or register a file to wait for. Now `poll_close` (`runtime/c/poll.c`) closes without the
  lock. The same server with the old and the new runtime, by turns, medians of 7 runs, load average 13 to 25 (disturbed, too, but both in the same way):

  | 4 workers | before | after |
  |---|--:|--:|
  | small, a connection for each request | 11630/s | 18888/s |
  | calc, a connection for each request | 14110/s | 25506/s |
  | context switches for a request (calc) | 0.37 | 0.13 |

  With one worker, or connections that are kept, the difference is smaller than the noise. So is it in `bench/threads.scm`.
- **A wait with a time limit gave up although the input was there**, if all processors had been busy until the time was over. Under load a
  server dropped clients that had done nothing wrong. This is about being right, not fast. `tests/host/threads.scm` shows it.

Tried and left out: to skip the `poll()` before a thread waits brought nothing that could be measured.

## Open

- With 4 workers and as few as 4 connections, the server does no more than with one (11180/s against 9912/s) and uses twice the
  CPU time: processors fall asleep and are woken for each request.
- No ranges, no bodies of requests, no TLS.
- `sockets.scm` and `http.scm` know nothing of this benchmark and could become a library, `(tower net)` and `(tower http)`. Missing for that:
  bodies of requests, chunked answers, addresses other than 127.0.0.1, IPv6, outgoing connections, a server that can be stopped.
