# SRC-C｜採集工具評估（CHASING-SRC-C）

> **R02 修訂（2026-12-08，任務 CHASING-SRC-MULTI-ARTIST-R02）**：本文件為 R01 固定提交 `e84bb08944dadbcf7b5089245be4ae6f373dd4f0`（父提交 `f060a57`）的修訂版，僅改動 R02-01～R02-04 四項指定內容（逐項對照見同目錄 `R02-CHANGES.md`）；其餘章節與 R01 原文逐字相同。R01 原文永久保留於 `docs/research/2026-12-08/`，本文件位於 `docs/research/2026-12-08-R02/`。狀態仍為 RESEARCHED / PENDING REVIEW（未批准，僅供 PM 與 Codex 後續決策）。

- **任務 ID**：CHASING-SRC-C
- **研究日期**：2026-12-08（UTC；CST = UTC+8）
- **基準 commit**：`f060a5729a21463e0cccd4eef8bce9eed018d639`（研究分支 `research/data-sources`，任務提供；**R02 已複核**：R01 固定提交 `e84bb089` 經公開管道讀取，見 §0.2 修正）
- **工作目錄**：`~/workspace/research/chasing-res-001-004/`
- **狀態**：研究完成，未標記 APPROVED，不得據此修改程式碼、分支、migration、正式採集器或申請任何 API key
- **方法與限制**：僅研究公開文件與授權條款。已讀取既有研究文件（§0.1）與三項工具的公開 repo／文件／授權頁（§8）。**未安裝任何生產依賴**（未執行 `pip install` 至產品環境）、未繞過登入／反爬／存取控制、未啟動任何真實自動採集、未修改產品程式碼、未申請 API key。凡未經直接讀取核實者一律標 `UNVERIFIED`，不推測填補。

> **標記慣例**（沿用 R06-02／R-BERRIZ-R02-B1）：**已驗證**＝本輪直接讀取的檔案、頁面或官方文件原文；**推論**＝由已驗證事實作出的合理解釋，標明可證偽條件；**UNVERIFIED**＝無法以本輪公開管道證實或證偽；**候選方案**＝未經批准不得實作。第三方整理頁的數字一律註明來源與核查日期，不冒充官方原文。

## 摘要：結論先行

| # | 工具 | 建議 | 維護風險 | 許可 | 一句話理由 |
|---|---|---|---|---|---|
| 1 | Scrapling（Python 抓取庫） | **不納入正式採集鏈；列為研究備選**（僅限公開 HTML、遵守 robots.txt／ToS 的站點；禁用反爬繞過功能） | **低**（極活躍；但單一維護者＋pre-1.0 頻繁破壞性變更為殘留風險） | BSD-3-Clause（寬鬆，允許商用） | 技術能力強，但其主打的反爬繞過功能與 CHASING 合規框架直接衝突；現行採集器已是零依賴 Node，引入 Python＋瀏覽器二進位檔亦改變架構 |
| 2 | social-media-research-skills（ScrapeCreators 技能包） | **不納入正式採集鏈；僅可作一次性人工研究輔助**（免費額度內；不申請付費、不作自動化排程） | **中**（技能 repo 僅 7 個提交；底層為商業 API，有廠商鎖定與定價變動風險） | MIT（技能包本身）；**資料層為付費商業 API**（按次計費） | 它是第三方抓取中介，用它拉 X／IG 資料並公開轉載，仍撞上 X／IG 條款禁令；免費額度 100 credits 對每小時自動採集遠遠不夠 |
| 3 | muse-grok-x-search（Grok X 搜尋技能） | **不納入正式採集鏈；僅可作一次性人工輿情輔助**（前提：用戶已有合資格訂閱且自願登入；不作行程事實來源） | **高**（單一作者、6 個提交、依賴測試版 CLI，2.x 已實證失效） | MIT（技能本身）；**使用須付費訂閱**（SuperGrok／The X Subscription）或付費 API key | 唯一走 X 官方授權路徑（Grok 內建 x_search）的工具，合規面最乾淨，但回傳的是 Grok 摘要而非原始結構化資料、單次約 26 秒、須互動登入，無法作自動化行程採集 |

**三項皆不建議進入正式採集鏈。** 現行七來源架構（官方 API／公開端點／Apify）已覆蓋 CHASING 的事實來源需求；三項工具的價值只在「一次性人工研究」層面，且各有明確的使用邊界（見 §6）。

---

## §0 既有成果對照與本輪可讀範圍

### 0.1 已讀既有成果

| 文件 | 讀取內容要點（與本任務相關者） |
|---|---|
| R06-02-採集架構審計.md | 現行採集器為零依賴 Node 單檔（`scripts/fetch-events.mjs`，約 885 行），7 來源全為 IVE 寫死；`stars: ['IVE']` 寫死；workflow env 只接 4 個變數；費用：X $0.005／條、IG／Apify $2.30／1,000 條（約 $10／月）、YouTube 免費額度 10,000 單位／天 |
| R06-03-Source-Registry.md | Source Registry 四層架構；`license_status` 規則：未核對前一律 `review_needed`；Berriz、X、YouTube 三筆原標 `verified` 已因條款衝突跡象更正為 `review_needed`；只有 `official_*` 與公開售票公告可作行程事實來源；聚合網站、粉絲站、二手轉載不收 |
| R06-07-擴展與成本評估.md | 免費優先的成本框架；YouTube 額度 4 團即滿；IG 為最大現金成本（每團約 $10／月）；與 D007「不會後續維護運營」衝突時不應擴展 |
| R-BERRIZ-R02-B1-排程稀疏研究.md | GitHub Actions 排程為 best-effort；觸發率約 8%；Berriz 公告窗口固定最新 10 條，長間隔有漏收風險 |
| R-BERRIZ-R02-B2-監測及provenance契約.md | 7 個現行來源註冊表；`license_status`：Berriz 兩來源為 `review_needed`，其餘 5 個為 `review_needed` 或未核實；監測不增加對 Berriz 的請求量 |
| R06-04-三團跨平台可行性.md（補讀） | Weverse 條款：內容僅供會員「個人、非商業使用」，禁機械存取；無公開 Weverse API；Weverse 來源在合規未獲批准前不得啟用正式採集。Bubble／FANS：付費牆／登入牆內，付費私訊內容不得採集、轉載。Berriz 條款第 1 條確認營運方為 Kakao Entertainment Corp. |
| CHASING-Berriz-合規專項-回報.md（補讀） | D26 原文（見 §5.1） |
| chasing-app clone（`chasing-app/`，HEAD `d6b4188`，2026-12-03 歸檔） | `DECISIONS.md` 僅含 D001–D016；**不含 D26、D77–D83、D84–D112**（本地 clone 過舊，不代表遠端不可讀；見 §0.2 R02 修正） |

### 0.2 本輪未能讀取的既有成果（UNVERIFIED／缺口）

| 項目 | 狀況 |
|---|---|
| 研究分支 `research/data-sources` HEAD `f060a57` | **R02 修正**：`laicheukwan/chasing-app` 為**公開 repo**，非私人 repo。R01 固定提交 `e84bb089` 的 DECISIONS.md 可經 `raw.githubusercontent.com` 免登入直接讀取（全文 916 行；D84–D112 位於 L842–916，R02 已讀回）。R01 所稱「未認證存取回 403」實為未認證 GitHub API 的限流回應（共享 NAT IP 額度耗盡，Berriz R02 A2 已證），不是 repo 私有信號。D26、D77–D83、D84–D112 的內容以固定提交讀回原文為準。 |
| Codex DATA-02／DATA-03 研究（`docs/research/2026-12-05/`） | 任務書稱位於 clone 副本 `chasing-app/` 內，但本機 clone 副本的 `docs/research/` 下**只有 `2026-12-03/` 目錄，無 `2026-12-05/` 目錄**（2026-12-08 以 `find` 核查）。DATA-03「七來源 adapter 隔離設計」內容本輪未能讀取，**不得重做、亦未重做**；本報告對 adapter 設計的引用以 R06-03 的 adapter 表為準 |
| D11 凍結 | **R02 修正**：研究分支 DECISIONS.md 可公開讀取；D11 相關原文已讀回（「HQ-PM-D11 繼續凍結，F-14 正式身份契約不得實作」；「HQ-PM-D11：V0.2 採 A 過渡，保留現有 evt:／standalone:；V0.3 以 C 結構化欄位為方向，正式契約另審」；固定提交 DECISIONS.md L913「D11 正式契約凍結」）。本報告採保守解釋不變：不改正式契約、不改正式採集器、不新增正式來源，僅作研究評估 |

