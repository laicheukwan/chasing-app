# 補充證據 E3：Kuromi API 可用性、授權及 IVE 實際回應核查

- **任務 ID**：CHASING-RES-001-004-ARCHIVE-E3
- **研究日期**：2026-12-03
- **基準 commit**：`868162299feda772205f27cf99b6023d06241bda`
- **核查方法**：公開網頁搜尋（browser.search）＋官方文件頁抓取（browser.open）＋公開端點直接呼叫（browser.open，無 key、無登入）。未申請任何 API key，未操作任何 Git 分支或 Supabase，未接入付費服務。
- **上一輪背景**：RES-004（2026-12-03）把 Kuromi API 列為 KpopAPI 的替代路線（P2，實測後再評估），但當時嘗試即時查詢 `/api/kpop/group/ive` 逾時，IVE 實際回應未驗證。本文件補做該實測。

## 核心結論

**Kuromi API 確實存在且可公開呼叫；IVE 覆蓋已部分實測驗證，但團體詳情端點兩輪均逾時未驗證，且 API 本身的使用條款／授權查不到。**

- 官方文件站 `https://api.kuromi.foo/` 存在，Base URL 為 `https://api.kuromi.foo/api/kpop`，列出 10 個端點；`/health` 回 `status: ok`。
- 無需 key 即可呼叫：本次 `/health`、`/search?q=IVE`、`/discography/ive`、`/photos/ive` 四個端點均未帶 key 成功回傳。
- IVE 覆蓋：搜尋首位即 IVE（score 100，MBID 與 RES-002 一致）；discography 回傳 53 張發行，最新為 2026-10-26 的 EP〈Looks Can Kill〉；photos 回傳 1 張 IVE 團體照（CC BY 4.0，附作者與授權連結），且 `qid` 為 Q109375061（與 RES-003 一致）。
- `/group/ive`（團體詳情、成員清單、外部連結、曲風欄位）：本輪再次抓取逾時，加上上一輪逾時，兩輪均未取得回應，故成員 `members[]`（含 `latinName`）與外部連結欄位**未經驗證**，不得假設其內容。
- API 本身的授權條款／使用條款／商業使用條件：官方文件頁全文無條款、無價格、無 License 段落；搜尋亦找不到其 GitHub 倉庫、條款頁或營運者資訊。不得寫成「免費保證」或「可商用」。
- 與 Sanrio 角色 Kuromi（クロミ）無關：搜尋中出現的 Sanrio Kuromi 角色頁（維基百科）及同名 Ruby gem、kuromi-browser 等均為不同專案，本文件未採用其資料充數。

## 1. 官方來源與存在性

| 項目 | 結論 | 證據 |
|---|---|---|
| 官方文件站存在 | | `https://api.kuromi.foo/`，本輪抓取成功（頁面標示 2026-12-02 18:54 UTC 爬取），搜尋結果亦於 3 天前爬取到同一頁。 |
| Base URL | | 文件頁首行：`Groups, idols, discographies, album covers, licensed photos, and categories from open data sources. Base URL /api/kpop`。完整基礎 URL：`https://api.kuromi.foo/api/kpop`。 |
| GitHub 倉庫／原始碼 | | 以 `"kuromi.foo" github source code` 搜尋，命中皆為無關專案（GameSpy 掛鉤 DLL、kuromi-browser、kuri 等）；文件頁內文亦無倉庫連結。找不到，不等於沒有。 |
| 營運者／聯絡方式 | | 文件頁未載明營運者、公司、聯絡信箱或狀態頁。 |
| 維護狀態／更新紀錄 | | 無 changelog、commit、發版紀錄可查；僅能確認本站於 2026-12-03 仍在線且有回應。 |

## 2. 端點清單（官方文件頁所列）

以下端點與快取時間均抄自官方文件頁原文；括號內為本輪實測狀態。

