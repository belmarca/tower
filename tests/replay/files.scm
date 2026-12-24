;; Files, directories and other programs, below the directory that is the argument. run.sh takes
;; it away before the replay, which must not look at it, change it, or run anything.
(define directory (car (command-line)))
(define (in name) (path-join directory name))
(define (error-of thunk) (condition->string (try thunk (lambda (c) c))))

(print "files: " (list-files directory))
(print "sizes: " (map (lambda (f) (file-size (in f))) (list-directory directory)) " changed: " (file-time (in "one")))
(print "contents: " (program-output "cat" (in "one") (in "two")))
(print "status: " (run-program "sh" "-c" "exit 3") " " (program-output "sh" "-c" "echo x; kill -9 $$"))
;; Several at a time, while another thread goes on
(define counter (spawn (lambda () (let loop ((n 0)) (if (< n 200000) (loop (+ n 1)) n)))))
(print "threads: " (parallel-map (lambda (n) (program-output "sh" "-c" (string-append "sleep 0.0" n "; echo " n "; date +%N"))) '("3" "1" "2")))
(print "counter: " (thread-join counter))
(make-directories (in "a/b"))
(rename-file (in "one") (in "a/b/three"))
(delete-file (in "two"))
(print "files: " (list-files directory) " " (file-exists? (in "one")) " " (file-type (in "a")))
(print (error-of (lambda () (delete-directory (in "a")))))
(print (error-of (lambda () (list-directory (in "nothing")))))
(print (error-of (lambda () (program-output "no-such-program"))))
(print "program: " (path-file (program-directory)))