---

## §1 Scrapling（Python 網頁抓取庫）

### 1.1 來源與功能定位（已驗證）

- **原始來源**：https://github.com/D4Vinci/Scrapling（公開 repo；本輪 2026-12-08 12:43 UTC 直接讀取 README 與 LICENSE）
- **作者／維護者**：Karim Shoair（GitHub 用戶 D4Vinci；README 署名 "Designed & crafted by Karim Shoair"）
- **定位**：Python Web Scraping 框架，「把快速 HTTP 請求、隱形瀏覽器、強大解析與並行爬取合進一個函式庫」。README 原文："Scrapling is a Python Web Scraping framework that brings fast HTTP requests, stealth browsers, powerful parsing, and concurrent crawling into one library."
- **建立時間**：2024-10-13（GitHub repo 資訊）
- **功能組成**（README "Key Features"，本輪直接讀取）：
  - **Fetchers**：`Fetcher`（快速 HTTP，可模仿瀏覽器 TLS 指紋、標頭、HTTP/3）；`StealthyFetcher`（Playwright／Patchright Chromium 隱形瀏覽器，支援 JavaScript 渲染、Cloudflare Turnstile／Interstitial 處理、持久 session、背景 API 擷取 `record_requests`）
  - **Parsing**：CSS、XPath、文字與 regex 選取；adaptive element tracking（網站改版後自動重新定位元素）；相似元素匹配；乾淨 Markdown 輸出
  - **Spiders**：Scrapy 風格 Spider API、並行爬取、proxy rotation、重試、AutoThrottle（依網站回應速度自動調節延遲，遇阻擋時加倍延遲或依 `Retry-After` 等待）、pause／resume、串流模式、JSON／JSONL／CSV／XML 匯出；另有 `robots_txt_obey` **可選**旗標（遵守 `Disallow`、`Crawl-delay`、`Request-rate`）
  - **其他**：MCP server（供 AI agent 使用）、Agent Skill、CLI 與互動 shell、AI 功能
- **運行需求**：Python ≥ 3.10（README 安裝節；PyPI 元數據一致）；瀏覽器 fetcher 須另裝瀏覽器二進位檔（Patchright Chromium）

### 1.2 授權（已驗證：直接讀取 LICENSE 全文）

- **授權名稱**：**BSD 3-Clause License（BSD-3-Clause）**，LICENSE 檔全文已於 2026-12-08 直接讀取；README "License" 節亦同述："This work is licensed under the BSD-3-Clause License."
- **商用限制**：BSD-3-Clause 為 OSI 核准的寬鬆授權，**允許商用、修改與再散布**，條件僅為：保留版權聲明與授權條件清單；二進位再散布須在文件／附帶材料中重現聲明；不得以版權持有人或貢獻者名義為衍生產品背書（未經書面許可）。**無 copyleft 要求，無使用費。**
- **責任免除**：授權含標準免責（不保證適銷性與特定用途適用性，持有人不對使用所致損害負責）。
- **附帶聲明**：README "Acknowledgments" 註明專案含改寫自 Parsel（BSD License）的程式碼（translator 子模組）——再散布時須一併保留該部分的授權聲明（推論：授權義務不只一份，實務上須保留 LICENSE 檔整體）。
- **免責聲明（Disclaimer，README 直接讀取）**："This library is provided for educational and research purposes only. By using this library, you agree to comply with local and international data scraping and privacy laws. The authors and contributors are not responsible for any misuse of this software. Always respect websites' terms of service and robots.txt files."
  - 注意：此聲明把合規責任完全推給使用者；它**不構成**對任何目標網站的授權，也**不改變**目標網站條款的約束力。

### 1.3 維護狀態（已驗證＋第三方整理頁）

| 指標 | 數值 | 來源與日期 |
|---|---|---|
| 最新版本 | **v0.5.3，2026-12-06 發布** | pepy.tech、followagents、anchorterminal（第三方整理頁，2026-12-08 讀取；三方一致） |
| 最近提交 | **2026-12-07**（研究日前 1 天） | opensourcedex、followagents（第三方整理頁） |
| Stars／Forks／Commits | 108,497／11,428／1,893 | GitHub repo 頁，本輪直接讀取（2026-12-08 12:43 UTC） |
| Releases／Tags | 57／57 | 同上 |
| PyPI 下載量 | 約 966,081 次／月（2026-08-14 快照） | skillfed.io（第三方整理頁；數字為 8 月快照，現值 UNVERIFIED） |
| 未結 issue 數 | 第三方整理頁稱約 5–6 個（2026-11-18 稱 5 個；2026-12 月初稱 6 個） | opensourcedex、anchorterminal（第三方）；**本輪未能直接讀取 GitHub Issues 頁，精確現值 UNVERIFIED** |
| 版本狀態 | **pre-1.0 Beta（0.5.3）**；PyPI 分類為 Development Status 4 - Beta | 第三方整理頁（ithub.directory、anchorterminal） |

- **維護風險評級：低**。理由：發布節奏極密（2026-10-17 v0.5、11-04 v0.5.1、11-29 v0.5.2、12-06 v0.5.3，約每 2–4 週一版）；最近提交距研究日僅 1 天；社群規模極大（10.8 萬 stars、1.1 萬 forks）；有測試工作流程（tests.yml，tox 多 Python 版本）與 PyPI 可信發布。
- **殘留風險（須同時記錄）**：
  - **單一維護者**：專案實質由 Karim Shoair 一人主導（作者署名唯一）；若其停更，無接班機制可驗證。
  - **pre-1.0 破壞性變更**：第三方評測（anchorterminal，2026-12-03 核查）指出 v0.4.15、v0.5、v0.5.1、v0.5.2 皆含破壞性變更，其中後兩者出現在 patch 版本；v0.5.1 曾在 patch 版破壞遠端瀏覽器連線。**此為第三方觀察，本輪未逐版重讀 changelog，列為「第三方觀察、未直接核實」。** 若未來採用，須鎖定版本（pin version）並預留升級測試。
  - **無安全政策**：同一第三方評測稱專案無 security policy（未直接核實）。依賴鏈含瀏覽器二進位檔，安全通報路徑不明確。
  - **反爬軍備競賽依賴**：其核心賣點（繞過 Cloudflare Turnstile、TLS 指紋模仿）依賴與防護方的持續對抗；防護方一改版，功能即可能失效，且失效時無 SLA。

### 1.4 對 CHASING 靜態站＋GitHub Actions 架構的適用性（推論，基於已驗證事實）

- **現況對照**：現行採集器為**零依賴 Node 單檔**（R06-02 §1.1：只用 `node:fs/promises`、`node:url`、`path`），GitHub Actions 以 Node 20 執行，每小時一次，單次成功運行約 16 秒（R-BERRIZ-R02-B1 §1.3）。Scrapling 是 **Python** 函式庫，瀏覽器模式另需 Chromium 二進位檔；接入意味著 workflow 須同時裝 Python＋`pip install scrapling`＋瀏覽器下載，或改用其 Docker 映像（`pyd4vinci/scrapling`／`ghcr.io/d4vinci/scrapling`）。**此為架構變更，須另行批准（且 D11 凍結下現階段不做）。**
- **真正適用的場景（狹窄）**：僅限「公開 HTML 頁面、且該站允許自動抓取」的通用解析，例如公司官網／藝人官網的行程頁（對應 R06-03 的 `generic-html-adapter`）。其 adaptive parsing 可降低官網改版導致解析失效的頻率；AutoThrottle 與 `robots_txt_obey` 可降低對來源的負擔。
- **不適用的場景**：
  - Berriz 兩來源：走 `svc-api.berriz.in` JSON API，不須 HTML 抓取；且 D26 禁止擴大 Berriz 存取。
  - X／YouTube：已有官方 API（X API v2、YouTube Data API v3）；以 Scrapling 抓 X／IG 網頁版直接違反 X／IG 條款（見 §1.5）。
  - IG：現行走 Apify Actor；以 Scrapling 直抓 IG 網頁版同樣違反 IG 條款，且須登入／反爬對抗。
  - Starship GraphQL：JSON 端點，不須 HTML 解析。
  - 任何須登入、付費牆、或明確禁止自動存取的來源。
