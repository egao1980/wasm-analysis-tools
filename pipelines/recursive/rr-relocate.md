```lisp
(defun rr-relocate (stem offset)
 (let* ((m (map-read stem)) (fs (map-fields m 'func)))
  (assert (and (every (lambda (x) (member (car x) '(type func export import))) m)
     (equal (map-fields m 'import) '((import "env" "memory" (memory 1))))
     (equal (map-fields m 'export) `((export "run" (func ,(1- (length fs))))))))
  (loop for f in fs collect
   (cons 'func (loop for x in (cddr f) for prev in (cons nil (cddr f))
                    collect (if (eq prev 'call) (+ x offset) x))))))
(defun rr-wrapper (d a b)
 `(func (param i32 i32 i32) (result i32) (local i32 i64 i64)
   local.get 0 i64.extend_i32_u local.get 2 i64.extend_i32_u i64.const 3 i64.mul i64.add local.set 4
   local.get 1 i64.extend_i32_u local.get 2 i64.extend_i32_u i64.add
   local.get 2 i64.extend_i32_u i64.const 3 i64.mul i64.const 3 i64.add
   i64.const ,d i64.mul local.get 2 i32.const 0 i32.ne i64.extend_i32_u i64.mul i64.add local.set 5
   local.get 4 memory.size i64.extend_i32_u i64.const 16 i64.shl i64.gt_u
   local.get 5 memory.size i64.extend_i32_u i64.const 16 i64.shl i64.gt_u i32.or
   local.get 4 local.get 1 i64.extend_i32_u i64.gt_u
   local.get 5 local.get 0 i64.extend_i32_u i64.gt_u i32.and i32.or
   if i32.const 0 return end local.get 2 i32.eqz if i32.const 1 return end
   local.get 1 local.get 2 i32.add
   local.get 2 i32.const 3 i32.mul i32.const 3 i32.add i32.const ,(1- d) i32.mul i32.add local.set 3
   local.get 3 local.get 0 local.get 2 i32.const 3 i32.mul memory.copy
   local.get 3 local.get 3 i32.const 3 i32.add local.get 2 call ,a
   i32.eqz if unreachable end
   local.get 3 i32.const 3 i32.add local.get 1 local.get 2 call ,b))
(defun rr-link (stem d x y)
 (let* ((a (rr-relocate x 0)) (b (rr-relocate y (length a)))
        (stop (+ (length a) (length b))))
  (map-emit (concatenate 'string stem "-calls")
   `((import "env" "memory" (memory 1))
     (import "left" "run" (func (param i32 i32 i32) (result i32)))
     (import "right" "run" (func (param i32 i32 i32) (result i32)))
     ,(rr-wrapper d 0 1) (export "run" (func 2))))
  (let* ((run (rr-wrapper d (1- (length a)) (1- stop)))
         (saved (map-emit stem `((import "env" "memory" (memory 1)) ,@a ,@b ,run
                    (export "run" (func ,stop))))))
    (assert (equal (append a b) (butlast (rr-relocate stem 0))))
    saved)))
(defun rr-job (d)
 (let* ((*map-home* *rr*) (*disc-dir* *rr*) (base (rr-stage-library))
        (library (append base
          (loop for i from 1 below d for name = (format nil "apps/job~d" i)
             do (with-open-file (s (map-path (format nil "checks/job~d" i) ".txt"))
                    (assert (equal name (read-line s))))
             collect (list name :end (rr-job-spec i) i))))
        (e (rr-job-spec d)) (routes (rr-find library e d))
        (cold (rr-find base e d)) (chosen (first routes))
        (stem (format nil "apps/job~d" d)))
  (assert chosen)
  (let* ((ids (mapcar #'first chosen)) (saved (apply #'rr-link stem d ids)))
   (with-open-file (s (map-path stem ".tsv") :direction :output :if-exists :supersede)
    (format s "~a~c~a~c~a~c~d~c~d~c~d~%" stem #\Tab (first ids) #\Tab (second ids)
       #\Tab (length cold) #\Tab (length routes) #\Tab (second saved)))
   (list saved ids (length cold) (length routes)))))

```