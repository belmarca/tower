;; vectors.scm: the vectors of numbers other than bytes and flonums (#s8, #u16, #s32, #u64, #f32), read while the program is compiled.
;; Each question is (show n datum), as in read.scm: vectors.txt holds Gambit's answers.

(define (show n x)
  (write n) (display " ") (write x) (newline))

(define (try thunk) (with-exception-catcher (lambda (e) 'error) thunk))

(show 188 (try (lambda () #s8(-1 2))))
(show 189 (try (lambda () #u16(1 65535))))
(show 190 (try (lambda () #s32(-5))))
(show 191 (try (lambda () #u64(7))))
(show 192 (try (lambda () #f32(1.5))))
(show 193 (try (lambda () (list (u64vector-ref '#u64(0 18446744073709551615) 1) (s64vector->list '#s64(-9223372036854775808 -1))))))
(show 194 (try (lambda () (let ((v '#u16(1 2 3))) (list (##subtype '#s8()) (u16vector-ref v 2) (u16vector-length v) v)))))
