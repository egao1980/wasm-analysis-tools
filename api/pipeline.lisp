(defpackage #:wasm-analysis-tools/pipeline
  (:use #:cl)
  (:export #:define-api))
(in-package #:wasm-analysis-tools/pipeline)

;; Shared sources are read at compile time in the consuming package. This keeps
;; incompatible generations of the same algorithm and their WAT symbols apart.
(eval-when (:compile-toplevel :load-toplevel :execute)
  (defun component-forms (file)
    (let* ((origin (or *compile-file-truename* *load-truename*))
           (base (uiop:pathname-parent-directory-pathname
                  (uiop:pathname-directory-pathname origin)))
           (*read-eval* nil))
      (with-open-file (stream (merge-pathnames file base))
        (loop for form = (read stream nil nil) while form
              do (unless (member (car form) '(defun defmacro defstruct defparameter defvar))
                   (error "Unexpected definition in ~A: ~S" file (car form)))
              collect form)))))

(defmacro define-api (call scope defaults &rest components)
  "Compile the selected native Lisp components into the current package.
Expose their functions and give callers a fresh dynamic scope for every run."
  (let* ((forms (loop for file in components append (component-forms file)))
         (variables (loop for (op name value) in forms
                          when (member op '(defvar defparameter))
                          collect (list name value)))
         (bindings (remove-duplicates (append defaults variables)
                                      :key #'car :from-end t))
         (namespace (package-name *package*)))
    `(progn
       (declaim (special ,@(mapcar #'car bindings)))
       ,@forms
       (defun ,call (thunk &optional directory)
         "Call THUNK with fresh pipeline state and a local pathname base.
Use an absolute directory pathname to select a workspace."
         (let* ((*package* (find-package ,namespace))
                (*default-pathname-defaults*
                  (if directory
                      (truename (uiop:ensure-directory-pathname directory))
                      *default-pathname-defaults*))
                ,@bindings)
           (funcall thunk)))
       (defmacro ,scope ((&optional directory) &body body)
         "Run BODY in a new context. Nested contexts restore outer bindings."
         (list ',call (list* 'lambda nil body) directory)))))
