# UI-DATA-CONTRACT-v2.md（CHASING-RES-007-C，UI V2 共用資料契約）

- 任務 ID：CHASING-RES-007-C（任務 7：提交 UI V2 共用資料契約）
- 研究日期：2026-12-04
- 工作目錄：`~/workspace/research/chasing-res-001-004/`
- 基準：研究分支 `research/data-sources` HEAD `c39e861b9d6b555f653cf67d61e9cf6e1e8b474e`（依任務簡述；本輪工作目錄非 git 倉庫，本輪未重核該 HEAD）；研究基準 commit `868162299feda772205f27cf99b6023d06241bda`
- 狀態：RESEARCHED / PENDING REVIEW（未標記 APPROVED）
- 性質：資料契約，供 UI V2 原型使用。**不修改正式 schema、正式前端、正式 `data/events.json` 或 Supabase**；正式 schema 變更須另立任務與 migration。
- 前版：RES-006 版 `UI-DATA-CONTRACT.md`（任務 CHASING-RES-006-R06-06，研究日期 2026-12-03，基準研究 HEAD `06b9eeb28b30a7ac70645e1b8aaa15106534f841`）。本版以前版為基礎修訂，修訂對照見 §9；**粗體**為本版新增或修訂處。

## 0. 讀法

- `required`：UI 必須能處理（缺失時按「未知值規則」顯示，不得當機）。
- `nullable`：可為 null；null 表示「未確認／未知」，不得用空字串代替。
- `verification_status`：`verified`／`partial`／`unverified`／`pending_review`；非 `verified` 的筆，UI 須顯示「待核實」。
- **關聯鍵**：本版依 RES-007 任務 1 定案（UUID 為永久關聯鍵，見 R07-03 §0.2-1、§2）修訂——**關聯一律用 UUID**（`artist_uuid`／`event_uuid`／`phase_uuid`／`spot_id`）；slug（`artist_id`／`event_id`／`phase_id`）為穩定別名，僅供顯示與查詢入口，不得作關聯值。**任務 1 的定案原文不在本輪工作目錄內，D05／D06 條文亦待補齊（2026-12-04 04:14 記錄：D05–D10 在分支 DECISIONS.md、R02 報告、RES-006 文件、記憶中皆查無定義，SEC-09 整輪已暫停）；若任務 1 實際定案與此有出入，本契約 §1、§2、§5 須隨之修正（待確認 D-07-01）。**
- 所有日期時間皆以 UTC 儲存，顯示時由前端轉 KST／CST；原始公告文字另存，不得只存轉換後的值。
- **僅公開合法活動，不收集私人航班、住宿、住址及非公開行程。** 禁止欄位清單見 §8。

## 1. Artist（藝人）

來源：RES-005 `prototype/artists.json`（schema_version res-005-prototype-1），R06-01 補正後為 `prototype/artists-v2.json`；身份層規則見 R07-03 §3。

