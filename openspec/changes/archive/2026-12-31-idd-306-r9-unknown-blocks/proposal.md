## Why

稿件有帶標籤的定理類環境時，R9 把認不出的 `containing_block` 一律算成沒有東西要比，`propositions obligations` 就把它算成通過，例如用 `\declaretheorem` 宣告的環境，或 `hyp:x` 這種縮寫（#306）。沒有環境時，#305 已改成略過並寫原因。

## What Changes

- 有沒有環境都用同一個規則：認得出是章節才算沒有東西要比，其他的列為略過並寫原因。
- 認得出的章節多一種寫法：章節標題改成小寫、以連字號相連（`Open directions` 寫成 `open-directions`）。
- R9 印出的「沒有檢查」清單因此會變長；判定與結束碼不變。

## Non-Goals

- R9 不讀 `\newtheorem` 以外的宣告指令：讀了會多出警告，和 Python 版的判定不同。那些命題列為略過。
- 不改 Python 版。

## Impact

- Affected specs: ledger-validation
- Affected code:
  - New: (none)
  - Modified: Sources/PropositionsKit/LedgerEnvironmentRule.swift, Sources/PropositionsKit/TheoremEnvironments.swift, tests/PropositionsKitTests/LedgerValidatorTests.swift, tests/PropositionsKitTests/LedgerValidatorCases.swift, CHANGELOG.md
  - Removed: (none)
