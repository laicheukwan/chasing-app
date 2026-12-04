# R-BERRIZ-01 — Actions 歷史日誌唯讀核查

- **任務 ID**：CHASING-BERRIZ-COMPLIANCE-A
- **父任務基線**：`research/data-sources` 251288befe3539c089db911806de8da8cb001ae9
- **決策依據**：D26 維持現況、D29 唯讀核查 Actions 歷史日誌、不發新探測
- **Repo**：`laicheukwan/chasing-app`（公開）
- **核查時間**：2026-12-04 11:01–11:37 UTC（19:01–19:37 CST）
- **核查方式**：唯讀 clone（`~/workspace/research/chasing-res-001-004/chasing-app/`，`origin/main` = `21fc59a`）＋ 未認證 GitHub REST API 查詢公開 workflow runs；未登入 gh CLI、未觸發任何 workflow 運行、未下載須認證的內容、未探測 Berriz 新端點、未修改任何正式檔案
- **時區說明**：本報告時間除特別註明外皆為 UTC；UTC = CST − 8 小時。使用者以 Mac 提交的 commit 其 git 時間戳為 +08:00，報告內已換算為 UTC；bot（chasing-bot）的提交為 +00:00。

---

## 摘要

| 項目 | 結果 |
|---|---|
| Workflow | `update-events.yml`，cron `0 * * * *`（每小時整點）＋ `workflow_dispatch`；自 2026-11-28 建立後未曾修改 |
| Runs 總數 | **29 次**（run #1–#29 連續無缺號，為該 workflow 自建立以來的完整記錄） |
| 成功 | **27 次（93.1%）** |
| 失敗 | **2 次（6.9%）**：run #4（2026-11-28）、run #13（2026-11-29），皆為手動觸發 |
| 排程觸發 | 12 次，**全部成功（100%）**；但約 151 小時區間內每小時應觸發約 151 次，實際僅 12 次（約 8%），間隔 5.4–26.4 小時且漸寬——**排程觸發稀疏是本次核查最顯著的異常**，原因 UNVERIFIED |
| 手動觸發 | 17 次，15 成功／2 失敗（88.2%） |
| 最後成功 | **run #29，2026-12-04T09:30:42Z 開始、09:30:59Z 成功**；產出提交 `21fc59a`（09:30:54Z），`data/events.json` `updatedAt` 2026-12-04T09:30:54.151Z |
| Berriz 來源 | 程式面：公告／日曆任一失敗只記 `warn` 後跳過，**不會導致 job 失敗**；數據面：`events.json`（148 筆）現僅 **1 筆** `auto-berriz-*`（日曆來源，2026-11-30 起未變）；**每來源的成功／失敗次數無法從公開資料區分，日誌須認證下載，標 UNVERIFIED** |
| 觀察到的 Berriz 錯誤 | **無**——公開可及的證據中未出現任何 Berriz 403、逾時或空回應的記錄（見 §8） |

---

## 1. Workflow 檔案核查

檔案：`.github/workflows/update-events.yml`（`main`，自合併提交 `e3ddbeb`、2026-11-28 02:20 UTC 建立後**未曾修改**，全 repo 僅此一個 workflow 檔）。

### 1.1 排程與觸發

```yaml
on:
  schedule:
    - cron: '0 * * * *' # 每小時整點
  workflow_dispatch: # 也可以在 Actions 頁面手動點一下立即跑
```

- 排程：每小時整點（UTC）觸發一次。
- 另可手動觸發（`workflow_dispatch`）。

### 1.2 步驟

| 步驟 | 內容 |
|---|---|
| 1. 檢出倉庫 | `actions/checkout@v4` |
| 2. 安裝 Node | `actions/setup-node@v4`，Node 20 |
| 3. 抓取並更新行程 | `node scripts/fetch-events.mjs`；可選 secrets：`YOUTUBE_API_KEY`、`X_BEARER_TOKEN`、`APIFY_TOKEN`、`APIFY_ACTOR_ID`、`IG_CHECK_INTERVAL_HOURS`（不填則對應來源跳過）。**Berriz 兩個來源不用 secrets。** |
| 4. 有變化才提交 | `git add data/events.json data/state.json`；有差異才 `commit -m "chore: 更新共享行程 <UTC 時間>"` 並 `git push`；無差異則不提交 |

### 1.3 「成功」的定義

