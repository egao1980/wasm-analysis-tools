(defpackage #:wasm-analysis-tools/active
  (:use #:cl)
  (:import-from #:wasm-analysis-tools/pipeline #:define-api)
  (:import-from #:wasm-backend-lisp)
  (:import-from #:logic-backend-datalog)
  (:export #:*copcodes* #:*cx* #:*cx-min* #:*disc-dir* #:*map-home* #:am-binary #:am-decode
           #:am-fold #:am-jit #:am-mine #:am-rows #:call-with-context #:cx-audit #:cx-base
           #:cx-batch #:cx-bind #:cx-build #:cx-catalog #:cx-closure #:cx-code #:cx-controls
           #:cx-cover #:cx-decode #:cx-defs #:cx-deps #:cx-fn #:cx-generalize #:cx-holes
           #:cx-learn #:cx-lowest #:cx-masks #:cx-name #:cx-package #:cx-parts #:cx-primitive
           #:cx-probe-bank #:cx-probe-build #:cx-probe-items #:cx-round #:cx-size #:cx-sources
           #:cx-stem #:cx-tasks #:cx-teach #:disc-access #:disc-address #:disc-body
           #:disc-build #:disc-caches #:disc-call #:disc-choices #:disc-contract #:disc-cost
           #:disc-emit-pass #:disc-eval #:disc-experiment #:disc-guard #:disc-ids
           #:disc-layout #:disc-leaves #:disc-linear #:disc-loops #:disc-make #:disc-move
           #:disc-options #:disc-orders #:disc-path #:disc-pick #:disc-plan #:disc-product
           #:disc-requests #:disc-safe #:disc-sample #:disc-save #:disc-schedules #:disc-space
           #:disc-staged #:disc-subsets #:disc-tail #:disc-tiles #:disc-trace #:disc-traces
           #:disc-transfer #:disc-uses #:disc-value #:dv #:dv-const #:dv-division #:dv-max
           #:dv-min #:dv-minus #:dv-plus #:dv-scale #:map-affine #:map-bank #:map-body
           #:map-bounds #:map-emit #:map-fields #:map-path #:map-read #:map-signature
           #:sr-bank #:with-context))
(in-package #:wasm-analysis-tools/active)

(define-api call-with-context with-context
  ((*map-home* *default-pathname-defaults*)
   (*disc-dir* *default-pathname-defaults*)
   (*cx* *default-pathname-defaults*)
   (*copcodes* '((:add i32.add) (:sub i32.sub) (:mul i32.mul) (:and i32.and) (:or i32.or) (:xor i32.xor) (:shl i32.shl) (:shr i32.shr_u) (:sar i32.shr_s) (:lt i32.lt_s) (:gt i32.gt_s) (:eq i32.eq) (:if select)))
   (*cx-min* (make-hash-table :test #'equal)))
  "pipelines/discovery/map-path.lisp"
  "pipelines/discovery/disc-transfer.lisp"
  "pipelines/discovery/disc-tail.lisp"
  "pipelines/discovery/dv.lisp"
  "pipelines/discovery/disc-sample.lisp"
  "pipelines/discovery/disc-leaves.lisp"
  "pipelines/discovery/disc-uses.lisp"
  "pipelines/discovery/disc-move.lisp"
  "pipelines/discovery/disc-guard.lisp"
  "pipelines/discovery/disc-make.lisp"
  "pipelines/discovery/disc-trace.lisp"
  "pipelines/cross-domain/cx-decode.lisp"
  "pipelines/cross-domain/cx-holes.lisp"
  "pipelines/cross-domain/cx-lowest.lisp"
  "pipelines/cross-domain/cx-deps.lisp"
  "pipelines/cross-domain/cx-probe-items.lisp"
  "pipelines/cross-domain/cx-package.lisp"
  "pipelines/cross-domain/cx-controls.lisp"
  "pipelines/retrieval/sr-bank.lisp"
  "pipelines/active/am-decode.lisp")
