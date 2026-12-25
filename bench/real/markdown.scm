;;; A converter from a part of Markdown to HTML: headings, paragraphs, nested lists, quotations, code, rules; emphasis,
;;; strong, code, links, images and escapes in the text. First the lines become blocks, then the blocks are written.

(import (scheme base) (scheme char) (scheme write) (srfi 1))

;;; ---- Strings

(define (string-index-from s char start)
  (let ((end (string-length s)))
    (let loop ((i start))
      (cond ((>= i end) #f)
            ((char=? (string-ref s i) char) i)
            (else (loop (+ i 1)))))))

(define (string-search s pattern start)
  (let ((last (- (string-length s) (string-length pattern))))
    (let loop ((i start))
      (cond ((> i last) #f)
            ((string=? (substring s i (+ i (string-length pattern))) pattern) i)
            (else (loop (+ i 1)))))))

(define (starts-with? prefix s)
  (and (<= (string-length prefix) (string-length s))
       (string=? prefix (substring s 0 (string-length prefix)))))

(define (indentation s)
  (let loop ((i 0))
    (if (and (< i (string-length s)) (char=? (string-ref s i) #\space))
        (loop (+ i 1))
        i)))

(define (string-trim-right s)
  (let loop ((end (string-length s)))
    (if (and (> end 0) (char-whitespace? (string-ref s (- end 1))))
        (loop (- end 1))
        (substring s 0 end))))

(define (string-trim s)
  (string-trim-right (string-copy s (indentation s))))

(define (blank? line) (= (indentation line) (string-length line)))

(define (join strings separator)
  (if (null? strings)
      ""
      (apply string-append
             (car strings)
             (append-map (lambda (s) (list separator s)) (cdr strings)))))

(define (split-lines text)
  (let ((port (open-input-string text)))
    (let loop ((lines '()))
      (let ((line (read-line port)))
        (if (eof-object? line)
            (reverse lines)
            (loop (cons line lines)))))))

;;; ---- Blocks

(define-record-type heading (make-heading level text) heading? (level heading-level) (text heading-text))
(define-record-type paragraph (make-paragraph text) paragraph? (text paragraph-text))
(define-record-type code (make-code language lines) code? (language code-language) (lines code-lines))
(define-record-type quotation (make-quotation blocks) quotation? (blocks quotation-blocks))
(define-record-type items (make-items ordered? list) items? (ordered? items-ordered?) (list items-list))
(define-record-type rule (make-rule) rule?)

(define (heading-level-of line)
  (let loop ((i 0))
    (cond ((= i (string-length line)) #f)
          ((char=? (string-ref line i) #\#) (loop (+ i 1)))
          ((and (<= 1 i 6) (char=? (string-ref line i) #\space)) i)
          (else #f))))

(define (rule-line? line)
  (let ((chars (delete #\space (string->list line))))
    (and (>= (length chars) 3)
         (memv (car chars) '(#\- #\*))
         (every (lambda (c) (char=? c (car chars))) (cdr chars)))))

;; Where the text of a list item starts, or #f: "- text", "12. text".
(define (item-start line)
  (let* ((from (indentation line))
         (end (string-length line))
         (space-at? (lambda (i) (and (< i end) (char=? (string-ref line i) #\space)))))
    (cond ((= from end) #f)
          ((and (memv (string-ref line from) '(#\- #\* #\+)) (space-at? (+ from 1))) (+ from 2))
          (else
           (let loop ((i from))
             (cond ((= i end) #f)
                   ((char-numeric? (string-ref line i)) (loop (+ i 1)))
                   ((and (> i from) (char=? (string-ref line i) #\.) (space-at? (+ i 1))) (+ i 2))
                   (else #f)))))))

(define (ordered-item? line) (char-numeric? (string-ref line (indentation line))))

(define (starts-block? line)
  (or (blank? line) (heading-level-of line) (starts-with? "```" line) (starts-with? ">" line)
      (rule-line? line) (item-start line)))

;; The lines at the front for which good? holds, and the rest.
(define (take-lines good? lines)
  (let loop ((taken '()) (lines lines))
    (if (and (pair? lines) (good? (car lines)))
        (loop (cons (car lines) taken) (cdr lines))
        (values (reverse taken) lines))))

(define (parse-blocks lines)
  (if (null? lines)
      '()
      (let ((line (car lines)))
        (cond
         ((blank? line) (parse-blocks (cdr lines)))
         ((heading-level-of line)
          => (lambda (level)
               (cons (make-heading level (string-trim (string-copy line level)))
                     (parse-blocks (cdr lines)))))
         ((starts-with? "```" line)
          (let-values (((body rest) (take-lines (lambda (l) (not (starts-with? "```" l))) (cdr lines))))
            (cons (make-code (string-trim (string-copy line 3)) body)
                  (parse-blocks (if (pair? rest) (cdr rest) '())))))
         ((starts-with? ">" line)
          (let-values (((body rest) (take-lines (lambda (l) (starts-with? ">" l)) lines)))
            (cons (make-quotation (parse-blocks (map unquote-line body)))
                  (parse-blocks rest))))
         ((rule-line? line) (cons (make-rule) (parse-blocks (cdr lines))))
         ((item-start line) (parse-list lines))
         (else
          (let-values (((body rest) (take-lines (lambda (l) (not (starts-block? l))) (cdr lines))))
            (cons (make-paragraph (join (map string-trim (cons line body)) "\n"))
                  (parse-blocks rest))))))))

(define (unquote-line line)
  (string-copy line (if (starts-with? "> " line) 2 1)))

;; An item goes on as long as the lines are indented more than its mark; what it contains are blocks again.
(define (parse-list lines)
  (let ((ordered? (ordered-item? (car lines)))
        (margin (indentation (car lines))))
    (let loop ((lines lines) (done '()))
      (if (and (pair? lines) (not (blank? (car lines))) (item-start (car lines))
               (= (indentation (car lines)) margin)
               (eq? (ordered-item? (car lines)) ordered?))
          (let ((start (item-start (car lines))))
            (let-values (((body rest) (take-lines (lambda (l) (and (not (blank? l)) (> (indentation l) margin))) (cdr lines))))
              (let ((dedent (lambda (l) (string-copy l (min start (indentation l))))))
                (loop rest
                      (cons (parse-blocks (cons (string-copy (car lines) start) (map dedent body))) done)))))
          (cons (make-items ordered? (reverse done)) (parse-blocks lines))))))

;;; ---- HTML

(define (write-escaped-char c out)
  (case c
    ((#\<) (write-string "&lt;" out))
    ((#\>) (write-string "&gt;" out))
    ((#\&) (write-string "&amp;" out))
    ((#\") (write-string "&quot;" out))
    (else (write-char c out))))

(define (write-escaped s out)
  (string-for-each (lambda (c) (write-escaped-char c out)) s))

(define (write-tagged tag write-body out)
  (write-string (string-append "<" tag ">") out)
  (write-body)
  (write-string (string-append "</" tag ">") out))

(define (write-inline s out)
  (define end (string-length s))
  ;; Text between two marks: mark at i, the same mark again later.
  (define (between mark i write-body otherwise)
    (let* ((start (+ i (string-length mark)))
           (close (string-search s mark start)))
      (if (and close (> close start))
          (begin
            (write-body (substring s start close))
            (loop (+ close (string-length mark))))
          (otherwise))))
  (define (plain i)
    (write-escaped-char (string-ref s i) out)
    (loop (+ i 1)))
  ;; [text](target) with the [ at i
  (define (link i write-link)
    (let* ((close (string-index-from s #\] i))
           (open (and close (< (+ close 1) end) (char=? (string-ref s (+ close 1)) #\() (+ close 1)))
           (finish (and open (string-index-from s #\) open))))
      (if finish
          (begin
            (write-link (substring s (+ i 1) close) (substring s (+ open 1) finish))
            (loop (+ finish 1)))
          (plain i))))
  (define (looking-at? mark i)
    (and (<= (+ i (string-length mark)) end)
         (string=? mark (substring s i (+ i (string-length mark))))))
  (define (loop i)
    (when (< i end)
      (let ((c (string-ref s i)))
        (cond
         ((and (char=? c #\\) (< (+ i 1) end)) (plain (+ i 1)))
         ((char=? c #\`)
          (between "`" i (lambda (body) (write-tagged "code" (lambda () (write-escaped body out)) out)) (lambda () (plain i))))
         ((looking-at? "**" i)
          (between "**" i (lambda (body) (write-tagged "strong" (lambda () (write-inline body out)) out)) (lambda () (plain i))))
         ((or (char=? c #\*) (char=? c #\_))
          (between (string c) i (lambda (body) (write-tagged "em" (lambda () (write-inline body out)) out)) (lambda () (plain i))))
         ((looking-at? "![" i)
          (link (+ i 1) (lambda (text target)
                          (for-each (lambda (s) (write-string s out)) (list "<img src=\"" target "\" alt=\"" text "\">")))))
         ((char=? c #\[)
          (link i (lambda (text target)
                    (write-string (string-append "<a href=\"" target "\">") out)
                    (write-inline text out)
                    (write-string "</a>" out))))
         (else (plain i))))))
  (loop 0))

(define (write-block block out)
  (define (inline text) (lambda () (write-inline text out)))
  (define (blocks list) (lambda () (newline out) (for-each (lambda (b) (write-block b out)) list)))
  (cond
   ((heading? block)
    (write-tagged (string-append "h" (number->string (heading-level block))) (inline (heading-text block)) out))
   ((paragraph? block) (write-tagged "p" (inline (paragraph-text block)) out))
   ((code? block)
    (write-tagged "pre"
                  (lambda ()
                    (for-each (lambda (line) (write-escaped line out) (newline out)) (code-lines block)))
                  out))
   ((quotation? block) (write-tagged "blockquote" (blocks (quotation-blocks block)) out))
   ((rule? block) (write-string "<hr>" out))
   ((items? block)
    (write-tagged (if (items-ordered? block) "ol" "ul")
                  (lambda ()
                    (newline out)
                    (for-each (lambda (item)
                                (if (and (= (length item) 1) (paragraph? (car item)))
                                    (write-tagged "li" (inline (paragraph-text (car item))) out)
                                    (write-tagged "li" (blocks item) out))
                                (newline out))
                              (items-list block)))
                  out)))
  (newline out))

(define (markdown->html text)
  (let ((out (open-output-string)))
    (for-each (lambda (block) (write-block block out)) (parse-blocks (split-lines text)))
    (get-output-string out)))

;;; ---- A text to convert

(define seed 77)

(define (random n)
  (set! seed (modulo (* seed 48271) 2147483647))
  (modulo seed n))

(define words
  '#("the" "quick" "*brown*" "fox" "jumps" "**over**" "a" "lazy" "`dog`" "while" "we" "_look_" "on" "from" "[the hill](http://example.org/hill)"
     "x < y" "R&D" "\\*literal\\*" "and" "say" "\"hello\"" "to" "**all of *them* now**" "again" "![pic](a.png)" "2*3" "snake" "case"))

(define (sentence n)
  (let loop ((k n) (chosen '()))
    (if (= k 0)
        (join chosen " ")
        (loop (- k 1) (cons (vector-ref words (random (vector-length words))) chosen)))))

(define (write-section number out)
  (define (line . strings) (for-each (lambda (s) (write-string s out)) strings) (newline out))
  (define (paragraph)
    (do ((k (+ 1 (random 5)) (- k 1))) ((= k 0) (newline out))
      (line (sentence (+ 4 (random 12))))))
  (line (make-string (+ 1 (random 3)) #\#) " Section " (number->string number) " " (sentence 3))
  (newline out)
  (paragraph)
  (case (random 5)
    ((0)
     (do ((k 1 (+ k 1))) ((> k 5) (newline out))
       (line "- " (sentence 5))
       (when (= 0 (random 2))
         (line "  1. " (sentence 3))
         (line "  2. " (sentence 4))
         (line "     - " (sentence 2)))))
    ((1)
     (line "```scheme")
     (do ((k 1 (+ k 1))) ((> k 6) (line "```"))
       (line "(define (f" (number->string k) " x) (if (< x " (number->string (random 100)) ") \"small\" x))")))
    ((2)
     (do ((k 1 (+ k 1))) ((> k 3) (newline out))
       (line "> " (sentence 8)))
     (line "> * " (sentence 3)))
    ((3) (line "* * *") (newline out)))
  (paragraph))

(define (make-text sections)
  (let ((out (open-output-string)))
    (do ((k 1 (+ k 1))) ((> k sections) (get-output-string out))
      (write-section k out))))

(define (checksum s)
  (let ((sum 0))
    (string-for-each (lambda (c) (set! sum (modulo (+ (* sum 31) (char->integer c)) 1000003))) s)
    sum))

(define (main sections rounds)
  (let ((text (make-text sections)))
    (display (string-length text))
    (do ((k 0 (+ k 1))) ((= k rounds))
      (let ((html (markdown->html text)))
        (when (= k 0)
          (display " characters of text, HTML has ")
          (display (string-length html))
          (display ", checksum ")
          (display (checksum html))
          (newline))))
    (display (markdown->html (make-text 2)))))

(main 1500 6)
