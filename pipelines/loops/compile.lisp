(in-package :cl-user)
(defun m-run (&rest args)
 (uiop:run-program args :directory *mx* :output :string :error-output :interactive))
(defun m-build (build)
  (let* ((bin (format nil "build/~a.wasm" build))
         (obj (format nil "build/~a.o" build)))
    (if (uiop:string-prefix-p "zig" build)
        (progn
          (uiop:run-program (list "env" (format nil "ZIG_GLOBAL_CACHE_DIR=~a" (mx ".zig")) "zig" "translate-c" "-target" "wasm32-freestanding" "build/loops.c")
                            :directory *mx* :output (mx "build/external.zig") :if-output-exists :supersede :error-output :interactive)
          (m-run "env" (format nil "ZIG_GLOBAL_CACHE_DIR=~a" (mx ".zig")) "zig" "build-exe" "build/external.zig" "-fno-llvm" "-target" "wasm32-freestanding"
                 (if (equal build "zigfast") "-OReleaseFast" "-OReleaseSmall") "-fno-entry" "-rdynamic"
                 (concatenate 'string "-femit-bin=" bin)))
        (progn
          (m-run (if (uiop:string-prefix-p "apple" build) "clang" (or (uiop:getenv "LLVM_CLANG") "/opt/homebrew/opt/llvm@22/bin/clang"))
                 "--target=wasm32" "-ffreestanding" "-fwrapv" "-fno-strict-aliasing" "-fno-builtin" "-w" (format nil "-O~A" (car (last (coerce build 'list))))
                 "-c" "build/loops.c" "-o" obj)
          (m-run "zig" "wasm-ld" "--no-entry" "--export-all" "--strip-all" obj "-o" bin)))
    (m-run "wasm-tools" "validate" bin)
    (list build (with-open-file (s (mx bin) :element-type '(unsigned-byte 8)) (file-length s)))))

(defun m-load-assets ()
 (let ((*load-pathname* nil) (*load-truename* nil))
   (eval (list 'asdf:defsystem "loop-assets" :pathname (mx "build/")
            :components (loop for id in *variants* collect (list :wasm-file id)))))
 (asdf:load-system "loop-assets" :force t)
 (loop for id in *variants* collect (length (asdf-wasm:module-bytes "loop-assets" id))))
