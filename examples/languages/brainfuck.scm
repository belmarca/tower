;; Brainfuck: eight instructions, a tape of bytes and a pointer to one of them.
;;
;; (read-brainfuck text) makes a tree of it:   (add n)  (move n)  (loop i ...)  (out)  (in)

(define (read-brainfuck text)
  (define at 0)
  ;; Runs of + and - (or < and >) become one instruction.
  (define (add-to kind n l)
    (if (and (pair? l) (eq? (caar l) kind)) (cons (list kind (+ n (cadar l))) (cdr l)) (cons (list kind n) l)))
  (define (block)                        ; up to the end of the loop, or of the text
    (if (>= at (string-length text)) '()
        (let ((c (string-ref text at)))
          (set! at (+ at 1))
          (case c
            ((#\+) (add-to 'add 1 (block)))
            ((#\-) (add-to 'add -1 (block)))
            ((#\>) (add-to 'move 1 (block)))
            ((#\<) (add-to 'move -1 (block)))
            ((#\.) (cons '(out) (block)))
            ((#\,) (cons '(in) (block)))
            ((#\[) (let ((body (block))) (cons (cons 'loop body) (block))))
            ((#\]) '())
            (else (block))))))
  (block))

;; Do the instructions with the pointer at p; returns the new pointer.
(define (run-instructions l tape p)
  (match l
    (() p)
    ((('move n) . rest) (run-instructions rest tape (+ p n)))
    ((('add n) . rest)
     (byte-set! tape p (bitwise-and (+ (byte-ref tape p) n) 255))
     (run-instructions rest tape p))
    ((('out) . rest) (write-byte (byte-ref tape p)) (run-instructions rest tape p))
    ((('in) . rest)
     (let ((c (read-byte))) (byte-set! tape p (if (eof-object? c) 0 c)))
     (run-instructions rest tape p))
    ((('loop . body) . rest)
     (run-instructions rest tape
       (let loop ((p p))
         (if (= (byte-ref tape p) 0) p (loop (run-instructions body tape p))))))))

(define (run-brainfuck program)
  (run-instructions program (make-string 30000 0) 0))
