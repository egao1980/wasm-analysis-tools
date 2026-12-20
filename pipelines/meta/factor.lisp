;; Find factoring witnesses C = P followed by a translated Q. Positions
;; are affine coordinates. Bindings used once in every training observation
;; may migrate to the prefix and then disappear from the suffix.
(defvar *x-linear* nil)
(defun x-role (row) (subseq row 2 5))
(defun x-single (row) (member (x-role row) *x-linear* :test #'equal))
(defun x-tail (prefix q)
 (remove-if (lambda (r) (and (x-single r) (find (x-role r) prefix :test #'equal :key #'x-role))) q))
(defun x-shift (q da db)
 (loop for (a b . rest) in q collect (list* (+ da a) (+ db b) rest)))
(defun x-factor-arm (p q c)
 (loop for k from 1 below (min (length p) (length c))
   for pre = (subseq p 0 k)
   when (and (equal pre (subseq c 0 k)) (every #'x-single (nthcdr k p))) do
    (let* ((target (nthcdr k c)) (tail (x-tail pre q))
           (da (and tail (- (caar target) (caar tail))))
           (db (and tail (- (second (car target)) (second (car tail))))))
      (when (and tail (>= da 0) (>= db 0) (equal target (x-shift tail da db)))
        (return (list pre da db))))))
(defun x-factor (p q c)
 (when (= (lcm (length p) (length q)) (length c))
  (let ((seen (make-array (length p) :initial-element nil)))
   (loop for arm in c for i from 0 for r = (mod i (length p))
    for witness = (x-factor-arm (nth r p) (nth (mod i (length q)) q) arm)
    unless (and witness (or (null (aref seen r)) (equal (aref seen r) witness)))
     do (return-from x-factor nil)
    do (setf (aref seen r) witness))
   (coerce seen 'list))))
(defun x-mine (plans &optional (align t))
  (let ((arms (loop for h in plans append (copy-list h))))
    (setf *x-linear*
          (loop for row in (car arms) for role = (x-role row)
            when (every (lambda (arm) (= 1 (count role arm :key #'x-role :test #'equal))) arms)
            collect role)))
  (let* ((freq (make-hash-table :test #'equal))
         (matches (loop for p in plans
                        for witnesses = (loop for q in plans unless (eq p q) append
                                                                             (loop for c in plans unless (or (eq p c) (eq q c)) append
                                                                               (let ((rule (x-factor p q c))) (when rule (list rule)))))
                        when witnesses collect (cons p witnesses))))
    ;; Repeated prefixes can have identical reads but different padding.
    ;; Vote for a shared origin of the translated terminal fields.
    (flet ((anchors (p r)
             (loop for arm in p for (pre da db) in r append
               (x-shift (nthcdr (length pre) arm) (- da) (- db)))))
      (loop for (p . ws) in matches do
        (loop for rule in ws do (dolist (field (anchors p rule)) (incf (gethash field freq 0)))))
      (loop for (p . ws) in matches collect
       (let* ((unique (remove-duplicates ws :test #'equal))
              (best (car (stable-sort unique #'> :key
                                      (lambda (r) (+ (count r ws :test #'equal)
                                                     (if align (loop for f in (anchors p r) sum (gethash f freq)) 0)))))))
         (list p best (count best ws :test #'equal)))))))
(defun x-kind (rule)
 (loop for (pre da db) in rule collect
   (loop for row in pre collect (list (x-role row) (plusp (sixth row))))))
(defun x-apply (rule q)
 (loop for i below (lcm (length rule) (length q))
   for (pre da db) = (nth (mod i (length rule)) rule)
   for tail = (x-tail pre (nth (mod i (length q)) q))
   collect (append pre (x-shift tail da db))))
(defun x-scale (x y)
 ;; Continue a pair of isomorphic trees one step in coefficient space.
 (cond ((equal x y) x)
       ((and (integerp x) (integerp y)) (- (* 2 y) x))
       ((and (consp x) (consp y)) (mapcar #'x-scale x y))
       (t (error "Incompatible forms"))))
(defun x-numeric (tree)
 (if (atom tree) (if (integerp tree) (abs tree) 0)
     (reduce #'+ tree :key #'x-numeric)))
(defun x-extend-rules (rules)
 (loop for a in rules append
   (loop for b in rules
    when (and (equal (x-kind (second a)) (x-kind (second b)))
              (< (x-numeric a) (x-numeric b)))
      collect (list (x-scale (first a) (first b)) (x-scale (second a) (second b)) 0))))
(defun x-programs (rules)
 (let ((out nil))
  (labels ((grow (plan kinds used)
     (when (x-safe plan)
      (push plan out)
      (dolist (r rules)
       (let ((kind (x-kind (second r))) (new (zerop (third r))))
        (unless (or (and new used) (member kind kinds :test #'equal))
         (grow (x-apply (second r) plan) (cons kind kinds) (or used new))))))))
   (dolist (r rules) (grow (first r) (list (x-kind (second r))) (zerop (third r)))))
  (nreverse out)))
(defvar *x-mined* nil)
(defvar *x-train* nil)
(defun x-factors ()
 (setf *x-train* (loop for (dir id h) in *x-results* when (equal dir "training") collect h)
       *x-mined* (x-mine *x-train*))
 (with-open-file (s (mx "rules.csv") :direction :output :if-exists :supersede)
  (write-line "origin,witnesses,period,residue,fields,constant_shift,length_shift" s)
  (loop for (p rule support) in (append *x-mined* (x-extend-rules *x-mined*))
    do (loop for (pre da db) in rule for r from 0 do
      (format s "~a,~d,~d,~d,~d,~d,~d~%" (if (zerop support) "predicted" (x-id p))
       support (length rule) r (length pre) da db))))
 (list *x-linear* (mapcar #'third *x-mined*)))
