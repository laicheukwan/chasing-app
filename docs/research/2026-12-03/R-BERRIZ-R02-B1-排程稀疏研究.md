# R-BERRIZ-R02-B1 — GitHub Actions 排程稀疏研究及免費改善方案

- **任務 ID**：CHASING-BERRIZ-R02-B（任務 B 之第 5、7 項）
- **父任務基線**：`research/data-sources` 遠端 HEAD `d3cdbd58456943f9ddc0fe7a7b69630412836acc`（協調員已核對；見 §0.1 本輪複核結果）
- **決策依據**：D71–D76（2026-12-04 APPROVED）；其中 D73 獨立立項研究免費採集可靠性改善方案，暫不修改正式程式；D76 批准採集來源資料契約及監測方案設計，Coding 另審。D11 正式契約仍凍結。
- **研究日期**：2026-12-04（UTC；CST = UTC+8）
- **研究方式**：唯讀研究。讀取工作目錄唯讀 clone `chasing-app/`（`scripts/fetch-events.mjs`、`data/events.json`、`data/state.json`、`.github/workflows/update-events.yml`）、R01 報告 `R-BERRIZ-01-actions-核查.md`，未認證 GitHub REST API 查詢公開 workflow runs，`browser.search`／`browser.open` 讀取 GitHub 官方文件與第三方免費服務公開資料。**未觸發任何 Actions 運行、未修改任何正式檔案、未探測 Berriz 新端點、未聯繫 Berriz、未登入任何帳號。**
- **Repo**：`laicheukwan/chasing-app`（公開）；workflow `update-events.yml`，cron `0 * * * *`＋`workflow_dispatch`，自 2026-11-28 建立後未曾修改。

> **標記慣例**：本文件嚴格區分三類陳述——****（本輪直接讀取的檔案、API 回傳或官方文件原文）、****（由已驗證事實作出的合理解釋，標明可證偽條件）、****（無法以本輪公開管道證實或證偽，須以認證存取或後續量測確認）。候選方案皆標明「候選方案」，未經批准不得實作。

---

## 0. 基線複核與研究範圍

### 0.1 基線複核（開工時執行）

| 項目 | 結果 |
|---|---|
| `research/data-sources` 遠端 HEAD `d3cdbd58…` | **無法以本輪公開管道獨立複核**：未認證 GitHub REST API 查詢 `laicheukwan/research-data-sources` 回傳 **403**（該 repo 存在但拒絕未認證存取，屬私人 repo 特徵；對照：不存在的 repo 名回傳 404）；本機 `gh` CLI 未登入，`git ls-remote` 亦因無認證而無法讀取。**無任何不符證據**，採信協調員已核對的基線，**不構成停止條件**。D71–D76 原文不在 `chasing-app` 的 `DECISIONS.md` 內（該檔無 D71–D76），應存於 research repo；本研究以任務書所載 D73／D76 內容為準。 |
| `chasing-app` Runs API 複核（2026-12-04 約 14:25 UTC） | `total_count` **仍為 29**，最新仍為 run #29（排程，2026-12-04T09:30:42Z 成功）。其後 10:00、11:00、12:00、13:00、14:00 UTC 五個整點時段**皆無新運行**。R01 異常 A-1 持續存在，且區間拉長後觸發率進一步降至約 7.7%（見 §1）。 |
| 唯讀 clone 狀態 | `chasing-app/` 僅供閱讀，本輪未修改其中任何檔案。 |

### 0.2 研究範圍與禁令

- 本文件只研究**觸發可靠性**（排程為何稀疏）及**免費改善方案**；不寫正式程式、不改 workflow／採集器／前端／資料庫。
- 所有方案皆為**公開免費路線**：禁止付費服務、禁止繞過平台限制（例如偽造觸發、濫用 API、規避限流）、禁止以提高呼叫頻率變相加重來源負擔而不經合規決策。
- 與 Berriz 合規的關係：任何「修好排程」的方案都會把 Berriz 兩來源的實際呼叫頻率從現況（約每日 12 次排程運行）推回設計值（每日 24 次），甚至更高；Berriz 條款對現行每小時自動抓取已有直接衝突跡象（R07-05／R08-03／R-BERRIZ-03，現行版條款生效日 2026-11-24），故**觸發頻率的任何提升都須與 Berriz 維持／限制／停用決策（D-B-01 待決）一併考慮**，不得單獨以「可靠性」為由提高 Berriz 呼叫量。見 §5.6。

---

## 1. 現況數據：排程觸發僅約 8%

### 1.1 R01 已驗證數據（2026-12-04 11:01–11:37 UTC 核查）

- Workflow 檔 cron 為 `0 * * * *`（每小時整點），自 2026-11-28 建立後未改。
- 首次運行 #1（2026-11-28T02:27Z）至最後運行 #29（2026-12-04T09:30Z），區間約 **151.1 小時**；若每小時觸發，應有約 **151 次**排程運行，實際僅 **12 次**（約 **7.9%**）。
- 12 次排程運行的間隔（小時）：8.2、5.4、8.8、8.6、6.6、10.0、14.1、17.5、20.8、26.4、15.6；**間隔隨時間拉長**（11 月 28–30 日約 5–10 小時；12 月 1–4 日約 14–26 小時）。
- 排程運行的開始時間**不在整點**，例如 09:30:42、17:53:24、15:29:44、18:43:22——與 cron 設定的整點有數分鐘至數十分鐘的偏移。亦即被觸發的運行本身也延遲了 30–53 分鐘才開始。
- 29 次 runs：27 成功／2 失敗（成功率 93.1%）；兩次失敗皆為手動觸發、皆在 Berriz 接入前（11/28、11/29）；自 11/30 起零失敗；12 次排程運行全部成功（100%）。
- 關鍵方法學限制：`fetch-events.mjs` 為 warn-and-skip 設計（見 §1.3），job 成功**不能**推斷各來源成功。

### 1.2 本輪複核新增數據

- 截至 2026-12-04 約 14:25 UTC，Runs API `total_count` 仍為 29，最新仍為 run #29（2026-12-04T09:30:42Z）。自 R01 核查後約 3 小時內無新運行。
- 以同一區間起點計，區間已拉長至約 156 小時，排程觸發率約 **12 / 156 ≈ 7.7%**。A-1 未緩解。

### 1.3 採集器現況（與觸發問題相關的部分）

讀 `scripts/fetch-events.mjs`（884 行）與 `update-events.yml`：

