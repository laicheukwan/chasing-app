# SRC-B｜聚合／身份來源覆蓋核查（CHASING-SRC-B）

> **R02 修訂（2026-12-08，任務 CHASING-SRC-MULTI-ARTIST-R02）**：本文件為 R01 固定提交 `e84bb08944dadbcf7b5089245be4ae6f373dd4f0`（父提交 `f060a57`）的修訂版，僅改動 R02-01～R02-04 四項指定內容（逐項對照見同目錄 `R02-CHANGES.md`）；其餘章節與 R01 原文逐字相同。R01 原文永久保留於 `docs/research/2026-12-08/`，本文件位於 `docs/research/2026-12-08-R02/`。狀態仍為 RESEARCHED / PENDING REVIEW（未批准，僅供 PM 與 Codex 後續決策）。

- **任務 ID**：CHASING-SRC-B（B 路：聚合／身份來源覆蓋）
- **研究日期**：2026-12-08
- **記錄基準 commit**：`f060a57`（任務書所載研究分支 `research/data-sources` 最新 HEAD；本輪未在本地再驗該分支 HEAD，僅沿用任務書基準）
- **核查範圍**：RES-001～004 四者（Concert Radar、MusicBrainz、Wikidata、KpopAPI）＋補充證據 E1／E2／E3（Kuromi、Ticketmaster），自 2026-12-03 以來之覆蓋變化與活動資料適用性
- **核查方法**：公開網頁搜尋＋頁面抓取＋公開 API 端點直接呼叫（無 key、無登入）。未申請任何 API key、未繞過登入／反爬／存取控制、未啟動真實自動採集、未安裝生產依賴、未修改產品程式碼、未聯繫任何平台、未推送分支。
- **標示說明**：已驗證＝本輪親自讀到官方來源原文或 API 實測回應；技術推論＝由已驗證事實推導，明確標示；UNVERIFIED＝官方來源未載明、頁面無法讀取，或僅有第三方說法而未見官方原文，一律不推測填補。

## 摘要結論

| 來源 | 自 2026-12-03 以來變化 | 身份適用性 | 活動適用性 |
|---|---|---|---|
| Concert Radar | **無變化**（仍停在 2026-10-10，HEAD `e199434`，已閒置 59 天） | 不適用 | 不適用（僅供參考、不採納，維持 RES-001 結論） |
| MusicBrainz | **有小更新**：伺服器 v-2026-12-03.0（2026-12-03）；搜尋升級（Solr 9→10）延至 2026-12-15 | 仍為 P0：MBID 身份＋外部 ID 映射；本輪新增 aespa／TWICE MBID 實查 | **不適用**：Event 實體僅有零星歷史紀錄（IVE 6 筆、aespa 9 筆、TWICE 7 筆），無場館／票務／簽售／見面會／快閃店 |
| Wikidata | **有變化**：WDQS v2（QLever）已於 2026-11-23 向全體用戶開放；v1 可用至 2027-06-30，2027-02 起降級 | 仍為 P0：QID 身份中樞；本輪新增 aespa／TWICE QID＋P527＋P434 實查 | **不適用**：無行程／場館／票務屬性（維持 RES-003 結論） |
| KpopAPI（Anish-M-code） | **無變化**：仍查無公開存在證據 | 不適用 | 不適用 |
| Kuromi API | **有變化**：`/group/ive` 本輪首次成功（前兩輪逾時）；`/group/aespa`、`/group/twice` 亦成功 | 可作 MB＋Wikidata 唯讀快取代理（有條件）；授權仍 UNVERIFIED，不得作唯一依賴 | **不適用**：無任何行程／演出端點（維持 E3 結論） |
| Ticketmaster Discovery API | **條款與覆蓋文字無變化**（條款仍為 2023-06-27 版）；文件頁新增事件來源說明與 `latlong` 棄用提示 | 不適用（attractionId 僅為售票方內部 ID，非身份中樞） | **有條件適用**：僅限其覆蓋地區（歐美澳）的售票演唱會；韓／日／港／台覆蓋仍 UNVERIFIED；無簽售／見面會／快閃店 |

**本輪最重要的兩項變化**：(1) Kuromi `/group` 端點首次實測成功，E3 的未驗證項 #1 正式結案，三團成員清單皆與 MusicBrainz／Wikidata 直查結果逐一吻合；(2) MusicBrainz Event 實體首次以三團實測量化：三團合計僅 22 筆歷史活動，且含明顯資料錯誤，正式確認其活動覆蓋不足以作任何行程事實來源。

---

## 一、覆蓋變化核查（逐來源）

### 1.1 Concert Radar — 無變化

