;; cpart.scm: a module of c.scm. Its static `helper' and its macro are its own.
(c-declare "static int helper(int x) { return x + 100; }")
(c-declare "static int same_one(void)\n{ return 7; }")
(define two (c-lambda (int) int "___return(helper(___arg1));"))
(define same2 (c-lambda () int "same_one"))
(define times2 (c-lambda (int) int "___return(2 * ___arg1);"))
