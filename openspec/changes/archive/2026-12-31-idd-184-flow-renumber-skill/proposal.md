## Why

flow 經過多個版本的修改後，位置的 id 不再照閱讀順序（#184）。指令 `propositions flow renumber` 已隨 0.9.0 發布，但沒有 skill 呼叫它，格式文件也沒有說舊紀錄裡的 id 要怎麼讀。

## What Changes

- 新的 skill `flow:flow-renumber`：先列出不照順序的地方，作者同意後才重新編號，並立刻檢查除了 id 之外沒有變。
- 格式文件新增〈Renumbering the positions〉：版本號是新舊編號的分界，舊紀錄不改寫，經對照檔 `RENUMBER_v<n>.tsv` 讀。
- flow plugin 自己帶取得與啟動命令列工具的 hook。**BREAKING**：這個 plugin 原本不帶可執行的程式碼。
- 逐句檢查的 agent 多拿到對照檔的路徑。

## Non-Goals

- 不改 idea id。
- 不自動改寫稿件標記以外的外部檔案。
- 其他六個 skill 仍靠讀檔檢查格式，不改用 `flow check`。
- 不決定 section 行會不會結束目前的 idea。

## Impact

- Affected specs: flow-file, flow-skills, flow-renumber
- Affected code:
  - New: plugins/flow/skills/flow-renumber/SKILL.md, plugins/flow/hooks/fetch-cli.sh, plugins/flow/hooks/run-cli.sh, plugins/flow/hooks/hooks.json, plugins/flow/hooks/cli.lock, tests/PropositionsKitTests/FlowRenumberSkillTests.swift
  - Modified: plugins/flow/docs/FLOW.md, plugins/flow/docs/SKILLS.md, plugins/flow/README.md, plugins/flow/.claude-plugin/plugin.json, plugins/flow/skills/flow-approve/SKILL.md, plugins/flow/skills/flow-status/SKILL.md, plugins/flow/skills/flow-revise/SKILL.md, plugins/flow/skills/flow-sync/SKILL.md, plugins/flow/skills/flow-write/SKILL.md, plugins/propositions/skills/prop-proofread/SKILL.md, plugins/propositions/agents/flow-sentence-checker.md
  - Removed: tests/PropositionsKitTests/FlowBoundaryTests.swift
