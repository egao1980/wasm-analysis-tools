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
(defun nontrivial-shared (keys sources)
 (let ((db (stack-logic:make-program
             :facts (loop for key in keys for i from 0 append 
               (cons `(ops ,i ,(operations (second key))) 
                 (loop for id in (origins key sources) collect `(seen ,i ,id))))
             :rules '((rule (common ?i) :- (seen ?i ?x) (seen ?i ?y) (/= ?x ?y))
                      (rule (eligible ?i) :- (common ?i) (ops ?i ?n) (>= ?n 3)))) ))
   (let ((common (mapcar (lambda (q) (nth (cdar q) keys)) (stack-logic:query db '(common ?i))))
         (eligible (mapcar (lambda (q) (nth (cdar q) keys)) (stack-logic:query db '(eligible ?i)))))
     (list common
       (loop for k in eligible unless (some (lambda (p) (and (subsetp (origins k sources) (origins p sources) :test #'equal) (contained k p))) eligible) collect k)))))
(defun blind-write (sources keys results selected)
  (let ((*print-pretty* nil) (*print-case* :downcase))
   (with-open-file (s (merge-pathnames "catalog.tsv" *out-dir*) :direction :output :if-exists :supersede)
    (format s "id~cparams~cresult~cops~cmodules~cselected~cexpression~%" #\Tab #\Tab #\Tab #\Tab #\Tab #\Tab)
    (loop for k in keys for r in results for i from 0 do
      (format s "~d~c~{~a~^,~}~c~a~c~d~c~{~a~^,~}~c~d~c~s~%" i #\Tab (first k) #\Tab r #\Tab (operations (second k)) #\Tab (origins k sources) #\Tab (if (member k selected :test #'equal) 1 0) #\Tab (second k))))
   (with-open-file (s (merge-pathnames "sites.tsv" *out-dir*) :direction :output :if-exists :supersede)
    (format s "id~cmodule~cparent~clocals~%" #\Tab #\Tab #\Tab)
    (loop for k in keys for i from 0 do
     (loop for src in sources do
       (loop for (id vars) in (gethash k (third src)) do (format s "~d~c~a~c~d~c~{~d~^,~}~%" i #\Tab (first src) #\Tab id #\Tab vars))))))
  (loop for set in (list keys selected) for name in '("catalog" "shared")
   collect (emit-module name
      (loop for k in keys for r in results for i from 0
            when (or (eq set keys) (member k set :test #'equal))
            append (list (fragment-fn k r) `(export ,(format nil "f~d" i) (func ,(if (eq set keys) i (position k set :test #'equal))))))
      (eq set selected))))

```