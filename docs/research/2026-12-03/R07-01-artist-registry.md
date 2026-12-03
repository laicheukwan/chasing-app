# R07-01｜Artist Registry 修正（UUID 為永久關聯鍵）（CHASING-RES-007-A）

- 任務 ID：CHASING-RES-007-A
- 研究日期：2026-12-04
- 工作目錄：`~/workspace/research/chasing-res-001-004/`
- 基準研究 HEAD：`c39e861b9d6b555f653cf67d61e9cf6e1e8b474e`（研究分支 `research/data-sources`，本地 archive 副本已核對存在）
- 研究基準 commit：`868162299feda772205f27cf99b6023d06241bda`（本地 archive 副本已核對存在）
- 核心分支 `v0.2-accounts-sync` HEAD：`0b92fa7a`（任務書所載；本地 archive 副本為 2026-12-03 歸檔點 `d6b4188`，未含該 commit，見 §8 第 4 點）
- 狀態：RESEARCHED / PENDING REVIEW（未標記 APPROVED）
- 產出：`prototype/artists-v3.json`（schema_version `res-007-r07-01-prototype-3`）、`prototype/events-v1.json`（見 §6）、`prototype/validate-res007.py`、`prototype/test-log-res007.md`、`prototype/fixtures/fixtures-events-res007.json`、`R07-04-fixture-report.md`
- 性質：僅為研究目錄內的隔離原型修正。**不修改正式 `data/artists.json`（該檔案尚未建立）、正式採集器、Actions、前端、正式資料庫、main、`v0.2-accounts-sync`、migration 或 Supabase；不推送、不合併。**

## 1. 修正總覽

v3 以 `prototype/artists-v2.json`（RES-006／R06-01，schema_version `res-006-r06-01-prototype-2`）為基礎，**僅做結構修正**；已驗證事實值逐字保留。唯一實質變更：**永久關聯鍵由 `artist_id` slug 改為 `uuid`**；slug、MBID、QID、alias 改為映射層。

| # | 修正 | 說明 |
|---|---|---|
| C1 | 關聯鍵改為 uuid | `members`／`member_of` 由 slug 改填 uuid（程式對照轉換，非手打） |
| C2 | 七個 UUID 逐字繼承 | 由 v2 程式讀取、斷言核對，不得重新分配（見 §3） |
| C3 | 新增 `slug_role` 與 `mapping_layer` | slug、MBID、QID、alias、`legacy_star_id` 明確為映射層 |
| C4 | `legacy_mapping` 每條補 `uuid` | ive 填入已驗證 uuid；s2–s10 未驗證者為 `null`，不得編造 |
| C5 | `merge_and_redirect_policy` 新增 `r07_01_note` | redirects 須同時含 uuid 與 slug，兩者須指向同一筆 |
| C6 | `identity_checks` 更新 | `members_use_artist_id`／`member_of_use_artist_id` 改為 `members_use_uuid`／`member_of_use_uuid`，新增 `slug_mapping_consistent` |
| C7 | 版本欄位升級 | schema_version `res-007-r07-01-prototype-3`，task_id `CHASING-RES-007-A`，新增 `benchmark_commit` |
| — | 無內容改動 | 七筆的 artist_id、uuid、MBID、QID、出生日期、姓名、aliases、sources、license_notes、`debut_date_candidates` 皆與 v2 逐字相同（驗證腳本 `R-v3-facts-verbatim[*]` 逐欄比對，見 R07-04） |

生成方式：`prototype/build_artists_v3.py` 以程式讀取 v2、對照 slug→uuid 轉換後寫出 v3；UUID 全程未經手打。該生成腳本一併保留，供審查者重現。

## 2. 關聯鍵變更：v2（slug）→ v3（uuid）

### 2.1 對照

| 項目 | v2（R06-01，方案 B） | v3（本任務） |
|---|---|---|
| 內部主鍵／永久關聯鍵 | `artist_id` slug（人類可讀永久代碼） | `uuid`（UUID v4） |
| uuid 角色 | 內部唯一鍵，僅供去重／除錯，不出現在關聯欄位 | 永久關聯鍵：所有機器關聯皆以 uuid 為值 |
| slug 角色 | 主鍵 | 映射層：人類可讀代碼，顯示／除錯／人工書寫用 |
| MBID／QID | 外部映射 | 外部映射（不變） |
| alias | 別名／舊名 | 映射層（不變） |
| `members`／`member_of` 值域 | slug | uuid |
| Event.`artist_ids` 值域 | slug | uuid |
| `legacy_mapping` | `artist_id`（slug）＋`legacy_star_id` | 補 `uuid` 欄位；`artist_id` 保留為 slug 顯示標籤 |
| `user_follows`／`posts` 的 `star_id` 值域 | slug | uuid（遷移時轉換，見 §5） |

