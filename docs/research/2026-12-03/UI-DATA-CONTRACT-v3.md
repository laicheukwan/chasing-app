# UI-DATA-CONTRACT-v3.md（CHASING-RES-008-W2，UI V2 共用資料契約 v3 草案）

- 任務 ID：CHASING-RES-008-W2（任務 6：完善 UI V2 資料契約草案及三組藝人線下活動覆蓋矩陣）
- 研究日期：2026-12-04
- 工作目錄：`~/workspace/research/chasing-res-001-004/`
- 基準：研究分支 `research/data-sources` HEAD `e8edd4203a7565a552e758d0e1191840b1db66d9`
（任務給定；D12–D18 已批准，D15 研究 Event＋Session UUID 分層僅隔離原型，D17 完善 UI V2
資料契約草案暫不正式接入；D11 繼續凍結，F-14 正式身份契約不得實作）
- 狀態：RESEARCHED / PENDING REVIEW（未標記 APPROVED）
- 性質：資料契約**草案**，供 UI V2 原型使用。**不修改正式 schema、正式前端、正式 `data/events.json`
或 Supabase；不正式接入**；正式 schema 變更須另立任務與 migration。
- 前版：RES-007 版 `UI-DATA-CONTRACT-v2.md`（任務 CHASING-RES-007-C，研究日期 2026-12-04，
基準研究 HEAD `c39e861b9d6b555f653cf67d61e9cf6e1e8b474e`）。本版以前版為基礎修訂，
修訂對照見 §10；**粗體**為本版新增或修訂處。
- 本版新增依據：RES-008 任務 2（`prototype/artists-v4.json`，22 筆身份驗證，見 R08-02）、
D15 Event＋Session UUID 分層研究、R08-06 線下活動覆蓋矩陣。

## 0. 讀法

- `required`：UI 必須能處理（缺失時按「未知值規則」顯示，不得當機）。
- `nullable`：可為 null；null 表示「未確認／未知」，不得用空字串代替。
- `verification_status`：`verified`／`partial`／`unverified`／`pending_review`；非 `verified` 的筆，UI 須顯示「待核實」。
- **關聯鍵**：本版沿用 v2 定案——**關聯一律用 UUID**（`artist_uuid`／`event_uuid`／`phase_uuid`／
**`session_uuid`**／`spot_id`）；slug（`artist_id`／`event_id`／`phase_id`／**`session_id`**）為穩定別名，
僅供顯示與查詢入口，不得作關聯值。**UUID 為永久關聯鍵的正式採用仍待 PM 定案（D11 凍結中）；
v3 僅為研究原型契約，正式切換涉及 user_follows／posts／Event.artist_ids 的遷移，見 R07-01 §5。**
- **Event＋Session 分層（D15）**：本版新增 §2A Session 實體，**僅隔離原型**；正式契約待審批。
Event 為「活動」（如一次巡演、一張專輯的簽售系列），Session 為「場次」（如巡演的某一站、
某一日、某一場）。單場活動可只有一個 Session；多場活動必須拆 Session，不得把多場時間
擠進同一組 `starts_at_utc`／`ends_at_utc`。
- 所有日期時間皆以 UTC 儲存，顯示時由前端轉 KST／CST；原始公告文字另存，不得只存轉換後的值。
- **僅公開合法活動，不收集私人航班、住宿、住址及非公開行程。** 禁止欄位清單見 §8。

## 1. Artist（藝人）

來源：RES-008 `prototype/artists-v4.json`（schema_version res-008-r08-02-prototype-4）；
身份層規則見 R07-03 §3、R08-02。

