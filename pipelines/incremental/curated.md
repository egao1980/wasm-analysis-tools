```lisp
(defun curated (k)
  (find-if (lambda (m) (not (member (first m) '("catalog" "expressions") :test #'equal))) (gethash k *bank-index*)))
(defun occ (k) (gethash k (third *d*)))
(defun summarize-keys (keys)
  (list (length keys) (loop for k in keys sum (length (occ k))) (length (remove-duplicates (loop for k in keys append (mapcar #'first (occ k)))))))

(defun tree-size (e)
  (if (consp e) (1+ (loop for a in (cdr e) sum (tree-size a))) 0))
(defun local-types-of (f)
  (loop for x in (cddr f) when (and (consp x) (member (first x) '(param local))) collect (second x)))

```