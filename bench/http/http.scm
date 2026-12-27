;;; http.scm -- the protocol: HTTP/1.1 and 1.0 for servers (RFC 9112 and 9110, 2022).
;;;
;;;     (http-serve listener handler)      accept connections, for ever; a green thread for each
;;;     (handler request)                  answers each request with one of
;;;
;;;     (respond request status type text)
;;;     (respond-file request type file size changed)
;;;
;;; The thread of a connection reads a request into a buffer of its own, and looks at each byte there once. Strings are
;;; made only of what the handler asks for. What we do not understand exactly is refused with 400, and the
;;; connection closed: two readings of one request, ours and that of a proxy, are how requests are smuggled.
;;;
;;; Not here: bodies of requests (we answer, and close the connection), chunks, ranges, compression, TLS.

(define head-limit 16384)               ; bytes: the request line with all headers
(define head-time 10)                   ; seconds for them to arrive, from the first byte on
(define idle-time 60)                   ; seconds for which a connection is kept without a request
(define send-time 10)                   ; seconds in which the client must take at least something of an answer
(define connection-limit 10000)

(define-record connection
  socket
  buffer                                ; a string; grows up to head-limit
  start                                 ; first byte that belongs to no request so far
  end                                   ; and the end of what has arrived
  until)                                ; late-clock: when the head must be there; #f before its first byte

(define-record request
  connection method path query
  minor                                 ; of HTTP/1.x
  headers headers-end                   ; where they are in the buffer
  keep?                                 ; the connection, after the answer? Else it will be closed
  rest?                                 ; may there be bytes of this request that nobody will read?
  sent?)                                ; has the answer begun?

;;; ---------------------------------------------------------------- Reading