| 端點 | 說明（官方） | 快取 TTL | 本輪實測 |
|---|---|---|---|
| `GET /group/:name` | 團體詳情、成員、外部連結、曲風；以名稱搜尋韓國藝人，回最佳匹配 | 24h | `/group/ive` 抓取逾時（見第 6 節） |
| `GET /idol/:idol` | 偶像詳情與團體歸屬歷史；接受藝名或 `members[]` 的 mbid；藝名重複時最易含糊 | 24h | 未呼叫 |
| `GET /photos/:artist` | Wikimedia Commons 授權照片，經 Wikidata `P18`／`P373` 解析；每張附 `credit`、`license`、`licenseUrl`、`descriptionUrl`；無免費照片時回 `200`＋`photos: []`；最多 20 張；`?members=true` 可取成員照片 | 24h | `/photos/ive` 成功（見第 5 節） |
| `GET /discography/:artist` | 專輯、EP、單曲，最新在前；`limit` 預設 25、上限 100 | 12h | `/discography/ive` 成功（見第 5 節） |
| `GET /album/:album` | 發行組 metadata 與曲目；接受發行組 id 或 `artist/title`（artist 必填） | 24h | 未呼叫 |
| `GET /cover/:album` | 封面圖 URL（250／500／1200px）；參數同 `/album` | 24h | 未呼叫 |
| `GET /categories` | 分類清單；每類揭露其 MusicBrainz 查詢 `filters` | 24h | 未呼叫 |
| `GET /category/:id` | 某分類下的藝人，恆限 `country:KR`；未知 id 回 `404`，錯誤分頁回 `400` | 1h | 未呼叫 |
| `GET /search?q=` | 以名稱搜尋韓國藝人，最多 25 筆；缺 `q` 回 `400` | 1h | `/search?q=IVE` 成功（見第 5 節） |
| `GET /health` | 健康檢查；`kv` 報告 `KPOP_CACHE` 命名空間綁定是否存在 | — | 成功（見第 5 節） |

官方另載明（，文件頁原文）：

- 每個端點皆接受**名稱或 MusicBrainz id**；名稱需多一次查詢且解析為最佳匹配，含糊名稱可能靜默回傳錯誤藝人；id 精確且較快，有 id 後應優先使用。
- 所有回應允許任意來源 CORS，`OPTIONS` 預檢回 `204`；未知路由回 `404`。
- 分頁端點回 `total`、`limit`、`offset`、`count`，須以 `total` 對 `count` 判斷是否還有下一頁。
- 曲目長度單位為毫秒（`lengthMs`）；成員名 `name` 為 MusicBrainz 所載（多為韓文），`latinName` 為 Wikidata 標籤（多為拉丁字母），兩者並存。

## 3. 是否免費、是否需要 key、限流

| 項目 | 結論 | 證據 |
|---|---|---|
| 是否需要 key | 不需 key 即可呼叫（本次範圍內） | 本輪四個端點（`/health`、`/search?q=IVE`、`/discography/ive`、`/photos/ive`）均未帶任何 key／Authorization 直接回傳 200。文件頁全文亦未提及 key、註冊或登入。 |
| 是否免費 | | 文件頁**未提及收費或價格**。本次呼叫未付費，但無價格頁、無免費方案聲明，故不能寫成「免費保證」；亦無證據顯示未來會收費。上一輪 RES-004 同樣只寫「頁面未提及 key／收費」，本輪維持該寫法。 |
| 限流（Kuromi 端） | （僅部分事實已驗證） | `/health` 回應含 `"rateLimiter": true`，表示服務端有限流器存在，但**未公布具體數字**（每分鐘／每日次數、超限狀態碼、Retry-After 皆無說明）。不得自行編造數字。 |
| 限流（上游 MusicBrainz） | | 文件頁明言：MusicBrainz 限速每秒 1 次、請求序列化；未快取呼叫「刻意變慢」；重複呼叫由 KV 快取回應，每個回應可看 `cache` 欄位判斷。此為上游限制，非 Kuromi 自訂額度。 |
| 快取 TTL | | 依端點為 1h～24h（見第 2 節表）；`discography` 12h、其餘藝人／發行端點 24h、`search` 與 `category/:id` 1h。 |
| 呼叫方式限制 | | 僅 GET 端點列於文件頁；無寫入端點。 |

## 4. 授權條款：三者區分

本節嚴格區分三件事，不得混為一談。

### 4.1 免費 API（呼叫該服務本身）

- 官方文件頁無使用條款、無服務條款頁、無 License 段落；搜尋亦找不到條款頁或倉庫 LICENSE。**能否長期免費呼叫、能否用於 CHASING（即使非商業）、有無用量上限與停用條件，皆無法確認。** 本次未付費成功呼叫，僅證明當下可免 key 使用，不構成授權承諾。

### 4.2 免費資料授權（底層資料來源）

- 文件頁明言資料來自開放資料來源；端點回應標示 `source: "musicbrainz"`（search、discography）與 `source: "wikimedia-commons"`（photos）。照片章節明言：照片來自 Wikimedia Commons，各自授權不同，多為 CC 變體、偶為公有領域；API 會回傳作者、授權名稱、授權 URL 與 Commons 檔案頁，無法解析授權的檔案會直接剔除、不無標示提供；**照片本身不在此 API 託管**；重用圖片須自行履行其授權（CC BY 須署名作者與授權）。
- 上游授權（引自上一輪 RES-002／RES-003 已驗證結論，非本輪重查）：MusicBrainz 核心資料為公有領域、Wikidata 為 CC0。但須注意：**上游資料免費 ≠ Kuromi API 服務本身授權免費**；兩者是不同層次，不得互相推導。

