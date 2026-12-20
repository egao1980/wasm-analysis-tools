```lisp
(defun disc-uses (group formula)
 (loop for j in group append (copy-list (first (nth j formula)))))
(defun disc-caches (group formula)
 (let ((uses (disc-uses group formula)))
   (disc-subsets (remove-if (lambda (x) (= 1 (count x uses :test #'equal)))
                            (remove-duplicates uses :test #'equal)))))
(defun disc-space (schedules alternatives)
 (let ((forms (disc-product alternatives)))
  (loop for (groups donor) in schedules append
   (loop for f in forms append
    (loop for cache in (disc-product (loop for g in groups collect (disc-caches g f)))
       collect (list groups donor f cache))))))
(defun disc-address (base affine index)
 (destructuring-bind (a b c) affine
  (append (list 'local.get base 'local.get index)
   (unless (= a 1) (list 'i32.const a 'i32.mul)) '(i32.add)
   (unless (zerop b) (append '(local.get 2)
      (unless (= b 1) (list 'i32.const b 'i32.mul)) '(i32.add)))
   (unless (zerop c) (list 'i32.const c 'i32.add)))))
(defun disc-call (leaf ids)
 (append (loop for i in (second leaf) append (list 'local.get (+ 5 i)))
         (list 'call (position (first leaf) ids))))
(defun disc-value (op cache ids)
 (destructuring-bind (leaves combine bias shift) op
   (append (loop for x in leaves for tmp = (position x cache :test #'equal)
             append (if tmp (list 'local.get (+ 8 tmp)) (disc-call x ids)))
           (when combine (list combine))
           (unless (zerop bias) (list 'i32.const bias 'i32.add))
           (list 'i32.const shift 'i32.shr_s))))
(defun disc-emit-pass (layout group donor formula cache ids)
 (let* ((back (< (caar donor) 0)) (index (if back 4 3)))
  `(,@(if back '(local.get 2) '(i32.const 0)) local.set 3
    ,(fifth donor)
    ,@(when back '(local.get 3 i32.const 1 i32.sub local.set 4))
    ,@(loop for r in (first layout) for i from 5 append
       (append (disc-address 0 r index) (list 'i32.load8_u 'local.set i)))
    ,@(loop for expr in cache for i from 8 append
       (append (disc-call expr ids) (list 'local.set i)))
    ,@(loop for j in group append
       (append (disc-address 1 (nth j (second layout)) index)
              (disc-value (nth j formula) cache ids) '(i32.store8)))
    ,@(second (first donor)) ,@(sixth donor))))
(defun disc-ids (formula)
 (sort (remove-duplicates (loop for row in formula append (mapcar #'first (first row)))) #'<))
(defun disc-body (layout plan)
 (destructuring-bind (groups donor f caches) plan
  (loop with ids = (disc-ids f) for g in groups for cache in caches append
   (disc-emit-pass layout g donor f cache ids))))
(defun disc-cost (layout plan bank)
 (let* ((body (disc-body layout plan)) (ids (disc-ids (third plan))))
   (+ (length body)
      (loop for (op id) on body when (eq op 'call)
         sum (length (third (assoc (nth id ids) bank)))))))
(defun disc-pick (layout space bank)
 (assert space)
 (let ((p (stack-logic:make-program)))
  (stack-logic:add-rules p
    '((rule (cheapest ?a) :- (aggregate :min ?a ?c (option ?i ?c)))
      (rule (pick ?k) :- (cheapest ?a) (aggregate :min ?k ?i (option ?i ?a)))))
  (stack-logic:update p :assert (loop for plan in space for i from 0
            collect (list 'option i (disc-cost layout plan bank))))
  (let ((answers (stack-logic:query p '(pick ?i))))
   (assert (= 1 (length answers)))
   (nth (cdaar answers) space))))

```