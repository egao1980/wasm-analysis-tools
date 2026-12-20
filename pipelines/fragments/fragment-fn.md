```lisp
(defun fragment-fn (k result) `(func (param ,@(first k)) (result ,result) ,(second k)))
(defun make-catalog ()
  (with-open-file (s (merge-pathnames "expressions.tsv" *out-dir*) :direction :output :if-exists :supersede)
   (let ((*print-pretty* nil) (*print-case* :downcase))
    (format s "id~cparams~cresult~cops~cresize~cphoton~cmaximal~cwat~%" #\Tab #\Tab #\Tab #\Tab #\Tab #\Tab #\Tab)
    (loop for k in *keys* for r in *results* for i from 0 do
      (format s "~d~c~{~a~^,~}~c~a~c~d~c~{~a~^,~}~c~{~a~^,~}~c~d~c~s~%"
        i #\Tab (first k) #\Tab r #\Tab (operations (second k)) #\Tab
        (mapcar #'first (gethash k *ta*)) #\Tab (mapcar #'first (gethash k *tb*)) #\Tab
        (if (member k *maximal* :test #'equal) 1 0) #\Tab (second k)))))
  (emit-module "expressions" (loop for k in *keys* for r in *results* for i from 0 append
                         (list (fragment-fn k r) `(export ,(format nil "f~d" i) (func ,i)))) nil))

```