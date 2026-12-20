```lisp
(defun emit-module (name fields &optional (wat t))
  (let* ((m (stack-wasm:validate-module (stack-wasm:read-wat-forms (list (cons 'module fields)))))
         (bytes (stack-wasm:write-wasm m)))
    (stack-wasm:validate-module (stack-wasm:read-wasm bytes))
    (stack-wasm:write-wasm m :stream (merge-pathnames (concatenate 'string name ".wasm") *out-dir*))
    (when wat
      (with-open-file (s (merge-pathnames (concatenate 'string name ".wat") *out-dir*) :direction :output :if-exists :supersede)
        (write-string (stack-wasm:write-wat m :style :flat) s)))
    (list name (length bytes))))


(defun folded-functions (m)
 (let ((*fields* (rest (first (stack-wasm:wat-forms m :style :folded))))) (fields-of 'func)))

```