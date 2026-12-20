```lisp
(defun cx-holes (tree cut lift)
 (let ((inputs nil))
  (labels ((visit (x)
     (cond ((and (integerp x) (not lift)) x)
           ((or (atom x) (eq x cut))
            (let ((n (position x inputs :test #'equal)))
              (unless n (setf n (length inputs)) (setf inputs (append inputs (list x))))
              (list :arg n)))
           (t (cons (car x) (mapcar #'visit (cdr x)))))))
   (let ((p (visit tree)))
     (when (<= 1 (length inputs) 4) (list p (length inputs)))))))
(defun cx-generalize (tree)
 (remove-duplicates
   (loop for t0 in (cx-parts tree) when (>= (cx-size t0) 2) append
    (loop for cut in (cons nil (cdr (cx-parts t0)))
      when (>= (- (cx-size t0) (cx-size cut)) 2) append
       (loop for lift in '(t nil) for entry = (cx-holes t0 cut lift)
          when entry collect entry))) :test #'equal :from-end t))
(defun cx-bind (pattern tree arity)
 (let ((args (make-array arity :initial-element nil)))
  (labels ((match1 (p x)
      (cond ((atom p) (eql p x))
            ((eq :arg (car p))
              (let* ((i (second p)) (v (aref args i)))
                (if v (equal v x) (progn (setf (aref args i) x) t))))
            ((and (consp x) (eq (car p) (car x))) (every #'match1 (cdr p) (cdr x))))))
     (when (and (match1 pattern tree) (every #'identity args)) (coerce args 'list)))))
(defstruct cxlib (seen (make-hash-table :test #'equal)) (bucket (make-hash-table))
    (defs (make-hash-table :test #'equal)) (counter 0))

```