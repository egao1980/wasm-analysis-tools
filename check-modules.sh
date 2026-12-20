#!/bin/sh
# Invoke with sh check-modules.sh. Each SBCL image gets its own cl-repo registry.
set -eu
cd "$(dirname "$0")"
if [ "$#" -eq 0 ]; then set -- api/*.lisp; fi
for file do
  module=${file##*/}
  cl-repo run -- sbcl --no-userinit --no-sysinit --script check-module.lisp "wasm-analysis-tools/${module%.lisp}"
done
