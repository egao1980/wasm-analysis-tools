```lisp
(defun blind-copy (input output)
  (handler-case
    (let* ((m (stack-wasm:validate-module (stack-wasm:read-wasm (pathname input))))
           (fields (cdar (stack-wasm:wat-forms m :style :flat)))
           (anon (loop for f in fields
                     when (member (car f) '(type rec import func global table memory tag elem data))
                     collect (case (car f)
                       (import (list 'import "" "" (fourth f)))
                       (data (list 'data (make-array 0 :element-type '(unsigned-byte 8))))
                       (otherwise f))))
           (am (stack-wasm:validate-module (stack-wasm:read-wat-forms (list (cons 'module anon)))))
           (bytes (stack-wasm:write-wasm am)))
      (stack-wasm:validate-module (stack-wasm:read-wasm bytes))
      (assert (equal (length (stack-wasm:module-funcs m)) (length (stack-wasm:module-funcs am))))
      (stack-wasm:write-wasm am :stream (pathname output))
      :sanitized)
   (error (e) (list :failure (type-of e) (princ-to-string e)))))

```