- Workflow 檔內**沒有自訂的成功判定**；GitHub 的 `success` 結論即「全部步驟退出碼皆為 0」。
- 關鍵含義：**只要 `node scripts/fetch-events.mjs` 未拋出未捕獲異常，job 即成功**——即使個別來源（包括 Berriz 公告／日曆）抓取失敗，腳本也只記警告後跳過，不影響結論（見 §6.1）。
- 實務上每次成功運行都會產生提交：腳本每跑一次都會重寫 `data/events.json` 與 `data/state.json` 的 `updatedAt`，因此 `git diff` 恆不為空。證據：最近兩次提交 `fc47335` → `21fc59a` 的 `events.json` 差異**只有 `updatedAt` 一行**（無新行程），`state.json` 亦然。由此可推：**每次成功運行 ⇔ 一次 `chore: 更新共享行程` 提交**（§7 驗證此對應關係成立，唯一例外是失敗的 run #4 仍留下一筆提交）。

---

## 2. Workflow Runs 總表（29 次，完整）

來源：未認證 GitHub REST API `GET /repos/laicheukwan/chasing-app/actions/workflows/433341068/runs?per_page=50`，讀取於 2026-12-04 約 11:01 UTC；`total_count: 29`，run number #1–#29 連續，涵蓋該 workflow 自建立以來的全部運行。

| # | Run ID | 觸發 | 開始（UTC） | 結論 | Head SHA | 備註 |
|---|---|---|---|---|---|---|
| 1 | 46098122572 | workflow_dispatch | 2026-11-28T02:27:00Z | ✅ success | e3ddbeb | 首次運行 |
| 2 | 46139761655 | schedule | 2026-11-28T11:24:45Z | ✅ success | 980d946 |  |
| 3 | 46182028666 | schedule | 2026-11-28T19:36:07Z | ✅ success | 1b2d823 |  |
| 4 | 46185847795 | workflow_dispatch | 2026-11-28T20:20:08Z | ❌ **failure** | 47e6dff | 耗時 167 秒（中位數 16 秒）；仍產出提交 `d332700`，見 §5.1 |
| 5 | 46189438696 | workflow_dispatch | 2026-11-28T21:01:45Z | ✅ success | d641a0d |  |
| 6 | 46191208327 | workflow_dispatch | 2026-11-28T21:21:54Z | ✅ success | 2751db2 |  |
| 7 | 46194626390 | workflow_dispatch | 2026-11-28T22:02:40Z | ✅ success | e448f09 |  |
| 8 | 46209313902 | schedule | 2026-11-29T01:02:53Z | ✅ success | 4d1d642 |  |
| 9 | 46249602844 | schedule | 2026-11-29T09:53:28Z | ✅ success | e514a2d |  |
| 10 | 46251531100 | workflow_dispatch | 2026-11-29T10:16:49Z | ✅ success | a285711 |  |
| 11 | 46253694960 | workflow_dispatch | 2026-11-29T10:43:13Z | ✅ success | cebf7bf |  |
| 12 | 46253808800 | workflow_dispatch | 2026-11-29T10:44:42Z | ✅ success | a14e6ca | 與 #13 同 head 併發，見 §5.2 |
| 13 | 46253818549 | workflow_dispatch | 2026-11-29T10:44:49Z | ❌ **failure** | a14e6ca | 耗時 12 秒；未產出提交，見 §5.2 |
| 14 | 46295796280 | schedule | 2026-11-29T18:32:16Z | ✅ success | 0f87934 |  |
| 15 | 46332988971 | schedule | 2026-11-30T01:07:45Z | ✅ success | 6d62594 |  |
| 16 | 46406537398 | schedule | 2026-11-30T11:08:43Z | ✅ success | d17ed4b |  |
| 17 | 46453799145 | workflow_dispatch | 2026-11-30T15:44:32Z | ✅ success | 705bd0b |  |
| 18 | 46458362083 | workflow_dispatch | 2026-11-30T16:08:17Z | ✅ success | 918d5d6 | Berriz 公告來源接入後的首次運行 |
| 19 | 46482150222 | workflow_dispatch | 2026-11-30T18:14:46Z | ✅ success | b4432bb | Berriz 日曆來源接入後的首次運行 |
| 20 | 46482251946 | workflow_dispatch | 2026-11-30T18:15:18Z | ✅ success | 47a5a25 |  |
| 21 | 46483085343 | workflow_dispatch | 2026-11-30T18:19:49Z | ✅ success | fa7465d |  |
| 22 | 46551411920 | schedule | 2026-12-01T01:12:03Z | ✅ success | 8349668 |  |
| 23 | 46624336398 | workflow_dispatch | 2026-12-01T10:13:03Z | ✅ success | a6212f0 |  |
| 24 | 46627691877 | workflow_dispatch | 2026-12-01T10:33:01Z | ✅ success | 5d79f1e |  |
| 25 | 46629222440 | workflow_dispatch | 2026-12-01T10:42:15Z | ✅ success | ba2187d | **最後一次手動觸發**；此後皆為排程 |
| 26 | 46718053032 | schedule | 2026-12-01T18:43:22Z | ✅ success | ebedf6a |  |
| 27 | 46915264626 | schedule | 2026-12-02T15:29:44Z | ✅ success | c8bc2b1 |  |
| 28 | 47167527501 | schedule | 2026-12-03T17:53:24Z | ✅ success | c9a49c7 |  |
| 29 | 47307193127 | schedule | 2026-12-04T09:30:42Z | ✅ success | fc47335 | **最後一次成功**；產出提交 `21fc59a` |

