# R07-06：IVE／aespa／對照組三組藝人資料覆蓋率驗證

- 任務 ID：CHASING-RES-007-B（任務 6）
- 研究日期：2026-12-04（CST；頁面抓取時間為 2026-12-03 20:14–20:15 UTC，即 2026-12-04 04:14–04:15 CST）
- 研究員：RES-007-B 子研究員
- 工作目錄：`~/workspace/research/chasing-res-001-004/`
- 狀態：RESEARCHED / PENDING REVIEW（未標記 APPROVED）
- 性質：唯讀研究。**未登入任何帳號、未申請任何 API key、未啟用正式採集、未繞過存取控制、未採集非公開行程；未修改正式採集器、Actions、前端、資料庫、main、v0.2-accounts-sync、migration、Supabase；未推送或合併分支。**
- 前置文件：`R06-04-三團跨平台可行性.md`（本報告重用其已驗證事實並註明出處；標「本輪實查」者為本次重新直接讀取，標「沿用 R06-04」者為本次未重查）

> **閱讀說明**：本報告嚴格區分三類陳述——
> - **已驗證事實**：本次以 `browser.open` 直接讀取官方頁面正文，或以多個獨立來源交叉確認，且附原始 URL 與核查日期。
> - **技術推論**：由已驗證事實推導的工程判斷，標明「推論」。
> - **待確認事項／UNVERIFIED**：本次無法核實者，留空、不推測填補。
>
> **覆蓋率定義**：本報告的「覆蓋」指「該來源有公開可讀的行程／活動公告，且無須登入即可在公開頁面讀到行程事實（日期、場館、售票資訊）」。「公開可讀」不等於「允許自動採集後公開轉載」——合規判定見 `R07-05-berriz-terms.md` 與 `resume-C-合規矩陣.md`，本報告只處理覆蓋率，不作合規結論。
>
> **數字 ID 原則**：平台數字 ID（如 Weverse communityId、X 用戶 ID、YouTube 頻道數字 ID、Ticketmaster attraction ID）凡本次未查到者一律留空，不得猜測。

## 1. 對照組選擇：TWICE（JYP Entertainment）

### 1.1 選擇理由（符合「不同經紀公司＋不同資料平台」原則）

| 維度 | IVE | aespa | TWICE（對照組） |
|---|---|---|---|
| 經紀公司 | Starship Entertainment | SM Entertainment | **JYP Entertainment**（三團三家不同公司） |
| 粉絲平台主源 | Berriz（Kakao 系） | Weverse（HYBE 系） | **FANS App（JYP 系，Blue Garage 營運）**（三團三個不同粉絲平台） |
| 官方網站行程頁 | 無專屬行程日曆頁 | 無結構化行程頁（aespa.com 為宣傳頁） | **有專屬 Schedule 頁（`twice.jype.com/schedule`）**（三團中唯一） |
| 付費私訊平台 | Bubble for STARSHIP | Lysn／Bubble（SM 系） | Bubble for JYPnation |
| R06-04 資料 | 已有 | 已有 | 已有部分資料可重用 |

選擇 TWICE 而非其他候選（如 BLACKPINK、SEVENTEEN、(G)I-DLE 等）的理由：

1. **公司維度最大化差異**：Starship、SM、JYP 為三家彼此獨立的大型經紀公司，粉絲平台亦三者互不相同（Berriz／Weverse／FANS），可檢驗「粉絲平台互不相通」是否為結構性現象，而非單一公司的特例。
2. **平台維度覆蓋封閉 App**：FANS 是三團主源中唯一以 App 為主、無公開 API、公告須加入社區才可見的來源；選 TWICE 可檢驗「封閉 App 來源」的覆蓋上限。
3. **官網維度有對照價值**：TWICE 是三團中唯一擁有專屬 Schedule 頁的團體，可檢驗「官網行程頁」是否為可行的跨團通用來源。
4. **資料可重用**：R06-04 已有 TWICE 的逐來源核查，本輪可在其基礎上做增量實查，而非從零開始。

### 1.2 對照組選擇的侷限（據實記錄）

