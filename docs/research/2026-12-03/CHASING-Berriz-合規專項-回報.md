# CHASING｜Berriz 合規專項回報

- 任務 ID：CHASING-BERRIZ-COMPLIANCE
- 研究日期：2026-12-04
- 分支：research/data-sources
- 基線：251288befe3539c089db911806de8da8cb001ae9（RES-008 補充提交 1978b6da → D19–D21 同步 e8caefa → D22–D25 同步 cee5ee3 → D26–D31 同步 251288b）
- 決策依據：HQ-PM-D26 至 D31（遠端 DECISIONS.md，2026-12-04，APPROVED）
- 狀態：RESEARCHED／PENDING REVIEW（合規風險仍未解除；授權申請信僅供創始人審核，禁止寄出）

## §0 前置關卡與基線核對

- 遠端 research/data-sources HEAD 核對為 `251288befe3539c089db911806de8da8cb001ae9`，與任務書一致。
- 251288b 與前一基線 cee5ee3 之間僅一個提交（`251288b docs: sync approved HQ-PM D26-D31`），僅修改 DECISIONS.md（+15 行），無其他檔案變動。
- D26–D31 定案原文已親自讀取（DECISIONS.md L335–L347）：
  - D26：Berriz 維持現況；未取得授權，合規風險仍未解除，不得擴大採集、繞過拒絕或新增端點。
  - D27：批准起草書面授權申請信，創始人確認內容並批准寄出前不得聯繫。
  - D28：先唯讀溯源、保留原始備份，不批量刪除，公開內容處置另審。
  - D29：補正研究文件，唯讀核查 Actions 歷史日誌，不發新探測。
  - D30：替代來源暫不立項，D21 維持；僅允許本次明確批准的 Berriz 文件及唯讀核查事項。
  - D31：SEC-10 保持 D22–D25 原範圍；Berriz 獨立任務，正式採集變更須經獨立方案審核及明確批准。
  - D11 及其他未批准參數凍結，D12 維持；禁止合併 main、部署、遠端 migration、付費、未批准正式採集變更及擴大範圍；Supabase 部署仍未批准。
- main 最新為 `21fc59a`（2026-12-04 09:30:54Z，chore: 更新共享行程）；v0.2-accounts-sync 在本輪期間由 SEC-10 任務推進至 `dade843`（後 PM 同步至 `cac88b4`，並同步 D32–D45 及 D11 方向），與本任務無關，未影響本輪基線與結論。
- 本輪重用 RES-006～008 的 Berriz 合規研究成果（RES-006 Major-1、RES-007 條款獨立核實、RES-008 覆核 N-5／N-6），未重做既有研究。

## §1 採集狀態：維持現況，未修改採集器

- Berriz 現行採集狀態維持不變：來源 6 公告（`auto-berriz-*`）與來源 7 日曆（`auto-berriz-cal-*`）繼續按現行每小時排程運行。
- 未修改 `scripts/fetch-events.mjs`、Actions workflow、前端、資料庫或任何正式檔案；未刪除資料；未啟用新來源；未部署；未付費。
- 合規風險仍未解除（見 §6）。

## §2 Actions 歷史日誌唯讀核查（子任務 A）

完整證據見 `R-BERRIZ-01-actions-核查.md`。

