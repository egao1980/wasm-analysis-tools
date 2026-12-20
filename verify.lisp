(in-package #:wasm-pair-check)
(defun arguments (types roots)
  (loop for ty in types for i from 0 for region = (position i roots)
        collect (cond (region (assert (eq ty :i32)) (list :ptr region 0))
                      ((eq ty :i32) (list :arg i 0))
                      ((eq ty :i64) (list :wide (list :arg i 0) (list :arg i 1)))
                      (t (error "Unsupported parameter type ~S" ty)))))

(defun initial-state (links)
  (let ((s (make-state)))
    (loop for (base offset child) in links
          do (store-word s (list :ptr base offset) (list :ptr child 0)))
    s))
(defun unpack (results)
  (loop for value in results append (if (tagged value :wide) (cdr value) (list value))))
(defun observations (s keys values)
  (append (unpack values)
    (loop for k in keys for cell = (assoc k (state-cells s) :test #'equal)
          collect (if cell (cdr cell) (initial-value k)))))

(defun verify-pair (query donor adapter &key roots links flip-query flip-donor proof-path)
  "Compare QUERY against ADAPTER importing DONOR. ROOTS lists pointer
argument positions. LINKS gives (region offset child) pointer words.
Return proof status, CNF dimensions and nonzero counterexample words."
  (let* ((q (function-of query)) (d (function-of donor)) (a (function-of adapter d))
         (*relative-call* (not (null roots)))
         (args (arguments (first (signature q)) roots))
         (left (initial-state links)) (right (initial-state links)))
    (assert (equal (signature q) (signature a)))
    (loop for swap in (list flip-query flip-donor) for f in (list q d)
          when swap do (assert (equal (first (signature f)) (reverse (first (signature f))))))
    (let* ((original (invoke q (if flip-query (reverse args) args) left))
           (replacement (invoke a args right d flip-donor))
           (keys (remove-duplicates (append (mapcar #'car (state-cells left))
                                            (mapcar #'car (state-cells right))) :test #'equal))
           (lhs (observations left keys original)) (rhs (observations right keys replacement)))
      (assert (and (eq (state-phase left) :public) (eq (state-phase right) :clear)
                   (= 1 (state-calls right)) (= (length lhs) (length rhs))))
      (solve-pair (mapcar #'list lhs rhs) proof-path))))

(defun run-batch (dir)
  "Read jobs.sexp and the Wasm files in DIR. Never load benchmark labels."
  (let ((*read-eval* nil) (counts (make-hash-table)) (*print-pretty* nil))
    (flet ((path (name) (merge-pathnames name dir)))
      (with-open-file (in (path "jobs.sexp"))
        (with-open-file (out (path "verdicts.csv") :direction :output :if-exists :supersede)
          (write-line "pair,status,variables,clauses,words" out)
          (loop for job = (read in nil nil) while job do
            (destructuring-bind (a b aq bq roots links) job
              (let* ((id (format nil "~a-~a" a b))
                     (verdict (handler-case
                                (verify-pair (path (concatenate 'string a ".wasm"))
                                  (path (concatenate 'string b ".wasm"))
                                  (path (concatenate 'string id ".wasm"))
                                  :roots roots :links links :flip-query aq :flip-donor bq
                                  :proof-path (path (concatenate 'string "proofs/" id)))
                                (error (e)
                                  (format *error-output* "~a unknown ~a~%" id e)
                                  (list :unknown 0 0 nil)))))
                (incf (gethash (first verdict) counts 0))
                (destructuring-bind (status vars clauses model) verdict
                  (format out "~a,~(~a~),~d,~d,~{~{~a~^/~}~^ ~}~%"
                          id status vars clauses model)))))))
      (loop for status being the hash-keys of counts using (hash-value count)
            collect (list status count)))))