v2 的 `association_rule` 原文已由 v3 取代，僅供追溯，不再作為規則引用：

> v2 原文：「關聯一律用 `artist_id` slug（人類可讀永久代碼）。members、member_of、Event.artist_ids、legacy_mapping.artist_id 及 user_follows / posts 的 star_id 值域皆為 artist_id；uuid 只作內部唯一鍵，不得出現在任何關聯欄位；MBID / QID 亦不得作關聯值。」

### 2.2 變更理由（本任務書的設計決定）

1. **外部映射會變，內部鍵不應跟著變**：v2 選 slug 為主鍵的理由是 MBID／QID 可能因社群合併／拆分而變更；但 slug 本身亦非全無變更風險——(G)I-DLE 的 slug 化規則至今未定案（`gidle` vs `(g)i-dle`，見 R06-01 §8.3），團名改名、大小寫與特殊字元都可能迫使 slug 更正。uuid 與任何人類可讀命名完全脫鉤，是唯一不受命名爭議影響的鍵。
2. **合併與更正只動映射層**：uuid 一經分配永久不變；改名、合併、外部 ID 變更、slug 更正都只改映射欄位，不改關聯值，不產生級聯改寫。
3. **與 SEC-09 的 D05／D06「永久 UUID 契約」方向一致**：任務書要求 UUID 為永久關聯鍵。但須明言——**D05／D06 的定義在本輪無法核實**：SEC-09 前置關卡（2026-12-04 04:14）已確認，PM 批准的 D05–D10 在分支 `DECISIONS.md`、R02 報告、RES-006 文件、記憶中皆查無定義。因此 v3 的 UUID 關聯鍵規則**以本任務書為依據，非已驗證 PM 決策**；正式採用前須 PM 明確定義並定案（見 §8 待決策第 1 點）。本文件不把任務書的指示寫成已批准的決策。

### 2.3 變更代價（誠實記錄）

- **可讀性下降**：`members: ["aedcfac7-..."]` 不再一眼可讀；日誌、測試夾具、人工對照須經 slug↔uuid 對照表轉換。顯示層仍用 slug 與姓名，uuid 不對外顯示為身份。
- **遷移成本**：正式切換時，`user_follows`／`posts` 的 `star_id`、Event 的 `artist_ids`、收藏關聯皆須由 slug 轉 uuid；舊 s1–s10 對照須補 uuid（v3 已預留欄位）。遷移未批准前，正式系統仍沿用現行值，不得混用兩種鍵。
- **夾具規則編號陳舊**：既有 14 個夾具的 `expected_failed_rules` 為 v2 編號（檔案凍結未改）；v3 下 FX-10／FX-11／FX-12 的觸發規則已變更，verdict 不變，詳見 R07-04 §2。FX-11 的原目的（「關聯欄位誤用 uuid」）在 v3 下語義反轉，見 R07-04 §2.2。

## 3. UUID 清單（七筆，逐字繼承）

判定標準與 R06-01 §2 相同：UUID v4＝第 3 組首字為 `4`，第 4 組首字為 `8`／`9`／`a`／`b`，全小寫十六進位。

