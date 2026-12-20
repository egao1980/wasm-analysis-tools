```lisp
(defun h-prior (id c)
 (remove-if-not (lambda (src) (< (u-number src) id)) (gethash (first (fifth c)) *h-parents*)))
(defun h-admit (id c)
 (and (or (equal *h-arm* "warm") (every (lambda (a) (< (fourth a) id)) (sixth c)))
      (>= (length (h-prior id c)) (if (equal *h-arm* "two") 2 1))))
(defun h-extra (c row)
 (let ((n (third (fourth c))))
  (loop for x in row when (p-overlap c x) do
    (when (or (< (first x) (first c)) (> (second x) (second c))) (return-from h-extra nil))
    (decf n (if (eq (third x) :proc) (third (fourth x)) (count-if #'proc-op (linearize (fourth (fourth x)))))))
  n))
(defun h-options (id fno row)
 (loop for c in (gethash fno (gethash id *h-cands*))
       for k = (first (fourth c))
       for n = (and (h-admit id c) (h-extra c row))
       when (and n (>= n 0))
       collect (append c (list n))))
(defun h-count (arm)
 (let ((*h-arm* arm))
  (loop for id from 1 to 12 collect
   (u-with (let* ((plan (u-select id (1- id)))
        (cs (loop for row in plan for i from (sixth (first (gethash id *curve-plans*))) append (h-options id i row))))
     (list id (length cs) (count-if #'plusp cs :key #'eighth) (count-if (lambda (c) (and (plusp (eighth c)) (plusp (seventh c)))) cs)))))))

```