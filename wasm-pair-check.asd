(asdf:defsystem "wasm-pair-check"
  :description "Check straight-line Wasm adapters by symbolic execution and SAT"
  :version "0.1.0"
  :depends-on ("wasm-protocol" "sat-protocol" "sat-backend-dpll" "sat-backend-cdcl"
               "sat-protocol/conformance")
  :serial t
  :components ((:file "symbolic") (:file "bit-vectors") (:file "verify"))
  :in-order-to ((asdf:test-op (asdf:test-op "wasm-pair-check/tests"))))

(asdf:defsystem "wasm-pair-check/analysis"
  :description "Compatibility system for the instrumentation and layout API"
  :depends-on ("wasm-analysis-tools/analysis"))

(asdf:defsystem "wasm-pair-check/tests"
  :depends-on ("wasm-pair-check" "wasm-pair-check/analysis" "rove")
  :components ((:file "tests"))
  :perform (asdf:test-op (op c)
                         (unless (uiop:symbol-call :rove :run c)
                           (error "Verifier tests failed"))))
