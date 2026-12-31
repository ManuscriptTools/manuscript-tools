## Why

`propositions` 0.9.1 發布了（2026-12-31）。plugin 還鎖定 0.9.0，所以三件已經做好的事還用不到：符號有沒有先介紹（#55）、每個定義、例子與結果前面有沒有先引出需要（#141）、綱要裡讀起來相同的段落（#84）。

## What Changes

- 兩個 plugin 的 `cli.lock` 鎖定 0.9.1。
- 義務表：`dependence.symbols-introduced` 由缺口改成 `order:symbols`，`motivation.called-for-by-prefix` 由缺口改成 `proofread:motivation`，並為 default profile 的 `claim` 加一列。剩下的缺口只有引用的文獻（#50）。
- `prop-validate` 多跑一項 `symbol-order`，`prop-status` 把它的報告交給義務表，`prop-fix` 寫明兩種檢查沒過時怎麼處理。
- 說明文件拿掉為 0.9.0 寫的處理方式。

## Non-Goals

- 閱讀的紀錄仍照 `docs/READINGS.md` 手寫；`propositions records verdicts` 還沒有 skill 呼叫。

## Impact

- Affected specs: article-obligations, obligation-readings, skill-division, article-outline, article-construction, obligation-outcomes
- Affected code:
  - New: (none)
  - Modified: plugins/propositions/hooks/cli.lock, plugins/flow/hooks/cli.lock, plugins/propositions/catalog/obligations.yaml, plugins/propositions/docs/, plugins/propositions/skills/, docs/SCHEMA.md, tests/PropositionsKitTests/
  - Removed: (none)
