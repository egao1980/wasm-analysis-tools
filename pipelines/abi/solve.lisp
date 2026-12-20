(in-package :cl-user)
(defun a-filter (q pool k)
 (let ((expected (a-test q k)))
  (assert expected)
  (remove-if-not (lambda (c) (equal expected (a-test c k))) pool)))
(defun a-best (pool)
  ;; Minimize the expected remaining population under uniform candidate priors.
  (let ((score (expt (length pool) 2)) (best nil))
    (loop for k in (append (loop for i from 24 below 88 collect i) (loop for i from 8 below 16 collect i)) do
      (let ((bins (make-hash-table :test #'equal)))
        (loop for c in pool do (incf (gethash (a-test c k) bins 0)))
        (let ((cost (loop for count being the hash-values of bins sum (* count count))))
          (when (< cost score) (setf score cost best k))
          (when (= score (length pool)) (return)))))
    best))
(defun a-siblings (q module)
  ;; Classify collisions inside the query library, independently of any donor bank.
  (let ((group (coerce module 'list)) (probes nil))
    (dotimes (k 8) (setf group (a-filter q group k)))
    (loop repeat 3 while (cdr group) for k = (a-best group) while k do
      (push k probes) (setf group (a-filter q group k)))
    (nreverse probes)))

(defun a-solve (q pool method &optional learned)
  ;; Hypotheses are ordered by the shuffled public trial list, never by the key.
  (let* ((start (if (member method '(:two :sparse)) 2 8))
         (h (if (eq method :native)
                (remove-if-not (lambda (c) (equal (ac-hyp c) '(:direct "xyn"))) pool) pool))
         (asked nil) (audit 0))
    (dotimes (k start) (when h (setf h (a-filter q h k))))
    (let ((prior (length h)))
      (when (eq method :transfer)
        (dolist (k learned) (push k asked) (setf h (a-filter q h k))))
      (when (member method '(:sparse :active :guard :transfer))
        (loop repeat (- 3 (length asked)) while (cdr h) for k = (a-best h) while k do
         (push k asked) (setf h (a-filter q h k))))
      (let ((first (car h)) (survivors (length h)))
        ;; Independent acceptance gate. Use at most five hypotheses in ranked order.
        (loop for k from 16 below 24 while h
         do (setf h (a-filter q (subseq h 0 (min 5 (length h))) k)))
        (when (eq method :guard)
          (loop for k from 24 below 32 while h unless (member k asked) do
            (incf audit) (setf h (a-filter q h k))))
        (list first (car h) prior survivors (nreverse asked) audit)))))
