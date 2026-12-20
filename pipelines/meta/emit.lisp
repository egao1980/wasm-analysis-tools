(in-package :cl-user)
;; Compile the observed store equations. The backend has no record vocabulary.
(defun x-emit (plan)
 (let* ((tag (x-id plan))
        (wat (with-output-to-string (s)
          (flet ((line (fmt &rest rest) (apply #'format s fmt rest) (terpri s)))
           (line "(module
 (import \"wire\" \"memory\" (memory 2 2))
 (import \"wire\" \"f\" (func $invoke (param i32 i32) (result i32)))
 (func (export \"run\") (param $x i32) (param $y i32) (param $n i32) (param $z i32)
  (result i32 i32) (local $i i32)
  i32.const 65536 i32.const 12288 i32.const 2048 memory.copy
  i32.const 12288 i32.const 193 i32.const 2048 memory.fill")
           (loop for group in plan for r from 0 do
            (when (cdr plan) (line "  local.get $n i32.const ~d i32.rem_u i32.const ~d i32.eq if" (length plan) r))
            (loop for (a b w op j step) in group do
              (when (plusp step)
               (line "  i32.const 0 local.set $i block loop local.get $i local.get $n i32.ge_u br_if 1"))
              (line "  i32.const ~d" (+ 12288 a))
              (unless (zerop b) (line "  local.get $n i32.const ~d i32.mul i32.add" b))
              (unless (zerop step) (line "  local.get $i i32.const ~d i32.mul i32.add" step))
              (line "  ~a ~a"
               (ecase op
                (:input "local.get $x local.get $i i32.add i32.load8_u")
                (:end "local.get $x local.get $n i32.add")
                (:literal (format nil "i32.const ~d" j))
                ((:x :y :n :z :i) (format nil "local.get $~(~a~)" op)))
               (ecase w (1 "i32.store8") (2 "i32.store16") (4 "i32.store")))
              (when (plusp step) (line "  local.get $i i32.const 1 i32.add local.set $i br 0 end end")))
            (when (cdr plan) (line "  end")))
           (line "  i32.const 12288 local.get $n call $invoke
  i32.const 12288 i32.const 65536 i32.const 2048 memory.copy
  i32.const 65536 i32.const 0 i32.const 2048 memory.fill
  local.get $y i32.load8_u))"))))
        (mod (stack-wasm:read-wat wat)))
  (stack-wasm:validate-module mod)
  (stack-wasm:write-wasm mod :stream (mx (format nil "adapters/~a.wasm" tag)) :names nil :comments nil)
  (with-open-file (s (mx (format nil "adapters/~a.wat" tag)) :direction :output :if-exists :supersede)
   (write-string wat s))))
(defun x-pack (plan n before)
 (let ((wire (x-bytes 2048 193)))
  (loop for (a b w op j step) in (nth (mod n (length plan)) plan) do
    (dotimes (i (if (zerop step) 1 n))
     (x-set wire (+ a (* n b) (* i step)) w
       (ecase op (:n n) (:i i) (:literal j) (:x 4160) (:y 4608) (:z 5600)
        (:end (+ 4160 n)) (:input (aref before (+ 4160 i)))))))
  wire))
