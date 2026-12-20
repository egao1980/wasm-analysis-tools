```lisp
(defun cx-package (lib base-count)
 (let* ((*map-home* *cx*)
        (names (loop for n from 1 to (cxlib-counter lib) collect (format nil "k~d" n)))
        (deps (remove-duplicates (loop for name in names append
             (cx-deps (third (gethash name (cxlib-defs lib))))) :test #'equal))
        (links (append (remove-if-not #'symbolp deps) names))
        (defs (cx-defs links lib nil)))
    (with-open-file (s (map-path "bank/all" ".tsv") :direction :output :if-exists :supersede)
     (format s "export~csource~cparameters~ctemplate~cbody~%" #\Tab #\Tab #\Tab #\Tab)
     (let ((*print-pretty* nil))
       (loop for name in names for (src n body p) = (gethash name (cxlib-defs lib))
        do (format s "~a~c~a~c~d~c~s~c~s~%" name #\Tab src #\Tab n #\Tab p #\Tab body))))
    (let* ((saved (map-emit "bank/all"
      (append defs
        (loop for name in links for i from 0 unless (symbolp name) collect `(export ,name (func ,i))))))
       (fs (map-fields (map-read "bank/all") 'func)))
     (assert (= (length fs) (length links)))
     (list base-count (length names) saved))))
(defun cx-audit ()
 (let* ((*map-home* *cx*) (*disc-dir* *cx*) (tasks (cx-tasks))
        (cat (cx-catalog)) (donor (find 1 (disc-loops) :key #'caar))
        (base (cxlib-counter (cx-base cat)))
        (prior (cxlib-counter (cx-base (remove-if (lambda (x) (search "recursive" (first x))) cat)))))
   (with-open-file (s (map-path "checks/roundaudit" ".csv") :direction :output :if-exists :supersede)
    (format s "mask,task,raw,cost,bytes,sources,templates~%")
    (loop for mode from 1 to 3 do
     (dolist (mask '(0 30 29 27 23 15 31))
       (let ((lib (cx-base cat)))
        (if (= mode 3)
          (loop for step from 1 to 3 do
           (loop for (id domain round tree) in tasks
            when (and (= round step) (logbitp domain mask)) do (cx-learn lib id tree nil)))
          (cx-teach lib tasks mask (1+ mode)))
        (loop for (id domain r tree) in tasks
          when (and (= r 4) (or (= mask 31) (= mask (logxor 31 (ash 1 domain))))) do
          (destructuring-bind (cost body) (cx-cover tree lib)
           (let ((num (+ (* 100 mode) mask)))
            (multiple-value-bind (size sources) (cx-build (cx-stem num id) body lib donor)
             (format s "~d,~a,~d,~d,~d,~{~a~^|~},~d~%" num id (cx-size tree) cost size sources (cxlib-counter lib))))))))))
   (list prior (cx-package (cx-teach (cx-base cat) tasks 31 4) base))))

```