## Why

`propositions` 0.9.0 發布了（2026-12-31）。plugin 還鎖定 0.8.1，所以 0.9.0 的檢查與命令沒有一個到得了使用者（#302）。換鎖時發現另一件事：0.9.0 的檔案是 0.8.1 的 2.5 倍，慢的網路在 hook 給的 30 秒內下載不完，那台電腦就一直沒有工具。

## What Changes

- `cli.lock` 鎖定 0.9.0。hook 在背景下載，不擋 session 開始；每秒收不到 1 kB 達 60 秒、或總共 10 分鐘，才放棄。
- `prop-validate` 用工具跑九項檢查：帳冊、引用方向、結構、綱要、驗證紀錄，加上重疊、章節位置、佔位、單句段落。
- 工具沒裝時（結束碼 3），有 Python 版的三項改跑 Python 版並在報告說明；其他列為沒有檢查。`prop-sync` 的行號與 `prop-annotate` 的分批照同樣做法。
- `prop-proofread` 用 `propositions records proofread` 記下判定，紀錄寫明是哪一種走查；第二份清單因此可以轉換。
- `prop-status` 在 `ready` 時跑各檢查的報告，再由 `propositions obligations` 說文章合不合格。
- 綱要核可前給作者讀的是 `outline show` 寫的檔，不是在回覆裡重打一次。
- `prop-reorganize` 用 `revise repoint` 改不再現役的取代句。
- `prop-onboard` 建的新帳冊是 schema 1.10。

## Non-Goals

- flow 的命令還沒有 skill 呼叫（#145、#184）；`tschema-check` 與 `cite-check` 的執行檔另外發布（#239）。
- 抽取、標註與狀態判定的閘門仍跑 Python 版：它們在長的檔上比較快（#307），而且 `_lib` 的其他腳本還載入它們。

## Impact

- Affected specs: skill-division, citation-order, manuscript-onboarding, article-obligations, article-analysis, article-construction, article-outline, proposition-walk, ledger-validation, article-structure, proposition-extraction, verification-records, umbrella-marketplace-layout
- Affected code:
  - New: (none)
  - Modified: plugins/propositions/hooks/cli.lock, plugins/propositions/hooks/fetch-cli.sh, plugins/propositions/hooks/hooks.json, plugins/propositions/hooks/run-cli.sh, plugins/propositions/skills/, plugins/propositions/docs/, plugins/propositions/templates/ledger/_meta.template.json, docs/SCHEMA.md, tests/PropositionsKitTests/
  - Removed: (none)
