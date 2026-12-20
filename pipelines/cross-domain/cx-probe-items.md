```lisp
(defun cx-probe-items ()
 (let ((all (cx-catalog)))
  (loop for (id domain r tree) in (cx-tasks) when (< r 4) do
     (loop for x in (remove-duplicates (cx-parts tree) :test #'equal)
        when (> (cx-size x) 1) do (push (list id x 2 (ash 1 domain)) all)))
  (stable-sort (copy-list all) #'< :key (lambda (x) (or (fourth x) 0)))))
(defun cx-probe-bank ()
 (let* ((*map-home* *cx*) (items (cx-probe-items))
        (prim '(:min :max :abs)))
   (with-open-file (s (map-path "bank/blind" ".csv") :direction :output :if-exists :supersede)
    (format s "id,source,arity,mask~%")
    (loop for (id tree n mask) in items for i from 0 do
      (format s "d~d,~a,~d,~d~%" i id n (or mask 0))))
   (map-emit "bank/blind"
    (append (mapcar #'cx-primitive prim)
       (loop for (id tree n) in items collect (cx-fn n (cx-code tree prim)))
       (loop for item in items for i from 0 collect `(export ,(format nil "d~d" i) (func ,(+ 3 i)))))
     )))
(defun cx-probe-build ()
 (let* ((*map-home* *cx*) (*disc-dir* *cx*) (lib (make-cxlib))
        (loop-form (find 1 (disc-loops) :key #'caar)) (*read-eval* nil) (n 0))
  (loop for (id tree arity) in (cx-probe-items) for i from 0 do
    (setf (gethash (format nil "d~d" i) (cxlib-defs lib)) (list id arity tree tree)))
  (with-open-file (s (map-path "checks/roundprobe" ".csv") :direction :output :if-exists :supersede)
   (format s "mask,task,raw,cost,bytes,sources,templates~%")
   (with-open-file (in (map-path "checks/solves" ".sexp"))
    (loop for row = (read in nil nil) while row do
      (destructuring-bind (m id cost tree) row
        (multiple-value-bind (size sources)
             (cx-build (format nil "apps/p~2,'0d-~a" m id) tree lib loop-form)
          (incf n)
          (format s "~d,~a,0,~d,~d,~{~a~^|~},0~%" m id cost size sources))))))
  n))

```