| 欄位 | 類型 | 規則 |
|---|---|---|
| **`artist_uuid`** | **string（UUID v4），required** | **Artist 永久關聯鍵；全部關聯一律用此值（取代前版「關聯一律用 `artist_id`」）。與 `artist_id` 一一對應，皆必填、皆全域唯一。** |
| `artist_id` | string，required | CHASING 自有穩定別名 slug（小寫 ASCII，如 `ive`、`anyujin`、`rei-liz`），一經分配永久不變；改名、合併不改此欄。**本版角色改為別名：供顯示與查詢入口，查詢時經對照表解析為 `artist_uuid` 後才作關聯；不得直接寫入關聯欄位。** |
| `type` | enum，required | `group`／`person`／`subunit`。 |
| `status` | enum，required | **`active`／`merged`／`disbanded`**（前版僅 `active`／`merged`；本版補 `disbanded`：團體解散後重組／同名新團時舊筆標 `disbanded` 保留，不刪除、不重用其 UUID 或 slug，見 R07-03 §5 C-RENAME-2）。被合併筆標記 `merged`，不物理刪除，MBID／QID 清空並移入 `previous_ids`。七筆原型皆為 `active`。 |
| `names.en` | string，required | 官方英文名。 |
| `names.ko` | string，required | 韓文名。 |
| `names.zh` | string，nullable | 中文名；未核實留空。 |
| `names.sort_name` | string，nullable | 排序用名。 |
| `aliases` | string[]，required | 別名；改名後舊名移入此處。別名不具身份效力，僅供顯示／搜尋。 |
| `date_of_birth` | string（YYYY-MM-DD），nullable | 團體為 null；未核實留空。 |
| `debut_date` | string（YYYY-MM-DD），nullable | 未核實留空；Wikidata P571 雙值案例（IVE 2021-12-01／2021-11-02）須人工判定後才填。 |
| **`debut_date_candidates`** | **string[]（YYYY-MM-DD），nullable** | **出道日候選值（如 P571 雙值）；有歧義時 `debut_date` 留空不猜，候選值列於此欄。**（前版未列為欄位，R06-01 規則 R-date-candidates 已要求檢查；本版補為正式欄位。） |
| `member_of` | **string[]（artist_uuid），required** | **成員所屬團體（UUID 陣列，前版為 artist_id slug 陣列）；團體為空陣列。** |
| `members` | **string[]（artist_uuid），required** | **團體成員（UUID 陣列，前版為 artist_id slug 陣列）；個人為空陣列。與 `member_of` 須互相一致。** |
| **`members_slugs`／`member_of_slugs`** | **string[]（artist_id），nullable** | **顯示用唯讀 slug 陣列，僅供前端顯示與除錯對照；不得作關聯值，不得寫入關聯欄位。** |
| `part_of` | **string[]（artist_uuid），nullable** | **小分隊所屬團體（UUID 陣列，前版為 artist_id slug 陣列）。** |
| `external_ids` | object，required | 全部欄位可為 null：`musicbrainz_mbid`、`wikidata_qid`、`spotify_artist_id`、`apple_music_artist_id`、`youtube_channel_id`、`melon_artist_id`、`x_handle`、`instagram_handle`。MBID 與 QID 可同時缺失，缺失仍可建檔；此時 `verification_status` 必須為 `unverified`（狀態誠實規則，見 R07-03 §3 C-ART-3）。 |
| `previous_ids` | array，required | 外部 ID 變更歷史（舊值、變更日期、原因、來源）；不刪除歷史。 |
| `redirects` | array，required | 合併記錄（`merged_from`、`merged_at`，每項須含 `redirect_to` 指向主筆的 `artist_uuid`）；被合併筆標記 `status: merged`，不物理刪除。重定向不得自我指向、不得成環，終點須為現存 `active` 紀錄；多重合併須壓平為 1 跳（見 R07-03 §6.3）。 |
| `verification_status` | enum，required | `verified`／`partial`／`unverified`。雙缺 MBID／QID 時必須為 `unverified`；單缺時至多為 `partial`。 |
| `verified_at` | string（YYYY-MM-DD），nullable | 最後核實日期。 |
| `sources` | string[]（URL），required | 每筆至少一個可追溯來源。 |
| `license_notes` | string，nullable | 資料授權說明（CC0／CC BY-NC-SA 等，分開記錄）。 |

UI 規則：`partial`／`unverified` 的藝人顯示「待核實」；外部 ID 缺失時不顯示該平台連結，不顯示「未知平台」；**前端顯示藝人名、slug 或官方名，不得顯示 `artist_uuid`**（UUID 僅供關聯與除錯查詢，除錯日誌引用 UUID 時須同時附 slug，見 R07-03 §2.2 C-UUID-2R-4）。

## 2. Event（活動）

來源：現行 `data/events.json`（00515f78）＋ R06-05 Event Registry；身份層規則見 R07-03 §4。

