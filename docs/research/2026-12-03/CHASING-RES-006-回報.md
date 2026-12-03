# CHASING-RES-006 回報（合併版）

- 任務 ID：CHASING-RES-006
- 研究日期：2026-12-03
- 執行主機：InstaBox（Linux Debian 持久環境）
- 基準研究 HEAD：`06b9eeb28b30a7ac70645e1b8aaa15106534f841`
- 研究基準：`868162299feda772205f27cf99b6023d06241bda`
- 研究分支：`research/data-sources`
- 狀態：RESEARCHED / PENDING REVIEW（未標記 APPROVED）
- 重用 RES-001～005 成果，不重做既有研究。

## 任務概覽

目標：解決 CHASING 由 IVE 單團採集擴展至多團體、多成員及跨平台公開線下活動的架構問題。

研究文件清單（本輪新增，皆在研究目錄 `~/workspace/research/chasing-res-001-004/`，歸檔於分支 `research/data-sources` 的 `docs/research/2026-12-03/`）：

- R06-01-身份原型補正.md — 藝人身份原型補正、UUID 核對、14 個測試夾具
- R06-02-採集架構審計.md — 現有採集架構唯讀審計（00515f78）
- R06-03-Source-Registry.md — 多藝人 Source Registry 設計
- R06-04-三團跨平台可行性.md — IVE、aespa、TWICE 跨平台可行性研究
- R06-05-Event-Registry.md — Event Registry 與去重
- R06-06 UI-DATA-CONTRACT.md（檔名 `UI-DATA-CONTRACT.md`）— 共用資料契約，供 UI V2 使用
- R06-07-擴展與成本評估.md — 3／10／30／50／100 團體擴展成本
- prototype/artists-v2.json — 補正版藝人身份原型（schema_version res-006-r06-01-prototype-2）
- prototype/fixtures/fixtures.json — 14 個獨立測試夾具
- prototype/source-registry.json — Source Registry 配置原型（registry_version res-006-prototype-1）
- 本文件 CHASING-RES-006-回報.md — 合併回報

## 1. R06-01｜藝人身份原型補正

- 七筆 UUID 皆為有效 UUID v4、唯一、與 artist_id 一一對應（人工靜態逐字核對版本位與 variant 位）。
- members／member_of 原已使用 artist_id slug 且雙向一致；統一規則：**關聯一律用 artist_id slug，uuid 只作內部唯一鍵，不出現在關聯欄位**（同理適用 Event.artist_ids、legacy_mapping、user_follows／posts 的 star_id 值域）。
- MBID、QID 可同時缺失仍可建檔：v2 以 `external_id_policy` 補上規則，雙缺須標 `unverified`（單缺至多 `partial`），雙缺標 `verified` 為 FAIL；缺失欄位一律用 null，不得用空字串。
- RES-005 驗證腳本覆蓋缺口（靜態閱覽所得）：UUID／MBID 正則不檢查版本位；日期只用正則（`2004-13-40` 可通過）；`member_of` 硬編為 `['ive']`，無通用關聯目標存在性檢查；無 per-record `status` 欄位；無狀態一致性檢查；`debut_date_candidates`、`redirects`／`previous_ids` 形狀皆未檢查。v2 補上每筆 `status`（七筆皆 `active`，為 R06-01 新增欄位）與 `identity_checks`。
- 測試夾具 14 案：預期 PASS 4 案（FX-01 同名兩人、FX-02 改名、FX-04 已處理合併、FX-05 MBID＋QID 雙缺），預期 FAIL 10 案（FX-03 未處理合併、FX-06 非 v4 UUID、FX-07 重複 uuid、FX-08 member_of 懸空、FX-09 日期 2004-13-40、FX-10 單向關聯、FX-11 關聯誤用 uuid、FX-12 Event.artist_ids 誤用 MBID、FX-13 redirects 自指、FX-14 空字串外部 ID）。
- 限制：腳本執行受執行風險檢查限制未跑，改以靜態核對；UUID v4、日期真實性、夾具預期 verdict 皆未經腳本實跑，正式採用前須以 JSON 解析＋驗證腳本實跑覆核。Event.artist_ids 無實例可核對，標 UNVERIFIED。(G)I-DLE slug 不一致（`artists.json` 用 `gidle`，補充架構文件 §8.3 寫 `(g)i-dle`），待定案。

## 2. R06-02｜現有採集架構審計

