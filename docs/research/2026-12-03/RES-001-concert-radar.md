# RES-001：Concert Radar 核查報告

- **核查對象**：Concert Radar — https://github.com/tommmmac/concert-radar
- **核查日期**：2026-12-03（頁面抓取時間為 2026-12-02 18:53–18:54 UTC）
- **結論**：**參考，不建議採用**——抄它的 ingest 模式，不要 fork 整站。

## 1. 實際功能與架構

一個「附近演唱會地圖＋新演出動態」網站，不是通用活動聚合器，也沒有爬蟲。它即時查 Ticketmaster，輔以 Spotify 圖片與 Last.fm 簡介。

- 功能（README）：Ticketmaster 即時活動資料；Leaflet 互動地圖＋場館聚合標記、點場館看該場館活動；「上次來訪後新增」動態 feed；城市搜尋（OpenStreetMap Nominatim 地理編碼）＋定位；Mock 資料模式；卡片上的 Spotify 藝人圖、Last.fm 風格標籤與藝人簡介。
- 技術棧：React + Vite + TypeScript、React Router、Leaflet / react-leaflet + react-leaflet-cluster、Esri World Dark Gray Canvas 底圖（免費、免 key）；唯一後端是 Vercel serverless function `api/spotify-artist.ts`（代理 Spotify Client Credentials 流程）。
- 資料流（CLAUDE.md，較 README 更新）：已實作每日 GitHub Actions ingest（`.github/workflows/ingest.yml` → `scripts/ingest.ts`），把 `cities.ts` 內 36 個城市周邊 50km 的 Ticketmaster 活動寫入 Neon Postgres，`api/events.ts` 按距離提供；不在預載城市範圍內的搜尋才走 live Ticketmaster（經 `/api/ticketmaster-search`，edge 快取 1 小時）。另有每日 06:00 墨爾本時間的 live API 健康檢查（`.github/workflows/api-health.yml`），資料超過 36 小時未更新即失敗告警；ingest 會為每場活動打 `first_seen_at`，新演出標示「Just announced」7 天。
- 注意：README 的 Roadmap 仍把「每日 ingest → Postgres」列為「Later」，但 commit 紀錄與 CLAUDE.md 證明它已於 2026-09-29 上線（PR #28），README 已過時。

來源：https://github.com/tommmmac/concert-radar ；https://github.com/tommmmac/concert-radar/blob/main/CLAUDE.md

## 2. 最近維護狀態

**不活躍。** 最後 commit 是 2026-10-10，距核查日已逾 7 週；專案僅 1 人維護、1 顆星、0 個 release。

