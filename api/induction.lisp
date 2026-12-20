(defpackage #:wasm-analysis-tools/induction
  (:use #:cl)
  (:import-from #:wasm-analysis-tools/pipeline #:define-api)
  (:import-from #:wasm-backend-lisp)
  (:export #:*bank-index* #:*bank-whole* #:*curve-home* #:*curve-plans* #:*d* #:*dk* #:*dm*
           #:*fields* #:*fx-affine* #:*fx-current* #:*fx-home* #:*fx-locations* #:*fx-options*
           #:*history* #:*key-id* #:*known* #:*matches-p* #:*memory-list* #:*out-dir*
           #:*pdefs* #:*proc-code* #:*proc-home* #:*proc-name* #:*proc-plans* #:*procedures*
           #:*seed-list* #:*sk* #:*sn* #:*snapshots-p* #:*step* #:*sx-bank* #:*sx-current*
           #:*sx-locations* #:*sx-options* #:*sx-pairs* #:*sx-shadow* #:*u-bank* #:*u-current*
           #:*u-fits* #:*u-free* #:*u-free-locs* #:*u-groups* #:*u-home* #:*u-index*
           #:*u-lit-locs* #:*u-literals* #:*u-locations* #:*u-loop-only* #:*u-names*
           #:*u-order* #:*u-seed* #:*u-seed-locs* #:anon-scan #:arithmetic-tree
           #:blind-features #:call-with-context #:collect-blocks #:contained #:curve-admit
           #:curve-dir #:curve-name #:curve-panel #:curve-score #:curve-select #:curve-write
           #:direct-calls #:emit-module #:fields-of #:folded-functions #:fragment-fn
           #:frequent #:fx-adapt #:fx-build #:fx-check #:fx-kernel #:fx-learn #:fx-library
           #:fx-lift #:fx-link #:fx-locate #:fx-mask #:fx-name #:fx-pick #:fx-select #:fx-test
           #:fx-verify-lift #:head-type #:hp-summary #:hplan #:index-bank #:infer-key
           #:keys-of #:known-ref #:linearize #:local-types-of #:mem-attr #:mem-bit
           #:mod-fields #:occ #:operations #:origins #:p-build #:p-def #:p-exec-ops #:p-filter
           #:p-gather #:p-instrument #:p-link #:p-load #:p-make-plan #:p-overlap #:p-plan
           #:p-provider #:p-ranges #:p-row #:p-store #:p-type #:proc-allowed #:proc-module
           #:proc-normal #:proc-op #:proc-scan #:proc-trees #:raw-site #:stable-expressions
           #:state-ops #:summarize-keys #:sx-build #:sx-check #:sx-count #:sx-demo #:sx-export
           #:sx-instrument #:sx-link #:sx-locate #:sx-name #:sx-read #:sx-select #:sx-tap
           #:sx-type #:tree-size #:u-adapt #:u-bias #:u-bindings #:u-build #:u-check-body
           #:u-code #:u-collect #:u-const #:u-control-build #:u-controls #:u-fit #:u-fixed
           #:u-index #:u-instantiate #:u-kernel #:u-label #:u-link #:u-locate #:u-name #:u-num
           #:u-number #:u-only #:u-package #:u-plus #:u-raw-view #:u-read #:u-select
           #:u-source #:u-totals #:u-train #:u-view #:u-with #:with-context #:write-d
           #:write-d-probes))
(in-package #:wasm-analysis-tools/induction)

(define-api call-with-context with-context
  ((*u-home* *default-pathname-defaults*)
   (*u-index* (make-hash-table :test 'equal))
   (*u-groups* (make-hash-table :test 'equal))
   (*u-order* nil)
   (*u-fits* (make-hash-table :test 'equal))
   (*u-bank* (make-hash-table :test 'equal))
   (*u-locations* (make-hash-table))
   (*u-current* nil)
   (*u-loop-only* nil)
   (*u-names* nil)
   (*u-seed* (make-hash-table :test 'equal))
   (*u-seed-locs* (make-hash-table))
   (*u-literals* (make-hash-table :test 'equal))
   (*u-lit-locs* (make-hash-table))
   (*u-free* (make-hash-table :test 'equal))
   (*u-free-locs* (make-hash-table))
   (*fx-home* *default-pathname-defaults*)
   (*fx-options* (make-hash-table :test 'equal))
   (*fx-locations* (make-hash-table))
   (*fx-current* nil)
   (*fx-affine* nil)
   (*fields* nil)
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
   (*proc-code* (make-hash-table :test 'equal))
   (*sk* (make-hash-table :test 'equal))
   (*sn* (make-hash-table :test 'equal))
   (*sx-bank* (make-hash-table :test 'equal))
   (*sx-pairs* nil)
   (*sx-options* (make-hash-table :test 'equal))
   (*sx-locations* (make-hash-table))
   (*sx-current* nil)
   (*sx-shadow* nil))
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
  "pipelines/procedures/p-instrument.lisp"
  "pipelines/semantic/sx-type.lisp"
  "pipelines/semantic/sx-read.lisp"
  "pipelines/semantic/sx-locate.lisp"
  "pipelines/semantic/sx-select.lisp"
  "pipelines/semantic/sx-name.lisp"
  "pipelines/semantic/sx-demo.lisp"
  "pipelines/families/fx-mask.lisp"
  "pipelines/families/fx-locate.lisp"
  "pipelines/families/fx-select.lisp"
  "pipelines/families/fx-name.lisp"
  "pipelines/families/fx-link.lisp"
  "pipelines/families/fx-verify-lift.lisp"
  "pipelines/induction/u-source.lisp"
  "pipelines/induction/u-bindings.lisp"
  "pipelines/induction/u-locate.lisp"
  "pipelines/induction/u-select.lisp"
  "pipelines/induction/u-fixed.lisp"
  "pipelines/induction/u-kernel.lisp"
  "pipelines/induction/u-link.lisp"
  "pipelines/induction/u-raw-view.lisp"
  "pipelines/induction/u-check-body.lisp"
  "pipelines/induction/u-only.lisp")
