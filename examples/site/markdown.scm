;;; markdown.scm -- from Markdown to HTML: the parts of it that people use in documentation.
;;;
;;; Headings, paragraphs, lists, quotes, code, tables, lines, HTML; in the text
;;; code, emphasis, links, images. Blocks are recognized by their first line. Each
;;; procedure below that is given lines writes one block and returns the lines after it.

(export render-markdown escape-html
        document-html document-headings document-links heading-level heading-id heading-html)

(define-record document html headings links)     ; links: all addresses, as written
(define-record heading level id html)

;; What this thread has found so far.
(define found-headings (make-parameter #f))      ; tables: id -> heading, address -> #t
(define found-links (make-parameter #f))
(define change-link (make-parameter #f))         ; address -> address

(define (render-markdown text new-address)
  (parameterize ((found-headings (make-table)) (found-links (make-table)) (change-link new-address))
    (let ((html (with-output-to-string (lambda () (write-blocks (string-split text #\newline))))))
      (make-document html (table-values (found-headings)) (table-keys (found-links))))))

;; ---- Lines -----------------------------------------------------------------------------------

(define (indentation line)
  (let loop ((i 0)) (if (and (< i (string-length line)) (char=? (string-ref line i) #\space)) (loop (+ i 1)) i)))
(define (blank? line) (= (indentation line) (string-length line)))
(define (unindent line n) (substring line (min n (indentation line)) (string-length line)))
(define (rest-of s i) (substring s i (string-length s)))

;; How often is character c there, from position i?
(define (run-length s i c)
  (let loop ((j i)) (if (and (< j (string-length s)) (char=? (string-ref s j) c)) (loop (+ j 1)) (- j i))))

;; (take-lines ok? lines k): k gets the first lines that are ok, and the others.
(define (take-lines ok? lines k)
  (let loop ((lines lines) (taken '()))
    (if (and (pair? lines) (ok? (car lines))) (loop (cdr lines) (cons (car lines) taken))
        (k (reverse taken) lines))))

;; ---- Blocks ----------------------------------------------------------------------------------

(define (write-blocks lines)
  (when (pair? lines)
    (write-blocks (if (blank? (car lines)) (cdr lines) ((or (block-kind lines) write-paragraph) lines)))))

;; The procedure for the block that starts here, #f for a paragraph.
(define (block-kind lines)
  (let* ((line (car lines)) (indent (indentation line)) (text (rest-of line indent)) (marks (run-length text 0 #\#)))
    (cond ((>= indent 4) write-indented)
          ((string-prefix? "```" text) write-fenced)
          ((and (<= 1 marks 6) (string-prefix? " " (rest-of text marks))) write-heading)
          ((rule? text) (lambda (lines) (print "<hr>") (cdr lines)))
          ((string-prefix? ">" text) write-quote)
          ((marker-width line) write-list)
          ((and (string-index text #\|) (pair? (cdr lines)) (table-rule? (cadr lines))) write-table)
          ((and (> (string-length text) 1) (char=? (string-ref text 0) #\<)
                (let ((c (string-ref text 1))) (or (char-alphabetic? c) (char=? c #\/) (char=? c #\!)))
                (not (string-search text "://")))
           write-raw)
          (else #f))))

(define (rule? text)
  (let ((marks (filter (lambda (c) (not (char-whitespace? c))) (string->list text))))
    (and (>= (length marks) 3) (memv (car marks) '(#\- #\* #\_)) (every (lambda (c) (char=? c (car marks))) marks))))

;; Can these lines go on with a paragraph? Indented ones do, and numbers do not start a list there, but for 1.
(define (goes-on? lines)
  (let ((kind (block-kind lines)) (text (string-trim (car lines))))
    (or (not kind) (eq? kind write-indented) (and (eq? kind write-list) (ordered? (car lines)) (not (string-prefix? "1. " text))))))

(define (write-paragraph lines)
  (take-lines (lambda (l) (not (blank? l))) lines
    (lambda (more after)
      ;; Another block can follow without an empty line, but for indented lines.
      (let loop ((l (cdr more)) (mine (list (car more))))
        (if (and (pair? l) (goes-on? l))
            (loop (cdr l) (cons (car l) mine))
            (begin (display "<p>") (write-text (string-join (map string-trim (reverse mine)) "\n")) (print "</p>")
                   (append l after)))))))

(define (write-heading lines)
  (let* ((line (string-trim (car lines))) (level (run-length line 0 #\#)) (text (string-trim (rest-of line level)))
         (html (with-output-to-string (lambda () (write-text text)))) (id (new-id (plain html))))
    (table-set! (found-headings) id (make-heading level id html))
    (print "<h" level " id=\"" id "\">" html "</h" level ">")
    (cdr lines)))

(define (plain html)                             ; without tags and entities
  (let loop ((l (string->list html)) (inside #f) (kept '()))
    (cond ((null? l) (list->string (reverse kept)))
          (inside (loop (cdr l) (if (char=? (car l) inside) #f inside) kept))
          ((char=? (car l) #\<) (loop (cdr l) #\> kept))
          ((char=? (car l) #\&) (loop (cdr l) #\; kept))
          (else (loop (cdr l) #f (cons (car l) kept))))))

;; As on GitHub, so that links there and here are the same.
(define (new-id text)
  (let* ((letters (filter (lambda (c) (or (char-alphabetic? c) (char-numeric? c) (memv c '(#\space #\- #\_)) (char<? #\x7f c)))
                          (string->list text)))
         (id (list->string (map (lambda (c) (if (char=? c #\space) #\- (char-downcase c))) letters))))
    (let loop ((n 0))
      (let ((id (if (= n 0) id (string-append id "-" (number->string n)))))
        (if (table-has? (found-headings) id) (loop (+ n 1)) id)))))

(define (write-code lines language)
  (display "<pre><code")
  (unless (string=? language "") (display " class=\"language-") (write-escaped language) (display "\""))
  (display ">")
  (for-each (lambda (l) (write-escaped l) (newline)) lines)
  (print "</code></pre>"))

(define (write-fenced lines)
  (let* ((indent (indentation (car lines))) (first (rest-of (car lines) indent)) (n (run-length first 0 #\`)))
    (take-lines (lambda (l) (< (run-length (string-trim l) 0 #\`) n)) (cdr lines)
      (lambda (code after)
        (write-code (map (lambda (l) (unindent l indent)) code) (first-word (rest-of first n)))
        (if (pair? after) (cdr after) '())))))
(define (first-word s) (let ((words (remove (lambda (w) (string=? w "")) (string-split s #\space)))) (if (pair? words) (car words) "")))

(define (write-indented lines)
  (take-lines (lambda (l) (or (blank? l) (>= (indentation l) 4))) lines
    (lambda (code after)
      (let loop ((l (reverse code)))             ; without the empty lines at the end
        (if (blank? (car l)) (loop (cdr l))
            (write-code (map (lambda (l) (unindent l 4)) (reverse l)) "")))
      after)))

(define (write-raw lines)
  (take-lines (lambda (l) (not (blank? l))) lines
    (lambda (html after) (for-each print html) after)))

(define (write-quote lines)
  (define (quoted? l) (string-prefix? ">" (string-trim l)))
  (take-lines (lambda (l) (or (quoted? l) (not (or (blank? l) (block-kind (list l)))))) lines       ; the paragraph may go on without >
    (lambda (quoted after)
      (print "<blockquote>")
      (write-blocks (map (lambda (l) (if (quoted? l) (unindent (rest-of l (+ (indentation l) 1)) 1) l)) quoted))
      (print "</blockquote>")
      after)))

;; "  - item" -> 4, "10. item" -> 4, #f if this is not an item
(define (marker-width line)
  (let* ((indent (indentation line)) (n (string-length line))
         (end (let loop ((i indent)) (if (and (< i n) (char-numeric? (string-ref line i))) (loop (+ i 1)) i))))
    (and (< (+ end 1) n)
         (memv (string-ref line end) (if (= end indent) '(#\- #\* #\+) '(#\. #\))))
         (char=? (string-ref line (+ end 1)) #\space)
         (+ end 2))))
(define (ordered? line) (char-numeric? (string-ref line (indentation line))))

(define (write-list lines)
  (let* ((indent (indentation (car lines))) (ordered (ordered? (car lines))) (tag (if ordered "ol>" "ul>")))
    (define (my-item? line) (and (marker-width line) (< (indentation line) (+ indent 2)) (eq? (ordered? line) ordered)))
    ;; Lines of the item, without its indentation; those after it
    (define (item lines k)
      (let ((width (marker-width (car lines))))
        (let loop ((l (cdr lines)) (mine (list (rest-of (car lines) width))) (empty '()))
          (cond ((null? l) (k (reverse mine) l))
                ((blank? (car l)) (loop (cdr l) mine (cons "" empty)))
                ((or (>= (indentation (car l)) width)
                     (and (null? empty) (not (block-kind l))))      ; the paragraph goes on
                 (loop (cdr l) (cons (unindent (car l) width) (append empty mine)) '()))
                (else (k (reverse mine) (append empty l)))))))
    (let loop ((lines lines) (items '()) (loose #f))
      (let ((next (skip-blank lines)))
        (if (and (pair? next) (my-item? (car next)))
            (item next (lambda (mine after)
                         (loop after (cons mine items) (or loose (and (pair? items) (not (eq? next lines))) (gap? mine)))))
            (begin (print "<" tag)
                   (for-each (lambda (i) (display "<li>") (let ((i (write-box i))) (if loose (write-blocks i) (write-tight i))) (print "</li>")) (reverse items))
                   (print "</" tag)
                   lines))))))
(define (skip-blank lines) (if (and (pair? lines) (blank? (car lines))) (skip-blank (cdr lines)) lines))
(define (gap? lines) (and (any blank? lines) (not (any (lambda (l) (string-prefix? "```" l)) lines))))

;; "[ ] text" and "[x] text": things to do, and done
(define (write-box item)
  (let* ((text (car item)) (box (find (lambda (b) (string-prefix? b text)) '("[ ] " "[x] "))))
    (cond (box (display (if (string=? box "[ ] ") "<input type=\"checkbox\" disabled> " "<input type=\"checkbox\" checked disabled> "))
               (cons (rest-of text 4) (cdr item)))
          (else item))))

(define (write-tight lines)                      ; the first paragraph without <p>
  (let loop ((l lines) (text '()))
    (if (and (pair? l) (not (blank? (car l))) (not (block-kind l))) (loop (cdr l) (cons (string-trim (car l)) text))
        (begin (write-text (string-join (reverse text) "\n")) (write-blocks l)))))

(define (cells line)                             ; \| does not end a cell
  (let* ((line (string-trim line)) (line (if (string-prefix? "|" line) (rest-of line 1) line))
         (line (if (string-suffix? "|" line) (substring line 0 (- (string-length line) 1)) line)))
    (define (cell letters) (string-trim (list->string (reverse letters))))
    (let loop ((l (string->list line)) (letters '()) (found '()))
      (match l
        (() (reverse (cons (cell letters) found)))
        ((#\\ #\| . l) (loop l (cons #\| letters) found))
        ((#\| . l) (loop l '() (cons (cell letters) found)))
        ((c . l) (loop l (cons c letters) found))))))
(define (table-rule? line)
  (and (string-index line #\|) (string-index line #\-) (every (lambda (c) (memv c '(#\| #\- #\: #\space))) (string->list line))))

(define (write-table lines)
  (let ((styles (map (lambda (c) (cond ((not (string-suffix? ":" c)) "") ((string-prefix? ":" c) " class=\"center\"") (else " class=\"right\"")))
                     (cells (cadr lines)))))
    (define (row line tag)
      (display "<tr>")
      (let loop ((c (cells line)) (styles styles))          ; there may be too few
        (when (pair? styles)
          (display (string-append "<" tag (car styles) ">"))
          (if (pair? c) (write-text (car c)))
          (display (string-append "</" tag ">"))
          (loop (if (pair? c) (cdr c) c) (cdr styles))))
      (print "</tr>"))
    (print "<table>")
    (unless (every (lambda (c) (string=? c "")) (cells (car lines))) (row (car lines) "th"))
    (take-lines (lambda (l) (and (not (blank? l)) (string-index l #\|))) (cddr lines)
      (lambda (rows after)
        (for-each (lambda (l) (row l "td")) rows)
        (print "</table>")
        after))))

;; ---- Text ------------------------------------------------------------------------------------

(define (escape-char c)
  (case c ((#\<) "&lt;") ((#\>) "&gt;") ((#\&) "&amp;") ((#\") "&quot;") (else #f)))
(define (write-escaped s) (for-each write-escaped-char (string->list s)))
(define (write-escaped-char c) (let ((e (escape-char c))) (if e (display e) (write-char c))))
(define (escape-html s) (with-output-to-string (lambda () (write-escaped s))))

(define (word-char? c) (or (char-alphabetic? c) (char-numeric? c)))

(define (write-text s)
  (define n (string-length s))
  (define (at i) (if (< -1 i n) (string-ref s i) #\space))
  (define (tagged tag from to) (display (string-append "<" tag ">")) (write-text (substring s from to)) (display (string-append "</" tag ">")))
  ;; Where does the emphasis end that starts at i with this mark? Not inside of code.
  (define (closing mark i)
    (let ((k (string-length mark)))
      (let loop ((j (+ i k)))
        (cond ((>= j n) #f)
              ((char=? (at j) #\\) (loop (+ j 2)))
              ((char=? (at j) #\`) (loop (or (code-end j) (+ j 1))))
              ((and (string-prefix? mark (rest-of s j)) (not (char-whitespace? (at (- j 1)))) (> j (+ i k))
                    (or (= k 2) (not (char=? (at (+ j 1)) (at j))))
                    (or (char=? (at j) #\*) (not (word-char? (at (+ j k))))))
               j)
              (else (loop (+ j 1)))))))
  (define (code-end i)                           ; the position after it, or #f
    (let ((k (run-length s i #\`)))
      (let loop ((j (+ i k)))
        (cond ((>= j n) #f)
              ((char=? (at j) #\`) (let ((l (run-length s j #\`))) (if (= l k) (+ j l) (loop (+ j l)))))
              (else (loop (+ j 1)))))))
  (define (bracket-end i)                        ; of the [ at i
    (let loop ((j (+ i 1)) (depth 0))
      (cond ((>= j n) #f)
            ((char=? (at j) #\\) (loop (+ j 2) depth))
            ((char=? (at j) #\`) (loop (or (code-end j) (+ j 1)) depth))
            ((char=? (at j) #\[) (loop (+ j 1) (+ depth 1)))
            ((char=? (at j) #\]) (if (= depth 0) j (loop (+ j 1) (- depth 1))))
            (else (loop (+ j 1) depth)))))
  (define (address from to)
    (let ((a (substring s from to)))
      (table-set! (found-links) a #t)
      (escape-html ((change-link) a))))
  ;; [text](address) at i: calls (k text-end address-end), or returns #f
  (define (link i k)
    (let* ((end (bracket-end i)) (close (and end (char=? (at (+ end 1)) #\() (string-search s ")" end))))
      (and close (k end close))))
  (define (step i)                               ; writes what is at i, returns where to go on
    (define c (at i))
    ;; What string-ref gives is a byte, maybe a part of a character: write-char would encode it.
    (define (as-it-is) (if (escape-char c) (write-escaped-char c) (write-byte (char->integer c))) (+ i 1))
    (case c
      ((#\\) (if (and (< (+ i 1) n) (not (word-char? (at (+ i 1)))) (not (char-whitespace? (at (+ i 1)))))
                 (begin (write-escaped-char (at (+ i 1))) (+ i 2))
                 (as-it-is)))
      ((#\`) (let ((end (code-end i)) (k (run-length s i #\`)))
               (cond (end (display "<code>") (write-escaped (string-trim (substring s (+ i k) (- end k)))) (display "</code>") end)
                     (else (as-it-is)))))
      ((#\* #\_)
       (let* ((mark (if (char=? (at (+ i 1)) c) (string c c) (string c))) (from (+ i (string-length mark)))
              (end (and (not (char-whitespace? (at from))) (or (char=? c #\*) (not (word-char? (at (- i 1))))) (closing mark i))))
         (cond (end (tagged (if (= (string-length mark) 2) "strong" "em") from end) (+ end (string-length mark)))
               (else (display mark) from))))
      ((#\!) (or (and (char=? (at (+ i 1)) #\[)
                      (link (+ i 1) (lambda (end close)
                                      (display (string-append "<img src=\"" (address (+ end 2) close) "\" alt=\""
                                                              (escape-html (substring s (+ i 2) end)) "\">"))
                                      (+ close 1))))
                 (as-it-is)))
      ((#\[) (or (link i (lambda (end close)
                           (display (string-append "<a href=\"" (address (+ end 2) close) "\">"))
                           (write-text (substring s (+ i 1) end))
                           (display "</a>")
                           (+ close 1)))
                 (as-it-is)))
      ((#\<) (let ((end (string-index s #\> i)))
               (cond ((and end (string-search (substring s i end) "://"))
                      (let ((a (address (+ i 1) end))) (display (string-append "<a href=\"" a "\">" a "</a>")))
                      (+ end 1))
                     (else (as-it-is)))))
      ((#\&) (let ((end (string-index s #\; i)))
               (if (and end (< 1 (- end i) 10) (every (lambda (c) (or (word-char? c) (char=? c #\#))) (string->list (substring s (+ i 1) end))))
                   (begin (display (substring s i (+ end 1))) (+ end 1))
                   (as-it-is))))
      (else (as-it-is))))
  (let loop ((i 0)) (if (< i n) (loop (step i)))))
