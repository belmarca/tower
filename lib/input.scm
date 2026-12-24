;;; input.scm -- input ports.
;;;
;;; An input port is a buffer, refilled from a file descriptor. For a string
;;; port (fd is #f) the buffer is the string itself, and is never refilled.
;;; Ports count lines, for the benefit of the reader's error messages. The
;;; optional port argument of all procedures defaults to stdin.

(define-record input-port
  name          ; for messages
  fd buffer
  pos end       ; what remains to be read is buffer[pos, end)
  line          ; number of the current line, from 1
  line-start)   ; its position in the buffer; negative if it has scrolled out

(define (%make-input name fd buffer end) (make-input-port name fd buffer 0 end 1 0))

(define (open-input-string s) (%make-input "string" #f s (string-length s)))

(define (open-input-file path)
  (%make-input path (%open-to-read path) (make-string 4096 0) 0))

(define (%open-to-read path)
  (let ((fd (%open path 0)))
    (if (< fd 0) (error "cannot open file:" path) fd)))

(define stdin (%make-input "stdin" 0 (make-string 4096 0) 0))

(define (close-input-port port)
  (when (input-port-fd port) (%close (input-port-fd port))))

(define (close-port port)
  (if (input-port? port) (close-input-port port) (close-output-port port)))

(define (%input-or-stdin l) (if (pair? l) (car l) stdin))

;;; ---------------------------------------------------------------- Buffering

;; Read more bytes after those in the buffer, keeping what is unread. Return #f
;; at the end of the file.
(define (%refill! port)
  (if (not (input-port-fd port))
      #f
      (let ((buffer (input-port-buffer port)) (pos (input-port-pos port)))
        (let ((unread (- (input-port-end port) pos)) (size (string-length buffer)))
          ;; Slide to the start of the buffer; grow it if more than half is unread.
          (let ((new (if (> (* 2 unread) size) (make-string (* 2 size) 0) buffer)))
            (string-copy! new 0 buffer pos unread)
            (set-input-port-buffer! port new)
            (set-input-port-pos! port 0)
            (set-input-port-end! port unread)
            (set-input-port-line-start! port (- (input-port-line-start port) pos))
            (let ((n (%read (input-port-fd port) new unread (- (string-length new) unread))))
              (cond ((< n 0) (error "cannot read file:" (input-port-name port)))
                    ((= n 0) #f)
                    (else (set-input-port-end! port (+ unread n)) #t))))))))

;; The byte k positions ahead, or -1 at the end of the file.
(define (%peek port k)
  (let ((i (+ (input-port-pos port) k)))
    (cond ((< i (input-port-end port)) (byte-ref (input-port-buffer port) i))
          ((%refill! port) (%peek port k))
          (else -1))))

;; Consume a byte, which %peek has shown to exist.
(define (%skip! port)
  (let ((pos (input-port-pos port)))
    (set-input-port-pos! port (+ pos 1))
    (when (eq? (byte-ref (input-port-buffer port) pos) 10)
      (set-input-port-line! port (+ (input-port-line port) 1))
      (set-input-port-line-start! port (+ pos 1)))))

;; Consume and return the next k bytes, already seen by %peek. They must not
;; contain a newline, as we do not look at them.
(define (%take port k)
  (let ((pos (input-port-pos port)))
    (set-input-port-pos! port (+ pos k))
    (substring (input-port-buffer port) pos (+ pos k))))

(define (input-port-column port)        ; of the next byte, from 1
  (+ 1 (- (input-port-pos port) (input-port-line-start port))))

;;; ---------------------------------------------------------------- Reading

(define (peek-byte . port)
  (let ((b (%peek (%input-or-stdin port) 0)))
    (if (< b 0) (eof-object) b)))

(define (read-byte . port)
  (let ((port (%input-or-stdin port)))
    (let ((b (%peek port 0)))
      (if (< b 0) (eof-object) (begin (%skip! port) b)))))

(define (peek-char . port)
  (let ((port (%input-or-stdin port)))
    (if (< (%peek port 0) 0)
        (eof-object)
        (let ((size (%char-size port)))
          (%utf8-ref (input-port-buffer port) (input-port-pos port) size)))))

(define (read-char . port)
  (let ((port (%input-or-stdin port)))
    (let ((c (peek-char port)))
      (cond ((eof-object? c))
            ((eq? c #\newline) (%skip! port))
            (else (set-input-port-pos! port (+ (input-port-pos port) (%char-size port)))))
      c)))

;; Size in bytes of the next character, which exists.
(define (%char-size port)
  (if (< (%peek port 0) 128)
      1
      (begin
        (%peek port 3)                  ; get it whole in the buffer
        (let ((size (%utf8-size (input-port-buffer port) (input-port-pos port))))
          ;; A truncated character at the end of the file could be completed by
          ;; the garbage that follows in the buffer.
          (if (> (+ (input-port-pos port) size) (input-port-end port)) 1 size)))))

;; The next line without its newline, or eof.
(define (read-line . port)
  (let ((port (%input-or-stdin port)))
    (let loop ((k 0))
      (let ((b (%peek port k)))
        (cond ((eq? b 10)
               (let ((line (%take port k))) (%skip! port) line))
              ((>= b 0) (loop (+ k 1)))
              ((= k 0) (eof-object))
              (else (%take port k)))))))

;; All that remains, as a string.
(define (read-all . port)
  (let ((port (%input-or-stdin port)))
    (if (%refill! port)
        (read-all port)
        (%take port (- (input-port-end port) (input-port-pos port))))))

;;; ---------------------------------------------------------------- Whole files

(define (read-file path)
  (let ((port (open-input-file path)))
    (let ((s (read-all port)))
      (close-port port)
      s)))

(define (write-file path s)
  (let ((port (open-output-file path)))
    (write-string s port)
    (close-port port)))
