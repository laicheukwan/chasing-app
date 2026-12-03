# 補充證據 E2：Ticketmaster API 使用條款 × Concert Radar 維護狀態及授權

- **任務 ID：** CHASING-RES-001-004-ARCHIVE-E2
- **研究日期：** 2026-12-03
- **基準 commit：** 868162299feda772205f27cf99b6023d06241bda
- **研究方式：** 只讀研究。未修改任何 Git 分支、未操作 Supabase、未接入付費服務、未申請任何 API key。本文件所有結論均來自 2026-12-03 當日以 browser.search / browser.open 讀取的公開頁面；無法核實者標示，不作推測填補。
- **標示說明：** ＝當日親自讀到官方來源原文；＝官方來源未載明、頁面無法讀取，或僅有第三方說法而未見官方原文。

---

## 一、Ticketmaster API 原始使用條款

### 1.1 官方來源一覽

| 來源 | URL | 當日讀取結果 |
|---|---|---|
| Ticketmaster Developer 首頁 | https://developer.ticketmaster.com/ | 可讀；頁面需 JS，但標題與導覽文字可見 |
| Getting Started（含費率與存取層級） | https://developer.ticketmaster.com/products-and-docs/apis/getting-started/ | 全文可讀 |
| Discovery API v2 文件 | https://developer.ticketmaster.com/products-and-docs/apis/discovery-api/v2/ | 可讀（全文 11,155 行，抽查關鍵段落） |
| General Terms of Use（API 使用條款） | https://developer.ticketmaster.com/support/terms-of-use/ | 全文可讀（156 行） |
| FAQ | https://developer.ticketmaster.com/support/faq/ | 全文可讀 |
| 品牌指南 | https://design.ticketmaster.com/ | 當日回傳 HTTP 401，無法讀取（見 1.7） |

### 1.2 是否免費申請 API key

**免費，註冊後即時取得 Discovery API 存取權，無需付費方案。**

- Getting Started 原文：「Upon registration and obtaining your API key, you will be able to access our Discovery APIs instantly.」（註冊並取得 API key 後，即可即時存取 Discovery API。）
- Discovery API 在「Available Resources」表中標示為 OPEN API／Public 層級；Partner API、Publish API、International Discovery API 則為合作夥伴限定。
- 文件中未見任何收費、信用卡或付費層級說明；提高額度為「逐案審核」（case-by-case），非自助付費升級。
- 限制：本次研究未實際完成註冊流程（任務禁止申請 API key），故註冊表實際欄位、是否需審核帳號等細節。

### 1.3 免費額度與限流

**每日 5,000 次；每秒上限官方文件自相矛盾——文件頁寫 5 次／秒，FAQ 寫 2 次／秒。**

- Getting Started「Rate Limit」節原文：「All API keys are issued with a *default quota* of **5000 API calls per day** and rate limitation of 5 requests per second.」
- Discovery API v2 文件「Rate Limits」節同樣寫：「The default quota is 5000 API calls per day and rate limitation of 5 requests per second.」
- FAQ「What is the default quota for Discovery API requests?」原文卻寫：「a quota of 2 requests per second and 5000 requests per day.」
- 超額回應為 HTTP 429，錯誤碼 `policies.ratelimit.QuotaViolation`；回應標頭含 `Rate-Limit`、`Rate-Limit-Available`、`Rate-Limit-Over`、`Rate-Limit-Reset`。
- 深分頁限制：僅支援取到第 1,000 筆（`size × page < 1000`），超過回傳 400。
- 建議：以較嚴格的 2 次／秒規劃；傳聞「每日 5,000 次」屬實，但「5 次／秒」與官方 FAQ 衝突，不可單憑其一作準。

### 1.4 可查詢的資料範圍

**Discovery API v2 為唯讀目錄型 API：演出、藝人（attractions）、場館、分類；可查票價區間，但無座位級票價、無庫存、無購票。**

官方文件列出的端點：

