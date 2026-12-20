(defpackage #:wasm-analysis-tools/extraction
  (:use #:cl)
  (:import-from #:wasm-analysis-tools/pipeline #:define-api)
  (:import-from #:wasm-backend-lisp)
  (:import-from #:logic-backend-datalog)
  (:export #:*example* #:call-with-context #:common-helpers #:helper-graph #:reload-example
           #:with-context))
(in-package #:wasm-analysis-tools/extraction)

(define-api call-with-context with-context
  ((*example* *default-pathname-defaults*))
  "pipelines/extraction/reload-example.lisp")

(defun helper-graph (form fns)
  "Build the export reachability graph for a folded WAT form and its definitions."
  (let* ((facts
 (append
   (loop for (kind name target) in (cdr form) when (and (eq kind 'export) (eq (first target) 'func))
         collect `(entry ,name ,(second target)))
   (loop for fn in fns for i from 0 append
     (labels ((walk (form)
                (when (consp form)
                   (append (when (eq (car form) 'call) (list `(calls ,i ,(second form))))
                           (when (eq (car form) 'i32.load8_u) (list `(reads-byte ,i)))
                           (mapcan #'walk (rest form))))))
       (walk fn)))))
(graph
 (stack-logic:make-program :facts facts
  :rules '((rule (reaches ?name ?target) :- (entry ?name ?root) (calls ?root ?target))
           (rule (reaches ?name ?target) :- (reaches ?name ?via) (calls ?via ?target))
           (rule (common-helper ?target) :- (reaches ?a ?target) (reaches ?b ?target) (/= ?a ?b))))))
    (values facts graph)))

(defun common-helpers (module)
  "Return sorted local function indices reachable from at least two exports.
The input must be a validated module with no imports."
  (with-context ()
    (let* ((form (first (stack-wasm:wat-forms module)))
           (fns (remove-if-not (lambda (field) (eq (car field) 'func)) (cdr form))))
      (when (assoc 'import (cdr form))
        (error "Common helper discovery needs a module without imports."))
      (multiple-value-bind (facts graph) (helper-graph form fns)
        (declare (ignore facts))
        (sort (remove-duplicates
               (mapcar #'cdar (stack-logic:query graph '(common-helper ?n)))) #'<)))))
