```lisp
(defun disc-move (copy id direction width)
 (let* ((roles (third copy))
        (args (if (eq direction :input)
                (list '(local.get 0) '(local.get 1) '(local.get 2 i32.const 3 i32.mul))
                (list '(local.get 0) '(local.get 1) (list 'local.get 2 'i32.const width 'i32.mul)))))
  (append (loop for i below 3 append (copy-list (nth (position i roles) args)))
          (list 'call id 'drop 'drop 'drop))))
(defun disc-staged (layout p route)
 (destructuring-bind (direction copy) route
  (let* ((width (length (second layout))) (id (length (disc-ids (third p))))
         (transfer (disc-move copy id direction width))
         (addr '(local.get 0 local.get 2 i32.const 3 i32.mul i32.add))
         (work (disc-body layout p)))
    (append
       '(local.get 0 i64.extend_i32_u local.get 2 i64.extend_i32_u i64.const 6 i64.mul i64.add
         memory.size i64.extend_i32_u i64.const 16 i64.shl i64.gt_u if i32.const 0 return end)
       addr
       (ecase direction
         (:input (append '(local.set 0) transfer work))
         (:output (append '(local.set 1) work transfer)))))))
(defun disc-path (layout p copies)
 (let* ((routes (disc-product (list '(:input :output) copies)))
        (logic (stack-logic:make-program)))
  (when routes
   (stack-logic:add-rules logic
    '((rule (minimum ?x) :- (aggregate :min ?x ?v (candidate ?index ?v)))
      (rule (winner ?k) :- (minimum ?c) (aggregate :min ?k ?i (candidate ?i ?c)))))
   (stack-logic:update logic :assert
     (loop for r in routes for i from 0 collect
       (list 'candidate i (+ (length (disc-staged layout p r))
        (* (if (eq :input (car r)) 3 (length (second layout))) (length (fourth (second r))))))))
   (nth (cdaar (stack-logic:query logic '(winner ?i))) routes))))

```