- **成本**：授權本身 $0；但大規模爬取的代理、驗證碼服務與運算為自費（README 贊助商多為代理商即反映此成本結構）。對 CHASING 現況（1 團、7 來源）無成本優勢。

### 1.5 反爬對抗能力與合規邊界（已驗證原文＋推論）

- **反爬能力（README 原文，已驗證）**：
  - "Advanced stealth capabilities with `StealthyFetcher` and fingerprint spoofing. Can easily bypass all types of Cloudflare's Turnstile/Interstitial with automation."（README "Advanced Website Fetching" 節）
  - 另有 TLS 指紋模仿、HTTP/3、proxy rotation、DNS-over-HTTPS、遠端瀏覽器（CDP）連線、背景 API 擷取。
  - **此能力是本評估中最重要的合規紅線**：README 以「輕鬆繞過 Cloudflare Turnstile」為賣點宣傳。
- **合規邊界判斷**：
  - **Scrapling 本身不鼓勵／不禁止繞過存取控制的中立表述不存在**：其 README 一面宣傳繞過能力，一面以 Disclaimer 要求使用者遵守 ToS 與 robots.txt。兩者並存，責任全在使用者。**本報告的判斷是：使用其繞過功能去抓取設有存取控制的平台，即構成「繞過存取控制」，與 CHASING 合規框架衝突（見 §5）。**
  - **X**：X 服務條款明文禁止未經事先書面同意的爬取／抓取（第三方多方摘要一致，2026-10-09 生效版；官方 ToS 頁本輪未直接讀取，見 §7 U-7）。以 Scrapling 的隱形瀏覽器抓 X 網頁版，即屬該禁令範圍。
  - **Instagram**：Instagram 使用條款第 4 條禁「未經明示許可、以自動化方式存取或收集資訊」（不論是否登入）；Meta 自動化資料收集條款（2024-10-07 生效）同禁。現行 CHASING 已因此走 Apify（付費中介）而非直抓；改以 Scrapling 直抓不會改善合規地位，只會把責任從中介移回自身。
  - **Weverse／FANS／Bubble**：Weverse 條款限個人非商業使用、禁機械存取（R06-04 已驗證）；FANS／Bubble 內容在付費牆／登入牆內。**三者皆不得以 Scrapling 抓取。**
  - **Berriz**：D26 禁止擴大採集、繞過拒絕或新增端點；Scrapling 與 Berriz 無關，不得用於探測 Berriz 新端點。
  - **允許的邊界**：僅在目標站的 robots.txt 允許、且其 ToS 未禁止自動存取的前提下，以普通 HTTP 模式（`Fetcher`）抓取公開 HTML，並開啟 `robots_txt_obey`、遵守 `Crawl-delay`、限速。這是 Scrapling 唯一與 CHASING 合規框架相容的用法；但此用法下，現行 Node 內建 `fetch`＋正則解析已足夠，Scrapling 的邊際價值很低。
- **第三方觀察（未直接核實）**：anchorterminal 評測稱 Scrapling 的 MCP 工具會指示模型「設法通過 CAPTCHA」。若屬實，其 agent 技能路徑存在誘導繞過驗證的風險；本輪未讀取其 MCP 工具定義，列為 UNVERIFIED，採用前須核查。

### 1.6 小結：Scrapling

| 項目 | 結論 |
|---|---|
| 適用場景 | 公開 HTML 官網頁面的通用解析（`generic-html-adapter` 候選）；研究環境的一次性頁面結構探查 |
| 許可摘要 | BSD-3-Clause；允許商用／修改／再散布，須保留版權聲明；無使用費 |
| 維護風險 | **低**（發布極活躍、社群極大；殘留：單一維護者、pre-1.0 破壞性變更、無安全政策未核實） |
| 合規相容性 | **條件相容**：僅限遵守 robots.txt／ToS 的普通 HTML 抓取；**反爬繞過功能與 CHASING 框架不相容，禁用** |
| 是否建議納入 | **不納入正式採集鏈；列為研究備選**（見 §6.1） |

---

## §2 social-media-research-skills（社群媒體研究技能包）

### 2.1 來源與功能定位（已驗證）

- **原始來源**：https://github.com/ScrapeCreators/social-media-research-skills（公開 repo；本輪 2026-12-08 12:43 UTC 直接讀取 README）
- **提供者**：ScrapeCreators（https://scrapecreators.com），一個多平台社群媒體資料 API 供應商
- **定位**：給 AI agent 的社群媒體研究技能包，非採集器本身。README 原文："Practical AI agent skills for social media research, powered by ScrapeCreators. These skills help agents find outlier posts, mine comments, summarize transcripts, tear down competitors, analyze ad libraries, and turn public social data into useful business artifacts." 支援 Claude Code、Cursor、OpenAI Codex、GitHub Copilot、Gemini CLI、Windsurf、VS Code 等 Agent Skills 規格。
- **技能清單（README 表列，13 個）**：`outlier-post-finder`（爆款帖子）、`transcript-intelligence`（影片逐字稿分析）、`comment-mining`（留言挖掘）、`competitor-social-research`（競品社群研究）、`ad-library-teardown`（廣告庫拆解）、`trend-discovery`（趨勢發現）、`influencer-prospecting`（創作者開發）、`audience-research`（受眾研究）、`social-listening-brief`（社群聆聽簡報）、`product-demand-research`（產品需求研究）、`creator-profile-teardown`（創作者檔案拆解）、`content-repurposing`（內容再利用）、`scrapecreators-api`（原始 API 路由層）。工作流技能以 `scrapecreators-api` 為資料層。
- **設計原則（README 直接讀取）**：(1) 工作流優先、API 其次；(2) **Public-data only** — "ScrapeCreators extracts public social data. Do not promise logged-in/private data."；(3) Cited outputs — 盡可能附來源 URL；(4) Baseline-aware 分析；(5) 保留原文用語；(6) 輸出須可行動。
- **覆蓋平台（README）**：TikTok、Instagram、YouTube、Reddit、X／Twitter、LinkedIn、Facebook、Threads、Bluesky、Pinterest、Rumble、廣告庫等。第三方評測稱底層 API 覆蓋 37+ APIs、20+ 平台（含 TikTok Shop、Telegram、Twitch、Kick、Snapchat、Apple Music、Spotify 等）。
- **安裝**：`npx skills add ScrapeCreators/social-media-research-skills`；**使用前須設定 `SCRAPECREATORS_API_KEY`**（README "Setup" 節）。

### 2.2 授權（已驗證＋須區分兩層）

- **技能包本身**：**MIT License**（GitHub repo 資訊；repo 含 `LICENSE` 檔）。MIT 為寬鬆授權，允許商用、修改、再散布，條件僅為保留版權與授權聲明。**技能包的 MIT 授權不延伸至其資料層。**
- **資料層（ScrapeCreators API）**：商業服務，非開源。須註冊帳號取得 API key（`x-api-key` 標頭），按 credit 計費（見 §2.3）。其服務條款與資料使用授權本輪未直接讀取（見 §7 U-8）；**不得假設 MIT 授權涵蓋 API 回傳的資料**——API 回傳的是各平台的公開貼文／留言／逐字稿，其轉載權利仍受各平台條款約束（見 §2.5）。
- **關鍵區分**：此技能包的「許可」須分兩層回答——程式碼層 MIT（無問題），資料層為付費商業 API＋各平台條款（有問題）。只看 MIT 會誤判。

