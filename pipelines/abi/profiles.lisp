(in-package :cl-user)
(defvar *a-bank*)
(defvar *a-queries*)
(defun a-profile ()
 (setf *a-bank* (make-hash-table :test #'equal) *a-queries* (mapcar #'a-original *variants*) *a-calls* 0)
 (loop for f in (sort (directory (mx "bank/*.wasm")) #'string< :key #'namestring)
  for name = (pathname-name f) for pool = (a-bank name) do
  (setf (gethash name *a-bank*) pool)
  (loop for c in pool do (loop for k below 8 while (a-test c k))))
 (loop for q in *a-queries* do (loop for c across q do
    (loop for k below 16 do (assert (a-test c k)))))
 (list (hash-table-count *a-bank*) *a-calls*))
