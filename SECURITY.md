# Security

`blood-cel` is meant to run expressions from people you don't trust. These count as security problems:

- an expression that crashes the program or runs far longer than its `max_cost` allows
- a wrong answer that could let a rule be bypassed
- a bound value that shows up in an error text

Please report them in private with "Report a vulnerability" on the [Security tab](https://github.com/ahmethacibalgil/blood-cel/security), not in a public issue. Send the expression, the bound values and the version.

Only the latest version gets fixes. This is an early version kept up by one person, so there is no promised response time.
