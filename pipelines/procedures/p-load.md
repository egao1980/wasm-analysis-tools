```lisp
(defun p-load ()
 (loop for origin in (append *seed-list* (loop for i from 1 to 12 collect i))
       for name = (p-provider origin)
       for m = (stack-wasm:validate-module (stack-wasm:read-wasm (merge-pathnames (format nil "catalogs/~a.wasm" name) *proc-home*)))
       do (let* ((*fields* (mod-fields m)) (fns (coerce (fields-of 'func) 'vector)))
           (loop for (op label spec) in (fields-of 'export)
                 for f = (aref fns (second spec)) do
             (setf (gethash (format nil "~a.~a" name label) *proc-code*) (cons 'func (cddr f))))))
 (hash-table-count *proc-code*))

```