# CHASING｜SRC-VALIDATION R01-A 回報

- 任務 ID：CHASING-SRC-VALIDATION-R01-A
- 研究日期：2026-12-09
- 研究分支：research/data-sources
- 研究基線：`381431421be29d197f67ab52f4860266209ce39b`（R02-ERRATA 固定提交）
- 狀態：RESEARCHED / PENDING REVIEW（自報完成，不等於 PM 驗收通過）
- 推送狀態：**未推送**（見 §4；9 檔已備妥於研究目錄 staging 區，待批准後以 push-files 路線推送）

## 結論

SV-01 至 SV-06 的離線測試夾具及預期結果矩陣已全部完成，共 **30 案：正例 19、反例 11；真實歷史樣本 15、合成樣本 15**。每類正反例皆至少各一，符合任務要求。每案均含唯一 ID、原始欄位、來源證據（URL＋核查日期＋所引既有報告及章節）、預期輸出或拒絕理由；未知資訊一律標 UNKNOWN／UNVERIFIED／null，未猜測填補。

| 類別 | 夾具檔 | 正例 | 反例 | 真實歷史 | 合成 |
| --- | --- | ---: | ---: | ---: | ---: |
| SV-01 Ticketmaster 欄位映射 | sv-01-ticketmaster-fixtures.json | 2 | 2 | 2 | 2 |
| SV-02 JYP Schedule 身份識別 | sv-02-jyp-fixtures.json | 3 | 2 | 3 | 2 |
| SV-03 aespa 延期證據區分 | sv-03-aespa-fixtures.json | 3 | 1 | 3 | 1 |
| SV-04 Berriz 來源歸屬與合規 | sv-04-berriz-fixtures.json | 3 | 2 | 4 | 1 |
| SV-05 藝人身份映射 | sv-05-artist-fixtures.json | 4 | 2 | 2 | 4 |
| SV-06 活動去重／合併／取消／延期 | sv-06-event-fixtures.json | 4 | 2 | 1 | 5 |
| **合計** | 6 檔 | **19** | **11** | **15** | **15** |

## 1. 每類要點

### SV-01｜Ticketmaster 欄位映射（2 正／2 反）
- 正例皆為真實歷史：TWICE〈THIS IS FOR〉北美巡演（US artist ID 2548848；Artist Presale 2025-10-09 11:00–14:00、General Onsale 15:00 當地時間）、aespa 歐洲場（US artist ID 2887549；一般售票 2026-05-06 15:00 當地時間；Discovery K-ID 候選 K8vZ917QQn7 仍 UNVERIFIED）。`sales.public.*` 只映射售票窗口、`sales.presales[].*` 只映射預售窗口，`participation_deadline_utc` 為 null。
- 反例（合成）：SV-01-N01 重現 R02-01 修正前的錯誤——把 `sales.public.endDateTime` 寫入 `participation_deadline_utc`，須拒絕；SV-01-N02 測 presales 缺失時不得憑空合成預售窗口或推導截止。

### SV-02｜JYP Schedule 身份識別（3 正／2 反）
- 正例皆為真實歷史：Notice 1441（2026-10-07）與 1440（2026-10-05）為穩定原生來源 ID（`source_record_id` 分別為 "1441"／"1440"，僅適用 Notice）；Stray Kids Mobile Schedule 可觀察層僅月曆骨架與圖例，`source_record_id` 為 null，底層 HTML／資料層標 UNVERIFIED。
- 反例（合成）：SV-02-N01 把 Schedule 日期 "2026-10-17" 充當 `source_record_id`，須拒絕（日期不得充當來源 ID；衍生去重指紋須另行標註為衍生，不得冒充原生 ID）；SV-02-N02 以可觀察層無 ID 斷言底層資料層亦無 ID，須拒絕——ERRATA 已撤回該絕對主張。

### SV-03｜aespa 延期證據區分（3 正／1 反）
- 正例皆為真實歷史：40306（線下見面會 11/28 18:00／11/29 16:00 KST，高麗大學華汀 Tiger Dome，₩121,000，Melon Ticket Global，全文無延期內容，已舉行）、40307（入場及售票，Melon prodId=214159）、15201（Weverse Shop，僅線上延遲串流 12/1 08:00 KST→12/5 08:00 KST，影片渲染問題）。
- 反例（合成）：SV-03-N01 以 15201 推斷 11/28–29 線下見面會延期，須拒絕。