- Workflow：`update-events.yml`，cron `0 * * * *`＋手動觸發，自 2026-11-28 建立後未曾修改；「成功」即全部步驟退出碼為 0，無自訂判定。
- Runs（完整，#1–#29 連續）：27 成功／2 失敗，**成功率 93.1%**；排程 12／12 成功（100%），手動 15／17 成功（88.2%）。兩次失敗皆在 Berriz 接入前（11/28、11/29），自 11/30 起零失敗。
- 最後成功：run #29，2026-12-04T09:30:42Z 開始、09:30:59Z 成功，產出提交 `21fc59a`；`data/events.json` 的 `updatedAt` 為 2026-12-04T09:30:54.151Z。
- **異常 A-1——排程觸發稀疏**：約 151 小時區間應觸發約 151 次，實際僅 12 次（約 8%），間隔 5.4–26.4 小時且漸寬，開始時間亦不在整點。Workflow 檔未變、repo 活躍、單次運行僅約 16 秒，已排除檔被改、60 天停用、前次運行卡住三種原因；真正原因 UNVERIFIED（疑為 GitHub 端佇列延遲／跳過）。「每小時自動更新」的對外說法與實測不符，見待決策 D-A。
- **Berriz 兩來源成敗無法區分**：程式面已驗證——公告／日曆任一失敗只記 `warn` 後跳過，**不會導致 job 失敗**，故 job 成功不能推斷 Berriz 成功；數據面 `events.json` 148 筆僅 1 筆 `auto-berriz-*`（日曆來源，2026-11-30 起未變）。每來源成敗次數無法區分，因 job 日誌須認證下載（本輪未登入、未下載）。
- **錯誤清單**：公開證據中 Berriz 403／逾時／空回應為**零筆**（但日誌不可讀，故不得解讀為零發生）；兩次失敗的步驟級原因皆 UNVERIFIED，僅有推論（#13 疑為與 #12 併發推送衝突；#4 的提交 `d332700` 已上 origin，疑為 push 成功後的 Post／runner 階段失敗）。
- 限制：全程未登入、未觸發新運行、未探測 Berriz；未認證 API 限流 60/hr 且與出口 NAT 共享，29 次運行中僅 run #29 的 jobs 明細取回成功，兩次失敗運行的明細經 3 輪重試皆因限流失敗。
- 待確認 U-1～U-4（兩次失敗的步驟級原因、Berriz 兩來源各自成敗等）列於 `R-BERRIZ-01-actions-核查.md` §12，皆須認證存取或 PM 配合，本輪未擅自補做。

## §3 tokenClash 合併前 Berriz 來源溯源（子任務 B）

完整證據見 `R-BERRIZ-02-溯源.md` 及 `R-BERRIZ-02-事件清單.csv`；原始備份見 `backup/berriz-pre-tokenclash/`（附 MANIFEST.md，Git blob SHA 與 SHA-256 已逐一核對）。

- **tokenClash 引入點**：`4b935be`（2026-12-01 01:55:06 +0800），與 Berriz 日曆第 7 來源同批引入；`git log -S tokenClash` 全倉庫僅此一提交。Berriz 公告來源早約 2 小時引入（`918d5d6`）。
- **合併前最後版本**：`92b852c`（`4b935be` 的父提交），`data/events.json` 147 筆中僅 1 筆 Berriz 自動事件：`auto-berriz-2884`（2026-12-02，THE SQUAD 聽歌會＋快閃店公告）。合併前窗口只有一次 Actions 運行。
- **合併後首次版本**：`47a5a25`，`auto-berriz-2884` 消失，`auto-berriz-cal-6b07a23690ffb213e402bf5d` 首次出現並存活至今。以 `4b935be` 原版程式碼實測：`tokenClash(ive-pubg-1202, auto-berriz-2884) = true`（公告 token 集僅 `{squad}`），而與日曆事件為 false——去重結果取決於標題用詞與比對順序，Berriz 兩源在來源順序中排最後、最容易被合併。
- **只看自動 id 會嚴重低估**：現行 `21fc59a`（148 筆）僅 1 筆保留 `auto-berriz-*` id，但另有 105 筆人工條目以 Berriz 日曆頁為 `ticket_url`——Batch 1（`a285711`，提交訊息明指「Berriz 補錄」）35 筆 VERIFIED；Batch 2（`cebf7bf`）70 筆逐筆 UNVERIFIED（通用連結無法證明逐筆來源；其中 KGMA／NOL 有 KST 日期修正間接佐證，仍列 UNVERIFIED）。**受影響共 107 筆**（VERIFIED 37／UNVERIFIED 70，逐筆清單見 CSV）。
- **無法從 git 還原**：每小時運行中被攔截、從未寫入 `events.json` 的 Berriz 候選逐筆標題（`dedupe()` 丟棄時無日誌，Actions 日誌只記候選數量）；Batch 2 的 70 筆逐筆來源。還原方法已寫入 `R-BERRIZ-02-溯源.md` §5 與附錄 B。
- **處置建議**（僅建議，未執行）：停用來源後自動日曆事件下次運行即自動消失；Batch 1 的 35 筆三選一（換非 Berriz 來源保留／下架／僅去連結）；Batch 2 的 70 筆不得批量下架，須逐筆覆核替代來源；`ive-pubg-1202` 本身非 Berriz 來源，不應刪除。
- 全程唯讀：未修改正式採集器、Actions、前端、資料庫或任何正式檔案；未刪除資料；未探測 Berriz 新端點。

