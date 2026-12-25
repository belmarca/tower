;; Exports a macro with the name of a procedure of the library.
(export max)
(define-macro (max a b) `(vector (quote maximum) ,a ,b))