| 欄位 | 類型 | 規則 |
|---|---|---|
| `artist_uuid` | string（UUID v4），required | Artist 永久關聯鍵；全部關聯一律用此值。與 `artist_id` 一一對應，皆必填、皆全域唯一。v4 共 22 筆（IVE 7／aespa 5／TWICE 10），既有七個 IVE UUID 全部保留。 |
| `artist_id` | string，required | CHASING 自有穩定別名 slug（小寫 ASCII，如 `ive`、`anyujin`、`rei-liz`），一經分配永久不變；改名、合併不改此欄。供顯示與查詢入口，查詢時經對照表解析為 `artist_uuid` 後才作關聯；不得直接寫入關聯欄位。 |
| `type` | enum，required | `group`／`person`／`subunit`。 |
| `status` | enum，required | `active`／`merged`／`disbanded`。被合併筆標記 `merged`，不物理刪除，MBID／QID 清空並移入 `previous_ids`。22 筆原型皆為 `active`。 |
| `names.en` | string，required | 官方英文名。 |
| `names.ko` | string，required | 韓文名。 |
| `names.zh` | string，nullable | 中文名；未核實留空（v4：TWICE 九名成員皆有 Wikidata zh 標籤；aespa 成員僅 NINGNING 有）。 |
| `names.sort_name` | string，nullable | 排序用名。 |
| `aliases` | string[]，required | 別名；改名後舊名移入此處。別名不具身份效力，僅供顯示／搜尋。 |
| `date_of_birth` | string（YYYY-MM-DD），nullable | 團體為 null；未核實留空。v4：19 名成員皆有 Wikidata P569 已驗證值。 |
| `debut_date` | string（YYYY-MM-DD），nullable | 未核實留空；Wikidata P571 雙值案例（IVE 2021-12-01／2021-11-02）須人工判定後才填。 |
| `debut_date_candidates` | string[]（YYYY-MM-DD），nullable | 出道日候選值（如 P571 雙值）；有歧義時 `debut_date` 留空不猜，候選值列於此欄。v4：aespa 候選 `2020-10-26`（成立日）、TWICE 候選 `2015-07-07`（成團日），皆非出道日。 |
| `member_of` | string[]（artist_uuid），required | 成員所屬團體（UUID 陣列）；團體為空陣列。 |
| `members` | string[]（artist_uuid），required | 團體成員（UUID 陣列）；個人為空陣列。與 `member_of` 須互相一致。 |
| `members_slugs`／`member_of_slugs` | string[]（artist_id），nullable | 顯示用唯讀 slug 陣列，僅供前端顯示與除錯對照；不得作關聯值，不得寫入關聯欄位。 |
| `part_of` | string[]（artist_uuid），nullable | 小分隊所屬團體（UUID 陣列）。 |
| `external_ids` | object，required | 全部欄位可為 null：`musicbrainz_mbid`、`wikidata_qid`、`spotify_artist_id`、`apple_music_artist_id`、`youtube_channel_id`、`melon_artist_id`、`x_handle`、`instagram_handle`。MBID 與 QID 可同時缺失，缺失仍可建檔；此時 `verification_status` 必須為 `unverified`。**v4 驗證現況（R08-02）：Layer 1（MBID／QID）22／22 已驗證；Layer 2（Spotify／Apple／YouTube／Melon）45／88 欄已驗證，未驗證者為 null。** |
| **`layer_verification`** | **object，nullable** | **分層驗證記錄（v4 新增，RES-008 任務 2）：`layer1`／`layer2`／`layer3` 各含 `status`、`verified_at`、`method`、`sources`；`layer2` 另含 `verified_count`／`total_slots`／`verified_fields`／`unverified_fields`。成員的 `layer3.status` 為 `not_applicable`。本欄為研究原型欄位，正式採用待 PM 定案。** |
| **`layer3`** | **object，nullable** | **粉絲平台身份對照（v4 新增，僅團體筆）：`berriz_community_id`（IVE=`7`）、`weverse_community_slug`（aespa=`aespa`）、`fans_community_slug`（TWICE=`twice`），各附 `*_note`（驗證方式／不在籍說明）；不在籍平台為 null，須附已驗證不存在的註記，不得與「未核實」混淆；Weverse／FANS 數字 communityId 未公開揭露，留 UNKNOWN。成員筆為 null。本欄為研究原型欄位，正式採用待 PM 定案。** |
| `previous_ids` | array，required | 外部 ID 變更歷史（舊值、變更日期、原因、來源）；不刪除歷史。 |
| `redirects` | array，required | 合併記錄（`merged_from`、`merged_at`，每項須含 `redirect_to` 指向主筆的 `artist_uuid`）；被合併筆標記 `status: merged`，不物理刪除。重定向不得自我指向、不得成環，終點須為現存 `active` 紀錄；多重合併須壓平為 1 跳（見 R07-03 §6.3）。 |
| `verification_status` | enum，required | `verified`／`partial`／`unverified`。雙缺 MBID／QID 時必須為 `unverified`；單缺時至多為 `partial`。**v4：22 筆皆為 `verified`（MBID＋QID 雙全）；Layer 2 部分缺失不降級 `verification_status`，改由 `layer_verification.layer2.status`（`verified`／`partial`／`unverified`）表達。** |
| `verified_at` | string（YYYY-MM-DD），nullable | 最後核實日期（Layer 1 核實日期；分層日期見 `layer_verification`）。 |
| `sources` | string[]（URL），required | 每筆至少一個可追溯來源。 |
| `license_notes` | string，nullable | 資料授權說明（CC0／CC BY-NC-SA 等，分開記錄）。 |

UI 規則：`partial`／`unverified` 的藝人顯示「待核實」；外部 ID 缺失時不顯示該平台連結，不顯示「未知平台」；前端顯示藝人名、slug 或官方名，不得顯示 `artist_uuid`（UUID 僅供關聯與除錯查詢，除錯日誌引用 UUID 時須同時附 slug，見 R07-03 §2.2 C-UUID-2R-4）。**Layer 2 未驗證的平台欄位不得顯示為「該藝人無此平台帳號」，只顯示「未驗證」或不顯示該欄（未驗證≠不存在，見 R08-02 §3.3）。**

## 2. Event（活動）

來源：現行 `data/events.json`＋ R06-05 Event Registry；身份層規則見 R07-03 §4；**場次分層見 §2A（D15，僅隔離原型）**。

