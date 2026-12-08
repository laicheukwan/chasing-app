# SRC-A：IVE／aespa／TWICE 官方來源研究（A 路：官方來源）

> **R02 修訂（2026-12-08，任務 CHASING-SRC-MULTI-ARTIST-R02）**：本文件為 R01 固定提交 `e84bb08944dadbcf7b5089245be4ae6f373dd4f0`（父提交 `f060a57`）的修訂版，僅改動 R02-01～R02-04 四項指定內容（逐項對照見同目錄 `R02-CHANGES.md`）；其餘章節與 R01 原文逐字相同。R01 原文永久保留於 `docs/research/2026-12-08/`，本文件位於 `docs/research/2026-12-08-R02/`。狀態仍為 RESEARCHED / PENDING REVIEW（未批准，僅供 PM 與 Codex 後續決策）。

- **任務 ID**：CHASING-SRC-A
- **研究日期**：2026-12-08（CST）
- **研究員**：SRC-A 子研究員
- **工作目錄**：`~/workspace/research/chasing-res-001-004/`
- **研究基準**：研究分支 `research/data-sources` HEAD `f060a5729a21463e0cccd4eef8bce9eed018d639`（任務給定；本輪以 `git fetch` 核對遠端 HEAD 相符，未執行 checkout／push／merge）
- **狀態**：RESEARCHED / PENDING REVIEW（未標記 APPROVED）
- **性質**：唯讀研究及公開資料核查。**未登入任何帳號、未申請任何 API key、未啟用正式採集、未繞過登入／反爬／存取控制、未擴大 Berriz 實際存取量、未發起 Berriz API 新探測、未安裝生產依賴、未修改產品程式碼、未推送分支、未聯繫任何平台。**

> **閱讀說明**：本報告嚴格區分四類陳述——
> - **已驗證事實**：本次以 `browser.open` 直接讀取官方頁面正文，或以多個獨立來源交叉確認，且附原始 URL 與核查日期。
> - **沿用先前研究**：R06-04／R07-06／R08-02／R08-06 已驗證之事實，本輪未重查，註明出處；凡標「本輪重核」者為本次重新直接讀取。
> - **技術推論**：由已驗證事實推導的工程判斷，標明「推論」。
> - **待確認事項／UNVERIFIED**：本次無法核實者，留空、不推測填補。
>
> **已知背景（任務給定，直接引用，不重做）**：IVE 官方來源為 Berriz 社區（communityId=7，公告＋日曆 API，須按條款合規使用，現行每小時自動抓取有衝突跡象）、X IVEstarship、YouTube、IG、Starship 官網；aespa 官方為 Weverse（SM，Weverse 條款與 Berriz 高度同構）、FANS（SM 官方粉絲平台，自動化禁令最明確）；TWICE 為 JYP 官網（無通用使用條款，robots.txt 禁 /api/ 與 /_next/）及 JYP 官方社群。

---

## 0. 前置與基準說明

### 0.1 已讀既有成果（避免重複研究）

| 文件 | 內容 | 本報告的使用方式 |
|---|---|---|
| `R06-04-三團跨平台可行性.md`（2026-12-03） | 三團逐來源核查、共用 API、重用矩陣、參與資訊對照 | 基準；逐源核查其「變化」 |
| `R07-06-coverage.md`（2026-12-04） | 三團覆蓋率 6.0／5.5／5.0、逐輪實查記錄 | 基準；逐項核查其 UNVERIFIED 清單 U-V-01～U-V-10 |
| `R08-06-線下活動覆蓋矩陣.md`（2026-12-04） | 3 組 × 6 類線下活動矩陣、IVE events.json 計數 148 筆 | 基準；更新其 UNVERIFIED 格（U-08-12～U-08-20） |
| `R08-02-layer23-身份驗證.md`（2026-12-04） | Layer 1／2／3 身份驗證、artists-v4 | 身份資料層基準；見 §2 區分框架 |
| `R07-05-berriz-terms.md`、`resume-C-合規矩陣.md` | Berriz 條款核實、五來源合規矩陣 | 合規判定沿用，本報告不作法律結論 |
| `補充證據-E2-ticketmaster-concertradar.md` | Ticketmaster Discovery API 條款與費率 | 沿用 |
| Codex DATA-02 研究（`docs/research/2026-12-05/`，分支內） | DATA-02-R01-scope、DATA-02-design、test-matrix、DATA-03 離線方案等 7 檔 | **只作參考，不得重做**：DATA-02 是七來源 adapter 的工程設計（額度／403-429 停止／歷史保留／時區），不是來源研究；本報告不重複其工程結論，僅在 §6／§7 引用其已定案的設計方向 |

### 0.2 決策邊界（DECISIONS.md，基準 commit f060a57 直接讀取）

- **D26／D81／D87／D94（Berriz）**：Berriz 維持現況；未取得授權，合規風險仍未解除，**不得擴大採集、繞過拒絕或新增端點**；維持 D26，不擴大 Berriz 實際存取量；設計來源級硬性請求限制，正式限額另審；Berriz 平台總額度及 403/429 聯合停止，正式數值另審。**本輪因此未重試 Berriz 日曆 API 端點**（R07-06 §4.2 的 403 仍為最後一次公開抓取記錄）；本輪對 Berriz 僅重讀公開靜態文件（使用條款頁、robots.txt），不屬 API 探測。
- **D77–D83（資料工程移交）**：InstaBox 保留研究及合規職責，資料工程移交 Codex；R02 有條件接受，凍結交接基線 `f72dc58`；授權信暫緩寄出；D26 維持。
- **D84–D103**：Codex DATA-01／DATA-02／DATA-03 工作（唯讀核查、隔離 Coding、離線測試、有條件接受，保留 PM 獨立重跑要求）；D93／D99 固定 manifest 交付研究分支。
- **D104–D112**：DATA-03 隔離驗收 135/135 PASS，正式接入仍 NO-GO；D105 固定 16 檔交付；D110／D111／D112 為 SEC-11 Foundation Sprint 01 範圍。
- **D13**：TWICE 為第三組對照藝人，範圍 IVE、aespa、TWICE。**D21 維持**：InstaBox 暫停新開發，保留研究。
- **D30**：替代來源暫不立項，僅允許明確批准的 Berriz 文件及唯讀核查事項。**本報告為研究，不立項、不接入、不改正式採集。**

### 0.3 本地環境限制聲明

- 本機 `chasing-app/` clone 的 HEAD 為 `d6b4188`（2026-12-03 歸檔），其 `DECISIONS.md` 僅含 D001–D016；基準 commit f060a57 的 `DECISIONS.md`（D01–D112）與 `docs/research/2026-12-05/`（Codex DATA-02）是經公開網頁直接讀取（raw.githubusercontent.com／api.github.com），未在本機執行 checkout。
- 一次 `git fetch origin research/data-sources` 觸發執行風險檢查提示後，本輪未再對該 clone 執行任何 git 操作；未修改、未推送任何分支。

---

## 1. 總結論（先看這張表）

### 1.1 三團官方來源總覽（2026-12-08）

| 團體 | 經紀公司 | 最強公開行程源 | 粉絲平台主源 | 官方來源覆蓋評級 | 關鍵瓶頸 |
|---|---|---|---|---|---|
| **IVE** | Starship | Berriz 公告＋日曆（已知、免登入）＋ X 官方帳號 | Berriz（communityId=7） | **高——現有架構已覆蓋；本輪無變化** | Starship 官網無行程頁；Bubble 付費牆內不可採；Berriz 合規未解除（D26），403 原因仍 UNVERIFIED |
| **aespa** | SM | **Weverse 公告（免登入可讀，本輪新增見面會公告全文＋延期公告實證）**＋ X 官方帳號 | Weverse（`weverse.io/aespa`） | **中高——Weverse 公告為最強源；本輪多項 UNVERIFIED 已解決** | 無公開 Weverse API；條款限個人非商業使用、禁機械存取（與 Berriz 高度同構）；SMTOWN App 行程仍未驗證登入／API |
| **TWICE** | JYP | **JYP 官網 Schedule＋Notice（免登入可讀；本輪新增快閃店官網公告編號）**＋ FANS 公開可讀事件 | **JYP FANS App**（公告／事件部分免登入可讀；**本輪條款全文核實，自動化禁令為三平台中最明確**） | **中高（由「中」上調）——FANS 條款已核實、售票方已解決、快閃店已驗證** | 無 TWICE 團體 Weverse 社區；FANS 無公開 API；官網 Schedule 事件內容仍無法以文字提取；成員個人經紀約分裂（見 §2.3） |

### 1.2 本輪變化發現一覽（新增／變化／已解決）

