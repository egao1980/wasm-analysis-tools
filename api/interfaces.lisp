(defpackage #:wasm-analysis-tools/interfaces
  (:use #:cl)
  (:import-from #:wasm-analysis-tools/pipeline #:define-api)
  (:import-from #:wasm-backend-lisp)
  (:import-from #:asdf-wasm)
  (:import-from #:cl-ppcre)
  (:import-from #:wasm-analysis-tools/analysis)
  (:export #:*c-high* #:*c-metadata* #:*mx* #:*variants* #:*x-data* #:*x-plans* #:*x-results*
           #:c-load #:c-meter #:c-prepare #:call-with-context #:m-lines #:m-load-assets
           #:m-observe #:m-probe #:m-shuffle #:mf #:mx #:od-compile #:od-inspect #:od-node
           #:od-run #:od-types #:with-context #:x-fit #:x-id #:x-induce))
(in-package #:wasm-analysis-tools/interfaces)

(define-api call-with-context with-context
  ()
  "pipelines/abi/base.lisp"
  "pipelines/contracts-abi/meter.lisp"
  "pipelines/contracts-abi/induce.lisp"
  "pipelines/interfaces/interface.lisp")