| 欄位 | 類型 | 規則 |
|---|---|---|
| `event_uuid` | string（UUID v4），required | CHASING 永久活動關聯鍵；收藏、個人行程、F-14 情境鍵後綴的最終目標值（見 R07-03 §7.4）。延期、取消、改名、場館變更、合併皆保持同一 `event_uuid`。**多場活動的各場次共用同一 `event_uuid`，場次區分改用 §2A `session_uuid`，不得為每場另建 Event。** |
| `event_id` | string，required | CHASING 永久活動穩定別名（`evt-<slug>`）；一經分配永久不變。供顯示與遷移期對照用，不再是關聯鍵。遷移期另帶 `legacy_event_ids`（現有人工／自動 id 對照）。 |
| `source_record_ids` | string[]，required | 來源公告身份（`<source_id>:<來源原生 id>`），多對多，掛載目標為 `event_uuid`。 |
| `title` | string，required | 活動標題；改名後舊標題移入 `previous_titles`。 |
| `previous_titles` | string[]，required | 舊標題陣列；改名時舊標題移入此處。 |
| `artist_uuids` | string[]（artist_uuid），required | 多對多：團體活動 `[<ive uuid>]`，成員個人活動 `[<anyujin uuid>]`，多藝人同台並列多者 UUID，團體＋成員同時出現時兩者並列，不互相推導。 |
| `artist_slugs` | string[]（artist_id），nullable | 顯示用唯讀 slug 陣列，僅供前端顯示與除錯對照；不得作關聯值。 |
| `announced_time_raw` | string，required | 原始公告文字（「未公布」／「待確認」／原文時間表述），不得只存轉換後的值。**多場活動的原始時間表述（如「3.21–22」）存於 Event 層；各場精確時間存於 §2A Session。** |
| `timezone_iana` | string，nullable | 所在地 IANA 時區（如 `Asia/Seoul`）；無法確認為 null，不得推測。**多場多地活動時 Event 層為 null（或首場時區，須註明），各場時區以 Session 的 `timezone_iana` 為準。** |
| `starts_at_utc` | string（ISO 8601 UTC），nullable | 可確認的 UTC 時間；無法確認為 null。**多場活動時為首場開始時間（須與 `sessions[0].starts_at_utc` 一致，不得另行推測）；單場活動時與其唯一 Session 的開始時間一致。**前端顯示時由 UTC 轉 KST／CST。 |
| `ends_at_utc` | string（ISO 8601 UTC），nullable | 可確認的活動結束 UTC 時間；無法確認為 null。僅在官方公告明確給出結束時間時填寫，不得推測。**多場活動時為末場結束時間；單場活動時與其唯一 Session 的結束時間一致。** |
| `date_precision` | enum，required | `exact`／`date_only`／`month_only`／`unknown`：日期精度分開保存，`date_only` 不得假裝有時間。`date_precision` 描述 `starts_at_utc`／`date` 的精度；`ends_at_utc` 的精度另以 `end_date_precision`（同枚舉，nullable）記錄，未填 `ends_at_utc` 時為 null。**多場活動時描述首場精度；各場精度以 Session 的 `session_date_precision` 為準。** |
| `date` | string（YYYY-MM-DD），required | 顯示用日期（KST 日期，沿用現行 Berriz 日曆換算規則）；`starts_at_utc` 為 null 時，`date` 仍以公告日期為準並標 `date_precision`。**多場活動時為首場日期；各場日期見 Session。** |
| `time` | string，nullable | 顯示用時間（KST，如「15:10 KST」）；未公布寫「未公布」。**多場活動時為首場時間；各場時間見 Session。** |
| `venue_id` | string，nullable | 關聯 Spot（值為 `spot_id`）。場館變更時更新此欄，`event_uuid` 與 `event_id` 不變。**多場多地活動時 Event 層為 null（或首場場館，須註明），各場場館以 Session 的 `venue_id` 為準。** |
| `city` | string，nullable | 城市；未公布寫「待確認」。**多場多地活動時為首場城市或「多地」，須註明；各場城市見 Session。** |
| `location` | string，nullable | 場地顯示名；未公布寫「待確認」。多場活動時規則同 `venue_id`。 |
| `scope` | string，nullable | 範圍（韓國／亞洲／全球）；現行值保留。 |
| `category` | string，required | 現行 `Kpop`；多藝人擴展後仍為 `Kpop`，不另分。 |
| `type` | string，nullable | 活動類型（演唱會／簽售會／見面會／打歌舞台／頒獎禮等）；枚舉待產品定案前以字串記錄。**線下活動覆蓋矩陣（R08-06）建議的六類線下類型（簽售／見面會／演唱會／快閃／展覽／公開錄製／其他）為分析用分類，尚未定案為 `type` 枚舉，見 §10 V3-09。** |
| `participation_level` | enum，nullable | 藝人參與程度；與 `offline_relevance` 獨立，不互相推導；**枚舉值定案建議見 §9（待批准），定案前為 null。** |
| `offline_relevance` | enum，nullable | 線下關聯程度；獨立欄位；**枚舉值定案建議見 §9（待批准），定案前為 null。** |
| `ticket_status` | enum，nullable | 售票狀態；**枚舉值定案建議見 §9（待批准），定案前為 null。**候選值（僅供產品參考，不得逕行採用）：`not_yet`／`on_sale`／`sold_out`／`not_applicable`／`unknown`。**多場活動時 Event 層為總覽狀態（任一場次開售即不得記為 `not_yet`，須以最「可參與」的場次狀態為準並註明，見 §9）；各場狀態見 Session 的 `ticket_status`。** |
| `ticket_sale_starts_at_utc` | string（ISO 8601 UTC），nullable | 售票開始時間（UTC）；無法確認為 null，不得推測。 |
| `ticket_sale_ends_at_utc` | string（ISO 8601 UTC），nullable | 售票截止時間（UTC）；無法確認為 null，不得推測。售票截止與活動日期分開保存，不得互相推導。 |
| `participation_deadline_utc` | string（ISO 8601 UTC），nullable | 活動參與（報名／抽選／入場申請）的總截止時間（UTC）；為 Event 層的總覽欄位，各階段截止見 §5 `deadline`，**各場截止見 §2A Session 的 `participation_deadline_utc`**。無法確認為 null，不得推測。活動日期與參與截止日期分開保存，不得互相推導、不得以活動日期冒充截止日期。 |
| **`sessions`** | **array（Session，見 §2A），required** | **所屬場次陣列；單場活動含一個 Session；多場活動每場一個 Session。Event 層的時間／場館／城市總覽欄位須與 `sessions` 一致（首場／末場規則見各欄），不得另行編造。無場次資訊的活動（如僅知月份）可為空陣列並標 `date_precision: month_only`，不得虛構 Session。** |
| `status` | enum，required | `active`／`cancelled`／`changed`／`merged`；取消不刪除，前端顯示「已取消」。**多場活動時 Event 層狀態為總覽（全部場次取消才記 `cancelled`；部分取消記 `changed` 並於 Session 層標示，見 §2A）。**注意：RES-005《共用資料模型補正》§1 的枚舉含 `removed`，那是收藏快照 `snapshot_status` 的狀態語義，不屬 Event 本身；Event 層的合併狀態用 `merged`，兩者分工不同，不得混用。 |
| `tags` | string[]，required | 現行標籤保留（「自動抓取」「待核實」「簽售會」等）。 |
| `ticket_url` | string，nullable | 購票／來源連結。 |
| `platform` | string，nullable | 簽售承辦平台；認不出寫「待確認」，不猜。 |
| `source_url` | string，required | 來源連結（官方公告優先）。 |
| `evidence` | array，required | 來源證據陣列：每項含 `source_record_id`、`source_url`、`captured_at`（ISO 8601 UTC，證據抓取／核實時間）、`note`（nullable，證據說明，如「公告原文截圖」「售票頁」）。每筆 Event 至少一項證據；證據與 `source_url` 的區別在於 `evidence` 為可稽核的逐條記錄（含抓取時間），`source_url` 為主要來源連結。 |
| `first_seen_at` | string（ISO 8601 UTC），required | 首次發現時間。 |
| `verification_status` | enum，required | `verified`／`partial`／`unverified`／`pending_review`；自動抓取未核實的為 `partial`。 |
| `history` | array，required | 變更歷史（延期、取消、改名、場館變更、合併、拆分，附時間與來源）。合併須附被合併筆 `event_uuid`（見 R07-03 §6.2）；改名須附舊標題；延期須附舊日期（舊日期保留在 history，不刪除）。**場次級變更（單場延期／取消／換場館）記於 Session 的 `history`，並於 Event `history` 摘要一筆，兩者以 `session_uuid` 互相參照。** |

