## Why

作者 2026-11-23 在 #144 決定了主要命題怎麼寫、一個觀念什麼時候要拆成兩個。這些規則還沒有寫進 flow 的格式文件，所以 `flow:flow-draft` 列拆分候選時沒有判準。

## What Changes

- 主要命題只寫核心主張，大約一行。
- 看起來有兩個主張時，預設收窄成核心主張；只有兩個主張各自被後文使用，才列為拆分候選。由作者決定拆不拆。
- 提出問題的觀念，可以用那個問題當主要命題；只有定義的觀念，寫定義它主要對象的那一句。
- 逐句檢查接受用問題寫的主要命題；支撐、限定、引出核心主張或由它推出的位置，不必記錄沒寫進主要命題的理由。
- 作者沒有說、由這裡補上的：問題要是自己的位置沒有回答的；候選在作者決定之前，主要命題先寫哪一個。

## Non-Goals

- 不檢查字數：約一行是寫法，不是格式。
- 作者同日的另外兩點不在這裡：稿件的節標題維持主題，以及主要命題放進第一段的主題句。寫成句子的規則在 `flow:flow-write`。
- 從寫好的句子還原 flow 再比對的檢查，不在這裡。

## Impact

- Affected specs: flow-file, flow-skills
- Affected code:
  - New: (none)
  - Modified: plugins/flow/docs/FLOW.md, plugins/flow/skills/flow-draft/SKILL.md, plugins/propositions/agents/flow-sentence-checker.md, plugins/propositions/skills/prop-proofread/SKILL.md, tests/PropositionsKitTests/FlowOrderTests.swift
  - Removed: (none)