| 欄位 | 類型 | 規則 |
|---|---|---|
| **`event_uuid`** | **string（UUID v4），required** | **CHASING 永久活動關聯鍵；收藏、個人行程、F-14 情境鍵後綴的最終目標值（見 R07-03 §7.4）。延期、取消、改名、場館變更、合併皆保持同一 `event_uuid`。** |
| `event_id` | string，required | CHASING 永久活動穩定別名（`evt-<slug>`）；一經分配永久不變。**本版角色改為別名：供顯示與遷移期對照用，不再是關聯鍵。**遷移期另帶 `legacy_event_ids`（現有人工／自動 id 對照）。 |
| `source_record_ids` | string[]，required | 來源公告身份（`<source_id>:<來源原生 id>`），多對多，掛載目標為 `event_uuid`。 |
| `title` | string，required | 活動標題；改名後舊標題移入 `previous_titles`。 |
| **`previous_titles`** | **string[]，required** | **舊標題陣列；改名時舊標題移入此處（前版僅以文字提及，未列為欄位）。** |
| `artist_uuids` | **string[]（artist_uuid），required** | **多對多（前版為 `artist_ids` slug 陣列）：團體活動 `[<ive uuid>]`，成員個人活動 `[<anyujin uuid>]`，多藝人同台並列多者 UUID，團體＋成員同時出現時兩者並列，不互相推導。** |
| **`artist_slugs`** | **string[]（artist_id），nullable** | **顯示用唯讀 slug 陣列，僅供前端顯示與除錯對照；不得作關聯值。** |
| `announced_time_raw` | string，required | 原始公告文字（「未公布」／「待確認」／原文時間表述），不得只存轉換後的值。 |
| `timezone_iana` | string，nullable | 所在地 IANA 時區（如 `Asia/Seoul`）；無法確認為 null，不得推測。 |
| `starts_at_utc` | string（ISO 8601 UTC），nullable | 可確認的 UTC 時間；無法確認為 null。前端顯示時由 UTC 轉 KST／CST。 |
| **`ends_at_utc`** | **string（ISO 8601 UTC），nullable** | **可確認的活動結束 UTC 時間；無法確認為 null。僅在官方公告明確給出結束時間時填寫，不得推測。**（前版無此欄位；多場次／長時間活動須與開始時間分開保存。） |
| `date_precision` | enum，required | `exact`／`date_only`／`month_only`／`unknown`：日期精度分開保存，`date_only` 不得假裝有時間。**`date_precision` 描述 `starts_at_utc`／`date` 的精度；`ends_at_utc` 的精度另以 `end_date_precision`（同枚舉，nullable）記錄，未填 `ends_at_utc` 時為 null。** |
| `date` | string（YYYY-MM-DD），required | 顯示用日期（KST 日期，沿用現行 Berriz 日曆換算規則）；`starts_at_utc` 為 null 時，`date` 仍以公告日期為準並標 `date_precision`。 |
| `time` | string，nullable | 顯示用時間（KST，如「15:10 KST」）；未公布寫「未公布」。 |
| **`venue_id`** | **string，nullable** | **關聯 Spot（值為 `spot_id`；前版同名欄位未註明值域，本版明確）。場館變更時更新此欄，`event_uuid` 與 `event_id` 不變。** |
| `city` | string，nullable | 城市；未公布寫「待確認」。 |
| `location` | string，nullable | 場地顯示名；未公布寫「待確認」。 |
| `scope` | string，nullable | 範圍（韓國／亞洲／全球）；現行值保留。 |
| `category` | string，required | 現行 `Kpop`；多藝人擴展後仍為 `Kpop`，不另分。 |
| `type` | string，nullable | 活動類型（演唱會／簽售會／見面會／打歌舞台／頒獎禮等）；枚舉待產品定案前以字串記錄。 |
| `participation_level` | enum，nullable | 藝人參與程度；與 `offline_relevance` 獨立，不互相推導；枚舉值待產品定案，定案前為 null。 |
| `offline_relevance` | enum，nullable | 線下關聯程度；獨立欄位；枚舉值待產品定案。 |
| **`ticket_status`** | **enum，nullable** | **售票狀態；枚舉值待產品定案，定案前為 null。候選值（僅供產品參考，不得逕行採用）：`not_yet`／`on_sale`／`sold_out`／`not_applicable`／`unknown`。** |
| **`ticket_sale_starts_at_utc`** | **string（ISO 8601 UTC），nullable** | **售票開始時間（UTC）；無法確認為 null，不得推測。** |
| **`ticket_sale_ends_at_utc`** | **string（ISO 8601 UTC），nullable** | **售票截止時間（UTC）；無法確認為 null，不得推測。售票截止與活動日期分開保存，不得互相推導。** |
| **`participation_deadline_utc`** | **string（ISO 8601 UTC），nullable** | **活動參與（報名／抽選／入場申請）的總截止時間（UTC）；為 Event 層的總覽欄位，各階段截止見 §5 `deadline`。無法確認為 null，不得推測。活動日期（`starts_at_utc`／`date`）與參與截止日期（本欄及各階段 `deadline`）分開保存，不得互相推導、不得以活動日期冒充截止日期。** |
| `status` | enum，required | `active`／`cancelled`／`changed`／`merged`；取消不刪除，前端顯示「已取消」。注意：RES-005《共用資料模型補正》§1 的枚舉含 `removed`，那是收藏快照 `snapshot_status` 的狀態語義（活動消失→快照記 `removed`），不屬 Event 本身；Event 層的合併狀態用 `merged`，兩者分工不同，不得混用。 |
| `tags` | string[]，required | 現行標籤保留（「自動抓取」「待核實」「簽售會」等）。 |
| `ticket_url` | string，nullable | 購票／來源連結。 |
| `platform` | string，nullable | 簽售承辦平台；認不出寫「待確認」，不猜。 |
| `source_url` | string，required | 來源連結（官方公告優先）。 |
| **`evidence`** | **array，required** | **來源證據陣列：每項含 `source_record_id`、`source_url`、`captured_at`（ISO 8601 UTC，證據抓取／核實時間）、`note`（nullable，證據說明，如「公告原文截圖」「售票頁」）。每筆 Event 至少一項證據；證據與 `source_url` 的區別在於 `evidence` 為可稽核的逐條記錄（含抓取時間），`source_url` 為主要來源連結。** |
| `first_seen_at` | string（ISO 8601 UTC），required | 首次發現時間。 |
| `verification_status` | enum，required | `verified`／`partial`／`unverified`／`pending_review`；自動抓取未核實的為 `partial`。 |
| `history` | array，required | 變更歷史（延期、取消、改名、場館變更、合併、拆分，附時間與來源）。**合併須附被合併筆 `event_uuid`（見 R07-03 §6.2）；改名須附舊標題；延期須附舊日期（舊日期保留在 history，不刪除）。** |

