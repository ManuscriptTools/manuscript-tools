## 1. release 多出 Linux 的執行檔

- [x] 1.1 release script 編三個 Linux 執行檔（兩種架構）、各在 Linux 裡問一次版本、壓縮後連同雜湊放進同一個 release。驗證：`ReleaseScriptTests.swift`。
- [x] 1.2 CRLF 的檔在 Linux 上逐行切開，整套測試在 Linux 上通過，GitHub 也在 Linux 上跑。驗證：`PlatformTests.swift` 與 workflow 的結果。
