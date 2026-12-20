(in-package :cl-user)
;; Normalize field observations into point sets. Infer rank, widths, slopes
;; and periodicity from measurements, never from a list of wrapper templates.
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
 (loop for n from 0 to 64 always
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
(defvar *x-plans* nil)
(defvar *x-results* nil)
(defun x-id (plan)
 (format nil "p~3,'0d" (position plan *x-plans* :test #'equal)))
(defun x-induce ()
 (setf *x-plans* nil *x-results* nil)
 (with-open-file (s (mx "induction.csv") :direction :output :if-exists :supersede)
  (write-line "group,opaque,plan,period,two_lengths,four_lengths,variable_address,series,compound_series" s)
  (loop for (dir id log) in *x-data* for h = (x-fit log)
   for first-arm = (first h) for series = (remove-if #'zerop first-arm :key #'sixth) do
   (when (and h (not (member h *x-plans* :test #'equal))) (setf *x-plans* (append *x-plans* (list h))))
   (push (list dir id h) *x-results*)
   (format s "~a,~a,~a,~d,~d,~d,~d,~d,~d~%" dir id (if h (x-id h) "-") (length h)
    (if (and h (equal h (x-fit (subseq log 0 2)))) 1 0)
    (if (and h (equal h (x-fit (subseq log 0 4)))) 1 0)
    (if (some (lambda (row) (not (zerop (second row)))) first-arm) 1 0)
    (length series)
    (if (loop for (a b w op j step) in series thereis
         (loop for other in series thereis (and (= step (sixth other)) (< 0 (- (first other) a) step)))) 1 0))))
 (setf *x-results* (nreverse *x-results*))
 (with-open-file (s (mx "programs.csv") :direction :output :if-exists :supersede)
  (write-line "plan,period,residue,base,n_slope,width,expression,constant,i_stride" s)
  (loop for h in *x-plans* do
   (loop for arm in h for r from 0 do
    (loop for (a b w op lit step) in arm do
      (format s "~a,~d,~d,~d,~d,~d,~(~a~),~a,~d~%" (x-id h) (length h) r a b w op (or lit "") step)))))
 (list (length *x-plans*) (count-if-not #'third *x-results*)))
