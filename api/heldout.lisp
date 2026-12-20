(defpackage #:wasm-analysis-tools/heldout
  (:use #:cl)
  (:import-from #:wasm-analysis-tools/pipeline #:define-api)
  (:import-from #:wasm-backend-lisp)
  (:import-from #:logic-backend-datalog)
  (:export #:*bank-index* #:*bank-whole* #:*d* #:*dm* #:*fields* #:*key-id* #:*known*
           #:*memory-list* #:*out-dir* #:*real-fields* #:anon-scan #:arithmetic-tree
           #:blind-features #:call-with-context #:collect-blocks #:contained #:curated
           #:direct-calls #:emit-module #:fields-of #:folded-functions #:fragment-fn
           #:frequent #:head-type #:hp-summary #:hplan #:index-bank #:infer-key
           #:key-selection #:keys-of #:known-ref #:linearize #:link-bank #:local-types-of
           #:mod-fields #:occ #:operations #:origins #:raw-site #:stable-expressions
           #:state-ops #:summarize-keys #:tree-size #:with-context #:write-d #:write-d-probes))
(in-package #:wasm-analysis-tools/heldout)

(define-api call-with-context with-context
  ((*fields* nil)
   (*out-dir* *default-pathname-defaults*)
   (*bank-index* (make-hash-table :test 'equal))
   (*bank-whole* (make-hash-table :test 'equal))
   (*memory-list* nil)
   (*d* nil)
   (*dm* nil)
   (*known* nil)
   (*key-id* (make-hash-table :test 'equal))
   (*real-fields* nil))
  "pipelines/resize/fields-of.lisp"
  "pipelines/blind/emit-module.lisp"
  "pipelines/heldout/anon-scan.lisp"
  "pipelines/heldout/mod-fields.lisp"
  "pipelines/heldout/curated.lisp"
  "pipelines/heldout/tree-size.lisp"
  "pipelines/heldout/key-selection.lisp"
  "pipelines/heldout/hplan.lisp"
  "pipelines/heldout/write-d.lisp"
  "pipelines/heldout/link-bank.lisp")
