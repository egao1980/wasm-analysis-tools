```lisp
(defun disc-transfer (f)
 (let* ((body (map-body f 3 3)) (code body) (env (list '(0 0) '(1 0) '(2 0)))
        (st nil) (src nil) (dst nil))
   (assert (eq (pop code) 'loop))
   (loop while code for op = (pop code) do
    (ecase op
     (local.get (push (nth (pop code) env) st))
     (i32.const (push (pop code) st))
     ((i32.add i32.sub)
       (let ((k (pop st)) (a (pop st)))
        (push (list (first a) (funcall (if (eq op 'i32.add) #'+ #'-) (second a) k)) st)))
     (local.set (setf (nth (pop code) env) (pop st)))
     (local.tee (setf (nth (pop code) env) (car st)))
     (i32.load8_u (assert (not src)) (setf src (pop st)) (push :byte st))
     (i32.store8 (assert (and (not dst) (eq :byte (pop st)))) (setf dst (pop st)))
     (br_if
       (let* ((cnt (pop st)) (roles (list (first dst) (first src) (first cnt))))
        (assert (and (null st) (equal (sort (copy-list roles) #'<) '(0 1 2))
           (zerop (second src)) (zerop (second dst)) (= -1 (second cnt))
           (equal (mapcar (lambda (j) (nth j env)) roles) (mapcar #'list roles '(1 1 -1)))
           (equal (subseq code 0 2) '(0 end)) (= 8 (length code))
           (loop for (x i) on (cddr code) by #'cddr always (and (eq x 'local.get) (<= 0 i 2)))))
        (return-from disc-transfer (list roles body))))))))

```