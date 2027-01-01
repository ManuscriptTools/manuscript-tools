# 實作語言是 Swift：這個 repo 的工具完全用 Swift 寫

使用者 2026-11-04（+08:00）定調：「我的這些工具想要完全用swift做，跟akashic lib一樣， 可以家入.claude/rules」。
2027-01-01（#328）達成：plugin 裡沒有 Python，也沒有 pytest。這份檔留下仍然有效的規則、例外的封閉清單與歷次決定。

本體是 repo 根目錄的一個 Swift package。library `PropositionsKit` 放帳冊與附檔的型別、讀寫和各條檢查規則；
executable `propositions` 是 CLI，skill 經由 `hooks/run-cli.sh` 呼叫它的子命令；`tschema-check` 與 `cite-check`
是另外兩個 executable，各由自己的 plugin 取得。三個用同一個版本、放在同一個 release（`scripts/release-signed.sh`）。
哪個子命令在哪一版、由哪個 skill 呼叫，寫在 `CLAUDE.md`〈Compatibility〉，這裡不重抄。

## 什麼算可執行程式碼

這是封閉列舉，只有兩類。

1. **原始碼檔**：`.py`、`.sh`、`.swift`，以及任何沒有副檔名但帶 shebang 的檔。
2. **寫在 SKILL.md 或文件裡、交給直譯器執行的程式本體**：`python3 - <<'PY' … PY` 這種 heredoc、
   `python3 -c '…'`、餵給 `bash`、`sh` 的 heredoc、寫在 SKILL.md 裡交給 `jq` 的程式（`jq '…'` 引號裡
   的部分），以及〈例外〉第 4 類點名的那份檔的指令區塊，整個區塊都算。寫在其他文件裡的 jq 篩選式
   （例如 `docs/RELEASE-FLOW.md` 讀版本號的那兩行）是〈不適用〉第 1 類的指令列。

只呼叫一個現成工具、帶參數（可以接 pipe 或重新導向）的指令列不算，見〈不適用〉第 1 類。
SKILL.md 裡也不寫迴圈與條件（`for`、`while`、`if`）：工作要用到它們時，寫成 `propositions` 的子命令。

## 規則

**可執行程式碼一律寫成 Swift，並放進下表其中一處。** 下表是封閉列舉，只有五列。遇到表裡沒有的
情形，先在本檔加一列並寫明理由，不要從既有列推導。

| 要寫的東西 | 放在哪裡 | 理由 |
|---|---|---|
| 帳冊與附檔的型別、讀寫、`normalize`，以及各條檢查規則（R1–R13、S1–S9、驗證紀錄） | library target `PropositionsKit` | 每條規則只有一份實作，CLI 子命令和測試都用它 |
| skill 需要的確定性計算（驗證、行號定位、抽取前後的檢查、結構查詢、目錄產生、量測、給使用者的摘要） | `propositions` CLI 的子命令，skill 用指令呼叫 | skill 裡不寫程式；使用者端不需要 Python |
| `tschema-check` 的驗證 | 同一個 package 裡另一個 executable product `tschema-check` | 兩個 plugin 安裝後彼此隔離，各自下載各自的 binary；共用的程式碼在建置時連結，不在執行時跨 plugin 讀取 |
| `cite-check` 的清單與紀錄檢查（#220，規格 `cite-check`） | 同一個 package 裡另一個 executable product `cite-check` | 它的 plugin 不需要帳冊、不依賴 `propositions`，安裝後也讀不到 `propositions` 的 binary；讀引用與文獻表的程式和 `propositions audit citations` 是同一份，在建置時連結 |
| 測試，含 repo 層級的守衛（marketplace 條目、plugin 內容有沒有被追蹤這一類） | Swift Testing target，放在 `tests/PropositionsKitTests/`（`Package.swift` 明寫路徑：repo 已有小寫的 `tests/`，在不分大小寫的檔案系統上另開 `Tests/` 會是同一個目錄） | 測試和被測程式用同一個 toolchain，版本不會歪斜 |

repo 根目錄的 `Package.swift` 宣告了上表的 targets（#46 建立）；不要在 plugin 目錄或其他位置另建 package。

**每一條檢查只有一份實作**，只有例外第 4 類的綱要動作另有 `jq` 指令。沒有 binary 的平台也不例外：不在 plugin 裡放第二份（Python、shell 或 jq）當備援。
那裡的使用者從 release 的 tag 建置同一份，或者 skill 說明那一項沒有檢查。所以 package 要能在 Linux 上建置：只有
macOS 有的呼叫集中在 `Sources/PropositionsKit/Platform.swift`，不在別處 `import CryptoKit` 或 `Darwin`。

