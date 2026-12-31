## Why

#142 要求模擬讀者跑兩次：填句之前檢查 flow，填句之後再檢查句子有沒有把 flow 實現出來。第一次（順讀）已經有了；第二次在 `flow:flow-write` 做好之後還沒有。一致性檢查問的是「文字說的和 flow 一樣嗎」，不問「文字讀起來順不順」。

## What Changes

- `propositions:prop-proofread` 多一套程序「文字的順讀」，由新的 agent `propositions:flow-text-reader` 做：只給稿件，不給 flow，從頭讀，報告與順讀相同的八類發現。
- 作者要求時才做，不是版本完成的條件（作者 2026-12-31 同意）。
- `flow:flow-write` 的報告把它列成可以要求的下一步。

## Non-Goals

- 不判斷文字是否照 flow 寫（一致性檢查已經在做）。
- 不改文字。

## Impact

- Affected specs: flow-skills, skill-division
- Affected code:
  - New: plugins/propositions/agents/flow-text-reader.md, tests/PropositionsKitTests/FlowTextReadingTests.swift
  - Modified: plugins/propositions/skills/prop-proofread/SKILL.md, plugins/flow/skills/flow-write/SKILL.md, plugins/flow/docs/FLOW.md, plugins/flow/docs/SKILLS.md, plugins/propositions/docs/SKILLS.md, tests/PropositionsKitTests/CheckingSkillsTests.swift, tests/PropositionsKitTests/OutlineSkillsTests.swift, tests/PropositionsKitTests/ReleaseDocumentsTests.swift
  - Removed: (none)
