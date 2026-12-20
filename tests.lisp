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
