;; Native code: the commands of the C compiler, for `tower run', for ,compile in the
;; REPL, and for modules (docs/MODULES.md).
;;
;; This compiler contains the whole library, compiled. So to run a program we only
;; compile the program itself, and load it: that takes a fraction of a second, where
;; an executable takes several. Calls to library procedures that were not inlined go
;; through global variables; other than that, the code is the same.

;; ---- The C compiler ---------------------------------------------------------------------------

(define (environment-variable name default)      ; default: also if it is empty
  (let* ((start (string-append name "="))
         (entry (find (lambda (s) (string-prefix? start s)) (string-split (read-file "/proc/self/environ") #\nul)))
         (value (if entry (substring entry (string-length start) (string-length entry)) "")))
    (if (string=? value "") default value)))

;; The same object serves for shared objects and executables. What a module
;; defines is hidden from others, except for its description, `struct module'.
(define (compiler-command)
  (string-append (environment-variable "CC" "gcc") " -std=gnu23 " (environment-variable "OPT" "-O2") " "
                 (environment-variable "CFLAGS" "")
                 " -w -fno-math-errno -fPIC -fno-plt -fvisibility=hidden -ftls-model=initial-exec -DFOR_MODULE"))
(define (include-option)                 ; $top: if we are no longer in the directory where we started
  (string-append (if (string-prefix? "/" library-directory) " -I " " -I \"${top:-.}\"/") (quoted (string-append library-directory "../runtime/c")) " "))

;; Says which program it was: for replay.scm.
(define native-code-hash 0)

