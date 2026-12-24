;;; callbacks.scm -- C calls us back: values, collections, escapes, errors, waiting.

(include "../lib/check.scm")

(host-declare (c "#include <stdio.h>" "#include <string.h>" "#include <unistd.h>"))

(define (churn) (length (map (lambda (i) (make-string 100 i)) (iota 200))))

;;; ---------------------------------------------------------------- Sorting with qsort

(define-host (qsort! (v buffer) (count size) (compare (function ((ref double) (ref double)) int))) void
  (c "qsort(v, count, 8, (int (*)(const void *, const void *))compare);"))
(define-host (put! (v buffer) (i size) (x double)) void (c "((double *)v)[i] = x;"))
(define-host (get (v bytes) (i size)) double (c "((const double *)v)[i]"))

(define (doubles l)
  (let ((v (make-string (* 8 (length l)) 0)))
    (for-each (lambda (x i) (put! v i x)) l (iota (length l)))
    v))
(define (doubles->list v) (map (lambda (i) (get v i)) (iota (quotient (string-length v) 8))))
(define (sort-doubles l compare)
  (let ((v (doubles l))) (qsort! v (length l) compare) (doubles->list v)))
(define (up a b) (cond ((< a b) -1) ((> a b) 1) (else 0)))
(define (random-doubles n) (map (lambda (i) (/ (random 1000000) 7.)) (iota n)))

(check (sort-doubles '(3. 1. 1e300 2. -1e-300) up) '(-1e-300 1. 2. 3. 1e300))
(define some (random-doubles 300))
(define calls 0)
(define (up-with-garbage a b) (set! calls (+ calls 1)) (if (= 0 (remainder calls 10)) (churn)) (up a b))
(check (sort-doubles some up-with-garbage) (sort-doubles some up))
(check (> calls 300) #t)
(check (every (lambda (p) (<= (car p) (cdr p)))
              (let ((l (sort-doubles (random-doubles 30000) up))) (map cons (list-head l 29999) (cdr l))))     ; too large to be copied
       #t)

;; Callbacks in callbacks: each comparison sorts something else.
(define (nested depth)
  (sort-doubles '(3. 1. 2.) (lambda (a b) (if (> depth 0) (if (not (equal? (nested (- depth 1)) '(1. 2. 3.))) (error "wrong"))) (up a b))))
