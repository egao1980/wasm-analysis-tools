(defpackage #:wasm-analysis-tools/recursive-abi
  (:use #:cl)
  (:import-from #:wasm-analysis-tools/pipeline #:define-api)
  (:import-from #:wasm-backend-lisp)
  (:import-from #:asdf-wasm)
  (:export #:*a-bank* #:*a-calls* #:*a-queries* #:*mx* #:*r-budget* #:*r-calls* #:*r-initial*
           #:*r-inputs* #:*r-known* #:*r-methods* #:*r-shelf* #:*r-used* #:*r-wires*
           #:*variants* #:a-app #:a-arity #:a-bank #:a-best #:a-call #:a-emit #:a-filter
           #:a-hyp #:a-input #:a-key #:a-original #:a-perm #:a-profile #:a-siblings #:a-solve
           #:a-tag #:a-test #:a-wire #:call-with-context #:m-lines #:m-load-assets #:m-observe
           #:m-probe #:m-shuffle #:mf #:mx #:r-bank #:r-best #:r-deep #:r-emit #:r-filter
           #:r-fit #:r-grammar #:r-learn #:r-load #:r-order #:r-probe #:r-programs #:r-propose
           #:r-put #:r-run #:r-search #:r-solve #:r-stress #:r-terms #:r-test #:r-widen
           #:r-wire #:with-context #:r-tag))
(in-package #:wasm-analysis-tools/recursive-abi)

(define-api call-with-context with-context
  ()
  "pipelines/abi/base.lisp"
  "pipelines/abi/discovery.lisp"
  "pipelines/abi/solve.lisp"
  "pipelines/abi/profiles.lisp"
  "pipelines/recursive-abi/emit.lisp"
  "pipelines/recursive-abi/observe.lisp"
  "pipelines/recursive-abi/rules.lisp"
  "pipelines/recursive-abi/search.lisp"
  "pipelines/recursive-abi/stress.lisp")
