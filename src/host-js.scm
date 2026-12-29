;; JavaScript as a host: the (js "...") bodies of define-host, in programs for WebAssembly. docs/HOST-JS.md.
;;
;; The compiler writes the bodies next to prog.wasm, into prog.js, as ordinary functions: so a page needs no `new Function'. prog.wasm imports them from a
;; module whose name holds a hash of prog.js, so that files that do not belong together are refused. The loader, runtime/wasm/tower.js, gives prog.js what it
;; cannot do alone: to read and to answer in our memory, which no body ever sees.
;;
;; A call is a primitive, %js:N, between checks and conversions written here in Scheme. What JavaScript cannot give in one word, strings and bytes, is kept
;; under a number: the program asks how long it is, makes room, and has it copied, as threads may switch in between (lib/js.scm).

(define-record js-function
  number name
  params                                 ; ((name . type) ...)
  result
  kind                                   ; name expression statements
  text file line)

(define js-functions '())                ; in reverse order

;; A type of define-host-type, or `js', number 0, which is anything: class, release: text, or ""
(define-record js-type name number class release)
(define js-types (list (make-js-type 'js 0 "" "")))
(define (find-js-type base) (find (lambda (t) (eq? (js-type-name t) base)) js-types))
(define (js-descriptor t) (symbol-append '%type: (js-type-name t)))

;; ---- How a body is read ----------------------------------------------------------------------------------------

;; A dotted name is applied to the parameters. A text with `;' or the word `return' is statements. All else is an expression.
(define (js-text-kind s)
  (let ((n (string-length s)))
    (define (part? c) (or (char-alphabetic? c) (char-numeric? c) (char=? c #\_) (char=? c #\$)))
    (define (every-char? ok?) (let loop ((i 0)) (or (= i n) (and (ok? (string-ref s i)) (loop (+ i 1))))))
    (define (return-at? i)
      (and (<= (+ i 6) n) (string=? (substring s i (+ i 6)) "return")
           (or (= i 0) (not (or (part? (string-ref s (- i 1))) (char=? (string-ref s (- i 1)) #\.))))
           (or (= (+ i 6) n) (not (part? (string-ref s (+ i 6)))))))
    (cond ((and (> n 0) (not (char-numeric? (string-ref s 0))) (not (char=? (string-ref s 0) #\.))
                (every-char? (lambda (c) (or (part? c) (char=? c #\.)))))
           'name)
          (else
           (let loop ((i 0) (inside #f))          ; inside: the quote that will end this string
             (cond ((>= i n) 'expression)
                   (inside (let ((c (string-ref s i))) (loop (+ i (if (char=? c #\\) 2 1)) (if (char=? c inside) #f inside))))
                   (else (let ((c (string-ref s i)))
                           (cond ((or (char=? c #\") (char=? c #\') (char=? c #\`)) (loop (+ i 1) c))
                                 ((or (char=? c #\;) (return-at? i)) 'statements)
                                 (else (loop (+ i 1) #f)))))))))))

(define js-reserved
  '("arguments" "await" "break" "case" "catch" "class" "const" "continue" "debugger" "default" "delete" "do" "else" "enum" "eval" "export" "extends" "false"
    "finally" "for" "function" "if" "implements" "import" "in" "instanceof" "interface" "let" "new" "null" "package" "private" "protected" "public" "return"
    "static" "super" "switch" "this" "throw" "true" "try" "typeof" "var" "void" "while" "with" "yield"))
(define (js-parameter name)
  (let ((s (symbol->string name)))
    (define (ok? i) (let ((c (string-ref s i))) (or (char-alphabetic? c) (char=? c #\_) (char=? c #\$) (and (> i 0) (char-numeric? c)))))
    (if (not (and (let loop ((i 0)) (or (= i (string-length s)) (and (ok? i) (loop (+ i 1))))) (not (member s js-reserved))))
        (error "this parameter of a host function is not a name in JavaScript, use another:" name))
    s))

;; ---- Types -------------------------------------------------------------------------------------------------------

;; (type low high): numbers that are a `number' there, and those that are a BigInt. #f: any fixnum
(define js-numbers
  '((int -2147483648 2147483647) (unsigned 0 4294967295) (int8 -128 127) (int16 -32768 32767) (int32 -2147483648 2147483647)
    (uint8 0 255) (uint16 0 65535) (uint32 0 4294967295) (ssize #f #f) (size 0 #f)))
(define js-big-numbers '((long #f #f) (int64 #f #f) (uint64 0 #f)))

(define (js-text-type? base) (memq base '(string bytes buffer)))
;; A result (promise T): the body is async, the call returns the number of the promise, and a second import, %js:Nw, gives what it was settled with.
(define (js-promise? type) (type-is? type 'promise))
(define (js-settled-type type) (if (js-promise? type) (cadr type) type))
(define (js-buffer? p) (let ((t (cdr p))) (eq? (if (type-is? t 'maybe) (cadr t) t) 'buffer)))
(define (check-js-type type result? form)
  (let* ((type (if result? (js-settled-type type) type)) (base (if (type-is? type 'maybe) (cadr type) type)))
    (if (not (or (assq base js-numbers) (assq base js-big-numbers) (memq base '(double float bool char char32 string bytes buffer))
                 (find-js-type base) (and result? (eq? type 'void))))
        (host-error (string-append "host type " (with-output-to-string (lambda () (write type))) " is not possible with a js body yet, in") form))))

;; Is v acceptable? The same as for C; strings may hold a 0.
(define (js-check type v trap)
  (let ((base (if (type-is? type 'maybe) (cadr type) type)))
    (define (unless-ok ok) `(if ,ok ,v ,trap))
    (define (integer low high)
      (unless-ok (cond (high `(if (fixnum? ,v) (if (>= ,v ,low) (<= ,v ,high) #f) #f))
                       (low `(if (fixnum? ,v) (>= ,v ,low) #f))
                       (else `(fixnum? ,v)))))
    (define check
      (cond ((assq base js-numbers) => (lambda (e) (integer (cadr e) (caddr e))))
            ((assq base js-big-numbers) => (lambda (e) (integer (cadr e) (caddr e))))
            ((find-js-type base) => (lambda (t) (unless-ok (if (eq? base 'js) `(%js-any? ,v) `(%js-object? ,v ,(js-descriptor t))))))
            (else (case base
                    ((double float) `(if (flonum? ,v) ,v (if (fixnum? ,v) (fixnum->flonum ,v) ,trap)))
                    ((bool) v)
                    ((char) (unless-ok `(if (char? ,v) (< (char->integer ,v) 256) #f)))
                    ((char32) (unless-ok `(char? ,v)))
                    (else (unless-ok `(%js-string? ,v)))))))   ; a string of the core: see lib/js.scm
    (if (type-is? type 'maybe) `(if ,v ,check #f) check)))

;; ---- The primitive: how operands go there, and what comes back ----------------------------------------------------

;; -> ((letter . tree) ...), the wasm parameters for the i-th operand
(define (js-operands type i)
  (let* ((base (if (type-is? type 'maybe) (cadr type) type))
         (word `($n ,i)) (address `(i32.wrap_i64 ,word)))
    (cond ((find-js-type base)            ; the slot of the object, which its record holds: 0 for #f
           (let ((slot `(i32.wrap_i64 ,(unfix `(i64.load 14 (i32.wrap_i64 ,word))))))
             (list (cons "i" (if (type-is? type 'maybe) `(choose i (i64.eq ,word (l #x05)) (i 0) ,slot) slot)))))
          ((assq base js-numbers) (list (cons "D" `(f64.convert_i64_s ,(unfix word)))))
          ((assq base js-big-numbers) (list (cons "L" (unfix word))))
          ((js-text-type? base)           ; where the bytes are, and how many: -1 for #f
           (let ((length `(i32.wrap_i64 (i64.shr_u (i64.load 0 (i32.sub ,address (i 2))) (l 16)))))
             (list (cons "i" `(i32.add ,address (i 6)))
                   (cons "i" (if (type-is? type 'maybe) `(choose i (i64.eq ,word (l #x05)) (i -1) ,length) length)))))
          (else (case base
                  ((double float) (list (cons "D" `(%n ,i))))
                  ((bool) (list (cons "i" `(i64.ne ,word (l #x05)))))
                  (else (list (cons "i" `(i32.wrap_i64 (i64.shr_u ,word (l 8)))))))))))

;; -> (letter of the wasm result, template kind, what the compiler knows of the value, tree of the word or double from the call)
(define (js-result type)
  (let ((base (if (type-is? type 'maybe) (cadr type) type)))
    (cond ((eq? base 'void) (list "" 'n 'none (lambda (call) call)))
          ((assq base js-numbers) (list "D" 'w 'fix (lambda (call) (fix `(i64.trunc_f64_s ,call)))))
          ((assq base js-big-numbers) (list "L" 'w 'fix (lambda (call) (fix call))))
          ((find-js-type base) (list "i" 'w 'fix (lambda (call) (fix `(i64.extend_i32_u ,call)))))           ; the slot of the object
          ((js-text-type? base) (list "i" 'w 'fix (lambda (call) (fix `(i64.extend_i32_u ,call)))))       ; the number of the answer
          (else (case base
                  ((double float) (list "D" 'd 'flo (lambda (call) call)))
                  ((bool) (list "i" 't 'bool (lambda (call) call)))
                  (else (list "i" 'w 'char (lambda (call) `(i64.or (i64.shl (i64.extend_i32_u ,call) (l 8)) (l #x85))))))))))

;; ---- The expansion ---------------------------------------------------------------------------------------------------

(define (js-op n) (string->symbol (string-append "%js:" (if (number? n) (number->string n) n))))

(define (same-js-function params result kind text)
  (find (lambda (f) (and (eq? kind (js-function-kind f)) (equal? text (js-function-text f)) (equal? params (js-function-params f)) (equal? result (js-function-result f))))
        js-functions))
(define (add-js-function! name params result kind body)
  ;; The same body with the same types is one function, however often it is written
  (let ((same (same-js-function params result kind (host-code-text body))))
    (if same
        (js-function-number same)
        (new-js-function! name params result kind body))))
(define (new-js-function! name params result kind body)
  (let ((f (make-js-function (length js-functions) name params result kind (host-code-text body) (host-code-file body) (host-code-line body))))
    (if (eq? kind 'name) #f (for-each (lambda (p) (js-parameter (car p))) params))
    (set! js-functions (cons f js-functions))
    (add-primitive! (js-op (js-function-number f)) (length params) (if (js-promise? result) 'fix (caddr (js-result result))))
    (if (js-promise? result)
        (add-primitive! (js-wait-op (js-function-number f)) (+ 1 (length (filter js-buffer? params))) (caddr (js-result (cadr result)))))
    (js-function-number f)))
(define (js-wait-op n) (js-op (string-append (number->string n) "w")))

;; The definition's parameters and body. constant?: the text is an expression, whatever it looks like.
(define (expand-js-function form name params result bodies constant?)
  (check-js-type result #t form)
  (for-each (lambda (p) (check-js-type (cdr p) #f form)) params)
  (let* ((body (select-js-body bodies form))
         (kind (let ((kind (js-text-kind (host-code-text body))))
                 ;; As in C, the name of a parameter is that parameter; here also what begins with it, as s.length
                 (if (and (eq? kind 'name) (or constant? (assq (string->symbol (car (string-split (host-code-text body) "."))) params)))
                     'expression
                     kind)))
         (number (add-js-function! name params result kind body))
         (indices (iota (length params)))
         (given (map (lambda (i) (js-op (string-append "p" (number->string i)))) indices))
         (values (map (lambda (p v)
                        (js-check (cdr p) (to-host name (car p) (cdr p) v) `(%trap 'host-argument ,v '#(,name ,(car p) ,(cdr p)))))
                      params given))
         (checked (map (lambda (i) (js-op (string-append "a" (number->string i)))) indices))
         (call (cons (js-op number) checked))
         (failed `(%js-raise '#(,name) (%js-error))))     ; what was thrown is taken before the call: threads may switch at it
    (list given
          `(let ,(map list checked values)
             ,(if (js-promise? result)
                  (let ((ticket (js-op "t"))
                        (buffers (append-map* (lambda (p v) (if (js-buffer? p) (list v) '())) params checked)))
                    `(let ((,ticket ,call))
                       (if (%js-failed?) ,failed
                           (begin (%js-await ,ticket)
                                  ,(js-answer (cadr result) (cons (js-wait-op number) (cons ticket buffers)) failed)))))
                  (js-answer result call failed))))))

;; What a call returns, or raises
(define (js-answer result call failed)
  (if (eq? result 'void)
      `(begin ,call (if (%js-failed?) ,failed (if #f #f)))
      (let* ((base (if (type-is? result 'maybe) (cadr result) result))
             (answer (js-op "r"))
             (rest (lambda (value) `(let ((,answer ,call)) (if (%js-failed?) ,failed ,value)))))
        (cond ((js-text-type? base) (rest `(%js-answer ,answer)))
              ((find-js-type base)    ; its record is made before the call, so that nothing can come between: see $js-adopt
               => (lambda (t)
                    `(let ((,(js-op "f") (%record ,(js-descriptor t) 0)))
                       ,(rest `(%js-adopt ,answer ,(js-op "f"))))))
              (else (rest answer))))))

;; (define-host-type name (js "Class") [(release (js "text"))]). The class may be "", or a name that is no class: then there is nothing to check.
(define (expand-js-type form)
  (let* ((name (car form))
         (release? (lambda (x) (and (pair? x) (eq? (car x) 'release))))
         (release (find release? (cdr form)))
         (class (host-code-text (select-js-body (filter (lambda (x) (not (release? x))) (cdr form)) form)))
         (release (if release (host-code-text (select-js-body (cdr release) form)) ""))
         (number (+ host-type-count 1)))
    (host-syntax (not (type-value name)) "this host type exists already:" form)
    (host-syntax (< number 256) "too many host types:" form)
    (set! host-type-count number)
    (set! host-types (cons (make-host-type name #f #f number) host-types))
    (let ((t (make-js-type name number class release)))
      (set! js-types (cons t js-types))
      `(begin
         (define ,(js-descriptor t) (%record #t ',name '(address) (lambda (it) (%js-release it))))
         (define (,(theirs (symbol-append name '?)) x) (%record? x ,(js-descriptor t)))))))

(define (select-js-body bodies form)
  (let ((target host-target))
    (set! host-target 'js)
    (let ((body (select-body bodies form)))
      (set! host-target target)
      body)))

;; ---- For the back end ------------------------------------------------------------------------------------------------

(define (append-map* f a b) (apply append (map f a b)))

;; What the program asks of the loader besides the bodies: see lib/js.scm
(define js-runtime-imports '(("take" . "ii>") ("length" . "i>i") ("error" . ">i") ("message" . "i>i") ("drop" . "i>") ("settled" . "i>i")))

(define (js-parameter-letters f)
  (string-append* (append-map* (lambda (p i) (map car (js-operands (cdr p) i))) (js-function-params f) (iota (length (js-function-params f))))))
(define (js-signature f)
  (string-append (js-parameter-letters f) ">" (if (js-promise? (js-function-result f)) "i" (car (js-result (js-function-result f))))))
(define (js-wait-signature f)
  (string-append "i" (string-append* (map (lambda (p) "i") (filter js-buffer? (js-function-params f)))) ">" (car (js-result (cadr (js-function-result f))))))

;; (name . signature) of the imports of the module that is being written: none without js bodies
(define (js-imports)
  (if (null? js-functions) '()
      (let ((l (reverse js-functions)))
        (append (map (lambda (f) (cons (js-op (js-function-number f)) (js-signature f))) l)
                (map (lambda (f) (cons (js-wait-op (js-function-number f)) (js-wait-signature f)))
                     (filter (lambda (f) (js-promise? (js-function-result f))) l))
                (map (lambda (i) (cons (js-op (car i)) (cdr i))) js-runtime-imports)))))

(define (js-import-place name)          ; (module . field), or #f
  (let ((s (symbol->string name)))
    (and (string-prefix? "%js:" s) (cons (js-module-name) (substring s 4 (string-length s))))))

(define (js-templates)
  (define none? (null? js-functions))     ; then what lib/js.scm does is never reached
  (define (runtime name kind tree otherwise) (list name kind #f (if none? otherwise tree)))
  (define (call-template op result operands)
    (list op (cadr result) #f ((cadddr result) `(call ,op ,@operands))))
  (define (start f)
    (let ((type (js-function-result f)))
      (call-template (js-op (js-function-number f))
                     (if (js-promise? type) (list "i" 'w 'fix (lambda (call) (fix `(i64.extend_i32_u ,call)))) (js-result type))
                     (append-map* (lambda (p i) (map cdr (js-operands (cdr p) i))) (js-function-params f) (iota (length (js-function-params f)))))))
  (define (wait f)                      ; operands: the number of the promise, and the buffers, to be copied back where they are now
    (call-template (js-wait-op (js-function-number f)) (js-result (cadr (js-function-result f)))
                   (cons `(i32.wrap_i64 ,(unfix '($n 0)))
                         (map (lambda (i) `(i32.add (i32.wrap_i64 ($n ,(+ i 1))) (i 6))) (iota (length (filter js-buffer? (js-function-params f))))))))
  (append
   (map start js-functions)
   (map wait (filter (lambda (f) (js-promise? (js-function-result f))) js-functions))
   (list (runtime '%js-failed? 't `(i32.load 0 (i ,raised)) '(i 0))
         (runtime '%js-error 'w (fix `(i64.extend_i32_u (call ,(js-op "error")))) '(l 5))
         (runtime '%js-length 'w (fix `(i64.extend_i32_u (call ,(js-op "length") (i32.wrap_i64 ,(unfix '$1))))) '(l 5))
         (runtime '%js-message 'w (fix `(i64.extend_i32_u (call ,(js-op "message") (i32.wrap_i64 ,(unfix '$1))))) '(l 5))
         (runtime '%js-settled? 't `(call ,(js-op "settled") (i32.wrap_i64 ,(unfix '$1))) '(i 1))
         (runtime '%js-take! 'n `(call ,(js-op "take") (i32.wrap_i64 ,(unfix '$1)) (i32.add (i32.wrap_i64 $2) (i 6))) '(seq))
         (runtime '%js-adopt 'w `(call $js-adopt (i32.wrap_i64 ,(unfix '$1)) $2) '(l 5))
         (runtime '%js-release 'n '(call $js-release $1) '(seq))
         ;; Has this record a field 4?
         (list '%js-carries? 't #f '(i64.gt_u (i64.shr_u (i64.load 0 (i32.sub (i32.wrap_i64 $1) (i 2))) (l 16)) (l 4))))))

(add-primitive! '%js-failed? 0 'bool)
(add-primitive! '%js-error 0 'fix)
(add-primitive! '%js-length 1 'fix)
(add-primitive! '%js-take! 2 'none)
(add-primitive! '%js-message 1 'fix)
(add-primitive! '%js-settled? 1 'bool)
(add-primitive! '%js-adopt 2 'any)
(add-primitive! '%js-release 1 'none)
(add-primitive! '%js-carries? 1 'bool)

;; What the runtime has for objects, src/wasm-runtime.scm: the table at `handles', [address][bytes][new since the last collection][how many may be new].
;; Entry n is the record that stands for the object in slot n, or 0. The collector does not look there: an object that nobody else refers to is gone, and
;; its slot is emptied. So the same object has the same record, and `eq?' works.
(define (js-runtime-functions)
  (define at `(i32.add (i32.load 0 (i ,handles)) (i32.shl slot (i 3))))
  `(($js-adopt ((slot i) (fresh L)) "L" ((p i) (w L) (bytes i) (new i))         ; the record of the slot; if it has none, fresh
      (if (i32.eqz slot) ((return (l #x05))))
      (set bytes (i32.load 4 (i ,handles)))
      (if (i32.ge_u (i32.shl slot (i 3)) bytes)
          ((set new (i32.add (i32.shl slot (i 4)) (i 4096)))
           (set p (call $place new))
           (memory.copy p (i32.load 0 (i ,handles)) bytes)
           (i32.store 0 (i ,handles) p) (i32.store 4 (i ,handles) new)))
      (set p ,at)
      (set w (i64.load 0 p))
      (if (i64.ne w (l 0)) ((return w)))
      (i64.store 14 (i32.wrap_i64 fresh) ,(fix '(i64.extend_i32_u slot)))
      (i64.store 0 p fresh)
      (set new (i32.add (i32.load 8 (i ,handles)) (i 1)))
      (i32.store 8 (i ,handles) new)
      ;; Many new objects: collect at the next test for space, so that the dead ones do not stay.
      (if (i32.gt_u new (choose i (i32.gt_u (i32.load 12 (i ,handles)) (i ,js-crowd)) (i32.load 12 (i ,handles)) (i ,js-crowd)))
          ((global.set crowded (i 1)) ,alarm))
      (return fresh))
    ($js-release ((record L)) "" ((slot i))
      (set slot (i32.wrap_i64 ,(unfix '(i64.load 14 (i32.wrap_i64 record)))))
      (if (i32.eqz slot) ((return)))
      (i64.store 14 (i32.wrap_i64 record) (l 0))
      (i64.store 0 ,at (l 0))
      (call ,(js-op "drop") slot)
      (return))
    ($js-sweep ((from L) (from-end L)) "" ((slot i) (end i) (w L) (a L) (first L) (alive i))   ; after all that can be reached has been copied
      (set end (i32.shr_u (i32.load 4 (i ,handles)) (i 3)))
      (block done (loop again
        (if (i32.ge_u slot end) ((br done)))
        (set w (i64.load 0 ,at))
        (if (i64.ne w (l 0))
            ((set a (i64.sub w (l 2)))
             (if (i32.and (i64.ge_u a from) (i64.lt_u a from-end))
                 ((set first (i64.load 0 (i32.wrap_i64 a)))
                  (if (i64.eq (i64.and first (l 255)) (l #x65))
                      ((i64.store 0 ,at (i64.add (i64.shr_u first (l 8)) (l 2))) (set alive (i32.add alive (i 1))))
                      ((i64.store 0 ,at (l 0)) (call ,(js-op "drop") slot))))
                 ((set alive (i32.add alive (i 1)))))))
        (set slot (i32.add slot (i 1)))
        (br again)))
      (i32.store 8 (i ,handles) (i 0))
      (i32.store 12 (i ,handles) alive)
      (return))))
(define js-crowd 10000)

;; ---- prog.js ----------------------------------------------------------------------------------------------------------

;; The body as a function of its own, which sees only its parameters and what is global
(define (js-body f)
  (let* ((n (js-function-number f)) (text (js-function-text f)) (kind (js-function-kind f))
         (params (if (eq? kind 'name)
                     (map (lambda (i) (string-append "p" (number->string i))) (iota (length (js-function-params f))))
                     (map (lambda (p) (js-parameter (car p))) (js-function-params f))))
         (list (string-append "(" (string-join params ", ") ")")))
    (string-append
     "// " (symbol->string (js-function-name f)) ", " (js-function-file f)
     (if (js-function-line f) (string-append ":" (number->string (js-function-line f))) "") "\n"
     "const tower$" (number->string n) " = " (if (js-promise? (js-function-result f)) "async " "")
     (case kind
       ((name) (string-append list " => " text list ";\n"))
       ((expression) (string-append list " => (\n" text "\n);\n"))
       (else (string-append "function " list " {\n" text "\n};\n"))))))

;; What goes between wasm and the body: values converted, the exceptions caught, and buffers copied back
;; The answer of the body, held by the expression v, checked and on its way to the program
(define (js-convert type v)
  (let ((base (if (type-is? type 'maybe) (cadr type) type))
        (maybe (if (type-is? type 'maybe) "true" "false"))
        (range (lambda (e) (string-append (if (cadr e) (number->string (cadr e)) "null") ", " (if (caddr e) (number->string (caddr e)) "null")))))
    (cond ((eq? base 'void) (string-append v ";"))
          ((find-js-type base)
           => (lambda (t)
                (let ((n (number->string (js-type-number t))))
                  (string-append "return rt.keep(" v ", " n ", " (if (equal? (js-type-class t) "") "null" (string-append "tower$class" n)) ", " maybe
                                 ", \"" (symbol->string base) "\");"))))
          ((assq base js-numbers) => (lambda (e) (string-append "return rt.int(" v ", " (range e) ", \"" (symbol->string base) "\");")))
          ((assq base js-big-numbers) => (lambda (e) (string-append "return rt.big(" v ", " (range e) ", \"" (symbol->string base) "\");")))
          (else (case base
                  ((double float) (string-append "return rt.double(" v ");"))
                  ((bool) (string-append "return rt.bool(" v ");"))
                  ((char) (string-append "return rt.char(" v ", 255);"))
                  ((char32) (string-append "return rt.char(" v ", 1114111);"))
                  ((string) (string-append "return rt.keepString(" v ", " maybe ");"))
                  (else (string-append "return rt.keepBytes(" v ", " maybe ");")))))))

;; One import. answer: statements; they are inside of a try, and `after' is done in any case.
(define (js-wrapper name in type before answer after)
  (let ((letter (car (js-result type))))
    (string-append "    \"" name "\": (" (string-join in ", ") ") => { "
                   (string-append* (map (lambda (s) (string-append s " ")) before))
                   "try { " answer " } catch (e) { rt.fail(e); " (cond ((equal? letter "") "") ((equal? letter "L") "return 0n; ") (else "return 0; ")) "}"
                   (if (null? after) "" (string-append " finally { " (string-join after " ") " }"))
                   " },\n")))

(define (js-glue f)
  (let* ((params (js-function-params f)) (result (js-function-result f)) (promise? (js-promise? result))
         (number (number->string (js-function-number f)))
         (in '()) (given '()) (before '()) (after '()) (buffers '()))
    (for-each
     (lambda (p i)
       (let* ((type (cdr p)) (b (if (type-is? type 'maybe) (cadr type) type)) (i (number->string i)) (a (string-append "a" i)))
         (cond ((js-text-type? b)
                (set! in (append in (list a (string-append "n" i))))
                (case b
                  ((string) (set! given (append given (list (string-append "rt.string(" a ", n" i ")")))))
                  ((bytes) (set! given (append given (list (string-append "rt.bytes(" a ", n" i ")")))))
                  (else (set! before (append before (list (string-append "const b" i " = rt.bytes(" a ", n" i ");"))))
                        (set! after (append after (list (string-append "rt.back(b" i ", " a ");"))))
                        (set! buffers (append buffers (list (string-append "b" i))))
                        (set! given (append given (list (string-append "b" i)))))))
               ((find-js-type b)
                (set! in (append in (list a)))
                (set! given (append given (list (string-append "rt.object(" a ")")))))
               (else
                (set! in (append in (list a)))
                (set! given (append given (list (case b
                                                  ((bool) (string-append a " !== 0"))
                                                  ((char char32) (string-append "String.fromCodePoint(" a ")"))
                                                  (else a)))))))))
     params (iota (length params)))
    (let ((call (string-append "tower$" number "(" (string-join given ", ") ")")))
      (if (not promise?)
          (js-wrapper number in result before (js-convert result call) after)
          ;; Buffers go back when the promise has been settled, to where they are then
          (let ((back (map (lambda (i) (string-append "q" (number->string i))) (iota (length buffers)))))
            (string-append
             (js-wrapper number in 'int32 before (string-append "return rt.promise(" call ", [" (string-join buffers ", ") "]);") '())
             (js-wrapper (string-append number "w") (cons "t" back) (cadr result) '()
                         (string-append "const s = rt.settled(t); "
                                        (string-append* (map (lambda (q i) (string-append "rt.back(s.buffers[" (number->string i) "], " q "); "))
                                                             back (iota (length back))))
                                        "if (s.failed) throw s.error; " (js-convert (cadr result) "s.value"))
                         '())))))))

(define (js-type-text t)
  (let ((n (number->string (js-type-number t))) (name (symbol->string (js-type-name t))) (class (js-type-class t)) (release (js-type-release t)))
    (string-append
     (if (equal? class "") ""
         (string-append "// " name "\nconst tower$class" n " = x => { const c = (\n" class "\n); return typeof c !== \"function\" || x instanceof c; };\n"))
     (if (equal? release "") ""
         (string-append "// releases a " name "\nconst tower$release" n
                        (case (js-text-kind release)
                          ((name) (string-append " = it => " release "(it);\n"))
                          ((expression) (string-append " = it => (\n" release "\n);\n"))
                          (else (string-append " = function (it) {\n" release "\n};\n"))))))))
(define (js-code)
  (let ((l (reverse js-functions)) (types (reverse js-types)))
    (string-append (string-append* (map js-type-text types)) (string-append* (map js-body l))
                   "\nexport default rt => {\n"
                   (string-append* (map (lambda (t) (let ((n (number->string (js-type-number t))))
                                                      (if (equal? (js-type-release t) "") "" (string-append "    rt.release(" n ", tower$release" n ");\n"))))
                                        types))
                   "    return {\n" (string-append* (map js-glue l)) "    };\n};\n")))
(define (js-module-name) (string-append "js:" (number->string (bitwise-and (content-hash (js-code)) #xFFFFFFFFFFFFFFF) 16)))

(define (js-file)
  (string-append "// Written by Tower next to the .wasm file: the js bodies of the program, and what converts for them. runtime/wasm/tower.js loads both.\n"
                 (js-code)
                 "const tower$module = \"" (js-module-name) "\";\nexport { tower$module as module };\n"))

;; prog.wasm -> prog.js
(define (js-file-name output)
  (let ((n (string-length output)))
    (string-append (if (and (> n 5) (string=? (substring output (- n 5) n) ".wasm")) (substring output 0 (- n 5)) output) ".js")))
(define (write-js-file output)
  (if (pair? js-functions)
      (if output
          (write-file (js-file-name output) (js-file))
          (error "a program with js bodies is two files: give the name of the first with -o"))))