### 2.3 是否需金鑰／付費、速率限制（已驗證＋第三方核實）

- **金鑰**：**需要**。`SCRAPECREATORS_API_KEY`，於 scrapecreators.com 取得；註冊須 Google 或 Microsoft OAuth（第三方評測稱無 email＋密碼註冊）。**本次未申請 key（任務禁止）。**
- **付費模式（第三方整理頁核實，官方定價頁本輪未逐項重讀）**：credit 制、按次計費、無訂閱、credits 永不過期、無信用卡即可開通免費額度。
  | 層級 | 價格 | Credits | 每 1,000 次請求 |
  |---|---|---|---|
  | Free | $0 | 100 | — |
  | Freelance | $47（一次性 pack） | 25,000 | $1.88 |
  | Business | $497（一次性 pack） | 500,000 | $0.99 |
  | Enterprise | 客製 | 1M+ | 客製 |
  數字來源：ugcroster（2026-10-01 對照 scrapecreators.com 與 docs.scrapecreators.com 核實）、awesome.tools（2026-11-21 核查）、alternativer.org（2026-11 核查）、skeletonkey.run（2026-10-25）；四方在層級與單價上一致。
- **免費額度 bonus 爭議（UNVERIFIED）**：第三方來源對免費層可領取的 bonus credits 說法不一——ugcroster／skeletonkey 稱「最高 7,000」，awesome.tools／alternativer 稱「最高 1,200」。官方定價頁本輪未直接讀取，**bonus 數字列為 UNVERIFIED**；但無爭議的是免費基礎額度僅 100 credits。
- **計費細節（第三方技能文件一致）**：多數端點 1 請求＝1 credit；少數端點較貴（例如 TikTok 受眾人口統計 26 credits）；分頁端點按頁計費（拉 5 萬追蹤者不是 1 credit，而是每頁 1 credit）；cache hit（`cache_max_age` 1d–30d 內）為 0 credit；回應多含 `credits_remaining` 欄位。
- **速率限制**：**無帳號級速率／併發上限**（供應商自稱 "No rate limits"；第三方評測一致引述，建議併發保持在 500 以下）。唯一的節流是 credit 餘額。另有 29 秒請求逾時（AWS Lambda 限制，第三方技能文件稱多數請求約 3 秒完成）。
- **對 CHASING 規模的試算（推論）**：現行 IG 來源每月約 4,320 次請求（R06-02 §1.6）；若改走 ScrapeCreators，以 Freelance 單價 $1.88／1k 計約 $8.12／月，與現行 Apify 約 $10／月同量級，**無成本優勢**；而免費層 100 credits 在每小時自動採集下數日即耗盡。**免費優先原則下，此工具無法支撐自動化採集，只能作一次性研究。**

### 2.4 維護狀態（已驗證）

| 指標 | 數值 | 來源與日期 |
|---|---|---|
| 建立時間 | 2026-06-06 | GitHub repo 資訊 |
| Commits | **僅 7 個** | GitHub repo 頁，本輪直接讀取 |
| Stars／Forks | 9,056／365 | 同上 |
| Releases／Tags | 0／0 | 同上 |
| 技能數 | 13（README 表列） | 同上 |
| 底層 API 活躍度 | 供應商稱每日 1,000 萬＋請求、98.2% 成功率（2026-10-01 第三方核實引述）；另有官方 MCP server、CLI、OpenAPI spec、狀態頁 | 第三方評測（ugcroster）；**供應商自稱數字，本輪未獨立核實** |

- **維護風險評級：中**。理由：
  - 技能 repo 本身極薄（7 個提交、0 個 release）：作為「技能包」，其內容更新頻率低，API 端點增減時技能文件可能滯後；repo  star 數高但提交數極低，顯示其為「發布後少動」的靜態包，而非持續演進的專案。
  - 底層是**商業 API**：維護責任在供應商；供應商若調整定價、端點或停運，CHASING 無替代路徑（廠商鎖定）。免費層與定價皆可由供應商單方更改。
  - 同類競品分化：同一概念另有 ScrapeAtlas／socialcrawl 等高度相似的技能包（本輪搜尋同時返回），顯示此賽道無單一權威維護者，選型須承擔供應商更替風險。
  - 正面因素：供應商提供 MCP server、CLI、官方 Agent Skill（`ScrapeCreators/agent-skills`）與文件站，商業支援路徑完整；技能包本身為純 Markdown 工作流，損壞面小。
- **最後提交日期**：本輪未能直接讀取 commits 頁，**UNVERIFIED**（見 §7 U-9）。

### 2.5 與 Berriz／Weverse／FANS 條款的衝突點（已驗證事實＋推論）

- **「公開資料」不等於「可自動採集並公開轉載」**：技能包的 "Public-data only" 原則只說明資料來源是公開頁面，不解決各平台條款對自動化收集的禁令。以下衝突按平台分述：
  - **X**：X 服務條款明文禁止未經事先書面同意的爬取／抓取（見 §1.5；第三方多方摘要一致）。ScrapeCreators 是第三方抓取中介，不是 X 官方 API；**透過中介抓取並不比自己抓取更合規**——禁令針對的是「未經同意的抓取」行為本身，而非抓取工具的歸屬。CHASING 現行 X 來源走官方 X API v2（付費 $0.005／條），是唯一已合規的路徑；ScrapeCreators 不能取代它。
  - **Instagram**：IG 使用條款禁未經明示許可的自動化收集（見 §1.5）；Meta 自動化資料收集條款同禁。現行 CHASING 以 Apify 付費中介拉 IG 已屬灰色地帶（R06-03 將 `instagram-ivestarship` 標為 `degraded`，註明「非官方抓取風險」）；改用 ScrapeCreators 只是換一家中介，合規地位不變。
  - **Weverse**：ScrapeCreators 覆蓋平台清單中**無 Weverse**（README 與第三方端點清單皆無）。此技能包對 Weverse 毫無幫助；且 Weverse 條款限個人非商業使用、禁機械存取（R06-04），任何抓取中介皆不得用於 Weverse。
  - **FANS／Bubble**：內容在付費牆／登入牆內；技能包自稱不承諾登入／私人資料（"Do not promise logged-in/private data"），故**無法**用作 FANS／Bubble 來源；付費私訊內容不得採集、轉載（R06-04）。
  - **Berriz**：覆蓋平台清單中**無 Berriz**；且 D26 禁止擴大 Berriz 存取、禁止新增端點。此技能包與 Berriz 無關。
  - **YouTube**：覆蓋 YouTube（含逐字稿、留言）；但 CHASING 現行 YouTube 來源走官方 Data API v3 免費額度，已合規且免費，ScrapeCreators 無優勢；其逐字稿功能對行程事實無直接用途。
- **資料可追溯性**：正面——技能包設計原則要求 cited outputs（附來源 URL）；API 回傳平台原生 JSON（第三方評測稱 "returns the platform's own JSON, faithfully"）。但其工作流產物是行銷研究報告（爆款分析、留言挖掘、競品簡報），**不是結構化行程事件**；無 `since_id` 游標、無事件去重、無時區模型，與 R-BERRIZ-R02-B2 的 provenance 契約（來源嘗試記錄、去重關係、來源新鮮度）無法對接。**推論**：即使合規，其輸出亦須人工轉譯才能進入 `events.json`，不適合作自動化事實來源。

### 2.6 小結：social-media-research-skills

| 項目 | 結論 |
|---|---|
| 適用場景 | 一次性人工研究：競品對標、爆款／留言／逐字稿分析、趨勢與輿情抽查（行銷研究用途，非行程事實採集） |
| 許可摘要 | 技能包 MIT（寬鬆）；**資料層為商業 API，須 key、按 credit 付費**；免費層僅 100 credits；API 回傳資料的轉載權仍受各平台條款約束 |
| 維護風險 | **中**（技能 repo 僅 7 提交；底層商業 API 活躍但有廠商鎖定與定價變動風險） |
| 合規相容性 | **不相容於自動化行程採集**：X／IG 條款禁令不因「經第三方中介」而解除；Weverse／FANS／Berriz 皆不在其覆蓋範圍或明文禁止 |
| 是否建議納入 | **不納入正式採集鏈；僅可作一次性人工研究輔助**（見 §6.2） |

