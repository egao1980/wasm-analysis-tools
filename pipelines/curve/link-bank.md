```lisp
(defun link-bank (label plan &optional coverage)
  (let* ((*fields* *real-fields*)
         (base (sixth *d*))
         (keys (remove-duplicates (mapcar #'second plan) :test #'equal :from-end t))
         (delta (+ (length keys) (if coverage 1 0)))
         (idx base) (counter 0)
         (sites (make-hash-table))
         (imports
           (loop for k in keys for (name export result) = (known-ref k)
                 collect `(import ,name ,export (func (param ,@(first k)) (result ,result))))))
    (dolist (r plan) (push r (gethash (first r) sites)))
    (labels ((shift-id (i) (if (< i base) i (+ delta i)))
             (shift (ops)
               (loop for op in ops for prev in (cons nil ops)
                     collect (if (member prev '(call ref.func)) (shift-id op) op)))
             (patch (f i sink)
               (let ((code (shift f)) (changes 0))
                 (dolist (r (stable-sort (remove-duplicates (gethash i sites) :test #'equal) #'> :key (lambda (s) (tree-size (fourth s)))))
                   (destructuring-bind (host key vars expr ref) r
                     (let ((seq (linearize expr)) (slot (+ base (position key keys :test #'equal))))
                       (loop for p = (search seq code :test #'equal) while p do
                         (incf changes) (incf counter)
                         (format sink "~d~c~d~c~d~c~a~c~a~c~d~c~d~%" counter #\Tab host #\Tab (gethash key *key-id*) #\Tab (first ref) #\Tab (second ref) #\Tab (operations expr) #\Tab (tree-size expr))
                         (setf code (append (subseq code 0 p)
                                            (loop for v in vars append (list 'local.get v))
                                            (when coverage (list 'i32.const counter 'call (+ base (length keys))))
                                            (list 'call slot) (nthcdr (+ p (length seq)) code)))))))
                 (assert (= changes (length (gethash i sites))))
                 code)))
       (let ((body
              (with-open-file (s (merge-pathnames (format nil "~a.tsv" label) *out-dir*) :direction :output :if-exists :supersede)
                 (format s "site~cparent~cshape~csource~cname~cops~cinstructions~%" #\Tab #\Tab #\Tab #\Tab #\Tab #\Tab)
                 (loop for f in (fields-of 'func) collect (patch f idx s) do (incf idx)))))
        (assert (= counter (length plan)))
        (emit-module label
           (append (fields-of 'type) (fields-of 'import) imports
                   (when coverage '((import "test" "hit" (func (param i32)))))
                   body (fields-of 'table) (fields-of 'memory) (fields-of 'global)
                   (loop for e in (fields-of 'export)
                         collect (if (eq 'func (car (third e)))
                                 `(export ,(second e) (func ,(shift-id (second (third e))))) e))
                   (loop for e in (fields-of 'elem) collect (loop for x in e collect (if (consp x) (shift x) x)))
                   (loop for s in (fields-of 'start) collect (list 'start (shift-id (second s)))) (fields-of 'data)) nil)))))


(defun curve-panel (n last)
 (assert (< last n))
 (destructuring-bind (*d* *dm* *key-id* plans) (gethash n *curve-plans*)
  (let* ((*out-dir* (curve-dir n))
         (extra (loop for j from 1 to last collect (cons (format nil "p~d" j) (curve-select (gethash j *history*))))))
   (setf (fourth (gethash n *curve-plans*)) (append (subseq plans 0 2) extra))
   (let ((*out-dir* (merge-pathnames "panel/" *out-dir*))) (curve-write extra))
   (mapcar (lambda (r) (fourth (hp-summary (cdr r)))) extra))))
(defun curve-relink (n)
 (destructuring-bind (*d* *dm* *key-id* plans) (gethash n *curve-plans*)
  (let* ((*out-dir* (curve-dir n))
         (*real-fields* (mod-fields (stack-wasm:validate-module (stack-wasm:read-wasm (merge-pathnames "stripped.wasm" *out-dir*)))))
         (*fields* *real-fields*))
    (assert (equal (fields-of 'func) (let ((*fields* (mod-fields *dm*))) (fields-of 'func))))
    (loop for (label . plan) in plans
          for prefix = (cond ((equal label "fixed") 0) ((equal label "growing") (1- n)) (t (parse-integer label :start 1)))
          for *bank-index* = (gethash prefix *history*)
          collect (list (link-bank label plan) (link-bank (concatenate 'string label "-hits") plan t))))))
:ready

```