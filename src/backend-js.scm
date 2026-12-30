;; The back end for JavaScript: IR -> the text of a script, with the runtime, runtime/js/tower.js, in front. How it works: runtime/js/AGENTS.md.
;;
;; A procedure becomes several functions without parameters: one for its entry, one for each place a call returns to, and one for
;; each join or loop that is reached from another of these. Each returns the next function to run (there are no tail calls in most
;; engines), with the arguments in registers. Frames are on our own stack: the saved values, then the function that takes them.

(define js-procs (make-table))           ; label of a procedure of the program -> (params rest?)
(define js-names (make-table))           ; label -> name of its function
(define js-general (make-table))         ; label -> name of its function for any number of arguments
(define js-closures (make-table))        ; label -> name of its static closure
(define js-symbols (make-table))         ; symbol -> name of its constant
(define js-constants (make-table))       ; expression -> name of the constant that has its value
(define js-closure-labels (make-table))  ; label -> #t: closures of it are made
(define js-symbol-list '())              ; the last one first
(define js-constant-list '())            ; ((name . expression) ...), the last one first
(define js-runtime-used '())             ; labels of procedures of the runtime that the program mentions
(define js-low (make-table))             ; name of a low-level procedure -> (name of its function, parameter types, result type)
(define js-low-mode? #f)                 ; writing one: doubles and words are numbers, and nothing is boxed
(define js-described '())                ; ((label . name of the constant) ...): what `%closure-parts' says
(define js-todo '())                     ; functions still to be written: procedures without arguments
(define js-count 0)
(define js-out #f)                       ; the port that functions are written to

(define (js-new-name prefix)
  (set! js-count (+ js-count 1))
  (string-append prefix (number->string js-count)))
(define (js-emit . strings) (for-each (lambda (s) (write-string s js-out)) strings))
(define js-variables (make-table))       ; id of a variable -> its name, the same short ones in each procedure: they compress better
(define (js-later! thunk)                ; with the names of the procedure that asks for it
  (let ((variables js-variables))
    (set! js-todo (cons (lambda () (set! js-variables variables) (thunk)) js-todo))))
(define (js-join strings) (string-join strings ","))

;; ---- Names and constants ---------------------------------------------------------------------------

(define (js-mangle name)
  (let ((s (symbol-name name)))
    (string-append*
     (map (lambda (c)
            (cond ((or (char-alphabetic? c) (char-numeric? c)) (string c))
                  ((char=? c #\-) "_")
                  (else (string-append "_" (number->string (char->integer c) 16)))))
          (string->list s)))))

(define (js-hex2 b) (string-append (if (< b 16) "0" "") (number->string b 16)))
(define (js-quoted s)                    ; a string of bytes, one character each
  (string-append
   "\""
   (string-append*
    (map (lambda (i)
           (let ((b (byte-ref s i)))
             (if (and (>= b 32) (< b 127) (not (= b 34)) (not (= b 92))) (string (integer->char b)) (string-append "\\x" (js-hex2 b)))))
         (iota (string-length s))))
   "\""))

(define (js-symbol s)
  (or (table-ref js-symbols s #f)
      (let ((name (js-new-name "s")))
        (table-set! js-symbols s name)
        (set! js-symbol-list (cons s js-symbol-list))
        name)))

(define (js-hoist expression)
  (or (table-ref js-constants expression #f)
      (let ((name (js-new-name "k")))
        (table-set! js-constants expression name)
        (set! js-constant-list (cons (cons name expression) js-constant-list))
        name)))

(define (js-double x)
  (cond ((nan? x) "NaN")
        ((infinite? x) (if (> x 0.) "Infinity" "-Infinity"))
        (else (number->string x))))

(define (js-datum d)                     ; an expression for the constant d, a name or a literal
  (cond ((eq? d #t) "true")
        ((eq? d #f) "false")
        ((null? d) "$nil")
        ((fixnum? d)
         (if (and (<= d 9007199254740991) (>= d -9007199254740991))
             (if (< d 0) (string-append "(" (number->string d) ")") (number->string d))
             (js-hoist (string-append (number->string d) "n"))))
        ((flonum? d) (js-hoist (string-append "new $F(" (js-double d) ")")))
        ((symbol? d) (js-symbol d))
        ((string? d) (js-hoist (string-append "$str(" (js-quoted d) ")")))
        ((char? d) (js-hoist (string-append "$ch(" (number->string (char->integer d)) ")")))
        ((pair? d) (let* ((a (js-datum (car d))) (b (js-datum (cdr d)))) (js-hoist (string-append "new $P(" a "," b ")"))))
        ((vector? d) (js-hoist (string-append "[" (js-join (map js-datum (vector->list d))) "]")))
        ((f64vector? d)
         (js-hoist (string-append "new Float64Array([" (js-join (map (lambda (i) (js-double (f64vector-ref d i))) (iota (f64vector-length d)))) "])")))
        ((void? d) "$void")
        ((eof-object? d) "$eof")
        (else (error "JavaScript back end: a constant of an unknown kind:" d))))

(define (js-var v)
  (or (table-ref js-variables (var-id v) #f)
      (let ((name (string-append "x" (number->string (+ (table-count js-variables) 1)))))
        (table-set! js-variables (var-id v) name)
        name)))
(define (js-atom a)
  (cond ((record? a) (js-var a))
        ((and js-low-mode? (eq? (car a) 'quote))
         (let* ((d (cadr a)) (text (cond ((flonum? d) (js-double d)) ((fixnum? d) (number->string d)) (else (js-datum d)))))
           (if (string-prefix? "-" text) (string-append "(" text ")") text)))
        ((eq? (car a) 'quote) (js-datum (cadr a)))
        ((eq? (car a) 'proc) (js-static-closure (cadr a)))
        (else (error "JavaScript back end: not an atom:" a))))

;; ---- Procedures and closures --------------------------------------------------------------------------

(define (js-function label)              ; the name of the function for a direct call
  (or (table-ref js-names label #f)
      (let ((name (if (table-has? js-procs label) (js-new-name "f") (string-append "R_" (js-mangle label)))))
        (if (not (table-has? js-procs label)) (set! js-runtime-used (cons label js-runtime-used)))
        (table-set! js-names label name)
        name)))

(define (js-general-function label clauses)      ; clauses: ((required rest? label) ...)
  (or (table-ref js-general label #f)
      (let ((name (js-new-name "g")))
        (table-set! js-general label name)
        (js-later!
         (lambda ()
           (js-emit "function " name "(){")
           (for-each (lambda (c)
                       (let ((n (number->string (car c))) (f (js-function (caddr c))))
                         (if (cadr c)
                             (js-emit "if($argc>=" n "){$rest(" n ");return " f ";}")
                             (js-emit "if($argc===" n ")return " f ";"))))
                     clauses)
           (js-emit "$arity();}\n")))
        name)))

;; The first three arguments of new $C: code, number of arguments it takes, code for any number.
(define (js-code label)
  (define (same g) (string-append g ",-1," g))
  (define (fixed f n) (string-append f "," (number->string n) ",$arity"))
  (table-set! js-closure-labels label #t)
  (let ((entries (table-ref clause-entries label #f)) (proc (table-ref js-procs label #f)))
    (cond (entries
           (let ((g (js-general-function label entries)) (usual (usual-clause label)))
             (if usual (string-append (js-function (caddr usual)) "," (number->string (car usual)) "," g) (same g))))
          ((eq? label 'apply) (set! js-runtime-used (cons label js-runtime-used)) (same "$apply_general"))
          ((not proc) (fixed (js-function label) (cadr (assq label runtime-procedures))))
          ((cadr proc) (same (js-general-function label (list (list (- (length (car proc)) 1) #t label)))))
          (else (fixed (js-function label) (length (car proc)))))))

(define (js-static-closure label)
  (or (table-ref js-closures label #f)
      (let ((name (js-hoist (string-append "new $C(" (js-code label) ")"))))
        (table-set! js-closures label name)
        name)))

;; ---- Operations --------------------------------------------------------------------------------------

;; op -> the expression, with $1, $2... for the operands. Those that test give true or false.
(define js-templates (make-table))
(for-each
 (lambda (e) (table-set! js-templates (car e) (cadr e)))
 '((cons "new $P($1,$2)") (car "$car($1)") (cdr "$cdr($1)") (%car "$1.a") (%cdr "$1.d")
   (set-car! "$setcar($1,$2)") (set-cdr! "$setcdr($1,$2)") (%set-car! "$1.a=$2") (%set-cdr! "$1.d=$2")
   (%open-pair "new $P($1,$open)") (%open? "$1.d===$open")
   (eq? "$1===$2") (pair? "$1 instanceof $P") (null? "$1===$nil") (fixnum? "$isfix($1)") (flonum? "$1 instanceof $F")
   (char? "$1 instanceof $Ch") (symbol? "$1 instanceof $Sy") (string? "$isstr($1)") (vector? "Array.isArray($1)")
   (procedure? "$1 instanceof $C") (record? "$1 instanceof $R") (f64vector? "$isfv($1)")
   (bignum? "false") (ratio? "false") (%flcomplex? "false")
   (+ "$add($1,$2)") (- "$sub($1,$2)") (* "$mul($1,$2)") (/ "$div($1,$2)") (%negate "$neg($1,$2)")
   (%any+ "$add($1,$2)") (%any- "$sub($1,$2)") (%any* "$mul($1,$2)")
   (= "$eq($1,$2)") (< "$lt($1,$2)") (> "$gt($1,$2)") (<= "$le($1,$2)") (>= "$ge($1,$2)")
   (%fx+ "$add($1,$2)") (%fx- "$sub($1,$2)") (%fx* "$mul($1,$2)") (%fxnegate "$neg($1,$2)")
   (%fx= "$1===$2") (%fx< "$1<$2") (%fx> "$1>$2") (%fx<= "$1<=$2") (%fx>= "$1>=$2")
   (quotient "$quot($1,$2)") (remainder "$rem($1,$2)") (%fxquotient "$quot($1,$2)") (%fxremainder "$rem($1,$2)")
   (bitwise-and "$and($1,$2)") (bitwise-or "$ior($1,$2)") (bitwise-xor "$xor($1,$2)")
   (%fxand "$and($1,$2)") (%fxor "$ior($1,$2)") (%fxxor "$xor($1,$2)")
   (shift-left "$shl($1,$2)") (shift-right "$shr($1,$2)") (%shift-left "$shl($1,$2)") (%shift-right "$shr($1,$2)")
   (wrap+ "$wadd($1,$2)") (wrap- "$wsub($1,$2)") (wrap* "$wmul($1,$2)")
   (%wrap+ "$wadd($1,$2)") (%wrap- "$wsub($1,$2)") (%wrap* "$wmul($1,$2)")
   (%sum-fits? "$sumfits($1,$2)") (%difference-fits? "$difffits($1,$2)") (%product-fits? "$prodfits($1,$2)")
   (%fx-sum-fits? "$sumfits($1,$2)") (%fx-difference-fits? "$difffits($1,$2)") (%fx-product-fits? "$prodfits($1,$2)")
   (%index? "$index($1,$2)")
   (%fl+ "new $F($num($1)+$num($2))") (%fl- "new $F($num($1)-$num($2))") (%fl* "new $F($num($1)*$num($2))") (%fl/ "new $F($num($1)/$num($2))")
   (%fl= "$num($1)===$num($2)") (%fl< "$num($1)<$num($2)") (%fl> "$num($1)>$num($2)") (%fl<= "$num($1)<=$num($2)") (%fl>= "$num($1)>=$num($2)")
   (%root? "$num($1)===$num($1)")
   (%flonum "$flonum($1)") (%promised-flonum "$flonum($1)") (%fixnum->flonum "new $F(Number($1))") (%need-flonum "$needfl($1,$2)")
   (%fl*alone "new $F($num($1)*$num($2))") (%flsqrt "new $F(Math.sqrt($num($1)))") (%flfloor "new $F(Math.floor($num($1)))")
   (fixnum->flonum "$tofl($1)") (flonum->fixnum "$tofix($1)")
   (flsqrt "new $F(Math.sqrt($fl(\"flsqrt\",$1)))") (flfloor "new $F(Math.floor($fl(\"flfloor\",$1)))")
   (flonum-high "$high($1)") (flonum-low "$low($1)") (make-flonum "$mkfl($1,$2)")
   (char->integer "$chi($1)") (%char->integer "$1.c") (integer->char "$ich($1)") (%integer->char "$ch($1)")
   (string-length "$slen($1)") (%string-length "$1.length") (byte-ref "$bref($1,$2)") (%byte-ref "$bref($1,$2)") (%byte "$1[$2]")
   (byte-set! "$bset($1,$2,$3)") (%byte-set! "$bset($1,$2,$3)") (%set-byte! "$1[$2]=$3")
   (vector-length "$vlen($1)") (%vector-length "$1.length") (vector-ref "$vref($1,$2)") (%vector-ref "$vref($1,$2)") (%element "$1[$2]")
   (vector-set! "$vset($1,$2,$3)") (%vector-set! "$vset($1,$2,$3)") (%set-element! "$1[$2]=$3")
   (f64vector-length "$flen($1)") (%f64vector-length "$1.length") (f64vector-ref "$fref($1,$2)") (%f64vector-ref "$fref($1,$2)")
   (%f64-element "new $F($1[$2])") (f64vector-set! "$fset($1,$2,$3)") (%f64vector-store! "$fstore($1,$2,$3)")
   (%f64vector-set! "$fstore($1,$2,$3)") (%set-f64-element! "$1[$2]=$num($3)")
   (symbol-value "$symval($1)") (set-symbol-value! "$setsym($1,$2)") (symbol-bound? "$bound($1)")
   (symbol-name "$symname($1)") (symbol-hash "$symhash($1)")
   (%record? "$isrec($1,$2)") (%record-ref "$1.f[$2]") (%record-word "$1.f[$2]") (%record-set! "$1.f[$2]=$3")
   (%set-record-word! "$1.f[$2]=$3") (%record-ref-flonum "$1.f[$2]") (%record-set-flonum! "$1.f[$2]=$flonum($3)")
   (void "$void") (eof-object "$eof") (%dynamic "$dyn") (%set-dynamic! "$dyn=$1") (%dynamic-binding "$binding($1)")
   (%thread "$thread") (%set-thread! "$thread=$1") (%record-cas! "$cas($1,$2,$3,$4)") (%record-word-cas! "$cas($1,$2,$3,$4)")
   (cell "new $B($1)") (cell-ref "$1.v") (cell-set! "$1.v=$2")))

;; In a low-level procedure doubles and words are numbers. A word of a fixnum is 8 times its value, as with C.
(define js-low-templates (make-table))
(for-each
 (lambda (e) (table-set! js-low-templates (car e) (cadr e)))
 '((%fl+ "$1+$2") (%fl- "$1-$2") (%fl* "$1*$2") (%fl*alone "$1*$2") (%fl/ "$1/$2") (%flsqrt "Math.sqrt($1)") (%flfloor "Math.floor($1)")
   (%fl= "$1===$2") (%fl< "$1<$2") (%fl> "$1>$2") (%fl<= "$1<=$2") (%fl>= "$1>=$2")
   (value->word "$1*8") (word->value "$1/8") (double->word "Math.trunc($1)+0") (word->double "$1")
   (%word+ "$1+$2") (%word- "$1-$2") (%word* "$1*$2") (%word-and "$and($1,$2)") (%word-shift-right "$shr($1,$2)")
   (%word= "$1===$2") (%word< "$1<$2") (%word> "$1>$2") (%word<= "$1<=$2") (%word>= "$1>=$2")))

;; These say something to a debugger, a profiler or a collector, of which we have none here.
(define js-ignored '(%blame! %note-caller! %line %unchecked %inlining %in-order! %hold! %let-go!))

(define (js-fill template operands)      ; replaces $1 ... $9; other $ are names of the runtime
  (let ((n (string-length template)))
    (let loop ((i 0) (start 0) (parts '()))
      (cond ((= i n) (string-append* (reverse (cons (substring template start n) parts))))
            ((and (= (byte-ref template i) 36) (< (+ i 1) n) (< 48 (byte-ref template (+ i 1))) (< (byte-ref template (+ i 1)) 58))
             (loop (+ i 2) (+ i 2)
                   (let* ((operand (list-ref operands (- (byte-ref template (+ i 1)) 49)))
                          ;; 1.f is no JavaScript
                          (operand (if (and (< (+ i 2) n) (= (byte-ref template (+ i 2)) 46) (char-numeric? (string-ref operand 0)))
                                       (string-append "(" operand ")") operand)))
                     (cons operand (cons (substring template start i) parts)))))
            (else (loop (+ i 1) start parts))))))

(define (js-operation s)                 ; an expression, or #f if nothing is to be done
  (if (or (record? s) (memq (car s) '(quote proc))) (js-atom s)
      (let ((op (car s)) (args (cdr s)))
        (define (operands) (map js-atom args))
        (cond
         ((table-ref js-low op #f) => (lambda (low) (js-low-call low (operands))))
         (js-low-mode?
          (let ((t (table-ref js-low-templates op #f)))
            (if t (js-fill t (operands)) (string-append "$missing(\"the low-level operation " (symbol->string op) "\")"))))
         ((table-ref js-templates op #f) => (lambda (t) (js-fill t (operands))))
         ((memq op js-ignored) #f)
         (else
          (case op
            ((self) "$self")
            ((free) (string-append "$self.e[" (number->string (car args)) "]"))
            ((global) (string-append "$glob(" (js-symbol (car args)) ")"))
            ((%global) (string-append (js-symbol (car args)) ".v"))
            ((set-global!) (string-append (js-symbol (car args)) ".v=" (js-atom (cadr args))))
            ((closure)
             (string-append "new $C(" (js-code (car args)) ",[" (js-join (map js-atom (cdr args))) "])"))
            ((closure-set!)
             (string-append (js-atom (car args)) ".e[" (number->string (cadr args)) "]=" (js-atom (caddr args))))
            ((vector) (string-append "[" (js-join (operands)) "]"))
            ((%record) (string-append "new $R([" (js-join (operands)) "])"))
            ((%record-with-flonums)     ; a 0 where the C target has a header: the numbers of the fields stay
             (let* ((n (cadar args)) (k (- (length args) n 1)) (words (map js-atom (cdr args))))
               (string-append "new $R([" (js-join (append (list-head words k) (cons "0" (list-tail words k)))) "])")))
            (else (string-append "$missing(\"the operation " (symbol->string op) "\")"))))))))

;; A low-level procedure takes and gives numbers where C has doubles.
(define (js-low-call low operands)
  (let ((call (string-append (car low) "("
                             (js-join (map (lambda (type x) (if (and (eq? type 'double) (not js-low-mode?)) (string-append "$num(" x ")") x))
                                           (cadr low) operands))
                             ")")))
    (if (and (eq? (caddr low) 'double) (not js-low-mode?)) (string-append "new $F(" call ")") call)))

(define (js-write-low-procedure! p)
  (match p
    ((_ name params result body)
     (set! js-low-mode? #t)
     (set! js-variables (make-table))
     (js-emit "function " (car (table-ref js-low name #f)) "(" (js-join (map (lambda (p) (js-var (car p))) params)) "){")
     (js-emit-procedure body)
     (js-emit "}\n")
     (set! js-low-mode? #f))))

;; ---- Segments ------------------------------------------------------------------------------------------

;; Which joins and loops are reached from a function other than the one they are in? Those become functions of their own.
(define (js-find-functions body)         ; -> table: id of a label -> #t
  (define marked (make-table))
  (let again ()
    (define homes (make-table))
    (define segments 0)
    (define changed? #f)
    (define (next!) (set! segments (+ segments 1)) segments)
    (define (walk t here)
      (case (car t)
        ((let) (walk (cadddr t) here))
        ((do) (walk (caddr t) here))
        ((call) (walk (list-ref t 4) (next!)))
        ((if) (walk (caddr t) here) (walk (cadddr t) here))
        ((join) (match t
                  ((_ j params after body)
                   (table-set! homes (label-id j) here)
                   (walk body here)
                   (walk after (if (table-ref marked (label-id j) #f) (next!) here)))))
        ((loop) (match t
                  ((_ l params inits body . more)
                   (let ((there (if (table-ref marked (label-id l) #f) (next!) here)))
                     (table-set! homes (label-id l) there)
                     (walk body there)))))
        ((goto) (let ((id (label-id (cadr t))))
                  (if (and (not (= (table-ref homes id #f) here)) (not (table-ref marked id #f)))
                      (begin (table-set! marked id #t) (set! changed? #t)))))))
    (walk body 0)
    (if changed? (again)))
  marked)

(define (js-register i)
  (if (< i 8) (string-append "a" (number->string i)) (string-append "X[" (number->string i) "]")))
(define (js-load-registers values)
  (for-each (lambda (v i) (js-emit (js-register i) "=" v ";")) values (iota (length values))))
(define (js-declare names values)
  (if (pair? names) (js-emit "let " (js-join (map (lambda (n v) (string-append n "=" v)) names values)) ";")))
(define (js-pops vars)                   ; what was pushed in this order
  (js-declare (map js-var (reverse vars)) (map (lambda (v) "$S.pop()") vars)))
(define (js-push names)
  (if (pair? names) (js-emit "$S.push(" (js-join names) ");")))

;; The functions of one procedure. here: the loops whose body this function is in, so that a goto is `continue'.
(define (js-emit-procedure body)
  (define marked (js-find-functions body))
  (define labels (make-table))           ; id -> (name loop? params)
  (define (label-function? l) (table-ref marked (label-id l) #f))
  (define (label-name! l loop? params)
    (let ((name (js-new-name (if loop? "L" "J"))))
      (table-set! labels (label-id l) (list name loop? params))
      name))
  (define (go-to-function l args)        ; push what it needs, and pass the arguments
    (let ((name (car (table-ref labels (label-id l) #f))))
      (js-push (map js-var (label-info l)))
      (js-load-registers args)
      (js-emit "return " name ";")))
  (define (label-function! name l params body loop?)
    (js-later!
     (lambda ()
       (js-emit "function " name "(){")
       (js-pops (label-info l))
       (js-declare (map js-var params) (map js-register (iota (length params))))
       (if loop?
           (begin (js-emit name ":for(;;){") (emit body (list (label-id l)) #f) (js-emit "}"))
           (emit body '() #f))
       (js-emit "}\n"))))
  (define (statement s)
    (let ((e (js-operation s)))
      (if e (js-emit e ";"))))
  (define (condition c)
    (cond ((or (record? c) (memq (car c) '(quote proc))) (string-append (js-atom c) "!==false"))
          (else (js-operation c))))
  (define (target f n)                   ; after the registers are loaded
    (cond ((and (pair? f) (eq? (car f) 'known))
           (if (pair? (cddr f)) (js-emit "$self=" (js-atom (caddr f)) ";"))
           (js-emit "return " (js-function (cadr f)) ";"))
          (else
           (let ((a (if (and (pair? f) (eq? (car f) 'unchecked)) (cadr f) f)))
             (js-emit "return $call(" (js-atom a) "," (number->string n) ");")))))
  (define (emit t here entry?)
    (case (car t)
      ((let)
       (let* ((v (cadr t)) (s (caddr t)))
         (if (and (not entry?) (pair? s) (memq (car s) '(self free)))
             (error "JavaScript back end: the closure is not known here:" s))
         (let ((e (js-operation s)))
           (cond ((and v e) (js-emit "let " (js-var v) "=" e ";"))
                 (v (js-emit "let " (js-var v) "=$void;"))
                 (e (js-emit e ";")))))
       (emit (cadddr t) here entry?))
      ((do) (statement (cadr t)) (emit (caddr t) here entry?))
      ((return) (if js-low-mode? (js-emit "return " (js-atom (cadr t)) ";") (js-emit "$v=" (js-atom (cadr t)) ";return $S.pop();")))
      ((if)
       (js-emit "if(" (condition (cadr t)) "){")
       (emit (caddr t) here entry?)
       (js-emit "}else{")
       (emit (cadddr t) here entry?)
       (js-emit "}"))
      ((tail)
       (let ((f (cadr t)) (args (map js-atom (caddr t))))
         (js-load-registers args)
         (target f (length args))))
      ((call)
       (let* ((x (cadr t)) (f (caddr t)) (args (map js-atom (cadddr t))) (rest (list-ref t 4)) (live (list-ref t 5))
              (name (js-new-name "r")))
         (js-push (append (map js-var live) (list name)))
         (js-load-registers args)
         (target f (length args))
         (js-later!
          (lambda ()
            (js-emit "function " name "(){")
            (js-pops live)
            (if x (js-emit "let " (js-var x) "=$v;"))
            (emit rest '() #f)
            (js-emit "}\n")))))
      ((join)
       (match t
         ((_ j params after body)
          (let ((name (label-name! j #f params)))
            (if (label-function? j)
                (begin (label-function! name j params after #f)
                       (emit body here entry?))
                (begin
                  (if (pair? params) (js-emit "let " (js-join (map js-var params)) ";"))
                  (js-emit name ":{")
                  (emit body here entry?)
                  (js-emit "}")
                  (emit after here entry?)))))))
      ((loop)
       (match t
         ((_ l params inits body . more)
          (let ((name (label-name! l #t params)) (values (map js-atom inits)))
            (if (label-function? l)
                (begin (label-function! name l params body #t)
                       (go-to-function l values))
                (begin
                  (js-declare (map js-var params) values)
                  (js-emit name ":for(;;){")
                  (emit body here entry?)
                  (js-emit "}")))))))
      ((goto)
       (let* ((l (cadr t)) (args (map js-atom (cddr t))) (info (table-ref labels (label-id l) #f))
              (name (car info)) (loop? (cadr info)) (params (map js-var (caddr info))))
         (if (and (label-function? l) (not (and loop? (memv (label-id l) here))))
             (go-to-function l args)
             ;; All at once: through temporaries if an argument is a parameter that was just assigned.
             (let* ((moves (filter (lambda (m) (not (equal? (car m) (cadr m)))) (map list params args)))
                    (clash? (let check ((l moves) (written '()))
                              (and (pair? l) (or (member (cadr (car l)) written) (check (cdr l) (cons (car (car l)) written)))))))
               (if clash?
                   (let ((temporaries (map (lambda (m) (js-new-name "t")) moves)))
                     (js-declare temporaries (map cadr moves))
                     (for-each (lambda (m t) (js-emit (car m) "=" t ";")) moves temporaries))
                   (for-each (lambda (m) (js-emit (car m) "=" (cadr m) ";")) moves))
               (js-emit (if loop? "continue " "break ") name ";")))))
      (else (error "JavaScript back end: unknown expression" (car t)))))
  (emit body '() #t))

(define (js-description info)            ; #(name parameters captured position source), as lib/debug.scm has it
  (js-datum (vector (or (car info) 'lambda) (cadr info) (caddr info) (car (cadddr info)) (and include-source? (cdr (cadddr info))))))

(define (js-write-procedure! proc)
  (match proc
    ((_ label params rest? nfree body info)
     (set! js-described (cons (cons label (js-description info)) js-described))
     (if (not (table-ref clause-entries label #f))       ; nobody calls that directly
         (let ((body (annotate body)) (name (js-function label)))
           (set! js-variables (make-table))
           (expand-labels! body)
           (js-emit "function " name "(){")
           (js-declare (map js-var params) (map js-register (iota (length params))))
           (js-emit-procedure body)
           (js-emit "}\n"))))))

;; ---- The program -------------------------------------------------------------------------------------

;; The runtime without the lines that are only a comment, and without indentation.
(define (js-runtime-text)
  (let* ((text (read-file (string-append library-directory "../runtime/js/tower.js"))))
    (string-append*
     (map (lambda (line)
            (let ((l (string-trim line)))
              (if (or (= (string-length l) 0) (string-prefix? "//" l)) "" (string-append l "\n"))))
          (string-split text #\newline)))))

(define (js-generate checked port)
  (define program (believed checked))    ; src/improve.scm: promises have served
  (define procs (remove low? (cddr program)))
  (define lows (filter low? (cddr program)))
  (define runtime (js-runtime-text))
  (set! js-procs (make-table)) (set! js-names (make-table)) (set! js-general (make-table)) (set! js-closures (make-table))
  (set! js-symbols (make-table)) (set! js-constants (make-table)) (set! js-symbol-list '()) (set! js-constant-list '())
  (set! js-runtime-used '()) (set! js-todo '()) (set! js-count 0)
  (set! js-out (open-output-string))
  (set! js-low (make-table)) (set! js-closure-labels (make-table)) (set! js-described '()) (set! js-low-mode? #f)
  (for-each (lambda (p) (table-set! js-low (cadr p) (list (string-append "p_" (js-mangle (cadr p))) (map cadr (caddr p)) (cadddr p)))) lows)
  (for-each js-write-low-procedure! lows)
  (for-each (lambda (p) (table-set! js-procs (cadr p) (list (caddr p) (cadddr p)))) procs)
  (for-each js-write-procedure! procs)
  (let ((statics (map (lambda (s)
                        (let ((value (if (pair? (cdr s)) (js-datum (cadr (cdr s))) (js-static-closure (cdr s)))))
                          (string-append (js-symbol (car s)) ".v=" value ";\n")))
                      (cadr program)))
        (main (js-function '%main))
        (trap (js-function '%trap)))
    (let drain ()
      (when (pair? js-todo)
        (let ((write! (car js-todo))) (set! js-todo (cdr js-todo)) (write!) (drain))))
    ;; Procedures of the runtime that are used as values of their variables.
    (let ((globals
      (map (lambda (s) (string-append (js-symbol s) ".v=" (js-static-closure s) ";\n"))
           (filter (lambda (s) (and (assq s runtime-procedures) (not (assq s (cadr program))))) (reverse js-symbol-list)))))
    (let drain ()
      (when (pair? js-todo)
        (let ((write! (car js-todo))) (set! js-todo (cdr js-todo)) (write!) (drain))))
    (write-string runtime port)
    (write-string (get-output-string js-out) port)
    (for-each (lambda (label)
                (let ((name (table-ref js-names label #f)))
                  (if (and name (not (string-search runtime (string-append "function " name "("))))
                      (write-string (string-append "function " name "(){$missing(" (js-quoted (symbol-name label)) ");}\n") port))))
              (delete-duplicates js-runtime-used))
    (for-each (lambda (s) (write-string (string-append "const " (table-ref js-symbols s #f) "=$sym(" (js-quoted (symbol-name s)) ");\n") port))
              (reverse js-symbol-list))
    (for-each (lambda (c) (write-string (string-append "const " (car c) "=" (cdr c) ";\n") port)) (reverse js-constant-list))
    (for-each (lambda (s) (write-string s port)) (append statics globals))
    ;; A description is on the function that only closures of its procedure have.
    (for-each (lambda (d)
                (let ((general (table-ref js-general (car d) #f)))
                  (write-string (string-append (or general (js-function (car d))) ".i=" (cdr d) ";\n") port)))
              (filter (lambda (d) (table-has? js-closure-labels (car d))) (reverse js-described)))
    (write-string (string-append "$run(" main "," trap ");\n") port))))

(set! js-writer js-generate)