### 4.3 商業使用條件

- 無任何關於商業使用的條款可查：文件頁未寫可商用、不可商用、須署名、禁止轉售或快取限制。CHASING 目前為非商業個人專案，但即使如此，在取得 API 本身的授權說明之前，**不得假設可商用，亦不得假設可長期依賴**。
- 照片部分則有明確條件：逐張授權為準，CC BY 須署名作者與授權（本輪 IVE 實測照片為 CC BY 4.0，見第 5 節）。

## 5. IVE 實際回應（本輪實測，2026-12-03）

以下四次呼叫均以 browser.open 直接取回，HTTP 狀態以成功取回 JSON 計（工具未回報狀態碼以外的錯誤；`/group/ive` 除外，見第 6 節）。

### 5.1 `GET /api/kpop/health` — 成功

回應全文：

```json
{"status": "ok", "kv": true, "rateLimiter": true, "time": "2026-12-02T19:03:26.159Z"}
```

- `time` 為 2026-12-02T19:03:26Z（即 CST 2026-12-03 03:03），與核查時間一致。
- 來源：https://api.kuromi.foo/api/kpop/health

### 5.2 `GET /api/kpop/search?q=IVE` — 成功，IVE 為首位

關鍵欄位（原文抄錄）：

```json
{"query": "IVE", "count": 25,
"results": [
{"name": "IVE", "mbid": "b2f2216a-d7a9-4ce0-8b8f-f494d9a8c196", "type": "Group",
"country": "KR", "score": 100, "disambiguation": "South Korean girl group",
"formed": "2021-11-01"},
{"name": "리즈", "mbid": "0cce4ad9-35d3-486e-b325-98b7afc2bce9", "type": "Person",
"country": "KR", "score": 61, "disambiguation": "IVE", "formed": "2004-11-21"},
{"name": "레이", "mbid": "68c84656-b9c8-4e10-985e-e02e26da7f01", "type": "Person",
"country": "KR", "score": 61, "disambiguation": "IVE", "formed": "2004-02-03"},
{"name": "이서", "mbid": "751ec284-78ff-4913-9ff4-720925feb231", "type": "Person",
"country": "KR", "score": 61, "disambiguation": "IVE", "formed": "2007-02-21"},
{"name": "가을", "mbid": "eda711be-0f0f-4573-8af0-8f1458c92efe", "type": "Person",
"country": "KR", "score": 61, "disambiguation": "IVE", "formed": "2002-09-24"},
{"name": "안유진", "mbid": "d66ad998-f9a5-4a41-a16a-85f14370bf6d", "type": "Person",
"country": "KR", "score": 56, "disambiguation": "IVE, IZ*ONE", "formed": "2003-09-01"}
// 其後 19 筆為 VERIVERY、DPR LIVE 等非 IVE 結果，略
],
"source": "musicbrainz"}
```

- 交叉核對：IVE 團體 MBID `b2f2216a-d7a9-4ce0-8b8f-f494d9a8c196` 與 RES-002 一致；5 名成員 MBID（LIZ、REI、LEESEO、GAEUL、安俞真）與 RES-002 所列一致；`formed: 2021-11-01` 與 RES-003 記載的 MusicBrainz `life-span.begin` 一致（注意：該日為 MB 的成立日，不可直接當出道日，見整合建議）。
- 觀察到的搜尋特性（僅陳述本次回應，不推論規則）：25 筆上限已滿；張員瑛未出現在本次前 25 筆中（其餘 5 名成員皆在），故**搜尋端點不能當作成員清單**，成員完整性須以 `/group` 端點驗證——而該端點本次未驗證（第 6 節）。
- 來源：https://api.kuromi.foo/api/kpop/search?q=IVE

### 5.3 `GET /api/kpop/discography/ive` — 成功，資料新鮮

關鍵欄位（原文抄錄，首頁 25 筆）：

