## Why

`lean`、`exact_certificate`、`cas`、`cross_model`、`human` 的判定要手寫進 `verification.jsonl`（#301）。手寫時容易漏掉 `inputs`、把模型的名稱寫在 `tool`，也沒有東西擋住同一筆命題的兩個判定。

## What Changes

- 新增 `propositions records verdicts`：讀一份判定檔（一行一個 JSON 物件），印出紀錄。
- 命題只認完整的 id；`inputs` 記命題的指紋；`cross_model` 要指名模型。
- 新紀錄與既有的紀錄一起過 `validate verification` 的檢查，有一筆不能用就整批不印。
- 先前不利的判定若仍算數，說出來並附上指紋，不自動取代。

## Non-Goals

- 不寫檔：印出來，由使用者附加。
- 不執行 Lean、CAS 或另一個模型，也不判斷狀態該給哪一種。
- 不寫 `judges`（對警告的判斷）。

## Impact

- Affected specs: verification-records
- Affected code:
  - New: Sources/PropositionsKit/VerdictRecords.swift, tests/PropositionsKitTests/VerdictRecordsTests.swift
  - Modified: Sources/PropositionsKit/ProofreadRecords.swift, plugins/propositions/docs/VERIFICATION.md, plugins/propositions/docs/OBLIGATIONS.md, CHANGELOG.md
  - Removed: (none)
