# blood-cel: notes for agents

A CEL parser, type checker and evaluator for Blood `v0.0.26`. Read the README's "What is missing" before relying on a feature.

## Layout

- `core/` is the package `cel` (`caps: []`; depends on first-party `regex`)
  - `syntax.blood` tokenizer, `parser.blood` parser and tree, `eval.blood` evaluator, `functions.blood` operators and conversions, `pattern.blood` RE2 patterns, `value.blood` values and equality, `time.blood`, `env.blood`, `error.blood` errors and limits, `options.blood` compile options; `libraries.blood` names the library functions, which live in `strings.blood`, `decimal.blood`, `math.blood`, `lists.blood`, `optional.blood`, `network.blood` and `pattern.blood`; `custom.blood` the caller's own functions; `checker.blood` the type checker, on `types.blood` (public types and declarations), `unify.blood` (matching and joining types) and `signatures.blood` (the type of every function)
- `conformance/` runs the official suite; `conformance/testdata/` is vendored, unmodified, Apache-2.0
- `benchmarks/` has the `bench_*` functions for `blood bench benchmarks`
- `examples/access_rules/` is a runnable example with its own `.Stdio` capability

## Invariants

- `core/` stays `caps: []`, with no FFI and no `unsafe`.
- No input may trap, overflow the stack or run unbounded. New recursion must be bounded by `DEPTH_CEILING` or a value depth, and new work that can outgrow its arguments must be charged: in `call_cost`, or with `spend` as a library function goes.
- Limit errors (`Error.is_limit`) are never absorbed by `&&`, `||`, `all` or `exists`.
- A caller's function is always charged, for its declared cost, its arguments and its result, and its result is checked for type and depth.
- Error details never contain bound values or computed keys.
- A function needs a signature in `overloads_of` that matches what the evaluator takes. If an expression checks, evaluating it must not fail for its types, except through `dyn` and `null`; a seeded test holds this.
- The checker's work is paid for with `pay`, out of `max_check_cost`. Types share parts, so walking one can take exponentially many steps.
- Without `Options.declarations` the checker doesn't run and nothing about a program changes.
- Libraries are opt-in. Without `Options`, an expression means what standard CEL says.
- An unsupported feature is an error, never an approximate answer. `translate_pattern` refuses what it can't translate.
- A conformance test may be skipped for what its input needs, never because it fails. Don't edit `testdata`.
- `Value`'s derived `==` is structural. Use `equals` for CEL semantics.

## Finish gate

`blood check && blood test && blood lint` with 0 findings, `blood run conformance.main` with 0 failed, `blood run access_rules.main`, and `sh tools/install_test.sh`. A plain `blood test` runs each seeded test on 8 seeds. After changing the parser, the checker or the evaluator, also run `blood test --seeds 500` and `blood test --engine vm --fuzz 10s`.

Update the numbers in the README when they change.
