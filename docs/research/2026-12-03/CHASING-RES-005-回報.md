# CHASING-RES-005｜研究補正與藝人身份原型——合併回報

- 任務 ID：CHASING-RES-005
- 研究日期：2026-12-03
- 基準研究 commit：b09b042cda559c3fe7a7a14af6496d5f9a79aa1a
- 研究基準：868162299feda772205f27cf99b6023d06241bda（v0.2-accounts-sync）
- 研究分支：research/data-sources（遠端 HEAD 推送前為 b09b042）
- 執行主機：InstaBox（Linux Debian 持久環境；研究目錄 `~/workspace/research/chasing-res-001-004/`）
- 狀態：RESEARCHED / PENDING REVIEW（未標記 APPROVED）
- 授權邊界：僅研究文件、獨立 JSON 原型及必要驗證腳本，限於研究目錄與 research/data-sources 分支。未申請 Ticketmaster key，未接入 Kuromi 或 KpopAPI，未新增正式採集來源，未修改正式前端、data/events.json、GitHub Actions、main、v0.2-accounts-sync、migration、Supabase，未安裝產品依賴、付費服務、正式部署，未合併分支。

## 1. 補正結果

### 1.1 四份補充文件已歸檔

四份文件已歸檔至 `docs/research/2026-12-03/`，內容未改寫：

- `補充證據-E1-musicbrainz-wikidata.md`（MusicBrainz API 文件／限流／授權、IVE 六名成員 Wikidata QID 逐條對照）
- `補充證據-E2-ticketmaster-concertradar.md`（Ticketmaster 條款原文、Concert Radar 維護狀態及授權）
- `補充證據-E3-kuromi.md`（Kuromi API 可用性、授權及 IVE 實際回應）
- `補充架構-身份識別方案比較.md`（方案 A 與方案 B 比較，推薦 B）

### 1.2 README 與整合建議已修訂

- `README.md`：新增 RES-005 補正記錄（基準說明更正、最新 HEAD 評估、待確認事項已解決一項、新增歸檔文件清單）；後續建議 P0–P2 標註取代／補充；待批准事項更新（分支已建立、六份文件已歸檔）。
- `整合建議.md`：頂部新增取代聲明，明確標示第一版「新表以 MBID 為主鍵」建議已被方案 B 取代；摘要「雙主鍵」句、§一技術推論、§三 Artist 主鍵欄、§五 MVP 第 1 步與驗收句均加標註；§三 Event 行改為 `artist_id` 關聯並補正時間與多階段設計；Spots 補正為支援獨立地點；§二 Ticketmaster 條款標註已核對（E2）並提示第 10 條風險。
- 原始文字全部保留，不抹除原始決策過程。

### 1.3 基準說明更正（上一輪說法有誤，在此更正）

- 研究基準為 `86816229`；研究分支 `research/data-sources` 實際父提交為 `cfa4b438`。
- 兩者之間（`8681622..cfa4b438`）共 44 個檔案、13,335 行新增：Final QA 測試及證據（`dbtest/stage-b/`、`dbtest/stage-b/finalqa/`，含 Edge Function mock 測試、307/307 回歸證據、日誌）、Final QA 程式碼改動（`supabase/functions/delete-account/index.ts`，10 行）、文件改動（CHANGELOG、HANDOFF、ROLLBACK、TEST_PLAN、TODO_LIST、REMOTE_APPLY）。**不僅 HANDOFF／TODO_LIST**，上一輪歸檔回報稱「只改 HANDOFF.md 與 TODO_LIST.md」有誤。
- 兩次提交：`6a06579`（B-FINAL-06 測試及證據）與 `cfa4b43`（B-FINAL-06 文件）。

### 1.4 最新核心開發 HEAD 差異評估（不自動合併）

