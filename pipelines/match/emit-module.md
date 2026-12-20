```lisp
(defun emit-module (name fields &optional (wat t))
  (let* ((m (stack-wasm:validate-module (stack-wasm:read-wat-forms (list (cons 'module fields)))))
         (bytes (stack-wasm:write-wasm m)))
    (stack-wasm:validate-module (stack-wasm:read-wasm bytes))
    (stack-wasm:write-wasm m :stream (merge-pathnames (concatenate 'string name ".wasm") *out-dir*))
    (when wat
      (with-open-file (s (merge-pathnames (concatenate 'string name ".wat") *out-dir*) :direction :output :if-exists :supersede)
        (write-string (stack-wasm:write-wat m :style :flat) s)))
    (list name (length bytes))))

(defun exposure (prefix fields ids)
  (emit-module (concatenate 'string prefix "-probe") 
    (append fields (loop for i in ids collect `(export ,(format nil "probe_~d" i) (func ,i)))) nil))
(defun isolate (name fs fields base roots &key (wat t) labels)
  (let* ((*fields* fields) (types (fields-of 'type))
         (ids (closure roots fs base))
         (bodies (loop for i in ids collect (nth (- i base) fs)))
         (used (remove-duplicates (loop for f in bodies collect (second (second f)))))
         (state (some #'state-ops bodies)))
    (assert (not (some (lambda (f) (or (member 'call_indirect f) (member 'ref.func f))) bodies)))
    (emit-module name
      (append (loop for k in used collect (nth k types))
              (when state (append (fields-of 'memory) (fields-of 'global)))
              (loop for f in bodies collect
                `(func (type ,(position (second (second f)) used))
                   ,@(loop for op in (cddr f) for prev in (cdr f)
                           collect (if (eq prev 'call) (or (position op ids) (error "Missing callee")) op))))
              (loop for i in roots collect `(export ,(or (cdr (assoc i labels)) (format nil "probe_~d" i)) (func ,(position i ids))))
              (when state (fields-of 'data))) wat)))

```