(define loads 0)
(load "loaded.so")
(load "loaded.so")
(display (list loads (loaded-twice 21))) (newline)
;; What the program defines again of (gambit), a module that is loaded later sees, as in Gambit
(set! reverse! (lambda (l) l))
(load "assigned.so")
(display (backwards)) (newline)
