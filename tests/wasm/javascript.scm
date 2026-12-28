;;; %javascript, in the core language, where strings are bytes: tests/wasm/run.sh compares with javascript.out, as C has no JavaScript.
;;; What the letters mean is said in runtime/wasm/tower.js: i a number, s a text, # a vector, b a buffer, f #f, w a promise, ! an error.
(define (number n) (apply string-append (map (lambda (k) (make-string 1 (remainder (quotient n k) 256))) '(1 256 65536 16777216))))
(define (int n) (string-append "i" (number n)))
(define (text s) (string-append "s" (number (string-length s)) s))
(define (request . l) (string-append "#" (number (length l)) (apply string-append l)))
(define (ask r . buffers)
  (let* ((n (%javascript r (list->vector buffers))) (size (number-at r 0)) (answer (string-append (number n) (make-string (max 0 (- size 4)) 32))))
    (%javascript answer #f) (substring answer 0 size)))
(define (number-at s start) (let loop ((i 3) (n 0)) (if (< i 0) n (loop (- i 1) (+ (* 256 n) (byte-ref s (+ start i)))))))
(define (value s) (number-at s 1))
(define (show answer)
  (display (string-ref answer 0)) (display " ")
  (display (if (memv (string-ref answer 0) '(#\i #\w)) (value answer) (if (> (string-length answer) 5) (substring answer 5 (string-length answer)) ""))) (newline))
(define (code s) (int (value (ask (request (text s) "f")))))

(define add (code "@1@ + @2@"))
(show (ask (request add (int 40) (int 2))))
(show (ask (request (code "@host2scm@(@scm2host@(@1@).toUpperCase())") (text "tower"))))
(show (ask (request (code "(() => { throw new Error('no ' + @1@); })()") (int 7))))
;; A buffer is our own memory, not a copy.
(define b (make-string 3 97))
(show (ask (request (code "(@1@.@elems@[1] = 98, @1@.@elems@.length)") (string-append "b" (number 0))) b))
(display b) (newline)

;; Promises: the program leaves, so that JavaScript can go on, and comes back; other threads run meanwhile.
(define later (ask (request (code "((n, ms) => new Promise(f => setTimeout(() => f(n), ms)))") )))
(define (promise n ms)                   ; `p' or `o' and a number: a function, to be called with arguments
  (value (ask (request (string-append "o" (substring later 1 5)) (int n) (int ms)))))
(define (await p) (wait-for-input (+ 16777216 p)) (ask (request "f" (int p))))
(show (await (promise 5 20)))
(define ticks 0)
(define ticker (spawn (lambda () (let loop ((i 0)) (if (< i 5) (begin (sleep 0.002) (set! ticks (+ ticks 1)) (loop (+ i 1))))))))
(define waiting (map (lambda (n) (spawn (lambda () (await (promise n (* 15 (- 4 n))))))) '(1 2 3)))
(for-each (lambda (t) (show (thread-join t))) waiting)
(display ticks) (newline)
(display (wait-for-input (+ 16777216 (promise 1 200)) 0.01)) (newline)
;; Each thread gets the answers to its own questions, though others ask between a question and its answer.
(define (busy k) (spawn (lambda () (let loop ((i 0) (ok #t)) (if (< i 20000) (loop (+ i 1) (and (= (value (ask (request add (int i) (int k)))) (+ i k)) ok)) ok)))))
(display (map thread-join (map busy '(1000000 2000000 3000000)))) (newline)
;; Above 2 GB, where addresses are negative numbers for JavaScript: with so much alive, the collector's spaces get there.
(define (grow i kept ok)
  (if (< i 110) (grow (+ i 1) (cons (make-vector 1250000 i) kept) (and (= (value (ask (request add (int i) (int 1)))) (+ i 1)) ok)) (list (length kept) ok)))
(display (grow 0 '() #t)) (newline)