---

## §3 muse-grok-x-search（Grok X 搜尋）

### 3.1 來源與功能定位（已驗證）

- **原始來源**：https://github.com/kgmkm/muse-grok-x-search（公開 repo；本輪 2026-12-08 12:43 UTC 直接讀取 README 與 SKILL.md）
- **作者**：kgmkm（單一作者；repo 僅 6 個提交）
- **定位**：為 Muse 補上 X 搜尋能力的專用技能。README 原文："A dedicated skill that adds **X (formerly Twitter) search** to Muse. Out of the box, Muse's social search covers Instagram, Facebook and Threads — but not X. This skill calls the CLI of xAI's coding agent **Grok Build** from Muse, and uses its built-in `x_search` tool to search public posts on X."
- **組成**：僅兩個檔案——`SKILL.md` 與 `skill.yaml`（另有 `docs/terms-research.md` 條款研究（日文）、`docs/findings.md`、README.ja.md）。技能本身不含程式碼、不呼叫 X API，而是**呼叫 Grok Build CLI**，由 Grok 執行內建 `x_search`。
- **唯讀設計（SKILL.md 直接讀取）**：搜尋提示詞須明文禁止一切寫入行為（發文、回覆、按讚、轉發、追蹤），技能僅供研究。
- **實測紀錄（README）**：作者於 2026-11-01 在自有 Muse VM 上端到端驗證：以 X Premium 帳號經 device-code 登入至完成搜尋；一次範圍搜尋約 26 秒。
- **條款審查**：作者在發布前審查了 X／xAI 條款及類似工具（SearXNG 前 Twitter 引擎）消失的歷史，於 2026-11-02 決定發布可接受；研究與理由載於 `docs/terms-research.md`（日文；**本輪未逐字讀取該文件，僅引用 README 的摘要陳述**）。

### 3.2 授權（已驗證）

- **技能本身**：**MIT License**（GitHub repo 資訊；repo 含 `LICENSE` 檔；README "License" 節同述）。
- **底層服務**：Grok Build（xAI 官方 coding agent）及其 `x_search` 工具，屬 xAI 訂閱服務，非開源。技能 MIT 授權僅覆蓋技能文件本身，不覆蓋 Grok 服務或 X 資料。
- **商用限制**：技能文件 MIT，無商用限制；但實際使用受 xAI 訂閱條款與 X 服務條款約束（見 §3.5）。

### 3.3 是否需金鑰／付費、速率限制（已驗證＋第三方核實）

- **金鑰／訂閱（二選一，README "Requirements" 節）**：
  - (a) 可使用 Grok Build 的帳號：SuperGrok／X Premium 家族方案；或
  - (b) `XAI_API_KEY`（xAI 開發者 API key）。
  - **本次未申請任何 key（任務禁止），亦未登入任何帳號。**
- **付費（訂閱路線）**：**需要付費訂閱**。搜尋消耗 Grok Build 訂閱額度（SKILL.md "Cost and limits"："Searches draw on the user's Grok subscription pool, so keep calls infrequent, scoped and low-effort"）。訂閱價格背景（第三方核查，官方定價頁本輪未直接讀取）：
  - SuperGrok **已不再向新用戶單獨出售**；xAI 已將其併入 The X Subscription（2026-10-12 推出）。新用戶方案（第三方於 2026-11-13／12-07 核查 x.ai 定價頁）：Plus $8／月、Premium $30／月、Super $100／月、Ultra $200／月（年繳約 2 個月免費；未含稅）。
  - 既有 SuperGrok 訂閱（$30／月）據稱可繼續使用，轉換為非強制（第三方說法，未直接核實）。
  - **對 CHASING 預算的意義（推論）**：用戶月預算 ¥200（約 US$28，R06-04 換算口徑）；最接近原 SuperGrok 的 Premium $30／月**已超過月預算**，且會與現行 X／Apify 成本疊加。**免費優先原則下，訂閱路線不相容。**
- **付費（API key 路線，第三方核查）**：xAI 開發者 API 為預付制；X Search 工具費 $5／1,000 posts、$10／1,000 profiles，另計 token 費（grok-4.7：$2／百萬 input tokens、$6／百萬 output tokens；提示達 200K tokens 時整單雙倍計費）。數字來源：workinsiders（2026-11-19 核查 xAI API 定價頁）、troiana.net、intelsi.si（2026-12-03 複核）；**官方定價頁本輪未直接讀取**，啟用前須重核。
- **速率限制**：
  - **Grok Build 訂閱額度內的 x_search 上限：UNVERIFIED**。xAI 未公開 Grok Build 訂閱的 x_search 次數上限；SKILL.md 只稱「消耗訂閱額度」「保持低頻、範圍小」。**不得以數字承諾。**
  - API 路線的速率限制（第三方核查）：按累計消費分級（Tier 0 預設 $0：150 requests／秒、50M tokens／分鐘；Tier 4 $5,000：500 requests／秒、100M tokens／分鐘）。此為模型呼叫限制，非 x_search 專屬上限。
  - **實測延遲**：一次範圍搜尋約 26 秒（作者 2026-11-01 實測）；範圍越廣越慢。**不適合每小時自動化排程。**
- **登入與會話（SKILL.md 直接讀取）**：
  - 首次使用須 device-code 登入：Muse 啟動 `grok login --device-code`，用戶在自有裝置上以自有 X 帳號批准；憑證只存於自有環境；**不得索取、輸入或列印用戶 X 密碼、一次性碼或 `~/.grok/auth.json`**。
  - **會話反覆過期**：作者環境中須重複重新認證（例如 2026-11-03、11-12、11-17）。每次搜尋前須以 `grok models` 檢查登入狀態。**此為無人值守自動化的致命缺陷：GitHub Actions 無法互動完成 device-code 登入。**
  - **版本斷裂（SKILL.md 直接讀取，作者 2026-12-01 實證）**：**不得使用 Grok Build 2.x（"unified" builds）**——2.0.1 pre-release 與 2.0.5 release 的 XSearch 失敗，報錯 "X search is not available for this account"；因 2.x 登入走 cursor.com，權益改由 Cursor 端判定。須停留在獨立 1.x CLI（1.0.97 已驗證可用），且不得讓更新遷移至 unified 通道。

### 3.4 維護狀態（已驗證）

| 指標 | 數值 | 來源與日期 |
|---|---|---|
| 建立時間 | 2026-11-03 | GitHub repo 資訊 |
| Commits | **僅 6 個** | GitHub repo 頁，本輪直接讀取 |
| Stars／Forks | 624／88 | 同上 |
| Releases／Tags | 0／0 | 同上 |
| 最後推送 | **2026-11-23**（研究日前 15 天） | awesomeopensource（第三方整理頁，2026-12-08 前後爬取） |
| 上游依賴 | Grok Build CLI（測試版；作者註明 "Grok Build is in beta, so its specifications and eligible plans may change"） | README "Notes" 節 |

- **維護風險評級：高**。理由：
  - **單一作者、極薄歷史**：repo 建立僅 5 週、6 個提交、最後推送 15 天前；無 release、無多維護者跡象。
  - **上游已實證斷裂**：Grok Build 2.x 在 2026-12-01 已實證使本技能失效；上游為測試版，規格與合資格方案可能隨時變更，技能作者只能被動跟隨。
  - **會話不穩定**：兩週內三次須重新認證，顯示登入態不可靠；對任何排程用途皆不可接受。
  - **正面因素**：技能本身只有兩個檔案，損壞面極小；作者有實測紀錄與條款研究文件，文件品質高於一般個人技能。

### 3.5 適用場景與資料可追溯性（已驗證）