> 註：Run ID 與開始時間皆直接取自 Runs API 回傳；head SHA 截取前 7 碼。

### Run #29 的 job／步驟明細（唯一取回明細的一次）

來源：`GET /repos/laicheukwan/chasing-app/actions/runs/47307193127/jobs`，2026-12-04 11:35 UTC 取回成功。

| 步驟 | 結論 | 時間（UTC） |
|---|---|---|
| Set up job | success | 09:30:47–09:30:48 |
| 檢出倉庫 | success | 09:30:48–09:30:49 |
| 安裝 Node | success | 09:30:49–09:30:53 |
| 抓取並更新行程 | success | 09:30:53–09:30:54 |
| 有變化才提交 | success | 09:30:54–09:30:55 |
| Post 安裝 Node／Post 檢出倉庫／Complete job | success | 09:30:55–09:30:56 |

Job 全程約 13 秒（run 層級 created→updated 約 17 秒）。

---

## 3. 成功率

| 切分 | 成功／總數 | 成功率 |
|---|---|---|
| 全部運行 | 27／29 | **93.1%** |
| 排程觸發（schedule） | 12／12 | **100%** |
| 手動觸發（workflow_dispatch） | 15／17 | **88.2%** |
| 失敗 | 2 次 | 皆為手動觸發，皆在 2026-11-28／29（上線初期密集測試期間）；**2026-11-30 之後零失敗** |

- 運行時間：中位數約 16 秒；最長為失敗的 run #4（167 秒），其餘皆為 12–19 秒。
- 失敗皆發生在 2026-11-30 之前；自 Berriz 來源接入（2026-11-30 16:02／17:55 UTC）以來，11 次運行（#18–#29，含 6 次排程）**全部成功**。

---

## 4. 排程觸發異常：每小時 cron，實際約 8% 時段有運行

### 4.1 已驗證事實

- Workflow 檔的 cron 為 `0 * * * *`，自 2026-11-28 建立後未改（§1.1）。
- 首次運行 #1（2026-11-28T02:27Z）至最後運行 #29（2026-12-04T09:30Z），區間約 **151.1 小時**；若每小時觸發，應有約 **151 次**排程運行，實際僅 **12 次**（約 7.9%）。
- 12 次排程運行的間隔（小時）：8.2、5.4、8.8、8.6、6.6、10.0、14.1、17.5、20.8、26.4、15.6；**間隔隨時間拉長**（11 月 28–30 日約 5–10 小時；12 月 1–4 日約 14–26 小時）。
- 排程運行的開始時間**不在整點**，例如 09:30:42、17:53:24、15:29:44、18:43:22——與 cron 設定的整點有數分鐘至數十分鐘的偏移。

### 4.2 排除掉的原因（已驗證）

- 非 workflow 檔被改過：檔自建立以來只有一次提交（`e3ddbeb`），cron 從未變動。
- 非 60 天無活動停用：repo 在此期間每天都有提交與運行。
- 非前一次運行未結束：單次運行約 16 秒，不可能卡住下一小時的觸發。

### 4.3 原因：UNVERIFIED（待確認）

