# R07-05：Berriz 官方條款獨立核實

- 任務 ID：CHASING-RES-007-B（任務 5）
- 研究日期：2026-12-04（CST；條款頁抓取時間為 2026-12-03 20:14 UTC，即 2026-12-04 04:14 CST）
- 研究員：RES-007-B 子研究員
- 工作目錄：`~/workspace/research/chasing-res-001-004/`
- 狀態：RESEARCHED / PENDING REVIEW（未標記 APPROVED）
- 性質：唯讀研究。**未修改正式採集器、Actions、前端、資料庫、main、v0.2-accounts-sync、migration、Supabase；未啟用新來源、未申請付費服務、未繞過平台限制、未聯繫平台申請授權。**
- 前置文件：`CHASING-RES-006-審查.md`（Major-1）、`resume-C-合規矩陣.md`（§3.1、§4）、`R06-04-三團跨平台可行性.md`（§3.1.2）

> **閱讀說明**：本報告嚴格區分四類陳述——
> - **已驗證事實**：本次以 `browser.open` 直接讀取官方條款頁原文，且附原始 URL 與核查日期。
> - **技術推論**：由已驗證事實推導的工程判斷，標明「推論」。
> - **候選方案**：尚未批准、尚未執行的建議做法，標明「候選方案」。
> - **待確認事項／UNVERIFIED**：本次無法核實者，留空、不推測填補。
>
> **本報告不是法律意見。** 條款解讀僅為合規風險標示，供決策者判斷；條款可能不經通知更改，引用以核查當日原文為準。條款原文以英文為準，中文皆為研究員的內容轉述，非官方譯文。
>
> **獨立性聲明**：本報告未照抄 `resume-C` 的結論。Berriz 條款全文由本輪重新直接讀取（兩個版本全文＋Service Guidelines 全文＋robots.txt），逐條比對後才下判定；與先前報告一致之處為獨立重核後的確認，不一致之處見 §1.2（兩項更正）。

## 0. 現行採集狀態（任務給定／先前研究已驗證事實，不重查）

| 來源 | CHASING 現行狀態 | 現行作法 |
|---|---|---|
| Berriz（IVE，communityId=7） | **使用中**（正式採集器來源 6 公告＋來源 7 日曆） | 每小時自動抓取公告／日曆，寫入 `data/events.json` 並於公開網站轉載 |

## 1. 總結論

### 1.1 核心判定：RES-006 審查 Major-1 經獨立重核確認屬實

本輪重新直接讀取 Berriz 官方條款英文版**兩個版本全文**（見 §2）後確認：

- 第 8 條第 1 項（僅個人非商業使用）、第 8 條第 3 項第 1 款（禁商業目的）、第 2 款（禁未經授權複製／散布）、第 7 款（禁未經授權存取伺服器／網路系統）、第 4 條第 4 項（可因不當系統存取終止合約）、第 10 條第 6 項（公司內容版權歸公司）、第 18 條第 6–7 項（粉絲會內容僅限非商業、禁貼到服務外平台）——**上述七項在現行有效版本（2026-11-24 生效）中全部仍然存在，文字與舊版實質相同**。先前 `resume-C` 的逐條引文經本輪逐字比對，**引文內容無誤**。
- 現行作法（每小時自動抓取未文件化端點並公開轉載）同時觸及自動存取、資料儲存、再發布三類，條文字面已有直接衝突跡象。此一定性為條文字面與現行作法的對照結果，**不是法律結論**（是否構成違約或侵權，須由決策者或法律專業判斷）。

### 1.2 本輪新發現（兩項更正＋兩項新增）

本輪獨立重核發現先前報告有兩處須更正、兩項新證據：

