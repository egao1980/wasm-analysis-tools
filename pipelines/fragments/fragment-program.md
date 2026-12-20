```lisp
(defun fragment-program ()
 (stack-logic:make-program
  :facts (append
    (loop for (a b label) in *verified* collect `(reviewed ,a ,b ,label))
    (loop for k in *both* for i = (position k *keys* :test #'equal) collect `(matched ,i ,i))
    (with-open-file (s (merge-pathnames "candidates.tsv" *out-dir*))
      (read-line s)
      (loop for line = (read-line s nil nil) while line
            for cols = (uiop:split-string line :separator '(#\Tab))
            when (equal (fourth cols) "candidate")
              collect `(matched ,(parse-integer (first cols)) ,(parse-integer (second cols))))))
  :rules '((rule (selected ?a ?b ?label) :- (reviewed ?a ?b ?label) (matched ?a ?b)))))

```