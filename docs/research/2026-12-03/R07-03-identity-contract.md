# R07-03｜統一身份契約草案（CHASING-RES-007-C）

- 任務 ID：CHASING-RES-007-C（任務 3：與 Muse 協調 Event UUID、Context ID、F-14 限額及合併安全契約）
- 研究日期：2026-12-04
- 工作目錄：`~/workspace/research/chasing-res-001-004/`
- 基準：研究分支 `research/data-sources` HEAD `c39e861b9d6b555f653cf67d61e9cf6e1e8b474e`（依任務簡述；本輪工作目錄非 git 倉庫，本輪未重核該 HEAD）；研究基準 commit `868162299feda772205f27cf99b6023d06241bda`
- 狀態：RESEARCHED / PENDING REVIEW（未標記 APPROVED）
- 性質：研究文件，提交 PM 確認。**不得據此修改 Muse 的實作或分支**——不修改 main、`v0.2-accounts-sync`、migration、Supabase、正式採集器、Actions、前端、正式資料庫；不啟用新來源、不付費、不繞過平台限制；不推送、不合併分支。

## 0. 讀法與證據分級

- **已驗證事實**：本輪以唯讀方式直接讀檔、比對所得，或前輪研究已驗證且本輪逐字覆核者，附原始來源。
- **技術推論**：由已驗證事實推導的工程判斷，未經實測，僅供決策參考。
- **候選方案**：本文件提出的建議，未經 PM 批准，不得據此修改程式碼、分支或遠端資料庫。
- **待確認事項／UNVERIFIED**：無法核實者一律標 `UNVERIFIED`，不得推測填補。
- 核查日期一律為 2026-12-04；前輪事實沿用其原核查日期並註明。

### 0.1 本輪直接核查的來源（2026-12-04）

| 來源 | 核查方式 | 結果要點 |
|---|---|---|
| `chasing-app/supabase/migrations/`（本地 clone 副本） | 列目 | 僅 0001–0012，**無 migration 0013**；本輪 clone 內亦無 `f14`／`context_key`／`evt:` 字串（見 §7.1） |
| `prototype/artists-v2.json` | 讀檔核對頂層規則 | `schema_version` 為 `res-006-r06-01-prototype-2`；`association_rule` 仍為「關聯一律用 artist_id slug，uuid 不得出現在關聯欄位」；`uuid_role` 仍為「僅供內部去重與除錯，不作顯示身份、不對外暴露、不寫入關聯欄位」；7 筆皆 `active` |
| `補充架構-身份識別方案比較.md`、R06-01、R06-05、UI-DATA-CONTRACT.md（RES-006 版）、`resume-B-身份契約-KST-夾具.md`、`CHASING-RES-006-恢復交付-回報.md` | 全文比對 | 見各節引用；RES-006 草案條文編號（C-UUID、C-LEGACY、C-RENAME、C-MERGE、C-EXT、C-EVENT、C-F14）沿用 |

### 0.2 兩項前提與其證據狀態

1. **RES-007 任務 1 已定：UUID 為永久關聯鍵。** 本輪工作目錄內**沒有任務 1 的產出檔案**，任務 1 的原文、適用範圍（僅 Artist，抑或 Artist＋Event）與理由本輪無法覆核；本草案以任務簡述所載「RES-007 任務 1 定為 UUID 為永久關聯鍵」為前提起草（見 §2）。補充證據（2026-12-04 04:12 授權記錄，見 MEMORY.md）：SEC-09 授權時載明「依 D05／D06 採用永久 UUID 契約」，與任務 1 的定案方向一致；但**同一日 04:14 的更新記錄**：PM 批准的 D05–D10 在分支 DECISIONS.md、R02 報告、RES-006 文件、記憶中皆查無定義（遠端 DECISIONS.md 全文 grep D05–D10 為 0 命中），SEC-09 整輪已暫停、等待用戶補齊定義。因此 D05／D06 的確切條文目前仍待補齊，本草案的前提仍以任務簡述為準，PM 確認時請一併確認任務 1／D05／D06 的定案原文（待確認 D-07-01）。
2. **F-14-PAIR 實作細節仍為 UNVERIFIED。** 任務背景稱 `v0.2-accounts-sync` 現 HEAD 為 `0b92fa7a`、含 migration 0013；但本輪本地 clone 副本內僅有 migration 0001–0012，無 0013，且全文檢索無 `f14`／`context_key` 字串（見 §7.1）。本草案對 0013 的函數名、表結構、計數器實作**不作任何事實主張**；§7 的審查僅針對任務簡述所載的方案文字（每對每情境每日 1 條，雙向共用；情境由伺服器端衍生為 `evt:<event_id>` 或 `standalone:<post_id>`）。下一輪若取得含 0013 的 clone，須覆核 §7 各條（待確認 D-07-10）。

## 1. 總則：身份命名空間總表（R07-03 修訂版）

任何兩個不同命名空間的值，即使字串恰好相同，也不得互相比較、互相參照或互相取代。比較前須先標明命名空間。**粗體**為本輪相對 RES-006 草案的修訂處（修訂理由見 §2）。

| 命名空間 | 格式 | 主鍵／角色 | 唯一性 | 來源 |
|---|---|---|---|---|
| **`artist_uuid`** | UUID v4，36 字元 | **Artist 永久關聯鍵（canonical key）**；全部關聯一律用此值 | 全域唯一，永久不變，與 `artist_id` 一一對應 | **RES-007 任務 1 定案（前提，見 §0.2-1）；修正 RES-006 C-UUID-2** |
| `artist_id` | slug `^[a-z0-9]+(-[a-z0-9]+)*$`，如 `ive`、`anyujin`、`rei-liz` | **Artist 穩定別名（stable alias）**：人類可讀、永久不變的查詢／顯示代碼；**不再是關聯鍵**，但仍為合法值域的查詢鍵（經對照表解析為 `artist_uuid`） | 全域唯一，永久不變 | RES-005 方案 B；R06-01 §3.2；本輪角色修訂，見 §2 |
| `mbid` | UUID（建議 v4 形狀） | MusicBrainz 外部映射 | 非空時全域唯一；可為 null | 已驗證事實（RES-002／E1 實查；R06-01 §2） |
| `qid` | `^Q\d+$` | Wikidata 外部映射 | 非空時全域唯一；可為 null | 已驗證事實（RES-003／E1 實查；R06-01 §2） |
| `legacy_star_id` | `s1`–`s10` | 舊體系團體序號，**僅遷移期對照鍵**，不是身份 | s1–s10 各唯一；不可新增 | 已驗證事實（migration 0002 檔頭；`index.html` L1474–1483） |
| **`event_uuid`** | UUID v4，36 字元 | **Event 永久關聯鍵（canonical key）**；收藏、個人行程、F-14 情境鍵後綴（見 §7.4）的最終目標值 | 全域唯一，永久不變，與 `event_id` 一一對應 | **RES-007 任務 1 定案的 Event 層延伸（前提，見 §0.2-1、§4）** |
| `event_id`（Registry 新制） | `evt-<slug>`，如 `evt-ive-m-countdown-2026-12-04` | **Event 穩定別名**：人類可讀的永久活動代碼；遷移期對外顯示與舊 id 對照用，**不再是關聯鍵** | 全域唯一，永久不變 | R06-05 §1.1；本輪角色修訂，見 §4 |
| `event_id`（現行） | 人工 slug（如 `ive-sbs-manager-0109`）或 `auto-<來源>-<平台原生 id>` | Event 現行身份；收藏與個人行程目前參照此值 | 檔案內唯一；**無年份、無藝人命名空間** | 已驗證事實（R06-02 §1.4；R06-05 §0） |
| `source_record_id` | `<source_id>:<來源原生 id>`，如 `berriz-notice:12345` | 來源公告身份；與 `event_uuid` 多對多 | 同一則公告永遠同一值 | R06-05 §1.1；本輪僅改掛載目標（`event_id`→`event_uuid`），見 §4 |
| `spot_id` | CHASING 自定（命名規則待定，見 D-07-08） | Spot 主鍵，獨立存在 | 全域唯一 | UI-DATA-CONTRACT §4；命名規則待確認 |
| `phase_id` | `evt-<slug>-phase-<n>` | HowToMeet 階段穩定別名 | 全域唯一，階段改名／截止變更保持不變 | UI-DATA-CONTRACT §5 |
| **`phase_uuid`** | UUID v4，36 字元 | **HowToMeet 階段永久關聯鍵**；個人行程連結到指定階段時用此值 | 全域唯一，永久不變，與 `phase_id` 一一對應 | **RES-007 任務 1 定案的階段層延伸（見 §4.4）** |
| `f14_context_key` | 見 §7（定案建議為 `f14-ctx:evt:<event_uuid>` 或 `f14-ctx:standalone:<post_id>`；現行實作文字為 `evt:<event_id>`／`standalone:<post_id>`，UNVERIFIED） | **F-14-PAIR 速率限制情境鍵**，僅供 F-14 計數器使用 | 每對每情境每日 1 條，雙向共用 | 任務簡述所載方案；本輪定案建議見 §7.3 |
| `user_id` | auth UUID | 對話／收藏／關注的當事人身份 | 全域唯一 | 已驗證事實（migration 0001–0003 結構；F-14 計數主體為人，非藝人） |
| `post_id` | posts 表主鍵（UUID，待核） | 貼文身份；僅作 `standalone:` 情境鍵的後綴 | 全域唯一 | UNVERIFIED（本輪未讀 0003 全文核對 `posts.id` 型別，沿用 resume-B 註記） |