## §4 條款研究文件補正（子任務 C）

完整證據見 `R-BERRIZ-03-條款補正.md`。舊檔 `R07-05-berriz-terms.md`、`R08-03-berriz-合規覆核.md` 凍結未動；補正一律以新增檔案登記。

- **核對方法**：以 2026-12-04 11:01–11:03 UTC 新鮮快照重新直接讀取官方頁面全文——現行版條款 516 行（生效日 2026-11-24）、舊版 505 行（2025-06-30）、Service Guidelines 140 行（2026-06-30）、robots.txt 25 行、Privacy Policy（僅核對聯繫信箱）；另以搜尋再確認無官方 API 文件。快照較 RES-007／008 的 2026-12-03 20:14 UTC 快照更新約 15 小時，**條款版本無更新**。
- **補正總表（全部須補正之處，共 5 項，皆已核實）**：
  - **N-1**：`resume-C` 稱舊版生效日 2026-06-30 有誤，正確為 **2025-06-30**（附則原文 "take effect on June 30, 2025"，舊版 L501–L503）。
  - **N-2**：現行版已更新為 **2026-11-24 版**；此後引用以新版為準。
  - **N-3**：Service Guidelines 全文已核實（140 行，2026-06-30），§3／§4 引文逐字相符。
  - **N-5**：R07-05 稱新版第 11 條刪除「與公司提供的服務無關的貼文」有誤——該項仍在（舊第 6 項 L226 → 新第 5 項 L235）；實際刪除為舊第 2 項「the post corrupts the public order and morals」及舊第 8 項尾句「or the Company's policy」。
  - **N-6**：R07-05 §3.10 漏列新版第 10 條第 2 項新增兩款（服務宣傳用途 L196–L197；統計分析 L199–L200）。
  - **本輪新發現：無新的引用誤差。**全部關鍵條文（第 4、8、10、12、13、18、24 條、Guidelines §3／§4／§6、robots.txt）經逐字比對皆無誤；另附 3 項補充觀察 O-01～O-03（第 6 條第 2 項、第 18 條第 13 項未窮舉的次要修訂、FANS 對照未重核），皆明確標示**不是錯誤、無須補正**。
- 附帶核實：`support@berriz.in` 確為通用客服信箱（Privacy Policy L306、L393、L501、L505）；搜尋再確認無 Berriz 官方開發者文件（搜尋結果僅有 Melon MCP、Kakao 母公司開發者平台及上線新聞稿，與 Berriz 無關）。
- **判定變化登記：因補正而改變的判定：無。**五類判定全部不變（見 §6）。N-5／N-6 不影響判定（第 11 條為貼文刪除事由；第 10 條第 2 項約束的是公司對會員貼文的使用）；N-2 只改變引用基準，不改變判定結果；N-3 只加強衝突跡象證據。

## §5 授權申請信草稿（子任務 C）

獨立檔案 `CHASING-Berriz-授權申請信-草稿.md`（英文正本＋繁體中文對照）。