審計對象為 v0.2-accounts-sync HEAD 00515f78（唯讀工作樹），全文閱覽 `scripts/fetch-events.mjs`（約 885 行）、`data/events.json`／`data/curated-events.json` 前 60 行、`data/state.json`、workflow、`ARCHITECTURE.md`、migration 0002／0012。

- **採集層是 IVE 專用單藝人腳本**：7 個來源函式各自寫死 IVE 帳號／頻道 ID／Berriz `communityId=7`／官網網址；`main()` 輸出 `stars: ['IVE']` 寫死；`makeAutoEvent` 寫死 `category: 'Kpop'` 與 `vote_url`（mubeat.tv）；workflow env 只接 4 個變數，`X_USERNAME` 等在 Actions 下永遠取預設值；workflow 檔頭「新聞 RSS」註解已過時，腳本內無 RSS 來源。
- **最先壞的三處**：（a）`state.json` 僅 3 鍵（`xUserId`／`xSinceId`／`igLastCheck`，快照當下全為 null），無藝人／來源命名空間，第二位藝人接入即覆寫 X 游標；（b）`event_id` 無藝人命名空間，`auto-berriz-cal-<id>` 等平台 ID 的跨社群唯一性未驗證，重號會被 `dedupe` 靜默丟棄；（c）收藏快照的 KST 假設：純 `HH:MM` 一律以 `Asia/Seoul` 換算，台北等非 UTC+9 場館的快照時間會存錯 1 小時（非存 NULL，且狀態仍為 `active`）；反之 Berriz 日曆的真實 KST 時間因寫成 `"15:10 KST"` 字串、不符回填正則，快照時間存 NULL。
- **時間模型無時區欄位**：`date`／`time` 皆為時區裸字串，KST 只是註解與換算函式的隱含約定；`fetchIveSite` 把 `date` 當 UTC 午夜做窗口過濾，與 Berriz 的 KST 語義不一致。
- **費用控制僅單藝人夠用**：X `since_id`、YouTube 每小時 1 次、IG 每 2 小時 12 條皆為固定常量，無總預算、無告警；Apify token 置於查詢字串。
- **每小時必提交**（已驗證的邏輯推導）：`payload.updatedAt` 每次重寫，`data/events.json` 每小時必有 diff，workflow「有變化才提交」實際每小時都會提交。
- **event_id 相容風險 6 項（R1–R6）**：重號靜默丟失、人工 ID 無格式強制、收藏／個人行程為懸空參照（無外鍵，ID 改版即斷鏈，回填會誤記 `removed`）、快照「首次為準」凍結錯誤快照、共享活動 ID 語義未定、`user_events.linked_event_id` 同樣懸空。RES-005 已定「現有 `event_id` 不變」，新 ID 帶命名空間、舊 ID 凍結留檔。
- 抽象化順序建議：身份與 ID 登記 → 狀態分片 → 時間三層化 → 去重加藝人維度 → 來源參數化 → 前端。
- 待確認 9 項（UNVERIFIED）：events.json 實際條數（ARCHITECTURE.md 稱 148、MEMORY.md 稱 147，未全文計數）、Berriz／Starship ID 跨社群唯一性、前端快照寫入方式與 A03 實作、curated 全文、實際帳單用量、RES-001～004 原文未逐篇細讀、審計基線 HEAD 未以 git 核實、state.json 3 鍵全 null 的原因、前端是否讀取 `stars` 欄位。

## 3. R06-03｜多藝人 Source Registry

四層架構：Artist Registry（RES-005 方案 B）→ Source Registry（藝人與官方來源映射）→ Platform Adapter（每種平台一份共用採集器）→ Collection Engine（排程、節流、重試及狀態管理）。

來源欄位：獨立來源 ID、來源類型（official_platform／official_site／official_social／ticketing）、官方 URL、平台實體 ID、藝人關聯、授權狀態（verified／review_needed／blocked，未核對前一律 review_needed）、費用、更新頻率及可用性。支援同一平台多藝人、同一藝人多平台、公司或主辦方來源涵蓋多藝人（Starship GraphQL 公告板一次回傳旗下全部藝人公告，按 `artist_ids` 逐藝人過濾，不得重複請求）。

原型 `prototype/source-registry.json` 含 7 筆來源：`berriz-ive`（active，免費）、`starship-notice`（active，免費，license review_needed）、`ive-official-site`（degraded，行程頁結構未核實）、`x-ivestarship`（active，$0.005／條）、`youtube-ivestarship`（active，免費額度）、`instagram-ivestarship`（degraded，Apify 付費，非官方抓取風險）、`ticketmaster-discovery`（pending_review，未掛任何藝人，未申請 key）。僅在研究目錄建立 JSON 配置原型，不修改正式採集器。