| artist_id（slug，映射層） | uuid（永久關聯鍵） | 類型 | MBID | QID |
|---|---|---|---|---|
| `ive` | `6a5d3421-d604-446d-9d8b-e2d5de08166a` | group | `b2f2216a-d7a9-4ce0-8b8f-f494d9a8c196` | Q109375061 |
| `anyujin` | `aedcfac7-7016-4e6b-a1f3-67cdd6784bba` | person | `d66ad998-f9a5-4a41-a16a-85f14370bf6d` | Q55694622 |
| `gaeul` | `a407dc12-5774-441d-8e92-d43190abed2c` | person | `eda711be-0f0f-4573-8af0-8f1458c92efe` | Q109420011 |
| `wonyoung` | `525d91b9-6238-44d9-a597-26125237356b` | person | `0391efc7-0105-4c87-a0ac-4665e1119ba8` | Q56476186 |
| `liz` | `ee1de04d-5064-4017-8663-9ccc9a66b048` | person | `0cce4ad9-35d3-486e-b325-98b7afc2bce9` | Q109420139 |
| `rei` | `e861d2ce-a42e-47ca-b99d-efe3f5a62efa` | person | `68c84656-b9c8-4e10-985e-e02e26da7f01` | Q109571132 |
| `leeseo` | `80ca3b72-1148-4f79-9839-a4e16260fa8e` | person | `751ec284-78ff-4913-9ff4-720925feb231` | Q109572155 |

核對方式（非人工目視）：

- 生成時 `build_artists_v3.py` 以程式斷言 v2 讀出的 slug→uuid 對照與上表逐字相同，否則拒絕寫出。
- 驗證腳本 `validate-res007.py` 的 `R-v3-uuid-inherited-verbatim` 重新載入 `artists-v2.json` 比對七筆 uuid 全等；`R-v3-facts-verbatim[*]` 逐欄比對事實值。兩者皆通過（257/257，見 R07-04 §1）。
- 關聯改寫結果：`ive` 的 `members` 為六名成員的 uuid；六名成員的 `member_of` 皆為 `["6a5d3421-d604-446d-9d8b-e2d5de08166a"]`；雙向一致（驗證腳本 `R-members-bidirectional` 逐對檢查）。

## 4. 映射層設計

| 映射項 | 值域／格式 | 變更規則 | 能否作關聯值 |
|---|---|---|---|
| `artist_id` slug | `^[a-z0-9]+(-[a-z0-9]+)*$`，全域唯一 | 原則永久不變；改名不改 slug。僅在 slug 化規則定案後須更正時才可變更，舊 slug 移入 redirects（附 `redirect_to_uuid`），uuid 不變 | 否（顯示／除錯／人工書寫用；機器關聯須解析為 uuid） |
| MBID | UUID v4 形狀，可為 null，全域唯一（非空） | 社群合併／拆分而變更時更新欄位，舊值移入 `previous_ids`（附 change_date、reason、source），不刪除歷史 | 否 |
| QID | `^Q\d+$`，可為 null，全域唯一（非空） | 同 MBID | 否 |
| alias | 字串陣列 | 改名後舊名移入；搜尋用，不得作識別碼 | 否 |
| `legacy_star_id`（s1–s10） | 舊前端序號 | 遷移期對照鍵，不得新增、不得反向用作藝人身份 | 否 |
| 外部平台 ID（Spotify／Apple Music／YouTube／Melon／X／Instagram） | 各平台格式，可為 null | 未核實留空，不得推測填入 | 否 |

狀態誠實規則（沿用 R06-01，不變）：MBID 與 QID 皆缺時 `verification_status` 必須為 `unverified`；僅其一缺失時至多為 `partial`；只有兩者皆已人工核對且與官方來源一致時方可為 `verified`。缺失欄位一律用 `null`，不得用空字串 `""`。

`legacy_mapping` v3 形狀：每條含 `legacy_star_id`、`artist_id`（slug，顯示標籤）、`uuid`（已驗證者填入；s2–s10 未驗證者為 `null`＋`uuid_note`）、`note`。s1→`ive` 的 uuid 為 `6a5d3421-d604-446d-9d8b-e2d5de08166a`；其餘九條皆為未驗證佔位，不得寫入正式 `data/artists.json`。

## 5. 改名／合併／重定向規則（v3）

