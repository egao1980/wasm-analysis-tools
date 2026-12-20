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

```