;; Whoever finds a mistake calls (refuse status), which leaves the parser.
(define (more! c refuse)                ; read more into the buffer, or give up
  (let* ((buffer (connection-buffer c)) (length (string-length buffer)) (end (connection-end c)) (start (connection-start c)))
    (define (move-to! new)              ; what we have goes to the beginning
      (string-copy! new 0 buffer start (- end start))
      (set-connection-buffer! c new)
      (set-connection-start! c 0)
      (set-connection-end! c (- end start)))
    (cond ((< end length)
           (let* ((until (connection-until c))
                  (n (socket-receive! (connection-socket c) buffer end length (if until (/ (- until (late-clock)) 1e9) idle-time))))
             (cond ((> n 0)
                    (if (not until) (set-connection-until! c (+ (late-clock) (* head-time 1000000000))))
                    (set-connection-end! c (+ end n)))
                   ((and until (= n timed-out)) (refuse 408))
                   (else (refuse #f)))))
          ((> start 0) (move-to! buffer) (more! c refuse))
          ((< length head-limit) (move-to! (make-string (* 2 length) 0)) (more! c refuse))
          (else (refuse 431)))))

;; A line that begins at `from', counted from the start of the request, as the buffer may move. Returns
;; its end, counted in the same way, where CR LF is; no other CR or LF or NUL is accepted.
(define (line-end c from refuse)
  (let loop ((i from))
    (let* ((start (connection-start c)) (at (%find-byte (connection-buffer c) 10 (+ start i) (connection-end c))))
      (cond ((not at)
             (let ((seen (- (connection-end c) start))) (more! c refuse) (loop (max i seen))))
            ((and (> at (+ start from)) (= (byte-ref (connection-buffer c) (- at 1)) 13)) (- at start 1))
            (else (refuse 400))))))

(define (lower b) (if (and (>= b 65) (<= b 90)) (+ b 32) b))
;; Is this the lower-case `name', in whatever case?
(define (name-at? s from to name)
  (and (= (- to from) (string-length name))
       (let loop ((i from) (j 0))
         (or (= i to) (and (= (lower (byte-ref s i)) (byte-ref name j)) (loop (+ i 1) (+ j 1)))))))

(define byte-kinds                      ; 2: what a method or the name of a header is made of; 1: other text; 0: control characters
  (let ((s (make-string 256 1)))
    (for-each (lambda (i) (if (not (= i 9)) (byte-set! s i 0))) (cons 127 (iota 32)))
    (for-each (lambda (ch) (byte-set! s (char->integer ch) 2))
              (string->list "!#$%&'*+-.^_`|~0123456789abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ"))
    s))
(define (skip-kind s from to least)
  (let loop ((i from)) (if (and (< i to) (>= (byte-ref byte-kinds (byte-ref s i)) least)) (loop (+ i 1)) i)))
(define (token-end s from to) (skip-kind s from to 2))
(define (visible? s from to) (= (skip-kind s from to 1) to))
(define (blank? b) (or (= b 32) (= b 9)))
(define (skip-blanks s from to) (let loop ((i from)) (if (and (< i to) (blank? (byte-ref s i))) (loop (+ i 1)) i)))
(define (drop-blanks s from to) (let loop ((i to)) (if (and (> i from) (blank? (byte-ref s (- i 1)))) (loop (- i 1)) i)))

;; Is the word in this list, whose elements commas separate?
(define (listed? s from to word)
  (let loop ((from from))
    (let* ((comma (or (%find-byte s 44 from to) to)) (from (skip-blanks s from comma)))
      (or (name-at? s from (drop-blanks s from comma) word)
          (and (< comma to) (loop (+ comma 1)))))))

(define (digits-at s from to)           ; a number, or #f
  (and (< from to) (< (- to from) 16)
       (let loop ((i from) (n 0))
         (if (= i to) n (let ((d (- (byte-ref s i) 48))) (and (<= 0 d 9) (loop (+ i 1) (+ (* 10 n) d))))))))

;; The next request. (refuse status) if there is a mistake in it; #f if there is none, as the client has gone.
(define (read-request c refuse)
  (set-connection-until! c (if (< (connection-start c) (connection-end c)) (+ (late-clock) (* head-time 1000000000)) #f))
  (if (= (connection-start c) (connection-end c)) (begin (set-connection-start! c 0) (set-connection-end! c 0)))
  (let* ((end (request-line-end c refuse)) (s (connection-buffer c)) (start (connection-start c)) (to (+ start end))
         (method-end (token-end s start to))
         (space (%find-byte s 32 (min to (+ method-end 1)) to)))
    (if (not (and space (> method-end start) (= (byte-ref s method-end) 32) (= (- to space) 9)
                  (= (byte-ref s (+ space 1)) 72) (= (byte-ref s (+ space 2)) 84) (= (byte-ref s (+ space 3)) 84)       ; HTTP/
                  (= (byte-ref s (+ space 4)) 80) (= (byte-ref s (+ space 5)) 47) (= (byte-ref s (+ space 7)) 46)))
        (refuse 400))
    (if (not (= (byte-ref s (+ space 6)) 49)) (refuse 505))
    (let* ((minor (- (byte-ref s (+ space 8)) 48))
           (method (cond ((and (= (- method-end start) 3) (= (byte-ref s start) 71) (= (byte-ref s (+ start 1)) 69)
                               (= (byte-ref s (+ start 2)) 84)) "GET")
                         (else (substring s start method-end))))
           (from (target-path s (+ method-end 1) space refuse)) (question (or (%find-byte s 63 from space) space))
           (path (decode-path s from question refuse))
           (query (if (< question space) (substring s (+ question 1) space) #f)))
      (if (not (<= 0 minor 9)) (refuse 400))
      (read-headers c method path query (min minor 1) (+ end 2) refuse))))

;; An empty line before a request is ignored: some clients send one after a body.
(define (request-line-end c refuse)
  (let ((end (line-end c 0 refuse)))
    (if (> end 0) end
        (begin (set-connection-start! c (+ (connection-start c) 2)) (line-end c 0 refuse)))))

;; Where the path begins: at once, or behind http://host.
(define (target-path s from to refuse)
  (cond ((= from to) (refuse 400))
        ((= (byte-ref s from) 47) from)
        ((and (> (- to from) 7) (name-at? s from (+ from 7) "http://")) (or (%find-byte s 47 (+ from 7) to) (refuse 400)))
        (else (refuse 400))))

(define (hex b)
  (cond ((<= 48 b 57) (- b 48)) ((<= 97 (lower b) 102) (- (lower b) 87)) (else #f)))
(define (decode-path s from to refuse)
  (define (plain? b) (and (> b 32) (not (= b 127)) (not (= b 35))))     ; no blanks, controls or #
  (let count ((i from) (escapes 0))
    (cond ((< i to)
           (let ((b (byte-ref s i)))
             (cond ((= b 37) (if (and (< (+ i 2) to) (hex (byte-ref s (+ i 1))) (hex (byte-ref s (+ i 2)))) (count (+ i 3) (+ escapes 1))
                                 (if (and (= (+ i 3) to) (hex (byte-ref s (+ i 1))) (hex (byte-ref s (+ i 2)))) (count to (+ escapes 1)) (refuse 400))))
                   ((plain? b) (count (+ i 1) escapes))
                   (else (refuse 400)))))
          ((= escapes 0) (substring s from to))
          (else
           (let ((path (make-string (- to from (* 2 escapes)) 0)))
             (let loop ((i from) (j 0))
               (if (< i to)
                   (let* ((escape? (= (byte-ref s i) 37))
                          (b (if escape? (+ (* 16 (hex (byte-ref s (+ i 1)))) (hex (byte-ref s (+ i 2)))) (byte-ref s i))))
                     (if (= b 0) (refuse 400))
                     (byte-set! path j b)
                     (loop (+ i (if escape? 3 1)) (+ j 1)))))
             path)))))

;; Up to the empty line. We look at those that say where the request ends, and what becomes of the connection.
(define (read-headers c method path query minor from refuse)
  (let loop ((at from) (host? #f) (close? #f) (keep? #f) (length #f) (chunks? #f))
    (let* ((end (line-end c at refuse)) (s (connection-buffer c)) (start (connection-start c)))
      (if (= end at)
          (begin
            (if (or (and (= minor 1) (not host?)) (and chunks? (or length (= minor 0)))) (refuse 400))
            (set-connection-start! c (+ start end 2))
            (let ((body? (or chunks? (and length (> length 0)))))
              (make-request c method path query minor (+ start from) (+ start end)
                            (and (not body?) (not close?) (or (= minor 1) keep?)) body? #f)))
          (let* ((line (+ start at)) (to (+ start end)) (colon (token-end s line to)))
            (if (not (and (> colon line) (< colon to) (= (byte-ref s colon) 58) (visible? s colon to))) (refuse 400))
            (let ((value (skip-blanks s (+ colon 1) to)) (n (- colon line)) (next (+ end 2)))
              (define (is? name) (name-at? s line colon name))
              (cond ((and (= n 4) (is? "host")) (if host? (refuse 400)) (loop next #t close? keep? length chunks?))
                    ((and (= n 10) (is? "connection"))
                     (loop next host? (or close? (listed? s value to "close")) (or keep? (listed? s value to "keep-alive")) length chunks?))
                    ((and (= n 14) (is? "content-length"))
                     (let ((l (digits-at s value (drop-blanks s value to))))
                       (if (or (not l) (and length (not (= l length)))) (refuse 400))
                       (loop next host? close? keep? l chunks?)))
                    ((and (= n 17) (is? "transfer-encoding")) (loop next host? close? keep? length #t))
                    (else (loop next host? close? keep? length chunks?)))))))))

;; The value of the first header with this name, in lower case, or #f. Only before the answer is sent and the next request read.
(define (request-header r name)
  (let ((s (connection-buffer (request-connection r))) (to (request-headers-end r)) (length (string-length name)))
    (let loop ((at (request-headers r)))
      (and (< at to)
           (let ((colon (+ at length)) (end (%find-byte s 13 at to)))
             (if (and (< colon end) (= (byte-ref s colon) 58) (name-at? s at colon name))
                 (let ((value (skip-blanks s (+ colon 1) end))) (substring s value (drop-blanks s value end)))
                 (loop (+ end 2))))))))

;;; ---------------------------------------------------------------- Answering

(host-declare (c "#include <stdio.h>" "#include <time.h>"
                 "static struct host_bytes http_date(time_t t, char s[64])"
                 "{"
                 "    static const char days[] = \"SunMonTueWedThuFriSat\", months[] = \"JanFebMarAprMayJunJulAugSepOctNovDec\";"
                 "    struct tm d;"
                 "    gmtime_r(&t, &d);"
                 "    int n = snprintf(s, 64, \"%.3s, %02d %.3s %d %02d:%02d:%02d GMT\", days + 3 * d.tm_wday, d.tm_mday,"
                 "                     months + 3 * d.tm_mon, d.tm_year + 1900, d.tm_hour, d.tm_min, d.tm_sec);"
                 "    return (struct host_bytes){ (unsigned char *)s, n };"
                 "}"))
(define-host (http-date (seconds int64)) bytes (c "static _Thread_local char s[64];" "return http_date(seconds, s);"))
(define-host (seconds-now) int64
  (c "struct timespec t;" "clock_gettime(CLOCK_REALTIME_COARSE, &t);" "return t.tv_sec;"))

;; The date changes once a second: (second . text). If two threads make it at the same time, both are right.
(define date-now (cons 0 ""))
(define (current-date)
  (let ((d date-now) (now (seconds-now)))
    (if (= (car d) now) (cdr d)
        (let ((text (http-date now))) (set! date-now (cons now text)) text))))

(define (status-text status)
  (case status
    ((200) "200 OK") ((304) "304 Not Modified") ((400) "400 Bad Request") ((403) "403 Forbidden") ((404) "404 Not Found")
    ((405) "405 Method Not Allowed") ((408) "408 Request Timeout") ((431) "431 Request Header Fields Too Large")
    ((500) "500 Internal Server Error") ((503) "503 Service Unavailable") ((505) "505 HTTP Version Not Supported")
    (else (number->string status))))

(define (head r status more type length)
  (string-append "HTTP/1.1 " (status-text status) "\r\nServer: Tower\r\nDate: " (current-date) more
                 (if type "\r\nContent-Type: " "") (or type "")
                 (if length "\r\nContent-Length: " "") (if length (number->string length) "")
                 (cond ((not (request-keep? r)) "\r\nConnection: close\r\n\r\n")
                       ((= (request-minor r) 0) "\r\nConnection: keep-alive\r\n\r\n")
                       (else "\r\n\r\n"))))

(define (head-only? r) (string=? (request-method r) "HEAD"))
(define (send! r text more?)
  (set-request-sent?! r #t)
  (let ((result (socket-send (connection-socket (request-connection r)) text more? send-time)))
    (if (< result 0) (set-request-keep?! r #f))
    result))

(define (respond r status type text) (respond-with r status "" type text))
(define (respond-with r status more type text)    ; more: other headers, each as "\r\nName: value"
  (let ((head (head r status more type (string-length text))))
    (send! r (if (head-only? r) head (string-append head text)) #f)))

;; The answer to a request that is only a message about its status.
(define (respond-status r status)
  (respond-with r status (if (= status 405) "\r\nAllow: GET, HEAD" "") "text/plain; charset=utf-8"
                (string-append (status-text status) "\n")))

(define-host (%read-at (file int) (to buffer) (start size) (at int64)) ssize (c "RESULT(pread(file, to + start, to_length - start, at))"))

;; A file that is open, so many bytes long, last changed at that second. A short one is sent together with the head,
;; which takes one system call and one packet; a longer one goes from the system's memory straight to the socket.
(define short-file 16384)
(define (respond-file r type file size changed)
  (let* ((date (http-date changed)) (known (request-header r "if-modified-since")) (more (string-append "\r\nLast-Modified: " date)))
    (cond ((and known (string=? known date)) (send! r (head r 304 more #f #f) #f))
          ((head-only? r) (send! r (head r 200 more type size) #f))
          ((<= size short-file)
           (let* ((head (head r 200 more type size)) (n (string-length head)) (all (make-string (+ n size) 0)))
             (string-copy! all 0 head 0 n)
             (let loop ((at 0))
               (if (= at size) (send! r all #f)
                   (let ((k (%read-at file all (+ n at) at)))
                     (cond ((> k 0) (loop (+ at k)))
                           (else (respond-status r 500))))))))       ; it has become shorter, or cannot be read
          ((< (send! r (head r 200 more type size) #t) 0) #f)
          ((< (socket-send-file (connection-socket (request-connection r)) file 0 size send-time) 0)
           (set-request-keep?! r #f)))))

;;; ---------------------------------------------------------------- Serving

(define (new-connection socket) (make-connection socket (make-string 2048 0) 0 0 #f))

;; Requests one after the other, until one of the sides wants no more.
(define (serve-connection c handler)
  (let* ((r (call/cc (lambda (k) (read-request c k)))))
    (cond ((not r) (socket-close (connection-socket c)))
          ((fixnum? r)                  ; a mistake
           (respond-status (make-request c "" "" #f 1 0 0 #f #t #f) r)
           (socket-close-gently (connection-socket c)))
          (else
           (try (lambda () (handler r))
             (lambda (e)
               (write-string (string-append "http: " (condition->string e) "\n") stderr)
               (if (request-sent? r) (set-request-keep?! r #f)
                   (respond-status r 500))))
           (cond ((request-keep? r) (serve-connection c handler))
                 ((or (request-rest? r) (< (connection-start c) (connection-end c))) (socket-close-gently (connection-socket c)))
                 (else (socket-close (connection-socket c))))))))

;; How many connections there are.
(define-record counter value)
(define (count! c n)
  (let ((old (counter-value c)))
    (if (%record-cas! c 1 old (+ old n)) (+ old n) (count! c n))))

(define (http-serve listener handler)
  (define open (make-counter 0))
  (let loop ()
    (let ((fd (socket-accept listener)))
      (cond ((< fd 0) (sleep .01))      ; a client that has gone; or there are too many files open
            ((> (count! open 1) connection-limit) (count! open -1) (socket-close fd))
            (else (spawn (lambda () (with-cleanup (lambda () (serve-connection (new-connection fd) handler)) (lambda () (count! open -1)))))))
      (loop))))
