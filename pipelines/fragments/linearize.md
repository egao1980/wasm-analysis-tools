```lisp
(defun linearize (node)
 (if (every #'consp (cdr node))
   (append (loop for x in (cdr node) append (linearize x)) (list (first node)))
   node))
(defun outline (label fields base sites side probe-ids)
 (let* ((*fields* fields) (n (length *chosen*)) (instrumented (not (null probe-ids))) (idx base) (records nil)
        (fixups (make-hash-table))
        (imports
         (loop for (a b name) in *chosen* for slot from base
               for id = (if (eq side :left) a b)
               do (dolist (k (remove-duplicates (list id a)))
                    (loop for (host vars tree) in (gethash (fkey k) sites)
                          do (push (list (linearize tree) vars slot name k) (gethash host fixups))))
               collect `(import "fragments" ,name (func (param ,@(first (fkey id))) (result ,(nth id *results*)))))))
   (labels ((shift-id (i) (if (< i base) i (+ n i (if instrumented 1 0))))
            (shift (ops) (loop for op in ops for prev in (cons nil ops) collect
               (if (member prev '(call ref.func)) (shift-id op) op)))
            (patch (f i)
              (let ((code (shift f)))
                (dolist (fix (remove-duplicates (gethash i fixups) :test #'equal))
                  (destructuring-bind (seq vars slot name k) fix
                    (loop for p = (search seq code :test #'equal) while p do
                      (push (list label i name k vars) records)
                      (setf code (append (subseq code 0 p)
                                (loop for v in vars append (list 'local.get v))
                                (when instrumented (list 'i32.const (length records) 'call (+ base n)))
                                (list 'call slot)
                                (nthcdr (+ p (length seq)) code))))))
                code)))
    (let* ((funcs (loop for f in (fields-of 'func) collect (patch f idx) do (incf idx)))
           (added (loop for i in probe-ids collect `(export ,(format nil "test_~d" i) (func ,i))))
           (output
           (append (fields-of 'type) (fields-of 'import) imports
                   (when instrumented '((import "test" "hit" (func (param i32))))) funcs
                   (fields-of 'table) (fields-of 'memory) (fields-of 'global)
                   (loop for e in (append (fields-of 'export) added)
                         collect (if (eq 'func (car (third e)))
                                 `(export ,(second e) (func ,(shift-id (second (third e))))) e))
                   (loop for e in (fields-of 'elem) collect (loop for x in e collect (if (consp x) (shift x) x)))
                   (fields-of 'data) (fields-of '@custom))))
       (list (when instrumented (emit-module (concatenate 'string label "-reference") (append fields added) nil))
             (emit-module (concatenate 'string label (if instrumented "-coverage" "-outlined")) output nil)
             (length records) (nreverse records))))))

```