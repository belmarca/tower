;;; Fuzzer for the reader: damage valid text, then read it. Either it reads, or
;;; it signals a condition of kind `read' with a position. If it reads, what it
;;; reads must survive being written and read again. Loops and crashes are for
;;; the caller to detect.
;;;
;;; Usage: fuzz-reader.scm [iterations [seed]]
(include "check.scm")

(define arguments (map string->number (delete "full" (command-line))))
(define iterations (if (pair? arguments) (car arguments) 3000))
(when (and (pair? arguments) (pair? (cdr arguments))) (random-seed! (cadr arguments)))

;; Pieces that matter to the reader
(define pieces
  '("(" ")" "[" "]" "#(" "'" "`" "," ",@" "\"" "\\" "#\\" "#;" "#|" "|#" ";" "\n" " " "." " . " "#" "#t" "#x" "#\\space"
    "\\x" "\\x41;" "\\n" "+" "-" "1e" "e5" "1.5" "99999999999999999999" "#\\x" "|" "\x0;" "\xff;" "\xce;\xbb;" "\xe2;" "a" "#!" "+inf.0" "+nan.0"))

(define (splice s start end middle)     ; replace s[start, end)
  (string-append (substring s 0 start) middle (substring s end (string-length s))))

(define (mutate s)
  (let ((i (random (+ 1 (string-length s)))) (n (string-length s)))
    (let ((j (min n (+ i (random 6)))))
      (case (random 6)
        ((0) (splice s i j ""))
        ((1) (substring s 0 i))
        ((2) (if (= i n) s (splice s i (+ i 1) (let ((b (make-string 1 (random 256)))) b))))
        ((3) (splice s i i (substring s i j)))
        (else (splice s i i (random-choice pieces)))))))

(define (written x) (let ((p (open-output-string))) (write x p) (get-output-string p)))

(define (position? message)             ; string:LINE:COLUMN: ...
  (match (string-split message #\:)
    (("string" line column . _) (and (string->number line) (string->number column)))
    (_ #f)))

(define reads 0)
(define (try-text s)
  (let ((result (try (lambda () (list (read-from-string s))) (lambda (c) c))))
    (set! checks (+ checks 1))
    (cond ((pair? result)
           (set! reads (+ reads 1))
           (check-value (list 'write-read s)
                        (try (lambda () (read-from-string (string-join (map written (car result)) " "))) condition->string)
                        (car result)))
          ((not (and (eq? (condition-kind result) 'read) (position? (condition-message result))))
           (fail! s 'a-syntax-error (condition->string result))))))

(do ((i 0 (+ i 1))) ((= i iterations))
  (let loop ((s (string-join (random-list 4 (lambda () (written (random-datum 3)))) " ")) (n (random 5)))
    (if (= n 0) (try-text s) (loop (mutate s) (- n 1)))))

(print reads " texts were valid")
(finish)
