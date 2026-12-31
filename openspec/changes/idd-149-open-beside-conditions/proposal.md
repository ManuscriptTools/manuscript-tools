## Why

作者 2026-11-26 在 #149 決定：一個版本該做的事做完，才改下一個版本；列出的條件裡有「引用已對照原文」與「該畫的圖表已做出，或寫明不做」。格式文件的四個條件沒有這兩項，`flow:flow-status` 也沒有說它們還缺什麼。

## What Changes

- `flow:flow-status` 逐節列出最後一次做完的引用查核、之後改過而有引用的位置（沒查過的節寫沒查過），以及還沒做或要重畫的圖表。
- 這兩項不擋版本完成，也不改變下一步是哪個 skill：引用查核要有全文，不是每個版本都做得到。這是提議的做法，由作者決定。

## Non-Goals

- 不改四個條件。

## Impact

- Affected specs: flow-skills
- Affected code:
  - New: (none)
  - Modified: plugins/flow/skills/flow-status/SKILL.md, plugins/flow/docs/FLOW.md, tests/PropositionsKitTests/FlowOrderTests.swift
  - Removed: (none)
