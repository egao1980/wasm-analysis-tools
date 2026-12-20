(defpackage #:wasm-analysis-tools/procedures
  (:use #:cl)
  (:import-from #:wasm-analysis-tools/pipeline #:define-api)
  (:import-from #:wasm-backend-lisp)
  (:export #:*bank-index* #:*bank-whole* #:*curve-home* #:*curve-plans* #:*d* #:*dk* #:*dm*
           #:*fields* #:*history* #:*key-id* #:*known* #:*matches-p* #:*memory-list*
           #:*out-dir* #:*pdefs* #:*proc-code* #:*proc-home* #:*proc-name* #:*proc-plans*
           #:*procedures* #:*seed-list* #:*snapshots-p* #:*step* #:anon-scan #:arithmetic-tree
           #:blind-features #:call-with-context #:collect-blocks #:contained #:curve-admit
           #:curve-dir #:curve-name #:curve-panel #:curve-score #:curve-select #:curve-write
           #:direct-calls #:emit-module #:fields-of #:folded-functions #:fragment-fn
           #:frequent #:head-type #:hp-summary #:hplan #:index-bank #:infer-key #:keys-of
           #:known-ref #:linearize #:local-types-of #:mem-attr #:mem-bit #:mod-fields #:occ
           #:operations #:origins #:p-build #:p-def #:p-exec-ops #:p-filter #:p-gather
           #:p-instrument #:p-link #:p-load #:p-make-plan #:p-overlap #:p-plan #:p-provider
           #:p-ranges #:p-row #:p-store #:p-type #:proc-allowed #:proc-module #:proc-normal
           #:proc-op #:proc-scan #:proc-trees #:raw-site #:stable-expressions #:state-ops
           #:summarize-keys #:tree-size #:with-context #:write-d #:write-d-probes))
(in-package #:wasm-analysis-tools/procedures)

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
   (*proc-home* *default-pathname-defaults*)
   (*seed-list* nil)
   (*procedures* (make-hash-table :test 'equal))
   (*matches-p* (make-hash-table))
   (*snapshots-p* (make-hash-table))
   (*pdefs* (make-hash-table :test 'equal))
   (*proc-plans* (make-hash-table :test 'equal))
   (*proc-name* (make-hash-table :test 'equal))
   (*proc-code* (make-hash-table :test 'equal)))
  "pipelines/resize/fields-of.lisp"
  "pipelines/blind/emit-module.lisp"
  "pipelines/heldout/anon-scan.lisp"
  "pipelines/heldout/mod-fields.lisp"
  "pipelines/procedures/occ.lisp"
  "pipelines/procedures/curve-panel.lisp"
  "pipelines/procedures/mem-attr.lisp"
  "pipelines/procedures/p-type.lisp"
  "pipelines/procedures/p-row.lisp"
  "pipelines/procedures/p-gather.lisp"
  "pipelines/procedures/p-provider.lisp"
  "pipelines/procedures/p-load.lisp"
  "pipelines/procedures/p-instrument.lisp")
