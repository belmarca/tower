;;; pages.scm -- from files to files: titles, links, menus.

(export make-site source-files)

(use "markdown.scm")

(define-record page file title document)         ; file: relative to the source

(define (find-title file document)
  (let ((first (find (lambda (h) (= (heading-level h) 1)) (document-headings document))))
    (if first (heading-html first) (escape-html (without-extension file)))))
(define (without-extension file) (substring file 0 (- (string-length file) 3)))
(define (markdown? file) (string-suffix? ".md" file))

;; ---- Links -------------------------------------------------------------------------------

(define (external? address) (or (string-search address ":") (string-prefix? "/" address)))
(define (split-address address k)                ; (k file anchor), without the #
  (let ((i (string-index address #\#)))
    (if i (k (substring address 0 i) (substring address (+ i 1) (string-length address))) (k address ""))))

;; README.md is the page index.html
(define (target-file file)
  (cond ((not (markdown? file)) file)
        ((member file '("README.md" "index.md")) "index.html")
        (else (string-append (without-extension file) ".html"))))

(define (target-address from)
  (lambda (address)
    (if (external? address) address
        (split-address address
          (lambda (file anchor)
            (string-append (if (string=? file "") "" (relative (target-file (resolve from file)) from))
                           (if (string=? anchor "") "" "#") anchor))))))

;; What a link in the file `from' means, relative to the source: "a/b.md", "../c.md" -> "c.md"
(define (resolve from address)
  (let loop ((parts (string-split (path-join (path-directory from) address) #\/)) (kept '()))
    (cond ((null? parts) (string-join (reverse kept) "/"))
          ((member (car parts) '("." "")) (loop (cdr parts) kept))
          ((and (string=? (car parts) "..") (pair? kept) (not (string=? (car kept) ".."))) (loop (cdr parts) (cdr kept)))
          (else (loop (cdr parts) (cons (car parts) kept))))))
(define (relative file from)                     ; the way back up, then down
  (string-append* (append (map (lambda (d) "../") (cdr (string-split from #\/))) (list file))))

;; Print the links of a page that lead nowhere; how many?
(define (check-links page files anchors)         ; tables: file -> #t; "file#id" -> #t
  (define (good? address)
    (or (external? address)
        (split-address address
          (lambda (file anchor)
            (let ((file (if (string=? file "") (page-file page) (resolve (page-file page) file))))
              (and (or (table-has? files file) (string-prefix? "../" file))      ; not ours to judge
                   (or (string=? anchor "") (not (markdown? file)) (string-prefix? "../" file)
                       (table-has? anchors (string-append file "#" anchor)))))))))
  (let ((bad (remove good? (document-links (page-document page)))))
    (for-each (lambda (address) (print (page-file page) ": link to nowhere: " address)) bad)
    (length bad)))

;; ---- Pages -------------------------------------------------------------------------------

(define (menu pages current)
  (define (link address html) (string-append "<a href=\"" (escape-html address) "\">" html "</a>"))
  (define (entry p)
    (if (eq? p current)
        (string-append "<li><b>" (page-title p) "</b>" (contents p) "</li>\n")
        (string-append "<li>" (link (relative (target-file (page-file p)) (page-file current)) (page-title p)) "</li>\n")))
  (define (contents p)
    (let ((sections (filter (lambda (h) (= (heading-level h) 2)) (document-headings (page-document p)))))
      (string-append "<ul>" (string-append* (map (lambda (h) (string-append "<li>" (link (string-append "#" (heading-id h)) (heading-html h)) "</li>")) sections)) "</ul>")))
  (string-append "<ul>\n" (string-append* (map entry pages)) "</ul>"))

;; Replace each {{name}} in a text by what the alist says.
(define (fill-in template values)
  (define (rest s i) (substring s i (string-length s)))
  (let loop ((s template) (done '()))
    (let* ((start (string-search s "{{")) (end (and start (string-search s "}}" start))))
      (if (not end) (string-append* (reverse (cons s done)))
          (let ((name (substring s (+ start 2) end)))
            (loop (rest s (+ end 2))
                  (cons (cdr (or (assoc name values) (error "what is this in the template?" name)))
                        (cons (substring s 0 start) done))))))))

(define (read-page source file)
  (let ((document (render-markdown (read-file (path-join source file)) (target-address file))))
    (make-page file (find-title file document) document)))

(define (index-first pages)
  (define (index? p) (string=? (target-file (page-file p)) "index.html"))
  (append (filter index? pages) (remove index? pages)))

;; Names starting with a dot are not for us.
(define (source-files source)
  (list-files source (lambda (path) (not (string-prefix? "." (path-file path))))))

;; Returns the number of bad links.
(define (make-site source target title template)
  (let* ((files (source-files source)) (all (make-table)) (anchors (make-table))
         (pages (index-first (parallel-map (lambda (f) (read-page source f)) (filter markdown? files)))))
    (define (output file text)
      (let ((path (path-join target file)))
        (make-directories (path-directory path))
        (write-file path text)))
    (define (write-page p)
      (output (target-file (page-file p))
              (fill-in template (list (cons "title" (page-title p)) (cons "site" (escape-html title)) (cons "menu" (menu pages p))
                                      (cons "content" (document-html (page-document p)))))))
    (for-each (lambda (f) (table-set! all f #t)) files)
    (for-each (lambda (p)
                (for-each (lambda (h) (table-set! anchors (string-append (page-file p) "#" (heading-id h)) #t))
                          (document-headings (page-document p))))
              pages)
    (parallel-map write-page pages)
    (parallel-map (lambda (f) (output f (read-file (path-join source f)))) (remove markdown? files))
    (let ((bad (apply + (map (lambda (p) (check-links p all anchors)) pages))))
      (print (length pages) " pages, " (- (length files) (length pages)) " other files, " bad " bad links")
      bad)))
