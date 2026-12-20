```lisp
(defun sx-select (id prefix)
 (let* ((plans (gethash (list id prefix) *proc-plans*))
        (info (gethash id *curve-plans*))
        (*fields* (mod-fields (second info)))
        (h (gethash id *sx-locations*)))
  (loop for f in (fields-of 'func) for i from (sixth (first info)) for original in plans collect
   (let ((extra nil) (rest original))
    (loop for r in (stable-sort (p-ranges f (gethash i h) #'fourth :proc) #'> :key (lambda (r) (third (fourth r))))
          for k = (first (fourth r))
          for match = (find-if (lambda (m) (let ((origin (first (gethash (gethash (second m) *sk*) *procedures*))))
                            (or (stringp origin) (<= origin prefix)))) (reverse (gethash k *sx-options*)))
          for overlap = (remove-if-not (lambda (x) (p-overlap x r)) rest)
          when (and match (not (some (lambda (x) (p-overlap x r)) extra))
                   (every (lambda (x) (and (<= (first r) (first x)) (>= (second r) (second x)))) overlap)
                   (> (third (fourth r)) (loop for x in overlap sum (count-if #'proc-op (subseq f (first x) (second x))))))
          do (setf rest (remove-if (lambda (x) (p-overlap x r)) rest))
             (setf (gethash k *sx-current*) match)
             (push r extra))
    (sort (append extra (copy-list rest)) #'< :key #'first)))))
(defun sx-count ()
 (loop for id from 1 to 12 for *sx-current* = (make-hash-table :test 'equal)
  for plan = (sx-select id (1- id)) collect
  (list id (loop for row in plan append (loop for r in row for pair = (gethash (first (fourth r)) *sx-current*) when pair collect (first pair))))))

```