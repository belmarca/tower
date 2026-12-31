;; In place of start.scm: Gerbil's command `gxrun', which runs a compiled module, without the expander. bootstrap.sh compiles this with the modules of a server.
(define start#main
  (lambda arguments
    (apply gerbil/tools/gxrun#main arguments)))
