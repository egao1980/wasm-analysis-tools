(in-package :cl-user)
(defvar *g-used* (make-hash-table :test #'equal))
(defun g-eligible (pool method)
  (loop for c in pool for h = (ac-hyp c)
        unless (and (not (eq method :grammar)) (equal (ac-name c) "grammar"))
        when (if (eq method :legacy) (symbolp (first h))
                 (and (integerp (first h)) (or (not (eq method :flat))
                                               (every (lambda (slot) (<= (length (third slot)) 2)) (second h))))) collect c))
(defun g-filter (q pool k)
 (let ((expected (g-test q k)))
  (assert expected)
  (remove-if-not (lambda (c) (equal expected (g-test c k))) pool)))
(defun g-best (pool)
 ;; Minimize the expected remaining population under uniform candidate priors.
 (let ((score (expt (length pool) 2)) (best nil))
  (loop for k in (append (loop for i from 24 below 88 collect i) (loop for i from 8 below 16 collect i)) do
    (let ((bins (make-hash-table :test #'equal)))
     (loop for c in pool do (incf (gethash (g-test c k) bins 0)))
     (let ((cost (loop for count being the hash-values of bins sum (* count count))))
      (when (< cost score) (setf score cost best k))
      (when (= score (length pool)) (return)))))
  best))

(defun g-solve (q pool method &optional learned)
 ;; Hypotheses are ordered by the shuffled public trial list, never by the key.
 (let* ((start (if (member method '(:two :sparse)) 2 8))
        (h (if (eq method :native)
             (remove-if-not (lambda (c) (equal (ac-hyp c) '(:direct "xyn"))) pool) pool))
        (asked nil) (audit 0))
   (dotimes (k start) (when h (setf h (g-filter q h k))))
   (let ((prior (length h)))
    (when (eq method :transfer)
     (dolist (k learned) (push k asked) (setf h (g-filter q h k))))
    (when (member method '(:sparse :active :guard :transfer))
     (loop repeat (- 3 (length asked)) while (cdr h) for k = (g-best h) while k do
      (push k asked) (setf h (g-filter q h k))))
    (let ((first (car h)) (survivors (length h)))
     ;; Independent acceptance gate. Use at most five hypotheses in ranked order.
     (loop for k from 16 below 24 while h
      do (setf h (g-filter q (subseq h 0 (min 5 (length h))) k)))
     (when (eq method :guard)
       (loop for k from 24 below 32 while h unless (member k asked) do
         (incf audit) (setf h (g-filter q h k))))
     (list first (car h) prior survivors (nreverse asked) audit)))))

(in-package :cl-user)
(defun a-key ()
 (let ((map (make-hash-table :test #'equal)))
  (dolist (row (cdr (m-lines "key.csv")))
   (destructuring-bind (b i id kind slots) (uiop:split-string row :separator ",")
    (setf (gethash (list b (parse-integer i)) map) (list id kind slots))))
  map))
(defun g-run (folder)
  (let* ((key (a-key)) (*a-calls* 0)
         (prior-probes (loop for qs in *a-queries* collect
                                                   (map 'vector (lambda (q) (a-siblings q qs)) qs))))
    (with-open-file (s (mx "learned.csv") :direction :output :if-exists :supersede)
      (write-line "query,i,probe,return" s)
      (loop for b in *variants* for qs in *a-queries* for probes in prior-probes do
       (loop for ks across probes for q across qs do
        (dolist (k ks) (format s "~a,~d,~d,~d~%" b (ac-id q) k (first (a-test q k)))))))
    (with-open-file (s (mx (format nil "~a.csv" folder)) :direction :output :if-exists :supersede)
      (write-line "trial,kind,query,bank,i,target,truth,layout,method,first,pick,adapter,before,after,probes,audit,calls" s)
      (loop for b in *variants* for v from 0
       for memory = (coerce (loop for j below 84 collect
                                                 (gethash (list folder (first (gethash (list b j) key))) *g-banks*)) 'vector)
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
             (dolist (method '(:legacy :flat :fixed :active :transfer :grammar))
               (let ((calls *a-calls*))
                 (destructuring-bind (top pick prior survivors asked audit) (g-solve q (g-eligible pool method) (if (member method '(:legacy :flat :grammar)) :transfer method) (aref learned i))
                   (when pick (setf (gethash (g-tag (ac-hyp pick)) *g-used*) (ac-hyp pick)))
                   (format s "~(~a~),~a,~a,~a,~d,~{~a,~}~(~a~),~a,~a,~a,~d,~d,~{~d~^+~},~d,~d~%"
                           trial cross a b i target method (if top (ac-id top) "-")
                           (if pick (ac-id pick) "-") (if pick (g-tag (ac-hyp pick)) "-")
                           prior survivors asked audit (- *a-calls* calls)))))))))))
    *a-calls*))

(defun g-search ()
 (clrhash *g-used*)
 (let ((calls (mapcar #'g-run '("bank" "loose"))))
  (maphash (lambda (tag h) (if (integerp (first h)) (g-emit h "adapters" tag) (a-emit h))) *g-used*)
  (list calls (hash-table-count *g-used*))))
