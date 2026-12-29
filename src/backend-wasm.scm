;; The back end for WebAssembly: IR -> the bytes of a module, by wasm.scm. No C compiler, no assembler and no linker takes part.
;;
;; It has the shape of the back end for C. A procedure becomes several functions ("segments") that tail-call each other: one for its
;; entry, one for each place a call returns to, and one for each loop or join point that is reached from another segment.
;; Frames are on our own stack, in memory, and look like those of runtime/c: so continuations are what they are there.
;; Values are the same words, too (docs/VALUES.md); only a code address is a number in the table of functions, 8 * n, plus the tag in frames.
;;
;; What differs: any number of arguments are parameters, if the procedure is known or says that it takes so many; and the variables of
;; a loop or join, too, doubles as doubles. Where neither is the case, arguments are in memory, `more', and the number of them in argc.
;;
;; The analysis is that of the C back end: where tests for space are (`place-tests', `segment-cost'), what is live, and how closures look.
;; If such a test fails, the arguments of the function are saved in a frame, and it starts again after the collection: `retry-function'.
;; Nothing may have happened before it. A loop that tests jumps to a function of its own to do so.

(define wasm? #f)                        ; --wasm: this is the back end

;; ---- Functions ------------------------------------------------------------------------------------------

(define wasm-entries (make-table))       ; label of a procedure -> function, with the arguments as parameters
(define wasm-general (make-table))       ; the same, for calls with the arguments in `more'
(define wasm-named (make-table))         ; name -> function: of the runtime, and low-level procedures
(define wasm-runtime '())                ; ((name parameters result variables . statements) ...)
(define wasm-todo '())                   ; what remains to be written: procedures without arguments
(define missing-in-wasm '())             ; names, for a note to the user
(define rest-labels (make-table))        ; label -> does it have a rest parameter?
(define parameter-counts (make-table))   ; label -> number of parameters, with that

(define (later! f) (set! wasm-todo (cons f wasm-todo)))
(define (procedure-signature n) (string-append "iiL" (make-string n 76) ">"))         ; sp hp self argument ...

(define (entry-function label)
  (or (table-ref wasm-entries label #f)
      (and side-module (table-ref base-entries label #f)      ; the program's: imported; WebAssembly checks that it takes as many
           (let ((f (new-import (string-append "entry:" (symbol->string label)) (procedure-signature (table-ref base-entries label #f)))))
             (table-set! wasm-entries label f)
             f))
      (if (table-has? parameter-counts label)
          (let ((f (new-function (symbol->string label) (procedure-signature (table-ref parameter-counts label #f)))))
            (table-set! wasm-entries label f)
            f)
          (runtime-function (symbol-append '$ label)))))
;; What the runtime does not have yet ends the program when it is called, and not when it is compiled: the library mentions more than a program uses.
(define (runtime-function name)
  (or (table-ref wasm-named name #f)
      (let* ((e (assq name wasm-runtime)) (label (string->symbol (substring (symbol->string name) 1 (string-length (symbol->string name))))) (known (assq label runtime-procedures))
             (f ((if side-module new-import new-function) (symbol->string name)
                              (cond (e (string-append (list->string (map (lambda (p) (string-ref (symbol->string (cadr p)) 0)) (cadr e))) ">" (caddr e)))
                                    (known (procedure-signature (cadr known)))
                                    (else (error "not in the runtime for WebAssembly:" name))))))
        (table-set! wasm-named name f)
        (if (not side-module) (later! (lambda ()                       ; a module has it from the program
                  (set! asm-test (and e (runtime-test f e)))
                  (if e (let ((variables (append (cadr e) (cadddr e))))
                          (define-function! f (map cadr (cadddr e)) (map car variables) (cddddr e)))
                      (define-function! f '() '() (list (missing (symbol->string label))))))))
        f)))
;; How a function written by hand tests for space, a procedure: bytes -> tree. It must have the parameters of one of the three kinds.
(define asm-test #f)
(define (runtime-test f e)
  (lambda (bytes quiet-test?)         ; quiet: see emit-space-test
    (define parameters (map car (cadr e)))
    `(if ,(if quiet-test? (no-room? bytes) (test-fails? bytes))
         (,@(if quiet-test? '((global.set quiet (i 1))) '())
          ,(cond ((equal? parameters '(sp hp x)) `(return_call $retry-return sp hp x ,bytes))
                 ((equal? parameters '(sp hp self)) (if (assq (string->symbol (substring (function-name f) 1 (string-length (function-name f)))) runtime-procedures)
                                                        (retry-tree f 'sp 'hp parameters bytes)
                                                        `(return_call $retry-general sp hp self (l (fix ,(slot-of f))) ,bytes)))
                 (else (retry-tree f 'sp 'hp parameters bytes)))))))

;; For each signature two functions. One saves the arguments, and the number of the function that got them, in a frame
;;     [the other one] [number of the function] [self] [argument] ...
;; and collects; the other one takes them out again and calls that function.
(define wasm-retries (make-table))       ; signature -> function
(define wasm-restarts (make-table))      ; signature -> the other one
(define (retry-tree f sp hp parameters bytes)      ; parameters: trees, the first two are sp and hp
  `(return_call ,(retry-function (function-signature f)) ,sp ,hp ,@(cddr parameters) ,(code-word `(l (fix ,(slot-of f))) (* 8 (slot-of f))) ,bytes))
(define (retry-function signature)
  (or (table-ref wasm-retries signature #f)
      (let* ((n (string-length signature)) (types (list-tail (string->list (substring signature 0 (- n 1))) 2)) (k (length types)) (size (* 8 (+ k 2)))
             (save (new-function (string-append "retry " signature) (string-append (substring signature 0 (- n 1)) "Li>")))
             (restart (new-function (string-append "restart " signature) "iiL>")))
        (table-set! wasm-retries signature save) (table-set! wasm-restarts signature restart)
        (later! (lambda ()
          (define parameters (append '(#f #f) (map (lambda (t) #f) types) '(#f #f)))
          (write-function! save parameters
            (lambda ()
              (define words (map (lambda (t i) (if (char=? t #\D) (boxed `(local.get ,(+ i 2))) `(local.get ,(+ i 2)))) types (iota k)))
              (set-local! sp `(i32.sub ,sp (i ,size)))
              (out! `(i64.store 0 ,sp ,(frame-word restart)))
              (out! `(i64.store 8 ,sp (local.get ,(+ k 2))))
              (for-each (lambda (w i) (out! `(i64.store ,(* 8 (+ i 2)) ,sp ,w))) words (iota k))
              (out! `(return_call $pause ,sp ,hp (local.get ,(+ k 3))))))
          (write-function! restart '(#f #f #f)
            (lambda ()
              (define f (in-local 'i (slot-in `(i64.load 8 ,sp))))
              (define values (map (lambda (t i)
                                    (let ((w (in-local 'L `(i64.load ,(* 8 (+ i 2)) ,sp)))) (if (char=? t #\D) (in-local 'D (flonum-value w)) w)))
                                  types (iota k)))
              (set-local! sp `(i32.add ,sp (i ,size)))
              (out! `(return_call_indirect ,signature ,sp ,hp ,@values ,f))))))
        save)))

(define (missing what)
  (set! missing-in-wasm (cons what missing-in-wasm))
  `(call $fatal-string (constant ,(string-append "fatal: not in the runtime for WebAssembly yet: " what "\n"))))

;; For calls that do not know what they call: `code' in a closure, or `other-code' (docs/VALUES.md).
(define (general-function label)
  (or (table-ref wasm-general label #f)
      (if (eq? label 'apply) (runtime-function '$apply-many)
          (let ((f (new-function (string-append (symbol->string label) " (any arguments)") "iiL>")))
            (table-set! wasm-general label f)
            (later! (lambda () (define-function! f '(L) '(sp hp self rest)
                                 (append (map (lambda (c) (try-clause (car c) (cadr c) (caddr c)))
                                              (or (table-ref clause-entries label #f)
                                                  (let ((n (table-ref parameter-counts label (cadr (or (assq label runtime-procedures) '(#f 0))))) (rest? (table-ref rest-labels label #f)))
                                                    (list (list (if rest? (- n 1) n) rest? label)))))
                                         '((return_call $wrong-arguments sp hp self))))))
            f))))
(define (try-clause n rest? label)       ; n: required
  (define arguments (map more-argument (iota n)))
  (if rest?
      `(if (i32.ge_u (global.get argc) (i ,n))
           ((set rest (call $rest-list sp hp (i ,n)))
            (return_call ,(entry-function label) sp (i32.add hp (i32.shl (i32.sub (global.get argc) (i ,n)) (i 4))) self ,@arguments rest)))
      `(if (i32.eq (global.get argc) (i ,n)) ((return_call ,(entry-function label) sp hp self ,@arguments)))))

(define (closure-code-slot label)        ; what `(code label)' stands for in a closure
  (slot-of (if (taken-by label) (entry-function label) (general-function label))))

;; ---- Data ------------------------------------------------------------------------------------------------------

(define (word-tree w)                    ; a word of the image, as src/image.scm describes it
  (match w
    (('raw high low) `(l (raw ,high ,low)))
    (('pointer index tag array) (if side-module (module-pointer index tag array) `(l ,(+ (if (eq? array wasm-info) info-place wasm-base) (* 8 index) tag))))
    (('code label) (let ((n (closure-code-slot label))) (code-word `(l (fix ,n)) (* 8 n))))
    (('other-code label) (let ((n (slot-of (general-function label)))) (code-word `(l (fix ,n)) (* 8 n))))))
;; The word of a slot, as frames have it.
(define (frame-word f) (code-word `(l ,(+ 4 (* 8 (slot-of f)))) (+ 4 (* 8 (slot-of f)))))
(define (constant-tree d)
  (cond ((fixnum? d) (if low-level? `(l ,d) `(l (fix ,d))))
        (else (word-tree (shared-constant d)))))
(define (global-place s)
  (if side-module `(i32.add ,(module-symbol (cadr (image-symbol! c-image s))) (i 8))
      `(i ,(+ wasm-base 8 (* 8 (cadr (image-symbol! c-image s)))))))

(define (add-wasm-operations!)           ; those of the runtime's trees that need this file
  (table-set! asm-special 'constant (lambda (x) (constant-tree (cadr x))))
  (table-set! asm-special 'test-space (lambda (x) (asm-test (cadr x) #f)))
  (table-set! asm-special 'test-space-quiet (lambda (x) (asm-test (cadr x) #t)))
  (table-set! asm-special 'start-over (lambda (x) (car (caddr (asm-test (cadr x) #f)))))        ; without a test: see $pause
  (table-set! asm-special 'code (lambda (x) `(l ,(+ 4 (* 8 (slot-of (function-named (cadr x))))))))
  (table-set! asm-special 'entry (lambda (x) `(l (fix ,(slot-of (function-named (cadr x))))))))

;; ---- For debuggers ----------------------------------------------------------------------------------------------

;; Descriptions of procedures and places, as src/backend-c.scm makes them, are in an array of their own. It stands behind the others, and the
;; collector never looks at it. As its place is known only at the end, a frame has the index of a description, in a constant with the byte #xB5;
;; what else can stand there is up to %blame!. The code table has two numbers for each function in the table for indirect calls: the addresses of a description
;; and of the names of what is in its frame, or 0. The first is 1 for those that start a function again after a test (`retry-function').
(define wasm-info #f)                    ; the array
(define info-place 0)                    ; its address, at last
(define wasm-debug-entries '())          ; ((function description names) ...): words of the image, or #f
(define wasm-descriptions (make-table))  ; label -> description
(define no-names #f)                     ; the word for '()
(define (among-descriptions f)           ; what f makes in the image's `info' goes there
  (let ((before (image-info c-image)))
    (set-image-info! c-image wasm-info)
    (let ((result (f))) (set-image-info! c-image before) result)))
(define (note-function! f description names) (set! wasm-debug-entries (cons (list f description names) wasm-debug-entries)))
(define (note-frame! f vars line origin)
  (among-descriptions (lambda () (note-function! f (origin-data origin line) (info-constant! (names-of-frame vars))))))

;; Who is to blame if something fails here: #f, this procedure; (origin spot ...), see `placed' in lower.scm; or (tree . tree), a word
(define wasm-blamed #f)
(define (blamed-tree)
  (define (description word) (if side-module (module-description (cadr word)) `(l ,(+ (* 256 (cadr word)) #xB5))))
  (cond ((not wasm-blamed) (description this-info))
        ((eq? (car wasm-blamed) 'tree) (cdr wasm-blamed))
        (else (description (among-descriptions (lambda () (origin-data (cdr wasm-blamed) #f)))))))
(define (with-blame who f) (let ((before wasm-blamed)) (set! wasm-blamed who) (let ((result (f))) (set! wasm-blamed before) result)))
(define (with-origin origin f) (if (pair? origin) (with-blame (cons 'origin origin) f) (f)))

(define (code-table-rows)                ; one for each slot: (description . names), words of the image; (1 . 0); or #f
  (define rows (make-vector wasm-slot-count #f))
  (define (row! f description names) (if (function-slot f) (vector-set! rows (function-slot f) (cons description names))))
  (for-each (lambda (e) (row! (cdr e) 1 0)) (table->list wasm-restarts))
  (for-each (lambda (e) (let ((d (table-ref wasm-descriptions (car e) #f))) (if d (row! (cdr e) d no-names)))) (table->list wasm-general))
  (for-each (lambda (e) (row! (car e) (cadr e) (caddr e))) wasm-debug-entries)
  rows)
(define (code-table data)                ; puts it there. Returns how many functions it is for
  (define rows (code-table-rows))
  (define (place word) (match word (('pointer index tag _) (+ info-place (* 8 index) tag)) (('raw _ low) low) (_ 0)))
  (for-each (lambda (r)
              (cond ((not r) (put-word! data 0 0))
                    ((eq? (car r) 1) (put-word! data 0 1))
                    (else (put-word! data (place (cdr r)) (place (car r))))))
            (vector->list rows))
  (vector-length rows))

;; ---- The current function -------------------------------------------------------------------------------------------

(define statements '())                  ; the last one first
(define (out! tree) (set! statements (cons tree statements)))
(define (collected f)                     ; what f puts out, as a list
  (let ((before statements))
    (set! statements '()) (f)
    (let ((result (reverse statements))) (set! statements before) result)))

(define local-types '())                 ; of the variables that are no parameters, the last one first
(define local-count 0)                   ; with the parameters
(define local-places (make-table))       ; id of a variable -> tree
(define self-tree #f)
(define labels-around '())               ; joins and loops that a `br' reaches
(define (new-local type)
  (set! local-types (cons type local-types))
  (set! local-count (+ local-count 1))
  `(local.get ,(- local-count 1)))
;; A variable of 128 bits is two locals, (wide low high), and so is its value.
(define (new-variable type) (if (eq? type 'W) (let* ((low (new-local 'L)) (high (new-local 'L))) (list 'wide low high)) (new-local type)))
(define (set-local! place tree)
  (if (eq? (car place) 'wide)
      (begin (out! `(set ,(cadr (cadr place)) ,(cadr tree))) (out! `(set ,(cadr (caddr place)) ,(caddr tree))))
      (out! `(set ,(cadr place) ,tree))))
(define (in-local type tree) (let ((x (new-variable type))) (set-local! x tree) x))
(define (tree-type v) (cond ((flonum-var? v) 'D) ((and low-level? (member (var-type v) '(wide (cell wide)))) 'W) (else 'L)))
(define (local-of v)
  (or (table-ref local-places (var-id v) #f)
      (let ((x (new-variable (tree-type v)))) (table-set! local-places (var-id v) x) x)))

(define sp '(local.get 0))
(define hp '(local.get 1))
(define (hp-moves! n) (set-local! hp `(i32.add ,hp (i ,n))))

(define this-function #f)
(define returned-to? #f)                 ; is it one that a call returns to?

;; Write a function whose parameters are sp, hp, and then these: variables, or #f. body: puts out its statements.
(define (write-function! f parameters body)
  (set! statements '()) (set! local-types '()) (set! labels-around '()) (set! wasm-blamed #f)
  (set! local-places (make-table)) (set! local-count 0)
  (set! this-function f) (set! returned-to? (and (= (length parameters) 3) (eq? (caddr parameters) 'value)))
  (for-each (lambda (p) (if p (table-set! local-places (if (var? p) (var-id p) p) `(local.get ,local-count))) (set! local-count (+ local-count 1))) parameters)
  (let ((code (collected body))) (define-function! f (reverse local-types) '() code)))

;; ---- Numbers ------------------------------------------------------------------------------------------------------------

(define (flonum-word? w) `(i32.and (i32.shr_u (i -926365496) ,(address w)) (i 1)))        ; bit w & 31 of #xC8C8C8C8
(define (flonum-tree? w) `(choose i ,(flonum-word? w) (i 1) ,(kind? w 17)))
(define (unboxed w) `(f64.reinterpret_i64 (i64.rotr (i64.sub ,w (l 3)) (l 4))))
(define (flonum-value w) `(choose D ,(flonum-word? w) ,(unboxed w) (f64.load 6 ,(address w))))
(define (number-value w) `(choose D ,(tag? w 0) (f64.convert_i64_s ,(unfix w)) ,(flonum-value w)))
(define (number-word? w) `(choose i ,(tag? w 0) (i 1) ,(flonum-tree? w)))
(define (boxed x)                        ; the word of a double; it may need a box, if its exponent is extreme
  (let ((x (if (eq? (car x) 'local.get) x (in-local 'D x))) (w (new-local 'L)))
    (set-local! w `(i64.add (i64.rotl (i64.reinterpret_f64 ,x) (l 4)) (l 3)))
    (out! `(if (i32.eqz ,(flonum-word? w))
               ,(collected (lambda ()
                            (out! `(i64.store 0 ,hp (l ,(+ 65536 (* 256 17) 13))))
                            (out! `(f64.store 8 ,hp ,x))
                            (set-local! w (object-at hp))
                            (hp-moves! 16)))))
    w))

;; An atom as a word, or as a double. These trees have no effects, and may be written several times.
(define (word-of a)
  (cond ((pack? a) self-tree)
        ((record? a) (if (flonum-var? a) (boxed (local-of a)) (local-of a)))
        ((eq? (car a) 'proc)
         (if (and side-module (not (table-has? parameter-counts (cadr a))))      ; the program's: the value of the variable
             `(i64.load 0 ,(global-place (cadr a)))
             (word-tree (image-closure! c-image (cadr a)))))
        (else (constant-tree (cadr a)))))
(define (double-of a)
  (cond ((record? a) (if (flonum-var? a) (local-of a) (flonum-value (local-of a))))
        (else `(d ,(if (flonum? (cadr a)) (cadr a) 0.)))))
(define (value-for v a) (if (flonum-var? v) (double-of a) (word-of a)))

(define (both-fixnums a b)
  (define (constant-fixnum? w) (and (eq? (car w) 'l) (pair? (cadr w)) (eq? (car (cadr w)) 'fix)))
  (cond ((constant-fixnum? a) (tag? b 0)) ((constant-fixnum? b) (tag? a 0)) (else (tag? `(i64.or ,a ,b) 0))))

;; r = a op b for the words of fixnums; if that does not fit, what `failed' puts out.
(define (emit-fixnum-operation r op a b failed)
  (case op
    ((+) (set-local! r `(i64.add ,a ,b))
         (out! `(if (i64.lt_s (i64.and (i64.xor ,a ,r) (i64.xor ,b ,r)) (l 0)) ,(collected failed))))
    ((-) (set-local! r `(i64.sub ,a ,b))
         (out! `(if (i64.lt_s (i64.and (i64.xor ,a ,b) (i64.xor ,a ,r)) (l 0)) ,(collected failed))))
    (else
     (let ((x (in-local 'L (unfix a))))
       (out! `(if ,(product-overflows x b) ,(collected failed)))
       (set-local! r `(i64.mul ,x ,b))))))
(define (product-overflows x b)          ; two factors of 32 bits always fit
  `(choose i (i64.eqz (i64.shr_u (i64.or (i64.add ,x (l #x80000000)) (i64.add ,b (l #x80000000))) (l 32))) (i 0) (call $product-overflows ,x ,b)))

(define (emit-trap op a b)               ; op: a tree
  (out! `(return_call ,(runtime-function '$trap) ,sp ,hp ,(blamed-tree) ,op ,a ,b)))
(define (check! c failed) (out! `(if (i32.eqz ,c) ,(collected failed))))

;; The operands of generic arithmetic as doubles.
(define (operand-double a failed)
  (if (double-atom? a) (double-of a)
      (let ((w (word-of a)) (x (new-local 'D)))
        (out! `(if ,(flonum-word? w) ,(collected (lambda () (set-local! x (unboxed w))))
                   ,(collected (lambda () (check! (number-word? w) failed) (set-local! x (number-value w))))))
        x)))

(define (emit-arithmetic x op a b)       ; op: + - * / %negate; x: variable or #f
  (define name (if (eq? op '%negate) '- op))
  (define double? (and x (flonum-var? x)))
  (define r (if x (local-of x) (new-local 'L)))
  (define double-op (cdr (assq op '((+ . f64.add) (- . f64.sub) (* . f64.mul) (%negate . f64.mul) (/ . f64.div)))))
  (define (fail what)                    ; the program only knows (- b)
    (if (eq? op '%negate) (emit-trap (constant-tree what) (word-of b) '(l 5)) (emit-trap (constant-tree what) (word-of a) (word-of b))))
  (define (on-doubles)
    (let* ((p (operand-double a (lambda () (fail name)))) (q (operand-double b (lambda () (fail name)))))
      (set-local! r (if double? (list double-op p q) (boxed (list double-op p q))))))
  (if (or (double-atom? a) (double-atom? b)) (on-doubles)
      (let ((va (word-of a)) (vb (word-of b)))
        (define (on-fixnums)
          (let ((n (if double? (new-local 'L) r)))
            (define (finish!) (if double? (set-local! r `(f64.convert_i64_s ,(unfix n)))))
            (cond ((eq? op '/)
                   (out! `(if (i64.eqz ,vb) ,(collected (lambda () (fail '/)))))
                   (out! `(if ,(quotient-overflows va vb) ,(collected (lambda () (fail 'overflow)))))
                   (out! `(if (i64.eqz (i64.rem_s ,va ,vb))
                              ,(collected (lambda () (set-local! n (fix `(i64.div_s ,va ,vb))) (finish!)))
                              ,(collected (lambda ()
                                           (let ((q `(f64.div (f64.convert_i64_s ,(unfix va)) (f64.convert_i64_s ,(unfix vb)))))
                                             (set-local! r (if double? q (boxed q)))))))))
                  (else (emit-fixnum-operation n op va vb (lambda () (fail 'overflow))) (finish!)))))
        (out! `(if ,(both-fixnums va vb) ,(collected on-fixnums) ,(collected on-doubles))))))
(define (quotient-overflows a b) (both `(i64.eq ,b (l (fix -1))) `(i64.eq ,a (l (raw #x80000000 0)))))

(define (emit-comparison-tree s)         ; -> i32
  (define a (cadr s)) (define b (caddr s))
  (define (operation type) (cdr (assq (car s) (if (eq? type 'D) '((= . f64.eq) (< . f64.lt) (> . f64.gt) (<= . f64.le) (>= . f64.ge))
                                                  '((= . i64.eq) (< . i64.lt_s) (> . i64.gt_s) (<= . i64.le_s) (>= . i64.ge_s))))))
  (define (fail) (emit-trap (constant-tree (car s)) (word-of a) (word-of b)))
  (define (on-doubles) (let* ((p (operand-double a fail)) (q (operand-double b fail))) (list (operation 'D) p q)))
  (if (or (double-atom? a) (double-atom? b)) (on-doubles)
      (let ((va (word-of a)) (vb (word-of b)) (c (new-local 'i)))
        (out! `(if ,(both-fixnums va vb) ,(collected (lambda () (set-local! c (list (operation 'L) va vb))))
                   ,(collected (lambda () (set-local! c (on-doubles))))))
        c)))

;; ---- Operations ----------------------------------------------------------------------------------------------------------------

;; Those that are a tree: (op result check tree). result: w word, d double, t test (i32), n nothing. $1 is an operand as a word, %1 as a double.
;; The checks are those of `op-templates' in backend-c.scm. An index is a fixnum, so 8 times itself: the address of a word.
(define wasm-templates (make-table))
(define (add-templates! l) (for-each (lambda (e) (table-set! wasm-templates (car e) (cdr e))) l))
(define (define-wasm-templates!)
  (define fixnums (tag? '(i64.or $1 $2) 0))
  (define word-at `(i32.wrap_i64 (i64.add $1 $2)))              ; element $2 of $1, less 6
  (define byte-at `(i32.wrap_i64 (i64.add $1 ,(unfix '$2))))
  (define count '(i64.shr_u (i64.load 0 (i32.sub (i32.wrap_i64 $1) (i 2))) (l 13)))        ; as a fixnum, below 2^48
  (define length (fix (count-of '$1)))
  (define (index-in kind) (both (kind? '$1 kind) (tag? '$2 0) `(i64.lt_u $2 ,length)))
  (define in-range `(i64.lt_u $2 ,length))
  (define byte-ok '(i64.le_u $3 (l 2040)))
  (define shift-ok (both fixnums '(i64.le_u $2 (l 480))))
  (define (shifted-right) `(i64.and (i64.shr_s $1 ,(unfix '$2)) (l -8)))
  (define half-ok '(l 34359738360))      ; the fixnum 2^32 - 1
  (add-templates!
   `((%car w #f (i64.load 0 (i32.sub (i32.wrap_i64 $1) (i 1)))) (%cdr w #f (i64.load 7 (i32.wrap_i64 $1)))
     (car w ,(tag? '$1 1) (i64.load 0 (i32.sub (i32.wrap_i64 $1) (i 1)))) (cdr w ,(tag? '$1 1) (i64.load 7 (i32.wrap_i64 $1)))
     (%set-car! n #f (i64.store 0 (i32.sub (i32.wrap_i64 $1) (i 1)) $2)) (%set-cdr! n #f (i64.store 7 (i32.wrap_i64 $1) $2))
     (set-car! n ,(tag? '$1 1) (i64.store 0 (i32.sub (i32.wrap_i64 $1) (i 1)) $2)) (set-cdr! n ,(tag? '$1 1) (i64.store 7 (i32.wrap_i64 $1) $2))
     (eq? t #f (i64.eq $1 $2)) (pair? t #f ,(tag? '$1 1)) (null? t #f (i64.eq $1 (l #x25)))
     (%open? t #f (i64.eq (i64.load 7 (i32.wrap_i64 $1)) (global.get open-end)))
     (fixnum? t #f ,(tag? '$1 0)) (flonum? t #f ,(flonum-tree? '$1)) (char? t #f (i64.eq (i64.and $1 (l 255)) (l #x85)))
     (%special? t #f (i64.eq (i64.and $1 (l 255)) (l #xA5))) (%special w #f (i64.or (i64.shl $1 (l 5)) (l #xA5))) (%special-number w #f ,(fix '(i64.shr_u $1 (l 8))))
     (symbol? t #f ,(kind? '$1 4)) (string? t #f ,(kind? '$1 16)) (vector? t #f ,(kind? '$1 2)) (record? t #f ,(kind? '$1 3))
     (procedure? t #f ,(closure-word? '$1)) (f64vector? t #f ,(kind? '$1 20)) (ratio? t #f ,(kind? '$1 7)) (%flcomplex? t #f ,(kind? '$1 21))
     (bignum? t #f (choose i ,(tag? '$1 2) (i32.eq (i32.and ,(kind-byte '$1) (i -2)) (i 18)) (i 0)))
     ;; Fixnums
     (quotient w ,(both fixnums '(i64.ne $2 (l 0)) `(i32.eqz ,(quotient-overflows '$1 '$2))) ,(fix '(i64.div_s $1 $2)))
     (remainder w ,(both fixnums '(i64.ne $2 (l 0))) (i64.rem_s $1 $2))
     (%fxquotient w #f ,(fix '(i64.div_s $1 $2))) (%fxremainder w #f (i64.rem_s $1 $2))
     (bitwise-and w ,fixnums (i64.and $1 $2)) (bitwise-or w ,fixnums (i64.or $1 $2)) (bitwise-xor w ,fixnums (i64.xor $1 $2))
     (%fxand w #f (i64.and $1 $2)) (%fxor w #f (i64.or $1 $2)) (%fxxor w #f (i64.xor $1 $2))
     (shift-left w ,shift-ok (i64.shl $1 ,(unfix '$2))) (shift-right w ,shift-ok ,(shifted-right))
     (%shift-left w #f (i64.shl $1 ,(unfix '$2))) (%shift-right w #f ,(shifted-right))
     (wrap+ w ,fixnums (i64.add $1 $2)) (wrap- w ,fixnums (i64.sub $1 $2)) (wrap* w ,fixnums (i64.mul ,(unfix '$1) $2))
     (%wrap+ w #f (i64.add $1 $2)) (%wrap- w #f (i64.sub $1 $2)) (%wrap* w #f (i64.mul ,(unfix '$1) $2))
     (%fx= t #f (i64.eq $1 $2)) (%fx< t #f (i64.lt_s $1 $2)) (%fx> t #f (i64.gt_s $1 $2)) (%fx<= t #f (i64.le_s $1 $2)) (%fx>= t #f (i64.ge_s $1 $2))
     (%index? t #f ,(both (tag? '$1 0) '(i64.lt_u $1 $2)))
     ;; Flonums
     ,@(map (lambda (op tree) (list op 'd #f tree))
            '(%fl+ %fl- %fl* %fl*alone %fl/ %flonum %promised-flonum %fixnum->flonum %flsqrt %flfloor)
            `((f64.add %1 %2) (f64.sub %1 %2) (f64.mul %1 %2) (f64.mul %1 %2) (f64.div %1 %2) %1 %1 (f64.convert_i64_s ,(unfix '$1)) (f64.sqrt %1) (f64.floor %1)))
     (%fl= t #f (f64.eq %1 %2)) (%fl< t #f (f64.lt %1 %2)) (%fl> t #f (f64.gt %1 %2)) (%fl<= t #f (f64.le %1 %2)) (%fl>= t #f (f64.ge %1 %2)) (%root? t #f (f64.eq %1 %1))
     (fixnum->flonum d ,(tag? '$1 0) (f64.convert_i64_s ,(unfix '$1)))
     (flonum->fixnum w ,(both (flonum-tree? '$1) '(f64.ge %1 (d -1152921504606846976.)) '(f64.lt %1 (d 1152921504606846976.))) ,(fix '(i64.trunc_f64_s %1)))
     (flsqrt d ,(flonum-tree? '$1) (f64.sqrt %1)) (flfloor d ,(flonum-tree? '$1) (f64.floor %1)) (%need-flonum d ,(flonum-tree? '$1) %1)
     (flonum-high w ,(flonum-tree? '$1) ,(fix '(i64.shr_u (i64.reinterpret_f64 %1) (l 32))))
     (flonum-low w ,(flonum-tree? '$1) ,(fix '(i64.and (i64.reinterpret_f64 %1) (l #xFFFFFFFF))))
     (make-flonum d ,(both fixnums `(i64.le_u $1 ,half-ok) `(i64.le_u $2 ,half-ok)) (f64.reinterpret_i64 (i64.or (i64.shl ,(unfix '$1) (l 32)) ,(unfix '$2))))
     (%flreal d #f (f64.load 6 (i32.wrap_i64 $1))) (%flimag d #f (f64.load 14 (i32.wrap_i64 $1)))
     (%flquotient-real d #f (call $quotient-real %1 %2 %3 %4)) (%flquotient-imag d #f (call $quotient-real %2 (f64.neg %1) %3 %4))
     (%flmagnitude d #f (call $magnitude %1 %2))
     ;; Characters and strings
     (char->integer w (i64.eq (i64.and $1 (l 255)) (l #x85)) ,(fix '(i64.shr_u $1 (l 8)))) (%char->integer w #f ,(fix '(i64.shr_u $1 (l 8))))
     (integer->char w ,(both (tag? '$1 0) `(i64.le_u $1 (l ,(* 8 #x10FFFF)))) (i64.or (i64.shl $1 (l 5)) (l #x85)))
     (%integer->char w #f (i64.or (i64.shl $1 (l 5)) (l #x85)))
     (string-length w ,(kind? '$1 16) ,length) (%string-length w #f ,length)
     (byte-ref w ,(index-in 16) ,(fix `(i64.load8_u 6 ,byte-at))) (%byte-ref w ,in-range ,(fix `(i64.load8_u 6 ,byte-at))) (%byte w #f ,(fix `(i64.load8_u 6 ,byte-at)))
     (byte-set! n ,(both (index-in 16) (tag? '$3 0) byte-ok) (i64.store8 6 ,byte-at ,(unfix '$3)))
     (%byte-set! n ,(both in-range byte-ok) (i64.store8 6 ,byte-at ,(unfix '$3))) (%set-byte! n #f (i64.store8 6 ,byte-at ,(unfix '$3)))
     ;; Vectors
     (vector-length w ,(kind? '$1 2) ,length) (%vector-length w #f ,length)
     (vector-ref w ,(index-in 2) (i64.load 6 ,word-at)) (%vector-ref w ,in-range (i64.load 6 ,word-at)) (%element w #f (i64.load 6 ,word-at))
     (vector-set! n ,(index-in 2) (i64.store 6 ,word-at $3)) (%vector-set! n ,in-range (i64.store 6 ,word-at $3)) (%set-element! n #f (i64.store 6 ,word-at $3))
     (f64vector-length w ,(kind? '$1 20) ,length) (%f64vector-length w #f ,length)
     (f64vector-ref d ,(index-in 20) (f64.load 6 ,word-at)) (%f64vector-ref d ,in-range (f64.load 6 ,word-at)) (%f64-element d #f (f64.load 6 ,word-at))
     (f64vector-set! n ,(both (index-in 20) (flonum-tree? '$3)) (f64.store 6 ,word-at %3)) (%f64vector-store! n ,(index-in 20) (f64.store 6 ,word-at %3))
     (%f64vector-set! n ,in-range (f64.store 6 ,word-at %3)) (%set-f64-element! n #f (f64.store 6 ,word-at %3))
     ;; Symbols and records
     (%kind-of w #f (choose L ,(tag? '$1 2) ,(fix `(i64.extend_i32_u ,(kind-byte '$1))) (l 0)))
     (%set-kind! n #f (i32.store8 0 (i32.sub (i32.wrap_i64 $1) (i 1)) (i32.wrap_i64 ,(unfix '$2))))
     (%set-length! n #f (i32.store 0 (i32.wrap_i64 $1) (i32.wrap_i64 ,(unfix '$2))))      ; an object's address is that of its header + 2, and there the length begins
     (symbol-value w ,(both (kind? '$1 4) '(i64.ne (i64.load 6 (i32.wrap_i64 $1)) (l #x55))) (i64.load 6 (i32.wrap_i64 $1)))
     (set-symbol-value! n ,(kind? '$1 4) (i64.store 6 (i32.wrap_i64 $1) $2))
     (symbol-bound? t ,(kind? '$1 4) (i64.ne (i64.load 6 (i32.wrap_i64 $1)) (l #x55)))
     (symbol-name w ,(kind? '$1 4) (i64.load 14 (i32.wrap_i64 $1))) (symbol-hash w ,(kind? '$1 4) (i64.load 22 (i32.wrap_i64 $1)))
     (%record? t #f ,(both (kind? '$1 3) '(i64.eq (i64.load 6 (i32.wrap_i64 $1)) $2)))
     (%record-ref w #f (i64.load 6 ,word-at)) (%record-word w #f (i64.load 6 ,word-at))
     (%record-set! n #f (i64.store 6 ,word-at $3)) (%set-record-word! n #f (i64.store 6 ,word-at $3))
     (%record-ref-flonum d #f (f64.load 6 ,word-at)) (%record-set-flonum! n #f (f64.store 6 ,word-at %3))
     (void w #f (l #x35)) (eof-object w #f (l #x45))
     (%dynamic w #f (global.get dynamic)) (%set-dynamic! n #f (global.set dynamic $1))
     (%thread w #f (global.get thread)) (%set-thread! n #f (global.set thread $1))
     (%hold! n #f (global.set leaving (i32.add (global.get leaving) (i 2)))) (%let-go! n #f (call $let-go (i 2))) (%unchecked n #f (seq)) (%inlining n #f (seq)) (%uninterrupted n #f (seq))
     (cell-ref w #f (i64.load 6 (i32.wrap_i64 $1))) (cell-set! n #f (i64.store 6 (i32.wrap_i64 $1) $2))
     ;; Integers of any size
     (%numerator w #f (i64.load 6 (i32.wrap_i64 $1))) (%denominator w #f (i64.load 14 (i32.wrap_i64 $1)))
     (%digit-count w #f ,length) (%negative-bignum? t #f (i32.eq ,(kind-byte '$1) (i 19)))
     (%digit-ref w #f (i64.load 6 ,word-at)) (%digit-set! n #f (i64.store 6 ,word-at $3))
     ;; Words, in low-level procedures
     (%word+ w #f (i64.add $1 $2)) (%word- w #f (i64.sub $1 $2)) (%word* w #f (i64.mul $1 $2)) (%word-quotient w #f (i64.div_s $1 $2)) (%word-remainder w #f (i64.rem_s $1 $2))
     (%word-and w #f (i64.and $1 $2)) (%word-or w #f (i64.or $1 $2)) (%word-xor w #f (i64.xor $1 $2))
     (%word-shift-left w #f (i64.shl $1 $2)) (%word-shift-right w #f (i64.shr_s $1 $2)) (unsigned-shift-right w #f (i64.shr_u $1 $2)) (unsigned< t #f (i64.lt_u $1 $2))
     (%word= t #f (i64.eq $1 $2)) (%word< t #f (i64.lt_s $1 $2)) (%word> t #f (i64.gt_s $1 $2)) (%word<= t #f (i64.le_s $1 $2)) (%word>= t #f (i64.ge_s $1 $2))
     (word->double d #f (f64.convert_i64_s $1)) (double->word w #f (i64.trunc_f64_s %1)) (value->word w #f $1) (word->value w #f $1)
     (count-leading-zeros w #f (i64.clz $1)) (count-trailing-zeros w #f (i64.ctz $1))
     (load w #f (i64.load 0 (i32.wrap_i64 $1))) (store! n #f (i64.store 0 (i32.wrap_i64 $1) $2)) (store-value! n #f (i64.store 0 (i32.wrap_i64 $1) $2))
     (load-byte w #f (i64.load8_u 0 (i32.wrap_i64 $1))) (store-byte! n #f (i64.store8 0 (i32.wrap_i64 $1) $2))
     (load-double d #f (f64.load 0 (i32.wrap_i64 $1))) (store-double! n #f (f64.store 0 (i32.wrap_i64 $1) %2))
     (load-float d #f (f64.promote_f32 (f32.load 0 (i32.wrap_i64 $1)))) (store-float! n #f (f32.store 0 (i32.wrap_i64 $1) (f32.demote_f64 %2)))
     (copy-bytes! n #f (memory.copy (i32.wrap_i64 $1) (i32.wrap_i64 $2) (i32.wrap_i64 $3))))))

;; The operands of a tree filled in. words, doubles: vectors with their trees, made when they are first needed, as a double may need a box.
(define (tree-filler args)
  (define n (length args))
  (define words (make-vector n #f)) (define doubles (make-vector n #f))
  (define (operand v i make) (or (vector-ref v i) (begin (vector-set! v i (make (list-ref args i))) (vector-ref v i))))
  (define (fill-in x)
    (cond ((pair? x) (case (car x)
                       ((l i d) x)
                       (($n) (operand words (cadr x) word-of))          ; any operand, by its number: see host-js.scm
                       ((%n) (operand doubles (cadr x) double-of))
                       (else (map fill-in x))))
          ((symbol? x)
           (case x
             (($1) (operand words 0 word-of)) (($2) (operand words 1 word-of)) (($3) (operand words 2 word-of))
             ((%1) (operand doubles 0 double-of)) ((%2) (operand doubles 1 double-of)) ((%3) (operand doubles 2 double-of)) ((%4) (operand doubles 3 double-of))
             (else x)))
          (else x)))
  fill-in)

(define (blamed-operation op args)       ; -> tree: the operation as the program knows it
  (case op
    ((%vector-ref) (constant-tree 'vector-ref)) ((%byte-ref) (constant-tree 'byte-ref)) ((%vector-set!) (constant-tree 'vector-set!))
    ((%f64vector-ref) (constant-tree 'f64vector-ref)) ((%f64vector-store! %f64vector-set!) (constant-tree 'f64vector-set!)) ((%byte-set!) (constant-tree 'byte-set!))
    ((quotient) `(select ,(constant-tree 'overflow) ,(constant-tree op) ,(quotient-overflows (word-of (car args)) (word-of (cadr args)))))
    ((symbol-value) `(select ,(constant-tree 'unbound) ,(constant-tree op) ,(kind? (word-of (car args)) 4)))
    (else (constant-tree op))))

(define (store-result! x kind tree)      ; x may be #f: then nobody needs it
  (when x
    (set-local! (local-of x)
      (case kind
        ((d) (if (flonum-var? x) tree (boxed tree)))
        ((t) `(select (l #x15) (l #x05) ,tree))
        (else (if (flonum-var? x) (flonum-value (in-local 'L tree)) tree))))))

(define (emit-object! x header trees)    ; trees: words or doubles for the fields; none of them has effects
  (if (and (eq? (car header) 'l) (not (= (quotient (cadr header) 65536) (length trees)))) (error "WebAssembly back end: a wrong header" header trees))
  (out! `(i64.store 0 ,hp ,header))
  (for-each (lambda (t k) (out! (if (and (pair? t) (eq? (car t) 'double)) `(f64.store ,(* 8 (+ k 1)) ,hp ,(cadr t)) `(i64.store ,(* 8 (+ k 1)) ,hp ,t))))
            trees (iota (length trees)))
  (if x (set-local! (local-of x) (object-at hp)))
  (hp-moves! (* 8 (+ 1 (length trees)))))
(define (object-header kind n) `(l ,(+ (* 65536 n) (* 256 kind) 13)))

(define (template-tree op args)          ; its check is made, and the rest returned
  (let* ((e (table-ref wasm-templates op #f)) (fill-in (tree-filler args)))
    (if (cadr e)
        (check! (fill-in (cadr e))
                (lambda () (emit-trap (blamed-operation op args) (word-of (car args)) (if (pair? (cdr args)) (word-of (cadr args)) '(l 5))))))
    (fill-in (caddr e))))

;; Operations on 128 bits without signs, for lib/digit-loops.scm. Operands and results are locals, or (wide low high) of such.
(define wide-operations '(wide* word->wide %wide+ %wide- %wide+word %wide-word low-word high-word %wide-shift-left %wide-shift-right %wide-quotient))
(define (wide-less a b)
  `(choose i (i64.eq ,(caddr a) ,(caddr b)) (i64.lt_u ,(cadr a) ,(cadr b)) (i64.lt_u ,(caddr a) ,(caddr b))))
(define (wide-operation op args)
  (define a (car args)) (define b (and (pair? (cdr args)) (cadr args)))
  (define (word tree) (in-local 'L tree))
  (define (half w) `(i64.and ,w (l #xFFFFFFFF))) (define (upper w) `(i64.shr_u ,w (l 32)))
  (define (sum a low high) (let ((s (word `(i64.add ,(cadr a) ,low)))) (list 'wide s (word `(i64.add (i64.add ,(caddr a) ,high) (i64.extend_i32_u (i64.lt_u ,s ,low)))))))
  (define (difference a low high)
    (list 'wide (word `(i64.sub ,(cadr a) ,low)) (word `(i64.sub (i64.sub ,(caddr a) ,high) (i64.extend_i32_u (i64.lt_u ,(cadr a) ,low))))))
  (define (constant w) (and (eq? (car w) 'l) (fixnum? (cadr w)) (cadr w)))
  (define (shifted near far towards back) ; the half that bits come from, the one they go to
    (let ((n (constant b)))
      (cond ((not n) (let ((far* (word `(,towards ,far ,b))) (come (word `(,back (,back ,near (l 1)) (i64.xor (i64.and ,b (l 63)) (l 63))))) (moved (word `(,towards ,near ,b))))
                       (define long? (in-local 'i `(i32.wrap_i64 (i64.and ,b (l 64)))))     ; shifts of WebAssembly are modulo 64
                       (cons (word `(select (l 0) ,moved ,long?)) (word `(select ,moved (i64.or ,far* ,come) ,long?)))))
            ((= n 0) (cons near far))
            ((< n 64) (cons (word `(,towards ,near (l ,n))) (word `(i64.or (,towards ,far (l ,n)) (,back ,near (l ,(- 64 n)))))))
            (else (cons '(l 0) (word `(,towards ,near (l ,(- n 64)))))))))
  (case op
    ((wide*)
     (let* ((a0 (word (half a))) (a1 (word (upper a))) (b0 (word (half b))) (b1 (word (upper b)))
            (t (word `(i64.add (i64.mul ,a1 ,b0) ,(upper `(i64.mul ,a0 ,b0))))) (u (word `(i64.add (i64.mul ,a0 ,b1) ,(half t)))))
       (list 'wide (word `(i64.mul ,a ,b)) (word `(i64.add (i64.add (i64.mul ,a1 ,b1) ,(upper t)) ,(upper u))))))
    ((word->wide) (list 'wide a '(l 0)))
    ((%wide+) (sum a (cadr b) (caddr b))) ((%wide+word) (sum a b '(l 0)))
    ((%wide-) (difference a (cadr b) (caddr b))) ((%wide-word) (difference a b '(l 0)))
    ((low-word) (cadr a)) ((high-word) (caddr a))
    ((%wide-shift-left) (let ((s (shifted (cadr a) (caddr a) 'i64.shl 'i64.shr_u))) (list 'wide (car s) (cdr s))))
    ((%wide-shift-right) (let ((s (shifted (caddr a) (cadr a) 'i64.shr_u 'i64.shl))) (list 'wide (cdr s) (car s))))
    (else `(call $wide-quotient ,(cadr a) ,(caddr a) ,b))))

(define (emit-operation x s)             ; x = s
  (define (object kind args) (let ((words (map word-of args))) (emit-object! x (object-header kind (length words)) words)))
  (if (atom? s) (if x (set-local! (local-of x) (value-for x s)))
      (let ((op (car s)) (args (cdr s)))
        (cond
         ((and low-level? (memq op '(cell cell-ref cell-set!)))      ; a cell is a local variable
          (if (eq? op 'cell-set!) (set-local! (local-of (car args)) (value-for (car args) (cadr args)))
              (if x (set-local! (local-of x) (value-for x (car args))))))
         ((find-low-procedure op) =>
          (lambda (p)
            (let ((call `(call ,op ,@(append-map (lambda (e)        ; ((name . type) . argument)
                                                   (case (cdr (car e)) ((double) (list (double-of (cdr e)))) ((wide) (cdr (word-of (cdr e)))) (else (list (word-of (cdr e))))))
                                                 (map cons (low-procedure-params p) args)))))
              (case (low-procedure-result p)
                ((void) (out! call) (if x (set-local! (local-of x) '(l #x35))))
                (else (if x (store-result! x (if (eq? (low-procedure-result p) 'double) 'd 'w) call) (out! (list 'drop call))))))))
         ((memq op wide-operations) (let ((value (wide-operation op (map word-of args)))) (if x (set-local! (local-of x) value))))
         ((table-ref wasm-templates op #f) =>
          (lambda (e) (let ((tree (template-tree op args))) (cond ((eq? (car e) 'n) (out! tree))
                                                                 ((and (not x) (js-import-place op)) (out! (list 'drop tree)))     ; the call must be made
                                                                 (else (store-result! x (car e) tree))))))
         ((memq op '(+ - * / %negate)) (emit-arithmetic x op (car args) (cadr args)))
         ((assq op '((%fx+ + . +) (%fx- - . -) (%fx* * . *) (%fxnegate * . %negate))) =>
          (lambda (e)
            (let ((a (word-of (car args))) (b (word-of (cadr args))))
              (emit-fixnum-operation (if x (local-of x) (new-local 'L)) (cadr e) a b
                (lambda () (if (eq? (cddr e) '%negate) (emit-trap (constant-tree 'overflow) b '(l 5)) (emit-trap (constant-tree 'overflow) a b)))))))
         ((memq op '(= < > <= >= %wide<)) (store-result! x 't (emit-comparison-tree s)))
         ((memq op '(%sum-fits? %difference-fits? %product-fits? %fx-sum-fits? %fx-difference-fits? %fx-product-fits? %record-cas! %record-word-cas!))
          (store-result! x 't (emit-condition s)))
         (else
          (case op
            ((cons %open-pair)
             (let ((a (word-of (car args))) (b (if (eq? op 'cons) (word-of (cadr args)) '(global.get open-end))))
               (out! `(i64.store 0 ,hp ,a)) (out! `(i64.store 8 ,hp ,b))
               (if x (set-local! (local-of x) `(i64.extend_i32_u (i32.or ,hp (i 1)))))
               (hp-moves! 16)))
            ((vector) (object 2 args)) ((%record) (object 3 args)) ((cell) (object 6 args)) ((%ratio) (object 7 args))
            ((%record-with-flonums)      ; the doubles are an object inside of the record
             (let* ((n (cadar args)) (k (- (length args) n 1)) (words (map word-of (list-head (cdr args) k))))
               (emit-object! x (object-header 3 (length args))
                             (append words (list (object-header 17 n)) (map (lambda (a) (list 'double (double-of a))) (list-tail (cdr args) k))))))
            ((%flcomplex) (emit-object! x (object-header 21 2) (map (lambda (a) (list 'double (double-of a))) args)))
            ((closure)
             (let ((words (append (map word-tree (closure-words (car args))) (map word-of (cdr args)))))
               (if (usual-clause (car args)) (set! with-clauses (cons x with-clauses)))
               (emit-object! x (object-header (closure-kind (taken-by (car args))) (length words)) words)))
            ((closure-set!)
             (out! (set-field (word-of (car args)) (+ 2 (cadr args) (if (memq (car args) with-clauses) 2 0)) (word-of (caddr args)))))
            ((free) (store-result! x 'w (field-of self-tree (+ 2 (car args) (if clause? 2 0)))))
            ((self) (store-result! x 'w self-tree))
            ((%global) (store-result! x 'w `(i64.load 0 ,(global-place (car args)))))
            ((global)
             (let ((w (in-local 'L `(i64.load 0 ,(global-place (car args))))))
               (out! `(if (i64.eq ,w (l #x55)) ,(collected (lambda () (emit-trap (constant-tree 'unbound) (constant-tree (car args)) '(l 5))))))
               (store-result! x 'w w)))
            ((%note-caller!) (set-local! sp `(call $note-caller ,sp ,(word-of (car args)))))
            ((set-global!) (let ((w (word-of (cadr args)))) (out! `(i64.store 0 ,(global-place (car args)) ,w))))
            (else (out! (missing (string-append "the operation " (symbol->string op)))))))))))

(define (emit-condition s)               ; -> i32
  (cond ((atom? s) `(i64.ne ,(word-of s) (l 5)))
        ((memq (car s) '(= < > <= >=)) (emit-comparison-tree s))
        ((eq? (car s) '%wide<) (wide-less (word-of (cadr s)) (word-of (caddr s))))
        ((memq (car s) '(%record-cas! %record-word-cas!))      ; only one processor
         (let* ((words (map word-of (cdr s))) (place (in-local 'i `(i32.wrap_i64 (i64.add ,(car words) ,(cadr words)))))
                (c (in-local 'i `(i64.eq (i64.load 6 ,place) ,(caddr words)))))
           (out! `(if ,c ((i64.store 6 ,place ,(cadddr words)))))
           c))
        ((assq (car s) '((%sum-fits? + . #t) (%difference-fits? - . #t) (%product-fits? * . #t) (%fx-sum-fits? + . #f) (%fx-difference-fits? - . #f) (%fx-product-fits? * . #f))) =>
         (lambda (e)
           (let ((a (word-of (cadr s))) (b (word-of (caddr s))) (c (new-local 'i)))
             (define (test)
               (set-local! c '(i 1))
               (emit-fixnum-operation (new-local 'L) (cadr e) a b (lambda () (set-local! c '(i 0)))))
             (if (cddr e) (begin (set-local! c '(i 0)) (out! `(if ,(both-fixnums a b) ,(collected test)))) (test))
             c)))
        ((table-ref wasm-templates (car s) #f) (template-tree (car s) (cdr s)))
        (else (out! (missing (string-append "the operation " (symbol->string (car s))))) '(i 0))))

;; ---- Segments --------------------------------------------------------------------------------------------------------------------

(define wasm-return-points '())          ; ((call . function) ...) of this procedure
(define wasm-label-functions '())        ; ((label . function) ...)
(define wasm-procedure-name "")
(define main-segment? #f)                ; is this the entry? Only it has all that follows its joins; the others jump there, if that is much
(define much 40)                         ; operations

(define threaded? #f)                    ; can the program start threads? Then each test brings the next alarm nearer, and loops that need no space test, too
(define (emit-tick!) (if threaded? (out! '(global.set limit (i32.add (global.get limit) (i 16))))))
(define (space-lacks? words)
  (define limit (if quiet? `(i ,wasm-reserve) '(global.get limit)))
  `(i32.lt_s (i32.sub ,sp ,hp) ,(if (= words 0) limit `(i32.add ,limit (i ,(* 8 words))))))       ; words: beyond the reserve
(define (emit-space-test words)          ; before anything has happened: the parameters are still what they were
  ;; In quiet code (see backend-c.scm) the test looks only for room, not at `limit', which an alarm makes huge; $pause is told.
  (if (not quiet?) (emit-tick!))
  (out! `(if ,(space-lacks? words)
             (,@(if quiet? '((global.set quiet (i 1))) '())
              ,(if returned-to? `(return_call $retry-return ,sp ,hp (local.get 2) (i ,(* 8 words)))
                   (retry-tree this-function sp hp
                               (map (lambda (i) `(local.get ,i)) (iota (- (string-length (function-signature this-function)) 1)))
                               `(i ,(* 8 words))))))))
(define (words-to-ask-for t) (let ((cost (segment-cost t))) (cond ((= cost 0) #f) ((<= cost free-space) 0) (else cost))))      ; or #f: no test is needed
(define (emit-cost-test t) (let ((words (words-to-ask-for t))) (if words (emit-space-test words))))

(define (bind-self! place) (set! self-tree place))
(define (fetch-pack! p) (for-each (lambda (e) (emit-operation (car e) (cdr e))) (pack-vars p)))

(define (segment-name what) (string-append wasm-procedure-name " " what))

(define (return-function t)              ; where the call t returns to
  (cond ((assq t wasm-return-points) => cdr)
        (else
         (let ((f (new-function (segment-name (string-append "return " (number->string (+ 1 (length wasm-return-points))))) "iiL>"))
               (x (cadr t)) (rest (list-ref t 4)) (live (list-ref t 5)))
           (set! wasm-return-points (cons (cons t f) wasm-return-points))
           (note-frame! f live next-call-line (list-tail t 6))
           (request! (let ((in-quiet-code? quiet?)) (lambda ()
             (write-function! f '(#f #f value)
               (lambda ()
                 (define value '(local.get 2))
                 (set! main-segment? #f) (set! quiet? in-quiet-code?)
                 (bind-self! #f)
                 (emit-cost-test rest)
                 (if x (store-result! x 'w value))
                 (for-each (lambda (v i)
                             (define word `(i64.load ,(* 8 (+ i 1)) ,sp))
                             (cond ((pack? v) (bind-self! (in-local 'L word)) (fetch-pack! v))
                                   (else (store-result! v 'w word))))
                           live (iota (length live)))
                 (set-local! sp `(i32.add ,sp (i ,(* 8 (+ 1 (length live))))))
                 (emit-tail-tree rest))))))
           f))))

(define (label-function l)               ; for jumps from other segments
  (cond ((assq l wasm-label-functions) => cdr)
        (else
         (match (cdr (assq l label-code))
           ((loop? params . body)
            (let* ((variables (append params (remove pack? (label-info l)))) (pack (pack-of (label-info l)))
                   (f (new-function (segment-name (string-append (symbol->string (label-name l)) " " (number->string (label-id l))))
                                    (string-append "iiL" (string-append* (map (lambda (v) (symbol->string (tree-type v))) variables)) ">"))))
              (set! wasm-label-functions (cons (cons l f) wasm-label-functions))
              (note-frame! f (if pack (cons pack variables) variables) (and loop? (label-line l)) '())
              (request! (lambda ()
                (write-function! f (append '(#f #f #f) variables)
                  (lambda ()
                    (set! main-segment? #f) (set! quiet? (label-quiet? l))
                    (bind-self! '(local.get 2))
                    (if (and loop? threaded? (not (words-to-ask-for body))) (emit-space-test 0) (emit-cost-test body))
                    (if pack (fetch-pack! pack))
                    (if loop? (emit-loop l params body) (emit-tail-tree body))))))
              f))))))
(define (jump-to-label l args)
  (define (arguments params args) (map value-for params args))
  (let* ((params (cadr (cdr (assq l label-code)))) (live (remove pack? (label-info l))) (f (label-function l))
         (trees (append (arguments params args) (arguments live live))))
    (out! `(return_call ,f ,sp ,hp ,(if (pack-of (label-info l)) self-tree '(l 0)) ,@trees))))

(define wasm-requests '())               ; segments of this procedure to be written, the last one first
(define (request! f) (set! wasm-requests (cons f wasm-requests)))

(define (emit-tail-tree t)
  (case (car t)
    ((let) (with-origin (cddddr t) (lambda () (emit-operation (cadr t) (caddr t)))) (emit-tail-tree (cadddr t)))
    ((do)
     (case (car (cadr t))
       ((%blame!) (with-blame (cons 'tree (word-of (cadr (cadr t)))) (lambda () (emit-tail-tree (caddr t)))))
       (else
        (case (car (cadr t))
          ((%line) (let ((where (cadr (cadr t)))) (set! next-call-line (and (constant? where) (cadr where)))))
          ((%test) (emit-space-test extra-space))
          (else (with-origin (cdddr t) (lambda () (emit-operation #f (cadr t))))))
        (emit-tail-tree (caddr t)))))
    ((return)
     (if low-level? (out! (case this-result ((void) '(return)) ((double) `(return ,(double-of (cadr t)))) (else `(return ,(word-of (cadr t))))))
         (let ((w (word-of (cadr t))))
           (out! `(return_call_indirect "iiL>" ,sp ,hp ,w (i32.shr_u (i32.load 0 ,sp) (i 3)))))))
    ((if)
     (let ((c (with-origin (cddddr t) (lambda () (emit-condition (cadr t))))))
       (out! `(if ,c ,(collected (lambda () (emit-tail-tree (caddr t)))) ,(collected (lambda () (emit-tail-tree (cadddr t))))))))
    ((tail) (with-origin (cdddr t) (lambda () (emit-call-tree (cadr t) (caddr t) #t))))
    ((call)
     (let* ((live (map word-of (list-ref t 5))) (args (call-arguments (caddr t) (cadddr t))) (f (return-function t)))
       (set-local! sp `(i32.sub ,sp (i ,(* 8 (+ 1 (length live))))))
       (out! `(i64.store 0 ,sp ,(frame-word f)))
       (for-each (lambda (w i) (out! `(i64.store ,(* 8 (+ i 1)) ,sp ,w))) live (iota (length live)))
       (set! next-call-line #f)
       ;; The frame says already who is to blame if this is no procedure, unless %blame! knows better.
       (with-blame (or wasm-blamed '(tree l 5)) (lambda () (emit-jump-tree (caddr t) args #f)))))
    ((join)
     (match t
       ((_ j params after body)
        (know-label! j #f params after)
        (out! `(block ,j ,@(collected (lambda () (with-label-around j (lambda () (emit-tail-tree body)))))))
        (if (or low-level? main-segment? (not (more-than? much after 10))) (emit-tail-tree after)
            (jump-to-label j params)))))
    ((loop)
     (match t
       ((_ l params inits body)
        (know-label! l #t params body)
        (if (and (not low-level?) (loops-after-call? l body)) (jump-to-label l inits)
            (begin (assign-all! params inits)
                   (emit-loop l params body))))))
    ((goto)
     (let ((l (cadr t)))
       (if (memq l labels-around)
           (begin (assign-all! (cadr (cdr (assq l label-code))) (cddr t)) (out! `(br ,l)))
           (jump-to-label l (cddr t)))))
    (else (error "WebAssembly back end: unknown expression" (car t)))))

(define (with-label-around l f)
  (let ((before labels-around)) (set! labels-around (cons l before)) (f) (set! labels-around before)))
(define (emit-loop l params body)
  (define outer quiet?)
  (set! quiet? (label-quiet? l))
  (out! `(loop ,l ,@(collected (lambda ()
     (if (and (not low-level?) (or threaded? (iteration-allocates? body (list (cons l params)))))
         (let ((words (or (words-to-ask-for body) (and threaded? 0))))        ; the function for this loop makes the same test, and collects
           (if (and words (not quiet?)) (emit-tick!))
           (if words (out! `(if ,(space-lacks? words) ,(collected (lambda () (jump-to-label l params))))))))
     (with-label-around l (lambda () (emit-tail-tree body)))))))
  (set! quiet? outer))

(define (assign-all! params args)        ; as if all at once
  (define moves (filter (lambda (m) (not (or (eq? (car m) (cadr m)) (and low-level? (= (var-refs (car m)) 0))))) (map list params args)))
  (define trees (map (lambda (m) (value-for (car m) (cadr m))) moves))
  (define clash? (let loop ((l moves) (written '())) (and (pair? l) (or (memq (cadr (car l)) written) (loop (cdr l) (cons (car (car l)) written))))))
  (define values (if clash? (map (lambda (m t) (in-local (tree-type (car m)) t)) moves trees) trees))
  (for-each (lambda (m t) (set-local! (local-of (car m)) t)) moves values))

;; ---- Calls -------------------------------------------------------------------------------------------------------------------------------

(define (call-arguments f args)          ; (closure argument ...)
  (define closure
    (cond ((and (pair? f) (eq? (car f) 'known)) (if (pair? (cddr f)) (word-of (caddr f)) '(l 5)))
          (else (word-of (if (and (pair? f) (eq? (car f) 'unchecked)) (cadr f) f)))))
  (let ((words (map word-of args))) (cons closure words)))
(define (emit-call-tree f args tail?) (emit-jump-tree f (call-arguments f args) tail?))
(define (emit-jump-tree f trees tail?)
  (if (and (pair? f) (eq? (car f) 'known))
      (case (cadr f)
        ((%trap) (out! `(return_call ,(runtime-function '$trap) ,sp ,hp ,(blamed-tree) ,@(cdr trees))))
        ((%exit-to) (out! `(return_call ,(entry-function '%exit-to) ,sp ,hp ,(blamed-tree) ,@(cdr trees))))        ; its mark says where; so guards leave a trace
        (else (out! `(return_call ,(entry-function (cadr f)) ,sp ,hp ,@trees))))
      (let* ((closure (car trees)) (n (length (cdr trees))))
        (if (<= n max-taken)
            (out! `(if ,(takes-exactly? closure n) ((return_call_indirect ,(procedure-signature n) ,sp ,hp ,@trees ,(slot-in (field-of closure 1)))))))
        (for-each (lambda (w i) (out! `(i64.store ,(+ more-base (* 8 i)) (i 0) ,w))) (cdr trees) (iota n))
        (out! `(global.set argc (i ,n)))
        (out! `(global.set who ,(blamed-tree)))
        (out! `(return_call $call-other ,sp ,hp ,closure)))))

;; ---- Procedures ------------------------------------------------------------------------------------------------------------------------------

(define (write-procedure! proc)
  (match proc
    ((_ label params rest? nfree body info)
     (set! wasm-procedure-name (symbol->string label))
     (set! wasm-return-points '()) (set! wasm-label-functions '()) (set! label-code '())
     (set! with-clauses '()) (set! clause? (table-has? clause-of label)) (set! captured-by-all (if clause? nfree 0))
     (table-clear! join-costs) (table-clear! join-heaps)
     (set! credit #f)
     (among-descriptions (lambda () (describe-procedure! info)))
     (table-set! wasm-descriptions label this-info)
     (if (not (table-ref clause-entries label #f))         ; nobody calls that directly
         (let ((body (annotate-live body)) (f (entry-function label)))
           (define first? (tests-first? label rest?))
           (define tested (if first? body (place-tests body)))
           (if (not first?) (check-tests label tested))
           (note-frame! f params #f '())
           (set! quiet-joins (joins-of-quiet-code body))
           (request! (lambda ()
             (write-function! f (append '(#f #f #f) params)
               (lambda ()
                 (set! main-segment? #t) (set! quiet? (quiet-body? tested))
                 (bind-self! '(local.get 2))
                 (for-each (lambda (p i) (if (flonum-var? p) (set-local! (begin (table-delete! local-places (var-id p)) (local-of p)) (flonum-value `(local.get ,(+ i 3))))))
                           params (iota (length params)))
                 (set-extra-space! (segment-cost body))
                 (if first? (emit-space-test extra-space))
                 (emit-tail-tree tested)))))
           (let loop ()
             (when (pair? wasm-requests)
               (let ((write! (car wasm-requests))) (set! wasm-requests (cdr wasm-requests)) (write!) (loop)))))))))

(define (write-low-procedure! p f)
  (match p
    ((_ name params result body)
     (set! low-level? #t) (set! this-result result) (set! label-code '())
     (set! statements '()) (set! local-types '()) (set! labels-around '()) (set! local-places (make-table)) (set! local-count 0)
     (for-each (lambda (p)
                 (define (next!) (set! local-count (+ local-count 1)) `(local.get ,(- local-count 1)))
                 (table-set! local-places (var-id (car p)) (if (eq? (cadr p) 'wide) (let* ((low (next!)) (high (next!))) (list 'wide low high)) (next!))))
               params)
     (let ((code (if (eq? result 'wide) (list (missing (symbol->string name)))
                     (collected (lambda () (emit-tail-tree body))))))
       (define-function! f (reverse local-types) '() code))
     (set! low-level? #f))))
(define (low-signature params result)
  (define (letter type) (case type ((double) "D") ((wide) "LL") (else "L")))
  (string-append (string-append* (map (lambda (p) (letter (cadr p))) params)) ">" (if (eq? result 'void) "" (letter result))))

;; ---- The whole program ----------------------------------------------------------------------------------------------------------------------------

(define (generate-wasm checked port)
  (define program (believed checked))    ; src/improve.scm: promises have served
  (define all (cddr program)) (define procs (remove low? all))
  (set! threaded? (or with-modules? (if side-module #t #f) (any (lambda (p) (eq? (cadr p) '%new-thread)) procs)))
  (reset-backend!)
  (set! c-image (new-image (cadr program) #t))             ; one array for all but descriptions
  (set! array-of-closures (image-data c-image))
  (forget-inlined!)
  (set! wasm-info (new-array 'info 0)) (set! wasm-debug-entries '()) (set! wasm-descriptions (make-table)) (set! wasm-restarts (make-table))
  (set! no-names (among-descriptions (lambda () (info-constant! '()))))
  (set! wasm-entries (make-table)) (set! wasm-general (make-table)) (set! wasm-named (make-table))
  (set! rest-labels (make-table)) (set! parameter-counts (make-table)) (set! wasm-retries (make-table))
  (set! wasm-todo '()) (set! missing-in-wasm '()) (set! low-level? #f)
  (for-each (lambda (p)
              (table-set! arities (cadr p) (and (not (cadddr p)) (length (caddr p))))
              (table-set! rest-labels (cadr p) (cadddr p))
              (table-set! parameter-counts (cadr p) (length (caddr p))))
            procs)
  (set! wasm-import-place js-import-place)
  (reset-assembler! (if side-module '() (append wasm-system-calls (js-imports))) (runtime-globals 0 0 0 0 0 0))
  (set! wasm-late-calls #f)
  (if side-module (start-side-module!))
  (add-wasm-operations!)
  (define-wasm-templates!)
  (add-templates! (js-templates))
  (set! wasm-runtime (make-runtime))
  (set! function-named runtime-function)
  (table-set! asm-special 'procedure (lambda (x) (error "not a value:" x)))
  (for-each (lambda (p)
              (let ((f (new-function (symbol->string (cadr p)) (low-signature (caddr p) (cadddr p)))))
                (table-set! wasm-named (cadr p) f)
                (later! (lambda () (write-low-procedure! p f)))))
            (filter low? all))
  (set! function-named (lambda (name) (if (pair? name) (entry-function (cadr name)) (runtime-function name))))
  (for-each write-procedure! procs)
  (for-each (lambda (s) (image-symbol! c-image (car s))) (cadr program))      ; a program may ask for these by a name that it computes
  (if side-module (finish-side-module! port)
  (let ((start (runtime-function '_start)) (resume (runtime-function '_resume))
        (back (and (pair? js-signatures) (runtime-function '_back))))
    (if with-modules? (keep-all-runtime!))
    (let loop ()
      (when (pair? wasm-todo)
        (let ((write! (car wasm-todo))) (set! wasm-todo (cdr wasm-todo)) (write!) (loop))))
    (let* ((array (image-data c-image)) (symbols (map cdr (table->list (image-symbols c-image)))) (data (new-bytes)))
      ;; Closures in the data can be the only ones to mention a function; so words are made until there is nothing new.
      (define (words) (let loop ((i 0) (l '())) (if (< i (array-size array)) (loop (+ i 1) (cons (word-tree (vector-ref (array-words array) i)) l)) (reverse l))))
      (define trees
        (let again ()
          (let ((size (array-size array)) (l (words)))
            (if (and (null? wasm-todo) (= size (array-size array))) l
                (begin
                  (let loop () (when (pair? wasm-todo) (let ((write! (car wasm-todo))) (set! wasm-todo (cdr wasm-todo)) (write!) (loop))))
                  (again))))))
      (define all-symbols (map cdr (table->list (image-symbols c-image))))
      (define (put-tree! t)
        (match (cadr t)
          (('raw high low) (put-word! data high low))
          (('fix n) (put-word! data 0 (* 8 n)))
          (n (put-word! data 0 n))))
      (for-each put-tree! trees)
      (let ((end (+ wasm-base (* 8 (length trees)))) (n (length all-symbols)))
        (for-each (lambda (w) (put-tree! (word-tree w))) all-symbols)
        (set! info-place (+ end (* 8 n)))
        (let loop ((i 0)) (when (< i (array-size wasm-info)) (put-tree! (word-tree (vector-ref (array-words wasm-info) i))) (loop (+ i 1))))
        (let* ((table (+ info-place (* 8 (array-size wasm-info)))) (functions (code-table data)))
          (set! wasm-globals (runtime-globals (+ table (* 8 functions)) end n info-place table functions))))
      (write-wasm port wasm-base data (+ 1 (quotient (+ wasm-base (bytes-fill data)) 65536))
                  (if with-modules? (program-exports)
                      (append (list (list "_start" 0 (function-index start)) (list "_resume" 0 (function-index resume)) (list "memory" 2 0))
                              (if back (list (list "_back" 0 (function-index back))) '())))
                  (if with-modules? (program-sections) '()))))))
