## Why

flow 的引用查核有五個指令（#145），已隨 0.9.0 發布，但沒有 skill 使用它們：讀者要讀什麼、交什麼、誰決定加哪一筆，仍要每次重想。

## What Changes

- 新的 skill `flow:flow-cite`：切檔、對照全文、派讀者、逐頁找引句、第二位讀者複核、給作者決定、只加作者決定的引用。
- 兩個只能讀的 agent，放在 flow plugin：`citation-reader` 與 `citation-second-reader`；第二位不知道前一位的結論。
- 格式文件加 `citations/`，放每次查核的檔案。

## Non-Goals

- 不改寫位置的內容，也不拿掉引用：那是 `flow:flow-revise`。
- 不查寫好的稿件：那是 `cite-check:cite-check`。
- 不改五個指令。

## Impact

- Affected specs: flow-skills, flow-file
- Affected code:
  - New: plugins/flow/skills/flow-cite/SKILL.md, plugins/flow/agents/citation-reader.md, plugins/flow/agents/citation-second-reader.md, tests/PropositionsKitTests/FlowCiteSkillTests.swift
  - Modified: plugins/flow/docs/FLOW.md, plugins/flow/docs/SKILLS.md, plugins/flow/README.md, plugins/flow/.claude-plugin/plugin.json, .claude-plugin/marketplace.json, README.md, CLAUDE.md, CHANGELOG.md, tests/PropositionsKitTests/FlowPluginCase.swift
  - Removed: (none)