- 三團皆為大型女團（IVE、aespa、TWICE），**未覆蓋男團、小型公司藝人、獨立藝人**；結論不得外推至全產業。
- 三團的粉絲平台皆為韓國主流平台，**未覆蓋中國平台**（微博、嗶哩嗶哩等）與日本平台；中國／日本場的行程覆蓋須另行研究。
- 本報告的覆蓋率為**來源存在性**驗證（有無公開行程），不是**行程完整率**（已收錄行程佔實際行程的比例）；後者須以正式採集數據逐筆比對，本任務不作。

## 2. 總結論（先看這張表）

| 團體 | 經紀公司 | 最強公開行程源 | 粉絲平台主源 | 公開行程覆蓋評級 | 關鍵瓶頸 |
|---|---|---|---|---|---|
| **IVE** | Starship | Berriz 公告＋日曆（免登入）＋ X 官方帳號 | Berriz（communityId=7） | **高——現有架構已覆蓋** | Starship 官網無行程頁；Bubble 付費牆內不可採；Berriz 合規待決策（見 R07-05） |
| **aespa** | SM | **Weverse 公告（免登入可讀，本輪重核逐字相符）**＋ X 官方帳號 | Weverse（`weverse.io/aespa`） | **中高——Weverse 公告可作新來源，但須先解決條款合規問題** | 無公開 Weverse API；aespa.com 無行程頁；SMTOWN App 行程未驗證 |
| **TWICE** | JYP | **JYP 官網 Schedule＋Notice（免登入可讀，但事件內容無法以文字提取）** | **JYP FANS App**（公告須加入社區；本輪一則公告可公開讀取全文） | **中——官網行程頁是最佳新來源，但事件內容疑似圖片／JS 呈現；FANS 為封閉 App** | 無 TWICE 團體 Weverse 社區；FANS 無公開 API；官網 Schedule 頁文字抓取未完整呈現事件內容 |

**三團共通結論**：

1. **唯一三團通用的公開行程層是官方社群（X、YouTube、Instagram）**：三團皆有官方帳號，模式可重用，只須更換 handle／頻道 ID；但三者皆為非結構化貼文／圖片，行程資訊須逐條解析，且各自的條款未在本任務逐條核對。
2. **粉絲平台三者互不相通**：Berriz 僅 IVE、Weverse 僅 aespa（TWICE 無團體社區）、FANS 僅 TWICE；**沒有任何一個粉絲平台可同時覆蓋兩團以上**。跨團擴展不能靠「換一個 communityId」，每個平台須各寫新解析器並各別通過合規決策。
3. **沒有任何一團擁有「公開文件化的行程 API」**：Berriz、Weverse、FANS、SMTOWN App、JYP 官網皆無公開 API；唯一有官方 API 的是 Ticketmaster Discovery API（海外場補充，韓日場覆蓋 UNVERIFIED）。
4. **官網行程頁只有 TWICE 有**：IVE 的 Starship 官網頁本輪重核仍只有專輯列表；aespa.com 本輪重核仍無行程內容；TWICE 官網 Schedule 頁存在，但事件內容無法以文字提取（見 §4.1）。
5. **付費私訊（Bubble／Lysn）三團皆有，但三團皆不可採**：付費牆內私訊，非公開行程源，且全團訂閱成本高（TWICE 9 人全訂已超用戶月預算 ¥200）。

## 3. 三組覆蓋率對照表（逐藝人逐來源）

欄位說明：

- **公開行程**：該來源是否有公開可讀的行程／活動公告（✅ 有／⚠️ 部分／❌ 無／UNVERIFIED 未核實）。
- **登入／金鑰／付費**：讀取公開行程是否須登入、API 金鑰或付費。
- **公開 API**：是否有官方公開文件化的 API 可供自動查詢（✅ 有／❌ 無／UNVERIFIED 未核實）。
- **證據**：本輪實查（附 URL 與核查日期）或沿用 R06-04／E2（註明出處，本輪未重查）。

### 3.1 官方網站／公司公告

