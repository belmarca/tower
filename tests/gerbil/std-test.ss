;; One test of Gerbil's library, for std-test.py: runs the suites that $STD/$TEST.ss exports, as gerbil/js/test/std.mjs of Gerbil does. Status 0: all passed; 3: it has none.
(import :gerbil/expander)
(current-compilation-target (string->symbol (getenv "TARGET" "C")))
(def test (getenv "TEST"))
(def file (string-append (getenv "STD") "/" test ".ss"))
(def exports
  (filter-map (lambda (x) (and (module-export? x) (module-export-name x)))
              (module-context-export (import-module file))))
(def (named? s) (and (symbol? s) (string-suffix? "test" (symbol->string s))))
(def suites (filter named? exports))
(def (or-void name) (if (memq name exports) name 'void))
(def setup (or-void 'test-setup!))
(def cleanup (or-void 'test-cleanup!))
(when (null? suites) (exit 3))
(def ok?
  (eval `(begin
     (import :std/test :std/test/base (only-in ,file ,@suites ,@(filter (lambda (n) (not (eq? n 'void))) [setup cleanup])))
     (let (result (test-run! (TestHarness "tower" (TestConfig verbosity: 5 capture-output?: #f)
                    [(TestModule ,test (filter TestSuite? [,@suites]) [] ,setup ,cleanup)])))
       (force-output) (test-result-ok? result)))))
(displayln (if ok? "PASSED" "NOT PASSED"))
(exit (if ok? 0 1))