(check (nested 5) '(1. 2. 3.))

;;; ---------------------------------------------------------------- Values

(define-host (call-0 (f (function () void))) void (c "f()"))
(define-host (call-1 (f (function (int) int)) (x int)) int (c "f(x)"))
(define-host (call-many (f (function (int double (maybe string) char bool uint64) double)) (s (maybe string))) double
  (c "f(1, 2.5, s, 'c', true, 7)"))
(define-host (call-string (f (function (string) void))) void (c "f(0)"))
(define-host (call-large (f (function (uint64) void))) void (c "f(UINT64_MAX)"))
(define-host (call-maybe (f (maybe (function (int) int)))) int (c "f ? f(5) : -1"))
(define-host (call-bool (f (function (char) bool))) int (c "f('x') + f('y')"))
(define-host-type cell (c "int *") (release (c "free")))
(define-host (new-cell (n int)) cell (c "int *p = malloc(sizeof *p); *p = n; return p;"))
(define-host (cell-value (p cell)) int (c "*p"))
(define-host (call-cell (p cell) (f (function (cell pointer (maybe cell)) (maybe cell)))) (maybe (borrowed cell)) (c "f(p, p, 0)"))

(define seen '())
(define (note . l) (set! seen (cons l seen)))
(define (noted) (let ((l (reverse seen))) (set! seen '()) l))
(call-0 (lambda () (note 'called)))
(check (noted) '((called)))
(check (call-1 (lambda (x) (* x x)) 12) 144)
(check (call-many (lambda (a b c d e f) (churn) (note a b c d e f) 10) "text") 10.)
(check (call-many (lambda (a b c d e f) (note c) .5) #f) .5)
(check (noted) '((1 2.5 "text" #\c #t 7) (#f)))
(check (list (call-maybe (lambda (x) (+ x 1))) (call-maybe #f)) '(6 -1))
(check (call-bool (lambda (c) (char=? c #\y))) 1)
(define a-cell (new-cell 42))
(check (call-cell a-cell (lambda (a b c) (note (cell-value a) (= (host-address a) (host-address b)) c) #f)) #f)
(check (cell-value (call-cell a-cell (lambda (a b c) a))) 42)
(check (noted) '((42 #t #f)))

(check-error (call-1 (lambda (x) "no") 1) "call-1: the result of f is not of type int: \"no\"")
(check-error (call-1 (lambda (x) 3000000000) 1) "the result of f is not of type int: 3000000000")
(check-error (call-1 (lambda () 1) 1) "wrong number of arguments")
(check-error (call-1 5 1) "call-1: f is not of type (function (int) int): 5")
(check-error (call-string (lambda (s) s)) "call-string: an argument of f is null")
(check-error (call-large (lambda (n) n)) "an argument of f does not fit in a fixnum")
(check-error (call-cell a-cell (lambda (a b c) 1)) "the result of f is not of type (maybe cell): 1")

;;; ---------------------------------------------------------------- Leaving a callback

(define (escape-from n)                  ; from n callbacks at once
  (call/cc (lambda (k)
    (let loop ((n n))
      (call-1 (lambda (x) (churn) (if (= n 1) (k (list 'out x)) (loop (- n 1))) 0) n)))))
(check (map escape-from '(1 2 10 100)) '((out 1) (out 1) (out 1) (out 1)))
(check (let loop ((i 0)) (if (= i 3000) 'fine (begin (escape-from 2) (loop (+ i 1))))) 'fine)

;; To a callback in between.
(check (call-1 (lambda (x) (+ 100 (call/cc (lambda (k) (call-1 (lambda (y) (call-1 (lambda (z) (k z)) 7)) 1))))) 0) 107)
;; Inside of the same callback; more than once.
(check (call-1 (lambda (x)
                 (let ((n 0) (again #f))
                   (call/cc (lambda (k) (set! again k)))
                   (set! n (+ n 1))
                   (if (< n x) (again #f) n)))
               5)
       5)
;; Errors, handled outside, inside, and without unwinding.
(check (try (lambda () (call-1 (lambda (x) (car x)) 1)) condition->string) "car: bad argument: 1")
(check (call-1 (lambda (x) (try (lambda () (car x)) (lambda (c) 17))) 1) 17)
(check (with-handler (lambda (c) (note (condition->string c)) 'ignored)
         (lambda () (call-1 (lambda (x) (raise 'something) (+ x 1)) 1)))
       2)
(check (noted) '(("something")))
;; Strings are copied back into a buffer even then.
(check (let ((v (doubles '(2. 1.))))
         (try (lambda () (qsort! v 2 (lambda (a b) (error "stop")))) (lambda (c) (doubles->list v))))
       '(2. 1.))
;; Dynamic binding.
(define p (make-parameter 1))
(check (parameterize ((p 2)) (list (call-1 (lambda (x) (parameterize ((p 5)) (call-1 (lambda (y) (+ x (p))) 0))) 10) (p))) '(15 2))

;; A continuation is good only while its callback is in progress.
(define saved #f)
(call-1 (lambda (x) (call/cc (lambda (k) (set! saved k))) x) 1)
(check-error (saved 1) "the callback this continuation belongs to has ended")
(check-error (call-1 (lambda (x) (saved 1)) 1) "the callback this continuation belongs to has ended")

(define (deep n) (call-1 (lambda (x) (+ 1 (deep x))) (+ n 1)))
(check-error (deep 0) "too many host calls inside of each other")

;; if-escape: the host function is told, and finishes before we leave.
(host-declare (c "static int finished;"))
(define-host (finished) int (c "(finished)"))
(define-host (each (n int) (f (function (int) int (if-escape -1)))) int
  (c "int i, r = 0;"
     "for (i = 0; i < n && r >= 0; i++) r = f(i);"
     "finished++;"
     "return i;"))
(define-host (each-obstinate (n int) (f (function (int) void (if-escape void)))) void
  (c "for (int i = 0; i < n; i++) f(i); finished++;"))
(check (each 10 (lambda (i) i)) 10)
(check (try (lambda () (each 10 (lambda (i) (note i) (if (= i 3) (error "at" i) i)))) condition->string) "at 3")
(check (list (finished) (noted)) '(2 ((0) (1) (2) (3))))
(check (call/cc (lambda (k) (each-obstinate 1000 (lambda (i) (note i) (churn) (k i))))) 0)
(check (list (finished) (noted)) '(3 ((0))))
(check (try (lambda () (each 2 (lambda (i) 'wrong))) condition->string) "each: the result of f is not of type int: wrong")
;; Both sorts, nested.
(check (call/cc (lambda (k) (call-1 (lambda (x) (each 5 (lambda (i) (call-1 (lambda (y) (k 'far)) 1)))) 1))) 'far)
(check (finished) 5)

;;; ---------------------------------------------------------------- Procedures with a name in C

(define-for-host (add-up (a int) (b double)) double (c "add_up") (note a b) (+ a b))
(define-for-host (on-event (n int) (text string)) int (if-escape 0) (c "on_event")
  (note n text)
  (if (= n 3) (error "event" n) (* n 2)))
(define-host (call-add-up) double calls-back (c "add_up(1, 2.5) + add_up(3, 4)"))
(define-host (event-loop (n int)) int calls-back
  (c "int (*handler)(int, const char *) = on_event, sum = 0;"
     "for (int i = 0; i < n; i++) sum += handler(i, \"tick\");"
     "return sum;"))
(check (call-add-up) 10.5)
(check (add-up 1 2.) 3.)
(check (noted) '((1 2.5) (3 4.) (1 2.)))
(check (event-loop 3) 6)
(check (noted) '((0 "tick") (1 "tick") (2 "tick")))
(check-error (event-loop 5) "event 3")

;;; ---------------------------------------------------------------- Threads

;; Waiting inside a callback: other threads run meanwhile.
(define c1 (new-channel 0))
(define c2 (new-channel 0))
(define echo (spawn (lambda () (channel-for-each (lambda (x) (channel-send! c2 (* x 10))) c1))))
(define (ask x) (channel-send! c1 x) (channel-receive! c2))
(check (call-1 (lambda (x) (ask x)) 5) 50)
(check (sort-doubles '(3. 2. 1.) (lambda (a b) (ask 1) (sleep .001) (thread-yield) (up a b))) '(1. 2. 3.))
(check (call-1 (lambda (x) (ask (call-1 ask x))) 2) 200)
(check (call/cc (lambda (k) (call-1 (lambda (x) (k (ask x))) 3))) 30)

;; Every thread in callbacks, all waiting for each other, all the time.
(define m (new-mutex))
(define total 0)
(define (worker id)
  (for-each (lambda (i)
              (call-1 (lambda (x)
                        (with-mutex m (let ((t total)) (if (= 0 (remainder i 7)) (thread-yield)) (set! total (+ t 1))))
                        (if (= 0 (remainder i 20)) (churn))
                        (if (= 0 (remainder i 50)) (sleep .0001))
                        (call-1 (lambda (y) (thread-yield) y) x))
                      i))
            (iota 200))
  (sort-doubles some (if (= id 3) up-with-garbage up)))
(define sorted (sort-doubles some up))
(check (every (lambda (l) (equal? l sorted)) (parallel-map worker (iota 20))) #t)
(check total 4000)

;; Long computations in a callback are not interrupted, but others can be, on top of one that waits.
(define (spin n) (if (> n 0) (spin (- n 1)) 1))
(check (parallel-map (lambda (i) (call-1 (lambda (x) (spin 3000000) (sleep .001) (+ (spin 3000000) x)) i)) (iota 10))
       (map (lambda (i) (+ i 1)) (iota 10)))

;; A continuation of a callback that waits is of no use to other threads.
(define inside (new-channel))
(define go-on (new-channel))
(define waiting
  (spawn (lambda ()
    (call-1 (lambda (x) (channel-send! inside (call/cc (lambda (k) k))) (channel-receive! go-on)) 1))))
(define not-ours (channel-receive! inside))
(check-error (not-ours 1) "the callback this continuation belongs to has ended")
(check-error (call-1 (lambda (x) (not-ours 1)) 1) "the callback this continuation belongs to has ended")
(channel-send! go-on 5)
(check (thread-join waiting) 5)
;; But all may leave for a place outside of callbacks, even one of another thread, that has left it.
(check (let ((k #f) (n 0))
         (let ((x (call/cc (lambda (c) (set! k c) 0))))
           (set! n (+ n 1))
           (if (< n 5) (call-1 (lambda (y) (k n)) 1) (list n x))))
       '(5 4))

;; A thread that ends by an error in a callback, and one that escapes while others are on its stack.
(check-error (thread-join (spawn (lambda () (call-1 (lambda (x) (sleep .001) (error "end" x)) 9)))) "end 9")

;;; ---------------------------------------------------------------- Blocking and calling back

(define-host (wait-and-call (f (function (int) int)) (n int) (s string) (b buffer)) int blocking
  (c "int sum = 0;"
     "for (int i = 0; i < n; i++) { usleep(200); sum += f(i) + strlen(s); }"
     "memcpy(b, s, b_length < strlen(s) ? b_length : strlen(s));"
     "return sum;"))
(check (parallel-map (lambda (k)
                       (let ((b (make-string 8 0)))
                         (list (wait-and-call (lambda (i) (churn) (* i k)) 10 "8 bytes!" b) b)))
                     (iota 12))
       (map (lambda (k) (list (+ 80 (* 45 k)) "8 bytes!")) (iota 12)))
(check-error (wait-and-call (lambda (i) (churn) (error "from a blocking call" i)) 10 "" "") "from a blocking call 0")

(channel-close! c1)
(thread-join echo)
(finish)
