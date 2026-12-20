(defvar *a-calls* 0)
(defvar *a-queries*)
(defun a-input (k)
 ;; Generic mutation pool. Complement one byte of either uniform seed.
 (if (< k 24) (m-probe k)
  (multiple-value-bind (pos side) (floor (- k 24) 2)
   (destructuring-bind (n v) (m-probe side)
    (setf (aref v (+ 64 pos)) (logxor 255 (aref v (+ 64 pos))))
    (list n v)))))

(defstruct ac id hyp app name (cache (make-array 88 :initial-element :unknown)))
(defun a-original (b)
 (let ((app (x-app (stack-wasm:read-wasm (asdf-wasm:module-bytes "loop-assets" b)))))
  (coerce (loop for i below 60 collect (make-ac :id i :app app)) 'vector)))
(defun x-call (app h k &optional original)
 (incf *a-calls*)
 (destructuring-bind (n bytes) (a-input k)
  (let* ((mem (stack-wasm:instance-export app "memory"))
         (before (x-bytes 7168 193)))
    (replace before bytes :start1 4096)
    (stack-wasm:memory-write mem 0 before)
    (when h (stack-wasm:memory-write mem 12288 (x-pack h n before)))
    (handler-case
     (let* ((res (if original (stack-wasm:invoke app (mf original) (list 4160 4608 n) :fuel 3000000)
                           (stack-wasm:invoke app "f" (list 12288 n) :fuel 3000000)))
            (after (stack-wasm:memory-read mem 0 7168)))
      (when (or original (and (not (mismatch before after :end1 4608 :end2 4608))
                  (not (mismatch before after :start1 5120 :start2 5120 :end1 5600 :end2 5600))))
       (list (ldb (byte 32 0) (first res))
          (loop for i from 4608 below 5120 unless (= (aref before i) (aref after i))
           collect (list (- i 4608) (aref after i))))))
     (stack-wasm:wasm-trap () nil)))))
(defun a-test (c k)
 (let ((v (aref (ac-cache c) k)))
  (if (eq v :unknown)
   (setf (aref (ac-cache c) k)
      (x-call (ac-app c) (ac-hyp c) k (when (integerp (ac-id c)) (ac-id c)))) v)))
(defvar *x-shelf* (make-hash-table :test #'equal))

(defparameter *c-methods* '(:changes :certain :first :both :branch :transfer))
(defun c-shelf ()
  (clrhash *x-shelf*)
  (loop for (dir id plan) in *x-results* when (and plan (equal dir "bank")) do
    (let* ((app (x-app (stack-wasm:read-wasm (mx (format nil "bank/~a.wasm" id)) :names nil)))
           (candidate (make-ac :id id :app app :hyp plan))
           (tied (= 1 (c-meta id 7))) (changed (= 1 (c-meta id 6))))
      (setf (gethash (list :first id) *x-shelf*) (list candidate)
            (gethash (list :both id) *x-shelf*)
            (if tied (list candidate (make-ac :id id :app app :hyp (c-exchange plan))) (list candidate))
            (gethash (list :branch id) *x-shelf*)
            (if tied (list candidate (make-ac :id id :app app :hyp (c-branch id plan))) (list candidate))
            (gethash (list :transfer id) *x-shelf*)
            (let ((v (c-transfer id plan))) (when v (list (make-ac :id id :app app :hyp v))))
            (gethash (list :certain id) *x-shelf*) (unless tied (list candidate))
            (gethash (list :changes id) *x-shelf*) (when changed (list candidate)))))
  (hash-table-count *x-shelf*))
(defun a-filter (q pool k)
 (let ((expected (a-test q k)))
  (assert expected)
  (remove-if-not (lambda (c) (equal expected (a-test c k))) pool)))
(defun a-best (pool)
 ;; Minimize the expected remaining population under uniform candidate priors.
 (let ((score (expt (length pool) 2)) (best nil))
  (loop for k in (append (loop for i from 24 below 88 collect i) (loop for i from 8 below 16 collect i)) do
    (let ((bins (make-hash-table :test #'equal)))
     (loop for c in pool do (incf (gethash (a-test c k) bins 0)))
     (let ((cost (loop for count being the hash-values of bins sum (* count count))))
      (when (< cost score) (setf score cost best k))
      (when (= score (length pool)) (return)))))
  best))
(defun a-siblings (q module)
 ;; Classify collisions inside the query library, independently of any donor bank.
 (let ((group (coerce module 'list)) (probes nil))
  (dotimes (k 8) (setf group (a-filter q group k)))
  (loop repeat 3 while (cdr group) for k = (a-best group) while k do
    (push k probes) (setf group (a-filter q group k)))
  (nreverse probes)))

(defvar *x-used* (make-hash-table :test #'equal))
(defun xm-filter (q pool k)
 (let ((expected (a-test q k)))
  (assert expected)
  (remove-if-not (lambda (c) (equal expected (a-test c k))) pool)))
(defun xm-best (pool)
 ;; Minimize the expected remaining population under uniform candidate priors.
 (let ((score (expt (length pool) 2)) (best nil))
  (loop for k in (append (loop for i from 24 below 88 collect i) (loop for i from 8 below 16 collect i)) do
    (let ((bins (make-hash-table :test #'equal)))
     (loop for c in pool do (incf (gethash (a-test c k) bins 0)))
     (let ((cost (loop for count being the hash-values of bins sum (* count count))))
      (when (< cost score) (setf score cost best k))
      (when (= score (length pool)) (return)))))
  best))

(defun xm-solve (q pool method &optional learned)
 ;; Hypotheses are ordered by the shuffled public trial list, never by the key.
 (let* ((start (if (member method '(:two :sparse)) 2 8))
        (h (if (eq method :native)
             (remove-if-not (lambda (c) (equal (ac-hyp c) '(:direct "xyn"))) pool) pool))
        (asked nil) (audit 0))
   (dotimes (k start) (when h (setf h (xm-filter q h k))))
   (let ((prior (length h)))
    (when (eq method :transfer)
     (dolist (k learned) (push k asked) (setf h (xm-filter q h k))))
    (when (member method '(:sparse :active :guard :transfer))
     (loop repeat (- 3 (length asked)) while (cdr h) for k = (xm-best h) while k do
      (push k asked) (setf h (xm-filter q h k))))
    (let ((first (car h)) (survivors (length h)))
     ;; Independent acceptance gate. Use at most five hypotheses in ranked order.
     (loop for k from 16 below 24 while h
      do (setf h (xm-filter q (subseq h 0 (min 5 (length h))) k)))
     (when (eq method :guard)
       (loop for k from 24 below 32 while h unless (member k asked) do
         (incf audit) (setf h (xm-filter q h k))))
     (list first (car h) prior survivors (nreverse asked) audit)))))

(defun a-key ()
 (let ((map (make-hash-table :test #'equal)))
  (dolist (row (cdr (m-lines "scoring/key.csv")))
   (destructuring-bind (b i id kind slots) (uiop:split-string row :separator ",")
    (setf (gethash (list b (parse-integer i)) map) (list id kind slots))))
  map))
(defun x-run (method)
 (let* ((key (a-key)) (*a-calls* 0)
        (prior-probes (loop for qs in *a-queries* collect
          (map 'vector (lambda (q) (a-siblings q qs)) qs))))
  (with-open-file (s (mx "learned.csv") :direction :output :if-exists :supersede)
   (write-line "query,i,probe,return" s)
   (loop for b in *variants* for qs in *a-queries* for probes in prior-probes do
    (loop for ks across probes for q across qs do
     (dolist (k ks) (format s "~a,~d,~d,~d~%" b (ac-id q) k (first (a-test q k)))))))
  (with-open-file (s (mx (format nil "~(~a~).csv" method)) :direction :output :if-exists :supersede)
   (write-line "trial,kind,query,bank,i,target,truth,layout,method,first,pick,adapter,before,after,probes,audit,calls" s)
   (loop for b in *variants* for v from 0
    for memory = (coerce (loop for j below 84 collect
      (gethash (list method (first (gethash (list b j) key))) *x-shelf*)) 'vector)
    do
    (loop for a in *variants* for u from 0 for qs in *a-queries* for learned in prior-probes unless (equal a b) do
     (loop for q across qs for i from 0 do
      (dolist (trial (if (< i 24) '(:paired :rewrite :absent) '(:paired :absent)))
       (let* ((alt (eq trial :rewrite)) (none (eq trial :absent))
              (ids (m-shuffle (coerce (loop for j below 84
                    when (if alt (>= j 24) (and (< j 60) (or (not none) (/= j i)))) collect j) 'vector)
                    (+ 5971 (* 17 u) (* 197 v))))
              (pool (loop for j across ids append (copy-list (aref memory j))))
              (cross (if (eq (< u 4) (< v 4)) (if (< u 4) "clang" "zig") "cross"))
              (target (if none '("-" "-" "-") (gethash (list b (if alt (+ 60 i) i)) key))))
         (progn
          (let ((calls *a-calls*))
           (destructuring-bind (top pick prior survivors asked audit) (xm-solve q pool :transfer (aref learned i))
            (when pick (setf (gethash (c-tag (ac-hyp pick) (c-reversed (ac-id pick))) *x-used*) (ac-hyp pick)))
            (format s "~(~a~),~a,~a,~a,~d,~{~a,~}~(~a~),~a,~a,~a,~d,~d,~{~d~^+~},~d,~d~%"
              trial cross a b i target method (if top (ac-id top) "-")
              (if pick (ac-id pick) "-") (if pick (c-tag (ac-hyp pick) (c-reversed (ac-id pick))) "-")
              prior survivors asked audit (- *a-calls* calls)))))))))))
  *a-calls*))


(defun x-search ()
 (clrhash *x-used*)
 (setf *a-queries* (mapcar #'a-original *variants*))
 (let ((calls (mapcar #'x-run *c-methods*)))
  (c-plans)
  (list calls (hash-table-count *x-used*))))