| 來源 | IVE | aespa | TWICE |
|---|---|---|---|
| 官方網站 | Starship IVE 頁：❌ 無行程表（本輪實查，僅專輯列表） | aespa.com：❌ 無行程內容可提取（本輪實查，僅背景影片連結） | `twice.jype.com/schedule`：⚠️ 頁面存在、免登入可讀，但事件標題／時間無法以文字提取（本輪實查，見 §4.1） |
| 公司公告頁 | Starship 官網 MV 頁：❌ 無行程表（沿用 R06-04 §3.1.1） | SM 官網：UNVERIFIED（沿用 R06-04 §3.2.1，未找到專屬 schedule 頁） | `twice.jype.com/notice`：✅ 有公告（沿用 R06-04 §3.3.1；例：NAYEON〈NA-sty〉發行 2026-11-20） |
| 登入／金鑰／付費 | 免登入可讀 | 免登入可讀（推定，未直接驗證） | 免登入可讀（本輪實查） |
| 公開 API | ❌ 無（Starship GraphQL 為既有採集端點，非公開文件化；沿用 R06-04） | ❌ 無 | ❌ 無 |

### 3.2 官方社群（X／YouTube／Instagram）

| 來源 | IVE | aespa | TWICE |
|---|---|---|---|
| X | ✅ `@IVEstarship`、`@IVE_twt`（沿用 R06-04 §3.1.3） | ✅ `@aespa_official`（沿用 R06-04 §3.2.4） | ✅ `@JYPETWICE`（沿用 R06-04 §3.3.5） |
| YouTube | ✅ 頻道 ID `UC-Fnix71vRP64WXeo0ikd0Q`（沿用 RES-002，已驗證） | ✅ handle `@aespa`；頻道數字 ID UNVERIFIED（沿用 R06-04 §3.2.4） | ✅ handle `@TWICE`；頻道數字 ID UNVERIFIED（沿用 R06-04 §3.3.5） |
| Instagram | ✅ `@ivestarship`（沿用 R06-04 §3.1.3） | ✅ `@aespa_official`（沿用 R06-04 §3.2.4） | ✅ `@twicetagram`（沿用 R06-04 §3.3.5） |
| 公開行程 | ✅ 有（巡演、回歸、見面會公告；多為貼文文本／圖片，非結構化） | ✅ 有（同左） | ✅ 有（同左） |
| 登入／金鑰／付費 | X 須付費 API（pay-per-use）；YouTube 須免費 API key；IG 須 Meta App＋審核（沿用 R06-04 §4.1–4.3） | 同左 | 同左 |
| 公開 API | ✅ X API v2／YouTube Data API v3／Instagram Graph API（官方 API 存在，但授權與成本條件各異；條款未在本任務逐條核對） | 同左 | 同左 |

### 3.3 粉絲平台（Berriz／Weverse／FANS）

| 來源 | IVE | aespa | TWICE |
|---|---|---|---|
| Berriz | ✅ 公告＋日曆免登入可讀（2026-12-01 已驗證；本輪日曆端點公開抓取返回 HTTP 403，見 §4.2，端點當前狀態 UNVERIFIED） | ❌ 不在 Berriz（沿用 R06-04 §3.2.5） | ❌ 不在 Berriz（沿用 R06-04 §3.3.5） |
| Weverse | ❌ 不在 Weverse（IVE 未入駐；沿用 R06-04） | ✅ 社區＋公告免登入可讀（**本輪實查**：`weverse.io/aespa/feed` 社區頁可讀；`weverse.io/aespa/notice/36692` 全文重核逐字相符，見 §4.3） | ❌ 無團體社區（沿用 R06-04 §3.3.4；僅成員 Jeongyeon 個人社區傳聞，二手來源，未核實） |
| FANS | ❌ 不在 FANS | ❌ 不在 FANS | ⚠️ App 內公告為主；**本輪實查**：一則公告 `app.fans/community/twice/notice/jozomg45lv` 可免登入讀取全文（見 §4.4）；其餘公告是否皆可免登入讀取仍 UNVERIFIED |
| 登入／金鑰／付費 | Berriz 公告／日曆免登入、免金鑰、免費；完整服務須註冊會員 | Weverse 公告／Feed 免登入可讀；加入社區／會員內容須登入，MY 會員須付費 | FANS 公告須加入社區（登入）才可見（二手指南）；ONCE 會員須付費（5th 當期 ₩35,000，二手價） |
| 公開 API | ❌ 無官方公開文件化 API（本輪搜尋確認，見 R07-05 §5.2） | ❌ 無（沿用 R06-04 §3.2.2） | ❌ 無（沿用 R06-04 §3.3.2） |