## 4. R06-04｜三團跨平台可行性研究

| 團體 | 最強公開行程源 | 評級 | 關鍵瓶頸 |
|---|---|---|---|
| IVE | Berriz 公告＋日曆（已知、免登入） | 高——現有架構已覆蓋 | Starship 官網無行程日曆頁；Bubble 付費牆內不可採 |
| aespa | Weverse 公告（免登入可讀） | 中高 | 無公開 Weverse API；條款限個人非商業使用、禁機械存取 |
| TWICE | JYP 官網 Schedule＋Notice（免登入可讀） | 中 | 無團體 Weverse 社區；FANS App 封閉、須登入；官網行程頁疑似 JS 渲染 |

- 直接驗證：Weverse aespa 公告（`weverse.io/aespa/notice/36692`）含 2026-27 SYNK : COMPLaeXITY 首爾場 8/7–8 高尺巨蛋、票價、Melon Ticket 售票、預售／一般售票時間、限購、年齡要求，是三團中單一公告資訊最完整的範例；TWICE 官網 Schedule（`twice.jype.com/schedule`）月曆＋圖例結構已驗證，但文字抓取未提取到具體事件內容，疑似 JS 渲染，須 live browser 實測。
- Weverse 條款紅線：綜合條款明文限個人非商業使用、公司可因「合理懷疑機械存取」拒絕／終止帳號；Concerts 條款禁自動化程式存取伺服器。技術上能讀 ≠ 允許自動採集後公開轉載，須另行合規決策。
- Bubble 三團皆否決：IVE／aespa／TWICE 皆有 DearU Bubble，付費私訊（約 ₩4,500／月／人），TWICE 9 人全訂已超用戶月預算 ¥200，且內容不可採集。
- 現有採集器重用：X、YouTube、IG 可重用（只須更換 handle）；Berriz 兩源僅 IVE；IVE 官網／Starship GraphQL 僅 Starship 系。新增候選 Ticketmaster Discovery API（免費 key、5,000 次／日，補歐美場，但條款不鼓勵每小時定時批量抓取）；Melon／YES24／NOL 皆無公開 API，不得自動搶票，只能人工引用公告連結。
- 文中多處 UNVERIFIED（R06-04 內文標示約 24 處，§8 另列 18 項待確認事項，兩集合高度重疊；「30 處」計數無法重現，見審查報告 Minor-1），含 aespa／TWICE 的 X 數字用戶 ID、YouTube 頻道數字 ID、Ticketmaster attraction ID、Weverse 數字 communityId 等，平台 ID 查不到一律留空。aespa MBID 僅有 setlist.fm 二手標示，未直接呼叫 MusicBrainz API 驗證；TWICE MBID、aespa Wikidata QID 留空。
- 後續須另行安排：TWICE Schedule 頁 live browser 實測、Weverse／Berriz／FANS 條款逐條合規判斷、Ticketmaster key 申請決策。

## 5. R06-05｜Event Registry 與去重

兩層身份：`source_record_id`（`<source_id>:<來源原生 id>`，同一則公告永遠對應同一 ID）與 `event_id`（CHASING 永久活動身份 `evt-<slug>`，延期、取消、改名、場館變更保持不變）。一則公告含多活動／多場次時拆分（每場一筆 Event，`tour_id`／`parent_event_id` 關聯）；多來源指向同一活動分硬匹配／強匹配／弱匹配三層，弱匹配進待核實流程；合併保留較早 `event_id`，被合併筆標記 `merged` 不物理刪除。

現有 event_id 相容映射：現有人工 id 與自動 id 全部保留為 `legacy_event_ids`；遷移期 `data/events.json` 的 `id` 欄位暫不改，對外輸出同時帶新舊 id；禁止用新 `event_id` 改寫現有收藏關聯。測試案例 11 項：合併、拆分、延期、取消、重複公告、同日多場次、平台不同簽售、待核實、跨年撞 id、多藝人同台、團體＋成員同場。

## 6. R06-06｜共用資料契約（UI-DATA-CONTRACT.md，供 UI V2 使用）

