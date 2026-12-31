## Why

`propositions audit code` 的報告一定寫著它不讀圍欄程式碼與五個目錄，不論稿件有沒有那些東西。`propositions obligations` 看到「not read」就不把「沒有東西要比」算成檢查過，所以沒有分析程式的文章，程式名稱那兩列永遠判不出結果（#309）。`propositions validate coverage` 檢查整份長稿時，每一筆命題都從頭找到尾（#307）。

## What Changes

- 程式檢查的報告只在那裡真的有東西沒讀時才寫「not read」：不是 `.py` 的檔（資料與文件格式除外）、大寫的副檔名、連到資料夾的連結、不是資料夾的路徑、`test_` 開頭的程式、凍結的文件、圍欄程式碼。
- 這些檔列進 `R3/files`，標成略過；分析寫在 R 裡的文章因此仍是沒檢查，不會因為沒有 Python 就通過。
- 覆蓋檢查從命題記的那一行往兩邊找，段落改用二分搜尋。輸出與報告不變。

## Non-Goals

- 不讀其他語言的程式。
- 印出的內容與結束碼不變，和 Python 版一樣。

## Impact

- Affected specs: manuscript-audit, obligation-outcomes
- Affected code:
  - New: (none)
  - Modified: Sources/PropositionsKit/AuditCode.swift, Sources/PropositionsKit/CoverageCheck.swift, Sources/PropositionsKit/ObligationReports.swift, Sources/PropositionsKit/Version.swift, tests/PropositionsKitTests/AuditCodeTests.swift, tests/PropositionsKitTests/ObligationOutcomesTests.swift, plugins/propositions/docs/OBLIGATIONS.md, CHANGELOG.md
  - Removed: (none)