UI 規則：`status: cancelled` 顯示「已取消」；`starts_at_utc` 為 null 時顯示「未公布」，不得顯示推測時間；`verification_status` 非 `verified` 顯示「待核實」；**`ticket_sale_ends_at_utc`／`participation_deadline_utc` 為 null 時顯示「未公布」，不得以活動開始時間冒充截止時間**；收藏快照沿用現行 11 個 `snapshot_*` 欄位，活動取消或時間變更時舊快照不得誤顯示為有效最新資訊。**合併後的活動：指向被合併 `event_uuid` 的收藏在遷移完成前不得失效，遷移時以 Registry 對照表逐筆轉為主筆 `event_uuid`（見 R07-03 §7.6 M-04）。**

## 3. Source（來源）

來源：R06-03 `prototype/source-registry.json`；合規狀態見 resume-C 合規矩陣（Berriz、Weverse、FANS 等來源的自動存取／儲存／再發布限制，本契約不改變任何來源的合規狀態）。

| 欄位 | 類型 | 規則 |
|---|---|---|
| `source_id` | string，required | 獨立來源 ID（如 `berriz-ive`、`x-ivestarship`），全域唯一。 |
| `source_type` | enum，required | `official_platform`／`official_site`／`official_social`／`ticketing`。 |
| `platform` | string，required | 平台名（如 `berriz`、`x`、`youtube`）。 |
| `adapter` | string，required | 共用採集器名（如 `berriz-adapter`），參數來自 Registry，不寫死帳號。 |
| `official_url` | string，required | 官方 URL。 |
| `platform_entity_id` | string，nullable | 平台實體 ID（如 Berriz communityId `7`、YouTube 頻道 ID、X 帳號名）；查不到留空，禁止猜測。 |
| `artist_ids` | **string[]（artist_uuid），required** | **關聯藝人（UUID 陣列，前版為 artist_id slug 陣列）；公司／主辦方來源可掛多藝人。顯示層可另附唯讀 `artist_slugs`。** |
| **`credibility`** | **enum，required** | **來源可信度（本版新增）：`official`（官方平台／官網／官方社群帳號）／`authorized_partner`（官方授權合作方，如官方售票方）／`secondary`（非官方但可查證的二手來源，僅作交叉核對，不得作行程事實的唯一來源）／`unverified`（未核實）。枚舉值為本版草案定義，須由產品方確認（待確認 D-07-14）。行程事實仍以 Berriz／官方公告為準；MusicBrainz、Wikidata、Kuromi 不作行程事實來源（沿用 RES-005 共用資料模型補正 §1）。** |
| `license_status` | enum，required | `verified`／`review_needed`／`blocked`；未核對前一律 `review_needed`。 |
| **`license_note`** | **string，nullable** | **授權狀態的條文依據與核查日期（如「Berriz 條款第 8 條，核查 2026-12-04」）；`license_status` 為 `blocked` 時必填。**（前版未列為欄位，resume-C 已建議登記條文依據與核查日期；本版補為正式欄位。） |
| `cost` | enum，required | `free`／`free_quota`／`paid_per_use`；費用說明見 `cost_note`。 |
| `update_frequency` | string，required | `hourly`／`every_2h`／`daily`；未確認標 UNVERIFIED。 |
| `rate_limit` | string，nullable | 官方限流；未公開標 UNVERIFIED。 |
| `availability` | enum，required | `active`／`degraded`／`pending_review`／`blocked_by_budget`。 |
| `timezone` | string，required | 來源時區（IANA）；Berriz 日曆為 `Asia/Seoul`。 |