- 最可能的解釋是 **GitHub 端的排程佇列延遲／跳過**（GitHub 文件載明排程運行可能延遲；高負載時可能跳過觸發），但本核查**無法從公開資料證實**，亦無法排除其他平台端因素。
- **影響評估（技術推論）**：排程稀疏意味著「每小時自動更新」實際約為「每 6–26 小時更新一次」；但由於每次成功運行都會提交（含僅更新 `updatedAt`），且 12 次排程運行全部成功，資料新鮮度取決於觸發頻率而非抓取成敗。Berriz 公告「每小時取最新 10 條」的設計假設，在此觸發頻率下實際約為每 6–26 小時取一次——公告若在間隔內被新公告洗出前 10 條，可能漏收（推論，須以日誌或 Berriz 端數據驗證）。

---

## 5. 兩次失敗分析

### 5.1 Run #4（2026-11-28T20:20:08Z → 20:22:55Z，failure，167 秒）

**已驗證事實：**

- 手動觸發，head `47e6dff`。
- 耗時 167 秒，為全部 29 次運行中最長（其餘 12–19 秒）。
- **提交 `d332700`（2026-11-28T20:20:17Z，parent 為 `47e6dff`）是在 run #4 執行期間產生的，且已在 `origin/main` 上**，其後提交 `d641a0d` 的祖先鏈包含它。也就是說：抓取步驟與提交步驟（含 `git push`）都已完成，job 卻在約 2 分 38 秒後以 failure 結束。
- Workflow 檔在該 head 上與現版相同（4 個命名步驟＋Post 清理步驟，無第 5 個步驟）。

**技術推論（未證實）：** 失敗發生在 push 成功之後，最可能落在 Post 清理步驟或 runner 回報階段，而非抓取或提交本身。但**步驟級結論無法取得**（見 §10），故列為 UNVERIFIED，不得定論。

**與 Berriz 的關係：** 無。當時 Berriz 來源尚未接入（來源 6／7 於 2026-11-30 才接入），且抓取步驟顯然已完成（有提交為證）。

### 5.2 Run #13（2026-11-29T10:44:49Z → 10:45:01Z，failure，12 秒）

**已驗證事實：**

- 手動觸發，head `a14e6ca`，耗時僅 12 秒。
- 同一 head 上 7 秒前（10:44:42Z）已啟動 run #12，成功，於 10:44:52Z 產出提交 `0f87934`（parent 為 `a14e6ca`）。
- Run #13 **未產出任何提交**；其後 `main` 上無以 run #13 為來源的提交。

**技術推論（未證實）：** 兩次手動觸發在同一 head 上併發，run #12 先推送提交，run #13 的 `git push` 因 non-fast-forward 被拒，提交步驟失敗——時間線（12 秒、零提交、與成功運行重疊 7 秒）與此吻合。但**步驟級結論無法取得**（見 §10），故列為 UNVERIFIED，不得定論。

**與 Berriz 的關係：** 無。當時 Berriz 來源尚未接入；且 12 秒的耗時與正常抓取節奏一致，失敗點更可能在提交步驟而非抓取。

### 5.3 小結

- 兩次失敗皆在 Berriz 接入前、皆為手動觸發、皆發生在上線初期密集測試期；**沒有任何證據顯示任一次失敗與 Berriz 有關**。
- 自 2026-11-30 起零失敗；自 Berriz 接入起 11 次運行全數成功。

---

## 6. Berriz 兩個來源的成功／失敗區分

### 6.1 程式面（已驗證，讀 `scripts/fetch-events.mjs`）

| 來源 | 函數 | 失敗處理 |
|---|---|---|
| 6. Berriz 公告 | `fetchBerrizNotices()`（約 L604–651） | 列表請求失敗 → `warn` 後跳過整個來源；單條詳情失敗 → `warn` 後只用標題解析；**不拋異常** |
| 7. Berriz 日曆 | `fetchBerrizCalendar()`（約 L677–725） | 單月請求失敗 → `warn` 後跳過該月、繼續下一月；**不拋異常** |
| 共通 | `fetchJson()`（L279–280） | 每次請求 20 秒逾時（`AbortSignal.timeout(20000)`）；逾時即拋錯，由各來源的 `catch` 接住 |