- **適用場景（README／SKILL.md）**：查詢 X 上對某產品／帖子／公告／事件的即時反應、早期回饋與 bug 報告、新聞發布後的第一反應、追蹤特定帳號的發文。**皆為「輿情反應查詢」，不是「行程事實採集」。**
- **資料可追溯性：部分可追溯，但不足以作事實來源**：
  - 正面：每條帖子回傳日期、帳號、簡短摘要與直接 x.com URL；SKILL.md 要求「誠實回答找不到、不得編造帖子」；README 明言 "Search results are summaries produced by Grok. For important decisions, always check the original posts via their URLs"。
  - 限制：**回傳的是 Grok 的摘要，不是原始貼文全文，也不是結構化資料**——無 tweet ID 欄位、無 `since_id` 游標、無機器可讀的時間戳格式、無去重鍵。無法對接 R-BERRIZ-R02-B2 的 provenance 契約（來源嘗試記錄、去重關係、來源新鮮度），亦無法直接生成 `events.json` 條目。**推論**：任何以此工具發現的行程線索，皆須人工點開原始 URL 核對後再以人工檔補錄，不得直接進入自動管線。
  - 範圍：僅覆蓋 X 公開帖子；不覆蓋 Berriz、Weverse、FANS、IG、YouTube。
- **合規面（相對最乾淨）**：此工具走 xAI 官方提供的 `x_search`（X 官方資料路徑，經 Grok 授權），而非自行抓取 X 網頁；作者亦已做條款審查（2026-11-02）。在三項工具中，**只有此項不涉及繞過存取控制或第三方抓取**。但其合規地位仍繫於用戶自有訂閱的合規使用（僅供研究、唯讀），且 X 資料的公開轉載仍須遵守 X 條款對內容使用的限制（本輪未逐條核實 X 內容轉載條款，見 §7 U-7）。

### 3.6 小結：muse-grok-x-search

| 項目 | 結論 |
|---|---|
| 適用場景 | 一次性人工輿情查詢：X 上對公告／事件的反應、特定帳號動態追蹤 |
| 許可摘要 | 技能 MIT；**使用須付費訂閱**（The X Subscription Premium $30／月起，第三方核查）或付費 API key（X Search $5／1,000 posts＋token 費，第三方核查） |
| 維護風險 | **高**（單一作者、6 提交、最後推送 2026-11-23；上游測試版 CLI 2.x 已實證失效；會話反覆過期） |
| 合規相容性 | **走官方授權路徑，相容於研究用途**；但不適合作自動化採集（須互動登入），且回傳摘要不適合作行程事實來源 |
| 是否建議納入 | **不納入正式採集鏈；僅可作一次性人工輿情輔助**（見 §6.3） |

---

## §4 橫向比較總表

| 維度 | 1. Scrapling | 2. social-media-research-skills | 3. muse-grok-x-search |
|---|---|---|---|
| 性質 | Python 抓取框架（函式庫） | AI agent 技能包（Markdown 工作流）＋商業 API 資料層 | Muse 專用技能（2 個檔案）＋ Grok Build CLI |
| 原始來源 | github.com/D4Vinci/Scrapling | github.com/ScrapeCreators/social-media-research-skills | github.com/kgmkm/muse-grok-x-search |
| 授權（程式碼層） | BSD-3-Clause（已驗證） | MIT（已驗證） | MIT（已驗證） |
| 商用限制 | 無使用費；須保留聲明 | 技能 MIT；**資料層付費** | 技能 MIT；**使用須付費訂閱／API key** |
| 需金鑰／付費 | 否（授權 $0；代理／驗證碼自費） | **是**（API key；免費 100 credits，之後 $1.88／1k） | **是**（訂閱 $30／月起，或付費 API key） |
| 速率限制 | 無（自架；受目標站限流） | 無帳號級上限；credit 餘額為唯一節流 | 訂閱額度上限 UNVERIFIED；單次約 26 秒 |
| 最新版本／發布 | v0.5.3（2026-12-06） | 無 release；repo 7 提交 | 無 release；最後推送 2026-11-23 |
| 維護風險 | **低** | **中** | **高** |
| 覆蓋平台 | 任意公開 HTML 站 | TikTok／IG／YT／X／FB／Threads 等 20+ 平台（無 Weverse／Berriz／FANS） | 僅 X 公開帖子 |
| 資料形態 | 原始 HTML／抽取欄位 | 平台原生 JSON（經中介） | **Grok 摘要**（非原始全文） |
| 可追溯性 | 高（自抓自記，可完整記錄） | 中（附來源 URL；但經第三方中介） | 低（摘要＋URL；須人工點開核對） |
| 反爬／繞過 | **主打繞過 Cloudflare Turnstile** | 中介代抓（繞過責任在供應商） | 無（走官方 x_search） |
| 適配 CHASING 架構 | 須引入 Python＋瀏覽器（架構變更） | 須 API key＋付費（架構不變，但新增外部依賴） | 須互動登入（**無法進 GitHub Actions**） |
| 行程事實來源 | 否（僅 HTML 解析） | 否（行銷研究輸出） | 否（輿情摘要） |
| 建議 | 研究備選 | 一次性人工研究輔助 | 一次性人工輿情輔助 |

---

## §5 與 CHASING 合規框架的相容性總判

### 5.1 框架基準（已驗證事實，見 §0.1）

| 框架要素 | 內容 | 來源 |
|---|---|---|
| D26（Berriz 維持現況） | "Berriz 維持現況；未取得授權，合規風險仍未解除，**不得擴大採集、繞過拒絕或新增端點**。" | CHASING-Berriz-合規專項-回報.md 引 research 分支 DECISIONS.md D26 原文 |
| Weverse／FANS 自動化禁令 | Weverse 條款：內容僅供會員個人非商業使用、禁機械存取；無公開 API；合規未獲批准前不得啟用正式採集。Bubble／FANS：付費牆／登入牆內，付費私訊不得採集、轉載 | R06-04 §3.2.2、§7 |
| D11 凍結 | **R02 已核實原文**（§0.2）：D11 繼續凍結，F-14 正式身份契約不得實作；V0.2 採 A 過渡，V0.3 以 C 結構化欄位為方向。本報告採保守解釋不變：不改正式契約、不改正式採集器、不新增正式來源 | 固定提交 e84bb089 的 DECISIONS.md 公開讀回 |
| 免費優先 | 用戶月預算 ¥200（約 US$28）；現行免費來源（Berriz、Starship、官網）為零邊際成本；付費來源須計入預算 | MEMORY.md；R06-04 §3.1；R06-07 |
| 來源准入規則 | 只有 `official_*` 與公開售票公告可作行程事實來源；聚合網站、粉絲站、二手轉載不收；`license_status` 未核對前一律 `review_needed` | R06-03 §1.2、§3 |
| D77–D83（資料工程移交 Codex） | 任務給定；InstaBox 本輪只作研究，不作工程實作 | 任務書 |

### 5.2 逐項相容性判斷

| 框架要素 | Scrapling | social-media-research-skills | muse-grok-x-search |
|---|---|---|---|
| D26（Berriz 不擴大、不繞過、不新增端點） | **相容（若不用於 Berriz）**：Scrapling 與 Berriz 無關；但**嚴禁**以其探測 Berriz 新端點或繞過任何存取控制 | **相容（若不用於 Berriz）**：其覆蓋清單無 Berriz；不得以其新增 Berriz 資料路徑 | **相容**：僅查 X，與 Berriz 無關 |
| Weverse／FANS 自動化禁令 | **不相容（若用於 Weverse／FANS）**：其隱形瀏覽器＋繞過功能正是禁令所指的機械存取；**禁用於 Weverse／FANS／Bubble** | **不相容（若用於 Weverse／FANS）**：覆蓋清單無 Weverse；FANS／Bubble 為登入／付費牆內容，技能自稱不承諾此類資料 | **無關**：僅查 X，不觸及 Weverse／FANS |
| D11 凍結 | **現階段不相容於任何實作**：接入須改 workflow（加 Python＋瀏覽器）與採集器，屬正式變更，凍結下不做 | **現階段不相容於正式接入**：正式接入須新增 API key 與付費依賴，屬正式變更；一次性人工研究不在凍結範圍內（不改正式檔案） | **現階段不相容於正式接入**：無法進 Actions；一次性人工使用不改正式檔案 |
| 免費優先（月預算 ¥200） | **相容**：授權 $0；但代理／驗證碼等實作成本若發生，須另計預算 | **部分相容**：免費層 100 credits 僅供一次性研究；自動化採集每月約 $8 起，須佔用預算且無優勢 | **不相容（訂閱路線）**：Premium $30／月已超月預算；API 路線按量計費，一次性低頻查詢尚可，經常使用即超支 |
| 來源准入（僅 official／公開售票公告） | **條件相容**：僅限官方公開 HTML 且允許抓取者；X／IG／Weverse 網頁版皆不在准入範圍 | **不相容於事實來源**：其輸出為行銷研究，非官方行程事實；且經第三方中介，非 `official_*` | **不相容於事實來源**：其輸出為輿情摘要，非官方行程事實；但可作線索發現（須以官方來源核對） |

