```lisp
(defun load-artifact (name &optional imports)
  (stack-wasm:instantiate *engine*
    (stack-wasm:validate-module (stack-wasm:read-wasm (merge-pathnames name *out-dir*)))
    :imports imports))
(defun bind-exports (instance &rest names)
  (loop for name in names collect (cons name (stack-wasm:instance-export instance name))))

```