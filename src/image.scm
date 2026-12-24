;; Static data: turns the constants of a program into words of memory, laid out
;; as in docs/VALUES.md. Shared by all back ends with that layout.
;;
;; The image is a sequence of words, each one of:
;;   (raw high low)        64 bits, as two 32-bit halves
;;   (pointer index tag)   the address of word `index` of the image, plus tag
;;   (code label)          the code address of a procedure
;;
;; A second image can hold the pairs and vectors that nobody will ever change, so that the
;; garbage collector need not look at them. What they contain of symbols, strings, and numbers
;; is in the first one, `main'. A pointer to one of its words is (constant-pointer index tag).

(define-record image words size symbols strings closures statics main)

(define (new-image statics)
  (let ((t (make-table)))
    (for-each (lambda (s) (table-set! t (car s) (cdr s))) statics)
    (make-image (make-vector 1024 #f) 0 (make-table) (make-table) (make-table) t #f)))
(define (new-constant-image main) (let ((img (new-image '()))) (set-image-main! img main) img))
(define (image-pointer img index tag) (list (if (image-main img) 'constant-pointer 'pointer) index tag))

;; Reserve n words; returns the index of the first.
(define (image-allocate! img n)
  (let* ((start (image-size img)) (end (+ start n)))
    (let grow ()
      (if (> end (vector-length (image-words img)))
          (begin (set-image-words! img (vector-grow (image-words img) (* 2 (vector-length (image-words img)))))
                 (grow))))
    (set-image-size! img end)
    start))
(define (image-put! img i w) (vector-set! (image-words img) i w))

(define (raw high low) (list 'raw high low))
(define (header-word kind count)
  (raw (shift-right count 16) (bitwise-or (shift-left (bitwise-and count 65535) 16) (shift-left kind 8) 13)))
(define (constant-word byte) (raw 0 byte))
(define (fixnum-word n) (raw (bitwise-and (shift-right n 29) #xFFFFFFFF) (shift-left (bitwise-and n #x1FFFFFFF) 3)))

(define false-word (constant-word #x05))
(define true-word (constant-word #x15))
(define nil-word (constant-word #x25))
(define void-word (constant-word #x35))
(define eof-word (constant-word #x45))
(define unbound-word (constant-word #x55))

;; The word representing any constant, adding what it points to to the image.
(define (image-constant! img d)
  (cond ((pair? d) (image-list! img d))
        ((vector? d) (image-vector! img 2 (vector->list d)))
        (else (image-atom! (or (image-main img) img) d))))
(define (image-atom! img d)
  (cond ((fixnum? d) (fixnum-word d))
        ((eq? d #f) false-word)
        ((eq? d #t) true-word)
        ((null? d) nil-word)
        ((eq? d (void)) void-word)
        ((eq? d (eof-object)) eof-word)
        ((char? d) (raw (shift-right (char->integer d) 24)
                        (bitwise-or (shift-left (bitwise-and (char->integer d) #xFFFFFF) 8) #x85)))
        ((flonum? d) (flonum-word img d))
        ((symbol? d) (image-symbol! img d))
        ((string? d) (image-string! img d))
        ((or (bignum? d) (ratio? d)) (image-number! img d))
        (else (error "cannot put this in static data" d))))

(define (image-object! img kind words)   ; words: a list; may only be called with finished words
  (let ((start (image-allocate! img (+ 1 (length words)))))
    (image-put! img start (header-word kind (length words)))
    (let loop ((i (+ start 1)) (l words))
      (if (pair? l) (begin (image-put! img i (car l)) (loop (+ i 1) (cdr l)))))
    (image-pointer img start 2)))

(define (image-vector! img kind elements)
  (image-object! img kind (map (lambda (e) (image-constant! img e)) elements)))

(define (image-list! img d)              ; iterative along the list
  (let ((first (image-allocate! img 2)))
    (let loop ((at first) (d d))
      (image-put! img at (image-constant! img (car d)))
      (if (pair? (cdr d))
          (let ((next (image-allocate! img 2)))
            (image-put! img (+ at 1) (image-pointer img next 1))
            (loop next (cdr d)))
          (image-put! img (+ at 1) (image-constant! img (cdr d)))))
    (image-pointer img first 1)))

(define (image-string! img s)
  (or (table-ref (image-strings img) s #f)
      (let* ((n (string-length s)) (words (quotient (+ n 7) 8)) (start (image-allocate! img (+ 1 words)))
             (result (list 'pointer start 2)))
        (define (half i)                 ; 4 bytes, little endian
          (let loop ((k 3) (acc 0))
            (if (< k 0) acc
                (loop (- k 1) (+ (* acc 256) (if (< (+ i k) n) (byte-ref s (+ i k)) 0))))))
        (image-put! img start (header-word 16 n))
        (let loop ((w 0))
          (if (< w words)
              (begin (image-put! img (+ start 1 w) (raw (half (+ (* 8 w) 4)) (half (* 8 w)))) (loop (+ w 1)))))
        (table-set! (image-strings img) s result)
        result)))

;; [header][value][name][hash]
(define (image-symbol! img s)
  (or (table-ref (image-symbols img) s #f)
      (let* ((start (image-allocate! img 4)) (result (list 'pointer start 2)))
        (table-set! (image-symbols img) s result)
        (image-put! img start (header-word 4 3))
        (image-put! img (+ start 1)
                    (let ((label (table-ref (image-statics img) s #f)))
                      (if label (image-closure! img label) unbound-word)))
        (image-put! img (+ start 2) (image-string! img (symbol-name s)))
        (image-put! img (+ start 3) (fixnum-word (symbol-hash s)))
        result)))

;; The closure of a procedure without free variables.
(define (image-closure! img label)
  (or (table-ref (image-closures img) label #f)
      (let ((c (image-object! img 1 (list (list 'code label)))))
        (table-set! (image-closures img) label c)
        c)))

;; Integers of any size, and ratios: see docs/NUMBERS.md.
(define (image-number! img d)
  (if (ratio? d)
      (image-vector! img 7 (list (%numerator d) (%denominator d)))
      (image-object! img (if (%negative-bignum? d) 19 18)
                     (map (lambda (i) (fixnum-word (%digit-ref d i))) (iota (%digit-count d))))))

;; Doubles whose exponent can serve as tag fit in a word, others get a box.
(define (flonum-word img d)
  (let* ((high (flonum-high d)) (low (flonum-low d)) (top (bitwise-and (shift-right high 28) 7)))
    (if (memq top '(0 3 4))
        (let ((high (+ high #x30000000)))
          (raw (bitwise-or (bitwise-and (shift-left high 4) #xFFFFFFFF) (shift-right low 28))
               (bitwise-or (bitwise-and (shift-left low 4) #xFFFFFFFF) (shift-right high 28))))
        (image-object! img 17 (list (raw high low))))))