- `/discovery/v2/events`（演出搜尋）、`/events/{id}`（演出詳情）、`/events/{id}/images`
- `/discovery/v2/attractions`、`/attractions/{id}`（藝人／團體）
- `/discovery/v2/venues`、`/venues/{id}`（場館）
- `/discovery/v2/classifications` 及其 genre／segment／subgenre 詳情
- `/discovery/v2/suggest`（搜尋建議）

演出回應欄位（官方文件 Response structure 所載）包括：名稱、日期時間（含 `localDate`、時區）、場館（含地址、城市、國家代碼、經緯度、時區、貨幣）、`priceRanges`（每項含 `type`、`currency`、`min`、`max`）、`sales`／`presales`（開售與預售起訖）、`seatmap.staticUrl`（靜態座位圖連結）、`ticketLimit`、`url`（Ticketmaster 購票頁連結）、圖片、分類。

**票價注意事項：**

- `priceRanges` 欄位存在於官方文件結構中，但文件未保證每場演出都有此欄位。
- 第三方實測（tickets.dev 指南）稱 2025 年 3 月起 Discovery Feed 移除票價區間，API 實測 4,000 多場演出中僅 3 場帶票價區間——此為第三方說法，官方文件未載明。
- 無以下端點：個別票券清單、座位級價格、剩餘票數、轉售票券、成交價。購票、訂位、查庫存屬 Partner API（合作夥伴限定），Inventory Status API 以免費 Discovery key 呼叫會回 401（第三方實測說法，官方文件僅列其為非公開層級）。

### 1.5 是否覆蓋韓國／日本／港台演出

**官方文件未明確列出韓國、日本、台灣、香港、中國是否在 Discovery API 覆蓋範圍內。**

已讀到的官方說法：

- Discovery API v2 文件「Event Coverage」原文：「With over 230K+ events available in the API, coverage spans different countries, including **United States**, **Canada**, **Mexico**, **Australia**, **New Zealand**, **United Kingdom**, **Ireland**, other European countries, and more.」——具名國家皆為歐美澳，未提及任何亞洲國家。
- FAQ「What datasets do Ticketmaster Discovery Products cover?」原文：「Our datasets encompass both North American and international markets, offering access to over 25 markets」——未列出 25 個市場的名單。
- FAQ 附屬計畫（Affiliate Program）服務市場名單共 25 個：Australia & New Zealand、Austria、Belgium、Chile、Czech Republic、Denmark、Finland、France、Germany、Ireland、Israel、Italy、Mexico、Netherlands、Norway、Peru、Poland、Switzerland、Spain、Sweden、South Africa、Turkey、United Arab Emirates、United Kingdom、US & Canada——**無韓國、日本、台灣、香港、中國**。但此名單針對的是附屬行銷計畫，不等於 Discovery API 資料覆蓋範圍，不可直接等同。
- Getting Started 註明：「The International Discovery API is currently being consolidated with the Discovery API, therefore we recommend that developers plan to use this single service for access to global events.」——國際版 API 正併入 Discovery API，但合併進度與是否因此納入韓國／日本，官方未說明。
- 查詢參數支援 `countryCode`（ISO 3166）與 `city`，理論上可帶 `countryCode=KR`／`JP` 查詢，但未實際呼叫驗證（任務禁止申請 API key），故韓國／日本場次是否回傳結果。

**對 CHASING 的意義：** 上一輪建議「在 fetch-events.mjs 加第 8 個來源專補歐美巡演場」——「歐美」部分有官方覆蓋依據；「韓國／日本」部分無依據。IVE 的韓國本土場（首爾等）與日本場能否由 Ticketmaster 補上，目前無法確認，不應預設。

### 1.6 商業使用條件

**條款禁止從 API 本身獲利；CHASING 為非商業免費工具，此點目前不衝突，但條款同時保留隨時終止授權的權利。**

General Terms of Use（最後更新 2023-06-27）關鍵條文：

