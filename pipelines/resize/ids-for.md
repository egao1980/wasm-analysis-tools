```lisp
(defun ids-for (q) (mapcar #'cdar (stack-logic:query *analysis* q)))

```