### 3.4 付費私訊平台（Bubble／Lysn）

| 來源 | IVE | aespa | TWICE |
|---|---|---|---|
| 平台 | Bubble for STARSHIP | Lysn／Bubble（SM 系） | Bubble for JYPnation |
| 公開行程 | ❌ 無（1 對 1 私訊，非行程源；沿用 R06-04） | ❌ 無（同左） | ❌ 無（同左） |
| 登入／金鑰／付費 | 須付費訂閱，約 ₩4,500／月／人（沿用 R06-04 §3.1.4） | 同左（沿用 R06-04 §3.2.5） | 同左；9 人全訂約 US$32–36／月，已超用戶月預算 ¥200（沿用 R06-04 §3.3.3） |
| 公開 API | ❌ 無 | ❌ 無 | ❌ 無 |
| 結論 | **不列為來源** | **不列為來源** | **不列為來源** |

### 3.5 售票／主辦方公告

| 來源 | IVE | aespa | TWICE |
|---|---|---|---|
| 韓國場售票方 | Melon Ticket（首爾安可場；沿用 R06-04 §3.1.5） | Melon Ticket（Weverse 公告原文載明；**本輪實查** notice/36692） | UNVERIFIED（沿用 R06-04 §3.3.6，未找到官方證據） |
| 海外場售票方 | Ticketmaster（藝人頁 ID 2860741，已驗證；沿用 R06-04 §3.1.5／E2） | Ticketmaster／Live Nation（沿用 R06-04 §3.2.6；attraction ID UNVERIFIED） | Ticketmaster（推論有紀錄；attraction ID UNVERIFIED，沿用 R06-04 §3.3.6） |
| Ticketmaster Discovery API | ✅ 官方免費 API（須申請 key；韓日場覆蓋 UNVERIFIED；沿用 E2／`resume-C` §3.5） | 同左 | 同左 |
| 韓國售票平台 API | ❌ Melon Ticket／YES24／NOL 皆無公開 API（沿用 R06-04 §4.5） | 同左 | 同左 |
| 參與資訊（票價／預售／截止） | ✅ 公告原文可取得（Berriz／X 公告） | ✅ Weverse 公告最完整（**本輪實查**：票價 ₩198,000／₩165,000、預售驗證期、一般售票 2026-06-30 20:00 KST，見 §4.3） | ⚠️ FANS App 內（須登入）；公開網頁不可穩定取得（沿用 R06-04 §3.3.2） |

### 3.6 其他平台（SMTOWN App、快閃店商城）

| 來源 | IVE | aespa | TWICE |
|---|---|---|---|
| SMTOWN App 行程 | 不適用 | ⚠️ App 內有行程（Weverse 公告原文提及），但是否免登入、有無 API 皆 UNVERIFIED（沿用 R06-04 §3.2.1） | 不適用 |
| 快閃店／商城預約 | — | SMTOWN &STORE 快閃店預約（須登入；非行程主源；沿用 R06-04 §3.2.5） | — |
| 日本官網 | `ive-official.com`（存在，沿用 R06-04 §3.1.1；行程內容未核實） | `aespa-official.jp`（存在，沿用 R06-04 §3.2.1；行程內容未核實） | `twicejapan.com`（存在，間接來源；沿用 R06-04 §3.3.1；行程內容未核實） |

## 4. 本輪實查記錄（2026-12-04）

### 4.1 TWICE 官網 Schedule 頁（本輪實查）

- URL：https://twice.jype.com/schedule
- 結果：頁面存在、免登入可讀；文字提取僅得月曆骨架（2026 年 12 月，SUN–SAT）、圖例（T ETC、E Event、A Anniversary、R Release、S Show）、月份切換，以及「14 THURSDAY」字樣與一張行程圖片（`d1meds70430yck.cloudfront.net`，檔名含 2026/11/20 時間戳）。**未提取到任何具體事件標題／時間**，與 R06-04 §3.3.1 的記錄一致。
- 判定：Schedule 頁「存在」已驗證；事件內容是否由圖片或 JS 呈現、事件欄位為何，**仍 UNVERIFIED**（須 live browser 實測；本子研究員無 live browser，不可代為斷言）。此為 TWICE 覆蓋率評級僅為「中」的主因。

