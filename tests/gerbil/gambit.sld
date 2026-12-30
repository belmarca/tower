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
    symbol->string number->string u8vector? u8vector-length u8vector-ref u8vector make-u8vector u8vector-set! no-vector? open-process open-input-process open-output-process close-output-port process-status process-pid |##main-set!| |##start-main| path-expand path-volume path-strip-volume path-directory path-strip-directory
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
    thread-group-name thread-group-parent thread-group-specific thread-group-specific-set! thread-group->thread-list thread-group->thread-group-list
    macro-raw-device-port? macro-raw-device-port-id macro-raw-device-port-type macro-raw-device-port-specific macro-raw-device-port-rdevice-condvar macro-raw-device-port-wdevice-condvar
    macro-port-name macro-direction-in macro-direction-out macro-direction-inout |##make-psettings| |##psettings->device-flags| |##fail-check-settings|
    |##os-device-open-raw-from-fd| |##make-raw-device-port| |##wait-for-io!| |##make-io-condvar-for-event| |##open-predefined|
    |##os-device-process-fork-function| process-device |##os-device-process-pid| |##os-device-process-status| |##os-device-process-signal|
    foreign? foreign-tags foreign-release! foreign-released? foreign-address |##foreign-tags| |##raise-os-exception| |##thread-abandoned-mutex-action!|
    strings->bytes random-integer reverse! subvector-move! thread-group? thread? |##c-code| |##call-with-current-continuation| |##char->integer| |##char<=?| |##char>=?| |##closure?|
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
    s8vector? s8vector-length s16vector? s16vector-length u16vector? u16vector-length s32vector? s32vector-length u32vector? u32vector-length s64vector? s64vector-length u64vector? u64vector-length f32vector? f32vector-length
    any concatenate count delete! every filter! first fold fold-right partition partition! remove remove! second
    vector-any vector-every vector-fold vector-fold-right promise?
    |##box?| |##unbox| |##bignum?| time? condition-variable? with-input-from-port with-output-to-port with-input-from-string with-input-from-file read-file-string
    |##read| |##call-with-values| |##fl+| |##fl-| |##fl*| |##fl/| |##fl<| |##flmin| |##flmax| |##flzero?| |##flnegative?| |##flsqrt| |##fixnum->flonum| |##fxeven?|
    |##f64vector-length| |##f64vector-set!| |##vector-copy| |##u8vector-copy| |##make-u8vector| |##set-box!| u8vector->list |##continuation-return| continuation?
    f64vector-ref f64vector-set! make-f64vector f64vector-swap! current-jiffy jiffies-per-second sin real-part imag-part make-rectangular last-pair
    |##flonum->fixnum| fxeven? fxodd? fxabs fxarithmetic-shift-right |##fxarithmetic-shift-right| |##fxarithmetic-shift-left|
    fxwraparithmetic-shift-left |##fxnegative?| |##fxmin| random-real extract-bit-field clear-bit-field replace-bit-field ceiling-quotient
    |##u8vector-ref| |##u8vector-set!| subu8vector subu8vector-move! |##subu8vector-move!| subu8vector-fill! u8vector-shrink! list->u8vector
    u8vector-concatenate vector-concatenate string-concatenate u8vector-swap! vector-swap! subvector |##subvector-move!| vector-shrink! substring-move!
    string-contains string-prefix-length string-suffix-length string-prefix-length-ci string-suffix-length-ci delete split-at take-right |##cddr|
    |##integer->char| char-set-contains? syntax->datum datum->syntax syntax->list print |##command-line| abort system-type-string user-name
    directory-files delete-directory create-symbolic-link create-temporary-directory read-file-u8vector read-file-string-list write-file-string
    write-file-string-list write-file-u8vector read-substring read-subu8vector write-subu8vector |##read-subu8vector| |##write-subu8vector|
    with-output-to-string call-with-output-u8vector call-with-input-u8vector input-port-line input-port-column input-port-char-position tty?
    console-port object->serial-number |##serial-number->object| fl< fl> fl= fl<= fl>= |##fl=| |##fl<=| |##fl>=| fl+ fl* flmax flmin fl- fl/ flfloor
    flceiling flround fltruncate flabs flsqrt fllog flexp flexpt flnan? flfinite? flinfinite? flinteger? |##flfinite?| |##flnan?| |##flinfinite?|
    |##flfloor| |##flceiling| fixnum->flonum exact->inexact bitwise-not bit-set? first-set-bit fxlength integer-sqrt |##u8vector-shrink!|
    |##string-shrink!| |##u8vector-append| u8vector-append u8vector-copy u8vector-fill! take! drop-right! thread thread-yield! thread-sleep!
    thread-terminate! thread-specific thread-specific-set! mutex-state seconds->time |##seconds->time| thread-name log exp cos tan atan asin acos sqrt
    finite? nan? infinite? file-exists? |##load-module-or-file| |##repl-debug| this-source-file display-exception mutex-name
    |##make-f64vector| macro-fifo-next macro-fifo-next-set! macro-fifo-tail macro-fifo-tail-set! macro-fifo-elem macro-fifo->list
    |##thread-mailbox-get!| macro-thread-mailbox macro-mutex-lock! macro-mutex-unlock! thread-send |##thread-send| thread-receive thread-mailbox-next
    thread-mailbox-rewind thread-mailbox-extract-and-rewind macro-character-input-port? macro-character-port-rlines macro-character-port-rchars
    macro-character-port-rlo macro-character-port-rcurline |##global-var?| |##make-global-var| |##global-var-ref| |##make-locat|
    |##locat-start-position| |##locat-end-position| |##make-filepos| |##position->filepos| |##path->container| |##port-name| |##port-name->container|
    |##procedure-name| |##symbol-name| |##keyword-name| |##find-interned-symbol| |##find-interned-keyword| |##ratnum-numerator| |##ratnum-denominator|
    |##cpxnum-real| |##cpxnum-imag| |##make-values| |##values-set!| |##string->utf8-length| |##exact-int->string| |##gc| |##check-heap-limit|
    |##current-vm-processor-count| |##cpu-count| |##stderr-port| s8vector-ref s8vector-set! make-s8vector s8vector list->s8vector s8vector->list
    subs8vector s8vector-copy s8vector-append |##s8vector-length| |##s8vector-ref| |##s8vector-set!| |##make-s8vector| s16vector-ref s16vector-set!
    make-s16vector s16vector list->s16vector s16vector->list subs16vector s16vector-copy s16vector-append |##s16vector-length| |##s16vector-ref|
    |##s16vector-set!| |##make-s16vector| u16vector-ref u16vector-set! make-u16vector u16vector list->u16vector u16vector->list subu16vector
    u16vector-copy u16vector-append |##u16vector-length| |##u16vector-ref| |##u16vector-set!| |##make-u16vector| s32vector-ref s32vector-set!
    make-s32vector s32vector list->s32vector s32vector->list subs32vector s32vector-copy s32vector-append |##s32vector-length| |##s32vector-ref|
    |##s32vector-set!| |##make-s32vector| u32vector-ref u32vector-set! make-u32vector u32vector list->u32vector u32vector->list subu32vector
    u32vector-copy u32vector-append |##u32vector-length| |##u32vector-ref| |##u32vector-set!| |##make-u32vector| s64vector-ref s64vector-set!
    make-s64vector s64vector list->s64vector s64vector->list subs64vector s64vector-copy s64vector-append |##s64vector-length| |##s64vector-ref|
    |##s64vector-set!| |##make-s64vector| u64vector-ref u64vector-set! make-u64vector u64vector list->u64vector u64vector->list subu64vector
    u64vector-copy u64vector-append |##u64vector-length| |##u64vector-ref| |##u64vector-set!| |##make-u64vector| f32vector-ref f32vector-set!
    make-f32vector f32vector list->f32vector f32vector->list subf32vector f32vector-copy f32vector-append |##f32vector-length| |##f32vector-ref|
    |##f32vector-set!| |##make-f32vector| macro-mailbox-mutex macro-mailbox-fifo macro-mailbox-cursor macro-mailbox-cursor-set!
    |##fixnum-width| |##with-exception-catcher| |##os-path-normalize-directory| |##still-copy| |##interp-procedure?| |##closure-code| |##get-heartbeat-interval!| |##set-heartbeat-interval!|
    setenv)
  (import (rename (except (scheme base) call/cc call-with-current-continuation make-parameter open-input-string)
                  (values r7:values) (call-with-values r7:call-with-values) (equal? r7:equal?) (number->string r7:number->string) (symbol->string r7:symbol->string)
                  (read-line r7:read-line) (port? r7:port?) (read-char r7:read-char) (peek-char r7:peek-char) (close-port r7:close-port) (close-input-port r7:close-input-port) (close-output-port r7:close-output-port) (input-port? r7:input-port?) (binary-port? r7:binary-port?))
          (prefix (only (scheme base) call/cc make-parameter) r7:)
          (prefix (only (scheme lazy) force make-promise) r7:) (only (scheme lazy) delay promise?) (scheme complex) (scheme char) (scheme cxr) (rename (except (scheme file) file-exists? call-with-input-file call-with-output-file delete-file) (open-output-file r7:open-output-file) (open-input-file r7:open-input-file)) (scheme inexact) (scheme time)
          (scheme case-lambda) (prefix (only (scheme write) write display) r7:) (scheme process-context)
          (only (srfi 1) any append-map concatenate count delete! every filter! first fold fold-right partition partition! remove remove! second) (only (srfi 133) vector-any vector-every vector-fold vector-fold-right)
          (srfi 69) (only (srfi 160 f64) f64vector f64vector? f64vector-length f64vector-ref list->f64vector f64vector-set! make-f64vector f64vector-swap!) (only (scheme time) current-jiffy jiffies-per-second) (scheme inexact) (only (srfi 18) current-time time? time->seconds seconds->time)
          (prefix (only (srfi 18) current-thread make-thread thread-start! thread-join! thread-yield! thread-sleep! thread-terminate! thread-specific thread-specific-set! make-mutex mutex-lock!
                        mutex-unlock! mutex-state make-condition-variable condition-variable-signal! condition-variable-broadcast!) s18:)
          (rename (only (srfi 151) bitwise-not bit-set? first-set-bit integer-length) (bitwise-not integer:not) (bit-set? integer:bit-set?) (first-set-bit integer:first-set-bit) (integer-length integer:length)) (only (srfi 1) last-pair)
          (prefix (only (tower threads) spawn thread-join thread-yield new-mutex mutex-lock! mutex-unlock! current-thread thread-interrupt! wait-for-input wait-for-output) t:)
          (only (tower host) define-host host-declare host-value? host-release! host-released? host-address) (prefix (only (scheme eval) eval) r7:) (prefix (only (scheme load) load) r7:) (only (scheme repl) interaction-environment)
          (rename (only (srfi 151) bitwise-and bitwise-ior arithmetic-shift) (bitwise-and integer:and) (bitwise-ior integer:ior) (arithmetic-shift integer:shift))
          (rename (only (tower core) %car %cdr %set-car! %set-cdr! void eof-object %record-word %set-record-word! %record-word-cas! fixnum? record? %record %make-record %convert %dynamic %dynamic-binding %with-binding
                        %wrap+ %wrap- %wrap* %fx+ %fx- %fx* %fx= %fx< %fx> %fx<= %fx>= %fxand %fxor %fxxor %fxquotient %fxremainder shift-left shift-right symbol-hash make-symbol symbol-name
                        procedure-name condition? condition-kind condition-message condition-irritants
                        run-program %finish-program list-directory %call/cc-or %leave %go-to)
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
  (include "gambit-more.scm")
  (include "gambit-library.scm")
  (include "gambit-devices.scm"))
