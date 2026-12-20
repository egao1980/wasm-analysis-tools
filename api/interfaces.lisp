(defpackage #:wasm-analysis.interfaces
  (:use #:cl)
  (:export #:*c-high* #:*c-metadata* #:*mx* #:*variants* #:*x-data* #:*x-plans* #:*x-results*
           #:c-load #:c-meter #:c-prepare #:call-with-context #:m-lines #:m-load-assets
           #:m-observe #:m-probe #:m-shuffle #:mf #:mx #:od-compile #:od-inspect #:od-node
           #:od-run #:od-types #:with-context #:x-fit #:x-id #:x-induce))
(in-package #:wasm-analysis.interfaces)

(wasm-pipelines:define-api call-with-context with-context
  ()
  "pipelines/abi/base.lisp"
  "pipelines/contracts-abi/meter.lisp"
  "pipelines/contracts-abi/induce.lisp"
  "pipelines/interfaces/interface.lisp")
