(in-package :cl-user)

(defvar *we-dir* (truename "./"))
(defun we-path (s) (merge-pathnames s *we-dir*))
(defparameter *we-type* "(?:u?int(?:8|16|32|64)_t|(?:unsigned|signed)(?:\\s+(?:char|short|int|long))?|int|short|char|long|_Bool|bool|size_t|ptrdiff_t)")
(defparameter *we-match*
 (cl-ppcre:create-scanner
  (format nil "(?m)^[ \\t]*(?:(?:static|inline|extern|__inline__|[\\w_]*inline[\\w_]*)\\s+)*(~a)\\s+([A-Za-z_]\\w*)\\s*\\(((?:[\\w\\s,]){1,120})\\)\\s*\\{([^{}#]{5,500})\\}" *we-type*)))
(defparameter *we-arg*
 (cl-ppcre:create-scanner (format nil "^\\s*(?:const\\s+)?~a\\s+[A-Za-z_]\\w*\\s*$" *we-type*)))
(defparameter *we-skip* (cl-ppcre:create-scanner "(?i)(test|examples?|contrib|bench|fuzz|/tools/|/doc/|/vendor/|third.party|/deps/|crypto|sha[0-9]|cipher|aes|/ssl/|/md5|/tls/|password|/deps/|/asm/|/security|/samples/)"))
(defparameter *we-comment* (cl-ppcre:create-scanner "(?s)/\\*.*?\\*/|//[^\\n]*"))
(defparameter *we-prelude*
 "typedef unsigned char uint8_t; typedef signed char int8_t;
typedef unsigned short uint16_t; typedef short int16_t;
typedef unsigned int uint32_t; typedef int int32_t;
typedef unsigned long long uint64_t; typedef long long int64_t;
typedef unsigned int size_t; typedef int ptrdiff_t; typedef _Bool bool;
enum { false=0, true=1 };")
(defun we-read-forms (file)
 (let ((*read-eval* nil))
  (with-open-file (s (we-path file))
   (loop for r = (read s nil nil) while r collect r))))
(defun we-scan ()
 (let ((k 0) (stats nil) (seen (make-hash-table :test #'equal)) (*print-pretty* nil))
  (with-open-file (out (we-path "build/candidates.sexp") :direction :output :if-exists :supersede)
   (dolist (lib (sort (uiop:subdirectories (we-path "src/")) #'string< :key #'namestring))
    (let ((start k) (name (car (last (pathname-directory lib)))))
     (dolist (f (sort (append (directory (merge-pathnames "**/*.c" lib)) (directory (merge-pathnames "**/*.h" lib))) #'string< :key #'namestring))
      (let ((rel (enough-namestring f lib)))
       (unless (cl-ppcre:scan *we-skip* rel)
        (let ((txt (uiop:read-file-string f :external-format :latin-1)))
         (when (< (length txt) 1500000)
          (cl-ppcre:do-register-groups (type fn args body)
              (*we-match* (cl-ppcre:regex-replace-all *we-comment* txt " "))
            (let* ((params (cl-ppcre:split "," args))
                   (key (list name fn body)))
             (when (and (<= 1 (length params) 2)
                        (every (lambda (arg) (cl-ppcre:scan *we-arg* arg)) params)
                        (search "return" body)
                        (not (cl-ppcre:scan "(?:\\b(?:while|for|goto|asm|do|static|volatile|extern|__asm__|union|struct)\\b|\\[|\\]|->|[\"\\\\]|__builtin)" body))
                        (not (cl-ppcre:scan *we-skip* fn))
                        (not (gethash key seen)))
              (setf (gethash key seen) t)
              (incf k)
              (format out "~s~%" (list k name rel fn (length params) type args body))))))))))
     (push (list name (- k start)) stats))))
  (list k (nreverse stats))))
(defun we-emit-c (rows file)
 (with-open-file (out (we-path file) :direction :output :if-exists :supersede)
   (write-line *we-prelude* out)
   (loop for (k lib rel name n type args body) in rows do
     (format out "#line 1 \"f~d\"~%~a f~d(~a) {~a}~%" k type k args body))))