### SV-04｜Berriz 來源歸屬與合規（3 正／2 反）
- 正例含 4 筆真實歷史：auto-berriz-2884 被 tokenClash 合併移除（併入 ive-pubg-1202，歷史保留原 ID；倖存條 ticket_url 為 seoulvibes.net，不得改標 Berriz 來源、不得刪除）、auto-berriz-cal-6b07a23690ffb213e402bf5d 存活（tokenClash false）、人工補錄 Batch 1（a285711，35 筆，提交訊息明指 Berriz 補錄，VERIFIED）。
- 反例：SV-04-N01 為真實歷史——Batch 2（cebf7bf）70 筆逐筆 UNVERIFIED，通用日曆頁連結不得作為批量標為 Berriz 來源的依據，亦不得據此批量下架；SV-04-N02（合成）僅憑通用連結猜測逐筆來源，須拒絕。
- 未決假設已明載：auto-berriz-2884 消失另有一假設未排除（47a5a25 運行時公告源未返回 2884），列為 UNVERIFIED，見 R-BERRIZ-02 §5 item 4。

### SV-05｜藝人身份映射（4 正／2 反）
- 正例含 2 筆真實歷史：IVE（prototype UUID 6a5d3421-d604-446d-9d8b-e2d5de08166a，MBID b2f2216a-d7a9-4ce0-8b8f-f494d9a8c196，QID Q109375061，verified；UUID 為永久關聯鍵，slug／MBID／QID／alias 為映射層）、Wikidata P434 雙值（正確團體 MBID 為無限定語者，另一值 985ff2f8-d9b8-4b3f-978c-6aa6d227e4af 屬 REI & LIZ 小分隊，不得盲取第一筆）。
- 正例另有 2 筆合成：改名不破壞身份（UUID 不變，舊 slug／舊名移入 previous_ids）、外部 ID 雙缺仍可建檔但標 unverified。
- 反例（合成）：共用 MBID 違反唯一性（須拒絕或人工覆核合併，不得僅憑 MBID 相同自動合併）、MBID／QID 格式錯誤（須拒絕）。

### SV-06｜活動去重／合併／取消／延期（4 正／2 反）
- 正例含 1 筆真實歷史：auto-berriz-2884 併入 ive-pubg-1202（合併保留歷史及舊 ID、不物理刪除）。
- 正例另有 3 筆合成：多場次（同一巡演兩場為一 Event＋兩個 Session，各有獨立 session_uuid）、拆分（原 Session 保留 status=split，新 Session 帶 split_from）、延期（event_uuid 不變，舊日期保留於 history）。
- 反例（合成）：跨藝人同日同名活動誤併（去重須比對藝人）、單場取消使整場活動看似取消（取消須分層，Event 保持 active，僅該 Session 行顯示已取消）。

## 2. 交付清單

待推送內容位於研究目錄 `staging-R01-A/docs/research/2026-12-09-SRC-VALIDATION-R01-A/`：

| 檔案 | 位元組 | SHA-256 |
| --- | ---: | --- |
| sv-01-ticketmaster-fixtures.json | 7,976 | `fcd4769dc903b56bdcc304134c93dde6408324a0ad332954bcaa5b6182182fd6` |
| sv-02-jyp-fixtures.json | 7,215 | `6baa89ecb8e32e616a8791980ad97610ded6bf997d0346abe80dd346ff495f1b` |
| sv-03-aespa-fixtures.json | 6,216 | `93a09b085fa0f404ae17f9d92faca0edeb441230e95688eb7cc010cf8e290dd0` |
| sv-04-berriz-fixtures.json | 7,229 | `2a256984ba061abb21d469ab39b371faaf94f640cc7b110d5efc50c4ed60a038` |
| sv-05-artist-fixtures.json | 8,314 | `7c8e34ad4c7773cc7a461a591e75a17d0bbb333002ac4c22032b0916002316f0` |
| sv-06-event-fixtures.json | 8,326 | `a59871ee8277ebdfe66d705625d1611bcbedaffd3b22574e3bf4bc4a204f3f6f` |
| SV-EXPECTED-MATRIX.md | 11,627 | `fc1349767c0807866f7631359438dee6ee5b051fb7d8993e3e88944a909198d4` |
| SV-SOURCE-INDEX.md | 6,964 | `d6e40792240719aec32f3b133c940d99d9c60efb9e3ac4a4c5a2f5128185a8b0` |
| SV-MANIFEST.md | 2,274 | `24a4b6083341d22e4da6ae6773d4f82c2a48e2641c472c671a9a7bc304155e7a` |
| CHASING-SRC-VALIDATION-R01-A-回報.md（本檔） | 見推送後讀回核對 | 見推送後讀回核對 |

- 8 檔 manifest 覆蓋合計 63,867 bytes（6 檔夾具＋矩陣＋索引）。主回報不列入 manifest（主回報含 manifest 的 SHA，自指故除外）；推送後以 connector 逐檔讀回新提交的 blob SHA 核對。
- 產生腳本 `staging-R01-A/build-sv-fixtures.py` 留於 staging 區供追溯，不推送。夾具 JSON 以 `json.dumps(..., ensure_ascii=False, indent=2)` 生成，不加 sort_keys。
- 驗證：全部 6 檔 JSON 已通過本機驗證（解析成功、schema_version 一致、ID 全域唯一、每案含 id／category／sample_type／raw_fields／source_evidence／expected／reject_reason、每類正反例皆 ≥1、正例必有 expected 且無 reject_reason、反例必有 reject_reason）。

