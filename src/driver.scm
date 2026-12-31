;; The command line of the compilers: src/main.scm and src/r7rs-main.scm.

;; The library's macros are part of the compiler. This macro turns each
;; (define-macro (name . params) body ...) of the files that lib/all.scm includes into
;; code that registers the macro when the compiler starts, as a compiled procedure.
(define-macro (library-macros directory)
  (define (forms file) (read-from-string (read-file (string-append directory file))))
  (cons 'begin
        (append-map
         (lambda (inclusion)
           (map (lambda (form) `(register-macro! ',(caadr form) (lambda ,(cdadr form) . ,(cddr form))))
                (filter (lambda (form) (if (pair? form) (eq? (car form) 'define-macro) #f)) (forms (cadr inclusion)))))
         (append (forms "all.scm") '((include "low.scm"))))))
(library-macros "lib/")

(export-library)

(define (usage)
  (write-string "usage: tower program.scm [-o program.c] [--library dir/] [--ir] [--source] [--explain] [--strict] [--safe] [--small] [--gambit]\n" stderr)
  (exit 64))

;; Mistakes in the program get a message, and if one of its macros has failed, the frames of
;; that; only our own mistakes get a backtrace.
(define (or-exit report f)
  (with-handler
   (lambda (c)
     (if (and (condition? c) (memq (condition-kind c) '(error read file syntax)))
         (begin (report c) (show-frames (filter of-program? (call/cc error-frames)) stderr) (exit 65))
         (raise c)))
   f))

(define (of-program? frame) (and (frame-position frame) (not (%frame-from? frame '("src/" "lib/")))))

(define (compile path compile-file report)
  (let ((program (or-exit report (lambda () (compile-file path)))))
    (check-program program)
    (if (not (environment-variable "TOWER_IR_AGAIN")) program
        (let ((again (read-ir (open-input-string (let ((port (open-output-string))) (write-ir program port) (get-output-string port)))))) (check-program again) again))))

(define (library-compiler compile-library)     ; f: -> IR
  (lambda (path rest)
    (let ((program (compile-library)) (port (open-output-file path)))
      (generate-c program port)
      (close-output-port port)
      (write-file (string-append path ".leaves")     ; for `program-linker'
                  (with-output-to-string (lambda () (write (leaves-for-programs (remove low? (cddr program))))))))))

;; --to STAGE program.scm [-o file]: what there is after this stage of `stage' in src/compile.scm, without the library: as the executable gets it.
(define (stage-writer compile-program report)
  (lambda (wanted arguments)
    (define name (find (lambda (s) (string=? (symbol->string s) wanted)) (append stages '(segments))))
    (define path (and (pair? arguments) (car arguments)))
    (define file (match arguments ((_ "-o" file) file) (_ #f)))
    (define (write-and-exit x)
      (let ((port (if file (or-exit report (lambda () (open-output-file file))) stdout)))
        (if (not (eq? name 'segments)) (write-data (stage->data name x) port)
            (begin
              (set! cut-done (lambda (label segments) (write-segments label segments port) segments))
              (generate-c x (open-output-string) '())))
        (close-output-port port)
        (exit 0)))
    (if (not (and name path (or file (null? (cdr arguments))))) (begin (write-string "usage: --to core|optimized|lowered|ir|segments program.scm [-o file]\n" stderr) (exit 64)))
    (set! for-executable? #t)
    (set! stage (lambda (s x rest) (if (and (eq? s name) (not (eq? s 'ir))) (write-and-exit x) (rest x))))
    (write-and-exit (compile path compile-program report))))

;; compile-file: path -> IR; report: writes the message of a condition to stderr;
;; start-repl: gets the files to load first; commands: ((option . f) ...), where f
;; gets the path of a program and its arguments
(define less-code? #f)                   ; --small: one switch, with a meaning for each back end (docs/BACKENDS.md)
(define (before-command) (void))         ; the options are known, and nothing is compiled yet: src/compiler.scm
(define (main compile-file report start-repl commands arguments)
  (if (environment-variable "TOWER_CHECK_TYPES") (set! check-types? #t))       ; improve.scm
  (choose-collector!)
  (set! always-safe? #f)
  (set! always-safe? #f)
  (let loop ((l arguments) (input #f) (output #f) (ir? #f))
    (cond ((null? l)
           (if (not input) (usage))
           (if less-code? (if wasm? (use-small-code!) (compact!)))
           ;; --backtraces: modules find theirs in their own data.
           (if (or (not wasm?) wasm-with-modules? wasm-side-module) (set! wasm-debug #f)
               (if (wasm-debug-apart?) (add-runtime-procedure! '%wasm-debug-load 0)))
           (let* ((program (compile input compile-file report))
                  (port (if (and output (not native-module?)) (or-exit report (lambda () (open-output-file output))) stdout)))
             (cond (ir? (write-ir program port))
                   (wasm? (set! wasm-output-name (or output "program")) (wasm-generate program port) (or-exit report (lambda () (js-write-file output))))
                   (native-module? (if (not output) (usage))
                                   (or-exit report (lambda () (write-loadable-module program output))))
                   (js-target? (js-writer program port))
                   (else (generate-c program port)))
             (if (not native-module?) (close-output-port port))))
          ((and (string=? (car l) "-o") (pair? (cdr l)))
           (if (and native-module? (string-suffix? ".o" (cadr l))) (set! native-object? #t))      ; after --loadable-module
           (loop (cddr l) input (cadr l) ir?))
          ((and (string=? (car l) "--library") (pair? (cdr l)))
           (set! library-directory (cadr l)) (loop (cddr l) input output ir?))
          ((string=? (car l) "--repl") (before-command) (set! always-safe? #t) (start-repl (cdr l)))
          ((and (assoc (car l) commands) (pair? (cdr l)))
           (before-command)
           (if (string=? (car l) "--debug") (set! always-safe? #t))
           ((cdr (assoc (car l) commands)) (cadr l) (cddr l)))
          ((string=? (car l) "--wasm") (set! wasm? #t) (set! host-target 'wasm) (loop (cdr l) input output ir?))
          ((and (string=? (car l) "--cold") (pair? (cdr l))) (set! wasm-cold-names (cadr l))    ; docs/SIDE-MODULES.md
           (set! keep-procedures? #t)
           (add-runtime-procedure! '%wasm-cold-load 2) (loop (cddr l) input output ir?))
          ((string=? (car l) "--cold-digest-name") (set! wasm-cold-digest-name? #t) (loop (cdr l) input output ir?))
          ((string=? (car l) "--cold-record") (set! wasm-cold-record? #t) (set! keep-procedures? #t) (loop (cdr l) input output ir?))
          ((and (string=? (car l) "--backtraces") (pair? (cdr l)))
           (set! wasm-debug (cond ((assoc (cadr l) '(("full" . inline) ("separate" . file) ("none" . none))) => cdr) (else (usage)))) (loop (cddr l) input output ir?))
          ((and (string=? (car l) "--native-abi") (pair? (cdr l))) (set! native-abi (cadr l)) (loop (cddr l) input output ir?))
          ((member (car l) '("--gambit-object" "--eval-object"))
           (set! native-module? #t) (set! native-object? #t)
           (set! object-part (if (string=? (car l) "--gambit-object") 'gambit 'eval)) (loop (cdr l) input output ir?))
          ((string=? (car l) "--module-object")
           (if (null? (cdr l)) (usage))
           (set! module-objects (append module-objects (list (cadr l)))) (loop (cddr l) input output ir?))
          ((string=? (car l) "--loadable-module") (set! native-module? #t) (loop (cdr l) input output ir?))   ; -o file.so; R7RS only
          ((string=? (car l) "--with-modules") (set! wasm-with-modules? #t) (loop (cdr l) input output ir?))           ; docs/SIDE-MODULES.md
          ((and (string=? (car l) "--base") (pair? (cdr l))) (set! wasm-side-module (cadr l)) (loop (cddr l) input output ir?))    ; a module for it; R7RS only
          ((string=? (car l) "--no-function-names") (set! wasm-function-names? #f) (loop (cdr l) input output ir?))
          ((string=? (car l) "--short-backtraces") (set! short-backtraces? #t) (loop (cdr l) input output ir?))
          ((and (string=? (car l) "--keep") (pair? (cdr l)))      ; a file of names, one on each line
           (set! names-to-keep (map string->symbol (remove (lambda (s) (string=? s "")) (map string-trim (string-split (read-file (cadr l)) #\newline)))))
           (loop (cddr l) input output ir?))
          ((and (string=? (car l) "--js") js-writer)
           (set! js-target? #t)          ; these are in lib/low.scm for the other targets
           (for-each (lambda (p) (apply add-runtime-procedure! p))
                     '((string=? 2) (string-hash 1) (string-copy! 5) (%find-byte 4)
                       ;; exact numbers: lib/js-integers.scm has the rest
                       (%integer+ 2) (%integer- 2) (%integer* 2) (%integer-quotient 2) (%integer-remainder 2) (%compare-integers 2)
                       (%integer-gcd 2) (%integer-shift 2) (%integer-bits 3) (%bit-count 1) (%integer-length 1) (%trailing-zeros 1)
                       (%integer-power 2) (%integer-sqrt 1) (%power-modulo 3) (%integer->string 2) (%text->integer 4) (%digit-bits 1)))
           (loop (cdr l) input output ir?))
          ((string=? (car l) "--ir") (loop (cdr l) input output #t))
          ((string=? (car l) "--steps") (set! steps? #t) (set! always-safe? #t) (for-each (lambda (p) (apply add-runtime-procedure! p)) step-procedures)
           (loop (cdr l) input output ir?))
          ((string=? (car l) "--replay-build") (set! count-tests? #t) (loop (cdr l) input output ir?))
          ((string=? (car l) "--explain") (set! spec-explain? #t) (loop (cdr l) input output ir?))
          ((string=? (car l) "--r7rs") (set! compiler-language 'r7rs-strict) (loop (cdr l) input output ir?))    ; pure R7RS; only for the compiler for R7RS
          ((string=? (car l) "--gambit") (set! compiler-language 'r7rs-gambit) (loop (cdr l) input output ir?))   ; only the compiler for R7RS
          ((string=? (car l) "--no-eval") (set! no-eval? #t) (loop (cdr l) input output ir?))   ; only the compiler for R7RS
          ((string=? (car l) "--strict") (set! strict? #t) (loop (cdr l) input output ir?))
          ((string=? (car l) "--small") (set! less-code? #t) (loop (cdr l) input output ir?))      ; docs/BACKENDS.md
          ((string=? (car l) "--safe") (set! always-safe? #t) (loop (cdr l) input output ir?))
          ((string=? (car l) "--source") (set! include-source? #t) (loop (cdr l) input output ir?))
          (else (loop (cdr l) (car l) output ir?)))))

;; Output must not depend on what the system running us has already generated.
(set! %gensym-count 0)
