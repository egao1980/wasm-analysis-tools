(defpackage #:wasm-analysis.embeddings
  (:use #:cl)
  (:export #:*bags* #:*bow-cache* #:*builds* #:*db* #:*key-id* #:*methods* #:*probes* #:*sim*
           #:*texts* #:*typed* #:*vecs* #:*we-arg* #:*we-comment* #:*we-dir* #:*we-match*
           #:*we-prelude* #:*we-skip* #:*we-type* #:call-with-context #:we-agree
           #:we-all-inputs #:we-audit #:we-batches #:we-bodies #:we-bow #:we-build #:we-cache
           #:we-client #:we-coerce-arg #:we-corpus #:we-embed #:we-emit-c #:we-feature
           #:we-filter #:we-gate #:we-histograms #:we-kind #:we-load-assets #:we-num
           #:we-observe #:we-other #:we-pair #:we-path #:we-prepare #:we-rank #:we-read-forms
           #:we-rebuild #:we-replay #:we-rows #:we-run #:we-scan #:we-score #:we-select
           #:we-signatures #:we-sim #:we-strings #:we-summary #:we-typed #:we-wat
           #:with-context))
(in-package #:wasm-analysis.embeddings)

(wasm-pipelines:define-api call-with-context with-context
  ()
  "pipelines/embeddings/collect.lisp"
  "pipelines/embeddings/filter.lisp"
  "pipelines/embeddings/builds.lisp"
  "pipelines/embeddings/features.lisp"
  "pipelines/embeddings/abi.lisp"
  "pipelines/embeddings/client.lisp"
  "pipelines/embeddings/batches.lisp"
  "pipelines/embeddings/score.lisp"
  "pipelines/embeddings/controls.lisp"
  "pipelines/embeddings/summary.lisp"
  "pipelines/embeddings/runner.lisp")
