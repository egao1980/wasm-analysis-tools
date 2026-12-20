(defpackage #:wasm-analysis-tools/curve
  (:use #:cl)
  (:import-from #:wasm-analysis-tools/pipeline #:define-api)
  (:import-from #:wasm-backend-lisp)
  (:import-from #:logic-backend-datalog)
  (:export #:*bank-index* #:*bank-whole* #:*curve-home* #:*curve-plans* #:*d* #:*dk* #:*dm*
           #:*fields* #:*history* #:*key-id* #:*known* #:*memory-list* #:*out-dir*
           #:*real-fields* #:*step* #:anon-scan #:arithmetic-tree #:blind-features
           #:call-with-context #:collect-blocks #:contained #:curve-admit #:curve-dir
           #:curve-name #:curve-panel #:curve-relink #:curve-score #:curve-select
           #:curve-write #:direct-calls #:emit-module #:fields-of #:folded-functions
           #:fragment-fn #:frequent #:head-type #:hp-summary #:hplan #:index-bank #:infer-key
           #:keys-of #:known-ref #:linearize #:link-bank #:local-types-of #:mod-fields #:occ
           #:operations #:origins #:raw-site #:stable-expressions #:state-ops #:summarize-keys
           #:tree-size #:with-context #:write-d #:write-d-probes))
(in-package #:wasm-analysis-tools/curve)

(define-api call-with-context with-context
  ((*fields* nil)
   (*out-dir* *default-pathname-defaults*)
   (*bank-index* (make-hash-table :test 'equal))
   (*bank-whole* (make-hash-table :test 'equal))
   (*memory-list* nil)
   (*curve-home* *default-pathname-defaults*)
   (*history* (make-hash-table))
   (*step* 0)
   (*curve-plans* (make-hash-table))
   (*d* nil)
   (*dm* nil)
   (*dk* nil)
   (*known* nil)
   (*key-id* (make-hash-table :test 'equal))
   (*real-fields* nil))
  "pipelines/resize/fields-of.lisp"
  "pipelines/blind/emit-module.lisp"
  "pipelines/heldout/anon-scan.lisp"
  "pipelines/heldout/mod-fields.lisp"
  "pipelines/curve/occ.lisp"
  "pipelines/curve/link-bank.lisp")
