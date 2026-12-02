# RES-003：Wikidata 核查報告

- **核查對象**：Wikidata，https://www.wikidata.org/ ，SPARQL 端點 https://query.wikidata.org/
- **核查日期**：2026-12-03
- **核查方法**：公開網頁搜尋與抓取。未實際執行 SPARQL 查詢、未登入、未測試 API 回應時間；凡未在來源中看到的數字、欄位或狀態，一律寫「查不到／未核實」，不編造。
- **結論**：**建議採用——但限縮範圍：只用 Wikidata 做「藝人身份識別中樞」（Q 號 + 外部 ID 映射），以 `wbgetentities` 定期快照進靜態 JSON；不做行程來源、不做前端即時 SPARQL。**

## 1. 實際功能與架構

**Wikidata 是維基媒體基金會營運的免費、多語言、結構化知識庫，適合做「身份識別中樞」，不適合做「行程資料庫」。**

- 每個實體（人、團體、地點、概念）是一個 **item**，有唯一 **Q 號**（Q + 數字，依建立順序編號），改名也不變，是穩定的錨點。例如 Douglas Adams 是 Q42。
- 資料以 **陳述（statement）＝ 主體—屬性—值** 的三元組儲存；屬性是 **P 號**（如 P31 instance of），值可以是另一個 item，藉此形成知識圖譜。
- 每個 item 另有各語言的 label、description、aliases，以及 qualifiers（限定語，如起止時間）與 references（來源），還有指向各語言維基百科的 sitelinks。
- 最重要的屬性是 **P31（instance of）**；新 item 可由任何人建立，新屬性則須經社群討論同意。
- 技術上是 MediaWiki + Wikibase 擴充套件的 document-oriented 資料庫。

來源：https://information-services.ed.ac.uk/help-consultancy/is-skills/wikimedia/wikidata/getting-started ；https://iu.pressbooks.pub/wikidatascholcomm/chapter/datamodel/ ；https://en.wikipedia.org/wiki/Wikidata

## 2. 最近維護狀態

**活躍，且正在進行查詢服務後端遷移，2026–2027 年端點有變動，須留意。**

- 截至 2026 年 10 月，Wikidata 有 **超過 1.23 億個資料實體**（items、properties、lexemes）。
- 查詢服務 WDQS 原用 Blazegraph（自 2018 年起無人維護），因規模過大，**2025-05-09 已分拆為主圖（main graph）與學術圖（scholarly graph）**；學術圖在 `https://query-scholarly.wikidata.org/`，跨圖查詢須用 SPARQL federation。
- 2026 年 6 月，維基媒體基金會與 Wikimedia Deutschland 選定 **QLever 取代 Blazegraph**，目標 2027-06-30 前把全部查詢流量遷移過去；**v2 端點於 2026-11-23 向社群開放**，v1 端點可用至 2027 年 6 月；官方明確表示 v2 遷移「可能需要修改現有查詢」。
- 官方文件指出 WDQS 過去約每週有一次影響 SLO 的事故，是推動遷移的原因之一。

來源：https://en.wikipedia.org/wiki/Wikidata ；https://www.wikidata.org/wiki/Wikidata:SPARQL_query_service/WDQS_graph_split ；https://www.wikidata.org/wiki/Wikidata:SPARQL_query_service/WDQS_backend_update/Backend_Replacement

## 3. License 及資料使用條款

**結構化資料為 CC0，可商用、無需署名；但圖片與非結構化文字不在 CC0 內。**

- Wikidata 結構化資料（main、Property、Lexeme、EntitySchema 命名空間）以 **Creative Commons CC0 1.0 Universal（公眾領域獻納）** 發布：「可為任何目的複製、修改、散布與使用，包括商業用途，無需取得許可」。
- **法律上無需署名**，但官方最佳實務是希望使用者註明「Powered by Wikidata / Source: Wikidata」等，並提供回報資料問題的管道（如 Mismatch Finder）。
- **不屬於 CC0 的部分**：Wikimedia Commons 的圖片／媒體（各有自己的授權，常為 CC BY / CC BY-SA）、其他命名空間的文字（CC BY-SA 4.0）、以及 Wikidata 指向的外部頁面內容。
- CC0 沒有 copyleft，下游可自訂授權；但注意：把 Wikidata 資料再匯入其他有授權限制的專案時，仍須自行判斷來源合法性。

來源：https://www.wikidata.org/wiki/Wikidata:Data_access/zu ；https://en.wikipedia.org/wiki/Wikidata

## 4. API

**讀取免費、無需 API key／登入，但必須帶描述性 User-Agent；SPARQL 有硬性 60 秒超時與並行／錯誤率上限。**

