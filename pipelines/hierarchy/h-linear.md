```lisp
(defun h-linear (raw)
 (not (intersection '(block loop if br br_if end else memory.copy memory.fill) raw)))
(defun h-load ()
 (clrhash *h-lib*) (clrhash *h-fast*)
 (let* ((items (loop for i from 1 to 12 append (u-collect i)))
        (kernels (remove-duplicates (mapcar #'third items) :test #'equal))
        (m (stack-wasm:validate-module (stack-wasm:read-wasm (merge-pathnames "induced.wasm" *u-home*))))
        (*fields* (mod-fields m)))
  (assert (= 497 (length kernels)))
  (setf *h-info* (make-array 497) *h-funcs* (make-array 497))
  (loop for code in kernels for f in (fields-of 'func) for n from 0
        for samples = (remove-if-not (lambda (r) (equal (third r) code)) items)
        for first = (loop for item in samples minimize (parse-integer (first item) :start 1 :end 3))
        do (u-check-body f code)
           (setf (aref *h-info* n) first
                 (aref *h-funcs* n) (cons 'func (cddr f)))
           (loop for (label k) in samples when (= first (u-source k)) do
             (let ((model (first (gethash k *u-fits*))))
              (pushnew (list n first model) (gethash (first model) *h-lib*) :test #'equal))))
  (loop for k being the hash-keys of *u-index* using (hash-value view)
        when (h-linear (second k)) do
    (loop for (n first model) in (gethash (first view) *h-lib*) for fit = (u-instantiate k model)
          when (and fit (every (lambda (x) (eq x :nowrap)) (fourth fit)))
          do (let ((prev (gethash k *h-fast*)))
                (when (or (null prev) (< first (second prev)) (and (= first (second prev)) (< n (first prev))))
                  (setf (gethash k *h-fast*) (list n first fit))))))
  (list (hash-table-count *h-lib*) (hash-table-count *h-fast*)
        (loop for i from 1 to 12 collect (count i *h-info*)))))

```