| # | 項目 | 變化 | 影響 |
|---|---|---|---|
| C-01 | aespa Ticketmaster 藝人 ID | **新增**：US 站 artist ID `2887549`；Discovery attraction ID 候選 `K8vZ917QQn7`（搜尋結果 URL 取得，待 API 驗證）；歐洲站 ID `1173664` | 解決 U-V-04（aespa 部分） |
| C-02 | TWICE Ticketmaster 藝人 ID | **新增**：US 站 artist ID `2548848` | 解決 U-V-04（TWICE 部分，僅數字 ID；Discovery K-ID 仍 UNVERIFIED） |
| C-03 | TWICE 韓國場售票方 | **已解決**：首爾終場（2026-07-10–12，KSPO DOME）售票方為 **NOL World（原 Interpark Global，2025-12-01 更名）**，YES24 為備援；獨立指南 2026-11-21 核對 NOL 訂票頁 | 解決 U-V-07 |
| C-04 | aespa 簽售會公告 | **已解決**：Weverse Shop 公告層含影片通話簽售會公告／中獎公告（2026 年制式）；日本 KISS N TELL 東京簽售會 2026-12-10（350 名，零售商序列號抽選） | 解決 U-08-12 |
| C-05 | TWICE 簽售會公告 | **已解決**：NAYEON〈NA-sty〉簽售會 2026-11-28（Withmuu：影片通話 10 名／現場 30 名，報名 11/22–24，中獎公告 11/25）；JYP SHOP 亦售簽售／影片通話商品 | 解決 U-08-13（來源為零售商公告，非 JYP 官網） |
| C-06 | TWICE 快閃店 | **已解決**：官網 Notice 1440／1441（2026-10-05／10-07）刊載 11 週年快閃店〈TWICE THE THRILL〉（10/17–25，Platz 2）；另有 7/2–12 終場快閃店、NAYEON〈Baby Angel〉快閃店 | 解決 U-08-17；R08-06「展覽無據」改為快閃店 VERIFIED |
| C-07 | TWICE 見面會／粉絲派對 | **新增**：2026 TWICE FAN PARTY〈ONCE UPON A THRI11〉2026-10-17（11 週年）；FANS 活動公告為報名渠道 | R08-06 TWICE 見面會格由 UNVERIFIED 改為部分 VERIFIED（粉絲派對；正式 fan meeting 仍待核實） |
| C-08 | aespa 見面會 | **強化**：Weverse 公告 40306／40307 全文直接讀取（2026-11-28 18:00／11-29 16:00，高麗大學華汀 Tiger Dome，₩121,000，Melon Ticket Global，prodId=214159）；見面會已舉行（2026-11-30 報導） | R08-06 aespa 見面會格證據升級為全文 |
| C-09 | 活動取消／延期識別 | **新增實證**：Weverse Shop 公告〈[Weverse Global] Postponement of Delayed Streaming for 2026 aespa FAN MEETING〉（2026-11-30）：延播由 12/1 08:00 KST 改至 12/5 08:00 KST | Weverse 取消／變更識別能力由「未驗證」改為「有官方延期公告實證」（R02 限定：此延期僅適用線上延遲串流，**不得**以此推斷 11/28–29 線下見面會延期；見 R02-03） |
| C-10 | FANS 條款 | **新增核實**：`app.fans/terms` 全文直接讀取；第 10 條第 3 款第 12 項明文禁止未經明示事前許可、以自動化手段（腳本、bot、爬蟲）存取或收集內容／數據；第 12 條限個人非商業使用 | 解決 R06-04 §3.3.2「FANS 條款 UNVERIFIED」；為三平台中最明確的自動化禁令 |
| C-11 | FANS 公開可讀性 | **新增**：除公告 1 則外，另有 2 則 EVENT 公告免登入可讀全文（MOMOheji 2026-11-09；NAYEON〈Bunny's Farm〉2026-09-20）；FANS 隱私政策明文列出服務含「行程公告、見面會、公開放送、演唱會」 | U-V-03 由「一則可讀」升級為「三則可讀」；仍不能推定全部可讀 |
| C-12 | TWICE 成員 Jeongyeon 個人 Weverse 社區 | **已解決**：Weverse 官方頁直接驗證，slug=`yujeongyeon`，公告 40366〈[Notice] YU JEONGYEON Community Opening & User Guide〉，2026-10-30 12:00 KST 開站；所屬 BARO Entertainment；社區含 Calendar（行程／直播／紀念日） | 解決 U-V-08／U-08-03；TWICE 團體仍無 Weverse 社區 |
| C-13 | TWICE 成員經紀約變動（身份資料） | **新增**：Jihyo 2026-10-21 離開 JYP，成立 EMITHAUS（個人手寫信，多家獨立報導交叉確認），仍為 TWICE 成員；Jeongyeon 轉 BARO；Soompi 稱 Jihyo 為「第三位」離開 JYP 的成員（前兩位為 Jeongyeon、Chaeyoung） | 身份資料變更旗標（見 §2.3）；團體 9 人不變，團體活動來源不變 |
| C-14 | Berriz 條款重讀 | **確認無變化**：`terms_250630.html` 仍為現行版；第 8 條第 3 款第 7 項禁「未經授權存取伺服器或網絡系統」，第 1／2 項禁商業使用與未經授權複製／散布——與 Weverse 第 8 條高度同構 | 支持 R07-05 的 Berriz 合規分析；合規風險未解除 |
| C-15 | JYP robots.txt | **本輪實測確認**：`User-Agent: * / Allow: / / Disallow: /api/ / Disallow: /_next/`，另有 Host 與 Sitemap | 確認任務背景；/api/ 與 /_next/ 不可作採集入口 |
| C-16 | Weverse 條款重讀 | **確認無變化**：同一文件 URL（`weverse-1:en:3-…fd339`）仍為現行版；第 4 條(c) 機械存取、第 8 條(a) 個人非商業使用原文與 R06-04 記錄一致 | 無變化 |
| C-17 | Berriz robots.txt | **確認無變化**：Allow `/`，Disallow `/private/ /signin/ /signup/ /auth/ /account/ /my/ /notification/ /test-home/ /dev/` | 與 R07-06 §9.1 一致 |
| C-18 | Weverse Shop 公告層 | **新增來源層**：`shop.weverse.io` 藝人公告（aespa artist ID `133`）含影片通話簽售會、中獎公告、延期公告、線上直播票務公告；免登入可讀 | aespa 線下活動（簽售／見面會）的新公告層，見 §3.2.3 |

### 1.3 本輪重核無變化者

- TWICE 官網 Schedule 頁：與 R07-06 §4.1 完全一致（2026 年 12 月月曆骨架、圖例 T／E／A／R／S、「14 THURSDAY」、同一 CloudFront 行程圖片 2026/11/20）；事件標題／時間仍無法以文字提取。
- Weverse aespa 公告 36692：全文 154 行，本輪重核與 R06-04／R07-06 逐字相符（首爾場 2026-08-07／08 19:00 KST、高尺天空巨蛋、₩198,000／₩165,000、Melon Ticket、一般售票 2026-06-30 20:00 KST）。
- FANS TWICE 公告 jozomg45lv：全文 53 行，本輪重核一致（ONCE 5th 驗證公告）。
- Starship IVE 頁：僅專輯列表，最新 2026-10-26 EP〈Looks Can Kill〉；無行程表、無公告列表（與 R07-06 §4.5 一致）。
- Weverse aespa 公告列表頁（`weverse.io/aespa/notice`）：文字提取僅得頁首，無公告標題列表——列表內容無法以文字提取（與 JYP Schedule 頁同類限制）。

---

## 2. 身份資料與線下活動資料的區分框架

### 2.1 兩類資料的定義（本報告口徑）

| 維度 | 藝人身份資料 | 真實線下活動資料 |
|---|---|---|
| 內容 | 團體／成員是誰、出道日、成員名單、所屬公司、官方帳號、外部 ID（MBID／QID／Spotify／Apple Music 等） | 某場活動何時、何地、如何參加、票價、報名／售票起訖、是否取消／延期 |
| 來源 | MusicBrainz、Wikidata、官方簡介、公司新聞稿 | 粉絲平台公告、官網 Schedule／Notice、售票平台訂票頁、零售商簽售公告、官方社群貼文 |
| 穩定性 | 相對穩定，變動時以官方公告或成員本人聲明為準 | 逐場產生、逐場失效；須逐筆核對原文 |
| 錯誤代價 | 身份錯＝整批活動歸屬錯 | 活動錯＝使用者白跑、錯過截止、買錯票 |
| 本報告處理 | 只記錄與來源判定有關的身份變化（§2.3）；完整身份驗證沿用 R08-02，不重做 | 逐源逐場核查，為本報告主體（§3–§6） |

### 2.2 身份來源（沿用 R08-02，不重做）

- IVE：MBID `b2f2216a-d7a9-4ce0-8b8f-f494d9a8c196`、QID Q109375061（RES-002 已驗證）。
- aespa：MBID `b51c672b-85e0-48fe-8648-470a2422229f`（R08-02 已驗證）、QID Q100877982（R08-02 已驗證）。
- TWICE：MBID `8da127cc-c432-418f-b356-ef36210d82ac`（R08-02 已驗證）、QID Q20645861。
- 三團成員 Layer 1／2／3 驗證狀態沿用 R08-02（aespa 4 人、TWICE 9 人全部 VERIFIED；IVE 6 人沿用 RES-007）；**本輪不重查身份 ID**。

### 2.3 身份變化旗標（本輪新增，影響來源判定）

| 成員 | 變化（已驗證事實） | 證據 | 對活動來源的影響 |
|---|---|---|---|
| TWICE Jeongyeon（俞定延） | 離開 JYP，轉投 BARO Entertainment；2026-10-30 12:00 KST 開設個人 Weverse 社區（slug `yujeongyeon`）；個人 Bubble 改為「bubble for ACTORS」 | Weverse 官方公告 40366（本輪直接讀取）；Weverse 官方 Instagram `@weverseofficial` 2026-10-30 COMMUNITY OPEN 圖；TopStarNews 報導 | 團體活動仍以 JYP 官網／FANS TWICE 社區為準；**成員個人行程新增 Weverse 個人社區（含 Calendar）為候選源**；個人行程 ≠ 團體行程，不可混用 |
| TWICE Jihyo（志效） | 2026-10-21 離開 JYP（21 年），成立個人公司 EMITHAUS，負責個人活動；**仍為 TWICE 成員**，繼續團體活動 | 本人 Instagram 手寫信；Soompi、Korea JoongAng Daily、allkpop、Koreaboo 多家獨立報導交叉確認 | 團體活動來源不變；個人 solo 行程來源改為 EMITHAUS／本人社群（本輪未核查 EMITHAUS 官方渠道，標 UNVERIFIED） |
| TWICE Chaeyoung（彩瑛） | Soompi 稱其為 Jihyo 之前第二位離開 JYP 的成員 | 僅 Soompi 一處表述（「following Jeongyeon and Chaeyoung」），**去向與時間未核實** | 標 UNVERIFIED；不得以此改寫 TWICE 成員所屬記錄 |
| 其餘成員 | 無本輪核實的經紀約變動 | — | — |

**技術推論**：TWICE 已進入「團體歸 JYP、成員個人約分散」的階段。CHASING 若日後收錄 TWICE 成員個人行程，須按成員拆分來源（JYP 系 vs 個人公司系），不可假設「TWICE 官網＝全部成員行程」。團體行程來源（twice.jype.com、FANS TWICE 社區、Ticketmaster TWICE 藝人頁）不受影響。

---

## 3. 逐團逐來源核查

每源統一欄位：官方身份證據與來源 URL｜公開行程／活動公告｜是否需登入／金鑰／付費｜更新頻率（可核實者）｜是否提供穩定 ID｜活動取消及變更識別能力｜歷史保留｜變化狀態。

### 3.1 IVE（Starship Entertainment）

#### 3.1.1 Berriz 公告＋日曆（IVE 主源，已知事實；本輪零新探測）

- **官方身份證據與來源 URL**：Kakao Entertainment 新聞稿（2025-06-02）：IVE 於 6 月 2 日在 Berriz 開設社區；communityId=7（任務給定，R08-02 已驗證）。
- **公開行程／活動公告**：**有**（沿用）。公告列表／詳情（每頁 10 條）不登入可用；日曆接口免登入可用（2026-12-01 已驗證）。
- **是否需登入／金鑰／付費**：公告＋日曆免登入、免金鑰、免費（沿用）。
- **更新頻率**：官方公告隨發隨有，無公開更新頻率承諾；現行正式採集為每小時（任務給定，D26／D94 下須另審限額）。
- **是否提供穩定 ID**：公告有穩定 ID（沿用既有採集）；日曆條目以日期＋標題識別，無獨立事件 ID（沿用 R06-03 Source-Registry 口徑）。
- **活動取消及變更識別能力**：**無結構化取消／延期標記**（沿用）。取消與變更以新公告文本發布，須以公告文本比對識別；日曆本身不載取消狀態。**推論**：DATA-02 C04（保留歷史版本與撤回／取消狀態，記入離線 sidecar）正是為此類來源設計的補償機制。
- **歷史保留**：已收錄事件保留於 events.json（R08-06 實計 148 筆，2026-01-09 至 2027-01-31；本輪未重計）。
- **變化狀態**：**無變化**。本輪僅重讀兩份公開靜態文件，未發起 API 探測：
  - 使用條款 `https://statics.berriz.in/policy/en/terms_250630.html`（本輪直接讀取，505 行）：第 1 條營運方 Kakao Entertainment Corp.；第 4 條(4) 公司可因「不當系統存取」拒絕註冊或終止合約；第 8 條(1) 內容僅供個人非商業使用；第 8 條(3) 禁商業使用、未經授權複製／散布、**未經授權存取伺服器或網絡系統（第 7 項）**、干擾服務提供等。與 Weverse 第 8 條高度同構（見 §3.2.2）。
  - robots.txt `https://berriz.in/robots.txt`（本輪直接讀取）：Allow `/`；Disallow `/private/ /signin/ /signup/ /auth/ /account/ /my/ /notification/ /test-home/ /dev/`；與 R07-06 記錄一致。
