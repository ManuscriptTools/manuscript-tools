## Why

義務表有四列等著 issue #50 的檢查：稿件引用的文獻找不找得到、支持在稿件以外的命題有沒有指名它的來源、被引用的文獻有沒有說命題從它那裡取的話。`cite-check` 外掛已經做了這些閱讀，紀錄在 `cite-check.jsonl`；缺的是一個把紀錄和稿件、帳冊對起來的命令。

## What Changes

- 新增 `propositions audit works`，三條規則：`works:found`（以整篇文章為單位）、`works:named` 與 `works:agrees`（以命題為單位）。它不讀文獻、不查外部來源，只讀紀錄。
- `cite-check` 的紀錄多兩個鍵，說明判定是對哪一份文字做的：`entry_sha256` 與 `paragraph_sha256`。`cite-check list --records` 填入，`cite-check check` 用新的代碼 `C7` 回報缺少或不符的。
- 義務表的四個缺口變成三列：兩列「文獻有沒有說」合併成 `truth.cited-work-agrees`；`truth.external-support-found` 只問實證帳冊裡的 `external` 命題。守衛、說明文件與檢查清單跟著改。
- 沒有裝 `cite-check` 或沒有做過查核時沒有紀錄檔，三列是 `unverified`，其他照常。

## Non-Goals

- skill 還不呼叫新命令：外掛鎖定的 0.9.1 沒有它，等下一版發布後再改。
- 不在這個命令裡拿引文比對全文：那是 `cite-check check` 的工作，全文也不在稿件的 repository 裡。
- 數學命題由 Lean 驗證的部分已由 `propositions records verdicts` 記錄（#301），這裡不加東西。

## Impact

- Affected specs: cited-works (new), cite-check, article-obligations, obligation-outcomes
- Affected code:
  - New: Sources/PropositionsKit/AuditWorks.swift, tests/PropositionsKitTests/AuditWorksTests.swift
  - Modified: Sources/PropositionsKit/CitationPlaces.swift, Sources/PropositionsKit/CiteCheck.swift, Sources/PropositionsKit/CiteCheckCLI.swift, Sources/PropositionsKit/CLI.swift, Sources/PropositionsKit/ObligationChecks.swift, plugins/propositions/catalog/obligations.yaml, plugins/propositions/docs/OBLIGATIONS.md, plugins/propositions/docs/CHECK-REPORT.md, plugins/propositions/README.md, plugins/propositions/skills/prop-fix/SKILL.md, plugins/cite-check/docs/RECORDS.md, plugins/cite-check/skills/cite-check/SKILL.md, CHANGELOG.md, CLAUDE.md, .claude/rules/swift-is-the-implementation-language.md
  - Removed: (none)