UI 規則：**`credibility` 為 `secondary`／`unverified` 的來源所提供的行程，UI 須顯示「待核實」；`license_status` 為 `blocked` 的來源不得在 UI 中作為可點擊的採集來源展示（僅作合規記錄）。**

## 4. Spot（地點）

來源：RES-005 共用資料模型補正 §2。

| 欄位 | 類型 | 規則 |
|---|---|---|
| `spot_id` | string，required | CHASING 自定主鍵；獨立存在，不須先有活動。**命名規則待定案（見 D-07-08）；候選格式為 `spot-<slug>`（如 `spot-seoul-kspo-dome`），須由產品方定案，本版不逕行定案。** |
| `name` | string，required | 地點名。 |
| **`name_aliases`** | **string[]，required** | **地點別名陣列（如場館舊名、簡稱）；同場館多名時別名列於此處，不得另建一筆 Spot（去重規則見下）。** |
| `address` | string，nullable | 地址；未公布留空。 |
| `city` | string，required | 城市。 |
| `country` | string，nullable | 國家。 |
| `latitude`／`longitude` | number，nullable | 經緯度；未核實留空。 |
| `timezone_iana` | string，nullable | 所在地 IANA 時區。**場館時區為回填與採集換算的事實來源（見 resume-B F-KST-03）：回填與採集一律以活動所屬場館的 IANA 時區換算，不得再以 `Asia/Seoul` 為全域預設；場館未知時 `timezone_iana` 為 null，快照時間存 NULL、原文保留。** |
| `spot_type` | enum，required | `venue`／`fansign_store`／`popup_store`／`meeting_point`；生咖低優先級，暫不建。 |
| **`transport_note`** | **string，nullable** | **交通提示（如最近地鐵站、步行時間）；無官方／可核實資訊時留空，不得編造。**（前版共用資料模型補正 §2 已列「交通提示」為欄位，本版補為正式欄位。） |
| `source` | string，nullable | 地點資料來源。 |

UI 規則：Spot 可獨立建立、獨立瀏覽，不依賴活動；同一地點可被多個活動共用；**去重規則（同場館多名、連鎖店分店）待確認（D-07-08），UI 不得自動合併兩個 Spot**；同場館多名時以 `name_aliases` 收納別名，連鎖店分店各建一筆 Spot（以地址／城市區分），不得合併為一筆。

## 5. HowToMeetPhase（參與階段）

來源：RES-005 共用資料模型補正 §3；身份層規則見 R07-03 §4.4。

