```lisp
(defun body-matches (a b)
  (loop for f in a for i from 0 append
    (loop for g in b for j from *base*
      when (and (equal (cddr f) (cddr g)) (not (direct-calls f)) (not (state-ops f)))
      collect (list i j))))

```