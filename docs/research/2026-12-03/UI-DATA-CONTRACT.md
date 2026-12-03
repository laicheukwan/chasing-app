# UI-DATA-CONTRACT.md（CHASING-RES-006，供 UI V2 使用）

- 任務 ID：CHASING-RES-006-R06-06
- 研究日期：2026-12-03
- 基準研究 HEAD：`06b9eeb28b30a7ac70645e1b8aaa15106534f841`
- 研究分支：`research/data-sources`
- 狀態：RESEARCHED / PENDING REVIEW（未標記 APPROVED）
- 性質：資料契約，供 UI V2 原型使用。**不修改正式 schema、正式前端、正式 `data/events.json` 或 Supabase**；正式 schema 變更須另立任務與 migration。

## 0. 讀法

- `required`：UI 必須能處理（缺失時按「未知值規則」顯示，不得當機）。
- `nullable`：可為 null；null 表示「未確認／未知」，不得用空字串代替。
- `verification_status`：`verified`／`partial`／`unverified`／`pending_review`；非 `verified` 的筆，UI 須顯示「待核實」。
- 所有日期時間皆以 UTC 儲存，顯示時由前端轉 KST／CST；原始公告文字另存，不得只存轉換後的值。
- 僅公開合法活動，不收集私人航班、住宿、住址及非公開行程。

## 1. Artist（藝人）

來源：RES-005 `prototype/artists.json`（schema_version res-005-prototype-1），R06-01 補正後為 `prototype/artists-v2.json`。

| 欄位 | 類型 | 規則 |
|---|---|---|
| `artist_id` | string，required | CHASING 自有永久 slug（小寫 ASCII，如 `ive`、`anyujin`、`rei-liz`），一經分配永久不變；改名、合併不改此欄。 |
| `uuid` | string（UUID v4），required | 內部唯一鍵，與 slug 分離；UI 不顯示，關聯一律用 `artist_id`。 |
| `type` | enum，required | `group`／`person`／`subunit`。 |
| `status` | enum，required | `active`／`merged`（R06-01 新增的每筆狀態欄位；被合併筆標記 `merged`，不物理刪除，MBID／QID 清空並移入 `previous_ids`）。七筆原型皆為 `active`。 |
| `names.en` | string，required | 官方英文名。 |
| `names.ko` | string，required | 韓文名。 |
| `names.zh` | string，nullable | 中文名；未核實留空。 |
| `names.sort_name` | string，nullable | 排序用名。 |
| `aliases` | string[]，required | 別名；改名後舊名移入此處。 |
| `date_of_birth` | string（YYYY-MM-DD），nullable | 團體為 null；未核實留空。 |
| `debut_date` | string（YYYY-MM-DD），nullable | 未核實留空；Wikidata P571 雙值案例（IVE 2021-12-01／2021-11-02）須人工判定後才填。 |
| `member_of` | string[]（artist_id），required | 成員所屬團體；團體為空陣列。 |
| `members` | string[]（artist_id），required | 團體成員；個人為空陣列。與 `member_of` 須互相一致。 |
| `part_of` | string[]（artist_id），nullable | 小分隊所屬團體。 |
| `external_ids` | object，required | 全部欄位可為 null：`musicbrainz_mbid`、`wikidata_qid`、`spotify_artist_id`、`apple_music_artist_id`、`youtube_channel_id`、`melon_artist_id`、`x_handle`、`instagram_handle`。MBID 與 QID 可同時缺失，缺失仍可建檔。 |
| `previous_ids` | array，required | 外部 ID 變更歷史（舊值、變更日期、原因、來源）；不刪除歷史。 |
| `redirects` | array，required | 合併記錄（`merged_from`、`merged_at`）；被合併筆標記 `status: merged`，不物理刪除。 |
| `verification_status` | enum，required | `verified`／`partial`／`unverified`。 |
| `verified_at` | string（YYYY-MM-DD），nullable | 最後核實日期。 |
| `sources` | string[]（URL），required | 每筆至少一個可追溯來源。 |
| `license_notes` | string，nullable | 資料授權說明（CC0／CC BY-NC-SA 等，分開記錄）。 |

UI 規則：`partial`／`unverified` 的藝人顯示「待核實」；外部 ID 缺失時不顯示該平台連結，不顯示「未知平台」。

## 2. Event（活動）

來源：現行 `data/events.json`（00515f78）＋ R06-05 Event Registry。