- 建立：2026-09-17；共 43 個 commit；目前 HEAD `e199434`；Stars 1、Watchers 0、Forks 0、Releases 0、Tags 0，未封存。
- 最後 commit：2026-10-10「Add Vercel Web Analytics (page views only) (#36)」；此前 10-06、09-29、09-28、09-27、09-23、09-17 密集提交，之後完全停擺。
- Issue：開啟 0（從未有人開過 issue）；PR：開啟 0、已關閉 36（全為作者本人 PR，無外部貢獻者）。
- 開發流程看似嚴謹（main 分支保護、PR＋CI lint/test/build、gitleaks 掃描、Vitest 測試），但實質是單人 side project。

來源：https://github.com/tommmmac/concert-radar ；https://github.com/tommmmac/concert-radar/commits/main ；https://github.com/tommmmac/concert-radar/issues ；https://github.com/tommmmac/concert-radar/pulls

## 3. License 及資料使用條款

**程式碼是 MIT，可自由參考／改作；但真正的限制在上游資料條款，不在 License。**

- 專案 License：MIT License。
- 上游 Ticketmaster 條款（以下為二手整理，官方條款頁本次未直接開啟，須用前再核對原文）：只能「合理期間」快取、權利人要求時 24 小時內下架；不得從 API 本身獲利／轉售資料；不得複製 Ticketmaster.com 的體驗；Ticketmaster 可隨時終止授權，並可對「非由使用者操作直接觸發的大量呼叫」限流或封鎖。
- 另有授權細節寫在 CLAUDE.md：Spotify 開發者條款禁存 Spotify 內容資料庫（藝人圖只能即時查、不可寫入 ingest DB）；Last.fm 簡介是 CC BY-SA，展示時須連回 Last.fm 藝人頁；Spotify 藝人圖須連回 Spotify。

來源：https://github.com/tommmmac/concert-radar ；https://github.com/tommmmac/concert-radar/blob/main/CLAUDE.md ；https://tickets.dev/guides/ticketmaster-discovery-api

## 4. API、資料欄位、費用及限流

**它本身沒有對外公開 API；它吃 4 個上游 API，全數免費 key，但限流與欄位天花板很明確。**

- 上游 API：
  - Ticketmaster Discovery API v2（主資料源）：`GET /discovery/v2/events`、`attractions`、`venues`、`classifications`、`suggest`；認證為 `apikey` 查詢參數；根 URL `https://app.ticketmaster.com/discovery/v2/`。
  - Spotify Web API（僅藝人圖，經自家 `/api/spotify-artist.ts` 代理，secret 不進前端）：回傳僅 `{ name, imageUrl, spotifyUrl }`。
  - Last.fm `artist.getinfo`（風格標籤＋簡介，瀏覽器直連，key 可公開）。
  - OpenStreetMap Nominatim（城市地理編碼）。
- 資料欄位（Ticketmaster 官方文件所列）：事件有 id、名稱、日期／開售日、狀態、場館（含地址、城市、州、國家、郵編、經緯度、時區、貨幣）、藝人（attractions）、圖片（多尺寸＋比例）、購票 URL；查詢參數含 `keyword`、`attractionId`、`venueId`、`city`、`countryCode`、`startDateTime`／`endDateTime`、`classificationName`／`classificationId`、`geoPoint`、`radius`、`size`／`page`、`sort` 等。
- 費用：Ticketmaster key 免費申請；Spotify 免費 app；Last.fm 免費 key。專案本身無付費牆。
- 限流（Ticketmaster 官方文件）：預設每日 5,000 次呼叫、每秒 5 次；深分頁只支援到第 1,000 筆（`size × page < 1000`）。另有 FAQ 稱每秒 2 次的說法，二手評測實測為 5 次／秒，保守應按 2 次／秒規劃。
- 它自己的 API：只有三個供自家前端用的 Vercel function（`/api/events`、`/api/ticketmaster-search`、`/api/spotify-artist`），不是對外服務；無文件、無公開端點可供 CHASING 直接呼叫。
- Spotify／Last.fm／Nominatim 的具體限流數字：**本次未查到可引用的官方數字，如實寫查不到，不編造。**另注意：Spotify 的 Top Tracks（試聽片段）端點對未獲 Extended Quota Mode 批准的 app 會回 403，專案已放棄此功能。

來源：https://developer.ticketmaster.com/products-and-docs/apis/discovery-api/v2/ ；https://github.com/tommmmac/concert-radar/blob/main/CLAUDE.md

## 5. K-pop 資料覆蓋與準確性

**對 CHASING 幾乎無用。覆蓋地區完全沒有亞洲城市；K-pop 只能吃到 Ticketmaster 有售票的歐美／澳洲場次，韓國本土、日本、香港、台灣、新加坡的場次與簽售會、見面會基本不在資料內。**

- 預載城市清單（36 個，全數為澳洲／紐西蘭／英愛／北美／歐洲）：墨爾本、雪梨、布里斯本、伯斯、阿德萊德、荷巴特、坎培拉、達爾文、黃金海岸、陽光海岸、紐卡索、臥龍崗、吉朗、凱恩斯、湯斯維爾、奧克蘭、威靈頓、倫敦、曼徹斯特、格拉斯哥、都柏林、紐約、洛杉磯、芝加哥、舊金山、奧斯汀、納許維爾、西雅圖、多倫多、溫哥華、蒙特婁、墨西哥城、柏林、阿姆斯特丹、馬德里、巴塞隆納。**沒有首爾、東京、大阪、香港、台北、新加坡、曼谷、雅加達、馬尼拉。**
- Ticketmaster 官方覆蓋說明：23 萬＋場活動，覆蓋美國、加拿大、墨西哥、澳洲、紐西蘭、英國、愛爾蘭及其他歐洲國家，「持續增加中」——韓國、日本、中國、香港、台灣、新加坡均未列入。
- 準確性：資料來自 Ticketmaster 官方售票系統，歐美大型巡演的日期／場館／開售資訊可信；但它只收「有在 Ticketmaster 售票的演出」，K-pop 的簽售會、粉絲見面會、音樂節目、頒獎禮、快閃店、非 Ticketmaster 售票場次（如韓國 Interpark／Melon／YES24、日本 Lawson／e+、台灣 KKTIX）一概沒有。對照：K-pop 巡演清單顯示 2026-12 月約 456 場、104 位藝人、111 個城市，官方售票方多達十餘家，Ticketmaster 只是其中之一。
- 專案內無任何 K-pop 專屬邏輯：無藝人追蹤、無韓文／多語處理、無時區換算說明（CLAUDE.md 雖提醒日期字串誤 parse 會差一天，但無 KST→CST 邏輯）。本次未找到該專案針對 K-pop 的任何測試或準確性數據，如實寫查不到。

來源：https://github.com/tommmmac/concert-radar/blob/main/src/lib/concerts/cities.ts ；https://developer.ticketmaster.com/products-and-docs/apis/discovery-api/v2/ ；https://www.kpopguidebook.com/p/k-pop-tickets-and-tours.html?hl=en

## 6. 與 CHASING 現有架構的相容性

**架構思路相容、部署棧不相容；最有價值的是「定時 ingest → 資料庫 → API」這個模式，而不是程式碼本身。**

- 相容處：Concert Radar 的 ingest 也是 GitHub Actions 每日定時跑（`scripts/ingest.ts`）＋寫入資料庫，這個模式可直接對照 CHASING 現有的 Actions 抓取流程；它的 `first_seen_at`／「Just announced」機制、36 小時資料新鮮度健康檢查、按城市分批＋拆日期區間繞過 1,000 筆分頁上限的做法，都是 CHASING 可抄的作業。
- 不相容處：
  - Concert Radar 是 React＋Vite＋Vercel 部署（含 serverless function、Neon Postgres），CHASING 是靜態站＋GitHub Pages，整站搬過去等於重寫前端、另接 Vercel＋Neon，違背 CHASING「靜態站、免費託管、不買付費服務」的前提。
  - 它依賴 Ticketmaster／Spotify／Last.fm 三把 key（另加 Neon 連線字串），CHASING 現有資料源是 Berriz 官方接口等免費公開來源，多一組 key 管理與條款風險。
  - 無 PWA、無中文、無成員篩選、無 .ics／行事曆同步，與 CHASING 已規劃的改進無直接對應。

## 7. 可直接採用、參考或不建議使用的部分

- **可參考（抄模式、不抄程式碼）：** 每日 ingest → DB → API 的架構與 `first_seen_at` 新發現標示機制；上游 API 健康檢查（live test＋資料新鮮度告警）；Ticketmaster key 放 server-side、不進前端 bundle 的做法（README 仍寫把 key 放 `.env`，CLAUDE.md 已修正為 server-only，兩份文件說法不一，以 CLAUDE.md 為準）；Leaflet 場館聚合＋側欄的「地圖雷達」互動呈現，可作 CHASING Spots／Radar 的 UI 參考。
- **可直接採用：** 無。沒有任何一段程式碼是 CHASING 今天能不經改寫直接拿去用的（語言棧、部署、資料源皆不同）。
- **不建議使用：** 整站 fork／部署；它的 36 城預載清單；Spotify 試聽片段功能（已證實會 403）；把 Last.fm／Spotify 資料寫進 DB 的做法（Spotify 條款禁止）。

## 8. 安全、法律及維護風險

- **維護風險（高）：** 單人維護、1 星、0 fork、0 issue、最後更新 2026-10-10，已停更逾 7 週；無 release／tag，無法鎖定穩定版；若上游 API 改版，無人修。
- **金鑰外洩前科：** 2026-09-29 有一筆 commit 標題為「deleted key (#33)」，顯示曾有 key 進過倉庫；現已有 gitleaks 全歷史掃描進 CI，但歷史紀錄仍在，舊 key 是否已作廢無法從公開頁面查證。
- **法律風險：** Ticketmaster 條款禁從 API 獲利、禁長期囤積資料、禁複製其購票體驗，且可隨時終止授權；CHASING 若要長期快取活動資料作「同一份共享資料」，須注意「合理期間快取＋24 小時下架」義務。另注意：它的 README 仍稱「部署於 concert-radar.com」，但本次未驗證該網域是否仍在線，如實寫查不到。
- **安全設計優點：** Ticketmaster 與 Spotify secret 均放 server-side；Vercel Analytics 有 `stripQuery` 避免 URL 洩漏位置；有 Privacy／Terms 頁並標註第三方歸屬。
- **資料風險：** 預載城市無亞洲，若 CHASING 照抄其城市清單，會系統性漏掉 IVE 在亞洲的絕大多數行程。

來源：https://github.com/tommmmac/concert-radar/commits/main ；https://github.com/tommmmac/concert-radar/blob/main/CLAUDE.md

## 9. 是否存在更好的替代方案

**有。對 CHASING 而言，「直接用 Ticketmaster Discovery API」比「用這個專案」更好；而 K-pop 本體仍須靠官方來源，Ticketmaster 只是補充。**

- **直接接 Ticketmaster Discovery API（自架 ingest）：** 免費自助申請 key、每日 5,000 次、每秒 5 次，文件完整；CHASING 可在現有 GitHub Actions 抓取腳本裡加一個 Ticketmaster 來源，只取 IVE／K-pop 相關 attraction，不必引入 React＋Vercel＋Neon 整套棧。
- **SeatGeek API：** 免費 key、場館經緯度資料乾淨，但主力是美國／加拿大，對 K-pop 亞洲場幫助有限，僅作北美補充。
- **Bandsintown API：** 曾是音樂活動首選，但自 2024 年起改為合作夥伴制，每把 key 綁定單一藝人、第三方使用須書面授權，不適合 CHASING 這類聚合用途。
- **Songkick API：** 公開 API 已停用多年，須合作夥伴＋授權費，不建議。
- **CHASING 現有路線仍是主幹：** Berriz 官方日曆／公告（IVE 官方粉絲社區）＋ X／IVE 官網／Starship 官網／YouTube／IG，這些才是簽售會、見面會、韓國本土行程的來源；Ticketmaster 只能補「歐美大型巡演售票場」，不能取代。

來源：https://developer.ticketmaster.com/products-and-docs/apis/discovery-api/v2/ ；https://visionvix.com/best-event-data-api/

## 總評

**參考，不建議採用。** Concert Radar 的「每日 ingest → 資料庫 → API」架構、first_seen_at 新演出標示與 API 健康檢查，值得 CHASING 的 Radar 直接抄模式；但它本身是單人 side project、已停更逾 7 週、僅 1 星且無 release，資料源 Ticketmaster 完全不覆蓋韓國／日本／港台新等 K-pop 主戰場、也沒有簽售會與見面會，整站技術棧（React＋Vercel＋Neon）更與 CHASING 的靜態站＋GitHub Pages 不相容。正確做法是：參考其 ingest 模式，在 CHASING 現有 Actions 流程內直接加一個 Ticketmaster Discovery API 來源（免費 key、每日 5,000 次）專補歐美巡演場，主力仍保留 Berriz 等官方來源。

**未查到／未驗證（誠實列出）：** concert-radar.com 是否仍在線；Spotify／Last.fm／Nominatim 的具體限流數字；Ticketmaster 官方使用條款原文細節（第 3 點的條款限制引自二手整理）；該專案針對 K-pop 的任何準確性數據。
