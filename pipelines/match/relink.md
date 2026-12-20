```lisp
(defun relink (name fields base targets probes)
  (let* ((*fields* fields) (n (length targets)) (index base)
         (imports (loop for target in targets for (j . label) in *common-labels*
                        for s = (sig (pb j))
                        for k = (position (cons 'func s) (fields-of 'type) :key #'second :test #'equal)
                        do (assert k)
                        collect `(import "shared" ,label (func (type ,k) ,@s)))))
    (labels ((shift-index (i) (if (< i base) i (+ n i)))
             (rewrite-ops (items)
               (loop for op in items for prev in (cons nil items)
                     collect (if (member prev '(call ref.func)) (shift-index op) op)))
             (redirect (f id)
               (let ((pos (position id targets)))
                 (if pos
                   (let* ((s (sig f)) (num (count 'param s :key #'first))
                          (take (count 'param (sig (pb (car (nth pos *common-labels*)))) :key #'first)))
                     `(func ,(second f) ,@s ,@(loop for k from (- num take) below num append (list 'local.get k))
                            call ,(+ base pos)))
                   (rewrite-ops f))))
             (update-export (e)
               (if (eq (first (third e)) 'func)
                   `(export ,(second e) (func ,(shift-index (second (third e)))))
                   e)))
      (emit-module name
        (append (fields-of 'type) (fields-of 'import) imports
                (loop for f in (fields-of 'func) collect (redirect f index) do (incf index))
                (fields-of 'table) (fields-of 'memory) (fields-of 'global)
                (mapcar #'update-export (fields-of 'export))
                (loop for i in probes collect `(export ,(format nil "probe_~d" i) (func ,(shift-index i))))
                (loop for e in (fields-of 'elem) collect
                   (loop for item in e collect (if (consp item) (rewrite-ops item) item)))
                (fields-of 'data) (fields-of '@custom)) nil))))

```