;; Compiling R7RS programs: src/r7rs.scm in front of the passes of src/compile.scm.

;; Constants that contain strings or cycles, or the same object twice, cannot be
;; static data. They become global variables, set when the program starts.
(define literal-items '())
(define literal-count 0)
(define literal-prefix "literal:")       ; a module's are its own: see compile-r7rs-module

;; A program for WebAssembly, though not a module for one, has its strings and keywords in static data, records as lib/r7rs/strings.scm and
;; data.scm have them: nothing is done at start. Their types are static, too, so that they can say what they are. What is shared: one record for
;; each keyword, as equal ones are one object; in R7RS one for equal strings, which then cannot be changed, as symbol->string's cannot; in
;; Gambit's mode one for each literal, which can be changed, as there.
(define static-literals? #t)             ; #f: a module, whose strings are made when it is loaded
(define static-keywords '())             ; all of the program's: string->keyword has to know them
(define keywords-noted (make-identities))
(define static-words #f)                 ; #(image records-by-identity strings-by-bytes types)

(define-record static-type name fields)  ; stands for the type record that define-record would make

(define (%note-keyword! x)
  (if (not (identity-ref keywords-noted x #f))
      (begin (identity-set! keywords-noted x #t) (set! static-keywords (cons x static-keywords)))))

(define (%static-constant img a x)
  (if (not (and static-words (eq? (vector-ref static-words 0) img)))
      (set! static-words (vector img (make-identities) (make-table) (make-table))))
  (%static-constant-of img a x))
(define (%static-constant-of img a x)
  (define records (vector-ref static-words 1))
  (define strings (vector-ref static-words 2))
  (define types (vector-ref static-words 3))
  (define (once table ref set key make)
    (or (ref table key #f) (let ((w (make))) (set table key w) w)))
  (define (type name fields)
    (once types table-ref table-set! name
          (lambda () (image-object! a 3 (list false-word (image-constant! img a name) (image-constant! img a fields))))))
  (define (chars-word chars constant?)
    (cond ((vector? chars) (image-object! a 2 (map (lambda (c) (image-constant! img a c)) (vector->list chars))))
          (constant? (image-string! img chars))
          (else (image-new-string! img chars))))
  (define (text x constant?)
    (image-object! a 3 (cons (type 'text '(chars)) (cons (chars-word (text-chars x) constant?) (if constant? (list true-word) '())))))
  (cond ((static-type? x) (type (static-type-name x) (static-type-fields x)))
        ((%keyword? x)
         (once records identity-ref identity-set! x
               (lambda () (image-object! a 3 (list (type '%keyword '(text)) (text (%keyword-text x) #t))))))
        ((text? x)
         (if gambit-program?
             (once records identity-ref identity-set! x (lambda () (text x #f)))
             (once strings table-ref table-set! (text->utf8 x) (lambda () (text x #t)))))
        (else (error "cannot put this in static data" x))))
(set! image-other-constant %static-constant)

;; The definitions of the two types, in the library: the static ones.
(define (%with-static-types library)
  (if (not (and wasm? static-literals?)) library
      (map (lambda (x)
             (cond ((and (pair? x) (eq? (car x) 'define) (eq? (cadr x) '%type:text))
                    (list 'define (cadr x) (list 'quote (make-static-type 'text '(chars)))))
                   ((and (pair? x) (eq? (car x) 'define) (eq? (cadr x) '%type:%keyword))
                    (list 'define (cadr x) (list 'quote (make-static-type '%keyword '(text)))))
                   (else x)))
           library)))
;; %static-keywords of lib/r7rs/data.scm: all that are in static data.
(define (%static-keyword-items)
  (if (null? static-keywords) '()      ; first in the program: what is not a definition is dropped among the literals
      (list (list 'call (list 'global '%set-static-keywords!) (list 'quote (list->vector (reverse static-keywords)))))))

(set! literal
  (lambda (x)
    (cond
      ((and (not (circular? x)) (not (and %labels-read? (%find-labels x #t -1))) (static? x)) ; 2.4: what #0# stands for is the same object
        (list 'quote x))
      ((and gambit-program? (%gambit-holds-box? x)) (%gambit-late-literal x))
      (else
        (let ((name (string->symbol (string-append literal-prefix (number->string literal-count)))))
          (set! literal-count (+ literal-count 1))
          (note-symbol! name)
          (set-symbol-value! name x)     ; for libraries that run while we expand
          (set! literal-items (cons (list 'define name (literal-code x)) literal-items))
          (list 'global name))))))

;; A box of a program for Gambit, which the reader has as (|#&| x): the (gambit) library makes it, so its constant is made where it is
;; first used, not when the program starts, before the library's definitions.
(define (%gambit-late-literal x)
  (let ((name (string->symbol (string-append literal-prefix (number->string literal-count)))))
    (set! literal-count (+ literal-count 1))
    (set-symbol-value! name x)
    (set! literal-items (cons (list 'define name ''#f) literal-items))
    (list 'if (list 'global name) (list 'global name)
          (list 'begin (list 'set-global! name (literal-code x)) (list 'global name)))))
(define (%gambit-box-datum? x)
  (and gambit-program? (pair? x) (eq? (car x) '|#&|) (pair? (cdr x)) (null? (cddr x)) (%gambit-box-maker)))
(define (%gambit-box-maker)             ; the global of `box', or #f without the library
  (let ((e (assq 'box (table-ref library-exports '(gambit) '()))))
    (and e (pair? (cdr e)) (eq? (cadr e) 'global) (cddr e))))
(define (%gambit-holds-box? x)
  (let ((seen (make-identities)))
    (let search ((x x))
      (and (or (pair? x) (vector? x))
           (not (identity-ref seen x #f))
           (begin (identity-set! seen x #t)
                  (cond ((%gambit-box-datum? x) #t)
                        ((pair? x) (or (search (car x)) (search (cdr x))))
                        (else (any search (vector->list x)))))))))

(define (static? x)
  (cond ((%gambit-box-datum? x) (static? (cadr x)) #f)      ; what is in it may need complex numbers
        ((pair? x) (and (static? (car x)) (static? (cdr x))))
        ((vector? x) (every static? (vector->list x)))
        ((%complex? x) (set! complex-numbers 'used) (if (%flcomplex? x) (set! makes-complex? #t)) (%flcomplex? x))
        ((and wasm? static-literals? (%keyword? x)) (%note-keyword! x) #t)
        ((and wasm? static-literals? (text? x)) #t)
        (else (not (or (record? x) (f64vector? x))))))

(define makes-complex? #f)               ; is there a complex number without a call of our library?

;; Code that makes the constant x when the program starts: what is in it that only a running program can make -- strings, keywords,
;; circles -- so that no reader is needed. A string or keyword alone is a call; anything else is made by %build-literal, lib/r7rs/data.scm,
;; which gets the constant as a list of steps. What the core can write as it is stays static data.
(define (literal-code x)
  (cond ((not (or wasm? gambit-program?)) (literal-code-read x))     ; for C as it was: a reader costs little there
        ((text? x) (text-code x))
        ((not (eq? x (strip x))) ''#f)   ; syntax: only used while we expand
        ((%keyword? x) (list 'call '(global %literal-keyword) (list 'quote (text->utf8 (%keyword-text x)))))
        (else (built-literal x))))
(define (text-code x) (list 'call '(global %literal-text) (list 'quote (text->utf8 x))))
(define (literal-code-read x)
  (cond ((text? x) (list 'call '(global utf8->text) (list 'quote (text->utf8 x))))
        ((not (eq? x (strip x))) ''#f)
        (else
         (let ((port (open-output-string)))
           (%print-datum x port #t (%find-labels x #t -1))
           (list 'call '(global %read-literal) (list 'quote (get-output-string port)))))))

(define (built-literal x)
  (define labels (%find-labels x #t -1))  ; the pairs and vectors that are there twice, or in a circle
  (define (labelled? x) (and labels (not (memq (identity-ref labels x 'done) '(open done)))))
  (define steps '())                      ; the last one first
  (define (step! . l) (set! steps (append (reverse l) steps)))
  (define constructors '())               ; names, in the order of their numbers
  (define (constructor name)
    (let ((known (memq name constructors)))
      (if known (- (length known) 1)
          (begin (set! constructors (cons name constructors)) (- (length constructors) 1)))))
  (define made 0)
  (define (plain? x)                      ; can it be static data, as it is?
    (and (not (labelled? x))
         (cond ((%gambit-box-datum? x) #f)
               ((pair? x) (and (plain? (car x)) (plain? (cdr x))))
               ((vector? x) (every plain? (vector->list x)))
               (else (static? x)))))
  (define (text! t) (step! 0 (text->utf8 t) 1 (constructor 'utf8->text)))
  (define (walk x)
    (cond ((and (labelled? x) (fixnum? (identity-ref labels x #f))) (step! 7 (identity-ref labels x #f)))
          ((labelled? x)
           (let ((k made))
             (set! made (+ made 1))
             (identity-set! labels x k)
             (cond ((pair? x) (step! 5 k 0 2) (walk (car x)) (walk (cdr x)) (step! 6 2))
                   (else (step! 5 k 1 (vector-length x)) (vector-for-each walk x) (step! 6 (vector-length x))))))
          ((plain? x) (step! 0 x))
          ((text? x) (text! x))
          ((%keyword? x) (text! (%keyword-text x)) (step! 1 (constructor '%string->keyword)))
          ((%gambit-box-datum? x) (walk (cadr x)) (step! 1 (constructor (%gambit-box-maker))))
          ((pair? x) (walk (car x)) (walk (cdr x)) (step! 2))
          ((vector? x) (vector-for-each walk x) (step! 3 (vector-length x)))
          ((%complex? x) (walk (r7:real-part x)) (walk (r7:imag-part x)) (step! 4 (constructor 'r7:make-rectangular)))
          ((f64vector? x) (step! 0 (%f64vector->list x) 1 (constructor '%list->f64vector)))
          ((%number-vector? x) (walk (%number-vector-kind x)) (walk (%number-vector-elements x)) (step! 4 (constructor 'make-%number-vector)))
          (else (error "cannot put this in a program:" x))))
  (walk x)
  (cons 'call (cons '(global %build-literal)
                    (cons (list 'quote (list->vector (reverse steps)))
                          (map (lambda (name) (list 'global name)) (reverse constructors))))))

(set! installed-libraries (lambda () library-directory))
;; The library (gambit), with which --gambit programs are compiled, is in a directory of its own, lib/gambit/, where only they look, last of all.
;; Positions call its files by their names alone, as those of a copy next to the program: it is not left out of what `specialize' and the
;; debugger look into, as lib/ is. To include a file from another, we need to know where the first one really is. Here and not in r7rs.scm,
;; which is a part of each program that evaluates.
(define (%gambit-directory) (string-append library-directory "gambit/"))
(define %gambit-real-paths (make-identities))     ; the name that positions have -> the path of the file
(set! library-path
      (let ((elsewhere library-path))
        (lambda (name)
          (or (elsewhere name)
              (and gambit-program? (= (length name) 1) (symbol? (car name))
                   (let ((path (string-append (%gambit-directory) (symbol-name (car name)) ".sld")))
                     (and (there? path) path)))))))
(set! shown-path
      (let ((elsewhere shown-path))
        (lambda (path)
          (let ((directory (%gambit-directory)))
            (if (string-prefix? directory path)
                (let ((shown (substring path (string-length directory) (string-length path))))
                  (identity-set! %gambit-real-paths shown path)
                  shown)
                (elsewhere path))))))
;; An include from the library is relative to where it really is. A --gambit program can also include a part of it that is not
;; next to the program: gambit-modules.scm, which tests/gerbil/modules.py asks for.
(set! source-path
      (let ((from source-path))
        (lambda (path place)
          (let ((found (from path (and place (cons (identity-ref %gambit-real-paths (car place) (car place)) (cdr place))))))
            (if (and gambit-program? (string-prefix? "gambit-" path) (not (there? found)))
                (let ((ours (string-append (%gambit-directory) path)))
                  (if (there? ours) ours found))
                found)))))
(set! fetched-libraries (lambda () (fetched-projects)))

(define unbound-names '())
(set! warn-unbound
  (lambda (symbol where)
    (when (not (memq symbol unbound-names))
      (set! unbound-names (cons symbol unbound-names))
      (warn where (or (forgotten-import symbol) "unbound variable:") symbol))))

;; What to say if one of our libraries has this name; else #f. Many names of the others are also in (scheme r5rs).
(define (forgotten-import symbol)
  (define (search l) (let ((l (find (lambda (l) (memq symbol (cdr l))) l))) (and l (car l))))
  (define (r5rs? l) (equal? (car l) '(scheme r5rs)))
  (let ((name (or (search (remove r5rs? (built-in-libraries))) (search (built-in-libraries)) (srfi-with symbol))))
    (and name (string-append "unbound variable, as (import " (with-output-to-string (lambda () (write name))) ") is missing:"))))
;; Those SRFIs that come with us are files, which name first what they export.
(define (srfi-with symbol)
  (define (exports? form)
    (any (lambda (x) (and (pair? x) (eq? (car x) 'export) (any (lambda (e) (eq? symbol (if (pair? e) (caddr e) e))) (cdr x))))
         (cddr form)))
  (any (lambda (feature)
         (let ((name (if (string-prefix? "srfi-" feature) (list 'srfi (string->number (substring feature 5 (string-length feature)))) #f)))
           (and name (library-path name) (exports? (car (read-source-file (library-path name) #f))) name)))
       %features))

(define (compile-r7rs-file path)          ; returns the IR
  ;; Modules load what they need of the base's library by name: its types must be variables there.
  (if (and wasm? wasm-with-modules?)
      (begin (set! static-literals? #f)
             (write-string "note: literals are made at the start, because the program loads modules\n" stderr)))
  (cond (wasm-side-module (compile-r7rs-module path))
        (wasm-with-modules? (compile-r7rs-base path))
        (else
         (expand-r7rs-file path #t
           (lambda (library literals program exported)
             ;; Literals come with the library: they are there before the program starts.
             (stage 'core program
               (lambda (program)
                 (compile-items (append library literals)
                                (then-exit (set-uncaught (if steps? (announce-variables (map announce-accesses program)) program)))
                                exported))))))))

(define (library-hash name)             ; of a define-library of the program, as src/r7rs.scm keeps it
  (content-hash (with-output-to-string (lambda () (write (strip (cddr (table-ref library-forms name #f))))))))

;; A program that side modules can be loaded into (docs/SIDE-MODULES.md): all of the library stays, and all variables can be
;; found by name. What it assigns after its definition, a module may not take for a constant.
(define (compile-r7rs-base path)
  (set! keep-all? #t)
  (expand-r7rs-file path #t
    (lambda (library literals program exported)
      (stage 'core program
        (lambda (program)
      (let ((items (set-uncaught program)) (names (make-table)))
        (define (note-assignments! x)
          (if (and (pair? x) (eq? (car x) 'set-global!)) (table-set! names (cadr x) #t))
          (for-each-core note-assignments! x))
        ;; With --keep, what is kept of the libraries is what the program uses and the list, which is what its modules need.
        (set! optional-names (if (null? names-to-keep) '() (defined-names module-theirs)))
        (for-each (lambda (i) (note-assignments! (if (eq? (car i) 'define) (caddr i) i))) (append library items))
        (set! wasm-program-assigned (table-keys names))
        (set! wasm-program-own-names (filter global-name? (defined-names items)))
        (set! wasm-library-entries (remove (lambda (name) (table-ref names name #f)) (delete-duplicates (append (defined-names library) (defined-names module-theirs)))))
        (set! wasm-program-libraries (map (lambda (name) (cons name (library-hash name))) (table-keys library-forms)))
        (compile-items (append library literals) (then-exit items)
                       (delete-duplicates
                        (if (null? names-to-keep)
                            (append (defined-names library) (defined-names items) exported)
                            (let ((theirs (defined-names module-theirs)))
                              (append names-to-keep (remove (lambda (name) (memq name theirs)) (defined-names items)) exported)))))))))))

;; A module for such a program. The library, and the libraries that the program contains, are its: we only need to know them.
(define (compile-r7rs-module path)
  (set! wasm-module-interface (wasm-read-interface wasm-side-module))
  (for-each (lambda (e) (table-set! wasm-base-entries (string->symbol (car e)) (cdr e))) (list-ref wasm-module-interface 4))
  (if (list-ref wasm-module-interface 5)
      (begin (set! wasm-module-kept (make-table))
             (for-each (lambda (name) (table-set! wasm-module-kept (string->symbol name) #t)) (list-ref wasm-module-interface 5))))
  (set! warn-unbound (lambda (symbol where) (void)))      ; what is not ours is the program's, or another module's
  (set! module-mark (string-append (number->string (content-hash (read-file path))) "."))
  (set! static-literals? #f)
  (set! literal-prefix (string-append "literal:" module-mark))
  (expand-r7rs-file path #f
    (lambda (library literals program exported)
      ;; Procedures of a library may be inlined here: so the program must have the same one.
      (for-each (lambda (name)
                  (let ((theirs (assoc name (caddr wasm-module-interface))))
                    (if (not (and theirs (= (cdr theirs) (library-hash name))))
                        (begin (write-string "error: the program that this is a module for does not contain the same library " stderr)
                               (write name stderr) (newline stderr) (exit 65)))))
                (table-keys library-forms))
      ;; A module's definitions are variables for all, as with `load'. A full name of Gerbil's, with a #, says whose it is; another one that the
      ;; program has too would take its variable.
      (for-each (lambda (name)
                  (if (and (global-name? name) (memq name (cadddr wasm-module-interface)))
                      (begin (write-string (string-append "error: " path ": the program defines " (symbol->string (%without-prefix name))
                                                          " too: the module would take its variable\n") stderr)
                             (exit 65))))
                (defined-names module-items))
      (set! optional-names '()) (set! kept-names '()) (set! keep-all? #t)
      (set! assigned-elsewhere (cadr wasm-module-interface))
      (set! library-procedures '())     ; we do not link to them: they are variables of another module
      (compile-module (append library (without-definitions (defined-again module-theirs) module-theirs)) (append literals module-items)))))
;; A record type and its constructor may have one name, and what is defined twice is nothing to inline: it is left to the variable.
(define (defined-again items)
  (let ((once (make-table)))
    (filter (lambda (name) (or (table-ref once name #f) (begin (table-set! once name #t) #f))) (defined-names items))))
(define (global-name? name)             ; of the program or a module, and not one that is namespaced
  (let ((s (symbol-name name))) (not (or (string-index s #\#) (string-prefix? "literal:" s)))))
(define module-theirs '())               ; of the last expansion: what its libraries define, and its own items
(define module-items '())
(define (set-uncaught program) (cons '(set-global! %uncaught (global r7:uncaught)) program))

(define (r7rs-library-file name library?) (split-clauses (expand-file (string-append library-directory "r7rs/" name) library?)))
(define (r7rs-library core)
  (let* ((r7rs (r7rs-library-file "all.scm" #t))
         (items (append (without-definitions '(%brief %operand-texts %more-operand-rules %hidden-prefixes)   ; it has its own
                                            (separate-names core r7rs))
                       r7rs
                       (if steps? (r7rs-library-file "schedules.scm" #t) '()))))
    (set! library-procedures (defined-names items))                                             ; a program calls them directly
    items))

(define (note-program! module items) (void))         ; for the debugger: its top level, and all core forms

;; For `tower run': we have the library already, see src/run.scm. Errors go where they
;; go in this process: to the report, or to the debugger.
(define (compile-r7rs-program path)
  (set! hosted? #t)
  (expand-r7rs-file path #f
    (lambda (library literals program exported)
      (compile-module library (then-exit (append literals program))))))

;; (tower compiler), (tower ast) and (tower ir) are procedures of this process.
(define hosted? #f)                      ; will what we compile run in it? See also src/r7rs-specialize.scm

;; The same for `tower -s', where the library does not contain our front end.
(define (compile-r7rs-separate path)
  (expand-r7rs-file path #t
    (lambda (library literals program exported)
      (note-library-symbols! library)
      (stage 'core (append literals program) (lambda (program) (compile-module library (then-exit (set-uncaught program))))))))
(define (compile-r7rs-library)
  (set! complex-numbers 'possible)
  (compile-library-items (r7rs-library (expand-library #t))))

;; What a program is made from, for `cached-program' in src/run.scm, with absolute paths. main-directory: only then somebody wants to know.
(define (note-what-we-read!)
  (define (absolute path) (if (string-prefix? "/" path) path (string-append (setting "PWD" "") "/" path)))
  (set! note-file
    (lambda (path there?)
      (if main-directory (set! sources (cons (list (absolute path) (if there? (content-hash (read-file path)) 'absent) #f) sources)))))
  (set! note-evaluated
    (lambda (e)
      (if (eq? (car e) 'define) (note-symbol! (cadr e)))      ; src/state.scm
      (if (refers-to? names-of-the-world (list e)) (set! depends-on-more? #t)))))
;; With these, a macro can find out what we do not note.
(define names-of-the-world
  (append '(eval load environment read-file file-exists? open-input-file read-line %open %open-file %run-command %clock setting command-line %load-module)
          (map (lambda (name) (string->symbol (string-append "r7:" (symbol->string name))))
               '(eval load environment file-exists? open-input-file open-binary-input-file call-with-input-file with-input-from-file delete-file
                 current-input-port read read-char read-line read-string read-u8 read-bytevector get-environment-variable get-environment-variables command-line
                 current-second current-jiffy))))
(note-what-we-read!)
(set! before-run (lambda () (provide-eval)))

;; The front end has done its work for the compiler. From now on it is that of the
;; program's `eval', which must find it as in an executable: knowing nothing of the
;; program, making constants that are ordinary objects.
(define (provide-eval)
  (set! library-exports (built-in-exports))
  (set! library-items '())
  (set! loading '())
  (set! library-root "")
  (set! project-directories '())
  (set! source-file "")
  (set! gambit-paths '())
  (set! gambit-program? #f)
  (set! kept-names '())
  (set! instance "eval:")
  (set! always-safe? #t)
  (set! literal (lambda (x) (list 'quote x)))
  (set! warn-unbound (lambda (symbol where) (void)))
  (set! compiled-targets #f)             ; from now on we interpret
  (set! note-library (lambda (name) (void)))
  (set! note-file (lambda (path there?) (void)))
  (set! note-evaluated (lambda (e) (void)))
  ;; We are hidden from the program (see src/r7rs-main.scm), except for these.
  (for-each (lambda (p) (set-symbol-value! (car p) (cdr p))) evaluator)
  (provide-compiler!))
(define evaluator                        ; the procedures of lib/r7rs/environments.scm
  (list (cons 'r7:eval r7:eval) (cons 'r7:load r7:load) (cons 'r7:environment r7:environment)
        (cons 'r7:interaction-environment r7:interaction-environment) (cons '%note-program! %note-program!)
        (cons 'r7:null-environment r7:null-environment)
        (cons 'r7:scheme-report-environment r7:scheme-report-environment)))

;; A program for Gambit without imports gets those of R7RS and, if it comes with a library (gambit), what that has: later ones count.
(define (gambit-imports forms)
  (if (and gambit-program? (not (any (lambda (x) (and (pair? x) (eq? (car x) 'import))) forms)) (library-exists? '(gambit)))
      (cons '(import (scheme base) (scheme char) (scheme cxr) (scheme file) (scheme process-context) (scheme case-lambda) (gambit)
                     (except (gambit-syntax) include))
            forms)
      forms))

;; Give the parts of the program to f, as core language: the library, definitions of
;; literals, the program with its own libraries; and names needed at run time.
;; What nobody uses of those libraries is not compiled: see `optional-names' in src/compile.scm.
;; with-eval?: a program that uses `eval' contains lib/r7rs/eval.scm.
(define (expand-r7rs-file source with-eval? f)      ; source: a file, or a list of forms
  ;; WebAssembly runs beside JavaScript, so js code serves it, too.
  (set! compiled-targets (if wasm? '(js wasm) '(C)))
  (if (and with-eval? no-eval? (not (member "no-eval" %features))) (set! %features (cons "no-eval" %features)))   ; for cond-expand
  (let* ((path (if (list? source) "program" source))
         (library (r7rs-library (expand-library #t)))
         (main (new-module "main:")))
    (if steps? (set! mark-form mark-position))
    (set! pure-r7rs? (eq? compiler-language 'r7rs-strict))
    (set! library-root (directory-of path))
    (set! project-directories (find-project library-root))
    (set! source-file path)
    (set! gambit-program? (eq? compiler-language 'r7rs-gambit))
    (set! static-cells? gambit-program?)
    (let ((forms (if (list? source) source (gambit-imports (read-source-file path #f gambit-program?)))))
      ;; Without any import, everything is there.
      (if (not (any (lambda (x) (and (pair? x) (eq? (car x) 'import))) forms))
          (import! (usual-libraries) main))
      ;; Until the program or one of its libraries asks for them; or the option --r7rs does, for all programs.
      (set! complex-numbers (if (eq? compiler-language 'r7rs-strict) 'wanted 'possible))
      (set! makes-complex? #f)
      (let* ((items (expand-program forms main)) (evaluates? (and (not wasm-side-module) (uses-eval? items)))
             (stubs? (and with-eval? no-eval? evaluates?))
             (eval-items (cond (stubs? (r7rs-library-file "no-eval.scm" 'in-program))
                               ((and with-eval? evaluates?) (r7rs-library-file "eval.scm" 'in-program))
                               (else '()))))
        (define theirs (split-clauses (at-run-time (reverse library-items))))
        (when (refers-to? '(r7:make-rectangular r7:make-polar) (append library-items items)) (set! complex-numbers 'used) (set! makes-complex? #t))
        (note-program! main (append library-items items))
        ;; From here on, "evaluates" means that code made at run time may ask for anything.
        (if (and with-eval? no-eval?) (set! evaluates? #f))
        (set! optional-names (if evaluates? '() (defined-names (if (and with-eval? no-eval?) (append theirs items) theirs))))
        (set! kept-names (if evaluates? (delete-duplicates (defined-names (append theirs items))) '()))
        (set! module-theirs theirs)
        (when wasm-side-module
          (set! module-items (split-clauses (at-run-time items))))
        (f (%with-static-types library)
           (reverse literal-items)
           (append (%static-keyword-items) (if makes-complex? '((set-global! %complex-arithmetic (global %on-complex))) '()) eval-items
                   (if (and wasm? (pair? eval-items)) '((set-global! interpreter-targets (quote (js wasm)))) '())
                   (if evaluates? (list (what-we-contain forms items theirs main)) '()) theirs (split-clauses (at-run-time items)))
           (delete-duplicates (append (kept-for-others (append library theirs items))
                                      (if (or stubs? (null? eval-items)) '() (append kept-names (standard-globals))))))))))

;; The names of --keep, all of which there must be: what is asked for and missing stops the build, not the program that runs.
(define (kept-for-others items)
  (if (null? names-to-keep) '()
      (let ((defined (make-table)))
        (for-each (lambda (name) (table-set! defined name #t)) (defined-names items))
        (let ((missing (remove (lambda (name) (table-ref defined name #f)) names-to-keep)))
          (if (pair? missing) (error "--keep: there is no variable of this name:" (car missing))))
        names-to-keep)))

;; For `eval', an expression that tells it what the program consists of: its libraries that did not come with the compiler's own, what it
;; imports, its variables and its macros; and which variables it never assigns.
(define (what-we-contain forms items theirs main)
  (define assigned (make-table))
  (define defined (make-table))
  (define own-syntax syntax-forms)
  (define (note-assignments! x)
    (if (pair? x) (begin (if (eq? (car x) 'set-global!) (table-set! assigned (cadr x) #t)) (for-each-core note-assignments! x))))
  (define (text x)
    (let ((port (open-output-string)) (x (strip x)))
      (%print-datum x port 'literal (%find-labels x #t -1))
      (get-output-string port)))
  (define (variables module items)       ; ((x . global) ...), if that is what x means at the end
    (define prefix (module-name module))
    (append-map (lambda (name)
                  (let* ((s (symbol-name name)) (x (if (string-prefix? prefix s) (string->symbol (substring s (string-length prefix) (string-length s))) #f))
                         (meaning (and x (lookup x (module-scopes module)))))
                    (if (and (pair? meaning) (eq? (cdr meaning) name)) (list (cons x name)) '())))
                (delete-duplicates (defined-names items))))
  (define (contents imports syntax forms) (text (cons imports (or (if syntax (reverse syntax) #f) forms))))
  (define (declarations name x) (append-map cdr (filter (lambda (d) (and (pair? d) (eq? (car d) name))) x)))
  (define (describe name)
    (let* ((l (table-ref library-forms name #f)) (definition (cddr l)) (prefix (library-prefix name))
           (names (map (lambda (e) (if (pair? e) (cons (caddr e) (cadr e)) (cons e e))) (declarations 'export (cddr definition))))
           (exports (map (lambda (e) (if (and (pair? (cdr e)) (eq? (cadr e) 'global)) e (assq (car e) names))) (table-ref library-exports name '()))))
      (list prefix name exports (variables (cadr l) theirs)
            (if (every (lambda (e) (pair? (cdr e))) exports) #f
                (contents (declarations 'import (cddr definition)) (car l) (declarations 'begin (cddr definition))))
            (text definition))))
  (for-each (lambda (x)
              (when (eq? (car x) 'define)
                (table-set! (if (table-ref defined (cadr x) #f) assigned defined) (cadr x) #t))
              (note-assignments! (if (eq? (car x) 'define) (caddr x) x)))
            (append theirs items))
  (let ((imports (declarations 'import forms)))
    `(call (global %note-program!)
           (quote ,(map describe (table-keys library-forms)))
           (quote ,(variables main items))
           ;; Under `tower debug' none is constant: there one can replace what the program has defined, see `open-calls?' in src/optimize.scm.
           (quote ,(if open-calls? '() (filter (lambda (name) (not (table-ref assigned name #f))) kept-names)))
           (quote ,(contents (if (null? imports) (usual-libraries) imports) own-syntax
                             (remove (lambda (x) (and (pair? x) (memq (car x) '(import define-library)))) forms))))))

;; There are no syntax objects at run time: the procedures for them are for transformers, and fail if the program calls them.
(define (at-run-time items)
  (let ((new (make-table)))
    (for-each (lambda (p) (table-set! new (car p) '%only-for-syntax)) syntax-procedures)
    (table-set! new 'r7:gensym 'gensym)  ; it makes symbols, and works everywhere
    (replace-globals items new)))

;; Does the program refer to a procedure of lib/r7rs/eval.scm, itself or by a procedure of a library that it uses?
(define (uses-eval? items)
  (and (refers-to? (map car evaluator) (append library-items items))
       (refers-to? (map car evaluator) (append (reached-items items library-items) items))))
;; What `items' use of the others, directly or not. An item that is no definition of a procedure may do something, so it counts.
(define (reached-items items others)
  (let ((procedures (make-table)) (reached '()))
    (define (visit! x)
      (core-any? (lambda (e)
                   (if (and (pair? e) (eq? (car e) 'global)) (reach! (cadr e)))
                   #f)
                 (if (eq? (car x) 'define) (caddr x) x)))
    (define (reach! name)
      (let ((x (table-ref procedures name #f)))
        (when x
          (table-set! procedures name #f)
          (set! reached (cons x reached))
          (visit! x))))
    (define (procedure? x) (and (eq? (car x) 'define) (pair? (caddr x)) (memq (car (caddr x)) '(lambda case-lambda))))
    (for-each (lambda (x) (if (procedure? x) (table-set! procedures (cadr x) x))) others)
    (for-each (lambda (x) (when (not (procedure? x)) (set! reached (cons x reached)) (visit! x))) others)
    (for-each visit! items)
    reached))
(define (refers-to? names items)
  (define (refers? x)
    (core-any? (lambda (e) (and (pair? e) (eq? (car e) 'global) (memq (cadr e) names)))
               (if (eq? (car x) 'define) (caddr x) x)))
  (any refers? items))

;; All the globals that code made at run time by `eval` may refer to.
(define (standard-globals)
  (append r7rs-internal-names (delete-duplicates names-of-core)
          (map cdr r7rs-binary-versions) (map cadr exact-operations) '(r7:sqrt r7:inexact)
          (map car (filter fixed-wrapper? primitive-list))      ; libraries of the program may export these: lib/eval.scm calls what it has no code for
          (delete-duplicates
           (append-map (lambda (name)
                         (append-map (lambda (e) (if (pair? (cdr e)) (list (cddr e)) '()))
                                     (table-ref library-exports name '())))
                       (append (map car (built-in-libraries))
                               (table-keys library-forms))))))      ; these may export what is not theirs, as (srfi 151) does with exact:bit-count

;; ---- tower explore --------------------------------------------------------------------------

;; What src/steps.scm does for the core. Here, macros and record types have become core forms before we see them. So positions come first, by `mark-form' of
;; src/r7rs.scm, and then all accesses in these forms are announced: those to records are in the accessors.
(define (mark-position x expand)
  (let ((place (position-of-forms (list x))) (e (expand)))
    (if (or (not place) (not (pair? e)) (memq (car e) '(quote global lambda))) e
        (list 'begin (list 'set-global! '%at (list 'quote place)) e))))

;; The line of each call, as `mark-call' in src/expand.scm says it.
(define (mark-call-line x expand)
  (let ((place (and (= current-phase 0) (position-of-forms (list x)))) (e (expand)))
    (if (and place (pair? e) (eq? (car e) 'call)) (list 'begin (list 'prim '%line (list 'quote place)) e) e)))

(define (announce-accesses x)
  (define (walk x at)
    ;; The operands may have been on other lines: say again where we are.
    (define (announce operation f)
      (let ((vars (map (lambda (a) (new-var 'operand)) (cddr x))))
        (list 'let (map (lambda (v a) (list v (walk a at))) vars (cddr x))
              (cons 'begin (append (if at (list (list 'set-global! '%at at)) '())
                                   (list (f operation vars) (append (list 'prim (cadr x)) vars)))))))
    (define (element operation vars) (step operation (car vars) (cadr vars) ''#f))
    (match x
      (('begin ('set-global! '%at place) e) (list 'begin (cadr x) (walk e place)))
      (('prim '%record-ref _ ''0) (map-core (lambda (y) (walk y at)) x))       ; the type
      (('prim (? (lambda (op) (memq op '(%record-ref vector-ref %vector-ref))) op) _ _) (announce step:read element))
      (('prim (? (lambda (op) (memq op '(%record-set! vector-set! %vector-set!))) op) _ _ _) (announce step:write element))
      (_ (map-core (lambda (y) (walk y at)) x))))
  (walk x #f))