UI 規則：`status: cancelled` 顯示「已取消」；`starts_at_utc` 為 null 時顯示「未公布」，不得顯示推測時間；`verification_status` 非 `verified` 顯示「待核實」；`ticket_sale_ends_at_utc`／`participation_deadline_utc` 為 null 時顯示「未公布」，不得以活動開始時間冒充截止時間；收藏快照沿用現行 11 個 `snapshot_*` 欄位，活動取消或時間變更時舊快照不得誤顯示為有效最新資訊。合併後的活動：指向被合併 `event_uuid` 的收藏在遷移完成前不得失效，遷移時以 Registry 對照表逐筆轉為主筆 `event_uuid`（見 R07-03 §7.6 M-04）。**多場活動的 UI 須以場次列表呈現（每場一行：日期、時間、城市、場館、狀態），不得只顯示首場時間；單場取消的場次行顯示「該場已取消」，不得使整場活動看似取消。**

## 2A. Session（場次）

來源：D15 Event＋Session UUID 分層研究（RES-008）；場次概念沿用 R06-05 Event Registry 的
「多場次活動須與開始時間分開保存」要求（v2 §2 `ends_at_utc`）。**本節全部欄位為草案，
正式契約待審批；現行 `data/events.json` 尚無 Session 資料，不得據此改寫正式資料。**

| 欄位 | 類型 | 規則 |
|---|---|---|
| `session_uuid` | string（UUID v4），required | 場次永久關聯鍵；收藏、個人行程連結到指定場次時用此值。場次延期、取消、換場館皆保持同一 `session_uuid`；場次拆分（如一日加場）時新場次取新 UUID，舊場次保留並記入 `history`。 |
| `session_id` | string，required | 穩定場次別名（`evt-<slug>-session-<n>`，`<n>` 為場次序號，自 1 起按時間排序）；場次改名、時間變更保持不變。供顯示用，不再是關聯鍵。 |
| `event_id` | string，required（值為所屬活動的 `event_uuid`；顯示層可另附 `event_id` 別名） | 所屬活動。 |
| `session_index` | integer，required | 場次序號（1 起，按開始時間排序）；加場時插入序號須重排並記入 `history`，`session_uuid` 不變。 |
| `title` | string，nullable | 場次標題（如「首爾 Day 2」「大阪 Day 1」）；無官方場次名時為 null，不得編造。 |
| `announced_time_raw` | string，nullable | 場次原始公告文字；無場次級原文時為 null（沿用 Event 層原文）。 |
| `timezone_iana` | string，nullable | 場次所在地 IANA 時區；無法確認為 null，不得推測（場館時區規則見 v2 §4 F-KST-03）。 |
| `starts_at_utc` | string（ISO 8601 UTC），nullable | 場次開始 UTC 時間；無法確認為 null。 |
| `ends_at_utc` | string（ISO 8601 UTC），nullable | 場次結束 UTC 時間；僅官方明確給出時填寫，不得推測。 |
| `session_date_precision` | enum，required | 場次開始時間精度（同 `date_precision` 枚舉：`exact`／`date_only`／`month_only`／`unknown`）。 |
| `session_end_date_precision` | enum，nullable | 場次結束時間精度（同枚舉）；未填 `ends_at_utc` 時為 null。 |
| `date` | string（YYYY-MM-DD），required | 場次顯示用日期（KST 日期）；`starts_at_utc` 為 null 時以公告日期為準並標精度。 |
| `time` | string，nullable | 場次顯示用時間（KST）；未公布寫「未公布」。 |
| `venue_id` | string，nullable | 場次場館（值為 `spot_id`）；換場館時更新此欄，`session_uuid` 不變。 |
| `city` | string，nullable | 場次城市；未公布寫「待確認」。 |
| `location` | string，nullable | 場次場地顯示名；未公布寫「待確認」。 |
| `status` | enum，required | 場次狀態；**枚舉值定案建議見 §9（待批准）**，草案候選：`scheduled`／`postponed`／`cancelled`／`completed`／`merged`／`unknown`。場次取消不刪除，顯示「該場已取消」；`completed` 僅於場次結束後由時間推導或官方確認後標示，不得提前標示。 |
| `ticket_status` | enum，nullable | 場次售票狀態；枚舉值同 Event 層 `ticket_status`（定案建議見 §9，待批准），定案前為 null。場次級狀態優先於 Event 層總覽狀態顯示。 |
| `participation_deadline_utc` | string（ISO 8601 UTC），nullable | 場次參與（報名／抽選／入場申請）截止時間（UTC）；無法確認為 null，不得推測。與 Event 層總截止、各階段 `deadline` 分開保存，不得互相推導。 |
| `source_url` | string，nullable | 場次資訊來源；無場次級來源時為 null（沿用 Event 層 `source_url`）。 |
| `history` | array，required | 場次變更歷史（延期、取消、換場館、加場，附時間與來源）。 |

