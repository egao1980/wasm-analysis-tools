(require :asdf)
(asdf:load-asd (truename "wasm-pair-check.asd"))
(asdf:load-system "wasm-pair-check")

(when (first (uiop:command-line-arguments))
  (setf *default-pathname-defaults*
        (truename (uiop:ensure-directory-pathname (first (uiop:command-line-arguments))))))
(format t "~&~s~%" (wasm-pair-check:run-batch (truename "work/")))
(let ((n 0))
  (with-open-file (in "work/verdicts.csv")
    (read-line in)
    (loop for row = (read-line in nil nil) while row
          for fields = (uiop:split-string row :separator '(#\,))
          when (equal "equivalent" (second fields)) do
          (let ((name (format nil "work/proofs/~a" (first fields))))
            (assert (sat-protocol/conformance:check-unsat-proof
                     (sat-protocol:read-dimacs (pathname (concatenate 'string name ".cnf")))
                     (sat-protocol:read-drat (pathname (concatenate 'string name ".drat")))))
            (incf n))))
  (format t "~d certificates checked from disk~%" n))
