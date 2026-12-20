```lisp
(defun pb (i) (nth (- i *base*) *pf*))
(defun sig (f) (loop for x in (cddr f) while (and (consp x) (member (car x) '(param result))) collect x))
(defun canon (f) (loop for x in (cddr f) for prev in (cdr f) collect (if (eq prev 'call) :callee x)))

```