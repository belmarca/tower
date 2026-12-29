;;; Programs that need more memory than there is: tests/wasm/run.sh
(define (grow l n) (grow (cons (make-vector 100000 n) l) (+ n 1)))
(display (try (lambda () (make-vector 134000000 0) (make-vector 134000000 0) 'made) condition->string)) (newline) (flush-output stdout)
(display (try (lambda () (let ((a (make-vector 134000000 0)) (b (make-vector 134000000 0))) (make-vector 100000000 0) 'made)) condition->string)) (newline) (flush-output stdout)
(display (+ 1 (try (lambda () (define (d n) (+ 1 (d n))) (d 1)) (lambda (c) (display (condition->string c)) (newline) 41)))) (newline) (flush-output stdout)
(display (try (lambda () (grow '() 0)) condition->string)) (newline) (flush-output stdout)
(display "still here") (newline) (flush-output stdout)
