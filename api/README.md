# Common Lisp package index

Each linked file lists its exports, context defaults and native source files. Every package can be loaded without study data. The [standalone example](../standalone.lisp) shows analysis on an in-memory module. For a file-based workflow, prepare the corresponding [experiment](https://github.com/egao1980/wasm-executable-memory/tree/main/studies) and inspect its driver for the required files and execution order.

## Load one module

Each file under this directory defines one [ASDF package-inferred system](https://asdf.common-lisp.dev/asdf/The-package_002dinferred_002dsystem-extension.html). Use the full name before the colon in the table as the argument to `asdf:load-system`. The directory is the primary system's source root.

```lisp
(asdf:load-system "wasm-analysis-tools/active")
(wasm-analysis-tools/active:am-fold '(:add (:mul :y 2) 3) 7)
;; 17
```

The [pipeline helper](pipeline.lisp) supplies the compilation macro. [Analysis](analysis.lisp) provides instrumentation and layout fitting. The ABI modules that need the latter declare it as a dependency. Only embeddings and loops request the model and retrieval libraries. The aggregate systems below are convenient when working across several modules.

Run `sh check-modules.sh` from the repository root to load each system in its own SBCL process. For a subset, use `sh check-modules.sh api/extraction.lisp api/abi.lisp`. The checks verify the inferred class, the matching package and the absence of unrelated analysis packages.

[Study](study.lisp) provides manifest preparation, dispatch and verification. [Harness](harness.lisp) depends on study and adds Wasm instantiation, outcome checks and measurement. Both are package-inferred support modules. See the [CLI and examples](../README.md#run-a-study-or-replay-wasm-calls).

## Calling a package

```lisp
(asdf:load-system "wasm-analysis-tools/curve")

(wasm-analysis-tools/curve:with-context ()
  (setf (gethash "example" wasm-analysis-tools/curve:*bank-index*) 42)
  (gethash "example" wasm-analysis-tools/curve:*bank-index*))
;; 42, T

(wasm-analysis-tools/curve:with-context ()
  (hash-table-count wasm-analysis-tools/curve:*bank-index*))
;; 0
```

Pure numeric operations take ordinary arguments. For stateful operations use the package's `with-context` around a sequence of calls or pass a zero-argument function to `call-with-context`. The optional argument in `with-context (#p"/path/to/data/")` sets the Lisp pathname base. Each invocation binds independent state, restores prior bindings on exit and selects the package in which the Wasm reader interns instructions. Build symbolic input using the reader inside that scope. Literal symbols in caller source retain their original package.

The scope does not change the process working directory. For operations that invoke Node, run from the project directory with the corresponding drivers present. Set exported special variables such as the memory bank list to describe your inputs. A context starts empty and does not populate a corpus, infer an ABI or launch a model server on its own. Some entry points generate files. Use a fresh working directory.

## Extraction and synthesis

`(asdf:load-system "wasm-analysis-tools")`

| Package source | Example entry point | Reference experiment |
|---|---|---|
| [extraction](extraction.lisp) | `wasm-analysis-tools/extraction:common-helpers` | wasm-reuse |
| [resize](resize.lisp) | `wasm-analysis-tools/resize:closed-functions` | resize-discovery |
| [match](match.lisp) | `wasm-analysis-tools/match:closed-indices` | wasm-cross-match |
| [fragments](fragments.lisp) | `wasm-analysis-tools/fragments:arithmetic-tree` | wasm-fragments |
| [blind](blind.lisp) | `wasm-analysis-tools/blind:anon-scan` | blind-study |
| [heldout](heldout.lisp) | `wasm-analysis-tools/heldout:index-bank` | heldout |
| [incremental](incremental.lisp) | `wasm-analysis-tools/incremental:e-plan` | incremental |
| [curve](curve.lisp) | `wasm-analysis-tools/curve:curve-score` | learning-curve |
| [procedures](procedures.lisp) | `wasm-analysis-tools/procedures:p-gather` | procedures |
| [semantic](semantic.lisp) | `wasm-analysis-tools/semantic:sx-select` | semantic-loops |
| [families](families.lisp) | `wasm-analysis-tools/families:fx-learn` | families |
| [induction](induction.lisp) | `wasm-analysis-tools/induction:u-fit` | induction |
| [hierarchy](hierarchy.lisp) | `wasm-analysis-tools/hierarchy:h-linear` | hierarchy |
| [contracts](contracts.lisp) | `wasm-analysis-tools/contracts:map-bounds` | contracts |
| [discovery](discovery.lisp) | `wasm-analysis-tools/discovery:dv-plus` | discovery |
| [recursive](recursive.lisp) | `wasm-analysis-tools/recursive:rr-harvest` | recursive |
| [cross-domain](cross-domain.lisp) | `wasm-analysis-tools/cross-domain:cx-generalize` | cross-domain |
| [retrieval](retrieval.lisp) | `wasm-analysis-tools/retrieval:sr-bank` | semantic-retrieval |
| [active](active.lisp) | `wasm-analysis-tools/active:am-fold` | active-synthesis |

## Retrieval and ABI analysis

`(asdf:load-system "wasm-analysis-tools/compiled")`

| Package source | Example entry point | Reference experiment |
|---|---|---|
| [embeddings](embeddings.lisp) | `wasm-analysis-tools/embeddings:we-summary` | learned-embeddings |
| [loops](loops.lisp) | `wasm-analysis-tools/loops:m-replay` | wasm-loop-reuse |
| [abi](abi.lisp) | `wasm-analysis-tools/abi:a-all` | wasm-abi-discovery |
| [grammar](grammar.lisp) | `wasm-analysis-tools/grammar:g-grammar` | wasm-grammar-induction |
| [recursive-abi](recursive-abi.lisp) | `wasm-analysis-tools/recursive-abi:r-learn` | wasm-recursive-abi |
| [meta](meta.lisp) | `wasm-analysis-tools/meta:x-induce` | wasm-meta-grammar |
| [contracts-abi](contracts-abi.lisp) | `wasm-analysis-tools/contracts-abi:x-fit` | wasm-contract-induction |
| [interfaces](interfaces.lisp) | `wasm-analysis-tools/interfaces:od-run` | wasm-interface-discovery |

The ABI evaluator accepts a challenge-building function. The experiment supplies the generator and the judging data. The runtime observation scripts use V8. For direct symbolic checks see [wasm-pair-check](../README.md#verify-a-substitution).

## Implementation

ASDF infers the system dependencies from each package definition. At compile time [define-api](pipeline.lisp) reads the selected definitions with reader evaluation disabled in the destination package. This preserves distinct instruction symbols and incompatible versions of functions across generations. The resulting compiled functions are ordinary package exports. Loading a module requires no notebook or benchmark data. After editing a shared source under pipelines/, reload the consuming module with `:force t` to recompile its definitions.
