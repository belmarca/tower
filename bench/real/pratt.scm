;;; Expressions of a language like C: a tokenizer, a parser after Pratt, a simplifier, a pretty-printer that breaks long
;;; lines (after Wadler), and a compiler to closures. What was printed is parsed again and must mean the same.

(import (scheme base) (scheme char) (scheme write) (srfi 1) (srfi 69))

;;; ---- Tokens

(define-record-type token (make-token kind value line) token? (kind token-kind) (value token-value) (line token-line))

(define-record-type syntax-problem (make-syntax-problem message line) syntax-problem?
  (message syntax-problem-message) (line syntax-problem-line))

(define two-character-operators '("==" "!=" "<=" ">=" "&&" "||"))

(define (tokenize text)
  (let ((end (string-length text)))
    (define (scan start good?)
      (let loop ((i start))
        (if (and (< i end) (good? (string-ref text i))) (loop (+ i 1)) i)))
    (let loop ((i 0) (line 1) (tokens '()))
      (if (>= i end)
          (reverse (cons (make-token 'end "end of text" line) tokens))
          (let ((c (string-ref text i)))
            (cond
             ((char=? c #\newline) (loop (+ i 1) (+ line 1) tokens))
             ((char-whitespace? c) (loop (+ i 1) line tokens))
             ((char-numeric? c)
              (let ((stop (scan i char-numeric?)))
                (loop stop line (cons (make-token 'number (string->number (substring text i stop)) line) tokens))))
             ((or (char-alphabetic? c) (char=? c #\_))
              (let ((stop (scan i (lambda (c) (or (char-alphabetic? c) (char-numeric? c) (char=? c #\_))))))
                (loop stop line (cons (make-token 'name (string->symbol (substring text i stop)) line) tokens))))
             ((and (< (+ i 1) end) (member (substring text i (+ i 2)) two-character-operators))
              => (lambda (found) (loop (+ i 2) line (cons (make-token 'operator (car found) line) tokens))))
             ((memv c (string->list "+-*/%<>!?:=(),;"))
              (loop (+ i 1) line (cons (make-token 'operator (string c) line) tokens)))
             (else (raise (make-syntax-problem (string-append "strange character " (string c)) line)))))))))

;;; ---- The tree

(define-record-type constant (make-constant value) constant? (value constant-value))
(define-record-type variable (make-variable name) variable? (name variable-name))
(define-record-type unary (make-unary operator operand) unary? (operator unary-operator) (operand unary-operand))
(define-record-type binary (make-binary operator left right) binary?
  (operator binary-operator) (left binary-left) (right binary-right))
(define-record-type choice (make-choice test then else) choice? (test choice-test) (then choice-then) (else choice-else))
(define-record-type application (make-application function arguments) application?
  (function application-function) (arguments application-arguments))

(define (tree=? a b)
  (cond ((constant? a) (and (constant? b) (= (constant-value a) (constant-value b))))
        ((variable? a) (and (variable? b) (eq? (variable-name a) (variable-name b))))
        ((unary? a) (and (unary? b) (string=? (unary-operator a) (unary-operator b)) (tree=? (unary-operand a) (unary-operand b))))
        ((binary? a) (and (binary? b) (string=? (binary-operator a) (binary-operator b))
                          (tree=? (binary-left a) (binary-left b)) (tree=? (binary-right a) (binary-right b))))
        ((choice? a) (and (choice? b) (tree=? (choice-test a) (choice-test b))
                          (tree=? (choice-then a) (choice-then b)) (tree=? (choice-else a) (choice-else b))))
        (else (and (application? b) (eq? (application-function a) (application-function b))
                   (= (length (application-arguments a)) (length (application-arguments b)))
                   (every tree=? (application-arguments a) (application-arguments b))))))

;;; ---- Parser

;; How strongly an operator binds; those of the same strength group to the left, = and ?: to the right.
(define strengths (make-hash-table string=?))
(for-each (lambda (level)
            (for-each (lambda (operator) (hash-table-set! strengths operator (car level))) (cdr level)))
          '((10 "=") (20 "?") (30 "||") (40 "&&") (50 "==" "!=") (60 "<" ">" "<=" ">=") (70 "+" "-") (80 "*" "/" "%")))
(define prefix-strength 90)

(define (strength-of operator) (hash-table-ref/default strengths operator 0))

(define (parse tokens)
  (define (current) (car tokens))
  (define (advance!)
    (let ((token (car tokens)))
      (set! tokens (cdr tokens))
      token))
  (define (operator? token text)
    (and (eq? (token-kind token) 'operator) (string=? (token-value token) text)))
  (define (complain what)
    (raise (make-syntax-problem (string-append "expected " what) (token-line (current)))))
  (define (expect! text)
    (if (operator? (current) text) (advance!) (complain text)))
  (define (expression strength)
    (let loop ((left (prefix (advance!))))
      (let* ((token (current))
             (next (if (eq? (token-kind token) 'operator) (strength-of (token-value token)) 0)))
        (if (> next strength)
            (begin (advance!) (loop (infix left (token-value token) next)))
            left))))
  (define (prefix token)
    (case (token-kind token)
      ((number) (make-constant (token-value token)))
      ((name) (if (operator? (current) "(")
                  (begin (advance!) (make-application (token-value token) (arguments)))
                  (make-variable (token-value token))))
      ((operator)
       (cond ((member (token-value token) '("-" "!"))
              (make-unary (token-value token) (expression prefix-strength)))
             ((operator? token "(")
              (let ((e (expression 0)))
                (expect! ")")
                e))
             (else (complain "an expression"))))
      (else (complain "an expression"))))
  (define (infix left operator strength)
    (cond ((string=? operator "?")
           (let ((then (expression 0)))
             (expect! ":")
             (make-choice left then (expression (- strength 1)))))
          ((string=? operator "=")
           (unless (variable? left) (complain "a variable before ="))
           (make-binary "=" left (expression (- strength 1))))
          (else (make-binary operator left (expression strength)))))
  (define (arguments)
    (if (operator? (current) ")")
        (begin (advance!) '())
        (let loop ((done (list (expression 0))))
          (cond ((operator? (current) ",") (advance!) (loop (cons (expression 0) done)))
                (else (expect! ")") (reverse done))))))
  ;; statements, each with a semicolon
  (let loop ((statements '()))
    (if (eq? (token-kind (current)) 'end)
        (reverse statements)
        (let ((e (expression 0)))
          (expect! ";")
          (loop (cons e statements))))))

;;; ---- Meaning of the operators

(define (truth b) (if b 1 0))

(define (limit n) (- (modulo (+ n 1000000) 2000001) 1000000))

(define operations
  (list (cons "+" (lambda (a b) (limit (+ a b))))
        (cons "-" (lambda (a b) (limit (- a b))))
        (cons "*" (lambda (a b) (limit (* a b))))
        (cons "/" (lambda (a b) (if (= b 0) 0 (quotient a b))))
        (cons "%" (lambda (a b) (if (= b 0) 0 (remainder a b))))
        (cons "<" (lambda (a b) (truth (< a b))))
        (cons ">" (lambda (a b) (truth (> a b))))
        (cons "<=" (lambda (a b) (truth (<= a b))))
        (cons ">=" (lambda (a b) (truth (>= a b))))
        (cons "==" (lambda (a b) (truth (= a b))))
        (cons "!=" (lambda (a b) (truth (not (= a b)))))))

(define (operation operator) (cdr (assoc operator operations)))

;;; ---- Simplifier

(define (constant-equal? tree n) (and (constant? tree) (= (constant-value tree) n)))

(define (simplify tree)
  (cond
   ((unary? tree)
    (let ((operand (simplify (unary-operand tree))))
      (cond ((and (constant? operand) (string=? (unary-operator tree) "!")) (make-constant (truth (= 0 (constant-value operand)))))
            ((and (unary? operand) (string=? (unary-operator tree) "-") (string=? (unary-operator operand) "-")) (unary-operand operand))
            (else (make-unary (unary-operator tree) operand)))))
   ((binary? tree)
    (let ((operator (binary-operator tree)) (left (simplify (binary-left tree))) (right (simplify (binary-right tree))))
      (cond ((and (constant? left) (constant? right) (assoc operator operations))
             => (lambda (entry)
                  (let ((n ((cdr entry) (constant-value left) (constant-value right))))
                    (if (< n 0) (make-unary "-" (make-constant (- n))) (make-constant n)))))
            ((and (string=? operator "+") (constant-equal? right 0)) left)
            ((and (string=? operator "+") (constant-equal? left 0)) right)
            ((and (string=? operator "-") (constant-equal? right 0)) left)
            ((and (string=? operator "*") (constant-equal? right 1)) left)
            ((and (string=? operator "*") (constant-equal? left 1)) right)
            (else (make-binary operator left right)))))
   ((choice? tree)
    (let ((test (simplify (choice-test tree))))
      (if (constant? test)
          (simplify (if (= 0 (constant-value test)) (choice-else tree) (choice-then tree)))
          (make-choice test (simplify (choice-then tree)) (simplify (choice-else tree))))))
   ((application? tree) (make-application (application-function tree) (map simplify (application-arguments tree))))
   (else tree)))

;;; ---- Pretty-printer: a document is a string, a list of documents, a line, a nest or a group

(define-record-type break (make-break) break?)
(define-record-type nest (make-nest by body) nest? (by nest-by) (body nest-body))
(define-record-type group (make-group body) group? (body group-body))

(define line (make-break))

;; Is there room for what comes, up to the first line that may be broken?
(define (fits? room stack)
  (and (>= room 0)
       (or (null? stack)
           (let ((indentation (car (car stack))) (flat? (cadr (car stack))) (doc (cddr (car stack))) (rest (cdr stack)))
             (define (with doc) (cons (cons* indentation flat? doc) rest))
             (cond ((string? doc) (fits? (- room (string-length doc)) rest))
                   ((null? doc) (fits? room rest))
                   ((pair? doc) (fits? room (cons (cons* indentation flat? (car doc)) (with (cdr doc)))))
                   ((break? doc) (or (not flat?) (fits? (- room 1) rest)))
                   ((nest? doc) (fits? room (with (nest-body doc))))
                   (else (fits? room (with (group-body doc)))))))))

(define (layout doc width out)
  (let loop ((stack (list (cons* 0 #f doc))) (column 0))
    (unless (null? stack)
      (let ((indentation (car (car stack))) (flat? (cadr (car stack))) (doc (cddr (car stack))) (rest (cdr stack)))
        (cond ((string? doc) (write-string doc out) (loop rest (+ column (string-length doc))))
              ((null? doc) (loop rest column))
              ((pair? doc) (loop (cons* (cons* indentation flat? (car doc)) (cons* indentation flat? (cdr doc)) rest) column))
              ((nest? doc) (loop (cons (cons* (+ indentation (nest-by doc)) flat? (nest-body doc)) rest) column))
              ((group? doc)
               (let ((flat (cons (cons* indentation #t (group-body doc)) rest)))
                 (loop (if (or flat? (fits? (- width column) flat))
                           flat
                           (cons (cons* indentation #f (group-body doc)) rest))
                       column)))
              (flat? (write-char #\space out) (loop rest (+ column 1)))
              (else
               (newline out)
               (write-string (make-string indentation #\space) out)
               (loop rest indentation)))))))

;; The tree as a document, with parentheses where something binds less strongly than its place needs.
(define (tree->document tree strength)
  (define (parenthesize-below own doc) (if (< own strength) (list "(" doc ")") doc))
  (cond
   ((constant? tree) (number->string (constant-value tree)))
   ((variable? tree) (symbol->string (variable-name tree)))
   ((unary? tree) (list (unary-operator tree) (tree->document (unary-operand tree) prefix-strength)))
   ((binary? tree)
    (let* ((operator (binary-operator tree)) (own (strength-of operator)) (right? (string=? operator "=")))
      (parenthesize-below own
                          (make-group (list (tree->document (binary-left tree) (if right? (+ own 1) own))
                                            " " operator
                                            (make-nest 2 (list line (tree->document (binary-right tree) (if right? own (+ own 1))))))))))
   ((choice? tree)
    (parenthesize-below 20
                        (make-group (list (tree->document (choice-test tree) 21)
                                          (make-nest 4 (list line "? " (tree->document (choice-then tree) 0)
                                                             line ": " (tree->document (choice-else tree) 20)))))))
   (else
    (list (symbol->string (application-function tree)) "("
          (make-group (make-nest 1 (separate (map (lambda (a) (tree->document a 0)) (application-arguments tree)))))
          ")"))))

(define (separate documents)
  (if (or (null? documents) (null? (cdr documents)))
      documents
      (cons* (car documents) "," line (separate (cdr documents)))))

(define (program->string statements width)
  (let ((out (open-output-string)))
    (for-each (lambda (tree) (layout (list (tree->document tree 0) ";") width out) (newline out)) statements)
    (get-output-string out)))

;;; ---- Compiler to closures; the variables are in a hash table, looked up once

(define-record-type slot (make-slot value) slot? (value slot-value set-slot-value!))

(define (compile tree table)
  (define (slot name)
    (hash-table-ref table name (lambda () (let ((s (make-slot 0))) (hash-table-set! table name s) s))))
  (define (comp tree)
    (cond
     ((constant? tree) (let ((n (constant-value tree))) (lambda () n)))
     ((variable? tree) (let ((s (slot (variable-name tree)))) (lambda () (slot-value s))))
     ((unary? tree)
      (let ((f (comp (unary-operand tree))))
        (if (string=? (unary-operator tree) "-")
            (lambda () (- (f)))
            (lambda () (truth (= 0 (f)))))))
     ((choice? tree)
      (let ((test (comp (choice-test tree))) (then (comp (choice-then tree))) (else (comp (choice-else tree))))
        (lambda () (if (= 0 (test)) (else) (then)))))
     ((application? tree)
      (let ((arguments (map comp (application-arguments tree)))
            (combine (case (application-function tree) ((min) min) ((max) max) (else +))))
        (lambda () (limit (fold (lambda (f value) (combine value (f))) 0 arguments)))))
     ((string=? (binary-operator tree) "=")
      (let ((s (slot (variable-name (binary-left tree)))) (f (comp (binary-right tree))))
        (lambda () (let ((value (f))) (set-slot-value! s value) value))))
     (else
      (let ((f (comp (binary-left tree))) (g (comp (binary-right tree))))
        (cond ((string=? (binary-operator tree) "&&") (lambda () (if (= 0 (f)) 0 (truth (not (= 0 (g)))))))
              ((string=? (binary-operator tree) "||") (lambda () (if (= 0 (f)) (truth (not (= 0 (g)))) 1)))
              (else (let ((operate (operation (binary-operator tree))))
                      (lambda () (let* ((a (f)) (b (g))) (operate a b))))))))))
  (comp tree))

;; Runs the statements so many times and gives the variables in the order of their names.
(define (execute statements times names)
  (let* ((table (make-hash-table eq?))
         (code (map (lambda (tree) (compile tree table)) statements)))
    (do ((k 0 (+ k 1))) ((= k times))
      (for-each (lambda (thunk) (thunk)) code))
    (map (lambda (name) (slot-value (hash-table-ref table name (lambda () (make-slot 0))))) names)))

;;; ---- Programs to parse

(define seed 31337)

(define (random n)
  (set! seed (modulo (* seed 48271) 2147483647))
  (modulo seed n))

(define names '(a b count total x1 y1 limit_of result))
(define operators '("+" "-" "*" "/" "%" "<" ">=" "==" "!=" "&&" "||" "+" "-" "*"))

(define (pick l) (list-ref l (random (length l))))

(define (write-random depth out)
  (define (put s) (write-string s out))
  (case (if (= depth 0) (random 2) (+ 2 (random 9)))
    ((0) (put (symbol->string (pick names))))
    ((1) (put (number->string (random 100))))
    ((2) (put (pick '("-" "!"))) (put "(") (write-random (- depth 1) out) (put ")"))
    ((3) (put (pick '("min" "max" "sum"))) (put "(")
         (write-random (- depth 1) out) (put ", ") (write-random (quotient depth 2) out) (put ")"))
    ((4) (put "(") (write-random (- depth 1) out) (put "\n? ") (write-random (- depth 1) out)
         (put " : ") (write-random (- depth 1) out) (put ")"))
    ((5 6) (put "(") (write-random (- depth 1) out) (put ")") (put (pick operators)) (write-random (quotient depth 2) out))
    (else (write-random (- depth 1) out) (put " ") (put (pick operators)) (put " ") (write-random (- depth 1) out))))

(define (random-program statements)
  (let ((out (open-output-string)))
    (do ((k 0 (+ k 1))) ((= k statements) (get-output-string out))
      (write-string (symbol->string (pick names)) out)
      (write-string " = " out)
      (write-random 5 out)
      (write-string ";\n" out))))

(define (show . things) (for-each display things) (newline))

(define (syntax-message text)
  (guard (e ((syntax-problem? e)
             (string-append "line " (number->string (syntax-problem-line e)) ": " (syntax-problem-message e))))
    (program->string (parse (tokenize text)) 60)))

(define (main programs)
  (let loop ((k 0) (characters 0) (sum 0))
    (if (< k programs)
        (let* ((text (random-program 25))
               (tree (parse (tokenize text)))
               (simple (map simplify tree))
               (printed (program->string simple 72))
               (again (parse (tokenize printed)))
               (results (execute tree 40 names)))
          (unless (and (= (length simple) (length again)) (every tree=? simple again))
            (error "parsed differently after printing" printed))
          (unless (equal? results (execute again 40 names))
            (error "simplified to something else" printed))
          (loop (+ k 1) (+ characters (string-length printed)) (limit (+ sum (apply + results)))))
        (show characters " characters printed, sum " sum)))
  (display (syntax-message "a = b = 1 + 2 * (3 - 4) - 5; x = -a * !(b + 1) ? min(a, b, 100000, total) : (c ? d : e) ? 1 : 2; a - (b - c) - d;
     something_long = (first_operand + second_operand) * third_operand + fourth_operand(1, 2, 3) / 5;"))
  (show (syntax-message "a = 1;\nb = (2 + ;"))
  (show (syntax-message "1 = 2;"))
  (show (syntax-message "a $ b")))

(main 150)
