(defpackage #:wasm-analysis-tools/blind
  (:use #:cl)
  (:import-from #:wasm-analysis-tools/pipeline #:define-api)
  (:import-from #:wasm-backend-lisp)
  (:import-from #:logic-backend-datalog)
  (:export #:*blind-keys* #:*blind-types* #:*fields* #:*matches* #:*out-dir* #:anon-scan
           #:arithmetic-tree #:blind-copy #:blind-features #:blind-write #:call-with-context
           #:collect-blocks #:contained #:emit-module #:emit-probes #:fields-of
           #:folded-functions #:fragment-fn #:frequent #:infer-key #:keys-of
           #:nontrivial-shared #:operations #:origins #:raw-site #:stable-expressions
           #:with-context))
(in-package #:wasm-analysis-tools/blind)

(define-api call-with-context with-context
  ((*fields* nil)
   (*out-dir* *default-pathname-defaults*)
   (*blind-keys* nil)
   (*matches* nil)
   (*blind-types* nil))
  "pipelines/resize/fields-of.lisp"
  "pipelines/blind/emit-module.lisp"
  "pipelines/blind/anon-scan.lisp"
  "pipelines/blind/raw-site.lisp"
  "pipelines/blind/blind-copy.lisp")
