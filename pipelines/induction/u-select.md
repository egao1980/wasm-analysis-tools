```lisp
(defun u-select (id prefix)
 (let* ((plans (fx-select id prefix))
        (info (gethash id *curve-plans*))
        (*fields* (mod-fields (second info)))
        (h (gethash id *u-locations*)))
  (loop for f in (fields-of 'func) for i from (sixth (first info)) for original in plans collect
   (let ((extra nil) (rest original))
    (loop for r in (stable-sort (p-ranges f (gethash i h) #'fourth :proc) #'> :key (lambda (r) (third (fourth r))))
          for k = (first (fourth r))
          for match = (gethash k *u-fits*)
          for overlap = (remove-if-not (lambda (x) (p-overlap x r)) rest)
          when (and (eql id (u-source k)) (or (not *u-loop-only*) (member 'loop (second k))) (not (gethash k *fx-current*)) (not (gethash k *sx-current*)) (not (some (lambda (x) (p-overlap x r)) extra))
                   (every (lambda (x) (and (<= (first r) (first x)) (>= (second r) (second x)))) overlap)
                   (> (third (fourth r)) (loop for x in overlap sum (count-if #'proc-op (subseq f (first x) (second x))))))
          do (setf rest (remove-if (lambda (x) (p-overlap x r)) rest))
             (setf (gethash k *u-current*) match)
             (push r extra))
    (sort (append extra (copy-list rest)) #'< :key #'first)))))

(defmacro u-with (&body body)
 `(let ((*sx-current* (make-hash-table :test 'equal)) (*fx-current* (make-hash-table :test 'equal)) (*u-current* (make-hash-table :test 'equal))) ,@body))
(defun u-totals ()
 (loop for i from 1 to 12 collect
  (u-with (u-select i (1- i))
   (list i (hash-table-count *u-current*)
         (loop for k being the hash-keys of *u-current* count (member 'loop (second k)))
         (loop for k being the hash-values of *u-current* count (third k))))))

```