| 項目 | 現況 |
|---|---|
| 來源數 | 7 個：① X（付費，`$0.005`/條，`since_id` 續拉）② IVE 官網（免費，HTML 解析；註明本環境無法直接存取、結構未核實）③ Starship 官網 GraphQL（免費，已實測）④ YouTube（免費額度）⑤ Instagram（付費，Apify，每 2 小時查一次最新 12 條）⑥ Berriz 公告（免費免登入，只取最新 10 條）⑦ Berriz 日曆（免費免登入，每月取當月＋下月，KST 換算） |
| 失敗策略 | 各來源獨立 `try/catch`＋`Promise.allSettled` 並行；任一來源失敗只記 `warn` 後跳過，**不拋異常**；`main().catch` 最後防線亦 `process.exit(0)`。即**任何來源失敗都不會使 job 失敗**。 |
| Berriz 公告窗口 | 只取最新 10 條（每頁固定 10 條，`size` 參數無效，`cursor` 直接 GET 時被忽略）。觸發間隔拉長時，若間隔內新公告超過 10 條，舊公告會被洗出窗口而漏收。 |
| 單次運行耗時 | 成功運行中位數約 16 秒（R01：12–19 秒，唯 run #4 達 167 秒）。 |
| 提交行為 | 每次成功運行都會重寫 `events.json`／`state.json` 的 `updatedAt`，故 `git diff` 恆不為空、每次成功運行 ⇔ 一次 `chore: 更新共享行程` 提交（R01 §7 驗證成立）。 |
| 對外說法 | 採集器 `source` 欄位與 workflow 註解皆稱「每小時自動更新」；網站亦以此對外宣傳。與實測（約每 6–26 小時一次）**不符**。 |

---

## 2. GitHub 官方說法：排程是 best-effort，不是承諾

本節全部引文皆為本輪 `browser.open` 直接讀取 GitHub 官方文件（抓取時間 2026-12-04 14:21 UTC），逐字引用，附連結與出處位置。

### 2.1 核心條文：延遲與丟棄

