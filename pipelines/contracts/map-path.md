```lisp
(defun map-path (stem ext) (merge-pathnames (concatenate 'string stem ext) *map-home*))
(defun map-read (stem)
 (let ((mod (stack-wasm:validate-module (stack-wasm:read-wasm (map-path stem ".wasm")))))
   (cdar (stack-wasm:wat-forms mod :style :flat))))
(defun map-fields (fields kind) (remove-if-not (lambda (x) (eq (car x) kind)) fields))
(defun map-emit (stem fields)
 (let ((m (stack-wasm:validate-module (stack-wasm:read-wat-forms (list (cons 'module fields))))))
  (stack-wasm:write-wasm m :stream (map-path stem ".wasm"))
  (with-open-file (out (map-path stem ".wat") :direction :output :if-exists :supersede)
    (write-string (stack-wasm:write-wat m :style :flat) out))
  (map-read stem)
  (list stem (length (stack-wasm:write-wasm m)))))
(defun map-signature (n m)
 (append (make-list n :initial-element '(param i32)) (when (plusp m) (list (cons 'result (make-list m :initial-element 'i32))))))
(defun map-body (f n m)
 (assert (and (eq (first f) 'func) (eq (car (second f)) 'type)
             (equal (subseq (cddr f) 0 (+ n (min m 1))) (map-signature n m))))
 (nthcdr (+ n (min m 1) 2) f))
(defun map-request (name rows)
 (map-emit name
   `((func (param i32 i32 i32) (result ,@(make-list (length rows) :initial-element 'i32))
       ,@(loop for (a b c bias shift) in rows append
           (list 'i32.const bias 'local.get 2 'i32.const c 'i32.mul 'i32.add
                 'local.get 1 'i32.const b 'i32.mul 'i32.add 'local.get 0 'i32.const a 'i32.mul 'i32.add
                 'i32.const shift 'i32.shr_s)))
     (export "map3_planar_v1" (func 0)))))

```