| 變更 | 處理 |
|---|---|
| 改名 | uuid 不變，`artist_id` slug 不變；舊名移入 `aliases`，`names.en`／`names.ko` 可改；MBID／QID 不變 |
| slug 更正 | 僅在 slug 化規則定案後；舊 slug 移入 redirects（附 `redirect_to_uuid`），uuid 不變；所有機器關聯不受影響 |
| 外部 ID 變更 | uuid、slug 不變；更新對應欄位，舊值移入 `previous_ids`（附 change_date、reason、source） |
| 藝人合併 | 保留較早建立的 uuid 為主；被合併筆標記 `status: merged`，不物理刪除，**uuid 永久保留、不重新分配**；其 MBID／QID 須清空並移入 `previous_ids`（須同時留檔舊 MBID 與舊 QID）；主筆與被合併筆皆記載同一條 redirects |
| redirects 形狀 | 每項須含 `merged_from`（slug）＋`merged_from_uuid`＋`redirect_to`（slug）＋`redirect_to_uuid`＋`merged_at`（真實日期）；uuid 與 slug 須指向同一筆，否則驗證失敗 |
| 重定向方向 | 被合併筆的 `merged_from` 須為自己，`redirect_to` 須為另一筆 `active` 紀錄；主筆的 `redirect_to` 須為自己，`merged_from` 須為另一筆 `merged` 紀錄 |
| 重定向鏈 | 由被合併筆沿 `redirect_to` 走，須終於一筆 `active` 紀錄，不得成環、不得自我指向 |
| 解散 | `status: disbanded`；uuid 保留，不刪除；成員 `member_of` 保留歷史指向（不清空） |

設計說明：redirects 同時保留 slug 與 uuid，是刻意的雙寫——slug 供人類閱讀與除錯，uuid 供機器解析；驗證腳本檢查兩者指向同一筆（`R-redirect-uuid-matches-slug`），任一不一致即失敗，避免雙寫漂移。既有夾具 FX-04（主筆與被合併筆皆以 slug 書寫 redirects）在 v3 下仍 PASS，因為驗證器允許 redirects 以 slug 或 uuid 書寫、但必須能解析到登錄藝人；機器關聯欄位（members／member_of／Event.artist_ids）則嚴格要求 uuid（見 R07-04 §2.2）。

## 6. Event Registry 隔離原型（`prototype/events-v1.json`）

依據 R06-05 Event Registry 設計＋UI-DATA-CONTRACT.md §2，建立 14 筆原型示例事件（全部標註 `prototype_note`，非正式事件、非已驗證真實行程；來源編號沿用 R06-05 示例編號，`source_url` 一律為 `https://example.invalid/prototype-event-source` 佔位符）。

事件身份亦為兩層，與藝人一致：`uuid`（UUID v4，永久關聯鍵）＋`event_id`（`evt-<slug>`，人類可讀映射層）＋`legacy_event_ids`（舊人工／自動 id 對照）；`source_record_ids` 為 `<source_id>:<來源原生 id>` 多對多映射；`artist_ids` 一律填藝人 uuid。

覆蓋的 R06-05 §2 案例（14 筆）：

| 案例 | 事件 | 關鍵設計 |
|---|---|---|
| 合併／重複公告 | `evt-ive-m-countdown-20261204`（M Countdown 12/4） | 兩來源 `berriz-calendar:987`＋`berriz-notice:12345`，history 記 `linked` |
| 同日多場次 | 12/6 演唱會午場／晚場 | 各自 event_id，同一 `tour_id`，`session` 欄位區分 |
| 拆分 | 12/19 演唱會＋12/20 簽售會 | 共享 `starship-notice:777`，`split_from` 註明 |
| 延期 | Fan Concert 12/6→12/13 | event_id 不變，history 記 `postponed`（舊／新日期），舊日期保留 |
| 取消 | Showcase 12/8 | `status: cancelled`，不刪除 |
| 平台不同簽售 | 12/9 Ktown4u／YES24 各一場 | 平台不同即不同活動，不得合併 |
| 活動合併 | `evt-ive-m-countdown-20261204-dup` | `status: merged`、uuid 保留、來源已移交主筆、舊自動 id 留 `legacy_event_ids` |
| 跨年撞 id | 金唱片大獎 2027-01-10 | 拒絕沿用 `ive-gda-0110`，event_id 含年份 |
| 團體＋成員同場 | AAA 團體活動＋安俞真個人主持 | 兩筆分開，`artist_ids` 分別為 IVE／ANYUJIN 的 uuid，不互相推導 |
| 待核實＋全日程換算 | 簽售會 12/14（pending_review） | 場館衝突進 `pending_review`；`is_all_day=true`，`starts_at_utc` 15:00Z（12/13）→KST 日期 12/14 |

**未收入的案例**：R06-05 的「多藝人同台（IVE＋aespa）」未收入。aespa 尚未註冊、無已驗證 uuid；按「未知資料不得猜測」規則，不得編造 aespa 的 uuid 填入。待 aespa 實查建檔後再補該案例，見 §8。

