## Why

三個命令列工具只有 macOS 的執行檔（#337）。從 #328 起 plugin 沒有 Python 可以退回，所以 Linux 與 WSL 的使用者要先裝 Swift、自己建置，才有任何檢查。Swift 官方的 Static Linux SDK 可以在 Mac 上編出不依賴任何系統函式庫的 Linux 執行檔，同一個檔在各種發行版與 WSL 都能跑。

## What Changes

- `scripts/release-signed.sh` 多一個步驟：用 swift.org 的工具鏈與版本相同的 Static Linux SDK，替 x86-64 與 ARM64 各編三個執行檔，去掉除錯資訊，並各在 Linux 容器裡執行一次、問版本。任何一個沒編出來或版本不對，就不標 tag、不發布。
- release 多十二個檔：`<binary>-linux-<architecture>.gz` 與 `<binary>-linux-<architecture>.sha256`。SHA-256 是解壓縮之後那個檔的，和 plugin 的 lock 檔記的是同一個值。macOS 的六個檔與網址不變。
- 腳本多一個必填的環境變數 `LINUX_SWIFT`。
- 在 Linux 上，含 CRLF 的檔和 macOS 一樣逐行切開（Foundation 在那裡整段不切），測試不再依賴 macOS 的檔名形式、暫存目錄與 git 版本；GitHub 也在 Linux 上跑整套測試。

## Non-Goals

- plugin 還不會取得 Linux 的執行檔：lock 檔要記雜湊，而雜湊要等發布之後才有。那是下一個 change。
- 沒有簽章：Linux 沒有 Apple 的 Developer ID 與公證。下載端以 plugin 裡記的 SHA-256 為準。
- 不做 Windows 的執行檔，也不做 x86-64 與 ARM64 以外的架構。

## Impact

- Affected specs: citation-order
- Affected code:
  - New: (none)
  - Modified: scripts/release-signed.sh, tests/PropositionsKitTests/ReleaseScriptTests.swift, Sources/PropositionsKit/Version.swift, Sources/PropositionsKit/Platform.swift, tests/PropositionsKitTests/PlatformTests.swift, tests/PropositionsKitTests/RecordedPython.swift, .github/workflows/swift-tests.yml, docs/RELEASE-FLOW.md, CHANGELOG.md
  - Removed: (none)
