(defun a-key ()
 (let ((map (make-hash-table :test #'equal)))
  (dolist (row (cdr (m-lines "key.csv")))
   (destructuring-bind (b i id kind slots) (uiop:split-string row :separator ",")
    (setf (gethash (list b (parse-integer i)) map) (list id kind slots))))
  map))
(defun a-run ()
  (let* ((key (a-key)) (*a-calls* 0)
         (prior-probes (loop for qs in *a-queries* collect
                                                   (map 'vector (lambda (q) (a-siblings q qs)) qs))))
    (with-open-file (s (mx "learned.csv") :direction :output :if-exists :supersede)
      (write-line "query,i,probe,return" s)
      (loop for b in *variants* for qs in *a-queries* for probes in prior-probes do
       (loop for ks across probes for q across qs do
        (dolist (k ks) (format s "~a,~d,~d,~d~%" b (ac-id q) k (first (a-test q k)))))))
    (with-open-file (s (mx "decisions.csv") :direction :output :if-exists :supersede)
      (write-line "trial,kind,query,bank,i,target,truth,layout,method,first,pick,adapter,before,after,probes,audit,calls" s)
      (loop for b in *variants* for v from 0
       for memory = (coerce (loop for j below 84 collect
                                                 (gethash (first (gethash (list b j) key)) *a-bank*)) 'vector)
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
             (dolist (method '(:native :two :sparse :fixed :active :guard :transfer))
               (let ((calls *a-calls*))
                 (destructuring-bind (top pick prior survivors asked audit) (a-solve q pool method (aref learned i))
                   (format s "~(~a~),~a,~a,~a,~d,~{~a,~}~(~a~),~a,~a,~a,~d,~d,~{~d~^+~},~d,~d~%"
                           trial cross a b i target method (if top (ac-id top) "-")
                           (if pick (ac-id pick) "-") (if pick (a-tag (ac-hyp pick)) "-")
                           prior survivors asked audit (- *a-calls* calls)))))))))))
    *a-calls*))
(defun a-all (prepare)
  "Evaluate the adapters using a caller-provided challenge builder."
  (m-load-assets)
  (funcall prepare)
  (loop for arity in '(2 3 4) do (mapc #'a-emit (a-hyp arity)))
  (list (a-profile) (a-run)))
