;; The same, but it is a module that finds them.
(use "finder.scm")
(print (find "%test-unused") " " (eq? (find "%test-table") (test-table)) " " (find "%test-sum"))