### 4.2 IVE Berriz 日曆端點（本輪實查，一次失敗的公開抓取）

- URL：`https://svc-api.berriz.in/service/v1/calendar/schedule?communityId=7&year=2026&month=12&timeZone=Asia/Seoul&languageCode=en`
- 結果：`browser.open` 返回 **HTTP 403（access denied）**，未取得內容。依任務限制，**未重試、未更換參數、未以其他工具或端點繞過**。
- 判定：此 403 僅證明本次公開文字抓取工具的請求被拒，**不能證明**端點已下線、已封鎖採集器或已改為須登入（抓取工具與正式採集器的客戶端特徵不同，結果不可互相推定）。先前驗證（2026-12-01，日曆接口免登入可用）仍為最後一次成功的可用性驗證；**端點當前的即時可用狀態，本輪標 UNVERIFIED**。另見 `R07-05-berriz-terms.md` §5.2。
- 補充證據（IVE 仍在 Berriz 有公開行程，本輪搜尋交叉確認）：IVE 5 週年直播於 2026-12-01 18:00 KST 在 Berriz 官方 IVE 社區舉行、DIVE DAY 為 12 月 9 日、首爾安可場為 2027-01-29–31（KSPO DOME），經 Kakao Entertainment 公告引述的多家媒體交叉報導（allkpop、en.newsnine.co.kr、biz.chosun.com）。此為二手媒體引述，僅證明 Berriz 仍為 IVE 行程發布渠道，不作行程事實的唯一依據。

### 4.3 aespa Weverse 公告（本輪實查，逐字重核）

- URL：https://weverse.io/aespa/notice/36692（[NOTICE] 2026-27 aespa LIVE TOUR - SYNK : COMPLaeXITY - Open Announcement (Seoul)）
- 結果：全文 154 行直接讀取成功，免登入。與 R06-04 §3.2.2 的記錄**逐字相符**：場次 2026-08-07（五）19:00、2026-08-08（六）19:00 KST，高尺天空巨蛋；票價 COMPLaeXITY Seat ₩198,000／General Seat ₩165,000；限購每人每場 2 張；7 歲以上入場；售票方 Melon Ticket；粉絲會預售驗證期（韓國 Melon 2026-06-19 10:00–06-24 23:59:59 KST；全球 Melon 2026-06-25 10:00–06-29 23:59:59 KST）；一般售票 2026-06-30 20:00 KST 起；主辦 SM ENTERTAINMENT。
- 社區頁：https://weverse.io/aespa/feed（Weverse aespa Community）本輪直接讀取成功，含官方置頂（2nd Album〈LEMONADE〉2026.05.29 1PM KST）與 MY 會員招募公告。
- 判定：aespa Weverse 公告為三團核查中**單一公告資訊最完整的範例**（R06-04 的評價本輪確認不變），適合作為「參與資訊卡」的欄位範本；但合規上未獲批准前不得啟用正式採集（見 `resume-C` §5.2）。

### 4.4 FANS TWICE 公告（本輪實查，U-C-04 部分更新）

- URL：https://app.fans/community/twice/notice/jozomg45lv（FANS TWICE Official Fan Club ONCE 5th Generation 驗證公告）
- 結果：全文 53 行直接讀取成功，**免登入可讀**。內容與 R06-04 §3.3.2 的記錄一致：Google Form 提交至 2026-06-30 23:59 KST；驗證期 2026-07-01 14:00–07-15 23:59 KST；驗證路徑為 FANS App 內 Community Profile → Membership → Verify Membership；須完成手機號驗證方可驗證會員。
- 判定：先前待確認事項 U-C-04（FANS 公告是否免登入可讀全文）**對這一則公告已解決：可讀**。但僅憑一則公告不能推定全部 FANS 公告皆免登入可讀；且該公告本身不是行程（是會員驗證公告），FANS 作為行程源的覆蓋率仍受限於 App 內公告為主、無公開 API。U-C-04 改為**部分已驗證**（一則公告可讀；其餘公告未驗證）。

