(require :asdf)
(asdf:load-system "wasm-analysis-tools")

(let* ((module
         (stack-wasm:validate-module
          (stack-wasm:read-wat
           "(module (memory 1)
              (func (result i32) i32.const 17)
              (func (export \"left\") (result i32) call 0)
              (func (export \"right\") (result i32) call 0)
              (func (result i32) i32.const 0 i32.load)
              (func (result i32) call 3))")))
       (shared (wasm-analysis-tools/extraction:common-helpers module))
       (closed (sort (wasm-analysis-tools/resize:closed-functions module) #'<))
       (folded (wasm-analysis-tools/active:am-fold '(:add (:mul :y 2) 3) 7)))
  (assert (and (equal shared '(0)) (equal closed '(0 1 2)) (= folded 17)))
  (format t "~&Shared functions ~S~%State-free candidates ~S~%Specialized value ~D~%"
          shared closed folded))
