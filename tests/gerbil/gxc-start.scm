;; The main program of Gerbil's compiler as WebAssembly, which starts from a checkpoint (runtime/wasm/snapshot.mjs, built with --snapshot):
;; gxc-start.scm script argument ...   It runs the script as start.scm does, but what comes before the script, the expander and what a first
;; compilation reads, is saved and need not be done again.
(define start#main
  (lambda ignored
    (gerbil-load-expander!)
    (eval '(define-alias ##begin begin))   ; as in src/gerbil/boot/gerbil-boot.scm
    (let ((warm (get-environment-variable "TOWER_GXC_WARM")))        ; a script that compiles a little, for the checkpoint to have it done
      (if warm                           ; checkpoint or none, so what is written later is the same
          (with-exception-catcher (lambda (e) #f) (lambda () (load warm)))))       ; where it cannot write, it goes on without
    (##gc)                                 ; what is saved is what is alive
    (if (= (%gambit-checkpoint) 1) (start#restored!))
    (let ((line (command-line)))
      (load (cadr line)))))
;; Where the program goes on, the directory, the environment and the arguments are those of the new process
(define (start#restored!)
  (%gambit-restored!)
  (set-load-path!
   (let ((user (path-expand "lib" (gerbil-path))) (library (path-expand "lib" (gerbil-home)))
         (more (getenv "GERBIL_LOADPATH" #f)))
     (let ((usual (if (getenv "GERBIL_BUILD_PREFIX" #f) (list library) (list user library))))
       (if more
           (append (filter (lambda (x) (not (string=? x ""))) (string-split more #\:)) usual)
           usual)))))