- 兩個來源皆為 `Promise.all` 並行抓取的一部分（L855–856），各自 `try/catch`；任一 Berriz 來源失敗**只會減少候選條目，不會使 `node scripts/fetch-events.mjs` 以非零退出碼結束**，因此**不會導致 job failure**。
- 反之亦然：job 成功**不代表** Berriz 來源成功——Berriz 可能在每次運行中靜默失敗，而 job 仍顯示 success。這是本核查最關鍵的方法學限制。

### 6.2 數據面（已驗證，讀 `origin/main` 的 `data/events.json`）

- `main` 最新（`21fc59a`）：**148 筆行程，僅 1 筆 `auto-berriz-*`**：
  - `auto-berriz-cal-6b07a23690ffb213e402bf5d`｜「THE SQUAD - Renegade (feat. IVE) RELEASE」｜日期 2026-12-02｜日曆來源。
- 歷史：
  - `92b852c`（2026-11-30T16:08:28Z，來源 6 接入後的首次運行）：出現公告來源條目 `auto-berriz-2884`（「THE SQUAD | IVE 음원 발매 기념 리스닝 파티 및 팝업스토어 운영 안내」）。
  - `47a5a25`（2026-11-30T18:14:59Z，來源 7 接入後的首次運行）：`auto-berriz-2884` 消失，改為日曆來源條目 `auto-berriz-cal-6b07a23690ffb213e402bf5d`（當時標題有筆誤「Reneagde」）——同一活動的公告版與日曆版被跨來源去重合併為一條。
  - `5d79f1e`（2026-12-01T10:13:17Z）：標題筆誤修正為「Renegade」。
  - 此後至 2026-12-04T09:30:54Z，**該條目未再變動，也未新增任何 `auto-berriz-*` 條目**。
- 合併後的 `events.json` **不保留 `sourceLabel` 欄位**，輸出端只能以 `id` 前綴區分 Berriz 條目；其餘 147 筆皆為人工檔來源。
- `data/state.json`（`21fc59a`）：`xUserId`／`xSinceId`／`igLastCheck` 皆為 `null`，`updatedAt` 2026-12-04T09:30:54.153Z——X／IG 狀態自始未寫入（與 Berriz 無關，僅作上下文記錄）。

### 6.3 每來源成功／失敗次數：UNVERIFIED

- 唯一能區分公告與日曆各自成敗的證據是 job 日誌中的 `Berriz 公告：最新 N 條公告中新增 M 條候選。`／`Berriz 日曆：新增 M 條候選。`及 `warn` 行；**job 日誌下載須認證，本核查無法取得**（見 §10）。
- 間接證據只能支持以下**技術推論**（非事實）：
  - 自 2026-11-30 以來 11 次運行全數成功，且日曆條目持續存在，說明日曆來源至少在 2026-11-30 18:14 與 2026-12-01 10:13 兩次運行中成功回傳數據（否則條目不會出現／標題不會修正）；但之後每次運行是否成功回傳、或靜默失敗後沿用舊合併結果，**無法區分**。
  - 公告來源自 2026-11-30 16:08 後再無新條目：可能原因包括（a）近 45 天內無含明確日期的新行程公告、（b）新公告皆與人工檔去重、（c）公告請求靜默失敗——三者**無法區分**。
- **不得以「job 成功」推斷「Berriz 來源成功」**；同理，不得以「僅 1 筆 Berriz 條目」推斷「Berriz 來源失敗」。

---

## 7. 輔助證據：提交歷史

- `main` 上 `chore: 更新共享行程` 提交共 **28 筆**（2026-11-28T02:27:10Z 至 2026-12-04T09:30:54Z），成功運行 27 次——差額 1 筆正是失敗的 run #4 產出的 `d332700`（§5.1）；失敗的 run #13 未產出提交。**提交歷史與運行記錄互相印證，無矛盾。**
- `data/curated-events.json`（人工檔）最近一次提交：`a6212f0`，PUBG 更新，提交時間 2026-12-01T18:11:14+08:00（= 2026-12-01T10:11:14Z）；此後人工檔未變，`events.json` 的變動僅為 `updatedAt`。
- 每次成功運行與其提交的時間差約 11–17 秒（run 開始 → 提交時間戳），與 job 內各步驟耗時一致，確認提交確由該次運行產出。
- 截至報告時間（2026-12-04T11:36:56Z，`git ls-remote origin main`），`main` 仍為 `21fc59a`——09:30 成功之後無新的成功提交；10:00 與 11:00 兩個整點時段未產生提交（是否曾觸發運行須查 Actions 頁面，UNVERIFIED）。