| 欄位 | 類型 | 規則 |
|---|---|---|
| **`phase_uuid`** | **string（UUID v4），required** | **階段永久關聯鍵；個人行程連結到活動＋指定階段時用此值。** |
| `phase_id` | string，required | 穩定階段別名（`evt-<slug>-phase-<n>`），階段改名、截止日期變更保持不變。**本版角色改為別名：供顯示用，不再是關聯鍵。** |
| `event_id` | **string，required（值為所屬活動的 `event_uuid`；顯示層可另附 `event_id` 別名）** | **所屬活動（前版未註明值域，本版明確為 `event_uuid`）。** |
| `phase` | string，required | 階段名（如抽選報名、中籤公布、現場排隊、入場）。 |
| `deadline` | string（ISO 8601，含時區），nullable | 截止日期／時間；無法確認寫「未公布」，不編造。**各階段截止日期獨立記錄，與活動日期（`starts_at_utc`／`date`）及 Event 層總截止（`participation_deadline_utc`）分開保存，不得互相推導。** |
| `deadline_timezone` | string，nullable | 截止日期的 IANA 時區。 |
| **`deadline_precision`** | **enum，nullable** | **截止日期精度（同 `date_precision` 枚舉：`exact`／`date_only`／`month_only`／`unknown`）；`deadline` 為 null 時為 null。僅有日期、沒有時間的截止，不得假裝精確。** |
| `method` | string，nullable | 參與方式；無官方資訊寫「未公布」。 |
| `source_url` | string，required | 階段資訊來源。 |
| `status` | enum，required | `upcoming`／`open`／`closed`／`unknown`；過期階段標示為已截止，不刪除。 |

一個活動對應多個階段（`how_to_meet.phases: []`），掛在 Event 下，不獨立成表；個人行程可連結到活動＋指定階段（活動用 `event_uuid`、階段用 `phase_uuid`）。

## 6. 關聯總覽

```
Artist (artist_uuid；artist_id 為穩定別名)  n ── n  Event (event_uuid；event_id 為穩定別名，artist_uuids: string[])
Event               n ── 1  Spot (spot_id，獨立存在；Event 以 venue_id 關聯)
Event               1 ── n  HowToMeetPhase (phase_uuid；phase_id 為穩定別名)
Event               n ── n  Source (source_record_ids；Source 以 credibility 標可信度)
Artist              n ── n  Artist (member_of / members，小分隊 part_of；皆為 artist_uuid)
Source              n ── n  Artist (source.artist_ids 為 artist_uuid)
```

Radar、How to Meet、Spots 只是同一批資料的不同視圖，不各建一套資料。

## 7. 未知值規則（UI 必須遵守）

- 不確定資料一律用 null，不得用空字串、不得用「未知」以外的推測值填補。
- 日期精度分開保存：只有日期、沒有時間的活動，`date_precision: date_only`，不得顯示假裝精確的時間；**截止日期同理（`deadline_precision`）**。
- **活動日期與參與截止日期分開保存、分別顯示**：活動開始時間（`starts_at_utc`／`date`／`time`）、售票起止（`ticket_sale_starts_at_utc`／`ticket_sale_ends_at_utc`）、參與總截止（`participation_deadline_utc`）、各階段截止（`deadline`）為四組獨立欄位；任一組為 null 時顯示「未公布」，不得以另一組的值冒充。
- `verification_status` 非 `verified` 的筆，UI 須顯示「待核實」。
- 圖片：本契約不含任何圖片；藝人圖片授權須另行逐張核實，不得假設可自由使用。
- 授權：資料授權（CC0／CC BY-NC-SA）、API 使用條款、圖片授權分開記錄，不得混為一談。

## 8. 隱私與收錄邊界（UI 與採集皆須遵守）

- **僅公開合法活動**：收錄範圍限於官方公告、官方平台、官方社群帳號及官方售票方公開發布的活動資訊。
- **禁止收集的資訊（不得建欄位、不得寫入、不得顯示）**：私人航班（航班號、起降時間、訂位記錄）、私人住宿（酒店名、房號、入住記錄）、私人住址、非公開行程（未公開的私人行程、休息日私人安排）、藝人或工作人員的私人聯絡方式、粉絲的私人位置資訊。
- **公開行程與私人行程的邊界**：官方公告未發布的行程，即使在社群流傳，亦不得收錄為活動；接送機、上下班路等非官方活動，即使公開可見，亦不得收錄。
- **來源證據的邊界**：`evidence` 僅記錄公開來源的連結與抓取時間，不得含私人通訊截圖、私人帳號內容或付費牆內的非公開全文。

