(asdf:defsystem "wasm-analysis-tools"
  :class :package-inferred-system
  :pathname "api/"
  :version "0.2.0"
  :description "Independently loadable Wasm extraction, induction and synthesis APIs"
  :depends-on ("wasm-backend-lisp" "logic-backend-datalog"
               "wasm-analysis-tools/extraction"
               "wasm-analysis-tools/resize"
               "wasm-analysis-tools/match"
               "wasm-analysis-tools/fragments"
               "wasm-analysis-tools/blind"
               "wasm-analysis-tools/heldout"
               "wasm-analysis-tools/incremental"
               "wasm-analysis-tools/curve"
               "wasm-analysis-tools/procedures"
               "wasm-analysis-tools/semantic"
               "wasm-analysis-tools/families"
               "wasm-analysis-tools/induction"
               "wasm-analysis-tools/hierarchy"
               "wasm-analysis-tools/contracts"
               "wasm-analysis-tools/discovery"
               "wasm-analysis-tools/recursive"
               "wasm-analysis-tools/cross-domain"
               "wasm-analysis-tools/retrieval"
               "wasm-analysis-tools/active")
  :in-order-to ((asdf:test-op (asdf:test-op "wasm-analysis-tools/tests"))))

(asdf:defsystem "wasm-analysis-tools/compiled"
  :description "All analysis APIs, including retrieval and compiler ABI studies"
  :depends-on ("wasm-analysis-tools" "asdf-wasm" "cl-ppcre" "crypto-protocol"
               "json-backend-jzon" "wasm-analysis-tools/study" "wasm-analysis-tools/harness"
               "rag-protocol"
               "llm-protocol-openai" "event-backend-libuv" "http-backend-async"
               "wasm-analysis-tools/embeddings"
               "wasm-analysis-tools/loops"
               "wasm-analysis-tools/abi"
               "wasm-analysis-tools/grammar"
               "wasm-analysis-tools/recursive-abi"
               "wasm-analysis-tools/meta"
               "wasm-analysis-tools/contracts-abi"
               "wasm-analysis-tools/interfaces"))

(asdf:defsystem "wasm-analysis-tools/tests"
  :depends-on ("wasm-analysis-tools/compiled" "rove")
  :components ((:file "pipeline-tests"))
  :perform (asdf:test-op (op c)
             (unless (uiop:symbol-call :rove :run c)
               (error "Pipeline tests failed"))))
