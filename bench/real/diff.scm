;;; The difference of two texts, line by line: the algorithm of Myers in linear space, hunks with context in the format
;;; of `diff -u', and a patch procedure that reads that format, so that the result is checked. Inside changed lines the
;;; words are compared, too.

(import (scheme base) (scheme char) (scheme write) (srfi 1) (srfi 69))

;;; ---- Strings and lines

(define (split-lines text)
  (let ((port (open-input-string text)))
    (let loop ((lines '()))
      (let ((line (read-line port)))
        (if (eof-object? line)
            (reverse lines)
            (loop (cons line lines)))))))

(define (join-lines lines)
  (let ((out (open-output-string)))
    (for-each (lambda (line) (write-string line out) (newline out)) lines)
    (get-output-string out)))

(define (split-words line)
  (let loop ((chars (string->list line)) (word '()) (words '()))
    (define (add) (if (null? word) words (cons (list->string (reverse word)) words)))
    (cond ((null? chars) (reverse (add)))
          ((char-whitespace? (car chars)) (loop (cdr chars) '() (add)))
          (else (loop (cdr chars) (cons (car chars) word) words)))))

;;; ---- Differences of two vectors

;; Equal elements get equal numbers, so that the search compares only numbers.
(define (number-elements a b)
  (let ((table (make-hash-table string=?)) (next 0))
    (define (number element)
      (hash-table-ref table element
                      (lambda ()
                        (set! next (+ next 1))
                        (hash-table-set! table element next)
                        next)))
    (values (vector-map number a) (vector-map number b))))

(define-record-type change                      ; elements from-a ... to-a of a are replaced by from-b ... to-b of b
  (make-change from-a to-a from-b to-b)
  change?
  (from-a change-from-a)
  (to-a change-to-a)
  (from-b change-from-b)
  (to-b change-to-b))

;; The changes that make b out of a, in order.
(define (compare a b)
  (let* ((n (vector-length a)) (m (vector-length b)) (size (+ n m 3))
         (forward (make-vector (* 2 size) 0))
         (backward (make-vector (* 2 size) 0))
         (deleted (make-vector n #f))
         (inserted (make-vector m #f)))
    ;; Calls (k x y u v): a shortest path from (al, bl) to (ah, bh) goes along the diagonal from (x, y) to (u, v).
    (define (middle al ah bl bh k)
      (let* ((n (- ah al)) (m (- bh bl)) (delta (- n m)) (odd (odd? delta)))
        (vector-set! forward (+ size 1) 0)
        (vector-set! backward (+ size 1) 0)
        (let search ((d 0))
          (let ahead ((diagonal (- d)))
            (if (> diagonal d)
                (let back ((diagonal (- d)))
                  (if (> diagonal d)
                      (search (+ d 1))
                      (let* ((x0 (step backward d diagonal)) (y0 (- x0 diagonal)))
                        (let slide ((x x0) (y y0))
                          (if (and (< x n) (< y m) (= (vector-ref a (- ah x 1)) (vector-ref b (- bh y 1))))
                              (slide (+ x 1) (+ y 1))
                              (begin
                                (vector-set! backward (+ size diagonal) x)
                                (let ((other (- delta diagonal)))
                                  (if (and (not odd) (<= (- d) other d)
                                           (>= (+ x (vector-ref forward (+ size other))) n))
                                      (k (- ah x) (- bh y) (- ah x0) (- bh y0))
                                      (back (+ diagonal 2))))))))))
                (let* ((x0 (step forward d diagonal)) (y0 (- x0 diagonal)))
                  (let slide ((x x0) (y y0))
                    (if (and (< x n) (< y m) (= (vector-ref a (+ al x)) (vector-ref b (+ bl y))))
                        (slide (+ x 1) (+ y 1))
                        (begin
                          (vector-set! forward (+ size diagonal) x)
                          (let ((other (- delta diagonal)))
                            (if (and odd (<= (- 1 d) other (- d 1))
                                     (>= (+ x (vector-ref backward (+ size other))) n))
                                (k (+ al x0) (+ bl y0) (+ al x) (+ bl y))
                                (ahead (+ diagonal 2)))))))))))))
    (define (step reached d diagonal)
      (let ((below (vector-ref reached (+ size (- diagonal 1)))) (above (vector-ref reached (+ size diagonal 1))))
        (if (or (= diagonal (- d)) (and (not (= diagonal d)) (< below above)))
            above
            (+ below 1))))
    (define (mark! v from to)
      (do ((i from (+ i 1))) ((>= i to)) (vector-set! v i #t)))
    (define (solve al ah bl bh)
      (cond
       ((and (< al ah) (< bl bh) (= (vector-ref a al) (vector-ref b bl))) (solve (+ al 1) ah (+ bl 1) bh))
       ((and (< al ah) (< bl bh) (= (vector-ref a (- ah 1)) (vector-ref b (- bh 1)))) (solve al (- ah 1) bl (- bh 1)))
       ((= al ah) (mark! inserted bl bh))
       ((= bl bh) (mark! deleted al ah))
       (else
        (middle al ah bl bh
                (lambda (x y u v)
                  (solve al x bl y)
                  (solve u ah v bh))))))
    (solve 0 n 0 m)
    (marks->changes deleted inserted)))

(define (marks->changes deleted inserted)
  (let ((n (vector-length deleted)) (m (vector-length inserted)))
    (define (run-end marks end i)
      (if (and (< i end) (vector-ref marks i)) (run-end marks end (+ i 1)) i))
    (let loop ((i 0) (j 0) (changes '()))
      (let ((i2 (run-end deleted n i)) (j2 (run-end inserted m j)))
        (cond ((or (> i2 i) (> j2 j)) (loop i2 j2 (cons (make-change i i2 j j2) changes)))
              ((and (< i n) (< j m)) (loop (+ i 1) (+ j 1) changes))
              (else (reverse changes)))))))

;;; ---- Hunks

(define context 3)

;; Changes with less than 2 * context lines between them belong together.
(define (group-changes changes)
  (if (null? changes)
      '()
      (let loop ((group (list (car changes))) (rest (cdr changes)) (groups '()))
        (cond ((null? rest) (reverse (cons (reverse group) groups)))
              ((<= (- (change-from-a (car rest)) (change-to-a (car group))) (* 2 context))
               (loop (cons (car rest) group) (cdr rest) groups))
              (else (loop (list (car rest)) (cdr rest) (cons (reverse group) groups)))))))

(define (write-lines prefix lines from to out)
  (do ((i from (+ i 1))) ((>= i to))
    (write-char prefix out)
    (write-string (vector-ref lines i) out)
    (newline out)))

(define (write-hunk group a b out)
  (let* ((first (car group)) (last-change (last group))
         (from-a (max 0 (- (change-from-a first) context)))
         (to-a (min (vector-length a) (+ (change-to-a last-change) context)))
         (from-b (max 0 (- (change-from-b first) context)))
         (to-b (min (vector-length b) (+ (change-to-b last-change) context)))
         (range (lambda (from to)
                  (string-append (number->string (if (= from to) from (+ from 1))) "," (number->string (- to from))))))
    (write-string (string-append "@@ -" (range from-a to-a) " +" (range from-b to-b) " @@\n") out)
    (let loop ((group group) (at from-a))
      (cond ((null? group) (write-lines #\space a at to-a out))
            (else
             (let ((c (car group)))
               (write-lines #\space a at (change-from-a c) out)
               (write-lines #\- a (change-from-a c) (change-to-a c) out)
               (write-lines #\+ b (change-from-b c) (change-to-b c) out)
               (loop (cdr group) (change-to-a c))))))))

(define (diff a b)
  (let-values (((na nb) (number-elements a b))
               ((out) (open-output-string)))
    (for-each (lambda (group) (write-hunk group a b out)) (group-changes (compare na nb)))
    (get-output-string out)))

;;; ---- Patch

(define-record-type patch-error (make-patch-error message line) patch-error? (message patch-error-message) (line patch-error-line))

(define (tail line) (string-copy line 1))

;; The number after "@@ -" minus 1: where the hunk starts.
(define (hunk-start header lines-before)
  (let loop ((i 4) (n 0))
    (let ((digit (digit-value (string-ref header i))))
      (cond (digit (loop (+ i 1) (+ (* 10 n) digit)))
            ((char=? (string-ref header (+ i 1)) #\0) n)
            (else (- n 1))))))

(define (patch lines difference)
  (let loop ((lines lines) (number 0) (commands (split-lines difference)) (result '()))
    (define (check text)
      (unless (and (pair? lines) (string=? (car lines) text))
        (raise (make-patch-error "does not match" number))))
    (if (null? commands)
        (append-reverse result lines)
        (let ((command (car commands)))
          (case (string-ref command 0)
            ((#\@)
             (let skip ((lines lines) (number number) (result result))
               (if (< number (hunk-start command number))
                   (skip (cdr lines) (+ number 1) (cons (car lines) result))
                   (loop lines number (cdr commands) result))))
            ((#\space) (check (tail command)) (loop (cdr lines) (+ number 1) (cdr commands) (cons (car lines) result)))
            ((#\-) (check (tail command)) (loop (cdr lines) (+ number 1) (cdr commands) result))
            ((#\+) (loop lines number (cdr commands) (cons (tail command) result)))
            (else (raise (make-patch-error "strange command" number))))))))

;;; ---- Words within a line: [-old-] {+new+}

(define (word-diff line-a line-b)
  (let ((a (list->vector (split-words line-a))) (b (list->vector (split-words line-b))) (out (open-output-string)))
    (define (put-words open v from to close)
      (when (< from to)
        (write-string open out)
        (do ((i from (+ i 1))) ((= i to))
          (when (> i from) (write-char #\space out))
          (write-string (vector-ref v i) out))
        (write-string close out)
        (write-char #\space out)))
    (let-values (((na nb) (number-elements a b)))
      (let loop ((changes (compare na nb)) (at 0))
        (cond ((null? changes) (put-words "" a at (vector-length a) ""))
              (else
               (let ((c (car changes)))
                 (put-words "" a at (change-from-a c) "")
                 (put-words "[-" a (change-from-a c) (change-to-a c) "-]")
                 (put-words "{+" b (change-from-b c) (change-to-b c) "+}")
                 (loop (cdr changes) (change-to-a c)))))))
    (get-output-string out)))

;;; ---- Texts

(define seed 1234)

(define (random n)
  (set! seed (modulo (* seed 48271) 2147483647))
  (modulo seed n))

(define words '#("let" "the" "value" "of" "x" "be" "one" "more" "than" "that" "return" "if" "not" "zero" "else" "stop"))

(define (random-line)
  (let loop ((k (random 9)) (line ""))
    (if (= k 0)
        line
        (loop (- k 1) (string-append line (if (string=? line "") "" " ") (vector-ref words (random (vector-length words))))))))

(define (random-lines n)
  (let loop ((n n) (lines '()))
    (if (= n 0) lines (loop (- n 1) (cons (random-line) lines)))))

;; Changes one line in so many: removed, replaced, doubled, or new ones before it.
(define (edit lines rarity)
  (let loop ((lines lines) (result '()))
    (cond ((null? lines) (reverse result))
          ((> (random rarity) 0) (loop (cdr lines) (cons (car lines) result)))
          (else
           (case (random 4)
             ((0) (loop (cdr lines) result))
             ((1) (loop (cdr lines) (cons (string-append (car lines) " again") result)))
             ((2) (loop (cdr lines) (cons* (car lines) (car lines) result)))
             (else (loop (cdr lines) (cons (car lines) (append (random-lines (+ 1 (random 5))) result)))))))))

(define (count-lines char difference)
  (count (lambda (line) (char=? (string-ref line 0) char)) (split-lines difference)))

(define (show . things) (for-each display things) (newline))

(define (test size rarity)
  (let* ((old (random-lines size))
         (new (edit old rarity))
         (difference (diff (list->vector old) (list->vector new))))
    (unless (string=? (join-lines (patch old difference)) (join-lines new))
      (error "the patch gives another text"))
    (show size " lines, one of " rarity " changed: " (count-lines #\@ difference) " hunks, "
          (count-lines #\- difference) " lines less, " (count-lines #\+ difference) " lines more")
    (let ((words (fold (lambda (a b sum) (+ sum (string-length (word-diff a b)))) 0 old new)))
      (show "  by words: " words " characters"))
    (guard (e ((patch-error? e) (show "  the other way: " (patch-error-message e) " in line " (patch-error-line e))))
      (patch new difference)
      (show "  the other way it is right, too"))))

(test 20000 50)
(test 10000 10)
(test 5000 3)
(test 300 1)
(display (diff '#("a" "b" "c" "d" "e" "f" "g" "h" "i" "j" "k" "l") '#("a" "b" "x" "d" "e" "f" "g" "h" "i" "j" "l" "m")))
(show (word-diff "let the value of x be one more" "let the old value of y be one"))
