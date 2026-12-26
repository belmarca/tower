;;; vm.scm -- a virtual machine described by one table.
;;;
;;;     bin/tower --core examples/vm.scm -o vm
;;;     ./vm 100000       run the program below: steps of the Collatz sequences from 1 to n
;;;     ./vm code         its machine code, disassembled
;;;     ./vm manual       the manual of the machine
;;;
;;; The table is `define-vm' below. A macro makes three things of it: the interpreter, a
;;; low-level procedure (docs/LOWLEVEL.md) that becomes one C function; what the assembler
;;; and the disassembler need to know; and the manual.

;;; ---------------------------------------------------------------- From table to interpreter

;; An instruction is (name (operand ...) (taken ... -- left) "what it does" action).
;; Operands are bytes that follow the instruction's own. The stack effect says what it
;; takes from the stack, the top last, and what it leaves there: the value of the action,
;; or nothing. Actions can use these names, and set! the registers:
;;
;;     pc  sp                addresses: of the next instruction, of the first free stack word
;;     steps                 how many instructions to run before returning
;;     code  variables       addresses of the program, and of the variables

(define (taken effect) (if (eq? (car effect) '--) '() (cons (car effect) (taken (cdr effect)))))
(define (left effect) (cdr (memq '-- effect)))

(define (advance register bytes) (if (= bytes 0) '() `((set! ,register (+ ,register ,bytes)))))

(define (instruction-code operands effect action)
  (let ((inputs (reverse (taken effect))))
    `(let (,@(map (lambda (x i) `(,x (load-byte (+ pc ,i)))) operands (iota (length operands) 1))
           ,@(map (lambda (x i) `(,x (load (- sp ,(* 8 i))))) inputs (iota (length inputs) 1)))
       ,@(advance 'pc (+ 1 (length operands)))
       ,@(advance 'sp (* -8 (length inputs)))
       ,@(if (null? (left effect)) (list action) `((store! sp ,action) ,@(advance 'sp 8))))))

;; Defines the procedure (run! machine code steps), and the table as a list of
;; (number name operands effect description).
(define-macro (define-vm run! table . instructions)
  (let ((numbers (iota (length instructions))))
    `(begin
       (define ,table ',(map (lambda (n i) (cons n (list-head i 4))) numbers instructions))
       (define-primitive (,run! (m value) (code value) (steps value)) void
         (let* ((code (string-object-bytes code)) (pc (+ code (machine-pc m)))
                (variables (machine-variables m)) (stack (+ variables 64)) (sp (+ stack (machine-sp m)))
                (steps (fixnum->word steps)))
           (while (> steps 0)
             (set! steps (- steps 1))
             (case (load-byte pc)
               ,@(map (lambda (n i) `((,n) ,(instruction-code (cadr i) (caddr i) (list-ref i 4))))
                      numbers instructions)))
           (set-machine-pc! m (- pc code))
           (set-machine-sp! m (- sp stack)))))))

;;; ---------------------------------------------------------------- The machine

;; Its state is in a string: two registers, 8 variables, and the stack, of 8 bytes each. They
;; are relative, because a string can move while the interpreter is not running.
(define-layout (machine value 2) (header word) (pc word) (sp word) (variables address))
(define (make-machine) (make-string (* 8 (+ 2 8 32)) 0))

(define-vm run-steps! instructions
  (halt      ()   (--)       "stop, and stay here"               (begin (set! pc (- pc 1)) (set! steps 0)))
  (push      (n)  (-- n)     "push the number n"                 n)
  (load      (i)  (-- x)     "push variable i"                   (load (+ variables (* 8 i))))
  (store     (i)  (x --)     "pop x into variable i"             (store! (+ variables (* 8 i)) x))
  (add       ()   (a b -- c) "c = a + b"                         (+ a b))
  (multiply  ()   (a b -- c) "c = a * b"                         (* a b))
  (quotient  ()   (a b -- c) "c = a / b, truncated"              (quotient a b))
  (remainder ()   (a b -- c) "c = a - b * (a / b)"               (remainder a b))
  (equal     ()   (a b -- c) "c = 1 if a = b, or else 0"         (if (= a b) 1 0))
  (less      ()   (a b -- c) "c = 1 if a < b, or else 0"         (if (< a b) 1 0))
  (jump      (to) (--)       "go on at address `to`"             (set! pc (+ code to)))
  (jump-if   (to) (a --)     "go on at address `to` if a is not 0" (if (not (= a 0)) (set! pc (+ code to)))))

