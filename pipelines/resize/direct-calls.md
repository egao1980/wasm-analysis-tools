```lisp
(defun direct-calls (f) (remove-duplicates (loop for (op arg) on f when (eq op 'call) collect arg)))
(defun state-ops (f)
  (remove-duplicates
   (loop for op in f when (and (symbolp op) (some (lambda (s) (search s (symbol-name op))) '("LOAD" "STORE" "GLOBAL." "MEMORY." "TABLE." "INDIRECT" "REF."))) collect op)))

```