### 5.3 總判

- **三項工具皆不違反 D26 本身**（皆與 Berriz 無直接關係），但**皆不得用於擴大 Berriz 存取**。
- **Scrapling 的反爬繞過功能與 Weverse／FANS 禁令及 X／IG 條款直接衝突**，是三項中合規風險最高的「能力」；其合規使用範圍被壓縮到「公開 HTML 官網」一隅，而該處現行 Node 方案已足夠。
- **ScrapeCreators 技能包的最大誤判風險**在於「MIT 授權」與「公開資料」兩句話會讓人以為合規無虞；實際上資料層是商業抓取中介，X／IG 條款禁令不因中介而解除。
- **muse-grok-x-search 是三項中合規面最乾淨的**（走 xAI 官方 x_search），但其維護風險最高、成本不相容免費優先、且輸出形態不適合作事實來源。

---

## §6 建議：是否納入研究工具鏈

### 6.1 Scrapling —— 不納入正式採集鏈；列為研究備選

- **決策**：**不納入**正式採集鏈（`fetch-events.mjs`、workflow、Source Registry 皆不動）。
- **列為研究備選的條件**（全部滿足方可於研究環境使用）：
  1. 僅用於公開 HTML 頁面（例如公司官網／藝人官網行程頁的結構探查），且該站 robots.txt 允許、ToS 未禁止自動存取；
  2. 開啟 `robots_txt_obey`、遵守 `Crawl-delay`、限速（AutoThrottle），不對來源造成負擔；
  3. **禁用** `StealthyFetcher` 的 Cloudflare 繞過、TLS 指紋模仿、proxy rotation 等反爬功能；禁用任何 CAPTCHA 處理；
  4. 目標站清單須事先經合規核查並登記於 Source Registry（`license_status` 不得為 `review_needed` 時啟用）；
  5. 版本鎖定（pin version），因 pre-1.0 頻繁破壞性變更。
- **不採用的理由**：現行 Node 零依賴方案已覆蓋公開 HTML 解析；引入 Python＋瀏覽器二進位檔是架構變更（D11 凍結下不做）；其主打能力在 CHASING 合規框架下禁用，剩餘價值很低。

### 6.2 social-media-research-skills —— 不納入正式採集鏈；僅可作一次性人工研究輔助

- **決策**：**不納入**正式採集鏈；不寫入 Source Registry 作為來源；不作自動化排程。
- **允許的一次性人工研究用途**（須同時滿足）：
  1. 僅在免費額度（100 credits）內使用，**不申請付費、不購買 credits**（本次亦未申請 key）；
  2. 僅用於行銷研究類問題（競品對標、爆款／留言／趨勢抽查），不用於行程事實採集；
  3. 不查詢 Weverse／FANS／Bubble／Berriz 相關內容；X／IG 查詢結果僅作線索，事實須以官方來源核對，不得直接轉載為行程；
  4. 每次使用前確認免費餘額（回應含 `credits_remaining`），用罄即停，不升級。
- **不採用的理由**：X／IG 條款禁令不因中介而解除；免費額度無法支撐自動化；其輸出形態（行銷報告）與 provenance 契約無法對接；技能 repo 維護薄弱且有廠商鎖定。

### 6.3 muse-grok-x-search —— 不納入正式採集鏈；僅可作一次性人工輿情輔助

- **決策**：**不納入**正式採集鏈；不作行程事實來源；不作自動化排程。
- **允許的一次性人工用途**（須同時滿足）：
  1. 僅在用戶**已有**合資格訂閱（或已有 `XAI_API_KEY`）且**自願**完成 device-code 登入的前提下使用；**不為此工具新購訂閱**（與免費優先衝突）；
  2. 僅用於輿情查詢（X 上對公告／事件的反應、特定帳號動態）；
  3. 回傳摘要僅作線索，重要事實一律點開原始 x.com URL 核對後再以人工檔補錄；
  4. 停留在 Grok Build 1.x（1.0.97 已驗證），不得升級至 2.x unified builds；會話過期時視為常態，不以自動化規避登入。
- **不採用的理由**：維護風險高（單一作者、上游測試版已實證斷裂）；須互動登入，無法進 GitHub Actions；單次約 26 秒且回傳摘要，不適合作結構化事實採集；訂閱成本超過月預算。

### 6.4 若日後要重新評估，觸發條件

| 工具 | 重新評估的觸發條件（任一成立即可重評，仍須批准） |
|---|---|
| Scrapling | 發布 1.0 穩定版且破壞性變更停止；或新增一位藝人，其官網為複雜 JS 渲染頁且 robots.txt／ToS 明確允許抓取，而 Node 方案無法解析 |
| social-media-research-skills | 供應商取得 X／IG 官方授權合作（或平台條款放寬）；或技能 repo 出現持續維護紀錄（release＋定期提交）且免費額度大幅提高 |
| muse-grok-x-search | Grok Build 脫離 beta 且 2.x 恢復 x_search；或出現多維護者／持續 release；或用戶已有訂閱且有經常性輿情查詢需求 |

---

## §7 UNVERIFIED 清單（無法核實，不得推測填補）

| # | 事項 | 說明 |
|---|---|---|
| U-1 | 研究分支 HEAD `f060a57` 與 DECISIONS.md D01–D112 原文 | **R02 已結案**：`laicheukwan/chasing-app` 為公開 repo；固定提交 `e84bb089` 的 DECISIONS.md 全文 916 行可免登入讀取，D84–D112（L842–916）已讀回；403 實為未認證 API 限流，非私有信號。**須區分**：公開的是 chasing-app；私人的是證據倉 `laicheukwan/chasing-evidence`。 |
| U-2 | Codex DATA-02／DATA-03 研究內容 | 本機 clone 副本無 `docs/research/2026-12-05/` 目錄；DATA-03 adapter 隔離設計未讀取 |
| U-3 | D11 凍結的原文與凍結範圍 | **R02 已結案**：DECISIONS.md 原文可公開讀取（見 §0.2 修正）；D11 凍結及 V0.2 採 A／V0.3 以 C 為方向已讀回。保守解釋維持不變。 |
| U-4 | Scrapling 未結 issue 精確現值 | 第三方整理頁稱約 5–6 個；GitHub Issues 頁本輪未直接讀取 |
| U-5 | Scrapling pre-1.0 破壞性變更、無安全政策、MCP 工具指示通過 CAPTCHA | 皆為第三方評測（anchorterminal）觀察，本輪未逐項重讀 changelog／SECURITY／MCP 工具定義 |
| U-6 | ScrapeCreators 免費層 bonus credits（1,200 vs 7,000） | 第三方來源說法不一；官方定價頁本輪未直接讀取 |
| U-7 | X 服務條款、Instagram 使用條款、Meta 自動化資料收集條款的官方原文 | 本輪引用第三方多方摘要（措辭一致）；官方條款頁本輪未直接逐字讀取；X 內容轉載條款亦未逐條核實 |
| U-8 | ScrapeCreators API 服務條款與資料使用授權全文 | 本輪未直接讀取；不得假設 MIT 授權涵蓋 API 回傳資料 |
| U-9 | ScrapeCreators 技能 repo 最後提交日期 | 本輪未能直接讀取 commits 頁 |
| U-10 | muse-grok-x-search 最後推送日期（2026-11-23） | 第三方整理頁（awesomeopensource）說法；repo 頁本輪讀取時未顯示日期 |
| U-11 | Grok Build 訂閱額度內的 x_search 次數上限 | xAI 未公開；SKILL.md 只稱「消耗訂閱額度」 |
| U-12 | The X Subscription／xAI API 定價（Plus $8／Premium $30／Super $100／Ultra $200；X Search $5／1,000 posts） | 第三方於 2026-11／12 月核查 x.ai 定價頁；官方定價頁本輪未直接讀取，啟用前須重核 |
| U-13 | Scrapling PyPI 下載量現值 | 僅有 2026-08-14 快照（約 966K／月）；現值未核實 |
| U-14 | muse-grok-x-search `docs/terms-research.md` 全文 | 日文文件，本輪未逐字讀取，僅引用 README 的摘要陳述 |
| U-15 | ScrapeCreators 供應商自稱營運數字（每日 1,000 萬＋請求、98.2% 成功率） | 供應商自稱，第三方引述；本輪未獨立核實 |

