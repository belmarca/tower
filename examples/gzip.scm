;;; gzip.scm -- compress the standard input with zlib: state kept by C,
;;; buffers, constants.
;;;
;;;     bin/tower --core examples/gzip.scm -o gz && ./gz < file | gunzip

(host-declare (c "#include <string.h>" "#include <zlib.h>"))
(host-link (c "-lz"))

(define-host-constant Z_OK int (c "Z_OK"))
(define-host-constant Z_FINISH int (c "Z_FINISH"))
(define-host-constant Z_NO_FLUSH int (c "Z_NO_FLUSH"))

;; The stream has a pointer to the input, which must not move or go away between
;; two calls. So it is allocated by C, together with a place for the input.
(host-declare (c "struct deflater { z_stream z; unsigned char input[65536]; };"
                 "static void end_deflater(struct deflater *d) { deflateEnd(&d->z); free(d); }"))
(define-host-type deflater (c "struct deflater *") (release (c "end_deflater")))

(define-host (new-deflater (level int)) deflater
  (c "struct deflater *d = calloc(1, sizeof *d);"
     "if (d && deflateInit2(&d->z, level, Z_DEFLATED, 15 + 16, 8, Z_DEFAULT_STRATEGY) != Z_OK) { free(d); d = NULL; }"
     "return d;"))

(define-host (set-input! (d deflater) (data bytes) (count size)) void
  (c "memcpy(d->input, data, count); d->z.next_in = d->input; d->z.avail_in = count;"))

;; Returns how many bytes of `to` it has filled.
(define-host (deflate! (d deflater) (to buffer) (flush int)) (list (status int) (count size))
  (c "d->z.next_out = to; d->z.avail_out = to_length;"
     "*status = deflate(&d->z, flush);"
     "*count = to_length - d->z.avail_out;"))

(define (compress d input)
  (let ((from (make-string 65536 0)) (to (make-string 65536 0)))
    (define (write-output flush)
      (let ((count (cadr (deflate! d to flush))))
        (write-string (substring to 0 count))
        (if (= count (string-length to)) (write-output flush))))     ; there may be more
    (let loop ()
      (let ((n (read-bytes! input from)))
        (set-input! d from n)
        (write-output (if (= n 0) Z_FINISH Z_NO_FLUSH))
        (if (> n 0) (loop))))))

(define (read-bytes! port to)
  (let loop ((i 0))
    (if (= i (string-length to)) i
        (let ((b (read-byte port)))
          (if (eof-object? b) i (begin (byte-set! to i b) (loop (+ i 1))))))))

(compress (new-deflater 6) stdin)
