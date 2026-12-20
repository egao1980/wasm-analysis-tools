(defpackage #:wasm-analysis-tools/incremental
  (:use #:cl)
  (:import-from #:wasm-analysis-tools/pipeline #:define-api)
  (:import-from #:wasm-backend-lisp)
  (:import-from #:logic-backend-datalog)
  (:export #:*bank-index* #:*bank-whole* #:*d* #:*d-fns* #:*dm* #:*fields* #:*key-id*
           #:*known* #:*memory-list* #:*out-dir* #:*real-fields* #:anon-scan #:arithmetic-tree
           #:blind-features #:call-with-context #:collect-blocks #:contained #:curated
           #:direct-calls #:e-plan #:e-whole #:emit-module #:fields-of #:folded-functions
           #:fragment-fn #:frequent #:head-type #:hp-summary #:hplan #:index-bank #:infer-key
           #:key-selection #:keys-of #:known-ref #:linearize #:link-bank #:local-types-of
           #:mod-fields #:occ #:operations #:origins #:raw-site #:stable-expressions
           #:state-ops #:summarize-keys #:tree-size #:with-context #:write-d #:write-d-probes))
(in-package #:wasm-analysis-tools/incremental)

(define-api call-with-context with-context
  ((*fields* nil)
   (*out-dir* *default-pathname-defaults*)
   (*bank-index* (make-hash-table :test 'equal))
   (*bank-whole* (make-hash-table :test 'equal))
   (*memory-list* nil)
   (*d* nil)
   (*dm* nil)
   (*d-fns* nil)
   (*known* nil)
   (*key-id* (make-hash-table :test 'equal))
   (*real-fields* nil))
  "pipelines/resize/fields-of.lisp"
  "pipelines/blind/emit-module.lisp"
  "pipelines/heldout/anon-scan.lisp"
  "pipelines/heldout/mod-fields.lisp"
  "pipelines/incremental/curated.lisp"
  "pipelines/incremental/key-selection.lisp"
  "pipelines/incremental/write-d.lisp"
  "pipelines/incremental/e-plan.lisp"
  "pipelines/incremental/e-whole.lisp"
  "pipelines/incremental/link-bank.lisp")