關聯：Event 1 ── n Session（`sessions: []`，掛在 Event 下，不獨立成表；個人行程可連結到
活動＋指定場次，活動用 `event_uuid`、場次用 `session_uuid`、階段用 `phase_uuid`）。
UI 規則：場次時間精度分開保存（僅有日期的場次不得顯示假裝精確的時間）；場次截止為 null
時顯示「未公布」，不得以活動開始時間冒充。

## 3. Source（來源）

來源：R06-03 `prototype/source-registry.json`；合規狀態見 resume-C 合規矩陣（Berriz、Weverse、FANS 等來源的自動存取／儲存／再發布限制，本契約不改變任何來源的合規狀態）。

| 欄位 | 類型 | 規則 |
|---|---|---|
| `source_id` | string，required | 獨立來源 ID（如 `berriz-ive`、`x-ivestarship`），全域唯一。 |
| `source_type` | enum，required | `official_platform`／`official_site`／`official_social`／`ticketing`。 |
| `platform` | string，required | 平台名（如 `berriz`、`x`、`youtube`）。 |
| `adapter` | string，required | 共用採集器名（如 `berriz-adapter`），參數來自 Registry，不寫死帳號。 |
| `official_url` | string，required | 官方 URL。 |
| `platform_entity_id` | string，nullable | 平台實體 ID（如 Berriz communityId `7`、YouTube 頻道 ID、X 帳號名）；查不到留空，禁止猜測。**v4 已驗證：Berriz IVE=`7`；Weverse aespa 數字 communityId 未公開揭露（UNKNOWN）；FANS TWICE 數字 communityId 未公開揭露（UNKNOWN）。** |
| `artist_ids` | string[]（artist_uuid），required | 關聯藝人（UUID 陣列）；公司／主辦方來源可掛多藝人。顯示層可另附唯讀 `artist_slugs`。 |
| `credibility` | enum，required | 來源可信度：**定案建議見 §9（待批准）**，草案值：`official`（官方平台／官網／官方社群帳號）／`authorized_partner`（官方授權合作方，如官方售票方）／`secondary`（非官方但可查證的二手來源，僅作交叉核對，不得作行程事實的唯一來源）／`unverified`（未核實）。行程事實仍以 Berriz／官方公告為準；MusicBrainz、Wikidata、Kuromi 不作行程事實來源（沿用 RES-005 共用資料模型補正 §1）。 |
| `license_status` | enum，required | `verified`／`review_needed`／`blocked`；未核對前一律 `review_needed`。 |
| `license_note` | string，nullable | 授權狀態的條文依據與核查日期（如「Berriz 條款第 8 條，核查 2026-12-04」）；`license_status` 為 `blocked` 時必填。 |
| `cost` | enum，required | `free`／`free_quota`／`paid_per_use`；費用說明見 `cost_note`。 |
| `update_frequency` | string，required | `hourly`／`every_2h`／`daily`；未確認標 UNVERIFIED。 |
| `rate_limit` | string，nullable | 官方限流；未公開標 UNVERIFIED。 |
| `availability` | enum，required | `active`／`degraded`／`pending_review`／`blocked_by_budget`。 |
| `timezone` | string，required | 來源時區（IANA）；Berriz 日曆為 `Asia/Seoul`。 |

UI 規則：`credibility` 為 `secondary`／`unverified` 的來源所提供的行程，UI 須顯示「待核實」；`license_status` 為 `blocked` 的來源不得在 UI 中作為可點擊的採集來源展示（僅作合規記錄）。

## 4. Spot（地點）

來源：RES-005 共用資料模型補正 §2。

