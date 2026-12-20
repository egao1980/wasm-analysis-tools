(in-package :cl-user)
(unless (find-package :wasm-analysis)
  (load (merge-pathnames "analysis.lisp" *load-truename*)))

;; The observer appends (effective address, signed width) events for scalar
;; loads and stores. No opcodes, addresses in the code or tags reach inference.
(defun c-meter (m) (wasm-analysis:meter-module m))
(defun c-prepare ()
 (m-load-assets)
 (loop for dir in '("training" "bank" "stress") sum
  (loop for f in (sort (directory (mx (format nil "~a/*.wasm" dir))) #'string< :key #'namestring)
        for mod = (c-meter (stack-wasm:read-wasm f :names nil :comments nil)) do
   (stack-wasm:write-wasm mod :stream (mx (format nil "metered/~a.wasm" (pathname-name f)))
                          :names nil :comments nil)
   count t)))
