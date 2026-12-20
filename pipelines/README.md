# Analysis pipeline catalog

The [Common Lisp packages](../api/README.md) compile these components in their own namespaces. Several versions share a source file when they use the same algorithm. Load a single inferred system such as `wasm-analysis-tools/hierarchy` to call functions directly. The study runner adds benchmark data and evaluation scripts.

| Task | Component directories |
|---|---|
| Extract closed functions, compare normalized bodies and outline inline expressions | extraction, resize, match, fragments |
| Mask symbols, scan unknown modules and grow a bank | blind, heldout, incremental, curve |
| Analyze effects and loops, fit families and compose kernels | procedures, semantic, families, induction, hierarchy |
| Plan from contracts, retain intermediate representations and choose oracle probes | contracts, discovery, recursive, cross-domain, retrieval, active |
| Compare vectors and behavior, generate distinguishing inputs | embeddings, loops, abi |
| Learn layouts, infer contracts and build adapters | grammar, recursive-abi, meta, contracts-abi, interfaces |

## Use a study as a starting point

Clone [the studies](https://github.com/egao1980/wasm-executable-memory) next to this repository. Use its pinned toolkit for an exact historical replay. Run these commands from the toolkit to test another revision.

```sh
node study.mjs ../wasm-executable-memory/studies/wasm-reuse.json /tmp/reuse
node study.mjs ../wasm-executable-memory/studies/wasm-interface-discovery.json /tmp/interfaces --prepare
```

Use a new empty directory for each invocation. The second command assembles a working project without executing it. See its README and run.lisp to change inputs and run the stages manually.

## Study format, version 1

A JSON manifest gives an id, directories, files, steps and expected outputs. Each file maps a target to a source and its SHA-256. A leading @ selects a path in this repository. Other paths are relative to the manifest. Each study stages the ASDF definition, selected API package and native source files it consumes under toolkit/. Multiple studies can share a single source or fixture.

Steps are argv arrays or objects containing an ordered transcripts array. A transcript uses lisp for the document path, optional limit for the number of Lisp fences, before for preceding commands and after for commands or Lisp forms keyed by one-based block number. Related stages share one fresh SBCL process. The runner checks each expected output was absent at startup and matches its recorded SHA-256 at the end.

Only use reviewed manifests, scripts and binaries. A replay runs arbitrary local commands, Lisp and Wasm with your permissions. Hashes detect drift. They do not authenticate the publisher or isolate execution.