| 欄位 | 類型 | 規則 |
|---|---|---|
| `spot_id` | string，required | CHASING 自定主鍵；獨立存在，不須先有活動。命名規則待定案（見 D-07-08）；候選格式為 `spot-<slug>`（如 `spot-seoul-kspo-dome`），須由產品方定案，本版不逕行定案。 |
| `name` | string，required | 地點名。 |
| `name_aliases` | string[]，required | 地點別名陣列（如場館舊名、簡稱）；同場館多名時別名列於此處，不得另建一筆 Spot（去重規則見下）。 |
| `address` | string，nullable | 地址；未公布留空。 |
| `city` | string，required | 城市。 |
| `country` | string，nullable | 國家。 |
| `latitude`／`longitude` | number，nullable | 經緯度；未核實留空。 |
| `timezone_iana` | string，nullable | 所在地 IANA 時區。場館時區為回填與採集換算的事實來源（見 resume-B F-KST-03）：回填與採集一律以活動所屬場館的 IANA 時區換算，不得再以 `Asia/Seoul` 為全域預設；場館未知時 `timezone_iana` 為 null，快照時間存 NULL、原文保留。 |
| `spot_type` | enum，required | `venue`／`fansign_store`／`popup_store`／`meeting_point`；生咖低優先級，暫不建。 |
| `transport_note` | string，nullable | 交通提示（如最近地鐵站、步行時間）；無官方／可核實資訊時留空，不得編造。 |
| `source` | string，nullable | 地點資料來源。 |

UI 規則：Spot 可獨立建立、獨立瀏覽，不依賴活動；同一地點可被多個活動共用；去重規則（同場館多名、連鎖店分店）待確認（D-07-08），UI 不得自動合併兩個 Spot；同場館多名時以 `name_aliases` 收納別名，連鎖店分店各建一筆 Spot（以地址／城市區分），不得合併為一筆。

## 5. HowToMeetPhase（參與階段）

來源：RES-005 共用資料模型補正 §3；身份層規則見 R07-03 §4.4。

| 欄位 | 類型 | 規則 |
|---|---|---|
| `phase_uuid` | string（UUID v4），required | 階段永久關聯鍵；個人行程連結到活動＋指定階段時用此值。 |
| `phase_id` | string，required | 穩定階段別名（`evt-<slug>-phase-<n>`），階段改名、截止日期變更保持不變。供顯示用，不再是關聯鍵。 |
| `event_id` | string，required（值為所屬活動的 `event_uuid`；顯示層可另附 `event_id` 別名） | 所屬活動。 |
| **`session_id`** | **string，nullable（值為所屬場次的 `session_uuid`；顯示層可另附 `session_id` 別名）** | **所屬場次（v3 新增）：階段若只適用於某一場次（如該場簽售的報名），填該場 `session_uuid`；適用於整場活動時為 null。不得以場次序號或日期字串代替。** |
| `phase` | string，required | 階段名（如抽選報名、中籤公布、現場排隊、入場）。 |
| `deadline` | string（ISO 8601，含時區），nullable | 截止日期／時間；無法確認寫「未公布」，不編造。各階段截止日期獨立記錄，與活動日期（`starts_at_utc`／`date`）、Event 層總截止（`participation_deadline_utc`）及場次截止（§2A `participation_deadline_utc`）分開保存，不得互相推導。 |
| `deadline_timezone` | string，nullable | 截止日期的 IANA 時區。 |
| `deadline_precision` | enum，nullable | 截止日期精度（同 `date_precision` 枚舉：`exact`／`date_only`／`month_only`／`unknown`）；`deadline` 為 null 時為 null。僅有日期、沒有時間的截止，不得假裝精確。 |
| `method` | string，nullable | 參與方式；無官方資訊寫「未公布」。 |
| `source_url` | string，required | 階段資訊來源。 |
| `status` | enum，required | `upcoming`／`open`／`closed`／`unknown`；過期階段標示為已截止，不刪除。 |

一個活動對應多個階段（`how_to_meet.phases: []`），掛在 Event 下，不獨立成表；個人行程可連結到活動＋指定階段（活動用 `event_uuid`、階段用 `phase_uuid`，場次用 `session_uuid`）。

## 6. 關聯總覽

```
Artist (artist_uuid；artist_id 為穩定別名) n ── n Event (event_uuid；event_id 為穩定別名，artist_uuids: string[])
Event 1 ── n Session (session_uuid；session_id 為穩定別名)
Event n ── 1 Spot (spot_id，獨立存在；Event 以 venue_id 關聯；Session 各有 venue_id)
Event 1 ── n HowToMeetPhase (phase_uuid；phase_id 為穩定別名；phase 可另指 session_uuid)
Event n ── n Source (source_record_ids；Source 以 credibility 標可信度)
Artist n ── n Artist (member_of / members，小分隊 part_of；皆為 artist_uuid)
Source n ── n Artist (source.artist_ids 為 artist_uuid)
```

Radar、How to Meet、Spots 只是同一批資料的不同視圖，不各建一套資料。

## 7. 未知值規則（UI 必須遵守）

- 不確定資料一律用 null，不得用空字串、不得用「未知」以外的推測值填補。
- 日期精度分開保存：只有日期、沒有時間的活動，`date_precision: date_only`，不得顯示假裝精確的時間；截止日期同理（`deadline_precision`）；**場次時間精度同理（`session_date_precision`／`session_end_date_precision`）。**
- 活動日期與參與截止日期分開保存、分別顯示：活動開始時間（`starts_at_utc`／`date`／`time`）、售票起止（`ticket_sale_starts_at_utc`／`ticket_sale_ends_at_utc`）、參與總截止（`participation_deadline_utc`）、各階段截止（`deadline`）、**各場截止（Session `participation_deadline_utc`）**為五組獨立欄位；任一組為 null 時顯示「未公布」，不得以另一組的值冒充。
- `verification_status` 非 `verified` 的筆，UI 須顯示「待核實」。
- 圖片：本契約不含任何圖片；藝人圖片授權須另行逐張核實，不得假設可自由使用。
- 授權：資料授權（CC0／CC BY-NC-SA）、API 使用條款、圖片授權分開記錄，不得混為一談。

