;;; gambit-js.scm -- part of gambit.sld: JavaScript in Gerbil programs, as Gambit's target js has it: (##inline-host-expression "code with @1@" argument).
;;; Only programs in WebAssembly can do this, by the operation %javascript. What the bytes mean is said in runtime/wasm/tower.js.

(define-host (javascript (request any) (buffers any)) int (c "(void)request, (void)buffers, -1") (wasm "(%javascript request buffers)"))

(define-record-type foreign (make-foreign id function? gone?) js-foreign? (id foreign-id) (function? foreign-function?) (gone? foreign-gone? set-foreign-gone!))
(define js-objects (make-hash-table eqv?))           ; by number, so that the same object of JavaScript is the same here
(define (js-object id function?)
  (or (hash-table-ref/default js-objects id #f) (let ((x (make-foreign id function? #f))) (hash-table-set! js-objects id x) x)))
(define js-procedures (make-hash-table eq?))         ; from procedures to the functions they call
(define js-others (make-hash-table eqv?))            ; values that JavaScript only passes on, during a call
(define js-codes (make-hash-table equal?))           ; code: its number, and #t for a statement

(define (js-request values)                          ; the bytes, and a vector of the bytevectors, which are not copied
  (let ((out (open-output-bytevector)) (buffers '()) (count 0) (others 0))
    (define (letter c) (write-u8 (char->integer c) out))
    (define (number n)
      (let ((n (if (< n 0) (+ n 4294967296) n)))
        (write-u8 (remainder n 256) out) (write-u8 (remainder (quotient n 256) 256) out) (write-u8 (remainder (quotient n 65536) 256) out) (write-u8 (quotient n 16777216) out)))
    (define (text kind s) (let ((b (string->utf8 s))) (letter kind) (number (bytevector-length b)) (write-bytevector b out)))
    (define (put x)
      (cond ((fixnum? x) (if (<= -2147483648 x 2147483647) (begin (letter #\i) (number x)) (text #\n (number->string x))))
            ((string? x) (text #\s x))
            ((bytevector? x) (letter #\b) (number count) (set! buffers (cons x buffers)) (set! count (+ count 1)))
            ((boolean? x) (letter (if x #\t #\f)))
            ((null? x) (letter #\0))
            ((js-foreign? x) (letter #\o) (number (foreign-id x)))
            ((number? x) (if (and (exact? x) (integer? x)) (text #\n (number->string x)) (text #\d (r7:number->string (inexact x)))))
            ((symbol? x) (text #\y (symbol->string x)))
            ((keyword? x) (text #\k (keyword->string x)))
            ((char? x) (text #\c (string x)))
            ((eq? x (|##void|)) (letter #\v))
            ((eq? x absent) (letter #\a))
            ((vector? x) (letter #\#) (number (vector-length x)) (vector-for-each put x))
            ((and (pair? x) (list? x)) (letter #\() (number (length x)) (for-each put x))
            ((and (procedure? x) (hash-table-ref/default js-procedures x #f)) => put)
            (else (letter #\?) (number others) (hash-table-set! js-others others x) (set! others (+ others 1)))))
    (put values)
    (cons (r7:get-output-bytevector out) (list->vector (reverse buffers)))))

(define (js-value b)                                 ; what the bytes b say
  (let ((at 0))
    (define (byte) (let ((x (bytevector-u8-ref b at))) (set! at (+ at 1)) x))
    (define (number)
      (let* ((a (byte)) (b (byte)) (c (byte)) (d (byte)) (n (+ a (* 256 b) (* 65536 c) (* 16777216 d)))) (if (>= n 2147483648) (- n 4294967296) n)))
    (define (part) (let* ((n (number)) (start at)) (set! at (+ at n)) (bytevector-copy b start at)))
    (define (text) (utf8->string (part)))
    (define (many) (let loop ((n (number)) (l '())) (if (= n 0) (reverse l) (loop (- n 1) (cons (value) l)))))
    (define (value)
      (case (integer->char (byte))
        ((#\i) (number)) ((#\n) (string->number (text))) ((#\d) (inexact (string->number (text))))
        ((#\s) (text)) ((#\y) (string->symbol (text))) ((#\k) (string->keyword (text))) ((#\c) (string-ref (text) 0))
        ((#\b) (part)) ((#\t) #t) ((#\f) #f) ((#\v) (|##void|)) ((#\a) absent) ((#\0) '())
        ((#\() (many)) ((#\#) (list->vector (many)))
        ((#\o) (js-object (number) #f))
        ((#\p) (js-procedure (js-object (number) #t)))
        ((#\?) (hash-table-ref/default js-others (number) #f))
        ((#\w) (js-wait (number)))
        (else (error (string-append "JavaScript: " (text))))))
    (value)))

(define (js-send values)
  (let* ((request (js-request values)) (n (javascript (car request) (cdr request))))
    (define (byte k) (remainder (quotient n k) 256))
    (if (< n 0) (error "there is no JavaScript here"))
    (let ((answer (make-bytevector (max 4 (js-number (car request) 0)) 0)))      ; n is the number of the answer: other threads may ask, too
      (do ((i 0 (+ i 1)) (k 1 (* 256 k))) ((= i 4)) (bytevector-u8-set! answer i (byte k)))
      (javascript answer #f) (js-value answer))))
(define (js-number b at) (let loop ((i 3) (n 0)) (if (< i 0) n (loop (- i 1) (+ (* 256 n) (bytevector-u8-ref b (+ at i)))))))
(define (js-wait promise)                  ; for the loader, waiting for it is waiting for this input. Other threads run meanwhile
  (waiting promise #f (wait-for-input (+ 16777216 promise)))
  (js-send (vector #f promise)))
(define (js-procedure f)
  (let ((p (lambda arguments (js-send (list->vector (cons f arguments)))))) (hash-table-set! js-procedures p f) p))
(define (js-code code statement?)
  (or (hash-table-ref/default js-codes code #f)
      (let ((n (js-send (vector code statement?)))) (hash-table-set! js-codes code n) n)))

(define (|##inline-host-expression| code . arguments) (js-send (list->vector (cons (js-code code #f) arguments))))
(define (|##inline-host-statement| code . arguments) (js-send (list->vector (cons (js-code code #t) arguments))))
(define (|##inline-host-declaration| code) (js-send (vector (js-code code #t))))
(define (|##host-function-memoized| descriptor)      ; a box with the code of a function
  (let ((code (unbox descriptor))) (|##inline-host-expression| (string-append "@host2scm@(" (if (string? code) code (utf8->string code)) ")"))))
(define-host (in-javascript?) int (c "0") (wasm "1"))
(define (js-file-details path follow)     ; what WASI does not tell of a file: (permissions type device number links user group read changed), or #f
  (and (= (in-javascript?) 1)
       (guard (x (#t #f))
         (vector->list (|##inline-host-expression| (string-append "@host2scm@(((path, follow) => { const s = (follow ? @os_fs@.statSync : @os_fs@.lstatSync)(path);"
             " return [s.mode & 0o7777, s.mode & 0o170000, s.dev, s.ino, s.nlink, s.uid, s.gid, s.atimeMs / 1000, s.ctimeMs / 1000].map(Math.floor).map(BigInt); })(@scm2host@(@1@), @scm2host@(@2@)))") path (= follow 1))))))
