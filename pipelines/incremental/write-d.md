```lisp
(defun write-d (keys)
 (let ((types (mapcar #'infer-key keys)) (*print-case* :downcase) (*print-pretty* nil))
  (assert (not (member nil types)))
  (with-open-file (s (merge-pathnames "shapes.tsv" *out-dir*) :direction :output :if-exists :supersede)
   (format s "id~cparams~cresult~cops~csites~csource~cwat~%" #\Tab #\Tab #\Tab #\Tab #\Tab #\Tab)
   (loop for k in keys for r in types for i from 0 for hit = (known-ref k) do
    (format s "~d~c~{~a~^,~}~c~a~c~d~c~d~c~a~c~s~%" i #\Tab (first k) #\Tab r #\Tab (operations (second k)) #\Tab (length (occ k)) #\Tab
      (if hit (format nil "~a.~a" (first hit) (second hit)) "") #\Tab (second k))))
  (emit-module "shapes" (loop for k in keys for r in types for i from 0 append
    (list (fragment-fn k r) `(export ,(format nil "f~d" i) (func ,i)))) nil)))
(defun write-d-probes ()
 (let ((probe-fns nil) (i -1))
   (with-open-file (s (merge-pathnames "probes.tsv" *out-dir*) :direction :output :if-exists :supersede)
    (format s "probe~cid~cparent~csource~cname~cvars~%" #\Tab #\Tab #\Tab #\Tab #\Tab)
    (loop for k in *known* for (src name result) = (known-ref k) do
     (loop for (host vars tree) in (occ k) do
      (incf i)
      (push (raw-site k result vars tree) probe-fns)
      (push `(export ,(format nil "p~d" i) (func ,i)) probe-fns)
      (format s "p~d~c~d~c~d~c~a~c~a~c~{~d~^,~}~%" i #\Tab (gethash k *key-id*) #\Tab host #\Tab src #\Tab name #\Tab vars))))
   (emit-module "probes" (nreverse probe-fns) nil)))



```