| # | 項目 | 說明 |
|---|---|---|
| **N-1（更正）** | `terms_250630.html` 的生效日 | `resume-C` §3.1／§4 表格稱該版「生效日 2026-06-30」，**有誤**。本輪重讀該頁附則（L501–L503）原文為 *“These Terms of Service shall take effect on June 30, 2025”*，即 **2025-06-30**，與檔名 `250630`（25 年 06 月 30 日）一致。2026-06-30 是 **Service Guidelines** 的生效日（見 N-3），先前報告疑似將兩者混淆。 |
| **N-2（新增）** | 現行有效版本已更新 | App Store／Google Play 官方連結指向的通用版 `terms.html`（`https://statics.berriz.in/policy/en/terms.html`）已不是 250630 版，而是**新版，全文 516 行，附則生效日 2026-11-24**（L512–L514）。即先前報告核查的 250630 版已被取代。關鍵條文（第 4 條第 4 項、第 8 條、第 10 條第 6 項、第 13 條、第 18 條第 6–7 項）在新版中實質不變（逐條比對見 §3），但第 3 條第 6 項、第 6 條、第 11 條、第 14 條第 2 項、第 15 條第 4 項等有文字修訂。**此後引用 Berriz 條款應以 2026-11-24 版為準，250630 版僅作歷史對照。** |
| **N-3（新增）** | Service Guidelines 全文已核實 | 先前待確認事項 U-C-10 已關閉。本輪直接讀取 `https://statics.berriz.in/policy/en/guideline.html` 全文 140 行，**生效日 2026-06-30**。其中 §3 明文禁止「未經授權存取服務的伺服器或網路系統以盜取或查看資料」（*“Engaging in unauthorized access to the Service's servers or network systems to misappropriate or view data”*）；§4 規定會員僅得在授權範圍內「個人保留或使用」官方內容（*“Members may personally keep or use the Content officially provided within the Service within an authorized scope”*），並禁止「向未經授權的第三方提供內容」（*“Providing Content to unauthorized third parties”*）及為商業目的複製／修改內容。**Guidelines 是條款第 2 條第 2 項明文列為條款一部分的文件**，其禁令與條款第 8 條互相加強，而非僅供參考。 |
| **N-4（新增）** | 無官方公開／開發者 API 文件 | 本輪以搜尋核查（2026-12-04）未找到任何 Berriz 官方開發者文件或公開 API 說明；搜尋結果僅有一款第三方下載工具（Berrizdown，GitHub）使用未文件化端點。`svc-api.berriz.in` 仍為**非官方公開文件化 API**，此一定性與 R06-04 一致，本輪獨立確認。 |

### 1.3 五類權限判定總表（Berriz，現行有效版本 2026-11-24）

✅＝條款明文允許或已驗證可行；⚠️＝有條件／受限／灰色地帶；❌＝條款明文禁止或有直接衝突跡象；UNVERIFIED＝本次無法核實。「公開可讀」僅指人以瀏覽器免登入讀取頁面，不等於允許自動存取、儲存或轉載。

| 權限 | 判定 | 依據（條文，現行版） |
|---|---|---|
| ① 公開可讀 | ✅ 部分可讀 | 公告列表／詳情、日曆免登入可讀（2026-12-01 已驗證；本輪日曆端點直接抓取見 §5.2 的 403 記錄）；完整服務須註冊會員（第 4 條第 1–2 項） |
| ② 自動存取 | ❌ 有直接衝突跡象 | 第 8 條第 3 項第 7 款（禁未經授權存取伺服器／網路系統）；第 4 條第 4 項（可因不當系統存取終止合約）；Guidelines §3（禁未經授權存取伺服器／網路系統以盜取或查看資料）；無公開 API 文件 |
| ③ 資料儲存 | ❌ 無授權依據 | 條款全文無儲存／快取授權條文；第 8 條第 1 項僅個人非商業使用；第 10 條第 6 項公司內容版權歸公司；Guidelines §4 僅允許授權範圍內的個人保留／使用 |
| ④ 再發布 | ❌ 有直接衝突跡象 | 第 8 條第 3 項第 2 款（禁未經授權複製或散布）；第 10 條第 6 項（禁為營利加工販售服務所得資訊）；第 18 條第 7 項（禁將粉絲會專屬內容貼到服務外平台／社群媒體）；Guidelines §4（禁向未經授權的第三方提供內容） |
| ⑤ 商業使用 | ❌ 明文禁止 | 第 8 條第 1 項（僅個人非商業使用）；第 8 條第 3 項第 1 款（禁將服務或內容用於商業目的）；第 18 條第 6 項（粉絲會內容僅限非商業使用）；Guidelines §4（禁為商業目的複製／修改內容） |

**判讀要點（技術推論）**：

- 五類之中沒有任何一類為「明文允許自動採集後公開轉載」。即使 CHASING 目前為非商業免費工具，商業使用一類目前不衝突，**前三類的衝突跡象也不受「非商業」身分消除**——第 8 條第 1 項的「個人」要件亦未滿足（公開網站轉載不是個人使用）。
- Guidelines §4 的「個人保留或使用」寫法進一步收緊了儲存一類的解釋空間：連「保留」都被限定在「授權範圍內」，而條款全文沒有任何條文授權以自動化方式保留後向不特定第三方（網站訪客）提供。
- 「公開可讀」與「可自動採集後公開轉載」是兩個不同的問題。以「頁面打得開」推定「可以抓取轉載」是錯誤推論。robots.txt 不是授權，不能凌駕條款禁令（見 §5.1）。