- v0.2-accounts-sync 遠端 HEAD 已由 `cfa4b438` 前進至 `00515f78`（V02-SEC-07，2026-12-03 08:38，作者 laicheukwan）。
- 差異（`cfa4b438..00515f78`）：8 個檔案、553 行新增——DECISIONS.md（八項產品政策 APPROVED 登記）、V02-SEC-07-IMPACT.md（新文件，部署前影響評估）、HANDOFF、ROLLBACK、TEST_PLAN、TODO_LIST、CHANGELOG、REMOTE_APPLY。**無業務程式碼、無 migration、無 `data/events.json`、無 GitHub Actions 改動。**
- 與本研究的關係：無影響。研究基準維持 `86816229`，不自動合併，不覆蓋既有研究基準。
- main 遠端 HEAD 未變（`c9a49c72`）。

## 2. 七筆原型資料

原型檔案：`prototype/artists.json`（schema_version `res-005-prototype-1`），IVE 團體＋六名成員，共七筆。方案 B：CHASING 自有 `artist_id`（人類可讀 slug，一經分配永久不變）為內部主鍵；`uuid`（UUID v4）與 slug 分離，僅供系統內部使用；MBID、Wikidata QID 為外部映射，可缺省。

| artist_id | 類型 | MBID | Wikidata QID | 出生日期 | 核實狀態 |
|---|---|---|---|---|---|
| `ive` | group | `b2f2216a-d7a9-4ce0-8b8f-f494d9a8c196` | Q109375061 | — | verified |
| `anyujin` | person | `d66ad998-f9a5-4a41-a16a-85f14370bf6d` | Q55694622 | 2003-09-01 | verified |
| `gaeul` | person | `eda711be-0f0f-4573-8af0-8f1458c92efe` | Q109420011 | 2002-09-24 | verified |
| `wonyoung` | person | `0391efc7-0105-4c87-a0ac-4665e1119ba8` | Q56476186 | 2004-08-31 | verified |
| `liz` | person | `0cce4ad9-35d3-486e-b325-98b7afc2bce9` | Q109420139 | 2004-11-21 | verified |
| `rei` | person | `68c84656-b9c8-4e10-985e-e02e26da7f01` | Q109571132 | 2004-02-03 | verified |
| `leeseo` | person | `751ec284-78ff-4913-9ff4-720925feb231` | Q109572155 | 2007-02-21 | verified |

MBID 來源：MusicBrainz 官方 API 實查（RES-002，2026-12-02 18:53 UTC 回應）。QID 與出生日期來源：Wikidata `wbgetentities` 實查（E1，2026-12-03）。團體外部 ID 已驗證：Spotify `6RHTUrRF63xao58xh9FXYJ`、Apple Music `1594159996`、YouTube 頻道 `UC-Fnix71vRP64WXeo0ikd0Q`、Melon `3055146`、X `IVEstarship`；Instagram handle 未逐條核對，留空。

重要事實（原型內已註明）：

- 舊 s1–s10 是寫死在前端 `index.html` 第 1474–1483 行的**團體**序號（s1=IVE、s2=aespa、s3=BLACKPINK、s4=TWICE、s5=SEVENTEEN、s6=NewJeans、s7=Stray Kids、s8=(G)I-DLE、s9=ITZY、s10=LE SSERAFIM），不是成員 ID；**六名成員在舊體系中沒有任何代碼**，`artist_id` 為本原型首次分配。s1→`ive` 是唯一已驗證對照；s2–s10 的 slug 須逐團核對 MBID／Q 號後才可寫入正式 `data/artists.json`。
- REI 的 MusicBrainz name 欄位為日文片假名「レイ」而非韓文 레이，屬資料小瑕疵；顯示名以韓文 `레이` 為準。
- 張員瑛另有同名演員 Q12614632，須以描述與 P463 區分；名字搜尋「Liz」「Rei」前三名皆非正確成員，須以 MBID／Q 號為準。
- 出道日留空：Wikidata P571 有兩個值 2021-12-01 與 2021-11-02，須人工判定；MB 的 `life-span.begin`（2021-11-01）不可直接當出道日。
- 入團日期留空：MB 只記錄範圍 2021-11-02 至 2021-11-07，未逐人對照。
- REI & LIZ 小分隊 MBID `985ff2f8-d9b8-4b3f-978c-6aa6d227e4af` 已驗證（Wikidata P434＋P1810 限定語），獨立 Wikidata Q 號尚未確認，本原型不強行建檔，列為待確認事項（建議 `artist_id` 為 `rei-liz`）。