---

## 8. 錯誤清單

### 8.1 在公開可及證據中觀察到的錯誤

| # | 時間（UTC） | 內容 | 來源 |
|---|---|---|---|
| E-1 | 2026-11-28T20:20–20:22Z | Run #4 failure（167 秒），步驟級原因不明，見 §5.1 | Runs API（結論層級） |
| E-2 | 2026-11-29T10:44:49–10:45:01Z | Run #13 failure（12 秒），步驟級原因不明，見 §5.2 | Runs API（結論層級） |
| E-3 | 2026-11-28T02:27Z – 2026-12-04T09:30Z | 排程觸發稀疏：約 151 個每小時時段僅 12 次運行（§4） | Runs API ＋ workflow 檔 |
| — | — | **Berriz 相關錯誤（403、逾時、空回應等）：在公開可及證據中零筆** | — |

### 8.2 未觀察到、不代表不存在

- Berriz 403／逾時／空回應／解析失敗等，只會出現在 job 日誌（`warn` 行）中；日誌須認證下載，本核查無法取得，故**無法確認過去 6 天內是否發生過**。此項標 **UNVERIFIED**，不得以「零筆」解讀為「零發生」。
- 同理，X／IG／YouTube 等其他來源的靜默失敗亦無法從公開資料得知。

### 8.3 本核查自身遇到的存取錯誤（非 workflow 的錯誤）

- 未認證 GitHub REST API 限流 60 次／小時，且與本機出口 NAT 共享——核查期間多次收到 `403 API rate limit exceeded`（例如 2026-12-04T11:01Z、11:08Z、11:35–11:36Z 的請求）；重置窗口約每小時一次，但重置後仍可能因共享 IP 額度被他人耗盡而繼續 403。這是**核查工具的限制**，不是 workflow 的問題；run #29 的 jobs 明細即是在重置窗口中僥倖取回的。

---

## 9. 最後成功時間（已驗證）

- **最後成功運行**：run #29（Run ID `47307193127`），排程觸發，2026-12-04T09:30:42Z 開始，**2026-12-04T09:30:59Z 成功**（CST 2026-12-04 17:30:59）。
- **產出提交**：`21fc59a`，2026-12-04T09:30:54Z（CST 17:30:54）。
- **數據時間戳**：`data/events.json` `updatedAt` 2026-12-04T09:30:54.151Z；`data/state.json` `updatedAt` 2026-12-04T09:30:54.153Z。
- 該次運行**無新增行程**（與前一版差異僅 `updatedAt`），即最近一次「內容有變」的成功提交為 `fc47335`（2026-12-03T17:53:36Z）。
- 截至 2026-12-04T11:36:56Z（`git ls-remote`），`main` 仍為 `21fc59a`，其後無新的成功提交。

---

## 10. 限制說明

1. **未登入、不認證**：依任務限制，gh CLI 未登入；未使用任何 token。未認證 REST API 上限 60 次／小時，且與本機出口 NAT 共享，核查期間多次觸發限流。
2. **Job 步驟明細僅取回 1 次**：29 次運行中，僅 run #29 的 jobs 明細成功取回；兩次失敗運行（#4、#13）的 jobs 明細經 3 輪重試（11:08Z、11:35Z、11:35–11:36Z）皆因限流失敗，步驟級失敗原因標 **UNVERIFIED**。
3. **Job 日誌無法取得**：下載日誌須認證，依任務限制未嘗試繞過；因此 Berriz 兩來源各自的成功／失敗次數、警告訊息（403／逾時／空回應）皆標 **UNVERIFIED**。
4. **未觸發新運行、未探測 Berriz**：未手動觸發 workflow、未請求任何 Berriz 端點；所有 Berriz 相關結論來自唯讀 clone 內的程式碼與已提交的 `events.json` 歷史。
5. **Runs 列表的完整性**：API 回傳 `total_count: 29`，run number #1–#29 連續，workflow 自 2026-11-28 建立以來無缺號，可認定為完整記錄（GitHub 預設保留 90 天，遠超本區間）。
6. **時間戳注意**：使用者手動提交的 git 時間戳為 +08:00，報告內已換算為 UTC；`chore` 提交訊息內嵌的時間為 bot 的 UTC 時間，與提交時間戳一致。