## 8. 隱私與收錄邊界（UI 與採集皆須遵守）

- **僅公開合法活動**：收錄範圍限於官方公告、官方平台、官方社群帳號及官方售票方公開發布的活動資訊。
- **禁止收集的資訊（不得建欄位、不得寫入、不得顯示）**：私人航班（航班號、起降時間、訂位記錄）、私人住宿（酒店名、房號、入住記錄）、私人住址、非公開行程（未公開的私人行程、休息日私人安排）、藝人或工作人員的私人聯絡方式、粉絲的私人位置資訊。
- **公開行程與私人行程的邊界**：官方公告未發布的行程，即使在社群流傳，亦不得收錄為活動；接送機、上下班路等非官方活動，即使公開可見，亦不得收錄。
- **來源證據的邊界**：`evidence` 僅記錄公開來源的連結與抓取時間，不得含私人通訊截圖、私人帳號內容或付費牆內的非公開全文。

## 9. 枚舉定案建議（本版新增，全部標待批准）

以下為 RES-008 提出的定案建議，供 PM／產品方確認；**未批准前一律不得據此修改程式碼、
分支或遠端資料庫**。v2 已列為「枚舉待產品定案，定案前為 null」的欄位，本版給出建議值
與採用理由，定案前仍保持 null。

| 欄位 | 建議枚舉（待批准） | 建議理由／備註 |
|---|---|---|
| `Source.credibility` | 沿用 v2 草案四值：`official`／`authorized_partner`／`secondary`／`unverified` | v2 已定義且 R08-06 矩陣已按此四值使用；建議直接定案，無新增值。`secondary` 不得作行程事實的唯一來源（沿用 v2 規則） |
| `Event.ticket_status`／`Session.ticket_status` | 沿用 v2 候選五值：`not_yet`／`on_sale`／`sold_out`／`not_applicable`／`unknown` | 五值已覆蓋售票生命週期；不建議新增 `partially_sold_out`（部分售罄為場次級狀態，以 Session 區分即可，Event 層總覽見 §2 規則）。`not_applicable` 適用於無售票環節的活動（如免費公開行程、打歌舞台）；`unknown` 與 null 的區別：`unknown` 指「已查但查不到」，null 指「尚未核實」，兩者顯示皆為「未公布」，但稽核意義不同 |
| `Event.participation_level` | 建議六值：`full`（全員參與）／`partial`（部分成員）／`appearance`（短暫亮相）／`mc`（主持）／`online`（僅線上參與）／`unknown` | 區分「藝人到場程度」與「粉絲能否線下見到」（後者為 `offline_relevance`）；`mc` 獨立一值，因主持場（如 AAA 12/6 Day 2 俞真主持）不適用 `full`／`partial`；成員級參與（如僅元英主持）以 `artist_uuids` 並列表達，不另設成員級欄位 |
| `Event.offline_relevance` | 建議四值：`offline`（線下活動，可到場）／`hybrid`（線上線下並行）／`online`（僅線上）／`unknown` | 與 `participation_level` 獨立，不互相推導；R08-06 矩陣的六類線下活動皆屬 `offline` 或 `hybrid`，線上直播屬 `online` |
| `Session.status` | 建議六值：`scheduled`／`postponed`／`cancelled`／`completed`／`merged`／`unknown` | 與 Event 層 `status`（`active`／`cancelled`／`changed`／`merged`）分工：場次級用 `scheduled` 為預設（對應 Event 的 `active`），`changed` 的語義由場次級 `postponed`／`cancelled` 承擔；`completed` 僅於結束後標示 |

## 10. 修訂對照說明（v2 → v3）

| # | 位置 | 修訂 | 原因／來源 |
|---|---|---|---|
| V3-01 | §0 讀法 | 新增 Session 分層總則（D15，僅隔離原型）；UUID 正式採用待 PM 定案的警示（D11 凍結） | D15／D11；R08-02 |
| V3-02 | §1 Artist | 新增 `layer_verification`（分層驗證記錄）與 `layer3`（粉絲平台身份對照）欄位；`verification_status` 語義補充（Layer 2 缺失不降級，改由分層狀態表達） | RES-008 任務 2；`artists-v4.json` |
| V3-03 | §1 Artist | UI 規則新增：Layer 2 未驗證平台不得顯示為「無此平台帳號」 | R08-02 §3.3（未驗證≠不存在） |
| V3-04 | §2 Event | 新增 `sessions` 陣列；`starts_at_utc`／`ends_at_utc`／`date`／`time`／`venue_id`／`city`／`location`／`status`／`ticket_status` 補多場活動的首場／末場／總覽規則；`history` 補場次級變更參照規則 | D15；R06-05 多場次要求 |
| V3-05 | §2A（新增） | Session 實體完整定義（`session_uuid`／`session_id`／時間精度／場館／狀態／售票／截止／history） | D15 Event＋Session UUID 分層研究 |
| V3-06 | §2 Event | UI 規則新增：多場活動須以場次列表呈現，單場取消不得使整場看似取消 | D15；R08-06 矩陣（多場演唱會為常態） |
| V3-07 | §3 Source | `platform_entity_id` 補 v4 已驗證值（Berriz=`7`；Weverse／FANS 數字 ID 為 UNKNOWN） | R08-02 §4 |
| V3-08 | §5 Phase | 新增 `session_id`（值為 `session_uuid`，nullable）；個人行程連結補場次 | D15 |
| V3-09 | §2 `type` | 註記 R08-06 六類線下類型為分析用分類，尚未定案為 `type` 枚舉 | R08-06 |
| V3-10 | §6 關聯總覽 | 新增 Event 1─n Session、Session─Spot、Phase─Session 關聯 | V3-05／V3-08 的彙總 |
| V3-11 | §7 未知值規則 | 截止欄位由四組增為五組（新增場次截止）；場次時間精度規則 | V3-05 |
| V3-12 | §9（新增） | 枚舉定案建議專節：`credibility`／`ticket_status`／`participation_level`／`offline_relevance`／`session_status` 五組建議值（全部標待批准） | RES-008 任務 6 要求 |
| — | 全文 | 未改動 | `category` 仍為 `Kpop`；`type` 仍以字串記錄待定案；快照 11 個 `snapshot_*` 欄位與顯示規則不變；V2-01～V2-24 的其餘修訂全部保留（見 v2 §9） |

