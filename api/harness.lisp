(defpackage #:wasm-analysis-tools/harness
  (:use #:cl)
  (:import-from #:wasm-backend-lisp)
  (:import-from #:wasm-protocol)
  (:import-from #:wasm-analysis-tools/study #:child-path #:read-json #:file-digest)
  (:export #:load-module #:make-memory #:run-cases #:measure #:check-call))

(in-package #:wasm-analysis-tools/harness)

(defun load-module (source &key imports (engine (make-instance 'wasm-backend-lisp:lisp-engine)))
  "Instantiate a binary pathname, octets or a previously decoded module."
  (stack-wasm:instantiate engine
                          (if (typep source 'stack-wasm:wasm-module) source (stack-wasm:read-wasm source))
                          :imports imports))

(defun make-memory(pages &optional (maximum pages))
  (stack-wasm:instance-export
   (load-module (stack-wasm:read-wat
                 (format nil "(module (memory (export \"m\") ~D ~D))" pages maximum))) "m"))

(defun measure (thunk)
  "Adaptive batches, five timed samples. Return repetitions, median ns/call and last result."
  (let ((n 1) (sink nil))
    (flet ((batch ()
             (let ((start (get-internal-real-time)))
               (dotimes (i n) (setf sink (funcall thunk)))
               (- (get-internal-real-time) start))))
      (loop while (and (< (batch) (/ internal-time-units-per-second 200))
                       (< n 1048576)) do (setf n (* 2 n)))
      (let ((median (third (sort (loop repeat 5 collect (batch)) #'<))))
        (values n (/ (* 1d9 median) (* n internal-time-units-per-second)) sink)))))

(defun literal (cell kind)
  ;; [JS spelling, binary32 bits, binary64 bits as decimal text].
  (ecase kind
    (:f32 (stack-wasm:make-wasm-float kind (aref cell 1)))
    (:f64 (stack-wasm:make-wasm-float kind (parse-integer (aref cell 2))))
    (:i32
     ;; JS ToInt32 truncates the Number, then wraps modulo 2^32.
     ;; Use the recorded binary64 value even for exponential JS spellings.
     (let* ((number (if (> (length cell) 2)
                        (stack-wasm:wasm-float-number (literal cell :f64))
                        ;; Direct CHECK-CALL users can supply just integer text.
                        (parse-integer (aref cell 0))))
            (raw (if (numberp number) (truncate number) 0)))
       (- (mod (+ raw #x80000000) #x100000000) #x80000000)))
    (:i64
     (let* ((raw (parse-integer (string-right-trim "n" (aref cell 0))))
            (unsigned (ldb (byte 64 0) raw)))
       (if (logbitp 63 unsigned) (- unsigned (ash 1 64)) unsigned)))))

(defun matches (actual cells)
  (and (= (length actual) (length cells))
       (loop for value in actual for cell across cells
             always (if (stack-wasm:wasm-float-p value)
                        (let ((ref (literal cell (stack-wasm:wasm-float-kind value))))
                          (or (and (stack-wasm:wasm-float-nan-p ref)
                                   (stack-wasm:wasm-float-nan-p value))
                              (= (stack-wasm:wasm-float-bits ref) (stack-wasm:wasm-float-bits value))))
                        (= value (parse-integer (string-right-trim "n" (aref cell 0))))))))

(defun check-call (instance row &key memory before after benchmark)
  "Check results, trap status and visible memory. Only stable successes can be timed."
  (let* ((name (gethash "name" row))
         (f (stack-wasm:instance-export instance name))
         (params (stack-wasm:func-type-params (stack-wasm:extern-type f)))
         (cells (gethash "args" row))
         (expected (gethash "result" row))
         (trap (gethash "trap" row)))
    ;; Missing JS arguments become undefined (NaN for numeric conversion,
    ;; hence zero for i32). A missing BigInt cannot be passed to i64.
    (let ((args (loop for param across (coerce params 'vector)
                      for i from 0
                      for kind = (stack-wasm:num-type-kind (cdr param))
                      collect (if (< i (length cells))
                                  (literal (aref cells i) kind)
                                  (ecase kind
                                    (:i32 0)
                                    (:f32 (stack-wasm:make-wasm-float :f32 #x7fc00000))
                                    (:f64 (stack-wasm:make-wasm-float :f64 #x7ff8000000000000)))))))
      (when memory
        (let ((delta (- (/ (length before) 65536) (stack-wasm:memory-size memory))))
          (when (plusp delta) (stack-wasm:memory-grow memory delta)))
        (assert (= (length before) (* 65536 (stack-wasm:memory-size memory))))
        (stack-wasm:memory-write memory 0 before))
      (flet ((call () (stack-wasm:invoke instance f args))
             (check-memory ()
               (when memory
                 (assert (= (length after) (* 65536 (stack-wasm:memory-size memory))))
                 (assert (equalp after (stack-wasm:memory-read memory 0 (length after)))))))
        (let ((result (handler-case (call) (stack-wasm:wasm-trap () :trap))))
          (unless (if trap (eq result :trap) (and (listp result) (matches result expected)))
            (error "Unexpected result ~S for ~A ~S, expected ~S" result name args (or trap expected))))
        (check-memory)
        (if (and benchmark (not trap) (gethash "bench" row))
            (multiple-value-bind (n ns sink)
                (measure (ecase (cond ((equal "restore" (gethash "bench" row)) :restore)
                                      ((equal "invoke" (gethash "bench" row)) :invoke))
                           (:restore (lambda () (stack-wasm:memory-write memory 0 before) (call)))
                           (:invoke #'call)))
              (assert (matches sink expected))
              (check-memory)
              (values n ns))
            (values 0 0d0))))))

(defun read-bytes (path)
  (with-open-file (in path :element-type '(unsigned-byte 8))
    (let ((v (make-array (file-length in) :element-type '(unsigned-byte 8))))
      (assert (= (length v) (read-sequence v in)))
      v)))

(defun run-cases(root id &key benchmark (output *standard-output*))
  "Replay trusted recorded exports. No JavaScript, compiler, server or model is needed."
  (let* ((dir (uiop:ensure-directory-pathname (child-path root id)))
         (rows (read-json (child-path dir "cases.json")))
         (cache (make-hash-table :test #'equal))
         (count 0))
    (labels ((fetch (key reader)
               (unless (eq key :null)
                 (or (gethash key cache)
                     (let ((path (child-path dir key)))
                       (assert (equal key (file-digest path)))
                       (setf (gethash key cache) (funcall reader path))))))
             (run (row index)
               (let* ((module (fetch (gethash "module" row) #'stack-wasm:read-wasm))
                      (before (fetch (gethash "before" row) #'read-bytes))
                      (after (fetch (gethash "after" row) #'read-bytes))
                      (link (gethash "link" row))
                      (prefix (loop for prior across (gethash "prefix" row #())
                                    do (assert (< prior index))
                                    collect (aref rows prior)))
                      (shared
                        (when link
                          (let ((chain (append prefix (list row))))
                            (flet ((pages (record key)
                                     (/ (length (fetch (gethash key record) #'read-bytes)) 65536)))
                              (make-memory (pages (first chain) "before")
                                           (loop for record in chain
                                                 maximize (max (pages record "before")
                                                               (pages record "after"))))))))
                      (imports (when link (list (cons (gethash "module" link)
                                                      (list (cons (gethash "name" link) shared))))))
                      (instance (load-module module :imports imports))
                      (memory (or shared (and before (stack-wasm:instance-export instance (gethash "memory" row))))))
                 (assert (or (null before) memory))
                 ;; Some modules maintain a private stack pointer across calls.
                 (dolist (previous prefix)
                   (assert (equal (gethash "module" row) (gethash "module" previous)))
                   (check-call instance previous :memory memory
                                                 :before (fetch (gethash "before" previous) #'read-bytes)
                                                 :after (fetch (gethash "after" previous) #'read-bytes)))
                 (multiple-value-bind (n ns)
                     (check-call instance row :memory memory :before before :after after :benchmark benchmark)
                   (format output "~A~C~D~C~A~C~A~C~A~C~D~C~,2F~%"
                           id #\Tab index #\Tab (gethash "driver" row) #\Tab (gethash "name" row) #\Tab
                           (cond ((gethash "trap" row) "trap") ((not (eq before after)) "write")
                                 (before "stable") (t "scalar"))
                           #\Tab n #\Tab ns)))))
      (loop for row across rows for index from 0 do
        (handler-case (run row index)
          (error (e) (error "Study ~A case ~D (~A): ~A" id index (gethash "name" row) e)))
        (incf count))
      (assert (plusp count))
      count)))
