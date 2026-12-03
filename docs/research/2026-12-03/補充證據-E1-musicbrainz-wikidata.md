# 補充證據 E1：MusicBrainz 官方 API 文件／限流／授權 ＋ IVE 六名成員 Wikidata QID

- **任務 ID**：CHASING-RES-001-004-ARCHIVE-E1
- **研究日期**：2026-12-03
- **基準 commit**：868162299feda772205f27cf99b6023d06241bda
- **核查方法**：browser.search／browser.open 讀取官方文件及其鏡像；直接呼叫 MusicBrainz Web Service v2 與 Wikidata Action API（`wbgetentities`／`wbsearchentities`）；每項結論標示或，無法核實者不推測填補。

---

## 一、MusicBrainz 官方 API 文件、限流及資料授權

### 1.1 官方文件頁直接讀取結果

| 頁面 | 直接讀取結果 |
|---|---|
| https://musicbrainz.org/doc/MusicBrainz_API | 本輪再次被瀏覽器驗證（"Verifying your browser"）擋下，無法直接讀取正文；與上一輪（2026-12-03）情況相同。以下 API 細節改以官方文件鏡像交叉核實（見 1.2）。 |
| https://musicbrainz.org/doc/About/Data_License | 同樣被瀏覽器驗證擋下，無法直接讀取正文；授權細節改以官方文件鏡像（readthedocs）＋ MusicBrainz Wiki 修訂紀錄交叉核實（見 1.5）。 |
| https://musicbrainz.org/doc/MusicBrainz_API#Rate_Limiting | 同上，未能直接讀取；限流規則見 1.4，以官方文件全文鏡像所引原文核實。 |

### 1.2 API 端點格式

以下內容引自官方文件全文鏡像（轉載自 wiki.musicbrainz.org/MusicBrainz_API，修訂 #78939，取回日期 2026-07-07），並與上一輪實查 API 回應一致：

- **Base URL**：`https://musicbrainz.org/ws/2/`
- **三種請求模式**：
- Lookup：`/<ENTITY_TYPE>/<MBID>?inc=<INC>`
- Browse：`/<RESULT_ENTITY_TYPE>?<BROWSING_ENTITY_TYPE>=<MBID>&limit=<LIMIT>&offset=<OFFSET>&inc=<INC>`
- Search：`/<ENTITY_TYPE>?query=<QUERY>&limit=<LIMIT>&offset=<OFFSET>`（唯有 search 不需 MBID 即可發起）
- **核心實體（13 種）**：area、artist、event、genre、instrument、label、place、recording、release、release-group、series、work、url；另有非核心資源 rating、tag、collection，以及 discid、isrc、iswc 非 MBID 查詢。
- **回傳格式**：預設 XML；加 `?fmt=json` 或 `Accept: application/json` 得 JSON（兩者並存時 `fmt=` 優先）。
- **認證**：提交資料（tags／ratings／collections／barcodes／ISRCs）及涉及使用者資訊的請求須認證，可用 OAuth 或 Digest 認證（HTTPS）；唯讀查詢不需認證。

來源：https://github.com/blakeem/navidrome-mcp/blob/HEAD/docs/musicbrainz/official/musicbrainz-api.md （官方文件鏡像）；https://git.e-science.pl/ivahan6820/ivanhancharyk_javata_2025/-/blob/0f896264761d86cf0ce7f2b47a8ee92a30d7f50b/lab03/MusicBrainz%20API%20-%20MusicBrainz.html （另存的官方文件副本，內容一致）

### 1.3 是否需要 API key

- **不需要 API key。** 官方文件 FAQ 原文："Do I need an API key? Currently, no. But you must have a meaningful user-agent string."
- 唯讀查詢免費、免註冊、免 key；寫入／使用者資料才需 OAuth／Digest 認證。

來源：同 1.2 官方文件鏡像。

### 1.4 限流數字與 User-Agent 要求

傳聞「平均 1 req／秒／IP」**屬實**，官方文件原文如下：

> "All users of the API must ensure that each of their client applications never make more than ONE call per second. Making more than one call per second drives up the load on the servers and prevents others from using the MusicBrainz API. If you impact the server by making more than one call per second, your IP address may be blocked preventing all further access to MusicBrainz. Also, it is important that your application sets a proper User-Agent string in its HTTP request headers."

