(defpackage #:wasm-analysis-tools/match
  (:use #:cl)
  (:import-from #:wasm-analysis-tools/pipeline #:define-api)
  (:import-from #:wasm-backend-lisp)
  (:import-from #:logic-backend-datalog)
  (:export #:*base* #:*common-labels* #:*fields* #:*out-dir* #:*pf* #:body-matches
           #:call-with-context #:candidates #:canon #:closed-indices #:closure #:direct-calls
           #:emit-module #:exposure #:fields-of #:isolate #:match-facts #:pb #:relink #:sig
           #:state-ops #:unary-p #:with-context #:wrapper-of))
(in-package #:wasm-analysis-tools/match)

(define-api call-with-context with-context
  ((*fields* nil)
   (*pf* nil)
   (*base* 0)
   (*out-dir* *default-pathname-defaults*)
   (*common-labels* nil))
  "pipelines/resize/fields-of.lisp"
  "pipelines/resize/direct-calls.lisp"
  "pipelines/match/closed-indices.lisp"
  "pipelines/match/pb.lisp"
  "pipelines/match/unary-p.lisp"
  "pipelines/match/body-matches.lisp"
  "pipelines/match/emit-module.lisp"
  "pipelines/match/wrapper-of.lisp"
  "pipelines/match/match-facts.lisp"
  "pipelines/match/relink.lisp")
