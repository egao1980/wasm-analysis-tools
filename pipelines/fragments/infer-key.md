```lisp
(defun infer-key (key)
  (let* ((m (stack-wasm:wat `(module (func (param ,@(first key)) ,(second key)))))
         (f (elt (stack-wasm:module-funcs m) 0))
         (locals (mapcar #'cdr (stack-wasm:type-use-params (stack-wasm:func-type-use f)))))
    (multiple-value-bind (r p) (stack-wasm:type-instructions (stack-wasm:func-body f) :locals locals)
      (when (and (null p) (= 1 (length r)))
        (stack-wasm:num-type-kind (first r))))))
(defun contained (k parent)
  (labels ((walk (node)
             (when (consp node)
               (or (equal (arithmetic-tree node (first parent)) k)
                   (some #'walk (cdr node))))))
    (some #'walk (cdr (second parent)))))

```