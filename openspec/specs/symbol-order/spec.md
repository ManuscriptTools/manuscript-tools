# symbol-order Specification

## Purpose

A sentence uses only symbols that the reader has been given. This capability states how `propositions symbol-order` finds, in a ledger, each symbol that is used before a proposition introduces it, and what it says about the propositions it cannot judge.

## Requirements

### Requirement: A symbol used before it is introduced is reported once

The command-line tool SHALL have a subcommand `propositions symbol-order [--jsonl <ledger>] [--structure <file>] [--report <file>]` that writes no file but the report. `--jsonl` defaults to `manuscript/propositions/main.jsonl` and `--structure` to `structure.json` in the ledger's directory, which need not be there.

A symbol is an entry of `mathematical_objects`. Symbols SHALL be compared as they are written. A symbol of a live proposition is introduced when the proposition's own `introduces` holds it, or when a live proposition on an earlier line of the ledger, one of the abstract excepted, holds it in `introduces` or `mathematical_objects`. For every other symbol the command SHALL print one line, in the order of the ledger:

- `WARN order:symbols: <id> (<location>) uses <symbol>, which <id> (<location>) introduces later`, when a later live proposition holds it in `introduces`, the first such;
- `WARN order:symbols: <id> (<location>) is the first to use <symbol>, and no proposition introduces it`, otherwise.

Since a use introduces a symbol for what comes after, each symbol is reported at most once. The order is that of the ledger's lines, which `ledger-order` checks against the manuscript. The abstract is the section to which the structure file gives the role `abstract`, as `cite-order` reads it. Without that file the abstract is judged like any other section, and the rule's `scope` in the report says so. When the file is there and cannot be read or used, or was named and is not there, the command SHALL stop, because a symbol that only the abstract uses would count as introduced.

The last line SHALL be `symbol-order: <n> warning(s); <c> proposition(s) checked, <u> not checked`.

#### Scenario: The author judges a warning

- **WHEN** a sentence says "for a continuous function $f$" and its proposition lists `f` under `mathematical_objects` and not under `introduces`
- **THEN** the command warns, and the author adds `f` to `introduces` or leaves the warning

##### Example: symbols that are and are not introduced in time

| Proposition | `mathematical_objects` | `introduces` | Reported |
| ----------- | ---------------------- | ------------ | -------- |
| `p1` | `x` | `x` | nothing |
| `p2` | `x`, `f`, `g` | none | `f`, which `p3` introduces later; `g`, which none introduces |
| `p3` | `f`, `g`, `h` | `f` | `h` |
| `p4` | an empty list | none | nothing |


<!-- @trace
source: idd-55-symbol-order
updated: 2026-12-31
code:
  - Sources/PropositionsKit/CLI.swift
  - Sources/PropositionsKit/ObligationChecks.swift
  - Sources/PropositionsKit/SymbolOrder.swift
  - tests/PropositionsKitTests/ObligationTableTests.swift
  - tests/PropositionsKitTests/SymbolOrderTests.swift
-->

---
### Requirement: What was not checked is said

The command SHALL print `NOT CHECKED order:symbols: <id> (<location>): <reason>` for each proposition outside the abstract whose `mathematical_objects` or `introduces` is there and is not a list of non-empty strings, whose `retired` block is not well formed, or that has no key `mathematical_objects` while its `text` holds LaTeX mathematics. When one of its two lists can be read, the symbols of that list count as introduced for what comes after. Exit codes: 0 every proposition was read, with or without warnings; 1 at least one was not checked; 2 the ledger cannot be read, a line of it is no JSON object, an id is missing or stands on two live lines, the structure file is there and cannot be read or used, or an argument is wrong.

With `--report` the command SHALL write the report of the capability `check-report` with the rule `order:symbols`, by proposition. A proposition of the abstract, and one that lists no symbol and whose text holds no mathematics or whose list is empty, has nothing to compare. A retired one and one that was not checked are skipped with the reason. A finding has the severity `warning`.

#### Scenario: A proposition that lists no objects

- **WHEN** a proposition has the text "Let $w$ be a number." and no key `mathematical_objects`
- **THEN** it is not checked, and the exit code is 1

##### Example: propositions that are left out

| Proposition | What the command does |
| ----------- | --------------------- |
| one of the abstract that introduces `y` | nothing to compare; the next use of `y` is a first use |
| a retired one that introduces `z` | skipped; the next use of `z` is a first use |
| one with the text `It costs \$5.` and no list | nothing to compare |
| one whose `mathematical_objects` is a string | not checked |
| one whose `introduces` holds a number and whose `mathematical_objects` holds `w` | not checked; a later use of `w` is no first use |
| one whose `retired` is `true` | not checked |

##### Example: runs that stop

- **GIVEN** a ledger with one id on two live lines, a ledger with a line that is no JSON object, and `--structure` with a file that is not there
- **WHEN** the command runs on each
- **THEN** each ends with 2, a reason on standard error and a report in which the rule has `not_run`

<!-- @trace
source: idd-55-symbol-order
updated: 2026-12-31
code:
  - Sources/PropositionsKit/CLI.swift
  - Sources/PropositionsKit/ObligationChecks.swift
  - Sources/PropositionsKit/SymbolOrder.swift
  - tests/PropositionsKitTests/ObligationTableTests.swift
  - tests/PropositionsKitTests/SymbolOrderTests.swift
-->