**skill 看得到工具沒有執行。** 呼叫寫成 `"${CLI[@]}" <子命令> --選項="$值"`；輸出接到 `grep` 或寫進檔案時，讓
`propositions: NOT RUN` 那一行仍然看得到。

## 例外：可以不是 Swift 的程式碼

這是封閉列舉，只有三類，編號是 1、4、5，不得依性質相似類推出別的一類。2、3、6 已經退場（既有的 Python、義務表的
pytest 守衛、`validate-propositions.py` 的一條檢查），編號不重用：別處寫的第 4、5 類才會一直指到同一條。

1. **Swift binary 還不存在、或使用端沒有 binary 時才需要的殼層。** 這一類只有三種：
   - plugin 取得並啟動 binary 的殼層：propositions plugin 的 `hooks/fetch-cli.sh`（SessionStart hook）與
     `hooks/run-cli.sh`（skill 經由它呼叫 binary），以及 flow、tschema-check、cite-check 三個 plugin 的同一組，
     做法見本條末段。
     **不要照抄 Akashic-Library 把它放進 plugin 的 `bin/`**；
   - 編排 `codesign`、`notarytool` 的 release 腳本，照 Akashic-Library 的 `scripts/release-signed.sh` 寫；
   - 根目錄 `scripts/` 的轉接層，但只限於維護者決定保留它們之後，改寫成只取得並呼叫 binary 的版本
     （見〈根目錄的 `scripts/`〉）。

   **它們只做串接**：檢查 binary 在不在、下載、依序呼叫外部 CLI。裡面一旦出現領域判斷，就把它移進
   Swift。目前這一類有 9 個檔：`scripts/release-signed.sh`（簽章發布，只由維護者執行），
   `plugins/propositions/hooks/` 的 `fetch-cli.sh` 與 `run-cli.sh`，`plugins/flow/hooks/` 的同名兩支（#184，維護者 2026-12-04 決定；
   內容和前兩支只差 plugin 的名稱，有測試比對），以及 `plugins/tschema-check/hooks/`（#239）與 `plugins/cite-check/hooks/`（#220）的
   同名各兩支（只差 plugin 的名稱、binary 的名稱與網址、一行註解，也有測試比對）。用 SessionStart hook 取得 binary 是維護者
   2026-11-20 定的；細節是實作時取的：`fetch-cli.sh` 在 session 開始時把 `hooks/cli.lock` 鎖定的那一版下載到
   plugin 的資料目錄（`CLAUDE_PLUGIN_DATA` 底下的 `bin/`，檔名帶鎖定的 SHA-256，每一版一個路徑；不是 plugin 目錄的 `bin/`：plugin 的目錄一旦有 `bin/`，
   claude.ai 與 Cowork 就不安裝這個 plugin，裡面的檔還會出現在 Bash 工具的 PATH 上），下載的檔要同時有鎖定的
   SHA-256 與鎖定那個 Team 的 Developer ID 簽章才安裝。`run-cli.sh` 每次執行前再比對一次 SHA-256。鎖定的那一份不在時，
   它執行使用者自己建置、放在資料目錄 `own/` 底下的那一份（#328，給沒有 binary 的 Linux）：版本要和 lock 相同，每次都說明它沒有鎖定的雜湊；
   plugin 裡沒有任何東西會寫進 `own/`，放不放是使用者的選擇。鎖定的路徑上有東西而雜湊不對時一律拒絕，不會改用 `own/`。
   其他情形印出 `propositions: NOT RUN` 並以 3 結束，skill 停下或把那一項回報成沒有檢查。skill 裡因此只有一行
   呼叫 `run-cli.sh` 的指令列（〈不適用〉第 1 類）。