### 4.5 Starship IVE 頁與 aespa.com（本輪實查）

- Starship IVE 頁（https://www.starship-ent.com/musician/ive）：全文 42 行直接讀取成功，僅 2021–2026 專輯發行清單（最新為 2026-10-26 EP〈Looks Can Kill〉），**無行程表、無公告列表**。與 R06-04 §3.1.1 一致：Starship 官網無專屬行程日曆頁。
- aespa.com（https://www.aespa.com/）：文字提取僅得一條背景影片連結（`aespa.com/assets/lemonade/background-7.mp4`），無任何行程／公告文字。與 R06-04 §3.2.1 一致：aespa.com 是否有行程表仍 UNVERIFIED，且本次提取結果不支持「aespa.com 有結構化行程頁」的假設。

## 5. 覆蓋率計分（來源存在性，非行程完整率）

計分規則（每團滿分 8 類來源；✅＝1 分，⚠️＝0.5 分，❌／UNVERIFIED＝0 分；僅計「公開可讀的行程來源」，不計合規狀態）：

| 來源類別 | IVE | aespa | TWICE |
|---|---|---|---|
| ① 官方網站行程頁 | 0（無行程頁） | 0（無行程頁） | 0.5（頁面存在，事件內容無法文字提取） |
| ② 粉絲平台公告 | 1（Berriz 公告＋日曆） | 1（Weverse 公告） | 0.5（FANS 一則公告可讀，其餘未驗證） |
| ③ 官方 X | 1 | 1 | 1 |
| ④ 官方 YouTube | 1 | 1 | 1 |
| ⑤ 官方 Instagram | 1 | 1 | 1 |
| ⑥ 售票／主辦方公告（韓國場） | 1（Melon Ticket 經公告引用） | 1（Melon Ticket 經 Weverse 公告） | 0（售票方 UNVERIFIED） |
| ⑦ Ticketmaster（海外場） | 1（藝人頁 ID 已驗證） | 0.5（平台存在，attraction ID 未驗證） | 0.5（同左） |
| ⑧ 官方 App 行程（SMTOWN／FANS 內） | 0（不適用） | 0（UNVERIFIED） | 0（FANS 已計入②，不重複計分） |
| **合計（／8）** | **6.0** | **5.5** | **5.0** |

**計分解讀（技術推論）**：

- 三團得分接近（5.0–6.0），差距主要來自「售票方是否已驗證」與「粉絲平台公告是否免登入可讀」兩項，而非行程本身的有無。**分數反映的是「公開來源的可驗證程度」，不是「實際行程的多寡」**——IVE 行程未必比 TWICE 多，只是 IVE 的 Berriz 來源已被正式採集驗證。
- 三團在③④⑤（官方社群）上皆滿分，這是唯一三團通用的層；①②⑥⑦ 皆為逐團差異層。
- 若計入合規狀態（Berriz／Weverse／FANS 皆不得自動採集），三團的「可合法自動採集覆蓋率」將同步大幅下降；本表不計合規，合規判定見 `resume-C` 與 `R07-05`。

## 6. 現有採集器重用矩陣（更新，7 源 × 3 團）

現有 7 源：X、IVE 官網、Starship 官網、YouTube、IG、Berriz 公告、Berriz 日曆。本輪更新處以粗體標示。