- 授權性質：「worldwide (except as limited below), non-exclusive, non-sublicenseable, non-transferable」——全球、非專屬、不可再授權、不可轉讓。
- 「You shall not」第 11 條原文：「Sell, lease, or sublicense the Ticketmaster API or access thereto or derive revenues from the use or provision of the Ticketmaster API, whether for direct commercial or monetary gain or otherwise, except as set forth below.」——不得出售、出租、再授權 API 或其存取權，不得從 API 的使用或提供中獲取收益。
- 第 1 條：不得用於複製或取代 Ticketmaster.com 或其 App 的獨特核心使用者體驗。
- 第 10 條：不得以損害 Ticketmaster.com 伺服器穩定性的方式使用；Ticketmaster 保留對「並非主要回應直接使用者操作而發出大量呼叫」的應用程式進行限流或封鎖的權利（原文見 1.8）。
- 變現唯一官方途徑為 Ticketmaster Affiliate Program（經 Impact 平台，按實際售票給佣金；預售期間與公開開售後最初 24 小時內的正價票不給佣金）——見 FAQ。
- 授權終止：「Ticketmaster may terminate the license at any time for any reason.」；條款可不經通知隨時更改；API 以「AS IS」提供，無任何保證，總賠償上限為 100 美元。
- 條款版本老舊：最後更新 2023-06-27，距核查日已逾 3 年 5 個月，期間未更新。

### 1.7 資料再發佈／快取限制、是否要求署名

**快取限制；署名要求——General Terms of Use 全文並無署名條款，品牌指南頁當日無法讀取。**

- 快取條款（「You shall not」第 6 條）原文：「Cache or store any Event Content other than for reasonable periods in order to provide the service you are providing.」——除為提供服務所需的「合理期間」外，不得快取或儲存 Event Content。「合理期間」未定義天數或時數。
- 移除義務（「You shall」第 2 條）原文：「Remove from your application within 24 hours any Event Content or other information or tickets that the owner asks you to remove.」——權利人要求移除時，須於 24 小時內下架。
- 隱私揭露義務（「You shall」第 3 條）：須在應用程式以隱私政策或每頁頁尾說明資料蒐集、使用、儲存與揭露方式。
- 署名／品牌標誌：本次親自讀完的 General Terms of Use 全文（156 行）**沒有任何要求標示 Ticketmaster 品牌、加上 logo 或署名的條文**。Getting Started 僅在「提高限流」條件中提及須符合品牌指南（「The application is in compliance with our branding guide」，連結至 design.ticketmaster.com）。該品牌指南站當日回傳 HTTP 401，內容無法讀取，故是否要求每頁放置 Ticketmaster logo、署名格式為何，皆。
- 第三方說法（tickets.dev）稱品牌指南的存檔版本曾要求每頁顯示 Ticketmaster logo——此為第三方轉述，未見官方原文，不應作為決策依據。
- 另注意：Concert Radar 倉庫於 2026-09-28 的 commit「Add Terms page and link Spotify/Last.fm attribution」中處理了 Spotify／Last.fm 的署名連結，該倉庫未見 Ticketmaster 署名相關說明（見第二部分）。

### 1.8 對「第 8 個來源」提案的直接影響（條款層面）

**以下兩點對 fetch-events.mjs 的定時抓取模式構成實質風險，提案前必須正視：**

1. **非使用者驅動的大量呼叫可被限流或封鎖。** General Terms of Use 第 10 條原文：「we reserve the right to rate limit or block applications that make a large number of calls to the API that are not primarily in response to direct user actions.」CHASING 現行的 GitHub Actions 定時（每小時）抓取並非回應直接使用者操作，屬於條款保留限流／封鎖權的情形。條款允許「免費 API」存在，不等於允許「無人值守的定時批量抓取」。
2. **快取僅限「合理期間」。** CHASING 將抓取結果寫入 `events.json` 並由網站長期提供，是否符合「reasonable periods」未有明文；條款未定義期限，屬灰色地帶。另須注意 24 小時移除義務——靜態站目前無此下架機制。
3. **額度足夠但分頁受限。** 每日 5,000 次對 IVE 單一藝人的定時查詢綽綽有餘，但單次查詢最多取回 1,000 筆結果，跨多城市／多日期的大範圍補抓需分段查詢。

