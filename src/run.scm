;; Native code: the commands of the C compiler, for `tower run', for ,compile in the
;; REPL, and for modules (docs/MODULES.md).
;;
;; This compiler contains the whole library, compiled. So to run a program we only
;; compile the program itself, and load it: that takes a fraction of a second, where
;; an executable takes several. Calls to library procedures that were not inlined go
;; through global variables; other than that, the code is the same.

;; ---- The C compiler ---------------------------------------------------------------------------

(define (setting name default)           ; from the environment; default: also if it is empty
  (let ((value (environment-variable name)))
    (if (or (not value) (string=? value "")) default value)))

;; The same object serves for shared objects and executables. What a module
;; defines is hidden from others, except for its description, `struct module'.
(define (compiler-command)
  (string-append (setting "CC" "gcc") " -std=gnu23 " (setting "OPT" "-O2") " "
                 (setting "CFLAGS" "")
                 " -w -fno-math-errno -fPIC -fno-plt -fvisibility=hidden -ftls-model=initial-exec -DFOR_MODULE"))
(define (runtime-directory) (string-append library-directory "../runtime/c"))
(define (include-option) (string-append " -I " (quoted (runtime-directory)) " "))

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

(define (object-files paths) (string-append* (map (lambda (p) (string-append " " (quoted (module-file p ".o")))) paths)))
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
(define (unit-version u) (cons (unit-path u) (table-ref interfaces-read (module-file (unit-path u) ".interface") #f)))
(define interfaces-read (make-table))    ; file -> hash of what it says, without the sources, as we have read it
(define program-units '())               ; names of those that are part of the program, for the debugger
(define (units-to-load units)
  (filter (lambda (u) (not (or (memq (unit-name u) program-units) (member (unit-version u) loaded-units)))) units))

;; The same, but return a list of procedures that run them.
(define (native-code program needed)
  (check-program program)
  (let* ((units (units-to-load needed))
         (result (with-temporary-directory
                  (lambda (directory)
                    (let ((file (string-append directory "module")))
                      (if (= 0 (shared-object program units file)) (load-shared (string-append file ".so")) (error "cannot load native code: gcc failed")))))))
    (set! loaded-units (append (map unit-version units) loaded-units))
    result))
(define (shared-object program units file)               ; file.c, then file.so; the exit status of gcc
  (write-c program (string-append file ".c") (map unit-name units))
  (if count-tests?
      (set! native-code-hash
        (string-hash (string-append* (map read-file (cons (string-append file ".c") (map (lambda (u) (module-file (unit-path u) ".c")) units)))))))
  (%run-command (string-append (compiler-command) (include-option) "-shared -Wl,-z,pack-relative-relocs " (quoted (string-append file ".c")) (object-files (map unit-path units))
                               " -o " (quoted (string-append file ".so")) (link-options units))))
(define (load-shared file)
  (let ((result (%load-module file)))
    (if (symbol? result) (error "cannot load native code:" result) result)))

;; ---- Compiled modules ---------------------------------------------------------------------------------

;; What we make from dir/name.scm is dir/.tower/name.c, .o and .interface. If TOWER_CACHE
;; is a directory, they are all there, and their names contain a hash of the source.
(define (module-file path extension)
  (let ((cache (setting "TOWER_CACHE" #f)) (name (symbol->string (default-name path))))
    (if cache
        (string-append cache "/" name "-" (number->string (bitwise-and (content-hash (read-file path)) #xFFFFFFFFFFFFFFF)) extension)
        (string-append (directory-of path) ".tower/" name extension))))

;; The first datum of an interface says what the module was made from, and what the object is that goes
;; with it: files are replaced one at a time, perhaps by several compilers. sources: ((file hash data-hash) ...)
(define (made-from sources object)
  (list 'made-from (read-file (string-append library-directory "../build/version"))
        (if (relative-options? (compiler-command)) (cons (compiler-command) (setting "PWD" "")) (compiler-command))
        sources object))
(define (relative-options? command)      ; -Idirectory, which means something else in another place
  (any (lambda (w) (and (string-prefix? "-I" w) (not (string-prefix? "-I/" w)))) (string-split command #\space)))
(define (hash-of file) (if (file-exists? file) (content-hash (read-file file)) #f))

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
  (let* ((file (module-file path ".interface")) (text (unchanged-since path ".interface" ".o")))
    (define (place x) (path-from (directory-of path) (car x)))
    (define (unit-at x) (find-unit (place x) file))
    (and text
         ;; Only now, when we know that it still uses the same modules. If one of them is waiting for
         ;; this one, compile it: that tells where. The unit comes after those it uses, and only if it is current,
         ;; as it has variables: their numbers are in our C, which must not depend on what was compiled before.
         (let* ((data (read-exactly text)) (uses (cdr (assq 'uses data))))
           (and (every (lambda (u) (and (file-exists? (place u)) (not (member (place u) (units-in-progress))) (equal? (unit-hash (unit-at u)) (cdr u)))) uses)
                (interface->unit path (content-hash text) data (map unit-at uses)))))))

;; What does the file with this extension, made when we compiled path, say after its first line? #f if anything
;; has changed since. object: the extension of what was made with it; #f if that is not needed.
(define (unchanged-since path extension object)
  (define (same? source)
    (let* ((file (if (string-prefix? "/" (car source)) (car source) (path-from (directory-of path) (car source)))) (text (if (file-exists? file) (read-file file) "")))
      (or (equal? (content-hash text) (cadr source)) (and (caddr source) (equal? (data-hash text) (caddr source))))))
  (let ((file (module-file path extension)))
    (and (file-exists? file)
         (let* ((text (read-file file)) (end (or (string-index text #\newline) 0)) (made (read-from-string (substring text 0 end))))
           (and (pair? made) (list? (car made)) (= (length (car made)) 5)      ; undamaged
                (equal? (car made) (made-from (list-ref (car made) 3) (if object (hash-of (module-file path object)) (last (car made)))))
                (every same? (list-ref (car made) 3))
                (let ((rest (substring text (+ end 1) (string-length text))))
                  (table-set! interfaces-read file (content-hash (string-append (number->string (last (car made))) " " rest)))
                  rest))))))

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
                 (items (optimize-module library (unit-items unit) (optional-in-unit unit)))
                 (program (lower-module library items)))
            (check-program program)
            (compile-module-files path (unit-name unit) program (interface-text unit))))))))

(define (compile-module-files path name program interface)
  (or (make-files path ".interface" ".o" interface
        (lambda (new base shell)
          (write-c program (string-append new base ".c") name)
          (compile-object new base shell)))
      (error "cannot write the compiled module here; TOWER_CACHE=directory chooses another place:" (directory-of (module-file path "")))))

;; Make files next to those of path: (f directory base-name shell) writes them, and returns the names of the
;; headers used. Others may be reading the old ones or making the same: so f gets a directory of our own,
;; and then they are renamed. (Headers are recorded with their full names, however path was given.) Last comes the file that says what they were made from, then `text'. object:
;; the extension of what it goes with. A failure leaves the old files, which are out of date, as they
;; were. Returns #f if we cannot write there.
(define (make-files path last-extension object text f)
  (let* ((base (file-name-of (module-file path ""))) (directory (directory-of (module-file path "")))
         (process (car (string-split (read-file "/proc/self/stat") #\space)))
         (new (string-append directory "new-" process "/")) (last (string-append base last-extension)))
    (define (shell . parts)
      (when (not (= 0 (%run-command (string-append* parts))))
        (%run-command (string-append "rm -rf " (quoted new)))
        (error "cannot compile" path)))
    (and (= 0 (%run-command (string-append "{ mkdir -p " (quoted directory) " && rm -rf " (quoted new) " && mkdir " (quoted new) "; } 2>/dev/null")))
         (let* ((headers (f new base shell)) (object (hash-of (string-append new base object)))
                (entries (map (lambda (h) (list (if (string-prefix? "/" (car h)) (car h) (string-append (setting "PWD" "") "/" (car h))) (cdr h) #f)) headers))
                (made (made-from (append entries sources) object)))
           (shell "cd " (quoted new) " && mv -- " (quoted base) ".* ..")
           (write-file (string-append new last) (string-append (with-output-to-string (lambda () (write made))) "\n" text))
           (shell "cd " (quoted new) " && mv -- " (quoted last) " .. && rmdir \"$PWD\"")
           #t))))

;; Compile file.c in this directory, whose name does not get into the object. What is hidden becomes
;; local, or else modules linked together could not define the same C names. Returns ((header . hash) ...),
;; without those of the system; #f for the hash if one may have changed since gcc has read it.
(define (compile-object directory file shell)
  (define (name extension) (quoted (string-append directory file extension)))
  (shell (compiler-command) (include-option) "-ffile-prefix-map=" (quoted directory) "= -MMD -MF " (name ".d") " -c -o " (name ".o") " " (name ".c")
         " && objcopy --localize-hidden " (name ".o"))
  (let* ((ours (list (string-append directory file ".c") (string-append (runtime-directory) "/")))
         (used (filter (lambda (h) (not (any (lambda (o) (string-prefix? o h)) ours)))
                       (dependencies (read-file (string-append directory file ".d")))))
         (list-of-them (string-append* (map (lambda (h) (string-append " " (quoted h))) used)))
         (old? (or (null? used) (= 0 (%run-command (string-append "[ -z \"$(find" list-of-them " -newer " (name ".c") ")\" ]"))))))
    (shell "rm " (name ".d"))
    (map (lambda (h) (cons h (and old? (hash-of h)))) used)))

;; The files in a rule for make written by gcc, without its target. A \ protects a space or ends a line; $ is $$.
(define (dependencies rule)
  (let loop ((l (string->list rule)) (word '()) (words '()))
    (define (words-now) (if (null? word) words (cons (list->string (reverse word)) words)))
    (cond ((null? l) (cdr (reverse (words-now))))
          ((memv (car l) '(#\space #\newline)) (loop (cdr l) '() (words-now)))
          ((and (memv (car l) '(#\\ #\$)) (pair? (cdr l)))
           (if (char=? (cadr l) #\newline) (loop (cdr l) word words) (loop (cddr l) (cons (cadr l) word) words)))
          (else (loop (cdr l) (cons (car l) word) words)))))

;; ---- The main program ------------------------------------------------------------------------------------

;; What we make of it is kept like a module: for `tower run' name.run.so, with its modules in it, and for
;; `tower -s' the object name.main.o. The file name.run, or name.main, says what it was made from, and then
;; (path exact? (module . hash of its interface file) ...); the path is that of the main file as it was given, since
;; backtraces show it. If nothing has changed we need not even expand the library.
;;
;; Not kept: a program that got warnings, as they should appear each time; one that uses host code, as we do not
;; know what files that depends on; R7RS programs, whose files are not noted; and if we cannot write there.
(define (cached-program path extension object modules-object)      ; that list without the path, or #f
  (define (unchanged? module)
    (let ((unit (path-from (directory-of path) (car module))))
      (and (file-exists? unit) (unchanged-since unit ".interface" modules-object)
           (equal? (table-ref interfaces-read (module-file unit ".interface") #f) (cdr module)))))
  (let* ((text (unchanged-since path extension object)) (l (and text (car (read-from-string text)))))
    (and l (string=? (car l) path) (every unchanged? (cddr l)) (cdr l))))

(define (keep-program path extension object exact? units f)     ; f: see make-files. #f if it is not kept
  (define (entry u) (cons (relative-path (directory-of path) (unit-path u)) (cdr (unit-version u))))
  (and (pair? sources) (not warnings?) (not (host-code-used?)) (string=? (link-options units) "")
       (make-files path extension object (with-output-to-string (lambda () (write (cons path (cons exact? (map entry units)))))) f)))

;; ---- tower -s program.scm -o program ---------------------------------------------------------------------

;; An executable from separately compiled modules. In the environment, bin/tower gives us LINK,
;; options, and TOWER, itself: `tower --archive exact' or `plain' says where the library is, with exact
;; numbers or without, after compiling it if necessary. exact?: which one does the program need?
(define (program-linker compile-program exact? report)
  (lambda (path arguments)
    (define (shell . parts) (if (not (= 0 (%run-command (string-append* parts)))) (exit 65)))
    (define (link object exact? modules options)
      (shell "library=$(CFLAGS=$LIBRARY_CFLAGS \"$TOWER\" --archive " (if exact? "exact" "plain") ") && "
             (compiler-command) " " (quoted object) (object-files modules) " \"$library\" $LINK" options
             " -lpthread -lm -o " (quoted (car arguments))))
    (define (link-cached l)
      (link (module-file path ".main.o") (car l) (map (lambda (m) (path-from (directory-of path) (car m))) (cdr l)) ""))
    (set! main-directory (directory-of path))
    (set! for-executable? #t)
    (let ((l (or-exit report (lambda () (cached-program path ".main" ".main.o" ".o")))))
      (if l (link-cached l)
          (let ((program (compile path compile-program report)) (units (used-units)))
            (define (make directory file shell)
              (write-c program (string-append directory file ".c") (map unit-name units))
              (compile-object directory file shell))
            (if (or-exit report (lambda () (keep-program path ".main" ".main.o" (exact?) units (lambda (new base shell) (make new (string-append base ".main") shell)))))
                (link (module-file path ".main.o") (exact?) (map unit-path units) "")
                (with-temporary-directory
                 (lambda (directory)
                   (make directory "program" shell)
                   (link (string-append directory "program.o") (exact?) (map unit-path units) (link-options units))))))))))

;; ---- tower run program.scm argument ... -----------------------------------------------------

;; What the program defines gets another name if the library has it too (see global-of in
;; modules.scm). Here we cannot do it the other way around, as `separate-names' does: the
;; library is already there.
;;
;; For the debugger, the modules are not compiled separately: all is one program from source, so
;; that its calls can be open (see open-calls?) and all sources are known.
(define from-source? #f)
(define for-executable? #f)
(define (compile-program path)
  (if (not from-source?) (set! unit-of-file unit-from-interface))
  (let ((core (expand-core-library)))
    (set! names-taken (append (defined-names core) (map car runtime-procedures)))
    (let* ((program (expand-main path)) (units (used-units)) (modules (append-map unit-items units))
           (library (if (exact-program?) (add-exact-part core) core)))
      (if for-executable? (note-library-symbols! library))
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
  (define (keep?) (not (or from-source? mark-line (%replay 0 #f #f))))   ; not for the debugger, the profiler and replay
  (define (parts path)
    (if (and (keep?) (cached-program path ".run" ".run.so" #f)) (load-shared (module-file path ".run.so"))
        (let ((program (compile path compile-program report)) (units (used-units)))
          (if (and (keep?)
                   (keep-program path ".run" ".run.so" #f units
                     (lambda (new base shell)
                       (if (not (= 0 (shared-object program units (string-append new base ".run")))) (shell "false"))
                       '())))
              (load-shared (module-file path ".run.so"))
              (native-code program units)))))
  (lambda (path arguments)
    (set! main-directory (directory-of path))
    (let ((parts (or-exit report (lambda () (parts path)))))
      (set-symbol-value! name (lambda () (command-line path arguments)))
      (set! %gensym-count 0)             ; as in an executable, whether we have compiled or not
      (%set-program! path)
      (on-start)
      (run-all parts))))                 ; error-frames knows that the program's stack starts here