| 現有採集器 | IVE | aespa | TWICE | 說明 |
|---|---|---|---|---|
| X | ✅ 已用 | ✅ **可重用**（換 `@aespa_official`） | ✅ **可重用**（換 `@JYPETWICE`） | 同一 pay-per-use 模式；數字用戶 ID 三團皆 UNVERIFIED，須先解析 |
| IVE 官網 | ✅ 已用 | ❌ 不可（SM 系另有 aespa.com，須新解析器；且 aespa.com 行程頁 UNVERIFIED，**本輪重核仍無行程內容**） | ❌ 不可（JYP 系另有 twice.jype.com，須新解析器） | 模式可參考，端點不可共用 |
| Starship 官網（GraphQL） | ✅ 已用 | ❌ 不可（SM 系） | ❌ 不可（JYP 系） | 僅 Starship 系 |
| YouTube | ✅ 已用 | ✅ **可重用**（換 `@aespa`） | ✅ **可重用**（換 `@TWICE`） | 頻道數字 ID：IVE 已驗證；aespa／TWICE UNVERIFIED，須 `channels.list(forHandle)` 驗證 |
| IG（經 Apify） | ✅ 已用 | ✅ **模式可重用**（換 `@aespa_official`） | ✅ **模式可重用**（換 `@twicetagram`） | 官方 Graph API 授權門檻逐帳號計；Apify 合規／成本待確認 |
| Berriz 公告 | ✅ 已用 | ❌ 不可（aespa 不在 Berriz） | ❌ 不可（TWICE 不在 Berriz） | 僅 IVE（communityId=7）；**合規待決策（R07-05）；本輪日曆端點公開抓取 403，端點狀態 UNVERIFIED** |
| Berriz 日曆 | ✅ 已用 | ❌ 不可 | ❌ 不可 | 同上 |

**新增來源候選（須批准後才評估實作；與 R06-04 §5 一致，本輪無變動）**：

| 候選新源 | 適用團 | 技術可行性 | 合規狀態 | 優先級（推論） |
|---|---|---|---|---|
| Weverse 公告（aespa） | aespa | 高（免登入可讀，HTML 解析；**本輪重核逐字相符**） | **未批准——條款限個人非商業使用、禁機械存取** | P1（待合規決策後） |
| TWICE 官網 Schedule／Notice | TWICE | 中（頁面存在；**事件內容無法文字提取，須 live 實測**） | 未核實條款，公開頁 $0 | P1（待 live 實測＋條款核對後） |
| Ticketmaster Discovery API | 三團海外場 | 高（官方免費 API） | 須申請 key；條款保留限流／封鎖定時批量抓取之權，須改低頻＋快取 | P2（歐美場補充） |
| SMTOWN App 行程 | aespa | 低（App，無網頁版；API UNVERIFIED） | UNVERIFIED | 不建議現階段立項 |
| JYP FANS App | TWICE | 低（封閉 App，無公開 API，須登入） | 須登入＋會員牆 | 不建議立項 |
| Bubble（任一團） | 三團皆有 | — | **否決：付費牆內私訊，不得採集** | 不立項 |

## 7. 待確認事項（UNVERIFIED 清單，本任務）

| # | 項目 | 原因／下一步 |
|---|---|---|
| U-V-01 | Berriz 日曆端點當前即時可用狀態 | 本輪公開抓取返回 HTTP 403（見 §4.2）；正式採集環境的可用狀態未確認，不得以本次 403 推定端點失效或被封鎖（沿用 R07-05 U-B-03） |
| U-V-02 | TWICE 官網 Schedule 頁事件內容（JS 渲染與否、事件欄位） | 文字抓取未提取到，須 live browser 實測（沿用 U-C-12；本輪重核結果相同） |
| U-V-03 | FANS 公告是否全部免登入可讀全文 | 本輪僅驗證一則公告可讀（見 §4.4）；其餘公告未驗證，U-C-04 改為部分已驗證 |
| U-V-04 | aespa／TWICE 的 Ticketmaster attraction ID | 須以 Discovery API `attractions` 搜尋驗證後寫入（沿用 R06-04 §4.4） |
| U-V-05 | aespa／TWICE 的 X 數字用戶 ID、YouTube 頻道數字 ID | 須以官方 API 解析後寫入，不得猜測（沿用 R06-04 §4.1–4.2） |
| U-V-06 | SMTOWN App 行程是否免登入可見、有無公開／非公開 API | 須以 App 實測或官方文件核實（沿用 R06-04 §3.2.1） |
| U-V-07 | TWICE 巡演售票方（Melon／YES24／Ticketmaster 之哪一家） | 本次未找到官方證據，不得推測（沿用 R06-04 §3.3.6） |
| U-V-08 | TWICE 成員 Jeongyeon 個人 Weverse 社區是否存在 | 僅二手社群轉述，未以 Weverse 官方頁驗證；不得以此推定 TWICE 全團已入駐 Weverse（沿用 R06-04 §3.3.4） |
| U-V-09 | X、YouTube、Instagram 三源的條款逐條核對 | 本任務範圍僅覆蓋率；三源條款對轉載行程資訊的限制未核對（沿用 U-C-09） |
| U-V-10 | 行程完整率（已收錄行程佔實際行程的比例） | 須以正式採集數據逐筆比對，本任務不作；本報告僅驗證來源存在性 |

