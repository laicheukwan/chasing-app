# RES-002：MusicBrainz 核查報告

- **核查對象**：MusicBrainz，API 文件 https://musicbrainz.org/doc/MusicBrainz_API ，官網 https://musicbrainz.org/
- **核查日期**：2026-12-03（實查 API 回應的抓取時間戳為 2026-12-02 18:53 UTC）
- **結論**：**建議採用——但僅限「MBID 做藝人身份識別與外部 ID 映射」這個窄範圍。**

## 1. 實際功能與架構

MusicBrainz 是由非營利 MetaBrainz Foundation 營運的開放式音樂百科／結構化音樂元數據庫，只存元數據、不存音訊。它以 PostgreSQL 為底層，核心實體包括 Artist（藝人）、Release Group（發行組）、Release（發行）、Recording（錄音）、Work（作品）、Label（廠牌）、Area、Place、Event、Series、URL 等，實體之間以關係（relationship）連結。**MBID（MusicBrainz Identifier）是每個實體的穩定 UUID**，是開放音樂生態的事實標準跨服務識別鍵，可用來串接 Cover Art Archive、ListenBrainz、AcoustID、Wikidata 等。

- 規模（維基百科引官方統計，2026 年 11 月）：逾 300 萬藝人、590 萬發行、4,080 萬錄音。

來源：https://musicbrainz.org/ ；https://en.wikipedia.org/wiki/MusicBrainz

## 2. 最近維護狀態

**活躍維護中。** 2026 年內多次發版，最近一次伺服器更新為 2026-09-21（git tag `v-2026-09-21.0`），此前有 2026-07-30、2026-04-27、2026-02-12、2026-01-19 等版本；2026 年 5 月 11 日做了 schema 31 升級（PostgreSQL 升至 v18、Perl 5.42、Node.js 24、Redis 改 Valkey）；2026 年 11 月 30 日公告搜尋服務 Solr 由 9 升 10。另有 Docker 鏡像同步發版。

來源：https://blog.metabrainz.org/2026/09/21/musicbrainz-server-update-2026-09-21/ ；https://blog.metabrainz.org/category/development/search-server/

## 3. License 及資料使用條款

**核心數據 CC0（實質公有領域），可商用、無需署名；補充數據 CC BY-NC-SA 3.0，僅限非商業使用、需署名且衍生作品同樣授權。**

- **核心數據**（藝人、發行、錄音等目錄資訊）：CC0，可任意下載使用，包括商業用途。
- **補充數據**（使用者註解、標籤、評分、編輯歷史、搜尋索引等）：CC BY-NC-SA 3.0，非商業使用，需註明 MusicBrainz，衍生作品須同授權。
- **Live Data Feed 複製封包**：因混合兩類數據，整體按 CC BY-NC-SA 3.0 計；非商業用戶可免費取得 token，商業用戶須聯絡基金會／支持基金會。
- **伺服器軟體**：GPL v2；客戶端程式庫 libmusicbrainz：LGPL 2.1。
- **商標：查不到。** 本次未找到 MusicBrainz 官方專門的商標／logo 使用授權頁面；如要在網站上展示 MusicBrainz logo 或名稱，須另行向 MetaBrainz Foundation 確認，不可假設可自由使用。
- **商業使用 Web Service 本身**：官方說法為「非商業使用免費；商業使用須聯絡／加入支持者計劃」，但 CHASING 目前為非商業個人專案，屬免費範圍；若日後變現，須重新評估。

來源：https://musicbrainz-docs-development.readthedocs.io/en/latest/miscellaneous/about.html ；https://en.wikipedia.org/wiki/MusicBrainz ；https://metabrainz.org/supporters/account-type

## 4. API

**Web Service v2，REST，免費、免 API key、免註冊即可讀取；但限流很嚴——平均每 IP 每秒 1 次請求，必須帶有意義的 User-Agent，超限回 503 或封 IP。無付費提速額度（只有向基金會捐助／支持者計劃，無官方「買更多 QPS」的定價）。**

