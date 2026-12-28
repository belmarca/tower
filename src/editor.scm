;; Editing what is typed at the prompt of the REPL: what GNU Readline (Brian Fox, Chet Ramey) is known for, with its usual keys, for
;; expressions of several lines. How little a terminal needs for that is shown by linenoise (Salvatore Sanfilippo); nothing is copied.
;;
;; `edit-expression' shows the prompt and returns a text when Return is typed at the end of a complete expression, or #f for
;; the end of the input. Meanwhile the terminal sends each key at once, and shows nothing by itself; when the program runs, it is as
;; usual. Control-C remains a signal, see `forget-line-if-interrupted!' in repl.scm.
;;
;; The text is a string in UTF-8; places in it are numbers of bytes. After each key all is drawn again, by one write.

(define edit-text "")
(define edit-place 0)                    ; the cursor
(define edit-undo '())                   ; ((text . place) ...)
(define edit-killed "")                  ; what control-Y inserts
(define edit-row 0)                      ; of the cursor, below the start of the prompt, as drawn last
(define edit-rows 0)                     ; of the end of the text
(define edit-width 80)
(define edit-height 0)                   ; rows of the terminal
(define edit-modeline "")                ; stands in the last one; the others scroll above it
(define edit-input (%make-input "terminal" 0 (make-string 256 0) 0))     ; keys typed ahead stay here

(define (can-edit?)
  (and %at-terminal? (%terminal? 0) (not (%replay 0 #f #f)) (not (member (environment-variable "TERM") '(#f "" "dumb")))
       (not (equal? (environment-variable "TOWER_EDITOR") "no"))))

(define (code . l) (string-append "\x1b;[" (string-append* l)))

;; ---- Characters ----------------------------------------------------------------------------------

(define (starts-character? s i) (not (= (bitwise-and (byte-ref s i) #xC0) #x80)))
(define (character-after s i) (let loop ((i (+ i 1))) (if (or (>= i (string-length s)) (starts-character? s i)) (min i (string-length s)) (loop (+ i 1)))))
(define (character-before s i) (let loop ((i (- i 1))) (if (or (<= i 0) (starts-character? s i)) (max i 0) (loop (- i 1)))))
(define (code-point s i)
  (let ((b (byte-ref s i)) (n (- (character-after s i) i)))
    (let loop ((k 1) (c (cond ((< b #x80) b) ((< b #xE0) (bitwise-and b #x1F)) ((< b #xF0) (bitwise-and b #x0F)) (else (bitwise-and b 7)))))
      (if (= k n) c (loop (+ k 1) (+ (* c 64) (bitwise-and (byte-ref s (+ i k)) #x3F)))))))
;; How many columns does it take? Without tables, right for what is common: accents that combine, and wide characters of East Asia and emoji.
(define (columns c)
  (define (in? from to) (<= from c to))
  (cond ((< c #x300) 1)
        ((or (in? #x300 #x36F) (in? #x200B #x200F) (in? #xFE00 #xFE0F)) 0)
        ((or (in? #x1100 #x115F) (in? #x2E80 #xA4CF) (in? #xAC00 #xD7A3) (in? #xF900 #xFAFF) (in? #xFE30 #xFE6F) (in? #xFF00 #xFF60) (in? #x1F300 #x1FAFF)
             (in? #x20000 #x3FFFD)) 2)
        (else 1)))

;; ---- Parentheses ---------------------------------------------------------------------------------

;; What is still open at the end, the innermost first, as (place . byte); or a symbol on top: string, comment, name for |...|, start for what
;; needs something after it. And all pairs (open . close). Then: is there more than spaces and comments?
(define-record structure open pairs something?)
(define (structure-of s)
  (define n (string-length s))
  (define (at i) (if (< i n) (byte-ref s i) -1))
  (define (up-to b i) (cond ((>= i n) #f) ((= (at i) 92) (up-to b (+ i 2))) ((= (at i) b) (+ i 1)) (else (up-to b (+ i 1)))))
  (define (comment-end i depth)
    (cond ((>= i n) #f)
          ((and (= (at i) 124) (= (at (+ i 1)) 35)) (if (= depth 1) (+ i 2) (comment-end (+ i 2) (- depth 1))))
          ((and (= (at i) 35) (= (at (+ i 1)) 124)) (comment-end (+ i 2) (+ depth 1)))
          (else (comment-end (+ i 1) depth))))
  (define (closes? open b) (= b (case open ((40) 41) ((91) 93) (else 125))))
  (let loop ((i 0) (open '()) (pairs '()) (some? #f) (waiting? #f))      ; waiting?: ' or #; has nothing yet to stand before
    (if (>= i n) (make-structure (if waiting? (cons 'start open) open) pairs some?)
        (let ((b (at i)))
          (define (quoted-by kind end) (if end (loop end open pairs #t #f) (make-structure (cons kind open) pairs #t)))
          (case b
            ((32 9 10 13) (loop (+ i 1) open pairs some? waiting?))
            ((59) (let ((end (up-to-line s i))) (loop end open pairs some? waiting?)))
            ((40 91) (loop (+ i 1) (cons (cons i b) open) pairs #t #f))
            ((41 93) (if (and (pair? open) (closes? (cdar open) b)) (loop (+ i 1) (cdr open) (cons (cons (caar open) i) pairs) #t #f)
                         (loop (+ i 1) open pairs #t #f)))
            ((34) (quoted-by 'string (up-to 34 (+ i 1))))
            ((124) (quoted-by 'name (up-to 124 (+ i 1))))
            ((39 96) (loop (+ i 1) open pairs #t #t))
            ((44) (loop (if (= (at (+ i 1)) 64) (+ i 2) (+ i 1)) open pairs #t #t))
            ((35) (case (at (+ i 1))
                    ((124) (let ((end (comment-end (+ i 2) 1))) (if end (loop end open pairs some? waiting?) (make-structure (cons 'comment open) pairs some?))))
                    ((59) (loop (+ i 2) open pairs some? #t))
                    ((92) (loop (if (< (+ i 2) n) (character-after s (+ i 2)) n) open pairs #t #f))
                    (else (loop (+ i 1) open pairs #t #f))))
            (else (loop (+ i 1) open pairs #t #f)))))))
(define (up-to-line s i) (or (string-index s #\newline i) (string-length s)))
(define (line-start s i) (let loop ((i i)) (if (or (= i 0) (= (byte-ref s (- i 1)) 10)) i (loop (- i 1)))))

;; How far is a new line indented that starts in here? By 2 in the body of a form such as define or let; else below the first operand.
(define (indentation s open)
  (let ((open (find pair? open)))
    (if (not open) 0
        (let* ((place (car open)) (column (- place (line-start s place))) (n (string-length s))
               (end (let loop ((i (+ place 1))) (if (or (>= i n) (memv (byte-ref s i) '(32 10 40 41 91 93))) i (loop (+ i 1)))))
               (word (substring s (+ place 1) end))
               (operand (let loop ((i end)) (if (and (< i n) (= (byte-ref s i) 32)) (loop (+ i 1)) i))))
          (cond ((or (member word '("lambda" "begin" "case" "when" "unless" "do" "guard" "parameterize" "syntax-rules" "match" "while"))
                     (any (lambda (p) (string-prefix? p word)) '("define" "let" "with-" "call-with-")))
                 (+ column 2))
                ((or (= end (+ place 1)) (>= operand n) (= (byte-ref s operand) 10)) (+ column (if (= end (+ place 1)) 1 2)))
                (else (- operand (line-start s place))))))))

;; ---- Drawing -------------------------------------------------------------------------------------

;; The prompt and the text; each further line of the text starts below its first one. The parenthesis at the cursor and its partner are shown.
(define (draw prompt)
  (if (new-size?) (reserve-row!))
  (draw-text prompt))
(define (draw-text prompt)
  (define margin (string-length prompt))
  (define s edit-text)
  (define n (string-length s))
  (define marked
    (let ((pairs (structure-pairs (structure-of s))) (p edit-place))
      (define (touching at) (find (lambda (e) (or (= (car e) at) (= (cdr e) at))) pairs))
      (let ((e (or (and (> p 0) (find (lambda (e) (= (cdr e) (- p 1))) pairs)) (touching p)))) (if e (list (car e) (cdr e)) '()))))
  (define cursor #f)
  (let loop ((i 0) (row 0) (column margin) (out (list prompt (code "J") "\r" (if (> edit-row 0) (code (number->string edit-row) "A") ""))))
    (if (= i edit-place) (set! cursor (cons row column)))
    (cond ((>= i n)
           (set! edit-row (car cursor))
           (set! edit-rows row)
           (write-string (string-append* (reverse (cons* (if (> (cdr cursor) 0) (code (number->string (cdr cursor)) "C") "") "\r"
                                                         (if (> row (car cursor)) (code (number->string (- row (car cursor))) "A") "") (in-last-row edit-modeline) out)))
                         stdout)
           (flush-output stdout))
          ((= (byte-ref s i) 10) (loop (+ i 1) (+ row 1) margin (cons* (make-string margin 32) "\r\n" out)))
          (else
           (let* ((next (character-after s i)) (w (columns (code-point s i))) (shown (substring s i next)) (shown (if (memv i marked) (string-append (code "1;36m") shown (code "0m")) shown)))
             (cond ((and (> (+ column w) edit-width) (> column 0)) (loop i (+ row 1) 0 (cons "\r\n" out)))     ; a wide one that has no room
                   ((= (+ column w) edit-width) (loop next (+ row 1) 0 (cons* "\r\n" shown out)))
                   (else (loop next row (+ column w) (cons shown out)))))))))
(define (cons* a . l) (if (null? l) a (cons a (apply cons* l))))

;; The modeline has the last row of the terminal for itself, also when the program runs: a terminal can scroll only some of its rows. Said again before each
;; prompt, as programs may have changed that. With all rows, a new line and back up moves the text only if the cursor is in the last row.
(define (in-last-row s)                  ; the cursor comes back
  (if (room-for-modeline?) (string-append "\x1b;7" (code (number->string edit-height) ";1H") s "\x1b;8") ""))
(define (room-for-modeline?) (> edit-height 3))
(define make-modeline #f)                ; from the width to a string, see src/repl.scm
(define (reserve-row!)
  (set! edit-modeline (make-modeline edit-width))
  (when (room-for-modeline?)
    (%edit-terminal 0 edit-height)
    (write-string (string-append "\x1b;7" (code "r") "\x1b;8\r\n" (code "A") "\x1b;7" (code "1;" (number->string (- edit-height 1)) "r") "\x1b;8") stdout)))
;; The REPL has the whole window: it starts at the top, and what was there can still be scrolled back to.
(define (take-window!)
  (new-size?)
  (when (room-for-modeline?)
    (write-string (string-append (code (number->string edit-height) ";1H") (make-string edit-height 10) (code "H")) stdout)
    (flush-output stdout))
  (%edit-terminal 0 #f))
(define (free-row!) (flush-output stdout) (%edit-terminal 0 0))       ; for a program that uses the whole screen

;; To below the text; after that the program can write.
(define (leave-text)
  (if (> edit-rows edit-row) (write-string (code (number->string (- edit-rows edit-row)) "B") stdout))
  (write-string "\r\n" stdout)
  (flush-output stdout)
  (set! edit-row 0) (set! edit-rows 0))

;; ---- Keys ----------------------------------------------------------------------------------------

(define (key-waiting? . seconds)
  (or (< (input-port-pos edit-input) (input-port-end edit-input)) (apply wait-for-input 0 seconds)))
(define (key-byte)
  (let ((b (%peek edit-input 0))) (if (>= b 0) (%advance! edit-input 1)) b))

;; A string: characters to insert. A number: a control character. Or a symbol, or -1 for the end of the input.
(define (read-key)
  (let ((b (key-byte)))
    (cond ((= b 27) (if (key-waiting? .05) (escape-sequence (key-byte)) 'escape))
          ((or (< b 32) (= b 127)) b)
          ((< b 128) (string (integer->char b)))
          (else (let loop ((l (list b)) (more (cond ((< b #xC0) 0) ((< b #xE0) 1) ((< b #xF0) 2) (else 3))))
                  (if (= more 0) (bytes->string (reverse l)) (loop (cons (key-byte) l) (- more 1))))))))
(define (bytes->string l) (let ((s (make-string (length l) 0))) (let loop ((l l) (i 0)) (if (null? l) s (begin (byte-set! s i (car l)) (loop (cdr l) (+ i 1)))))))

(define (escape-sequence b)              ; what follows the escape
  (case b
    ((91 79)                             ; [ or O, parameters, and a final byte
     (let loop ((l '()))
       (let ((b (key-byte)))
         (if (or (<= 48 b 57) (= b 59)) (loop (cons b l))
             (let ((parameters (bytes->string (reverse l))))
               (define changed? (string-search parameters ";"))         ; with control, alt or shift
               (case (integer->char (max b 0))
                 ((#\A) 'up) ((#\B) 'down) ((#\H) 'home) ((#\F) 'end)
                 ((#\C) (if changed? 'word-right 'right)) ((#\D) (if changed? 'word-left 'left))
                 ((#\~) (cond ((member parameters '("1" "7")) 'home) ((member parameters '("4" "8")) 'end)
                              ((string=? parameters "3") 'delete) ((string=? parameters "200") (pasted)) (else 'unknown)))
                 (else 'unknown)))))))
    ((98 66) 'word-left) ((102 70) 'word-right) ((100 68) 'kill-word) ((127 8) 'kill-word-before) ((13 10) 'new-line)
    (else 'unknown)))
;; What the terminal pastes stands between two marks, so that a new line in it does not mean: done.
(define (pasted)
  (define end "\x1b;[201~")
  (let loop ((l '()) (n 0))
    (let ((b (key-byte)))
      (define matches (if (and (>= b 0) (= b (byte-ref end n))) (+ n 1) (if (= b 27) 1 0)))
      (cond ((or (< b 0) (= matches (string-length end))) (plain-text (reverse (list-tail l (min (length l) (- (string-length end) 1))))))
            (else (loop (cons b l) matches))))))
(define (plain-text l)                   ; no tabs or control characters; a line ends with 13, 10 or both
  (bytes->string
    (let loop ((l l))
      (cond ((null? l) '())
            ((and (= (car l) 13) (pair? (cdr l)) (= (cadr l) 10)) (loop (cdr l)))
            ((= (car l) 13) (cons 10 (loop (cdr l))))
            ((= (car l) 9) (cons 32 (cons 32 (loop (cdr l)))))
            ((or (= (car l) 10) (and (>= (car l) 32) (not (= (car l) 127)))) (cons (car l) (loop (cdr l))))
            (else (loop (cdr l)))))))

;; ---- History -------------------------------------------------------------------------------------

;; The latest first. In the file, ~/.tower_history or what TOWER_HISTORY says, further lines of an entry start with a tab.
(define history #f)
(define (history-file)
  (or (environment-variable "TOWER_HISTORY")
      (let ((home (environment-variable "HOME"))) (and home (path-join home ".tower_history")))))
(define (read-history!)
  (set! history '())
  (let ((file (history-file)))
    (if (and file (eq? (file-type file) 'file))
        (try (lambda ()
               (for-each (lambda (line)
                           (cond ((string=? line "") #f)
                                 ((and (= (byte-ref line 0) 9) (pair? history))
                                  (set-car! history (string-append (car history) "\n" (substring line 1 (string-length line)))))
                                 (else (set! history (cons line history)))))
                         (string-split (read-file file) #\newline)))
             (lambda (c) #f)))))
(define (remember-text! s)
  (when (not (and (pair? history) (string=? (car history) s)))
    (set! history (cons s history))
    (let ((fd (if (history-file) (%open (history-file) 3) -1)))          ; at its end; only we may read it
      (when (>= fd 0)
        (let ((line (string-append (string-join (string-split s #\newline) "\n\t") "\n"))) (%write fd line 0 (string-length line)))
        (%close fd)))))

;; ---- Completion ----------------------------------------------------------------------------------

(define command-names
  '("asm" "b" "bench" "break" "c" "compile" "cpp" "d" "expand" "explain" "f" "go" "help" "in" "ir" "load" "m" "next" "profile" "q" "return" "s" "step" "time" "trace" "unbreak"
    "untrace"))
(define (names-to-complete)                    ; symbols; for R7RS see src/r7rs-repl.scm
  (append '(begin case cond define define-macro define-record do if lambda let let* letrec match quasiquote quote set! unquote)
          (table-keys macro-table) (map car primitive-list) library-procedures (table-keys own-globals)))

;; (start . texts): what may stand in place of the text from start to the cursor.
(define (completions)
  (define s edit-text)
  (define structure (structure-of (substring s 0 edit-place)))
  (define (word-start i) (if (or (= i 0) (memv (byte-ref s (- i 1)) '(32 10 40 41 91 93 39 96 44 34 59))) i (word-start (- i 1))))
  (define (starting-with prefix l) (sort (delete-duplicates (filter (lambda (n) (string-prefix? prefix n)) l)) string<?))
  (if (eq? (if (pair? (structure-open structure)) (car (structure-open structure)) #f) 'string)
      (let* ((start (let loop ((i edit-place)) (if (= (byte-ref s (- i 1)) 34) i (loop (- i 1))))) (path (substring s start edit-place)))
        (cons start (starting-with path (files-like path))))
      (let* ((start (word-start edit-place)) (word (substring s start edit-place)))
        (cons start
              (cond ((and (= start 1) (= (byte-ref s 0) 44)) (starting-with word command-names))
                    ((string=? word "") '())
                    (else (starting-with word (filter (lambda (n) (or (= (byte-ref word 0) 37) (not (= (byte-ref n 0) 37))))
                                                      (map symbol->string (filter (lambda (n) (> (string-length (symbol->string n)) 0)) (names-to-complete)))))))))))
(define (files-like path)
  (let ((directory (path-directory path)))
    (try (lambda ()
           (map (lambda (name)
                  (let ((full (if (string-search path "/") (path-join directory name) name)))
                    (if (eq? (file-type full) 'directory) (string-append full "/") full)))
                (list-directory (if (string-search path "/") directory "."))))
         (lambda (c) '()))))
(define (common-start l)
  (fold-left (lambda (a b) (let loop ((i 0)) (if (and (< i (string-length a)) (< i (string-length b)) (= (byte-ref a i) (byte-ref b i))) (loop (+ i 1)) (substring a 0 i))))
             (car l) (cdr l)))

(define (complete! prompt)
  (let* ((found (completions)) (l (cdr found)) (word (substring edit-text (car found) edit-place)))
    (cond ((null? l) (write-string "\x7;" stdout) (flush-output stdout))
          ((> (string-length (common-start l)) (string-length word))
           (insert! (substring (common-start l) (string-length word) (string-length (common-start l)))))
          ((pair? (cdr l)) (draw prompt) (leave-text) (show-columns l)))))
(define (show-columns l)
  (define shown (if (> (length l) 120) (list-head l 120) l))
  (define width (+ 2 (fold-left (lambda (n s) (max n (string-length s))) 0 shown)))
  (define per-line (max 1 (quotient (- edit-width 1) width)))
  (let loop ((l shown) (i 1))
    (when (pair? l)
      (write-string (car l) stdout)
      (if (or (= i per-line) (null? (cdr l))) (begin (write-string "\r\n" stdout) (loop (cdr l) 1))
          (begin (write-string (make-string (- width (string-length (car l))) 32) stdout) (loop (cdr l) (+ i 1))))))
  (if (not (eq? shown l)) (write-string (string-append "... " (number->string (length l)) " in all\r\n") stdout)))

;; ---- Editing -------------------------------------------------------------------------------------

(define (change! text place)
  (set! edit-undo (cons (cons edit-text edit-place) edit-undo))
  (set! edit-text text) (set! edit-place place))
(define (replace! from to new)
  (change! (string-append (substring edit-text 0 from) new (substring edit-text to (string-length edit-text))) (+ from (string-length new))))
(define (insert! new) (replace! edit-place edit-place new))
(define (kill! from to) (when (< from to) (set! edit-killed (substring edit-text from to)) (replace! from to "")))
(define (in-word? i) (let ((b (byte-ref edit-text i))) (or (> b 127) (<= 48 b 57) (<= 65 b 90) (<= 97 b 122))))
(define (word-after i) (let* ((n (string-length edit-text)) (i (let loop ((i i)) (if (and (< i n) (not (in-word? i))) (loop (+ i 1)) i))))
                         (let loop ((i i)) (if (and (< i n) (in-word? i)) (loop (+ i 1)) i))))
(define (word-before i) (let ((i (let loop ((i i)) (if (and (> i 0) (not (in-word? (- i 1)))) (loop (- i 1)) i))))
                          (let loop ((i i)) (if (and (> i 0) (in-word? (- i 1))) (loop (- i 1)) i))))

;; whole-lines?: Return always ends it, as in languages whose texts we do not know.
(define (edit-expression prompt whole-lines? modeline)                    ; modeline: see `make-modeline'
  (define older #f)                      ; entries of the history not yet shown,
  (define newer '())                     ; and those after the one that is shown; the last is what was typed
  (define column #f)                     ; that up and down try to keep
  (define (show! s) (set! edit-text s) (set! edit-place (string-length s)) (set! edit-undo '()))
  (define (go-older) (when (pair? older) (set! newer (cons edit-text newer)) (show! (car older)) (set! older (cdr older))))
  (define (go-newer) (when (pair? newer) (set! older (cons edit-text older)) (show! (car newer)) (set! newer (cdr newer))))
  (define (move-to-line start)           ; the cursor, to the line that starts there
    (let ((here (- edit-place (line-start edit-text edit-place))))
      (if (not column) (set! column here))
      (set! edit-place (let loop ((i (min (+ start column) (up-to-line edit-text start)))) (if (or (= i (string-length edit-text)) (starts-character? edit-text i)) i (loop (- i 1)))))))
  (define (up) (let ((start (line-start edit-text edit-place))) (if (= start 0) (go-older) (move-to-line (line-start edit-text (- start 1))))))
  (define (down) (let ((end (up-to-line edit-text edit-place))) (if (= end (string-length edit-text)) (go-newer) (move-to-line (+ end 1)))))
  (define (new-line)
    (let* ((before (substring edit-text 0 edit-place)) (open (structure-open (structure-of before))))
      (insert! (string-append "\n" (make-string (if (and (pair? open) (memq (car open) '(string comment name))) 0 (indentation before open)) 32)))))
  (define (done?)
    (let ((structure (structure-of edit-text))) (or whole-lines? (and (structure-something? structure) (null? (structure-open structure))))))
  (define (blank?) (and (not whole-lines?) (let ((s (structure-of edit-text))) (and (not (structure-something? s)) (null? (structure-open s))))))
  (define (fresh!) (set! edit-text "") (set! edit-place 0) (set! edit-undo '()) (set! edit-row 0) (set! edit-rows 0) (set! older history) (set! newer '()))
  (define (finish)                       ; the text below which the cursor then is
    (set! edit-place (string-length edit-text))
    (draw prompt)
    (leave-text)
    (if (not (string=? edit-text "")) (remember-text! edit-text))
    edit-text)
  ;; Control-R: the latest entry that contains what is typed; again: an older one.
  (define (search)
    (define before (cons edit-text edit-place))
    (define (matching l what) (cond ((null? l) #f) ((string-search (car l) what) l) (else (matching (cdr l) what))))
    (let loop ((what "") (l history))
      (if (and l (pair? l) (not (string=? what "")))
          (begin (set! edit-text (car l)) (set! edit-place (string-search (car l) what)))
          (begin (set! edit-text "") (set! edit-place 0)))
      (draw (string-append (if l "search " "nothing with ") what ": "))
      (let ((key (read-key)))
        (cond ((string? key) (let ((what (string-append what key))) (loop what (matching (or l '()) what))))
              ((memv key '(8 127)) (let ((what (substring what 0 (character-before what (string-length what))))) (loop what (matching history what))))
              ((eqv? key 18) (loop what (or (and l (pair? l) (matching (cdr l) what)) l)))
              ((or (eqv? key 7) (not l)) (set! edit-text (car before)) (set! edit-place (cdr before)) (draw prompt) (next))
              (else (set! edit-undo (list before)) (draw prompt) (act key))))))
  (define (next) (act (read-key)))
  (define (act key)
    (define n (string-length edit-text))
    (define (then) (if (not (memv key '(up down 14 16))) (set! column #f)) (if (not (key-typed-ahead?)) (draw prompt)) (next))
    (cond
      ((string? key) (insert! key) (then))
      (else
       (case key
         ((13 10) (cond ((blank?) (leave-text) (fresh!) (draw prompt) (next)) ((done?) (finish)) (else (new-line) (then))))
         ((-1) (leave-text) #f)
         ((4) (if (= n 0) (begin (leave-text) #f) (begin (if (< edit-place n) (replace! edit-place (character-after edit-text edit-place) "")) (then))))
         ((delete) (if (< edit-place n) (replace! edit-place (character-after edit-text edit-place) "")) (then))
         ((8 127) (if (> edit-place 0) (replace! (character-before edit-text edit-place) edit-place "")) (then))
         ((new-line) (new-line) (then))
         ((9) (complete! prompt) (then))
         ((left 2) (set! edit-place (character-before edit-text edit-place)) (then))
         ((right 6) (if (< edit-place n) (set! edit-place (character-after edit-text edit-place))) (then))
         ((up 16) (up) (then))
         ((down 14) (down) (then))
         ((home 1) (set! edit-place (line-start edit-text edit-place)) (then))
         ((end 5) (set! edit-place (up-to-line edit-text edit-place)) (then))
         ((word-left) (set! edit-place (word-before edit-place)) (then))
         ((word-right) (set! edit-place (word-after edit-place)) (then))
         ((kill-word) (kill! edit-place (word-after edit-place)) (then))
         ((kill-word-before) (kill! (word-before edit-place) edit-place) (then))
         ((23) (kill! (let* ((spaces (let loop ((i edit-place)) (if (and (> i 0) (memv (byte-ref edit-text (- i 1)) '(32 10))) (loop (- i 1)) i))))
                        (let loop ((i spaces)) (if (and (> i 0) (not (memv (byte-ref edit-text (- i 1)) '(32 10)))) (loop (- i 1)) i)))
                      edit-place) (then))
         ((11) (let ((end (up-to-line edit-text edit-place))) (kill! edit-place (if (= end edit-place) (min n (+ end 1)) end))) (then))
         ((21) (kill! (line-start edit-text edit-place) edit-place) (then))
         ((25) (insert! edit-killed) (then))
         ((31) (when (pair? edit-undo) (set! edit-text (caar edit-undo)) (set! edit-place (cdar edit-undo)) (set! edit-undo (cdr edit-undo))) (then))
         ((12) (write-string (string-append (code "H") (code "2J")) stdout) (set! edit-row 0) (then))
         ((18) (search))
         (else (then))))))
  (if (not history) (read-history!))
  (fresh!)
  (set! make-modeline modeline)
  (new-size?)
  (reserve-row!)
  (write-string (code "?2004h") stdout)
  (draw prompt)
  (let ((text (next)))
    (write-string (code "?2004l") stdout)
    (flush-output stdout)
    (%edit-terminal 0 #f)
    text))
(define (key-typed-ahead?) (< (input-port-pos edit-input) (input-port-end edit-input)))

;; What was typed after the Return belongs to the program, if that reads; what it leaves are keys again.
(define (take-keys!)
  (let ((s (substring (input-port-buffer edit-input) (input-port-pos edit-input) (input-port-end edit-input))))
    (set-input-port-pos! edit-input (input-port-end edit-input))
    s))
(define (give-keys! s)
  (let ((all (string-append s (take-keys!))))
    (set-input-port-buffer! edit-input all) (set-input-port-pos! edit-input 0) (set-input-port-end! edit-input (string-length all))))

(define (new-size?)
  (let* ((size (or (%edit-terminal 0 #t) 0)) (w (remainder size 65536)) (w (if (> w 10) w 80)) (h (quotient size 65536)) (new? (not (and (= w edit-width) (= h edit-height)))))
    (set! edit-width w) (set! edit-height h)
    new?))

;; Control-C: what was typed is gone.
(define (forget-text!) (leave-text) (write-string (code "?2004l") stdout) (flush-output stdout) (%edit-terminal 0 #f))