### Wikibase API（Action API）
- 端點：`https://wikidata.org/w/api.php`
- 常用 action：`wbgetentities`（取多個實體，**每次最多 50 個 id**，參數 `props=labels|descriptions|aliases|claims|sitelinks`）、`wbsearchentities`（按名稱搜尋 Q 號，但排序不保證把最知名的放第一）、`wbgetclaims`（取單一屬性）。
- 讀取免費、無需認證；寫入才需 token／登入。官方與第三方文件一致要求：**必須送描述性 User-Agent（含聯絡方式），否則可能被 403／429 封鎖**；批次流量建議加 `maxlag=5`、每次請求間隔 0.5–1 秒、遵守 429 的 `Retry-After`。

### SPARQL 查詢服務（WDQS）
- 端點（v1 主圖）：`https://query.wikidata.org/sparql`（GET 或 POST，`format=json` 或 `Accept: application/sparql-results+json`）；學術圖：`https://query-scholarly.wikidata.org/sparql`；v2（QLever）：`https://query-next.wikidata.org/sparql`。
- **硬性限制（官方 User Manual）**：單次查詢上限 **60 秒**；每位客戶（User-Agent + IP）每 60 秒最多 60 秒處理時間；每分鐘最多 **30 次錯誤查詢**；**同時最多 5 個並行查詢**；超限回 **HTTP 429**，忽略 429 繼續請求可能被暫時封禁。限制「可能隨資源與使用模式而變」。
- 費用：**查不到收費方案，公開端點免費**；但 SLO 只有約 95%（此數字來自第三方 skill 文件，非官方頁面，僅供參考），不適合做即時關鍵路徑。

### 與 CHASING 有關的屬性編號（已核實）
| 用途 | 屬性 |
|---|---|
| instance of | P31 |
| member of（成員屬於某團） | P463 |
| has part(s)（團體包含成員） | P527 |
| part of | P361 |
| official website（官方網站） | P856 |
| MusicBrainz artist ID | P434 |
| Spotify artist ID | P1902 |
| Instagram username | P2003 |
| X／Twitter username | P2002 |
| Facebook ID | P2013 |
| YouTube channel ID | P2397 |
| record label | P264 |
| inception（成立／出道時間） | P571 |
| start time／end time（成員任期限定語） | P580／P582 |

來源：https://www.mediawiki.org/wiki/Wikidata_query_service/User_Manual ；https://www.mediawiki.org/wiki/Wikibase/API ；https://www.wikidata.org/wiki/Wikidata:WikiProject_Music

## 5. K-pop 資料覆蓋與準確性（以 IVE 為例）

**IVE 與 6 名成員在 Wikidata 上確實存在，韓文標籤齊全，外部 ID 豐富；但本次抓取的頁面文字抽取把屬性標籤剝落，個別 ID 值未能逐一對照，須以 `wbgetentities` 再驗一次。**

已實際查到的結果：

- **IVE（團體）**：**Q109375061**，英文 label「Ive」，描述「South Korean girl group」，別名 IVE；韓文標籤 **아이브**。頁面顯示出道 2021-12-01、成員 6 人（woman）、多筆外部 ID（其中出現數字 106287、161 等，但因頁面抽取未帶屬性名，**無法確認各屬於哪個 ID 系統**）。
  - 來源：https://www.wikidata.org/wiki/Q109375061
- **安俞真**：**Q55694622**，英文「An Yu-jin」，描述「South Korean singer」，別名 Yujin；韓文 **안유진**、繁體中文 **安兪真**；生日 **2003-09-01**；member of 顯示 Ive（2021–）與 Iz*One（2018–2021）；身高 173 cm。
  - 來源：https://www.wikidata.org/wiki/Q55694622
- **MusicBrainz ID（交叉核實）**：
  - 安俞真：`d66ad998-f9a5-4a41-a16a-85f14370bf6d`（Commons Authority file 明確列出）。
  - IVE：Commons Authority file 列出 **兩個** MusicBrainz artist ID：`b2f2216a-d7a9-4ce0-8b8f-f494d9a8c196` 與 `985ff2f8-d9b8-4b3f-978c-6aa6d227e4af`，另有 ISNI `0000000506068898`。**兩個 MBID 並存是異常訊號**（可能一為團體、一為誤建／重複），在寫入 CHASING 前必須用 `wbgetentities` 取 P434 的 rank／reference 再判定，不可直接二選一。
  - 來源：https://commons.wikimedia.org/wiki/Category:Ive ；https://commons.wikimedia.org/wiki/Category:An_Yu-jin
- **成員關係**：WikiProject Music 明確規定成員用 P463、團體側用 P527；第三方 K-pop 資料流程亦證實「成員是透過 Wikidata P527 讀取，成員與 Wikidata 的對應是靠 MusicBrainz ID（P434），不是靠名字比對」。
  - 來源：https://api.kuromi.foo/
