```lisp
(defun sx-read ()
 (loop for src in (append *seed-list* (loop for i from 1 to 12 collect i))
       for name = (p-provider src)
       for m = (stack-wasm:validate-module (stack-wasm:read-wasm (merge-pathnames (format nil "pool/~a.wasm" name) *proc-home*)))
       do (let* ((*fields* (mod-fields m)) (fns (coerce (fields-of 'func) 'vector)))
           (loop for (op label spec) in (fields-of 'export)
                 for f = (aref fns (second spec)) for full = (format nil "~a.~a" name label)
                 for k = (gethash full *sk*) for raw = (second k)
                 for body = (member-if #'symbolp (cddr f)) do
             (assert k)
             (assert (equal raw (subseq body 0 (length raw))))
             (setf (gethash full *sx-bank*) (subseq body 0 (length raw))))))
 (hash-table-count *sx-bank*))

```