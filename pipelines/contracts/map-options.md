```lisp
(defun map-options (row bank)
 (loop for (id v body) in bank append
  (loop for perm in '((0 1 2) (0 2 1) (1 0 2) (1 2 0) (2 0 1) (2 1 0))
    for value = (map-affine body perm)
    for delta = (- (fourth row) (fourth v))
    when (and (equal (subseq value 0 3) (subseq row 0 3)) (typep delta '(signed-byte 32)))
    collect (list id perm delta (fifth row) (+ (length body) (if (zerop delta) 0 3))))))
(defun map-choose (row bank)
 (let ((options (map-options row bank)) (p (stack-logic:make-program)))
  (unless options (error "No donor for ~s" row))
  (stack-logic:add-rules p
    '((rule (beaten ?i) :- (route ?i ?a) (route ?j ?b) (< ?b ?a))
      (rule (beaten ?i) :- (route ?i ?a) (route ?j ?a) (< ?j ?i))
      (rule (winner ?i) :- (route ?i ?a) (not (beaten ?i)))))
  (loop for opt in options for i from 0 do (stack-logic:assert-fact p (list 'route i (fifth opt))))
  (let ((answer (stack-logic:query p '(winner ?i))))
    (assert (= 1 (length answer)))
    (nth (cdaar answer) options))))
(defun map-plan (name &optional (bank (map-bank)))
 (loop for row in (map-spec name) collect (map-choose row bank)))

```