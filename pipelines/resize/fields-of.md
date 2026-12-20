```lisp
(defun fields-of (kind) (remove-if-not (lambda (f) (eq (car f) kind)) *fields*))

```