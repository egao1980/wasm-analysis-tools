# Wasm analysis tools

Extract and compare Wasm routines, infer layouts from memory observations, synthesize adapters and test substitutions. The [pipeline catalog](pipelines/README.md) covers extraction through active synthesis. Data, recorded measurements and runnable [study manifests](https://github.com/egao1980/wasm-executable-memory/tree/main/studies) live in the experiments repository.

## Use the Common Lisp APIs

Each analysis has a matching ASDF system and Common Lisp package. For example, load extraction alone in an image configured for this checkout.

```lisp
(asdf:load-system "wasm-analysis-tools/extraction")
(wasm-analysis-tools/extraction:common-helpers
 (stack-wasm:validate-module
  (stack-wasm:read-wat
   "(module (func) (func (export \"a\") call 0) (func (export \"b\") call 0))")))
;; (0)
```

The [standalone example](standalone.lisp) constructs a five-function Wasm module in memory, finds a shared helper, excludes the function that reads memory and its caller, and specializes an expression. It runs with just the toolkit and Lisp dependencies.

```sh
cl-repo run -- sbcl --no-userinit --no-sysinit --script standalone.lisp
cl-repo test wasm-analysis-tools
node --test replay.test.mjs  # capture and replay with V8 and cl-repo's SBCL
sh check-modules.sh
```

```text
Shared functions (0)
State-free candidates (0 1 2)
Specialized value 17
```

Load `(asdf:load-system "wasm-analysis-tools")` for extraction through synthesis. Load `(asdf:load-system "wasm-analysis-tools/compiled")` for all 27 packages, including embedding retrieval and ABI discovery. See the [package index](api/README.md) for entry points, state and inputs.

```lisp
(asdf:load-system "wasm-analysis-tools/resize")
(let ((module (stack-wasm:validate-module (stack-wasm:read-wasm #p"input.wasm"))))
  (values (wasm-analysis-tools/extraction:common-helpers module)
          (wasm-analysis-tools/resize:closed-functions module)))
```

For code written against 0.1, change `wasm-analysis.extraction:common-helpers` to `wasm-analysis-tools/extraction:common-helpers` and use the same prefix change for other study packages. The original instrumentation system `wasm-pair-check/analysis` and nickname `wasm-analysis` remain available.

Use these two functions for simple modules without imports. The first tracks direct calls reachable from multiple exports. The second detects recognized state operations and propagates them along direct calls. Treat the results as candidates. Indirect dispatch, traps and the full set of Wasm effects require further checks.

## Run a study or replay Wasm calls

Load `wasm-analysis-tools/study` for trusted manifest execution. It stages inputs, validates SHA-256 digests through cl-stack, rejects preloaded outputs and checks regenerated files. `replay` accepts a `:dispatch` function of study ID, command argument list and directory. Return true after implementing a step in Lisp. The fallback runs the manifest command, including any remaining JavaScript.

Load `wasm-analysis-tools/harness` to execute Wasm in-process with `wasm-backend-lisp`. This example uses no Node installation.

```lisp
(asdf:load-system "wasm-analysis-tools/harness")
(let ((instance (wasm-analysis-tools/harness:load-module
                 (stack-wasm:read-wat
                  "(module (func (export \"twice\") (param i32) (result i32)
                     local.get 0 local.get 0 i32.add))"))))
  (stack-wasm:invoke instance "twice" '(21)))
;; (42)
```

From this directory, with the [experiment repository](https://github.com/egao1980/wasm-executable-memory/tree/main/engines) beside it, use a new destination for each command.

```sh
cl-repo run -- sbcl --no-userinit --no-sysinit --script study.lisp replay ../wasm-executable-memory/studies /tmp/studies wasm-reuse
# Given a prepared case tree, these commands need only Common Lisp.
cl-repo run -- sbcl --no-userinit --no-sysinit --script study.lisp check /tmp/cases /tmp/results.tsv wasm-reuse
cl-repo run -- sbcl --no-userinit --no-sysinit --script study.lisp bench /tmp/cases /tmp/timed.tsv wasm-reuse
```

[Recording](capture.mjs) and [reference execution](v8.mjs) use V8. [The Lisp harness](api/harness.lisp) consumes a study directory containing `cases.json` and content-addressed Wasm binaries and memory images. Numeric cells hold the JS spelling, binary32 bits and decimal binary64 bits. It checks all returned values, signed zero, NaN class, traps and full visible memory. A prefix restores private state by replaying earlier calls. The recorder supports numeric functions on closed modules or a single imported memory, with at most one visible memory up to 2 MiB at capture. It does not serialize host callbacks, tables or the entire VM. Use trusted local workloads only. Neither execution path sandboxes the study or limits its run time.

## Reuse the analysis primitives

Load `(asdf:load-system "wasm-analysis-tools/analysis")` for the Common Lisp operations. The following samples describe a length field and a pointer that moves two bytes per element.

```lisp
(wasm-analysis-tools/analysis:fit-layout
 '((4 (0 4 :n nil) (12 4 :ptr nil))
   (6 (0 4 :n nil) (16 4 :ptr nil))) 32)
;; (((0 0 4 :N NIL 0) (4 2 4 :PTR NIL 0)))
```

Each arm describes stores as (intercept slope width role index stride). A NIL result declines the fit. The check covers lengths zero through the given bound, within 2048 bytes. For trusted modules matching the instrumentation convention, `wasm-analysis-tools/analysis:meter-module` takes a wasm-protocol module and returns a validated module that logs scalar accesses to page one in page two. Reserve the second page, use integer loads and stores, and export memory and function f. This instrumentation does not cover general Wasm programs.

Run `node --test study.test.mjs` for a complete example with a tiny scalar Wasm module. For modules without memory effects the probe can use the original bytes directly.

```js
import {probe, fingerprint, bridge} from './interfaces.mjs';
import fs from 'node:fs';
const data = JSON.parse(fs.readFileSync('example.json'));
const bytes = Buffer.from(data.code.original, 'base64');
const ports = probe(bytes, {params:['i32'], results:['i32']});
const fn = new WebAssembly.Instance(new WebAssembly.Module(bytes)).exports;
const fp = fingerprint(fn, ports);
console.log(ports.mode, fp.sample(3, -1)); // cells [10]
console.log(bridge(ports, ports, fp, fp)); // identity adapter in WAT
```

Probe each side separately. For fixed cells, pass the original exports and observed ports to fingerprint. Ambiguous rankings can return no fingerprint. Matching fingerprints only suggest candidates. Check an emitted wrapper against the original before reuse.

## Verify a substitution

Check whether a WebAssembly adapter calling another function preserves the original function's results and memory. The Common Lisp system `wasm-pair-check` reads Wasm with wasm-protocol, executes a bounded instruction subset symbolically and checks the resulting constraints with cl-stack's CDCL and DPLL solvers. The Node harness replays counterexamples in WebAssembly.

## Example

Install cl-repo, SBCL and Node.js. Run from this checkout.

```sh
cl-repo test wasm-pair-check
sh verify.sh example.json out
node example.mjs out
```

The original returns x + 7. The first donor updates a word in memory instead. The adapter converts between the two interfaces and restores the caller's page. A second donor flips one output bit for a single input. The solver discovers the input and the example runs it. See [captured output](demo-output.txt).

## Check your own pair

Load the ASDF system and pass pathnames to the three compiled modules. Use a trailing slash for batch directories.

```lisp
(wasm-pair-check:verify-pair
 #p"out/work/original.wasm" #p"out/work/good.wasm"
 #p"out/work/original-good.wasm" :proof-path #p"out/proof")
(wasm-pair-check:run-batch #p"out/work/")
```

The first call returns a list with status, CNF variable count, clause count and nonzero input words. For an indirect interface, `:roots '(0)` declares argument zero as a pointer to region zero. `:links '((0 8 1))` declares the word at offset 8 in that region to be a pointer to region one. Use distinct, consecutive region numbers, first for the roots in list order and then for linked buffers. The options `:flip-query` and `:flip-donor` model reversed native argument order with symmetric parameter types.

For batches, [example.json](example.json) shows the file format. Keys in code name raw Wasm modules encoded as base64. Each bridges key joins a query and donor ID with a hyphen and contains the adapter bytes in the same encoding. Each abi entry supplies parameter types, an optional reversal flag, root argument indices mapped to concrete replay addresses, and edges with at and to addresses. Use ASCII letters, digits and underscores for IDs. Run `sh verify.sh FILE OUTPUT` and use a fresh output directory. The harness writes uninstrumented binaries, a job list, verdicts and DIMACS/DRAT files under OUTPUT/work. The [replay module](replay.mjs) exports compare(corpus, pairId) and counterexamples(csv). A verdict may be unknown, which never authorizes a substitution.

## Scope and trust

The verifier expects one straight-line integer function per module. Originals and donors export f and memory. An adapter exports run and imports wire.memory then wire.f. A single call has two pages of memory, a clear reserved second page, and disjoint 1024-byte regions wholly within the first page or fixed absolute addresses. Each four-byte word has a multiple-of-four relative offset. The adapter saves the first page, sets up donor inputs, calls the donor once, collects its results, restores the page and clears scratch. Every temporary read must follow a write to that word.

[Symbolic execution](symbolic.lisp) covers the listed i32 operations, selected i64 packing operations, four-byte memory accesses and the supported bulk-memory sequence. [Comparison](bit-vectors.lisp) shares equal expressions, cancels shared XOR operands and converts remaining differences to Boolean gates. Both solvers must agree. sat-protocol/conformance checks the proof or model. DRAT covers the reduced Boolean problem. The reader, symbolic execution, preconditions and translation are trusted. Unsupported operations signal errors in the direct API and become unknown in batch mode. Only run trusted fixtures. The replay harness actually executes them.

The [executable memory experiments](https://github.com/egao1980/wasm-executable-memory) keep benchmark data, labels, measurements and reports separately.
