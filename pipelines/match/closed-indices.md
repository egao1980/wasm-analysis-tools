```lisp
(defun closed-indices (fs base)
  (let ((program
          (stack-logic:make-program
           :facts (append (loop for i below base collect `(effect ,i))
                          (loop for f in fs for i from base append
                            (append (list `(fn ,i)) (when (state-ops f) (list `(effect ,i)))
                                    (loop for j in (direct-calls f) collect `(edge ,i ,j)))))
           :rules '((rule (effect ?i) :- (edge ?i ?j) (effect ?j))
                    (rule (free-fn ?i) :- (fn ?i) (not (effect ?i)))))))
    (mapcar #'cdar (stack-logic:query program '(free-fn ?i))))) 

```