4. **指名的檔的指令區塊，在命令列工具涵蓋它們的工作之前。** 這是封閉清單，目前只有一份：
   - `plugins/propositions/docs/skill-setup/outline-actions.md` 的指令區塊（#75），整個區塊都算：交給 `jq` 執行的程式，
     以及同一個區塊裡把 `jq`、`git`、`realpath`、`find` 這些現成工具接起來的 shell 指令。它們做這些事：
     找出 repo 的根目錄並建立暫存目錄、檢查主稿件、每次呼叫開頭的守門、列出帳冊並比對帳冊指到哪一份稿件、
     確認還沒有綱要檔、綱要各檔的寫入檢查（含互斥段落的組，#99）、來源指標的列舉與計數、指向另一份綱要的參照的列舉與確認（#92）、列出可讀的 `.tex` 檔、
     決定 root 是綱要目錄所在的 repository（#91）、把暫存的綱要檔寫進綱要目錄、顯示綱要目錄、使用中的 id、狀態與差異、
     保留展示給作者的副本並記下展示了哪些節、確認紀錄的組裝與追加前的檢查、把一次修改收回（#281）。這 17 項涵蓋那份檔現有的
     33 段指令，其中一段是修改檔的範例，不是指令。#165 之前，同樣的指令區塊在綱要的 skill 自己的 SKILL.md 裡；#165 把那個 skill 依動作拆開，
     本文整份搬成這份檔，沒有新增任何區塊。

   清單裡的這一份可以修改，也可以在同一份檔裡加指令區塊；不得在別的 skill 或文件裡比照新增，
   也不得改寫成 shell 的 heredoc、另外的腳本檔或其他直譯器的程式。要把別的 skill 或文件加進這份清單，
   先在這裡加一列、寫明它的指令做什麼，並由維護者決定。不得因為「它也是 skill 裡的 jq」或「它也只是把
   幾個工具接起來」就比照辦理。

   **退場條件**：`propositions` CLI 的子命令涵蓋上面列的每一項工作之後，把這份檔的指令區塊換成
   呼叫子命令，然後刪掉這一條例外。17 項裡的 16 項有子命令
   （#78、#281、#282；收回一次修改只是把副本蓋回去的 `cp`，工具裝了也用它）。工具裝了而且是 0.9.0 以上時，由子命令做；
   那份檔的表寫明哪一段換成哪一個呼叫。原本的指令區塊仍然留著：發布的 binary 只有 macOS 版，維護者 2026-12-25 決定沒有 binary 的平台
   繼續用 `jq`（其餘的 skill 從 #328 起沒有工具就停下或略過）。所以退場還要
   另一個條件：維護者決定綱要的動作不再支援沒有 binary 的平台。
5. **根目錄 `scripts/` 的退役提示。** 這是封閉清單，只有下列 9 個檔：`audit-citations.py`、`audit-code-manuscript.py`、
   `audit-symbols.py`、`audit-theorem-boundaries.py`、`migrate-json-to-jsonl.py`、`migrate-prop-id-to-uuid.py`、
   `refresh-prop-locations.py`、`validate-propositions.py`、`run-audit.sh`。

   每一支只做一件事：印出它已在哪天退役、改用哪個 `propositions` 子命令、去哪裡取得，然後以 2 結束。不得在裡面
   加回任何功能，也不得在別處比照新增。維護者 2026-11-21 決定：「我想要python版本的直接退役，如果看到python版本的就
   引導升級到swift版本」。用 `python3 <檔>` 啟動的 `.py` 必須仍是合法的 Python，呼叫端才看得到這段提示，而不是語法錯誤。

   **退場條件**：維護者決定不再需要這些提示時（例如釘著舊 tag 的稿件 repo 都已更新），刪掉它們與這一條。

## 不適用

這也是封閉列舉，只有四類。

1. **SKILL.md 和文件裡的指令列**，也就是呼叫一個現成工具（`propositions`、`gh`、`latexmk` 這類）、
   帶參數、可以接 pipe 或重新導向的一行指令。〈什麼算可執行程式碼〉第 2 類的程式本體不屬於這一類。
2. **被呼叫的外部工具本身**：它們用什麼語言寫，不歸本 repo 管。
3. **使用者稿件 repo 裡的檔案**：帳冊、附檔、稿件自己的 smoke test 與 CI 設定都留在各稿件 repo。
   本 repo 根目錄 `scripts/` 受本 repo 追蹤，不屬於這一類。
4. **不 commit 的一次性量測腳本**：放在暫存目錄，量完就丟。要留下來重跑的不算一次性，照〈規則〉的表寫成 Swift。

## 根目錄的 `scripts/`

`release-signed.sh` 以外的 9 個檔，是稿件 repo 的 CI 用路徑呼叫的入口，改動會影響別的 repo，去留由維護者決定：留作只說明
改用什麼的提示（例外第 5 類），或改成只取得並呼叫 binary 的轉接層（例外第 1 類）。不能留下一個指向已刪除檔案的轉接層。

