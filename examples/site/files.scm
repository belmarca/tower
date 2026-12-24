;;; files.scm -- what the library does not have: directories, times.

(export list-files file-time make-directories! path-join directory-of)

(host-declare (c "#include <dirent.h>" "#include <errno.h>" "#include <string.h>" "#include <sys/stat.h>"))

(define-host-type directory (c "DIR *") (release (c "closedir")))
(define-host (open-directory (path string)) (maybe directory) (c "opendir"))
(define-host (next-entry (d directory)) (maybe string)
  (c "struct dirent *e = readdir(d);"
     "return e ? e->d_name : NULL;"))

;; Seconds since 1970 of the last change, or #f if there is no such file.
(define (file-time path) (let ((t (modified path))) (if (< t 0.) #f t)))
(define-host (modified (path string)) double
  (c "struct stat s;"
     "return stat(path, &s) ? -1 : s.st_mtim.tv_sec + s.st_mtim.tv_nsec * 1e-9;"))

;; An error message, or #f
(define-host (make-directory (path string)) (maybe string)
  (c "return mkdir(path, 0777) && errno != EEXIST ? strerror(errno) : NULL;"))

(define (make-directories! path)
  (unless (or (string=? path "") (file-time path))
    (make-directories! (directory-of path))
    (let ((message (make-directory path)))
      (if message (error (string-append "cannot make the directory " path ":") message)))))

;; "a/b/c" -> "a/b", "c" -> "", "/a" -> ""
(define (directory-of path)
  (let loop ((i (- (string-length path) 1)))
    (cond ((<= i 0) "")
          ((char=? (string-ref path i) #\/) (substring path 0 i))
          (else (loop (- i 1))))))
(define (path-join directory file)
  (if (or (string=? directory "") (string-prefix? "/" file)) file (string-append directory "/" file)))

;; All files below a directory, sorted, relative to it. Names starting with a dot are left out.
(define (list-files root)
  (define (walk below)
    (let ((d (open-directory (if (string=? below "") root (path-join root below)))))
      (cond (d (let ((names (entries d)))
                 (host-release! d)
                 (append-map (lambda (n) (walk (path-join below n))) (sort names string<?))))
            ((string=? below "") (error "cannot read the directory" root))
            (else (list below)))))
  (walk ""))
(define (entries d)
  (let loop ((names '()))
    (let ((name (next-entry d)))
      (cond ((not name) names)
            ((string-prefix? "." name) (loop names))
            (else (loop (cons name names)))))))
