;;; gambit-eval.scm -- part of gambit.sld: eval and load, code with places ("source"), files, and small procedures that the compiler of Gerbil uses.
;;; `eval' is Tower's. The forms that only Gambit has come from (gambit-syntax), which the program has to contain.

;; ---- Source: a datum with its place. Gambit's expander can be replaced: the hook gets a source, and returns what is to be compiled.
(define-record-type located (|##make-source| code locat) |##source?| (code |##source-code|) (locat |##source-locat|))
(define (|##sourcify| x place) (if (|##source?| x) x (|##make-source| x (and (|##source?| place) (|##source-locat| place)))))
(define (|##desourcify| x)
  (cond ((|##source?| x) (|##desourcify| (|##source-code| x)))
        ((pair? x) (let ((a (|##desourcify| (car x))) (d (|##desourcify| (cdr x)))) (if (and (eq? a (car x)) (eq? d (cdr x))) x (cons a d))))
        ((and (vector? x) (let any-source? ((i 0)) (and (< i (vector-length x)) (or (not (eq? (|##desourcify| (vector-ref x i)) (vector-ref x i))) (any-source? (+ i 1))))))
         (vector-map |##desourcify| x))
        (else x)))
(define expand-source #f)
(define (|##expand-source-set!| f) (set! expand-source f))
(define macro-descr #f)
(define (|##macro-descr-set!| f) (set! macro-descr f))
(define (|##make-macro-descr| syntax? size expander source) (vector syntax? size expander source))
(define |##interaction-cte| #f)
(define (|##shape| source x size) #t)
(define (|##form-size| parameters)
  (let loop ((l (|##desourcify| parameters)) (n 1)) (cond ((pair? l) (loop (cdr l) (+ n 1))) ((null? l) n) (else (- n)))))

(define top-level #f)
(define (evaluate x)
  (if (not top-level)
      (begin (set! top-level (interaction-environment)) (r7:eval '(import (gambit-syntax)) top-level)))
  (let run ((x (|##desourcify| x)))
    (cond ((and (pair? x) (eq? (car x) 'include)) (if (not (|##string-suffix?| "_gambit#.scm" (cadr x))) (load-forms (cadr x)) #f))        ; that file: Gambit's macros
          ((and (pair? x) (eq? (car x) 'begin) (pair? (cdr x))) (let loop ((l (cdr x))) (if (null? (cdr l)) (run (car l)) (begin (run (car l)) (loop (cdr l))))))
          (else (r7:eval x top-level)))))
(define (|##eval| x . environment)
  (evaluate (if expand-source (expand-source (|##sourcify| x #f)) x)))
(define (|##eval-top| x environment) (|##eval| x))
(define (eval x . environment) (|##eval| x))
(define this-source-file (make-parameter #f))     ; a macro in Gambit; here, the file being loaded
;; What our gsc has made of a module, m.o1, is an extension (docs/EXTENSIONS.md): `load' of R7RS knows it.
(define (load path . settings)
  (if (machine-code? path) (let ((path (path-expand path))) (r7:load path) path)
      (parameterize ((this-source-file (path-expand path))) (load-forms path))))
