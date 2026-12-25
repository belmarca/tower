;;; regexp.scm -- regular expressions: see docs/REGEXP.md.
;;;
;;; A file that wants them says (include-library "regexp"), which puts these definitions into it.
;;;
;;;   text --parse--> tree --compile--> threads --states--> machine code --run--> positions
;;;
;;; The second step gives a nondeterministic automaton. We follow all its threads at once, in the
;;; order in which a backtracking matcher would try them, so the first one that matches is the
;;; one that it would find; and each byte of the text is looked at once. What the threads do
;;; next depends only on where they are and on the byte. So we do not follow them while we match, but
;;; make a state for each list of places that occurs: a few instructions for a simple machine,
;;; which test the byte, move the positions that the threads carry, and go to another state.
;;;
;;; `%re-run' is the interpreter for them, the only thing that sees the text. If the pattern is a
;;; constant, all states are made when we compile. Then the program of this interpreter is known, and
;;; src/specialize.scm leaves only a procedure with a loop for each state. If it is not, each
;;; state is made when it is needed.

;;; ---------------------------------------------------------------- Trees

; "text"  #\c  any  digit  space  word  start  end  word-edge  not-word-edge
;; (seq x ...) (or x ...) (group x ...) (set item ...) (not-set item ...)
;; (* x ...) (+ x ...) (? x ...) (repeat from to x ...), where `to' can be #f; and lazy ones, which
;; try to go on without x first: (*? x ...) (+? x ...) (?? x ...) (lazy-repeat from to x ...)
;; An item: a character, a string of them, (from to), digit, space, word

