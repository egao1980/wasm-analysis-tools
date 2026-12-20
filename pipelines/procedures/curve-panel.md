```lisp
(defun curve-panel (n last)
 (assert (< last n))
 (destructuring-bind (*d* *dm* *key-id* plans) (gethash n *curve-plans*)
  (let* ((*out-dir* (curve-dir n))
         (extra (loop for j from 1 to last collect (cons (format nil "p~d" j) (curve-select (gethash j *history*))))))
   (setf (fourth (gethash n *curve-plans*)) (append (subseq plans 0 2) extra))
   
   (mapcar (lambda (r) (fourth (hp-summary (cdr r)))) extra))))


```