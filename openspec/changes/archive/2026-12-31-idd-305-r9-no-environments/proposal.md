## Why

稿件沒有帶標籤的定理類環境時，R9 整條不跑，`propositions obligations` 因此把每一筆命題都算成沒檢查。實證文章常常沒有這種環境，這樣的文章不可能算成合格（#305）。

## What Changes

- 沒有環境可以比時，R9 照樣依 `containing_block` 把命題歸類：確定是章節的沒有東西要比，其他的略過並說明原因。
- 印出的內容不變，和 Python 版一樣。

## Non-Goals

- 不改有定理類環境時的歸類。
- 不改 Python 版：它沒有報告。

## Impact

- Affected specs: ledger-validation
- Affected code:
  - New: (none)
  - Modified: Sources/PropositionsKit/LedgerEnvironmentRule.swift, tests/PropositionsKitTests/LedgerValidatorTests.swift, tests/PropositionsKitTests/LedgerValidatorCases.swift, CHANGELOG.md
  - Removed: (none)