## 2. 條款證據清單（本輪直接讀取）

| # | 文件 | 版本／生效日 | 證據連結 | 核查日期 | 讀取結果 |
|---|---|---|---|---|---|
| E-B-01 | Terms of Use（英文，現行版） | **生效日 2026-11-24**（附則，L512–L514） | https://statics.berriz.in/policy/en/terms.html | 2026-12-04 | 全文 516 行已讀；關鍵條文第 4 條第 4 項、第 8 條第 1 項／第 3 項第 1／2／7 款、第 10 條第 6 項、第 12 條第 3 項、第 13 條、第 18 條第 6–7 項（見 §3） |
| E-B-02 | Terms of Use（英文，舊版） | **生效日 2025-06-30**（附則，L501–L503；更正 N-1） | https://statics.berriz.in/policy/en/terms_250630.html | 2026-12-04 | 全文 505 行已讀；關鍵條文與現行版實質相同 |
| E-B-03 | Berriz Service Guidelines（英文） | **生效日 2026-06-30**（附則，L140） | https://statics.berriz.in/policy/en/guideline.html | 2026-12-04 | 全文 140 行已讀；關鍵 §3（禁未經授權存取伺服器／網路系統以盜取或查看資料）、§4（僅授權範圍內個人保留／使用；禁向未經授權的第三方提供內容）、§6（違規可暫時或永久限制存取） |
| E-B-04 | robots.txt | — | https://berriz.in/robots.txt | 2026-12-04 | 全文 25 行已讀；`Allow: /`，禁 `/private/`、`/signin/`、`/signup/`、`/auth/`、`/account/`、`/my/`、`/notification/`、`/test-home/`、`/dev/`（見 §5.1） |
| E-B-05 | 官方應用商店連結（佐證現行版） | Google Play／App Store 皆列 Terms of Use 為 `terms.html` | https://play.google.com/store/apps/details?id=com.berriz&hl=en-us&gl=us；https://apps.apple.com/us/app/berriz/id6737214694 | 2026-12-04 | 搜尋結果佐證：商店頁的 Terms of Use 連結指向 `terms.html`（現行版），非 `terms_250630.html` |
| E-B-06 | 官方 API 文件搜尋 | — | （搜尋，無官方文件） | 2026-12-04 | 以 “Berriz developer API documentation svc-api.berriz.in public API” 搜尋，未返回任何官方開發者文件；僅第三方工具 Berrizdown（https://github.com/twkenxtis/Berrizdown）使用未文件化端點 |

**版本關係說明（已驗證事實）**：`terms.html` 頁尾附「View the previous version」連結；`terms_250630.html` 頁尾亦附同一連結。兩版行數差 11 行（516 vs 505），差異集中於第 3 條第 6 項（修訂通知方式）、第 6 條（服務變更／中止的通知義務）、第 11 條（刪除貼文事由由 8 項減為 7 項，刪除「與公司提供的服務無關的貼文」一項）、第 14 條第 2 項、第 15 條第 4 項（新增「付費產品以韓元計價」）。**關鍵合規條文（第 4、8、10、12、13、18 條）在兩版中實質相同**，本報告 §3 以現行版為準引文，舊版差異另註。

## 3. 逐條核實（現行版 2026-11-24，附舊版對照）

### 3.1 營運方與適用範圍

- **營運方（已驗證事實）**：第 1 條，Kakao Entertainment Corp.；服務為全球線上粉絲社區（mobile、PC 及其他裝置）。
- **適用範圍（已驗證事實）**：第 1 條第 2 項，條款對「在韓國及全球希望使用服務的所有會員」均有約束力。第 24 條，準據法為韓國法律，韓國法院管轄。
- **條款組成（已驗證事實）**：第 2 條第 2 項，Berriz Service Privacy Policy 與 Berriz Service Guidelines 為條款的一部分，另有日後追加的附加條款、政策與指引。第 8 條第 5 項亦明文：會員除遵守本條外，不得從事 Guidelines 禁止的行為。
- **修訂權（已驗證事實）**：第 3 條，公司得在不違反適用法律的範圍內修訂條款；一般修訂提前 7 日通知，不利修訂提前 30 日通知並以個別電子郵件通知；第 3 條第 6 項（新版文字）規定 Guidelines 重大修訂須另行公告與個別通知。**結論僅對核查當日版本有效，啟用前須重核最新版。**

