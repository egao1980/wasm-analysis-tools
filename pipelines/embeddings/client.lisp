(in-package :cl-user)
(defun we-client (url env-file)
 (let* ((prefix "UNSLOTH_API_KEY=")
        (key (with-open-file (in env-file)
               (loop for l = (read-line in nil nil) while l
                when (uiop:string-prefix-p prefix l)
                 return (string-trim '(#\Space #\Tab #\Return #\" #\') (subseq l (length prefix)))))))
   (assert (plusp (length key)))
   (stack-llm-openai:make-openai-compat-backend :base-url url :api-key key
     :embedding-model "Qwen3-Embedding-0.6B-GGUF" :request-timeout 150)))
(defun we-embed (backend strings)
 (let* ((response (stack-llm:embed backend strings))
        (seq (sort (coerce (stack-llm:llm-embed-result-embeddings response) 'list) #'< :key #'stack-llm:llm-embedding-index)))
  (assert (= (length strings) (length seq)))
  (loop for e in seq for j from 0
    do (assert (= j (stack-llm:llm-embedding-index e)))
    collect (coerce (stack-llm:llm-embedding-vector e) '(simple-array single-float (*))))))
