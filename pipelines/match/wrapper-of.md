```lisp
(defun wrapper-of (f)
  (let ((instructions (nthcdr (+ 2 (length (sig f))) f)))
    (when (and (= 4 (length instructions)) (eq 'local.get (first instructions))
               (eq 'call (third instructions)))
      (fourth instructions))))

```