## 11. 待確認事項

| 編號 | 事項 | 來源 |
|---|---|---|
| D-08-01 | §9 五組枚舉定案建議（`credibility`／`ticket_status`／`participation_level`／`offline_relevance`／`session_status`）是否批准；`ticket_status` 是否需增 `partially_sold_out` | §9 |
| D-08-02 | §2A Session 實體是否批准為設計基準（含 `session_uuid` 永久關聯鍵、場次拆分／加場規則、Event 層首場／末場總覽規則） | §2A；D15 |
| D-08-03 | Phase 的 `session_id`（場次級階段）是否批准；階段掛 Event 還是 Session 為預設 | §5 |
| D-08-04 | `Artist.layer_verification`／`layer3` 是否納入正式契約（含 Weverse／FANS 數字 communityId 仍為 UNKNOWN 的處理） | §1；R08-02 |
| D-08-05 | R08-06 六類線下類型是否定案為 Event `type` 的枚舉子集（或另立 `offline_type` 欄位） | §2；R08-06 |
| D-08-06 | `participation_level` 的 `mc` 值是否獨立（或併入 `appearance`）；成員級參與是否需另設欄位 | §9 |
| D-07-01 | RES-007 任務 1／D05／D06 定案原文與適用範圍（見 R07-03 §9 D-07-01）；若任務 1 僅適用 Artist，本契約 §1、§2、§5 須修正 | 沿用 v2 §10 |
| D-07-14 | `credibility` 枚舉值是否由產品方確認（本版 §9 已提建議值，仍待批准） | 沿用 v2 §10；§9 |
| D-07-15 | `ticket_status` 枚舉值（本版 §9 已提建議值，仍待批准） | 沿用 v2 §10；§9 |
| D-07-08 | `spot_id`／`venue_id` 的命名規則（候選 `spot-<slug>`）與去重方式（同場館多名、連鎖店分店） | 沿用 v2 §10 |
| D-07-04 | Event 別名 `evt-<slug>` 的 slug 生成規則與 `tour_id` 分配規則（沿用 R06-05 §3） | 沿用 v2 §10 |
| D-07-16 | `participation_level` 與 `offline_relevance` 的枚舉值（本版 §9 已提建議值，仍待批准） | 沿用 v2 §10；§9 |
| D-07-17 | How to Meet 各階段是否支援多語言（沿用 RES-006 待確認事項） | 沿用 v2 §10 |
| D-07-18 | `artists` 是否進 Supabase 或先以靜態 JSON 驗證（建議先靜態 JSON，待 V0.2 驗收後再決定；沿用 RES-006 待確認事項） | 沿用 v2 §10 |
| D-07-06 | `star_id` 過渡方案（值改為 UUID 或維持 slug＋伺服器端解析）與欄位更名（見 R07-03 §8.3） | 沿用 v2 §10 |
| D-07-09 | F-14 情境鍵三選一（首選 B，見 R07-03 §7.3） | 沿用 v2 §10 |
| D-07-11 | 合併安全契約 M-01～M-08 是否批准為設計基準 | 沿用 v2 §10 |
| D-07-12 | R07-03 統一身份契約草案整體是否批准為設計基準 | 沿用 v2 §10 |

## 12. 限制與聲明

- 本文件為唯讀研究草案，未修改正式 schema、正式前端、正式 `data/events.json`、migration、Supabase；**未正式接入**；正式 schema 變更須另立任務與 migration。
- 本契約全部新增欄位、Session 實體與枚舉建議皆為候選方案，未獲 PM 批准前不得據此修改程式碼、分支或遠端資料庫；與 Muse 的協調以研究文件提出契約草案及待確認事項、交 PM 確認的方式進行。
- D11 繼續凍結，F-14 正式身份契約不得實作；D15 Session 分層僅隔離原型，正式契約待審批。
- F-14-PAIR 實作細節（migration 0013）對本輪 clone 而言為 UNVERIFIED；本契約不對 0013 的實作細節作事實主張。
- 合規事項見 resume-C 合規矩陣；本契約不改變任何來源的合規狀態，不得以契約已寫為由啟用受限來源的自動採集。