### 3.2 第 8 條第 1 項——僅個人非商業使用（❌ 商業使用明文禁止；「個人」要件亦未滿足）

原文（現行版 L126–L128，舊版文字相同）：

> *“The Members may use the content, i.e., posts, media clips, live streams, artist profiles, etc., provided through the Service (hereinafter ‘Content’) for personal and non-commercial purposes only, and the Members are allowed to engage in other activities permitted by the Company, such as posting comments to the content.”*

中文轉述：會員僅得將透過服務提供的內容（貼文、媒體片段、直播、藝人檔案等）用於**個人且非商業目的**，以及公司允許的其他活動（如對內容發表評論）。

- 第 8 條第 2 項：會員不取得超出第 1 項有限範圍的任何內容權利，不得超出授權範圍使用內容。
- **對照現行作法（技術推論）**：公開網站向不特定訪客轉載行程內容，不是「個人」使用；即使 CHASING 目前免費、非商業，「個人」要件仍未滿足。此點與 `resume-C` 一致，本輪獨立確認。

### 3.3 第 8 條第 3 項第 1 款——禁將服務或內容用於商業目的

原文（現行版 L136，舊版相同）：

> *“Using the Service or content for commercial purposes;”*

中文轉述：將服務或內容用於商業目的。CHASING 目前為非商業免費工具，此款目前不衝突（技術推論：現況相容，不等於授權）；日後若引入任何變現（廣告、聯盟行銷、付費功能），此款即直接適用。

### 3.4 第 8 條第 3 項第 2 款——禁未經授權複製或散布內容（❌ 再發布有直接衝突跡象）

原文（現行版 L138，舊版相同）：

> *“Reproducing or distributing the content without authorization;”*

中文轉述：未經授權複製或散布內容。

- 第 8 條第 3 項柱文（L133–L134）：從事以下行為而未獲公司同意者，須承擔由此產生的全部民事及／或刑事責任——即第 2 款的違反後果由第 13 條承接（見 §3.8）。
- **對照現行作法（技術推論）**：每小時抓取公告／日曆內容並寫入 `data/events.json`、於公開網站以事件形式提供，屬於「複製」後「散布」的字面射程；CHASING 未持有 Kakao Entertainment 的授權（先前研究未發現任何授權紀錄，本輪亦未發現）。是否構成法律上的侵權，須由決策者／法律判斷；本報告僅標示條文字面的衝突跡象。

### 3.5 第 8 條第 3 項第 7 款——禁未經授權存取伺服器／網路系統（❌ 自動存取有直接衝突跡象）

原文（現行版 L148，舊版相同）：

> *“Accessing the server or network system for the Service in an unauthorized manner;”*

中文轉述：以未經授權的方式存取服務的伺服器或網路系統。

- **佐證條文 1——Guidelines §3（本輪新增證據）**：*“Engaging in unauthorized access to the Service's servers or network systems to misappropriate or view data”*（未經授權存取服務的伺服器或網路系統以盜取或查看資料）。Guidelines 是條款一部分（第 2 條第 2 項），此款把「查看資料」亦列為禁止的未經授權存取，覆蓋範圍比條款第 8 條第 3 項第 7 款更明確。
- **佐證條文 2——第 18 條第 9 項第 2 款第 C 目**：粉絲會員以公司不允許的異常方式使用粉絲會服務（如駭客、冒充、使用非法程式等），可被永久限制使用。
- **對照現行作法（技術推論）**：每小時無人值守自動呼叫未文件化的內部 API 端點（`svc-api.berriz.in`，無官方公開文件，見 §5.2），屬於本款字面所指「未經授權存取伺服器／網路系統」的射程；是否構成「不當系統存取」（第 4 條第 4 項用語）須由決策者／法律判斷，本報告不作法律結論。
- **注意**：本款未點名「腳本／bot／爬蟲」（與 FANS 第 10 條第 3 項第 12 款的明文列舉不同），但其文字並不以特定技術手段為限；以「條款沒寫爬蟲」推定自動抓取獲准，是錯誤推論。

### 3.6 第 4 條第 4 項——可因不當系統存取終止合約

原文（現行版 L71–L73，舊版相同）：

> *“The Company may reject a sign-up application or terminate a service use contract after approval if the Company determines in its reasonable discretion that it is not appropriate to approve the sign-up application because it has found any instances of inappropriate system access, account theft, or provision of false information during the sign-up application process.”*

