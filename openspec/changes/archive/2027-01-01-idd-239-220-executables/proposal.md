## Why

Swift 的 `tschema-check` 與 `cite-check` 已經寫好，但沒有發布，plugin 也沒有取得它們的方法（#239、#220）。`tschema-check` 的 skill 仍呼叫 Python 版，`cite-check` 的 skill 要使用者自己從 checkout 建置。

## What Changes

- 三個 executable 放在同一個 release：同一個 tag、同一個版本，各附一個 `.sha256`。`scripts/release-signed.sh` 對三個各自建置、問版本、簽章、公證，全部通過才標 tag 與發布。`propositions` 的網址不變。
- `tschema-check` 與 `cite-check` 各有自己的 `hooks/`，內容是 `propositions` 那一組換掉名稱與網址，有測試比對。
- 還沒有任何 release 有這兩個 binary，所以兩份 `cli.lock` 寫 `version=unreleased`：兩支 script 本來就拒絕這個形式，不下載也不執行。
- 兩個 skill 經由 `run-cli.sh` 呼叫命令。沒有命令時，`tschema-check` 改跑 Python 版，`cite-check` 靠讀檔檢查，兩邊都在報告裡說明。

## Non-Goals

- 不發布、不改 plugin 的版本、不填鎖定的雜湊。這些在發布時做，步驟在 `docs/RELEASE-FLOW.md`。
- 不刪 Python 版與它的測試：沒有 binary 的平台還要用。這是照維護者 2026-12-25 對綱要的決定讀的。
- 不改 `propositions` 與 `flow` 的 hook。

## Impact

- Affected specs: citation-order, tschema-check, cite-check, umbrella-marketplace-layout, plugin-release-flow
- Affected code:
  - New: plugins/tschema-check/hooks/, plugins/cite-check/hooks/, tests/PropositionsKitTests/PluginHookCopiesTests.swift
  - Modified: scripts/release-signed.sh, plugins/tschema-check/skills/tschema-check/SKILL.md, plugins/cite-check/skills/cite-check/SKILL.md, plugins/tschema-check/README.md, plugins/tschema-check/docs/SCHEMA.md, plugins/cite-check/README.md, tests/PropositionsKitTests/ReleaseScriptTests.swift, tests/PropositionsKitTests/FetchHookTests.swift, tests/PropositionsKitTests/CiteCheckPluginTests.swift, tests/PropositionsKitTests/TschemaCheckTests.swift, docs/RELEASE-FLOW.md, .claude/rules/swift-is-the-implementation-language.md, CLAUDE.md, README.md, CHANGELOG.md
  - Removed: (none)
