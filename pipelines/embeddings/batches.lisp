(in-package :cl-user)
(defun we-other (row)
 (format nil "~d inputs | ~{~a~^ ~}" (third row) (subseq (seventh row) 32 64)))
(defun we-corpus ()
 (remove-duplicates
  (concatenate 'vector (we-strings) (loop for b in *builds* append (mapcar #'we-other (we-rows b))))
  :test #'equal :from-end t))
(defvar *texts*)
(defun we-batches (backend &optional (limit 24) (offset 0))
  (let* ((all (length *texts*)) (*print-pretty* nil) (*print-length* nil) (*print-level* nil))
    (loop for start from offset below all by limit
          for end = (min all (+ start limit))
          for inputs = (coerce (subseq *texts* start end) 'list)
          for path = (we-path (format nil "vectors/b~4,'0d.sexp" start))
          unless (probe-file path) do
           (let ((vecs (we-embed backend inputs)))
             (loop for v in vecs do
               (assert (and (= (length v) 1024) (< 0.001 (stack-rag:cosine-similarity v v) 1.01))))
             (with-open-file (s path :direction :output :if-exists :error)
               (mapc (lambda (txt vec) (print (list txt vec) s)) inputs vecs))))
    all))
