## Why

從 0.12.0 起，release 有 Linux x86-64 與 ARM64 的執行檔（#337），但 plugin 的 hook 只在 macOS 下載，Linux 與 WSL 的使用者仍然要自己建置。

## What Changes

- `cli.lock` 從三行變成五行：多 `linux-x86_64=` 與 `linux-aarch64=`，是那兩個執行檔解壓縮之後的 SHA-256。
- `fetch-cli.sh` 依系統與處理器下載對應的那一個；Linux 的先解壓縮，再比對雜湊，不檢查簽章。`run-cli.sh` 依同一條規則選雜湊。四個 plugin 的副本一起改。
- 根目錄的 `scripts/run-tool.sh` 在這兩種 Linux 上也取得發布的執行檔，不再建置。
- 文件改成：macOS 與這兩種 Linux 什麼都不用裝；使用者自己建置的那一份留給其他系統。

## Non-Goals

- Linux 沒有等同 Developer ID 的簽章。雜湊記在 plugin 裡，與下載來自不同的地方，這裡以它為準，並在文件寫明。
- Windows 本身不支援，仍然用 WSL。

## Impact

- Affected specs: citation-order, tschema-check, flow-skills, umbrella-marketplace-layout
- Affected code:
  - New: (none)
  - Modified: plugins/propositions/hooks/, plugins/flow/hooks/, plugins/tschema-check/hooks/, plugins/cite-check/hooks/, scripts/run-tool.sh, tests/PropositionsKitTests/FetchHookTests.swift, tests/PropositionsKitTests/PluginHookCopiesTests.swift, tests/PropositionsKitTests/OwnBuildTests.swift, tests/PropositionsKitTests/RootEntriesTests.swift, README.md, CLAUDE.md, CHANGELOG.md, docs/RELEASE-FLOW.md
  - Removed: (none)