- **維護狀態**：最新 commit 仍為 2026-10-10「Add Vercel Web Analytics (page views only) (#36)」，HEAD `e199434b93729c15bffacc468c54bd41f9bc8892`；截至 2026-12-08 已閒置 **59 天**（2026-10-10→2026-12-08）。Commits 總數仍為 43 筆。
- **倉庫指標**：Stars 1、Watchers 0、Forks 0、Releases 0、Tags 0、未歸檔、License MIT——與 2026-12-03 完全一致，無任何變化。
- **README／路線圖**：仍列「Deploy (Vercel) — live at concert-radar.com」為 Later 項；預載 36 城清單未變（本輪未重讀 `cities.ts`，沿用 RES-001／E2 已驗證內容；無新 commit 即無內容變化可言）。
- **結論不變**：僅供參考、不採納；ingest 模式（每日 ingest → DB、`first_seen_at`、健康檢查）仍值得參考，整站仍不採用。

來源：https://github.com/tommmmac/concert-radar ；https://github.com/tommmmac/concert-radar/commits/main （2026-12-08 抓取）

### 1.2 MusicBrainz — 小更新，無 API／限流／授權變化

#### 1.2.1 版本更新

- **新伺服器版本 v-2026-12-03.0**（2026-12-03 發布，MetaBrainz 官方部落格）：距離上一版 v-2026-09-21.0 約兩個半月。官方說明為「搜尋升級延期兩週期間先發的小版本，收納堆積的小修復與改進」，並同步發布對應的 MusicBrainz Docker 新版。
- **本次更新內容（與 CHASING 相關者）**：
  - MBS-14316「No way to fix event time error」（事件時間錯誤無法修正）已修復——屬編輯器端修正，影響事件資料的更正能力，不影響 API 讀取格式。
  - MBS-13901「Expose collection description via the API」（經 API 暴露收藏描述）——新增 API 欄位，與身份識別無關。
  - 其餘為 Cover Art、Tidal／RateYourMusic／Audiomack 等外部連結清理、標籤 Solr 請求等，與 CHASING 無關。
  - **無任何 API 端點、限流規則、授權條款變更**出現在本次更新說明中。
- **搜尋升級延期**：原定 2026-11-30 的搜尋升級（Solr 9→10、新增曲風搜尋）已於 2026-11-27 公告**延期至 2026-12-15**。官方提醒「部分特定搜尋請求可能受影響」。技術推論：CHASING 若只用 MBID 做 lookup（非搜尋），受影響機率低；但 2026-12-15 前後若以搜尋端點核對藝人，應留意回應變化。本項為技術推論，升級本身尚未發生，屆時結果 UNVERIFIED。

來源：https://blog.metabrainz.org/2026/12/03/musicbrainz-server-update-2026-12-03/ ；https://blog.metabrainz.org/tag/musicbrainz-server/ （2026-12-08 抓取）

#### 1.2.2 身份覆蓋：aespa／TWICE MBID 本輪實查

| 團體 | MBID（本輪實查，搜尋 score 100，首筆即正確） | 備註 |
|---|---|---|
| IVE | `b2f2216a-d7a9-4ce0-8b8f-f494d9a8c196`（沿用 RES-002，已再驗） | 無變化 |
| aespa | `b51c672b-85e0-48fe-8648-470a2422229f` | Group，KR，Seoul，`life-span.begin` 2020-10-26，韓文別名 에스파（primary）；同名干擾少（搜尋共 7 筆） |
| TWICE | `8da127cc-c432-418f-b356-ef36210d82ac` | Group，KR，Seoul，disambiguation "South Korean girl group"，`life-span.begin` 2015-07-07，別名 트와이스／トゥワイス／TWICE；同名干擾多（搜尋共 217 筆，含義大利 DJ、荷蘭民謠二人組、秘魯福音團體等），必須以 MBID 識別 |

- aespa 成員 MBID（本輪搜尋回應附帶，score 56，disambiguation "aespa"）：KARINA `38aed25b-3fe8-4b9f-b0e1-11358fca68c4`、GISELLE `cb8a4667-ee56-4e2e-aba7-dc54fdcb8634`。其餘兩名成員（NINGNING、WINTER）未出現在本次搜尋前 5 筆中，MBID 係經 Kuromi／Wikidata 交叉取得（見 §1.5、§2.3），未以 MB 直查逐一驗證，寫入對照表前須以 lookup 逐條複核。
- TWICE 成員 MBID 本輪未以 MB 直查取得，係經 Kuromi 回應＋Wikidata P434 交叉取得（見 §2.3），寫入前同樣須以 lookup 逐條複核。

來源：https://musicbrainz.org/ws/2/artist?query=aespa&fmt=json&limit=5 ；https://musicbrainz.org/ws/2/artist?query=TWICE&fmt=json&limit=5 （2026-12-08 直接呼叫）

#### 1.2.3 活動覆蓋：Event 實體三團實測（本輪新增證據）

以 `/ws/2/event?artist=<MBID>` 直接查詢三團（2026-12-08）：

| 團體 | event-count | 內容構成 | 有無未來行程 |
|---|---|---|---|
| IVE | **6** | 2022 MAMA Day 1／Day 2、KPOP.FLEX 2022、2025 MAMA Chapter 1、The Show Ep. 293、SBS 人氣歌謠 1133회 | 無（最新為 2025-11-28，已結束） |
| aespa | **9** | 2026-27 LIVE TOUR – SYNK : COMPLæXITY（2 筆，見下）、2021 MAMA、Tokopedia WIB Indonesia K-Pop Awards 2021、Lollapalooza 2026 Day 4、SMTOWN LIVE 2025-26（1 筆，日期錯誤見下）、2025 MAMA Chapter 2、SBS 人氣歌謠 1205회、27th Dream Concert | 無未來場次；巡演 2 筆皆為 2026-08 已結束場 |
| TWICE | **7** | MAMA 各屆 5 筆（2017、2018、2019、2020、2021）、Tokopedia WIB 2021、TWICE: Ready To Be Tour（2 筆，2023-09-07／2023-09-08） | 無（最新為 2023-09-08） |

**Event 實體欄位（實測回應所見）**：`id`（MBID）、`name`、`type`（Concert／Festival／Award ceremony 三種）、`type-id`、`life-span.begin`／`end`、`time`（如 "18:00"、"19:30"，無時區標示）、`cancelled`（布林值）、`setlist`（本輪皆為空字串）、`disambiguation`。**無場館、無城市、無地址、無票務連結、無售票狀態、無巡演內部分場區分**。

**資料品質問題（實測發現）**：

1. aespa 的「SMTOWN LIVE 2025-26」`life-span` 為 **2016-01-31**（名稱稱 2025-26，日期卻是 2016 年），屬明顯錯誤日期。
2. aespa 同一巡演出現兩筆不同寫法／不同日期：「2026-27 aespa LIVE TOUR – SYNK : COMPLæXITY –」（2026-08-11，19:30）與「2026-27 aespa LIVE TOUR -SYNK : COMPLaeXITY-」（2026-08-07–08，19:00）——巡演名稱大小寫／標點不一致，且無場館資訊可區分是否為不同城市場次。
3. TWICE「Ready To Be Tour」拆為兩個單日條目（2023-09-07、2023-09-08），無場館、無城市，無法判斷為同一城市連演或不同城市。
4. 三團皆無任何簽售會、粉絲見面會、快閃店、音樂節目錄製以外的活動類型；`type` 枚舉中未見 fansign／fanmeet 類別。

**結論**：MusicBrainz Event 實體是「社群維護的歷史演出紀錄」，不是行程表。其覆蓋稀疏（三團合計 22 筆，且多為頒獎禮）、無場館／票務欄位、含日期錯誤與重複／拆分不一致，**不能作為 CHASING 任何活動事實來源**，亦不能用於取消／變更識別（`cancelled` 欄位雖存在，但無資料可供識別；且歷史條目皆為已結束狀態）。RES-002「只做身份識別」的結論維持不變，本輪證據使其更堅實。

來源：https://musicbrainz.org/ws/2/event?artist=b2f2216a-d7a9-4ce0-8b8f-f494d9a8c196&fmt=json&limit=25 ；https://musicbrainz.org/ws/2/event?artist=b51c672b-85e0-48fe-8648-470a2422229f&fmt=json&limit=10 ；https://musicbrainz.org/ws/2/event?artist=8da127cc-c432-418f-b356-ef36210d82ac&fmt=json&limit=10 （2026-12-08 直接呼叫）

### 1.3 Wikidata — WDQS v2 已全面開放；身份覆蓋擴至 aespa／TWICE

#### 1.3.1 WDQS 遷移進展（自 2026-12-03 以來最重要變化）

- **v2（QLever 後端）已於 2026-11-23 向全體用戶開放**（RES-003 核查時僅稱「v2 端點於 2026-11-23 向社群開放」；本輪官方遷移頁確認現階段為「v2 endpoints became available to the community on November 23rd」，且 2026 年 12 月通訊確認「WDQS v2 is now live to all users」）。
- **v1 時間表不變**：Blazegraph v1 端點可用至 **2027-06-30**；**2027-02 起 v1 效能開始降級**（資源轉移至新服務）。RES-003「v1 端點 2027-06 到期」的結論仍準確，補充降級起始點為 2027-02。
- **v2 新確認的能力**（回應早期使用者回饋後加入）：
  - `SERVICE wikibase:label` 照片服務支援如舊（含語言 fallback 鏈）；
  - 具名子查詢（named subqueries）支援，巢狀 `SELECT` 子查詢（含 `LIMIT`／`ORDER BY`／聚合）完整支援；
  - 前綴自動注入（`wd:`、`wdt:` 等標準前綴無須每查詢宣告）。
- **v2 限流數字首次公布**（官方遷移頁，標明為暫定值）：經 REST Gateway 統一管理，典型客戶端（匿名、未認證 bot、瀏覽器、App）約可 **同時執行 18 條查詢、每分鐘不超過 240 次請求（約每秒 4 次）**。官方明言此為以合成流量做負載測試的暫定值，日後可能調整。
- **對 CHASING 的實質影響**：無。CHASING 既定路線只依賴 `wbgetentities`（Wikibase Action API）＋靜態快照，不依賴 SPARQL 關鍵路徑；Action API 不在本次遷移範圍內。v2 限流數字僅供日後若改用 SPARQL 時參考。以上為技術推論，依據為遷移頁明言遷移對象為 SPARQL 查詢服務。

來源：https://www.wikidata.org/wiki/Wikidata:SPARQL_query_service/WDQS_backend_update ；https://www.wikidata.org/wiki/Wikidata:SPARQL_query_service/WDQS_backend_update/Migrate （2026-12-08 抓取）

#### 1.3.2 身份覆蓋：aespa／TWICE QID、成員、外部 ID 本輪實查

以 `wbsearchentities`＋`wbgetentities` 直接呼叫（2026-12-08）：

| 團體 | QID | P434（MBID，與 §1.2.2 交叉一致） | P527 成員數 | 官網 P856 | 其他已驗外部 ID |
|---|---|---|---|---|---|
| IVE | Q109375061（沿用 RES-003／E1） | `b2f2216a-…` | 6（已驗，E1） | —（沿用既有） | — |
| aespa | **Q100877982**（搜尋第 1 名，"South Korean musical group"） | `b51c672b-85e0-48fe-8648-470a2422229f` ✔ | **4**：Q101161002、Q101161168、Q101161289、Q101161499 | https://aespa.com 、https://aespa-official.jp | P2397（YouTube）`UC9GtSLeksfK4yuJ_g1lgQbg`；P2003（IG）`aespa_official`；P2013（Facebook）`aespa.official` |
| TWICE | **Q20645861**（搜尋第 1 名，"South Korean girl group"） | `8da127cc-c432-418f-b356-ef36210d82ac` ✔ | **9**：Q22804243、Q25374501、Q23779926、Q23012025、Q22774055、Q20688186、Q22773838、Q24043625、Q20688219 | 本輪未逐條驗證，不寫 | P4013 `twiceofficial`（本輪未驗該屬性定義，不寫用途） |

- **成員 Q 號與姓名對照**：本輪未以 `wbgetentities` 逐條取回 13 名成員（aespa 4＋TWICE 9）的 label；姓名對照係經 Kuromi `wikidata.members[]` 取得（見 §2.3），其 QID 與本輪 P527 清單逐一吻合。寫入 CHASING 對照表前，仍須以 `wbgetentities` 逐條取 label 複核（與 E1 對 IVE 的做法相同）。
- **來源品質警示**：aespa 的 P527 陳述所附參考來源為 `https://kprofiles.com/aespa-profile/`（粉絲資料站 Kprofiles），非官方來源。成員清單本身與 MB／Kuromi 一致，但其參考來源的權威性低於官方，寫入時應註明。
- **授權／API**：結構化資料 CC0、Action API 免費免 key、User-Agent 要求不變；本輪未發現任何授權或 `wbgetentities` 規格變化。

來源：https://www.wikidata.org/w/api.php?action=wbsearchentities&search=aespa&language=en&type=item&limit=5&format=json ；https://www.wikidata.org/w/api.php?action=wbsearchentities&search=Twice&language=en&type=item&limit=5&format=json ；https://www.wikidata.org/w/api.php?action=wbgetentities&ids=Q100877982|Q20645861&props=labels|claims&languages=en|ko&format=json （2026-12-08 直接呼叫）

#### 1.3.3 活動覆蓋

無變化：Wikidata 無行程、場館、票務、截止時間等即時屬性；團體條目僅有出道／成立、成員、廠牌、官網、社群 ID 等靜態事實。**不做活動事實來源**，維持 RES-003 結論。

### 1.4 KpopAPI（Anish-M-code）— 仍查無存在證據

- 本輪以 `github Anish-M-code KpopAPI` 再搜尋：仍零命中目標倉庫；搜尋結果僅有無關專案（`chrischriscris/kpopapi` Go 圖片瀏覽站、npm `kpoppingapi-wrapper`、Hugging Face 資料集、其他 Anish 同名帳號等）。
- 作者帳號 `Anish-M-code` 本人仍存在（RES-004 已驗），但無任何跡象顯示其擁有名為 KpopAPI 的公開專案。
- **結論不變**：不建議採用；在提供可驗證的倉庫連結、README、LICENSE 與 IVE 實測回應之前，不值得重查。
- **偶然發現（未研究，僅記錄）**：搜尋中出現一個名為 **FanGraph API**（`fangraph.fangraph-data.workers.dev`／`fangraphapi.com`）的新服務，自稱「One REST API for Pop and K-pop」，提供藝人檔案、團體關係、生日與發行資料，資料來源稱來自 Wikidata、MusicBrainz 與部分官方來源，需 `x-api-key`、公開試用每日 20 次。本輪**未對其做任何核查**（不在任務範圍內），不對其存在性、授權、覆蓋作任何結論，僅列為日後可另開任務核查的線索。

來源：browser.search `github Anish-M-code KpopAPI`（2026-12-08）

### 1.5 Kuromi API — `/group` 端點首次實測成功（本輪最大變化）

#### 1.5.1 服務狀態

- `/health` 回應正常：`{"status": "ok", "kv": true, "rateLimiter": true, "time": "2026-12-08T12:43:26.957Z"}`（2026-12-08 實測）。服務在線，快取（KV）與限流器皆啟用。
- 官方文件站 `https://api.kuromi.foo/` 本輪未重讀全文；端點清單沿用 E3（10 個端點、Base URL `https://api.kuromi.foo/api/kpop`）。

來源：https://api.kuromi.foo/api/kpop/health （2026-12-08 直接呼叫）

#### 1.5.2 `/group` 端點：三團皆成功，E3 未驗證項 #1 結案

E3（2026-12-03）`/group/ive` 兩輪抓取逾時；**本輪第三次嘗試成功**，並加測 `/group/aespa`、`/group/twice` 皆一次成功。

| 端點 | 結果 | 成員數 | 交叉核對 |
|---|---|---|---|
| `/group/ive` | 成功（2026-12-08） | 6 | 成員 MBID 與 RES-002 逐一一致；`wikidata.members[]` 的 6 個 QID＋生日與 E1 逐一一致；`qid` Q109375061、團體 MBID 一致 |
| `/group/aespa` | 成功（2026-12-08） | 4 | 團體 MBID `b51c672b-…` 與 §1.2.2 一致；`qid` Q100877982 與 §1.3.2 一致；4 名成員 QID 與 §1.3.2 的 P527 清單逐一一致；成員 MBID 與 MB 搜尋附帶的 KARINA／GISELLE 一致 |
| `/group/twice` | 成功（2026-12-08） | 9 | 團體 MBID `8da127cc-…` 與 §1.2.2 一致；`qid` Q20645861 與 §1.3.2 一致；9 名成員 QID 與 §1.3.2 的 P527 清單逐一一致 |

**回應欄位（實測所見，與 E3 文件頁說明一致）**：`name`、`sortName`、`type`、`country`、`formed`、`disbanded`、`members[]`（`name`、`latinName`、`mbid`、`from`、`to`、`current`）、`wikidata`（`qid`、`members[]` 含 `qid`／`name`／`birthDate`／`mbid`）、`links`（allmusic／discogs／Spotify／Apple Music／YouTube／X／Wikidata 等）、`genres`、`tags`、`mbid`、`source: "musicbrainz"`。

**資料品質注意事項（實測發現）**：

1. **aespa 的 `latinName` 多為韓文原文**：GISELLE、KARINA、WINTER 三人的 `latinName` 回傳值即為韓文名（지젤、카리나、윈터），僅 NINGNING 為拉丁字母 "Ning Ning"。E3 文件頁稱 `latinName` 為 Wikidata 標籤（多為拉丁字母），但實測顯示無拉丁標籤時會退回 MB 原名。顯示名不可直接取 `latinName`，須以 Wikidata label 或人工對照為準。
2. **TWICE 的 `name` 為大寫藝名**：成員 `name` 欄位為 CHAEYOUNG／DAHYUN／JEONGYEON 等全大寫 MB 藝名，`latinName` 才是本名拉丁拼寫（Son Chaeyoung、Kim Da-hyun 等）。與 IVE／aespa 的 `name` 為韓文原名不一致，三團欄位語義不統一。
3. **IVE 的 REI 仍為片假名**：`members[]` 中 REI 的 `name` 為「レイ」（日文片假名），與 RES-002 記載的 MB 資料瑕疵一致——Kuromi 直接繼承上游 MB 資料，不做修正。
4. **成員 `from` 日期**：IVE 為 2021-11-02 至 2021-11-07（與 RES-002 的入團日期一致）；aespa 4 人皆為 2020-10-25；TWICE 9 人皆為 2015-07-07。`from` 的語義為 MB `member of band` 關係起始日，不可直接當出道日。
5. **連結豐富度因團而異**：aespa 的 `links` 含 bandsintown、setlistfm、songkick 連結；TWICE 含 fanpage（`fans.jype.com/twice`）、IMDb、mora.jp；IVE 含 Daum Cafe。這些連結僅為 MB `url-rels` 的轉發，**不是活動資料**，不得誤讀為 Kuromi 提供演出資訊。

#### 1.5.3 `/discography/ive`：預設回應不變；`limit` 參數回應不一致（新發現）

- 預設呼叫（`limit` 預設 25）：與 E3（2026-12-03）**完全一致**——`total: 53`，首筆仍為〈Looks Can Kill〉EP（2026-10-26），前 25 筆順序與 E3 抄錄相同。資料無變化。
- **異常觀察**：本輪以 `?limit=5` 呼叫同一端點時，回傳的 5 筆並非預設排序的前 5 筆，而是 REVIVE+（2026-02-23）、IVE SWITCH、I'VE MINE、WAVE（EP）、I've IVE——即**僅含 Album／EP 類型，不含 Single**，且順序與預設清單中的相對位置不一致。
- 原因 UNVERIFIED：可能為快取變體、limit 參數處理方式、或上游查詢差異。本輪未進一步追查（超出任務範圍，且不影響結論）。**實務意義**：不得假設 Kuromi 分頁回應在不同 `limit` 下為穩定前綴；若日後採用，須以預設 `limit` 或固定參數實測分頁行為，不得直接推斷。

#### 1.5.4 授權／條款：仍 UNVERIFIED，無新資訊

- 本輪未發現 Kuromi 官方文件站新增條款頁、價格頁、GitHub 倉庫或營運者資訊；E3「API 本身的使用條款／授權／商業使用條件查不到」的結論維持不變。
- **結論調整**：E3 的未驗證項 #1（`/group/ive` 回應）已結案；但因授權仍未驗證，Kuromi 仍**不得列為 Radar／How to Meet／Spots 的資料模型依賴**，僅能作為 MB＋Wikidata 的有條件唯讀快取代理候選（P2 不變）。`/idol`、`/album`、`/cover`、`/categories`、`/category/:id` 五端點本輪未實測，維持 UNVERIFIED。

來源：https://api.kuromi.foo/api/kpop/group/ive ；https://api.kuromi.foo/api/kpop/group/aespa ；https://api.kuromi.foo/api/kpop/group/twice ；https://api.kuromi.foo/api/kpop/discography/ive ；https://api.kuromi.foo/api/kpop/discography/ive?limit=5 （2026-12-08 直接呼叫）

### 1.6 Ticketmaster Discovery API — 條款與覆蓋文字無變化；文件頁有小幅更新

#### 1.6.1 使用條款：仍為 2023-06-27 版，逐字無變化

本輪重讀 General Terms of Use 全文（156 行，2026-12-08 抓取），頁首仍標示 **Last Updated: June 27, 2023**。E2 引用的關鍵條文逐字仍在：

- 「You shall」第 2 條：權利人要求時 **24 小時內下架**；
- 「You shall not」第 6 條：除提供服務所需的「合理期間」外不得快取／儲存 Event Content（「合理期間」仍未定義天數）；
- 「You shall not」第 10 條：保留對「並非主要回應直接使用者操作而發出大量呼叫」的應用程式限流或封鎖之權（原文："we reserve the right to rate limit or block applications that make a large number of calls to the API that are not primarily in response to direct user actions."）；
- 「You shall not」第 11 條：不得出售／出租／再授權 API 或從 API 的使用或提供中獲取收益；
- 授權可隨時無理由終止；賠償上限 100 美元；條款可不經通知更改。

E2 的三層區分（免費 API／免費資料授權／商業使用條件）與第 8 來源提案的兩項實質風險（定時抓取可被限流／封鎖；快取僅限未定義的合理期間）**全部維持有效**。

來源：https://developer.ticketmaster.com/support/terms-of-use/ （2026-12-08 抓取）

#### 1.6.2 Discovery API v2 文件：覆蓋文字不變；兩處小更新

- **Event Coverage 文字逐字不變**：「With over 230K+ events available in the API, coverage spans different countries, including United States, Canada, Mexico, Australia, New Zealand, United Kingdom, Ireland, other European countries, and more.」——仍未具名任何亞洲國家。
- **Rate Limits 文字不變**（文件頁）："The default quota is 5000 API calls per day and rate limitation of 5 requests per second."；深分頁上限 1,000 筆不變。FAQ 寫 2 次／秒的矛盾（E2 已記）本輪未重讀 FAQ，維持 E2 記錄，仍以較嚴格的 2 次／秒規劃。
- **新觀察 1（文件頁）**：新增「Event Sources」一節，說明 API 內容來自 **Ticketmaster、Universe、FrontGate Tickets、Ticketmaster Resale（TMR）** 四個來源，預設回傳全部來源，可用 `source` 參數指定。E2 未記錄此節；此為文件內容補充，不改變覆蓋結論。
- **新觀察 2（文件頁）**：`latlong` 查詢參數標示為 deprecated，「maybe removed in a future release」，建議改用 `geoPoint`。若日後採用，應以 `geoPoint` 為準。
- **端點與欄位不變**：`/events`、`/attractions`、`/venues`、`/classifications`、`/suggest`；事件回應仍含 id、名稱、日期時間（含時區）、場館（地址、城市、國家、經緯度、時區、貨幣）、`priceRanges`、`sales`／`presales`、`seatmap.staticUrl`、`ticketLimit`、購票 URL、圖片、分類。
- **欄位語義（R02-01 補充，官方 Discovery API v2 文件，2026-12-08 核查，全文 11,155 行）**：`sales.public.startDateTime` 為 "Public sale's start dates"（公開售票開始）、`sales.public.endDateTime` 為 "Public sale's end dates"（公開售票結束）、`sales.presales[]` 各項 `startDateTime`／`endDateTime` 為 "Presale's start/end dates"（預售開始／結束）；三者皆為售票窗口，不是報名／抽選截止。範例回應：`sales.public.startDateTime` "2015-10-02T11:00:00Z"、`endDateTime` "2016-03-06T23:00:00Z"。

來源：https://developer.ticketmaster.com/products-and-docs/apis/discovery-api/v2/ （2026-12-08 抓取，全文 11,155 行，抽查關鍵段落）

#### 1.6.3 韓國／日本／香港／台灣覆蓋：仍 UNVERIFIED

- 官方具名覆蓋國家仍全為歐美澳；25 個市場名單仍未公開；未申請 key、未實際呼叫，故 KR／JP／HK／TW 場次是否回傳結果仍無法確認。
- E2 的結論維持：「專補歐美巡演場」的前提成立；韓國／日本場能否補上，不可預設。

---

## 二、活動資料適用性：三團 × 四類活動

### 2.1 適用性矩陣（本輪實測結論）

| 活動類型 | MusicBrainz | Wikidata | Kuromi | Ticketmaster Discovery | Concert Radar |
|---|---|---|---|---|---|
| 演唱會（售票巡演） | △ 僅零星歷史紀錄（IVE 6／aespa 9／TWICE 7 筆），無場館／票務 | ✗ 無 | ✗ 無此端點 | ✔ 僅限覆蓋地區（歐美澳）；有場館／票價區間／購票連結 | ✗ 本身無亞洲覆蓋，僅轉發 Ticketmaster |
| 簽售會 | ✗ 無 | ✗ 無 | ✗ 無此端點 | ✗ 非售票演出類型，無此資料 | ✗ 無 |
| 粉絲見面會 | ✗ 無 | ✗ 無 | ✗ 無此端點 | ✗ 非售票演出類型，無此資料 | ✗ 無 |
| 快閃店 | ✗ 無 | ✗ 無 | ✗ 無此端點 | ✗ 無 | ✗ 無 |
| 頒獎禮／音樂節目 | △ 有歷史紀錄（MAMA、SBS 人氣歌謠等），但不完整、無即時性 | △ 僅有作品／獎項類靜態事實，無日期行程 | ✗ 無此端點 | △ 僅限有售票的大型頒獎／音樂節場次（如有），非常態 | ✗ 無 |

### 2.2 欄位／更新頻率／穩定 ID／取消變更識別（逐來源）

**MusicBrainz Event 實體**

- 欄位：有 `id`（穩定 MBID）、`name`、`type`、`life-span.begin/end`、`time`、`cancelled`、`setlist`；**無**場館、城市、地址、票務、售票狀態、入場方式、截止時間。
- 更新頻率：社群編輯，無公布排程、無 SLA；新巡演是否被建檔全憑編輯者自發（實測：IVE 2026 年巡演完全缺席，aespa 2026-27 巡演僅有 2 筆單日條目）。
- 穩定 ID：事件 MBID 穩定；但同一巡演可拆為多筆、名稱拼寫可不一致（見 §1.2.3），去重須人工。
- 取消／變更識別：`cancelled` 欄位存在，但實測三團 22 筆皆為 `false` 且皆已結束；無變更歷史、無公告連結可供核對，**不能用於識別取消／變更**。

**Wikidata**

- 欄位：無任何活動／場次／場館／票務屬性；僅有身份與靜態事實屬性。
- 更新頻率／穩定 ID／取消識別：不適用。

**Kuromi API**

- 欄位：僅身份（團體／成員／發行目錄／照片／分類）；無任何活動端點。
- 更新頻率：各端點快取 TTL 1h～24h（`discography` 12h），但 TTL 是回應重用時間，不等於上游更新頻率；無公布的重新抓取排程。
- 穩定 ID：回傳 MBID／QID，皆為上游穩定 ID。
- 取消／變更識別：不適用。

**Ticketmaster Discovery API**

- 欄位：事件 `id`（Ticketmaster 內部穩定 ID）、名稱、日期時間（含 `localDate`、時區）、`status`（可識別取消／延期）、場館（含地址、城市、國家代碼、經緯度、時區、貨幣）、`priceRanges`（文件列有，但 E2 記錄第三方實測稱多數演出無此欄位，本輪未再驗）、`sales`／`presales`（售票窗口：公開售票／預售起訖，**不是**參與截止時間）、`seatmap.staticUrl`、`ticketLimit`、購票 `url`、圖片、分類。
- **欄位映射修正（R02-01）**：`sales.public.startDateTime`＝公開售票開始、`sales.public.endDateTime`＝公開售票結束、`sales.presales[].startDateTime`＝預售開始、`sales.presales[].endDateTime`＝預售結束（官方 Discovery API v2 文件，2026-12-08 核查）；`participation_deadline_utc` 只接受獨立報名或抽選截止證據，無證據時保留 null，**不得**把售票結束時間冒充參與截止時間。R01 主回報 §4.2 將 Ticketmaster 的 `participation_deadline_utc` 寫為「sales 起訖（結構化）」為錯誤，已於 R02 主回報修正。
- 更新頻率：官方未公布更新頻率；為售票系統直連目錄，歐美場次的上架／取消／變更理論上隨售票系統更新，但本輪未實測驗證，標為技術推論。
- 穩定 ID：事件 ID 穩定；`attractionId` 可按藝人過濾，但須逐團核實（本輪未核實 IVE／aespa／TWICE 的 attractionId）。
- 取消／變更識別：有 `status` 欄位（技術上可識別），但須實際呼叫驗證其回傳行為，本輪未驗證（無 key），標 UNVERIFIED。
- 限制：僅限有在 Ticketmaster（及其 Universe／FrontGate／TMR 來源）售票的演出；簽售會、見面會、快閃店、韓國本土場（Interpark／Melon／YES24）、日本場（Lawson／e+）、台灣場（KKTIX）皆不在其資料內（韓／日／港／台覆蓋本身亦 UNVERIFIED）。

**Concert Radar**

- 本身無對外 API、無自有活動資料庫（僅 Neon Postgres 內的 Ticketmaster 快取）；不適用。

### 2.3 三團身份對照表（本輪已驗，可寫入對照表候選）

| 團體 | MBID | QID | 成員數 | 成員 QID（P527，本輪實查） |
|---|---|---|---|---|
| IVE | `b2f2216a-d7a9-4ce0-8b8f-f494d9a8c196` | Q109375061 | 6 | 沿用 E1（已逐條對照姓名） |
| aespa | `b51c672b-85e0-48fe-8648-470a2422229f` | Q100877982 | 4 | Q101161002、Q101161168、Q101161289、Q101161499（姓名對照經 Kuromi，須以 `wbgetentities` 逐條取 label 複核） |
| TWICE | `8da127cc-c432-418f-b356-ef36210d82ac` | Q20645861 | 9 | Q22804243、Q25374501、Q23779926、Q23012025、Q22774055、Q20688186、Q22773838、Q24043625、Q20688219（姓名對照經 Kuromi，須以 `wbgetentities` 逐條取 label 複核） |

- aespa 成員 MBID（Kuromi＋MB 交叉）：KARINA `38aed25b-3fe8-4b9f-b0e1-11358fca68c4`、GISELLE `cb8a4667-ee56-4e2e-aba7-dc54fdcb8634`、NINGNING `f2be7907-4f89-487a-a6b8-4b1dd83ebcc4`、WINTER `767bc8d7-05e0-4f6d-8afa-342ce57997e3`（後兩者未經 MB 直查，寫入前須 lookup 複核）。
- TWICE 成員 MBID（Kuromi 回應，寫入前須以 MB lookup 逐條複核）：NAYEON `e107bde8-78f0-4646-8925-68007a15880e`、JEONGYEON `03905a8e-5c66-442c-9ada-60a0f5a76783`、MOMO `9da186a2-8c5f-42dc-ab45-291319121422`、SANA `0330b8ee-e1de-458e-8ca6-f2383cb29cde`、JIHYO `9fc92dfd-8367-4a7e-88f5-18b24baa1b70`、MINA `773b7df1-a0cc-45ea-a96a-4fc1d79798fd`、DAHYUN `9a17b57a-cbcd-45c5-ae60-15d65fc3b6df`、CHAEYOUNG `b37cfe02-c667-4c78-9c8c-f96944d1dff7`、TZUYU `468eaa07-e991-4c9e-bff2-f84be07c290d`。

---

## 三、身份資料與活動資料的適用性區分

| 來源 | 身份資料（藝人／團體識別） | 活動資料（行程事實） |
|---|---|---|
| MusicBrainz | **適用（P0）**：MBID 穩定、CC0 核心資料、免費免 key；`artist-rels` 成員關係、`url-rels` 外部 ID 映射已三團實查 | **不適用**：Event 實體僅零星歷史紀錄，無場館／票務，含日期錯誤與拆分不一致 |
| Wikidata | **適用（P0）**：QID 穩定、CC0、`wbgetentities` 定期快照；P527／P434／P856／P2002／P2003／P2397 已三團實查 | **不適用**：無行程類屬性，二手靜態知識庫 |
| Kuromi API | **有條件適用（P2）**：一次呼叫同時取 MB＋Wikidata 對照，三團實測皆與直查一致；但 API 本身授權 UNVERIFIED、無 SLA、`/discography` 分頁行為有異常觀察，不得作唯一依賴 | **不適用**：無任何行程／演出端點 |
| Ticketmaster Discovery API | **不適用**：attractionId 僅為售票方內部 ID，無跨平台身份映射能力，不作身份中樞 | **有條件適用（P1）**：僅限覆蓋地區售票演唱會；有場館／票價／購票連結／狀態欄位；韓／日／港／台覆蓋 UNVERIFIED，無簽售／見面會／快閃店 |
| Concert Radar | 不適用 | **不適用**：本身無活動資料，僅轉發 Ticketmaster；且已停更、無亞洲覆蓋 |
| KpopAPI | 不適用（查無存在證據） | 不適用 |

**一句話**：身份走 MusicBrainz＋Wikidata（Kuromi 僅為有條件的唯讀快取代理）；活動事實仍走官方來源（Berriz 等）為主幹，Ticketmaster 只能補覆蓋地區內的售票演唱會；四類活動中，簽售會、粉絲見面會、快閃店在本輪六個來源中**無任何一個來源可覆蓋**，只能依賴官方公告。

---

## 四、UNVERIFIED 清單（本輪）

### 4.1 沿用未結案（自 RES-001～004／E1／E2／E3）

| # | 項目 | 原因／狀態 |
|---|---|---|
| U-1 | Ticketmaster Discovery API 是否回傳韓國（KR）／日本（JP）演出 | 官方具名覆蓋國家仍全為歐美澳；未申請 key、未實際呼叫 |
| U-2 | Ticketmaster 是否回傳台灣／香港／中國演出 | 同上 |
| U-3 | Ticketmaster 品牌指南／署名要求（是否須每頁放 logo、格式為何） | 品牌指南站 `design.ticketmaster.com` 本輪未重試；General Terms 全文仍無署名條文 |
| U-4 | Ticketmaster 註冊 API key 的實際流程（欄位、是否需審核、有無信用卡要求） | 任務禁止申請 key，未走完註冊流程 |
| U-5 | Ticketmaster `priceRanges` 實際回傳率 | 官方文件僅列欄位結構，未保證回傳；第三方實測未經官方證實 |
| U-6 | Ticketmaster 每秒上限究竟為 5 次或 2 次 | 官方文件自相矛盾（文件頁寫 5／秒，FAQ 寫 2／秒）；本輪僅重驗文件頁，FAQ 未重讀 |
| U-7 | Ticketmaster「合理期間」快取的具體期限 | 條款未定義天數或時數 |
| U-8 | `concert-radar.com` 是否已上線 | README 與最新 commit 說法不一致；本輪未開啟網域驗證 |
| U-9 | Ticketmaster Discovery Feed（批量、每小時更新）是否開放一般開發者 | FAQ 稱須經批准的合作夥伴；是否須經批准未進一步說明 |
| U-10 | Kuromi API 本身的使用條款、授權、商業使用條件、價格／免費方案聲明 | 官方文件頁無條款段落；本輪未發現新增條款頁、倉庫或營運者資訊 |
| U-11 | Kuromi 端限流的具體數字與超限行為 | 僅知 `/health` 回 `rateLimiter: true`，無公布數字 |
| U-12 | Kuromi GitHub 倉庫、原始碼授權、營運者身份、維護狀態、狀態頁 | 查不到，不等於沒有 |
| U-13 | Kuromi `/idol`、`/album`、`/cover`、`/categories`、`/category/:id` 五端點的 IVE 相關實測回應 | 本輪未呼叫 |
| U-14 | MusicBrainz 商標／logo 使用授權 | 沿用 RES-002「查不到官方專門頁面」 |
| U-15 | MusicBrainz 超限回應 HTTP 503（含 Retry-After）的實際回應本體 | 本輪未觸發限流，未直接驗證 |
| U-16 | KpopAPI（Anish-M-code）是否存在 | 本輪再搜尋仍零命中；不能排除曾存在、私有、改名或網址有誤 |

### 4.2 本輪新增

| # | 項目 | 原因／狀態 |
|---|---|---|
| U-17 | Kuromi `/discography` 以 `?limit=5` 回傳非預設前 5 筆的原因 | 同一端點不同 `limit` 回傳不同子集（僅 Album／EP）；原因未查明，未進一步追查 |
| U-18 | MusicBrainz 搜尋升級（Solr 9→10，2026-12-15）對搜尋請求的實際影響 | 升級尚未發生；官方僅稱「部分特定搜尋請求可能受影響」 |
| U-19 | Ticketmaster 事件 `status` 欄位實際回傳行為（能否可靠識別取消／延期） | 未申請 key、未實際呼叫 |
| U-20 | IVE／aespa／TWICE 各自的 Ticketmaster `attractionId` | 未申請 key、未實際呼叫，禁止猜測 |
| U-21 | Ticketmaster 售票目錄的更新頻率（新場上架／取消反映速度） | 官方未公布；本輪未實測 |
| U-22 | aespa／TWICE 成員 MBID（NINGNING、WINTER 及 TWICE 9 人）以 MB lookup 逐條複核 | 本輪係經 Kuromi＋Wikidata P434 交叉取得，未經 MB 直查 |
| U-23 | aespa／TWICE 成員 QID 與姓名的 `wbgetentities` 逐條 label 複核 | 本輪姓名對照經 Kuromi 取得，QID 本身已由 P527 驗出 |
| U-24 | FanGraph API 的存在性、授權、覆蓋、費用 | 搜尋中偶然發現，不在任務範圍內，本輪未做任何核查 |

### 4.3 本輪結案

| # | 項目 | 結案證據 |
|---|---|---|
| C-1 | Kuromi `/group/ive` 實際回應欄位與 6 名成員完整性（E3 未驗證 #1） | 本輪成功回傳，6 名成員 MBID 與 RES-002 一致，`wikidata.members[]` 6 個 QID＋生日與 E1 一致 |
| C-2 | Kuromi `/group` 端點對其他團體的適用性 | `/group/aespa`（4 人）、`/group/twice`（9 人）皆成功，MBID／QID 與 MB＋Wikidata 直查逐一吻合 |

---

## 五、結論與建議（未批准，僅供決策）

1. **P0 不變**：MusicBrainz（MBID）＋Wikidata（QID）仍為身份識別雙基底，定期快照進靜態 JSON；本輪 aespa／TWICE 的團體 MBID／QID 已實查，可在逐條複核成員 label 後寫入對照表候選（§2.3）。
2. **P1 不變**：Ticketmaster Discovery API 仍為第 8 個行程來源候選，專補覆蓋地區內的售票演唱會；但須先由 PM／用戶決定是否申請 key，並正視 E2＋本輪再驗的兩項條款風險（定時抓取可被限流／封鎖；快取僅限未定義的合理期間）。韓／日／港／台場能否補上，在 U-1／U-2 結案前不可預設。
3. **P2 微調**：Kuromi API 的 `/group` 端點已實測可用（C-1、C-2），其「唯讀快取代理」候選資格的技術條件已滿足一半；但授權（U-10）與限流（U-11）仍未驗證，**仍不得列為資料模型依賴**，亦不得以其取代 MB＋Wikidata 雙主鍵。若日後要推進，待辦為：尋找其條款／營運者資訊來源，或由可開瀏覽器的代理實測其文件站是否新增條款頁。
4. **Concert Radar 與 KpopAPI**：結論不變，不採納；Concert Radar 停更已達 59 天，風險較 2026-12-03 時更高。
5. **活動缺口不變**：簽售會、粉絲見面會、快閃店在本輪六個來源中無任何覆蓋，仍只能依賴官方公告（Berriz／公司官網／官方社群）；聚合／身份來源不能填補此缺口。

---

## 六、原始來源 URL（本輪實際讀取）

- Concert Radar：https://github.com/tommmmac/concert-radar ；https://github.com/tommmmac/concert-radar/commits/main
- MusicBrainz 部落格：https://blog.metabrainz.org/2026/12/03/musicbrainz-server-update-2026-12-03/
- MusicBrainz API 實查：https://musicbrainz.org/ws/2/artist?query=aespa&fmt=json&limit=5 ；https://musicbrainz.org/ws/2/artist?query=TWICE&fmt=json&limit=5 ；https://musicbrainz.org/ws/2/event?artist=b2f2216a-d7a9-4ce0-8b8f-f494d9a8c196&fmt=json&limit=25 ；https://musicbrainz.org/ws/2/event?artist=b51c672b-85e0-48fe-8648-470a2422229f&fmt=json&limit=10 ；https://musicbrainz.org/ws/2/event?artist=8da127cc-c432-418f-b356-ef36210d82ac&fmt=json&limit=10
- Wikidata：https://www.wikidata.org/wiki/Wikidata:SPARQL_query_service/WDQS_backend_update ；https://www.wikidata.org/wiki/Wikidata:SPARQL_query_service/WDQS_backend_update/Migrate ；https://www.wikidata.org/w/api.php?action=wbsearchentities&search=aespa&language=en&type=item&limit=5&format=json ；https://www.wikidata.org/w/api.php?action=wbsearchentities&search=Twice&language=en&type=item&limit=5&format=json ；https://www.wikidata.org/w/api.php?action=wbgetentities&ids=Q100877982|Q20645861&props=labels|claims&languages=en|ko&format=json
- Kuromi：https://api.kuromi.foo/api/kpop/health ；https://api.kuromi.foo/api/kpop/group/ive ；https://api.kuromi.foo/api/kpop/group/aespa ；https://api.kuromi.foo/api/kpop/group/twice ；https://api.kuromi.foo/api/kpop/discography/ive ；https://api.kuromi.foo/api/kpop/discography/ive?limit=5
- Ticketmaster：https://developer.ticketmaster.com/support/terms-of-use/ ；https://developer.ticketmaster.com/products-and-docs/apis/discovery-api/v2/
- 既有研究（沿用，未重做）：`RES-001-concert-radar.md`、`RES-002-musicbrainz.md`、`RES-003-wikidata.md`、`RES-004-kpopapi.md`、`補充證據-E1-musicbrainz-wikidata.md`、`補充證據-E2-ticketmaster-concertradar.md`、`補充證據-E3-kuromi.md`、`整合建議.md`、`R06-03-Source-Registry.md`（均位於 `~/workspace/research/chasing-res-001-004/`）

## 附註

- **Codex DATA-02 研究未能查閱**：任務書指稱其位於 clone 副本 `chasing-app/docs/research/2026-12-05/`，但本機 clone 副本（`~/workspace/research/chasing-res-001-004/chasing-app/docs/research/`）內僅有 `2026-12-03/` 目錄，無 `2026-12-05/`。因此 DATA-02 未能作為參考，本輪亦未重做其內容，特此記錄。
- **FanGraph API**：僅為搜尋中偶然發現的線索（見 §1.4），本輪未核查，不列入結論。
- 本文件僅為研究，不構成法律意見；引用條款以官方頁面當日原文為準，條款可能不經通知更改。
