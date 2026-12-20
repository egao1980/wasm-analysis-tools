(defpackage #:wasm-analysis-tools/abi
  (:use #:cl)
  (:import-from #:wasm-analysis-tools/pipeline #:define-api)
  (:import-from #:wasm-backend-lisp)
  (:import-from #:asdf-wasm)
  (:export #:*a-bank* #:*a-calls* #:*a-queries* #:*mx* #:*variants* #:a-all #:a-app #:a-arity
           #:a-bank #:a-best #:a-call #:a-emit #:a-filter #:a-hyp #:a-input #:a-key
           #:a-original #:a-perm #:a-profile #:a-run #:a-siblings #:a-solve #:a-tag #:a-test
           #:a-wire #:call-with-context #:m-lines #:m-load-assets #:m-observe #:m-probe
           #:m-shuffle #:mf #:mx #:with-context))
(in-package #:wasm-analysis-tools/abi)

(define-api call-with-context with-context
  ()
  "pipelines/abi/base.lisp"
  "pipelines/abi/discovery.lisp"
  "pipelines/abi/profiles.lisp"
  "pipelines/abi/solve.lisp"
  "pipelines/abi/evaluate.lisp")