---

## §8 原始來源 URL 及證據

### 8.1 本輪直接讀取（2026-12-08）

| # | 來源 | URL | 讀取內容 |
|---|---|---|---|
| E-1 | Scrapling GitHub repo | https://github.com/D4Vinci/Scrapling | README 全文（功能、反爬宣傳、Disclaimer）、repo 資訊（建立 2024-10-13、1,893 commits、108,497 stars、11,428 forks、57 releases、BSD-3-Clause） |
| E-2 | Scrapling LICENSE | https://github.com/D4Vinci/Scrapling/blob/main/LICENSE | BSD 3-Clause License 全文 |
| E-3 | ScrapeCreators 技能包 repo | https://github.com/ScrapeCreators/social-media-research-skills | README 全文（13 技能、Setup 須 API key、設計原則）、repo 資訊（建立 2026-06-06、7 commits、9,056 stars、365 forks、MIT） |
| E-4 | muse-grok-x-search repo | https://github.com/kgmkm/muse-grok-x-search | README 全文（功能、需求、實測、條款審查決策）、repo 資訊（建立 2026-11-03、6 commits、624 stars、88 forks、MIT、含 LICENSE） |
| E-5 | muse-grok-x-search SKILL.md | https://github.com/kgmkm/muse-grok-x-search/blob/main/SKILL.md | 2.x 失效實證、登入與會話過期、搜尋模式、成本與限制、fallback |

### 8.2 第三方整理頁（交叉核實用，非官方原文）

| # | 來源 | URL | 用途與核查日期 |
|---|---|---|---|
| T-1 | pepy.tech（Scrapling） | https://pepy.tech/projects/scrapling | 最新版 v0.5.3（2026-12-06） |
| T-2 | followagents（Scrapling） | https://followagents.com/en/agents/scrapling | 最近提交 2026-12-07；v0.5.3（2026-12-06） |
| T-3 | opensourcedex（Scrapling 比較） | https://opensourcedex.com/compare/scrapling-vs-cloakbrowser | 最後推送 2026-12-07；約 6 個未結 issue |
| T-4 | anchorterminal（Scrapling 評測） | https://www.anchorterminal.com/tools/scrapling | pre-1.0 Beta、patch 版破壞性變更、無安全政策、MCP 工具指示通過 CAPTCHA（2026-12-03 核查） |
| T-5 | skillfed.io（Scrapling） | https://skillfed.io/packages/scrapling.md | PyPI 下載量快照（2026-08-14）、BSD-3-Clause |
| T-6 | ugcroster（ScrapeCreators 定價） | https://www.ugcroster.com/blog/scrape-creators-pricing-explained | 定價層級（2026-10-01 對照官方站核實）、無速率上限、按頁計費 |
| T-7 | awesome.tools（ScrapeCreators） | https://awesome.tools/apps/scrapecreators | 定價（2026-11-21 核查）、免費層 bonus 1,200 說法 |
| T-8 | alternativer.org（ScrapeCreators） | https://alternativer.org/products/scrapecreators | 定價（2026-11 核查）、免費層 bonus 1,200 說法 |
| T-9 | skeletonkey.run（ScrapeCreators） | https://skeletonkey.run/apis/scrapecreators/ | 定價（2026-10-25）、免費層 bonus 7,000 說法 |
| T-10 | ScrapeCreators API 技能文件（第三方 repo 轉載） | https://github.com/zng8418/skills/blob/HEAD/skills/berthelol/scrapping/SKILL.md | credit 計費、無速率上限、29 秒逾時 |
| T-11 | awesomeopensource（muse-grok-x-search） | https://staging.awesomeopensource.com/project/kgmkm/muse-grok-x-search | 最後推送 2026-11-23、單次 26 秒、訂閱額度消耗 |
| T-12 | workinsiders（Grok API 定價） | https://workinsiders.com/grok-api-pricing/ | X Search $5／1,000 posts、速率分級（2026-11-19 核查 xAI 定價頁） |
| T-13 | subscriptiongauge（SuperGrok 定價） | https://subscriptiongauge.com/service/supergrok | The X Subscription 定價（2026-12-07 核查 docs.x.ai） |
| T-14 | geonode／macmyths／scrapeio／weirapp（X 條款摘要） | https://geonode.com/blog/best-twitter-proxies 等 | X 服務條款禁抓取引文（多方一致，2026-10-09 生效版） |
| T-15 | scrapeops／vorplabs／instagramscraperapi（IG 條款摘要） | https://scrapeops.io/websites/instagram/ 等 | IG 使用條款禁自動化收集引文；Meta 自動化資料收集條款（2024-10-07 生效） |

### 8.3 既有研究引用（工作目錄內文件）

| # | 文件 | 引用內容 |
|---|---|---|
| R-1 | R06-02-採集架構審計.md | 零依賴 Node 採集器、7 來源、費用基線 |
| R-2 | R06-03-Source-Registry.md | `license_status` 規則、來源准入規則、adapter 表 |
| R-3 | R06-07-擴展與成本評估.md | 免費優先成本框架、D007 維護衝突 |
| R-4 | R-BERRIZ-R02-B1-排程稀疏研究.md | Actions best-effort、Berriz 公告 10 條窗口 |
| R-5 | R-BERRIZ-R02-B2-監測及provenance契約.md | 7 來源註冊表、provenance 契約 |
| R-6 | R06-04-三團跨平台可行性.md | Weverse／FANS／Bubble 條款與禁令 |
| R-7 | CHASING-Berriz-合規專項-回報.md | D26 原文引述 |
| R-8 | chasing-app clone（HEAD `d6b4188`） | DECISIONS.md 僅含 D001–D016；無 `docs/research/2026-12-05/` |

---

## 附錄：研究方法與未執行事項

- **執行事項**：讀取既有研究文件 8 份；`browser.search` 公開檢索 8 次；`browser.open` 直接讀取公開 repo／LICENSE／SKILL.md 5 個頁面（含 Scrapling README Disclaimer 段落定位讀取）；本地 `find`／`grep` 核查 clone 副本目錄結構與 D26／Weverse 既有結論。
- **未執行事項**：未執行 `pip install` 或任何安裝（Scrapling 未安裝）；未申請 ScrapeCreators API key、XAI_API_KEY 或任何訂閱；未登入 Grok Build、X、Instagram 或任何帳號；未啟動任何真實自動採集；未修改產品程式碼、分支、migration 或正式檔案；未推送分支；未聯繫任何供應商或平台方。
- **本文件性質**：研究評估，不構成法律意見。平台條款的定性為條文字面與現行作法的對照結果；正式採用的合規決策須另行批准。價格數字以第三方核查日期為準，啟用前須重核官方定價頁。