```json
{"mbid": "b2f2216a-d7a9-4ce0-8b8f-f494d9a8c196", "total": 53, "limit": 25,
"offset": 0, "count": 25,
"albums": [
{"id": "01ac39b1-0fd9-4878-9fdf-f5949bf11e2c", "title": "Looks Can Kill",
"type": "EP", "secondaryTypes": [], "firstRelease": "2026-10-26"},
{"id": "6e3cc97c-db4b-4ede-9766-4974ea9696fe", "title": "LUCID DREAM",
"type": "EP", "secondaryTypes": [], "firstRelease": "2026-05-27"},
{"id": "5a37b657-9f1d-4bce-b85f-9b1f5b72feca", "title": "REVIVE+",
"type": "Album", "secondaryTypes": [], "firstRelease": "2026-02-23"},
{"id": "70c49314-31c5-440e-bdbe-b28319ebc546", "title": "IVE SECRET",
"type": "EP", "secondaryTypes": [], "firstRelease": "2025-08-25"},
{"id": "0708670e-6748-4316-85dc-184cf31d6e2d", "title": "Be Alright",
"type": "EP", "secondaryTypes": [], "firstRelease": "2025-07-30"}
// 其後依序為 IVE EMPATHY、Supernova Love、ALIVE、CRUSH、SUMMER FESTA、
// IVE SWITCH、All Night、I'VE MINE、Off the Record、Either Way、I WANT、
// WAVE（EP／Single 各一）、I've IVE、Kitsch、LOVE DIVE -Japanese ver.-、
// ELEVEN -Japanese ver.-、After LIKE、LOVE DIVE、ELEVEN（2021-12-01）
],
"source": "musicbrainz"}
```

- 新鮮度：最新發行〈Looks Can Kill〉首發 2026-10-26，距核查日約 5 週，顯示上游 MusicBrainz 資料並非陳舊快照；`total: 53`，單頁 25 筆未含全部，須分頁（`limit` 上限 100）才取得到完整目錄。
- 欄位注意：本輪回應未見 `cache` 欄位（文件頁稱每個回應可看 `cache` 值判斷是否命中快取）；未見不代表沒有，僅記錄本次取回的文字未含該欄位。
- 來源：https://api.kuromi.foo/api/kpop/discography/ive

### 5.4 `GET /api/kpop/photos/ive` — 成功，僅 1 張照片

回應全文：

```json
{"mbid": "b2f2216a-d7a9-4ce0-8b8f-f494d9a8c196", "qid": "Q109375061", "name": "Ive",
"photos": [
{"title": "File:Ive at the 2026 Golden Disc Awards.png",
"url": "https://upload.wikimedia.org/wikipedia/commons/5/53/Ive_at_the_2026_Golden_Disc_Awards.png",
"thumbnails": {"250": null, "500": null, "1200": null},
"width": 1919, "height": 970,
"credit": "https://www.youtube.com/@_TV10",
"license": "CC BY 4.0",
"licenseUrl": "https://creativecommons.org/licenses/by/4.0",
"descriptionUrl": "https://commons.wikimedia.org/wiki/File:Ive_at_the_2026_Golden_Disc_Awards.png",
"source": "wikimedia-commons"}
],
"count": 1, "source": "wikimedia-commons"}
```

- 交叉核對：`qid` Q109375061 與 RES-003 一致；照片授權 CC BY 4.0，作者連結為 `https://www.youtube.com/@_TV10`（credit 欄位所載為來源頻道連結，非人名，展示時須按此署名）。
- 覆蓋注意：IVE 團體照僅 1 張，且三檔縮圖 URL 皆為 `null`（本次回應原文如此）；文件頁自承「覆蓋很薄，很多藝人完全沒有免費照片」。照片端點不適合作為 CHASING 的主要圖片來源。
- 來源：https://api.kuromi.foo/api/kpop/photos/ive

## 6. 未驗證：`GET /group/ive` 兩輪均逾時

- 本輪（2026-12-03）以 browser.open 直接呼叫 `https://api.kuromi.foo/api/kpop/group/ive`，結果為抓取逾時（upstream fetch failed，無 HTTP 狀態碼回傳）。按工具方指示，該請求不再重試（含改參數、改端點形式重試均不再執行）。
- 上一輪 RES-004（2026-12-03）同樣嘗試即時查詢 `/api/kpop/group/ive` 時抓取逾時，未重試。
- 因此以下內容：團體詳情回應的實際欄位（`members[]` 及其 `name`／`latinName`／`mbid`、外部連結、曲風 `genres`、Wikidata 對照段）；成員是否完整為 6 人；張員瑛是否正確解析。**不得以搜尋端點的 5 名成員結果代替團體端點的成員清單。**
- 可能原因未查明：文件頁自述「未快取呼叫刻意變慢、MusicBrainz 每秒 1 次且請求序列化」，團體端點需多次上游查詢，最易逾時；但本次逾時是抓取工具層面的逾時，無服務端狀態碼，不能據此判定 Kuromi 服務本身故障或該端點不存在。須由可開瀏覽器的代理另行實測（沿用整合建議第 7 節第 3 點的待辦）。
- 其餘未呼叫端點（`/idol`、`/album`、`/cover`、`/categories`、`/category/:id`）亦為，本次未實測，不寫其回應。

