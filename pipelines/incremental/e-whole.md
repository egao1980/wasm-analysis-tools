```lisp
(defun e-whole (h)
 (loop for f in *d-fns* for i from (sixth *d*) when (gethash (cddr f) h) collect (list i (first (gethash (cddr f) h)))))

```