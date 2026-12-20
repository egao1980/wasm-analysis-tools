(defpackage #:wasm-analysis-tools/fragments
  (:use #:cl)
  (:import-from #:wasm-analysis-tools/pipeline #:define-api)
  (:import-from #:wasm-backend-lisp)
  (:import-from #:logic-backend-datalog)
  (:export #:*both* #:*chosen* #:*fields* #:*keys* #:*maximal* #:*out-dir* #:*results* #:*ta*
           #:*tb* #:*verified* #:arithmetic-tree #:call-with-context #:collect-blocks
           #:contained #:emit-module #:fields-of #:fkey #:folded-functions #:fragment-fn
           #:fragment-program #:infer-key #:linearize #:make-catalog #:make-shared
           #:operations #:outline #:with-context))
(in-package #:wasm-analysis-tools/fragments)

(define-api call-with-context with-context
  ((*fields* nil)
   (*out-dir* *default-pathname-defaults*)
   (*ta* nil)
   (*tb* nil)
   (*both* nil)
   (*maximal* nil)
   (*keys* nil)
   (*results* nil)
   (*verified* nil)
   (*chosen* nil))
  "pipelines/resize/fields-of.lisp"
  "pipelines/fragments/emit-module.lisp"
  "pipelines/fragments/arithmetic-tree.lisp"
  "pipelines/fragments/infer-key.lisp"
  "pipelines/fragments/fragment-fn.lisp"
  "pipelines/fragments/fragment-program.lisp"
  "pipelines/fragments/fkey.lisp"
  "pipelines/fragments/linearize.lisp")
