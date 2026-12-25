;;; Simulation of a hospital's emergency room: patients arrive, are examined by nurses, wait by urgency for a doctor, some
;;; for an X-ray, and come back. The events are in a heap ordered by time; what happens is a closure in the event.

(import (scheme base) (scheme inexact) (scheme write) (srfi 1) (srfi 132))

;;; ---- Heap: a vector that grows, and the procedure that orders it

(define-record-type heap
  (make-heap* items size before?)
  heap?
  (items heap-items set-heap-items!)
  (size heap-size set-heap-size!)
  (before? heap-before?))

(define (make-heap before?) (make-heap* (make-vector 16 #f) 0 before?))

(define (heap-empty? heap) (= 0 (heap-size heap)))

(define (heap-insert! heap item)
  (let ((n (heap-size heap)) (before? (heap-before? heap)))
    (when (= n (vector-length (heap-items heap)))
      (set-heap-items! heap (vector-append (heap-items heap) (make-vector n #f))))
    (set-heap-size! heap (+ n 1))
    (let ((items (heap-items heap)))
      (let up ((i n))
        (let ((parent (quotient (- i 1) 2)))
          (if (and (> i 0) (before? item (vector-ref items parent)))
              (begin
                (vector-set! items i (vector-ref items parent))
                (up parent))
              (vector-set! items i item)))))))

(define (heap-remove! heap)
  (when (heap-empty? heap) (error "the heap is empty"))
  (let* ((items (heap-items heap)) (before? (heap-before? heap))
         (n (- (heap-size heap) 1))
         (first (vector-ref items 0))
         (item (vector-ref items n)))
    (vector-set! items n #f)
    (set-heap-size! heap n)
    (when (> n 0)
      (let down ((i 0))
        (let* ((left (+ i i 1)) (right (+ left 1))
               (child (if (and (< right n) (before? (vector-ref items right) (vector-ref items left))) right left)))
          (if (and (< child n) (before? (vector-ref items child) item))
              (begin
                (vector-set! items i (vector-ref items child))
                (down child))
              (vector-set! items i item)))))
    first))

;;; ---- Time

(define-record-type event (make-event time number action) event? (time event-time) (number event-number) (action event-action))

(define-record-type simulation
  (make-simulation clock counter events)
  simulation?
  (clock now set-clock!)
  (counter simulation-counter set-simulation-counter!)
  (events simulation-events))

(define (new-simulation)
  (make-simulation 0. 0 (make-heap (lambda (a b)
                                     (or (< (event-time a) (event-time b))
                                         (and (= (event-time a) (event-time b))
                                              (< (event-number a) (event-number b))))))))

(define (after! sim delay action)
  (let ((n (+ 1 (simulation-counter sim))))
    (set-simulation-counter! sim n)
    (heap-insert! (simulation-events sim) (make-event (+ (now sim) delay) n action))))

(define (run! sim)
  (let ((events (simulation-events sim)))
    (let loop ()
      (unless (heap-empty? events)
        (let ((event (heap-remove! events)))
          (set-clock! sim (event-time event))
          ((event-action event))
          (loop))))))

;;; ---- Resources: so many servers, and a queue by priority

(define-record-type resource
  (make-resource name free waiting busy-time served longest)
  resource?
  (name resource-name)
  (free resource-free set-resource-free!)
  (waiting resource-waiting)
  (busy-time resource-busy-time set-resource-busy-time!)
  (served resource-served set-resource-served!)
  (longest resource-longest set-resource-longest!))

(define-record-type request (make-request priority time start) request?
  (priority request-priority) (time request-time) (start request-start))

(define (new-resource name servers)
  (make-resource name servers
                 (make-heap (lambda (a b)
                              (or (< (request-priority a) (request-priority b))
                                  (and (= (request-priority a) (request-priority b))
                                       (< (request-time a) (request-time b))))))
                 0. 0 0))

;; When a server is free, it works for the time that (duration) gives; then k is called.
(define (use! sim resource priority duration k)
  (define (start)
    (let ((time (duration)))
      (set-resource-free! resource (- (resource-free resource) 1))
      (set-resource-busy-time! resource (+ (resource-busy-time resource) time))
      (set-resource-served! resource (+ (resource-served resource) 1))
      (after! sim time
              (lambda ()
                (set-resource-free! resource (+ (resource-free resource) 1))
                (unless (heap-empty? (resource-waiting resource))
                  ((request-start (heap-remove! (resource-waiting resource)))))
                (k)))))
  (if (> (resource-free resource) 0)
      (start)
      (begin
        (heap-insert! (resource-waiting resource) (make-request priority (now sim) start))
        (set-resource-longest! resource (max (resource-longest resource) (heap-size (resource-waiting resource)))))))

;;; ---- Random numbers

(define seed 1)

(define (random-unit)
  (set! seed (modulo (* seed 48271) 2147483647))
  (/ (inexact seed) 2147483647.))

(define (exponential mean) (- (* mean (log (random-unit)))))
(define (uniform low high) (+ low (* (- high low) (random-unit))))
(define (chance? p) (< (random-unit) p))

;;; ---- The hospital

(define-record-type patient (make-patient urgency arrived seen left) patient?
  (urgency patient-urgency set-patient-urgency!)
  (arrived patient-arrived)
  (seen patient-seen set-patient-seen!)
  (left patient-left set-patient-left!))

(define (simulate patients doctors)
  (let ((sim (new-simulation))
        (nurses (new-resource "nurses" 2))
        (doctors (new-resource "doctors" doctors))
        (x-ray (new-resource "x-ray" 1))
        (all '()))
    (define (arrive count)
      (let ((patient (make-patient 5 (now sim) #f #f)))
        (set! all (cons patient all))
        (use! sim nurses 0 (lambda () (uniform 2. 6.))
              (lambda ()
                (set-patient-urgency! patient (let ((x (random-unit))) (cond ((< x .1) 1) ((< x .4) 2) (else 3))))
                (see-doctor patient)))
        (when (> count 1)
          (after! sim (exponential 5.) (lambda () (arrive (- count 1)))))))
    (define (see-doctor patient)
      (use! sim doctors (patient-urgency patient)
            (lambda ()
              (unless (patient-seen patient) (set-patient-seen! patient (now sim)))
              (+ 3. (exponential (if (= (patient-urgency patient) 1) 20. 8.))))
            (lambda ()
              (if (chance? .3)
                  (use! sim x-ray (patient-urgency patient) (lambda () (uniform 5. 12.)) (lambda () (see-doctor patient)))
                  (set-patient-left! patient (now sim))))))
    (arrive patients)
    (run! sim)
    (report sim all (list nurses doctors x-ray))))

;;; ---- Statistics

(define (mean l) (if (null? l) 0. (/ (fold + 0 l) (length l))))

(define (deviation l)
  (let ((m (mean l)))
    (sqrt (mean (map (lambda (x) (square (- x m))) l)))))

(define (percentile l p)
  (let ((v (list->vector l)))
    (vector-sort! < v)
    (vector-ref v (exact (floor (* p (- (vector-length v) 1)))))))

;; One digit after the point, as a string.
(define (tenths x)
  (let ((n (exact (round (* 10 x)))))
    (string-append (number->string (quotient n 10)) "." (number->string (remainder n 10)))))

(define (show . things) (for-each display things) (newline))

(define (report sim patients resources)
  (show "  " (length patients) " patients in " (tenths (/ (now sim) 60)) " hours, " (simulation-counter sim) " events")
  (for-each
   (lambda (r)
     (show "  " (resource-name r) ": " (resource-served r) " served, busy " (tenths (/ (resource-busy-time r) (now sim)))
           ", longest queue " (resource-longest r)))
   resources)
  (for-each
   (lambda (urgency)
     (let* ((those (filter (lambda (p) (= (patient-urgency p) urgency)) patients))
            (waits (map (lambda (p) (- (patient-seen p) (patient-arrived p))) those))
            (stays (map (lambda (p) (- (patient-left p) (patient-arrived p))) those)))
       (show "  urgency " urgency ": " (length those) " waited " (tenths (mean waits)) " +- " (tenths (deviation waits))
             ", nine of ten less than " (tenths (percentile waits .9)) ", stayed " (tenths (mean stays)))))
   '(1 2 3)))

(for-each (lambda (doctors)
            (show doctors " doctors")
            (simulate 40000 doctors))
          '(4 5 6))