| 欄位 | 類型 | 規則 |
|---|---|---|
| `event_id` | string，required | CHASING 永久活動身份（`evt-<slug>`）；延期、取消、改名、場館變更保持不變。遷移期另帶 `legacy_event_ids`（現有人工／自動 id 對照）。 |
| `source_record_ids` | string[]，required | 來源公告身份（`<source_id>:<來源原生 id>`），多對多。 |
| `title` | string，required | 活動標題；改名後舊標題移入 `previous_titles`。 |
| `artist_ids` | string[]（artist_id），required | 多對多：團體活動 `["ive"]`，成員個人活動 `["anyujin"]`，多藝人同台 `["ive", "aespa"]`，團體＋成員同時出現時兩者並列。 |
| `announced_time_raw` | string，required | 原始公告文字（「未公布」／「待確認」／原文時間表述），不得只存轉換後的值。 |
| `timezone_iana` | string，nullable | 所在地 IANA 時區（如 `Asia/Seoul`）；無法確認為 null，不得推測。 |
| `starts_at_utc` | string（ISO 8601 UTC），nullable | 可確認的 UTC 時間；無法確認為 null。前端顯示時由 UTC 轉 KST／CST。 |
| `date_precision` | enum，required | `exact`／`date_only`／`month_only`／`unknown`：日期精度分開保存，`date_only` 不得假裝有時間。 |
| `date` | string（YYYY-MM-DD），required | 顯示用日期（KST 日期，沿用現行 Berriz 日曆換算規則）；`starts_at_utc` 為 null 時，`date` 仍以公告日期為準並標 `date_precision`。 |
| `time` | string，nullable | 顯示用時間（KST，如「15:10 KST」）；未公布寫「未公布」。 |
| `venue_id` | string，nullable | 關聯 Spot；場館變更時更新此欄，`event_id` 不變。 |
| `city` | string，nullable | 城市；未公布寫「待確認」。 |
| `location` | string，nullable | 場地顯示名；未公布寫「待確認」。 |
| `scope` | string，nullable | 範圍（韓國／亞洲／全球）；現行值保留。 |
| `category` | string，required | 現行 `Kpop`；多藝人擴展後仍為 `Kpop`，不另分。 |
| `type` | string，nullable | 活動類型（演唱會／簽售會／見面會／打歌舞台／頒獎禮等）；枚舉待產品定案前以字串記錄。 |
| `participation_level` | enum，nullable | 藝人參與程度；與 `offline_relevance` 獨立，不互相推導；枚舉值待產品定案，定案前為 null。 |
| `offline_relevance` | enum，nullable | 線下關聯程度；獨立欄位；枚舉值待產品定案。 |
| `status` | enum，required | `active`／`cancelled`／`changed`／`merged`；取消不刪除，前端顯示「已取消」。注意：RES-005《共用資料模型補正》§1 的枚舉含 `removed`，那是收藏快照 `snapshot_status` 的狀態語義（活動消失→快照記 `removed`），不屬 Event 本身；Event 層的合併狀態用 `merged`，兩者分工不同，不得混用。 |
| `tags` | string[]，required | 現行標籤保留（「自動抓取」「待核實」「簽售會」等）。 |
| `ticket_url` | string，nullable | 購票／來源連結。 |
| `platform` | string，nullable | 簽售承辦平台；認不出寫「待確認」，不猜。 |
| `source_url` | string，required | 來源連結（官方公告優先）。 |
| `first_seen_at` | string（ISO 8601 UTC），required | 首次發現時間。 |
| `verification_status` | enum，required | `verified`／`partial`／`unverified`／`pending_review`；自動抓取未核實的為 `partial`。 |
| `history` | array，required | 變更歷史（延期、取消、改名、場館變更、合併、拆分，附時間與來源）。 |

UI 規則：`status: cancelled` 顯示「已取消」；`starts_at_utc` 為 null 時顯示「未公布」，不得顯示推測時間；`verification_status` 非 `verified` 顯示「待核實」；收藏快照沿用現行 11 個 `snapshot_*` 欄位，活動取消或時間變更時舊快照不得誤顯示為有效最新資訊。

## 3. Source（來源）

來源：R06-03 `prototype/source-registry.json`。

