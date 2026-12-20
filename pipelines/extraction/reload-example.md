```lisp
(defun reload-example (name) (stack-wasm:validate-module (stack-wasm:read-wasm (merge-pathnames name *example*))))

```