---

## 11. 證據連結

- Workflow 檔：https://github.com/laicheukwan/chasing-app/blob/main/.github/workflows/update-events.yml
- Workflow runs 列表：https://github.com/laicheukwan/chasing-app/actions/workflows/433341068
- Run #29（最後成功）：https://github.com/laicheukwan/chasing-app/actions/runs/47307193127
- Run #4（失敗）：https://github.com/laicheukwan/chasing-app/actions/runs/46185847795
- Run #13（失敗）：https://github.com/laicheukwan/chasing-app/actions/runs/46253818549
- 最後成功提交 `21fc59a`：https://github.com/laicheukwan/chasing-app/commit/21fc59a255c227e25b87bcf6309c1b48e8a6d543
- Runs API（未認證可讀，留意限流）：https://api.github.com/repos/laicheukwan/chasing-app/actions/workflows/433341068/runs
- 採集器 Berriz 段落：`scripts/fetch-events.mjs` L59–66（常數）、L592–651（來源 6 公告）、L653–725（來源 7 日曆）、L279–280（20 秒逾時）
- 唯讀 clone：`~/workspace/research/chasing-res-001-004/chasing-app/`（`origin/main` = `21fc59a`，核查時已 fetch）

---

## 12. 待確認事項（UNVERIFIED）與待決策事項

### 待確認（須認證存取或 PM／使用者配合，不得由本核查自行補做）

1. **U-1**：Run #4 與 #13 的步驟級失敗原因——須登入後查看 job 步驟明細或下載日誌。
2. **U-2**：Berriz 公告與日曆兩來源各自的成功／失敗次數與警告訊息（403／逾時／空回應）——須下載 job 日誌，逐次核對 `Berriz 公告：…`／`Berriz 日曆：…`／`warn` 行。
3. **U-3**：排程觸發稀疏的原因（§4）——須確認是否為 GitHub 端排程佇列延遲／跳過，或 repo／帳號層級的其他因素；可考慮以認證帳號查看 Actions 頁面的排程記錄。
4. **U-4**：2026-12-04 10:00／11:00 UTC 兩個整點時段是否曾觸發運行——須查 Actions 頁面（本核查截至 11:37 UTC 的 `ls-remote` 僅能證明無成功提交）。

### 待決策（供父任務／PM 判斷）

1. **D-A**：排程觸發僅約 8%（§4）是否可接受？若否，是否改以其他觸發方式補強（例如增加 `workflow_dispatch` 定期手動觸發，或接受「每 6–26 小時更新一次」為實際更新頻率並修正對外說法——現行文案稱「每小時自動更新」與實測不符）。
2. **D-B**：是否授權以認證方式下載 job 日誌，以結清 U-1／U-2（涉及登入授權，不在本核查權限內）。
3. **D-C**：Berriz 來源「靜默失敗不影響 job 成功」的設計（§6.1）是否可接受？若要可觀測性，須改腳本（例如失敗時寫入 `state.json` 或使 job 失敗）——屬程式修改，須另行批准（且依 D26–D31，本輪不得修改採集器）。

---

## 附錄：事實／推論／待確認分層總表

| 類別 | 內容 |
|---|---|
| **已驗證事實** | 29 次運行、27 成功／2 失敗；排程 12／12 成功、手動 15／17 成功；最後成功 run #29（2026-12-04T09:30:59Z，提交 `21fc59a`）；cron 自建立未改；每次成功運行皆產出提交；`events.json` 148 筆、僅 1 筆 `auto-berriz-*`（日曆來源，2026-11-30 起未變）；Berriz 失敗不影響 job 結論（程式碼）；兩次失敗皆在 Berriz 接入前；自 2026-11-30 起零失敗 |
| **技術推論** | Run #13 疑為與 #12 併發推送衝突；Run #4 疑為 push 成功後的 Post／runner 階段失敗；排程稀疏疑為 GitHub 端佇列延遲／跳過；公告來源零新條目可能為無新行程公告、去重或靜默失敗三者之一 |
| **待確認（UNVERIFIED）** | U-1 兩次失敗的步驟級原因；U-2 Berriz 兩來源各自成敗與警告訊息；U-3 排程稀疏原因；U-4 12-04 10:00／11:00 時段是否觸發 |
