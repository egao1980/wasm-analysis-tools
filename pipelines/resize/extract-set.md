```lisp
(defun extract-set (name roots &optional state)
  (let* ((ids (sort (remove-duplicates (append (copy-list roots) (loop for i in roots append (ids-for `(depends ,i ?id))))) #'<))
         (types (remove-duplicates (loop for i in ids collect (second (second (nth i *functions*)))))))
    (unless state (assert (subsetp ids *closed*)))
    (emit-module name
      (append (loop for t-id in types collect (nth t-id *types*))
              (when state (append (fields-of 'memory) (fields-of 'global)))
              (loop for i in ids for f = (nth i *functions*) collect
                `(func (type ,(position (second (second f)) types))
                   ,@(loop for op in (cddr f) for prev in (cdr f)
                           collect (if (eq prev 'call) (or (position op ids) (error "Missing callee")) op))))
              (loop for i in roots collect `(export ,(cdr (assoc i *labels*)) (func ,(position i ids))))
              (when state (fields-of 'data))))))

```