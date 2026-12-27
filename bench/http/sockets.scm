;;; sockets.scm -- TCP sockets for green threads.
;;;
;;; A socket is a file descriptor, a fixnum. No operation occupies a processor while it waits: the
;;; sockets are non-blocking; if the system says that it would have to wait, the thread does, and others run.
;;;
;;; What the system refuses is not an error here, as most of it is the doing of the other side and
;;; ordinary: the result is negative, -errno (see `socket-error'). A time limit that has passed is `timed-out'.

(host-declare (c "#include <errno.h>" "#include <netinet/in.h>" "#include <netinet/tcp.h>" "#include <signal.h>" "#include <string.h>"
                 "#include <sys/sendfile.h>" "#include <sys/socket.h>" "#include <time.h>" "#include <unistd.h>"
                 ""
                 "/* What a system call returned, or else -errno: errno is only good until something else runs. */"
                 "#define RESULT(call)  ({ long r_ = (call); r_ < 0 ? -errno : r_; })"))

(define-host-constant would-wait int (c "-EAGAIN"))
(define-host-constant timed-out int (c "-ETIMEDOUT"))
(define-host-constant interrupted int (c "-EINTR"))
(define-host (socket-error (code int)) string (c "strerror(-code)"))

;; A socket that others can connect to, on this machine only. Port 0 takes one that is free. The accepted sockets
;; inherit TCP_NODELAY: we never write a part of an answer for which the rest would have to wait.
(define-host (tcp-listen (port uint16) (backlog int)) int
  (c "struct sockaddr_in a = { .sin_family = AF_INET, .sin_port = htons(port), .sin_addr = { htonl(INADDR_LOOPBACK) } };"
     "int yes = 1, fd = socket(AF_INET, SOCK_STREAM | SOCK_NONBLOCK | SOCK_CLOEXEC, 0);"
     "if (fd < 0) return -errno;"
     "signal(SIGPIPE, SIG_IGN);"
     "setsockopt(fd, SOL_SOCKET, SO_REUSEADDR, &yes, sizeof yes);"
     "setsockopt(fd, IPPROTO_TCP, TCP_NODELAY, &yes, sizeof yes);"
     "if (bind(fd, (struct sockaddr *)&a, sizeof a) || listen(fd, backlog)) { int e = errno; close(fd); return -e; }"
     "return fd;"))
(define-host (socket-port (fd int)) int
  (c "struct sockaddr_in a; socklen_t n = sizeof a;"
     "return getsockname(fd, (struct sockaddr *)&a, &n) ? -errno : ntohs(a.sin_port);"))

(define-host (%accept (fd int)) int (c "RESULT(accept4(fd, NULL, NULL, SOCK_NONBLOCK | SOCK_CLOEXEC))"))
(define-host (%receive (fd int) (to buffer) (start size) (end size)) ssize (c "RESULT(recv(fd, to + start, end - start, 0))"))
(define-host (%send (fd int) (from bytes) (start size) (more bool)) ssize
  (c "RESULT(send(fd, from + start, from_length - start, MSG_NOSIGNAL | (more ? MSG_MORE : 0)))"))
;; The file may have to come from the disk.
(define-host (%send-file (to int) (from int) (at int64) (count size)) ssize blocking
  (c "off_t offset = at;" "return RESULT(sendfile(to, from, &offset, count));"))
(define-host (%shut-down (fd int)) int (c "RESULT(shutdown(fd, SHUT_WR))"))

;; Nanoseconds, as `%clock', but some milliseconds late: for time limits, and never a system call.
(define-host (late-clock) int64 (c "struct timespec t;" "clock_gettime(CLOCK_MONOTONIC_COARSE, &t);" "return t.tv_sec * 1000000000 + t.tv_nsec;"))

;; Do it until it need not wait, or until (wait) says that the time is over.
(define-macro (waiting-by wait operation)
  (let ((r (gensym)) (loop (gensym)))
    `(let ,loop ()
       (let ((,r ,operation))
         (cond ((= ,r would-wait) (if ,wait (,loop) timed-out))
               ((= ,r interrupted) (,loop))
               (else ,r))))))

(define (socket-accept fd) (waiting-by (wait-for-input fd) (%accept fd)))

;; Bytes into the buffer from start, at most up to end; how many? 0: the other side sends no more.
(define (socket-receive! fd buffer start end seconds)
  (if (not (<= 0 start end (string-length buffer))) (error "socket-receive!: bad range:" start end))
  (waiting-by (wait-for-input fd seconds) (%receive fd buffer start end)))

;; All of the text; 0, or what went wrong. The time is that for making any progress. more?: something else follows at once,
;; so a packet that is not full can wait for it.
(define (socket-send fd text more? seconds)
  (let ((length (string-length text)))
    (let loop ((start 0))
      (if (= start length) 0
          (let ((n (waiting-by (wait-for-output fd seconds) (%send fd text start more?))))
            (if (< n 0) n (loop (+ start n))))))))

;; Bytes start to end of a file, without bringing them here. If the file has become shorter: `timed-out', as the rest will not come.
(define (socket-send-file fd file start end seconds)
  (let loop ((at start))
    (if (= at end) 0
        (let ((n (waiting-by (wait-for-output fd seconds) (%send-file fd file at (- end at)))))
          (cond ((< n 0) n) ((= n 0) timed-out) (else (loop (+ at n))))))))

(define (socket-close fd) (%close fd))

;; Close it after an answer to somebody who may still be sending. To close with bytes unread is to break the
;; connection, and the other side could lose the answer. So say that there is no more, and read what comes, for a while.
(define (socket-close-gently fd)
  (define until (+ (late-clock) 1000000000))
  (define buffer (make-string 4096 0))
  (if (= (%shut-down fd) 0)
      (let loop ((left 100))
        (let ((time (- until (late-clock))))
          (if (and (> left 0) (> time 0) (> (socket-receive! fd buffer 0 4096 (/ time 1e9)) 0)) (loop (- left 1))))))
  (socket-close fd))