## 2. UUID 與 slug 分離（修訂 RES-006 C-UUID）

### 2.1 修訂說明：RES-006 草案與本草案的銜接／修正

RES-006 草案（R06-01 §3.2 定案、`resume-B` C-UUID-2）規定「關聯一律用 `artist_id` slug；uuid 只作內部唯一鍵，不出現在關聯欄位」，理由是 slug 可讀、穩定，且 uuid 不對外暴露。RES-007 任務 1 改定 **UUID 為永久關聯鍵**。本草案以任務 1 為準，作以下銜接與修正——**修正的只有「誰是關聯鍵」，其餘不變**：

| 項目 | RES-006 草案 | R07-03 草案（本輪） | 性質 |
|---|---|---|---|
| 關聯鍵（canonical key） | `artist_id` slug | **`artist_uuid`／`event_uuid`／`phase_uuid`** | **修正（任務 1 定案）** |
| slug 的角色 | 關聯鍵＋顯示代碼 | **穩定別名**：查詢鍵、顯示代碼、URL 可讀段；須經對照表解析為 UUID 後才作關聯 | **修正（角色降級，非廢除）** |
| uuid 的角色 | 內部唯一鍵，不寫入關聯欄位、不對外暴露 | **永久關聯鍵**：寫入關聯欄位；可在 API／資料載荷中出現，但**不得作顯示身份**（顯示仍用 slug／官方名） | **修正（C-UUID-3 廢止「不寫入關聯欄位」部分）** |
| uuid v4 要求 | 必填、v4、唯一、與 slug 一一對應 | 不變 | 保留 |
| slug 永久不變 | 一經分配永久不變，不跟改名 | 不變（別名亦永久不變；見 §5） | 保留 |
| MBID／QID | 外部映射，不得作關聯值 | 不變 | 保留 |
| 名字／別名 | 不得作識別碼 | 不變 | 保留 |
| 狀態誠實規則、合併政策 | 見 R06-01 | 不變（僅把關聯值由 slug 改為 UUID，見 §3、§6） | 保留 |

修正的理由（技術推論）：任務 1 的定案把「人類可讀」與「機器關聯」徹底分工——slug 繼續承擔可讀性，UUID 承擔關聯的永久性。兩者皆永久不變，因此關聯鍵由 slug 改為 UUID 不會引進新的不穩定來源；反之，若日後 slug 規則需調整（如 `(G)I-DLE` 的 `gidle` vs `(g)i-dle` 之爭，見 §8），關聯層不再受波及。代價是關聯值失去人類可讀性：日誌、測試夾具、使用者回報須同時記錄 slug（顯示）與 UUID（關聯），除錯時以 slug 對照 UUID（見 §2.2 C-UUID-2R-4）。

### 2.2 修訂條文（C-UUID-2R，取代 RES-006 C-UUID-2／C-UUID-3）

- **C-UUID-2R-1**：每筆 Artist 同時擁有 `artist_id`（slug，穩定別名）與 `artist_uuid`（UUID v4，永久關聯鍵），兩者一一對應，皆必填、皆全域唯一，且 `artist_uuid ≠ artist_id`。Event、HowToMeetPhase 同理（`event_uuid`↔`event_id`、`phase_uuid`↔`phase_id`）。
- **C-UUID-2R-2**：關聯欄位一律填 UUID，適用欄位：Artist 的 `members`／`member_of`／`part_of`（值為對方 `artist_uuid`）、Event 的 `artist_uuids`（取代 RES-006 的 `artist_ids` slug 陣列；顯示層可另附唯讀 `artist_slugs`，見 UI-DATA-CONTRACT-v2 §2）、Registry 的 `source_record_ids` 掛載目標為 `event_uuid`、`user_follows`／`posts` 的藝人參照（見 §8.3）、收藏 `user_favorites`／個人行程 `user_events` 的活動參照（目標為 `event_uuid`，見 §4.3）、個人行程連結的階段參照（`phase_uuid`）。**slug、MBID、QID、名字皆不得出現在關聯欄位。**
- **C-UUID-2R-3**：slug 仍為合法查詢鍵，但只作查詢入口：任何以 slug 寫入／查詢的路徑，須在伺服器端（或寫入校驗層）經 `artist_id ↔ artist_uuid` 對照表解析為 UUID 後才作關聯；查無對照者拒絕寫入，不得寫入裸 slug、不得以 slug 猜測 UUID。對照表即 Registry／`data/artists.json` 內同一筆的兩個欄位，不得另建無版本管理的對照表。
- **C-UUID-2R-4**：UUID 可在 API 回應、資料載荷、關聯欄位中出現，但**不得作顯示身份**：前端顯示、URL 可讀段、日誌摘要、使用者回報一律用 slug 或官方名；UUID 僅在除錯查詢、去重、關聯比對時使用。前端除錯日誌如需引用 UUID，須同時附 slug。
- **C-UUID-2R-5**：UUID 生成須為 v4（版本位 `4`、variant 位 `8`／`9`／`a`／`b`）。**已知缺口（已驗證事實，沿用 resume-B）**：RES-005 `validate_artists.py` 的 `UUID_RE` 只檢查十六進位格式，不檢查版本位；R06-01 夾具 FX-06（版本 1 的 UUID）即針對此缺口，舊腳本會誤放。驗證器改版前，任何「UUID 格式 PASS」不得解讀為「UUID v4 PASS」。
- **C-UUID-2R-6**：UUID 一經分配永久不變；合併、改名、外部 ID 變更、slug 規則調整皆不得改 UUID。被合併筆的 UUID 隨該筆保留（該筆標 `merged`，不物理刪除），不得回收重用（見 §6）。
- **C-UUID-2R-7（對 R06-01 夾具的影響，須改版）**：R06-01 夾具 FX-11（關聯欄位誤用 uuid，預期 FAIL）與 FX-12（Event.artist_ids 誤用 MBID，預期 FAIL）的前提是「關聯一律用 slug」。任務 1 定案後，FX-11 的行為**反轉**——關聯欄位填合法 UUID 且目標存在時應為 PASS，填 slug 反為 FAIL；FX-12 仍為 FAIL（MBID 仍不得作關聯值），但其正確對照改為填 `event_uuid`／`artist_uuid`。**14 個夾具的預期 verdict 與驗證腳本須按本草案修訂後重新登記、重新批准執行；在本輪，不得逕改 FX-11／FX-12 的預期值，也不得宣稱其已通過。**（待確認 D-07-02）

