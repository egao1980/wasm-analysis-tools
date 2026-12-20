```lisp
(defun tree-size (e)
  (if (consp e) (1+ (loop for a in (cdr e) sum (tree-size a))) 0))
(defun local-types-of (f)
  (loop for x in (cddr f) when (and (consp x) (member (first x) '(param local))) collect (second x)))

```