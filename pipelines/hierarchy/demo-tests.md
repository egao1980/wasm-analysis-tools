```lisp
(defun demo-tests (request name)
 (let* ((*out-dir* *demo-home*) (spec (demo-spec request)) (span (+ 4 (reduce #'max spec :key #'first)))
        (args '(137 -1 287454020 -2147483648))
        (body (loop for addr in (list 0 127 (- 65536 span) (1+ (- 65536 span)) -1)
                    for valid = (<= 0 addr (- 65536 span)) append
          (append (list 'i32.const addr) (loop for x in args append (list 'i32.const x))
                  (list 'call 0 'i32.const (if valid 1 0) 'i32.eq 'i32.and)
                  (when valid (loop for (off (kind value)) in spec append
                       (list 'i32.const (+ addr off) 'i32.load 'i32.const
                         (if (eq kind :input) (nth (1- value) args) value)
                          'i32.eq 'i32.and)))))))
   (emit-module name `((import "env" "memory" (memory 1))
                       (import "app" "run" (func (param i32 i32 i32 i32 i32) (result i32)))
                       (func (result i32) i32.const 1 ,@body)
                       (export "check" (func 1))) nil)
   name))

```