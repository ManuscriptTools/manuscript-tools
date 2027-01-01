## 1. 三個 executable 一起發布，兩個 plugin 各自取得

- [x] 1.1 release script 改成三個 binary；兩個 plugin 的 hook 與等待發布的 `cli.lock`；兩個 skill 經由 `run-cli.sh` 呼叫。驗證：`ReleaseScriptTests.swift`、`PluginHookCopiesTests.swift`、`CiteCheckPluginTests.swift`。