;; For the shell: in quotes, and quotes themselves as '\''
(define (quoted s)
  (string-append "'" (string-append* (map (lambda (c) (if (char=? c #\') "'\\''" (string c))) (string->list s))) "'"))

(define (write-c program path linkage)
  (let ((port (open-output-file path)))
    (set! include-source? #t)
    (set! count-tests? (%replay 0 #f #f))
    (generate-c program port linkage)
    (close-output-port port)))

(define (object-files units) (string-append* (map (lambda (u) (string-append " " (quoted (module-file (unit-path u) ".o")))) units)))
(define (link-options units)
  (string-append* (map (lambda (l) (string-append " " l)) (append (append-map unit-links units) (reverse host-links)))))

;; Call f with the name of a new directory, which will be removed; returns its value.
(define (with-temporary-directory f)
  (let* ((directory (symbol->string (%temporary-directory))) (value (f (string-append directory "/"))))
    (%run-command (string-append "rm -r " (quoted directory)))
    value))

;; ---- Loading code into this process ---------------------------------------------------------------

;; Compile the IR to a shared object together with the modules it needs, load it, and
;; run its top-level expressions.
(define (load-native program units) (run-all (native-code program units)))
(define (run-all l) (when (pair? l) ((car l)) (run-all (cdr l))))

;; Modules are loaded only once, unless they have changed: ((path . hash of the interface file) ...)
(define loaded-units '())
(define (unit-version u) (cons (unit-path u) (content-hash (read-file (module-file (unit-path u) ".interface")))))
(define program-units '())               ; names of those that are part of the program, for the debugger
(define (units-to-load units)
  (filter (lambda (u) (not (or (memq (unit-name u) program-units) (member (unit-version u) loaded-units)))) units))

;; The same, but return a list of procedures that run them.
(define (native-code program needed)
  (check-program program)
  (let* ((units (units-to-load needed))
         (result
         (with-temporary-directory
          (lambda (directory)
            (let ((c (string-append directory "module.c")) (so (string-append directory "module.so")))
              (write-c program c (map unit-name units))
              (if count-tests?
                  (set! native-code-hash
                    (string-hash (string-append* (map read-file (cons c (map (lambda (u) (module-file (unit-path u) ".c")) units)))))))
              (if (= 0 (%run-command (string-append (compiler-command) (include-option) "-shared " (quoted c) (object-files units)
                                                    " -o " (quoted so) (link-options units))))
                  (%load-module so)
                  'gcc-failed))))))
    (if (symbol? result) (error "cannot load native code:" result))
    (set! loaded-units (append (map unit-version units) loaded-units))
    result))

;; ---- Compiled modules ---------------------------------------------------------------------------------

;; What we make from dir/name.scm is dir/.tower/name.c, .o and .interface. If TOWER_CACHE
;; is a directory, they are all there, and their names contain a hash of the source.
(define (module-file path extension)
  (let ((cache (environment-variable "TOWER_CACHE" #f)) (name (symbol->string (default-name path))))
    (if cache
        (string-append cache "/" name "-" (number->string (bitwise-and (content-hash (read-file path)) #xFFFFFFFFFFFFFFF)) extension)
        (string-append (directory-of path) ".tower/" name extension))))

;; The first datum of an interface says what the module was made from.
(define (made-from sources)
  (list 'made-from (read-file (string-append library-directory "../build/version")) (compiler-command) sources))

;; The unit from the interface. If that does not exist or something has changed, have
;; the module compiled first.
(define (unit-from-interface path form)
  (or (current-unit path)
      (let ((arguments (append (list "--library" library-directory "--module" path) (cdr (units-in-progress)))))
        ;; A new process, as output must not depend on what this one has done. The parent of the shell is us.
        (if (not (= 0 (%run-command (string-append* (cons "/proc/$PPID/exe" (map (lambda (a) (string-append " " (quoted a))) arguments))))))
            (syntax-error "cannot compile this module" form))
        (or (current-unit path) (error "changed while it was compiled:" path)))))

(define (current-unit path)              ; or #f
  (let ((file (module-file path ".interface")) (directory (directory-of path)))
    (define (hash-of file) (if (file-exists? file) (content-hash (read-file file)) #f))
    (define (place x) (path-from directory (car x)))
    (define (unit-at x) (find-unit (place x) file))
    (and (file-exists? file) (file-exists? (module-file path ".o"))
         (let* ((text (read-file file)) (end (or (string-index text #\newline) 0)) (made (read-from-string (substring text 0 end))))
           (and (pair? made) (list? (car made)) (= (length (car made)) 4)      ; undamaged
                (equal? (car made) (made-from (map (lambda (s) (cons (car s) (hash-of (place s)))) (last (car made)))))
                ;; Only now, when we know that it still uses the same modules
                (let ((unit (interface->unit path (substring text (+ end 1) (string-length text)))))
                  (and (every (lambda (u) (and (file-exists? (place u)) (equal? (unit-hash (unit-at u)) (cdr u)))) (unit-uses unit))
                       (begin (set-unit-uses! unit (map unit-at (unit-uses unit))) unit))))))))

;; tower-compiler --module path other ...: compile it; the others are the modules waiting
;; for this one.
(define (module-compiler report)
  (lambda (path waiting)
    (set! unit-of-file unit-from-interface)
    (or-exit report
      (lambda ()
        (let ((core (expand-core-library)))
          (set! mark-line mark-call)     ; for the profiler
          (set! library-names (cons macro-table user-globals))
          (start-unit! path)
          (let* ((unit (parameterize ((units-in-progress (cons path waiting))) (compile-unit path)))
                 (library (append (if (exact-program?) (add-exact-part core) core) (append-map unit-items (used-units))))
                 (items (optimize-module library (unit-items unit)))
                 (made (with-output-to-string (lambda () (write (made-from sources)))))
                 (interface (string-append made "\n" (interface-text unit)))
                 (program (lower-module library items)))
            (check-program program)
            (compile-module-files path (unit-name unit) program interface)))))))

;; Others may be reading the files or making the same: write to a directory of our own, then
;; rename, the interface last. A failure leaves the old files, which are out of date, as they were.
(define (compile-module-files path name program interface)
  (let* ((base (file-name-of (module-file path ""))) (directory (directory-of (module-file path "")))
         (process (car (string-split (read-file "/proc/self/stat") #\space)))
         (new (string-append directory "new-" process "/")))
    (define (shell . parts)
      (when (not (= 0 (%run-command (string-append* parts))))
        (%run-command (string-append "rm -rf " (quoted new)))
        (error "cannot compile" path)))
    (if (not (= 0 (%run-command (string-append "mkdir -p " (quoted directory) " && rm -rf " (quoted new) " && mkdir " (quoted new)))))
        (error "cannot write the compiled module here; TOWER_CACHE=directory chooses another place:" directory))
    (write-c program (string-append new base ".c") name)
    (write-file (string-append new base ".interface") interface)
    (compile-object new base shell)
    (shell "cd " (quoted new) " && mv -- *.c *.o .. && mv -- *.interface .. && rmdir \"$PWD\"")))

;; In its directory, so that the object does not contain any path. What is hidden becomes
;; local, or else modules linked together could not define the same C names.
(define (compile-object directory file shell)
  (let ((c (quoted (string-append file ".c"))) (o (quoted (string-append file ".o"))))
    (shell "top=$PWD && cd " (quoted directory) " && " (compiler-command) (include-option) "-c -o ./" o " ./" c " && objcopy --localize-hidden ./" o)))

;; ---- tower -s program.scm -o program ---------------------------------------------------------------------

;; An executable from separately compiled modules. In the environment, bin/tower gives us LINK,
;; options, and TOWER, itself: `tower --archive exact' or `plain' says where the library is, with exact
;; numbers or without, after compiling it if necessary. exact?: which one does the program need?
(define (program-linker compile-program exact? report)
  (lambda (path arguments)
    (let ((program (compile path compile-program report)) (units (used-units)))
      (define (shell . parts) (if (not (= 0 (%run-command (string-append* parts)))) (exit 65)))
      (with-temporary-directory
       (lambda (directory)
         (write-c program (string-append directory "program.c") (map unit-name units))
         (compile-object directory "program" shell)
         (shell "library=$(CFLAGS=$LIBRARY_CFLAGS \"$TOWER\" --archive " (if (exact?) "exact" "plain") ") && "
                (compiler-command) " " (quoted (string-append directory "program.o")) (object-files units) " \"$library\" $LINK" (link-options units)
                " -lpthread -lm -o " (quoted (car arguments))))))))

;; ---- tower run program.scm argument ... -----------------------------------------------------

;; What the program defines gets another name if the library has it too (see global-of in
;; modules.scm). Here we cannot do it the other way around, as `separate-names' does: the
;; library is already there.
;;
;; For the debugger, the modules are not compiled separately: all is one program from source, so
;; that its calls can be open (see open-calls?) and all sources are known.
(define from-source? #f)
(define (compile-program path)
  (if (not from-source?) (set! unit-of-file unit-from-interface))
  (let ((core (expand-core-library)))
    (set! names-taken (append (defined-names core) (map car runtime-procedures)))
    (let* ((program (expand-main path)) (units (used-units)) (modules (append-map unit-items units))
           (library (if (exact-program?) (add-exact-part core) core)))
      (cond (from-source?
             (set! program-units (map unit-name units))
             (set! unit-of-file unit-from-interface)     ; for those that are used later
             (compile-module library (then-exit (append modules program))))
            (else (compile-module (append library modules) (then-exit program)))))))

(define (on-start) #f)                  ; called when the program is compiled and loaded

;; A procedure to run the program in a file with some arguments. compile-program:
;; path -> IR. The value of the global variable `name', which programs call to get their
;; arguments, will be the procedure (command-line path arguments).
(define (program-runner compile-program report name command-line)
  (lambda (path arguments)
    (let ((parts (or-exit report (lambda () (native-code (compile path compile-program report) (used-units))))))
      (set-symbol-value! name (lambda () (command-line path arguments)))
      (on-start)
      (run-all parts))))                 ; error-frames knows that the program's stack starts here
