;;; known-texts.scm: each text of gambit-known.scm, run as we do it and as JavaScript runs it, with the same arguments: the answers, or both an error,
;;; must be the same. In WebAssembly, by tests/gerbil/known-texts.sh.
(define asked 0)
(define failed 0)
(define (answer thunk)
  (with-exception-catcher (lambda (e) 'error) thunk))
(define (same? a b) (and (equal? a b) (eqv? (flonum? a) (flonum? b)) (or (not (flonum? a)) (eqv? (/ 1. a) (/ 1. b)) (not (= a a)))))
(define (check what ours theirs)
  (set! asked (+ asked 1))
  (let ((a (answer ours)) (b (answer theirs)))
    (if (not (same? a b)) (begin (set! failed (+ failed 1)) (write (list 'DIFFERENT what a b)) (newline)))))

(define-macro (same text . arguments)
  `(check (list ,text ,@arguments) (lambda () (##inline-host-expression ,text ,@arguments)) (lambda () (js-inline-expression ,text ,@arguments))))
;; a statement changes the first argument, a bytevector: each way has its own, and they are compared
(define-macro (same-bytes text size . arguments)
  `(let ((a (make-u8vector ,size 7)) (b (make-u8vector ,size 7)))
     (check (list ,text ,size ,@arguments)
            (lambda () (##inline-host-statement ,text a ,@arguments) (u8vector->list a))
            (lambda () (js-inline-statement ,text b ,@arguments) (u8vector->list b)))))

(define numbers (list 0. -0. 1. -1. 1.5 0.1 3.141592653589793 1e38 3.4028235e38 3.4028236e38 1e39 -1e39 1e-45 1.4e-45 7e-46 1e-40 1.000000059604645 16777217. 1e308 5e-324 +inf.0 -inf.0 +nan.0
                      (- +nan.0) 0 1 -1 123456789 2147483647 -2147483648 2147483648 1000000000000000000000 1/2 'x "1"))
(define offsets (list 0 1 3 5 8 11 12 13 15 16 17 -1 4294967296 100000000000000000000 1.0 1.5 'x))

(define-macro (floats get set)
  `(let ((v (make-u8vector 16 0)))
     (for-each (lambda (x)
                 (for-each (lambda (k) (same-bytes ,set 16 k x)
                             (let ((w (make-u8vector 16 0))) (answer (lambda () (js-inline-statement ,set w k x))) (same ,get w k)))
                           '(0 1 3 8 12)))
               numbers)
     (for-each (lambda (k) (same ,get v k) (same-bytes ,set 16 k 1.5)) offsets)
     (same ,get "text" 0) (same ,get '#(1 2) 0) (same ,get v "0")
     ;; bytes that no number of ours writes: a NaN with sign and payload
     (for-each (lambda (b) (same ,get b 0))
               (list (u8vector 1 0 0 0 0 0 240 255) (u8vector 255 255 255 255 255 255 255 255) (u8vector 1 0 128 255 0 0 0 0) (u8vector 1 0 0 0 0 0 0 0)))
     ;; a long bytevector, which JavaScript gets in place
     (let ((long (make-u8vector 5000 3)))
       (same ,get long 4000) (same ,get long 4992) (same ,get long 4993)
       (##inline-host-statement ,set long 4991 -2.5) (same ,get long 4991))))

(floats "new @Flonum@(new DataView(@1@.@elems@.buffer, @1@.@elems@.byteOffset).getFloat32(@scm2host@(@2@), true))"
        "new DataView(@1@.@elems@.buffer, @1@.@elems@.byteOffset).setFloat32(@scm2host@(@2@), @scm2host@(@3@), true);")
(floats "new @Flonum@(new DataView(@1@.@elems@.buffer, @1@.@elems@.byteOffset).getFloat64(@scm2host@(@2@), true))"
        "new DataView(@1@.@elems@.buffer, @1@.@elems@.byteOffset).setFloat64(@scm2host@(@2@), @scm2host@(@3@), true);")

(define integers (list 0 1 2 255 256 18652613 536870911 536870912 2147483647 -1 -2147483648 123456789 2147483648 4294967296 1.5 'x))
(for-each (lambda (h) (for-each (lambda (b) (same "@host2scm@(Math.imul(@scm2host@(@1@) ^ @scm2host@(@2@), 16777619) & 0x1fffffff)" h b)) integers)) integers)

(for-each (lambda (s)
            (same "((table, name) => Object.hasOwn(table, name) ? table[name] : false)(@symbol_table@, @scm2host@(@1@))" s)
            (same "((table, name) => Object.hasOwn(table, name) ? table[name] : false)(@keyword_table@, @scm2host@(@1@))" s))
          (list "car" "" "a name that nobody has used" "λ €" "toString" "__proto__" "constructor" 5 'x #f))

(define bytes (list (u8vector) (u8vector 0) (u8vector 1) (u8vector 1 2 3) (u8vector 1 2 4) (u8vector 255 128 0) (u8vector 0 128 255) (make-u8vector 3000 1) (make-u8vector 3000 2) "abc" '#(1) #f))
(for-each (lambda (a) (for-each (lambda (b) (same "((a, b) => @host2scm@(a.length === b.length ? a.reduce((r, x, i) => r | x ^ b[i], 0) : 1))(@1@.@elems@, @2@.@elems@)" a b)) bytes)) bytes)

(define foreign (##inline-host-expression "@host2foreign@({ compress: 1, mode: 2, x: 3 })"))
(for-each (lambda (x)
            (same "@host2scm@(@1@ instanceof @Foreign@ && @foreign2host@(@1@)?.compress !== undefined)" x)
            (same "@host2scm@(@1@ instanceof @Foreign@ && @foreign2host@(@1@)?.mode !== undefined)" x)
            (same "@host2scm@(@1@ instanceof @Foreign@ && @foreign2host@(@1@)?.[@scm2host@(@2@)] !== undefined)" x "x")
            (same "@host2scm@(@1@ instanceof @Foreign@ && @foreign2host@(@1@)?.[@scm2host@(@2@)] !== undefined)" x "y"))
          (list foreign 1 1.5 "compress" 'mode #f #t '() '(1) (u8vector 1) (vector) car (lambda (x) x) (##inline-host-expression "@host2foreign@({})")))

(for-each (lambda (v) (same "@host2scm@(@1@.@elems@[0] | @1@.@elems@[1] << 8 | @1@.@elems@[2] << 16 | @1@.@elems@[3] << 24)" v))
          (list (u8vector 0 0 0 0) (u8vector 1 2 3 4) (u8vector 255 255 255 31) (u8vector 0 0 0 32) (u8vector 255 255 255 127) (u8vector 0 0 0 128) (u8vector 255 255 255 255)
                (u8vector 0 0 0 224) (u8vector 255 255 255 223) (u8vector 1 2) (u8vector) (make-u8vector 8 5) 5 "abcd"))

(write (list 'known-texts asked 'asked failed 'different)) (newline)
