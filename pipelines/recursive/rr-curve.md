```lisp
(defun rr-curve ()
 (let* ((*disc-dir* *rr*) (*map-home* *rr*)
        (base (map-bank)) (loops (disc-loops)))
   (with-open-file (s (map-path "checks/curve" ".csv") :direction :output :if-exists :supersede)
    (format s "round,arm,task,bank,solved,bytes,candidates,donors~%")
    (loop for i from 1 to 4 for bank = (rr-bank base i "recursive") collect
      (loop for stem in (rr-tasks 4) for spec = (rr-path "requests" stem)
       for app = (rr-file (format nil "at~d" i) stem)
       count
        (multiple-value-bind (p l stats) (disc-plan spec bank loops)
         (let ((size (when p (second (disc-save app l p bank)))))
          (format s "~d,at~d,~a,~d,~d,~d,~d,~{~d~^+~}~%" i i stem (length bank)
                  (if p 1 0) (or size 0) (getf stats :plans) (when p (disc-ids (third p))))
          p)))))))
(defun rr-grid ()
 (let* ((*map-home* *rr*) (*disc-dir* *rr*) (base (map-bank))
        (banks (cons base (loop for i from 1 to 4 collect (rr-bank base i "recursive"))))
        (indices (mapcar #'rr-deep-index banks)) (skip (apply #'append *rounds*))
        (scores (make-list 6 :initial-element 0)) (n 0))
   (with-open-file (s (map-path "checks/grid" ".csv") :direction :output :if-exists :supersede)
     (format s "y,u,v,cold,seeded,after1,after2,after3,deep~%")
     (loop for i from -4 to 4 do (loop for j from -4 to 4 do (loop for k from -4 to 4
       for weights = (list i j k)
       unless (or (equal weights '(0 0 0)) (member weights skip :test #'equal)) do
       (let* ((v (subseq (rr-row weights) 0 3))
              (hits (loop for idx in indices collect (if (gethash v (second idx)) 1 0)))
              (deep (if (or (plusp (car hits)) (not (eq base (rr-expand (append v '(0 0)) base (car indices))))) 1 0))
              (bits (append hits (list deep))))
         (incf n) (setf scores (mapcar #'+ scores bits))
         (format s "~d,~d,~d,~{~d~^,~}~%" i j k bits))))))
   (list n scores)))
(defun rr-packed ()
 (let* ((*map-home* *rr*) (*disc-dir* *rr*) (bank (rr-bank (map-bank) 4 "recursive"))
        (rows (mapcar #'rr-row '((1 1 1) (2 2 1) (2 3 -3)))))
   (disc-make "requests/packed" rows nil 3)
   (disc-build "requests/packed" "apps/packed" bank (disc-loops))))

```