### 1.9 免費 API、免費資料授權、商業使用條件——三者區分

| 層面 | 結論 |
|---|---|
| **免費 API（存取）** | Discovery API 公開層級，註冊後即時免費取得 key；預設額度每日 5,000 次；無自助付費升級，提高額度須逐案審核並符合條款與品牌指南。 |
| **免費資料授權（內容使用）** | 授權為全球、非專屬、不可再授權、不可轉讓；Event Content（演出名稱、日期時間、場館名等）所有權歸主辦方及／或 Ticketmaster；快取僅限提供服務所需的合理期間；權利人要求時 24 小時內移除。**並非開放授權（如 CC0／MIT），資料不可自由再授權或轉售。** |
| **商業使用條件** | 禁止從 API 的使用或提供中獲取任何收益（包括出售、出租、再授權存取權）；禁止複製 Ticketmaster.com 體驗；唯一官方變現途徑為 Affiliate Program。CHASING 目前為非商業免費工具，符合此限；一旦引入任何收費或廣告收益，即觸及禁令。 |

---

## 二、Concert Radar 維護狀態及授權

### 2.1 官方來源一覽

| 來源 | URL | 當日讀取結果 |
|---|---|---|
| 倉庫首頁 | https://github.com/tommmmac/concert-radar | 可讀 |
| Commits 頁（main 分支） | https://github.com/tommmmac/concert-radar/commits/main | 可讀（37 筆 commit 列出） |
| LICENSE | https://github.com/tommmmac/concert-radar/blob/main/LICENSE | 可讀 |
| README | 倉庫首頁內嵌 | 可讀 |
| 預載城市清單 | https://github.com/tommmmac/concert-radar/blob/main/src/lib/concerts/cities.ts | 可讀（全文 115 行） |
| 每日匯入腳本 | https://github.com/tommmmac/concert-radar/blob/main/scripts/ingest.ts | 可讀 |

### 2.2 維護狀態

**上一輪記錄基本正確，停更時間已逾 7 週；最近一次 commit 為 2026-10-10，距核查日 2026-12-03 共 54 天（7 週 5 天）。**

