;;; r7rs-project.scm -- the project that a program belongs to: where else are libraries? See docs/PROJECTS.md.
;;;
;;; The file project.scm is looked for in the directory of the program, and in those above it. It contains
;;;
;;;     (project name (version "1.0.0") (uses (one (path "../one")) (other "github.com/ann/other" "1.2.0") ...))
;;;
;;; Then the program finds the libraries of the project in src/, and those of the projects it uses, directly or not,
;;; whose names start with the name of that project: (one a b) is in ../one/src/one/a/b.sld.
;;;
;;; Which version of a project? Of all that somebody asks for, the highest: Go's "minimal version selection" (Russ Cox,
;;; https://research.swtch.com/vgo-mvs). bin/tower fetches projects; here we only say which are missing.

;; The directory above, both with a slash at the end; or #f
(define (directory-above d)
  (cond ((equal? d "/") #f)
        ((or (equal? d "") (equal? d "../") (string-suffix? "/../" d)) (string-append d "../"))
        (else (let ((above (directory-of (substring d 0 (- (string-length d) 1))))) (if (equal? above "./") "" above)))))

(define (project-error file message form) (r7:raise (make-condition 'syntax (string-append file ": " message) (list (strip form)))))

;; "1.2.0" -> (1 2 0), or #f
(define (version-numbers s)
  (let* ((parts (string-split s #\.)) (numbers (map (lambda (p) (and (not (equal? p "")) (< (string-length p) 10) (every char-numeric? (string->list p)) (string->number p))) parts)))
    (and (= (length parts) 3) (every (lambda (n) n) numbers) (equal? (map number->string numbers) parts) numbers)))
(define (version<? a b)
  (let loop ((a (version-numbers a)) (b (version-numbers b)))
    (and (pair? a) (or (< (car a) (car b)) (and (= (car a) (car b)) (loop (cdr a) (cdr b)))))))

;; Is this the address of a git repository, that is safe as a path and as an argument? host.name/path, ssh://... or file:///...
(define (repository? s)
  (and (every (lambda (c) (or (char-alphabetic? c) (char-numeric? c) (memv c (string->list "._~/:@-")))) (string->list s))
       (not (string-search s ".."))
       (not (string-suffix? "/" s))
       (let ((rest (cond ((string-prefix? "ssh://" s) (substring s 6 (string-length s)))
                         ((string-prefix? "file:///" s) (substring s 7 (string-length s)))
                         ((string-search s ":") "")
                         (else s))))
         (and (string-index rest #\/) (not (string-prefix? "-" rest)) (not (string-prefix? "//" rest))
              (or (string-prefix? "file:" s) (not (string-prefix? "/" rest)))))))

;; It is a directory in vendor/, and a word in what `report-project' prints.
(define (project-name? x)
  (and (symbol? x)
       (let ((l (string->list (symbol-name x))))
         (and (pair? l) (char-alphabetic? (car l)) (every (lambda (c) (or (char-alphabetic? c) (char-numeric? c) (eqv? c #\-))) l)))))

;; What a project uses: a name, and a directory, or #f and then a repository and a version
(define-record use name directory repository version)
(define-record project name version uses)

;; The project in this directory, or #f. Another file of this name is none.
(define (read-project directory)
  (let* ((file (string-append directory "project.scm"))
         (forms (if (r7:file-exists? (utf8->text file)) (read-source-file file #f) '()))
         (x (if (pair? forms) (strip (car forms)) #f)))
    (define (check ok? message form) (if (not ok?) (project-error file message form)))
    (define (read-use u)
      (check (and (list? u) (pair? u)) "expected (name ...):" u)
      (check (project-name? (car u)) "the name of a project has letters, digits and -:" (car u))
      (cond ((and (= (length u) 2) (list? (cadr u)) (= (length (cadr u)) 2) (eq? (car (cadr u)) 'path) (text? (cadr (cadr u))))
             (let ((path (string-append (text->utf8 (cadr (cadr u))) "/")))
               (make-use (car u) (simple-path (if (string-prefix? "/" path) path (string-append directory path))) #f #f)))
            ((and (= (length u) 3) (text? (cadr u)) (text? (caddr u)))
             (let ((repository (text->utf8 (cadr u))) (version (text->utf8 (caddr u))))
               (check (repository? repository) "not the address of a repository, like \"github.com/ann/json\":" u)
               (check (version-numbers version) "not a version, like \"1.2.0\":" u)
               (make-use (car u) #f repository version)))
            (else (check #f "expected (name (path \"directory\")) or (name \"repository\" \"version\"):" u))))
    (if (and (pair? x) (eq? (car x) 'project))
        (let ((uses '()) (version #f))
          (check (and (list? x) (>= (length x) 2) (symbol? (cadr x))) "expected (project name part ...):" x)
          (check (project-name? (cadr x)) "the name of a project has letters, digits and -:" (cadr x))
          (check (null? (cdr forms)) "there is something after the project:" (if (pair? (cdr forms)) (cadr forms) #f))
          (for-each (lambda (part)
                      (check (and (pair? part) (list? part) (memq (car part) '(version uses))) "no such part of a project:" part)
                      (cond ((eq? (car part) 'uses) (set! uses (append uses (map read-use (cdr part)))))
                            (else
                             (check (and (= (length part) 2) (text? (cadr part)) (version-numbers (text->utf8 (cadr part)))) "not a version, like \"1.2.0\":" part)
                             (set! version (text->utf8 (cadr part))))))
                    (cddr x))
          (make-project (cadr x) version uses))
        #f)))

;; a/b/../c/ is a/c/, so that a file has one name.
(define (simple-path path)
  (let loop ((in (string-split path #\/)) (out '()))
    (cond ((null? (cdr in)) (string-append (if (string-prefix? "/" path) "/" "") (apply string-append (map (lambda (x) (string-append x "/")) (reverse out)))))
          ((member (car in) '("" ".")) (loop (cdr in) out))
          ((and (equal? (car in) "..") (pair? out) (not (equal? (car out) ".."))) (loop (cdr in) (cdr out)))
          (else (loop (cdr in) (cons (car in) out))))))

;; ---- Where projects of others are

;; bin/tower puts version 1.2.0 of github.com/ann/json in github.com/ann/json@1.2.0/ here, and next to it, in ...@1.2.0.hash, its hash.
(define (fetched-projects)
  (string-append (setting "TOWER_PROJECTS" (string-append (setting "XDG_CACHE_HOME" (string-append (setting "HOME" "") "/.cache")) "/tower/projects")) "/"))
(define (fetched-place u version)
  (let ((r (use-repository u)))
    (string-append (fetched-projects)
                   (cond ((string-prefix? "ssh://" r) (string-append "ssh/" (substring r 6 (string-length r))))
                         ((string-prefix? "file:///" r) (string-append "file/" (substring r 8 (string-length r))))
                         (else r))
                   "@" version "/")))
;; The lines of a file, as lists of words
(define (file-words file)
  (if (r7:file-exists? (utf8->text file))
      (filter pair? (map (lambda (line) (filter (lambda (w) (not (equal? w ""))) (string-split line #\space))) (string-split (read-file file) #\newline)))
      '()))

;; ---- All that a project uses

;; The result is ((use version directory) ...), the last ones to be found first. Of what is not there, missing! gets the use, version and
;; directory. each! gets them for every version that somebody asks for. vendor?: does a directory vendor/ count?
(define (all-uses d root vendor? missing! each!)
  (define file (string-append d "project.scm"))
  (define vendored (if vendor? (file-words (string-append d "vendor/versions")) '()))     ; (name repository version) ...
  (define seen (make-table))
  (define (place-of u user)                                                             ; (version directory)
    (let ((v (assoc (symbol-name (use-name u)) vendored)))
      (cond ((null? vendored) (list (use-version u) (fetched-place u (use-version u))))
            ((and v (equal? (cadr v) (use-repository u)) (not (version<? (caddr v) (use-version u))))
             (list (caddr v) (string-append d "vendor/" (car v) "/")))
            (else (project-error user "vendor/ does not have this; `tower vendor' makes it anew:" (use-name u))))))
  (define (read-used u place user)
    (let ((p (read-project place)))
      (if (not p) (project-error user (string-append "there is no project in " place ":") (use-name u)))
      (if (not (eq? (project-name p) (use-name u)))
          (project-error user (string-append "the project in " place " has another name than here, " (symbol-name (project-name p)) ":") (use-name u)))
      p))
  (define (queue uses user) (map (lambda (u) (cons u user)) uses))
  (let visit ((chosen '()) (todo (queue (project-uses root) file)))
    (if (null? todo)
        chosen
        (let* ((u (car (car todo))) (user (cdr (car todo))) (todo (cdr todo)) (name (use-name u))
               (old (find (lambda (c) (eq? (use-name (car c)) name)) chosen)))
          (define (two what-a what-b) (project-error user (string-append "two projects have this name, " what-a " and " what-b ":") name))
          (cond
           ((eq? name (project-name root)) (project-error user "a project cannot use itself:" name))
           ((use-directory u)
            (if (string-prefix? (fetched-projects) user) (project-error user "a project that was fetched cannot use another by its path:" name))
            (cond ((not old)
                   (visit (cons (list u #f (use-directory u)) chosen)
                          (append todo (queue (project-uses (read-used u (use-directory u) user)) (string-append (use-directory u) "project.scm")))))
                  ((equal? (caddr old) (use-directory u)) (visit chosen todo))
                  (else (two (caddr old) (use-directory u)))))
           ((and old (use-directory (car old))) (visit chosen todo))      ; the path counts: to work on a project together with one that uses it
           ((and old (not (equal? (use-repository (car old)) (use-repository u)))) (two (use-repository (car old)) (use-repository u)))
           ((and old (not (= (car (version-numbers (use-version u))) (car (version-numbers (cadr old))))))
            (two (string-append "version " (cadr old)) (string-append (use-version u) ", which need not be compatible")))
           (else
            (let* ((at (place-of u user)) (version (car at)) (place (cadr at)) (key (string-append (use-repository u) "@" version)))
              (define next (if (and old (not (version<? (cadr old) version))) chosen (cons (list u version place) (filter (lambda (c) (not (eq? c old))) chosen))))
              (cond ((table-has? seen key) (visit next todo))
                    (else
                     (table-set! seen key #t)
                     (each! u version place)
                     (cond ((r7:file-exists? (utf8->text (string-append place "project.scm")))
                            (visit next (append todo (queue (project-uses (read-used u place user)) (string-append place "project.scm")))))
                           (else (missing! u version place user) (visit next todo))))))))))))

;; ((#f . "src/") (other . "../other/src/") ...): #f may have libraries of any name
(define (find-project directory)
  (let climb ((d (simple-path directory)) (left 30))
    (let ((project (if (and d (> left 0)) (read-project d) #f)))
      (cond (project
             (let ((sums (file-words (string-append d "project.sums"))) (vendored? (r7:file-exists? (utf8->text (string-append d "vendor/versions")))))
               (define (not-there u version user)
                 (project-error user (string-append "version " version " is not here yet, `tower fetch' gets it:") (use-name u)))
               (define (check-hash u version place)
                 (if (not vendored?)
                     (let ((hash (file-words (string-append (substring place 0 (- (string-length place) 1)) ".hash")))
                           (expected (find (lambda (l) (and (= (length l) 3) (equal? (car l) (use-repository u)) (equal? (cadr l) version))) sums)))
                       (if (or (not expected) (null? hash)) (not-there u version (string-append d "project.scm")))
                       (if (not (equal? (caddr expected) (car (car hash))))
                           (project-error (string-append d "project.sums") (string-append "version " version " is not what it was, its hash is another one:") (use-name u))))))
               (cons (cons #f (string-append d "src/"))
                     (map (lambda (c) (cons (use-name (car c)) (string-append (caddr c) "src/")))
                          (reverse (all-uses d project #t (lambda (u version place user) (not-there u version user)) check-hash))))))
            ((and d (> left 0)) (climb (directory-above d) (- left 1)))
            (else '())))))

;; For bin/tower: which versions are missing? If none, which are used, and which has anybody asked for? Paths come last, as they may have spaces.
(define (report-project directory ignored)
  (or-exit r7:report
    (lambda ()
      (let* ((d (simple-path directory)) (root (read-project d)) (missing? #f) (asked '()))
        (define (line kind u version place)
          (write-string* (list kind " " (symbol-name (use-name u)) " " (use-repository u) " " version " " (substring place 0 (- (string-length place) 1)) "\n")))
        (let ((uses (all-uses d root #f
                              (lambda (u version place user) (set! missing? #t) (line "missing" u version place))
                              (lambda (u version place) (set! asked (cons (list u version place) asked))))))
          (when (not missing?)
            (for-each (lambda (c)
                        (if (cadr c) (line "use" (car c) (cadr c) (caddr c)) (write-string* (list "path " (symbol-name (use-name (car c))) "\n"))))
                      uses)
            (for-each (lambda (c) (line "asked" (car c) (cadr c) (caddr c))) asked)
            (write-string* (list "project " (symbol-name (project-name root)) " " (or (project-version root) "none") "\n"))))))))
(define (write-string* l) (for-each (lambda (s) (write-string s stdout)) l))
