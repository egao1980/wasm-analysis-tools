```lisp
(defun cx-controls ()
 (let* ((*map-home* *cx*) (*disc-dir* *cx*) (donor (find 1 (disc-loops) :key #'caar))
        (cat (cx-catalog))
        (original (cx-base (remove-if (lambda (x) (search "recursive" (first x))) cat))))
  (with-open-file (s (map-path "checks/roundcontrol" ".csv") :direction :output :if-exists :supersede)
    (format s "mask,task,raw,cost,bytes,sources,templates~%")
    (loop for mask in '(400 500) for lib in (list original (make-cxlib)) do
     (loop for (id domain r tree) in (cx-tasks) when (= r 4) do
       (destructuring-bind (cost body) (cx-cover tree lib)
         (multiple-value-bind (size sources) (cx-build (cx-stem mask id) body lib donor)
           (format s "~d,~a,~d,~d,~d,~{~a~^|~},~d~%" mask id (cx-size tree) cost size sources (cxlib-counter lib)))))))
  (let* ((lib (cx-teach (cx-base cat) (cx-tasks) 31 4))
         (names (loop for n from 1 to (cxlib-counter lib) collect (format nil "k~d" n)))
         (prim '(:min :max :abs)))
   (map-emit "bank/direct"
     (append (mapcar #'cx-primitive prim)
       (loop for name in names for entry = (gethash name (cxlib-defs lib))
         collect (cx-fn (second entry) (cx-code (fourth entry) prim)))
       (loop for name in names for i from 3 collect `(export ,name (func ,i))))))))

```