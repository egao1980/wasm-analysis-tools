(in-package #:wasm-pair-check)
;; Congruence can share the same bit for identical terms. A difference
;; outside that case needs the actual bit-vector semantics.
(defvar *problem*)
(defvar *cache*)
(defvar *one*)
(defvar *sources*)
(defun new-bit (&optional key) (sat:cnf-ensure-variable *problem* key))
(defun clause (&rest literals) (sat:cnf-add-clause *problem* literals))
(defun both (x y)
  (cond ((or (= x (- *one*)) (= y (- *one*)) (= x (- y))) (- *one*))
        ((or (= x *one*) (= x y)) y) ((= y *one*) x)
        (t (let ((z (new-bit)))
             (clause (- z) x) (clause (- z) y) (clause z (- x) (- y)) z))))
(defun either (x y) (- (both (- x) (- y))))
(defun parity (x y)
  (cond ((= x y) (- *one*)) ((= x (- y)) *one*)
        ((= (abs x) *one*) (if (plusp x) (- y) y))
        ((= (abs y) *one*) (if (plusp y) (- x) x))
        (t (let ((z (new-bit)))
             (clause x y (- z)) (clause (- x) (- y) (- z))
             (clause x (- y) z) (clause (- x) y z) z))))
(defun repeat-bit (b &optional (n 32)) (make-list n :initial-element b))
(defun plus-bits (a b)
  (loop with carry = (- *one*) for x in a for y in b
        for xy = (parity x y)
        collect (parity xy carry)
        do (setf carry (either (both x y) (both carry xy)))))
(defun shift-bits (bits n) (append (repeat-bit (- *one*) n) (subseq bits 0 (- 32 n))))
(defun times-bits (a b)
  (loop with product = (repeat-bit (- *one*)) for bit in b for i from 0
        unless (= bit (- *one*)) do
        (setf product (plus-bits product (mapcar (lambda (x) (both bit x)) (shift-bits a i))))
        finally (return product)))

(defun word-bits (word)
  (or (gethash word *cache*)
      (setf (gethash word *cache*)
            (cond
              ((integerp word) (loop for i below 32 collect (if (logbitp i word) *one* (- *one*))))
              ((or (tagged word :arg) (tagged word :word))
               (pushnew word *sources* :test #'equal)
               (loop for i below 32 collect (new-bit (list word i))))
              (t (destructuring-bind (op x y) word
                   (let ((a (word-bits x)) (b (word-bits y)))
                     (ecase op
                       (:add (plus-bits a b))
                       (:i32.mul (times-bits a b))
                       (:i32.rotl
                        (let ((k (- 32 (mod y 32)))) (append (subseq a k) (subseq a 0 k))))
                       (:or (mapcar #'either a b))
                       (:i32.xor (mapcar #'parity a b))
                       (:i32.eq
                        (cons (- (reduce #'either (mapcar #'parity a b))) (repeat-bit (- *one*) 31)))
                       (:i32.lt_s
                        (let ((lt (- *one*)))
                          (loop for l in a for r in b for i from 0
                                do (when (= i 31) (setf l (- l) r (- r)))
                                   (setf lt (either (both (- l) r) (both (- (parity l r)) lt))))
                          (cons lt (repeat-bit (- *one*) 31))))))))))))

(defun witness-bits (a b)
  ;; Existential witness to a nonzero XOR. If an entire output is shared,
  ;; left and right at ANY selected bit use the same arbitrary Boolean.
  ;; Two clauses enforce the impossible mismatch without bit-blasting
  ;; shared arithmetic. For unshared residual terms use the real bit gates.
  (cond
    ((equal a b)
     (let ((d (new-bit)) (bit (new-bit)))
       (clause (- d) bit) (clause (- d) (- bit)) (list d)))
    ((and (tagged a :i32.xor) (equal (second a) b))
     (word-bits (third a)))
    ((and (tagged b :i32.xor) (equal (second b) a))
     (word-bits (third b)))
    (t (mapcar #'parity (word-bits a) (word-bits b)))))

(defun read-input (model word)
  (loop for i below 32 when (sat:model-value model (list word i)) sum (ash 1 i)))
(defun solve-pair (pairs &optional stem)
  (let* ((*problem* (sat:make-cnf)) (*cache* (make-hash-table :test #'equal))
         (*sources* nil) (*one* (new-bit)) (proof (sat:make-proof-collector)))
    (clause *one*)
    (sat:cnf-add-clause *problem* (loop for (a b) in pairs append (witness-bits a b)))
    (multiple-value-bind (model satp)
        (sat:solve *problem* :budget 5000 :backend (make-instance 'sat-backend-cdcl:cdcl-backend) :proof proof)
      (let ((record (first (sat:proof-records proof))))
        (assert (sat-protocol/conformance:check-proof-record record))
        (assert (eq satp (nth-value 1
                                    (sat:solve *problem* :budget 5000 :backend (make-instance 'sat-backend-dpll:dpll-backend)))))
        (when stem
          (with-open-file (out (make-pathname :type "cnf" :defaults stem)
                               :direction :output :if-exists :supersede)
            (sat:write-dimacs (sat:proof-record-problem record) out))
          (unless satp
            (with-open-file (out (make-pathname :type "drat" :defaults stem)
                                 :direction :output :if-exists :supersede)
              (sat:write-drat record out))))
        (list (if satp :different :equivalent)
              (sat:cnf-variable-count *problem*) (sat:cnf-clause-count *problem*)
              (when satp
                (loop for word in (reverse *sources*) for value = (read-input model word)
                      unless (zerop value) collect (append word (list value)))))))))
