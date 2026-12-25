;;; SRFI 152: strings. The searches are loops over the characters; what is found is copied at once.

(define-library (srfi 152)
  (export
    string? string-null? string-every string-any
    make-string string string-tabulate string-unfold string-unfold-right
    string->vector string->list vector->string list->string reverse-list->string
    string-length string-ref substring string-copy string-take string-take-right string-drop string-drop-right
    string-pad string-pad-right string-trim string-trim-right string-trim-both string-replace
    string=? string-ci=? string<? string-ci<? string>? string-ci>? string<=? string-ci<=? string>=? string-ci>=?
    string-prefix-length string-suffix-length string-prefix? string-suffix?
    string-index string-index-right string-skip string-skip-right string-contains string-contains-right
    string-take-while string-take-while-right string-drop-while string-drop-while-right string-break string-span
    string-append string-concatenate string-concatenate-reverse string-join
    string-fold string-fold-right (rename map-strings string-map) string-for-each string-count string-filter string-remove
    string-replicate string-segment string-split
    read-string write-string string-set! string-fill! string-copy!)
  (import (scheme base) (scheme char) (only (tower core) %with-range))
  (begin

    ;; The part of s that `range', the rest of the arguments, tells: (f start end)
    (define (with-part who range s f) (%with-range who range (string-length s) f))
    ;; The parts of two strings: (f start1 end1 start2 end2)
    (define (with-parts who range a b f)
      (with-part who range a
        (lambda (start1 end1)
          (with-part who (if (and (pair? range) (pair? (cdr range))) (cddr range) '()) b
            (lambda (start2 end2) (f start1 end1 start2 end2))))))
    (define (option l i default)
      (cond ((null? l) default) ((= i 0) (car l)) (else (option (cdr l) (- i 1) default))))

    ;; ---- Search. The first place from `start' on, or the last before `end', whose character is ok; #f if none

    (define (first-place ok? s start end)
      (let loop ((i start)) (cond ((>= i end) #f) ((ok? (string-ref s i)) i) (else (loop (+ i 1))))))
    (define (last-place ok? s start end)
      (let loop ((i (- end 1))) (cond ((< i start) #f) ((ok? (string-ref s i)) i) (else (loop (- i 1))))))
    ;; How far what is ok goes: the first place behind it, and from the right the place where it starts.
    (define (end-of ok? s start end) (or (first-place (lambda (c) (not (ok? c))) s start end) end))
    (define (start-of ok? s start end)
      (let ((i (last-place (lambda (c) (not (ok? c))) s start end))) (if i (+ i 1) start)))

    (define (string-index s ok? . range)
      (with-part 'string-index range s (lambda (start end) (first-place ok? s start end))))
    (define (string-index-right s ok? . range)
      (with-part 'string-index-right range s (lambda (start end) (last-place ok? s start end))))
    (define (string-skip s ok? . range)
      (with-part 'string-skip range s (lambda (start end) (first-place (lambda (c) (not (ok? c))) s start end))))
    (define (string-skip-right s ok? . range)
      (with-part 'string-skip-right range s (lambda (start end) (last-place (lambda (c) (not (ok? c))) s start end))))

    (define (string-null? s) (= (string-length s) 0))
    (define (string-every ok? s . range)
      (with-part 'string-every range s
        (lambda (start end)
          (let loop ((i start) (last #t)) (if (= i end) last (let ((x (ok? (string-ref s i)))) (and x (loop (+ i 1) x))))))))
    (define (string-any ok? s . range)
      (with-part 'string-any range s
        (lambda (start end) (let loop ((i start)) (if (= i end) #f (or (ok? (string-ref s i)) (loop (+ i 1))))))))

    ;; ---- Constructors

    (define (string-tabulate f n)
      (let ((s (make-string n #\space)))
        (let loop ((i 0)) (if (= i n) s (begin (string-set! s i (f i)) (loop (+ i 1)))))))
    ;; The string of the characters and strings of a list
    (define (join parts)
      (if (every-char? parts)
          (list->string parts)
          (string-concatenate (map (lambda (x) (if (char? x) (string x) x)) parts))))
    (define (every-char? l) (or (null? l) (and (char? (car l)) (every-char? (cdr l)))))
    (define (string-unfold stop? f next seed . options)
      (let loop ((seed seed) (parts (if (pair? options) (list (car options)) '())))
        (if (stop? seed)
            (join (reverse (if (and (pair? options) (pair? (cdr options))) (cons ((cadr options) seed) parts) parts)))
            (loop (next seed) (cons (f seed) parts)))))
    (define (string-unfold-right stop? f next seed . options)
      (let loop ((seed seed) (parts (if (pair? options) (list (car options)) '())))
        (if (stop? seed)
            (join (if (and (pair? options) (pair? (cdr options))) (cons ((cadr options) seed) parts) parts))
            (loop (next seed) (cons (f seed) parts)))))
    (define (reverse-list->string l) (list->string (reverse l)))

    ;; ---- Parts

    (define (string-take s n) (substring s 0 n))
    (define (string-drop s n) (string-copy s n))
    (define (string-take-right s n) (string-copy s (- (string-length s) n)))
    (define (string-drop-right s n) (substring s 0 (- (string-length s) n)))
    (define (string-pad s n . options)
      (with-part 'string-pad (if (pair? options) (cdr options) '()) s
        (lambda (start end)
          (if (<= n (- end start))
              (substring s (- end n) end)
              (let ((new (make-string n (option options 0 #\space))))
                (string-copy! new (- n (- end start)) s start end)
                new)))))
    (define (string-pad-right s n . options)
      (with-part 'string-pad-right (if (pair? options) (cdr options) '()) s
        (lambda (start end)
          (if (<= n (- end start))
              (substring s start (+ start n))
              (let ((new (make-string n (option options 0 #\space))))
                (string-copy! new 0 s start end)
                new)))))
    (define (trim s options left? right?)
      (let ((ok? (option options 0 char-whitespace?)))
        (with-part 'string-trim (if (pair? options) (cdr options) '()) s
          (lambda (start end)
            (let ((start (if left? (end-of ok? s start end) start)))
              (substring s start (if right? (start-of ok? s start end) end)))))))
    (define (string-trim s . options) (trim s options #t #f))
    (define (string-trim-right s . options) (trim s options #f #t))
    (define (string-trim-both s . options) (trim s options #t #t))

    (define (string-take-while s ok? . range)
      (with-part 'string-take-while range s (lambda (start end) (substring s start (end-of ok? s start end)))))
    (define (string-drop-while s ok? . range)
      (with-part 'string-drop-while range s (lambda (start end) (substring s (end-of ok? s start end) end))))
    (define (string-take-while-right s ok? . range)
      (with-part 'string-take-while-right range s (lambda (start end) (substring s (start-of ok? s start end) end))))
    (define (string-drop-while-right s ok? . range)
      (with-part 'string-drop-while-right range s (lambda (start end) (substring s start (start-of ok? s start end)))))
    (define (string-span s ok? . range)
      (with-part 'string-span range s
        (lambda (start end) (let ((i (end-of ok? s start end))) (values (substring s start i) (substring s i end))))))
    (define (string-break s ok? . range)
      (with-part 'string-break range s
        (lambda (start end) (let ((i (or (first-place ok? s start end) end))) (values (substring s start i) (substring s i end))))))

    (define (string-replace a b start1 end1 . range)
      (with-part 'string-replace (list start1 end1) a
        (lambda (start1 end1)
          (with-part 'string-replace range b
            (lambda (start2 end2)
              (let* ((n (string-length a)) (behind (+ start1 (- end2 start2))) (new (make-string (+ behind (- n end1)) #\space)))
                (string-copy! new 0 a 0 start1)
                (string-copy! new start1 b start2 end2)
                (string-copy! new behind a end1 n)
                new))))))

    ;; ---- Two strings

    ;; How many characters are the same from start1 and start2 on, or before end1 and end2, at most n
    (define (same-from a start1 b start2 n)
      (let loop ((i 0))
        (if (and (< i n) (char=? (string-ref a (+ start1 i)) (string-ref b (+ start2 i)))) (loop (+ i 1)) i)))
    (define (same-before a end1 b end2 n)
      (let loop ((i 0))
        (if (and (< i n) (char=? (string-ref a (- end1 i 1)) (string-ref b (- end2 i 1)))) (loop (+ i 1)) i)))
    (define (string-prefix-length a b . range)
      (with-parts 'string-prefix-length range a b
        (lambda (start1 end1 start2 end2) (same-from a start1 b start2 (min (- end1 start1) (- end2 start2))))))
    (define (string-suffix-length a b . range)
      (with-parts 'string-suffix-length range a b
        (lambda (start1 end1 start2 end2) (same-before a end1 b end2 (min (- end1 start1) (- end2 start2))))))
    (define (string-prefix? a b . range)
      (with-parts 'string-prefix? range a b
        (lambda (start1 end1 start2 end2)
          (let ((n (- end1 start1))) (and (<= n (- end2 start2)) (= n (same-from a start1 b start2 n)))))))
    (define (string-suffix? a b . range)
      (with-parts 'string-suffix? range a b
        (lambda (start1 end1 start2 end2)
          (let ((n (- end1 start1))) (and (<= n (- end2 start2)) (= n (same-before a end1 b end2 n)))))))

    ;; The first place in start1 ... last of a where the n characters of b from start2 on are
    (define (find-first a start1 last b start2 n)
      (if (= n 0)
          start1
          (let ((c (string-ref b start2)))
            (let loop ((i start1))
              (cond ((> i last) #f)
                    ((and (char=? (string-ref a i) c) (= n (same-from a i b start2 n))) i)
                    (else (loop (+ i 1))))))))
    (define (string-contains a b . range)
      (with-parts 'string-contains range a b
        (lambda (start1 end1 start2 end2)
          (let ((n (- end2 start2))) (find-first a start1 (- end1 n) b start2 n)))))
    (define (string-contains-right a b . range)
      (with-parts 'string-contains-right range a b
        (lambda (start1 end1 start2 end2)
          (let ((n (- end2 start2)))
            (let loop ((i (- end1 n)))
              (cond ((< i start1) #f) ((= n (same-from a i b start2 n)) i) (else (loop (- i 1)))))))))

    ;; ---- Many strings

    (define (string-concatenate l) (apply string-append l))
    (define (string-concatenate-reverse l . options)
      (string-concatenate
        (reverse (if (pair? options) (cons (substring (car options) 0 (option options 1 (string-length (car options)))) l) l))))
    (define (string-join l . options)
      (let ((delimiter (option options 0 " ")) (grammar (option options 1 'infix)))
        (define (before l) (if (null? l) '() (cons delimiter (cons (car l) (before (cdr l))))))
        (define (after l) (if (null? l) '() (cons (car l) (cons delimiter (after (cdr l))))))
        (case grammar
          ((infix strict-infix)
           (cond ((pair? l) (string-concatenate (cons (car l) (before (cdr l)))))
                 ((eq? grammar 'infix) "")
                 (else (error "string-join: no strings, and the grammar is strict-infix"))))
          ((prefix) (string-concatenate (before l)))
          ((suffix) (string-concatenate (after l)))
          (else (error "string-join: no such grammar:" grammar)))))

    ;; ---- Folds and others

    (define (string-fold f acc s . range)
      (with-part 'string-fold range s
        (lambda (start end)
          (let loop ((i start) (acc acc)) (if (= i end) acc (loop (+ i 1) (f (string-ref s i) acc)))))))
    (define (string-fold-right f acc s . range)
      (with-part 'string-fold-right range s
        (lambda (start end)
          (let loop ((i (- end 1)) (acc acc)) (if (< i start) acc (loop (- i 1) (f (string-ref s i) acc)))))))
    ;; Unlike that of (scheme base), f may return a string.
    (define (map-strings f s . more)
      (if (null? more)
          (let ((n (string-length s)))
            (let loop ((i 0) (parts '())) (if (= i n) (join (reverse parts)) (loop (+ i 1) (cons (f (string-ref s i)) parts)))))
          (join (apply map f (string->list s) (map string->list more)))))
    (define (string-count s ok? . range)
      (with-part 'string-count range s
        (lambda (start end)
          (let loop ((i start) (n 0)) (if (= i end) n (loop (+ i 1) (if (ok? (string-ref s i)) (+ n 1) n)))))))
    (define (string-filter ok? s . range)
      (with-part 'string-filter range s
        (lambda (start end)
          (let loop ((i (- end 1)) (l '()))
            (if (< i start)
                (list->string l)
                (let ((c (string-ref s i))) (loop (- i 1) (if (ok? c) (cons c l) l))))))))
    (define (string-remove ok? s . range) (apply string-filter (lambda (c) (not (ok? c))) s range))

    ;; ---- Repeat and split

    (define (string-replicate s from to . range)
      (with-part 'string-replicate range s
        (lambda (start end)
          (let ((n (- to from)) (part (- end start)))
            (cond ((< n 0) (error "string-replicate: from is greater than to:" from to))
                  ((= n 0) "")
                  ((= part 0) (error "string-replicate: nothing to repeat"))
                  (else
                   (let ((new (make-string n #\space)))
                     (let loop ((at 0) (i (+ start (floor-remainder from part))))        ; the first piece may start inside
                       (if (= at n)
                           new
                           (let ((size (min (- end i) (- n at))))
                             (string-copy! new at s i (+ i size))
                             (loop (+ at size) start)))))))))))
    (define (string-segment s k)
      (if (not (and (exact-integer? k) (> k 0))) (error "string-segment: not a length:" k))
      (let ((n (string-length s)))
        (let loop ((i (* k (quotient (+ n (- k 1)) k))) (l '()))
          (if (= i 0) l (loop (- i k) (cons (substring s (- i k) (min i n)) l))))))

    ;; The empty string has no words: with all grammars but strict-infix, where it is an error.
    (define (string-split s delimiter . options)
      (let ((grammar (option options 0 'infix)) (limit (option options 1 #f)) (size (string-length delimiter)))
        (if (not (memq grammar '(infix strict-infix prefix suffix))) (error "string-split: no such grammar:" grammar))
        (if (not (or (not limit) (and (exact-integer? limit) (>= limit 0)))) (error "string-split: not a limit:" limit))
        (with-part 'string-split (if (and (pair? options) (pair? (cdr options))) (cddr options) '()) s
          (lambda (start end)
            ;; The words from i on; `left' more splits are allowed, or any number if it is #f.
            (define (words i left)
              (let ((at (cond ((eqv? left 0) #f)
                              ((> size 0) (find-first s i (- end size) delimiter 0 size))
                              ((< (+ i 1) end) (+ i 1))
                              (else #f))))
                (cond ((not at) (list (substring s i end)))
                      ((and (eq? grammar 'suffix) (> size 0) (= (+ at size) end)) (list (substring s i at)))
                      (else (cons (substring s i at) (words (+ at size) (and left (- left 1))))))))
            (cond ((< start end)
                   (words (if (and (eq? grammar 'prefix) (> size 0) (<= size (- end start)) (= size (same-from s start delimiter 0 size)))
                              (+ start size)
                              start)
                          limit))
                  ((eq? grammar 'strict-infix) (error "string-split: an empty string, and the grammar is strict-infix"))
                  (else '()))))))))
