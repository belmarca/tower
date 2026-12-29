;;; collector.scm -- the garbage collector for WebAssembly, on words (docs/LOWLEVEL.md).
;;;
;;; It copies: what can be reached goes from one space to another, and what remains is garbage. This is the algorithm of Cheney (1970):
;;; the objects that have been copied are also the queue of those still to be looked at. src/wasm-runtime.scm has the rest: where the
;;; spaces are, how large, and what the roots are. The compiler loads this file only for WebAssembly.
;;;
;;; An object that has been moved leaves its new address in its first word: p << 8 | #x65. No value and no header looks like that.

;; Words of an object behind its header. Strings count bytes.
(define-primitive (%words-behind (header word)) word
  (let ((n (unsigned-shift-right header 16)))
    (if (= (bitwise-and header #x1F00) #x1000) (unsigned-shift-right (+ n 7) 3) n)))

;; Look at the words from address `at' to `end': copy what they point to, if it is between from and from-end, to `free', and make them
;; point there. Returns the new `free'. If end is 0, go on until there is nothing new: `at' then is in the space that we copy to.
(define-primitive (%copy-reachable! (at word) (end word) (free word) (from word) (from-end word)) word
  (let loop ((at at) (free free))
    (if (>= at (if (= end 0) free end)) free
        (let* ((w (load at)) (tag (bitwise-and w 7)))
          (cond
           ((or (= tag 1) (= tag 2))
            (let ((p (- w tag)))
              (if (and (<= from p) (< p from-end))
                  (let ((first (load p)))
                    (cond
                     ((= (bitwise-and first 255) #x65)
                      (store! at (+ (unsigned-shift-right first 8) tag))
                      (loop (+ at 8) free))
                     (else
                      (let ((bytes (if (= tag 1) 16 (shift-left (+ (%words-behind first) 1) 3))))
                        (if (= bytes 16)
                            (begin (store! free first) (store! (+ free 8) (load (+ p 8))))
                            (copy-bytes! free p bytes))
                        (store! p (+ (shift-left free 8) #x65))
                        (store! at (+ free tag))
                        (loop (+ at 8) (+ free bytes))))))
                  (loop (+ at 8) free))))
           ;; The header of an object with raw data: nothing in it is a value. Other headers need no care.
           ((= (bitwise-and w #x10FF) #x100D) (loop (+ at (shift-left (+ (%words-behind w) 1) 3)) free))
           (else (loop (+ at 8) free)))))))

;; The values of all symbols in the table. Symbols themselves do not move.
(define-primitive (%copy-symbol-values! (table word) (slots word) (free word) (from word) (from-end word)) word
  (let loop ((i 0) (free free))
    (if (= i slots) free
        (let ((s (load (+ table (shift-left i 3)))))
          (loop (+ i 1) (if (= s 0) free (%copy-reachable! (+ s 6) (+ s 14) free from from-end)))))))
