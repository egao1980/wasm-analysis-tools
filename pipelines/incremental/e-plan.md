```lisp
(defun e-plan (index keys)
  (let* ((*bank-index* index) (*known* keys) (allowed (key-selection)))
    (list (hplan (lambda (k) (and (gethash k *key-id*) (known-ref k))))
          (hplan (lambda (k) (and (gethash (gethash k *key-id*) allowed) (known-ref k)))))))

```