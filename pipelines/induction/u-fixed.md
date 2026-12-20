```lisp
(defun u-fixed ()
 (clrhash *u-seed*)
 (loop for k being the hash-keys of *u-index* using (hash-value view)
       when (integerp (u-source k)) do
       (let* ((model (u-fit (first view) 0)) (fit (and model (u-instantiate k model))))
        (when fit (setf (gethash k *u-seed*) fit))))
 (let ((*u-locations* *u-seed-locs*) (*u-fits* *u-seed*)) (u-locate)))

```