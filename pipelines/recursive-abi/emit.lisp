(in-package :cl-user)
(defun r-emit (plan directory label)
 (let* ((wat (with-output-to-string (s)
   (flet ((line (fmt &rest args) (apply #'format s fmt args) (terpri s)))
    (line "(module
      (import \"wire\" \"memory\" (memory 2 2))
      (import \"wire\" \"f\" (func $invoke (param i32 i32) (result i32)))
      (func (export \"run\") (param $x i32) (param $y i32) (param $n i32) (param $z i32)
       (result i32 i32) (local $p i32) (local $i i32) (local $t i32)
       i32.const 65536 i32.const 12288 i32.const 2048 memory.copy
       i32.const 12288 local.tee $p i32.const 193 i32.const 2048 memory.fill")
    (dolist (node plan)
     (destructuring-bind (op k) node
      (ecase op
       (v (line "local.get $p local.get $n i32.store
          local.get $p i32.const ~d i32.add local.tee $p local.get $x local.get $n memory.copy
          local.get $p local.get $n i32.add local.set $p" k))
       (a (line "local.get $p local.get $n i32.store
          local.get $p i32.const 4 i32.add local.set $p
          i32.const 0 local.set $i block loop
          local.get $i local.get $n i32.ge_u br_if 1
          local.get $p local.get $i i32.store
          local.get $p local.get $x local.get $i i32.add i32.load8_u i32.store offset=4
          local.get $p i32.const ~d i32.add local.set $p
          local.get $i i32.const 1 i32.add local.set $i br 0 end end" k))
       (u (line "local.get $p local.get $n i32.const 1 i32.and local.tee $t i32.store
          local.get $t if
            local.get $p local.get $x local.get $n i32.add i32.store offset=4
            local.get $p local.get $x i32.store offset=8
          else local.get $p local.get $x i32.store offset=4 end
          local.get $p i32.const ~d i32.add local.get $t i32.const 8 i32.mul i32.add local.set $p" k))
       (m (line "local.get $p local.get $z i32.store local.get $p local.get $n i32.store offset=4
          local.get $p i32.const ~d i32.add local.set $p" k)))))
    (unless (assoc 'u plan) (line "local.get $p local.get $x i32.store"))
    (line "local.get $p local.get $y i32.store offset=4")
    (unless (assoc 'm plan) (line "local.get $p local.get $z i32.store offset=8"))
    (line "i32.const 12288 local.get $n call $invoke
       i32.const 12288 i32.const 65536 i32.const 2048 memory.copy
       i32.const 65536 i32.const 0 i32.const 2048 memory.fill
       local.get $y i32.load8_u))"))))
   (m (stack-wasm:read-wat wat)))
  (stack-wasm:validate-module m)
  (stack-wasm:write-wasm m :stream (mx (format nil "~a/~a.wasm" directory label)) :names nil :comments nil)
  (when (equal directory "adapters")
   (with-open-file (s (mx (format nil "adapters/~a.wat" label)) :direction :output :if-exists :supersede)
    (write-string wat s)))))