## 3. Artist 身份層

承接 RES-005 方案 B（CHASING 自有身份為內部主鍵，MBID／QID 為外部映射）與 R06-01 補正，僅把關聯鍵由 slug 改為 UUID（見 §2）。

- **C-ART-1（身份欄位）**：每筆 Artist 必含 `artist_uuid`（永久關聯鍵）、`artist_id`（穩定別名 slug）、`type`（`group`／`person`／`subunit`）、`status`（`active`／`merged`／`disbanded`；`disbanded` 沿用 C-RENAME-2，R06-01 原型 7 筆皆為 `active`）、`names`（`en`／`ko` 必填，`zh` 可空）、`aliases`、`external_ids`（MBID／QID／Spotify／Apple Music／YouTube／Melon／X／IG，全部可為 null）、`previous_ids`、`redirects`、`verification_status`、`verified_at`、`sources`、`license_notes`。欄位定義與 UI 呈現見 UI-DATA-CONTRACT-v2 §1。
- **C-ART-2（成員關係）**：團體 `members` 為成員 `artist_uuid` 陣列；成員 `member_of` 為所屬團體 `artist_uuid` 陣列；小分隊 `part_of` 為所屬團體 `artist_uuid` 陣列。`members` 與 `member_of` 須雙向一致（R06-01 規則 R-members-bidirectional，改以 UUID 比對）；小分隊 `part_of`／`members` 同理。顯示層可另附唯讀 slug 陣列（`members_slugs` 等），僅供顯示，不得作關聯。
- **C-ART-3（外部 ID 唯一性，沿用 C-EXT）**：MBID 與 QID 各自可為 `null`；**兩者同時為 `null` 仍可建檔**，建檔條件只要求 `artist_id`（slug 合法、全域唯一）與 `artist_uuid`（v4、全域唯一）合法。狀態誠實規則：兩者皆缺時 `verification_status` 必須為 `unverified`；僅其中一項缺失時至多為 `partial`；只有兩者皆已人工核對且與官方來源一致時方可為 `verified`。缺失欄位一律用 `null`，不得用空字串。非空 MBID／QID 各自全域唯一；`status=merged` 的被合併筆除外，但其 MBID／QID 須已清空並移入 `previous_ids`（見 §6）。
- **C-ART-4（驗證分層，沿用 R06-01 §6.1）**：Layer 1 格式檢查（可離線）通過 ≠ Layer 2 身份核實 ≠ Layer 3 外部 API 實測通過。RES-005 的 116 項檢查全部屬於 Layer 1；其 MBID／QID「與已驗證值一致」的檢查依賴前輪實測期望值快照，本身不是一次新的 API 實測。
- **C-ART-5（小分隊）**：小分隊獨立建檔（`type: "subunit"`，`part_of` 指回團體，`members` 列成員），不得併入團體筆。建議 `artist_id` 為成員 slug 以連字號串接（如 `rei-liz`）；其 Wikidata Q 號若無則留空建檔（REI & LIZ 小分隊 MBID `985ff2f8-d9b8-4b3f-978c-6aa6d227e4af` 已驗證，獨立 Q 號未確認，UNVERIFIED）。
- **C-ART-6（顯示名）**：顯示名以官方名為準，不得照抄 MusicBrainz 的 name 欄位（已知實例：REI 的 MB name 為日文片假名「レイ」而非韓文 레이，見 RES-002 §5）。

## 4. Event 身份層

承接 R06-05 Event Registry（候選方案，未實作），僅把關聯鍵由 `evt-<slug>` 改為 `event_uuid`（任務 1 定案的 Event 層延伸）。

### 4.1 兩層身份（修訂 R06-05 §1.1）

| 欄位 | 含義 | 規則 |
|---|---|---|
| `source_record_id` | 來源公告的身份 | 格式 `<source_id>:<來源原生 id>`，例如 `berriz-notice:12345`、`berriz-calendar:987`。同一則公告永遠對應同一個 `source_record_id`，不隨標題改動而變。 |
| `event_uuid` | CHASING 永久活動關聯鍵 | UUID v4，一經分配永久不變，延期、取消、改名、場館變更、合併皆保持同一 `event_uuid`。新活動由 Registry 分配，人工核實後確認。 |
| `event_id` | CHASING 永久活動穩定別名 | 格式 `evt-<slug>`，例如 `evt-ive-m-countdown-2026-12-04`。一經分配永久不變；為人類可讀代碼與遷移期對外顯示用；**不再是關聯鍵**，關聯一律用 `event_uuid`。 |

`source_record_id` 與 `event_uuid` 為多對多映射表（Event Registry 本體），附 `status`、`first_seen_at`、`history`。Registry 記錄同時帶 `event_id`（別名）供顯示與舊 id 對照。

### 4.2 拆分與多場次（沿用 R06-05 §1.2）

- 一則公告若含多個活動，拆成多筆 Event，每筆有自己的 `event_uuid`，但共享同一個 `source_record_id`，並在 `split_from` 註明來源公告與拆分依據（日期、場次、類型）。
- 同一活動多場次（例如巡演首爾場 12/6、12/7 兩場）：**每場一筆 Event**，`event_uuid` 各不相同，`event_id` 以日期／場次區分（`…-2026-12-06`、`…-2026-12-07`），並以 `tour_id`／`parent_event_uuid` 關聯為同一巡演，不得合併成一筆，否則報名、售票、截止日期無法分開記錄。
- 拆分規則：日期不同即拆分；同日不同場次（午場／晚場）即拆分；同日同場次但類型不同（見面會＋簽售會）即拆分。

### 4.3 現行 event_id 的相容與遷移（沿用 C-EVENT-2，改以 UUID 為目標）