- **最新 commit：** 2026-10-10，`e199434`，「Add Vercel Web Analytics (page views only) (#36)」；同日另一筆 `db79c41`「Tighten UI copy and fix privacy page accuracy (#35)」。
- **最近三個月提交頻率（2026-09-03 至 2026-12-03）：**
- 2026-09-17：12 筆（含初版）
- 2026-09-23：8 筆
- 2026-09-27：6 筆
- 2026-09-28：2 筆
- 2026-09-29：6 筆
- 2026-10-06：1 筆
- 2026-10-10：2 筆
- 2026-10-11 至 2026-12-03：**0 筆**（54 天無任何提交）
- 合計 37 筆皆集中於 2026-09-17 至 2026-10-10 的 24 天內，之後完全停滯。
- **倉庫規模：** 43 筆 commit、預設分支 `main`、目前 HEAD `e199434b93729c15bffacc468c54bd41f9bc8892`、建立於 2026-09-17。
- **人氣指標：** Stars **1**、Watchers 0、Forks 0、Releases 0、Tags 0。
- **歸檔狀態：** 未歸檔（Archived: No），但無 commit 已逾 7 週，活躍度上等同停滯。
- **作者：** 全部 commit 皆由同一帳號 `tommmmac` 發起（多筆與 `claude` 共同作者），無其他貢獻者——單人 side project。
- **更正上一輪記錄：** 上一輪稱「最後 commit 2026-10-10（停更逾 7 週）」——日期正確；精確停更天數為 54 天（7 週 5 天），非「逾 7 週」的模糊說法。Stars 數 1 顆與上一輪一致，無變化。

### 2.3 LICENSE

**MIT License。**

- 倉庫頁面元數據標示「License: MIT License (MIT)」。
- LICENSE 檔案全文為標準 MIT 條文，開頭「MIT License」，授權任何人免費取得複本，可不受限制地使用、複製、修改、合併、出版、散佈、再授權及／或出售，條件為保留著作權聲明；軟體以「AS IS」提供，無任何保證。
- 注意：MIT 授權僅涵蓋該倉庫的軟體本身，不涵蓋其呼叫的 Ticketmaster 資料（資料授權仍受第一部分所述 Ticketmaster 條款約束）。

### 2.4 技術棧

**以下皆引自 README「Tech stack」節及倉庫檔案結構：**

- React + Vite + TypeScript、React Router
- Leaflet／react-leaflet＋react-leaflet-cluster（地圖與場館聚合）、Esri World Dark Gray Canvas 底圖（免費、免 key）
- Vercel serverless function（`api/spotify-artist.ts` 代理 Spotify Client Credentials 流程）
- Vitest 測試（與原始碼同目錄的 `*.test.ts`）、ESLint（`.oxlintrc.json`）、GitHub Actions CI（lint＋test＋build）
- 每日匯入：`scripts/ingest.ts` 將預載城市演出寫入 Postgres（Neon），由 `.github/workflows/ingest.yml` 定時執行；另有 `scripts/fetchCityEvents.ts`
- 資料來源：Ticketmaster Discovery API（主）、Spotify（藝人圖片）、Last.fm（曲風標籤與藝人簡介）
- 開發流程：功能分支經 PR 合併入 `main`，`main` 受分支保護（須 PR、CI 通過、線性歷史、squash merge）

### 2.5 預載城市是否全為歐美澳、是否覆蓋韓國／日本

**預載城市共 36 個，全為澳洲、紐西蘭、英國及愛爾蘭、北美、歐洲；無任何亞洲城市，無韓國、無日本。**

`src/lib/concerts/cities.ts` 的 `CITIES` 陣列（檔案內註明「Only list cities in countries Ticketmaster covers」）：

| 地區 | 城市（共 36 個） |
|---|---|
| 澳洲（15） | Melbourne、Sydney、Brisbane、Perth、Adelaide、Hobart、Canberra、Darwin、Gold Coast、Sunshine Coast、Newcastle、Wollongong、Geelong、Cairns、Townsville |
| 紐西蘭（2） | Auckland、Wellington |
| 英國及愛爾蘭（4） | London、Manchester、Glasgow、Dublin |
| 北美（11） | New York、Los Angeles、Chicago、San Francisco、Austin、Nashville、Seattle、Toronto、Vancouver、Montreal、Mexico City |
| 歐洲（4） | Berlin、Amsterdam、Madrid、Barcelona |

- 每城以中心點半徑 50 公里（`INGEST_RADIUS_KM = 50`）載入演出，每日匯入一次。
- 預載城市以外地區仍可即時搜尋 Ticketmaster（`src/lib/concerts/coverage.ts` 所示的 live-search fallback），但該即時搜尋的覆蓋範圍取決於 Ticketmaster API 本身，韓國／日本是否涵蓋仍屬第一部分所述之。
- 上一輪「預載城市確實全為歐美澳」的記錄正確；README 路線圖所稱「~36 cities」與實際 36 個一致。

### 2.6 其他值得記錄的事項

- **部署狀態：** README 路線圖「Later」項仍列「Deploy (Vercel) — live at concert-radar.com」，但 2026-10-10 的最新 commit 已加入 Vercel Web Analytics，兩者說法不一致；`concert-radar.com` 是否已上線，本次未開啟該網域驗證，。
- **路線圖未完成項：** 真實音樂新聞 feed（RSS）、Setlist.fm API、Last.fm 趨勢藝人、曲風與日期篩選、追加 Bandsintown／Eventbrite／SeatGeek 來源、完整部署——皆列於 README「Roadmap / TODO」，截至 2026-10-10 皆未實現。
- **與 CHASING 的關聯性：** 該專案以 Ticketmaster Discovery API 為唯一演出資料來源，本身即受第一部分條款約束；其「每日匯入至 Postgres」的設計與 CHASING 的 `events.json` 靜態快取模式面臨相同的條款灰色地帶（快取「合理期間」未定義）。

---

## 三、未確認事項總表（UNVERIFIED）

| # | 項目 | 原因 |
|---|---|---|
| U-1 | Discovery API 是否回傳韓國（KR）／日本（JP）演出 | 官方文件具名覆蓋國家皆為歐美澳；25 個市場名單未公開；未實際呼叫 API（任務禁止申請 key） |
| U-2 | Discovery API 是否回傳台灣／香港／中國演出 | 同上，官方文件未提及 |
| U-3 | Ticketmaster 品牌指南／署名要求（是否須每頁放 logo、格式為何） | 品牌指南站 design.ticketmaster.com 當日回傳 HTTP 401，無法讀取；General Terms of Use 全文無署名條文 |
| U-4 | 註冊 API key 的實際流程（欄位、是否需審核、有無信用卡要求） | 任務禁止申請 key，未走完註冊流程 |
| U-5 | `priceRanges` 實際回傳率（第三方稱多數演出無票價區間） | 官方文件僅列出欄位結構，未保證回傳；第三方實測未經官方證實 |
| U-6 | 每秒上限究竟為 5 次或 2 次 | 官方文件自相矛盾（Getting Started／Discovery 文件寫 5／秒，FAQ 寫 2／秒） |
| U-7 | 「合理期間」快取的具體期限 | 條款未定義天數或時數 |
| U-8 | concert-radar.com 是否已上線 | README 路線圖與最新 commit 說法不一致，未開啟網域驗證 |
| U-9 | Discovery Feed（批量、無呼叫上限、每小時更新）是否開放一般開發者 | FAQ 稱「For our approved partners」，是否須經批准未進一步說明 |

---

## 四、結論摘要（供上一輪建議覆核）

1. **Ticketmaster 免費 API 屬實**：Discovery API 公開層級，免費註冊即時取 key，預設每日 5,000 次；但每秒上限官方文件自相矛盾（5／秒 vs 2／秒），應以 2／秒規劃。
2. **「專補歐美巡演場」的前提成立**：官方具名覆蓋美國、加拿大、墨西哥、澳洲、紐西蘭、英國、愛爾蘭及其他歐洲國家；但韓國／日本場能否補上，不可預設。
3. **條款風險高於預期**：定時抓取（非回應直接使用者操作的大量呼叫）屬條款保留限流／封鎖權的情形；快取僅限未定義的「合理期間」；授權可隨時無理由終止；條款最後更新為 2023-06-27。將 Ticketmaster 列為第 8 個來源前，應評估改為「使用者觸發查詢」或接受限流風險，而非直接沿用現行每小時定時抓取。
4. **商業化禁令明確**：不得從 API 使用或提供中獲利；CHASING 目前非商業，符合；日後任何收費／廣告收益皆須改用 Affiliate Program 途徑。
5. **Concert Radar 上一輪記錄確認無誤**：單人 side project、1 星、MIT 授權、最後 commit 2026-10-10（停更 54 天／7 週 5 天）、預載 36 城全為歐美澳、無韓日；技術棧為 React＋Vite＋TypeScript＋Leaflet＋Vercel serverless＋Neon Postgres。
6. **Concert Radar 授權與資料授權須分開看**：程式碼為 MIT，可自由參考；但其資料來源 Ticketmaster 的資料授權仍受第一部分條款約束，MIT 不等於資料可自由使用。

---

*本文件僅為補充證據研究，不構成法律意見；引用條款以官方頁面當日原文為準，條款可能不經通知更改。*
