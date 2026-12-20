```lisp
(defun u-kernel (fit)
 (destructuring-bind ((written result ops) sources plan support) (first fit)
  (declare (ignore sources support))
  (let* ((n (length written)) (indices (loop for r in plan collect (when (eq (first r) :arg) (prog1 n (incf n)))))
         (j -1)
         (body (loop for x in ops append
             (if (and (consp x) (eq (first x) :x))
              (let ((type (second x)))
               (destructuring-bind (kind val &optional b) (nth (incf j) plan)
                (ecase kind
                  (:fixed (list (u-const type) val))
                  (:arg (list 'local.get (nth j indices)))
                  (:tie (append (list 'local.get (nth val indices))
                           (unless (zerop b) (list (u-const type) b (u-plus type))))))))
              (list x)))))
    (assert (= (1+ j) (length plan)))
    `(func (param ,@written ,@(loop for (kind type) in plan when (eq kind :arg) collect type))
       ,@(when result `((result ,@result))) ,@body
       ,@(loop for i below (length written) append (list 'local.get i))))))
(defun u-name (k) (or (gethash k *u-names*) (fx-name k)))
(defun u-adapt (k hit pos)
 (let* ((fit (gethash k *u-current*)) (def (p-def k)) (raw (second k)) (n 0))
  (unless fit (return-from u-adapt (fx-adapt k hit pos)))
  (let* ((pred (third fit)) (wb (loop for i in (first def) append (list 'local.get i)))
         (fast (if *sx-shadow*
           (append (loop for x in raw append (if (and (proc-op x) (not (member x '(end else))))
                    (list 'i32.const (- (incf n)) 'call hit x) (list x))) wb)
           (append wb (second fit) (list 'call pos)))))
    (append (list 'func (cons 'param (first k))) (when (second def) (list (cons 'result (second def))))
            (when pred (append pred '(if)))
            (when hit (list 'i32.const -10001 'call hit)) fast
            (when pred (append '(return end) (when hit (list 'i32.const -10002 'call hit)) raw wb))))))
(defun u-code (k)
 (let ((fit (gethash k *u-current*)))
  (if fit (u-kernel fit) (fx-kernel (gethash k *fx-current*)))))
(defun u-label (pk kernels path)
 (with-open-file (s path :direction :output :if-exists :supersede)
  (p-row s "name" "kernel" "sources" "examples" "parameters" "conditions" "model" "bindings" "guard" "body" "target" "types" "writes")
  (loop for k in pk for fit = (gethash k *u-current*) for j from 0 when fit do
    (let* ((model (first fit)) (number (position (u-kernel fit) kernels :test #'equal))
           (name (format nil "u~d.~d" number j)))
      (setf (gethash k *u-names*) name)
      (p-row s name number (format nil "~{~a~^,~}" (mapcar #'p-provider (second model))) (fourth model)
         (count :arg (third model) :key #'first) (fourth fit) (third model) (u-bindings k) (third fit)
         (u-kernel fit) (second k) (first k) (first (p-def k)))))))

```