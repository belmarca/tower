# What threads cost, and whom they serve

    python3 bench/threads/run.py                    # all, under a minute for each system
    python3 bench/threads/run.py -s tower,gambit -m wake,equal -n 5

The same programs for Tower, Gambit and Go. `body.scm` is for both Schemes, which differ only in the names in `tower.scm` and
`gambit.scm`; `go.go` does the same in Go's terms. A system that is not installed is left out. For costs the least of several runs counts, for the
others the median.

| | what is measured |
|---|---|
| create | start a thread and wait for its end |
| yield | give way to another thread that does the same |
| mutex, contended, hand-over | lock and unlock: alone; with others; the owner yields while others wait |
| ping-pong | two threads answer each other: by a condition variable, by messages |
| consumers | several producers and consumers of one channel |
| sleepers | 100000 threads that sleep, all for another time: how late, and what it costs |
| memory | bytes for each thread that waits |
| speed, fork | the same work on more cores: large pieces; a thread for each call |
| wake | **latency**: a thread sleeps for 1 ms, again and again, while two threads for each core compute: how late is it? |
| answer | the same for a thread that answers questions |
| equal | **fairness**: threads that compute, more than cores: the least and the most that one of them gets, in percent of the mean |
| mixed | the share of threads that compute, beside others that only yield |
| crowd | 3000 threads that yield: the least and the most turns, in percent of the mean |

Latency, fairness and speed-up mean something only on a machine that has nothing else to do: `run.py` prints the load before and after.
