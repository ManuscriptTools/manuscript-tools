## 1. 換用 0.9.0

- [ ] 1.1 `cli.lock` 改成 0.9.0 的版本與雜湊，hook 在背景下載並放寬時間；用發布的檔在空的資料目錄實跑一次。驗證：`FetchHookTests`，實跑的輸出。
- [ ] 1.2 skill 改呼叫工具，工具沒裝時照規格退回 Python 版或回報沒有檢查；說明文件與 schema 一起改。驗證：Swift 與 pytest 全套。
