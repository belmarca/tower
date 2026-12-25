;;; tables.scm -- hash tables with any objects as keys.
;;;
;;; Those with eq? serve equal? and write, for circular data, and the front end. What else (srfi 69) needs,
;;; other hash codes and deletions, is in lib/srfi/69.sld: each `tower run' reads this file.
;;;
;;; `entries' is [key0 value0 code0 key1 value1 code1 ...] in the order of insertion, with -1 as the
;;; code of a key that was deleted; so what a program prints of a table never depends on addresses. `index' is an open addressing
;;; table of fixnums that contain
;;;
;;;     the hash code of a key, 31 bits | its place in entries, 29 bits         or -1: free
;;;
;;; So keys are only compared if they have the same code, and to make a larger index
;;; no key has to be looked at.
;;;
;;; **Addresses.** Some objects have nothing to hash but their address, and the garbage collector
;;; moves them. Bit 0 of a hash code says that it depends on an address. The last element
;;; of the index is the number of collections, (%gc-count), when all such keys had their places,
;;; or #f if there are none. If there has been a collection since, or there is one during the search,
;;; whoever looks for such a key goes through all entries, and makes a new index for the next
;;; one. So this ends, however many collections there are.
;;;
;;; **Threads.** Several can look things up in a table at once: a new index takes the place of
;;; the old one in one step when it is complete, and the entries stay where they are. Who changes a
;;; table must be alone with it, as with other data: use a mutex. Without one an answer may be
;;; wrong, but every search ends, after one round at the latest.

(define-record dictionary
  index entries
  used                                  ; first free place in entries
  holes                                 ; how many keys there have been replaced by %hole: they were deleted
  hash                                  ; key -> its code, even, or odd if that depends on an address
  same?                                 ; the equivalence of the keys
  words?                                ; is `hash' that of eq? for fixnums and symbols? Then we do not call it for them
  note)                                 ; for those who build on this

