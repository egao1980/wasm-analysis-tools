(in-package :cl-user)
(defun we-histograms ()
 (let* ((words (make-hash-table :test #'equal))
        (keys (remove-duplicates (loop for (_ . rows) in *db* append (map 'list #'fifth rows))))
        (bags (make-array (length *vecs*) :initial-element nil))
        (tokens (loop for k in keys collect
                   (let ((ops (cl-ppcre:all-matches-as-strings "[a-z][a-z0-9_.]+" (aref *texts* k))))
                    (loop for op in ops collect
                     (or (gethash op words) (setf (gethash op words) (hash-table-count words))))))))
  (loop for k in keys for ids in tokens
        for v = (make-array (hash-table-count words) :element-type 'single-float :initial-element 0f0)
        do (dolist (id ids) (incf (aref v id))) (setf (aref bags k) v))
  bags))
(defvar *bags*)
(defvar *bow-cache*)
(defun we-bow (a b)
  (let ((s (aref *bow-cache* a b)))
    (if (>= s 0) s
        (let ((x (float (stack-rag:cosine-similarity (aref *bags* a) (aref *bags* b)) 1f0)))
          (setf (aref *bow-cache* a b) x (aref *bow-cache* b a) x)))))
(defun we-gate (q r x)
 (if (= (sixth q) (sixth r)) x (- (float x 1d0) 3d0)))
(defun we-audit ()
 (with-open-file (out (we-path "build/audit.tsv") :direction :output :if-exists :supersede)
  (loop for typed in '(nil t) do
   (let ((*typed* typed))
    (loop for b in *builds* do
     (loop for row in (we-rows b) for (id rt args) in (we-read-forms "build/sigs.sexp") do
      (assert (equal id (first row)))
      (format out "~a~c~a~c~a~c~a~c~{~a~^,~}~c~{~a~^,~}~%"
       b #\Tab id #\Tab (if typed rt "int") #\Tab (length args) #\Tab
       (loop for p in *probes* append (if typed (mapcar #'we-coerce-arg args p) (subseq p 0 (length args))))
       #\Tab (seventh row))))))))
