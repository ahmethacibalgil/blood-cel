# Changelog

The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/). Before `1.0.0` any version may break compatibility.

## [0.1.0] - 2026-12-30

### Added
- `cel` (`core/`, `caps: []`): parser, evaluator, standard macros, functions and conversions, timestamps and durations, and limits on source size, nesting and cost.
- `Options` and opt-in libraries: two-variable macros, strings, math, sets, lists, encoders, bindings, optionals, regex and network.
- `Function`: typed, charged functions of the caller's own.
- `Declarations`, `Type` and `Program.result_type`: an opt-in static type checker with its own budget, `Limits.max_check_cost`, and `Signature` for the caller's functions.
- `conformance/`: runner for the official CEL conformance data, with 25 files vendored, run without and with the type checker.
- `benchmarks/`: compiling, checking, a typical rule and expressions that run to the cost limit.
- `examples/access_rules/`: access rules written as CEL conditions.
