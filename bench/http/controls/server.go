// The control in Go: files with net/http's FileServer, the same calculator, and a log that is written ten times a second.
//
//	go build -o server-go server.go && GOMAXPROCS=4 ./server-go directory port log
package main

import (
	"bufio"
	"errors"
	"fmt"
	"log"
	"net/http"
	"os"
	"strconv"
	"sync"
	"time"
)

// A writer for the log that does not make one system call for each line.
type buffered struct {
	mu sync.Mutex
	w  *bufio.Writer
}

func (b *buffered) Write(p []byte) (int, error) {
	b.mu.Lock()
	defer b.mu.Unlock()
	return b.w.Write(p)
}

func (b *buffered) flush() {
	for range time.Tick(100 * time.Millisecond) {
		b.mu.Lock()
		b.w.Flush()
		b.mu.Unlock()
	}
}

var errExpression = errors.New("not an expression")

type parser struct {
	s string
	i int
}

func (p *parser) next(c byte) bool {
	if p.i < len(p.s) && p.s[p.i] == c {
		p.i++
		return true
	}
	return false
}

func small(n int64) (int64, error) {
	if n != int64(int32(n)) {
		return 0, errExpression
	}
	return n, nil
}

func (p *parser) sum() (int64, error) {
	left, err := p.product()
	for err == nil {
		var right int64
		if p.next('+') {
			if right, err = p.product(); err == nil {
				left, err = small(left + right)
			}
		} else if p.next('-') {
			if right, err = p.product(); err == nil {
				left, err = small(left - right)
			}
		} else {
			break
		}
	}
	return left, err
}

func (p *parser) product() (int64, error) {
	left, err := p.factor()
	for err == nil && p.next('*') {
		var right int64
		if right, err = p.factor(); err == nil {
			left, err = small(left * right)
		}
	}
	return left, err
}

func (p *parser) factor() (int64, error) {
	if p.next('(') {
		n, err := p.sum()
		if err == nil && !p.next(')') {
			err = errExpression
		}
		return n, err
	}
	start := p.i
	for p.i < len(p.s) && '0' <= p.s[p.i] && p.s[p.i] <= '9' {
		p.i++
	}
	n, err := strconv.ParseInt(p.s[start:p.i], 10, 32)
	return n, err
}

func calculate(s string) (int64, error) {
	if len(s) > 64 {
		return 0, errExpression
	}
	p := parser{s: s}
	n, err := p.sum()
	if err == nil && p.i != len(s) {
		err = errExpression
	}
	return n, err
}

func main() {
	file, err := os.Create(os.Args[3])
	if err != nil {
		log.Fatal(err)
	}
	lines := &buffered{w: bufio.NewWriterSize(file, 65536)}
	go lines.flush()
	requests := log.New(lines, "", log.LstdFlags)

	mux := http.NewServeMux()
	mux.Handle("/", http.FileServer(http.Dir(os.Args[1])))
	mux.HandleFunc("GET /calc/{expression}", func(w http.ResponseWriter, r *http.Request) {
		n, err := calculate(r.PathValue("expression"))
		if err != nil {
			http.Error(w, "400 Bad Request", http.StatusBadRequest)
			return
		}
		w.Header().Set("Content-Type", "text/plain; charset=utf-8")
		fmt.Fprint(w, n)
	})
	server := http.Server{
		Addr:              "127.0.0.1:" + os.Args[2],
		ReadHeaderTimeout: 10 * time.Second,
		IdleTimeout:       60 * time.Second,
		Handler: http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			requests.Printf("%s %s", r.Method, r.URL.Path)
			mux.ServeHTTP(w, r)
		}),
	}
	log.Fatal(server.ListenAndServe())
}