- 涵蓋：每小時一次、僅公開公告與日曆端點、僅事實性欄位（標題、日期時間、地點、售票連結）、不轉載全文、每則附來源連結與 Berriz 署名、免費非商業無廣告、遵守對方條件／應要求移除／停用、改用官方 API 的承諾，並請對方確認署名格式。
- 檔案開頭附審核註記：**僅供創始人審核、禁止寄出**；`support@berriz.in` 是否受理數據授權標明 **UNVERIFIED**，信內僅表述為官網公開列出的客服信箱、請對方轉介或指引正確窗口，未寫成既定授權管道。
- 寄件人姓名／信箱／日期留空待填；信中未提及既往使用情形，留待創始人決定；另附寄出前檢查清單（8 項）。
- **本輪未聯繫 Berriz，未寄出。**

## §6 合規狀態總表（五類判定，不變）

| 類別 | 判定 | 依據（RES-007 獨立核實，本輪補正後不變） |
|---|---|---|
| ① 公開可讀 | ✅ 部分可讀 | 公告／日曆不登入可讀；網頁版標題截斷、時間不顯示 |
| ② 自動存取 | ❌ 有直接衝突跡象 | 第 8 條第 3 項第 7 款（禁未經授權存取伺服器）、第 4 條第 4 項（可因不當系統存取終止合約）；`svc-api.berriz.in` 非官方公開文件化 API |
| ③ 資料儲存 | ❌ 無授權依據 | 第 8 條第 1 項（僅個人非商業使用）、第 3 項第 2 款（禁未經授權複製／散布） |
| ④ 再發布 | ❌ 有直接衝突跡象 | 同上；現行每小時自動抓取並公開轉載在條文字面上有直接衝突跡象 |
| ⑤ 商業使用 | ❌ 明文禁止 | 第 8 條第 1 項（僅個人非商業使用） |

- Berriz 風險仍為五來源中最高；建議維持「限制或停用（二選一，待批准）」，未改變正式採集狀態（D26）。
- 日曆端點 403 連續第二次（RES-008），本輪依 D29 未重新探測，即時可用狀態仍 UNVERIFIED。

## §7 異常

- **A-1（新發現）**：排程觸發僅約 8%（§2），「每小時自動更新」的對外說法與實測不符；真正原因 UNVERIFIED。
- **A-2（已確認）**：job 成功不能推斷 Berriz 成功（warn-and-skip 設計）；每來源成敗次數無法區分，須認證下載 job 日誌方可結清。
- **A-3（已確認）**：tokenClash 合併使 Berriz 內容失去來源標記；受影響 107 筆中 70 筆逐筆來源 UNVERIFIED，被攔截候選逐筆標題無法從 git 還原。
- **A-4**：`support@berriz.in` 是否受理數據授權 UNVERIFIED，須實際聯繫方可確認（D27 批准起草，寄出須創始人另行批准）。
- **A-5**：本輪期間 PM 同步 D32–D45 及 D11 方向（V0.2 採 A 過渡、V0.3 以 C 結構化欄位為方向，K=2 已批准），皆不觸及 Berriz 範圍；另 SEC-10 實作完成但依停止條件回報後停止（R-47／G-05 FAIL 與 D22 預期行為直接矛盾，待用戶定奪），與本任務無關。
- 停止條件未觸發。

## §8 待決策事項

