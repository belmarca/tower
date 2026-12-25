;; For control.py. Each body gets a `note!' and a `tick' of its own; the value is a list of (value notes). In Tower
;; the bodies are threads; for others, fuzz.py defines `spawn' to run them one after the other. They have nothing in
;; common, so the result is the same.
(define (in-parallel . bodies)
  (define (run body)
    (let ((seen '()) (left 300))
      (let ((value (attempt (lambda ()
                              (body (lambda (x) (set! seen (cons x seen)) x)
                                    (lambda () (set! left (- left 1)) (if (< left 0) (raise 'too-many-steps))))))))
        (list value seen))))
  (join-all (map (lambda (body) (spawn (lambda () (run body)))) bodies)))
(define (join-all l) (if (null? l) '() (let ((x (thread-join (car l)))) (cons x (join-all (cdr l))))))