(define %hole '(deleted))

;; Half of the index is free: there is room for size / 2 keys.
(define (%new-index size) (let ((index (make-vector (+ size 1) -1))) (vector-set! index size #f) index))
(define (%new-entries size) (make-vector (* 3 (quotient size 2)) #f))
(define (make-dictionary-for hash same? words? note)
  (make-dictionary (%new-index 8) (%new-entries 8) 0 0 hash same? words? note))
(define (dictionary-count t) (- (quotient (dictionary-used t) 3) (dictionary-holes t)))

;;; ---------------------------------------------------------------- Hash codes

;; Bits 1 to 30 are the code; the index uses the lowest of them. First the high bits of n come down, then those of
;; the product. Without either, regular keys such as multiples of 16 or of 2^30 need up to 100 steps for a search
;; and not 1.5: found by trying 16 families of keys.
(define (%code n)
  (let ((n (%shift-right (%wrap* (%fxxor n (%shift-right n 32)) 880753656798294137) 30)))
    (%fxand (%fxxor n (%shift-right n 12)) 2147483646)))

;; Of a fixnum or symbol. That of a symbol is not that of the string.
(define-macro (%word-hash x) `(%code (if (fixnum? ,x) ,x (%fxxor (symbol-hash ,x) 1))))
(define-macro (%simple? x) `(if (fixnum? ,x) #t (symbol? ,x)))

;; An address is a fixnum when its tag has been cleared (docs/VALUES.md, rule 2).
(define-macro (%address-code x) `(%fxor (%code (%fxand ,x -1)) 1))
;; The code of a key whose code is known to depend on an address
(define-macro (%code-again hash x) `(if (eq? ,hash %eq-hash) (%address-code ,x) (,hash ,x)))

;; For eq?
(define (%eq-hash x)
  (cond ((pair? x) (%address-code x))
        ((%simple? x) (%word-hash x))
        ((char? x) (%code (- -1 (char->integer x))))
        ((if (flonum? x) #t (if (null? x) #t (boolean? x))) (%code (%hash x)))
        (else (%address-code x))))

;;; ---------------------------------------------------------------- Search

(define (%word-place w) (%fxand w 536870911))
(define (%word-code w) (%shift-right w 29))
(define (%make-word h at) (%fxor (%shift-left h 29) at))
(define (%index-mask index) (%wrap- (vector-length index) 2))
(define (%index-start h mask) (%fxand (%shift-right h 1) mask))

;; These two are what each search does; so they are written with macros, where other procedures would do.
(define-macro (%code-of t k)
  `(if (if (%simple? ,k) (dictionary-words? ,t) #f) (%word-hash ,k) ((dictionary-hash ,t) ,k)))
(define (dictionary-code t k) (%code-of t k))

;; The place in the entries of t of the key k, of code h, or a negative number.
(define-macro (%search index t k h)
  `(let* ((entries (dictionary-entries ,t)) (mask (%index-mask ,index)) (start (%index-start ,h mask)))
     (let loop ((i start))
       (let ((w (vector-ref ,index i)))
         (if (if (eq? (%word-code w) ,h)
                 (let ((key (vector-ref entries (%word-place w))))
                   (if (eq? key ,k) #t (if (eq? key %hole) #f ((dictionary-same? ,t) key ,k))))
                 #f)
             (%word-place w)
             (if (%fx< w 0)
                 -1
                 (let ((i (%fxand (%wrap+ i 1) mask))) (if (eq? i start) -1 (loop i)))))))))
(define (dictionary-find t k h)
  (if (eq? (%fxand h 1) 0)
      (let ((index (dictionary-index t))) (%search index t k h))
      (%find-moving t k h)))

(define (%collections index) (vector-ref index (- (vector-length index) 1)))
(define (%find-moving t k h)
  (let ((index (dictionary-index t)))
    (cond ((not (%collections index)) -1)
          ((eq? (%collections index) (%gc-count))
           (let ((at (%search index t k h)))
             (cond ((>= at 0) at)
                   ;; Not there, if h and the index are from after the last collection.
                   ((if (eq? h (let ((hash (dictionary-hash t))) (%code-again hash k))) (eq? (%collections index) (%gc-count)) #f) -1)
                   (else (%find-moved t k)))))
          (else (%find-moved t k)))))
;; Make a new index for the next search. This one looks through the entries, which is right whatever moves.
(define (%find-moved t k)
  (let ((entries (dictionary-entries t)) (used (dictionary-used t)))
    (if (not (eq? (%collections (dictionary-index t)) (%gc-count)))
        (set-dictionary-index! t (%index-of entries used (- (vector-length (dictionary-index t)) 1) (dictionary-hash t))))
    (let loop ((at 0))
      (cond ((>= at used) -1)
            ((let ((key (vector-ref entries at)))
               (if (eq? key k) #t (if (eq? key %hole) #f ((dictionary-same? t) key k))))
             at)
            (else (loop (+ at 3)))))))

;;; ---------------------------------------------------------------- Changes

;; Half of the index is free, so there is a place.
(define-macro (%place! index mask h at)
  `(let ((mask ,mask))
     (let loop ((i (%index-start ,h mask)))
       (if (%fx< (vector-ref ,index i) 0)
           (vector-set! ,index i (%make-word ,h ,at))
           (loop (%fxand (%wrap+ i 1) mask))))))

(define (%index-of entries used size hash)
  (let ((index (%new-index size)) (mask (- size 1)) (collections (%gc-count)))          ; before we look at any address
    (let next ((at 0))
      (if (%fx< at used)
          (let ((h (vector-ref entries (%wrap+ at 2))))
            (cond ((%fx< h 0))          ; a hole
                  ((eq? (%fxand h 1) 0) (%place! index mask h at))
                  (else
                   (let* ((k (vector-ref entries at)) (h (%code-again hash k)))
                     (vector-set! index size collections)
                     (%place! index mask h at))))
            (next (%wrap+ at 3)))
          index))))

;; The entries are full: leave out the holes, and take a size of which at most half is used then.
(define (%make-room! t)
  (let* ((old (dictionary-entries t)) (used (dictionary-used t)) (needed (* 4 (dictionary-count t)))
         (size (let fit ((size 8)) (if (> needed size) (fit (* 2 size)) size)))
         (entries (%new-entries size)))
    (if (> (vector-length entries) 536870912) (error "too many keys in a table"))
    (let ((to (if (eq? (dictionary-holes t) 0)
                  (begin (vector-copy! entries 0 old 0 used) used)
                  (let loop ((from 0) (to 0))
                    (cond ((>= from used) to)
                          ((%fx< (vector-ref old (+ from 2)) 0) (loop (+ from 3) to))
                          (else
                           (vector-set! entries to (vector-ref old from))
                           (vector-set! entries (+ to 1) (vector-ref old (+ from 1)))
                           (vector-set! entries (+ to 2) (vector-ref old (+ from 2)))
                           (loop (+ from 3) (+ to 3))))))))
      (set-dictionary-index! t (%index-of entries to size (dictionary-hash t)))
      (set-dictionary-entries! t entries)
      (set-dictionary-used! t to)
      (set-dictionary-holes! t 0))))

;; Add a key known to be absent.
(define (dictionary-add! t k h v)
  (if (>= (dictionary-used t) (vector-length (dictionary-entries t))) (%make-room! t))
  (let ((at (dictionary-used t)) (entries (dictionary-entries t)) (index (dictionary-index t)))
    (vector-set! entries at k)
    (vector-set! entries (+ at 1) v)
    (vector-set! entries (+ at 2) h)
    (if (eq? (%fxand h 1) 0)
        (%place! index (%index-mask index) h at)
        ;; Its address may have changed since h was computed. If the others have moved too, the index is
        ;; no longer good for any of them: no number of collections is -1.
        (let ((collections (%gc-count)) (last (- (vector-length index) 1)))
          (let* ((hash (dictionary-hash t)) (h (%code-again hash k))) (%place! index (%index-mask index) h at))
          (if (not (eq? (vector-ref index last) collections))
              (vector-set! index last (if (vector-ref index last) -1 collections)))))
    (set-dictionary-used! t (+ at 3))))

(define (dictionary-set! t k v)
  (let* ((h (%code-of t k)) (at (dictionary-find t k h)))
    (if (%fx>= at 0)
        (vector-set! (dictionary-entries t) (+ at 1) v)
        (dictionary-add! t k h v))))

(define (dictionary-ref t k default)
  (let ((at (dictionary-find t k (%code-of t k))))
    (if (%fx>= at 0) (vector-ref (dictionary-entries t) (%wrap+ at 1)) default)))

;;; ---------------------------------------------------------------- Identities

(define (make-identities) (make-dictionary-for %eq-hash (lambda (a b) (eq? a b)) #t #f))
(define (identity-ref t x default) (dictionary-ref t x default))
(define (identity-set! t x value) (dictionary-set! t x value))
