## Context

`starts` 取到一段的結尾仍出現兩次時，沒有鍵分得出是哪一次。`motivation.called-for-by-prefix` 是缺口，前提檢查只看計畫，不看成文。

## Goals / Non-Goals

**Goals:** 相同的短段落可以反推；成文的動機有人讀；兩份 flow 文件對核可的說法一致。

**Non-Goals:** 見 proposal。

## Decisions

- **總次數一起記。** 只記第幾次時，前面多插一段相同的文字，指標會安靜地指到另一段。
- **只在非用不可時寫 `occurrence`。** 多取幾個字就只出現一次的，照舊多取。
- **default profile 的結果由讀者從文字分辨。** 帳冊的 `containing_block` 要讀過稿件才知道是不是定理環境，義務表的適用條件只讀帳冊與附檔；所以每個 `claim` 都問，讀者答「是推導的一步」就不再要求。
- **義務表等換版。** 做法與 `order:symbols`（#55）相同。

## Risks / Trade-offs

- 長的數學稿每個 `claim` 都問一次 → 一位讀者一次讀完整篇，不是一筆一次。
- 第幾次出現沒有指令能驗，只有總次數有 → skill 要逐處查過，並在展示綱要時告訴作者。
