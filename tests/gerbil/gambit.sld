;;; gambit.sld -- what programs written for Gambit need and R7RS does not have. An R7RS library, for Tower.
;;;
;;; The interface is Gambit's (Marc Feeley and others; its manual, and lib/_kernel.scm, _nonstd.scm, _io.scm for the names with ##);
;;; the definitions are ours. What a program gets is what the runtime of Gerbil 0.19 asks for.
;;; Not there: machine code to be loaded, weak tables; convert.py makes procedures of the missing names that say so.
;;;
;;; **Structures** are records of Tower whose first word is not a descriptor of ours but Gambit's: another structure. The layout is that of
;;; vectors, so (##vector-ref s 0) is the type of s, as in Gambit. **Several values** are an object as well, of a kind of its own (8, that
;;; Tower does not use): a vector for which `vector?' is false.

(define-library (gambit)
  (export |##string<?| iota last list-sort list-sort! cons* missing-argument macro-number-dispatch |#!unbound2| fixnum? macro-max-fixnum32 |##greatest-fixnum| path-normalize |##delete-file| |##rename-file|
    |##car| |##cdr| |##set-car!| |##set-cdr!| |##cadr| |##eq?| |##pair?| |##null?| |##vector?| |##procedure?| |##memq| |##length| |##apply| |##list| |##cons| |##not|
    |##append| |##void| |##eof| |##vector-ref| |##vector-set!| |##vector-length| |##vector->list| |##make-vector| |##vector| |##list-tail| |##equal?| |##eqv?|
    |##number?| |##string?| |##symbol?| (rename |n:##fx+| |##fx+|) (rename |n:##fx-| |##fx-|) (rename |n:##fx*| |##fx*|) (rename |n:##fx=| |##fx=|) (rename |n:##fx<| |##fx<|) (rename |n:##fx>| |##fx>|) (rename |n:##fx<=| |##fx<=|) (rename |n:##fx>=| |##fx>=|) (rename |n:##fxand| |##fxand|) (rename |n:##fxior| |##fxior|) |##fxzero?| |##fxmodulo|
    |##fxarithmetic-shift| |##fxbit-set?| (rename |n:##fl>| |##fl>|) |##max-fixnum| |##min-fixnum| |##fixnum?| (rename n:fx+ fx+) (rename n:fx- fx-) (rename n:fx* fx*) (rename n:fx= fx=) (rename n:fx< fx<) (rename n:fx> fx>) (rename n:fx<= fx<=) (rename n:fx>= fx>=) fxzero? fxpositive? fxnegative?
    fxquotient fxmodulo fxremainder |##fxremainder| fxarithmetic-shift (rename n:fxand fxand) (rename n:fxior fxior) |#!key| |#!rest| |#!optional| |#!unbound| |##absent-object| |##type| box box? unbox set-box!
    keyword? string->keyword keyword->string keyword-hash string->uninterned-keyword uninterned-keyword? string->uninterned-symbol uninterned-symbol? gensym
    symbol-hash |##symbol-hash| eq?-hash equal?-hash |##structure| |##structure?| |##structure-type| |##structure-length| |##structure-copy| |##make-structure|
    |##type-type| |##type?| |##type-id| |##type-name| |##type-flags| |##type-super| |##type-fields| |##structure-instance-of?| |##structure-direct-instance-of?|
    |##structure-ref| |##structure-set!| |##direct-structure-ref| |##direct-structure-set!| |##unchecked-structure-ref| |##unchecked-structure-set!| values
    call-with-values |##values?| equal? force |##make-delay-promise| make-table table? table-ref table-set! table-length table-for-each table-search table-copy
    table-merge table-merge! table->list list->table make-parameter |##parameterize1| call/cc call-with-current-continuation |##continuation-capture|
    continuation-capture |##continuation-graft| |##continuation-next| |##continuation-last| display-continuation-backtrace |##raise| |##with-exception-handler|
    current-exception-handler make-gambit-exception exception-kind? exception-field macro-exception? |##raise-wrong-number-of-arguments-exception|
    |##raise-expression-parsing-exception| |##default-display-exception| |##display-exception-in-context| |##display-exception-hook-set!|
    |##primordial-exception-handler-hook-set!| |##repl-exception-handler-hook| |##primordial-exception-handler| |##thread-end-with-uncaught-exception!| |##repl|
    |##repl-within| |##run-main| err-code->string current-thread |##primordial-thread| make-thread thread-start! thread-init! thread-join! make-thread-group
    thread-thread-group make-mutex mutex-lock! mutex-unlock! |##string-append| |##string-ref| |##string-length| |##substring| |##substring-move!| string-shrink!
    number->string u8vector? u8vector-length u8vector-ref u8vector make-u8vector u8vector-set! no-vector? open-process process-status path-expand path-volume path-strip-volume path-directory path-strip-directory
    path-strip-extension path-extension path-strip-trailing-directory-separator current-directory |##file-exists?| getenv current-time |##time->seconds| time->seconds
    system-type system-version-string configure-command-string with-output-to-file call-with-output-string call-with-input-string read-line |##read-line| write
    display pretty-print pp |##write-string| write-substring open-output-u8vector open-input-u8vector get-output-u8vector force-output output-port-column
    |##stdin-port| |##stdout-port| |##console-port| current-readtable input-port-readtable-set! output-port-readtable-set! output-port-readtable
    readtable-sharing-allowed?-set |##make-standard-readtable| |##main-readtable-set!| |##readtable-char-sharp-handler-set!| |##script-marker|
    macro-readtable-write-extended-read-macros?-set! macro-readtable-bracket-handler-set! macro-readtable-brace-handler-set! macro-character-port?
    macro-character-port-output-width macro-character-port-output-width-set! |##wr-set!| random-source-randomize! default-random-source actor-thread-locals
    actor-thread-locals-set! actor-thread? append-reverse binary-port? condition-variable-broadcast! construct-actor-thread current-user-interrupt-handler drop
    eqv?-hash filter flonum? fxarithmetic-shift-left fxmax fxmin fxnot (rename n:fxxor fxxor) identity integer-length macro-absent-obj macro-cpxnum-imag macro-cpxnum-real
    macro-current-thread macro-deleted-obj macro-gc-hash-table-count macro-gc-hash-table-flag-mem-alloc-keys macro-gc-hash-table-flag-need-rehash
    macro-gc-hash-table-flag-weak-keys macro-gc-hash-table-flag-weak-vals macro-gc-hash-table-flags macro-ratnum-denominator macro-ratnum-numerator
    macro-subtype-bignum macro-subtype-boxvalues macro-subtype-continuation macro-subtype-cpxnum macro-subtype-f32vector macro-subtype-f64vector macro-subtype-flonum
    macro-subtype-foreign macro-subtype-frame macro-subtype-keyword macro-subtype-pair macro-subtype-procedure macro-subtype-promise macro-subtype-ratnum
    macro-subtype-return macro-subtype-s16vector macro-subtype-s32vector macro-subtype-s64vector macro-subtype-s8vector macro-subtype-string macro-subtype-structure
    macro-subtype-symbol macro-subtype-u16vector macro-subtype-u32vector macro-subtype-u64vector macro-subtype-u8vector macro-subtype-vector macro-subtype-weak
    macro-table-flags macro-table-hash macro-table-init macro-table-loads macro-table-test macro-thread-end-condvar macro-type-address-info macro-type-byte-port
    macro-type-character-port macro-type-condvar macro-type-device-port macro-type-directory-port macro-type-event-queue-port macro-type-file-info macro-type-fixnum
    macro-type-mutex macro-type-object-port macro-type-port macro-type-processor macro-type-raw-device-port macro-type-readenv macro-type-readtable
    macro-type-socket-info macro-type-string-port macro-type-table macro-type-tcp-server-port macro-type-tgroup macro-type-thread macro-type-time
    macro-type-u8vector-port macro-type-udp-port macro-type-vector-port macro-type-vm macro-type-writeenv macro-unused-obj make-condition-variable mutex? port?
    random-integer reverse! subvector-move! thread-group? thread? |##c-code| |##call-with-current-continuation| |##char->integer| |##char<=?| |##char>=?| |##closure?|
    |##current-time-point| |##default-user-interrupt-handler| |##dynamic-wind| |##f64vector-ref| |##fleqv?-hash| |##force-out-of-line| |##fx*?| |##fx+?| |##fx-?|
    |##fxnot| |##fxpositive?| |##fxquotient| |##gc-hash-table-allocate| |##gc-hash-table-for-each| |##gc-hash-table-ref| |##gc-hash-table-rehash!|
    |##gc-hash-table-resize!| |##gc-hash-table-set!| |##getenv| |##iota| |##keyword->string| |##keyword-hash| |##keyword?| |##last-pair| |##make-string|
    |##mem-allocated?| |##none-marker| |##number->string| |##readtable-setup-for-language-set!| |##special?| |##string->keyword| |##string->symbol|
    |##string->uninterned-keyword| |##string->uninterned-symbol| |##string->utf8| |##string=?-hash| |##string=?| |##string| |##structure-type-set!| |##subtyped?|
    |##subtype| |##symbol->string| |##thread-deadlock-action!| |##thread-yield!| |##type-cast| |##u8vector-length| |##utf8->string| |##values->list| |##values-length|
    |##values-ref| |##vector-cas!| |##write-char| |##write|
    read-char peek-char open-input-string open-input-file call-with-input-file close-port close-input-port input-port? |##call-with-input-file| |##close-port| read read-all
    |##make-readenv| macro-readenv-port macro-readenv-readtable macro-readenv-wrap macro-readenv-filepos macro-readenv-filepos-set! macro-readenv-script-line-set!
    |##readenv-current-filepos| |##readenv->locat| |##locat?| |##locat-container| |##container->path| |##filepos-line| |##filepos-col| |##display-locat|
    |##raise-datum-parsing-exception| macro-readtable-escaped-char-table macro-readtable-r7rs-compatible-read? |##read-sharp-bang| |##read-datum-or-label|
    |##read-datum-or-label-or-none| |##read-datum-or-label-or-none-or-dot| |##read-datum-or-eof| |##read-all-as-a-begin-expr-from-path|
    |##sourcify| |##desourcify| |##expand-source-set!| |##macro-descr-set!| |##make-macro-descr| |##interaction-cte| |##shape| |##form-size| |##eval|
    |##eval-top| eval load |##load| file-info file-type file-size create-directory rename-file |##create-symbolic-link| delete-file delete-file-or-directory
    copy-file |##copy-file| open-output-file call-with-output-file |##call-with-output-file| |##shell-command| remq take drop-right |##last| |##list->values|
    string-prefix? string-suffix? |##string-prefix?| |##string-suffix?| |##string-contains| |##string-set!| |##char=?| |##gensym| |##fxmax| |##least-fixnum|
    |##cpxnum?| |##ratnum?| |##mutable?| inexact->exact bitwise-and bitwise-ior arithmetic-shift condition-variable-signal! |##make-source| |##source?|
    |##source-code| |##source-locat| file-info? file-info-type file-info-mode file-info-size file-info-last-modification-time |##file-info| |##file-info-type|
    |##file-info-mode| |##file-info-size| |##file-info-last-modification-time| |##os-getpid| object->string make-list
    (rename |n:##fxxor| |##fxxor|) f64vector f64vector? f64vector-length
    any concatenate count delete! every filter! first fold fold-right partition partition! remove remove! second
    vector-any vector-every vector-fold vector-fold-right promise?
    |##box?| |##unbox| |##bignum?| time? condition-variable? with-input-from-port with-output-to-port with-input-from-string with-input-from-file read-file-string read-file-string-list |##make-u8vector| macro-character-input-port? macro-character-port-rlines
    macro-character-port-rchars macro-character-port-rlo macro-character-port-rcurline
    s8vector? s8vector make-s8vector s8vector-length s8vector-ref s8vector-set! list->s8vector s8vector->list |##s8vector?| |##s8vector| |##make-s8vector|
    |##s8vector-length| |##s8vector-ref| |##s8vector-set!| |##list->s8vector| |##s8vector->list| s16vector? s16vector make-s16vector s16vector-length
    s16vector-ref s16vector-set! list->s16vector s16vector->list |##s16vector?| |##s16vector| |##make-s16vector| |##s16vector-length| |##s16vector-ref|
    |##s16vector-set!| |##list->s16vector| |##s16vector->list| u16vector? u16vector make-u16vector u16vector-length u16vector-ref u16vector-set!
    list->u16vector u16vector->list |##u16vector?| |##u16vector| |##make-u16vector| |##u16vector-length| |##u16vector-ref| |##u16vector-set!|
    |##list->u16vector| |##u16vector->list| s32vector? s32vector make-s32vector s32vector-length s32vector-ref s32vector-set! list->s32vector s32vector->list
    |##s32vector?| |##s32vector| |##make-s32vector| |##s32vector-length| |##s32vector-ref| |##s32vector-set!| |##list->s32vector| |##s32vector->list|
    u32vector? u32vector make-u32vector u32vector-length u32vector-ref u32vector-set! list->u32vector u32vector->list |##u32vector?| |##u32vector|
    |##make-u32vector| |##u32vector-length| |##u32vector-ref| |##u32vector-set!| |##list->u32vector| |##u32vector->list| f32vector? f32vector make-f32vector
    f32vector-length f32vector-ref f32vector-set! list->f32vector f32vector->list |##f32vector?| |##f32vector| |##make-f32vector| |##f32vector-length|
    |##f32vector-ref| |##f32vector-set!| |##list->f32vector| |##f32vector->list| s64vector? s64vector make-s64vector s64vector-length s64vector-ref
    s64vector-set! list->s64vector s64vector->list |##s64vector?| |##s64vector| |##make-s64vector| |##s64vector-length| |##s64vector-ref| |##s64vector-set!|
    |##list->s64vector| |##s64vector->list| u64vector? u64vector make-u64vector u64vector-length u64vector-ref u64vector-set! list->u64vector u64vector->list
    |##u64vector?| |##u64vector| |##make-u64vector| |##u64vector-length| |##u64vector-ref| |##u64vector-set!| |##list->u64vector| |##u64vector->list|
    fxarithmetic-shift-right |##fxarithmetic-shift-right| |##fxarithmetic-shift-left| |##fxeven?| |##fxodd?| subu8vector |##subu8vector| |##u8vector-copy|
    u8vector-append |##u8vector-append| list->u8vector u8vector->list subu8vector-move! |##subu8vector-move!| substring-move! subvector bit-set? |##port-name|
    |##port-name->container| |##make-filepos| |##make-locat| |##string-copy| |##string->number| |##string-downcase| |##string-upcase| |##string->list|
    |##string-ci=?| |##string>?| |##string<=?| |##string>=?| |##integer->char| |##char<?| |##char>?| |##char-ci=?| |##char-upcase| |##char-downcase|
    |##char-foldcase| |##assoc| |##assq| |##assv| |##member| |##memv| |##reverse| |##map| |##for-each| |##list->vector| |##vector-copy| |##set-box!|
    |##fxnegative?| |##fxmin| |##u8vector?| |##u8vector-ref| |##u8vector-set!| |##subvector-move!| |##f64vector?| |##f64vector-length| |##call-with-values|)
  (import (rename (except (scheme base) call/cc call-with-current-continuation make-parameter open-input-string)
                  (values r7:values) (call-with-values r7:call-with-values) (equal? r7:equal?) (number->string r7:number->string)
                  (read-line r7:read-line) (port? r7:port?) (read-char r7:read-char) (peek-char r7:peek-char) (close-port r7:close-port) (close-input-port r7:close-input-port) (input-port? r7:input-port?) (binary-port? r7:binary-port?))
          (prefix (only (scheme base) call/cc make-parameter) r7:)
          (prefix (only (scheme lazy) force make-promise) r7:) (only (scheme lazy) delay promise?) (scheme complex) (scheme char) (scheme cxr) (rename (except (scheme file) open-input-file call-with-input-file call-with-output-file delete-file) (open-output-file r7:open-output-file)) (scheme inexact) (scheme time)
          (scheme case-lambda) (prefix (only (scheme write) write display) r7:) (scheme process-context)
          (only (srfi 1) any concatenate count delete! every filter! first fold fold-right partition partition! remove remove! second) (only (srfi 133) vector-any vector-every vector-fold vector-fold-right)
          (srfi 69) (only (srfi 160 f64) f64vector f64vector? f64vector-length f64vector-ref list->f64vector)
          (prefix (only (tower threads) spawn thread-join thread-yield new-mutex mutex-lock! mutex-unlock!) t:)
          (only (tower host) define-host host-declare) (prefix (only (scheme eval) eval) r7:) (only (scheme repl) interaction-environment)
          (rename (only (srfi 151) bitwise-and bitwise-ior arithmetic-shift) (bitwise-and integer:and) (bitwise-ior integer:ior) (arithmetic-shift integer:shift))
          (rename (only (tower core) %car %cdr %set-car! %set-cdr! void eof-object %record-word %set-record-word! fixnum? record? %record %make-record %convert %dynamic %with-binding
                        %wrap+ %wrap- %wrap* %fx+ %fx- %fx* %fx= %fx< %fx> %fx<= %fx>= %fxand %fxor %fxxor %fxquotient %fxremainder shift-left shift-right symbol-hash make-symbol symbol-name
                        procedure-name condition? condition-kind condition-message condition-irritants
                        run-program)
                  (%car |##car|) (%cdr |##cdr|) (%set-car! |##set-car!|) (%set-cdr! |##set-cdr!|) (void |##void|) (eof-object |##eof|)
                  (%record-word |##vector-ref|) (%set-record-word! |##vector-set!|)
                  (%wrap+ |##fx+|) (%wrap- |##fx-|) (%wrap* |##fx*|) (%fx= |##fx=|) (%fx< |##fx<|) (%fx> |##fx>|) (%fx<= |##fx<=|) (%fx>= |##fx>=|) (%fxand |##fxand|) (%fxor |##fxior|) (%fxxor |##fxxor|)                   (%fx+ fx+) (%fx- fx-) (%fx* fx*) (record? tower:record?) (symbol-hash tower:symbol-hash) (make-symbol tower:make-symbol)
))
  (include "gambit-data.scm")
  (include "gambit-kernel.scm")
  (include "gambit-control.scm")
  (include "gambit-io.scm")
  (include "gambit-read.scm")
  (include "gambit-eval.scm")
  (include "gambit-vectors.scm"))
