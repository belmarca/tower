;; The languages of examples/languages, each with a small program: texts, data, and texts that are
;; known at run time only. And what becomes of an error in the interpreted program: the backtrace
;; shows its lines, not those of the interpreter.
(include "../../examples/languages/regexp.scm")
(include "../../examples/languages/brainfuck.scm")
(include "../../examples/languages/rec.scm")
(include "../../examples/languages/format.scm")

(define-regexp find-date "[0-9]+-[0-9][0-9]?-[0-9][0-9]?")
(define find-word (specialize search-regexp (parse-regexp "(ab|c)+d$")))
(define (both name f pattern text) (print name " " (f text 0) " " (regexp-search pattern text)))
(both "date" find-date "[0-9]+-[0-9][0-9]?-[0-9][0-9]?" "on 12-3, 2024-12-24 and later")
(both "word" find-word "(ab|c)+d$" "abd xcabcd")
(both "word" find-word "(ab|c)+d$" "abd xcabc")

(define hello "++++++++[>++++[>++>+++>+++>+<<<<-]>+>+>->>+[<]<-]>>.>---.+++++++..+++.>>.<-.<.+++.------.--------.>>+.>++.")
(brainfuck "++++++++[>++++[>++>+++>+++>+<<<<-]>+>+>->>+[<]<-]>>.>---.+++++++..+++.>>.<-.<.+++.------.--------.>>+.>++.")
(brainfuck hello)

(define n (string->number "15"))
(print (rec '((n) (if (< n 2) n (+ (self (- n 1)) (self (- n 2))))) n))
(format "~a is ~5d;~{ ~s~a~}~%" 'n n '(("a" 1) ("b" 2)))
(print (try (lambda () (format "~a ~a~%" n)) condition->string))

(define (counter-test) (small "
  (define (make-counter n) (lambda () (set! n (+ n 1)) n))
  (define c (make-counter 10))
  (define d (make-counter 20))
  (c) (d)
  (+ (c) (d))"))
(print (counter-test))
(define ten-thousand (string->number "10000"))
(print ((small '((define (loop i) (if (= i 0) 'done (loop (- i 1)))) loop)) (* 100 ten-thousand)))      ; a tail call is one

;; Partial application
(define (power n x) (if (= n 0) 1 (* x (power (- n 1) x))))
(define cube (specialize power 3))
(print (cube n) " " (map (specialize power 2) '(1 2 3)) " " (try (lambda () (cube 1 2)) condition-message))
(define (scale factor) (specialize (lambda (a x y) (list (* a x) (* a y))) factor))
(print ((scale n) 1 2))
