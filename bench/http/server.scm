;;; server.scm -- the web server of this benchmark: files from a directory, and a calculator.
;;;
;;;     bin/tower --core bench/http/server.scm -o server && ./server directory port [log [patience]]
;;;
;;;     GET /name          the file of that name below the directory, read anew for each request
;;;     GET /calc/1+2*3    7; numbers of 32 bits, + - * and parentheses; 400 if it is not that, or too large
;;;
;;; The patience is in seconds, for all that the server waits for; tests want little of it. No log: "".
;;; Port 0 takes one that is free. The first line of output says where it is. See README.md.

(include "sockets.scm")
(include "http.scm")

;;; ---------------------------------------------------------------- Files

(host-declare (c "#include <fcntl.h>" "#include <linux/openat2.h>" "#include <sys/stat.h>" "#include <sys/syscall.h>"))
(define-host-constant no-access int (c "-EACCES"))
(define-host-constant too-many-files int (c "-EMFILE"))

(define-host (open-directory (path string)) int (c "RESULT(open(path, O_PATH | O_DIRECTORY | O_CLOEXEC))"))
;; An ordinary file below the directory: the system itself sees to it that neither .. nor a symbolic link leads out of it.
;; The result is a negative error code if there is none.
(define-host (open-below (directory int) (path string)) (list (file int) (size int64) (changed int64))
  (c "struct open_how how = { .flags = O_RDONLY | O_CLOEXEC | O_NONBLOCK | O_NOCTTY, .resolve = RESOLVE_BENEATH | RESOLVE_NO_MAGICLINKS };"
     "struct stat s;"
     "int fd = (int)RESULT(syscall(SYS_openat2, directory, path, &how, sizeof how));"
     "if (fd >= 0 && (fstat(fd, &s) || !S_ISREG(s.st_mode))) close(fd), fd = -ENOENT;"
     "*file = fd, *size = fd < 0 ? 0 : s.st_size, *changed = fd < 0 ? 0 : s.st_mtime;"))
(define-host (close-file (file int)) int (c "close"))

(define types
  (list->table '(("html" . "text/html; charset=utf-8") ("css" . "text/css; charset=utf-8") ("js" . "text/javascript; charset=utf-8")
                 ("txt" . "text/plain; charset=utf-8") ("scm" . "text/plain; charset=utf-8") ("json" . "application/json")
                 ("svg" . "image/svg+xml") ("png" . "image/png") ("jpg" . "image/jpeg") ("gif" . "image/gif") ("webp" . "image/webp")
                 ("ico" . "image/x-icon") ("pdf" . "application/pdf") ("wasm" . "application/wasm") ("woff2" . "font/woff2"))))
(define (type-of path)
  (let loop ((i (- (string-length path) 1)))
    (cond ((or (< i 0) (= (byte-ref path i) 47)) "application/octet-stream")
          ((= (byte-ref path i) 46) (table-ref types (substring path (+ i 1) (string-length path)) "application/octet-stream"))
          (else (loop (- i 1))))))

(define (answer-file r directory)
  (let* ((path (request-path r)) (path (if (string-suffix? "/" path) (string-append path "index.html") path))
         (found (open-below directory (substring path 1 (string-length path)))) (file (car found)))
    (cond ((>= file 0)
           (with-cleanup (lambda () (respond-file r (type-of path) file (cadr found) (caddr found))) (lambda () (close-file file))))
          ((= file no-access) (respond-status r 403))
          ((= file too-many-files) (respond-status r 503))
          (else (respond-status r 404)))))

;;; ---------------------------------------------------------------- The calculator

;; The value of s from i on, or #f.
(define (calculate s i)
  (define end (string-length s))
  (define (peek) (if (< i end) (byte-ref s i) 0))
  (define (small x) (and (<= -2147483648 x 2147483647) x))
  (define (sum)
    (let loop ((left (product)))
      (case (and left (integer->char (peek)))
        ((#\+) (set! i (+ i 1)) (loop (let ((right (product))) (and right (small (+ left right))))))
        ((#\-) (set! i (+ i 1)) (loop (let ((right (product))) (and right (small (- left right))))))
        (else left))))
  (define (product)
    (let loop ((left (factor)))
      (if (and left (= (peek) 42))
          (begin (set! i (+ i 1)) (loop (let ((right (factor))) (and right (small (* left right))))))
          left)))
  (define (factor)
    (cond ((= (peek) 40)
           (set! i (+ i 1))
           (let ((value (sum))) (and value (= (peek) 41) (begin (set! i (+ i 1)) value))))
          ((<= 48 (peek) 57)
           (let loop ((n 0))
             (if (<= 48 (peek) 57)
                 (let ((n (small (+ (* 10 n) (- (peek) 48))))) (set! i (+ i 1)) (and n (loop n)))
                 n)))
          (else #f)))
  (and (<= (- end i) 64)                ; so they are not nested deeply either
       (let ((value (sum))) (and value (= i end) value))))

;;; ---------------------------------------------------------------- The log

;; Lines are collected and written ten times a second, by one thread. The latest line is the first of the list.
(define-record log lines)
(define (log-line! log line)
  (let ((lines (log-lines log)))
    (if (not (%record-cas! log 1 lines (cons line lines))) (log-line! log line))))
(define (keep-log log path)
  (let ((port (open-output-file path)))
    (let loop ()
      (let ((lines (log-lines log)))
        (cond ((null? lines) (sleep .1))
              ((%record-cas! log 1 lines '())
               (for-each (lambda (line) (write-string line port)) (reverse lines))
               (flush-output port)
               (sleep .1)))
        (loop)))))

;;; ----------------------------------------------------------------

(define (handler directory log)
  (lambda (r)
    (let ((path (request-path r)))
      (if log (log-line! log (string-append (current-date) " " (request-method r) " " path "\n")))
      (cond ((not (or (string=? (request-method r) "GET") (string=? (request-method r) "HEAD"))) (respond-status r 405))
            ((string-prefix? "/calc/" path)
             (let ((value (calculate path 6)))
               (if value (respond r 200 "text/plain; charset=utf-8" (number->string value)) (respond-status r 400))))
            (else (answer-file r directory))))))

(define (checked r what) (if (< r 0) (error (string-append what ": " (socket-error r))) r))

(define (main root port . more)
  (define log-path (and (pair? more) (not (string=? (car more) "")) (car more)))
  (if (and (pair? more) (pair? (cdr more)))
      (let ((patience (or (string->number (cadr more)) (error "not a number of seconds:" (cadr more)))))
        (set! head-time patience) (set! idle-time patience) (set! send-time patience)))
  (let ((directory (checked (open-directory root) root))
        (listener (checked (tcp-listen (string->number port) 1024) port))
        (log (and log-path (make-log '()))))
    (print "http://127.0.0.1:" (socket-port listener) "/")
    (flush-output)
    (if log (spawn (lambda () (keep-log log log-path)) 'log))
    (http-serve listener (handler directory log))))

(apply main (command-line))