## 3. 資料契約

檔案：`prototype/資料契約.md`。供 UI 原型使用，摘要如下：

- 欄位契約：`artist_id`（小寫 slug，全域唯一，永久不變）、`uuid`（UUID v4，與 slug 分離，UI 不顯示）、`type`（group／person／subunit）、多語名（en／ko 必填，zh 未核實留空）、`aliases`、出生日期、出道日、`member_of`／`members`（須互相一致）、外部 ID（全部可為 null）、`previous_ids`／`redirects`（合併與更正留檔）、`verification_status`（verified／partial／unverified）、`verified_at`、`sources`（每筆至少一個）。
- 完整性規則：MBID、QID 非空時格式正確且全域唯一；不確定資料一律用 `null`，不得用空字串假裝有值；改名、合併、外部 ID 變更只改映射欄位，不改 `artist_id`；`partial`／`unverified` 的筆在 UI 須顯示「待核實」。
- 合併與重定向政策：發現重複時保留較早建立的 `artist_id`，另一筆寫入 `redirects` 並標記 merged，不物理刪除；外部 ID 變更時舊值移入 `previous_ids` 留檔。
- 舊 ID 相容方案：定碼→轉寫→校驗三步，不改表結構；`star_id` 欄位名可保留、語義改為「藝人穩定代碼」，更名為 `artist_id` 須另立 migration。

## 4. 共用資料模型補正

檔案：`共用資料模型補正.md`。僅為原型及設計研究，不修改正式 schema。摘要：

- **Event**：以 CHASING `artist_id` 關聯（`artist_ids: string[]`，可多位藝人）；現有 `event_id` 不變，`user_favorites.event_id`、`user_events.linked_event_id` 不受影響；活動時間保留三層——原始公告文字、所在地 IANA 時區、可確認的 UTC 時間（無法確認為 null，不得推測）；`participation_level` 與 `offline_relevance` 維持獨立，不互相推導，枚舉值由產品方定案。
- **Venue／Spot**：Spots 支援獨立地點，不能僅從藝人活動場館產生；Spot 有自己的 `spot_id`，可由人工獨立建立（簽售店、快閃店、集合點）；同一地點可被多個活動共用；去重規則待確認。
- **How to Meet**：一個活動對應多個參與階段（`how_to_meet.phases[]`），每階段有階段名、截止日期（含時區）、方式、來源；無法確認的截止日期寫「未公布」，過期階段標示已截止、不刪除。
- 三實體關係：Artist — Event — Venue/Spot，Radar、How to Meet、Spots 只是同一批資料的不同視圖。

## 5. 驗證結果

- 驗證腳本：`prototype/validate_artists.py`（唯讀校驗，不寫入、不改檔）。
- 結果：**116 項檢查，全部通過，失敗 0 項**（見 `prototype/validation-result.md`）。
- 檢查範圍：七筆記錄、無重複內部 ID（`artist_id`、`uuid` 皆唯一）、MBID／QID 格式正確且唯一、七筆 MBID／QID 與 RES-002／E1 已驗證值逐一比對一致、團體 `members` 與成員 `member_of` 互相一致、外部 ID 缺失時仍可建檔（原型中存在 null 的外部 ID）、不確定資料不得用空字串、舊 s1→`ive` 對照正確、成員無舊 ID。
- 未修改正式 `data/artists.json`（該檔案尚未建立），未修改正式 schema。

## 6. 限制

