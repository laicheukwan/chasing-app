# R06-05｜Event Registry 與去重（CHASING-RES-006）

- 任務 ID：CHASING-RES-006-R06-05
- 研究日期：2026-12-03
- 基準研究 HEAD：`06b9eeb28b30a7ac70645e1b8aaa15106534f841`
- 研究分支：`research/data-sources`
- 狀態：RESEARCHED / PENDING REVIEW（未標記 APPROVED）
- 性質：僅為設計研究，**不修改正式 schema、正式 `data/events.json`、正式採集器或 GitHub Actions**。

## 0. 現況（已驗證事實，00515f78）

現行 `data/events.json` 的活動身份有兩種，互不相容：

| 來源 | event_id 形式 | 例 |
|---|---|---|
| 人工 curated-events.json | 手工 slug：`<藝人>-<類型>-<月日>` | `ive-sbs-manager-0109`、`ive-fansign-k-monstar-0110`、`ive-gda-0110` |
| 自動抓取 makeAutoEvent | `auto-<來源>-<來源原生 id>` | `auto-x-<tweet id>`、`auto-berriz-<noticeId>`、`auto-berriz-cal-<id>`、`auto-starship-<id>`、`auto-yt-<videoId>`、`auto-ig-<shortcode>`、`auto-ive-<base64>` |

現行去重（fetch-events.mjs `dedupe`／`tokenClash`）只在**單次執行內**比對：人工優先、同 id 丟棄、同日標題歸一化相同丟棄、跨語言 token 交集（日期差 ≤1 天、交集佔較小一方 token 集一半以上、電視台 token 守衛、類型組守衛、簽售平台守衛）。去重結果**不持久化**：下一次執行重新比對，沒有「這兩條已確認是同一活動」的永久記錄。

### 現況風險（已驗證）

1. **人工 id 無年份**：`ive-gda-0110` 只含月日，2027 年同一天若再有金唱片大獎會撞 id。人工 id 由人工維護，撞 id 時後寫的會被去重丟棄（`seen.has(ev.id)` 直接跳過），無警告。
2. **自動 id 隨來源變**：同一活動若從 Berriz 公告與 Berriz 日曆兩個來源出現，得到兩個不同 id（`auto-berriz-<noticeId>` vs `auto-berriz-cal-<id>`），只能靠 tokenClash 猜測是否同一條；若標題 token 不足（純韓文標題無拉丁 token），`titleTokens` 為空集，`tokenClash` 直接回 false，去重失效。
3. **id 不穩定**：`auto-ive-<base64>` 取句子前 60 字元的 base64 前 12 字元，句子改一個字就換 id；`auto-ig-` 用 shortcode，相對穩定，但 shortcode 來自 Apify 非官方抓取。
4. **延期／取消／改名無身份延續**：現行模型沒有活動狀態欄位，延期只是舊條目消失、新條目出現；收藏快照（`user_favorites` 的 11 個 `snapshot_*` 欄位）存的是顯示文字，活動時間變更時舊快照不得誤顯示為有效最新資訊（RES-005 已記錄此約束）。另見 R06-02 §3 快照 KST 核查：純 `HH:MM` 一律以 `Asia/Seoul` 換算，非 UTC+9 場館（如台北）的快照時間會存錯 1 小時且狀態仍為 `active`；反之 Berriz 日曆帶真實時間的活動因時間寫成 `"15:10 KST"` 字串、不符回填正則，快照時間存 NULL；新增路徑的快照時間由客戶端決定，資料庫不驗算；`snapshot_status` 的 `changed`／`cancelled` 更新依賴 A03 寫入路徑，R06-02 未見實作（UNVERIFIED）。
5. **去重不比對藝人**：`dedupe`／`tokenClash` 不檢查 `star` 欄位，兩位不同藝人同日標題高度重合的活動（如同一場拼盤演唱會、同一檔打歌節目）會被當成同一行程只留一條（R06-02 §1.5、§4 R1、§5 第 3 項）。另 `tokenClash` 的簽售平台例外只比對標題，平台只寫在正文的兩場不同簽售會仍可能誤併（R06-02 推論 P2）。
6. **每小時必提交**：`payload.updatedAt` 每次執行都重寫為當下時間，`data/events.json` 每小時必有 diff，workflow「有變化才提交」實際每小時都會提交（R06-02 §1.7）。

## 1. Event Registry 設計

### 1.1 兩層身份

