## Why

`docs/SCHEMA.md` 的規則 5 要求每個符號先引入再使用，但從來沒有實作（#55）。維護者 2026-12-31 決定做。

## What Changes

- 新增 `propositions symbol-order`：照帳冊的順序，每個符號第一次出現而沒有被引入時警告一次，並說出之後在哪裡引入。
- 摘要與已退役的命題不算引入；有數學式卻沒有 `mathematical_objects` 的命題列為沒有檢查。
- `docs/SCHEMA.md` 的規則 5 改成現況。

## Non-Goals

- 不把同一個符號的不同寫法（`sigma` 與 `σ`）當成一個。
- 不改義務表與 skill：外掛鎖定的 0.9.0 沒有這個命令，等換到 0.9.1 時一起改。

## Impact

- Affected specs: symbol-order (new), obligation-outcomes
- Affected code:
  - New: Sources/PropositionsKit/SymbolOrder.swift, tests/PropositionsKitTests/SymbolOrderTests.swift
  - Modified: Sources/PropositionsKit/CLI.swift, Sources/PropositionsKit/ObligationChecks.swift, Sources/PropositionsKit/ObligationReports.swift, docs/SCHEMA.md, plugins/propositions/docs/SCHEMA.md, plugins/propositions/docs/CHECK-REPORT.md, CHANGELOG.md
  - Removed: (none)
