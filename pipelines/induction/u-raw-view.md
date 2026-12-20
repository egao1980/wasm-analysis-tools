```lisp
(defun u-raw-view (k)
 (let* ((def (p-def k)) (w (first def)) (code (copy-list (second k)))
        (out nil) (args nil))
  (unless def (return-from u-raw-view nil))
  (loop while code for op = (pop code) do
   (cond
    ((member op '(local.set local.tee local.get))
     (let* ((j (pop code)) (pos (position j w)) (type (nth j (first k))))
      (if pos (progn (push op out) (push pos out))
       (progn (assert (eq op 'local.get))
              (push (list :x type) out) (push (list type j 0) args)))))
    ((member op '(i32.const i64.const))
     (let ((type (sx-type op)))
      (push (list :x type) out) (push (list type nil (u-num type (pop code))) args)))
    (t (push op out))))
  (when (and args (<= (length args) 36))
   (list (list (mapcar (lambda (j) (nth j (first k))) w) (second def) (nreverse out)) (nreverse args)))))

(defun u-controls ()
 (clrhash *u-literals*) (clrhash *u-free*)
 (let ((seen (make-hash-table :test 'equal)))
   (dolist (src *u-order*)
     (let ((new nil))
      (loop for k being the hash-keys of *u-index* when (equal src (u-source k)) do
       (let* ((sig (fx-mask k)) (earlier (gethash sig seen)))
        (if (not earlier) (push (cons sig k) new)
         (when (integerp src)
          (let* ((view (u-raw-view k)) (other (u-raw-view earlier))
                 (plan (loop for a in (second view) for b in (second other)
                        collect (if (and (null (second a)) (equal a b)) (list :fixed (third a)) (list :arg (first a)))))
                 (model (list (first other) (list (u-source earlier)) plan 1)))
           (when (and view other (equal (car view) (car other)))
            (setf (gethash k *u-literals*)
               (list model (loop for a in (second view) for p in plan when (eq :arg (car p)) append (u-read a)) nil nil))))))))
      (loop for (sig . k) in new do (setf (gethash sig seen) k)))))
 (loop for k being the hash-keys of *u-index* using (hash-value view)
       when (integerp (u-source k)) do
        (let ((model (gethash (list (first view) (1- (u-source k))) *u-bank*)))
          (when model
           (setf (gethash k *u-free*) (u-instantiate k
              (list (first model) (second model) (loop for a in (second view) collect (list :arg (first a))) (fourth model)))))))
 (let ((*u-locations* *u-lit-locs*) (*u-fits* *u-literals*)) (u-locate))
 (let ((*u-locations* *u-free-locs*) (*u-fits* *u-free*)) (u-locate))
 (list (hash-table-count *u-literals*) (hash-table-count *u-free*)))
(defun u-control-build (id)
 (loop for tag in '("literal" "free") for *u-fits* in (list *u-literals* *u-free*)
       for *u-locations* in (list *u-lit-locs* *u-free-locs*) do
   (u-with (u-link id (1- id) tag nil)
           (u-link id (1- id) tag t)
           (let ((*sx-shadow* t)) (u-link id (1- id) tag t))))
 id)

```