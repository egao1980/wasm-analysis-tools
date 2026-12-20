(defpackage #:wasm-analysis-tools/resize
  (:use #:cl)
  (:import-from #:wasm-analysis-tools/pipeline #:define-api)
  (:import-from #:wasm-backend-lisp)
  (:import-from #:logic-backend-datalog)
  (:export #:*analysis* #:*closed* #:*engine* #:*fields* #:*functions* #:*labels* #:*out-dir*
           #:*types* #:bind-exports #:call-with-context #:closed-functions #:dependency-graph
           #:direct-calls #:emit-module #:extract-set #:fields-of #:ids-for #:load-artifact
           #:state-ops #:with-context))
(in-package #:wasm-analysis-tools/resize)

(define-api call-with-context with-context
  ((*engine* nil)
   (*fields* nil)
   (*functions* nil)
   (*types* nil)
   (*analysis* nil)
   (*closed* nil)
   (*out-dir* *default-pathname-defaults*)
   (*labels* nil))
  "pipelines/resize/fields-of.lisp"
  "pipelines/resize/direct-calls.lisp"
  "pipelines/resize/ids-for.lisp"
  "pipelines/resize/emit-module.lisp"
  "pipelines/resize/extract-set.lisp"
  "pipelines/resize/load-artifact.lisp")

(defun dependency-graph ()
  "Return the transitive call graph for the current flat module bindings."
  (stack-logic:make-program
   :facts (append
           (loop for f in *functions* for id from 0 append
             (append (list `(defined ,id))
                     (loop for dest in (direct-calls f) collect `(edge ,id ,dest))
                     (loop for op in (state-ops f) collect `(uses ,id ,op))))
           (loop for elem in (fields-of 'elem) append
             (loop for item in (cddddr elem) collect `(table-target ,(third item)))))
   :rules '((rule (depends ?x ?y) :- (edge ?x ?y))
            (rule (depends ?x ?y) :- (edge ?x ?z) (depends ?z ?y))
            (rule (needs-state ?x) :- (uses ?x ?op))
            (rule (needs-state ?x) :- (depends ?x ?y) (uses ?y ?op))
            (rule (closed-fn ?x) :- (defined ?x) (not (needs-state ?x)))
            (rule (closed-target ?x) :- (closed-fn ?x) (table-target ?x)))))

(defun closed-functions (module)
  "Find function indices with no direct or transitive state operations.
Assumes a validated module without imported functions."
  (with-context ()
    (let* ((*fields* (cdar (stack-wasm:wat-forms module :style :flat)))
           (*functions* (fields-of 'func)))
      (when (some (lambda (field) (eq (car (fourth field)) 'func)) (fields-of 'import))
        (error "Imported functions would change the index base."))
      (let ((*analysis* (dependency-graph)))
        (ids-for '(closed-fn ?id))))))