## 7. 資料來源與更新頻率

| 項目 | 結論 |
|---|---|
| 資料來源 | MusicBrainz＋Wikidata＋Wikimedia Commons（文件頁首行與各端點說明；回應 `source` 欄位亦標示 `musicbrainz`／`wikimedia-commons`）。 |
| 更新頻率（Kuromi 端） | 無公布的排程或重新抓取頻率；僅知各端點快取 TTL（1h～24h，`discography` 12h）。快取 TTL 是「同一回應可被重用的時間」，不等於「上游資料更新頻率」，不得混寫。 |
| 更新頻率（上游） | 上游為即時查詢的 MusicBrainz／Wikidata（文件頁稱未快取呼叫會即時向上游查詢），故新發行約 5 週內已可見（第 5.3 節）；但無 SLA 或更新保證。 |
| 行程資料 | 無。Kuromi API 只提供團體／偶像身份、發行目錄、專輯封面、授權照片與分類瀏覽，**無行程、演出、簽售會端點**，不能作為 CHASING 行程事實來源；僅能作身份識別輔助。 |

## 8. 與 CHASING 的相容性評估（建議，未批准）

- 可直接採用：無。授權條款未驗證、` /group` 端點未驗證，在此之前不得列為 Radar／How to Meet／Spots 的資料模型依賴。
- 可參考／有條件試用：若日後補驗 `/group/ive` 成功且確認授權，可考慮作為 MusicBrainz＋Wikidata 的**唯讀快取代理**（一次呼叫同時取 MB＋Wikidata 對照，省去 CHASING 自行串兩源），但須遵守其未公布的限流、接受無 SLA，並以 MB／Wikidata 直查為備援；絕不作唯一依賴。
- 不建議：以 Kuromi 取代 MB＋Wikidata 雙主鍵（RES-002／RES-003 的 P0 路線）；以 Kuromi 照片作主要圖片來源（IVE 僅 1 張、縮圖為 null）；以搜尋端點作完整成員清單。
- 技術相容性本身無問題：公開 GET JSON、CORS 全開、無 key，GitHub Actions 建置時呼叫在技術上可行；但**技術可行 ≠ 授權可行**。

## 9. 未確認事項清單

1. `/group/ive` 實際回應欄位與 6 名成員完整性（兩輪逾時）。
2. Kuromi API 本身的使用條款、授權、商業使用條件、價格／免費方案聲明。
3. Kuromi 端限流的具體數字與超限行為（僅知 `rateLimiter: true`）。
4. GitHub 倉庫、原始碼授權、營運者身份、維護狀態、狀態頁。
5. `/idol`、`/album`、`/cover`、`/categories`、`/category/:id` 五個端點的 IVE 相關實測回應。
6. 快取 TTL 以外的更新頻率／重新抓取排程；服務 SLA。

## 10. 來源

- 官方文件站：https://api.kuromi.foo/（核查日期 2026-12-03；頁面標示 2026-12-02 18:54 UTC 爬取）
- 健康檢查：https://api.kuromi.foo/api/kpop/health（2026-12-03 實測，`status: ok`）
- IVE 搜尋：https://api.kuromi.foo/api/kpop/search?q=IVE（2026-12-03 實測）
- IVE 發行目錄：https://api.kuromi.foo/api/kpop/discography/ive（2026-12-03 實測）
- IVE 照片：https://api.kuromi.foo/api/kpop/photos/ive（2026-12-03 實測）
- IVE 團體詳情：https://api.kuromi.foo/api/kpop/group/ive（2026-12-03 實測失敗：抓取逾時；上一輪 RES-004 同日亦逾時）
- 上一輪：`RES-004-kpopapi.md`（第 9 點 Kuromi 小節）、`整合建議.md`（第 4 節 P2、 第 7 節第 3 點）
- 交叉核對基準：RES-002（IVE MBID `b2f2216a-d7a9-4ce0-8b8f-f494d9a8c196`、成員 MBID）、RES-003（Wikidata Q109375061）
- 排除的同名無關專案（未採用）：Sanrio 角色 Kuromi（https://en.wikipedia.org/wiki/Kuromi）、Ruby gem kuromi（https://www.rubydoc.info/gems/kuromi/file/README.md）、kuromi-browser（https://deepwiki.com/kurom1ii/kuromi-browser/1.1-getting-started-and-installation）、Kuro API（meetkuro.com，影像生成服務，需 key，與 Kuromi 無關）
