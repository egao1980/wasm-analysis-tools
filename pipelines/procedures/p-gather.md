```lisp
(defun p-gather ()
 (loop for id from 1 to 12 collect
  (progn
   (loop for prefix in (remove-duplicates (append (list 0 (1- id)) (when (>= id 10) (loop for j from 1 to 9 collect j)))) do
     (setf (gethash (list id prefix) *proc-plans*) (p-make-plan id prefix)))
   (let* ((all (apply #'append (gethash (list id (1- id)) *proc-plans*)))
          (procs (remove-if-not (lambda (r) (eq (third r) :proc)) all)))
    (list id (length procs) (loop for r in procs sum (third (fourth r))) (loop for r in procs count (member 'loop (fourth (fourth r)))))))))

```