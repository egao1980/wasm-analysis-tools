```lisp
(defun u-only (id)
 (let ((*fx-locations* (make-hash-table)) (tag "only"))
  (setf (gethash id *fx-locations*) (make-hash-table))
  (u-with (u-link id (1- id) tag nil)
          (u-link id (1- id) tag t)
          (let ((*sx-shadow* t)) (u-link id (1- id) tag t))))
 id)

```