- **C-EVT-1（凍結）**：現有人工 id（`ive-sbs-manager-0109` 等）與自動 id（`auto-berriz-cal-<id>` 等）全部保留為 `legacy_event_ids`，寫入 Registry 對照表，不得刪除。遷移期 `data/events.json` 的 `id` 欄位暫不改；對外輸出同時帶 `event_uuid`、`event_id` 與 `legacy_event_ids`。
- **C-EVT-2（禁止改寫收藏關聯）**：**禁止用新 `event_uuid`／新 `event_id` 改寫現有收藏關聯**（`user_favorites.event_id`、`user_events.linked_event_id` 先讀舊 id，待正式實作批准後再切換）。切換時須以 Registry 對照表逐筆轉換為 `event_uuid`，轉換前須備份（沿用 V0.2 既有 Mac 預檢／dry-run 安排，本草案不另定流程）；轉換後舊 id 值不得殘留於關聯欄位，舊 id 只保留於 `legacy_event_ids` 備查。
- **C-EVT-3（已知缺陷，已驗證事實，沿用 C-EVENT-3）**：現行人工 id 無年份（`ive-gda-0110` 只含月日，2027 年同一天再有金唱片大獎會撞 id）；自動 id 隨來源變（同一活動在 Berriz 公告與日曆各得一 id，只能靠 tokenClash 猜測）；`auto-ive-<base64>` 取句子前 60 字元，改一字即換 id；`dedupe`／`tokenClash` 不比對藝人，跨藝人同日高度重合標題會被誤併。Registry 的硬匹配／強匹配／弱匹配三層（R06-05 §1.3）為候選修復方案，未實作。**`event_uuid` 的分配即為對此的結構修復**：不穩定的現行 id 只進 `legacy_event_ids`，不再承擔關聯職責。
- **C-EVT-4（變更語義，沿用 C-EVENT-4）**：延期／取消／改名／場館變更皆保持同一 `event_uuid` 與同一 `event_id`；延期更新 `starts_at_utc` 並記 `history`（舊日期保留）；取消改 `status: cancelled`，不刪除，前端顯示「已取消」，收藏快照不得誤顯示為有效；改名舊標題移入 `previous_titles`；活動合併保留較早 `event_uuid`，被合併筆標 `merged`，不物理刪除（見 §6）。
- **C-EVT-5（藝人關聯）**：Event 的藝人關聯欄位為 `artist_uuids`（UUID 陣列，見 C-UUID-2R-2）。團體活動關聯團體 UUID，成員個人活動關聯成員 UUID，團體＋成員同時出現時兩者並列，不互相推導；多藝人同台如 IVE 與 aespa 同台時並列兩者 UUID。顯示層可另附唯讀 `artist_slugs`，僅供顯示。
- **C-EVT-6（時間欄位，沿用 C-EVENT-7）**：`announced_time_raw`（原始公告文字，不得只存轉換後的值）＋`timezone_iana`（所在地 IANA 時區，無法確認為 null，不得推測）＋`starts_at_utc`（可確認的 UTC 時間，否則 null）＋`date_precision`（`exact`／`date_only`／`month_only`／`unknown`）四者分開保存；`date_only` 不得假裝有時間。活動日期與參與截止日期分開保存，見 UI-DATA-CONTRACT-v2 §2、§5。

### 4.4 HowToMeetPhase 身份

- 每階段同時擁有 `phase_uuid`（永久關聯鍵）與 `phase_id`（穩定別名，格式 `evt-<slug>-phase-<n>`，階段改名、截止日期變更保持不變）。個人行程（`user_events`）連結到活動＋指定階段時，活動用 `event_uuid`、階段用 `phase_uuid`。
- 一個活動對應多個階段（`how_to_meet.phases: []`），掛在 Event 下，不獨立成表（沿用 RES-005 共用資料模型補正 §3）。

## 5. 改名

- **C-RENAME-1（沿用）**：改名不改 `artist_uuid`，亦不改 `artist_id`。`artist_id` 是代碼，不是名字；一經分配永久不變，不因改名、換公司、換團而變。舊名移入 `aliases`；`names.en`／`names.ko` 可改；`artist_uuid`／MBID／QID 不變。（已驗證事實：補充架構文件 §5；R06-01 規則 R-rename；夾具 FX-02 預期 PASS——FX-02 的預期 verdict 不受任務 1 影響，因改名不涉及關聯鍵。）
- **C-RENAME-2（沿用）**：團體解散後重組／同名新團：新團配新 `artist_uuid` 與新 `artist_id`，舊筆標 `status: "disbanded"` 保留，不刪除、不重用其 UUID 或 slug。
- **C-RENAME-3（沿用）**：改名須留檔：`aliases` 須含舊名，`history`／變更記錄須附改名日期與來源。
- **C-RENAME-4（Event 改名，沿用 C-EVENT-4）**：活動改名不改 `event_uuid`，亦不改 `event_id`（即使 `evt-<slug>` 含有舊類型詞）；舊標題移入 `previous_titles`，`history` 記一筆 `renamed`（舊標題、新標題、來源）。
- **C-RENAME-5（技術推論）**：改名不影響任何關聯（關聯皆用不變的 UUID），亦不影響 F-14 情境鍵（情境鍵不含藝人名或活動標題，見 §7）。

## 6. 合併、別名、重定向

### 6.1 Artist 合併（沿用 C-MERGE，關聯值改為 UUID）

- **C-MERGE-1**：發現兩筆實為同一藝人時，保留較早建立的 `artist_uuid` 為主筆，另一筆的 `artist_uuid` 與 `artist_id` 寫入主筆的 `redirects`（附 `merged_from`、`merged_at`，且每項須含 `redirect_to` 指向主筆的 `artist_uuid`）；被合併筆標記 `status: "merged"`，**不物理刪除**。
- **C-MERGE-2**：被合併筆的 MBID／QID **須清空並移入 `previous_ids`**（每項含 `id`、`field`、`change_date`、`reason`、`source`），否則非空外部 ID 全域唯一性檢查仍會攔下合併後的檔案。主筆的 `redirects` 須含 `merged_from` 與 `redirect_to`；`redirect_to` 不得自我指向，重定向鏈不得成環，終點須為現存 `active` 紀錄。被合併筆的 `artist_uuid` 與 `artist_id` 隨該筆保留，不得回收重用；任何以被合併筆 UUID／slug 查詢者，須經 `redirects` 解析至主筆（見 §6.3）。
- **C-MERGE-3**：外部 ID（MBID／QID）因社群合併／拆分而變更時：更新對應欄位，舊值移入 `previous_ids`，不刪除歷史；主鍵與所有參照不動。（已驗證事實：補充架構文件 §3——Wikidata P434 雙值實為 REI & LIZ 小分隊 MBID `985ff2f8-d9b8-4b3f-978c-6aa6d227e4af`，非重複；寫入時只取無限定語或 rank 為 preferred 的第一條。）
- **C-MERGE-4**：合併判定屬 Layer 2（身份核實），須人工參與，不得僅憑 MBID 相同自動合併——MBID 相同亦可能為小分隊／合唱名義誤掛（見 C-MERGE-3 實例）。
- **C-MERGE-5（別名）**：`aliases` 為顯示／搜尋用別名陣列，不具身份效力：別名相同不報錯，消歧靠 `artist_uuid`／`artist_id`／MBID／QID，不靠名字或別名。名字相同亦不報錯（夾具 FX-01 預期 PASS：同名兩人，`artist_uuid`／`artist_id`／MBID／QID 皆不同即合法）。
- **C-MERGE-6（錯誤合併的更正）**：合併事後證偽時，恢復被合併筆為 `active`，並自 `previous_ids` 恢復其 MBID／QID（附更正記錄：日期、原因、來源）；主筆 `redirects` 中對應項標記 `reversed_at`，不刪除歷史。更正不溯及既往的關聯寫入：合併期間以主筆 UUID 建立的關聯（關注、發文、收藏）**不回遷**至被恢復筆，須以 `history` 留檔並由人工逐筆覆核是否需手動調整。

### 6.2 Event 合併（沿用 R06-05 §1.4，關聯值改為 UUID）

- **C-EVT-MERGE-1**：活動合併保留較早建立的 `event_uuid` 為主，另一筆的 `event_uuid` 與 `event_id` 寫入主筆的 `merged_from`；被合併筆標記 `status: merged`，不物理刪除。
- **C-EVT-MERGE-2**：被合併筆的 `source_record_ids` 併入主筆（去重後聯集），`history` 記一筆 `merged`（被合併筆 UUID、合併日期、原因、來源）；被合併筆的 `legacy_event_ids` 亦併入主筆備查。被合併筆的 `event_uuid` 與 `event_id` 不得回收重用。
- **C-EVT-MERGE-3**：活動拆分時，原 `event_uuid` 保留給第一場／主活動，新場次分配新 `event_uuid`，以 `split_from`（來源 `event_uuid`＋拆分依據）關聯。