- **準確性警示**：本次抓取的 IVE 頁面文字中，大量陳述顯示 **0 references**（無來源標註），安俞真頁面亦有不少 0 references 的陳述。也就是說：身份類事實（出道日、成員、生日）大致正確且與維基百科一致，但**不能假設每條陳述都有來源**，寫入 CHASING 前應只取有 reference 或與官方來源一致的欄位。
- **未核實**：IVE 的 Spotify artist ID、Instagram／X 帳號在 Wikidata 上的具體值，本次頁面抽取因標籤剝落而**查不到**；只確認了這些屬性編號存在（P1902／P2003／P2002），未確認 IVE 條目是否已填。亦未核實全體 K-pop 團體的覆蓋率數字，**查不到就寫查不到**，不估算。

### 補充：本輪研究員以 `wbgetentities` 直接驗證（2026-12-03）

- Q109375061 的 P434 有兩條陳述：
  - `b2f2216a-d7a9-4ce0-8b8f-f494d9a8c196`（rank normal，無限定語）——**IVE 團體本身的 MBID**，與 RES-002 的 MusicBrainz 實查結果一致。
  - `985ff2f8-d9b8-4b3f-978c-6aa6d227e4af`，限定語 P1810 為「REI & LIZ …」——**這是 REI 與 LIZ 兩人小分隊／合唱名義的 MBID，不是團體的**。所謂「兩個 MBID 並存」不是重複或誤建，而是 Wikidata 把小分隊 MBID 也掛在團體條目下所致。寫入 CHASING 時只取無限定語（或 rank 為 preferred）的第一條；小分隊 MBID 不可當作成員或團體 ID。
- Q109375061 的 P527 成員共 6 條：Q55694622（安俞真）、Q109420011、Q109571132、Q56476186、Q109420139、Q109572155，與 6 名成員吻合；P2002（X）有三條，rank 為 preferred 的是 `IVEstarship`（另兩條為 `IVE_twt`、`IVEstarship_jp`）；P571 inception 有兩個值（2021-12-01 與 2021-11-02），出道日欄位寫入前須人工判定，不可直接取第一筆。
- 來源：https://www.wikidata.org/w/api.php?action=wbgetentities&ids=Q109375061&props=claims&format=json （2026-12-03 直接呼叫）

## 6. 與 CHASING 現有架構的相容性

**相容，但只能做「離線快照／定期同步」，不能做「前端即時查 SPARQL」。**

- **離線快照可行**：官方提供每週產生的 **JSON dumps**（全部實體，單一 JSON 陣列，每行一個實體），位置 `https://dumps.wikimedia.org/wikidatawiki/entities/`；另有 **24 小時增量 dumps**（`https://dumps.wikimedia.org/other/incr/wikidatawiki/`）。JSON／RDF dumps 被列為 stable interface，XML 不是。
  - 但完整 JSON dump 非常大（官方舉例 2024-01-01 版約 **130.53 GiB**），**不適合在 GitHub Actions 每次下載全量**。正確做法是：只對 CHASING 的少數實體（目前 IVE + 6 成員 = 7 個 Q 號）用 `wbgetentities` 抓取，或用 WDSub 等工具從 dump 切子集。
  - 來源：https://www.wikidata.org/wiki/Wikidata:Database_download/en
- **GitHub Actions 跑 SPARQL／Wikibase API 可行**：讀取免費、無 key，只要在 workflow 固定 `User-Agent`（註明 CHASING + 聯絡方式）、單次查詢控制在 60 秒內、並行 ≤5、遇 429 遵守 `Retry-After` 退避、把結果寫成 repo 內的靜態 JSON（如 `data/artists.json`）並快取，失敗時保留上一次快照不讓網站掛掉。建議頻率：**每週或每月一次**已足夠（身份 ID 幾乎不變），不需要每小時。
- **不建議**：瀏覽器端每次載入都即時打 `query.wikidata.org/sparql`（受 60 秒超時、5 並行、95% SLO 與 2026–2027 遷移影響，且靜態站無後端可做重試／快取）；亦不建議把 Wikidata 當作行程來源——Wikidata 是二手的、無即時行程的知識庫，演唱會／簽售日期不在其設計範圍內，CHASING 的行程仍須以 Berriz／官方公告為準。

## 7. 可直接採用、參考或不建議使用的部分

