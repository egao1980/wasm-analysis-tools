```lisp
(defun raw-site (k res vars node)
 (let ((n (length vars)))
   `(func (param ,@(first k)) (result ,res)
       (local ,@(loop for j from 0 to (apply #'max vars)
                     collect (if (member j vars) (nth (position j vars) (first k)) 'i32)))
       ,@(loop for j in vars for arg from 0 collect `(local.set ,(+ n j) (local.get ,arg)))
       ,(labels ((shift (x)
                    (cond ((atom x) x)
                          ((eq (first x) 'local.get) `(local.get ,(+ n (second x))))
                          (t (mapcar #'shift x)))))
          (shift node)))))
(defun emit-probes (src)
  (let ((idx -1))
    (emit-module (concatenate 'string "sites-" (first src))
       (loop for k in *blind-keys* for r in *blind-types* for id from 0
             when (or (member k (second *matches*) :test #'equal) (member id '(44 153 505))) append
             (loop for (host vars node) in (gethash k (third src)) for loc from 0 append
               (list (raw-site k r vars node)
                    `(export ,(format nil "f~d_~d_~d" id host loc) (func ,(incf idx)))))) nil)))

```