| 欄位 | 含義 | 規則 |
|---|---|---|
| `source_record_id` | 來源公告的身份 | 格式 `<source_id>:<來源原生 id>`，例如 `berriz-notice:12345`、`berriz-calendar:987`、`starship-notice:42`、`x-tweet:1999999999999999999`、`youtube-video:abc123`、`instagram-post:ABCdef`。同一則公告永遠對應同一個 `source_record_id`，不隨標題改動而變。 |
| `event_id` | CHASING 永久活動身份 | 格式 `evt-<slug>`，例如 `evt-ive-m-countdown-2026-12-04`。一經分配永久不變，延期、取消、改名、場館變更都保持同一 `event_id`。新活動由 Registry 分配，人工核實後確認。 |

`source_record_id` 與 `event_id` 是多對多映射表（Event Registry 本體）：

```json
{
  "event_id": "evt-ive-m-countdown-2026-12-04",
  "source_record_ids": ["berriz-calendar:987", "berriz-notice:12345"],
  "status": "active",
  "first_seen_at": "2026-12-01T10:00:00Z",
  "history": [
    {"at": "2026-12-03T09:00:00Z", "change": "created", "source_record_id": "berriz-calendar:987"},
    {"at": "2026-12-03T10:00:00Z", "change": "linked", "source_record_id": "berriz-notice:12345", "note": "同一活動，公告補充了售票資訊"}
  ]
}
```

### 1.2 一則公告含多活動／多場次的拆分

- 一則公告若含多個活動（例如「12/6 演唱會＋12/7 簽售會」），拆成多筆 Event，每筆有自己的 `event_id`，但共享同一個 `source_record_id`，並在 `split_from` 註明來源公告與拆分依據（日期、場次、類型）。
- 同一活動多場次（例如巡演首爾場 12/6、12/7 兩場）：**每場一筆 Event**，`event_id` 區分場次（`…-2026-12-06`、`…-2026-12-07`），並以 `tour_id`／`parent_event_id` 關聯為同一巡演，不得合併成一筆，否則報名、售票、截止日期無法分開記錄。
- 拆分規則：日期不同即拆分；同日不同場次（午場／晚場）即拆分；同日同場次但類型不同（見面會＋簽售會）即拆分。

### 1.3 多來源指向同一活動的匹配

匹配分三層，缺一不可降級：

1. **硬匹配**：`source_record_id` 已登記在同一 `event_id` 下（例如 Berriz 日曆 id 與公告 id 已人工確認為同一活動）。
2. **強匹配**：日期相同（或全日程條目允許 ±1 天，見 KST 換算）＋場館相同＋活動類型相同＋標題 token 交集達標（沿用現行 tokenClash 規則）。
3. **弱匹配**：只滿足部分條件（例如日期相同但場館未公布）→ 不自動合併，進入待核實流程（見 1.5），由人工確認後才寫入 Registry。

**禁止**：只憑標題相似自動合併；只憑日期相同自動合併；把不同平台的簽售會合併（平台不同即不同活動，現行 tokenClash 已有此守衛）。

### 1.4 延期、取消、改名、場館變更

| 變更 | 處理 |
|---|---|
| 延期 | `event_id` 不變；`starts_at_utc` 更新；`history` 記一筆 `postponed`（舊日期、新日期、來源）；舊日期保留在 history，不刪除。 |
| 取消 | `event_id` 不變；`status` 改為 `cancelled`；不刪除該筆；前端顯示「已取消」，收藏快照不得誤顯示為有效。 |
| 改名 | `event_id` 不變；舊標題移入 `previous_titles`；不改主鍵。 |
| 場館變更 | `event_id` 不變；`venue_id` 更新；`history` 記一筆 `venue_changed`。 |
| 活動拆分 | 原 `event_id` 保留給第一場／主活動，新場次分配新 `event_id`，以 `split_from` 關聯。 |
| 活動合併 | 保留較早建立的 `event_id` 為主，另一筆的 `event_id` 寫入主筆的 `merged_from`，被合併筆標記 `status: merged`，不物理刪除（與 RES-005 藝人合併政策一致）。 |

### 1.5 不確定匹配進入待核實流程

- 凡弱匹配、或硬匹配與強匹配結果衝突、或兩個來源標題／日期／場館互相矛盾，一律不自動寫入，進入 `verification_status: pending_review` 佇列。
- 待核實佇列每筆須附：兩個來源的 `source_record_id`、比對分數與比對依據、建議動作（合併／分開／再等官方更新）。
- 人工確認前，前端顯示兩筆為獨立活動，不得自行合併顯示。

### 1.6 現有 event_id 的相容映射

