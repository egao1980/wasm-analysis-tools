(defpackage #:wasm-analysis-tools/loops
  (:use #:cl)
  (:import-from #:wasm-analysis-tools/pipeline #:define-api)
  (:import-from #:wasm-backend-lisp)
  (:import-from #:asdf-wasm)
  (:import-from #:cl-ppcre)
  (:import-from #:rag-protocol)
  (:import-from #:llm-protocol-openai)
  (:import-from #:event-backend-libuv)
  (:import-from #:http-backend-async)
  (:export #:*m-texts* #:*mbags* #:*mcos* #:*mdata* #:*methods-m* #:*mtable* #:*mvecs* #:*mx*
           #:*variants* #:call-with-context #:m-bodies #:m-build #:m-cache #:m-choice #:m-code
           #:m-cols #:m-embed #:m-extract #:m-fp #:m-fp-texts #:m-fps #:m-generate #:m-lines
           #:m-load-assets #:m-obs #:m-observe #:m-probe #:m-profiles #:m-provider #:m-query
           #:m-rank #:m-rank-score #:m-read #:m-replay #:m-run #:m-shuffle #:m-sim #:m-summary
           #:m-texts #:m-transplant #:m-wat #:mf #:mx #:we-client #:we-embed #:with-context))
(in-package #:wasm-analysis-tools/loops)

(define-api call-with-context with-context
  ()
  "pipelines/embeddings/client.lisp"
  "pipelines/loops/corpus.lisp"
  "pipelines/loops/compile.lisp"
  "pipelines/loops/transplant.lisp"
  "pipelines/loops/embed.lisp"
  "pipelines/loops/profile.lisp"
  "pipelines/loops/rank.lisp"
  "pipelines/loops/summary.lisp"
  "pipelines/loops/runner.lisp")
