```lisp
(defun cx-decode (f)
 (let* ((n (count '(param i32) f :test #'equal)) (body (map-body f n 1)) (s nil))
   (assert (<= 1 n 6))
   (loop while body for op = (pop body) do
     (case op
       (local.get (push (nth (pop body) '(:x :y :z :a :b :c)) s))
       (i32.const (push (pop body) s))
       (select (let* ((p (pop s)) (b (pop s)) (a (pop s))) (push (list :if p a b) s)))
       (otherwise (let* ((k (car (find op *copcodes* :key #'second))) (b (pop s)) (a (pop s)))
           (assert (and k a b)) (push (list k a b) s)))))
   (assert (= (length s) 1))
   (list (first s) n)))
(defun cx-catalog ()
 (let ((*map-home* *cx*))
  (loop for key in '("bank/catalog" "bank/recursive-4") append
    (loop for f in (map-fields (map-read key) 'func) for i from 0
       for found = (ignore-errors (cx-decode f))
       when found collect (list (format nil "~a.~d" key i) (first found) (second found))))))
(defun cx-size (x)
 (if (atom x) 0 (1+ (reduce #'+ (cdr x) :key #'cx-size :initial-value 0))))
(defun cx-parts (x)
 (when (consp x)
   (cons x (loop for z in (cdr x) append (cx-parts z)))))
(defun cx-name (x) (let ((*print-pretty* nil)) (prin1-to-string x)))
(defun cx-fn (n body)
 `(func (param ,@(make-list n :initial-element 'i32)) (result i32) ,@body))
(defun cx-primitive (op)
 (case op
   (:abs (cx-fn 1 '(i32.const 0 local.get 0 i32.sub local.get 0 local.get 0 i32.const 0 i32.lt_s select)))
   ((:min :max) (cx-fn 2 `(local.get 0 local.get 1 local.get 0 local.get 1
                   ,(if (eq op :min) 'i32.lt_s 'i32.gt_s) select)))))
(defun cx-code (tree links)
 (labels ((emit (x)
     (cond ((integerp x) (list 'i32.const x))
           ((atom x) (list 'local.get (or (position x '(:x :y :z :a :b :c)) (error "bad variable"))))
           ((eq (first x) :arg) (list 'local.get (second x)))
           ((eq (first x) :invoke)
             (append (loop for y in (cddr x) append (emit y)) (list 'call (or (position (second x) links :test #'equal) (error "bad call")))))
           ((eq (first x) :if) (append (emit (third x)) (emit (fourth x)) (emit (second x)) '(select)))
           (t (let ((op (first x)))
               (append (loop for y in (rest x) append (emit y))
                 (if (cx-primitive op) (list 'call (or (position op links) (error "missing primitive")))
                    (list (or (second (assoc op *copcodes*)) (error "unsupported ~a" op))))))))))
    (emit tree)))

```