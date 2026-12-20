(defpackage #:wasm-pipeline-tests
  (:use #:cl))
(in-package #:wasm-pipeline-tests)

(rove:deftest isolated-contexts
  (let ((home *package*))
    (wasm-analysis.curve:with-context ()
      (setf (gethash "kernel" wasm-analysis.curve:*bank-index*) 12)
      (rove:ok (eq *package* (find-package :wasm-analysis.curve)))
      (wasm-analysis.curve:with-context ()
        (rove:ok (zerop (hash-table-count wasm-analysis.curve:*bank-index*))))
      (rove:signals (wasm-analysis.curve:with-context () (error "abort run")) 'error)
      (rove:ok (= 12 (gethash "kernel" wasm-analysis.curve:*bank-index*))))
    (rove:ok (eq home *package*))
    (wasm-analysis.curve:with-context ()
      (rove:ok (zerop (hash-table-count wasm-analysis.curve:*bank-index*))))))

(rove:deftest independent-module-analysis
  (let ((m (stack-wasm:validate-module
            (stack-wasm:read-wat
             "(module (memory 1)
                (func (result i32) i32.const 5)
                (func (export \"a\") (result i32) call 0)
                (func (export \"b\") (result i32) call 1)
                (func (result i32) i32.const 0 i32.load)
                (func (result i32) call 3))"))))
    (rove:ok (equal '(0) (wasm-analysis.extraction:common-helpers m)))
    (rove:ok (equal '(0 1 2) (sort (wasm-analysis.resize:closed-functions m) #'<)))))

(rove:deftest independent-calculations
  (rove:ok (equal '(-253 512) (wasm-analysis.contracts:map-bounds '(2 0 -1 2))))
  (rove:ok (equal '(0 0 0 0 0 4)
                  (wasm-analysis.discovery:dv-plus (wasm-analysis.discovery:dv 1)
                                                   (wasm-analysis.discovery:dv 3))))
  (rove:ok (= 17 (wasm-analysis.active:am-fold '(:add (:mul :y 2) 3) 7)))
  (rove:ok (wasm-analysis.hierarchy:h-linear '(1 2)))
  (rove:ok (not (wasm-analysis.hierarchy:h-linear '(loop)))))

(rove:deftest all-profiles-load-without-fixtures
  (dolist (entry (list
                  #'wasm-analysis.extraction:call-with-context
                  #'wasm-analysis.resize:call-with-context
                  #'wasm-analysis.match:call-with-context
                  #'wasm-analysis.fragments:call-with-context
                  #'wasm-analysis.blind:call-with-context
                  #'wasm-analysis.heldout:call-with-context
                  #'wasm-analysis.incremental:call-with-context
                  #'wasm-analysis.curve:call-with-context
                  #'wasm-analysis.procedures:call-with-context
                  #'wasm-analysis.semantic:call-with-context
                  #'wasm-analysis.families:call-with-context
                  #'wasm-analysis.induction:call-with-context
                  #'wasm-analysis.hierarchy:call-with-context
                  #'wasm-analysis.contracts:call-with-context
                  #'wasm-analysis.discovery:call-with-context
                  #'wasm-analysis.recursive:call-with-context
                  #'wasm-analysis.cross-domain:call-with-context
                  #'wasm-analysis.retrieval:call-with-context
                  #'wasm-analysis.active:call-with-context
                  #'wasm-analysis.embeddings:call-with-context
                  #'wasm-analysis.loops:call-with-context
                  #'wasm-analysis.abi:call-with-context
                  #'wasm-analysis.grammar:call-with-context
                  #'wasm-analysis.recursive-abi:call-with-context
                  #'wasm-analysis.meta:call-with-context
                  #'wasm-analysis.contracts-abi:call-with-context
                  #'wasm-analysis.interfaces:call-with-context))
    (rove:ok (funcall entry (lambda () (search "WASM-ANALYSIS." (package-name *package*)))))))
