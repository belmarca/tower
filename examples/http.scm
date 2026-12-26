;;; http.scm -- a small web server: one green thread for each connection.
;;;
;;;     bin/tower --core examples/http.scm -o http && ./http 8080
;;;
;;; A client that does not send all of its request within 10 seconds, or takes nothing
;;; of the answer for so long, is dropped; a second argument is another number of seconds.
;;;
;;; No call blocks. The sockets are non-blocking: a thread that has to wait calls
;;; wait-for-input or wait-for-output, and then others run.

(host-declare (c "#include <arpa/inet.h>" "#include <errno.h>" "#include <netinet/in.h>" "#include <signal.h>"
                 "#include <string.h>" "#include <sys/socket.h>" "#include <unistd.h>"
                 ""
                 "/* What a system call returned, or else -errno: errno is only good until something else runs. */"
                 "#define RESULT(call)  ({ long r_ = (call); r_ < 0 ? -errno : r_; })"))

(define-host-constant again int (c "-EAGAIN"))

;; For this machine only. Port 0 takes any port that is free.
(define-host (listen-on (port uint16)) int
  (c "struct sockaddr_in a = { .sin_family = AF_INET, .sin_port = htons(port), .sin_addr = { htonl(INADDR_LOOPBACK) } };"
     "int yes = 1, fd = socket(AF_INET, SOCK_STREAM | SOCK_NONBLOCK | SOCK_CLOEXEC, 0);"
     "signal(SIGPIPE, SIG_IGN);"
     "setsockopt(fd, SOL_SOCKET, SO_REUSEADDR, &yes, sizeof yes);"
     "if (bind(fd, (struct sockaddr *)&a, sizeof a) || listen(fd, 1024)) { int e = errno; close(fd); return -e; }"
     "return fd;"))
(define-host (port-of (fd int)) int
  (c "struct sockaddr_in a; socklen_t n = sizeof a;"
     "return getsockname(fd, (struct sockaddr *)&a, &n) ? -errno : ntohs(a.sin_port);"))
(define-host (try-accept (fd int)) int (c "RESULT(accept4(fd, NULL, NULL, SOCK_NONBLOCK | SOCK_CLOEXEC))"))
(define-host (try-read (fd int) (to buffer)) ssize (c "RESULT(read(fd, to, to_length))"))
(define-host (try-write (fd int) (from bytes) (start size)) ssize (c "RESULT(write(fd, from + start, from_length - start))"))
(define-host (close-socket (fd int)) int (c "close"))
(define-host (error-text (code int)) string (c "strerror(-code)"))

(define patience 10)

;; Do it until it need not wait, or until (wait) gives up. The result may be a
;; negative error code; in the second case, it is `again'.
(define (retry wait operation)
  (let ((r (operation)))
    (if (and (= r again) (wait)) (retry wait operation) r)))

;; Was all of it written?
(define (write-socket fd text)
  (let loop ((start 0))
    (or (= start (string-length text))
        (let ((n (retry (lambda () (wait-for-output fd patience)) (lambda () (try-write fd text start)))))
          (and (>= n 0) (loop (+ start n)))))))

;; The next request, up to the empty line that ends it, and what follows it; or #f.
(define (read-request fd before)
  (let ((buffer (make-string 4096 0)) (until (+ (%clock) (* patience 1000000000))))
    (define (wait) (wait-for-input fd (/ (- until (%clock)) 1e9)))
    (let loop ((text before))
      (let ((end (string-search text "\r\n\r\n")))
        (cond (end (cons (substring text 0 end) (substring text (+ end 4) (string-length text))))
              ((> (string-length text) 8192) #f)            ; too long
              (else (let ((n (retry wait (lambda () (try-read fd buffer)))))
                      (if (> n 0) (loop (string-append text (substring buffer 0 n))) #f))))))))

(define (respond status body)
  (string-append "HTTP/1.1 " status "\r\nContent-Type: text/plain; charset=utf-8\r\nContent-Length: "
                 (number->string (string-length body)) "\r\n\r\n" body))

(define (answer request)
  (let ((words (string-split (car (string-split request #\return)) #\space)))
    (cond ((not (and (= (length words) 3) (string=? (car words) "GET"))) (respond "400 Bad Request" "?\n"))
          ((string=? (cadr words) "/") (respond "200 OK" "Hello from a green thread.\n"))
          ((string=? (cadr words) "/slow") (sleep 1) (respond "200 OK" "Good things take time.\n"))
          (else (respond "404 Not Found" "Nothing here.\n")))))

(define (serve fd)
  (let loop ((before ""))
    (let ((request (read-request fd before)))
      (if (and request (write-socket fd (answer (car request)))) (loop (cdr request)))))
  (close-socket fd))

(define (check-result r) (if (< r 0) (error (error-text r)) r))

(define (main port)
  (let ((server (check-result (listen-on port))))
    (print "http://localhost:" (port-of server) "/")
    (flush-output)
    (let loop ()
      (let ((fd (retry (lambda () (wait-for-input server)) (lambda () (try-accept server)))))
        (if (>= fd 0) (spawn (lambda () (serve fd))) (sleep .01))      ; too many files open, perhaps
        (loop)))))

(let ((arguments (map string->number (command-line))))
  (if (= (length arguments) 2) (set! patience (cadr arguments)))
  (main (if (pair? arguments) (car arguments) 8080)))