- **Base URL：** `https://musicbrainz.org/ws/2/`
- **三種請求模式：** Lookup（`/ws/2/<entity>/<mbid>`）、Browse（`/ws/2/<entity>?<linked-entity>=<mbid>`，如 `/ws/2/release-group?artist=<mbid>`）、Search（`/ws/2/<entity>?query=<Lucene 語法>&fmt=json`）。
- **回傳格式：** 預設 XML，加 `?fmt=json` 或 `Accept: application/json` 得 JSON。
- **主要實體：** area、artist、event、genre、instrument、label、place、recording、release、release-group、series、work、url；亦可按 ISRC／ISWC／barcode 查。
- **常用欄位（藝人，實查回應）：** `id`（MBID）、`name`、`sort-name`、`type`（Person／Group 等）、`type-id`、`gender`、`country`、`area`、`begin-area`、`life-span`（begin／end／ended）、`aliases`（含 locale，如 `ko_KR`）、`tags`（含 count）、`disambiguation`、`isnis`／`ipis`；加 `inc=` 可一次帶回關聯數據，如 `inc=artist-rels+url-rels+aliases+tags+genres+release-groups`。分頁：`limit` 預設 25、上限 100，`offset` 從 0 起；搜尋回傳 `score`（0–100）與 `count`。
- **費用：** 讀取免費，無 API key；寫入（提交標籤／評分／ISRC／barcode）與用戶專屬數據須 OAuth（部分舊 Digest 認證據稱 2027 年 8 月移除——此為二手來源說法，未在官方頁面直接核實）。
- **限流：** 平均 1 req／秒／IP，超限回 HTTP 503（含 Retry-After），持續超限可封 IP；無 User-Agent 或通用 User-Agent 可被 403／503 拒絕。User-Agent 格式：`AppName/Version (聯絡 email 或網址）`，例 `CHASING/1.0 (聯絡方式）`。
- **認證／付費額度：查不到官方付費提速方案。** MetaBrainz 支持者分級為捐助性質（非營利 $0 起、Stealth Start-Up $0 起、Bronze $100／月起、Silver $600／月起、Gold $1,250／月起、Unicorn $2,000／月起），未見「付費即提高 API 限流」的公開條款；不要假設捐款能換 QPS。

來源：https://musicbrainz.org/doc/MusicBrainz_API （本次文字抓取被瀏覽器驗證擋下，僅確認網址存在）；實查 API 回應 https://musicbrainz.org/ws/2/artist?query=IVE&fmt=json ；https://metabrainz.org/supporters/account-type

## 5. K-pop 資料覆蓋與準確性（以 IVE 實查）

**覆蓋良好，IVE 團體與 6 名成員均可查到，且含韓文名與外部連結；但須注意同名歧義與個別欄位小瑕疵，搜尋不可只取第一筆。**

實查方法與結果（直接呼叫官方 API，2026-12-02 18:53 UTC 回應）：

- **搜尋 IVE：** `GET /ws/2/artist?query=IVE&fmt=json` 回傳 `count: 21231`，第一筆 score 100 即正確目標：`IVE`，type Group，country KR，begin-area Seoul，disambiguation "South Korean girl group"，life-span begin `2021-11-01`，alias 韓文 `아이브`（locale `ko_KR`、primary），tags：`k-pop`、`girl group`、`4th gen k-pop`。但同名干擾極多（德國男 rapper IVE score 90、英國 new wave 樂隊 Ive 等），**必須用 MBID 而非名字做識別**。
  - IVE 團體 MBID：**`b2f2216a-d7a9-4ce0-8b8f-f494d9a8c196`**
- **成員關係：** `GET /ws/2/artist/b2f2216a-d7a9-4ce0-8b8f-f494d9a8c196?inc=artist-rels+url-rels+aliases+tags&fmt=json`，`relations` 中 `type: member of band`（direction backward）完整列出 6 人，各有 MBID 與入團日期（2021-11-02 至 2021-11-07）：
  - 安俞真 안유진 `d66ad998-f9a5-4a41-a16a-85f14370bf6d`（disambiguation "IVE, IZ*ONE"，target-credit ANYUJIN）
  - GAEUL 가을 `eda711be-0f0f-4573-8af0-8f1458c92efe`
  - 張員瑛 장원영 `0391efc7-0105-4c87-a0ac-4665e1119ba8`
  - LIZ 리즈 `0cce4ad9-35d3-486e-b325-98b7afc2bce9`
  - REI `68c84656-b9c8-4e10-985e-e02e26da7f01`（**注意：其 name 欄位為日文片假名「レイ」而非韓文 레이**，屬資料小瑕疵）
  - LEESEO 이서 `751ec284-78ff-4913-9ff4-720925feb231`