## 改 Swift 版的輸出之前

`tests/fixtures/retired-python/` 是已刪除的 Python 版在退役前的答案，測試用 `RecordedPython` 查它們，逐位元組比對；刻意的差異
是封閉清單，寫在各規格裡。要改的輸出在這些答案裡時：先在規格把它加進差異，再在測試裡點名那一處，不要去改錄下的答案。
Python 版已經沒有了，新的案例錄不出答案：新的行為寫自己的測試。

## 寫 Swift 之前

- 依全域 `CLAUDE.md`〈Swift / Apple App 開發〉，寫或改 `.swift`、`Package.swift` 之前，先載入
  apple-xcode-skills 裡對應的 skill。測試用 Swift Testing，從 XCTest 的寫法轉換時看
  `apple-xcode-skills:test-modernizer`。
- 外部套件比照 AkashicKit：YAML 用 Yams，命令列用 swift-argument-parser。package 目前沒有 Yams：要讀的 YAML 只有
  `catalog/` 的 `vocabulary.yaml`（#68）與 `obligations.yaml`（#71），由 `CatalogFile.swift` 的嚴格讀取器讀，只收這兩個檔現有的寫法，
  其他一律連同行號拒絕，測試拿它和錄下的 PyYAML 讀取結果比對。為第二個檔多收的寫法只在讀那個檔時接受；這一步維護者還沒有確認。要讀第三個
  YAML 檔時，先由維護者決定要不要加 Yams，不要把這個讀取器再改寬。
- binary 隨 GitHub release 發布，簽章並 notarize（`scripts/release-signed.sh`，流程見 `docs/RELEASE-FLOW.md`）。
  plugin 用 SessionStart hook 取得鎖定的版本，不照 Akashic-Library 放 `bin/`（〈例外〉第 1 類末段）；發布新的
  binary 之後要改 `hooks/cli.lock` 的版本與 SHA-256，plugin 才會換用它。
  `plugin.json` 的版本和 binary 的 release tag 分開記，原因見 Akashic-Library #275：只改 plugin 外殼時
  也會升版本，但那個版本並沒有對應的 release。

## 為什麼

1. **和 Akashic-Library 用同一套做法。** Akashic 的本體（AkashicKit、`akashic` CLI、`akashic-mcp`、
   守衛）都是 Swift。兩個 repo 用同一套 toolchain、同一條簽章與發布流程，在一邊學到的做法可以直接
   用到另一邊。
2. **使用者端不必準備 Python 環境。** #328 之前每次呼叫 skill，都是在使用者的機器上跑 `python3`：
   版本要 3.10 以上；從 #33 起，用到 `move`、`type` 還要另外裝 PyYAML，也沒有任何機制確認這些腳本在別的
   Python 版本上跑得動。簽過章的 binary 不需要這些前提。

## 觸發過的實例

