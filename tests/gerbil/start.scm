;; The main program of a gxc made by Tower: start.scm output-directory module.ss ...
;; It translates modules to Scheme, as the first stage of Gerbil's own build does (src/build/build1.ss), without calling Gambit's compiler.
(define start#main
  (lambda (directory . modules)
    (gerbil-load-expander!)
    (for-each (lambda (path) (gxc#compile-module path (list 'output-dir: directory 'invoke-gsc: #f 'keep-scm: #t 'debug: #f 'optimize: #t 'generate-ssxi: #t)))
              modules)))