- 本原型只含 IVE＋六名成員；s2–s10 各團未實查，不可直接寫入正式 `data/artists.json`。
- 成員的 Spotify／Apple Music／YouTube／Melon 等外部 ID 尚未逐一核實，全部留空；IVE 的 Instagram handle 未逐條核對，留空。
- 六名成員各自的入團日期、IVE 出道日未定；REI & LIZ 小分隊獨立 Q 號未確認；(G)I-DLE、LE SSERAFIM 等含特殊字元團名的 slug 化規則未定案。
- 2–4 天工期及零新增費用保留為初步估算，未改為確定承諾。
- 推送採 push-files 路線（直接 git push 在本環境無憑證），遠端 commit 為服務端新生成，非本地 commit；檔案內容以 blob SHA 核對為準，見任務回報。

## 7. 授權證據（分開記錄）

- **資料授權**：MusicBrainz 核心數據 CC0（可商用、無需署名）；Wikidata 結構化數據 CC0。MusicBrainz 補充數據（標籤、評分、註解）為 CC BY-NC-SA 3.0，僅限非商業使用——本原型未收錄補充數據。
- **API 使用條款**：MusicBrainz Web Service 免費免 key，限流平均 1 req／秒／IP，須帶有意義的 User-Agent；商業使用須聯絡 MetaBrainz Foundation。Wikidata `wbgetentities` 免費免 key，每次最多 50 個 id。Ticketmaster 條款見 E2（第 10 條風險已記錄）；Kuromi 授權未驗證，標 UNVERIFIED。
- **圖片授權**：本原型不含任何圖片；藝人圖片授權須另行逐張核實，不可假設可自由使用。MusicBrainz 商標／logo 使用授權查不到公開頁面，不得自行展示其 logo。

## 8. 後續整合建議

1. 批准本原型與方案 B 後，MVP P0 可立項：以 `prototype/artists.json` 為初版靜態快照，Actions 每月／每季同步複核；不動資料庫。
2. Ticketmaster 第 8 來源：先覆核條款第 10 條，不建議直接沿用每小時定時抓取；是否申請 key 仍待決定（本輪不批准）。
3. Kuromi API：`/group/ive` 兩輪逾時、授權未驗證前不得列為資料模型依賴，至多作 MB＋Wikidata 的唯讀快取代理備選。
4. 產品方定案事項：`participation_level`／`offline_relevance` 枚舉值、`spot_id`／`venue_id` 命名與去重規則、REI & LIZ 小分隊是否建檔、IVE 出道日人工判定、成員入團日期逐人對照。
5. 正式 schema 變更（`star_id` 更名、`artists` 表入庫）須另立任務與 migration。

## 9. 交付文件清單

歸檔至 `research/data-sources` 分支 `docs/research/2026-12-03/`：

| 檔案 | 說明 |
|---|---|
| `README.md`（已修訂） | 第一批研究總覽＋RES-005 補正記錄 |
| `整合建議.md`（已修訂） | MBID 主鍵方案取代聲明＋相關補正 |
| `補充證據-E1-musicbrainz-wikidata.md` | 新增歸檔 |
| `補充證據-E2-ticketmaster-concertradar.md` | 新增歸檔 |
| `補充證據-E3-kuromi.md` | 新增歸檔 |
| `補充架構-身份識別方案比較.md` | 新增歸檔 |
| `prototype/artists.json` | 七筆原型資料 |
| `prototype/資料契約.md` | UI 原型資料契約 |
| `prototype/validate_artists.py` | 驗證腳本 |
| `prototype/validation-result.md` | 驗證結果（116/116 通過） |
| `共用資料模型補正.md` | 共用資料模型補正 |
| `CHASING-RES-005-回報.md` | 本合併回報 |

研究目錄本地對照（`~/workspace/research/chasing-res-001-004/`）：上述檔案另存於研究目錄（`prototype/`、根目錄的修訂版 README／整合建議／補充文件／共用資料模型補正／本回報）。

完成後停止，等待獨立驗收，不自行合併。
