(defpackage #:wasm-analysis-tools/analysis
  (:nicknames #:wasm-analysis)
  (:use #:cl)
  (:import-from #:wasm-protocol)
  (:import-from #:cl-ppcre)
  (:export #:meter-module #:fit-layout))
(in-package #:wasm-analysis-tools/analysis)

;; The harness reserves the second page above offset 73728. Instrumentation
;; records first-page scalar addresses and signed access widths in that log.
(defun meter-module (m)
  (let* ((text (stack-wasm:write-wat m :style :flat))
         (out (with-output-to-string (s)
                (loop for line in (uiop:split-string (subseq text 0 (position #\) text :from-end t))
                                                     :separator '(#\Newline)) do
                 (cl-ppcre:register-groups-bind (ty action width)
                                                ("^\\s*([if][36][24])\\.(load|store)(8|16|32)?(?:_[us])?(?:\\s|$)" line)
                                                (let ((size (/ (parse-integer (or width (subseq ty 1))) 8))
                                                      (offset (or (cl-ppcre:register-groups-bind (off) ("offset=(\\d+)" line) (parse-integer off)) 0))
                                                      (store (equal action "store")))
                                                  (format s "i32.const ~d i32.const ~d call $observe~a~%" offset (if store (- size) size) (if store ty ""))))
                 (write-line line s))
                (write-string "(func $observe (param i32 i32 i32) (result i32) (local i32)
             local.get 0 local.get 1 i32.add i32.const 65536 i32.lt_u if
             i32.const 73728 i32.load local.tee 3 i32.const 12288 i32.lt_u if
              i32.const 73732 local.get 3 i32.const 4 i32.mul i32.add
              local.get 0 local.get 1 i32.add local.get 2 i32.const 16 i32.shl i32.or i32.store
              i32.const 73728 local.get 3 i32.const 1 i32.add i32.store
             end end local.get 0)" s)
                (loop for ty in '("i32" "i64" "f32" "f64") do
                 (format s "~%(func $observe~a (param i32 ~a i32 i32) (result i32 ~a)
             local.get 0 local.get 2 local.get 3 call $observe local.get 1)" ty ty ty))
                (write-string ")" s)))
         (mod (stack-wasm:read-wat out)))
    (stack-wasm:validate-module mod) mod))


(defvar *c-high* 0)
(defun x-series (sample)
 (let ((rows nil) (n (car sample)) (cells (cdr sample)))
  (loop for key in (remove-duplicates
        (loop for (at w op j) in cells collect (list w op)) :test #'equal)
    for points = (loop for c in cells when (equal (subseq c 1 3) key) collect c)
    for indexed = (and (= n (length points))
                   (loop for c in points for i from 0 always (eql (fourth c) i)))
    do (if indexed
      (let ((step (- (first (second points)) (caar points))))
       (unless (and (plusp step)
          (loop for c in points for i from 0 always (= (car c) (+ (caar points) (* step i)))))
        (return-from x-series nil))
       (push (list (caar points) (first key) (second key) nil step) rows))
      (loop for (at w op j) in points do (push (list at w op j 0) rows))))
  (sort rows #'< :key #'first)))


(defun x-line (log)
 (let* ((samples (mapcar #'x-series log)) (n0 (caar log)) (n1 (caadr log)))
  (when (and (>= (length log) 2) (car samples)
         (every (lambda (sample) (equal (mapcar #'rest sample) (mapcar #'rest (car samples)))) samples))
   (loop for row in (first samples) for second in (second samples) for i from 0
    for slope = (/ (- (car second) (car row)) (- n1 n0))
    for origin = (- (car row) (* n0 slope))
    unless (and (integerp slope)
             (loop for sample in samples for (n . cells) in log
               always (= (first (nth i sample)) (+ origin (* n slope)))))
       do (return-from x-line nil)
    collect (list* origin slope (cdr row))))))


(defun x-safe (plan)
 ;; Check candidate addresses over the whole public length domain.
 (loop for n from 0 to *c-high* always
  (let ((used (make-array 2048 :element-type 'bit :initial-element 0)))
   (loop for (a b w op j step) in (nth (mod n (length plan)) plan) always
    (loop for i below (if (zerop step) 1 n) for at = (+ a (* b n) (* i step))
       always (and (<= 0 at (- 2048 w))
             (loop for k from at below (+ at w) always
               (and (zerop (aref used k)) (setf (aref used k) 1)))))))))


(defun x-fit (log &optional (max-period 4))
 (when (and (>= (length log) 2) (every #'rest log))
  (loop for period from 1 to max-period
   for groups = (loop for r below period collect
      (loop for sample in log when (= r (mod (car sample) period)) collect sample))
   when (every (lambda (g) (>= (length g) 2)) groups) do
    (let ((plan (mapcar #'x-line groups)))
     (when (and (every #'identity plan) (x-safe plan)) (return plan))))))


(defun fit-layout (samples max-length &key (max-period 4))
  "Fit periodic affine stores from samples (length (offset width op index) ...).
Return one arm per residue, or NIL if the evidence does not support a
nonoverlapping fit within the 2048-byte workspace."
  (check-type max-length (integer 0 *))
  (check-type max-period (integer 1 *))
  (let ((*c-high* max-length))
    (x-fit samples max-period)))
