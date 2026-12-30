;;; The requests of gxc.js to the resident compiler, one a line on the standard input, each a list: (info "path") says what a module is called and
;;; imports, (compile "path" "outdir") compiles it. A reply is one line that begins with @; all else on the standard output is the compiler's talk.
(extern namespace: #f gxc#compile-module gx#import-module gx#current-compilation-target gx#current-expander-compiling?
        gx#expander-context-id gx#module-context? gx#module-context-path gx#module-context-import
        gx#module-import? gx#module-import-source gx#module-export? gx#module-export-context gx#import-set? gx#import-set-source start#begin-module!)

(def (import-module path reload?)
  (parameterize ((gx#current-compilation-target 'js) (gx#current-expander-compiling? #t))
    (gx#import-module path reload?)))

;; the files that a module imports
(def (module-imports ctx path)
  (def (import-context in)
    (cond
     ((gx#module-context? in) in)
     ((gx#module-import? in) (import-context (gx#module-import-source in)))
     ((gx#module-export? in) (import-context (gx#module-export-context in)))
     ((gx#import-set? in) (import-context (gx#import-set-source in)))
     (else #f)))
  (let lp ((rest (gx#module-context-import ctx)) (paths []))
    (if (pair? rest)
      (let* ((ctx (import-context (car rest)))
             (from (and ctx (gx#module-context-path ctx)))
             (from (if (pair? from) (last from) from)))         ; a module in a module
        (if (and (string? from) (not (equal? from path)) (not (member from paths)))
          (lp (cdr rest) (cons from paths))
          (lp (cdr rest) paths)))
      (reverse paths))))

(def (reply . x) (newline) (display "@") (for-each write x) (newline) (force-output))

(def expanded #f)

(def (request form)
  (case (car form)
    ((info)
     (when (caddr form)          ; expanded anew: what is named now stays when it is compiled
       (start#begin-module! (cadr form))
       (set! expanded (cadr form)))
     (let* ((path (cadr form))
            (ctx (import-module path (caddr form))))
       (reply 'ok (cons (symbol->string (gx#expander-context-id ctx)) (module-imports ctx path)))))
    ((compile)
     (unless (equal? (cadr form) expanded) (start#begin-module! (cadr form)))
     (set! expanded #f)
     (parameterize ((gx#current-compilation-target 'js) (gx#current-expander-compiling? #t))
       (gxc#compile-module (cadr form) [target: 'js output-dir: (caddr form) keep-scm: #t optimize: #t generate-ssxi: #t invoke-gsc: #f]))
     (reply 'ok '()))))

(let loop ()
  (let (line (read-line))
    (unless (eof-object? line)
      (with-catch
       (lambda (e) (reply 'error (call-with-output-string (lambda (port) (display-exception e port)))))
       (lambda () (request (read (open-input-string line)))))
      (loop))))