## 9. 修訂對照說明（RES-006 版 → v2）

| # | 位置 | 修訂 | 原因／來源 |
|---|---|---|---|
| V2-01 | §0 讀法 | 新增 UUID 關聯鍵總則；新增任務 1／D05／D06 條文待補齊的警示 | RES-007 任務 1 定案；R07-03 §0.2-1 |
| V2-02 | §1 Artist | 新增 `artist_uuid`（永久關聯鍵）；`artist_id` 改為穩定別名；`members`／`member_of`／`part_of` 值域由 slug 改為 UUID；新增顯示用 `members_slugs`／`member_of_slugs` | 任務 1 定案；R07-03 §2、§3 |
| V2-03 | §1 Artist | `status` 補 `disbanded` | R07-03 §5 C-RENAME-2 |
| V2-04 | §1 Artist | 新增 `debut_date_candidates` 欄位 | R06-01 規則 R-date-candidates；P571 雙值案例 |
| V2-05 | §1 Artist | `redirects` 的 `redirect_to` 明確指向主筆 `artist_uuid`；新增重定向壓平規則 | R07-03 §6.3 |
| V2-06 | §1 Artist | UI 規則新增：不得顯示 `artist_uuid` | R07-03 §2.2 C-UUID-2R-4 |
| V2-07 | §2 Event | 新增 `event_uuid`（永久關聯鍵）；`event_id` 改為穩定別名；`artist_ids` 改為 `artist_uuids`（UUID 陣列），新增顯示用 `artist_slugs` | 任務 1 定案；R07-03 §4 |
| V2-08 | §2 Event | 新增 `previous_titles` 欄位（前版僅文字提及） | R07-03 §4.3 C-EVT-4 |
| V2-09 | §2 Event | 新增 `ends_at_utc` 與 `end_date_precision` | 活動起止分開保存；多場次／長時間活動 |
| V2-10 | §2 Event | `venue_id` 值域明確為 `spot_id` | 前版未註明值域 |
| V2-11 | §2 Event | 新增售票欄位：`ticket_status`（枚舉待產品定案）、`ticket_sale_starts_at_utc`、`ticket_sale_ends_at_utc` | 任務 7 要求：售票及參與路徑 |
| V2-12 | §2 Event | 新增 `participation_deadline_utc`（參與總截止）；UI 規則新增：截止為 null 時顯示「未公布」，不得以活動開始時間冒充 | 任務 7 要求：活動日期與參與截止日期分開 |
| V2-13 | §2 Event | 新增 `evidence` 來源證據陣列（逐條含抓取時間） | 任務 7 要求：來源證據 |
| V2-14 | §2 Event | `history` 須附被合併筆 `event_uuid`、舊標題、舊日期 | R07-03 §6.2、§7.6 M-01 |
| V2-15 | §2 Event | UI 規則新增：合併後收藏遷移規則（M-04） | R07-03 §7.6 M-04 |
| V2-16 | §3 Source | `artist_ids` 值域由 slug 改為 UUID；新增顯示用 `artist_slugs` | 任務 1 定案 |
| V2-17 | §3 Source | 新增 `credibility`（來源可信度枚舉，草案定義，待產品確認 D-07-14） | 任務 7 要求：來源可信度 |
| V2-18 | §3 Source | 新增 `license_note`（條文依據與核查日期；`blocked` 時必填） | resume-C 建議；合規矩陣 |
| V2-19 | §3 Source | UI 規則新增：`secondary`／`unverified` 來源的行程須顯示「待核實」；`blocked` 來源不得作可點擊採集來源展示 | 任務 7 要求：來源可信度呈現 |
| V2-20 | §4 Spot | `spot_id` 命名規則候選格式 `spot-<slug>`（待定案）；新增 `name_aliases`、`transport_note`；`timezone_iana` 補場館時區換算規則（F-KST-03） | 任務 7 要求；resume-B F-KST-03 |
| V2-21 | §5 HowToMeetPhase | 新增 `phase_uuid`（永久關聯鍵）；`phase_id` 改為穩定別名；`event_id` 值域明確為 `event_uuid`；新增 `deadline_precision` | 任務 1 定案；任務 7 要求：各階段具穩定 phase_id、截止分開保存 |
| V2-22 | §6 關聯總覽 | 全部關聯改以 UUID 表述；Source 關聯附 `credibility` | V2-02／07／16／21 的彙總 |
| V2-23 | §7 未知值規則 | 新增活動日期與參與截止日期分開保存、分別顯示的規則；截止精度規則 | 任務 7 要求 |
| V2-24 | §8（新增） | 隱私與收錄邊界專節：禁止欄位清單、公開／私人行程邊界、證據邊界 | 任務 7 要求：僅公開合法活動 |
| — | 全文 | 未改動 | `participation_level`／`offline_relevance` 枚舉仍待產品定案（本版不自定枚舉值）；`category` 仍為 `Kpop`；`type` 仍以字串記錄待定案；快照 11 個 `snapshot_*` 欄位與顯示規則不變 |

