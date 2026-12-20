(defpackage #:wasm-analysis-tools/tests
  (:use #:cl))
(in-package #:wasm-analysis-tools/tests)

(rove:deftest isolated-contexts
  (let ((home *package*))
    (wasm-analysis-tools/curve:with-context ()
      (setf (gethash "kernel" wasm-analysis-tools/curve:*bank-index*) 12)
      (rove:ok (eq *package* (find-package :wasm-analysis-tools/curve)))
      (wasm-analysis-tools/curve:with-context ()
        (rove:ok (zerop (hash-table-count wasm-analysis-tools/curve:*bank-index*))))
      (rove:signals (wasm-analysis-tools/curve:with-context () (error "abort run")) 'error)
      (rove:ok (= 12 (gethash "kernel" wasm-analysis-tools/curve:*bank-index*))))
    (rove:ok (eq home *package*))
    (wasm-analysis-tools/curve:with-context ()
      (rove:ok (zerop (hash-table-count wasm-analysis-tools/curve:*bank-index*))))))

(rove:deftest independent-module-analysis
  (let ((m (stack-wasm:validate-module
            (stack-wasm:read-wat
             "(module (memory 1)
                (func (result i32) i32.const 5)
                (func (export \"a\") (result i32) call 0)
                (func (export \"b\") (result i32) call 1)
                (func (result i32) i32.const 0 i32.load)
                (func (result i32) call 3))"))))
    (rove:ok (equal '(0) (wasm-analysis-tools/extraction:common-helpers m)))
    (rove:ok (equal '(0 1 2) (sort (wasm-analysis-tools/resize:closed-functions m) #'<)))))

(rove:deftest independent-calculations
  (rove:ok (equal '(-253 512) (wasm-analysis-tools/contracts:map-bounds '(2 0 -1 2))))
  (rove:ok (equal '(0 0 0 0 0 4)
                  (wasm-analysis-tools/discovery:dv-plus (wasm-analysis-tools/discovery:dv 1)
                                                         (wasm-analysis-tools/discovery:dv 3))))
  (rove:ok (= 17 (wasm-analysis-tools/active:am-fold '(:add (:mul :y 2) 3) 7)))
  (rove:ok (wasm-analysis-tools/hierarchy:h-linear '(1 2)))
  (rove:ok (not (wasm-analysis-tools/hierarchy:h-linear '(loop)))))

(rove:deftest all-profiles-load-without-fixtures
  (dolist (entry (list
                  #'wasm-analysis-tools/extraction:call-with-context
                  #'wasm-analysis-tools/resize:call-with-context
                  #'wasm-analysis-tools/match:call-with-context
                  #'wasm-analysis-tools/fragments:call-with-context
                  #'wasm-analysis-tools/blind:call-with-context
                  #'wasm-analysis-tools/heldout:call-with-context
                  #'wasm-analysis-tools/incremental:call-with-context
                  #'wasm-analysis-tools/curve:call-with-context
                  #'wasm-analysis-tools/procedures:call-with-context
                  #'wasm-analysis-tools/semantic:call-with-context
                  #'wasm-analysis-tools/families:call-with-context
                  #'wasm-analysis-tools/induction:call-with-context
                  #'wasm-analysis-tools/hierarchy:call-with-context
                  #'wasm-analysis-tools/contracts:call-with-context
                  #'wasm-analysis-tools/discovery:call-with-context
                  #'wasm-analysis-tools/recursive:call-with-context
                  #'wasm-analysis-tools/cross-domain:call-with-context
                  #'wasm-analysis-tools/retrieval:call-with-context
                  #'wasm-analysis-tools/active:call-with-context
                  #'wasm-analysis-tools/embeddings:call-with-context
                  #'wasm-analysis-tools/loops:call-with-context
                  #'wasm-analysis-tools/abi:call-with-context
                  #'wasm-analysis-tools/grammar:call-with-context
                  #'wasm-analysis-tools/recursive-abi:call-with-context
                  #'wasm-analysis-tools/meta:call-with-context
                  #'wasm-analysis-tools/contracts-abi:call-with-context
                  #'wasm-analysis-tools/interfaces:call-with-context))
    (rove:ok (funcall entry (lambda () (search "WASM-ANALYSIS-TOOLS/" (package-name *package*)))))))
