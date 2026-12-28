;; vectors.scm: the vectors that Tower does not read yet (#s8, #u16, #s32, #u64, #f32), moved out of read.scm.
;; Each question is (show n datum), as in read.scm. Only run.py --all asks these: vectors.txt holds Gambit's answers.

(define (show n x)
  (write n) (display " ") (write x) (newline))

(define (try thunk) (with-exception-catcher (lambda (e) 'error) thunk))

(show 188 (try (lambda () #s8(-1 2))))
(show 189 (try (lambda () #u16(1 65535))))
(show 190 (try (lambda () #s32(-5))))
(show 191 (try (lambda () #u64(7))))
(show 192 (try (lambda () #f32(1.5))))
