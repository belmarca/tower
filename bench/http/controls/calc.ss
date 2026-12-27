;;; The calculator for gxhttpd: GET /calc/expression. run.py compiles it with gxc.
(import :std/net/http/server)
(export request-handler)

;; The value of s from i on, or #f.
(def (calculate (s : :string) (i : :fixnum))
  (def end (string-length s))
  (def (peek) (if (fx< i end) (string-ref s i) #\nul))
  (def (next?! c) (and (char=? (peek) c) (begin (set! i (fx1+ i)) #t)))
  (def (small x) (and x (<= -2147483648 x 2147483647) x))
  (def (sum)
    (let loop ((left (product)))
      (cond ((not left) #f)
            ((next?! #\+) (loop (let (right (product)) (and right (small (+ left right))))))
            ((next?! #\-) (loop (let (right (product)) (and right (small (- left right))))))
            (else left))))
  (def (product)
    (let loop ((left (factor)))
      (if (and left (next?! #\*))
        (loop (let (right (factor)) (and right (small (* left right)))))
        left)))
  (def (digit) (let (d (fx- (char->integer (peek)) 48)) (and (fx<= 0 d 9) d)))
  (def (factor)
    (cond ((next?! #\() (let (value (sum)) (and value (next?! #\)) value)))
          ((digit)
           (let loop ((n 0))
             (let (d (digit))
               (if d
                 (let (n (small (+ (* 10 n) d))) (set! i (fx1+ i)) (and n (loop n)))
                 n))))
          (else #f)))
  (and (fx<= (fx- end i) 64)
       (let (value (sum)) (and value (fx= i end) value))))

(def (request-handler)
  (new-closure-handler
   (lambda ((request : Request) (response : ResponseHandler))
     (let (value (calculate request.url.path 6))     ; behind /calc/
       (if value
         (response.write! OK '(("Content-Type" . "text/plain; charset=utf-8")) (string->utf8 (number->string value)))
         (response.write! Bad-Request '(("Content-Type" . "text/plain; charset=utf-8")) (string->utf8 "400 Bad Request\n")))))))
