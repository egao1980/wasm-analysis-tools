(defpackage #:wasm-analysis-tools/study
  (:use #:cl)
  (:import-from #:json-protocol)
  (:import-from #:json-backend-jzon)
  (:import-from #:crypto-protocol)
  (:import-from #:cl-ppcre)
  (:export #:prepare #:replay #:verify #:file-digest #:child-path #:read-json))

(in-package #:wasm-analysis-tools/study)

(defun read-json (path)
  (stack-json:decode (uiop:read-file-string path) :duplicate-keys :error))

(defun file-digest (path)
  (with-open-file (in path :element-type '(unsigned-byte 8))
    (let ((bytes (make-array (file-length in) :element-type '(unsigned-byte 8))))
      (assert (= (length bytes) (read-sequence bytes in)))
      (string-downcase (format nil "~{~2,'0X~}" (coerce (stack-crypto:digest bytes) 'list))))))

(defun child-path (directory name)
  "Resolve a trusted manifest's relative file name, rejecting traversal."
  (unless (and (plusp (length name))
               (not (find #\\ name))
               (not (find #\: name))
               (not (some (lambda (part) (member part '("" "." "..") :test #'equal))
                          (uiop:split-string name :separator "/"))))
    (error "Invalid study path ~S" name))
  (merge-pathnames (uiop:parse-unix-namestring name)
                   (uiop:ensure-directory-pathname directory)))

(defun prepare (manifest destination)
  "Rebuild the exact input tree in a new directory. Plans must be trusted."
  (let* ((manifest (truename manifest))
         (plan (read-json manifest))
         (base (uiop:pathname-directory-pathname manifest))
         (root (asdf:system-source-directory "wasm-analysis-tools"))
         (dir (uiop:ensure-directory-pathname destination)))
    (unless (and (eql 1 (gethash "version" plan))
                 (plusp (hash-table-count (gethash "expected" plan))))
      (error "Expected a version 1 plan with checks"))
    (when (probe-file dir) (error "Destination already exists: ~A" dir))
    (ensure-directories-exist dir)
    (map nil (lambda (d) (ensure-directories-exist
                          (uiop:ensure-directory-pathname (child-path dir d))))
         (gethash "directories" plan))
    (maphash
     (lambda (name entry)
       (let* ((source (aref entry 0))
              (target (child-path dir name))
              (input (if (char= (char source 0) #\@)
                         (child-path root (subseq source 1))
                         (child-path base source))))
         (unless (equal (file-digest input) (aref entry 1))
           (error "Input digest differs: ~A" input))
         (ensure-directories-exist target)
         (when (probe-file target) (error "Duplicate input: ~A" name))
         (uiop:copy-file input target)))
     (gethash "files" plan))
    (maphash (lambda (name expected)
               (declare (ignore expected))
               (when (probe-file (child-path dir name)) (error "Preloaded output: ~A" name)))
             (gethash "expected" plan))
    plan))

(defun verify (plan dir)
  (let ((expected (gethash "expected" plan)))
    (maphash (lambda (name sha)
               (unless (equal sha (file-digest (child-path dir name)))
                 (error "Output digest differs: ~A" name))) expected)
    (format t "~&PASS ~A ~D regenerated files match~%" (gethash "id" plan)
            (hash-table-count expected))
    (hash-table-count expected)))

(defun command-form (argv folder)
  (format nil "(uiop:run-program (list~{ ~S~}) :directory (truename ~S) :output t :error-output t)"
          (coerce argv 'list) folder))

(defun transcript (stages dir)
  (with-output-to-string (out)
    (write-line "(require :asdf)" out)
    (write-line "(in-package :cl-user)" out)
    (loop for stage across stages
          for file = (gethash "lisp" stage)
          for folder = (subseq file 0 (1+ (or (position #\/ file :from-end t) -1)))
          for source = (uiop:read-file-string (child-path dir file))
          for count = 0 do
      (when (zerop (length folder)) (setf folder "./"))
      (map nil (lambda (argv) (write-line (command-form argv folder) out))
           (gethash "before" stage))
      (cl-ppcre:do-register-groups (body)
          ("(?ms)^```lisp\\n(.*?)^```[ \\t]*$" source)
        (when (< count (gethash "limit" stage most-positive-fixnum))
          (incf count)
          (write-line
           (cl-ppcre:regex-replace-all
            "(?i)(\\(defparameter \\*(?:out-dir|fx-home|u-home|h-home|example)\\* )#p\"\\./\""
            body (format nil "\\1(truename ~S)" folder)) out)
          (let* ((after (gethash "after" stage))
                 (next (and after (gethash (write-to-string count) after))))
            (when next (write-line (if (stringp next) next (command-form next folder)) out)))))
      (when (zerop count) (error "No Lisp blocks in ~A" file)))))

(defun registry ()
  (let ((base (uiop:ensure-directory-pathname
               (or (uiop:getenvp "CL_REPO_SYSTEMS")
                   (merge-pathnames ".local/share/cl-repository/systems/" (user-homedir-pathname))))))
    (format nil "~{~A:~}"
            (loop for pin in '("wasm-protocol/0.18.0/" "wasm-backend-lisp/0.10.0/"
                              "logic-protocol/0.8.0/" "logic-backend-datalog/0.8.0/"
                              "atomic-protocol/0.2.0/" "concurrency-protocol/0.2.0/"
                              "encoding-protocol/0.16.0/" "babel/0.5.0/"
                              "alexandria/1.0.1/" "trivial-features/1.0.1/")
                  for path = (merge-pathnames pin base)
                  when (probe-file path) collect path))))

(defun run-transcript (stages dir)
  (with-input-from-string (input (transcript stages dir))
    (uiop:run-program
     (list "env" (format nil "CL_SOURCE_REGISTRY=~A" (or (uiop:getenvp "CL_SOURCE_REGISTRY") (registry)))
           (format nil "XDG_CACHE_HOME=~A" (or (uiop:getenvp "MAP_CACHE") (child-path dir ".cache")))
           "sbcl" "--dynamic-space-size" (or (uiop:getenvp "WASM_HEAP_MB") "4096")
           "--no-userinit" "--no-sysinit" "--script" "/dev/stdin")
     :input input :output t :error-output t :directory dir)))

(defun replay (manifest destination &key dispatch)
  "Run a trusted plan. DISPATCH may implement an argv step and return true to consume it."
  (let* ((plan (prepare manifest destination))
         (dir (truename (uiop:ensure-directory-pathname destination))))
    (loop for step across (gethash "steps" plan) do
      (if (hash-table-p step)
          (run-transcript (gethash "transcripts" step) dir)
          (let ((argv (coerce step 'list)))
            (unless (and dispatch (funcall dispatch (gethash "id" plan) argv dir))
              (uiop:run-program argv :directory dir :output t :error-output t)))))
    (verify plan dir)))