契約覆蓋 Artist、Event、Source、Spot、HowToMeetPhase：Artist 與 Event 多對多（`artist_ids: string[]`）；原始公告時間、IANA 時區、UTC、日期精度（`exact`／`date_only`／`month_only`／`unknown`）分開保存；How to Meet 各階段具穩定 `phase_id`；活動日期與參與截止日期分開；藝人參與程度與線下關聯程度獨立，枚舉待產品定案；來源證據、核實狀態、變更歷史及未知值規則（不確定資料一律用 null，不得用空字串）；僅公開合法活動，不收集私人航班、住宿、住址及非公開行程。Spot 支援獨立地點，`spot_id` 獨立存在。

## 7. R06-07｜擴展與成本評估

基線（00515f78）：1 團、7 來源、每小時 Actions、約 147 筆活動（條數 UNVERIFIED，見 R06-02）；X $0.005／條、IG Apify 約 $10／月／團、YouTube 免費額度 10,000 單位／天、Berriz／Starship 免費、Ticketmaster 免費 key 每日 5,000 次；公開倉庫 GitHub Actions 標準 runner 免費（不扣減額度，GitHub 官方計費文件，2026-12-03 搜尋核實）。

| 團體數 | YouTube 單位／天 | X 成本／月 | IG 成本／月 | events.json 估算 |
|---|---|---|---|---|
| 3 | 7,200（72%） | $0.45–1.5 | ~$30 | ~0.4 MB |
| 10 | 24,000（超 2.4 倍） | $1.5–5 | ~$100 | ~1.5 MB |
| 30 | 72,000 | $4.5–15 | ~$300 | ~4.4 MB |
| 50 | 120,000 | $7.5–25 | ~$500 | ~7.4 MB |
| 100 | 240,000 | $15–50 | ~$1,000 | ~15 MB |

硬約束排序：YouTube 免費額度（4 團體即滿）＞ IG 現金成本（線性）＞ events.json 體積（10 團體須拆檔）＞ 維護人力（與 D007「不會後續維護運營」衝突）。建議擴展路徑：先 3 團體驗證 Registry 與分級頻率（MVP），再評估 10 團體；30 團體以上須先解決 YouTube 額度、拆檔與維護人力三件事，否則不擴展；100 團體在無維護人力的前提下不建議。

分級採集頻率（Tier 1 活躍每小時／Tier 2 一般每 4 小時／Tier 3 休眠每日／Tier 0 停更停用）；每來源、每藝人獨立採集狀態；失敗隔離；來源停更監控（超更新頻率 3 倍未成功標 `stale`）；預算上限及自動停用；無資料、資料過期、採集失敗三者區分顯示。所有數字標明證據、假設及未確認事項；2–4 天工期及零新增費用保留為初步估算。

## 8. 驗證結果

- R06-01：七筆 UUID 人工靜態核對皆為有效 v4 且唯一；14 個夾具預期 PASS 4、FAIL 10，**未經腳本實跑**（執行風險檢查限制），正式採用前須實跑覆核。
- R06-02：唯讀審計，閱覽 fetch-events.mjs 全文、state.json 全文、workflow 全文、ARCHITECTURE.md 全文、migration 0002／0012 全文；行號為分段閱讀推算，以「約」標示。
- R06-04：公開網頁研究，Weverse aespa 公告與 TWICE 官網 Schedule 以 `browser.open` 直接讀取；30 處 UNVERIFIED。
- R06-03／R06-05／R06-06／R06-07：設計研究，數字皆標證據／假設／UNVERIFIED；未修改正式檔案。
- 本輪未執行任何程式碼、未在任何倉庫內跑 git 指令、未執行驗證腳本；所有「核對通過」皆為靜態閱覽＋人工核對，非腳本執行輸出。正式採用前須獲准執行驗證腳本實跑一次。

## 9. 限制

- 只含 IVE＋六名成員的身份原型；s2–s10 各團 MBID／QID 尚未實查；aespa MBID 僅二手來源，TWICE MBID、aespa QID 留空。
- TWICE 官網 Schedule 事件內容未完整提取（疑似 JS 渲染）；Weverse／Berriz／FANS 條款未逐條合規判斷。
- 收藏快照 KST 假設的修復（R06-02 §3）與 `snapshot_status` 更新路徑（A03）是否已實作未確認。
- events.json 實際條數（147／148）與實際檔案大小未核實；單次 Actions 執行實際耗時未量測。
- 2–4 天工期及零新增費用保留為初步估算。
- 獨立審查完成（CHASING-RES-006-審查.md）：Blocker 0 項、Major 2 項、Minor 6 項；Major-1（Registry 三筆 license_status 高估）與 Major-2（夾具預期 PASS 與完整規則集不一致）已於推送前修正，Minor-1～6 同批以文字修正；審查發現的 Berriz 條款第 8 條已登記於 §10。

