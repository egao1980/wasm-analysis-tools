```lisp
(defun sx-demo ()
 (let ((*out-dir* *proc-home*))
  (emit-module "duos" (cons '(import "env" "memory" (memory 1))
    (loop for name in '("s09.l43" "s08.l131" "s02.l116" "A.l847" "s04.l18" "s01.l28" "s08.l98" "D.l289")
          for i from 0 for k = (gethash name *sk*)
          do (assert (equal (gethash name *sx-bank*) (second k)))
          append (list (third (p-def k)) (list 'export name (list 'func i))))) nil))
 t)
(defun sx-check (id label prefix)
 (let* ((*sx-current* (make-hash-table :test 'equal))
        (plan (sx-select id prefix))
        (m (stack-wasm:validate-module (stack-wasm:read-wasm
             (merge-pathnames (format nil "~a/~a.wasm" (curve-name id) label) *proc-home*))))
        (*fields* (mod-fields m))
        (pk (remove-duplicates (loop for r in (apply #'append plan) when (eq :proc (third r)) collect (first (fourth r))) :test #'equal :from-end t)))
   (loop for k in pk for f in (last (fields-of 'func) (length pk))
       when (gethash k *sx-current*) count
        (let ((actual (member-if #'symbolp (cddr f))) (expect (member-if #'symbolp (cdr (sx-instrument k nil)))))
          (assert (equal actual expect)) t))))

```