- **限流**：每個客戶端應用每秒不得超過 **1 次呼叫**；超限可能導致 **IP 被封鎖**，無法再存取 MusicBrainz。超限回應為 HTTP 503（含 Retry-After，見多方實作文件一致說法；503 本體細節未於本輪直接觸發驗證）。
- **User-Agent**：必須帶有意義的 User-Agent 字串，格式為 `AppName/Version (聯絡 email 或網址）`，例 `CHASING/1.0 (聯絡方式）`。通用／預設 User-Agent（如 `Java/1.6.0_24`、`PHP/5.3.4`）會被拒絕（403／503）。自 2011-05-16 起 Web Service 要求正確 User-Agent，自 2011-11-16 起開始封鎖通用 User-Agent。
- **無付費提速額度**：本輪未找到任何官方「付費提高 QPS」方案；MetaBrainz 支持者分級為捐助性質，未見付費換限流的公開條款（與 RES-002 結論一致）。

來源：同 1.2 官方文件鏡像；https://publicapis.dev/resource/musicbrainz/vqm7n84h ；https://pkg.go.dev/github.com/tamnd/musicbrainz-cli/musicbrainz

### 1.5 資料授權（經官方文件鏡像核實；官方授權頁正文直接讀取見 1.1，未能直讀）

- **核心資料（core data）**：**CC0 1.0**，實質公有領域。官方文件鏡像（MusicBrainz documentation 2025-01-21，readthedocs）原文："Most of the data in the MusicBrainz Database is licensed under CC0, which effectively places the data into the Public Domain. That means that anyone can download the data and use it in any way they want." 核心資料包括藝人、發行、錄音等目錄資訊。
- **補充資料（supplementary data）**：**CC BY-NC-SA 3.0**（姓名標示─非商業性─相同方式分享）。包括使用者註解、標籤、評分、編輯歷史、搜尋索引等。僅限非商業使用、須署名 MusicBrainz、衍生作品須同授權。
- **Live Data Feed 複製封包**：因混合兩類資料，整體按 **CC BY-NC-SA 3.0** 計；非商業用戶可免費取得 token，商業用戶須聯絡基金會／支持基金會。
- **文件本身**（musicbrainz.org/doc 及 wiki）：**CC BY-NC-SA 3.0**，非商業使用、須署名、衍生作品同授權。
- **伺服器軟體**：GPL v2；客戶端程式庫 libmusicbrainz：LGPL 2.1。

來源：https://musicbrainz-docs-development.readthedocs.io/en/latest/miscellaneous/about.html ；http://wiki.musicbrainz.org/index.php?title=About/Data_License&diff=cur&oldid=30346 （Wiki 修訂紀錄，內容一致）；https://en.wikipedia.org/wiki/MusicBrainz

### 1.6 商業使用條件——免費 API、免費資料授權、商業使用條件三者區分

| 項目 | 條件 |
|---|---|
| **免費 API（Web Service 使用）** | 非商業使用免費；官方文件 FAQ 原文："Non-commercial use of this web service is free; please see our commercial plans or contact us if you would like to use this service commercially." 商業使用 Web Service 須看商業方案或聯絡 MetaBrainz Foundation。 |
| **免費資料授權** | 核心資料 CC0：任何人可下載、任意使用，**包括商業用途**，無需署名、無需許可。補充資料 CC BY-NC-SA 3.0：僅限非商業使用。 |
| **商業使用條件** | 兩條線須分開看：(a) 若只用 **CC0 核心資料**（如 MBID、藝人名、aliases、url-rels），商業使用本身不受授權限制；(b) 若要**商業使用 Web Service 本身**（即商業產品即時／定期呼叫 `musicbrainz.org/ws/2`），官方要求走商業方案／聯絡基金會；(c) 若要商業使用**補充資料或 Live Data Feed**，須另行取得商業授權。CHASING 目前為非商業個人專案，屬免費範圍；若日後變現，須在變現前向 MetaBrainz Foundation 確認 (b) 項。 |

來源：同 1.2 官方文件鏡像；同 1.5 授權來源。

### 1.7 本輪直接呼叫官方 API 驗證 IVE 團體 MBID

- **呼叫**：`GET https://musicbrainz.org/ws/2/artist/b2f2216a-d7a9-4ce0-8b8f-f494d9a8c196?fmt=json`（本輪第 1 次嘗試即成功，無需第 2 次）
- **結果**：成功回傳 JSON，欄位與 MBID 一致：
- `id` = `b2f2216a-d7a9-4ce0-8b8f-f494d9a8c196`
- `name` = `IVE`，`sort-name` = `IVE`，`type` = `Group`，`country` = `KR`
- `disambiguation` = "South Korean girl group"
- `life-span.begin` = `2021-11-01`，`ended` = false
- `begin-area` = Seoul，`area` = South Korea，`isnis` = `0000000506068898`
- **結論**：上一輪「一次直接呼叫失敗疑似限流」**本輪未能重現**；IVE 團體 MBID `b2f2216a-d7a9-4ce0-8b8f-f494d9a8c196` 回應正常。上一輪失敗原因（限流／瞬時問題）本輪無法判定，記為未確認，不推測。

