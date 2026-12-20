```lisp
(defun fkey (i) (nth i *keys*))
(defun make-shared ()
 (emit-module "fragments"
   (loop for (a b name) in *chosen* for n from 0
         do (assert (equal (first (fkey a)) (first (fkey b)))) (assert (eq (nth a *results*) (nth b *results*)))
         append (list (fragment-fn (fkey a) (nth a *results*)) `(export ,name (func ,n))))))

```