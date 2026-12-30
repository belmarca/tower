;; The cold file of a program for WebAssembly (--cold, docs/SIDE-MODULES.md): the procedures that a profile did not see are in a second file,
;; which is loaded when the first of them is called. It is the same program: the second file imports the memory, the table, the globals and the
;; functions that it calls from the first, and fills its own slots of the table. In the first file a small function, a stub, takes the number and
;; the slot of each such procedure that is called from there: it loads the second file, or waits for it, and calls what is in the slot then.
;;
;; --cold-record makes a program that notes which procedures run (tower.js writes them to $TOWER_PROFILE); --cold NAMES splits by such a list.
;; A line -name of the list makes a procedure cold, though it ran.

(define (wasm-splitting?) (and wasm? (or wasm-cold-names wasm-cold-record?)))

;; Procedures that are never cold. The wait for the file and everything that it refers to, in any way, but raising errors: it must not need
;; what it is waiting for. And raising errors, what the compiler itself calls, and what the runtime calls, with what these call directly.
(define wasm-raising '(%trap raise raise-continuable error))
(define wasm-never-cold '(%detached %joined %on-error))

;; A procedure that JavaScript calls during a call cannot wait. Where the file can be had at once it is loaded then; else there is an error,
;; which the call raises as any other. That is also so for a call of a sync function when the program is not in a call (src/host-js.scm).
;; What such a call goes through must be there: the glue of each define-host that calls back or gives out a sync function, and what takes
;; an error out of it (%js-back). What the procedures that JavaScript is given call, nobody knows: the profile has to see them. It notes which
;; run during such a call, as "!name", and those are never cold. And what raises and reports an error must be there as well, with all that it
;; refers to: an error in such a call goes to its caller.
(define (wasm-callback-procedures procs)
  (define (gives-sync? f) (any (lambda (p) (and (js-function-type? (cdr p)) (js-sync-type? (cdr p)))) (js-function-params f)))
  (define ops (map (lambda (f) (js-op (js-function-number f))) (filter (lambda (f) (or (js-function-calls-back f) (gives-sync? f))) js-functions)))
  (define (mentions? x)
    (cond ((symbol? x) (memq x ops))
          ((pair? x) (and (not (eq? (car x) 'quote)) (or (mentions? (car x)) (mentions? (cdr x)))))
          (else #f)))
  (if (null? ops) '()
      (cons "%js-back" (map (lambda (p) (symbol->string (cadr p))) (filter (lambda (p) (mentions? (list-ref p 5))) procs)))))

;; The procedures that what waits refers to. procs: of the program, as src/backend-wasm.scm gets them; candidates: their names.
(define (wasm-waiting-procedures candidates procs)
  (define bodies (make-table))
  (define seen (make-table))
  (define (refer! name)
    (if (and (table-ref candidates name #f) (not (table-ref seen name #f)))
        (begin (table-set! seen name #t)
               (let walk ((x (list-ref (table-ref bodies name #f) 5)))
                 (cond ((symbol? x) (if (not (memq x wasm-raising)) (refer! (symbol->string x))))
                       ((and (pair? x) (not (eq? (car x) 'quote))) (walk (car x)) (walk (cdr x))))))))
  (define callbacks (wasm-callback-procedures procs))
  (for-each (lambda (p) (table-set! bodies (symbol->string (cadr p)) p)) procs)
  (for-each refer! (cons "%cold-wait" (if (null? callbacks) '() (append (map symbol->string (cons '%on-error wasm-raising)) callbacks))))
  (table-keys seen))

(define wasm-calls-of (make-table))       ; index of a function -> its calls, as wasm-late-calls
(define wasm-refs-of (make-table))        ; and what it may refer to, as wasm-asm-refs
(define wasm-rooted '())                  ; labels that trees of the runtime take the slot of
(define wasm-recorded '())                ; --cold-record: names of procedures, the last one first
(define wasm-recorded-number (make-table))

(define (wasm-procedure-name-of function-name)
  (let ((space (string-index function-name #\space)))
    (if space (substring function-name 0 space) function-name)))

(define (wasm-cold-reset!)
  (set! wasm-calls-of (make-table)) (set! wasm-refs-of (make-table)) (set! wasm-rooted '()) (set! wasm-recorded '()) (set! wasm-recorded-number (make-table)))

;; Called by wasm-define-function!: what was added to wasm-late-calls while f was assembled.
(define (wasm-note-calls! f before)
  (table-set! wasm-refs-of (wasm-function-index f) wasm-asm-refs)
  (table-set! wasm-calls-of (wasm-function-index f)
              (let loop ((l wasm-late-calls)) (if (eq? l before) '() (cons (car l) (loop (cdr l)))))))
(define (wasm-calls f) (table-ref wasm-calls-of (wasm-function-index f) '()))

;; --cold-record: the statements that come first in a procedure's function, if it is one of the candidates.
(define (wasm-record-statements candidates name)
  (let ((procedure (wasm-procedure-name-of name)))
    (if (not (table-ref candidates procedure #f)) '()
        (let ((n (or (table-ref wasm-recorded-number procedure #f)
                     (let ((n (table-count wasm-recorded-number)))
                       (table-set! wasm-recorded-number procedure n)
                       (set! wasm-recorded (cons procedure wasm-recorded))
                       n))))
          ;; 1: it has run; 3: during a call from JavaScript, too
          `((i32.store8 ,n (global.get wasm-profile)
                        ,(if (null? js-functions) '(i 1)
                             `(i32.or (i32.load8_u ,n (global.get wasm-profile))
                                      (i32.add (i 1) (i32.shl (i32.ne (global.get depth) (i 0)) (i 1)))))))))))

;; The list of --cold: two tables, of the hot and of those that are forced to be cold. "!name" ran during a call from JavaScript, which cannot
;; wait: it is hot whatever else the list says. Names are what the compiler makes, so some are lost when the program changes, and what they
;; named goes into the second file unless something else keeps it: say how many, loudly. None at all of them: it is the list of another program.
(define (wasm-read-profile candidates)
  (define hot (make-table))
  (define forced (make-table))
  (define during-calls '())
  (define names 0)
  (define lost '())                       ; the last one first
  (for-each (lambda (line)
              (if (not (string=? line ""))
                  (let* ((mark (string-ref line 0))
                         (name (if (or (char=? mark #\-) (char=? mark #\!)) (substring line 1 (string-length line)) line)))
                    (set! names (+ names 1))
                    (cond ((not (table-ref candidates name #f)) (set! lost (cons name lost)))
                          (else (if (char=? mark #\!) (set! during-calls (cons name during-calls)))
                                (table-set! (if (char=? mark #\-) forced hot) name #t))))))
            (map string-trim (string-split (read-file wasm-cold-names) #\newline)))
  (if (pair? lost)
      (let* ((n (length lost)) (none? (= n names)))
        (write-string
         (string-append (if none? "error: " "warning: ") wasm-cold-names ": " (number->string n) " of " (number->string names)
                        " names not found in the program; the list is stale: record it again. The first of them:\n"
                        (apply string-append (let first ((l (reverse lost)) (k 5)) (if (or (null? l) (= k 0)) '() (cons (string-append "  " (car l) "\n") (first (cdr l) (- k 1)))))))
         stderr)
        (if none? (exit 65))))
  (for-each (lambda (name) (table-set! hot name #t) (table-delete! forced name)) during-calls)
  ;; A handler runs only when something fails, so no recording sees it: with a "!" procedure, all the lambdas lexically in it stay, too.
  (for-each (lambda (name)
              (if (wasm-inside? name (lambda (p) (and (not (string=? p "%main")) (member p during-calls))))
                  (begin (table-set! hot name #t) (table-delete! forced name))))
            (table-keys candidates))
  (cons hot forced))

;; Is the procedure of that name a lambda lexically inside one for which outer? is true? Their names are outer/inner.
(define (wasm-inside? name outer?)
  (let loop ((i (- (string-length name) 1)))
    (and (> i 0)
         (or (and (char=? (string-ref name i) #\/) (outer? (substring name 0 i))) (loop (- i 1))))))
;; The library's procedures through which errors go: they, what they call and the lambdas in all of these stay.
(define wasm-error-path '(%trap raise raise-continuable error %on-error with-exception-handler with-exception-catcher))
(define (wasm-error-path? name)         ; "with-exception-catcher", "(gambit)with-exception-catcher"
  (let* ((close (and (> (string-length name) 0) (char=? (string-ref name 0) #\() (string-index name #\))))
         (start (cond (close (+ close 1)) ((string-prefix? "r7:" name) 3) (else 0)))
         (short (substring name start (string-length name))))
    (any (lambda (s) (string=? short (symbol->string s))) wasm-error-path)))
;; The procedures that are cold: a table of their names. functions: all of them; runtime?: is f one of the runtime, or a general function?
(define (wasm-cold-procedures candidates procs functions not-a-procedure?)
  (define profile (wasm-read-profile candidates))
  (define hot (car profile))
  (define forced (cdr profile))
  (define callees (make-table))           ; procedure -> names of the procedures that its functions call
  (define roots (map symbol->string (append wasm-raising wasm-never-cold wasm-rooted)))
  (for-each (lambda (f)
              (let ((from (if (not-a-procedure? f) #f (wasm-procedure-name-of (wasm-function-name f)))))
                (for-each (lambda (call)
                            (let ((to (wasm-procedure-name-of (wasm-function-name (cddr call)))))
                              (cond ((not (table-ref candidates to #f)) #f)
                                    (from (table-set! callees from (cons to (table-ref callees from '()))))
                                    ;; called by the runtime, not by a procedure of this program
                                    ((not (string-suffix? " (any arguments)" (wasm-function-name f))) (set! roots (cons to roots))))))
                          (wasm-calls f))))
            functions)
  (let ((never (make-table)))
    (for-each (lambda (name) (table-set! never name #t)) (wasm-waiting-procedures candidates procs))
    (let visit ((l roots))
      (for-each (lambda (name)
                  (if (not (table-ref never name #f))
                      (begin (table-set! never name #t) (visit (table-ref callees name '())))))
                l))
    ;; the error path, with the lambdas in its procedures
    (let ((path (make-table)))
      (let visit ((l (filter wasm-error-path? (table-keys candidates))))
        (for-each (lambda (name)
                    (if (not (table-ref path name #f))
                        (begin (table-set! path name #t) (table-set! never name #t) (visit (table-ref callees name '())))))
                  l))
      (let again ()
        (let ((more (filter (lambda (name) (and (not (table-ref path name #f))
                                                (wasm-inside? name (lambda (p) (and (not (string=? p "%main")) (table-ref path p #f))))))
                            (table-keys candidates))))
          (when (pair? more)
            (for-each (lambda (name) (table-set! path name #t) (table-set! never name #t)) more)
            (for-each (lambda (name) (for-each (lambda (c) (table-set! never c #t)) (table-ref callees name '()))) more)
            (again)))))
    (let ((cold (make-table)))
      (for-each (lambda (name)
                  (if (and (not (table-ref never name #f)) (or (not (table-ref hot name #f)) (table-ref forced name #f)))
                      (table-set! cold name #t)))
                (table-keys candidates))
      cold)))

;; 1 if the second file is there, having loaded it if that could be done at once (tower.js: path_readlink with -4).
(define (wasm-cold-runtime)
  `(($wasm-cold-now () "i" ()
      (drop (call path_readlink (i -4) (i 0) (i 0) (i 0) (i 0) (i 24)))
      (if (i32.load 0 (i 24)) ((global.set wasm-cold-there (i 1))))
      (return (i32.load 0 (i 24))))
;; (%wasm-cold-load slot reporting), for lib/cold.scm, when the stub of that slot could not load the file at once: 0, it is there; -1, it cannot
    ;; be had; -2, it is of another build; else the number of a promise for it (-5, which gets the slot too, to say what waits). reporting: 1 while the error that it could not be loaded is
    ;; reported; if the file cannot be had then, outside a call, the program ends. During a call from JavaScript, where nothing can wait: -2, or the name of the procedure (-6).
    (procedure (%wasm-cold-load what reporting) ((bytes i) (n i))
      ,@(if (null? js-functions) '()
            `((if (global.get depth)
                  ((drop (call path_readlink (i -5) (i32.wrap_i64 ,(wasm-unfix 'reporting)) (i 1) (i32.wrap_i64 ,(wasm-unfix 'what)) (i 0) (i 24)))
                   (set n (i32.load 0 (i 24)))
                   (if (i32.eq n (i -2)) (,(wasm-return-word (wasm-fix '(i64.extend_i32_s n)))))
                   ,(wasm-space-for '(i 1040))
                   (drop (call path_readlink (i -6) (i32.wrap_i64 ,(wasm-unfix 'what)) (i 0) (i32.add hp (i 8)) (i 1023) (i 24)))
                   (set bytes (i32.load 0 (i 24)))
                   ,(wasm-return-word '(call $intern (i32.add hp (i 8)) bytes))))))
      (drop (call path_readlink (i -5) (i32.wrap_i64 ,(wasm-unfix 'reporting)) (i 0) (i32.wrap_i64 ,(wasm-unfix 'what)) (i 0) (i 24)))
      (if (i32.eqz (i32.load 0 (i 24))) ((global.set wasm-cold-there (i 1))))
      ,(wasm-return-word (wasm-fix '(i64.extend_i32_s (i32.load 0 (i 24))))))))

;; The stub of f: the file is loaded now if it can be; else the arguments are saved as for a collection, and the thread waits (%cold-wait).
(define (wasm-cold-save-function signature)
  (or (table-ref wasm-cold-saves signature #f)
      (let* ((n (string-length signature)) (k (- n 3)) (size (* 8 (+ k 2)))
             (save (wasm-new-function (string-append "cold " signature) (string-append (substring signature 0 (- n 1)) "L>")))
             (wait (wasm-entry-function '%cold-wait)))
        (wasm-retry-function signature)         ; its other half takes the arguments out of the frame and calls
        (table-set! wasm-cold-saves signature save)
        (wasm-define-function! save '() '()
          `((set 0 (i32.sub (local.get 0) (i ,size)))
            (i64.store 0 (local.get 0) ,(wasm-frame-word (table-ref wasm-restarts signature #f)))
            (i64.store 8 (local.get 0) (local.get ,(+ k 2)))
            ,@(map (lambda (i) `(i64.store ,(* 8 (+ i 2)) (local.get 0) (local.get ,(+ i 2)))) (iota k))
            (return_call ,wait (local.get 0) (local.get 1) (l 5) (local.get ,(+ k 2)))))        ; which slot it is
        save)))
(define wasm-cold-saves (make-table))

(define (wasm-make-stub! f)
  (let* ((signature (wasm-function-signature f)) (slot (wasm-slot-of f))
         (parameters (map (lambda (i) `(local.get ,i)) (iota (- (string-length signature) 1)))))
    (wasm-define-function! f '() '()
      `((if (i32.eqz (global.get wasm-cold-there))
            ((if (i32.eqz (call $wasm-cold-now))
                 ((return_call ,(wasm-cold-save-function signature) ,@parameters (l (fix ,slot)))))))
        (return_call_indirect ,signature ,@parameters (i ,slot))))))

(define (wasm-patch-calls! calls index-of)
  (for-each (lambda (call)
              (let ((string (wasm-bytes-string (car call))) (position (cadr call)) (n (index-of (cddr call))))
                (let loop ((i 0))
                  (when (< i 5)
                    (byte-set! string (+ position i) (bitwise-or (if (< i 4) 128 0) (bitwise-and (shift-right n (* 7 i)) 127)))
                    (loop (+ i 1))))))
            calls))

;; The second file is beside the first: name.wasm, name.cold.wasm.
(define (wasm-cold-file-name output digest)
  (let ((end (if wasm-cold-digest-name? (string-append ".cold." digest) ".cold")))
    (if (string-suffix? ".wasm" output) (string-append (substring output 0 (- (string-length output) 5)) end ".wasm") (string-append output end))))

(define (wasm-run-todo!)
  (let loop () (when (pair? wasm-todo) (let ((write! (car wasm-todo))) (set! wasm-todo (cdr wasm-todo)) (write!) (loop)))))

;; What of the second file the first one has to know: the functions that need a stub, and the static data that nothing in the first file refers
;; to, which can then wait. The first file has: the functions that stay, the symbols, the descriptions, and what these lead to. A function that
;; moves needs a stub if something there calls it or holds its slot; the second file fills the slots of the others when it comes.
;; forced: functions that need a stub in any case. Returns (needs-stub . ((first . end) ...)), the ranges of words of the data that move.
(define (wasm-cold-reach functions in-cold forced)
  (define data (image-data c-image))
  (define size (array-size data))
  (define starts (list->vector (reverse image-starts)))        ; where the objects begin, ascending
  (define count (vector-length starts))
  (define reached (make-vector count #f))
  (define needs-stub (make-table))        ; index of a function -> #t
  (define by-slot (make-vector wasm-slot-count #f))
  (define todo '())                       ; objects whose words are to be looked at
  (define (object-of i)                   ; the last one that begins at or before word i
    (let loop ((low 0) (high (- count 1)))
      (if (= low high) low
          (let ((middle (quotient (+ low high 1) 2)))
            (if (<= (vector-ref starts middle) i) (loop middle high) (loop low (- middle 1)))))))
  (define (word-of! i)
    (if (< i size)
        (let ((k (object-of i)))
          (if (not (vector-ref reached k)) (begin (vector-set! reached k #t) (set! todo (cons k todo)))))))
  (define (function! f) (if (table-ref in-cold (wasm-function-index f) #f) (table-set! needs-stub (wasm-function-index f) #t)))
  (define (slot! n) (if (< n (vector-length by-slot)) (let ((f (vector-ref by-slot n))) (if f (function! f)))))
  (define (look! w)                       ; a word of the image
    (match w
      (('pointer index tag array) (if (eq? array data) (word-of! index)))
      (('code label) (slot! (wasm-closure-code-slot label)))
      (('other-code label) (slot! (wasm-slot-of (wasm-general-function label))))
      (_ #f)))
  (for-each (lambda (f) (if (wasm-function-slot f) (vector-set! by-slot (wasm-function-slot f) f))) functions)
  (for-each (lambda (f)
              (if (not (table-ref in-cold (wasm-function-index f) #f))
                  (begin
                    (for-each (lambda (call) (function! (cddr call))) (wasm-calls f))
                    (for-each (lambda (r)
                                (cond ((< r 0) (slot! (- -1 r)))
                                      ((and (>= r wasm-base) (< r (+ wasm-base (* 8 size)))) (word-of! (quotient (- r wasm-base) 8)))))
                              (table-ref wasm-refs-of (wasm-function-index f) '())))))
            functions)
  (for-each function! forced)
  (for-each (lambda (e) (look! (cdr e))) (table->list (image-symbols c-image)))   ; all of them: string->symbol has to find them
  (let loop ((i 0)) (when (< i (array-size wasm-info)) (look! (vector-ref (array-words wasm-info) i)) (loop (+ i 1))))
  (let visit ()
    (when (pair? todo)
      (let* ((k (car todo)) (end (if (< (+ k 1) count) (vector-ref starts (+ k 1)) size)))
        (set! todo (cdr todo))
        (let loop ((i (vector-ref starts k))) (when (< i end) (look! (vector-ref (array-words data) i)) (loop (+ i 1))))
        (visit))))
  (cons needs-stub
        (let loop ((k (- count 1)) (ranges '()))
          (if (< k 0) ranges
              (let ((start (vector-ref starts k)) (end (if (< (+ k 1) count) (vector-ref starts (+ k 1)) size)))
                (loop (- k 1) (cond ((vector-ref reached k) ranges)
                                    ((and (pair? ranges) (= (car (car ranges)) end)) (cons (cons start (cdr (car ranges))) (cdr ranges)))
                                    (else (cons (cons start end) ranges)))))))))

;; The segments for the bytes of s from `from' to `to', which belong at wasm-base + that: without the longer runs of zeros, as memory starts so.
(define (wasm-data-segments s from to)
  (define (zero? i) (char=? (string-ref s i) #\nul))
  (let loop ((i from) (segments '()))
    (cond ((= i to) (reverse segments))
          ((zero? i) (loop (+ i 1) segments))
          (else (let run ((j (+ i 1)) (end (+ i 1)))           ; end: after the last byte that is not zero
                  (if (and (< j to) (< (- j end) 16))
                      (run (+ j 1) (if (zero? j) end (+ j 1)))
                      (loop end (cons (cons (+ wasm-base i) (substring s i end)) segments))))))))

;; Which functions and data move, and the stubs for them. Before the data and the table of descriptions are made: a stub may take a slot.
;; Returns what wasm-write-split needs: the functions that move, with their code and calls, which of them have a stub, and the data that moves.
(define (wasm-make-stubs! cold forced)
  (define (cold? f) (table-ref cold (wasm-procedure-name-of (wasm-function-name f)) #f))
  (define all (reverse wasm-functions))
  (define moved (filter cold? all))
  (define in-cold (make-table))           ; index of a function -> #t
  (for-each (lambda (f) (table-set! in-cold (wasm-function-index f) #t)) moved)
  (let* ((reach (wasm-cold-reach all in-cold forced))
         (needs-stub (car reach))
         (bodies (map (lambda (f) (list f (wasm-function-code f) (wasm-calls f))) moved)))
    (for-each (lambda (f) (if (table-ref needs-stub (wasm-function-index f) #f) (wasm-make-stub! f))) moved)
    (wasm-run-todo!)
    (list bodies in-cold needs-stub (cdr reach))))

;; (name kind index) ...: the first of each name.
(define (wasm-distinct-exports l)
  (define seen (make-table))
  (filter (lambda (e) (and (not (table-ref seen (car e) #f)) (begin (table-set! seen (car e) #t) #t))) l))

;; Writes the first file to port and the second beside it. exports: of the first, but functions, given when it is numbered.
(define (wasm-write-split split port data pages exports custom)
  (define first-bytes #f)
  (define bodies (car split))
  (define in-cold (cadr split))
  (define needs-stub (caddr split))
  (define cold-ranges (cadddr split))     ; words of the data
  (define all-data (substring (wasm-bytes-string data) 0 (wasm-bytes-fill data)))
  (define first-data                      ; all but those words
    (let loop ((from 0) (ranges cold-ranges) (segments '()))
      (if (null? ranges)
          (apply append (reverse (cons (wasm-data-segments all-data from (string-length all-data)) segments)))
          (loop (* 8 (cdr (car ranges))) (cdr ranges) (cons (wasm-data-segments all-data from (* 8 (car (car ranges)))) segments)))))
  (define second-data (apply append (map (lambda (r) (wasm-data-segments all-data (* 8 (car r)) (* 8 (cdr r)))) cold-ranges)))
  (define wasi (map (lambda (e) (let ((place (or (wasm-import-place (car e)) (cons "wasi_snapshot_preview1" (symbol->string (car e))))))
                                  (list (car place) (cdr place) 0 (cdr e))))
                    wasm-imports))
  (define (moved? f) (table-ref in-cold (wasm-function-index f) #f))
  (define absent (wasm-new-function "not loaded" ">"))           ; in the slots that only the second file fills
  (define main (filter (lambda (f) (or (not (moved? f)) (table-ref needs-stub (wasm-function-index f) #f))) (reverse wasm-functions)))
  (define main-calls (map wasm-calls main))
  (define ours (make-table))             ; old index of a function of the second file -> its body
  (define wanted '())                     ; what the second file calls of the first
  (define wanted? (make-table))
  (for-each (lambda (body) (table-set! ours (wasm-function-index (car body)) body)) bodies)
  (for-each (lambda (body)
              (for-each (lambda (call)
                          (let ((to (cddr call)))
                            (if (not (or (table-ref ours (wasm-function-index to) #f) (table-ref wanted? (wasm-function-index to) #f)))
                                (begin (table-set! wanted? (wasm-function-index to) #t) (set! wanted (cons to wanted))))))
                        (caddr body)))
            bodies)
  (let* ((wanted (reverse wanted))
         ;; the callees of the second file, by their old numbers, before the first is numbered anew
         (targets (map (lambda (body) (map (lambda (call) (wasm-function-index (cddr call))) (caddr body))) bodies))
         (old-of-wanted (map wasm-function-index wanted))
         (old-of-bodies (map (lambda (body) (wasm-function-index (car body))) bodies)))
  (wasm-define-function! absent '() '() '())
  (let ((number (make-table)) (first (length wasi)))
    (for-each (lambda (f i) (table-set! number (wasm-function-index f) (+ first i))) main (iota (length main)))
    (for-each (lambda (calls) (wasm-patch-calls! calls (lambda (to) (table-ref number (wasm-function-index to) #f)))) main-calls)
    (for-each (lambda (f) (set-wasm-function-index! f (table-ref number (wasm-function-index f) #f))) main)
    (set-wasm-function-index! absent (+ first (length main)))
    (let ((slots (make-vector wasm-slot-count absent)))
      (for-each (lambda (f) (if (wasm-function-slot f) (vector-set! slots (wasm-function-slot f) f))) main)
      (set! first-bytes (wasm-written (lambda (port) (wasm-write-sections port wasi (append main (list absent)) wasm-slot-count pages
        (map (lambda (g) (list (car g) (cadr g) (caddr g) #t)) wasm-globals)
        (wasm-distinct-exports     ; what a program with modules exports names the globals and the table, too
         (append (exports)
                 (map (lambda (g i) (list (symbol->string (car g)) 3 i)) wasm-globals (iota (length wasm-globals)))
                 (list (list "funcref" 1 0))
                 (map (lambda (f) (list (string-append "f:" (wasm-function-name f)) 0 (wasm-function-index f))) wanted)))
        '(i 1) (cdr (vector->list slots)) 'segments first-data custom)))))
    ;; The second file
    (let* ((imports (append wasi
                            (list (list "main" "memory" 2 #f) (list "main" "funcref" 1 #f))
                            (map (lambda (g) (list "main" (symbol->string (car g)) 3 (list (cadr g) #t))) wasm-globals)
                            (map (lambda (f) (list "main" (string-append "f:" (wasm-function-name f)) 0 (wasm-function-signature f))) wanted)))
           (defined (map (lambda (body) (make-wasm-function (wasm-function-name (car body)) (wasm-function-signature (car body)) #f
                                                            (wasm-function-slot (car body)) (cadr body)))
                         bodies))
           (new (make-table)))
      (for-each (lambda (f old i) (table-set! new old (+ first i))) wanted old-of-wanted (iota (length wanted)))
      (for-each (lambda (f old i) (set-wasm-function-index! f (+ first (length wanted) i)) (table-set! new old (wasm-function-index f)))
                defined old-of-bodies (iota (length defined)))
      (for-each (lambda (body olds)
                  (let loop ((calls (caddr body)) (olds olds))
                    (when (pair? calls)
                      (wasm-patch-calls! (list (car calls)) (lambda (to) (table-ref new (car olds) #f)))
                      (loop (cdr calls) (cdr olds)))))
                bodies targets)
      (let* ((second-bytes (wasm-written (lambda (port)
                                           (wasm-write-sections port imports defined #f #f '() '() #f (wasm-segments defined) 'segments second-data '()))))
             (digest (wasm-cold-digest first-bytes second-bytes))
             (out (open-output-file (wasm-cold-file-name wasm-output-name digest))))
        (write-string first-bytes port)
        (write-string (wasm-cold-section (if wasm-cold-digest-name? (string-append digest " name") digest)) port)
        (write-string second-bytes out)
        (write-string (wasm-cold-section digest) out)
        (close-output-port out))))))

;; Both files carry the digest of what they are, in a custom section "cold": tower.js refuses a second file of another build, as imports by name
;; would link it, and its slots and data would be wrong. Of both, not only of the first: a change that leaves the first as it is gives a new name
;; with --cold-digest-name too, under which the second may be kept for ever. No time goes into it, so a build can be repeated.
(define (wasm-cold-digest first second)
  (number->string (bitwise-and (content-hash (string-append first second)) #xffffffffffff) 16))
(define (wasm-cold-section text) (wasm-custom-section "cold" text))
(define (wasm-custom-section name text)
  (let ((body (wasm-new-bytes)) (out (wasm-new-bytes)))
    (wasm-put-name! body name)
    (wasm-put-string! body text)
    (wasm-put-byte! out 0)
    (wasm-put-unsigned! out (wasm-bytes-fill body))
    (wasm-put-bytes! out body)
    (substring (wasm-bytes-string out) 0 (wasm-bytes-fill out))))
(define (wasm-written write!)
  (let ((port (open-output-string))) (write! port) (get-output-string port)))

;; The elements of a table that is not ours: a segment for each run of slots.
(define (wasm-segments functions)
  (define by-slot (sort (filter wasm-function-slot functions) (lambda (a b) (< (wasm-function-slot a) (wasm-function-slot b)))))
  (let loop ((l by-slot) (run '()) (segments '()))
    (define (finished) (if (null? run) segments (cons (cons (wasm-function-slot (car (reverse run))) (reverse run)) segments)))
    (cond ((null? l) (reverse (finished)))
          ((and (pair? run) (= (wasm-function-slot (car l)) (+ (wasm-function-slot (car run)) 1))) (loop (cdr l) (cons (car l) run) segments))
          (else (loop (cdr l) (list (car l)) (finished))))))