### 6.3 重定向解析規則

- 任何查詢、關注、發文、收藏、F-14 情境推導（見 §7）以已合併 UUID／slug 為鍵時，須經 `redirects`／`merged_from` 解析至現存 `active` 主筆；解析失敗（目標不存在、鏈成環、終點非 `active`）者拒絕寫入，不得以字串前綴猜測放行。
- 重定向鏈長度不得超過 1 跳為原則：合併的合併（A 併入 B，B 又併入 C）須在第二次合併時把 A 的重定向目標直接改寫為 C（附歷史記錄），不得留下 A→B→C 的鏈。舊鏈若已存在，須於下一次合併處理時壓平。

## 7. F-14 情境鍵：審查、定案建議與合併安全

### 7.1 審查對象與證據狀態

- 任務簡述所載 F-14-PAIR 情境化方案：**每對每情境每日 1 條，雙向共用；情境由伺服器端衍生為 `evt:<event_id>` 或 `standalone:<post_id>`**。
- **證據狀態：UNVERIFIED（對本輪 clone 而言）。** 本輪 clone（`chasing-app/`）內僅有 migration 0001–0012，**無 migration 0013**；本輪全文檢索 `supabase/`、`index.html`、`scripts/` 無 `f14`／`context_key`／`evt:` 字串。`DECISIONS.md` F-14 條目（2026-12-02）記載的是舊版全域方案——帖子每日 35 條、舉報 10 條、對話 15 條，「每日」以資料庫時區日（UTC，非 KST）計，「每對（發起人，擁有者）每日 1 條對話未實作」。情境化方案的實作檔（migration 0013）不在本輪 clone 內，本節對其實作細節（函數名、表結構、觸發器）**不作任何事實主張**；以下審查僅針對任務簡述所載的方案文字，並以 clone 內已驗證事實為對照。
- 另據任務背景（非 clone 實證）：SEC-08 已完成 F-14-PAIR 情境化實作（migration 0013，255 行），完整回歸 333/333；`v0.2-accounts-sync` 現 HEAD 為 `0b92fa7a`、含 0013。該背景不在本輪核查範圍內，引用時標明來源為任務背景，不作本輪已驗證事實。

### 7.2 審查結論：情境鍵與 Artist／Event 身份不衝突，但有真實混淆面

| 審查點 | 判定 | 依據 |
|---|---|---|
| 情境鍵是否會與 `artist_uuid`／`artist_id` 混用 | **不衝突，但須禁令**：情境鍵不含藝人維度，計數主體是「一對使用者＋一個情境」，不是藝人；但若日後有人把藝人 UUID／slug 當情境後綴，即生混用 | §7.5 C-F14-1、 C-F14-2 |
| 情境鍵是否會與 `event_uuid`／`event_id` 混用 | **有真實混淆面，須隔離**：`evt:` 前綴與 Registry 別名 `evt-<slug>` 共用 `evt` 字首，且後綴皆為 event 身份字串；另現行 event id 本身不穩定（見 §4.3 C-EVT-3），情境鍵若以後綴沿用現行 id 即繼承其不穩定性 | §7.5 C-F14-3、 C-F14-4 |
| 情境鍵是否會與 MBID／QID 混用 | **不衝突**：情境鍵後綴為 event 或 post 身份，不含藝人外部 ID；但須禁令防止日後擴充時誤填 | §7.5 C-F14-2 |
| 情境鍵是否會與 `legacy_star_id`（s1–s10）混用 | **不衝突**：情境鍵不含 `star_id`；但 `user_follows`／`posts` 的藝人參照由 slug 改寫為 UUID 期間，須防止舊 `sN` 值流入情境推導 | §7.5 C-F14-2、§8.3 |
| 情境鍵是否會與 `user_id` 混用 | **不衝突，但須分工明確**：F-14 的「對」是兩個 `user_id`（auth UUID），情境鍵是計數的第三維；三者不得互相取代 | §7.5 C-F14-1 |
| 情境鍵是否會與合併互相影響 | **有真實風險，須合併安全契約**：活動合併若遷移或合併情境計數，等於合併後限額重設（見 §7.6） | §7.5 C-F14-4、§7.6 |

### 7.3 F-14 情境鍵三選一：定案建議

RES-006 草案（resume-B C-F14-3）提出三選一，推薦 B 或 C，待定案。本草案覆核後**維持推薦 B 或 C，並明確首選為 B**，理由如下：

| 選項 | 內容 | 評估 | 本草案建議 |
|---|---|---|---|
| **A：維持現狀** | 情境鍵維持 `evt:<event_id>`／`standalone:<post_id>`；全程式碼庫以 `evt:`（冒號）精確匹配，禁止以 `evt` 前綴模糊匹配；並在 F-14 相關註解與測試中明文標示與 `evt-<slug>` 的區別 | 零遷移成本；但防範完全依賴人手不犯錯（精確匹配、註解、測試三者任一鬆動即生誤判），與 D007 最低限度營運（使用者已明確表示不會後續維護運營）直接衝突；且後綴沿用現行不穩定的 event id，情境鍵繼承其不穩定性 | **不推薦** |
| **B：改用 `f14-ctx:` 前綴（首選）** | 情境鍵改為 `f14-ctx:evt:<event_uuid>`／`f14-ctx:standalone:<post_id>`；即在現行格式前加命名空間前綴 `f14-ctx:`，後綴的 event 身份改用永久 `event_uuid` | 以命名空間前綴徹底區分速率限制鍵與身份值：任何以 `evt-`／`evt:`／`f14-ctx:` 任一前綴的模糊匹配都不會跨命名空間誤判；改動只在情境鍵構造處（伺服器端一處），不改表結構、不改關聯欄位；舊鍵 `evt:<event_id>` 須於切換日（UTC 日邊界）起停用，歷史計數不遷移（見 §7.5 C-F14-4） | **首選推薦** |
| **C：改為結構化欄位** | 情境鍵不以字串拼接表達，改為結構化欄位（`context_type`＋`context_ref` 兩欄：`context_type` ∈ {`event`，`standalone`}，`context_ref` 為 `event_uuid` 或 `post_id`）；字串形式只作日誌顯示（顯示格式沿用 B 的 `f14-ctx:…` 寫法） | 最乾淨：徹底消除字串前綴誤判的可能，計數查詢可用欄位精確比對；但須改表結構（另立 migration）、改計數函數與測試，工期與回歸成本高於 B；且 0013 若已按字串鍵實作並通過 333/333 回歸（任務背景），C 等於要求重寫已驗證的實作，須另立任務與回歸 | **可接受的替代方案**：若 PM 願意為結構化欄位另立 migration 與完整回歸，C 為長期最優；否則先行 B，C 列為日後 schema 修訂時的候選 |

**定案建議**：**首選 B**（`f14-ctx:evt:<event_uuid>`／`f14-ctx:standalone:<post_id>`）。若 PM 批准 B，Muse 的實作改動限於情境鍵構造處與對應測試，須另立任務執行，本草案不擅自定案 Muse 的實作細節。若 PM 選 C，須另立 migration 任務並重跑完整回歸；若 PM 選 A，須書面接受「依賴人手不犯錯」的殘留風險並登記為已知風險（見 D-07-09）。