中文轉述：公司如發現不當系統存取、帳號盜用或提供虛假資訊等情形，得依合理裁量拒絕申請或於核准後終止服務使用合約。

- 後果條文：第 12 條第 3 項，公司得對未履行條款／Guidelines 義務的會員採取刪除貼文、限制使用、取消會員資格或終止合約等措施（行使前給予至少 10 日說明機會）。

### 3.7 第 10 條第 6 項——公司內容版權歸公司

原文（現行版 L217–L219，舊版相同）：

> *“Copyright and other rights to any posts and content created by the Company shall vest to the Company. Members shall not use, nor shall they allow third parties to use, any materials posted within the Service for profit, including but not limited to engaging in an act of processing and selling information gained from using the Service, and infringement of copyright to the posts shall be governed by applicable laws.”*

中文轉述：公司創作的任何貼文與內容之著作權及其他權利歸公司所有。會員不得為營利使用服務內張貼的任何資料，亦不得允許第三方為營利使用，包括但不限於加工並販售自服務取得的資訊。

- **注意**：本項針對的是「公司創作」的貼文與內容（官方公告、日曆條目屬此類，技術推論）；會員創作的貼文版權歸會員（第 10 條第 1 項），但公司有權在服務內展示。CHASING 抓取的公告／日曆為公司提供的官方內容，適用本項的權利歸屬。

### 3.8 第 13 條——損害賠償責任

原文（現行版 L270–L272，舊版相同）：

> *“The Company and the Members shall be responsible to each other for any damages caused by their respective fault. In particular, if the Company suffers damages due to a Member’s violation of Article 8 of these Terms or the Berriz Service Guidelines, such Member may be subject to civil and criminal liability resulting from such violation.”*

中文轉述：公司與會員各自對因己方過錯造成的損害負責。特別是會員違反第 8 條或 Service Guidelines 致公司受損時，該會員可能承擔由此產生的民事及刑事責任。

### 3.9 第 18 條第 6–7 項——粉絲會內容僅限非商業、禁貼到服務外平台

原文（現行版 L353–L356，舊版相同）：

> - ⑥ *“The fan club members may use the content acquired during their use of the Fan Club Service only for non-commercial purposes.”*
> - ⑦ *“Fan club members shall not post any content such as fan club-exclusive posts, videos, images, etc. provided as a benefit for using the Fan Club Service on any platform or social media other than the Service.”*

中文轉述：第 6 項——粉絲會會員僅得將使用粉絲會服務期間取得的內容用於非商業目的。第 7 項——粉絲會會員不得將作為粉絲會服務福利提供的粉絲會專屬貼文、影片、圖片等內容，張貼到服務以外的任何平台或社群媒體。

- **適用範圍說明（技術推論）**：第 18 條第 6–7 項的直接約束對象是「粉絲會會員」及「粉絲會專屬內容」，範圍窄於第 8 條（全體會員、全部內容）。CHASING 抓取的 Berriz 公告／日曆多為公開公告，未必全屬粉絲會專屬內容；因此第 18 條第 6–7 項是**加強**而非**唯一**依據——即使某條公告不屬粉絲會專屬內容，第 8 條第 1 項／第 3 項第 2 款仍適用。先前報告將兩者並列是正確的，本輪確認此區分應保留。
- 第 18 條第 8 項：粉絲會會員除遵守條款外，須遵守 Guidelines、粉絲會使用規則及藝人經紀公司指定的粉絲會禮儀。

### 3.10 新版其餘修訂（已驗證事實，合規判定無影響）

| 條文 | 舊版（2025-06-30） | 新版（2026-11-24） | 影響 |
|---|---|---|---|
| 第 3 條第 6 項 | 重大修訂依本條通知 | 須「公告＋個別通知」 | 無（程序性） |
| 第 6 條 | 服務變更／中止，公司得不補償（除法律另有規定外） | 實質相同，文字重組，新增中止須提前以電子郵件充分通知 | 無 |
| 第 11 條第 1 項 | 刪除貼文事由 8 項（含「與公司提供的服務無關的貼文」） | 7 項，刪除該項 | 無 |
| 第 14 條第 2 項 | 會員原因致服務中斷，公司免責 | 增列「除非因公司故意或過失」 | 無 |
| 第 15 條第 4 項 | 無 | 新增：付費產品以韓元計價，外幣付款匯率隨市場波動 | 無 |

## 4. 合規矩陣（Berriz 單源，五類判定）

