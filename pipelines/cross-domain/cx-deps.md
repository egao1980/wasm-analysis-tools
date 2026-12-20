```lisp
(defun cx-deps (expr)
 (when (consp expr)
  (append (if (eq (car expr) :invoke) (list (second expr))
                 (when (cx-primitive (car expr)) (list (car expr))))
          (loop for child in (cdr expr) append (cx-deps child)))))
(defun cx-closure (tree lib)
 (let ((seen nil))
  (labels ((visit (x)
    (dolist (d (cx-deps x))
      (unless (member d seen :test #'equal)
       (push d seen)
       (unless (symbolp d) (visit (third (gethash d (cxlib-defs lib)))))))))
   (visit tree) (nreverse seen))))
(defun cx-defs (links lib trace)
 (let ((reloc (if trace (cons :trace links) links)))
  (loop for name in links for i from 0 collect
   (if (symbolp name) (cx-primitive name)
     (let ((def (gethash name (cxlib-defs lib))))
      (cx-fn (second def)
        (append (when trace (list 'i32.const i 'call 0))
                (cx-code (third def) reloc))))))))
(defun cx-sources (links lib)
 (loop for d in links collect (if (symbolp d) "-" (first (gethash d (cxlib-defs lib))))))
(defun cx-batch (id donor)
 (assert (= (caar donor) 1))
 `(func (param i32 i32 i32) (result i32) (local i32 i64 i64)
    local.get 0 i64.extend_i32_u local.get 2 i64.extend_i32_u i64.const 2 i64.mul i64.add local.set 4
    local.get 1 i64.extend_i32_u local.get 2 i64.extend_i32_u i64.const 4 i64.mul i64.add local.set 5
    local.get 4 memory.size i64.extend_i32_u i64.const 16 i64.shl i64.gt_u
    local.get 5 memory.size i64.extend_i32_u i64.const 16 i64.shl i64.gt_u i32.or
    local.get 4 local.get 1 i64.extend_i32_u i64.gt_u
    local.get 5 local.get 0 i64.extend_i32_u i64.gt_u i32.and i32.or
    if i32.const 0 return end local.get 2 i32.eqz if i32.const 1 return end
    ,(fifth donor)
    local.get 1 local.get 3 i32.const 4 i32.mul i32.add
    local.get 0 local.get 3 i32.const 2 i32.mul i32.add i32.load8_u
    local.get 0 local.get 3 i32.const 2 i32.mul i32.add i32.load8_u offset=1
    call ,id i32.store
    ,@(second (first donor)) ,@(sixth donor)
    i32.const 1))
(defun cx-build (stem expr lib donor)
 (let* ((*map-home* *cx*) (links (cx-closure expr lib))
        (sources (cx-sources links lib)) (size 0))
   (dolist (trace '(nil t))
    (let* ((reloc (if trace (cons :trace links) links))
           (id (length reloc)) (suffix (if trace "-trace" ""))
           (name (concatenate 'string stem suffix))
           (defs (cx-defs links lib trace))
           (saved (map-emit name
             `((import "env" "memory" (memory 1))
                ,@(when trace '((import "trace" "hit" (func (param i32)))))
                ,@defs ,(cx-fn 2 (cx-code expr reloc)) ,(cx-batch id donor)
                (export "apply" (func ,id)) (export "run" (func ,(1+ id)))))))
      (unless trace (setf size (second saved)))))
   (values size sources)))
(defun cx-tasks ()
 (let ((*map-home* *cx*) (*read-eval* nil))
  (with-open-file (s (map-path "checks/inputs" ".sexp"))
   (loop for x = (read s nil nil) while x collect x))))
(defun cx-masks () '(0 1 2 4 8 16 30 29 27 23 15 31))
(defun cx-stem (mask id)
 (format nil "apps/m~2,'0d-~a" mask id))
(defun cx-teach (lib tasks mask r)
 (let ((*map-home* *cx*))
  (loop for prev from 1 below r do
    (with-open-file (s (map-path (format nil "checks/verified~d" prev) ".txt"))
     (let ((passed (loop for x = (read-line s nil nil) while x collect x)))
      (loop for (id domain round tree) in tasks
        when (and (= round prev) (logbitp domain mask)) do
          (assert (member (cx-stem mask id) passed :test #'equal))
          (cx-learn lib id tree)))))
  lib))
(defun cx-round (round)
 (let* ((*map-home* *cx*) (*disc-dir* *cx*)
        (catalog (cx-catalog)) (donor (find 1 (disc-loops) :key #'caar))
        (tasks (cx-tasks)) (n 0))
  (with-open-file (s (map-path (format nil "checks/round~d" round) ".csv")
                    :direction :output :if-exists :supersede)
   (format s "mask,task,raw,cost,bytes,sources,templates~%")
   (dolist (mask (cx-masks))
    (let ((lib (cx-teach (cx-base catalog) tasks mask round)))
     (loop for (id domain r tree) in tasks
      when (and (= r round) (or (= r 4) (logbitp domain mask))) do
       (destructuring-bind (cost body) (cx-cover tree lib)
        (multiple-value-bind (size sources) (cx-build (cx-stem mask id) body lib donor)
         (incf n)
         (format s "~d,~a,~d,~d,~d,~{~a~^|~},~d~%" mask id (cx-size tree) cost size sources (cxlib-counter lib))))))))
  n))

```