(define (machine-code? path) (let ((e (path-extension path))) (and (> (string-length e) 2) (string=? (substring e 0 2) ".o") (string->number (substring e 2 (string-length e))) #t)))
(define (load-forms path)
  (let* ((port (file->source (path-expand path)))
         (next (if (|##string-suffix?| ".scm" path) (lambda () (read port))       ; what a compiler has written needs no positions
                   (let ((re (|##make-readenv| port (current-readtable) (lambda (re x) (|##make-source| x (|##readenv->locat| re))) (lambda (re x) (|##source-code| x)) #t #f #f)))
                     (lambda () (|##read-datum-or-eof| re))))))
    (let loop ()
      (let ((x (next)))
        (if (eof-object? (code-of x))
            (path-expand path)
            (begin (let each ((x x))
                     (let ((form (code-of x))) (if (and (pair? form) (eq? (code-of (car form)) 'begin) (list? form)) (for-each each (cdr form)) (|##eval| x))))
                   (loop)))))))
(define (code-of x) (if (|##source?| x) (|##source-code| x) x))
(define (|##load| path . settings)
  (load path) path)
(define (|##load-module-or-file| path . settings) (load path))
;; The interactive loop: no levels, no debugger. An error is shown, and the loop goes on.
(define (|##repl-debug| . settings)
  (let loop ()
    (display "> ") (flush-output-port)
    (let ((x (read (current-input-port))))
      (cond ((eof-object? x) (newline) (exit))
            (else (call/cc (lambda (next)
                    (with-exception-handler (lambda (e) (display-exception-hook e (current-error-port)) (next #f))
                      (lambda () (call-with-values (lambda () (|##eval| x)) (lambda l (for-each (lambda (v) (if (not (eq? v (|##void|))) (begin (write v) (newline)))) l)))))))
                  (loop))))))

;; ---- Files. A path may be a list of settings, as (path: "x" permissions: 420).
(define path: (string->keyword "path"))
(define permissions: (string->keyword "permissions"))
(define append: (string->keyword "append"))
(define (path-of x) (path-expand (if (pair? x) (option path: x "") x)))      ; relative to `current-directory', a parameter
(host-declare (c "#include <sys/stat.h>" "#include <unistd.h>" "#include <stdio.h>" "#include <stdlib.h>" "#include <errno.h>"
  "static long file_stat(const char *path, int follow, int what) {"
  "    struct stat s;"
  "    if ((follow ? stat(path, &s) : lstat(path, &s)) != 0) return -1;"
  "    switch (what) { case 0: return s.st_mode & S_IFMT; case 1: return s.st_mode & 07777; case 2: return s.st_size;"
  "                    case 3: return s.st_mtim.tv_sec; default: return s.st_mtim.tv_nsec; }"
  "}"))
(define-host (file-stat (path string) (follow int) (what int)) long (c "file_stat"))
;; All of it with one question to the system: five numbers
(define-host (file-stat-all (path string) (follow int) (all any)) long
  (c "struct stat s; if ((follow ? stat(path, &s) : lstat(path, &s)) != 0) return -1;
  long l[5] = { s.st_mode & S_IFMT, s.st_mode & 07777, s.st_size, s.st_mtim.tv_sec, s.st_mtim.tv_nsec }; memcpy((word *)(all - 2) + 1, l, sizeof l); return l[0];"))
(define-host (long-at (all any) (i int)) long (c "((long *)(all - 2))[1 + i]"))
(define-host (make-directory (path string) (mode int)) int (c "mkdir(path, mode) == 0 ? 0 : errno"))
(define-host (rename-path (from string) (to string)) int (c "rename(from, to) == 0 ? 0 : errno"))
(define-host (link-path (from string) (to string)) int (c "symlink(from, to) == 0 ? 0 : errno"))
(define-host (remove-path (path string)) int (c "remove(path) == 0 ? 0 : errno"))
(define-host (real-path (path string)) (maybe (owned string)) (c "realpath(path, NULL)"))
(define-host (set-variable (name string) (value string) (replace bool)) int (c "setenv(name, value, replace)"))
(set-variable "TOWER_CORES" "1" #f)      ; the threads of a program for Gambit share one processor: Gerbil relies on that (std/make.ss, create-directory*)
(define-host (|##os-getpid|) int (c "getpid()"))
(define (no-such-file procedure path)
  (raise (make-gambit-exception 'no-such-file-or-directory-exception 'procedure procedure 'arguments (list path))))
;; One path for each file: links are followed in its directory, which must be there, but not if the file itself is one; a directory has a slash at the end. Gerbil tells modules apart by it.
(define (path-normalize path . options)
  (define (real path)                     ; of a directory
    (let ((r (real-path path))) (and r (= (file-stat r 1 0) #x4000) (path-append r ""))))
  (define (absolute path)
    (or (real path)
        (let ((name (path-strip-directory path)) (directory (real (path-directory path))))
          (check-file (and directory (not (member name '("" "." "..")))) 'path-normalize path)
          (string-append directory name))))
  (let* ((relative? (and (pair? options) (car options))) (origin (if (and (pair? options) (pair? (cdr options)) (cadr options)) (path-expand (cadr options)) (current-directory)))
         (path (absolute (path-expand path origin))))
    (if relative? (let ((o (absolute (path-append origin "")))) (if (prefix? o path) (substring path (string-length o) (string-length path)) path)) path)))
;; $PWD keeps the names of links, but it is that of the parent, if this has changed the directory only for us.
(define current-directory (let ((start (let ((here (real-path ".")) (told (getenv "PWD" ""))) (path-append (if (and (> (string-length told) 0) (equal? (real-path told) here)) told here) "")))) (make-parameter start (lambda (path) (if (eq? path start) path (path-normalize path))))))
(define (check-file ok? procedure path) (if (not ok?) (no-such-file procedure path)))
(define-host (error-text (code int)) string (c "strerror(code)"))
(define (check-system code procedure . arguments)          ; code: that of the system, 0 if all is well
  (case code
    ((0) (|##void|))
    ((2) (raise (make-gambit-exception 'no-such-file-or-directory-exception 'procedure procedure 'arguments arguments)))
    ((17) (raise (make-gambit-exception 'file-exists-exception 'procedure procedure 'arguments arguments)))
    (else (raise (make-gambit-exception 'os-exception 'procedure procedure 'arguments arguments 'message (error-text code) 'code code)))))
(define-record-type file-status (new-file-info type mode size time) file-info? (type file-info-type) (mode file-info-mode) (size file-info-size) (time file-info-last-modification-time))
(define (file-info path . chase?)
  (let* ((all (make-bytevector 40)) (get (lambda (what) (long-at all what))) (kind (file-stat-all (path-of path) (if (or (null? chase?) (car chase?)) 1 0) all)))
    (check-file (not (= kind -1)) 'file-info path)
    (new-file-info (case kind ((#x8000) 'regular) ((#x4000) 'directory) ((#xa000) 'symbolic-link) ((#x2000) 'character-special) ((#x6000) 'block-special) ((#x1000) 'fifo) (else 'socket))
                   (get 1) (get 2) (seconds->time (+ (get 3) (/ (get 4) 1e9))))))
(define-same (|##file-info| file-info) (|##file-info-type| file-info-type) (|##file-info-mode| file-info-mode) (|##file-info-size| file-info-size)
  (|##file-info-last-modification-time| file-info-last-modification-time))
(define (file-type path) (file-info-type (file-info path)))
(define (file-size path) (file-info-size (file-info path)))
(define (create-directory path) (check-system (make-directory (path-of path) (if (pair? path) (option permissions: path 511) 511)) 'create-directory path))
(define (rename-file from to . replace?) (check-system (rename-path (path-of from) (path-of to)) 'rename-file from to))
(define (|##rename-file| from to . replace?) (rename-file from to))
(define (|##create-symbolic-link| from to) (check-system (link-path from (path-of to)) 'create-symbolic-link from to))
(define (delete-file path) (check-system (remove-path (path-of path)) 'delete-file path))
(define (|##delete-file| path) (delete-file path))
(define (delete-file-or-directory path . recursively?)
  (if (and (pair? recursively?) (car recursively?))
      (run-program (string->utf8 "rm") (string->utf8 "-r") (string->utf8 "--") (string->utf8 (path-of path)))
      (delete-file path)))
(define (copy-file from to)
  (let ((in (open-binary-input-file (path-of from))) (out (open-binary-output-file (path-of to))))
    (let loop () (let ((b (read-bytevector 65536 in))) (if (not (eof-object? b)) (begin (write-bytevector b out) (loop)))))
    (close-input-port in)
    (close-output-port out)))
(define (|##copy-file| from to) (copy-file from to))
(define (open-output-file x)             ; append: write again what is there
  (let* ((path (path-of x)) (old (if (and (pair? x) (option append: x #f) (file-exists? path)) (call-with-input-file path (lambda (p) (read-line p #f))) #f))
         (port (r7:open-output-file path)))
    (if (string? old) (write-string old port))
    port))
(define (call-with-output-file x f)
  (let* ((port (open-output-file x)) (result (f port))) (close-output-port port) result))
(define (|##call-with-output-file| x f) (call-with-output-file x f))
;; A process runs beside us. What is not redirected is ours. As in Gambit the process itself is the port to read its output and to write its input; here it is
;; the first of these if there is one, and `processes' knows the rest. Not there: terminals. Nobody waits for a process twice: a thread keeps its status.
(host-declare (c "#include <spawn.h>" "#include <fcntl.h>" "#include <string.h>" "#include <signal.h>" "#include <sys/syscall.h>" "extern char **environ;"
  "/* text: the directory, the arguments and the environment, each with a 0 at its end. redirect: 1 input, 2 output, 4 errors. fd: the process as a file, its input, its output */"
  "static int start_process(const char *text, int arguments, int variables, int redirect, int *fd) {"
  "    char **v = malloc((arguments + variables + 2) * sizeof *v); const char *directory = text;"
  "    int in[2] = { -1, -1 }, out[2] = { -1, -1 };"
  "    if (!v) return -ENOMEM;"
  "    for (int i = 0, k = 0; i < arguments + variables; i++) {"
  "        if (i == arguments) v[k++] = NULL;"
  "        text += strlen(text) + 1; v[k++] = (char *)text;"
  "    }"
  "    v[arguments] = v[arguments + variables + (variables > 0)] = NULL;"
  "    if (((redirect & 1) && pipe2(in, O_CLOEXEC)) || ((redirect & 6) && pipe2(out, O_CLOEXEC))) { free(v); return -errno; }"
  "    posix_spawnattr_t a; posix_spawn_file_actions_t f; sigset_t none, usual; pid_t process;"
  "    sigemptyset(&none); sigemptyset(&usual); sigaddset(&usual, SIGINT); sigaddset(&usual, SIGPROF);"
  "    posix_spawnattr_init(&a); posix_spawnattr_setsigmask(&a, &none); posix_spawnattr_setsigdefault(&a, &usual);"
  "    posix_spawnattr_setflags(&a, POSIX_SPAWN_SETSIGMASK | POSIX_SPAWN_SETSIGDEF);"
  "    posix_spawn_file_actions_init(&f); posix_spawn_file_actions_addchdir_np(&f, directory);"
  "    if (redirect & 1) posix_spawn_file_actions_adddup2(&f, in[0], 0);"
  "    if (redirect & 2) posix_spawn_file_actions_adddup2(&f, out[1], 1);"
  "    if (redirect & 4) posix_spawn_file_actions_adddup2(&f, out[1], 2);"
  "    int error = posix_spawnp(&process, v[0], &f, &a, v, variables ? v + arguments + 1 : environ);"
  "    posix_spawn_file_actions_destroy(&f); posix_spawnattr_destroy(&a); free(v);"
  "    if (in[0] >= 0) close(in[0]);"
  "    if (out[1] >= 0) close(out[1]);"
  "    if (error) { if (in[1] >= 0) close(in[1]); if (out[0] >= 0) close(out[0]); return -error; }"
  "    fd[0] = syscall(SYS_pidfd_open, process, 0); fd[1] = in[1]; fd[2] = out[0];"
  "    return process;"
  "}"))
(define-host (start-process (text bytes) (arguments int) (variables int) (redirect int) (fd buffer)) int (c "start_process((const char *)text, arguments, variables, redirect, (int *)fd)"))
(define arguments: (string->keyword "arguments"))
(define directory: (string->keyword "directory"))
(define environment: (string->keyword "environment"))
(define stdin-redirection: (string->keyword "stdin-redirection"))
(define stdout-redirection: (string->keyword "stdout-redirection"))
(define stderr-redirection: (string->keyword "stderr-redirection"))
(define-record-type process (new-process id waiter input output) process? (id process-id) (waiter process-waiter) (input process-input) (output process-output))
(define processes '())                   ; ((port . process) ...)
(define processes-lock (t:new-mutex))
(define (process-of p) (if (process? p) p (let ((x (assq p processes))) (if x (cdr x) #f))))
(define (forget-process! p) (t:mutex-lock! processes-lock) (set! processes (filter (lambda (x) (not (eq? (car x) p))) processes)) (t:mutex-unlock! processes-lock))
(define (open-process settings)
  (define (setting key default) (if (pair? settings) (option key settings default) default))
  (let* ((words (cons (if (pair? settings) (setting path: "") settings) (setting arguments: '()))) (variables (or (setting environment: #f) '())) (fd (make-bytevector 12 0))
         (redirect (+ (if (setting stdin-redirection: #t) 1 0) (if (setting stdout-redirection: #t) 2 0) (if (setting stderr-redirection: #f) 4 0)))
         (text (string->utf8 (apply string-append (map (lambda (s) (string-append s "\x0;")) (cons (path-expand (or (setting directory: #f) (current-directory))) (append words variables)))))))
    (force-output)
    (let ((id (start-process text (length words) (length variables) redirect fd))
          (descriptor (lambda (i) (+ (bytevector-u8-ref fd i) (* 256 (bytevector-u8-ref fd (+ i 1))) (* 65536 (bytevector-u8-ref fd (+ i 2)))))))
      (define (port-on i open)           ; opened anew, by its name
        (let* ((d (descriptor i)) (p (open (string-append "/proc/self/fd/" (r7:number->string d))))) (close-descriptor d) p))
      (if (< id 0) (check-system (- id) 'open-process settings))
      (let* ((input (if (odd? redirect) (port-on 4 r7:open-output-file) #f)) (output (if (> redirect 1) (port-on 8 r7:open-input-file) #f)) (d (descriptor 0))
             (p (new-process id (t:spawn (lambda () (* 256 (%finish-program (list id d))))) input output)) (port (or output input)))
        (if port (begin (t:mutex-lock! processes-lock) (set! processes (cons (cons port p) processes)) (t:mutex-unlock! processes-lock)))
        (or port p)))))
(define (process-pid p) (process-id (process-of p)))
(define process-status
  (case-lambda ((p) (t:thread-join (process-waiter (process-of p))))
               ((p timeout default) (t:thread-join (process-waiter (process-of p)) (if (time? timeout) (max 0 (- (time->seconds timeout) (time->seconds (current-time)))) timeout) default))))
(define open-input-process open-process)
(define open-output-process open-process)
(define (|##shell-command| command) (run-program (string->utf8 "sh") (string->utf8 "-c") (string->utf8 command)))

;; ---- Lists, strings, numbers
(define (remq x l) (filter (lambda (y) (not (eq? x y))) l))
(define (take l n) (if (= n 0) '() (cons (car l) (take (cdr l) (- n 1)))))
(define (drop-right l n) (take l (- (length l) n)))
(define (|##last| l) (last l))
(define (|##list->values| l) (apply values l))
(define (string-prefix? p s) (prefix? p s))
(define (string-suffix? p s) (let ((n (string-length s)) (m (string-length p))) (and (<= m n) (string=? p (substring s (- n m) n)))))
(define (|##string-prefix?| p s) (string-prefix? p s))
(define (|##string-suffix?| p s) (string-suffix? p s))
(define (|##string-contains| s part)     ; where, or #f
  (let ((n (string-length s)) (m (string-length part)))
    (let loop ((i 0)) (cond ((> (+ i m) n) #f) ((string=? part (substring s i (+ i m))) i) (else (loop (+ i 1)))))))
(define (|##string-set!| s i c) (string-set! s i c))
(define (|##char=?| a b) (char=? a b))
(define (|##gensym| . prefix) (apply gensym prefix))
(define (|##fxmax| a . l) (apply max a l))
(define (|##least-fixnum|) |##min-fixnum|)
(define (|##cpxnum?| x) (and (number? x) (not (real? x))))
(define (|##ratnum?| x) (and (number? x) (exact? x) (not (integer? x))))
(define (|##mutable?| x) (or (bytevector? x) (string? x) (may-change? x)))      ; Gerbil asks before each store into those
(define (may-change? x) (not (or (symbol? x) (keyword? x) (number? x) (|##special?| x))))
(define (inexact->exact x) (exact x))
(define (bitwise-and . l) (apply integer:and l))
(define (bitwise-ior . l) (apply integer:ior l))
(define (arithmetic-shift n k) (integer:shift n k))
(define (condition-variable-signal! c) (s18:condition-variable-signal! (condition-variable-of c)))

;; Only loaded files ask for these.
(define (|##box?| x) (box? x))
(define (|##unbox| x) (unbox x))
(define (|##bignum?| x) (and (number? x) (exact? x) (integer? x) (not (fixnum? x))))
(define (with-input-from-port port thunk) (|##parameterize1| current-input-port port thunk))
(define (with-output-to-port port thunk) (|##parameterize1| current-output-port port thunk))
(define (with-input-from-string s thunk) (with-input-from-port (open-input-string s) thunk))
(define (with-input-from-file path thunk)
  (let* ((port (open-input-file (path-of path))) (result (with-input-from-port port thunk))) (close-port port) result))
(define (read-file-string path) (let ((s (call-with-input-file path (lambda (port) (read-line port #f))))) (if (eof-object? s) "" s)))
