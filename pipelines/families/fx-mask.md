```lisp
(defun fx-mask (k)
 (list (first k)
 (loop for x in (second k) for prev in (cons nil (second k))
       collect (if (member prev '(i32.const i64.const)) :slot x))))
(defun fx-learn ()
 (let ((index (make-hash-table :test 'equal)) (fresh nil))
  (clrhash *fx-options*)
  (dolist (src (append *seed-list* (loop for j from 1 to 12 collect j)))
   (setf fresh nil)
   (loop for id being the hash-keys of *sk* using (hash-value k)
    when (equal src (first (gethash k *procedures*))) do
     (let* ((mask (fx-mask k)) (prev (gethash mask index)))
       (when (and (integerp src) prev)
        (setf (gethash k *fx-options*) (list id prev :literal nil)))
       (push (cons mask id) fresh)))
   (loop for pair in (sort fresh #'string< :key #'cdr) do
     (unless (gethash (car pair) index) (setf (gethash (car pair) index) (cdr pair)))))
  (loop for spec in *fx-affine* do (setf (gethash (gethash (first spec) *sk*) *fx-options*) spec))
  (hash-table-count *fx-options*)))

```