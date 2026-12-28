;; The main program of a Gerbil made by Tower: start.scm script ...
;; It runs a script of Gerbil, as `boot-gxi script' does: src/build/build1.ss is one, and compiles all of Gerbil.
(define start#main
  (lambda (script . arguments)
    (gerbil-load-expander!)
    (eval '(define-alias ##begin begin))   ; as in src/gerbil/boot/gerbil-boot.scm
    (load script)))