來源：https://musicbrainz.org/ws/2/artist/b2f2216a-d7a9-4ce0-8b8f-f494d9a8c196?fmt=json （2026-12-03 直接呼叫）

---

## 二、IVE 全部六名成員的 Wikidata QID（逐一對照）

### 2.1 核查方法

- 以 `wbgetentities` 一次取回六名成員的 labels（en／ko／zh）、descriptions 與 claims（P31、P463 member of、P569 出生日期、P434 MusicBrainz artist ID、P27 國籍），並與 RES-002 的成員 MBID 逐一交叉對照。
- 以 `wbsearchentities`（英文名、limit 3–5）逐一搜尋，檢驗名字搜尋是否能直接命中正確 Q 號。
- 以 `wbgetentities` 取團體 Q109375061 的 P527（has part）成員清單，對照六名成員 Q 號是否一致。
- 核查呼叫：`https://www.wikidata.org/w/api.php?action=wbgetentities&ids=Q55694622|Q109420011|Q109571132|Q56476186|Q109420139|Q109572155&props=labels|descriptions|claims&languages=en|ko|zh&format=json`；`https://www.wikidata.org/w/api.php?action=wbgetentities&ids=Q109375061&props=claims&format=json`；`wbsearchentities` 各成員英文名。

### 2.2 成員 QID 對照表

| 成員 | QID | 英文 label | 韓文 label | 中文 label | 出生日期（P569） | member of（P463） | MusicBrainz ID（P434）與 RES-002 對照 |
|---|---|---|---|---|---|---|---|
| ANYUJIN 安俞真 | **Q55694622** | An Yu-jin | 안유진 | 安俞真 | 2003-09-01 | Q109375061（IVE）、Q56402353 | `d66ad998-f9a5-4a41-a16a-85f14370bf6d` ✔ 一致 |
| GAEUL 秋天（金秋天） | **Q109420011** | Gaeul | 가을 | Gaeul | 2002-09-24 | Q109375061（IVE） | `eda711be-0f0f-4573-8af0-8f1458c92efe` ✔ 一致 |
| REI 直井怜 | **Q109571132** | Rei | 나오이 레이 | Rei | 2004-02-03 | Q109375061（IVE） | `68c84656-b9c8-4e10-985e-e02e26da7f01` ✔ 一致 |
| JANG WONYOUNG 張員瑛 | **Q56476186** | Jang Won-young | 장원영 | 張員瑛 | 2004-08-31 | Q109375061（IVE）、Q56402353 | `0391efc7-0105-4c87-a0ac-4665e1119ba8` ✔ 一致 |
| LIZ 金志垣 | **Q109420139** | Liz | 리즈 | Liz | 2004-11-21 | Q109375061（IVE） | `0cce4ad9-35d3-486e-b325-98b7afc2bce9` ✔ 一致 |
| LEESEO 李賢瑞 | **Q109572155** | Leeseo | 이서 | Leeseo | 2007-02-21 | Q109375061（IVE） | `751ec284-78ff-4913-9ff4-720925feb231` ✔ 一致 |

- 全部六名成員：英文描述均為 "South Korean singer"（GAEUL 另含 rapper；REI 描述為 "Japanese rapper and singer (born 2004)"），P31 均為 Q5（人類），國籍 P27 除 REI 為 Q17（日本）外均為 Q884（韓國）。
- P463 任期起點限定語（P580）：已抽查 REI 與 LIZ，皆為 2021-12-01。
- 安俞真與張員瑛的 P463 另含 Q56402353：RES-003 已記為 IZ*ONE（前團），本輪未再單獨驗證 Q56402353 的 label，僅記錄該 Q 號值本身（本輪未驗 Q56402353 = IZ*ONE）。

### 2.3 團體 P527 成員清單交叉對照

Q109375061 的 P527（has part）共 6 條，依序為：

`Q55694622`、`Q109420011`、`Q109571132`、`Q56476186`、`Q109420139`、`Q109572155`

與 2.2 表六名成員 Q 號**完全一致**，無多無少。另 Q109375061 的 P571（inception）有兩個值（2021-12-01 與 2021-11-02），出道日寫入前須人工判定（RES-003 已記，本輪再驗確認）。

來源：https://www.wikidata.org/w/api.php?action=wbgetentities&ids=Q109375061&props=claims&format=json