- **D-08-03-02**：是否批准向 `support@berriz.in` 發送本授權申請信，以及信件內容與用詞（須創始人確認後才聯繫）。
- **D-B-02**：Batch 1 的 35 筆採換來源保留、下架，抑或僅去連結？
- **D-B-03／D-08-03-01**：是否將 N-1／N-2／N-3／N-5／N-6 登記入 `resume-C` 的更正附註、R06-03 Source Registry 的 `license_note` 及 RES-007 報告的更正附註（本補正檔案即為登記內容草案，登記本身須待批准後由協調員執行）。
- **D-08-03-05**：是否批准以 Actions 執行日誌＋當期 Berriz 內容逐筆還原被攔截候選（本機 `gh` 未授權，未能拉取日誌；重查當期日曆是否屬「探測」須先界定）。
- **D-A**：排程僅約 8% 觸發是否可接受？是否修正「每小時自動更新」的對外說法（實測約每 6–26 小時一次），或改用其他觸發方式補強。
- **D-B**：是否授權以認證方式下載 job 日誌，以結清 U-1（兩次失敗的步驟級原因）與 U-2（Berriz 兩來源各自成敗）。
- **D-C**：Berriz「靜默失敗不影響 job 成功」的設計是否可接受？若要可觀測性須改腳本，屬程式修改、須另行批准（依 D26–D31 本輪不得修改採集器）。
- Batch 2 的 70 筆是否啟動逐筆替代來源覆核？覆核後仍無替代來源者如何處置？
- 事件欄位至今無 `source`／`sourceLabel`，是否於日後採集器改版時補上，以免溯源缺口重演？
- 沿用未變的待確認事項：U-B-01（事實／內容法律邊界）、U-B-02（韓文版條款）、U-B-03（日曆端點即時可用狀態，本輪未重測）、U-B-04（中間版本）、U-08-03-01（客服信箱是否受理授權申請）。

## §9 研究檔案清單（本輪新增）

研究目錄 `~/workspace/research/chasing-res-001-004/` 原件；`docs/research/2026-12-03/` 分支歸檔版與原件一致；blob SHA 清單見 `berriz-blob-sha.txt`。

| 檔案 | 說明 |
|---|---|
| CHASING-Berriz-合規專項-回報.md | 本回報（主報告） |
| R-BERRIZ-01-actions-核查.md | 子任務 A：Actions 歷史日誌唯讀核查 |
| R-BERRIZ-02-溯源.md | 子任務 B：tokenClash 來源溯源主報告 |
| R-BERRIZ-02-事件清單.csv | 子任務 B：受影響 107 筆逐筆清單（VERIFIED 37／UNVERIFIED 70） |
| R-BERRIZ-03-條款補正.md | 子任務 C：條款引用補正登記 |
| CHASING-Berriz-授權申請信-草稿.md | 子任務 C：英文授權申請信＋繁中對照（僅供審核，禁止寄出） |
| backup/berriz-pre-tokenclash/MANIFEST.md | 子任務 B：原始備份清單（blob SHA＋SHA-256） |
| backup/berriz-pre-tokenclash/events.json | 合併前 `92b852c` 版 events.json 原文 |
| backup/berriz-pre-tokenclash/curated-events.json | 合併前 `92b852c` 版 curated-events.json 原文 |
| backup/berriz-pre-tokenclash/events-first-post-merge-47a5a25.json | 合併後首次 `47a5a25` 版 events.json 對照檔 |
| backup/berriz-pre-tokenclash/curated-events-first-post-merge-47a5a25.json | 合併後首次 `47a5a25` 版 curated-events.json 對照檔 |
| backup/berriz-pre-tokenclash/fetch-events-92b852c-pre-tokenclash.mjs | 合併前版 fetch-events.mjs |
| backup/berriz-pre-tokenclash/fetch-events-4b935be-tokenclash-intro.mjs | tokenClash 引入版 fetch-events.mjs |

CHASING Space 歸檔副本：`CHASING-Berriz-合規專項-回報.md` 與 `CHASING-Berriz-授權申請信-草稿.md`，內容與研究目錄原件一致。

## §10 限制遵守

- 僅研究分支及隔離備份；未修改正式採集器、Actions、前端、正式資料庫、main、核心開發分支、migration 或 Supabase；未啟用新來源；未申請付費服務；未合併分支；未改變 Berriz 正式採集狀態；未聯繫 Berriz；未探測新端點、未繞過任何存取限制；未刪除資料。
- D21 維持，未啟動替代來源研究或新功能。完成後已停止，等待 PM 指令。