## 10. 授權證據（分開記錄）

- **資料授權**：MusicBrainz 核心數據 CC0；Wikidata 結構化數據 CC0；MusicBrainz 補充數據 CC BY-NC-SA 3.0（本輪未收錄）。
- **API 使用條款**：MusicBrainz Web Service 免費免 key，限流 1 req／秒／IP，須有意義 User-Agent；Wikidata `wbgetentities` 免費免 key，每次最多 50 個 id；Ticketmaster 條款見 E2（第 10 條風險已記錄）；Weverse 條款限個人非商業使用、禁機械存取；Berriz 條款全文未逐條核對。**審查新增發現（2026-12-03）**：Berriz 條款頁（`statics.berriz.in/policy/en/terms_250630.html` 前 201 行）第 8 條第 1 項僅供個人非商業使用、第 8 條第 3 項第 2 款禁未經授權複製或散布內容、第 8 條第 3 項第 7 款禁未經授權存取伺服器或網路系統、第 4 條第 4 項公司可因不當系統存取拒絕申請或終止合約；現行每小時自動抓取 Berriz 公告／日曆並公開轉載的作法在條文字面上已有直接衝突跡象，須另行合規決策；Registry 原型三筆來源的 `license_status` 已由 `verified` 更正為 `review_needed`（見審查 Major-1）。Kuromi 授權未驗證，標 UNVERIFIED。
- **圖片授權**：本輪不含任何圖片，須另行逐張核實，不得假設可自由使用。

## 11. 後續整合建議

1. 批准本研究與方案 B 後，MVP 先做 3 團體（IVE＋aespa＋TWICE）驗證 Registry 與分級頻率：以 `prototype/artists-v2.json` 與 `prototype/source-registry.json` 為初版靜態原型，不動資料庫、不啟用正式採集。
2. TWICE Schedule 頁 live browser 實測、Weverse／Berriz／FANS 條款逐條合規判斷、Ticketmaster key 申請決策，三項須先完成再決定 aespa／TWICE 來源是否啟用。
3. 收藏快照 KST 假設修復與 A03 `snapshot_status` 更新路徑核實，列為正式實作前置條件。
4. 10 團體擴展前須先解決 YouTube 免費額度（降頻或分級）與 events.json 按藝人拆檔；30 團體以上另須解決維護人力（與 D007 衝突）。
5. 正式 schema 變更（`star_id` 更名為 `artist_id`、新增 `artists`／`event-registry` 表）須另立任務與 migration。
6. 產品方定案事項：`participation_level`／`offline_relevance` 枚舉值、`spot_id`／`venue_id` 命名與去重規則、`event_id` slug 生成規則與 `tour_id` 分配規則、每來源每月費用上限數字。

## 12. 交付與核對

歸檔至 research/data-sources 分支 `docs/research/2026-12-03/`。

- **推送狀態（2026-12-03 約 02:28 UTC）**：推送授權卡片因用戶休息而超時（`approval_expired`，approval_id `connector-attempt-d0b6a02f5919140cafebb700613a77947b6d8b6380f260574e05c661d11db056`），推送未執行；遠端 `research/data-sources` HEAD 經 GitHub API 再次核對仍為 `06b9eeb28b30a7ac70645e1b8aaa15106534f841`（RES-005），未變動。全部已修正成果、審查證據及待推送內容完整保留於研究目錄與 clone 樹，**不重試、不重做測試、不重新生成檔案**，等用戶醒來重新批准同一推送。推送命令與路徑檔已備妥（`/tmp/res006-paths.txt`，12 條路徑；本地 blob SHA 見 `/tmp/res006-blob-sha.txt`），重推時沿用。
- 推送完成後再填寫：遠端 commit SHA、12 份檔案的遠端 blob SHA（須與本地 hash-object 值逐一核對一致）、main 與 v0.2-accounts-sync HEAD 未變動確認。

原有研究文件未改動；main（c9a49c72）與 v0.2-accounts-sync（00515f78）未動；未修改正式前端、採集器、data/events.json、Actions、migration、Supabase；未接入付費服務、未部署、未合併。完成後停止，等待多藝人採集架構決策及正式實作批准。
