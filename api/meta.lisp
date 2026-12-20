(defpackage #:wasm-analysis-tools/meta
  (:use #:cl)
  (:import-from #:wasm-analysis-tools/pipeline #:define-api)
  (:import-from #:wasm-backend-lisp)
  (:import-from #:asdf-wasm)
  (:import-from #:cl-ppcre)
  (:export #:*a-calls* #:*a-queries* #:*mx* #:*variants* #:*x-bg* #:*x-calls* #:*x-data*
           #:*x-linear* #:*x-methods* #:*x-mined* #:*x-plans* #:*x-results* #:*x-shelf*
           #:*x-train* #:*x-used* #:a-best #:a-filter #:a-input #:a-key #:a-original
           #:a-siblings #:a-test #:call-with-context #:m-lines #:m-load-assets #:m-observe
           #:m-probe #:m-shuffle #:mf #:mx #:with-context #:x-app #:x-apply #:x-bank #:x-bytes
           #:x-call #:x-collect #:x-consistent #:x-emit #:x-experiment #:x-extend-rules
           #:x-factor #:x-factor-arm #:x-factors #:x-fit #:x-get #:x-id #:x-induce
           #:x-instrument #:x-kind #:x-line #:x-mine #:x-numeric #:x-observe #:x-open
           #:x-options #:x-pack #:x-programs #:x-role #:x-run #:x-safe #:x-scale #:x-search
           #:x-seed #:x-series #:x-set #:x-shift #:x-single #:x-tail #:x-try #:xm-best
           #:xm-filter #:xm-solve))
(in-package #:wasm-analysis-tools/meta)

(define-api call-with-context with-context
  ()
  "pipelines/abi/base.lisp"
  "pipelines/meta/meter.lisp"
  "pipelines/meta/observations.lisp"
  "pipelines/meta/collect.lisp"
  "pipelines/meta/induce.lisp"
  "pipelines/meta/emit.lisp"
  "pipelines/meta/factor.lisp"
  "pipelines/meta/match.lisp"
  "pipelines/meta/search.lisp")
