(defpackage #:wasm-analysis-tools/grammar
  (:use #:cl)
  (:import-from #:wasm-analysis-tools/pipeline #:define-api)
  (:import-from #:wasm-backend-lisp)
  (:import-from #:asdf-wasm)
  (:import-from #:cl-ppcre)
  (:export #:*a-bank* #:*a-calls* #:*a-queries* #:*g-banks* #:*g-base* #:*g-cases*
           #:*g-probes* #:*g-used* #:*mx* #:*variants* #:a-app #:a-arity #:a-bank #:a-best
           #:a-call #:a-emit #:a-filter #:a-hyp #:a-input #:a-key #:a-original #:a-perm
           #:a-profile #:a-siblings #:a-solve #:a-tag #:a-test #:a-wire #:call-with-context
           #:g-arity #:g-best #:g-buffers #:g-call #:g-complete #:g-context #:g-discover
           #:g-distinct #:g-eligible #:g-emit #:g-expand #:g-extract #:g-filter #:g-foreign
           #:g-generate #:g-grammar #:g-induce #:g-key-string #:g-layout #:g-lower #:g-profile
           #:g-put #:g-relative #:g-run #:g-runs #:g-search #:g-solve #:g-tag #:g-test
           #:g-type #:g-u #:m-lines #:m-load-assets #:m-observe #:m-probe #:m-shuffle #:mf
           #:mx #:with-context))
(in-package #:wasm-analysis-tools/grammar)

(define-api call-with-context with-context
  ()
  "pipelines/abi/base.lisp"
  "pipelines/abi/discovery.lisp"
  "pipelines/abi/solve.lisp"
  "pipelines/abi/profiles.lisp"
  "pipelines/grammar/infer.lisp"
  "pipelines/grammar/generate.lisp"
  "pipelines/grammar/emit.lisp"
  "pipelines/grammar/learn.lisp"
  "pipelines/grammar/grammar.lisp"
  "pipelines/grammar/search.lisp")