## 10. 待確認事項

| 編號 | 事項 | 來源 |
|---|---|---|
| D-07-01 | RES-007 任務 1／D05／D06 定案原文與適用範圍（見 R07-03 §9 D-07-01）；若任務 1 僅適用 Artist，本契約 §1、§2、§5 須修正 | R07-03 §0.2-1 |
| D-07-14 | `credibility` 枚舉值（`official`／`authorized_partner`／`secondary`／`unverified`）是否由產品方確認；`secondary` 來源是否可作行程事實的交叉核對來源 | §3 |
| D-07-15 | `ticket_status` 枚舉值（候選 `not_yet`／`on_sale`／`sold_out`／`not_applicable`／`unknown` 僅供參考，不得逕行採用） | §2 |
| D-07-08 | `spot_id`／`venue_id` 的命名規則（候選 `spot-<slug>`）與去重方式（同場館多名、連鎖店分店） | §4 |
| D-07-04 | Event 別名 `evt-<slug>` 的 slug 生成規則與 `tour_id` 分配規則（沿用 R06-05 §3） | §2 |
| D-07-16 | `participation_level` 與 `offline_relevance` 的枚舉值（沿用 RES-006 待確認事項，產品方定案前保持 null） | §2 |
| D-07-17 | How to Meet 各階段是否支援多語言（沿用 RES-006 待確認事項） | §5 |
| D-07-18 | `artists` 是否進 Supabase 或先以靜態 JSON 驗證（建議先靜態 JSON，待 V0.2 驗收後再決定；沿用 RES-006 待確認事項） | §1 |
| D-07-06 | `star_id` 過渡方案（值改為 UUID 或維持 slug＋伺服器端解析）與欄位更名（見 R07-03 §8.3） | R07-03 §9 |
| D-07-09 | F-14 情境鍵三選一（首選 B，見 R07-03 §7.3） | R07-03 §9 |
| D-07-11 | 合併安全契約 M-01～M-08 是否批准為設計基準 | R07-03 §9 |
| D-07-12 | R07-03 統一身份契約草案整體是否批准為設計基準 | R07-03 §9 |

## 11. 限制與聲明

- 本文件為唯讀研究，未修改正式 schema、正式前端、正式 `data/events.json`、migration、Supabase；正式 schema 變更須另立任務與 migration。
- 本契約全部新增欄位與枚舉草案皆為候選方案，未獲 PM 批准前不得據此修改程式碼、分支或遠端資料庫；與 Muse 的協調以研究文件提出契約草案及待確認事項、交 PM 確認的方式進行。
- F-14-PAIR 實作細節（migration 0013）對本輪 clone 而言為 UNVERIFIED；本契約不對 0013 的實作細節作事實主張。
- 合規事項見 resume-C 合規矩陣；本契約不改變任何來源的合規狀態，不得以契約已寫為由啟用受限來源的自動採集。
