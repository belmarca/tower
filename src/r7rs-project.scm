;;; r7rs-project.scm -- the project that a program belongs to: where else are libraries? See docs/PROJECTS.md.
;;;
;;; The file project.scm is looked for in the directory of the program, and in those above it. It contains
;;;
;;;     (project name (version "1.0") (uses (other (path "../other")) ...))
;;;
;;; Then the program finds the libraries of the project in src/, and those of the projects it uses, directly or not,
;;; whose names start with the name of that project: (other a b) is in ../other/src/other/a/b.sld.

;; The directory above, both with a slash at the end; or #f
(define (directory-above d)
  (cond ((equal? d "/") #f)
        ((or (equal? d "") (equal? d "../") (string-suffix? "/../" d)) (string-append d "../"))
        (else (let ((above (directory-of (substring d 0 (- (string-length d) 1))))) (if (equal? above "./") "" above)))))

(define (project-error file message form) (r7:raise (make-condition 'syntax (string-append file ": " message) (list (strip form)))))

;; The name and the used projects ((name . directory) ...) of the project in this directory, or #f. Another file of this name is none.
(define (read-project directory)
  (let* ((file (string-append directory "project.scm"))
         (forms (if (r7:file-exists? (utf8->text file)) (read-source-file file #f) '()))
         (x (if (pair? forms) (strip (car forms)) #f)))
    (define (check ok? message form) (if (not ok?) (project-error file message form)))
    (define (use u)
      (check (and (list? u) (= (length u) 2) (symbol? (car u)) (pair? (cadr u)) (eq? (car (cadr u)) 'path)
                  (= (length (cadr u)) 2) (text? (cadr (cadr u))))
             "expected (name (path \"directory\")):" u)
      (let ((path (string-append (text->utf8 (cadr (cadr u))) "/")))
        (cons (car u) (simple-path (if (string-prefix? "/" path) path (string-append directory path))))))
    (if (and (pair? x) (eq? (car x) 'project))
        (let ((uses '()))
          (check (and (list? x) (>= (length x) 2) (symbol? (cadr x))) "expected (project name part ...):" x)
          (check (null? (cdr forms)) "there is something after the project:" (if (pair? (cdr forms)) (cadr forms) #f))
          (for-each (lambda (part)
                      (check (and (pair? part) (list? part) (memq (car part) '(version uses))) "no such part of a project:" part)
                      (if (eq? (car part) 'uses) (set! uses (append uses (map use (cdr part))))))
                    (cddr x))
          (cons (cadr x) uses))
        #f)))

;; a/b/../c/ is a/c/, so that a file has one name.
(define (simple-path path)
  (let loop ((in (string-split path #\/)) (out '()))
    (cond ((null? (cdr in)) (string-append (if (string-prefix? "/" path) "/" "") (apply string-append (map (lambda (x) (string-append x "/")) (reverse out)))))
          ((member (car in) '("" ".")) (loop (cdr in) out))
          ((and (equal? (car in) "..") (pair? out) (not (equal? (car out) ".."))) (loop (cdr in) (cdr out)))
          (else (loop (cdr in) (cons (car in) out))))))

;; ((#f . "src/") (other . "../other/src/") ...): #f may have libraries of any name
(define (find-project directory)
  (let climb ((d (simple-path directory)) (left 30))
    (let ((project (if (and d (> left 0)) (read-project d) #f)))
      (cond (project
             (let visit ((found (list (cons #f d))) (todo (cdr project)) (user (string-append d "project.scm")))
               (cond ((null? todo) (map (lambda (p) (cons (car p) (string-append (cdr p) "src/"))) (reverse found)))
                     ((assq (car (car todo)) found)
                      => (lambda (p)
                           (if (not (equal? (cdr p) (cdr (car todo))))
                               (project-error user (string-append "two projects have this name, in " (cdr p) " and " (cdr (car todo)) ":") (car (car todo))))
                           (visit found (cdr todo) user)))
                     (else
                      (let* ((name (car (car todo))) (place (cdr (car todo))) (used (read-project place)))
                        (if (not used) (project-error user (string-append "there is no project in " place ":") name))
                        (if (not (eq? (car used) name))
                            (project-error user (string-append "the project in " place " has another name than here, " (symbol-name (car used)) ":") name))
                        (visit (cons (car todo) found) (append (cdr todo) (cdr used)) user))))))
            ((and d (> left 0)) (climb (directory-above d) (- left 1)))
            (else '())))))
