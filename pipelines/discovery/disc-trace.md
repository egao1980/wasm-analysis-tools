```lisp
(defun disc-trace (app)
 (let* ((*map-home* *disc-dir*) (m (map-read app)) (fs (map-fields m 'func)))
  (map-emit (concatenate 'string app "-trace")
    `((import "env" "memory" (memory 1))
      (import "trace" "step" (func (param i32)))
      ,@(loop for f in fs for i from 0 collect
       `(func ,@(loop for op in (cddr f) for prev in (cons nil (cddr f))
             append (case op (loop (list 'loop 'i32.const i 'call 0))
               (otherwise (list (if (eq prev 'call) (1+ op) op)))))))
      (export "run" (func ,(length fs)))))))
(defun disc-traces ()
 (mapcar #'disc-trace '("convert" "compact" "mix" "staged" "separate" "unshared" "different" "reverse" "bad-forward")))

```