| 欄位 | 類型 | 規則 |
|---|---|---|
| `source_id` | string，required | 獨立來源 ID（如 `berriz-ive`、`x-ivestarship`），全域唯一。 |
| `source_type` | enum，required | `official_platform`／`official_site`／`official_social`／`ticketing`。 |
| `platform` | string，required | 平台名（如 `berriz`、`x`、`youtube`）。 |
| `adapter` | string，required | 共用採集器名（如 `berriz-adapter`），參數來自 Registry，不寫死帳號。 |
| `official_url` | string，required | 官方 URL。 |
| `platform_entity_id` | string，nullable | 平台實體 ID（如 Berriz communityId `7`、YouTube 頻道 ID、X 帳號名）；查不到留空，禁止猜測。 |
| `artist_ids` | string[]，required | 關聯藝人；公司／主辦方來源可掛多藝人。 |
| `license_status` | enum，required | `verified`／`review_needed`／`blocked`；未核對前一律 `review_needed`。 |
| `cost` | enum，required | `free`／`free_quota`／`paid_per_use`；費用說明見 `cost_note`。 |
| `update_frequency` | string，required | `hourly`／`every_2h`／`daily`；未確認標 UNVERIFIED。 |
| `rate_limit` | string，nullable | 官方限流；未公開標 UNVERIFIED。 |
| `availability` | enum，required | `active`／`degraded`／`pending_review`／`blocked_by_budget`。 |
| `timezone` | string，required | 來源時區（IANA）；Berriz 日曆為 `Asia/Seoul`。 |

## 4. Spot（地點）

來源：RES-005 共用資料模型補正 §2。

| 欄位 | 類型 | 規則 |
|---|---|---|
| `spot_id` | string，required | CHASING 自定主鍵；獨立存在，不須先有活動。 |
| `name` | string，required | 地點名。 |
| `address` | string，nullable | 地址；未公布留空。 |
| `city` | string，required | 城市。 |
| `country` | string，nullable | 國家。 |
| `latitude`／`longitude` | number，nullable | 經緯度；未核實留空。 |
| `timezone_iana` | string，nullable | 所在地 IANA 時區。 |
| `spot_type` | enum，required | `venue`／`fansign_store`／`popup_store`／`meeting_point`；生咖低優先級，暫不建。 |
| `source` | string，nullable | 地點資料來源。 |

UI 規則：Spot 可獨立建立、獨立瀏覽，不依賴活動；同一地點可被多個活動共用；去重規則（同場館多名、連鎖店分店）待確認，UI 不得自動合併兩個 Spot。

## 5. HowToMeetPhase（參與階段）

來源：RES-005 共用資料模型補正 §3。

| 欄位 | 類型 | 規則 |
|---|---|---|
| `phase_id` | string，required | 穩定階段身份（`evt-<slug>-phase-<n>`），階段改名、截止日期變更保持不變。 |
| `event_id` | string，required | 所屬活動。 |
| `phase` | string，required | 階段名（如抽選報名、中籤公布、現場排隊、入場）。 |
| `deadline` | string（ISO 8601，含時區），nullable | 截止日期／時間；無法確認寫「未公布」，不編造。 |
| `deadline_timezone` | string，nullable | 截止日期的 IANA 時區。 |
| `method` | string，nullable | 參與方式；無官方資訊寫「未公布」。 |
| `source_url` | string，required | 階段資訊來源。 |
| `status` | enum，required | `upcoming`／`open`／`closed`／`unknown`；過期階段標示為已截止，不刪除。 |

一個活動對應多個階段（`how_to_meet.phases: []`），掛在 Event 下，不獨立成表；個人行程可連結到活動＋指定階段。

## 6. 關聯總覽

```
Artist (artist_id)  n ── n  Event (event_id, artist_ids: string[])
Event               n ── 1  Spot (spot_id，獨立存在)
Event               1 ── n  HowToMeetPhase (phase_id 穩定)
Event               n ── n  Source (source_record_ids)
Artist              n ── n  Artist (member_of / members，小分隊 part_of)
Source              n ── n  Artist (source.artist_ids)
```

Radar、How to Meet、Spots 只是同一批資料的不同視圖，不各建一套資料。

## 7. 未知值規則（UI 必須遵守）

- 不確定資料一律用 null，不得用空字串、不得用「未知」以外的推測值填補。
- 日期精度分開保存：只有日期、沒有時間的活動，`date_precision: date_only`，不得顯示假裝精確的時間。
- `verification_status` 非 `verified` 的筆，UI 須顯示「待核實」。
- 圖片：本契約不含任何圖片；藝人圖片授權須另行逐張核實，不得假設可自由使用。
- 授權：資料授權（CC0／CC BY-NC-SA）、API 使用條款、圖片授權分開記錄，不得混為一談。

## 8. 待確認事項

- `participation_level` 與 `offline_relevance` 的枚舉值須由產品方定案。
- `spot_id`／`venue_id` 的命名規則與去重方式。
- `event_id` 的 slug 生成規則與 `tour_id` 分配規則（見 R06-05）。
- How to Meet 各階段是否支援多語言。
- `artists` 是否進 Supabase 或先以靜態 JSON 驗證（建議先靜態 JSON，待 V0.2 驗收後再決定）。
