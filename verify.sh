#!/bin/sh
set -eu
if [ "$#" -ne 2 ]; then
  echo 'usage: sh verify.sh CORPUS.json OUTPUT-DIRECTORY' >&2
  exit 2
fi
here=$(CDPATH='' cd "$(dirname "$0")" && pwd)
node "$here/prepare.mjs" "$1" "$2"
dest=$(CDPATH='' cd "$2" && pwd)
cd "$here"
cl-repo run -- sbcl --no-userinit --no-sysinit --script run.lisp "$dest"
