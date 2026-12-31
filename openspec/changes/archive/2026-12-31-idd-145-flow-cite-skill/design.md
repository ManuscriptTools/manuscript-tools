## Context

指令只做機械的部分；「文獻是否支持這句話」要由讀者判斷。#145 的內文與留言列了一次實際查核學到的事。

## Goals / Non-Goals

**Goals:** 照 skill 做，任何一份 flow 都能查；作者看得到每一處判斷的依據。

**Non-Goals:** 見 proposal。

## Decisions

- **放在 flow plugin，不放 `prop-proofread`。** 判讀 flow 平常歸 `prop-proofread`，它不寫 flow 的檔；這裡的結果要寫進 flow，而且指令由 flow 自己帶的 hook 取得。
- **agent 只能讀，答案由 skill 存檔。** 讀者自己寫檔時，協調者會在檔案出現時就收，收到的可能不是最後的版本（#145 的留言）。等 agent 回報才存，就沒有這個問題。
- **找不到的引句只退回一次。** 退回給全新的讀者重答整節，不讓協調者自己改頁碼或引句。
- **兩位讀者不同時不裁決。** 兩邊並列給作者。
- **沒有書目庫也能用。** `library.json` 可以照每份 PDF 的首頁寫；對照看 SHA-256、DOI、題名與年份，不看 key。

## Risks / Trade-offs

- 每節兩位讀者，費用隨節數增加 → 開始前先說有幾節、幾份 PDF。
- 兩位讀者是同一個模型家族 → README 的〈Known limits〉與回報都寫明判斷是讀者做的。
