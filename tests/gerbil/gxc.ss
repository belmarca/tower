;; The command `gxc' of Gerbil, as gxi.ss, for tests that compile a module; the machine code is that of gsc.sh.
(import :gerbil/expander :gerbil/compiler)
(def (set-lang! lang)                     ; of main.ss, for the prelude of files that name none
  (current-expander-module-prelude
    (make-prelude-context (import-module (if (symbol? lang) (string->symbol (string-append ":" (symbol->string lang))) lang)))))
(include "gxc-main.ss")
(apply gxc-main (cddr (command-line)))