與 §1.3 同表，此處附判定理由摘要（判定基礎為現行版 2026-11-24 全文＋Guidelines 全文）：

| 權限 | 判定 | 判定理由 |
|---|---|---|
| ① 公開可讀 | ✅ 部分可讀 | 公告列表／詳情、日曆免登入可讀（2026-12-01 已驗證）；完整服務須註冊會員（第 4 條）。**僅指人以瀏覽器免登入讀取頁面。** |
| ② 自動存取 | ❌ 有直接衝突跡象 | 第 8 條第 3 項第 7 款＋第 4 條第 4 項＋Guidelines §3；無公開 API 文件，`svc-api.berriz.in` 非官方公開文件化 API（見 §5.2） |
| ③ 資料儲存 | ❌ 無授權依據 | 條款全文無儲存／快取授權條文；第 8 條第 1 項、第 10 條第 6 項；Guidelines §4 僅允許授權範圍內的個人保留／使用 |
| ④ 再發布 | ❌ 有直接衝突跡象 | 第 8 條第 3 項第 2 款、第 10 條第 6 項、第 18 條第 7 項；Guidelines §4 禁向未經授權的第三方提供內容 |
| ⑤ 商業使用 | ❌ 明文禁止 | 第 8 條第 1 項、第 8 條第 3 項第 1 款、第 18 條第 6 項、Guidelines §4 |

## 5. 配套核查

### 5.1 robots.txt（已驗證事實，本輪重讀）

`https://berriz.in/robots.txt` 全文 25 行：`User-Agent: *`、`Allow: /`，僅禁止 `/private/`、`/signin/`、`/signup/`、`/auth/`、`/account/`、`/my/`、`/notification/`、`/test-home/`、`/dev/` 等帳號／私有路徑；附 sitemap。**robots.txt 允許善意爬蟲爬取公開頁，但它不是授權條款，不能凌駕第 8 條的禁令**（技術推論）；且 robots.txt 規範的是公開網頁路徑，不涉及 `svc-api.berriz.in` 的 API 端點。

### 5.2 `svc-api.berriz.in` 官方文件化狀態（已驗證事實＋一次失敗的公開抓取記錄）

- **官方文件**：本輪搜尋未找到任何 Berriz 官方開發者文件或公開 API 說明（見 E-B-06）。`svc-api.berriz.in` 仍為非官方公開文件化的內部端點，此一定性不變。
- **本輪抓取記錄（據實記錄，不作過度推論）**：本輪以 `browser.open` 直接請求日曆端點 `GET /service/v1/calendar/schedule?communityId=7&year=2026&month=12&timeZone=Asia/Seoul&languageCode=en`，返回 **HTTP 403（access denied）**，抓取工具未取得內容。依任務限制，**未重試、未更換參數、未以其他工具或端點繞過**。
  - 此 403 僅證明「本次公開文字抓取工具的請求被拒」，**不能證明**端點已下線、已封鎖採集器、或已改為須登入——抓取工具的客戶端特徵（IP、請求標頭）與正式採集器（GitHub Actions）不同，兩者結果不可互相推定。
  - 先前驗證（2026-12-01，日曆接口免登入可用）仍為最後一次成功的可用性驗證；**端點當前的即時可用狀態，本輪標 UNVERIFIED**，須由具備正式採集環境者以正常方式另行確認，不得以本次 403 逕行認定端點失效或逕行認定採集器被封鎖。

### 5.3 行程「事實」與平台「內容」的邊界（未作法律結論）

條款禁止的是複製／散布「內容」（Content，第 2 條定義為貼文、媒體片段、直播、藝人檔案等）；純事實（某日某地有演出、某時開售）是否構成受保護內容，本報告不作法律結論（待確認事項 U-B-01，沿用 `resume-C` U-C-01）。但現行作法是抓取公告／日曆內容並以事件形式公開轉載，已超出「僅讀取事實」的範圍，此一定性為技術推論，供決策者判斷。

## 6. 保留／限制／停用建議（候選方案，不得自行執行）

**以下皆為建議，不得自行改變正式採集狀態；每項皆標明待批准事項，由決策者定案後才執行。**

### 6.1 建議等級：限制或停用（二選一，待批准）

