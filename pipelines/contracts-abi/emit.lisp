(in-package :cl-user)
(defun c-tag (plan reverse) (format nil "~a-~d" (x-id plan) (if reverse 1 0)))
(defun c-meta (id field) (parse-integer (nth field (gethash id *c-metadata*))))
(defun c-reversed (id) (= (c-meta id 2) 1))
(defun c-exchange (h)
 (loop for rows in h collect
  (loop for (a b w op lit step) in rows collect
    (list a b w (case op (:x :y) (:y :x) (t op)) lit step))))
(defun x-app (mod)
 (stack-wasm:instantiate (make-instance 'wasm-backend-lisp:lisp-engine) mod))
(defun x-bytes (n &optional (value 0))
 (make-array n :element-type '(unsigned-byte 8) :initial-element value))
(defun x-get (bytes at width)
 (loop for k below width sum (ash (aref bytes (+ at k)) (* 8 k))))
(defun x-set (bytes at width value)
 (dotimes (k width) (setf (aref bytes (+ at k)) (ldb (byte 8 (* k 8)) value))))
(in-package :cl-user)
;; Compile the observed store equations. The backend has no record vocabulary.
(defun c-emit (plan reversed)
 (let* ((tag (c-tag plan reversed))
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
           (line "  ~a call $invoke
  i32.const 12288 i32.const 65536 i32.const 2048 memory.copy
  i32.const 65536 i32.const 0 i32.const 2048 memory.fill
  local.get $y i32.load8_u))" (if reversed "local.get $n i32.const 12288" "i32.const 12288 local.get $n")))))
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

(defun c-branch (id plan)
  (let ((tied (mapcar #'parse-integer (uiop:split-string (nth 12 (gethash id *c-metadata*)) :separator "/"))))
    (loop for orig in plan for alt in (c-exchange plan) for r from 0
      collect (if (some (lambda (n) (= (mod n (length plan)) r)) tied) alt orig))))
(defun c-votes (id plan)
  (let ((build (first (uiop:split-string id :separator "-"))))
    (loop for (dir donor h) in *x-results*
          count (and (equal dir "bank") (not (uiop:string-prefix-p build donor))
                     (zerop (c-meta donor 7)) (equal h plan)))))
(defun c-transfer (id plan)
  (if (zerop (c-meta id 7)) plan
      (let* ((branch (c-branch id plan)) (old (c-votes id plan)) (new (c-votes id branch)))
        (cond ((> old new) plan) ((> new old) branch)))))

(defun c-plans ()
  (let ((emitted (make-hash-table :test #'equal)))
    (with-open-file (s (mx "adapters.csv") :direction :output :if-exists :supersede)
      (write-line "group,opaque,adapter,alternative,branch,transfer,votes_first,votes_branch" s)
      (loop for (dir id plan) in *x-results* when plan do
        (let* ((reverse (c-reversed id))
               (alt (when (= (c-meta id 7) 1) (c-exchange plan)))
               (branch (when alt (c-branch id plan)))
               (transfer (c-transfer id plan)))
          (loop for h in (remove nil (list plan alt branch)) do
           (unless (member h *x-plans* :test #'equal) (setf *x-plans* (append *x-plans* (list h))))
           (let ((name (c-tag h reverse)))
             (unless (gethash name emitted) (c-emit h reverse) (setf (gethash name emitted) t))))
          (format s "~a,~a,~{~a,~}~d,~d~%" dir id
                  (loop for h in (list plan alt branch transfer) collect (if h (c-tag h reverse) "-"))
                  (if alt (c-votes id plan) 0) (if alt (c-votes id branch) 0)))))
    (hash-table-count emitted)))
