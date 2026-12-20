(defpackage #:wasm-analysis-tools/contracts
  (:use #:cl)
  (:import-from #:wasm-analysis-tools/pipeline #:define-api)
  (:import-from #:wasm-backend-lisp)
  (:import-from #:logic-backend-datalog)
  (:export #:*map-home* #:call-with-context #:map-address #:map-affine #:map-attest #:map-bank
           #:map-body #:map-bounds #:map-build #:map-check #:map-choose #:map-emit
           #:map-experiment #:map-fields #:map-lane #:map-options #:map-path #:map-plan
           #:map-read #:map-rejected #:map-request #:map-run-prefix #:map-run-tail
           #:map-signature #:map-spec #:map-tests #:with-context))
(in-package #:wasm-analysis-tools/contracts)

(define-api call-with-context with-context
  ((*map-home* *default-pathname-defaults*))
  "pipelines/contracts/map-path.lisp"
  "pipelines/contracts/map-bounds.lisp"
  "pipelines/contracts/map-options.lisp"
  "pipelines/contracts/map-run-prefix.lisp"
  "pipelines/contracts/map-check.lisp"
  "pipelines/contracts/map-tests.lisp"
  "pipelines/contracts/map-rejected.lisp")
