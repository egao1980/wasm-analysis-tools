```lisp
(defun map-tests (name out)
 (let ((n (length (map-spec name))))
  (map-emit out
   `((import "env" "memory" (memory ,(+ 3 n)))
     (import "spec" "map3_planar_v1" (func (param i32 i32 i32) (result ,@(make-list n :initial-element 'i32))))
     (import "app" "run" (func (param i32 i32 i32) (result i32)))
     (func (result i32) (local i32 i32 ,@(make-list n :initial-element 'i32))
       loop
         i32.const 0 local.set 1
         loop
           local.get 1 i32.const 3 i32.mul local.get 0 i32.store8
           local.get 1 i32.const 3 i32.mul local.get 1 i32.const 8 i32.shr_u i32.store8 offset=1
           local.get 1 i32.const 3 i32.mul local.get 1 i32.store8 offset=2
           local.get 1 i32.const 1 i32.add local.tee 1 i32.const 65536 i32.lt_u br_if 0
         end
         i32.const 0 i32.const 196608 i32.const 65536 call 1 i32.const 1 i32.ne if i32.const -2 return end
         i32.const 0 local.set 1
         loop
           local.get 0 local.get 1 i32.const 8 i32.shr_u local.get 1 i32.const 255 i32.and call 0
           ,@(loop for j downfrom (1+ n) to 2 append (list 'local.set j))
           ,@(loop for j below n append
               `(local.get 1 i32.const ,(* (+ 3 j) 65536) i32.add i32.load8_u local.get ,(+ 2 j) i32.ne
                 if local.get 0 i32.const 16 i32.shl local.get 1 i32.or return end))
           local.get 1 i32.const 1 i32.add local.tee 1 i32.const 65536 i32.lt_u br_if 0
         end
         local.get 0 i32.const 1 i32.add local.tee 0 i32.const 256 i32.lt_u br_if 0
       end i32.const -1)
     (export "check" (func 2))))))

```