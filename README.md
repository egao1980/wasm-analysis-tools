# Wasm analysis tools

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
