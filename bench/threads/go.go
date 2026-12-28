// go.go - body.scm for Go
package main

import (
	"fmt"
	"os"
	"runtime"
	"runtime/debug"
	"sort"
	"strconv"
	"strings"
	"sync"
	"sync/atomic"
	"time"
)

func say(what string, x float64, unit string) { fmt.Printf("%s|%.3f|%s\n", what, x, unit) }
func cost(what string, n int, f func()) {
	start := time.Now()
	f()
	say(what, float64(time.Since(start).Nanoseconds())/float64(n), "ns")
}
func fib(n int) int {
	if n < 2 {
		return n
	}
	return fib(n-1) + fib(n-2)
}
func memory() int {
	b, _ := os.ReadFile("/proc/self/statm")
	n, _ := strconv.Atoi(strings.Fields(string(b))[1])
	return 4 * n
}
func delays(what string, l []float64) {
	sort.Float64s(l)
	at := func(q float64) float64 { return 1e6 * l[min(len(l)-1, int(q*float64(len(l))))] }
	say(what+", median", at(.5), "us")
	say(what+", 99%", at(.99), "us")
	say(what+", worst", at(1), "us")
}

var stop atomic.Bool

func compute() float64 {
	n := 0
	for ; !stop.Load(); n++ {
		sink.Store(int64(fib(12)))
	}
	return float64(n)
}

var sink atomic.Int64

func shares(what string, l []float64) {
	sort.Float64s(l)
	sum := 0.
	for _, x := range l {
		sum += x
	}
	mean := sum / float64(len(l))
	say(what+", least", 100*l[0]/mean, "%")
	say(what+", most", 100*l[len(l)-1]/mean, "%")
}

// n goroutines; their values
func all(n int, f func(i int) float64) func() []float64 {
	l := make([]float64, n)
	var w sync.WaitGroup
	w.Add(n)
	for i := 0; i < n; i++ {
		go func() { l[i] = f(i); w.Done() }()
	}
	return func() []float64 { w.Wait(); return l }
}
func times(n int, f func()) func(int) float64 {
	return func(int) float64 {
		for i := 0; i < n; i++ {
			f()
		}
		return 0
	}
}
func grow(d int) {
	fib(12)
	if d > 0 {
		done := make(chan bool)
		go func() { grow(d - 1); done <- true }()
		grow(d - 1)
		<-done
	}
}

func main() {
	cores, _ := strconv.Atoi(os.Args[2])
	runtime.GOMAXPROCS(cores)
	var m sync.Mutex
	switch os.Args[1] {
	case "create":
		cost("create and join", 200000, func() {
			for i := 0; i < 200000; i++ {
				c := make(chan int)
				go func() { c <- i }()
				<-c
			}
		})
	case "yield":
		cost("yield, two threads", 1000000, func() { all(2, times(500000, runtime.Gosched))() })
	case "mutex":
		cost("mutex, lock and unlock", 5000000, func() { times(5000000, func() { m.Lock(); m.Unlock() })(0) })
	case "contended":
		count := 0
		cost("mutex, 4 threads want it", 400000, func() {
			all(4, times(100000, func() { m.Lock(); count++; m.Unlock(); sink.Store(int64(fib(5))) }))()
		})
	case "hand-over":
		room, turn := sync.NewCond(&m), 0
		cost("condition variable, there and back", 200000, func() {
			all(2, func(me int) float64 {
				return times(200000, func() {
					m.Lock()
					for turn != me {
						room.Wait()
					}
					turn = 1 - turn
					room.Signal()
					m.Unlock()
				})(0)
			})()
		})
	case "ping-pong":
		there, back := make(chan int), make(chan int)
		cost("message, there and back", 200000, func() {
			go times(200000, func() { back <- <-there })(0)
			times(200000, func() { there <- 1; <-back })(0)
		})
	case "consumers":
		p := make(chan int, 100)
		cost("one producer, 4 consumers, room for 100", 400000, func() {
			w := all(4, times(100000, func() { <-p }))
			times(400000, func() { p <- 1 })(0)
			w()
		})
	case "sleepers":
		n, begin := 100000, time.Now().Add(1500*time.Millisecond)
		delays("100000 sleepers, too late", all(n, func(i int) float64 {
			until := begin.Add(time.Duration(float64(i*7919%n) / float64(n) * 1e9))
			time.Sleep(time.Until(until))
			return time.Since(until).Seconds()
		})())
	case "memory":
		n, before, waiting, room := 100000, memory(), 0, sync.NewCond(&m)
		all(n, func(int) float64 { m.Lock(); waiting++; room.Wait(); return 0 })
		for done := false; !done; {
			time.Sleep(10 * time.Millisecond)
			m.Lock()
			done = waiting == n
			m.Unlock()
		}
		debug.FreeOSMemory()
		say("memory of a waiting thread", float64(1024*(memory()-before)/n), "bytes")
	case "speed":
		start := time.Now()
		all(256, func(int) float64 { sink.Store(int64(fib(27))); return 0 })()
		say("256 times fib 27", 1000*time.Since(start).Seconds(), "ms")
	case "fork":
		cost("tree of 2^17 threads, each some 5 us", 131071, func() { grow(16) })
	case "wake":
		w, late := all(2*cores, func(int) float64 { return compute() }), []float64{}
		time.Sleep(100 * time.Millisecond)
		for i := 0; i < 500; i++ {
			until := time.Now().Add(time.Millisecond)
			time.Sleep(time.Millisecond)
			late = append(late, time.Since(until).Seconds())
		}
		delays("wake every ms, others compute", late)
		stop.Store(true)
		w()
	case "answer":
		w, late, ask, answer := all(2*cores, func(int) float64 { return compute() }), []float64{}, make(chan int), make(chan int)
		go times(500, func() { answer <- <-ask })(0)
		time.Sleep(100 * time.Millisecond)
		for i := 0; i < 500; i++ {
			time.Sleep(time.Millisecond)
			start := time.Now()
			ask <- i
			<-answer
			late = append(late, time.Since(start).Seconds())
		}
		delays("answer, others compute", late)
		stop.Store(true)
		w()
	case "equal":
		w := all(cores+1+cores/3, func(int) float64 { return compute() })
		time.Sleep(2 * time.Second)
		stop.Store(true)
		shares("equal threads that compute", w())
	case "mixed":
		w := all(cores, func(int) float64 { return compute() })
		time.Sleep(500 * time.Millisecond)
		stop.Store(true)
		alone := 0.
		for _, x := range w() {
			alone += x
		}
		stop.Store(false)
		w = all(cores, func(int) float64 { return compute() })
		w2 := all(cores, func(int) float64 {
			n := 0.
			for ; !stop.Load(); n++ {
				runtime.Gosched()
			}
			return n
		})
		time.Sleep(1500 * time.Millisecond)
		stop.Store(true)
		a, b := 0., 0.
		for _, x := range w() {
			a += x
		}
		for _, x := range w2() {
			b += x
		}
		say("computing beside as many that yield, share", 100*a/(3*alone), "%")
		say("yields beside as many that compute", b/1.5/float64(cores), "per second")
	case "crowd":
		w := all(3000, func(int) float64 {
			n := 0.
			for ; !stop.Load(); n++ {
				runtime.Gosched()
			}
			return n
		})
		time.Sleep(2 * time.Second)
		stop.Store(true)
		shares("3000 threads that yield", w())
	}
}
