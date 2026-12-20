```lisp
(defun h-evidence ()
 (let* ((items (loop for id from 1 to 12 append (h-read id "online")))
        (rules (remove-duplicates (loop for item in items collect (first (fifth (third item)))) :test #'equal))
        (want (make-hash-table :test 'equal)) (seen (make-hash-table :test 'equal)))
  (loop for r in rules for slot from 0 do (push (cons slot r) (gethash (h-related r) want)))
  (with-open-file (s (merge-pathnames "witnesses.tsv" *h-home*) :direction :output :if-exists :supersede)
   (p-row s "rule" "provider" "function" "start" "stop" "left" "right" "bindings" "region")
   (loop for id in *u-order* do
    (maphash (lambda (i rec)
     (destructuring-bind (vec types locs) rec
      (loop for (a . rest) on locs do
       (loop for b in rest while (<= (- (first b) (second a)) 30)
             when (>= (first b) (second a)) do
         (let ((group (gethash (list (third a) (third b)) want)))
          (when group
           (let* ((cand (h-pair vec types a b))
                  (slot (car (find (first (fifth cand)) group :test #'equal :key #'cdr))))
            (when (and slot (not (gethash (list slot id) seen)))
              (setf (gethash (list slot id) seen) t)
              (p-row s slot (p-provider id) i (first a) (second b) (third a) (third b)
                 (second (fifth cand)) (fourth (fourth cand)))))))))))
     (gethash id *h-locs*))))
  (loop for (name k c id) in items for slot = (position (first (fifth c)) rules :test #'equal) do
     (assert (loop for src in (h-prior id c) always (gethash (list slot src) seen))))
  (hash-table-count seen)))

```