- **建議 A（限制，較低衝擊）**：暫停每小時自動抓取與公開轉載全文的做法，改為**人工核對、僅附官方公告連結與開售時間**的引用模式：事件只記錄行程事實（日期、場館、售票連結），不複製公告正文、不長期快取全文；同時停止呼叫未文件化的 `svc-api.berriz.in` 端點，改以公開頁面人工核對。**候選方案**，須待批准。注意：此模式是否合規仍受 U-B-01（事實／內容邊界）影響，須決策者判斷。
- **建議 B（停用，較高保護）**：在合規決策完成前，暫停 Berriz 兩源（公告＋日曆）的正式採集，網站上既有 Berriz 來源事件改為僅保留官方連結或暫時下架，待取得 Kakao Entertainment 書面授權或合規決策後再恢復。**候選方案**，須待批准。
- **建議 C（授權路徑，長期）**：向 Kakao Entertainment 申請書面授權，說明 CHASING 為非商業免費工具、僅轉載行程事實與官方連結，請求允許低頻自動查詢或人工引用。**候選方案**，未聯繫、未申請，須待批准後才聯繫。聯繫窗口：support@berriz.in（App Store 官方客服信箱，已驗證事實，見 E-B-05 搜尋結果）。
- **不建議**：維持現行每小時自動抓取並公開轉載不變。本輪新增的 Guidelines §3／§4 證據使衝突跡象比先前報告更強，而非更弱；繼續維持等於接受第 8 條第 3 項第 2／7 款、第 4 條第 4 項及第 13 條的風險（帳號／合約終止、民事及／或刑事責任）。

### 6.2 待批准事項（本任務新增／沿用）

| 編號 | 事項 | 來源 |
|---|---|---|
| D-B-01 | Berriz 採行建議 A（限制）、建議 B（停用）或維持現況（三選一）；Registry 中 `berriz-ive` 的 `license_status` 改為 `blocked` 或維持 `review_needed` 並加註「現行使用中、待合規決策」（沿用 D-C-01） | §6.1 |
| D-B-02 | 既有 `data/events.json` 中 Berriz 來源事件的處置（保留／改為僅連結／下架）（沿用 D-C-02） | §6.1 |
| D-B-03 | 是否將本輪兩項更正（N-1 生效日、N-2 現行版 2026-11-24）與 Guidelines 證據（N-3）登記入 `resume-C` 的更正附註及 R06-03 Source Registry 的 `license_note` | §1.2 |
| D-B-04 | 日曆端點當前可用狀態是否由正式採集環境另行確認（本輪 403 僅為抓取工具視角，見 §5.2） | §5.2 |

## 7. 替代來源（Berriz 受限／停用時的 IVE 行程來源）

以下替代來源的合規狀態多數仍為 UNVERIFIED，僅列其公開可讀性與本輪核查結果；**啟用任何替代來源前須另行逐條核對其條款**（X／YouTube／Instagram 條款見待確認事項 U-B-05）：

| 替代來源 | 公開行程 | 本輪核查 | 備註 |
|---|---|---|---|
| Starship 官網 IVE 頁（`starship-ent.com/musician/ive`） | 僅專輯列表，無行程表 | 本輪直接讀取：42 行，僅 2021–2026 專輯發行清單，無行程／公告 | 不能替代 Berriz 的行程功能；Starship 官網條款仍 UNVERIFIED（沿用 U-C-11） |
| X 官方帳號（`@IVEstarship`、`@IVE_twt`） | 有（巡演、安可等公告） | 沿用 R06-04 §3.1.3，本輪未重查 | 須逐條解析貼文文本；X API 已改 pay-per-use，條款未逐條核對 |
| YouTube（頻道 ID `UC-Fnix71vRP64WXeo0ikd0Q`） | 部分（MV／預告／直播預告） | 沿用 R06-04／RES-002，本輪未重查 | 幾乎無售票結構化欄位 |
| Instagram（`@ivestarship`） | 部分（海報／行程圖） | 沿用 R06-04，本輪未重查 | 行程多為圖片內文，不可機讀 |
| Melon Ticket 公告（經 Berriz／X 公告連結引用） | 有（售票頁本身） | 沿用 R06-04 §3.1.5／§4.5，本輪未重查 | 無公開 API；僅以人工核對公告連結方式引用，不得自動抓取座位／餘票 |
| Ticketmaster Discovery API | 有（海外場） | 沿用 E2／`resume-C` §3.5，本輪未重查 | 唯一有官方 API 授權的來源，有條件啟用（低頻＋快取上限＋24 小時下架機制），須待批准 D-C-06 |
| Kakao 官方新聞稿（Berriz 入駐／活動公告） | 間接（活動存在性） | 本輪搜尋佐證：IVE 於 Berriz 的 5 週年直播（2026-12-01 18:00 KST）經多家媒體引述 Kakao Entertainment 公告 | 僅能證明活動存在，不能作結構化行程源 |

