(defvar *r-used* (make-hash-table :test #'equal))
(defun r-tag (plan) (format nil "~{~(~a~)~^_~}" (loop for (op k) in plan collect (format nil "~a~d" op k))))

(defun r-filter (q pool k)
 (let ((expected (r-test q k)))
  (assert expected)
  (remove-if-not (lambda (c) (equal expected (r-test c k))) pool)))
(defun r-best (pool)
 ;; Minimize the expected remaining population under uniform candidate priors.
 (let ((score (expt (length pool) 2)) (best nil))
  (loop for k in (append (loop for i from 24 below 88 collect i) (loop for i from 8 below 16 collect i)) do
    (let ((bins (make-hash-table :test #'equal)))
     (loop for c in pool do (incf (gethash (r-test c k) bins 0)))
     (let ((cost (loop for count being the hash-values of bins sum (* count count))))
      (when (< cost score) (setf score cost best k))
      (when (= score (length pool)) (return)))))
  best))

(defun r-solve (q pool method &optional learned)
 ;; Hypotheses are ordered by the shuffled public trial list, never by the key.
 (let* ((start (if (member method '(:two :sparse)) 2 8))
        (h (if (eq method :native)
             (remove-if-not (lambda (c) (equal (ac-hyp c) '(:direct "xyn"))) pool) pool))
        (asked nil) (audit 0))
   (dotimes (k start) (when h (setf h (r-filter q h k))))
   (let ((prior (length h)))
    (when (eq method :transfer)
     (dolist (k learned) (push k asked) (setf h (r-filter q h k))))
    (when (member method '(:sparse :active :guard :transfer))
     (loop repeat (- 3 (length asked)) while (cdr h) for k = (r-best h) while k do
      (push k asked) (setf h (r-filter q h k))))
    (let ((first (car h)) (survivors (length h)))
     ;; Independent acceptance gate. Use at most five hypotheses in ranked order.
     (loop for k from 16 below 24 while h
      do (setf h (r-filter q (subseq h 0 (min 5 (length h))) k)))
     (when (eq method :guard)
       (loop for k from 24 below 32 while h unless (member k asked) do
         (incf audit) (setf h (r-filter q h k))))
     (list first (car h) prior survivors (nreverse asked) audit)))))

(defun a-key ()
 (let ((map (make-hash-table :test #'equal)))
  (dolist (row (cdr (m-lines "key.csv")))
   (destructuring-bind (b i id kind slots) (uiop:split-string row :separator ",")
    (setf (gethash (list b (parse-integer i)) map) (list id kind slots))))
  map))
(defun r-run (method)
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
      (gethash (list method (first (gethash (list b j) key))) *r-shelf*)) 'vector)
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
           (destructuring-bind (top pick prior survivors asked audit) (r-solve q pool :transfer (aref learned i))
            (when pick (setf (gethash (r-tag (ac-hyp pick)) *r-used*) (ac-hyp pick)))
            (format s "~(~a~),~a,~a,~a,~d,~{~a,~}~(~a~),~a,~a,~a,~d,~d,~{~d~^+~},~d,~d~%"
              trial cross a b i target method (if top (ac-id top) "-")
              (if pick (ac-id pick) "-") (if pick (r-tag (ac-hyp pick)) "-")
              prior survivors asked audit (- *a-calls* calls)))))))))))
  *a-calls*))


(defun r-search ()
 (clrhash *r-used*)
 (setf *a-queries* (mapcar #'a-original *variants*))
 (let ((calls (mapcar #'r-run *r-methods*)))
  (maphash (lambda (tag h) (r-emit h "adapters" tag)) *r-used*)
  (list calls (hash-table-count *r-used*))))
