(in-package :cl-user)
;; Learn typed path productions from complete local observations only.
;; Neither the scoring key nor the checked replicas take part.
(defun g-context (arity plan)
 (let ((count (assoc 'n plan)))
  (list arity (second count) (length (third count)) (if (assoc 'r plan) 1 0))))
(defun g-buffers (plan)
 (loop for (role . rest) in plan when (member role '(x y)) collect rest))
(defun g-relative (count-path buffer)
 (destructuring-bind (width path) buffer
  (let ((common (or (mismatch path count-path) 0)))
   (list width common (subseq path common)))))
(defun g-expand (count-path rule)
 (destructuring-bind (width keep suffix) rule
  (list width (append (subseq count-path 0 keep) suffix))))
(defun g-distinct (a b)
 (destructuring-bind (wa pa) a
  (destructuring-bind (wb pb) b
   (let* ((k (mismatch pa pb)) (oa (and k (nth k pa))) (ob (and k (nth k pb))))
    (and oa ob (or (zerop k)
      (<= (+ oa (if (= (1+ k) (length pa)) wa 4)) ob)
      (<= (+ ob (if (= (1+ k) (length pb)) wb 4)) oa)))))))
(defun g-induce (holdout out)
 (let ((rules (make-hash-table :test #'equal)))
  (loop for (name arity app h) in *g-cases*
    for plan = (second h) for leaves = (g-buffers plan)
    when (and (= 2 (length leaves)) (not (uiop:string-prefix-p holdout name))) do
     (dolist (leaf leaves)
      (pushnew (g-relative (third (assoc 'n plan)) leaf)
        (gethash (g-context arity plan) rules) :test #'equal)))
  (let ((lines nil))
   (maphash (lambda (key options)
     (loop for (width keep suffix) in options do
      (push (format nil "~a,~{~d,~}~d,~d,~{~d~^/~}" holdout key width keep suffix) lines))) rules)
   (dolist (line (sort lines #'string<)) (write-line line out)))
  rules))
(defun g-complete (arity h rules)
 (destructuring-bind (unit plan) h
  (let* ((leaves (g-buffers plan))
         (required (remove-if (lambda (s) (member (car s) '(x y))) plan))
         (path (third (assoc 'n plan)))
         (options (loop for rule in (gethash (g-context arity plan) rules)
            for leaf = (g-expand path rule)
            when (and (< (car (second leaf)) arity)
                      (every (lambda (s) (g-distinct leaf (cdr s))) required))
             collect leaf)))
   (when (< (length leaves) 2)
    (loop for a in options append
     (loop for b in options
       when (and (g-distinct a b) (or (null leaves) (member (car leaves) (list a b) :test #'equal)))
       collect (list unit (list* (cons 'x a) (cons 'y b) required))))))))
(defun g-grammar ()
 (let ((calls 0) (count 0))
  (with-open-file (out (mx "grammar.csv") :direction :output :if-exists :supersede)
   (write-line "held_out,arity,count_bytes,count_path_length,indirect,buffer_bytes,keep_prefix,append_path" out)
   (dolist (b *variants*)
    (let* ((holdout (concatenate 'string b "-")) (rules (g-induce holdout out)))
     (loop for (name arity app h) in *g-cases* when (uiop:string-prefix-p holdout name) do
      (let* ((proposals (g-complete arity h rules))
             (new (loop for p in proposals collect (make-ac :id name :hyp p :app app :name "grammar"))))
        (when new (incf count) (incf calls (length new)))
        (setf (gethash (list "loose" name) *g-banks*)
           (append (gethash (list "loose" name) *g-banks*) new)))))))
  (list count calls)))