- **安俞真單獨搜尋：** `query=An Yu-jin` 第一筆 score 100：name `안유진`，sort-name `An, Yu-jin`，female，KR，出生 `2003-09-01`，aliases 含 `Yujin`（en）、`유진`（ko）、`ANYUJIN`、`ユジン`（ja）；但同名／近似結果亦多（count 6571），須以 MBID 為準。
- **發行覆蓋：** `GET /ws/2/release-group?artist=<IVE MBID>&fmt=json` 回傳 `release-group-count: 53`，含 `I'VE IVE`（Album，2023-04-10）、`REVIVE+`（Album，2026-02-23）、`I'VE MINE`（EP，2023-10-13）、`IVE SWITCH`（EP，2024-04-29）等，顯示新專輯有持續收錄。
- **外部 ID 映射價值高：** IVE 的 `url-rels` 一次給出 Spotify（`open.spotify.com/artist/6RHTUrRF63xao58xh9FXYJ`）、Apple Music（artist 1594159996）、YouTube 頻道（`UC-Fnix71vRP64WXeo0ikd0Q`）、Wikidata（`Q109375061`）、Discogs、Melon（artistId 3055146）、Genie、VIBE、Bugs、Flo、X／IG／微博、Daum Cafe 等，是現成的跨平台 ID 橋樑。
- **準確性限制：** 社群編輯數據，K-pop 大團覆蓋好，但小眾／新出道藝人、韓文別名完整度、成員變動時效無法保證；`life-span.begin` 為 2021-11-01（出道前公布期），與正式出道日 2021-12-01 不同，不可直接當出道日用；REI 的片假名問題顯示非韓文母語編輯可能引入錯誤。**CHASING 仍須以 Berriz／官方公告為行程事實來源，MusicBrainz 只做身份識別，不做行程事實來源。**
- **不覆蓋：** 無演唱會／見面會行程、售票、場館、簽售資訊（雖有 Event 實體，但屬歷史演出紀錄性質，非即時行程表），不能替代 CHASING 現有行程抓取。

來源：https://musicbrainz.org/ws/2/artist?query=IVE&fmt=json ；https://musicbrainz.org/ws/2/artist/b2f2216a-d7a9-4ce0-8b8f-f494d9a8c196?inc=artist-rels+url-rels+aliases+tags&fmt=json

## 6. 與 CHASING 現有架構的相容性

**相容，且適合離線快照／定期同步；但不適合前端即時呼叫或高頻同步。**

- **可離線快照：** 官方提供完整數據 dump（`mbdump.tar.bz2` 等），可載入本地 PostgreSQL；另有 Live Data Feed 複製封包可增量同步。CHASING 只需 IVE 相關極小子集，**務實做法是在 GitHub Actions 抓取流程中每月／每季拉一次 IVE＋6 成員的 lookup 結果存成 JSON 快照進倉庫**，而非全庫 dump（全庫核心 dump 約數 GB 級，2024 年 12 月時 `mbdump.tar.bz2` 約 5.5GB——為二手來源數字，僅供量級參考；對 CHASING 完全沒必要）。
- **限流配合度：** CHASING 只需約 7 個藝人實體（1 團＋6 人），即使每週同步一次也遠低於 1 req／秒上限；但必須在 Actions 腳本中加節流（每次請求間隔 ≥1 秒）與 `User-Agent: CHASING/...（聯絡方式）`，並將結果快取／提交為靜態 JSON，**絕不可讓瀏覽器端每個訪客直接打 musicbrainz.org**（會共享 IP 限流、暴露無 User-Agent 請求、且 GitHub Pages 靜態站無法設請求頭）。
- **數據模型對接：** MBID 為 UUID 字串，可直接作為 CHASING 藝人表的 `musicbrainz_id` 欄位；`artist-rels` 的 `member of band` 關係可直接對應團體—成員模型；`url-rels` 可一次補齊 Spotify／Apple Music／YouTube／Wikidata／Melon 等外部連結，供 Radar、How to Meet、Spots 共用。

來源：https://musicbrainz.org/doc/MusicBrainz_Database/Download

## 7. 可直接採用、參考或不建議使用的部分

- **可直接採用：MBID 做藝人身份識別與外部 ID 映射。** 建議在 CHASING 資料模型中為每位藝人存 `mbid`（IVE `b2f2216a-d7a9-4ce0-8b8f-f494d9a8c196`、安俞真 `d66ad998-f9a5-4a41-a16a-85f14370bf6d` 等 6 人 MBID 見第 5 點），並存一份 `url-rels` 映射表（Spotify／Apple Music／YouTube／Wikidata／Melon）。一次性人工核對 MBID 後寫死進 curated 數據，之後僅定期複核。
- **可參考：** `aliases`（多語別名：아이브／안유진／유진 等）用於搜尋與顯示；`tags`（k-pop、girl group）做粗分類；`release-group` 瀏覽用於專輯／作品年表參考（非行程）。
- **不建議使用：** (a) 以 MusicBrainz 做行程／演出／簽售事實來源——無即時行程數據；(b) 以名字字串搜尋做即時匹配——同名歧義嚴重（IVE 一詞 21,231 筆）；(c) 前端即時呼叫 API；(d) 依賴 `tags`／社群標籤做精確分類（屬投票式眾包數據）；(e) 直接採用 `life-span.begin` 當出道日；(f) 匯入補充數據（tags／ratings／annotations）進商業用途（CC BY-NC-SA 限制）。

