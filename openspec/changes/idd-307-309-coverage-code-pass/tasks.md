## 1. 程式檢查與覆蓋檢查

- [ ] 1.1 `AuditCode.swift`、`ObligationReports.swift`：「not read」只寫在場的東西，其他語言的程式列成略過，照 manuscript-audit「The code pass reports what it compared」與 obligation-outcomes 的「A report counts only when it is about the article as it is」；同時更新 OBLIGATIONS 與 CHANGELOG。驗證：`AuditCodeTests`、`ObligationOutcomesTests` 的新案例。
- [ ] 1.2 `CoverageCheck.swift`：從記的那一行往兩邊找、段落用二分搜尋，輸出與報告逐位元組相同。驗證：`CoverageCheckTests` 的兩版比對，加上兩篇參考稿件用 0.9.0 與新版各跑一遍比對。