來源：[Events that trigger workflows — `schedule` section](https://docs.github.com/actions/using-workflows/events-that-trigger-workflows)（GitHub Docs，2026-12-04 14:21 UTC 讀取）：

> "The `schedule` event can be delayed during periods of high loads of GitHub Actions workflow runs. High load times include the start of every hour. If the load is sufficiently high enough, some queued jobs may be dropped. To decrease the chance of delay, schedule your workflow to run at a different time of the hour."

中文轉述（研究員翻譯，非官方譯文）：排程事件在 GitHub Actions 工作流程運行高負載期間可能延遲；高負載時段包括每小時開始時；若負載足夠高，部分已排隊的工作可能被丟棄。為降低延遲機率，應將工作流程排程在一小時內的其他時間運行。

同一表述亦出現於官方疑難排解頁 [Troubleshooting workflows](https://docs.github.com/en/actions/how-tos/troubleshoot-workflows)（2026-12-04 讀取）：

> "Scheduled events can be delayed during periods of high loads of GitHub Actions workflow runs. High load times include the start of every hour. If the load is sufficiently high enough, some queued jobs may be dropped. To decrease the chance of delay, schedule your workflow to run at a different time of the hour."

**官方說法要點提煉**：

1. **無準時保證**：官方只說「可能延遲」，**未公布延遲上限**，亦未承諾任何 SLA。
2. **丟棄是明文行為**：負載夠高時，已排隊的排程工作「可能被丟棄」；被丟棄的運行**不會產生失敗記錄、不會重試、不會通知**——下一次運行就是下一個排程時段。從外部只能看到「某時段沒有運行」，無法區分「被丟棄」與「從未排入佇列」。
3. **整點是最擁擠時段**：官方明確點名「每小時開始時」為高負載時段。本專案 cron 恰為 `0 * * * *`（每小時整點），正落在官方指明的最差時段。
4. **官方唯一建議的緩解**：改到一小時內的其他時間（例如第 7、17、37 分鐘）。官方**沒有**提供其他提高排程可靠性的開關或保證。

### 2.2 其他相關官方規則（逐項核對是否適用本專案）

| 官方規則 | 原文要點（2026-12-04 讀取） | 對本專案的適用性 |
|---|---|---|
| 最短間隔 5 分鐘 | "The shortest interval you can run scheduled workflows is once every 5 minutes."（同頁 `schedule` 節） | 本專案為每小時一次，遠高於下限；**不是**觸發稀疏的原因。提高頻率至 5 分鐘在技術上允許，但無助於可靠性且會加重來源負擔（見 §5.6），不建議。 |
| 僅在預設分支運行 | "This event will only trigger a workflow run if the workflow file exists on the default branch."／"Scheduled workflows will only run on the default branch."（同頁） | workflow 檔在 `main`（預設分支）上，自建立未動；**已排除**。 |
| 60 天無活動自動停用 | "In a public repository, scheduled workflows are automatically disabled when no repository activity has occurred in 60 days."（同頁） | R01 已排除：repo 在此期間每天都有提交與運行；**已排除**。 |
| 排程以 UTC 運行，可設時區 | "By default, scheduled workflows run in UTC. You can optionally specify a timezone…"（同頁；自 2026-03-19 起支援 `timezone` 鍵） | 本專案未設時區，即 UTC 整點；時區設定不影響觸發率，只影響觸發時刻的表述。 |
| Actor 帳號狀態（疑難排解頁） | "A scheduled (`cron`) workflow can stop running even though it is still enabled and manual or `workflow_dispatch` runs still work. This can happen when the workflow's associated `actor` account is suspended, deleted, or deprovisioned. To restart it, a user with `write` access to the repository can commit a change to the `cron` schedule."（Troubleshooting 頁） | 該機制導致的是**完全停止**，而非稀疏；本專案排程仍偶爾觸發，故作為唯一原因**基本排除**。但未經認證存取無法查看 workflow 的 `actor`／`state`，列為 UNVERIFIED 殘留項（見 §4.4）。 |
| 多個排程項目 | "A single workflow can be triggered by multiple `schedule` events."（同頁） | 允許在同一 workflow 內設多個不同分鐘的 cron 作為備援，是方案 A 的法源依據。 |
| `workflow_dispatch` 可經 API 觸發 | `POST /repos/{owner}/{repo}/actions/workflows/{workflow_id}/dispatches`，body 須含 `ref`；OAuth／classic PAT 須 `repo` scope，GitHub App 須 `actions:write` 權限（[REST API endpoints for workflows](https://docs.github.com/api/article/body?pathname=/en/rest/actions/workflows)，2026-12-04 讀取） | 是方案 B／C 的法源依據。注意：dispatch 是 API 呼叫而非排程佇列，不受 §2.1 的排程延遲／丟棄條文約束。 |

### 2.3 免費帳戶限制：分鐘配額與並行數**不是**原因

查閱 GitHub 計費與限制文件（經第三方整理頁交叉核對，原始出處為 GitHub Docs billing／limits 頁；本輪未逐頁重讀官方計費頁，數字以多方一致的公開資料為準，啟用前須重核——見 §8 限制）：

| 限制 | 數值 | 對本專案的影響 |
|---|---|---|
| 公開 repo 的標準 runner 分鐘費 | **免費且無上限**（"GitHub Actions usage is free for standard GitHub-hosted runners in public repositories"）。免費帳戶的每月額度（現為每月 $12 等值用量，私人 repo 才計）**不適用於公開 repo**。 | 分鐘配額**不是**觸發稀疏的原因。本專案每月實際用量：約 29 次運行 × 約 1 分鐘計費 ≈ 30 分鐘，即使計費亦遠低於額度。 |
| 並行 job 數（GitHub Free） | 20 個並行 job（標準 runner）；macOS 5 個。 | 本專案同一時間最多 1 個 job，耗時約 16 秒；並行上限**不是**原因。 |
| Job 逾時 | GitHub-hosted runner 單 job 最長 6 小時；workflow run 最長 35 天。 | 單次運行約 16 秒，遠低於上限；**不是**原因。 |
| 觸發事件速率 | 每 repo 每 10 秒 1,500 個觸發事件；每 10 秒 500 個排隊運行。 | 每小時 1 次觸發，遠低於上限；**不是**原因。 |
| Artifact／日誌保留 | 公開 repo 預設 90 天，可設 1–90 天。 | 與觸發無關；但影響監測設計（見 B2 文件 §6）：90 天後日誌消失，故來源級監測不能只依賴 Actions 日誌。 |
| `GITHUB_TOKEN` API 速率 | 每 repo 每小時 1,000 次請求。 | 與觸發無關；workflow 內未呼叫 GitHub API。 |

**小結**：免費帳戶的任何計費或配額限制，都無法解釋 8% 的觸發率。問題不在「免費額度用完」，而在 §2.1 的 best-effort 排程機制本身。

### 2.4 第三方獨立量測（佐證，非官方說法）

- Hyperping（2026-10-08 量測，2026-10 月數據）：4 個公開 repo 的每 15 分鐘 cron，7 天內僅 **64%** 時段有運行，中位數延遲 7.4 分鐘，最長間隔 137 分鐘；2026-10-04 約 05:00–14:30 UTC 四個 repo 同步降至約每 2 小時一次，指向 GitHub 平台端因素。來源：<https://hyperping.com/blog/how-to-monitor-github-actions-scheduled-workflows>（2026-12-04 讀取）。
- GitHub Community 討論 #212195（2026 年）：某每 30 分鐘 cron 在 62 個預期時段僅 4 次運行；回覆者指出此屬官方文件所述 best-effort 範圍，無 SLA。來源：<https://github.com/orgs/community/discussions/212195>（2026-12-04 讀取）。

第三方量測證實「排程丟棄」是平台普遍現象，非本專案獨有；但本專案 8% 的觸發率遠低於 Hyperping 量測的 64%（不同 cron 間隔，不可直接比較），屬於**異常偏低**，見 §4.4。

---

## 3. 為何是 8%：已驗證解釋與推論的分野

### 3.1 可直接歸因於官方說法的部分

| 觀察 | 官方說法的對應 | 歸因等級 |
|---|---|---|
| cron 在整點（`0 * * * *`） | 官方點名「每小時開始時」為高負載時段，並建議改到一小時內其他時間 | **直接吻合**：本專案落在官方指明的最差時段 |
| 運行開始時間比整點晚 30–53 分鐘 | 官方稱排程「可能延遲」，未設上限 | **直接吻合**：延遲本身是官方明文行為 |
| 大量時段完全沒有運行，且無失敗記錄、無通知、無重試 | 官方稱負載夠高時「部分已排隊的工作可能被丟棄」；被丟棄的運行不產生任何記錄 | **直接吻合**：丟棄無痕是官方機制的定義特徵 |
| 12 次排程運行全部成功、單次僅約 16 秒 | 只要運行被建立，runner 執行本身正常 | **直接吻合**：問題在「觸發／排入佇列」階段，不在執行階段 |
| 免費分鐘配額、並行數、60 天停用、分支、逾時皆不適用 | 見 §2.2／§2.3 逐項排除 | **已排除**，非原因 |

### 3.2 間隔「漸寬」的模式

R01 數據：11 月 28–30 日間隔約 5–10 小時；12 月 1–4 日約 14–26 小時，呈拉長趨勢。

- GitHub 官方文件**沒有**任何關於「排程觸發率隨時間遞減」「新 repo 優先級」「頻繁排程降級」的條文；亦無公開的逐 repo 排程配額或節流政策。
- 可能的解釋（皆 UNVERIFIED，僅列舉不採信）：
1. 平台整體負載在 12 月初上升（例如年底流量、其他大型活動），使丟棄率同步上升；
2. 排程佇列的某種未公開公平性／降級機制；
3. 純隨機波動：12 次樣本太小，5–10 小時與 14–26 小時兩組的差異未必具統計顯著性。
- **不得**以「間隔漸寬」推斷平台對本 repo 有針對性節流；無證據支持該說法，且與「仍偶爾觸發」的事實不完全相容。

### 3.3 一個常被誤解的點：不是「cron 沒跑」，是「run 沒被建立」

GitHub 的排程不是 repo 內的 cron daemon，而是平台端收到觸發請求後建立 run。R01 以 Runs API 看到的 29 次是「已被建立的 runs」；被丟棄的時段**從未成為 run**，故無結論、無日誌、無通知。這也是為何「成功率 93.1%」與「觸發率 8%」可以並存：前者是「已建立的 runs 中成功的比例」，後者是「預期時段中有 run 被建立的比例」——兩者量的是不同分母。任何只看 Actions 頁面成功率的判斷都會高估系統健康度；正確的健康指標須以「預期時段」為分母（見 §7 驗收標準與 B2 文件）。

### 3.4 判定總表：已驗證／推論／UNVERIFIED

| # | 主張 | 等級 | 證據／備註 |
|---|---|---|---|
| V-1 | 排程觸發率約 8%（12/151，現約 7.7%） | | R01 Runs API＋本輪複核（total 29 不變） |
| V-2 | 排程延遲與丟棄是 GitHub 官方明文行為，整點是最差時段 | | §2.1 官方引文 |
| V-3 | 分鐘配額、並行數、60 天停用、分支、逾時皆非原因 | | §2.2／§2.3 逐項排除 |
| V-4 | 對外「每小時自動更新」與實測不符 | | 採集器 `source` 欄位文案 vs 實測間隔 |
| I-1 | 稀疏的主因是整點排程在高負載佇列中被延遲／丟棄 | | 與全部觀察吻合，且無其他已驗證原因；可證偽條件：改離整點後觸發率顯著回升 |
| I-2 | Actor 帳號停用／刪除不是主因（否則應完全停止而非稀疏） | | 官方疑難排解頁稱該機制導致「停止運行」；本專案仍偶爾觸發 |
| I-3 | 單次運行本身健康（16 秒、排程 100% 成功），瓶頸只在觸發階段 | | 12 次排程全成功；失敗皆為手動觸發且與 Berriz 無關 |
| I-4 | Berriz 公告「最新 10 條」窗口在長間隔下有漏收風險 | | 窗口固定 10 條（採集器註解）；須以日誌或 Berriz 端數據驗證，見 B2 監測設計 |
| U-1 | 間隔漸寬的根本原因 | | 官方無相關條文；三種假設見 §3.2，皆無證據 |
| U-2 | 被丟棄的時段是「排入佇列後被丟」還是「從未排入」 | | 平台內部行為，外部無法區分；兩者在官方文件上無區別對待 |
| U-3 | workflow 的 `actor`／`state` 是否正常 | | 須認證存取 Actions 設定頁或 `gh workflow view`；本輪未登入，未查 |
| U-4 | 2026-12-04 10:00／11:00／12:00／13:00／14:00 UTC 時段是否曾建立 run 後被刪除 | | Runs API 顯示 total 29 不變；run 不會被自動刪除，但未認證 API 有共享 IP 限流（R01 §8.3），以多次查詢一致為準 |

---

## 4. 現況影響評估

1. **資料新鮮度**：實際更新頻率約每 6–26 小時一次，而非每小時。`events.json` 的 `updatedAt` 只反映「上次成功運行的時間」，不能反映「來源最後一次成功回傳的時間」（見 B2 文件：須區分 run 新鮮度與來源新鮮度）。
2. **Berriz 公告漏收風險**：公告來源設計假設是「每小時取最新 10 條」；實際約每 6–26 小時取一次。若間隔內新公告超過 10 條，舊公告被洗出窗口即永久漏收（除非人工檔補上）。現況下 2026-11-30 後 Berriz 公告零新增條目，三種可能（無新行程公告／皆與人工檔去重／靜默失敗）無法區分（R01 §6.3）；觸發稀疏使第一種與第三種更難區分。
3. **Berriz 日曆相對安全**：日曆每月取當月＋下月，是「全量快照」而非「最新 N 條窗口」，漏收風險低；觸發稀疏主要影響日曆新條目的**發現延遲**，而非遺失。
4. **X／IG 的狀態續拉**：`state.json` 的 `xSinceId`／`igLastCheck` 設計為跨運行續拉；觸發稀疏不造成遺失（下次運行會從上次位置繼續），只造成延遲。但 R01 發現 `state.json` 兩欄位皆為 `null`（自始未寫入），此為獨立問題，與觸發無關。
5. **使用者信任**：對外「每小時自動更新」與實測不符，是**已驗證的文案失實**，無論技術方案如何，都應先修正為誠實表述（方案 D）。

---

## 5. 免費改善方案比較（候選方案，未批准）

比較基準：以現況（cron `0 * * * *`，觸發率約 8%，最大間隔 26.4 小時）為對照組。所有方案皆為公開免費路線；**禁止付費服務、禁止繞過平台限制**。各方案對 Berriz 呼叫量的影響以「每日 Berriz 兩來源請求次數」估算（現況實際約每日 12 次運行 × 每次公告 1＋詳情 ≤10、日曆 2 ＝ 約 12–150 次請求／日；設計值每日 24 次運行）。

### 5.1 方案 A：移離整點＋多重 cron 備援＋併發保護（零新依賴）

- **做法（設計草案，Coding 另審）**：將 cron 從 `0 * * * *` 改為一小時內非整點分鐘，例如 `7 * * * *`；可選在同一 workflow 內加第二個錯峰 cron（如 `37 * * * *`，即每小時兩次、錯開 30 分鐘，作為備援而非加倍頻率——或維持每小時一次、只換分鐘）；加入 `concurrency: group: update-events / cancel-in-progress: false`，防止 R01 run #12／#13 式的併發推送衝突；保留 `workflow_dispatch` 作手動補跑。
- **法源**：官方建議「schedule your workflow to run at a different time of the hour」（§2.1）；同一 workflow 可設多個 `schedule` 事件（§2.2）。
- **可靠性**：可降低延遲與丟棄機率，但**不能保證**——排程仍是 best-effort，官方未承諾任何觸發率。第三方經驗（Hyperping、Community 討論）一致認為「換分鐘有幫助，但不可靠性仍在」。預期觸發率由約 8% 提升至「高於現況但不可預測」的區間，**不得以數字承諾**。
- **延遲**：被觸發的運行仍可能延遲數十分鐘；未被觸發的時段仍無補償。
- **配額**：零新增成本。公開 repo 標準 runner 免費無上限；每小時 1–2 次運行、每次約 1 分鐘計費，用量可忽略。
- **維護成本**：最低——只改 workflow 兩行＋一行 `concurrency`；無新帳號、無新憑證、無新服務。
- **合規性（Berriz 影響）**：若觸發率回升，Berriz 實際呼叫量會從現況每日約 12 次運行回升至設計值每日 24 次；**單次請求量不變，總量約翻倍**。此增量須與 D-B-01（Berriz 維持／限制／停用）一併決策；若 D-B-01 決定限制或停用 Berriz，本方案仍適用於其餘 5 個來源。
- **風險**：改善幅度不可預測；若觸發率未回升，須升級至方案 B（見 §7 驗收標準的升級條件）。

### 5.2 方案 B：外部免費 cron 服務觸發 `workflow_dispatch`（cron-job.org）

- **做法（設計草案，Coding 另審）**：在 cron-job.org（免費、捐款維持、無付費層級）建立每小時一個 job，以 `POST https://api.github.com/repos/laicheukwan/chasing-app/actions/workflows/update-events.yml/dispatches`、body `{"ref":"main"}` 觸發；認證用細粒度 PAT（僅 `Actions: write`、僅限 `chasing-app` 單一 repo），以自訂 header 傳遞。保留 GitHub 原生 cron 作為備援（須注意重複觸發的冪等性：本採集器重跑是安全的——重跑只會重寫同一份 `events.json`；併發推送衝突須以方案 A 的 `concurrency` 保護）。
- **法源**：`workflow_dispatch` REST API（§2.2）；cron-job.org 公開免費條款（見 §5.5 資料表）。
- **可靠性**：dispatch 是 API 呼叫，不走排程佇列，不受 §2.1 的排程丟棄條文約束；GitHub 接受 dispatch 後回 204 並排隊執行（第三方實測：dispatch 啟動時間接近 push 事件）。但可靠性轉移至 cron-job.org：該服務**不保證準時**（FAQ 明言高峰可能延遲、常失敗或長耗時的 job 會被刻意延後），且 25 次連續失敗會自動停用 job。整體可靠性為「兩個 best-effort 系統串聯」，**高於純排程，但仍無 SLA**。
- **延遲**：正常情況下 dispatch 後數十秒至數分鐘內啟動；cron-job.org 自身延遲未公開量化。
- **配額**：cron-job.org 免費無 job 數上限（fair use）、每 job 最快每分鐘一次、每次執行 30 秒逾時（dispatch 回 204 極快，足夠）、回應只讀前 64 KB、執行記錄僅保留最近 50 次／2 天、REST API 預設每日 100 次（僅管理 job 時計，與觸發無關）。GitHub 端：dispatch 呼叫計入 REST API 速率（認證後每小時 5,000 次），每日 24 次可忽略。
- **維護成本**：低–中。須維護一個第三方帳號＋一枚 PAT；PAT 須定期輪換、須設定僅最小權限；cron-job.org 帳號若長期不用或服務政策改變，須有人跟進。
- **憑證風險（本方案最大缺點）**：PAT 具備 repo 的 Actions 寫入權，託管於第三方服務。若 PAT 外洩，攻擊者可觸發任意 workflow 運行（本 repo 僅一個 workflow，且 workflow 內容受控，風險上限為「濫用免費 runner 額度」與「推送垃圾提交」——仍須嚴肅對待）。**緩解**：細粒度 PAT、單一 repo、最小權限、定期輪換、監測 dispatch 來源（B2 監測須記錄觸發事件 `workflow_dispatch` 與 schedule 的區分）。PAT 的建立與託管方式須在 Coding 審查時單獨決策；**本研究不建議將 PAT 明文寫入任何文件**。
- **合規性（Berriz 影響）**：與方案 A 相同——實際運行頻率回升至設計值，Berriz 每日請求量約翻倍；須與 D-B-01 一併決策。另注意：外部服務呼叫 GitHub API 不直接接觸 Berriz，對 Berriz 條款無新增觸及面；Berriz 呼叫仍由 GitHub runner 發出，量與頻率不變於設計值。
- **單點故障**：cron-job.org 服務中斷 → 觸發中斷（但原生 cron 備援仍在，降級為現況）。

### 5.3 方案 C：Cloudflare Workers 免費 Cron Trigger 觸發 `workflow_dispatch`

- **做法（設計草案，Coding 另審）**：以 Cloudflare Workers 免費方案建立一個 Worker，設一個 Cron Trigger（每小時），在 `scheduled()` 內先讀取公開的 Runs API（或監測檔，見 B2）判斷上次成功運行時間——若已超過閾值（如 3 小時無成功運行）才呼叫 dispatch API，否則跳過（「智慧觸發」：只補漏，不加倍）。PAT 以 Worker Secret 存放。
- **法源**：Cloudflare Workers Cron Triggers（免費方案每帳戶 5 個）；dispatch API 同方案 B。
- **可靠性**：Cloudflare Cron Trigger 同為 best-effort（官方文件未承諾準時性，第三方量測有輕微漂移），但 Worker 可程式化：能實作「檢查後再觸發」「退避」「只補漏」等邏輯，是三個方案中**唯一能主動偵測缺口並補救**的。整體可靠性取決於 Cloudflare Cron＋dispatch 兩環。
- **延遲**：同方案 B，另加 Worker 執行時間（毫秒級，dispatch 呼叫本身為一次 fetch）。
- **配額**：Workers 免費方案每日 100,000 次請求（全帳戶共用，每日 UTC 00:00 重置，超量回 Error 1027）；每帳戶 5 個 Cron Trigger；每次 Cron 呼叫 CPU 上限 10 ms（I/O 等待不計，dispatch 一次 fetch 足夠）、wall time 15 分鐘；Workers 日誌僅保留 3 天（免費方案）。本用途每日約 24 次呼叫，配額綽綽有餘；但 **5 個 Cron Trigger 是全帳戶上限**，若使用者日後在同一 Cloudflare 帳戶另有專案須共用此額度。
- **維護成本**：中–高。須維護 Worker 程式碼、部署（Wrangler）、Secret 輪換、Cloudflare 帳號；是三個方案中唯一需要「寫程式並持續維護」的觸發層。須有人懂 Cloudflare 才能除錯。
- **憑證風險**：PAT 存於 Cloudflare Secret（加密存放，較 cron-job.org 的自訂 header 託管更規範），但仍是一枚具 repo 寫入權的 token 託管於第三方；緩解同方案 B（最小權限、輪換、監測）。
- **合規性（Berriz 影響）**：與方案 A／B 相同；「只補漏」設計可使 Berriz 實際呼叫量**不超過設計值**（每日 24 次運行），甚至在原生排程正常時零額外呼叫，是三方案中對來源負擔最節制的一個。
- **單點故障**：Cloudflare 帳號／Worker 故障 → 智慧補觸發失效（原生 cron 備援仍在）。

### 5.4 方案 D：降低頻率並誠實標示（零新依賴、立即可以做）

- **做法（設計草案，Coding 另審）**：將 cron 改為每 6 小時一次（例如 `7 0,6,12,18 * * *`，避開整點），並同步修正對外文案：採集器 `source` 欄位、網站說明、README，一律改為誠實表述（例如「每 6 小時自動更新，上次更新時間以頁面時間戳為準」）；同時在網站顯示 `updatedAt` 與各來源新鮮度（見 B2 文件）。
- **可靠性**：不提高觸發率，但**降低期望與現實的落差**：每 6 小時 4 個時段中即使丟棄一半，每日仍有約 2 次成功運行；最大間隔的期望值下降（時段越少，單次丟棄的絕對影響越大，但「每日至少一次成功」的機率反而上升——須以實測驗證，不得承諾數字）。
- **延遲**：接受「新行程最遲約 6–12 小時才上站」為正式服務水準；對 IVE 行程（多數提前數日公布）影響有限，對「今日臨時公布」的行程影響較大。
- **配額**：零新增成本；用量更低。
- **維護成本**：最低——只改 cron 一行＋文案數行；無新帳號、無新憑證。
- **合規性（Berriz 影響）**：**唯一能降低 Berriz 呼叫量的方案**（每日運行 4 次，Berriz 請求量降至設計值的約 1/6、現況實際值的約 1/3），對 Berriz 條款衝突跡象最友善；與 D-B-01 的「限制」方向一致。
- **風險／代價**：**Berriz 公告漏收風險上升**：窗口固定最新 10 條，間隔拉長至 6 小時，若 6 小時內新公告超過 10 條，舊公告被洗出即漏收（現況間隔已達 26 小時，此風險已存在；方案 D 是「承認並管理」而非「消除」）。緩解須另行設計（例如公告來源改取多頁——但 `cursor` 直接 GET 時被忽略，見採集器註解；或以人工檔補漏），列為 Coding 審查待決策事項。另：降低頻率是「接受現實」而非「修復問題」，若日後用戶期望提高，須再升級至方案 A／B。

### 5.5 方案 E（備選）：以 InstaBox／使用者自有機器作外部觸發器

- **做法（設計草案）**：在本機 InstaBox（本研究運行的持久 Linux 環境）或使用者 Mac 上設系統 cron，每小時呼叫 dispatch API。PAT 存於本機。
- **評估**：**不推薦為主方案**。InstaBox 為共用開發 VM，非專職排程器（重啟、維護、網路波動皆會中斷觸發）；PAT 存於共用 VM 的憑證風險高於方案 B／C 的專用託管；且把「網站基礎設施」綁定在一台開發機上，違反「GitHub 為唯一權威來源」的開發規則精神。僅在方案 B／C 皆不可行時作為臨時備援考慮，且須另行決策 PAT 存放與機器責任歸屬。
- **明確拒絕的路線**：任何付費觸發／監測服務；任何試圖繞過 GitHub 排程限制的手段（例如以大量 API 呼叫偽造觸發、濫用 `repository_dispatch` 規避速率限制）；將 cron 加密至 5 分鐘間隔以「刷出」觸發率（技術上允許，但會使 Berriz 等來源呼叫量暴增 12 倍，且仍是 best-effort，弊大於利）。

### 5.6 比較總表

| 維度 | 現況 | A：移離整點＋備援 | B：cron-job.org＋dispatch | C：Cloudflare Worker＋dispatch | D：降頻＋誠實標示 |
|---|---|---|---|---|---|
| 觸發率（預期） | 約 8% | 高於現況，不可預測 | 高於 A，仍無 SLA | 高於 A（可補漏），仍無 SLA | 不適用（期望值下調） |
| 延遲 | 30–53 分鐘（被觸發者）；未觸發者無限期 | 改善，未知幅度 | dispatch 後數十秒–數分鐘 | 同 B | 接受 6–12 小時 |
| 配額／成本 | $0 | $0，零新增 | $0；cron-job.org 免費無上限、30 秒逾時；GitHub API 24 次／日 | $0；Workers 每日 10 萬次請求、每帳戶 5 個 Cron Trigger、10 ms CPU | $0，用量更低 |
| 維護成本 | — | 最低（改 2 行） | 低–中（帳號＋PAT 輪換） | 中–高（程式碼＋部署＋Secret） | 最低（改 cron＋文案） |
| 新憑證／新帳號 | — | 無 | 有（PAT＋cron-job.org 帳號） | 有（PAT＋Cloudflare 帳號） | 無 |
| 單點故障 | GitHub 排程 | GitHub 排程 | cron-job.org | Cloudflare | GitHub 排程 |
| Berriz 每日請求量 | 實際約 12 次運行 | 回升至設計值 24 次 | 回升至設計值 24 次 | ≤設計值 24 次（只補漏） | 降至 4 次運行 |
| Berriz 條款相容性 | 已有衝突跡象（R07-05） | 須與 D-B-01 一併決策 | 同 A | 同 A（最節制） | 最友善（與「限制」方向一致） |
| 可否獨立上線 | — | 可 | 須先決策 PAT 託管 | 須先決策 PAT 託管＋維護責任 | 可（但須先決策公告漏收緩解） |
| 失敗時的可觀測性 | 無（丟棄無痕） | 仍無（須 B2 監測） | cron-job.org 有 50 次／2 天記錄 | Workers 日誌 3 天 | 仍無（須 B2 監測） |

### 5.7 第三方免費服務資料核對表（本輪讀取）

| 服務 | 免費方案要點 | 來源與讀取時間 |
|---|---|---|
| cron-job.org | 完全免費、捐款維持、無付費層級；job 數無上限（fair use）；每 job 最快每分鐘一次；每次執行 30 秒逾時；回應只讀前 64 KB；執行記錄最近 50 次／2 天；連續失敗 25 次自動停用；不保證準時；REST API 預設每日 100 次 | <https://cron-job.org> 經第三方整理頁交叉核對（cronit.app、merginit.com、volksdroid.app），2026-12-04 讀取；**啟用前須重核官方 FAQ** |
| Cloudflare Workers（免費） | 每日 100,000 次請求（全帳戶共用，UTC 00:00 重置，超量 Error 1027）；每帳戶 5 個 Cron Trigger；每次 Cron 呼叫 CPU 10 ms、wall time 15 分鐘；日誌保留 3 天；無 SLA | Cloudflare 官方 limits／pricing 頁經第三方整理頁交叉核對（stacksfree.com、volksdroid.app、devshot.co），2026-12-04 讀取；**啟用前須重核官方頁面** |
| UptimeRobot（免費，僅監測用） | 50 個 monitor、每 5 分鐘檢查、含 heartbeat monitor（job 完成後主動 ping，逾時未到即告警）；免費方案 5 個整合、1 個基本狀態頁 | <https://uptimerobot.com/pricing/>，2026-12-04 讀取；用途為 B2 的 dead-man's switch，非觸發方案 |
| GitHub `workflow_dispatch` API | `POST /repos/{owner}/{repo}/actions/workflows/{workflow_id}/dispatches`；須 `ref`；classic PAT 須 `repo` scope、GitHub App 須 `actions:write`；回 204（或 200 含 run 詳情，若 `return_run_details=true`） | GitHub Docs REST API（見 §2.2 連結），2026-12-04 讀取 |

---

## 6. 推薦方案（候選方案，須批准後才實作）

### 6.1 推薦：主方案 A＋D 並行，備選 B，長期備選 C

**第一階段（立即，零成本、零新憑證、零合規增量風險）——方案 A＋D 並行**：

1. 將 cron 從 `0 * * * *` 移至非整點分鐘（例如 `7 * * * *`），並加入 `concurrency` 保護（`cancel-in-progress: false`，防 R01 run #12／#13 式併發推送衝突）。
2. 同步修正全部對外文案為誠實表述：採集器 `source` 欄位、網站說明、README 的「每小時自動更新」改為與實測相符的表述（例如「約每數小時自動更新，上次更新：〈時間戳〉」），並在網站顯示 `updatedAt`。
3. 同步上線 B2 監測契約（來源級監測檔＋觸發率量測），使改善效果**可量測**，否則第一階段的成敗無從判斷。

**理由**：A＋D 是唯一「不引入新帳號、新憑證、新服務、不增加 Berriz 呼叫量期望值（D 抵銷 A 的回升）、不須 PAT 決策」的第一步；即使 A 的改善幅度不如預期，D 至少修復了已驗證的文案失實，B2 至少讓問題可觀測。兩者皆為後續升級的必要前置（B／C 也需要 B2 的量測與 `concurrency` 保護）。

**第二階段（條件觸發）——方案 B**：若第一階段上線後 14 天觀察期未達 §7 驗收標準（觸發率或最大間隔未達標），啟動方案 B（cron-job.org＋dispatch，原生 cron 保留作備援）。啟動前須先完成 Coding 審查待決策事項（§7.3），特別是 PAT 託管與 Berriz 頻率影響（須與 D-B-01 一併決策）。

**長期備選——方案 C**：若方案 B 的準時性或可觀測性不足，或使用者日後已有 Cloudflare 帳戶與維護能力，再評估方案 C 的「智慧補觸發」。不建議作為首次外部觸發方案（維護成本最高）。

**不推薦單獨採用 D**：降頻而不修觸發，是接受而非改善；僅在 D-B-01 決定「限制 Berriz」且用戶接受 6–12 小時更新頻率時，才考慮以 D 為長期服務水準。

### 6.2 殘留風險

| # | 風險 | 說明與緩解 |
|---|---|---|
| R-1 | 方案 A 改善幅度不可預測，可能完全無效 | 官方未承諾任何觸發率；以 14 天觀察期＋升級條件管理（§7），不以 A 為終點 |
| R-2 | 任何觸發率回升都會使 Berriz 實際呼叫量回升至設計值（每日 24 次運行） | 須與 D-B-01 一併決策；若 D-B-01 決定停用 Berriz，觸發方案仍適用其餘來源，但 Berriz 監測欄位須標 `disabled` 而非 `failed`（見 B2） |
| R-3 | 方案 B／C 引入 PAT 外洩風險 | 最小權限細粒度 PAT、定期輪換、監測 dispatch 來源；PAT 託管方式須單獨決策，本研究不指定存放位置 |
| R-4 | 方案 B／C 引入第二個 best-effort 系統，無 SLA | 以 B2 監測＋dead-man's switch（UptimeRobot heartbeat）覆蓋「觸發完全停止」的情境；見 B2 §6.4 |
| R-5 | 方案 D 的 Berriz 公告漏收風險 | 窗口固定 10 條；須另行決策緩解（多頁抓取不可行——`cursor` 被忽略；人工補漏或接受風險） |
| R-6 | 觸發率量測本身依賴 Runs API／監測檔，若監測失效則驗收無法執行 | B2 監測檔隨每次成功運行提交，量測不依賴第三方；另以 UptimeRobot heartbeat 作獨立交叉檢查 |
| R-7 | GitHub 官方文件可能變更（例如排程政策、免費額度） | 本文件結論僅對 2026-12-04 讀取版本有效；實作前須重核 §8 所列官方連結 |

---

## 7. 驗收標準與 Coding 另審待決策事項

### 7.1 驗收標準（可量測，以 B2 監測數據為準）

觀察期：第一階段上線後連續 14 天。量測方法：以 B2 監測檔記錄的每次運行 `trigger_event`／`scheduled_for`／`started_at` 計算；分母為預期時段數。

| 指標 | 現況（2026-11-28～12-04） | 第一階段目標（A＋D，14 天） | 升級條件（未達標 → 啟動方案 B） |
|---|---|---|---|
| 排程觸發率（排程運行數／預期時段數） | 約 8%（12/151） | **≥ 50%** | ＜50% |
| 最大觸發間隔 | 26.4 小時 | **≤ 12 小時** | ＞12 小時 |
| 排程延遲 P50（開始時間－預期整點） | 約 30–53 分鐘（樣本 12 次） | **≤ 30 分鐘** | 不作升級條件，僅記錄 |
| Job 成功率（成功／已建立 runs） | 93.1%（27/29）；排程 100% | **≥ 95%**，且排程維持 100% | ＜95% 須先查失敗原因，不直接升級 |
| 來源級成功率（Berriz 公告／日曆各自） | UNVERIFIED（無法區分） | **可量測**（B2 上線後首次可計算），目標值待 B2 首週數據後定 | 连续 3 次運行同一來源 `failed` 即告警（B2 狀態機） |
| 對外文案誠實度 | 失實（「每小時」vs 實測 6–26 小時） | **文案與實測相符**，網站顯示 `updatedAt` | 文案未修正即視為第一階段未完成 |

> 注意：觸發率目標 50% 是「改善驗證門檻」，不是官方承諾；GitHub 不保證任何觸發率，目標未達不代表實作錯誤，只代表須升級至方案 B。目標值本身須在 Coding 審查時確認（可下調至 30% 或上調至 70%，須有理由）。

### 7.2 驗收方法

- 每日以 B2 監測檔核對前 24 小時預期時段與實際運行數；14 天期滿出具觸發率／間隔／延遲分布（P50／P95／最大）。
- 以 Runs API 交叉核對監測檔（監測檔缺失的運行即為監測本身失效，須記錄）。
- Berriz 公告漏收以 B2 的 `candidate_count`／`raw_count` 趨勢輔助判斷（窗口洗出無法直接觀測，只能以「新公告數 vs 候選數」間接推斷，見 B2 §5.3）。

### 7.3 Coding 另審時須決策的事項清單

| # | 事項 | 選項／備註 |
|---|---|---|
| D-1 | cron 新分鐘值 | 建議 `7 * * * *`（避開整點）；是否加第二個錯峰 cron（`37 * * * *`）作備援，抑或維持每小時一次 |
| D-2 | `concurrency` 設定 | 建議 `group: update-events`＋`cancel-in-progress: false`（排隊不取消，避免重跑遺失）；是否同時限制 `workflow_dispatch` 與 schedule 的併發 |
| D-3 | 文案新表述 | 「每小時自動更新」改為何種誠實表述；網站是否顯示 `updatedAt` 與各來源新鮮度（須 B2 欄位配合） |
| D-4 | 觸發率目標值 | §7.1 的 50%／12 小時是否接受；觀察期 14 天是否足夠 |
| D-5 | 方案 B 的 PAT 託管 | 細粒度 PAT 的權限範圍（建議僅 `Actions: write`、僅 `chasing-app`）、建立者、存放位置、輪換週期、撤銷流程；**本研究不指定存放位置** |
| D-6 | 方案 B 的 cron-job.org 帳號責任 | 誰持有帳號、誰收告警信、25 次連續失敗自動停用的監測責任 |
| D-7 | Berriz 頻率影響 | 觸發率回升使 Berriz 每日請求量回升至設計值，是否與 D-B-01（維持／限制／停用）一併決策；若先行 A＋D，是否設 Berriz 請求上限 |
| D-8 | 方案 D 的公告漏收緩解 | 降頻後 Berriz 公告窗口漏收風險是否接受；是否以人工檔補漏、或維持每小時頻率但誠實標示實際觸發率 |
| D-9 | 方案 C 的啟動條件與維護責任 | 誰維護 Worker 程式碼與 Cloudflare 帳戶；5 個 Cron Trigger 全帳戶額度的分配 |
| D-10 | B2 監測的上線順序 | 是否與第一階段同步上線（本研究建議同步，否則驗收無法量測）；監測檔儲存位置見 B2 §6 |
| D-11 | 重複觸發的冪等性確認 | 原生 cron＋dispatch 並存時，同一時段重複運行是否安全（現況採集器重跑安全，但併發推送衝突須以 D-2 覆蓋；須在測試環境驗證後才上線） |

---

## 8. 官方文件連結、條文與日期（附錄）

| # | 文件 | 連結 | 本輪讀取時間 | 關鍵條文 |
|---|---|---|---|---|
| 1 | Events that trigger workflows（`schedule`／`workflow_dispatch` 節） | <https://docs.github.com/actions/using-workflows/events-that-trigger-workflows> | 2026-12-04 14:21 UTC | §2.1 引文（延遲／丟棄／整點高負載／改到其他分鐘）；5 分鐘最短間隔；僅預設分支；60 天停用；多個 schedule 事件；dispatch 說明 |
| 2 | Troubleshooting workflows | <https://docs.github.com/en/actions/how-tos/troubleshoot-workflows> | 2026-12-04（搜尋快照） | 同 §2.1 引文；actor 停用／刪除／取消配置導致排程停止 |
| 3 | REST API endpoints for workflows（Create a workflow dispatch event） | <https://docs.github.com/api/article/body?pathname=/en/rest/actions/workflows> | 2026-12-04（搜尋快照） | `POST /repos/{owner}/{repo}/actions/workflows/{workflow_id}/dispatches`；classic PAT 須 `repo` scope、GitHub App 須 `actions:write` |
| 4 | GitHub Actions 計費／限制（經第三方整理頁交叉核對） | 官方 billing／limits 頁（本輪未逐頁重讀，見 §2.3 說明）；整理頁 <https://www.runners.io/blog/github-actions-limits>、<https://www.hivebook.wiki/wiki/github-actions-limits> | 2026-12-04 | 公開 repo 標準 runner 免費無上限；Free 並行 20；job 逾時 6 小時；artifact／日誌保留 90 天 |
| 5 | Hyperping：How to Monitor GitHub Actions Scheduled Workflows | <https://hyperping.com/blog/how-to-monitor-github-actions-scheduled-workflows> | 2026-12-04 | 2026-10 量測：15 分鐘 cron 僅 64% 時段有運行，中位數延遲 7.4 分鐘 |
| 6 | GitHub Community 討論 #212195 | <https://github.com/orgs/community/discussions/212195> | 2026-12-04 | 62 個預期時段僅 4 次運行屬 best-effort 範圍；外部觸發為推薦路線 |
| 7 | UptimeRobot 定價（監測用） | <https://uptimerobot.com/pricing/> | 2026-12-04 | 免費：50 monitors、每 5 分鐘、含 heartbeat monitor |
| 8 | cron-job.org（第三方整理頁；啟用前須重核官方 FAQ） | <https://cron-job.org>；整理頁 <https://cronit.app/resources/best-online-cron-job-services.html>、<https://merginit.com/blog/26062026-free-cron-job-scheduler-comparison> | 2026-12-04 | 免費無上限、每分鐘一次、30 秒逾時、64 KB、25 次連續失敗停用、不保證準時 |
| 9 | Cloudflare Workers 免費方案（第三方整理頁；啟用前須重核官方 limits／pricing 頁） | 官方 <https://developers.cloudflare.com/workers/platform/limits/>；整理頁 <https://stacksfree.com/blog/free-cron-jobs-scheduled-tasks-2026/>、<https://volksdroid.app/infrastructure/schedulers/cloudflare-workers-cron/> | 2026-12-04 | 每日 10 萬次請求、每帳戶 5 個 Cron Trigger、每次 10 ms CPU、wall time 15 分鐘 |

**研究限制**：官方文件為 2026-12-04 的抓取快照，GitHub 可能不經通知更改排程政策與免費額度；實作前須重核上表第 1–4 項。第三方量測（第 5、6 項）非官方說法，僅作佐證。cron-job.org 與 Cloudflare 的免費額度數字經第三方整理頁交叉核對，未逐項重讀官方原始頁面，啟用前須以官方頁面為準。

---

## 9. 研究方法與證據清單

- R01 報告 `R-BERRIZ-01-actions-核查.md`（2026-12-04 11:01–11:37 UTC）：29 次 runs 全表、間隔計算、失敗分析、warn-and-skip 程式核查。
- 本輪 Runs API 複核：`GET /repos/laicheukwan/chasing-app/actions/workflows/433341068/runs?per_page=5`，2026-12-04 約 14:25 UTC，`total_count: 29`，最新 run #29（2026-12-04T09:30:42Z）。
- 唯讀 clone 檔案：`.github/workflows/update-events.yml`（全文）、`scripts/fetch-events.mjs`（全文 884 行，重點 L1–70 來源清單、L592–725 Berriz 兩來源、L730–884 合併／去重／`main()`）、`data/state.json`、`data/events.json`（結構抽查）。
- Berriz 條款定性沿用 R07-05／R08-03／R-BERRIZ-03（現行版生效日 2026-11-24；本輪未重讀條款原文，未聯繫 Berriz）。
- 未執行事項：未觸發 Actions、未登入 GitHub、未下載須認證的日誌、未探測 Berriz 端點、未建立任何第三方帳號或 token。

---

*本文件為獨立研究，不構成法律意見；Berriz 條款定性為條文字面與現行作法的對照結果。候選方案皆須批准後才可實作；Coding 另審。*