| 項目 | 建議 |
|---|---|
| **直接採用** | 以 **Q 號為藝人／團體的主鍵**：IVE `Q109375061`、安俞真 `Q55694622`；其餘成員的 Q 號用 `wbgetentities`／P527 一次取回後寫入快照（本輪已驗出 6 個 P527 值，見第 5 點補充）。 |
| **直接採用** | 以 **P434（MusicBrainz）、P1902（Spotify）、P856（官網）、P2002／P2003／P2013／P2397（社群）** 做外部 ID 映射表，存成靜態 JSON，供 Radar／How to Meet／Spots 共用。 |
| **參考** | 以 **P463／P527 + P580／P582** 表達成員關係與任期（含 Iz*One 等前團），用於「成員篩選／前團」功能；但要保留 CHASING 自己的 `member_of` 欄位，不要完全依賴 Wikidata 的 rank。 |
| **參考** | 多語言 label（韓文 아이브／안유진、繁中安兪真）做顯示與搜尋別名。 |
| **不建議使用** | 用 Wikidata 做行程、場館、票務、截止時間等動態資料（無此類即時屬性，且為二手資料）。 |
| **不建議使用** | 直接在前端即時查詢 WDQS，或在 Actions 每次全量下載 dump。 |
| **不建議使用** | 未經 `wbgetentities` 驗證就寫入 IVE 的兩個 MusicBrainz ID（已於第 5 點補充驗證：正確團體 MBID 為 `b2f2216a-…`，另一組為 REI & LIZ 小分隊）。 |
| **不建議使用** | 直接 hotlink Wikidata／Commons 的圖片而不看授權（圖片不在 CC0 內，見第 3 點）。 |

## 8. 安全、法律及維護風險

- **社群編輯／破壞風險**：任何人可編輯，文獻證實 Wikidata 長期受破壞影響，研究指出 2015 年 2,400 萬次人工修訂中有逾 10 萬次破壞，且 58% 破壞在文字部分、其餘在結構化三元組；亦有研究指出破壞偵測模型對匿名／新用戶有偏誤。對 CHASING 的實質影響是：**快照必須 pin 住版本（記錄 revision id／抓取日期），並只取有 reference 或與官方一致的欄位**，不要無條件信任最新值。
  - 來源：https://groups.uni-paderborn.de/fg-engels/publications_pdfs/Konferenzbeitraege/heindorf2016_CIKM.pdf
- **查詢服務不穩定／遷移風險**：WDQS 過去約每週一次 SLO 事故；2025-05-09 圖分拆、2026–2027 QLever 遷移、v1 端點 2027 年 6 月到期，v2 端點與查詢語法可能須修改。**對策：CHASING 只依賴 `wbgetentities`（相對穩定）+ 靜態快照，不依賴 SPARQL 做關鍵路徑。**
- **法律風險低**：結構化資料 CC0，可商用、無需署名；風險主要在誤把 Commons 圖片當 CC0 用，以及把未經核實的陳述當作事實展示。建議頁面加「Source: Wikidata（CC0），抓取日期」與回報連結。
- **無個資／隱私高風險**：藝人公開身份資料為主；但生日、身高等欄位仍應只展示已公開且有來源者。

## 9. 是否存在更好的替代方案

**沒有單一替代品能完全取代 Wikidata 做「跨平台身份中樞」，但各有專長，應組合使用：**

- **MusicBrainz**：音樂身份的權威來源，artist ID（MBID）穩定、CC0 核心資料、免費 API（限速約 1 req/s）；缺點是無社群帳號／官網的完整映射，須再接 Wikidata 補齊。最適合作為 CHASING 的第二主鍵，與 Q 號並存。
- **Spotify／Apple Music API**：有官方藝人 ID 與作品目錄，但需認證、有配額，且不是開放身份中樞，不適合作為主鍵。
- **ISNI／VIAF**：圖書館權威檔，穩定但 K-pop 覆蓋與即時性較弱，僅作補充。
- **K-pop 專用第三方 API（如 api.kuromi.foo）**：已把 MusicBrainz + Wikidata 接在一起，開箱即用，但為個人／第三方服務，**未核實其維護狀態與 SLA，不建議作為唯一依賴**，可作對照參考。
  - 來源：https://api.kuromi.foo/
- **自建對照表**：CHASING 只有 IVE + 6 成員，規模極小，最務實的做法是 **Wikidata Q 號 + MBID／Spotify ID 的手動核實對照表（7 行）+ 定期 `wbgetentities` 校驗**，而非引入重型中樞。

## 總評

**建議採用——但限縮範圍：只用 Wikidata 做「藝人身份識別中樞」（Q 號 + P434／P1902／P856／P2002／P2003／P2397 等外部 ID 映射），以 `wbgetentities` 定期快照進靜態 JSON；不做行程來源、不做前端即時 SPARQL。** 理由：CC0 可商用免署名、IVE 與成員覆蓋已實際查到、API 免費且 Actions 可跑；風險（社群破壞、WDQS 不穩定與遷移）可透過 pin 版本、只取有來源欄位、快照 fallback 完全規避。下一步須先以 `wbgetentities` 驗證其餘成員 Q 號、Spotify／社群帳號值，再寫入對照表（本輪已驗出 IVE 的 P434 雙值真相與 6 個 P527 成員 Q 號，見第 5 點補充）。
