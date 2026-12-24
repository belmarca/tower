;; Loaded by repl.in: what is in one file shares the static variables of C.
(host-declare (c "static int counter = 10;"))
(define-host (count!) int (c "++counter"))
(define-host (count) int (c "(counter)"))
(print "loaded " (count))
