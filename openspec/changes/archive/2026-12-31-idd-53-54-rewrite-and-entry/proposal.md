## Why

完全合理的文章（#45）還缺兩塊：寫完的稿依義務表逐項修（#53），以及從題目或綱要開始時的入口（#54）。算結果的指令與大部分的 skill 都已經有了，缺的是把它們接起來。

## What Changes

- `prop-fix` 多收一種輸入：義務表沒通過的條目。義務表的每一種檢查各有一條處理的路。
- `prop-all` 與 `prop-status` 在還沒有文字時先看有什麼：只有題目、綱要還沒通過、綱要通過而還沒寫完，各接到對應的 skill。
- `prop-all` 跑到 `ready` 時，報告最後加上義務表的結果。

## Non-Goals

- 不新增 skill，也不新增指令。
- 不替作者核可綱要，不替作者決定會改變主張的修改。

## Impact

- Affected specs: article-analysis, skill-division
- Affected code:
  - New: (none)
  - Modified: plugins/propositions/skills/prop-all/SKILL.md, plugins/propositions/skills/prop-status/SKILL.md, plugins/propositions/skills/prop-fix/SKILL.md, plugins/propositions/docs/skill-setup/article-state.md, plugins/propositions/docs/SKILLS.md, tests/PropositionsKitTests/CheckingSkillsTests.swift, tests/PropositionsKitTests/CompositionSkillsTests.swift, CHANGELOG.md
  - Removed: (none)
