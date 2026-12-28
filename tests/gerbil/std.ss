;; Gerbil's library, for bootstrap.sh: prints the modules that build-spec.ss names, or compiles those in MODULES, in this order.
;; Only Scheme is made: gsc is `true'. The options for gcc are of no use then, and we do not ask for them.
(import :gerbil/compiler :std/build-config)
(def (include-gambit-sharp) [])
(def (cppflags . _) "")
(def (ldflags . _) "")
(def (append-options . l) (apply string-append l))
(def (enable-shared?) #f)
(include "build-spec.ss")

(def (compile-one module)
  (compile-module (string-append module ".ss")
                  [output-dir: (path-expand "lib" (getenv "GERBIL_BUILD_PREFIX")) debug: #f optimize: #t gsc-options: []]))
(def modules (getenv "MODULES" #f))
(if modules
  (for-each (lambda (module) (displayln module) (force-output) (compile-one module)) (string-split modules #\space))
  (for-each (lambda (x)
              (cond ((string? x) (displayln "module " x))
                    ((memq (car x) '(gxc: ssi:)) (displayln "module " (cadr x)))))    ; the others are files to copy
            (build-spec)))
