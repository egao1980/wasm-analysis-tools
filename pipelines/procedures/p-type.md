```lisp
(defun p-type (key)
 (let* ((m (stack-wasm:wat `(module (memory 1) (func (param ,@(first key)) ,@(second key)))))
        (f (elt (stack-wasm:module-funcs m) 0))
        (locals (mapcar #'cdr (stack-wasm:type-use-params (stack-wasm:func-type-use f)))))
  (multiple-value-bind (r p) (stack-wasm:type-instructions (stack-wasm:func-body f) :module m :locals locals)
   (when (and (not p) (<= (length r) 1))
    (let* ((writes (remove-duplicates (loop for (op v) on (second key) when (member op '(local.set local.tee)) collect v)))
           (return (append (mapcar #'stack-wasm:num-type-kind r) (mapcar (lambda (n) (nth n (first key))) writes))))
      (list writes return
        `(func (param ,@(first key)) ,@(when return `((result ,@return)))
               ,@(second key) ,@(loop for i in writes append (list 'local.get i)))))))))
(defun p-def (key)
 (multiple-value-bind (val found) (gethash key *pdefs*)
   (if found val (setf (gethash key *pdefs*)
                   (handler-case (p-type (third (gethash key *procedures*)))
                     (wasm-protocol:wasm-validation-error () nil))))))
(defun p-filter ()
 (loop for i from 1 to 12 for h = (gethash i *matches-p*) collect
   (let ((ks (remove-duplicates (loop for l being the hash-values of h append (mapcar #'first l)) :test #'equal)))
     (list i (length ks) (count-if #'p-def ks) (count-if (lambda (k) (and (member 'loop (second k)) (p-def k))) ks)))))

```