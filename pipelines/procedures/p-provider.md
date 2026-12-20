```lisp
(defun p-provider (s) (if (integerp s) (format nil "s~2,'0d" s) s))
(defun p-store ()
 (let ((*out-dir* (merge-pathnames "catalogs/" *proc-home*))
       (*print-pretty* nil) (*print-case* :downcase)
       (by-provider (make-hash-table :test 'equal)))
  (maphash (lambda (key source)
    (when (and (or (numberp (first source)) (gethash key *pdefs*)) (p-def key))
       (push key (gethash (first source) by-provider)))) *procedures*)
  (loop for src in (append *seed-list* (loop for i from 1 to 12 collect i))
        for name = (p-provider src) for keys = (sort (gethash src by-provider) #'string< :key #'prin1-to-string)
        collect
       (with-open-file (s (merge-pathnames (format nil "~a.tsv" name) *out-dir*) :direction :output :if-exists :supersede)
        (p-row s "export" "function" "inputs" "writes" "results" "body")
        (let ((body (loop for k in keys for idx from 0 for label = (format nil "p~d" idx)
                    for (writes ret form) = (p-def k) do
                      (setf (gethash k *proc-name*) (format nil "~a.~a" name label))
                      (p-row s label (second (gethash k *procedures*)) (first k) writes ret (second k))
                    append (list form `(export ,label (func ,idx))))))
           (list name (length keys) (emit-module name (cons '(import "env" "memory" (memory 1)) body) nil)))))))

```