(define-primitive (current-address (m value)) value (word->fixnum (machine-pc m)))
(define-primitive (set-variable! (m value) (i value) (x value)) void
  (store! (+ (machine-variables m) (* 8 (fixnum->word i))) (fixnum->word x)))
(define-primitive (top-of-stack (m value)) value
  (word->fixnum (load (+ (machine-variables m) (+ (* 8 7) (machine-sp m))))))

;; Run until `halt', and return the top of the stack. A low-level procedure cannot be
;; interrupted, so it returns now and then: other threads and the collector get their turn.
(define (run code . arguments)
  (let ((m (make-machine)) (halt (car (instruction 'halt))))
    (for-each (lambda (i x) (set-variable! m i x)) (iota (length arguments)) arguments)
    (let loop ()
      (run-steps! m code 100000)
      (if (= (byte-ref code (current-address m)) halt) (top-of-stack m) (loop)))))

;;; ---------------------------------------------------------------- Assembler, disassembler, manual

(define (instruction name)
  (or (find (lambda (i) (eq? (cadr i) name)) instructions) (error "no such instruction:" name)))

;; l: instructions (name operand ...) and labels, which are symbols. Returns a string.
(define (assemble l)
  (define labels
    (let loop ((l l) (address 0))
      (cond ((null? l) '())
            ((symbol? (car l)) (cons (cons (car l) address) (loop (cdr l) address)))
            (else (loop (cdr l) (+ address (length (car l))))))))
  (define (operand x)
    (let ((n (if (symbol? x) (cdr (or (assq x labels) (error "no such label:" x))) x)))
      (if (and (fixnum? n) (<= 0 n 255)) n (error "an operand must be a byte:" x))))
  (define (code x)
    (let ((i (instruction (car x))))
      (if (not (= (length (cdr x)) (length (caddr i)))) (error "wrong number of operands:" x))
      (cons (car i) (map operand (cdr x)))))
  (let* ((bytes (append-map code (filter pair? l))) (s (make-string (length bytes) 0)))
    (for-each (lambda (i b) (byte-set! s i b)) (iota (length bytes)) bytes)
    s))

(define (disassemble code)
  (define (operand at) (string-append " " (number->string (byte-ref code at))))
  (let loop ((at 0))
    (when (< at (string-length code))
      (let* ((i (list-ref instructions (byte-ref code at))) (n (length (caddr i))))
        (print at ": " (cadr i) (string-append* (map (lambda (k) (operand (+ at k))) (iota n 1))))
        (loop (+ at n 1))))))

(define (print-manual)
  (print "| code | instruction | stack | effect |\n|--:|---|---|---|")
  (for-each (lambda (i) (print "| " (car i) " | " (cons (cadr i) (caddr i)) " | " (cadddr i) " | " (list-ref i 4) " |"))
            instructions))

;;; ---------------------------------------------------------------- A program

;; Variables: 0 is n, 1 is i, 2 is x, 3 is steps.
(define collatz
  (assemble
   '((push 1) (store 1)
     next-i
     (load 0) (load 1) (less) (jump-if end)                               ; while i <= n
     (load 1) (store 2)                                                   ;   x = i
     next-x
     (load 2) (push 1) (equal) (jump-if done)                             ;   while x != 1
     (load 3) (push 1) (add) (store 3)                                    ;     steps += 1
     (load 2) (push 2) (remainder) (jump-if odd)                          ;     if x is even
     (load 2) (push 2) (quotient) (store 2) (jump next-x)                 ;       x = x / 2
     odd
     (load 2) (push 3) (multiply) (push 1) (add) (store 2) (jump next-x)  ;     else x = 3 x + 1
     done
     (load 1) (push 1) (add) (store 1) (jump next-i)                      ;   i += 1
     end
     (load 3) (halt))))

(match (command-line)
  (("code") (disassemble collatz))
  (("manual") (print-manual))
  ((n) (print (run collatz (string->number n))))
  (_ (print "usage: vm n | code | manual")))