**附帶說明（後綴由 `event_id` 改為 `event_uuid` 的理由）**：任務 1 定 UUID 為永久關聯鍵後，情境鍵後綴沿用 `event_id`（別名 slug 或更糟的現行 id）即與關聯鍵脫鉤——現行 id 不穩定（§4.3 C-EVT-3），別名雖穩定但非關聯鍵。後綴改用 `event_uuid` 使情境鍵與關聯鍵同一來源，合併、改名、Registry 切換皆不影響既有情境鍵的解析（解析時經 `redirects` 至主筆，見 §7.5 C-F14-4）。此為**候選方案**，須 PM 與 Muse 共同確認（D-07-09），因 0013 的現行實作（UNVERIFIED）以後綴為 `event_id`，改動涉及其計數鍵格式。

### 7.4 協調事項：Event UUID 與 Context ID

以下為本草案提交 PM、由 PM 與 Muse 協調確認的事項（本草案不直接修改 Muse 的實作或分支）：

1. **Event 身份的雙軌期**：Registry 上線前，F-14 情境鍵後綴只能用現行 `event_id`（人工／自動 id）；Registry 上線後，後綴改用永久 `event_uuid`。雙軌期間，同一活動可能同時存在舊鍵（`evt:<現行 id>`）與新鍵（`f14-ctx:evt:<event_uuid>`）的計數——兩者**不得合併計算**，舊鍵計數於切換日（UTC 日邊界）後自然過期失效，不得批量重寫歷史計數（見 §7.5 C-F14-4）。
2. **Context ID 的唯一事實來源**：情境鍵一律由伺服器端在對話建立當下推導，不得由客戶端傳入；推導輸入為對話所連結的 `event_uuid`（或無連結時的 `post_id`），不得由活動標題、藝人 slug、URL 參數推導。
3. **合併時的 Context ID**：活動合併時，被合併 `event_uuid` 的情境鍵**不遷移、不合併、不刪除**（見 §7.6）；合併後新對話以主筆 `event_uuid` 推導新情境鍵。被合併筆的重定向解析（§6.3）**不適用於已建立對話的情境鍵**——已建立對話的情境鍵為建立當下的快照，寫入後不再重算（見 §7.5 C-F14-4）。
4. **F-14 限額的計數單位不變**：每對每情境每日 1 條，雙向共用；「每日」以資料庫時區日（UTC，非 KST）計（沿用 DECISIONS.md F-14 已定規則，為已知限制）；情境鍵不得含日期（日期由計數器的 UTC 日邊界處理，不寫入鍵本身）；情境鍵不得含藝人（拼盤活動多藝人同台時，情境仍以單一 `event_uuid` 計，不按藝人拆分——否則同一場活動的對話額度會隨藝人數放大，違背每對每情境每日 1 條的原意）。

### 7.5 隔離規則（草案條文，候選方案；沿用 resume-B C-F14-1／2／5／6，修訂 C-F14-3／4）

- **C-F14-1（命名空間分離）**：F-14 情境鍵是**速率限制命名空間**，不是身份命名空間。情境鍵只出現在 F-14 計數邏輯（函數參數／計數表鍵）內，**不得寫入** `artist_uuid`、`artist_id`、`event_uuid`、`event_id`、`user_follows`／`posts` 的藝人參照、`user_favorites.event_id`、`user_events.linked_event_id` 任一欄位；反之，身份值亦不得直接用作情境鍵（須經 `f14-ctx:` 前綴構造，且僅在伺服器端構造）。
- **C-F14-2（後綴值域禁令）**：情境鍵後綴只允許兩種值——永久 `event_uuid`（`evt:` 分支，過渡期為現行 `event_id`，見 §7.4-1）與 `posts` 主鍵 `post_id`（`standalone:` 分支）。**禁止**以後綴填 `artist_uuid`、`artist_id`、slug、`mbid`、QID、`legacy_star_id`（`sN`）、使用者 handle 或活動標題。伺服器端推導時須以正則校驗分支格式：`evt:` 後須為已登記的 event 身份（查 Registry／events.json 值域），`standalone:` 後須為已存在的 post id；校驗失敗者拒絕建立對話（或記入待核實），不得以字串前綴猜測放行。
- **C-F14-3（字首衝突防範，定案建議見 §7.3）**：Registry 別名 `evt-<slug>`（連字號）與情境鍵 `evt:`（冒號）共用 `evt` 字首，僅以 `:`／`-` 區分，屬人眼易混、機器可分的設計。首選修復為 B（`f14-ctx:` 前綴），替代為 C（結構化欄位），不推薦 A（維持現狀）。
- **C-F14-4（情境鍵快照與繼承不穩定性的處理）**：情境鍵在對話建立當下由伺服器端**快照一次**，寫入後不再重算；活動其後延期／改名／合併皆不改變已建立對話的情境鍵（速率限制只看建立當下的情境）。活動合併時，被合併 event 身份的情境計數**不遷移、不合併**（見 §7.6）；Registry 新制上線後，情境鍵後綴改用永久 `event_uuid`，舊情境鍵以 `legacy_event_ids` 對照留檔，不得批量重寫歷史計數。切換日以 UTC 日邊界為準，舊鍵計數自然過期。
- **C-F14-5（每日邊界與雙向共用，沿用）**：見 §7.4-4。
- **C-F14-6（審計留檔，沿用）**：每次 F-14 拒絕須記 `audit_log`（沿用 0009 假名審計機制），記錄情境鍵、對話雙方假名化身份、UTC 日期；不得在日誌中寫入明文 `user_id` 以外的藝人或活動標題以外的識別資訊。情境鍵本身不含個人資料，可入日誌。

### 7.6 合併安全契約（Merge Safety Contract）

以下條款同時約束 Artist 合併、Event 合併與 F-14 限額；違反任一條即為合併流程缺陷，須回滾合併操作（恢復見 §6.1 C-MERGE-6）並登記事故。**佐證**：SEC-08 恢復交付的唯讀審查（2026-12-04 03:12，見 MEMORY.md）已實證發現 §5.4「Event ID 改名／合併會拆分限額、無別名映射」，並要求 V0.3 M2 註冊表應含改名／合併／別名程序；M-02／M-03 即為針對該發現的契約回應。同次審查另提 §5.2（standalone 未連結帖子重發新帖可取全新額度，已由 PM 批准列為已知殘留風險、V0.3 跟進）與 §5.3（service_role 豁免經 PostgREST 可能靜默失效，已列 REMOTE TEST REQUIRED），本草案不重複處理，僅列為關聯待跟進事項（見 D-07-13）。

