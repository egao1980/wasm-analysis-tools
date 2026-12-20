(defpackage #:wasm-analysis-tools/recursive
  (:use #:cl)
  (:import-from #:wasm-analysis-tools/pipeline #:define-api)
  (:import-from #:wasm-backend-lisp)
  (:import-from #:logic-backend-datalog)
  (:export #:*disc-dir* #:*map-home* #:*rounds* #:*rr* #:*seeds* #:call-with-context
           #:disc-access #:disc-address #:disc-body #:disc-build #:disc-caches #:disc-call
           #:disc-choices #:disc-contract #:disc-cost #:disc-emit-pass #:disc-eval
           #:disc-experiment #:disc-guard #:disc-ids #:disc-layout #:disc-leaves #:disc-linear
           #:disc-loops #:disc-make #:disc-move #:disc-options #:disc-orders #:disc-path
           #:disc-pick #:disc-plan #:disc-product #:disc-requests #:disc-safe #:disc-sample
           #:disc-save #:disc-schedules #:disc-space #:disc-staged #:disc-subsets #:disc-tail
           #:disc-tiles #:disc-trace #:disc-traces #:disc-transfer #:disc-uses #:disc-value
           #:dv #:dv-const #:dv-division #:dv-max #:dv-min #:dv-minus #:dv-plus #:dv-scale
           #:map-affine #:map-bank #:map-body #:map-bounds #:map-emit #:map-fields #:map-path
           #:map-read #:map-signature #:rr-add #:rr-allowance #:rr-approved #:rr-bank
           #:rr-compose #:rr-count-paths #:rr-curve #:rr-deep-index #:rr-expand
           #:rr-expression #:rr-extended #:rr-file #:rr-find #:rr-grid #:rr-harvest #:rr-job
           #:rr-job-spec #:rr-link #:rr-name #:rr-packed #:rr-path #:rr-read #:rr-relocate
           #:rr-requests #:rr-round #:rr-row #:rr-seed-bank #:rr-stage-library #:rr-substitute
           #:rr-tasks #:rr-work-requests #:rr-wrapper #:with-context))
(in-package #:wasm-analysis-tools/recursive)

(define-api call-with-context with-context
  ((*rr* *default-pathname-defaults*)
   (*rounds* nil)
   (*seeds* nil)
   (*map-home* *default-pathname-defaults*)
   (*disc-dir* *default-pathname-defaults*))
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
  "pipelines/recursive/rr-name.lisp"
  "pipelines/recursive/rr-path.lisp"
  "pipelines/recursive/rr-deep-index.lisp"
  "pipelines/recursive/rr-curve.lisp"
  "pipelines/recursive/rr-expression.lisp"
  "pipelines/recursive/rr-relocate.lisp"
  "pipelines/recursive/rr-count-paths.lisp")
