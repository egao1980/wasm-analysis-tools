(in-package #:wasm-pair-check)

(rove:deftest residual-gates
  ;; Two different circuits test the same three low bits.
  (let* ((x '(:arg 0 0)) (masked (list :or x #xfffffff8))
         (p (list :i32.eq masked #xfffffffd))
         (q (list :i32.eq (list :i32.xor masked 3) #xfffffffe))
         (r (list :i32.eq (list :i32.xor masked 3) #xffffffff)))
    (rove:ok (eq :equivalent (first (solve-pair (list (list p q))))))
    (rove:ok (eq :different (first (solve-pair (list (list p r))))))
    (rove:ok (eq :equivalent
                 (first (solve-pair (list (list (list :i32.mul x 2) (list :add x x)))))))
    (rove:ok (eq :different
                 (first (solve-pair (list (list (list :i32.lt_s x 0) 0))))))))
(rove:deftest memory-contract
  (let ((*relative-call* t) (s (make-state)))
    (rove:ok (rove:signals (load-word s '(:ptr 0 1024)) 'error))
    (rove:ok (rove:signals (load-word s '(:ptr 0 1)) 'error))
    (rove:ok (rove:signals (load-word s 12) 'error))
    (move-page s 65536 0 65536)
    (rove:ok (rove:signals (load-word s 8192) 'error))
    (rove:ok (rove:signals (move-page s 0 65536 32) 'error))))

(rove:deftest layout-inference
  (let* ((example '((4 (0 4 :n nil) (12 4 :ptr nil))
                    (6 (0 4 :n nil) (16 4 :ptr nil))))
         (plan (wasm-analysis:fit-layout example 32)))
    (rove:ok (equal '(((0 0 4 :n nil 0) (4 2 4 :ptr nil 0))) plan))
    (rove:ok (null (wasm-analysis:fit-layout (list (first example)) 32)))
    (rove:ok (null (wasm-analysis:fit-layout example 4096)))
    (rove:ok (wasm-analysis:meter-module
              (stack-wasm:read-wat "(module (memory 2 2) (func (param i32) (result i32) local.get 0 i32.load))")))))
