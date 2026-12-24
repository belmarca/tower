;;; site.scm -- a web site from a directory of Markdown files.
;;;
;;;     tower -s examples/site/site.scm -o site
;;;     ./site [-t TITLE] [-p PAGE.html] [-w] SOURCE TARGET
;;;
;;; Each .md file becomes a page, with a menu of all pages; other files are copied. Links
;;; between pages are checked, and those to nowhere reported: then the exit status is 1.
;;; -p: the page around the text, instead of page.html. {{title}} {{site}} {{menu}} {{content}} are replaced.
;;; -w: go on, and make the site again when a file changes.

(use "pages.scm")

(define standard-page (include-string "page.html"))

(define (usage) (write-string "usage: site [-t TITLE] [-p PAGE.html] [-w] SOURCE TARGET\n" stderr) (exit 64))

(define (watch source make)
  (define (state) (map (lambda (f) (cons f (file-time (path-join source f)))) (source-files source)))
  (let loop ((before #f))
    (let ((now (state)))
      (unless (equal? now before) (try make (lambda (c) (print (condition->string c)))))
      (sleep 0.5)
      (loop now))))

(define (main arguments)
  (let loop ((l arguments) (title "Documentation") (template #f) (again? #f))
    (match l
      (("-t" title . l) (loop l title template again?))
      (("-p" file . l) (loop l title (read-file file) again?))
      (("-w" . l) (loop l title template #t))
      ((source target)
       (define (make) (make-site source target title (or template standard-page)))
       (if again? (watch source make) (exit (if (= (make) 0) 0 1))))
      (_ (usage)))))
(main (command-line))