## 8. 研究方法與限制聲明

- **方法**：唯讀研究，僅用 `browser.search` 與 `browser.open` 讀取公開頁面原文；未登入任何帳號、未申請任何 API key、未啟用正式採集、未繞過存取控制、未採集非公開行程、未修改任何正式檔案。Berriz 日曆端點的一次公開抓取返回 HTTP 403，依限制未重試、未更換參數、未以其他工具繞過。
- **重用說明**：凡標「沿用 R06-04／E2／`resume-C`」者，為先前研究已驗證之事實，本輪未重查；凡標「本輪實查」者，為本次重新直接讀取。兩類在 §3–§4 中逐項區分，不得混淆。
- **覆蓋率定義**：本報告驗證的是來源存在性（有無公開行程），不是行程完整率（見 §1.2、U-V-10）。
- **非法律意見**：本報告只處理覆蓋率，不作合規結論；合規判定見 `resume-C-合規矩陣.md` 與 `R07-05-berriz-terms.md`。
- **未執行事項**：未修改正式採集器、Actions、前端、資料庫、main、v0.2-accounts-sync、migration、Supabase；未啟用新來源；未申請付費服務；未推送或合併分支。
- **基準說明**：任務給定研究分支 `research/data-sources` HEAD `c39e861b9d6b555f653cf67d61e9cf6e1e8b474e`、研究基準 commit `868162299feda772205f27cf99b6023d06241bda`；本機研究目錄非 git checkout（`git rev-parse` 返回非 repo），基準 HEAD 未於本機重核，沿用任務給定值。

## 9. 來源清單（原始 URL，核查日期 2026-12-04；「本輪實查」者附讀取結果）

### 9.1 本輪實查

- Weverse aespa 公告 notice/36692（全文 154 行，逐字重核相符）：https://weverse.io/aespa/notice/36692
- Weverse aespa 社區頁：https://weverse.io/aespa/feed
- TWICE Schedule 頁（月曆骨架，無事件標題／時間）：https://twice.jype.com/schedule
- FANS TWICE ONCE 5th 驗證公告（全文 53 行，免登入可讀）：https://app.fans/community/twice/notice/jozomg45lv
- Starship IVE 頁（僅專輯列表）：https://www.starship-ent.com/musician/ive
- aespa.com（僅背景影片連結）：https://www.aespa.com/
- Berriz 日曆端點（公開抓取 HTTP 403，未重試）：https://svc-api.berriz.in/service/v1/calendar/schedule?communityId=7&year=2026&month=12&timeZone=Asia/Seoul&languageCode=en
- Berriz robots.txt：https://berriz.in/robots.txt
- IVE Berriz 活動交叉報導（allkpop）：https://www.allkpop.com/article/2026/11/ive-to-celebrate-5th-debut-anniversary-with-special-live-on-berriz-on-december-1
- IVE Berriz 活動交叉報導（en.newsnine）：https://en.newsnine.co.kr/ive-celebrates-5th-anniversary-with-special-live-event-highlighting-best-moments/
- IVE Berriz 活動交叉報導（biz.chosun）：https://biz.chosun.com/en/en-entertainment/2026/12/01/X4IP45SH5RBBTHWVUHZY6TIX7A/

### 9.2 沿用先前研究（本輪未重查）

- `R06-04-三團跨平台可行性.md`（IVE／aespa／TWICE 逐來源核查、共用 API、重用矩陣）
- `resume-C-合規矩陣.md`（五來源合規矩陣、條款證據）
- `補充證據-E2-ticketmaster-concertradar.md`（Ticketmaster Discovery API 條款與費率）
- `R07-05-berriz-terms.md`（Berriz 條款獨立核實，本任務同期產出）

---

*本文件僅為覆蓋率研究，不構成法律意見；引用頁面以核查當日公開內容為準，頁面可能不經通知更改。*
