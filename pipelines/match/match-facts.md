```lisp
(defun match-facts ()
  (with-open-file (s (merge-pathnames "pairs.tsv" *out-dir*))
    (loop for line = (read-line s nil nil) while line
          for tab = (position #\Tab line) collect
          `(value-pair ,(parse-integer line :end tab) ,(parse-integer line :start (1+ tab))))))

```