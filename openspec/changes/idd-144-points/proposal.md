## Why

作者 2026-11-23 在 #144 決定了主要命題怎麼寫、一個觀念什麼時候要拆成兩個。這些規則還沒有寫進 flow 的格式文件，所以 `flow:flow-draft` 列拆分候選時沒有判準。

## What Changes

- 主要命題只寫核心主張，大約一行。
- 兩個主張各自被後文使用，就列為拆分候選；其中一個只是另一個的前提或細節，就留在同一個觀念。由作者決定拆不拆。
- 提出問題而不回答的觀念，可以用那個問題當主要命題；只有定義的觀念，寫定義它主要對象的那一句。
- 逐句檢查接受用問題寫的主要命題。

## Non-Goals

- 不檢查字數：約一行是寫法，不是格式。
- 從寫好的句子還原 flow 再比對的檢查，不在這裡。

## Impact

- Affected specs: flow-file
- Affected code:
  - New: (none)
  - Modified: plugins/flow/docs/FLOW.md, plugins/flow/skills/flow-draft/SKILL.md, plugins/propositions/agents/flow-sentence-checker.md, plugins/propositions/skills/prop-proofread/SKILL.md, tests/PropositionsKitTests/FlowOrderTests.swift
  - Removed: (none)
