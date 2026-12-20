(in-package :cl-user)
;; Metering layer. Always preserve the original load. No static information
;; about the instruction stream or its locations is passed to the learner.
(defun x-app (mod)
 (stack-wasm:instantiate (make-instance 'wasm-backend-lisp:lisp-engine) mod))
(defun x-instrument (m)
 (let* ((text (stack-wasm:write-wat m :style :flat))
        (result (with-output-to-string (s)
          (loop for line in (uiop:split-string (subseq text 0 (position #\) text :from-end t))
                                    :separator '(#\Newline)) do
           (cl-ppcre:register-groups-bind (ty width)
             ("^\\s*([if][36][24])\\.load(8|16|32)?(?:_[us])?(?:\\s|$)" line)
             (let ((size (/ (parse-integer (or width (subseq ty 1))) 8))
                   (offset (or (cl-ppcre:register-groups-bind (off) ("offset=(\\d+)" line) (parse-integer off)) 0)))
              (format s "i32.const ~d i32.const ~d call $observe~%" offset size)))
           (write-line line s))
          (write-string "(func $observe (param i32 i32 i32) (result i32) (local i32 i32)
             local.get 0 local.get 1 i32.add i32.const 12288 i32.sub local.tee 3
             i32.const 2048 i32.lt_u if
              i32.const 73728 i32.load local.tee 4 i32.const 2048 i32.lt_u if
               i32.const 73732 local.get 4 i32.const 4 i32.mul i32.add
               local.get 2 i32.const 16 i32.shl local.get 3 i32.or i32.store
               i32.const 73728 local.get 4 i32.const 1 i32.add i32.store
              end
             end local.get 0))" s)))
        (augmented (stack-wasm:read-wat result)))
   (stack-wasm:validate-module augmented)
   (x-app augmented)))
(defun x-bytes (n &optional (value 0))
 (make-array n :element-type '(unsigned-byte 8) :initial-element value))
(defun x-get (bytes at width)
 (loop for k below width sum (ash (aref bytes (+ at k)) (* 8 k))))
(defun x-set (bytes at width value)
 (dotimes (k width) (setf (aref bytes (+ at k)) (ldb (byte 8 (* k 8)) value))))
(defparameter *x-bg* (let ((v (x-bytes 7168 193)))
 (dotimes (i 512)
  (setf (aref v (+ i 4160)) 0 (aref v (+ i 4608)) (mod (+ 59 (* i 53)) 256)))
 v))
(defvar *x-calls* 0)
(defun x-experiment (app n wire &optional trace (base *x-bg*))
 (incf *x-calls*)
 (let ((mem (stack-wasm:instance-export app "memory")))
  (stack-wasm:memory-write mem 0 base)
  (stack-wasm:memory-write mem 12288 wire)
  (stack-wasm:memory-write mem 73728 (x-bytes 4))
  (let ((result (handler-case (stack-wasm:invoke app "f" (list 12288 n) :fuel 3000000)
                    (stack-wasm:wasm-trap () nil))))
   (values (and result (stack-wasm:memory-read mem 0 7168))
     (when trace
       (let* ((count (x-get (stack-wasm:memory-read mem 73728 4) 0 4))
              (log (stack-wasm:memory-read mem 73732 (* 4 count))))
        (remove-duplicates (loop for i below (* count 4) by 4 collect
            (list (x-get log i 2) (x-get log (+ i 2) 2))) :test #'equal :from-end t)))
     (and result (ldb (byte 32 0) (first result)))))))
(defun x-open (path &optional raw)
 (let ((mod (stack-wasm:read-wasm (mx path) :names nil :comments nil)))
  (if raw (x-app mod) (x-instrument mod))))
