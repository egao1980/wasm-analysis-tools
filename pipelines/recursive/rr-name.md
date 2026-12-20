```lisp
(defun rr-name (round i) (format nil "r~d-~2,'0d" round (1+ i)))
(defun rr-tasks (round)
 (loop for x in (nth (1- round) *rounds*) for i from 0 collect (rr-name round i)))
(defun rr-row (weights)
 (let* ((v (if (>= (first weights) 1000)
           (nth (- (first weights) 1000) '((299 587 114) (2126 7152 722) (1 2 1) (1 0 -1)))
           (loop for i below 3 collect
              (loop for row in '((16839 33059 6420) (-9719 -19081 28800) (28800 -24116 -4684))
                    for k in weights sum (* k (nth i row))))))
        (lo (reduce #'+ v :key (lambda (x) (min x 0))))
        (shift (integer-length (1- (reduce #'+ v :key #'abs))))
        (bias (+ (- (* 255 lo)) (ash 1 (1- shift)))))
   (append v (list bias shift))))
(defun rr-requests ()
 (let ((*disc-dir* *rr*))
  (loop for tasks in *rounds* for round from 1 append
    (loop for weights in tasks for key in (rr-tasks round)
      for row = (rr-row weights)
      for stem = (concatenate 'string "requests/" key)
      do (disc-make stem (list row) t -1)
         (assert (equal (third (disc-layout stem)) (list row)))
      collect key))))

```