| 日期 | 實例 | 處置 |
|---|---|---|
| 2026-11-04 | #33 新增三支 Python 工具（`structure-explain.py`、`structure-links.py`、`build-link-catalog.py`），並新增 PyYAML 依賴；合併後使用者說要和 Akashic 一樣完全用 Swift | 寫下本規則；#33 的檔案列入〈既有檔〉 |
| 2026-11-04 | 本規則第一版交給獨立讀者盲審，找到三個會讓照著做的人出錯的缺口：(1) SKILL.md 裡用 heredoc 寫的 Python 被當成「指令列」，可以照樣新增；(2) 移植步驟沒有考慮腳本之間互相載入，刪掉一支就弄壞三支；(3) 換呼叫端之前沒有發布 binary 這一步 | 加了〈什麼算可執行程式碼〉，〈移植〉改成依賴先移、先發布再換、沒人載入才刪；「新功能」改成封閉列舉。**不要把〈什麼算可執行程式碼〉簡化回「新增的檔案」**：缺口 (1) 就是那樣出現的 |
| 2026-11-12 | #47 的義務表守衛是加在既有 pytest 檔裡的 18 個 `test_obligations_` 函式。兩輪驗證都指出本檔沒有記這個例外，規格卻明文要求這樣做 | 維護者同意改規則（「如果需要swift的話也可以swift，幫我改規則」）：加〈例外〉第 3 類，退場條件是 #46。**不要把第 3 類改寫成用性質定義的一類**：#47 第三輪驗證指出第一版寫成「檢查資料檔與文件內容的守衛」，任何這種守衛都符合；現在是指名的清單，只有義務表這一組 |
| 2026-11-15 | #75 的 outline skill 把確定性檢查寫成 SKILL.md 裡的 `jq` 程式。第二輪驗證指出本檔沒有記這個例外，〈什麼算可執行程式碼〉也沒有列出 jq 程式 | 維護者選「記一條指名的例外」：〈什麼算可執行程式碼〉第 2 類加上 jq 程式，加〈例外〉第 4 類，退場條件是 #78。**不要把第 4 類改寫成「skill 裡的 jq 程式」這種性質**：理由同第 3 類那一列，是指名的清單 |
| 2026-11-16 | #75 第三輪驗證指出：第 2 類把文件裡的 jq 也算進來，`docs/RELEASE-FLOW.md` 既有的兩行因此不屬於任何類別；第 4 類的退場條件只涵蓋六段 jq 裡的三段；守門這類用 `&&` 串起幾個工具的檢查列不屬於任何一類 | 第 2 類的 jq 只算 SKILL.md 裡的；退場條件改成子命令涵蓋每一段之後；〈不適用〉第 1 類當時加了一份指令列可以用的接法清單，2026-11-17 退回（見下一列） |
| 2026-11-17 | #75 第四輪驗證指出：2026-11-16 加在〈不適用〉第 1 類的接法清單對整個 repo 都適用，超出 2026-11-15「記一條指名的例外」的決定，也沒有另外的決定；清單用寫法劃界（`[ x ] && a \|\| b` 就是 `if`／`else`），照它自己的標準也沒有涵蓋 outline 用到的參數展開；第 4 類的標題仍說到 #78 為止 | 維護者選「退回，併入例外第 4 類」：〈不適用〉第 1 類退回原本的字句；第 4 類改成點名那份 SKILL.md 的指令區塊（jq 程式與同一區塊的 shell 指令），標題改成與退場條件一致。**不要用接法或寫法的清單去界定什麼是指令列**：2026-11-16 那一次就是這樣超出範圍的。其他 skill 裡既有的 `for`、`if` 與子 shell 不屬於任何一類，另記在 #86 |
| 2026-11-17 | #75 第五輪驗證指出：第 4 類說整個指令區塊都算，接著列的 12 項工作卻漏了三段（確認還沒有綱要檔、顯示綱要目錄、記下展示了哪些節），退場條件依這份清單，於是那三段沒有退場條件 | 清單補成 14 項，對那份 SKILL.md 的 19 段指令逐段對過。**清單要跟著指令區塊走**：在那份 SKILL.md 加一段指令時，同一個變更裡把它做的事加進清單 |
| 2026-11-19 | 本檔原本要 plugin 的 wrapper 照 Akashic-Library 的 `plugin/bin/akashic-mcp-wrapper.sh` 寫。#46 照做之後，驗證查到 Claude Code 的 plugin 文件：plugin 目錄有 `bin/` 時 claude.ai 與 Cowork 不安裝這個 plugin，裡面的檔還會出現在 Bash 工具的 PATH 上 | 〈例外〉第 1 類、〈移植〉第 3 步、〈寫 Swift 之前〉三處改成「還沒有定、不放進 `bin/`」。這是實作時取的做法，維護者尚未確認，第一次發布時決定。Akashic-Library 的 wrapper 由 `.mcp.json` 呼叫、後面有已發布的 binary，情形不同 |
| 2026-11-19 | #46 建立 Swift package 與第一條 Swift 檢查（引用方向）。有三件事因此在 Python 與 Swift 各寫了一份：判斷 `retired` 區塊是否格式正確、讀 `location`、數稿件檔的行。#46 的驗證指出 Python 那邊讀稿件的函式彼此不一致（數行有 `splitlines` 與照換行切兩種，`main.tex:` 的意思 `parse_location_v16` 與 R15 相反），Swift 版第一次修正時照錯了對象 | **三件事各有一個對齊的對象**：`retired` 照驗證器的 `retired_problem`，`location` 照 `parse_location_v16`，數行照寫 `location` 的工具 `refresh-prop-locations.py` 的 `read_tex_lines`（行在 LF、CR、CRLF 結束）。`tests/PropositionsKitTests/ParityTests.swift` 直接載入這三個 Python 函式、拿同一組輸入餵兩邊比對，改其中一邊而另一邊沒跟上時會失敗；改這三個 Python 函式時同一個變更要改 `Sources/PropositionsKit/`。`\input` 樹 Swift 版原本用自己的規則讀；2026-12-24 起（#94）與 `resolve_input_tree` 照同一套規則，兩邊的測試讀同一份案例 `tests/fixtures/input-tree-cases.json`，已知的差異列在規格 `multifile-manuscript-support` |
| 2026-11-20 | #46 的 binary 發布之後，維護者決定 plugin 用 SessionStart hook 取得它（「照你的建議，先做第 1 題」）。實作時的試跑把 binary 寫進了另一個 plugin 的資料目錄：shell 環境裡留著那個 plugin 的 `CLAUDE_PLUGIN_DATA` | 〈例外〉第 1 類改成現在的寫法。hook 只寫進名稱是 `propositions` 或以 `propositions-` 開頭的資料目錄，有測試。**skill 裡不要直接信任 shell 環境的 `CLAUDE_PLUGIN_DATA`**：Bash 工具的環境沒有這個 plugin 的值，有的話是別的 plugin 的；路徑要寫在 SKILL.md 的內文裡，由 Claude Code 載入時代換 |
| 2026-11-21 | binary 0.2.0 發布後，維護者決定被 Swift 取代的四支 Python 版直接退役，看到 Python 版就引導改用 Swift 版（#69 的決定） | 加〈例外〉第 5 類「退役提示」，四支換成提示並以 2 結束，`cli.lock`、skill 與 `run-audit.sh` 換到 0.2.0；Swift 的比對測試改讀退役前錄下的輸出（`tests/fixtures/retired-python/`）。**不要把退役提示改回會做事的 Python**：要的是引導，不是兩份實作 |
| 2026-11-27 | #146 把 validator 改成只讀，`source.parts` 與 `\input` 樹不一致時改為一條計入 `--strict` 的 warning。Diagnosis 主張這只是改了既有比對的結果、不算新檢查；verify 第 1 輪的 Devil's Advocate 指出這正是第 2 類要擋的依性質相似類推 | 維護者選「記一條指名的例外」：加〈例外〉第 6 類，只涵蓋這一條。**不要因為「只是改了既有程式的結果」就認定不算新功能**：舊的比對不產生 finding、不影響結束碼，新的會 |
| 2026-12-02 | #165 把 propositions plugin 的 skill 依使用者的請求拆開，綱要的 skill 拆成 `prop-outline-draft`、`prop-outline-revise`、`prop-approve`，前提檢查併入 `prop-proofread`，狀態留給之後的 `prop-status`。〈例外〉第 4 類點名的是那個 skill 的 SKILL.md，它一刪，那 22 段指令就得換地方 | #165 提的改法：那個 SKILL.md 的本文整份搬成 `plugins/propositions/docs/skill-setup/outline-actions.md`，拿掉 frontmatter，只改開頭、「Pick the action」那張表與已退役的 skill 名稱，指令區塊逐字不動、沒有新增；新的 skill 讀這份檔，照自己那個動作的幾節做，不各抄一份指令。第 4 類改點名這份檔，16 項工作、22 段的數目與退場條件不變，〈什麼算可執行程式碼〉第 2 類跟著改。照第 4 類，改這份清單是維護者的決定：這一列記的是 #165 的提案，維護者合併 #165 時才生效。**不要把這些指令分散到各個 skill：例外第 4 類點名的是一份檔** |
| 2026-12-25 | #68 把驗證器移植成 Swift 之後，義務表的守衛讀的詞彙有了 Swift 的來源，〈例外〉第 3 類的退場條件成立 | 守衛與 `spec-example:` 標記搬到 Swift Testing，刪掉 pytest 的案例，第 3 類只留編號（#95）。**不要把後面幾類重新編號**：`outline-actions.md` 的說明、兩支 hook、測試與舊的留言都用編號指它們 |
| 2027-01-01 | #328：剩下的 Python 都有了 Swift 版，plugin 裡的 Python、pytest 與根目錄轉接層的實作一起刪除；退役前的答案錄成 `tests/fixtures/retired-python/`，測試拿它比對。沒有 binary 的平台原本靠 Python 版，現在沒有備援 | `run-cli.sh` 多了使用者自己建置的那一份（第 1 類末段），package 補到能在 Linux 建置；〈既有檔〉〈移植〉與第 2、6 類刪掉，第 5 類改成根目錄的提示。**不要為了「還沒有 binary 的平台」加回第二份實作**：要的是讓那個平台能建置同一份 |
