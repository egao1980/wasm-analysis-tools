```lisp
(defun key-selection ()
 (let* ((p (stack-logic:make-program
  :facts (loop for k in *known* for i = (gethash k *key-id*) append
    (append (list `(known ,i ,(operations (second k))))
            (when (curated k) (list `(curated ,i)))))
  :rules '((rule (eligible ?i) :- (known ?i ?n) (>= ?n 3)))))
  (xs (make-hash-table)))
 (loop for q in (stack-logic:query p '(eligible ?i)) do (setf (gethash (cdar q) xs) t))
 xs))

(defun hplan (pred)
 (let ((records nil))
 (loop for f in (folded-functions *dm*) for id from (sixth *d*) for locals = (local-types-of f) do
   (labels ((walk (node)
    (when (consp node)
      (multiple-value-bind (k vars) (arithmetic-tree node locals)
        (let ((ref (and k (funcall pred k))))
          (if ref (push (list id k vars node ref) records)
              (mapc #'walk node)))))))
    (mapc #'walk (cddr f))))
 (nreverse records)))
(defun hp-summary (plan)
  (list (length (remove-duplicates (mapcar #'second plan) :test #'equal))
        (length plan)
        (length (remove-duplicates (mapcar #'first plan)))
        (loop for r in plan sum (tree-size (fourth r)))
        (loop for r in plan sum (operations (fourth r)))
        (loop for r in plan sum (1+ (length (third r))))))
(defun known-ref (k) (first (gethash k *bank-index*)))

```