| 編號 | 條款 | 說明 |
|---|---|---|
| M-01 | **合併保留歷史及舊 ID** | 被合併筆不物理刪除；其 UUID、slug、MBID／QID 舊值（移入 `previous_ids`）、`legacy_event_ids`、合併前 `history` 全部保留；主筆 `redirects`／`merged_from` 須完整記載合併關係（§6.1、§6.2） |
| M-02 | **禁止合併後限額重設** | 活動合併後，被合併 `event_uuid` 的 F-14 情境計數不得遷移至主筆、不得與主筆計數合併、不得清零重算；主筆的情境計數只含合併前主筆自身的計數。合併後新對話以主筆 `event_uuid` 計數，但合併前一日內已用掉的額度（不論屬於主筆或被合併筆情境）**不因合併而恢復**——任何一方在該 UTC 日內已建立對話，該對的該日額度即視為已用（按情境分別計算，不互相抵扣，亦不互相恢復） |
| M-03 | **禁止合併放大額度** | 合併不得使任何一對使用者在同一 UTC 日內可建立的對話數超過合併前可建立的數目。具體而言：合併前主筆情境與被合併筆情境各有每日 1 條額度；合併後僅主筆情境存續，每對每日仍為 1 條，不得因「兩個情境併成一個」而在合併當日取得第 2 條 |
| M-04 | **收藏與個人行程不因合併失效** | 指向被合併 `event_uuid` 的收藏（`user_favorites`）與個人行程（`user_events`）在遷移完成前不得失效；遷移時以 Registry 對照表逐筆轉為主筆 `event_uuid`，轉換前須備份；快照（11 個 `snapshot_*` 欄位）的歷史內容不得改寫，活動取消或時間變更時舊快照不得誤顯示為有效最新資訊（沿用 F-17 要求） |
| M-05 | **合併須人工批准並留檔** | 合併判定屬 Layer 2（身份核實），須人工參與；每筆合併須記錄合併日期、原因、來源、操作者（假名化）；自動化流程不得自行合併（弱匹配須進 `pending_review` 佇列，見 R06-05 §1.5） |
| M-06 | **合併可逆，但不溯及既往** | 錯誤合併的更正見 §6.1 C-MERGE-6：恢復被合併筆為 `active`，但合併期間以主筆建立的關聯不回遷；合併期間消耗的 F-14 額度不恢復、不重算 |
| M-07 | **重定向不得成環、不得懸空** | `redirect_to` 不得自我指向，重定向鏈不得成環，終點須為現存 `active` 紀錄；多重合併須壓平為 1 跳（見 §6.3） |
| M-08 | **合併不得改變已建立對話的情境鍵** | 已建立對話的情境鍵為建立當下的快照，合併後不重算、不重寫（見 §7.5 C-F14-4）；重定向解析不適用於已建立對話的情境鍵 |

## 8. 舊 ID 相容

### 8.1 s1–s10 對照（沿用 C-LEGACY，關聯目標改為 UUID）

已驗證事實（RES-005 原型 `legacy_mapping`、補充架構文件 §8.3、R06-01 §3.1）：

| legacy_star_id | artist_id（slug） | 驗證狀態 |
|---|---|---|
| s1 | `ive` | **唯一已驗證對照** |
| s2 | `aespa` | UNVERIFIED（只有前端清單，尚無 MBID／Q 號實查） |
| s3 | `blackpink` | UNVERIFIED，同上 |
| s4 | `twice` | UNVERIFIED，同上 |
| s5 | `seventeen` | UNVERIFIED，同上 |
| s6 | `newjeans` | UNVERIFIED，同上；另注意改名議題（NewJeans／NJZ），見 §5 C-RENAME-1 |
| s7 | `stray-kids` | UNVERIFIED，同上 |
| s8 | `gidle` | UNVERIFIED，同上；slug 化規則未定案（見 §8.4） |
| s9 | `itzy` | UNVERIFIED，同上 |
| s10 | `le-sserafim` | UNVERIFIED，同上 |

- **C-LEGACY-1（沿用）**：舊體系只有**團體層級**，六名成員（`anyujin`、`gaeul`、`wonyoung`、`liz`、`rei`、`leeseo`）在舊體系中**沒有任何 s 代碼**；成員的 `artist_id` 與 `artist_uuid` 為 RES-005 原型首次分配。任何把 s 代碼套用於成員的寫法皆為錯誤，不得寫入。
- **C-LEGACY-2（沿用）**：s1–s10 是寫死在前端 `index.html` L1474–1483 的團體序號，增刪藝人時序號會位移（migration 0002 檔頭註解已明言）。**不可再新增 s 代碼**；對照表只作遷移期備查。
- **C-LEGACY-3（修訂）**：`legacy_star_id` 僅為遷移期對照鍵，不得反向用作藝人身份：查詢、關注、發文、去重皆不得以 `sN` 為鍵；寫入側須先經對照表轉為 `artist_uuid`（經 `artist_id` slug 中介解析亦可，但最終寫入值須為 UUID），查無對照者拒絕寫入（應用層校驗），不得寫入裸 `sN`。
- **C-LEGACY-4（沿用）**：s2–s10 的 `artist_id` 不在原型 artists 陣列內，屬未驗證佔位。**不得**把 s2–s10 的 slug 當成已驗證身份寫入正式 `data/artists.json`；每團須逐團實查 MBID／Q 號後方可寫入（並同時分配 `artist_uuid`）。
- **C-LEGACY-5（修訂）**：已寫入正式遠端的舊值（若存在）須以一次性 UPDATE 按對照表轉換為 `artist_uuid`，轉換前須備份（沿用 V0.2 既有 Mac 預檢／dry-run 安排，本草案不另定流程）。轉換後舊 `sN` 值不得殘留於藝人參照欄位；`star_id` 欄位名是否更名為 `artist_id`／`artist_uuid` 須另立 migration 決策（見 §8.3）。

### 8.2 Event 舊 id 相容

見 §4.3 C-EVT-1／C-EVT-2：現行人工／自動 id 全部保留為 `legacy_event_ids`，凍結不變；遷移期 `data/events.json` 的 `id` 欄位暫不改；禁止用新 `event_uuid` 改寫現有收藏關聯，待正式實作批准後再切換。

### 8.3 `user_follows`／`posts` 的藝人參照過渡（二選一，待 PM 定案）

現況（已驗證事實）：`star_id` 為 `text`、無外鍵、複合主鍵 `(user_id, star_id)`；migration 註解要求入庫前先定穩定代碼表；測試夾具已用 `'IVE'` 字串。任務 1 定案後，藝人參照的最終目標值為 `artist_uuid`，過渡方案二選一：

| 選項 | 內容 | 評估 |
|---|---|---|
| **A：欄位值改為 UUID（推薦）** | `star_id` 欄位的值域改為 `artist_uuid`；寫入側先經對照表解析 slug→UUID；已寫入的舊值（`sN` 或 slug 字串）以一次性 UPDATE 按對照表轉換；欄位名是否更名為 `artist_uuid` 另立 migration 決策 | 與任務 1 一致，關聯層徹底統一；但須 migration＋資料轉換＋回歸，工期較長 |
| **B：欄位值維持 slug，伺服器端解析** | `star_id` 繼續存 slug，讀取／計數時由伺服器端即時解析為 UUID；寫入側加值域校驗（只接受已登記 slug） | 零 migration；但關聯層仍以 slug 為事實鍵，與任務 1「UUID 為永久關聯鍵」不完全一致，屬過渡性妥協；日後仍須走 A |

本草案推薦 **A**，B 僅在 PM 要求零 migration 過渡時採用。無論選 A 或 B，`star_id` 不得再接受 `sN` 新值（見 C-LEGACY-2）。

### 8.4 未決的 slug 化規則

- `(G)I-DLE` 的 slug 不一致：`artists.json` legacy_mapping 用 `gidle`，補充架構文件 §8.3 卻寫 `(g)i-dle`，契約 §5 用 `gidle`。三處未統一，slug 化規則尚未定案；本草案沿用原型 `gidle`，未擅改。**任務 1 定案後，此爭議的影響範圍縮小**：slug 不再是關聯鍵，改 slug 只影響顯示與查詢入口，不影響關聯；但仍須定案以免查詢入口分裂（待確認 D-07-07）。

## 9. 待 PM 確認事項清單

