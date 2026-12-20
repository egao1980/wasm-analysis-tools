```lisp
(defun fx-locate ()
 (loop for id from 1 to 12 for (d dm) = (gethash id *curve-plans*)
    for h = (make-hash-table) collect
     (progn
      (loop for f in (folded-functions dm) for i from (sixth d) do
       (proc-trees f (lambda (k ids n raw)
        (when (gethash k *fx-options*) (push (list k ids n raw (gethash k *procedures*)) (gethash i h))))))
      (setf (gethash id *fx-locations*) h)
      (list id (hash-table-count h) (loop for rs being the hash-values of h sum (length rs))))))

```