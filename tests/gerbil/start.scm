;; The main program of a gxc made by Tower: start.scm output-directory module.ss ...
;; It translates modules to Scheme, as the first stage of Gerbil's own build does (src/build/build1.ss), without calling Gambit's compiler.
;; What the compiler knows of Gambit's procedures it reads from output-directory/gerbil/builtin.ssxi if that is there.
(define start#main
  (lambda (directory . modules)
    (gerbil-load-expander!)
    (gxc#optimizer-info-init!)
    (let ((builtin (path-expand "gerbil/builtin.ssxi" directory)))
      (if (file-exists? builtin)
          (begin (gxc#read-ssxi! builtin 'gerbil/builtin)
                 (hash-put! (gxc#optimizer-info-ssxi (gxc#current-compile-optimizer-info)) 'gerbil/builtin #t))))
    (for-each (lambda (path)
                (display "... compile ") (display path) (newline) (force-output)
                (gxc#compile-module path (list 'output-dir: directory 'invoke-gsc: #f 'keep-scm: #t 'debug: #f 'optimize: #t)))
              modules)))
