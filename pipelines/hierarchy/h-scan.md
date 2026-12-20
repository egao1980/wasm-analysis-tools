```lisp
(defun h-scan (id)
 (let* ((m (proc-module id))
        (base (loop for f in (mod-fields m) count (and (eq (first f) 'import) (eq (first (fourth f)) 'func))))
        (*fields* (mod-fields m)) (h (make-hash-table)))
   (loop for f in (folded-functions m) for orig in (fields-of 'func) for i from base do
    (let ((ranges nil) (code (coerce orig 'vector)) (seen (make-hash-table :test 'equal)))
     (proc-trees f (lambda (k ids n raw)
      (let ((fit (gethash k *h-fast*)))
       (when (and fit (not (gethash raw seen)))
         (setf (gethash raw seen) t)
         (let* ((size (length raw)))
          (loop for from = 0 then (1+ pos) for pos = (search raw code :start2 from :test #'equal)
                while pos when (or (= (+ pos size) (length code)) (proc-op (aref code (+ pos size))))
                do (push (list pos (+ pos size) (first fit) (second fit) k ids n) ranges)))))))
     (when ranges
       (setf (gethash i h) (list (coerce orig 'vector) (local-types-of orig) (stable-sort ranges #'< :key #'first))))))
   (setf (gethash id *h-locs*) h)
   (list id (hash-table-count h) (loop for rec being the hash-values of h sum (length (third rec))))))

```