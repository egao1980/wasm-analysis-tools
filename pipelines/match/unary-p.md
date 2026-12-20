```lisp
(defun unary-p (f)
  (or (equal (sig f) '((param f32) (result f32)))
      (and (equal (sig f) '((param i32) (param f32) (result f32)))
           (not (loop for (op idx) on f thereis
             (and (member op '(local.get local.set local.tee)) (eql idx 0)))))))
(defun candidates (fs base)
  (loop for f in fs for i from base when (unary-p f) collect i))
(defun closure (roots fs base)
  (let ((found nil))
    (labels ((visit (i)
               (unless (member i found)
                 (assert (>= i base))
                 (push i found)
                 (mapc #'visit (direct-calls (nth (- i base) fs))))))
      (mapc #'visit roots))
    (sort found #'<)))

```