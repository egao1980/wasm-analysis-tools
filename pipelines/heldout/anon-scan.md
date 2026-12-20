```lisp
(defun anon-scan (path)
 (let* ((m (stack-wasm:validate-module (stack-wasm:read-wasm path)))
        (fields (cdar (stack-wasm:wat-forms m :style :flat)))
        (fs (folded-functions m))
        (base (loop for f in fields count (and (eq (first f) 'import) (eq (first (fourth f)) 'func))))
        (hist (make-hash-table :test 'equal))
        (constants (make-hash-table :test 'equal)))
   (assert (not (stack-wasm:module-name m)))
   (assert (every (lambda (f) (not (stack-wasm:func-name f))) (stack-wasm:module-funcs m)))
   (loop for f in fields do
     (assert (not (member (first f) '(export start @custom))))
     (when (eq (first f) 'import) (assert (and (equal "" (second f)) (equal "" (third f)))))
     (when (eq (first f) 'data) (assert (zerop (length (car (last f))))))
     (when (eq (first f) 'func)
       (loop for op in f for prev in (cons nil f) do
         (when (symbolp op) (incf (gethash op hist 0)))
         (when (and (member prev '(i32.const i64.const f32.const f64.const)) (numberp op)) (incf (gethash op constants 0))))))
   (list (pathname-name path) (length fs) (collect-blocks fs base) hist constants base)))
(defun keys-of (h) (loop for k being the hash-keys of h collect k))
(defun frequent (h n &optional (keep (constantly t)))
  (loop for k in (sort (remove-if-not keep (keys-of h)) #'> :key (lambda (x) (gethash x h))) repeat n collect (list k (gethash k h))))
(defun blind-features (source)
  (destructuring-bind (name count table hist constants base) source
    (list name count (hash-table-count table)
     (loop for op in '(i32.mul i64.mul i32.shl f32.mul f64.mul f32.div f64.div f32.sqrt f64.sqrt i32.load8_u i32.store8 call_indirect) collect (gethash op hist 0))
     (frequent constants 10 (lambda (k) (and (floatp k) (not (member k '(0.0 1.0 2.0 -1.0) :test #'=)))))
     (frequent constants 12 (lambda (k) (and (integerp k) (<= 33 (abs k) 100000)))) base)))
(defun origins (k sources)
  (loop for s in sources when (gethash k (third s)) collect (first s)))
(defun stable-expressions (sources)
 (let ((unique (make-hash-table :test 'equal)) (*print-pretty* nil) (*print-case* :downcase))
  (loop for s in sources do (maphash (lambda (key val) (declare (ignore val)) (setf (gethash key unique) t)) (third s)))
  (stable-sort (sort (keys-of unique) #'string< :key #'prin1-to-string) #'> :key (lambda (k) (operations (second k))))))


(defun direct-calls (f) (remove-duplicates (loop for (op arg) on f when (eq op 'call) collect arg)))
(defun state-ops (f)
  (remove-duplicates
   (loop for op in f when (and (symbolp op) (some (lambda (s) (search s (symbol-name op))) '("LOAD" "STORE" "GLOBAL." "MEMORY." "TABLE." "INDIRECT" "REF."))) collect op)))

(defun raw-site (k res vars node)
 (let ((n (length vars)))
   `(func (param ,@(first k)) (result ,res)
       (local ,@(loop for j from 0 to (apply #'max vars)
                     collect (if (member j vars) (nth (position j vars) (first k)) 'i32)))
       ,@(loop for j in vars for arg from 0 collect `(local.set ,(+ n j) (local.get ,arg)))
       ,(labels ((shift (x)
                    (cond ((atom x) x)
                          ((eq (first x) 'local.get) `(local.get ,(+ n (second x))))
                          (t (mapcar #'shift x)))))
          (shift node)))))


(defun linearize (node)
 (if (every #'consp (cdr node))
   (append (loop for x in (cdr node) append (linearize x)) (list (first node)))
   node))



```