### 2.4 名字搜尋（wbsearchentities）檢驗結果

| 搜尋詞 | 前 3 名結果 | 正確 Q 號是否命中 |
|---|---|---|
| An Yu-jin | Q55694622（An Yu-jin）第 1 名 | 第 1 名即正確 |
| Gaeul | Q69508328（Ga-eul，韓文 unisex 名字）第 1 名；Q109420011（Gaeul）第 2 名；Q63226265（Choi Moon-ju）第 3 名 | 第 2 名為正確，首名為同名異物 |
| Rei | Q37270869（Rei，姓氏）、Q41876（Reims，法國城市）、Q158876（Reinickendorf，柏林行政區） | 前 3 名皆非正確成員；"Rei IVE" 搜尋回傳 0 筆。REI 的 Q109571132 僅由 `wbgetentities`＋P527＋P434 驗證，**無法由名字搜尋直接驗證** |
| Jang Won-young | Q56476186（Jang Won-young，歌手）第 1 名；Q12614632（Jang Won-young，同名演員）第 2 名 | 第 1 名正確，但存在同名演員，須以描述／P463 區分 |
| Liz | Q18343247（Liz，女性名字）、Q25114865（Liz，姓氏）、Q111292833（Liz） | 前 3 名皆非正確成員；但加 "IVE" 限定的搜尋 "Liz IVE" 第 1 名即 Q109420139（South Korean singer） |
| Leeseo | Q109572155（Leeseo）第 1 名；Q104636548（Lee Seol）第 2 名 | 第 1 名即正確 |

**結論**：名字搜尋不可靠——REI、LIZ 單名搜尋前 3 名無正確結果，GAEUL 首名為同名名字條目，張員瑛有同名演員。成員識別必須以 Q 號／MBID 為準，不得只取搜尋第 1 筆（與 RES-003 警示一致，本輪實測證實）。

來源：https://www.wikidata.org/w/api.php?action=wbsearchentities&search=<成員英文名>&language=en&type=item&format=json（2026-12-03 直接呼叫）

### 2.5 寫入 CHASING 的建議對照表（本輪已驗）

```
IVE Q109375061 MBID b2f2216a-d7a9-4ce0-8b8f-f494d9a8c196
ANYUJIN 安俞真 Q55694622 MBID d66ad998-f9a5-4a41-a16a-85f14370bf6d DOB 2003-09-01
GAEUL 秋天 Q109420011 MBID eda711be-0f0f-4573-8af0-8f1458c92efe DOB 2002-09-24
REI 直井怜 Q109571132 MBID 68c84656-b9c8-4e10-985e-e02e26da7f01 DOB 2004-02-03
JANG WONYOUNG 張員瑛 Q56476186 MBID 0391efc7-0105-4c87-a0ac-4665e1119ba8 DOB 2004-08-31
LIZ 金志垣 Q109420139 MBID 0cce4ad9-35d3-486e-b325-98b7afc2bce9 DOB 2004-11-21
LEESEO 李賢瑞 Q109572155 MBID 751ec284-78ff-4913-9ff4-720925feb231 DOB 2007-02-21
```

---

## 三、未確認事項（UNVERIFIED 清單）

1. MusicBrainz 官方文件頁 https://musicbrainz.org/doc/MusicBrainz_API 、限流頁 https://musicbrainz.org/doc/MusicBrainz_API#Rate_Limiting 、授權頁 https://musicbrainz.org/doc/About/Data_License 的**正文直接讀取**：本輪與上一輪皆被瀏覽器驗證擋下，未能直讀；相關結論以官方文件全文鏡像（修訂 #78939）及 readthedocs 官方文件鏡像交叉核實，標為者皆有鏡像來源，但嚴格說官方頁正文仍屬未直讀。
2. 上一輪直接呼叫 `musicbrainz.org/ws/2/artist/<MBID>` 失敗的原因：本輪第 1 次嘗試即成功，未能重現，失敗原因無法判定，不推測。
3. 超限回應 HTTP 503（含 Retry-After）的實際回應本體：本輪未觸發限流，未直接驗證；僅引多方實作文件一致說法。
4. REI、LIZ 的 Q 號無法由 `wbsearchentities` 單名搜尋直接驗證（見 2.4）；其 Q 號本身已由 `wbgetentities`＋P527＋P434 三重驗證，結論不受影響。
5. Q56402353 = IZ*ONE：本輪未單獨驗證該 Q 號的 label，僅記錄安俞真與張員瑛 P463 含此 Q 號。
6. MusicBrainz 商標／logo 使用授權：本輪未再查，沿用 RES-002「查不到官方專門頁面」的結論。