;; From the usual notation. Characters are code points; or bytes, if bytes? is true.
(define (%re-parse s bytes?)
  (define chars (list->vector (if bytes? (map (lambda (i) (string-ref s i)) (iota (string-length s))) (string->list s))))
  (define at 0)
  (define (wrong what) (error (string-append "regexp: " what " in") s))
  (define (ahead n) (let ((i (+ at n))) (if (< i (vector-length chars)) (vector-ref chars i) #f)))
  (define (peek) (ahead 0))
  (define (next!) (let ((c (peek))) (set! at (+ at 1)) c))
  (define (next-is? c) (if (eqv? (peek) c) (begin (next!) #t) #f))
  (define (alternatives)
    (let loop ((l (list (sequence))))
      (cond ((next-is? #\|) (loop (cons (sequence) l)))
            ((null? (cdr l)) (car l))
            (else (cons 'or (reverse l))))))
  (define (sequence)
    (let loop ((l '()))
      (if (memv (peek) '(#f #\| #\)))
          (if (and (pair? l) (null? (cdr l))) (car l) (cons 'seq (reverse l)))
          (loop (cons (repeated (single)) l)))))
  (define (repeated x)
    (let ((times (repetition)))
      (cond ((not times) x)
            ((repetition) (wrong "a repetition of a repetition"))
            (else (append times (list x))))))
  (define (repetition)                   ; (repeat from to), or #f if there is none here
    (define (kind from to) (list (if (next-is? #\?) 'lazy-repeat 'repeat) from to))
    (case (peek)
      ((#\*) (next!) (kind 0 #f))
      ((#\+) (next!) (kind 1 #f))
      ((#\?) (next!) (kind 0 1))
      ((#\{)
       (let ((start at))
         (next!)
         (let* ((from (number)) (comma? (next-is? #\,)) (to (if comma? (number) from)))
           (cond ((and (or from (and comma? to)) (next-is? #\}))
                  (if (and to (< to (or from 0))) (wrong "{from,to} with to < from"))
                  (kind (or from 0) to))
                 (else (set! at start) #f)))))         ; just a character
      (else #f)))
  (define (number)
    (let loop ((n #f))
      (if (and (peek) (char-numeric? (peek)))
          (loop (min 100000 (+ (* 10 (or n 0)) (- (char->integer (next!)) 48))))
          n)))
  (define (single)
    (let ((c (next!)))
      (case c
        ((#\.) 'any)
        ((#\^) 'start)
        ((#\$) 'end)
        ((#\() (let ((plain? (next-is? #\?)))
                 (if (and plain? (not (next-is? #\:))) (wrong "(? without :"))
                 (let ((x (alternatives)))
                   (if (not (next-is? #\))) (wrong "( without )"))
                   (if plain? x (list 'group x)))))
        ((#\[) (let ((kind (if (next-is? #\^) 'not-set 'set))) (cons kind (items))))
        ((#\* #\+ #\?) (wrong "a repetition of nothing"))
        ((#\\) (escape #f))
        (else c))))
  (define (escape in-set?)
    (define (digit c)
      (let ((i (char->integer (char-downcase c)))) (cond ((<= 48 i 57) (- i 48)) ((<= 97 i 102) (- i 87)) (else (wrong "bad \\x")))))
    (define (hex l)
      (let ((n (fold-left (lambda (n c) (min #x110000 (+ (* 16 n) (digit c)))) 0 l)))
        (if (or (null? l) (> n #x10FFFF) (<= #xD800 n #xDFFF)) (wrong "bad \\x") n)))
    (let ((c (next!)))
      (case c
        ((#f) (wrong "\\ at the end"))
        ((#\d) (if in-set? 'digit '(set digit)))
        ((#\s) (if in-set? 'space '(set space)))
        ((#\w) (if in-set? 'word '(set word)))
        ((#\n) #\newline) ((#\t) #\tab) ((#\r) #\return) ((#\f) #\x0c) ((#\v) #\x0b)
        ((#\x) (integer->char
                (hex (if (next-is? #\{)
                         (let loop ((l '()))
                           (cond ((next-is? #\}) (reverse l)) ((peek) (loop (cons (next!) l))) (else '())))
                         (let* ((a (next!)) (b (next!))) (if (and a b) (list a b) '()))))))
        (else
         (cond ((and (not in-set?) (assv c '((#\D not-set digit) (#\S not-set space) (#\W not-set word)
                                             (#\b . word-edge) (#\B . not-word-edge)))) => cdr)
               ((and (char-numeric? c) (not in-set?)) (wrong "\\1: there are no references to groups"))
               ((or (char-numeric? c) (char-alphabetic? c)) (wrong (string-append "unknown \\" (string c))))
               (else c))))))
  (define (items)
    (define (item) (let ((c (next!))) (if (eqv? c #\\) (escape #t) c)))
    (let loop ((l (list (item))))        ; a ] that comes first is a character
      (cond ((not (car l)) (wrong "[ without ]"))
            ((next-is? #\]) (reverse l))
            ((and (eqv? (peek) #\-) (not (eqv? (ahead 1) #\])) (char? (car l)))
             (next!)
             (let ((to (item)))
               (if (not (and (char? to) (char<=? (car l) to))) (wrong "bad range"))
               (loop (cons (list (car l) to) (cdr l)))))
            (else (loop (cons (item) l))))))
  (define (char<=? a b) (<= (char->integer a) (char->integer b)))
  (let ((x (alternatives)))
    (if (peek) (wrong ") without ("))
    x))

;;; ---------------------------------------------------------------- Sets of characters

;; Ranges (from . to) of numbers, in order and disjoint.
(define (%re-union ranges)
  (let loop ((l (sort ranges (lambda (a b) (< (car a) (car b))))) (done '()))
    (cond ((null? l) (reverse done))
          ((and (pair? done) (<= (caar l) (+ (cdar done) 1)))
           (loop (cdr l) (cons (cons (caar done) (max (cdar done) (cdar l))) (cdr done))))
          (else (loop (cdr l) (cons (car l) done))))))

(define (%re-others ranges last)         ; what is up to `last', but not in the ranges
  (let loop ((l ranges) (from 0))
    (cond ((null? l) (if (<= from last) (list (cons from last)) '()))
          ((< from (caar l)) (cons (cons from (- (caar l) 1)) (loop (cdr l) (+ (cdar l) 1))))
          (else (loop (cdr l) (+ (cdar l) 1))))))

(define %re-word '((48 . 57) (65 . 90) (95 . 95) (97 . 122)))

(define (%re-ranges items wrong)
  (define (one c) (let ((n (char->integer c))) (cons n n)))
  (%re-union
   (append-map (lambda (x)
                 (cond ((char? x) (list (one x)))
                       ((string? x) (map one (string->list x)))
                       ((eq? x 'digit) '((48 . 57)))
                       ((eq? x 'space) '((9 . 13) (32 . 32)))
                       ((eq? x 'word) %re-word)
                       ((and (pair? x) (pair? (cdr x)) (char? (car x)) (char? (cadr x)))
                        (list (cons (char->integer (car x)) (char->integer (cadr x)))))
                       (else (wrong x))))
               items)))

(define (%re-any-case ranges)            ; with the other case of ASCII letters
  (define (moved from to by)
    (append-map (lambda (r) (let ((a (max from (car r))) (b (min to (cdr r)))) (if (<= a b) (list (cons (+ a by) (+ b by))) '())))
                ranges))
  (%re-union (append ranges (moved 65 90 32) (moved 97 122 -32))))

;; The characters from `from' to `to' in UTF-8: a list of sequences of ranges of bytes.
(define (%re-utf-8 from to)
  (define (bytes from to n first)        ; n more bytes follow; the first one gets `first' added
    (let* ((size (shift-left 1 (* 6 n))) (a (quotient from size)) (b (quotient to size))
           (rest-a (- from (* a size))) (rest-b (- to (* b size))))
      (define (head a b) (cons (+ first a) (+ first b)))
      (define (with a rests) (map (lambda (l) (cons (head a a) l)) rests))
      (cond ((= n 0) (list (list (head a b))))
            ((= a b) (with a (bytes rest-a rest-b (- n 1) 128)))
            ((> rest-a 0) (append (with a (bytes rest-a (- size 1) (- n 1) 128)) (bytes (* (+ a 1) size) to n first)))
            ((< rest-b (- size 1)) (append (bytes from (- (* b size) 1) n first) (with b (bytes 0 rest-b (- n 1) 128))))
            (else (list (cons (head a b) (map (lambda (i) (cons 128 191)) (iota n))))))))
  ;; A range that starts with the first or ends with the last one of a length may as well have
  ;; those that are never written like this, and needs fewer sequences.
  (append-map (lambda (length)
                (let ((low (max from (car length))) (high (min to (cadr length))))
                  (if (> low high) '()
                      (bytes (if (= low (car length)) (caddr length) low) (if (= high #x10FFFF) #x1FFFFF high)
                             (cadddr length) (car (cddddr length))))))
              '((0 #x7F 0 0 0) (#x80 #x7FF #x80 1 #xC0) (#x800 #xFFFF 0 2 #xE0) (#x10000 #x10FFFF 0 3 #xF0))))

;;; ---------------------------------------------------------------- Programs

;; A vector of instructions, which refer to others by number:
;;
;;   (bytes ranges next)     if the byte here is in one of the ranges, go on behind it
;;   (split a b)             go on at a and at b; what a finds is better
;;   (save slot next)        remember this position
;;   (test kind next)        go on if this is a start, end, word-edge...
;;   (match)
;;
;; The slots: where the match begins, then for each group its begin and end.
;; Returns #(instructions first-instruction number-of-slots tests?).
(define %re-too-large 20000)

(define (%re-compile tree options)
  (define (option? o) (and (memq o options) #t))
  (define any-case? (option? 'any-case))
  (define lines? (option? 'lines))
  (define bytes? (option? 'bytes))
  (define last (if bytes? 255 #x10FFFF))
  (define code (make-vector 64 #f))
  (define size 0)
  (define slots 1)
  (define tests? #f)
  (define (wrong x) (error "regexp: bad pattern:" x))
  (define (emit! . instruction)
    (if (= size (vector-length code)) (set! code (vector-grow code (* 2 size))))
    (if (> size %re-too-large) (error "regexp: the pattern is too large"))
    (vector-set! code size instruction)
    (set! size (+ size 1))
    (- size 1))
  ;; x with (%group slot ...) instead of (group ...): from left to right, and once for all copies of a loop.
  (define (numbered x)
    (cond ((not (and (list? x) (pair? x) (not (memq (car x) '(set not-set))))) x)
          ((eq? (car x) 'group)
           (let ((slot slots)) (set! slots (+ slots 2)) (cons '%group (cons slot (numbered-all (cdr x))))))
          (else (cons (car x) (numbered-all (cdr x))))))
  (define (numbered-all l) (if (null? l) '() (let ((x (numbered (car l)))) (cons x (numbered-all (cdr l))))))
  ;; Each returns the number of the instruction with which x starts, if `next' follows it.
  (define (sequence l next) (fold-right compile next l))
  (define (compile x next)
    (match x
      ((? string?) (sequence (string->list x) next))
      ((? char?) (characters (%re-ranges (list x) wrong) next))
      ('any (characters (%re-others '((10 . 10)) last) next))
      ('start (test (if lines? 'line-start 'start) next))
      ('end (test (if lines? 'line-end 'end) next))
      ((? symbol?) (when (memq x '(digit space word))) (characters (%re-ranges (list x) wrong) next))
      ('word-edge (test x next))
      ('not-word-edge (test x next))
      (('set . items) (characters (%re-ranges items wrong) next))
      (('not-set . items) (characters (%re-others (cased (%re-ranges items wrong)) last) next))
      (('seq . l) (sequence l next))
      (('or a) (compile a next))
      (('or a . l) (let ((a (compile a next))) (emit! 'split a (compile (cons 'or l) next))))
      (('%group slot . l) (let ((end (emit! 'save (+ slot 1) next))) (emit! 'save slot (sequence l end))))
      (('* . l) (repeat 0 #f l #f next))
      (('+ . l) (repeat 1 #f l #f next))
      (('? . l) (repeat 0 1 l #f next))
      (('*? . l) (repeat 0 #f l #t next))
      (('+? . l) (repeat 1 #f l #t next))
      (('?? . l) (repeat 0 1 l #t next))
      (('repeat from to . l) (repeat from to l #f next))
      (('lazy-repeat from to . l) (repeat from to l #t next))
      (_ (wrong x))))
  (define (test kind next) (set! tests? #t) (emit! 'test kind next))
  (define (cased ranges) (if any-case? (%re-any-case ranges) ranges))
  (define (characters ranges next)
    (let ((ranges (cased ranges)) (made '()))
      ;; What follows is often the same: the same instruction then.
      (define (bytes l next)
        (let* ((key (cons (if (pair? (car l)) l (list l)) next)) (old (assoc key made)))
          (if old (cdr old)
              (let ((i (emit! 'bytes (car key) next))) (set! made (cons (cons key i) made)) i))))
      (let* ((sequences (if bytes? (map list ranges) (append-map (lambda (r) (%re-utf-8 (car r) (cdr r))) ranges)))
             (single (append-map (lambda (l) (if (null? (cdr l)) l '())) sequences))
             (starts (append (if (or (pair? single) (null? sequences)) (list (emit! 'bytes single next)) '())
                             (map (lambda (l) (fold-right (lambda (range next) (bytes (list range) next)) next l))
                                  (filter (lambda (l) (pair? (cdr l))) sequences)))))
        (let loop ((l starts))
          (if (null? (cdr l)) (car l) (emit! 'split (car l) (loop (cdr l))))))))
  (define (repeat from to l lazy? next)
    (define (choice again) (if lazy? (emit! 'split next again) (emit! 'split again next)))
    (define (more)                       ; one time or more
      (let* ((loop (emit!)) (body (sequence l loop)))
        (vector-set! code loop (if lazy? (list 'split next body) (list 'split body next)))
        body))
    (define (at-most n) (if (= n 0) next (choice (sequence l (at-most (- n 1))))))
    (if (not (and (fixnum? from) (>= from 0) (or (not to) (and (fixnum? to) (>= to from))))) (wrong (list 'repeat from to)))
    (let loop ((n from))
      (cond ((> n (if to 0 1)) (sequence l (loop (- n 1))))
            ((not to) (if (= from 0) (choice (more)) (more)))
            (else (at-most (- to from))))))
  (let* ((start (emit! 'save 0 (compile (numbered tree) (emit! 'match))))
         (first (if (option? 'here) start
                    ;; Start here, or else one byte later. An empty match could be inside of a character, but
                    ;; only if there are tests: without, it is found at once.
                    (let* ((start (if (and tests? (not bytes?)) (emit! 'test 'character start) start))
                           (loop (emit!)) (next (emit! 'bytes '((0 . 255)) loop)))
                      (vector-set! code loop (list 'split start next))
                      loop))))
    (vector (subvector code 0 size) first slots tests?)))

;;; ---------------------------------------------------------------- States

;; The key of a state: (before matched? place ...). What is before this position (start, newline,
;; word or other; always other if the program does not ask), has there been a match already, and the
;; instructions at which the threads are, best first.

(define (%re-kind byte) (cond ((= byte 10) 'newline) ((%re-in? byte %re-word) 'word) (else 'other)))
(define (%re-kind-after byte) (if (= (quotient byte 64) 2) 'inside (%re-kind byte)))      ; of a character
(define (%re-in? n ranges) (any (lambda (r) (and (<= (car r) n) (<= n (cdr r)))) ranges))

(define (%re-passes? kind before after)
  (define (edge?) (not (eq? (eq? before 'word) (eq? after 'word))))
  (case kind
    ((start) (eq? before 'start))
    ((end) (eq? after 'end))
    ((line-start) (or (eq? before 'start) (eq? before 'newline)))
    ((line-end) (or (eq? after 'end) (eq? after 'newline)))
    ((word-edge) (edge?))
    ((character) (not (eq? after 'inside)))
    (else (not (edge?)))))

;; Where the threads get without reading a byte: a list of (place thread slot ...), best first, of
;; instructions `bytes', and `match' as the last. The slots are those that get this position.
(define (%re-reach code before places after)
  (define seen (make-vector (vector-length code) #f))
  (define found '())
  (define matched? #f)
  (define (go i thread slots)
    (when (not (or matched? (vector-ref seen i)))
      (vector-set! seen i #t)
      (match (vector-ref code i)
        (('split a b) (go a thread slots) (go b thread slots))
        (('save slot next) (go next thread (cons slot slots)))
        (('test kind next) (if (%re-passes? kind before after) (go next thread slots)))
        ((kind . _) (set! matched? (eq? kind 'match)) (set! found (cons (cons i (cons thread slots)) found))))))
  (let loop ((l places) (thread 0))
    (when (pair? l) (go (car l) thread '()) (loop (cdr l) (+ thread 1))))
  (reverse found))

;; For each place, the slots that a thread there can have set.
(define (%re-set-slots code)
  (define set (make-vector (vector-length code) '()))
  (define (spread! slot i)
    (when (not (memv slot (vector-ref set i)))
      (vector-set! set i (cons slot (vector-ref set i)))
      (match (vector-ref code i)
        (('split a b) (spread! slot a) (spread! slot b))
        (('match) #f)
        ((_ _ next) (spread! slot next)))))
  (vector-for-each (lambda (i) (if (eq? (car i) 'save) (spread! (cadr i) (caddr i)))) code)
  set)

;; The bytes at which something can change: the first of each class of bytes that are all alike.
(define (%re-cuts code tests?)
  (define (edges ranges) (append-map (lambda (r) (list (car r) (+ (cdr r) 1))) ranges))
  (define all (append (if tests? (edges (append '((10 . 10) (128 . 191)) %re-word)) '())
                      (append-map (lambda (i) (if (eq? (car i) 'bytes) (edges (cadr i)) '())) (vector->list code))))
  (let loop ((l (sort (cons 0 (filter (lambda (n) (< n 256)) all)) >)) (distinct '()))
    (cond ((null? l) distinct)
          ((and (pair? distinct) (= (car l) (car distinct))) (loop (cdr l) distinct))
          (else (loop (cdr l) (cons (car l) distinct))))))

;; The code of the machine, whose registers hold positions: first end, begin and groups of the best match
;; so far, then for each thread its slots. An instruction is a vector, and refers to the next one
;; by a number or directly:
;;
;;   #(read next end)       at the end of the text go on at `end', else look at the byte
;;   #(find byte next end)  look for this byte, or the end
;;   #(below n next else)   is the byte less than n?
;;   #(here r next)         r := this position
;;   #(move r q next)       r := q
;;   #(clear r next)        r := -1, for a group that has not taken part
;;   #(forget rs next)      these registers are not used now; only for constant patterns
;;   #(next state n)        to the next byte; that state uses n registers
;;   #(found slots)  #(failed)
;;   #(state key first)     only at run time: make the code when it is needed
;;
;; Returns a procedure that makes the code for a key: its first instruction, or a reference to it.
;; (intern key) is the number of a state, or what else refers to it; (emit! instruction) likewise.
(define (%re-state-maker program intern emit! constant?)
  (define code (vector-ref program 0))
  (define slots (vector-ref program 2))
  (define tests? (vector-ref program 3))
  (define cuts (%re-cuts code tests?))
  (define set-slots (%re-set-slots code))
  (define (register thread slot) (+ (* (+ thread 1) slots) slot 1))
  (define (registers-of matched? places)
    (let loop ((l places) (thread 0) (found (if matched? (iota (+ slots 1)) '())))
      (if (null? l) found
          (loop (cdr l) (+ thread 1) (append (map (lambda (slot) (register thread slot)) (vector-ref set-slots (car l))) found)))))
  (define (make before matched? places)
    (define reached '())                 ; what `%re-reach' has returned, by what is after us
    (define (reach after)
      (cond ((assq after reached) => cdr)
            (else (let ((l (%re-reach code before places after))) (set! reached (cons (cons after l) reached)) l))))
    ;; What happens for a byte, or #f, the end: (key match thread ...), with a key or #f, then for the match,
    ;; or #f, and for each new thread: (place old-thread slot ...).
    (define (event byte)
      (let loop ((l (reach (cond ((not tests?) 'other) (byte (%re-kind-after byte)) (else 'end)))) (threads '()) (match #f))
        (if (pair? l)
            (let ((instruction (vector-ref code (caar l))))
              (cond ((eq? (car instruction) 'match) (loop (cdr l) threads (car l)))
                    ((and byte (%re-in? byte (cadr instruction)) (not (assv (caddr instruction) threads)))
                     (loop (cdr l) (cons (cons (caddr instruction) (cdar l)) threads) match))
                    (else (loop (cdr l) threads match))))
            (cons (if (null? threads) #f
                      (cons (if tests? (%re-kind byte) 'other)
                            (cons (or matched? (pair? match)) (map car (reverse threads)))))
                  (cons match (reverse threads))))))
    ;; Instructions that give a thread its slots, in front of `next'.
    (define (transfer thread register-of clear? next)
      (let* ((old (cadr thread)) (known (vector-ref set-slots (list-ref places old))) (wanted (vector-ref set-slots (car thread))))
        (fold-right (lambda (slot next)
                      (let ((to (register-of slot)) (from (register old slot)))
                        (cond ((memv slot (cddr thread)) (emit! (vector 'here to next)))
                              ((memv slot known) (if (= to from) next (emit! (vector 'move to from next))))
                              ((or clear? (memv slot wanted)) (emit! (vector 'clear to next)))
                              (else next))))
                    next (iota slots))))
    (define (act event)
      (let* ((match (cadr event)) (threads (map cons (iota (length (cddr event))) (cddr event)))
             (up (filter (lambda (t) (> (car t) (caddr t))) threads))
             (down (filter (lambda (t) (< (car t) (caddr t))) threads))
             (stay (filter (lambda (t) (= (car t) (caddr t))) threads)))
        ;; The order of the threads never changes, so in this order nothing is overwritten that is still needed.
        (define moves
          (fold-right (lambda (t next) (transfer (cdr t) (lambda (slot) (register (car t) slot)) #f next))
                      (emit! (cond ((car event)
                                    (let* ((after (registers-of (cadar event) (cddar event)))
                                           (rest (if constant? (filter (lambda (r) (not (memv r after))) (registers-of matched? places)) '()))
                                           (go (vector 'next (intern (car event)) (length after))))
                                      (if (null? rest) go (vector 'forget rest (emit! go)))))
                                   ((or matched? match) (vector 'found slots))
                                   (else (vector 'failed))))
                      (append (reverse up) down stay)))
        (if match (emit! (vector 'here 0 (transfer match (lambda (slot) (+ slot 1)) #t moves))) moves)))
    (define done '())                    ; (event . reference) ...
    (define (action event)
      (cond ((assoc event done) => cdr)
            (else (let ((r (act event))) (set! done (cons (cons event r) done)) r))))
    ;; ((from . event) ...), without those that are the same as the one before
    (define events
      (let loop ((cuts cuts) (l '()))
        (if (null? cuts) (reverse l)
            (let ((e (event (car cuts)))) (loop (cdr cuts) (if (and (pair? l) (equal? e (cdar l))) l (cons (cons (car cuts) e) l)))))))
    (define (tree l n)
      (if (= n 1) (action (cdar l))
          (let* ((half (quotient n 2)) (above (list-tail l half)) (low (tree l half)))
            (emit! (vector 'below (caar above) low (tree above (- n half)))))))
    ;; Does the byte change nothing?
    (define (nothing? e)
      (and (equal? (car e) (cons before (cons matched? places))) (not (cadr e))
           (equal? (cddr e) (map list places (iota (length places))))))
    (define end (action (event #f)))
    (match events
      (((0 . a) (b . e) (c . d))
       (if (and (= c (+ b 1)) (nothing? a) (nothing? d))
           (vector 'find b (action e) end)
           (vector 'read (tree events 3) end)))
      (_ (let ((first (tree events (length events))))
           (if (eqv? first end) end (vector 'read first end))))))       ; the byte does not matter
  (lambda (key) (make (car key) (cadr key) (cddr key))))

(define (%re-start-keys program)         ; by what is before the first byte
  (map (lambda (before) (list before #f (vector-ref program 1))) (if (vector-ref program 3) '(start other word newline) '(other))))

;; An automaton: #(code starts registers). Its starts are the references to the states of `%re-start-keys'.
;;
;; There can be exponentially many states, so both kinds have a limit: for the size, which is the number
;; of instructions, of the places in all keys, and of registers in use at each `next'. In code, those are the variables
;; that a jump takes along, and what a C compiler needs grows with them.
(define (%re-weight instruction) (if (eq? (vector-ref instruction 0) 'next) (+ 1 (vector-ref instruction 2)) 1))

;; With all states, for a constant pattern: code is a vector, and references are numbers. #f if it
;; would be larger than `most'.
(define (%re-all-states program most)
  (define numbers (make-table))          ; key -> number
  (define waiting '())
  (define code (make-vector 64 #f))
  (define size 0)
  (define weight 0)
  (define registers 0)
  (define (new!)
    (if (= size (vector-length code)) (set! code (vector-grow code (* 2 size))))
    (set! size (+ size 1))
    (- size 1))
  (define (emit! instruction)
    (let ((n (new!)))
      (set! weight (+ weight (%re-weight instruction)))
      (if (memq (vector-ref instruction 0) '(here move clear)) (set! registers (max registers (+ (vector-ref instruction 1) 1))))
      (vector-set! code n instruction)
      n))
  (define (intern key)
    (or (table-ref numbers key #f)
        (let ((n (new!)))
          (set! weight (+ weight (length key)))
          (table-set! numbers key n) (set! waiting (cons key waiting)) n)))
  (define make (%re-state-maker program intern emit! #t))
  (let ((starts (map intern (%re-start-keys program))))
    (let loop ()
      (cond ((> (max weight (vector-length (vector-ref program 0))) most) #f)
            ((null? waiting)
             (let* ((n (max registers (+ (vector-ref program 2) 1)))
                    (starts (map (lambda (start) (emit! (vector 'forget (iota n) start))) starts)))
               (vector (subvector code 0 size) starts n)))
            (else (let ((key (car waiting)))
                    (set! waiting (cdr waiting))
                    (let ((first (make key)))      ; from here on, `code' may be another vector
                      (vector-set! code (table-ref numbers key #f) (if (fixnum? first) (vector-ref code first) first)))
                    (loop)))))))

;; With those that a text needs, made when it does. References are the instructions themselves, and code is
;; the procedure that makes them for a state. When they are too large, we forget them all, and start
;; again: if this happens for each byte, it takes as long as to follow all threads.
;;
;; Several threads can use them at once. To make a state takes the mutex. To go through one that is there does
;; not: its last field changes from #f to instructions that are complete, and either will do.
(define %re-largest 100000)
(define (%re-some-states program)
  (define known (make-table))
  (define size 0)
  (define mutex (new-mutex))
  (define (intern key)
    (or (table-ref known key #f)
        (let ((state (vector 'state key #f)))
          (set! size (+ size (length key)))
          (table-set! known key state)
          state)))
  (define make (%re-state-maker program intern (lambda (instruction) (set! size (+ size (%re-weight instruction))) instruction) #f))
  (define starts (with-mutex mutex (map intern (%re-start-keys program))))
  (define (forget!)                      ; also what the first ones refer to, which is everything
    (table-clear! known)
    (set! size 0)
    (for-each (lambda (state) (vector-set! state 2 #f) (table-set! known (vector-ref state 1) state)) starts))
  (define (first! state)
    (with-mutex mutex
      (if (> size %re-largest) (forget!))
      (table-set! known (vector-ref state 1) state)
      (let ((first (make (vector-ref state 1)))) (vector-set! state 2 first) first)))
  (define slots (vector-ref program 2))
  ;; There are no more threads than instructions `bytes'.
  (define threads (let loop ((n 1) (l (vector->list (vector-ref program 0)))) (if (null? l) n (loop (if (eq? (caar l) 'bytes) (+ n 1) n) (cdr l)))))
  (vector first! starts (+ 1 (* slots (+ threads 1)))))

;;; ---------------------------------------------------------------- The machine

;; The first match, see `%re-result', or #f. byte is #f where it is not needed. All calls are tail calls: so
;; the registers are never seen outside, and if the program is known, they are only variables.
(define (%re-run code at s i byte registers)
  (let ((x (if (fixnum? at) (vector-ref code at) at)))
    (case (vector-ref x 0)
      ((below) (%re-run code (if (< byte (vector-ref x 1)) (vector-ref x 2) (vector-ref x 3)) s i byte registers))
      ((read)
       (if (< i (string-length s))
           (%re-run code (vector-ref x 1) s i (byte-ref s i) registers)
           (%re-run code (vector-ref x 2) s i #f registers)))
      ((next) (%re-run code (vector-ref x 1) s (+ i 1) #f registers))
      ((state) (%re-run code (or (vector-ref x 2) (code x)) s i #f registers))
      ;; `bitwise-or' and as-unknown make a variable of its own for the specializer. So a state always finds the same: each
      ;; register is another variable. Which are the same, or constants, would make a difference to it. Variables
      ;; that are not used any more disappear.
      ((here) (vector-set! registers (vector-ref x 1) (bitwise-or i 0)) (%re-run code (vector-ref x 2) s i #f registers))
      ((move)
       (vector-set! registers (vector-ref x 1) (bitwise-or (vector-ref registers (vector-ref x 2)) 0))
       (%re-run code (vector-ref x 3) s i #f registers))
      ((clear) (vector-set! registers (vector-ref x 1) (as-unknown -1)) (%re-run code (vector-ref x 2) s i #f registers))
      ((forget)
       (for-each (lambda (r) (vector-set! registers r (as-unknown 0))) (vector-ref x 1))
       (%re-run code (vector-ref x 2) s i #f registers))
      ((find)
       (let ((j (%find-byte s (vector-ref x 1) i (string-length s))))
         (if j (%re-run code (vector-ref x 2) s j #f registers)
             (%re-run code (vector-ref x 3) s (string-length s) #f registers))))
      ((found) (%re-result s registers (vector-ref x 1)))
      (else #f))))

;; The first match in s from position i on, or #f.
(define (%re-find automaton s i)
  (define registers (make-vector (vector-ref automaton 2) 0))
  (define (from start)
    (%re-run (vector-ref automaton 0) start s i #f registers))
  (if (not (and (fixnum? i) (<= 0 i (string-length s)))) (error "regexp: no position in the text:" i))
  (let ((starts (vector-ref automaton 1)))
    (cond ((null? (cdr starts)) (from (car starts)))
          ((= i 0) (from (car starts)))
          (else (let ((before (byte-ref s (- i 1))))
                  (cond ((= before 10) (from (cadddr starts)))
                        ((%re-in? before %re-word) (from (caddr starts)))
                        (else (from (cadr starts)))))))))

;; A match: a vector of the text, begin and end of the match, and begin and end of each group.
(define (%re-result s registers slots)
  (define (register n) (vector-ref registers n))
  (case slots
    ((1) (vector s (register 1) (register 0)))
    ((3) (%re-without-missing (as-unknown (vector s (register 1) (register 0) (register 2) (register 3)))))
    ((5) (%re-without-missing (as-unknown (vector s (register 1) (register 0) (register 2) (register 3) (register 4) (register 5)))))
    (else (let ((result (make-vector (+ slots 2) s)))
            (vector-set! result 1 (register 1))
            (vector-set! result 2 (register 0))
            (let loop ((n 2))
              (if (> n slots) (%re-without-missing (as-unknown result))
                  (begin (vector-set! result (+ n 1) (register n)) (loop (+ n 1)))))))))
(define (%re-without-missing m)          ; -1 -> #f. Here, or else there would be code for each case
  (let loop ((n (- (vector-length m) 1)))
    (if (< n 3) m
        (begin (if (< (vector-ref m n) 0) (vector-set! m n #f)) (loop (- n 1))))))

;;; ---------------------------------------------------------------- What programs use

;; A regular expression is a procedure: (rx s i) is the first match in s from position i on, or #f.
;; (regexp pattern option ...) makes one, from a constant when we compile.
(define-macro (regexp pattern . options)
  (define (constant x) (match x ((? string?) x) (('quote y) y) (_ #f)))
  (let* ((p (constant pattern)) (names (map constant options))
         (automaton (and p (every symbol? names) (%re-all-states (%re-program p names) %re-largest-constant))))
    (if automaton `(lambda (s i) (specialized (%re-find ',automaton s i)))
        `(%re-at-run-time ,pattern (list ,@options)))))

;; One that is larger is made at run time, too: as code, it would take long to compile.
(define %re-largest-constant 2500)

(define (%re-program pattern options)
  (for-each (lambda (o) (if (not (memq o '(any-case lines bytes here))) (error "regexp: unknown option:" o))) options)
  (%re-compile (if (string? pattern) (%re-parse pattern (memq 'bytes options)) pattern) options))

(define (%re-at-run-time pattern options)
  (let ((automaton (%re-some-states (%re-program pattern options)))) (lambda (s i) (%re-find automaton s i))))

(define (regexp-search rx s . start) (rx s (if (pair? start) (car start) 0)))

;; Positions in a match: of all of it, or of group n. #f if this group has not taken part.
(define (match-start m . n) (vector-ref m (if (pair? n) (+ 1 (* 2 (car n))) 1)))
(define (match-end m . n) (vector-ref m (if (pair? n) (+ 2 (* 2 (car n))) 2)))
(define (match-text m . n)
  (let* ((i (if (pair? n) (* 2 (car n)) 0)) (start (vector-ref m (+ i 1))))
    (if start (substring (vector-ref m 0) start (vector-ref m (+ i 2))) #f)))

;; (f match value) for one match after the other, each where the last one ends; if it is empty, a
;; character later.
(define (%re-fold f value rx s)
  (let loop ((i 0) (value value))
    (let ((m (rx s i)))
      (if (not m) value
          (let ((end (match-end m)) (value (f m value)))
            (cond ((> end (match-start m)) (loop end value))
                  ((= end (string-length s)) value)
                  (else (loop (%re-next-character s end) value))))))))
(define (%re-next-character s i)
  (let ((i (+ i 1)))
    (if (and (< i (string-length s)) (= (quotient (byte-ref s i) 64) 2)) (%re-next-character s i) i)))

(define (regexp-matches rx s) (reverse (%re-fold cons '() rx s)))

;; The text between the matches
(define (regexp-split rx s)
  (let ((r (%re-fold (lambda (m r) (cons (match-end m) (cons (substring s (car r) (match-start m)) (cdr r)))) (list 0) rx s)))
    (reverse (cons (substring s (car r) (string-length s)) (cdr r)))))

;; s with another text for each match: a string, or what a procedure returns for the match
(define (regexp-replace rx s new)
  (let ((r (%re-fold (lambda (m r)
                       (cons (match-end m)
                             (cons (if (string? new) new (new m)) (cons (substring s (car r) (match-start m)) (cdr r)))))
                     (list 0) rx s)))
    (string-join (reverse (cons (substring s (car r) (string-length s)) (cdr r))) "")))