## 7. 驗證結果摘要

驗證腳本 `prototype/validate-res007.py`（離線 Layer 1 靜態檢查，不呼叫外部 API），實跑結果見 `prototype/test-log-res007.md` 與 `R07-04-fixture-report.md`：

- `artists-v3.json`：257 項檢查，257 通過，0 失敗（含七 UUID 與 v2 逐字比對、事實值逐欄比對）。
- `events-v1.json`：333 項檢查，333 通過，0 失敗。
- 既有 14 個身份夾具：14/14 案 verdict 與預期一致（預期 PASS 4 案、預期 FAIL 10 案皆為負向測試，實跑 FAIL 即通過）。
- 補充活動夾具 13 案（去重／合併／時間解析／來源衝突）：13/13 案 verdict 與預期一致（預期 PASS 6 案、預期 FAIL 7 案）。

## 8. 待確認事項（UNVERIFIED）

1. **UUID 作永久關聯鍵的正式採用待 PM 定案**：v3 僅為研究原型。D05／D06「永久 UUID 契約」的定義在分支 `DECISIONS.md`、R02 報告、RES-006 文件中查無（SEC-09 前置關卡同一發現，2026-12-04 04:14 整輪暫停）。正式切換涉及 `user_follows`／`posts`／Event.`artist_ids` 的遷移，須 PM 明確定義 D05／D06 後另立任務決定；在此之前正式系統不得混用兩種鍵。
2. **核心分支 HEAD 的本地核對**：任務書稱 `v0.2-accounts-sync` HEAD 為 `0b92fa7a`；本地 archive 副本（`chasing-app/.git`，2026-12-03 歸檔點 `d6b4188`）未含該 commit，無法在本地獨立核對。該值以任務書＋MEMORY.md（SEC-08 恢復交付完成）為準，標 UNVERIFIED（本地副本）。
3. **(G)I-DLE 的 slug 不一致**（沿用 R06-01 §8.3）：`artists.json` legacy_mapping 用 `gidle`，補充架構文件 §8.3 寫 `(g)i-dle`；slug 化規則尚未定案，v3 沿用 `gidle` 未擅改。
4. **REI & LIZ 小分隊是否有獨立 Wikidata Q 號**（沿用 R06-01）：MBID `985ff2f8-d9b8-4b3f-978c-6aa6d227e4af` 已驗證，獨立 Q 號未確認；若無，`wikidata_qid` 留空建檔。
5. **s2–s10 各團的 MBID／Q 號**：尚未實查，不可寫入正式 `data/artists.json`。
6. **六名成員各自的 `member_since`**：MB 只記錄範圍 2021-11-02 至 2021-11-07，未逐人對照。
7. **IVE 出道日**：Wikidata P571 雙值 2021-12-01／2021-11-02，須人工判定；v3 保留 candidates 未判定。
8. **多藝人同台案例**：aespa 未註冊，無已驗證 uuid，events-v1 未收該案例（見 §6）。
9. **夾具規則編號陳舊**：`fixtures.json` 的 `expected_failed_rules` 為 v2 編號，檔案凍結未改；v3 下 FX-10／FX-11／FX-12 觸發規則已變更（verdict 不變），見 R07-04 §2。
10. **Layer 2／3 未跑**：本輪未做新的身份人工核實、未呼叫 MusicBrainz／Wikidata API；MBID／QID／出生日期沿用 RES-002／E1 已驗證結果。Layer 1 通過 ≠ 身份已無可驗。

## 9. 限制

- 本輪只在研究目錄內新增／生成檔案；未修改 `prototype/artists.json`、`prototype/artists-v2.json`、`prototype/fixtures/fixtures.json`、`prototype/validate_artists.py`（四檔 mtime 仍為 2026-12-03，未動）；未修改正式檔案、未推送、未改動任何倉庫分支。
- 本文件與 v3、events-v1、驗證腳本、夾具皆為 RESEARCHED / PENDING REVIEW，未標記 APPROVED；不得據此修改正式前端、正式 `data/artists.json`、正式 schema、migration 或 Supabase。
- 本輪未啟用新來源、未付費、未繞過任何平台限制；未收集私人航班、住宿、住址及非公開行程。