- **合規狀態**：D26／D81 維持現況，未取得授權，合規風險未解除；**不得擴大採集、繞過拒絕或新增端點**。R07-06 §4.2 的日曆端點 HTTP 403（2026-12-04 公開抓取）原因仍 UNVERIFIED（見 §9 U-A-01），不得推定端點失效或被封鎖。

#### 3.1.2 Starship 官網

- **官方身份證據與來源 URL**：`https://www.starship-ent.com/musician/ive`（本輪重核）；IVE 官網 `http://ive-official.com/`（沿用 R06-04；本輪未開啟，內容未核實）。
- **公開行程／活動公告**：**無**（本輪重核確認）。頁面僅 2021–2026 專輯發行清單，最新為 2026-10-26 EP〈Looks Can Kill〉；無行程表、無公告列表。
- **是否需登入／金鑰／付費**：公開頁免登入可讀。
- **更新頻率／穩定 ID／取消識別／歷史保留**：不適用（無行程內容）。
- **變化狀態**：**無變化**。Starship GraphQL 端點授權狀態仍 UNVERIFIED（沿用 R06-04 §3.1.1）。

#### 3.1.3 IVE 官方社群：X、YouTube、Instagram

- **官方身份證據與來源 URL**：X `@IVEstarship`、`@IVE_twt`、`@IVEstarship_JP`；IG `@ivestarship`；YouTube 頻道 ID `UC-Fnix71vRP64WXeo0ikd0Q`（沿用 R06-04／RES-002）。
- **公開行程／活動公告**：**有**（沿用）。X 為巡演安可等公告的第一發布渠道之一；YouTube／IG 以 MV／預告／海報為主，非結構化。
- **是否需登入／金鑰／付費**：X 須付費 API（pay-per-use，沿用 R06-04 §4.1）；YouTube 須免費 API key（沿用 §4.2）；IG 須 Meta App＋審核（沿用 §4.3）。
- **更新頻率**：隨官方發布；無固定頻率。
- **是否提供穩定 ID**：X 貼文 ID、YouTube 影片 ID 皆穩定（沿用既有採集）；IG 貼文 ID 穩定。
- **活動取消及變更識別能力**：無結構化標記；以新貼文文本為準，須逐條解析。
- **歷史保留**：貼文保留，可回溯（平台方保留）。
- **變化狀態**：**無變化**（本輪未重查社群帳號）。

#### 3.1.4 DearU Bubble for STARSHIP（IVE 私訊）

- **結論不變：不列為來源**（沿用 R06-04 §3.1.4）。付費牆內 1 對 1 私訊，非公開行程源；約 ₩4,500／月／人；無公開 API；不得採集、轉載。

#### 3.1.5 IVE 售票／主辦方公告

- **韓國場**：Melon Ticket（首爾安可場；沿用 R06-04 §3.1.5）。**無公開 API**。
- **海外場**：Ticketmaster 藝人頁 ID `2860741` 已驗證（沿用 R06-04／E2）。
- **變化狀態**：**無變化**（本輪未重查 IVE 售票方）。

---

### 3.2 aespa（SM Entertainment）

#### 3.2.1 Weverse aespa 社區＋公告（aespa 主源）

- **官方身份證據與來源 URL**：
  - 社區：`https://weverse.io/aespa/feed`（本輪沿用；R07-06 已驗證免登入可讀）。
  - 公告：`https://weverse.io/aespa/notice/36692`（巡演首爾場，本輪重核逐字相符）、`https://weverse.io/aespa/notice/35057`（巡演全表公告，沿用 R06-04）、`https://weverse.io/aespa/notice/40306`（見面會 Open Announcement，本輪搜尋驗證）、`https://weverse.io/aespa/notice/40307`（見面會售票公告，**本輪直接讀取全文 36 行**）、`https://weverse.io/aespa/notice/36325`（〈LEMONADE〉MV 串流驗證活動，沿用搜尋驗證）。
  - 入駐證據：Soompi 2023-09-05（13 組 SM 藝人加入 Weverse，aespa 社區 9 月 12 日開通；沿用 R06-04）。
- **公開行程／活動公告**：**有，且為三團核查中單一公告資訊最完整的範例**（沿用 R07-06 §4.3；本輪新增見面會公告全文）：
  - 巡演：2026-27 LIVE TOUR - SYNK : COMPLaeXITY 首爾場 2026-08-07／08 19:00 KST，高尺天空巨蛋；票價 ₩198,000／₩165,000；限購每人每場 2 張；7 歲以上；Melon Ticket；預售驗證期與一般售票 2026-06-30 20:00 KST（notice/36692，本輪重核）。
  - 見面會：2026 aespa FAN MEETING〈MY 보고싶다 ae가〉2026-11-28（六）18:00／11-29（日）16:00 KST，高麗大學華汀 Tiger Dome；指定席 ₩121,000；限購每人每場 1 張；7 歲以上；售票方 Melon Ticket Global；粉絲會預售驗證期 10/22–10/27（韓國）／10/22–10/28（全球）；預售 10/27／10/28 20:00 KST；一般售票 10/29 20:00 KST（notice/40307，本輪直接讀取）；見面會已於 11/28–29 舉行（Star News 2026-11-30 報導；沿用多家媒體交叉確認）。
  - 線上直播：見面會 Day 2（11/29 16:00 KST）線上直播＋延播；票務經 Weverse Shop（見 §3.2.3）。
- **是否需登入／金鑰／付費**：**公告／Feed 免登入可讀**（本輪直接讀取 36692、40307 成功，未登入）。加入社區／發文／會員內容須登入；MY 會員須付費（Weverse Shop）。
- **更新頻率**：官方公告隨發隨有，無公開更新頻率承諾；公告 ID 遞增（35057 → 36325 → 36692 → 40306／40307），可作新公告偵測的順序參考（**推論**：ID 單調遞增，但不得假設連續無跳號）。
- **是否提供穩定 ID**：**是**。每則公告有穩定數字 ID（URL 路徑 `notice/<id>`）；舊公告長期可讀（36692 自 2026-06 發布，2026-12-08 仍全文可讀）。
- **活動取消及變更識別能力**：**有官方延期公告實證（本輪新增，C-09）**：Weverse Shop 公告〈[Weverse Global] Postponement of Delayed Streaming for 2026 aespa FAN MEETING "MY 보고싶다 ae가"〉（2026-11-30 發布，經搜尋驗證）：延播原定 12/1 08:00 KST，因影片渲染問題改至 12/5 08:00 KST（12/4 15:00 PST／18:00 EST）。**判定**：Weverse 以新公告發布變更，標題含 "Postponement"；無結構化取消欄位，須以公告標題／文本比對識別；舊公告不改寫，歷史可追溯。（R02 限定，見 R02-03：三份公告區分——線下見面會為 40306／40307（11/28–29，已舉行）；延期公告 15201 只談線上延遲串流改期，**不得**以串流延期公告推斷線下活動延期。）

- **R02-03 三份公告對照（2026-12-08 重讀全文）**：① 線下活動 `weverse.io/aespa/notice/40306`（見面會 Open Announcement）：2026-11-28（六）18:00／11-29（日）16:00 KST，高麗大學華汀 Tiger Dome，指定席 ₩121,000，Melon Ticket Global；粉絲會預售驗證期 10/22–10/27（韓國）／10/22–10/28（全球），預售 10/27／10/28 20:00 KST，一般售票 10/29 20:00 KST；全文無延期內容。② 入場及售票 `weverse.io/aespa/notice/40307`：同場次資訊，Melon prodId=`214159`。③ 線上延遲串流 `shop.weverse.io/en/shop/JPY/artists/133/notices/15201`（Weverse Shop，2026-11-30）：僅延遲串流原定 12/1 08:00 KST 因影片渲染問題改至 12/5 08:00 KST（12/4 15:00 PST／18:00 EST），觀看連結 `concerts.weverse.io/events/MY_BOGOSIPDA_AE_GA`；全文只談串流，未提線下活動延期。**結論**：11/28–29 線下見面會已舉行（Star News 2026-11-30 報導）；12/1→12/5 改期僅適用線上延遲串流；**不得以串流延期公告推斷線下活動延期**。
- **歷史保留**：**已驗證**。2026-06 的公告 36692 至 2026-12-08 仍全文可讀；公告列表頁（`weverse.io/aespa/notice`）文字提取僅得頁首，列表內容無法以文字提取（與 JYP Schedule 頁同類限制，見 §3.3.1）。
- **條款、授權**：**無變化**（本輪重讀同一文件 URL `https://cdn-contents.wemember.io/public/terms-documents/weverse-1:en:3-1261d5b49eb34c6d85685f34949fd339.html`，360 行）：
  - 第 4 條(c)：公司可因「合理懷疑申請為機械存取系統」而延後／拒絕會員申請或終止合約。
  - 第 8 條(a)：內容僅供會員「個人、非商業使用」；(c) 禁未經許可複製／散布／公開發布內容；(d) 禁未經授權存取伺服器與網絡系統；(e)(4) 禁未經公司同意作商業使用。
  - **與 Berriz 條款第 8 條高度同構**（個人非商業使用＋禁未經授權存取＋禁商業使用），支持任務背景所述「Weverse 條款與 Berriz 高度同構」。
  - **技術推論**：每小時自動抓取 Weverse 公告並公開轉載，與上述條文存在直接衝突風險；**合規上未獲批准前，不得啟用正式採集**（沿用 R06-04／R07-06 結論，本輪不變）。
- **變化狀態**：**內容無變化，證據升級**（見面會全文＋延期公告實證＋Shop 公告層）。

#### 3.2.2 aespa 官網 aespa.com＋SM 官網／SMTOWN App

- **官方身份證據與來源 URL**：`https://www.aespa.com/`（沿用 R07-06 §4.5：僅背景影片連結，無行程內容）；日本官網 `https://aespa-official.jp/`（存在，行程內容未核實，沿用 R06-04）。
- **公開行程／活動公告**：aespa.com **無**（沿用）；SM 官網專屬 schedule 頁仍 UNVERIFIED（沿用）。
- **SMTOWN App 行程**：**App 內有行程，但登入／API 仍 UNVERIFIED**（沿用 R06-04 §3.2.1；本輪補充第三方證據）：
  - App 功能證據：SMTOWN OFFICIAL App（SM ENTERTAINMENT 官方，2026-11-13 最近更新）含 SCHEDULE 功能（「From SM artist anniversaries to music shows, schedule notifications」；appshunter 比較頁，第三方）。
  - 單筆行程證據：Giselle 2026-11-17 18:20 LOEWE 活動（Casa LOEWE Seoul）見於 SMTOWN App 行程（Facebook 帖文摘要，二手；R06-04 已載，本輪搜尋重現同一摘要）。
  - 條款：`https://www.smtown.com/policy/terms`（App 商店頁列明，本輪未開啟全文）。
  - **判定不變**：是否免登入可見、有無公開／非公開 API，**全部 UNVERIFIED**（見 §9 U-A-06）。SMTOWN App 不建議現階段立項（沿用 R06-04 §5）。
