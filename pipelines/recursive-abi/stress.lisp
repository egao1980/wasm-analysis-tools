(in-package :cl-user)
(defun r-stress-generate ()
 (with-open-file (s (mx "stress-key.csv") :direction :output :if-exists :supersede)
  (write-line "bank,index,opaque,convention,layout" s)
  (loop for b in *variants* for v from 0
   for mod = (stack-wasm:read-wasm (asdf-wasm:module-bytes "loop-assets" b) :names nil :comments nil)
   do
    (dotimes (i 14)
     (let* ((j (+ i (* v 14)))
            (id (stack-wasm:idx-value (stack-wasm:export-index
             (find (mf j) (stack-wasm:module-exports mod) :key #'stack-wasm:export-name :test #'equal)))))
      (loop for group in '(repeat gap double) for k from 0
        for label = (format nil "s~3,'0d" (mod (+ 17 (* 43 (+ j (* k 84)))) 252))
        for path = (if (eq group 'repeat) '(v a m u v) '(v a m u))
        for plan = (r-layout path (* 7919 (+ 61 j (* 279 k))))
        do
         (case group
          (gap (setf (second (assoc 'a plan)) 20))
          (double (setf (second (assoc 'v plan)) 20)))
         (r-extract mod id (mx (format nil "stress/~a.wasm" label)) plan)
         (r-emit plan "extra-controls" label)
         (format s "~a,~d,~a,~(~a~),~a~%" b j label group (r-tag plan))))))))
(defun r-deep (known)
 ;; Close observed transitions for one more level, allowing one repeated kind.
 ;; Exclude paths unable to fit the worst-case wire into the reserved region.
 (let ((alphabet (loop for p in known when (= 1 (length p)) collect (first p))))
  (labels ((footprint (p)
             (+ 12 (loop for (op k) in p sum
              (ecase op (a (+ 4 (* 64 k))) (u (+ 8 k)) (v (+ 64 k)) (m k)))))
           (grow (path)
             (if (= 5 (length path))
              (when (and (= 4 (length (remove-duplicates path :key #'car))) (<= (footprint path) 2048))
                (list (reverse path)))
              (loop for token in alphabet
                when (or (null path) (member (list (first path) token) known :test #'equal))
                append (grow (cons token path))))))
   (r-order (grow nil)))))
(defun r-widen (known)
  ;; Post-hoc relaxation of learned paths. Permit any one field size in
  ;; the original domain or two extrapolations at distinct positions.
  (let* ((atoms (loop for p in known when (= 1 (length p)) collect (first p)))
         (extra (r-propose atoms)) (other (set-difference (r-terms) (append atoms extra) :test #'equal))
         (edges (r-programs atoms 4 :edges known))
         (seen (make-hash-table :test #'equal)) (choices nil))
    (labels ((walk (p built n single)
               (if (null p)
                   (when (or single (= n 2))
                     (let ((plan (reverse built)))
                       (unless (gethash plan seen) (setf (gethash plan seen) t) (push plan choices))))
                   (progn
                     (walk (cdr p) (cons (car p) built) n single)
                     (unless single
                       (when (< n 2)
                         (walk (cdr p) (cons (assoc (caar p) extra) built) (1+ n) nil))
                       (when (zerop n)
                         (loop for tok in other when (eq (first tok) (caar p))
                           do (walk (cdr p) (cons tok built) n t))))))))
      (dolist (p edges) (walk p nil 0 nil)))
    (r-order choices)))

(defun r-stress ()
  (let* ((known (r-learn)) (frozen (cdr (assoc :extend (r-grammar known))))
         (new (r-deep known)) (wide (r-widen known)) (candidates (append frozen new wide)))
    (setf *r-calls* 0)
    (with-open-file (s (mx "stress-search.csv") :direction :output :if-exists :supersede)
      (write-line "opaque,plan,attempts,stage" s)
      (loop for f in (sort (directory (mx "stress/*.wasm")) #'string< :key #'namestring)
       for app = (r-load f) for label = (pathname-name f)
       do
       (loop for p in candidates for i from 1 when (r-fit app p) do
         (r-emit p "adapters" (r-tag p))
         (format s "~a,~a,~d,~a~%" label (r-tag p) i (cond ((<= i (length frozen)) "frozen") ((<= i (+ (length frozen) (length new))) "deeper") (t "wider")))
         (return)
        finally (format s "~a,-,~d,decline~%" label (length candidates)))))
    (list (length frozen) (length new) (length wide) *r-calls*)))
