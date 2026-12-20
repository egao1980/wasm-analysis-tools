```lisp
(defun sr-bank ()
 (let ((*map-home* *cx*) (*print-pretty* nil))
   (with-open-file (s (map-path "blind/terms" ".txt") :direction :output :if-exists :supersede)
    (loop for (source tree) in (cx-probe-items) do (format s "~s~%" tree))))
 (cx-probe-bank))

```