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
(define (check-js-type type result? form)
  (let ((base (if (type-is? type 'maybe) (cadr type) type)))
    (if (not (or (assq base js-numbers) (assq base js-big-numbers) (memq base '(double float bool char char32 string bytes buffer))
                 (and result? (eq? type 'void))))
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
    (cond ((assq base js-numbers) (list (cons "D" `(f64.convert_i64_s ,(unfix word)))))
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
          ((js-text-type? base) (list "i" 'w 'fix (lambda (call) (fix `(i64.extend_i32_u ,call)))))       ; the number of the answer
          (else (case base
                  ((double float) (list "D" 'd 'flo (lambda (call) call)))
                  ((bool) (list "i" 't 'bool (lambda (call) call)))
                  (else (list "i" 'w 'char (lambda (call) `(i64.or (i64.shl (i64.extend_i32_u ,call) (l 8)) (l #x85))))))))))

;; ---- The expansion ---------------------------------------------------------------------------------------------------

(define (js-op n) (string->symbol (string-append "%js:" (if (number? n) (number->string n) n))))

(define (add-js-function! name params result kind body)
  (let ((f (make-js-function (length js-functions) name params result kind (host-code-text body) (host-code-file body) (host-code-line body))))
    (if (eq? kind 'name) #f (for-each (lambda (p) (js-parameter (car p))) params))
    (set! js-functions (cons f js-functions))
    (add-primitive! (js-op (js-function-number f)) (length params) (caddr (js-result result)))
    (js-op (js-function-number f))))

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
         (op (add-js-function! name params result kind body))
         (indices (iota (length params)))
         (given (map (lambda (i) (js-op (string-append "p" (number->string i)))) indices))
         (values (map (lambda (p v)
                        (js-check (cdr p) (to-host name (car p) (cdr p) v) `(%trap 'host-argument ,v '#(,name ,(car p) ,(cdr p)))))
                      params given))
         (checked (map (lambda (i) (js-op (string-append "a" (number->string i)))) indices))
         (call (cons op checked))
         (failed `(%js-raise '#(,name) (%js-error)))     ; taken before the call: threads may switch at it
         (base (if (type-is? result 'maybe) (cadr result) result))
         (answer (js-op "r")))
    (list given
          `(let ,(map list checked values)
             ,(if (eq? result 'void)
                  `(begin ,call (if (%js-failed?) ,failed (if #f #f)))
                  `(let ((,answer ,call))
                     (if (%js-failed?) ,failed ,(if (js-text-type? base) `(%js-answer ,answer) answer))))))))

(define (select-js-body bodies form)
  (let ((target host-target))
    (set! host-target 'js)
    (let ((body (select-body bodies form)))
      (set! host-target target)
      body)))

;; ---- For the back end ------------------------------------------------------------------------------------------------

(define (append-map* f a b) (apply append (map f a b)))

;; What the program asks of the loader besides the bodies: see lib/js.scm
(define js-runtime-imports '(("take" . "ii>") ("length" . "i>i") ("error" . ">i")))

(define (js-signature f)
  (string-append (string-append* (append-map* (lambda (p i) (map car (js-operands (cdr p) i))) (js-function-params f) (iota (length (js-function-params f)))))
                 ">" (car (js-result (js-function-result f)))))

;; (name . signature) of the imports of the module that is being written: none without js bodies
(define (js-imports)
  (if (null? js-functions) '()
      (append (map (lambda (f) (cons (js-op (js-function-number f)) (js-signature f))) (reverse js-functions))
              (map (lambda (i) (cons (js-op (car i)) (cdr i))) js-runtime-imports))))

(define (js-import-place name)          ; (module . field), or #f
  (let ((s (symbol->string name)))
    (and (string-prefix? "%js:" s) (cons (js-module-name) (substring s 4 (string-length s))))))

(define (js-templates)
  (define none? (null? js-functions))     ; then what lib/js.scm does is never reached
  (define (runtime name kind tree otherwise) (list name kind #f (if none? otherwise tree)))
  (append
   (map (lambda (f)
          (let* ((result (js-result (js-function-result f)))
                 (operands (append-map* (lambda (p i) (map cdr (js-operands (cdr p) i))) (js-function-params f) (iota (length (js-function-params f))))))
            (list (js-op (js-function-number f)) (cadr result) #f ((cadddr result) `(call ,(js-op (js-function-number f)) ,@operands)))))
        js-functions)
   (list (runtime '%js-failed? 't `(i32.load 0 (i ,raised)) '(i 0))
         (runtime '%js-error 'w (fix `(i64.extend_i32_u (call ,(js-op "error")))) '(l 5))
         (runtime '%js-length 'w (fix `(i64.extend_i32_u (call ,(js-op "length") (i32.wrap_i64 ,(unfix '$1))))) '(l 5))
         (runtime '%js-take! 'n `(call ,(js-op "take") (i32.wrap_i64 ,(unfix '$1)) (i32.add (i32.wrap_i64 $2) (i 6))) '(seq)))))

(add-primitive! '%js-failed? 0 'bool)
(add-primitive! '%js-error 0 'fix)
(add-primitive! '%js-length 1 'fix)
(add-primitive! '%js-take! 2 'none)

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
     "const tower$" (number->string n)
     (case kind
       ((name) (string-append " = " list " => " text list ";\n"))
       ((expression) (string-append " = " list " => (\n" text "\n);\n"))
       (else (string-append " = function " list " {\n" text "\n};\n"))))))

;; What goes between wasm and the body: values converted, the exceptions caught, and buffers copied back
(define (js-glue f)
  (let* ((params (js-function-params f)) (result (js-function-result f))
         (base (if (type-is? result 'maybe) (cadr result) result))
         (maybe (if (type-is? result 'maybe) "true" "false"))
         (big (and (assq base js-big-numbers) #t))
         (in '()) (given '()) (before '()) (after '()))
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
                        (set! given (append given (list (string-append "b" i)))))))
               (else
                (set! in (append in (list a)))
                (set! given (append given (list (case b
                                                  ((bool) (string-append a " !== 0"))
                                                  ((char char32) (string-append "String.fromCodePoint(" a ")"))
                                                  (else a)))))))))
     params (iota (length params)))
    (let* ((call (string-append "tower$" (number->string (js-function-number f)) "(" (string-join given ", ") ")"))
           (range (lambda (e) (string-append (if (cadr e) (number->string (cadr e)) "null") ", " (if (caddr e) (number->string (caddr e)) "null"))))
           (answer (cond ((eq? base 'void) (string-append call ";"))
                         ((assq base js-numbers) => (lambda (e) (string-append "return rt.int(" call ", " (range e) ", \"" (symbol->string base) "\");")))
                         ((assq base js-big-numbers) => (lambda (e) (string-append "return rt.big(" call ", " (range e) ", \"" (symbol->string base) "\");")))
                         (else (case base
                                 ((double float) (string-append "return rt.double(" call ");"))
                                 ((bool) (string-append "return rt.bool(" call ");"))
                                 ((char) (string-append "return rt.char(" call ", 255);"))
                                 ((char32) (string-append "return rt.char(" call ", 1114111);"))
                                 ((string) (string-append "return rt.keepString(" call ", " maybe ");"))
                                 (else (string-append "return rt.keepBytes(" call ", " maybe ");"))))))
           (try (string-append "try { " answer " } catch (e) { rt.fail(e); " (cond ((eq? base 'void) "") (big "return 0n; ") (else "return 0; ")) "}"
                               (if (null? after) "" (string-append " finally { " (string-join after " ") " }")))))
      (string-append "    " (number->string (js-function-number f)) ": (" (string-join in ", ") ") => { "
                     (if (null? before) "" (string-append (string-join before " ") " ")) try " },\n"))))

(define (js-code) (let ((l (reverse js-functions))) (string-append (string-append* (map js-body l)) "\nexport default rt => ({\n" (string-append* (map js-glue l)) "});\n")))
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