## 8. 安全、法律及維護風險

- **法律：** 核心數據 CC0 可商用，但補充數據 CC BY-NC-SA 3.0 不可商用；CHASING 若只存 MBID、藝人名、aliases、url-rels 等核心數據，風險低。**若日後變現（廣告／付費功能），Web Service 的「商業使用須支持者計劃」條款可能適用**，須在變現前向 MetaBrainz Foundation 確認；商標／logo 使用授權本次查不到，勿自行使用其 logo。
- **合規操作風險：** 限流 1 req／秒是硬性規則，Actions 腳本若無節流或併發請求，可能導致 GitHub Actions 出口 IP 被 503／封鎖，影響後續抓取；必須加節流、重試退避與快取。
- **數據品質風險：** 社群編輯、無官方審核背書；K-pop 大團較穩，但成員變動、韓文名、REI 片假名類小錯可能存在；MBID 本身穩定（不會重用／更改），但藝人合併／拆分編輯可能導致 MBID 變更，須定期複核（建議每季一次）。
- **維護／依賴風險：** 專案活躍（2026 年多次發版），單一非營利基金會營運，依賴捐款；無 SLA、無付費提速 SLA；服務中斷時 CHASING 若已快照則不受影響——這正是應做離線快照而非即時依賴的原因。另注意：中國大陸訪問 `musicbrainz.org` 的穩定性本次未測試，Actions 在 GitHub 雲端執行不受此限，但若日後改為國內伺服器抓取須另測。
- **安全：** API 為公開唯讀數據，無需帳號／金鑰，無憑證外洩面；寫入才需 OAuth，CHASING 不需要寫入，不建議申請。抓取時勿將任何內部 token 放入 User-Agent 以外的欄位。

## 9. 是否存在更好的替代方案（簡述）

- **Wikidata（QID）：** 與 MusicBrainz 互補而非替代。IVE 的 Wikidata 為 `Q109375061`（已見於 MB 的 url-rels），覆蓋人物生平、成員、獎項等多語結構化事實，CC0，SPARQL 可查；但音樂發行／錄音粒度不如 MB，K-pop 成員關係亦不如 MB 的 `member of band` 直接。**建議 MBID 為主、Wikidata QID 為輔，兩者並存。**
- **Spotify Web API：** 有藝人 ID、熱度、粉絲數、圖片，適合補充展示；但須 OAuth／Client Credentials，2024 年 11 月起新註冊應用被移除 audio-features、recommendations、related-artists 等端點，且 2026 年初起新開發者應用據稱須 Premium 訂閱（此為二手來源說法，未在 Spotify 官方頁直接核實）；另有商業條款與限流，免費額度不如 MB 單純。**可作補充，不作身份主鍵。**
- **Apple Music API：** 須付費 Apple Developer 帳號＋簽名 JWT，門檻高；iTunes Search API 免 key、可取封面與 30 秒試聽，但為未公開文件化的端點、且會封鎖數據中心 IP。**只適合補封面／試聽，不作身份識別。**
- **Discogs：** 發行數據豐富，但須 token、商業使用受限，且 K-pop 團體／成員關係不如 MB 結構化。**不建議為主。**
- **結論：就「藝人身份識別＋外部 ID 映射」這個需求而言，MusicBrainz 仍是最佳選擇**，無更好替代；其他方案皆為補充。

## 總評

**建議採用——但僅限「MBID 做藝人身份識別與外部 ID 映射」這個窄範圍。** 理由：專案活躍維護、核心數據 CC0 可商用且免費免 key、IVE 團體與 6 名成員已實查可得且含韓文別名與 Spotify／Apple Music／YouTube／Wikidata／Melon 等現成外部連結、離線快照與 CHASING 的靜態站＋GitHub Actions 架構完全相容。限制須遵守：只存快照不即時呼叫、Actions 加 1 req／秒節流與正確 User-Agent、MBID 人工核對後寫死、行程事實仍以 Berriz／官方公告為準、變現前重審商業條款。

**未核實／查不到的部分（誠實說明）：** (1) 官方 API 文件頁正文因瀏覽器驗證未能直接讀取，API 細節以實查回應＋文件鏡像＋多方二手整理交叉確認；(2) MusicBrainz 商標／logo 使用授權無公開頁面可查；(3) 無官方付費提速方案可查；(4) 中國大陸訪問 musicbrainz.org 的穩定性未測試。