- **變化狀態**：**無實質變化**（僅補充 App 有 SCHEDULE 功能的第三方證據）。

#### 3.2.3 Weverse Shop 公告層（本輪新增來源層，C-18）

- **官方身份證據與來源 URL**：`https://shop.weverse.io/en/shop/JPY/artists/133/notices?page=1`（aespa 公告列表，Weverse Shop 官方）；單則公告如〈[Weverse Global] Postponement of Delayed Streaming for 2026 aespa FAN MEETING〉、〈2026 aespa FAN MEETING Online Live Streaming Ticket Purchase Notice〉、〈2026 GISELLE B-day PARTY [In MY Blood] Online Live Streaming Ticket Purchase Notice〉、〈2026 NINGNING B-day PARTY ['02/ECHOES] Online Live Streaming Ticket Purchase Notice〉（皆經搜尋驗證）。
- **公開行程／活動公告**：**有**。Weverse Shop 公告層刊載：影片通話簽售會公告／中獎公告（2026 年制式，見 §3.2.5）、見面會線上直播票務公告、成員生日派對線上直播票務公告、延期公告。
- **是否需登入／金鑰／付費**：**公告列表免登入可讀**（本輪搜尋返回全文摘要）；購票／報名須登入＋付費。
- **更新頻率**：隨商品／活動發布；無固定頻率。
- **是否提供穩定 ID**：**是**。Weverse Shop 藝人 ID：aespa=`133`（URL 路徑 `artists/133`）；公告有穩定 URL。**注意**：此為 Weverse Shop 商城藝人 ID，與 Weverse 社區數字 communityId 不同（後者仍未在公開頁面揭露，留 UNKNOWN，不得混用）。
- **活動取消及變更識別能力**：**有實證**（延期公告，見 §3.2.1）。
- **歷史保留**：公告列表可翻頁（`?page=1`、`?page=2`），舊公告可回溯（本輪搜尋返回多頁）。
- **條款**：適用 Weverse 綜合條款＋Paid Services 條款（見 §3.2.1）；**合規上未獲批准前，不得啟用正式採集**（與社區公告同）。
- **變化狀態**：**本輪新增**（先前研究未將 Shop 公告層獨立列為來源）。

#### 3.2.4 aespa 官方社群：X、YouTube、Instagram

- **官方身份證據與來源 URL**：X／IG／TikTok `@aespa_official`；YouTube `@aespa`（沿用 R06-04 §3.2.4）。
- **公開行程／活動公告**：**有**（沿用）。X／IG 為巡演、回歸、見面會公告渠道；行程資訊多為貼文文本／圖片，非結構化。
- **是否需登入／金鑰／付費**：見 §4 共用 API（沿用 R06-04 §4.1–4.3）。
- **變化狀態**：**無變化**（本輪未重查社群帳號）。

#### 3.2.5 aespa 簽售會（本輪已解決，U-08-12 → VERIFIED）

| 簽售類型 | 公告來源 | 證據（本輪） |
|---|---|---|
| Weverse Global 影片通話簽售會 | Weverse Shop 公告（`shop.weverse.io`，藝人 133） | 2026 年制式公告：購買指定活動專輯＋申請；須以購買專輯的同一 Weverse 帳號登入申請；中獎不可轉讓／代領；透過代辦網站申請可取消中獎（kmustit 指南引述 Weverse 2026 年公告原文，2026-12-08 核對）；同制式公告見於 TWS〈TO US〉1:1 影片通話簽售會（2026-11-09，30 名／成員，申請期 10/07–10/25，中獎公告 11/02 20:00 KST 後） |
| 日本實體簽售會 | 日本零售商＋官方活動頁 | aespa〈KISS N TELL〉Happy Holiday Event：2026-12-10 東京，全員簽售 B3 海報（附得獎者姓名）；350 名抽選；報名 11/16 00:00–11/25 23:59 JST；中獎公告 11/30 18:00 JST 前後；參與零售商：Warner Music Store、Tower Records、HMV、Rakuten Books、Seven Net、Weverse Shop、Neowing、CDJapan（niewmedia 報導，2026-11） |
| 中國零售商影片通話簽售會 | 零售商（StarRiver） | StarRiver〈LEMONADE〉ACID Ver. 影片通話簽售會宣傳（2026-12-04 Instagram 帖文，第三方零售商） |

- **判定**：aespa 簽售會公告來源為 **Weverse Shop 公告（韓國／全球）＋日本零售商序列號抽選**，非 Weverse 社區公告本身；簽售報名須購買指定專輯＋登入申請，中獎者名單見公告。**簽售會格由 UNVERIFIED 改為 VERIFIED**（R08-06 §2.1）。
- **限制**：簽售報名／中獎查詢須登入；中獎名單為個人資訊，不得採集個人中獎名單，僅可記錄活動本身（日期、形式、報名起訖、公告連結）。

#### 3.2.6 aespa 快閃店／展覽

- **來源**：SMTOWN &STORE 快閃店（沿用 R06-04 §3.2.5）：aespa WEEK 快閃店（地點、營業期間、時段制，每小時一場，首場限 MY 會員經 Weverse 預約）；須登入預約，非行程主源；該商城有無公開 API 仍 UNVERIFIED。
- **變化狀態**：**無變化**。

#### 3.2.7 aespa 其他平台：Lysn／Bubble、Berriz、FANS

- **Lysn／Bubble**：有，但不可採（付費牆內私訊，沿用 R06-04 §3.2.5）。
- **Berriz／FANS**：不在籍（沿用 R06-04 §3.2.5；R08-02 已驗證不在籍）。
- **變化狀態**：**無變化**。

#### 3.2.8 aespa 售票／主辦方公告（本輪多項新增）

| 售票方 | 適用場次 | 證據 |
|---|---|---|
| Melon Ticket（韓國／全球） | 韓國場（巡演首爾場、見面會） | Weverse 公告原文（36692、40307）；見面會 Melon prodId=`214159`（穩定票務產品 ID，見 §7） |
| Ticketmaster（海外場） | 歐美場（巡演歐洲 2027-01-14–02-02） | **本輪新增**：US 站藝人頁 `https://www.ticketmaster.com/aespa-tickets/artist/2887549`；Discovery attraction ID 候選 `K8vZ917QQn7`（`https://www.ticketmaster.com/artist/K8vZ917QQn7`，搜尋結果 URL 取得，待 Discovery API 正式驗證）；歐洲站（it／nl）藝人 ID `1173664`；歐洲場售票時間：一般售票 2026-05-06 15:00 當地時間（沿用 R06-04） |
| NOL World／Interpark Global | 海外場（全球售票） | 第三方指南稱 aespa 全球售票列於 Interpark Global（見 §3.3.8 註）；**未以 aespa 專場公告核實，標 UNVERIFIED** |
| YES24 | — | 未以 aespa 專場公告核實，標 UNVERIFIED |

---

### 3.3 TWICE（JYP Entertainment）

#### 3.3.1 TWICE 官網 twice.jype.com：Schedule＋Notice（TWICE 主源）

- **官方身份證據與來源 URL**：
  - Schedule：`https://twice.jype.com/schedule`（**本輪重核**，見下）
  - Notice：`https://twice.jype.com/notice`（列表頁；本輪搜尋返回列表內容，含編號 1440／1441 快閃店公告、1411 等）
  - 頁尾版權：Copyright © JYP ENTERTAINMENT Co., Ltd.（沿用 R06-04）
  - 日本官網：`https://www.twicejapan.com/`（存在，行程內容未核實，沿用 R06-04；本輪未開啟）
- **公開行程／活動公告**：**有（頁面存在），但事件內容仍無法以文字提取**（本輪重核，與 R07-06 §4.1 完全一致）：
  - Schedule 頁：2026 年 12 月月曆骨架（SUN–SAT）、圖例 T（ETC）、E（Event）、A（Anniversary）、R（Release）、S（Show）、月份切換、「14 THURSDAY」字樣、同一張行程圖片（`d1meds70430yck.cloudfront.net`，檔名含 2026/11/20 時間戳）。**未提取到任何具體事件標題／時間**。行程內容疑似由圖片或 JS 呈現（**推論**，未驗證）。
  - Notice 頁：**本輪新增實證**——列表含 `1441 TWICE 11TH ANNIVERSARY POP-UP STORE <TWICE THE THRILL> 2026-10-07`、`1440 同標題 2026-10-05`（快閃店公告，見 §3.3.6）；另有 2026 Season's Greetings、NAYEON〈NA-sty〉相關公告（編號 1450／1451 沿用 R06-04）。（R02 再驗：2026-12-08 以官方 Notice 列表頁 `twice.jype.com/notice?PgIndex=2` 獨立核實，1441／1440 及日期與本段一致。）
- **是否需登入／金鑰／付費**：**免登入可讀**（本輪直接讀取成功）。
- **更新頻率**：Schedule 行程圖片檔名含 2026/11/20 時間戳，**推論為月度更新**（未驗證）；Notice 隨發隨有（編號遞增，最新為 1451，2026-11-17）。
- **是否提供穩定 ID**：**是（僅 Notice）**。Notice 有穩定編號（`NoticeNumber`，如 1440／1441／1450／1451）與穩定 URL slug（`notice/<slug>?NoticeNumber=<n>`）；Schedule 月份以圖片承載，無事件級 ID。**R02 規則（R02-02）**：Schedule 的 `source_record_id` 保留 null，日期不得充當 `source_record_id`；衍生去重指紋與原生來源 ID 必須分開描述，不得混為一欄。R02 另核查同一 JYP 模板的 Stray Kids Mobile Schedule（`https://straykids.jype.com/Mobile/Schedule`，2026-12-08）：文字提取僅得月曆骨架與圖例，無事件標題／時間／連結／ID，與 TWICE 頁一致；可觀察層無事件級穩定 ID。
- **活動取消及變更識別能力**：**未驗證**。Schedule 為月度圖片，無結構化取消標記；Notice 以新公告發布變更（推論）。**本輪未找到 TWICE 官網取消／延期公告實例，標 UNVERIFIED**（見 §9 U-A-12）。
- **歷史保留**：Notice 列表可翻頁（`?PgIndex=2`、`?PgIndex=5`），舊公告可回溯（本輪搜尋返回多頁）；Schedule 可切換前月／次月（按鈕存在，內容未驗證）。
- **條款、授權**：**本輪實測確認 robots.txt**（`https://twice.jype.com/robots.txt`，直接讀取）：
  ```
  User-Agent: *
  Allow: /
  Disallow: /api/
  Disallow: /_next/
  Host: https://twice.jype.com
  Sitemap: https://twice.jype.com/sitemap.xml
  ```
  `/api/` 與 `/_next/` 明確禁爬；公開頁面（Schedule／Notice）不在禁爬範圍，但**robots.txt 允許 ≠ 使用條款允許自動採集**；twice.jype.com 通用使用條款仍未找到（沿用 R06-04，標 UNVERIFIED）。**推論**：如事件由 `/api/` 或 `/_next/` 內部端點載入，該端點不得作為採集入口；只可以公開頁面正常請求為限。
- **變化狀態**：**內容無變化；新增 robots.txt 實測與 Notice 快閃店編號實證**。

#### 3.3.2 JYP FANS App（TWICE 官方粉絲會 ONCE 主平台）

- **官方身份證據與來源 URL**：
  - 社區：`https://app.fans/community/twice/`（slug=`twice`，R08-02 已驗證部分）
  - 公告：`https://app.fans/community/twice/notice/jozomg45lv`（ONCE 5th 驗證公告，**本輪重核**全文 53 行一致）
  - 活動：`https://app.fans/community/twice/event/ihu7che9nb`（MOMOheji，**本輪新增**）、`https://app.fans/community/twice/event/2stbu028du`（NAYEON〈Bunny's Farm〉，**本輪新增**）
  - 營運方：Blue Garage Corporation（FANS App 商店頁；JYP 隱私政策明文外包「FANS Service operation」予 BLUE GARAGE）
  - 條款：`https://app.fans/terms`（**本輪直接讀取全文 668 行**）；隱私政策：`https://app.fans/privacy`（本輪搜尋驗證）
- **公開行程／活動公告**：**有（App 內公告＋事件，部分免登入可讀）**：
  - 公告：ONCE 5th 驗證公告（免登入可讀，本輪重核）。
  - 活動（本輪新增 2 則，皆免登入可讀全文）：
    - 〈MOMOheji〉（MOMO 生日活動）：2026-11-09（一）19:00 KST，Moheji 鐘路 3 街店；ONCE 5th 會員 19 歲以上；事前申請 10/27 17:00–17:10 KST（10 分鐘窗口）；申請路徑 FANS App → TWICE 社區 → EVENT → 申請按鈕；須手機號驗證、會員卡、有效證件；不接受現場申請。
    - 〈2026 TWICE NAYEON [Bunny's Farm]〉：2026-09-20（日）17:00 KST，淑明女子大學 Snowflake Square Hall；250 人（FANS 抽選 200／karrot App 50）；ONCE 5th 會員 15 歲以上；事前登記 09/02 19:00–20:00 KST（隨機抽選，非先到先得）；入場 16:30 起。
  - **判定**：FANS EVENT 公告為 TWICE 線下活動（生日會、成員特別活動）的**第一手報名來源**，含完整參與資訊（資格、申請窗口、抽選方式、人數、場館、攜帶證件）。
- **是否需登入／金鑰／付費**：公告／事件**部分免登入可讀**（本輪共 3 則驗證可讀：1 則 notice＋2 則 event）；加入社區／發文／申請按鈕須登入；ONCE 會員須付費（5th 當期 ₩35,000，二手價，沿用 R06-04）；申請須手機號驗證。
- **更新頻率**：官方公告／事件隨發隨有；無固定頻率。
- **是否提供穩定 ID**：**是**。公告／事件有穩定 slug ID（`notice/jozomg45lv`、`event/ihu7che9nb`、`event/2stbu028du`）；數字 communityId 未在公開頁面揭露，留 UNKNOWN（沿用 R08-02）。
- **活動取消及變更識別能力**：**未驗證**。本輪未找到 FANS 取消／延期公告實例；FANS 公告以新帖發布變更（推論）。標 UNVERIFIED（見 §9 U-A-13）。
- **歷史保留**：**部分驗證**。2026-06 的驗證公告與 2026-09 的活動公告至 2026-12-08 仍全文可讀；其餘公告是否皆免登入可讀仍 UNVERIFIED（U-V-03 升級為「三則可讀」，見 §1.2 C-11）。
- **條款、授權（本輪新增核實，C-10）**：`app.fans/terms`（Blue Garage，韓文）要點：
  - 第 2 條(1)：服務含「FANS App 與網站」；第 8 條(2)：服務含藝人相關資訊提供、溝通、社區、電子商務、會員服務，及「**藝人相關線下活動、預約服務、現場取貨服務**」——**官方明文確認 FANS 為線下活動來源**。
  - 第 8 條(3)：FANS 使用 YouTube API 服務（頻道名、訂閱數、影片數、觀看數、影片列表）。
  - 第 5 條(2)(6)(a)：可以「未經許可的技術手段以非正常方式提取、操縱資訊，或以公司提供的正常方法以外的方式使伺服器過載」為由拒絕註冊／終止合約。
  - 第 10 條(3)(1)：禁「以未經許可的方式存取服務相關伺服器與網絡系統的一切行為」。
  - 第 10 條(3)(9)(a)：禁以未經許可的技術手段非正常提取／操縱資訊、使伺服器過載。
  - 第 10 條(3)(12)：**禁「未經公司明示事前許可，以自動化手段（例如腳本、bot、爬蟲等）存取服務，或收集、儲存、複製、傳輸或檢索服務內內容或數據」**——為 Berriz／Weverse／FANS 三平台中**最明確的自動化禁令**（直接點名腳本、bot、爬蟲）。
  - 第 10 條(3)(7)：禁未經公司同意將服務用於營利目的。
  - 第 12 條(2)：服務內容僅供個人、非商業目的、在公司允許範圍內有限使用；(4) 禁與服務無關地複製、傳輸、發布、出版、廣播內容或提供予第三方。
  - 隱私政策第 1 條(2)：FANS 服務含「藝人相關資訊，如藝人相關媒體、**活動、行程公告、見面會、公開放送、演唱會**」——**官方明文確認 FANS 發布行程公告與見面會**。
  - **技術推論**：FANS 的自動化禁令比 Weverse／Berriz 更明確（點名爬蟲＋須「明示事前許可」）；**合規上未獲批准前，不得啟用正式採集**；公開可讀 ≠ 允許自動採集（與 R07-06 覆蓋率定義一致）。
- **變化狀態**：**大幅升級**（條款全文核實＋2 則 EVENT 實證＋隱私政策服務範圍確認）。

#### 3.3.3 TWICE Weverse——團體無社區；成員個人社區已驗證（C-12）

- **團體層面**：**無 TWICE 團體 Weverse 社區**（沿用 R06-04 §3.3.4；本輪未找到 `weverse.io/twice` 團體社區）。
- **成員個人社區（本輪已解決，U-V-08／U-08-03 → VERIFIED）**：
  - **官方身份證據與來源 URL**：`https://weverse.io/yujeongyeon/notice/40366`（〈[Notice] YU JEONGYEON Community Opening & User Guide〉，**本輪搜尋驗證為 Weverse 官方頁**）；社區 slug=`yujeongyeon`。
  - **開站**：2026-10-30 12:00 KST；公告發布 2026-10-29 23:00（Weverse 官方 Instagram `@weverseofficial` 2026-10-30 COMMUNITY OPEN 圖；TopStarNews 報導；多家獨立來源交叉確認）。
  - **所屬**：BARO Entertainment（Jeongyeon 個人經紀約已轉 BARO；見 §2.3）。
  - **社區功能（公告原文）**：Home 含 Notice（官方公告）、**Calendar（可查即將到來的紀念日、放送、演唱會行程等，可設通知／書籤）**、進行中 LIVE、Listening Party、藝人徽章；Feed 含 Highlight（Fan Letters、Moments）、Fan、Artist、Party；LIVE·Media 含直播重播與會員限定內容。
  - **判定**：Jeongyeon 個人 Weverse 社區**含行程日曆功能**，為成員個人行程的候選來源；但其為**個人社區，非團體社區**，行程不等於 TWICE 團體行程，**不可混用**；且適用 Weverse 條款（見 §3.2.1），合規上未獲批准前不得啟用正式採集。
  - **數字 communityId**：未在公開頁面揭露，留 UNKNOWN，不得猜測。
- **其他成員個人 Weverse 社區**：本輪未核查 Jihyo／Chaeyoung 等人是否開設個人 Weverse 社區，標 UNVERIFIED（見 §9 U-A-14）。

#### 3.3.4 DearU Bubble for JYPnation（TWICE 私訊）

- **結論不變：不列為來源**（沿用 R06-04 §3.3.3）。付費牆內 1 對 1 私訊；9 人全訂約 US$32–36／月，已超用戶月預算 ¥200；無公開 API；不得採集、轉載。
- **附註**：Jeongyeon 個人 Bubble 已改為「bubble for ACTORS」（2026-10-30 起，TopStarNews）；Jihyo 個人 Bubble 狀態本輪未核查，標 UNVERIFIED。

#### 3.3.5 TWICE 官方社群：X、YouTube、Instagram

- **官方身份證據與來源 URL**：X `@JYPETWICE`、`@JYPETWICE_JAPAN`；IG `@twicetagram`、`@jypetwice_japan`；TikTok `@twice_tiktok_official`；YouTube `@TWICE`、`TWICE JAPAN OFFICIAL`（沿用 R06-04 §3.3.5）。
- **公開行程／活動公告**：**有**（沿用）。X／IG 為回歸、巡演、頒獎、快閃店公告渠道；本輪補充：11 週年快閃店〈TWICE THE THRILL〉官方公告經 X `@TWICE` 發布（kpopecho 引述官方 X 帖文，2026-10-05 前後）。
- **是否需登入／金鑰／付費**：見 §4 共用 API（沿用 R06-04 §4.1–4.3）。
- **變化狀態**：**無變化**。

#### 3.3.6 TWICE 快閃店／展覽（本輪已解決，U-08-17 → 快閃店 VERIFIED）

| 快閃店 | 日期／地點 | 公告來源（本輪） |
|---|---|---|
| 〈THIS IS FOR〉終場紀念快閃店 | 2026-07-02–12，Plat1399 Studio（首爾江東區）；周邊＋展覽區（LOVELYS 角色） | JYP 2026-07-02 宣布（allkpop、Yonhap／korean-vibe、AJU Press 多家報導交叉確認） |
| 11 週年快閃店〈TWICE THE THRILL〉 | 2026-10-17–25，Platz 2（首爾城東區 Ttukseom-ro 17-gil 35）；遊樂園主題（旋轉木馬、遊戲、寫真區、TDOONGZ 新角色首發、周邊區） | **官網 Notice 1440（2026-10-05）／1441（2026-10-07）**；FANS SHOP 官方 IG `@jypshop_official` 2026-10-05 海報；Star News 2026-10-17 報導（圖＝Blue Garage） |
| NAYEON〈Baby Angel〉快閃店 | 2026-11-26 起一週，首爾；Esther Bunny 聯名 | JYP 宣布（Korea Herald 經 thekpopblog 報導，2026-11-26） |

- **判定**：TWICE 快閃店公告來源為 **官網 Notice＋FANS SHOP 官方社群＋JYP 宣布（經媒體報導）**；R08-06「快閃店有據、展覽無據」改為**快閃店 VERIFIED（官網編號實證）**；展覽本身仍無獨立來源（終場快閃店內含展覽區，但非獨立展覽），標 UNVERIFIED。
- **粉絲派對（見面會類，本輪新增，C-07）**：2026 TWICE FAN PARTY〈ONCE UPON A THRI11〉2026-10-17（11 週年，與快閃店同日；Star News／kpoppressroom 報導）。R08-06 TWICE 見面會格由 UNVERIFIED 改為**部分 VERIFIED**（粉絲派對有據；正式 fan meeting 仍待 FANS／Notice 核實）。

#### 3.3.7 TWICE 簽售會（本輪已解決，U-08-13 → VERIFIED）

| 簽售會 | 公告來源 | 證據（本輪） |
|---|---|---|
| NAYEON〈NA-sty〉簽售會（影片通話＋現場） | 零售商 Withmuu（withmuu.com） | 報名 2026-11-22 10:00–11/24 23:59 KST；影片通話 Part 1：11/28 17:30 KST，10 名（KakaoTalk 1:1）；現場 Part 2：11/28（Part 1 結束後），30 名；中獎公告 11/25 11:00 KST 後於 Withmuu 中獎公告板；購買指定商品自動參抽（eungmo.app 整理＋Withmuu 公告原文翻譯）；11/29 現場簽售會 fancam 證實已舉行 |
| NAYEON〈NA〉簽售／影片通話 | JYP SHOP（thejypshop.com） | JYP SHOP 商品頁含 [FAN SIGN EVENT]／[VIDEO CALL EVENT] 專輯商品（2024 年〈NA〉，本輪搜尋返回；2026 年〈NA-sty〉是否經 JYP SHOP 售賣未核實） |

- **判定**：TWICE 簽售會公告來源為 **專輯零售商（Withmuu、JYP SHOP 等）**，非 JYP 官網 Notice（官網 Notice 列表未見簽售公告）；簽售報名須購買指定專輯＋登入申請，中獎名單見零售商公告板。**簽售會格由 UNVERIFIED 改為 VERIFIED**（R08-06 §2.1），但須註明來源層級為零售商，非官方平台。
- **限制**：中獎名單為個人資訊，不得採集；僅記錄活動本身。

#### 3.3.8 TWICE 售票／主辦方公告（本輪多項新增）

| 售票方 | 適用場次 | 證據 |
|---|---|---|
| **NOL World（原 Interpark Global）** | 韓國場：首爾終場 2026-07-10–12 KSPO DOME | **本輪已解決 U-V-07**：獨立指南 kpopgo.art（2026-11-21 核對 NOL 訂票頁）明文引用「TWICE at KSPO DOME booking page」：須護照驗證（韓國護照不接受）、無現場售票、手機票為主、Face Pass／IN-PASS 身份核對、預訂者與入場者身份須一致；NOL World 為 Interpark Global 於 2025-12-01 更名後的英文站（NOL 更名公告）。**證據等級**：獨立指南引述 NOL 訂票頁，非本輪直接讀取 NOL 訂票頁原文 |
| YES24 Ticket（Global） | 韓國場備援 | 第三方票務指南（kpop-ticket.com 預售級別表）：TWICE 韓國場 YES24 為 A 級備援、Interpark Global 為 A 級標準；YES24 Global 須身份驗證、訂票費 ₩3,000／張（kpopgo.art 引述 YES24 FAQ／購買指南） |
| Ticketmaster（海外場） | 北美／歐洲場：〈THIS IS FOR〉北美巡演 2026-01-09–04-18 | **本輪新增**：US 站藝人頁 `https://www.ticketmaster.com/twice-tickets/artist/2548848`（巡演日期表 2026-01-09 溫哥華至 04-18 奧斯汀；Artist Presale 2025-10-09 11:00–14:00 當地時間，General Onsale 15:00）；Discovery attraction K-ID 仍 UNVERIFIED |
| Melon Ticket | — | 未以 TWICE 專場公告核實 TWICE 使用 Melon Ticket；**不得推測**（沿用 R06-04 §3.3.6，標 UNVERIFIED） |

---

## 4. 跨平台共用來源核查（適用三團）

### 4.1 X API（現有來源）

- 沿用 R06-04 §4.1：官方 API v2，pay-per-use 預付點數（新開發者無 Free／Basic／Pro）；讀取每則貼文 US$0.005；現有 IVE 的 X 採集成本是否已遷移至 pay-per-use 仍待確認（沿用）。
- 三團 handle：IVE `@IVEstarship`、`@IVE_twt`；aespa `@aespa_official`；TWICE `@JYPETWICE`。數字用戶 ID 三團皆 UNVERIFIED（沿用 U-V-05）。

### 4.2 YouTube Data API v3（現有來源）

- 沿用 R06-04 §4.2：官方 API v3，免費 API key，每日 10,000 單位配額；`search.list` 每日 100 次獨立桶。
- 頻道數字 ID：IVE `UC-Fnix71vRP64WXeo0ikd0Q` 已驗證；aespa／TWICE 須以 `channels.list(forHandle=...)` 驗證（沿用 U-V-05）。

### 4.3 Instagram Graph API（現有來源，經 Apify）

- 沿用 R06-04 §4.3：官方 Graph API 僅限讀取自有／授權專業帳號；讀取他人帳號須 App Review＋Business Verification；現有 IG 來源標示「經 Apify」，Apify 合規／成本待確認（沿用）。
- 三團 handle：IVE `@ivestarship`；aespa `@aespa_official`；TWICE `@twicetagram`。

### 4.4 Ticketmaster Discovery API（新來源候選，海外場補充）

- 沿用 R06-04 §4.4／E2：官方免費 API（須申請 key；本任務不申請），預設每日 5,000 次；條款保留對定時批量抓取限流／封鎖之權，須改低頻＋快取。
- **本輪新增藝人 ID**（見 §7）：aespa US artist ID `2887549`、Discovery attraction ID 候選 `K8vZ917QQn7`（待 API 驗證）；TWICE US artist ID `2548848`（Discovery K-ID 仍 UNVERIFIED）；IVE `2860741` 已驗證（沿用）。
- **取消／延期標記**：Discovery API 事件狀態欄位本輪未核實，標 UNVERIFIED（見 §9 U-A-15）。

### 4.5 韓國售票平台：Melon Ticket、YES24、NOL（Interpark）——無公開 API

| 平台 | 國內站 | 全球站 | 公開 API | 本輪補充 |
|---|---|---|---|---|
| Melon Ticket | `ticket.melon.com` | `tkglobal.melon.com` | ❌ 無 | 見面會 prodId=`214159`（aespa，穩定票務產品 ID）；全球站須護照驗證（whenstage 整理，第三方） |
| YES24 Ticket | `ticket.yes24.com` | `ticket.yes24.com/English`（Global） | ❌ 無 | YES24 Global：訂票費 ₩3,000／張、3D 驗證信用卡（除中國銀聯）、美國運通（非韓國發行）除外、PayPal 僅限 180 天以上場次（kpopgo.art 引述 YES24 FAQ／購買指南，2026-11-21 核對） |
| NOL Ticket（原 Interpark） | `nol.interpark.com/ticket`（韓國，nol.yanolja.com） | NOL World（原 globalinterpark.com，2025-12-01 更名） | ❌ 無 | **TWICE 首爾終場售票方**（見 §3.3.8）；NOL World 訂票須護照驗證、手機票為主、Face Pass／IN-PASS、禁宏程式訂票（違者取消，DAY6 訂票頁例證）；第三方搶票 bot 明確不應仿效（沿用 R06-04 §4.5） |

### 4.6 MusicBrainz／Wikidata（身份識別專用）

- 沿用 R06-04 §4.6／R08-02：只作 MBID／QID 身份識別與外部 ID 映射，**不作行程來源**。本輪不重查。

---

## 5. 線下活動覆蓋矩陣更新（對照 R08-06）

| 線下活動類型 | IVE | aespa | TWICE |
|---|---|---|---|
| 簽售會 | ✅ VERIFIED（33 場，沿用 R08-06） | ✅ **VERIFIED（本輪升級）**：Weverse Shop 公告＋日本零售商（見 §3.2.5） | ✅ **VERIFIED（本輪升級）**：零售商 Withmuu／JYP SHOP（見 §3.3.7） |
| 見面會 | ✅ VERIFIED（1 場，沿用 R08-06） | ✅ VERIFIED（證據升級：40306／40307 全文，見 §3.2.1） | ⚠️ **部分 VERIFIED（本輪升級）**：粉絲派對〈ONCE UPON A THRI11〉10/17 有據；正式 fan meeting 仍待 FANS／Notice 核實 |
| 演唱會 | ✅ VERIFIED（33 場，沿用 R08-06） | ✅ VERIFIED（Weverse 公告全文，沿用＋本輪重核） | ✅ VERIFIED（官網＋Ticketmaster，沿用＋本輪新增 ID） |
| 快閃／展覽 | ✅ VERIFIED（快閃 3＋展覽 1，沿用 R08-06） | ✅ VERIFIED（SMTOWN &STORE，沿用 R08-06） | ✅ **VERIFIED（本輪升級）**：快閃店官網 Notice 1440／1441 實證；展覽本身仍無據 |
| 公開錄製 | ❓ UNVERIFIED（沿用 R08-06） | ❓ UNVERIFIED（沿用 R08-06） | ❓ UNVERIFIED（沿用 R08-06） |
| 其他（頒獎／音樂節／主持／打歌等） | ✅ VERIFIED（沿用 R08-06） | ❓ UNVERIFIED（沿用 R08-06；本輪新增：FNS 歌謠祭 12/9、Music Bank Global Festival 12/12 為第三方行程整理，未以官方公告核實） | ✅ VERIFIED（頒獎，沿用 R08-06；本輪新增：生日會／成員特別活動 FANS EVENT 實證） |
| **VERIFIED 格數（／6）** | **5（不變）** | **4（由 3 升至 4：簽售會升級）** | **4.5（由 3 升至 4.5：簽售會升級＋快閃店升級，見面會部分計 0.5）** |

**計數說明**：本矩陣沿用 R08-06 的「來源存在性」定義，非行程完整率；TWICE 見面會格為部分 VERIFIED（0.5），故 TWICE 合計為 4.5／6（簽售 1＋見面會 0.5＋演唱會 1＋快閃 1＋其他 1）。

### 5.1 來源 × 類型對照（更新，新增來源層）

| 來源 | 簽售 | 見面會 | 演唱會 | 快閃／展覽 | 公開錄製 | 其他 | 備註 |
|---|---|---|---|---|---|---|---|
| Berriz 公告＋日曆（IVE） | ✅ | ✅ | ✅ | ✅ | ❓ | ✅ | 唯一已正式採集的來源；合規待決策（D26）；本輪零新探測 |
| Weverse 公告（aespa） | △（社區公告未見；Shop 公告層見 §3.2.3） | ✅ | ✅ | △（預約） | ❓ | ❓ | 公告免登入可讀；條款禁機械存取，未批准前不得啟用正式採集；線上延遲串流延播公告實證新增（12/1→12/5；不適用線下場次，見 R02-03） |
| Weverse Shop 公告（aespa） | ✅（新增） | ✅（直播票務） | △（直播票務） | — | ❓ | ✅（生日派對直播） | 本輪新增來源層；藝人 ID 133；免登入可讀 |
| FANS 公告／事件（TWICE） | ❓ | ⚠️（粉絲派對） | △（間接） | ❓ | ❓ | ✅（生日會／成員特別活動） | 3 則免登入可讀；其餘未驗證；條款自動化禁令最明確 |
| TWICE 官網 Schedule／Notice | ❓ | ❓ | ✅ | ✅（Notice 1440／1441） | ❓ | ❓ | 頁面存在；Schedule 事件內容無法文字提取 |
| 零售商簽售公告（Withmuu／JYP SHOP／日本零售商） | ✅（TWICE／aespa） | — | — | — | — | — | 報名須購專輯＋登入；中獎名單為個人資訊，不得採集 |
| 官方 X／YouTube／IG（三團） | △ | △ | ✅ | △ | ❓ | △ | 唯一三團通用層；非結構化，須逐條解析；條款未逐條核對（U-V-09） |
| Melon Ticket（韓國場） | △ | △ | ✅ | — | — | — | 經公告引用（IVE／aespa）；TWICE 未核實使用 Melon；無公開 API；prodId 為穩定票務 ID |
| NOL World／Interpark Global（韓國場） | — | — | ✅（TWICE 首爾場） | — | — | — | TWICE 韓國場售票方（本輪解決）；無公開 API |
| YES24（韓國場） | — | — | △（TWICE 備援） | — | — | — | 備援渠道；無公開 API |
| Ticketmaster Discovery API（海外場） | — | — | ✅ | — | — | — | 官方免費 API（須申請 key）；韓日場覆蓋 UNVERIFIED；三團 US artist ID 皆已驗證 |
| SMTOWN &STORE（aespa 快閃） | — | — | — | ✅ | — | — | 須登入預約；非行程主源 |
| SMTOWN App（aespa） | ❓ | ❓ | △ | ❓ | ❓ | ❓ | App 內有 SCHEDULE 功能（第三方證據）；登入／API 皆 UNVERIFIED |

△＝有間接證據但未逐筆核實；—＝不適用。

---

## 6. 活動取消及變更識別能力總表

| 來源 | 結構化取消／延期標記 | 變更發布方式 | 歷史保留 | 判定 |
|---|---|---|---|---|
| Berriz 公告＋日曆（IVE） | ❌ 無（沿用） | 新公告文本；日曆不載取消狀態 | 已收錄事件保留於 events.json（148 筆） | 須以公告文本比對識別；DATA-02 C04 sidecar 為補償設計 |
| Weverse 公告（aespa） | ❌ 無結構化欄位；✅ **有官方延期公告實證**（本輪新增；**僅線上延遲串流**，見 R02-03） | 新公告，標題含 "Postponement"（線上延遲串流延播 12/1→12/5 實證；線下場次不受影響）；舊公告不改寫 | 舊公告長期可讀（36692 自 2026-06 至 2026-12-08 仍全文可讀） | 以公告標題／文本比對識別；歷史可追溯 |
| Weverse Shop 公告（aespa） | ❌ 無結構化欄位；✅ 有延期公告實證 | 同上（Shop 公告層） | 列表可翻頁，舊公告可回溯 | 同上 |
| FANS 公告／事件（TWICE） | ❌ 未驗證 | 新帖發布（推論） | 2026-06／09 公告至 2026-12-08 仍可讀 | UNVERIFIED（U-A-13） |
| TWICE 官網 Schedule | ❌ 無（月度圖片） | 月度圖片更新（推論） | 可切前月／次月（內容未驗證） | UNVERIFIED（U-A-12） |
| TWICE 官網 Notice | ❌ 未驗證 | 新公告（推論） | 列表可翻頁，舊公告可回溯 | UNVERIFIED（U-A-12） |
| Melon Ticket 訂票頁 | ❌ 未驗證（無 API） | 訂票頁公告（推論） | 訂票頁下架後不可回溯（推論） | UNVERIFIED |
| NOL World／YES24 訂票頁 | ❌ 未驗證（無 API） | 訂票頁公告（推論） | 同上 | UNVERIFIED |
| Ticketmaster Discovery API | ❓ 未驗證 | API 事件狀態欄位待核實 | API 可查歷史事件（推論） | UNVERIFIED（U-A-15） |
| 官方 X／YouTube／IG | ❌ 無結構化標記 | 新貼文文本 | 貼文保留，可回溯 | 須逐條解析 |
| 零售商簽售公告 | ❌ 未驗證 | 公告板更新（Withmuu 中獎公告板） | 公告板可回溯（推論） | UNVERIFIED |

---

## 7. 穩定 ID 總表（本輪新增／確認）

| ID | 團體／來源 | 值 | 驗證狀態 |
|---|---|---|---|
| Berriz communityId | IVE／Berriz | `7` | 已驗證（沿用 R08-02） |
| Weverse 社區 slug | aespa／Weverse | `aespa` | 已驗證（沿用 R08-02） |
| Weverse 公告 ID | aespa／Weverse | `35057`、`36325`、`36692`、`40306`、`40307`（遞增） | 已驗證（本輪重核 36692、直接讀取 40307） |
| Weverse Shop 藝人 ID | aespa／Weverse Shop | `133` | **本輪新增**（URL 路徑 `artists/133`） |
| Weverse 社區 slug | Jeongyeon（個人）／Weverse | `yujeongyeon` | **本輪新增**（官方頁 40366） |
| Weverse 公告 ID | Jeongyeon／Weverse | `40366` | **本輪新增** |
| FANS 社區 slug | TWICE／FANS | `twice` | 已驗證（沿用 R08-02） |
| FANS 公告／事件 ID | TWICE／FANS | `notice/jozomg45lv`、`event/ihu7che9nb`、`event/2stbu028du` | 已驗證（本輪重核＋新增 2 則） |
| JYP NoticeNumber | TWICE／twice.jype.com | `1440`、`1441`、`1450`、`1451` 等 | 已驗證（本輪新增 1440／1441） |
| Ticketmaster US artist ID | IVE | `2860741` | 已驗證（沿用 R06-04／E2） |
| Ticketmaster US artist ID | aespa | `2887549` | **本輪新增**（搜尋結果 URL） |
| Ticketmaster Discovery attraction ID | aespa | `K8vZ917QQn7`（候選） | **本輪新增**（搜尋結果 URL；待 Discovery API 正式驗證） |
| Ticketmaster 歐洲站 artist ID | aespa | `1173664`（it／nl 站） | **本輪新增**（搜尋結果 URL） |
| Ticketmaster US artist ID | TWICE | `2548848` | **本輪新增**（搜尋結果 URL） |
| Melon Ticket prodId | aespa 見面會 | `214159` | **本輪新增**（Weverse 公告 40307 原文） |
| Weverse／FANS 數字 communityId | aespa／TWICE | — | UNKNOWN（沿用 R08-02 U-08-10；未在公開頁面揭露，不得猜測） |
| X 數字用戶 ID | 三團 | — | UNVERIFIED（沿用 U-V-05） |
| YouTube 頻道數字 ID | aespa／TWICE | — | UNVERIFIED（沿用 U-V-05；須 `channels.list(forHandle)` 驗證） |
| Ticketmaster Discovery attraction ID | TWICE | — | UNVERIFIED（沿用 U-V-04 部分；僅數字 artist ID 已驗證） |
| Ticketmaster Discovery attraction ID | IVE | — | 沿用：artist ID `2860741` 已驗證；Discovery K-ID 未單獨核實 |

---

## 8. 變化發現清單（彙總，見 §1.2）

**新增來源／來源層**：Weverse Shop 公告層（aespa，藝人 ID 133）；Jeongyeon 個人 Weverse 社區（slug `yujeongyeon`，含 Calendar）；零售商簽售公告層（Withmuu、JYP SHOP、日本零售商）。

**已解決的先前 UNVERIFIED**：U-V-04（aespa／TWICE Ticketmaster ID，部分：數字 ID 已驗證，Discovery K-ID 僅 aespa 有候選）、U-V-07（TWICE 售票方：NOL World）、U-V-08／U-08-03（Jeongyeon 個人 Weverse 社區）、U-08-12（aespa 簽售）、U-08-13（TWICE 簽售）、U-08-17（TWICE 快閃店）、R06-04 §3.3.2 FANS 條款 UNVERIFIED（全文核實）、U-V-03 升級（三則 FANS 公告可讀）、R06-04 §2 Jihyo 離開 JYP 傳聞（多家獨立報導確認）。

**確認無變化者**：Berriz 條款／robots.txt、Weverse 條款、TWICE Schedule 頁、Weverse 公告 36692、FANS 公告 jozomg45lv、Starship IVE 頁、aespa.com。

**身份變化旗標**：Jeongyeon 轉 BARO＋個人 Weverse 社區；Jihyo 離開 JYP＋成立 EMITHAUS（仍為 TWICE 成員）；Chaeyoung 離開 JYP（僅一處表述，去向 UNVERIFIED）。

---

## 9. 待確認事項（UNVERIFIED 清單，本任務）

| # | 項目 | 原因／下一步 | 沿用／新增 |
|---|---|---|---|
| U-A-01 | Berriz 日曆端點當前即時可用狀態 | 2026-12-04 公開抓取曾返 HTTP 403（R07-06 §4.2）；本輪依 D26／D81 **未重試**；正式採集環境的可用狀態未確認，不得以 403 推定端點失效或被封鎖 | 沿用 U-V-01 |
| U-A-02 | TWICE 官網 Schedule 頁事件內容（JS 渲染與否、事件欄位） | 文字抓取未提取到，須 live browser 實測（本輪重核結果相同）；R02 補充：Stray Kids Mobile Schedule 同模板核查亦僅得月曆骨架，無事件級 ID；事件內容仍須 live browser 實測，本項維持 UNVERIFIED | 沿用 U-V-02／U-08-18 |
| U-A-03 | FANS 公告是否全部免登入可讀全文 | 本輪共驗證 3 則可讀（1 則 notice＋2 則 event）；其餘公告未驗證 | 沿用 U-V-03（升級為三則可讀） |
| U-A-04 | aespa／TWICE 的 X 數字用戶 ID、YouTube 頻道數字 ID | 須以官方 API 解析後寫入，不得猜測 | 沿用 U-V-05 |
| U-A-05 | TWICE 的 Ticketmaster Discovery attraction K-ID | 僅數字 artist ID `2548848` 已驗證；K-ID 須以 Discovery API 搜尋驗證 | 沿用 U-V-04（部分） |
| U-A-06 | SMTOWN App 行程是否免登入可見、有無公開／非公開 API | 須以 App 實測或官方文件核實；本輪僅補充 App 有 SCHEDULE 功能的第三方證據 | 沿用 U-V-06 |
| U-A-07 | aespa Ticketmaster Discovery attraction ID `K8vZ917QQn7` 的正式驗證 | 僅經搜尋結果 URL 取得，須以 Discovery API `attractions` 搜尋驗證後寫入正式 Registry | 新增 |
| U-A-08 | TWICE 是否使用 Melon Ticket | 未以 TWICE 專場公告核實，不得推測 | 沿用（R06-04 §3.3.6） |
| U-A-09 | X、YouTube、Instagram 三源的條款逐條核對 | 本任務範圍僅官方來源核查；三源條款對轉載行程資訊的限制未核對 | 沿用 U-V-09 |
| U-A-10 | 行程完整率（已收錄行程佔實際行程的比例） | 須以正式採集數據逐筆比對，本任務不作 | 沿用 U-V-10 |
| U-A-11 | 三團公開錄製的逐筆核對 | 打歌舞台是否開放現場觀眾、是否須抽選，須逐筆以公告原文核對 | 沿用 U-08-15 |
| U-A-12 | TWICE 官網取消／延期公告實例 | 本輪未找到官網取消／延期公告；Schedule 為月度圖片，無結構化標記 | 新增 |
| U-A-13 | FANS 取消／延期公告實例 | 本輪未找到 FANS 取消／延期公告 | 新增 |
| U-A-14 | Jihyo／Chaeyoung 等 TWICE 成員是否開設個人 Weverse 社區 | 本輪僅核查 Jeongyeon；其餘成員未核查 | 新增 |
| U-A-15 | Ticketmaster Discovery API 事件狀態（取消／延期）欄位 | 本輪未核實 API 回應是否含狀態碼 | 新增 |
| U-A-16 | TWICE 正式 fan meeting 公告的專項核實 | 粉絲派對有據，正式 fan meeting 仍待 FANS／Notice 核實 | 沿用 U-08-14（範圍縮小） |
| U-A-17 | aespa 其他類（頒獎／打歌／音樂節）的專項核實 | 無逐筆證據在手；FNS 歌謠祭 12/9、Music Bank Global Festival 12/12 僅見於第三方行程整理，未以官方公告核實 | 沿用 U-08-16 |
| U-A-18 | Chaeyoung 離開 JYP 的去向與時間 | 僅 Soompi 一處表述，未核實 | 新增 |
| U-A-19 | Jihyo EMITHAUS 官方渠道（個人行程來源） | 本輪未核查 EMITHAUS 是否有官方行程發布渠道 | 新增 |
| U-A-20 | IVE 官網 `ive-official.com` 內容 | 存在，行程內容未核實（本輪未開啟） | 沿用 R06-04 §3.1.1 |
| U-A-21 | aespa／TWICE 日本官網行程內容 | `aespa-official.jp`、`twicejapan.com` 存在，行程內容未核實 | 沿用 R06-04／R07-06 |
| U-A-22 | SMTOWN &STORE 有無公開 API | 本次未查到 | 沿用 R06-04 §3.2.5 |
| U-A-23 | Starship GraphQL 端點授權狀態 | 公開文件未見，本次未核實 | 沿用 R06-04 §3.1.1 |
| U-A-24 | TWICE 展覽的專項核實 | 快閃店有據，獨立展覽無據 | 沿用 U-08-17（範圍縮小） |

---

## 10. 研究方法與限制聲明

- **方法**：唯讀研究，僅用 `browser.search` 與 `browser.open` 讀取公開頁面原文，及公開網頁讀取基準分支文件；未登入任何帳號、未申請任何 API key、未啟用正式採集、未繞過登入／反爬／存取控制、未採集非公開行程、未修改任何正式檔案。Berriz API 端點本輪**未重試**（D26／D81）；Berriz 僅重讀公開靜態文件（條款頁、robots.txt）。
- **重用說明**：凡標「沿用 R06-04／R07-06／R08-02／R08-06／E2」者，為先前研究已驗證之事實，本輪未重查；凡標「本輪重核／本輪直接讀取／本輪新增」者，為本次重新直接讀取或新發現。兩類在 §3–§9 中逐項區分，不得混淆。
- **證據等級**：本輪直接讀取（官方頁全文）＞ 多家獨立來源交叉確認 ＞ 獨立指南引述官方頁（註明等級，如 NOL World 售票方）＞ 單一第三方報導／摘要（註明為二手，僅作輔助）。凡僅有二手證據者，皆已註明，不得當作官方頁直接驗證。
- **覆蓋率定義**：本報告驗證的是來源存在性（有無公開行程來源），不是行程完整率（見 R07-06 §1.2、U-A-10）。
- **非法律意見**：本報告只處理來源核查，不作合規結論；合規判定見 `resume-C-合規矩陣.md` 與 `R07-05-berriz-terms.md`；FANS／Weverse／Berriz 條款原文引用僅為事實記錄，不構成法律意見。
- **未執行事項**：未修改正式採集器、Actions、前端、資料庫、main、v0.2-accounts-sync、migration、Supabase；未啟用新來源；未申請付費服務；未推送或合併分支；未聯繫任何平台。
- **基準說明**：研究分支 `research/data-sources` HEAD `f060a5729a21463e0cccd4eef8bce9eed018d639`（任務給定；本輪以 fetch 核對遠端 HEAD 相符）；本地 clone HEAD 為 `d6b4188`，未執行 checkout；DECISIONS.md D01–D112 與 Codex DATA-02 文件經公開網頁直接讀取基準 commit 版本。

---

## 11. 來源清單（原始 URL，核查日期 2026-12-08；「本輪直接讀取」者附讀取結果）

### 11.1 本輪直接讀取（官方頁全文）

- TWICE Schedule 頁（月曆骨架，無事件標題／時間，與 R07-06 一致）：https://twice.jype.com/schedule
- Stray Kids Mobile Schedule 頁（R02 核查：同為 JYP Schedule 模板，文字提取僅得月曆骨架與圖例，無事件標題／時間／連結／ID；可觀察層無事件級穩定 ID）：https://straykids.jype.com/Mobile/Schedule
- TWICE robots.txt（Allow `/`；Disallow `/api/`、`/_next/`）：https://twice.jype.com/robots.txt
- Weverse aespa 公告 notice/36692（全文 154 行，與 R06-04／R07-06 逐字相符）：https://weverse.io/aespa/notice/36692
- Weverse aespa 公告 notice/40307（全文 36 行，見面會售票公告，Melon prodId=214159）：https://weverse.io/aespa/notice/40307
- Weverse aespa 公告列表頁（僅頁首，列表內容無法文字提取）：https://weverse.io/aespa/notice
- FANS TWICE 公告 jozomg45lv（全文 53 行，與 R07-06 一致）：https://app.fans/community/twice/notice/jozomg45lv
- FANS 條款全文（668 行，韓文；第 10 條第 3 款第 12 項自動化禁令）：https://app.fans/terms
- Starship IVE 頁（僅專輯列表，最新 2026-10-26）：https://www.starship-ent.com/musician/ive
- Berriz 使用條款（505 行；第 8 條第 3 款第 7 項禁未經授權存取）：https://statics.berriz.in/policy/en/terms_250630.html
- Berriz robots.txt（Allow `/`；Disallow `/private/` 等 9 項）：https://berriz.in/robots.txt
- Weverse 綜合條款（360 行；第 4 條(c)、第 8 條(a) 與 R06-04 一致）：https://cdn-contents.wemember.io/public/terms-documents/weverse-1:en:3-1261d5b49eb34c6d85685f34949fd339.html

### 11.2 本輪搜尋驗證（官方頁或多家獨立來源交叉確認）

- Weverse YU JEONGYEON 公告 40366（官方頁）：https://weverse.io/yujeongyeon/notice/40366
- Weverse aespa 公告 40306（見面會 Open Announcement）：https://wev3s.weverse.io/aespa/notice/40306
- Weverse aespa 公告 40307（見面會售票公告）：https://weverse.io/aespa/notice/40307
- Weverse aespa 公告 36325（〈LEMONADE〉MV 串流驗證活動）：https://weverse.io/aespa/notice/36325
- Weverse aespa 巡演全表公告 35057：https://weverse.io/aespa/notice/35057
- Weverse Shop aespa 公告列表（藝人 ID 133）：https://shop.weverse.io/en/shop/JPY/artists/133/notices?page=1
- FANS TWICE 活動 MOMOheji：https://app.fans/community/twice/event/ihu7che9nb
- FANS TWICE 活動 NAYEON〈Bunny's Farm〉：https://app.fans/community/twice/event/2stbu028du
- TWICE 官網 Notice 列表（含 1440／1441 快閃店公告）：https://twice.jype.com/notice?PgIndex=2
- TWICE 官網 Notice 1411：https://twice.jype.com/notice/t1bformh?NoticeNumber=1411
- Ticketmaster aespa US 藝人頁（artist ID 2887549）：https://www.ticketmaster.com/aespa-tickets/artist/2887549?calendar_view=1
- Ticketmaster aespa attraction 頁（候選 K8vZ917QQn7）：https://www.ticketmaster.com/artist/K8vZ917QQn7?ac_link=setlist_findtickets
- Ticketmaster TWICE US 藝人頁（artist ID 2548848）：https://www.ticketmaster.com/twice-tickets/artist/2548848?page=157
- NOL World／YES24 售票指南（2026-11-21 核對 NOL 訂票頁，TWICE 首爾場）：https://kpopgo.art/news/how-to-buy-kpop-concert-tickets-korea
- NAYEON〈NA-sty〉簽售會（Withmuu，報名 11/22–24，活動 11/28）：https://eungmo.app/events/withmuu-1684
- aespa〈KISS N TELL〉東京簽售會（2026-12-10，350 名）：https://niewmedia.com/en/news/2611aespa-taku/
- TWICE 11 週年快閃店報導（Star News，2026-10-17）：https://www.starnewskorea.com/en/music/2026/10/17/2026101716514763179
- TWICE 終場快閃店報導（allkpop，2026-07）：https://www.allkpop.com/article/2026/07/twice-to-open-pop-up-store-in-seoul-celebrating-this-is-for-world-tour-finale
- Jihyo 離開 JYP 報導（Soompi，2026-10-21）：https://www.soompi.com/article/1880312wpp/twices-jihyo-departs-jyp-entertainment-after-21-years-launches-new-agency-emithaus
- Jihyo 離開 JYP 報導（Korea JoongAng Daily，2026-10-21）：https://www.koreajoongangdaily.com/entertainment/twices-jihyo-parts-ways-with-jyp-entertainment-after-21-years-launches-own-agency/12931855
- Jeongyeon 開設 Weverse 社區報導（TopStarNews）：https://global.topstarnews.net/en/articleView.html?idxno=16264759
- Weverse 官方 Instagram（Jeongyeon COMMUNITY OPEN 圖，2026-10-30）：https://www.instagram.com/p/DfGkQoej3yd/
- FANS 隱私政策（Blue Garage；服務含行程公告、見面會、公開放送、演唱會）：https://app.fans/privacy
- aespa 見面會報導（Star News，2026-11-30）：https://www.starnewskorea.com/en/star/2026/11/30/2026113010211781867
- Weverse Shop TWS 影片通話簽售會公告（2026 年制式例證）：https://shop.weverse.io/shop/KRW/artists/165/notices/14455

### 11.3 沿用先前研究（本輪未重查）

- `R06-04-三團跨平台可行性.md`（逐來源核查、共用 API、重用矩陣）
- `R07-06-coverage.md`（三團覆蓋率、Weverse 公告逐字重核、FANS 一則公告可讀、Berriz 403 記錄）
- `R08-06-線下活動覆蓋矩陣.md`（3 組 × 6 類矩陣、IVE events.json 計數 148 筆）
- `R08-02-layer23-身份驗證.md`（Layer 1／2／3 身份驗證、artists-v4）
- `R07-05-berriz-terms.md`、`resume-C-合規矩陣.md`（合規判定）
- `補充證據-E2-ticketmaster-concertradar.md`（Ticketmaster Discovery API 條款與費率）
- `DECISIONS.md`（基準 commit f060a57：D01–D112，特別是 D26／D30／D77–D83／D84–D112）
- Codex DATA-02 研究（`docs/research/2026-12-05/`，基準 commit f060a57：DATA-02-R01-scope、DATA-02-design、test-matrix、DATA-02-R02-DATA-03-offline、DATA-03-integration-plan 等，僅作參考）

---

*本文件僅為官方來源研究，不構成法律意見；引用頁面以核查當日公開內容為準，頁面可能不經通知更改。*
