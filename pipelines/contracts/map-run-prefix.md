```lisp
(defun map-run-prefix (n)
 `(local.get 0 i64.extend_i32_u local.get 2 i64.extend_i32_u i64.const 3 i64.mul i64.add local.set 7
   local.get 1 i64.extend_i32_u local.get 2 i64.extend_i32_u i64.const ,n i64.mul i64.add local.set 8
   local.get 7 memory.size i64.extend_i32_u i64.const 16 i64.shl i64.gt_u
   local.get 8 memory.size i64.extend_i32_u i64.const 16 i64.shl i64.gt_u i32.or
   local.get 7 local.get 1 i64.extend_i32_u i64.gt_u
   local.get 8 local.get 0 i64.extend_i32_u i64.gt_u i32.and i32.or
   if i32.const 0 return end
   local.get 2 i32.eqz if i32.const 1 return end
   loop
   ,@(loop for c below 3 append
        `(local.get 0 local.get 3 i32.const 3 i32.mul i32.add i32.load8_u
           ,@(when (plusp c) (list (intern (format nil "OFFSET=~d" c)))) local.set ,(+ 4 c)))))
(defun map-address (plane)
 `(local.get 1 local.get 2 i32.const ,plane i32.mul i32.add local.get 3 i32.add))
(defun map-run-tail ()
 '(local.get 3 i32.const 1 i32.add local.tee 3 local.get 2 i32.lt_u br_if 0 end i32.const 1))
(defun map-lane (i opt ids)
 (destructuring-bind (id perm delta shift cost) opt
  (declare (ignore cost))
  `(,@(map-address i)
    ,@(loop for k in perm append (list 'local.get (+ 4 k)))
    call ,(position id ids)
    ,@(unless (zerop delta) (list 'i32.const delta 'i32.add))
    i32.const ,shift i32.shr_s i32.store8)))
(defun map-build (name out &optional (bank (map-bank)))
 (let* ((plan (map-plan name bank)) (ids (sort (remove-duplicates (mapcar #'first plan)) #'<)))
  (map-emit out
   `((import "env" "memory" (memory 1))
     ,@(loop for id in ids collect
         `(func (param i32 i32 i32) (result i32) ,@(third (assoc id bank))))
     (func (param i32 i32 i32) (result i32) (local i32 i32 i32 i32 i64 i64)
       ,@(map-run-prefix (length plan))
       ,@(loop for opt in plan for i from 0 append (map-lane i opt ids))
       ,@(map-run-tail))
     (export "run" (func ,(length ids)))))))

```