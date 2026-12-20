(in-package :cl-user)
;; Synthetic harness, separate from the solver. Each location is a path of
;; argument and successive byte offsets. Terminals may be narrowed.
(defun g-layout (family seed)
 (let* ((order (m-shuffle (vector 0 1 2 3 4) seed))
        (fields (loop for s across order for i from 0 collect (+ (* 8 s) (mod (ash seed (- i)) 3))))
        (arg0 (mod seed 2)) (arg1 (- 1 arg0))
        (unit (nth (mod (floor seed 17) 8) '(5 6 7 9 10 11 13 14)))
        (narrow (eq family :short))
        (width (if narrow 2 4)))
  (destructuring-bind (a b c d e) fields
   (let* ((paths
            (ecase family
             (:scalar (map 'list #'list (m-shuffle (vector 0 1 2) (+ seed 731))))
             (:split (list (list arg0 a) (list arg1) (list arg0 c)))
             (:nested (list (list 0 d a) (list 0 b) (list 0 d c)))
             ((:flat :short :inline) (list (list 0 a) (list 0 b) (list 0 c)))))
          (plan (loop for path in paths for role in '(x y n) collect (list role width path))))
     (when (eq family :inline) (push (list 'r 4 (list 0 e)) plan))
     (list unit plan)))))
(defun g-arity (plan) (1+ (loop for (role width path) in plan maximize (first path))))
(defun g-key-string (h)
 (destructuring-bind (unit plan) h
  (format nil "~d~{~a~}" unit
   (sort (loop for (role width path) in plan collect
     (format nil "-~(~a~)~d_~{~d~^_~}" role width path)) #'string<))))
(defun g-foreign (layout id bounds)
 (destructuring-bind (unit plan) layout
  (let* ((arity (g-arity plan)) (ret (assoc 'r plan)))
   (labels ((wire (role)
      (destructuring-bind (ignored width path) (assoc role plan)
       (declare (ignore ignored))
       (with-output-to-string (s)
        (format s "local.get ~d " (first path))
        (loop for (offset . tail) on (rest path) do
          (if (eq role 'r)
             (format s "i32.const ~d i32.add " offset)
             (format s "~a offset=~d " (if (or tail (= width 4)) "i32.load" "i32.load16_u") offset)))))))
    (with-output-to-string (s)
     (format s "(func (export \"f\") (param ~{~a~^ ~}) ~a (local i32 i32 i32)~%"
       (make-list arity :initial-element "i32") (if ret "" "(result i32)"))
     (loop for role in '(x y n) for i from arity do
       (format s "~a " (wire role))
       (when (eq role 'n) (format s "i32.const ~d i32.div_u " unit))
       (format s "local.set ~d " i)
       (when (or bounds (eq role 'n))
        (format s "local.get ~d i32.const ~d i32.gt_u if unreachable end~%" i (if (eq role 'n) 64 60000))))
     (when ret (write-string (wire 'r) s))
     (format s "local.get ~d local.get ~d local.get ~d call $f~d ~a)" arity (1+ arity) (+ 2 arity) id (if ret "i32.store" "")))))))
(defun g-extract (module id out layout bounds)
 ;; Resolve direct calls by original function index. The names disappear on assembly.
 (let ((todo (list id)) (seen nil) (parts nil))
   (loop while todo for k = (pop todo) unless (member k seen) do
     (push k seen)
     (let* ((fn (elt (stack-wasm:module-funcs module) k))
            (wat (stack-wasm:write-wat fn :style :flat))
            (body (cl-ppcre:regex-replace-all "\\(type [0-9]+\\) " wat "")))
       (assert (not (cl-ppcre:scan "call_indirect|memory.init|table\\.|global\\.(get|set) [1-9]" body)))
       (cl-ppcre:do-register-groups (dep) ("\\bcall (\\d+)" body)
         (pushnew (parse-integer dep) todo))
       (push (format nil "(func $f~d ~a" k
               (cl-ppcre:regex-replace-all "\\bcall (\\d+)" (subseq body 6) "call $f\\1")) parts)))
   (let* ((text (format nil "(module
      (memory (export \"memory\") 2 2)
      (global (export \"sp\") (mut i32) (i32.const 131072))
      ~{~a~%~}
      ~a)" (nreverse parts) (g-foreign layout id bounds)))
          (app (stack-wasm:read-wat text)))
    (stack-wasm:validate-module app)
    (stack-wasm:write-wasm app :stream out :names nil :comments nil))))
(defun g-generate ()
  (with-open-file (s (mx "key.csv") :direction :output :if-exists :supersede)
    (write-line "bank,index,opaque,convention,layout" s)
    (loop for b in *variants* for v from 0
          for m = (stack-wasm:read-wasm (asdf-wasm:module-bytes "loop-assets" b) :names nil :comments nil)
          for names = (m-shuffle (coerce (loop for j below 84 collect j) 'vector) (+ 18821 (* v 331)))
          do
      (loop for j below 84
       for e = (find (mf j) (stack-wasm:module-exports m) :key #'stack-wasm:export-name :test #'equal)
       for id = (stack-wasm:idx-value (stack-wasm:export-index e))
       for label = (format nil "~a-z~3,'0d" b (aref names j))
       for family = (nth (mod (+ v j) 6) '(:scalar :flat :split :nested :inline :short))
       for layout = (g-layout family (mod (* 48271 (+ 3121 (* 217 v) (* j 479))) 2147483647))
       do (g-emit layout "oracle" label)
          (loop for path in '("bank" "loose") do
            (g-extract m id (mx (format nil "~a/~a.wasm" path label)) layout (equal path "bank")))
          (format s "~a,~d,~a,~(~a~),~a~%" b j label family (g-key-string layout)))))
  :generated)