- 現有人工 id（`ive-sbs-manager-0109` 等）與自動 id（`auto-berriz-cal-<id>` 等）全部保留為 `legacy_event_ids`，寫入 Registry 的對照表，不得刪除。
- 遷移期：`data/events.json` 的 `id` 欄位暫不改；Registry 內部以新 `event_id` 為主鍵，對外輸出時同時帶 `event_id` 與 `legacy_event_ids`，前端與收藏（`user_favorites.event_id`、`user_events.linked_event_id`）先讀舊 id，待正式實作批准後再切換。
- 遷移完成前，**禁止**用新 `event_id` 改寫現有收藏關聯；收藏快照的 11 個 `snapshot_*` 欄位與顯示規則不變。
- 多藝人共同活動：`artist_ids` 為陣列（例如 IVE 與 aespa 同台：`["ive", "aespa"]`）；團體活動關聯團體 `artist_id`，成員個人活動關聯成員 `artist_id`，團體＋成員同時出現時兩者並列，不互相推導（沿用 RES-005 規則）。
- 日期、場次、城市、場館、活動類型匹配欄位見 R06-06 UI-DATA-CONTRACT.md。

## 2. 測試案例（Registry 驗證用，不污染正式資料）

| 案例 | 輸入 | 預期結果 |
|---|---|---|
| 合併 | Berriz 日曆 `berriz-calendar:987`（M Countdown 12/4）＋ Berriz 公告 `berriz-notice:12345`（同活動，補售票資訊） | 同一 `event_id`，`source_record_ids` 含兩筆，history 記 `linked` |
| 拆分 | 一則 Starship 公告含「12/6 演唱會＋12/7 簽售會」 | 兩筆 Event，各自 `event_id`，共享 `source_record_id`，`split_from` 註明 |
| 延期 | 演唱會由 12/6 延至 12/13，官方公告為證 | `event_id` 不變，`starts_at_utc` 更新，history 記 `postponed`，舊日期保留 |
| 取消 | 拼盤演出取消，官方公告為證 | `status: cancelled`，不刪除，前端顯示「已取消」 |
| 重複公告 | 同一活動在 Berriz 公告與 Starship 公告各出現一次，日期、場館、類型相同 | 強匹配，合併為同一 `event_id` |
| 同日多場次 | 巡演首爾場 12/6 午場＋晚場，同一公告 | 兩筆 Event，各自 `event_id`，`tour_id` 相同 |
| 平台不同簽售 | 同日同專輯，Ktown4u 與 YES24 各一場簽售 | 兩筆 Event，不合併（平台不同即不同活動） |
| 待核實 | 兩來源日期相同、標題相似但場館一為「首爾」一為「待確認」 | 不自動合併，進 `pending_review` 佇列 |
| 跨年撞 id | 2027 年金唱片大獎 1/10，人工 id 仍寫 `ive-gda-0110` | Registry 拒絕沿用舊 id，分配新 `event_id`，舊 id 寫入 `legacy_event_ids` |
| 多藝人同台 | IVE 與 aespa 同台拼盤 | 一筆 Event，`artist_ids: ["ive", "aespa"]` |
| 團體＋成員同場 | IVE 團體活動，安俞真另有個人主持 | 團體活動關聯 `["ive"]`，個人活動關聯 `["anyujin"]`，兩筆分開 |

## 3. 待確認事項

- `event_id` 的 slug 生成規則（是否含藝人、類型、日期；多場次後綴格式）須由產品方定案。
- Registry 本身的儲存位置：先靜態 JSON 原型（`data/event-registry.json` 原型），抑或直接進 Supabase，須另立任務決定；本研究不作決定。
- 現有 `data/events.json` 約 147 筆（2026-01-09 至 2027-01-31，含 33 場簽售會，見 MEMORY.md），條數 UNVERIFIED（ARCHITECTURE.md 另稱 148 筆，R06-02 未全文計數，147／148 待核）的回填方式：全量回填或只回填未來活動，須由產品方定案。
- 收藏快照的 KST 時間假設核查結果見 R06-02 審計 §3：純 `HH:MM` 一律以 `Asia/Seoul` 換算（台北等非 UTC+9 場館存錯 1 小時）；Berriz 日曆 `"15:10 KST"` 字串不符回填正則，快照時間存 NULL；`snapshot_status` 的 `changed`／`cancelled` 更新依賴 A03 寫入路徑，R06-02 未見實作（UNVERIFIED）。
- `tour_id` 的分配規則與巡演識別方式待確認。

## 4. 授權證據

- 本文件為設計研究，不修改正式 schema、正式 `data/events.json`、正式採集器、GitHub Actions、main、核心開發分支、migration 或 Supabase。
- 僅公開合法活動，不收集私人航班、住宿、住址及非公開行程。
