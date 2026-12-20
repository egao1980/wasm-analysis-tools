(in-package :cl-user)
(defvar *g-banks*)

(defvar *g-cases* nil)
(defun g-tag (h) (if (integerp (first h)) (g-key-string h) (a-tag h)))
(defun g-profile ()
  (setf *g-cases* nil *g-banks* (make-hash-table :test #'equal) *g-probes* 0
        *a-queries* (mapcar #'a-original *variants*) *a-calls* 0)
  (with-open-file (s (mx "induced.csv") :direction :output :if-exists :supersede)
    (write-line "variant,opaque,queries,first,second" s)
    (loop for folder in '("bank" "loose") do
     (loop for f in (sort (directory (mx (format nil "~a/*.wasm" folder))) #'string< :key #'namestring)
      for name = (pathname-name f)
      for m = (stack-wasm:read-wasm f :names nil :comments nil)
      for app = (a-app m) do
      (multiple-value-bind (arity indirect) (g-type m)
        (let* ((prior *g-probes*) (raw (g-discover app arity indirect))
               (plans (when (and raw (assoc 'x (second (car raw)))) raw))
               (old (when (and (= arity 3) (not indirect)) (a-hyp 3)))
               (cands (loop for h in (append old plans) collect
                                                        (make-ac :id name :app app :name "f" :hyp h))))
          (when (and raw (equal folder "loose")) (push (list name arity app (car raw)) *g-cases*))
          (format s "~a,~a,~d,~a,~a~%" folder name (- *g-probes* prior)
                  (if plans (g-tag (first plans)) "-") (if (cdr plans) (g-tag (second plans)) "-"))
          (setf (gethash (list folder name) *g-banks*) cands))))))
  (list (hash-table-count *g-banks*) *g-probes*))