## 8. 待確認事項（UNVERIFIED 清單，本任務）

| # | 項目 | 原因／下一步 |
|---|---|---|
| U-B-01 | 行程「事實」與平台「內容」的法律邊界（沿用 U-C-01） | 須決策者／法律判斷；影響建議 A 的人工引用模式是否合規 |
| U-B-02 | Berriz 條款韓文版全文 | 本輪僅讀取英文版（App Store 連結的官方英文版）；韓文版是否存在、內容是否與英文版一致，本次未核實。英文版為準或韓文版為準，條款本身未在本輪讀取範圍內說明 |
| U-B-03 | 日曆端點當前即時可用狀態 | 本輪公開抓取返回 HTTP 403（見 §5.2）；正式採集環境的可用狀態未確認，不得以本次 403 推定端點失效或被封鎖 |
| U-B-04 | 條款修訂歷史（2025-06-30 → 2026-11-24 之間是否另有中間版本） | 兩版頁尾皆附「View the previous version」連結，本輪未逐一追溯中間版本；關鍵條文在兩版實質相同，中間版本不影響本次判定 |
| U-B-05 | X、YouTube、Instagram 三源的條款逐條核對（沿用 U-C-09） | 本任務範圍僅 Berriz；替代來源的條款狀態未核對，啟用前須另行核查 |
| U-B-06 | Starship 官網使用條款全文（沿用 U-C-11） | 現行來源 3（Starship GraphQL）的條款狀態仍未核實 |

## 9. 研究方法與限制聲明

- **方法**：唯讀研究，僅用 `browser.search` 與 `browser.open` 讀取公開條款頁原文；未登入任何帳號、未申請任何 API key、未啟用正式採集、未繞過存取控制、未修改任何正式檔案。現行版條款全文 516 行、舊版 505 行、Service Guidelines 全文 140 行、robots.txt 25 行皆為本次直接讀取；其餘沿用先前研究（E2、R06-04、`resume-C`）的已驗證事實並註明出處，未重查者如實標示。
- **版本風險**：條款可能不經通知更改（第 3 條保留修訂權）；本報告結論僅對核查日期（2026-12-04）當日讀取的版本（現行版生效日 2026-11-24）有效，啟用前須重核最新版。
- **非法律意見**：本報告的「直接衝突跡象」「明文禁止」等定性，指的是條文字面與現行／擬議作法的對照結果，不是法律結論；是否構成違約或侵權、以及「行程事實」與「內容」的邊界（U-B-01），須由決策者或法律專業判斷。
- **未執行事項**：未修改正式採集器、Actions、前端、資料庫、main、v0.2-accounts-sync、migration、Supabase；未啟用新來源；未申請付費服務；未聯繫任何平台申請授權；未推送或合併分支。
- **基準說明**：任務給定研究分支 `research/data-sources` HEAD `c39e861b9d6b555f653cf67d61e9cf6e1e8b474e`、研究基準 commit `868162299feda772205f27cf99b6023d06241bda`；本機研究目錄非 git checkout（`git rev-parse` 返回非 repo），基準 HEAD 未於本機重核，沿用任務給定值。

## 10. 來源清單（原始 URL，核查日期 2026-12-04）

- Berriz Terms of Use（現行版，生效日 2026-11-24）：https://statics.berriz.in/policy/en/terms.html
- Berriz Terms of Use（舊版，生效日 2025-06-30）：https://statics.berriz.in/policy/en/terms_250630.html
- Berriz Service Guidelines（生效日 2026-06-30）：https://statics.berriz.in/policy/en/guideline.html
- Berriz robots.txt：https://berriz.in/robots.txt
- Berriz Google Play：https://play.google.com/store/apps/details?id=com.berriz&hl=en-us&gl=us
- Berriz App Store：https://apps.apple.com/us/app/berriz/id6737214694
- 第三方工具 Berrizdown（僅證明無官方文件化 API 的反向佐證，非官方來源）：https://github.com/twkenxtis/Berrizdown
- Starship IVE 頁：https://www.starship-ent.com/musician/ive
- 先前研究：`CHASING-RES-006-審查.md`（Major-1）、`resume-C-合規矩陣.md`、`R06-04-三團跨平台可行性.md`、`補充證據-E2-ticketmaster-concertradar.md`

---

*本文件僅為合規研究，不構成法律意見；引用條款以官方頁面核查當日原文為準，條款可能不經通知更改。*
