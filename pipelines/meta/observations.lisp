(defun x-try (app n wire cell value)
 (destructuring-bind (at width) cell
  (let ((orig (x-get wire at width)))
   (unwind-protect
     (progn (x-set wire at width value) (x-experiment app n wire t))
    (x-set wire at width orig)))))
(defun x-seed (app n)
 ;; Advance through traps by growing the observed read set. No field offsets,
 ;; record sizes, discriminants, grammars or input examples are given.
 (let ((wire (x-bytes 2048 193)) (known nil))
  (loop repeat 96 do
   (multiple-value-bind (ok reads) (x-experiment app n wire t)
    (let ((fresh (set-difference reads known :test #'equal)))
     (cond
      (fresh
       (loop for (at w) in fresh do (x-set wire at w (if (= w 4) 4160 0)))
       (setf known reads))
      (ok (return (values wire reads)))
      (t
       (unless (loop for cell in (reverse reads) thereis
        (loop for guess in (list n 0 1 (+ 4160 n) 4160 4608 5600)
          thereis (multiple-value-bind (pass next) (x-try app n wire cell guess)
            (when (or pass (set-difference next reads :test #'equal))
             (x-set wire (first cell) (second cell) guess)
             t))))
        (return nil)))))))))
(defun x-consistent (mem base n)
 (and mem (not (mismatch mem base :end1 4608 :end2 4608))
      (not (mismatch mem base :start1 5120 :start2 5120 :end1 5600 :end2 5600))
      (not (mismatch mem base :start1 (+ 5600 n) :start2 (+ 5600 n)))
      (loop for i below n always (= (aref mem (+ 5600 i))
       (mod (+ (aref mem (+ 4608 i)) (* 2 (aref base (+ 4160 i)))) 256)))))
(defun x-observe (app n)
 (multiple-value-bind (wire reads) (x-seed app n)
  (unless wire (return-from x-observe nil))
  (let ((index nil) (free nil) (pointers nil) (ops nil))
   (labels ((getv (c) (x-get wire (first c) (second c)))
            (writev (c value) (x-set wire (first c) (second c) value))
            (add (c op &optional index) (push (list (first c) (second c) op index) ops)))
    ;; Infer finite domains. A changing upper bound singles out the words
    ;; that can be populated with a permutation of 0..n-1.
    (dolist (c reads)
     (when (and (zerop (getv c)) (x-try app n wire c (1- n)) (not (x-try app n wire c n)))
      (push c index)))
    (setf index (sort index #'< :key #'first))
    (when (and index (/= n (length index))) (return-from x-observe nil))
    (loop for c in index for i from 0 do (writev c i) (add c :i i))
    (multiple-value-bind (ok all) (x-experiment app n wire t)
     (unless ok (return-from x-observe nil))
     (dolist (c (set-difference all index :test #'equal))
      (let ((value (getv c)))
       (cond
        ((and (x-try app n wire c 0) (x-try app n wire c 1))
          (writev c 0) (push c free))
        ((= value 4160) (push c pointers))
        ((= value (+ 4160 n)) (add c :end))
        ((= value n) (add c :n))
        ((< value 256) (add c :literal value))
        (t (return-from x-observe nil))))))
    ;; Guess buffer roles using observed writes, never the procedure label.
    (dolist (yc pointers)
     (dolist (zc pointers)
      (unless (eq yc zc)
       (writev yc 4608) (writev zc 5600)
       (let ((mem (x-experiment app n wire)))
        (when (x-consistent mem *x-bg* n)
         (let ((saved ops) (base (copy-seq *x-bg*)) (valid t))
          (dolist (p pointers) (add p (cond ((eq p yc) :y) ((eq p zc) :z) (t :x))))
          ;; A one-unit intervention reveals a data dependence on exactly
          ;; one output position. Check the inferred mapping on fresh bytes.
          (dolist (c free)
           (let* ((other (x-try app n wire c 1))
                  (diff (when other (loop for j below n for i = (+ 5600 j)
                      unless (= (aref other i) (aref mem i)) collect j))))
            (if (= (length diff) 1) (add c :input (first diff)) (setf valid nil))))
          (when valid
           (dotimes (j 512) (setf (aref base (+ 4160 j)) (mod (+ (* 97 j) 23 n) 256)))
           (loop for (p w op j) in ops when (eq op :input) do (x-set wire p w (aref base (+ 4160 j))))
           (when (x-consistent (x-experiment app n wire nil base) base n)
            (return-from x-observe (sort ops #'< :key #'first)))
           (dolist (c free) (writev c 0)))
          (setf ops saved))))
       (writev yc 4160) (writev zc 4160))))
    nil))))
