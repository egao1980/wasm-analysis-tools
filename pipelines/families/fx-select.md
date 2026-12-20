```lisp
(defun fx-select (id prefix)
 (let* ((plans (sx-select id prefix))
        (info (gethash id *curve-plans*))
        (*fields* (mod-fields (second info)))
        (h (gethash id *fx-locations*)))
  (loop for f in (fields-of 'func) for i from (sixth (first info)) for original in plans collect
   (let ((extra nil) (rest original))
    (loop for r in (stable-sort (p-ranges f (gethash i h) #'fourth :proc) #'> :key (lambda (r) (third (fourth r))))
          for k = (first (fourth r))
          for match = (gethash k *fx-options*)
          for origin = (first (gethash (gethash (second match) *sk*) *procedures*))
          for overlap = (remove-if-not (lambda (x) (p-overlap x r)) rest)
          when (and (or (stringp origin) (<= origin prefix)) (not (gethash k *sx-current*)) (not (some (lambda (x) (p-overlap x r)) extra))
                   (every (lambda (x) (and (<= (first r) (first x)) (>= (second r) (second x)))) overlap)
                   (> (third (fourth r)) (loop for x in overlap sum (count-if #'proc-op (subseq f (first x) (second x))))))
          do (setf rest (remove-if (lambda (x) (p-overlap x r)) rest))
             (setf (gethash k *fx-current*) match)
             (push r extra))
    (sort (append extra (copy-list rest)) #'< :key #'first)))))

(defun fx-pick (id prefix)
 (let ((*sx-current* (make-hash-table :test 'equal)) (*fx-current* (make-hash-table :test 'equal)))
  (let ((plan (fx-select id prefix)))
    (list id (loop for row in plan append (loop for r in row for pair = (gethash (first (fourth r)) *fx-current*) when pair collect (first pair)))))))

```