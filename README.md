# blood-cel

**A [Common Expression Language](https://cel.dev) (CEL) engine in pure [Blood](https://github.com/anomalyco/blood), with no capabilities and bounded cost.**

> [!WARNING]
> **Early version (`v0.1.0`).** Any version before `1.0.0` may change the API. Tested with Blood `v0.0.26` on macOS arm64 and on Linux x86_64 and arm64. It covers the core of CEL, not all of it: read [What is missing](#what-is-missing) first.

CEL is the small expression language behind Kubernetes admission rules, IAM conditions and Envoy policies. An expression reads values and returns one. It can't loop forever, call out or change anything, so an application can accept expressions from its users.

```blood
let env = cel.Env.new()
env.bind("user", cel.Value.object([("name", .String("ada")), ("age", .Int(36))])?)?
let rule = cel.compile("user.age >= 18 && user.name.startsWith('a')")?
let allowed = rule.eval_bool(env)?
```

## Install

```sh
blood pkg add github:ahmethacibalgil/blood-cel@v0.1.0 --name cel --path core
```

It asks for no capabilities.

## Quick start

`main.blood` of a project with `namespace app` and the capability `.Stdio`, for the output:

```blood
namespace app

fn is_allowed(age: i64) -> bool fails { cel.Error } {
    let env = cel.Env.new()
    env.bind("user", cel.Value.object([("name", .String("ada")), ("age", .Int(age))])?)?
    cel.compile("user.age >= 18 && user.name.startsWith('a')")?.eval_bool(env)?
}

pub fn main() -> u8 fails { cel.Error, std.sys.IoError } {
    provide { std.sys.Host } { std.sys.Stdio.write_out("${is_allowed(36)?} ${is_allowed(12)?}\n")? }
    0
}
```

`blood run app.main` prints `true false`.

## Using it

The library is the package `cel` in `core/`. It declares `caps: []` and has no FFI and no `unsafe`. Its one dependency is Blood's own `regex` package, for `matches()`. For a whole program, see [`examples/access_rules`](examples/access_rules/main.blood).

| Call | What it does |
|---|---|
| `cel.compile(source)`, `cel.compile_with(source, options)` | Parses into a `Program` that can run any number of times. `Options` holds the limits, the libraries and your functions |
| `program.eval(env)` | Evaluates to a `cel.Value`, with the limits the program was compiled with |
| `program.eval_measured(env, limits)` | Also tells the cost, so that you can measure your normal rules before you choose a `max_cost` |
| `program.eval_bool(env)` | Evaluates a condition; any other type is an error, never a yes or a no |
| `program.eval_with(env, limits)`, `program.eval_bool_with(env, limits)` | The same with other limits |
| `program.result_type()` | The type of the result, if the program was [checked](#checking-types) |
| `env.bind(name, value)` | Binds a variable; `name` may be dotted |
| `env.set_container(name)` | Resolves names inside a namespace first |
| `Value.object(fields)`, `MapValue.from_entries(entries)` | Build maps |
| `value.equals(other)` | CEL's `==`, where `1 == 1u`. Blood's own `==` on `Value` compares structure, where they differ |

Every failure is a `cel.Error` with a `kind` to branch on, the line and column, and a `detail`. Error text names types and identifiers from the expression, never bound values or computed keys, unless a function of your own puts them there.

## Checking types

Declare the variables, and `compile_with` refuses unknown names, unknown functions and arguments of the wrong type before anything runs, with the line and column:

```blood
let declarations = cel.Declarations.new()
declarations.declare("user", cel.Type.map(.String, .Dyn))?
declarations.declare("roles", cel.Type.list(.String))?
let rule = cel.compile_with("'staff' in roles && user.age >= 18", cel.Options { declarations: .Some(move declarations) })?
if !(rule.result_type() is .Some(.Bool)) { fail cel.Error.new(.InvalidArgument, "a rule has to be a condition") }
```

- Without declarations nothing is checked, and type errors only show in the parts that are evaluated: `true || nope()` is `true`.
- `cel.Type` has the primitive types, `Null`, `Dyn`, `Timestamp`, `Duration`, `Ip`, `Cidr`, `Type.list`, `Type.map`, `Type.optional`, `Type.type_of` and named types of your own. A part of type `dyn` is only checked when it is evaluated.
- `declarations.set_container(name)` resolves variables, types and functions inside a namespace. A checked program has its names settled, so the container of the `Env` no longer matters. Bind each variable under the name it is declared with: `a.b` declared and `a` bound as a map is an error.
- If an expression checks and its variables are bound to values of the declared types, evaluating it doesn't fail with a type error or an unknown name. There are two exceptions: `dyn`, and `null`, which CEL accepts for timestamps, durations, optionals, addresses and named types. The library doesn't compare the values you bind with the declarations.
- Overloads, `dyn`, mixed lists and the types of empty lists follow cel-go. `{}` and `[]` get their types from how they are used.

## What works

- All operators, with CEL's precedence; `&&`, `||`, `all` and `exists` absorb errors as the spec asks.
- `null`, `bool`, `int`, `uint`, `double`, `string`, `bytes`, `list`, `map`, `timestamp`, `duration` and `type` values.
- `int` and `uint` overflow is an error. Arithmetic never converts between number types; comparison works across them.
- `has`, `all`, `exists`, `exists_one`, `map` and `filter`; `in`, `size`, `contains`, `startsWith`, `endsWith`, `matches`; the type conversions; the timestamp and duration getters.

## Libraries

Off unless asked for, so that turning one on is a decision and standard CEL stays as it is:

```blood
let program = cel.compile_with(source, cel.Options { libraries: [.TwoVariableMacros] })?
```

| `cel.Library` | What it adds |
|---|---|
| `TwoVariableMacros` | `all`, `exists`, `existsOne`, `transformList`, `transformMap` and `transformMapEntry` with an index or key and a value |
| `Strings` | `charAt`, `indexOf`, `lastIndexOf`, `substring`, `split`, `join`, `replace`, `trim`, `reverse`, `lowerAscii`, `upperAscii`, `format`, `strings.quote` |
| `Math` | `math.least`, `greatest`, `ceil`, `floor`, `round`, `trunc`, `abs`, `sign`, `sqrt`, `isNaN`, `isInf`, `isFinite` and the bit operations |
| `Sets` | `sets.contains`, `sets.equivalent`, `sets.intersects` |
| `Lists` | `slice`, `flatten`, `sort`, `sortBy`, `distinct`, `reverse`, `lists.range` |
| `Encoders` | `base64.encode`, `base64.decode` |
| `Bindings` | `cel.bind(name, value, expression)` |
| `Optionals` | `a.?b`, `a[?i]`, `[?x]`, `{?k: x}`, `optional.of`, `optional.none`, `optional.ofNonZeroValue`, `optional.unwrap`, and `hasValue`, `value`, `or`, `orValue`, `optMap`, `optFlatMap`, `unwrapOpt`, `first`, `last` |
| `Regex` | `regex.extract`, `regex.extractAll`, `regex.replace`. Turns on `Optionals` too |
| `Network` | `ip`, `cidr`, `isIP`, `isCIDR`, `ip.isCanonical` and the methods on addresses and ranges |

The functions follow cel-go's libraries of the same names. For the last three, `Value` has the variants `Optional`, `Ip` and `Cidr`.

## Functions of your own

```blood
fn double_it(args: [cel.Value]) -> Result<cel.Value, cel.Error> {
    if args[0] is .Int(n) && n > -1000 && n < 1000 { return .Ok(.Int(2 * n)) }
    .Err(cel.Error.new(.InvalidArgument, "double_it takes ints between -1000 and 1000"))
}

let options = cel.Options {
    functions: [cel.Function { name: "shop.double_it", parameters: [.Int], result: .Int, cost: 1, run: double_it }],
}
```

- `run` is a plain Blood function without `needs`, so it has no capabilities and can't keep state. It gets arguments of the declared types only, and a result of another type than declared is an error.
- `style: .Method` makes it `x.f(y)`. Several functions may share a name if their parameters differ; the first that fits is called.
- Each call is charged `cost` (at least 1) plus the size of its arguments and its result. The library can't interrupt `run`, so **`cost` has to cover the work that `run` does**.
- **`run` must not trap.** An overflow or an index past the end in it ends your whole program, and the library can't catch that. Its arguments come from the expression, so check their range first.
- The checker uses the same types. `signature` can say more, such as `list(T) -> T`; `Type.value_type` gives the coarser type that `parameters` and `result` need.
- An error from `run` is an ordinary `cel.Error` at the place of the call. A name the language already uses is refused when compiling.

## What is missing

- **Protobuf messages**: building them, their field rules, wrappers, enums and `Any`. The checker has no message types either.
- **Some extensions**: `cel.block`, protobuf extensions, and newer cel-go additions the conformance suite doesn't cover, such as `json.encode`, `hasOnly` and `base64.decodeUrl`.
- **Named time zones.** `getHours('+05:30')` and `UTC` work; `getHours('Europe/Paris')` is an `InvalidArgument` error.
- **Some RE2 syntax.** A pattern that can't be run with RE2's meaning is an `InvalidArgument` error: `\B`, `\Q...\E`, a repeat right after flags such as `a(?i)*`, and patterns of more than about 100,000 parts once their repeats are written out. The functions of `Regex` also refuse `*`, `+` and `{n,}` after a group that can match nothing, such as `(a*|b)*`, because RE2 ends such a match elsewhere; `matches()` accepts them.

## Choices to know about

- Comparing an integer with a `double` rounds the integer to the nearest `double`, so `9223372036854775807 == 9223372036854775808.0` is `true`. The conformance suite and cel-go do this; the spec's prose can be read as asking for an exact comparison. Looking up a map key by `double` does need an exact match.
- Maps iterate in key order: bools, then numbers, then strings. The spec leaves the order open.
- `string(2.0)` is `"2"`, and large or small doubles print like `1e300` and `1e-7`; cel-go prints `1e+300` and `1e-07`.
- `-9223372036854775808 % -1` is `0`; cel-go reports an overflow.
- `indexOf` and `lastIndexOf` with a position past the end are an error, as the conformance suite asks; cel-go returns `-1`.
- `format` with `%s` refuses bytes that aren't UTF-8, and sorting refuses `NaN`; cel-go accepts both.
- An optional selection such as `x.?a` is an error when `x` isn't a map, as `has(x.a)` is; cel-go gives an empty optional. A step on an optional inside an optional is an error too.
- `optFlatMap` and `or` need an optional from their argument; cel-go passes on whatever it gets.
- `regex.replace` and `regex.extractAll` are charged for reading the rest of the text at every match, the worst case. Thousands of matches in a long text can go over the default `max_cost`.
- `matches()` runs most patterns with a table and the others, such as `(^|\s)admin`, with a slower engine that is charged more.
- The checker differs from cel-go's in a few places. It refuses map keys that aren't bool, int, uint, string or `dyn`, and looking up any other type in a map. It refuses `int(duration)`, which doesn't exist here. It accepts `ip('x')`, `cidr('x')` and `format` calls with a bad literal, which fail when evaluated. Where cel-go deduces a type from an argument next to a `dyn` one, as in `dyn(x).orValue(1)`, this gives `dyn`; and `null` next to an optional or a timestamp gives the other type, as the conformance suite asks.
- A macro name with the wrong number of arguments, such as `l.map(x)`, is a syntax error.

## Limits

`cel.Limits` bounds the work, and going over a limit is an error that `||` can't hide (`error.is_limit()`).

| Field | Default | Bounds |
|---|---|---|
| `max_source_bytes` | 65,536 | Source length |
| `max_depth` | 100 | Nesting of the expression. Values above 200 count as 200 |
| `max_cost` | 1,000,000 | Steps, elements copied or searched, and text in 16-byte units |
| `max_check_cost` | 1,000,000 | Steps of the type checker |

- Bound values may nest 100 levels, and types 200.
- At depth 200 the deepest expressions tested, parsed, checked and evaluated, ran on a 2 MB stack in debug builds and 768 KB in release builds, and overflowed at 1.5 MB and 576 KB. **Don't evaluate untrusted expressions on a thread with a smaller stack** without lowering `max_depth`.
- Of the hostile expressions tried, written to be slow or large for what they are charged, the slowest took 0.17 s to reach the default `max_cost` and the largest peaked at about 100 MB (release build, Apple M4). That is what was found, not a bound. Lower `max_cost` if you evaluate per request.
- Checking the expressions written to be slow for the checker took under 0.01 s each, up to the default `max_source_bytes`.

## Speed

Medians from `blood bench benchmarks` on an Apple M4 (`-O3`), one machine and one run:

| Benchmark | Time |
|---|---|
| Compile an access rule of 126 bytes with four conditions | 1.0 µs |
| Compile it and check its types | 2.4 µs |
| Evaluate it to `true` | 0.44 µs |
| Evaluate `x + 1 == 42` | 0.08 µs |
| `filter`, `map` and `exists` over a list of 1000 ints | 187 µs |
| An address pattern in `matches()` on 763 bytes | 4.4 µs |
| `^([a-z.]+)+$` on the same text, which it doesn't match | 2.8 µs |
| Nested macros until the default `max_cost` stops them | 9.8 ms |
| Slow-to-compile patterns in `matches()` until `max_cost` stops them | 181 ms |

## Conformance

`conformance/` runs the official [cel-conformance](https://github.com/cel-expr/cel-conformance) data (commit `20cde099`, 2026-12-22). It runs every test twice: parsed only, and with the type checker and the variables and functions that the test declares. A test is skipped only for what its input needs, never for its result.

| Data | Run | Passed | Failed | Skipped |
|---|---|---|---|---|
| The 25 files in `conformance/testdata` | parsed only | 2093 | 0 | 212: 137 protobuf messages, 5 named time zones, 70 for the checker alone |
| | with the checker | 2030 | 0 | 275: 161 protobuf messages, 5 named time zones, 109 that turn the checker off |
| All of upstream `tests/simple` | parsed only | 2093 | 0 | 830: 55 extension libraries, 700 protobuf messages, 5 named time zones, 70 for the checker alone |
| | with the checker | 2030 | 0 | 893: 55 extension libraries, 692 protobuf messages, 5 named time zones, 141 that turn the checker off |

Of the 106 tests in `type_deduction`, whose deduced types are compared too, 69 pass and 37 need protobuf.

Random expressions were also compared with cel-go v0.33.5, with the differences sorted by script and samples of each group read.

Its checker saw 640,000 expressions, 400,000 of them inside a container: 468,408 got the same type from both and 158,524 were refused by both. This checker alone refused 11,913, cel-go's alone 837, and 318 got another type. These come down to functions that are missing here and to the choices above.

In parse-only mode, the last rounds had 400,000 expressions of the core language, 300,000 each for optionals, for `Network` and for the other libraries together, 700,000 for `Regex` and 600,000 for `matches()`:

- `Network` had no difference.
- No pattern in these rounds gave a different answer. `matches()` refused 27,368 calls that cel-go accepts, and `Regex` 66,078. Rounds before these did find different answers: for `\w` and `\W` under `(?i)`, and for repeats of groups that can match nothing. The generators now cover both, as well as anchors inside alternatives.
- Another 120,000 patterns made of classes, escapes, octal characters and odd repeats were compared with Go's `regexp`. None gave a different answer, and 334 were refused that Go accepts.
- The rest came down to the choices above and to cel-go being laxer than the spec without its checker, for example in map key types and in `has()` on a value that isn't a map.

The comparison tool is not part of this repository.

## Development

```sh
blood check && blood test && blood lint
blood run conformance.main        # from the repository root
blood run access_rules.main
blood bench benchmarks
sh tools/install_test.sh          # installs it from Git into an empty project
```

`core/adversarial_tests.blood` holds what an attacker would send: patterns that make other engines backtrack forever, thousands of levels, nested loops and broken text. `core/edge_tests.blood` holds the corners of numbers, texts, collections and logic.

## Security

Please report a way around the limits, a crash or a wrong answer in private, see [SECURITY.md](SECURITY.md).

## License

MIT, see [LICENSE](LICENSE). The files in `conformance/testdata` are unmodified copies from cel-conformance under the Apache License 2.0; see [conformance/testdata/LICENSE](conformance/testdata/LICENSE).
