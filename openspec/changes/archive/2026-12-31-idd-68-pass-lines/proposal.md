## Why

R9、R11、R12 的通過訊息寫「all props …」，R1.5、R2、R3 寫「every top-level section」「all cites resolve」「no cycles」。R11、R12 會略過沒有那個欄位的命題，R9 會略過找不到環境的命題，R1.5 不讀不在行首的 `\section`，R2 與 R3 對重複的 id 只看最後一筆，通過訊息因此說了比檢查更多的事（#68 的 Expected 3）。

## What Changes

- 六條規則的通過訊息改成說「沒有找到什麼」，不說「全部都是什麼」。Python 與 Swift 兩版一起改，輸出仍然相同。
- 判定與結束碼不變。
- `ledger-profiles` 的「沒有宣告 profile 的帳冊，輸出不變」寫明說的是引入 profile 的那一次改動。

## Non-Goals

- 不列出略過的命題：Swift 版的 `--report` 已經列出。Python 版不加新的輸出。

## Impact

- Affected specs: ledger-validation, ledger-profiles
- Affected code:
  - New: (none)
  - Modified: plugins/propositions/scripts/validate-propositions.py, Sources/PropositionsKit/LedgerEnvironmentRule.swift, Sources/PropositionsKit/LedgerFieldRules.swift, Sources/PropositionsKit/LedgerSectionRule.swift, Sources/PropositionsKit/LedgerCitationRules.swift, tests/test_ledger_profiles.py, tests/fixtures/validator-golden/, CHANGELOG.md
  - Removed: (none)