## 3. 基線核對

| # | 核對項 | 方法 | 結果 |
|---|---|---|---|
| 1 | 遠端 research/data-sources HEAD 為基線 38143142 | `git ls-remote origin research/data-sources`（唯讀） | **通過**：`381431421be29d197f67ab52f4860266209ce39b`，與任務書基線一致；main 仍為 `02356af32215b9d7fb4b1cf1408dc3fa7632033c` |
| 2 | 遠端 HEAD 含 R02-ERRATA 固定提交 | ls-remote 回傳值與 ERRATA 回報記載一致 | **通過** |
| 3 | 本地 clone HEAD | 唯讀 `git rev-parse` | **異常（已記錄，不構成停止）**：本地 clone（`chasing-app/`）HEAD 為 `d6b4188`，較遠端基線落後；但遠端 HEAD 已直接核對一致，且推送走 connector push-files 路線（不經本地工作樹），髒／落後的工作樹不會污染推送內容。本輪未修改 clone 內容，僅唯讀核查 |
| 4 | 任務頁可讀性 | `browser.open` 讀取 https://chatgpt.com/space/page_717b62ce6f648191a1e9305560ab855a | **不可讀**：僅見登入牆（頁面只顯示 ChatGPT 登入提示 "OR"），故以本任務書為準；見 §5 歸檔說明 |

## 4. 阻斷與待決策

### 4.1 推送待批准
- 本輪交付尚未推送。推送前須重新確認遠端 research/data-sources HEAD 仍為 `381431421be29d197f67ab52f4860266209ce39b`（若已推進，停止並回報）；核對 staging 區 9 檔 SHA-256 與本回報 §2 一致；以 push-files 路線一次推送 `docs/research/2026-12-09-SRC-VALIDATION-R01-A/` 9 檔至 research/data-sources（新提交只允許進該分支；不得合併 main、rebase、force push 或修改正式分支；推送授權卡片超時則保留成果、不反覆重試，等重新批准）。
- 推送後以 connector 逐檔讀回新提交的 blob SHA，與本地 SHA-256 核對一致（以讀回內容重算 SHA-256 為準）。

### 4.2 待決策（沿用既有）
- D-SRC-01～D-SRC-07、Berriz D-B-01～D-B-04、D11 凍結、D26、DATA-04 BLOCKED、正式採集 NO-GO 均維持。
- R02-ERRATA 未決項仍在：DECISIONS.md 行數 493／494 差異待 PM reconciliation（本輪不引用 R02-04 的行號主張）。
- SV-04-P01 未決假設：auto-berriz-2884 消失的另一假設（47a5a25 運行時公告源未返回 2884）仍為 UNVERIFIED，須 Actions 日誌核查（本機 `gh` 未授權，未能拉取）。

### 4.3 異常
- 本地 clone 落後遠端基線（HEAD `d6b4188` vs `38143142`）及工作樹不乾淨（R02 回報 §4.1 已記載的先前輪次 staging 狀態），已記錄於 §3；推送路線不經本地工作樹，故不構成停止條件，但提請 PM 知悉。
- 任務頁不可讀（見 §3 item 4、§5）。

## 5. 任務頁歸檔說明

- 任務頁 https://chatgpt.com/space/page_717b62ce6f648191a1e9305560ab855a 為 ChatGPT Space 頁面，本環境無法直接寫入；以 `browser.open` 讀取亦僅見登入牆，無法讀取任務頁內容，故本輪以任務書為準。
- 改以提供固定提交連結、檔案清單及 SHA 供歸檔：基線固定提交 `381431421be29d197f67ab52f4860266209ce39b`；待推送目錄 `docs/research/2026-12-09-SRC-VALIDATION-R01-A/`（research/data-sources 分支）；檔案清單及 SHA 見本回報 §2 及 `SV-MANIFEST.md`（SHA-256 `24a4b6083341d22e4da6ae6773d4f82c2a48e2641c472c671a9a7bc304155e7a`，2,274 bytes）。歸檔寫入請 Codex Local 於實測後執行。

## 6. 限制遵守聲明

僅準備樣本及驗收依據；未修改工程實作、正式採集器、Actions、前端、正式資料庫、migration、Supabase；未合併 main、部署、遠端 migration、付費、申請 API Key、觸發 Actions；未進行真實採集、未發起新 API 請求、未探測受限制端點（含 JYP robots.txt 禁止的 `/api/`、`/_next/`）；未新增研究來源（全部樣本引既有研究已核實實例或明確標註的合成樣本）。Berriz D26 維持，Weverse／FANS 自動化限制維持，DATA-04 維持 BLOCKED，正式採集維持 NO-GO。R01／R02 原有檔案未修改。InstaBox 自報完成不等於 PM 驗收通過；夾具、矩陣、SHA 及固定提交均須由 PM 獨立核查。完成後停止，等待 PM 指令。
