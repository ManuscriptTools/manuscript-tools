## Why

三張 issue 的做法由維護者在 2026-12-31 決定（「都照建議」）：綱要指不到兩段相同的文字（#84）；成文裡的定義、例子與結果，前面有沒有先引出它回答的問題，沒有人讀（#141）；flow README 讓讀過而沒核可的 flow 直接寫句子，和 `flow:flow-approve` 說的不同（#201）。

## What Changes

- 來源指標多一個鍵 `occurrence`：第幾次出現、總共幾次。反推遇到相同的段落不再停下。
- 義務表的閱讀多一種 `proofread:motivation`。工具 0.9.1 起認得它；plugin 換到那一版之前只存回覆、不寫紀錄，表裡那一列維持缺口。
- flow README 寫明核可之後才寫句子，沒核可而作者說要寫的是工作稿。

## Non-Goals

- 不改義務表：外掛現在鎖定的 0.9.0 會拒絕它不認得的檢查。
- 同一段文字加一段又刪一段、總數不變時，`occurrence` 不會發現。

## Impact

- Affected specs: article-outline, obligation-readings, verification-records, obligation-outcomes, article-obligations, flow-skills
- Affected code:
  - New: (none)
  - Modified: Sources/PropositionsKit/OutlineCheck.swift, Sources/PropositionsKit/OutlineLocators.swift, Sources/PropositionsKit/VerificationRecords.swift, Sources/PropositionsKit/ObligationChecks.swift, plugins/propositions/docs/OUTLINE.md, plugins/propositions/docs/READINGS.md, plugins/propositions/docs/OBLIGATIONS.md, plugins/propositions/docs/VERIFICATION.md, plugins/propositions/docs/skill-setup/outline-actions.md, plugins/propositions/agents/outline-checker.md, plugins/propositions/skills/prop-proofread/SKILL.md, plugins/propositions/skills/prop-fix/SKILL.md, plugins/flow/README.md, CLAUDE.md, CHANGELOG.md
  - Removed: (none)
