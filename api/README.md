# Common Lisp package index

Each linked file lists its exports, context defaults and native source files. Every package can be loaded without study data. The [standalone example](../standalone.lisp) shows analysis on an in-memory module. For a file-based workflow, prepare the corresponding [experiment](https://github.com/egao1980/wasm-executable-memory/tree/main/studies) and inspect its driver for the required files and execution order.

## Calling a package

```lisp
(asdf:load-system "wasm-analysis-tools")
(wasm-analysis.active:am-fold '(:add (:mul :y 2) 3) 7)
;; 17

(wasm-analysis.curve:with-context ()
  (setf (gethash "example" wasm-analysis.curve:*bank-index*) 42)
  (gethash "example" wasm-analysis.curve:*bank-index*))
;; 42, T

(wasm-analysis.curve:with-context ()
  (hash-table-count wasm-analysis.curve:*bank-index*))
;; 0
```

Pure numeric operations take ordinary arguments. For stateful operations use the package's `with-context` around a sequence of calls or pass a zero-argument function to `call-with-context`. The optional argument in `with-context (#p"/path/to/data/")` sets the Lisp pathname base. Each invocation binds independent state, restores prior bindings on exit and selects the package in which the Wasm reader interns instructions. Build symbolic input using the reader inside that scope. Literal symbols in caller source retain their original package.

The scope does not change the process working directory. For operations that invoke Node, run from the project directory with the corresponding drivers present. Set exported special variables such as the memory bank list to describe your inputs. A context starts empty and does not populate a corpus, infer an ABI or launch a model server on its own. Some entry points generate files. Use a fresh working directory.

## Extraction and synthesis

`(asdf:load-system "wasm-analysis-tools")`

| Package source | Example entry point | Reference experiment |
|---|---|---|
| [extraction](extraction.lisp) | `wasm-analysis.extraction:common-helpers` | wasm-reuse |
| [resize](resize.lisp) | `wasm-analysis.resize:closed-functions` | resize-discovery |
| [match](match.lisp) | `wasm-analysis.match:closed-indices` | wasm-cross-match |
| [fragments](fragments.lisp) | `wasm-analysis.fragments:arithmetic-tree` | wasm-fragments |
| [blind](blind.lisp) | `wasm-analysis.blind:anon-scan` | blind-study |
| [heldout](heldout.lisp) | `wasm-analysis.heldout:index-bank` | heldout |
| [incremental](incremental.lisp) | `wasm-analysis.incremental:e-plan` | incremental |
| [curve](curve.lisp) | `wasm-analysis.curve:curve-score` | learning-curve |
| [procedures](procedures.lisp) | `wasm-analysis.procedures:p-gather` | procedures |
| [semantic](semantic.lisp) | `wasm-analysis.semantic:sx-select` | semantic-loops |
| [families](families.lisp) | `wasm-analysis.families:fx-learn` | families |
| [induction](induction.lisp) | `wasm-analysis.induction:u-fit` | induction |
| [hierarchy](hierarchy.lisp) | `wasm-analysis.hierarchy:h-linear` | hierarchy |
| [contracts](contracts.lisp) | `wasm-analysis.contracts:map-bounds` | contracts |
| [discovery](discovery.lisp) | `wasm-analysis.discovery:dv-plus` | discovery |
| [recursive](recursive.lisp) | `wasm-analysis.recursive:rr-harvest` | recursive |
| [cross-domain](cross-domain.lisp) | `wasm-analysis.cross-domain:cx-generalize` | cross-domain |
| [retrieval](retrieval.lisp) | `wasm-analysis.retrieval:sr-bank` | semantic-retrieval |
| [active](active.lisp) | `wasm-analysis.active:am-fold` | active-synthesis |

## Retrieval and ABI analysis

`(asdf:load-system "wasm-analysis-tools/compiled")`

| Package source | Example entry point | Reference experiment |
|---|---|---|
| [embeddings](embeddings.lisp) | `wasm-analysis.embeddings:we-summary` | learned-embeddings |
| [loops](loops.lisp) | `wasm-analysis.loops:m-replay` | wasm-loop-reuse |
| [abi](abi.lisp) | `wasm-analysis.abi:a-all` | wasm-abi-discovery |
| [grammar](grammar.lisp) | `wasm-analysis.grammar:g-grammar` | wasm-grammar-induction |
| [recursive-abi](recursive-abi.lisp) | `wasm-analysis.recursive-abi:r-learn` | wasm-recursive-abi |
| [meta](meta.lisp) | `wasm-analysis.meta:x-induce` | wasm-meta-grammar |
| [contracts-abi](contracts-abi.lisp) | `wasm-analysis.contracts-abi:x-fit` | wasm-contract-induction |
| [interfaces](interfaces.lisp) | `wasm-analysis.interfaces:od-run` | wasm-interface-discovery |

The ABI evaluator accepts a challenge-building function. The experiment supplies the generator and the judging data. The runtime observation scripts use V8. For direct symbolic checks see [wasm-pair-check](../README.md#verify-a-substitution).

## Implementation

The ASDF systems track shared Lisp files as source dependencies. At compile time [define-api](../pipeline.lisp) reads the selected definitions with reader evaluation disabled in the destination package. This preserves distinct instruction symbols and incompatible versions of functions across generations. The resulting compiled functions are ordinary package exports. Neither system reads Markdown or runs a study when loaded.
