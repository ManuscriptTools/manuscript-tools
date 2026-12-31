## 1. 紀錄

- [x] 1.1 `cite-check` 的紀錄加上 `entry_sha256`、`paragraph_sha256`，`check` 以 `C7` 回報：照「Every entry and every citation is listed」與「The records of a check are checked」；更新 RECORDS.md 與 skill。驗證：`CiteCheckTests`、`CiteCheckPluginTests`。

## 2. 命令

- [x] 2.1 `propositions audit works`：照「The records of a citation check are read against the article」「Each cited work was found」「Support outside the paper is named」「A cited work says what the proposition takes from it」。驗證：`AuditWorksTests`、`CheckReportCommandTests`。

## 3. 義務表

- [x] 3.1 四個缺口改成三列，檢查清單、守衛與說明文件跟著改：照「A check is named only when it is implemented」「Each entry states how it is verified」「Each entry has one of four outcomes for a unit」「An article is sound only when every applicable entry passes」「A command computes the outcome of every entry」「A report counts only when it is about the article as it is」。驗證：`ObligationGuardTests`、`ObligationTableTests`、`ObligationEndToEndTests`、`CheckingSkillsTests`。
