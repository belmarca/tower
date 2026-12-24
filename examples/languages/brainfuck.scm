;; Brainfuck: eight instructions, a tape of bytes and a pointer to one of them.
;;
;;     (brainfuck "+++[>+++++<-]>.")
;;
;; is a program, and so is a file that begins with the line #lang brainfuck.

(define-language brainfuck (read read-brainfuck) (run run-brainfuck))

;; The tree of a text:   (add n)  (move n)  (loop i ...)  (out)  (in)
(define (read-brainfuck text)
  (define at 0)
  ;; Runs of + and - (or < and >) become one instruction.
  (define (add-to kind n line l)
    (if (and (pair? l) (eq? (caar l) kind)) (add-to kind (+ n (cadar l)) line (cdr l))
        (cons (note-place! (list kind n) line) l)))
  (define (block)                        ; up to the end of the loop, or of the text
    (if (>= at (string-length text)) '()
        (let* ((c (string-ref text at)) (line (line-at text at)))
          (set! at (+ at 1))
          (case c
            ((#\+) (add-to 'add 1 line (block)))
            ((#\-) (add-to 'add -1 line (block)))
            ((#\>) (add-to 'move 1 line (block)))
            ((#\<) (add-to 'move -1 line (block)))
            ((#\.) (cons (note-place! (list 'out) line) (block)))
            ((#\,) (cons (note-place! (list 'in) line) (block)))
            ((#\[) (let ((body (block))) (cons (note-place! (cons 'loop body) line) (block))))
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