| 編號 | 事項 | 選項／說明 | 來源 |
|---|---|---|---|
| D-07-01 | RES-007 任務 1 定案的原文與適用範圍 | 請確認：UUID 為永久關聯鍵是否同時適用 Artist、Event、HowToMeetPhase？是否含 `user_follows`／`posts`／收藏的參照欄位？本草案按「三者皆適用」起草，若任務 1 僅適用 Artist，§4、§8.3 須修正。另請補齊 D05／D06 的確切條文：2026-12-04 04:14 記錄顯示 D05–D10 在分支 DECISIONS.md、R02 報告、RES-006 文件、記憶中皆查無定義（grep 0 命中），SEC-09 整輪已暫停等待定義 | §0.2-1 |
| D-07-13 | 本草案與 SEC-08 恢復交付身份安全契約 C1–C6 的對照 | SEC-08 恢復交付已提案身份安全契約 C1–C6 共 26 項要求，另 12 項 UNVERIFIED（見 MEMORY.md 2026-12-04 03:12 記錄）。PM 確認時請對照兩份契約，避免雙軌分歧；本草案的 M-01～M-08 與 C1–C6 的重疊／差異處須逐條登記 | §7.6 |
| D-07-02 | R06-01 夾具 FX-11／FX-12 的修訂與重跑 | 任務 1 定案後 FX-11 預期反轉（填合法 UUID 應 PASS）、FX-12 對照改為 UUID；驗證腳本須升級（UUID v4 版本位、日曆解析、通用關聯檢查等，見 resume-B §3.3）；修訂後的預期 verdict 與執行批准須另行確認，本輪不得逕改 | §2.2 C-UUID-2R-7 |
| D-07-03 | `artist_id` slug 是否保留為查詢鍵 | 本草案保留 slug 為查詢入口（經對照表解析為 UUID）；若 PM 要求 slug 完全退出寫入／查詢路徑（僅作顯示），C-UUID-2R-3 須收緊 | §2.2 |
| D-07-04 | Event 別名 `evt-<slug>` 的 slug 生成規則 | 是否含藝人、類型、日期；多場次後綴格式；`tour_id` 分配規則（沿用 R06-05 §3 待確認） | §4.1 |
| D-07-05 | Registry 儲存位置與回填範圍 | 先靜態 JSON 原型（`data/event-registry.json` 原型），抑或直接進 Supabase；現有約 147／148 筆（見 resume-B §2.1：events.json 148 筆、curated 147 筆）的回填方式：全量回填或只回填未來活動（沿用 R06-05 §3） | §4 |
| D-07-06 | `star_id` 過渡方案 | 選 A（值改為 UUID，須 migration＋轉換）或 B（維持 slug、伺服器端解析，過渡性）；欄位名是否更名為 `artist_uuid`；`artists` 入庫 Supabase 的觸發門檻（初步估算約 50 位藝人，待確認）及入庫後是否加外鍵約束（沿用 resume-B §1.9-5） | §8.3 |
| D-07-07 | `(G)I-DLE` 等含特殊字元團名的 slug 化規則 | `gidle` vs `(g)i-dle`；`LE SSERAFIM`（`le-sserafim`）等一併定案 | §8.4 |
| D-07-08 | `spot_id`／`venue_id` 的命名規則與去重方式 | 同場館多名、連鎖店分店的去重規則（沿用 UI-DATA-CONTRACT §8） | §1 |
| D-07-09 | **F-14 情境鍵三選一（核心定案）** | **首選 B**（`f14-ctx:evt:<event_uuid>`／`f14-ctx:standalone:<post_id>`）；替代 C（結構化欄位，須另立 migration＋重跑回歸）；不推薦 A（維持現狀，須書面接受殘留風險）。另確認：情境鍵後綴是否由 `event_id` 改為 `event_uuid`（涉 0013 計數鍵格式，須與 Muse 協調） | §7.3 |
| D-07-10 | F-14-PAIR 實作覆核 | 取得含 migration 0013 的 clone 後，以唯讀方式覆核 0013 的函數名、表結構、計數鍵格式與本草案 §7 各條是否一致；覆核前 §7 全部維持 UNVERIFIED | §7.1 |
| D-07-11 | 合併安全契約 M-01～M-08 是否批准為設計基準 | 特別是 M-02／M-03（禁止合併後限額重設／放大）與 M-04（收藏不因合併失效）；批准後，合併流程的實作與測試須另立任務 | §7.6 |
| D-07-12 | 本草案整體是否批准為設計基準 | 批准後，UI-DATA-CONTRACT-v2、驗證腳本升級、Registry 原型、F-14 協調方可據此立項；未批准前，現行檔案與行為一律不變 | 全文 |

## 10. 與 RES-006 草案銜接對照表（摘要）

| RES-006 草案條文 | R07-03 處置 |
|---|---|
| C-UUID-2（關聯一律用 slug） | **修正為 C-UUID-2R-2（關聯一律用 UUID）** |
| C-UUID-3（uuid 不寫入關聯欄位、不對外暴露） | **修正為 C-UUID-2R-4（uuid 可寫入關聯欄位與載荷，但不得作顯示身份）** |
| C-UUID-1／4／5／6（uuid 必填、v4、唯一、永久不變、對照留檔） | 保留（見 C-UUID-2R-1／5／6） |
| C-LEGACY-1／2／4（舊體系僅團體層、不可新增 s 代碼、s2–s10 不可寫入正式檔） | 保留 |
| C-LEGACY-3／5（寫入側轉換、舊值轉換） | 修訂：轉換目標改為 UUID（見 §8.1、§8.3） |
| C-RENAME-1～4（改名不改身份、解散配新身份、留檔、顯示名以官方為準） | 保留，適用對象擴及 UUID 與 slug 雙鍵（見 §5） |
| C-MERGE-1～6（合併、別名、重定向、小分隊） | 保留，關聯值改為 UUID；新增 C-MERGE-6（錯誤合併更正）與 §6.3（重定向壓平） |
| C-EXT-1～7（外部 ID 唯一性、狀態誠實、驗證分層） | 保留（見 §3 C-ART-3／4） |
| C-EVENT-1～7（Event 兩層身份、凍結、缺陷、變更語義、拆分、藝人關聯、時間四層） | 保留，關聯鍵由 `evt-<slug>` 改為 `event_uuid`（見 §4） |
| C-F14-1／2／5／6（命名空間分離、後綴禁令、每日邊界、審計） | 保留（見 §7.5） |
| C-F14-3（三選一，推薦 B 或 C） | **定案建議明確為首選 B**（見 §7.3） |
| C-F14-4（情境鍵繼承不穩定性） | 修訂：快照一次、合併不遷移計數、Registry 上線後後綴改用 `event_uuid`、切換日以 UTC 日邊界為準（見 §7.5） |
| 新增 | §7.6 合併安全契約 M-01～M-08；§4.4 階段身份（`phase_uuid`）；§8.3 `star_id` 過渡二選一 |

## 11. 限制與聲明

- 本文件為唯讀研究，未修改正式採集器、Actions、前端、資料庫、main、`v0.2-accounts-sync`、migration、Supabase；未啟用新來源、未申請付費服務、未繞過平台限制；未推送、未合併分支。
- 本草案全部條文皆為候選方案，未獲 PM 批准前不得據此修改程式碼、分支或遠端資料庫；與 Muse 的協調以研究文件提出契約草案及待確認事項、交 PM 確認的方式進行，不得直接修改 Muse 的實作或分支。
- F-14-PAIR 實作細節（migration 0013）對本輪 clone 而言為 UNVERIFIED；§7 的審查與定案建議僅針對任務簡述所載的方案文字，實作覆核待取得含 0013 的 clone 後另行進行（D-07-10）。
- RES-007 任務 1 的定案原文不在本輪工作目錄內，本草案以任務簡述所載為前提；若任務 1 實際定案與此有出入，§2、§4、§8.3 須隨之修正（D-07-01）。
- 本文件不是法律意見；合規事項見 resume-C 合規矩陣（Berriz 等來源的自動存取／儲存／再發布限制），身份契約的實作不得以合規未決為由繞過平台限制。
