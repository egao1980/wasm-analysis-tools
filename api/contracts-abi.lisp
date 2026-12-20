(defpackage #:wasm-analysis-tools/contracts-abi
  (:use #:cl)
  (:import-from #:wasm-analysis-tools/pipeline #:define-api)
  (:import-from #:wasm-backend-lisp)
  (:import-from #:asdf-wasm)
  (:import-from #:wasm-analysis-tools/analysis)
  (:export #:*a-calls* #:*a-queries* #:*c-high* #:*c-metadata* #:*c-methods* #:*mx*
           #:*variants* #:*x-data* #:*x-plans* #:*x-results* #:*x-shelf* #:*x-used* #:a-best
           #:a-filter #:a-input #:a-key #:a-original #:a-siblings #:a-test #:c-branch #:c-emit
           #:c-exchange #:c-load #:c-meta #:c-meter #:c-plans #:c-prepare #:c-reversed
           #:c-shelf #:c-tag #:c-transfer #:c-votes #:call-with-context #:m-lines
           #:m-load-assets #:m-observe #:m-probe #:m-shuffle #:mf #:mx #:with-context #:x-app
           #:x-bytes #:x-call #:x-fit #:x-get #:x-id #:x-induce #:x-pack #:x-run #:x-search
           #:x-set #:xm-best #:xm-filter #:xm-solve))
(in-package #:wasm-analysis-tools/contracts-abi)

(define-api call-with-context with-context
  ()
  "pipelines/abi/base.lisp"
  "pipelines/contracts-abi/meter.lisp"
  "pipelines/contracts-abi/induce.lisp"
  "pipelines/contracts-abi/emit.lisp"
  "pipelines/contracts-abi/retrieve.lisp")
