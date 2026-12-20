```lisp
(defun demo-wrapper (span)
 `(func (param i32 i32 i32 i32 i32) (result i32)
    local.get 0 i64.extend_i32_u i64.const ,span i64.add
    memory.size i64.extend_i32_u i64.const 16 i64.shl i64.gt_u
    if i32.const 0 return end
    local.get 0 local.get 1 local.get 2 local.get 3 local.get 4 call 0 i32.const 1))
(defun demo-compact (spec)
 `(func (param i32 i32 i32 i32 i32)
    ,@(loop for (off (kind value)) in spec append
          (append (list 'local.get 0 (ecase kind (:input 'local.get) (:constant 'i32.const)) value 'i32.store)
             (when (plusp off) (list (intern (format nil "OFFSET=~d" off))))))))
(defun demo-verify (request output)
 (let* ((spec (demo-spec request)) (span (+ 4 (reduce #'max spec :key #'first)))
        (*fields* (demo-read *demo-home* output)) (fns (fields-of 'func)))
  (assert (and (equal (fields-of 'import) '((import "env" "memory" (memory 1))))
               (not (or (fields-of 'start) (fields-of 'data) (fields-of 'global) (fields-of 'table) (fields-of 'memory)))
               (equal (fields-of 'export) (list (list 'export "run" (list 'func (1- (length fns))))))))
  (assert (equal (demo-body (car (last fns))) (member-if #'symbolp (cdr (demo-wrapper span)))))
  (assert (equal spec (demo-derive fns 0 (- #x100000000 span))))
  (list output (length fns) span)))
(defun demo-build (request output compact)
 (let* ((*out-dir* *demo-home*) (spec (demo-spec request))
        (picked (first (sort (demo-find spec) #'string< :key #'car)))
        (*fields* (demo-read *h-home* "compositions")) (fns (fields-of 'func)))
   (unless picked (error "No verified record implementation"))
   (let* ((ids (remove-duplicates (cons (second picked) (third picked)) :from-end t))
          (bodies (if compact (list (demo-compact spec))
               (loop for id in ids for f = (nth id fns) collect
                 `(func (param ,@(make-list (demo-arity f) :initial-element 'i32))
                       ,@(loop for x in (demo-body f) for prev in (cons nil (demo-body f))
                          collect (if (eq prev 'call) (or (position x ids) (error "unknown callee")) x))))))
          (span (+ 4 (reduce #'max spec :key #'first))))
     (emit-module output (append '((import "env" "memory" (memory 1))) bodies
                           (list (demo-wrapper span) `(export "run" (func ,(length bodies))))) nil)
     (list picked (demo-verify request output)))))
(defun demo-twice ()
 (loop for request in '("request" "other-request") for prefix in '("" "other-") append
  (loop for slim in '(nil t) for stem in '("linked" "compact") append
   (loop for suffix in '("" "-repeat") collect (demo-build request (concatenate 'string prefix stem suffix) slim)))))

```