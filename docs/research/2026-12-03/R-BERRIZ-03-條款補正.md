# R-BERRIZ-03：Berriz 條款引用補正

- 任務 ID：CHASING-BERRIZ-COMPLIANCE-C（子任務 C：條款研究文件補正＋授權申請信草稿）
- 父任務基線：`research/data-sources` 251288befe3539c089db911806de8da8cb001ae9
- 已批准決策：D26–D31（D27 批准起草書面授權申請信；D29 補正研究文件；D30 替代來源暫不立項）
- 研究日期：2026-12-04（CST）
- 工作目錄：`~/workspace/research/chasing-res-001-004/`
- 狀態：RESEARCHED / PENDING REVIEW（未標記 APPROVED）
- 性質：唯讀研究。**未修改正式採集器、Actions、前端、資料庫、main、v0.2-accounts-sync、migration、Supabase；未啟用新來源、未申請付費服務、未繞過平台限制、未聯繫平台申請授權、未探測 Berriz 新端點。**

> **凍結聲明**：本文件為**新增的補正記錄**，舊版檔案（`R07-05-berriz-terms.md`、`R08-03-berriz-合規覆核.md`、`resume-C-合規矩陣.md` 及其他歷史研究文件）**一律凍結、未作任何改動**。補正內容僅以本文件登記，舊文保留原貌以備追溯。
>
> **閱讀說明**：本文件嚴格區分三類陳述——
> - **已驗證事實**：本次以 `browser.open` 直接讀取官方條款頁原文，且附原始 URL 與核查日期（快照時間）。
> - **技術推論**：由已驗證事實推導的工程判斷，標明「推論」。
> - **待確認事項／UNVERIFIED**：本次無法核實者，留空、不推測填補。
>
> **本文件不是法律意見。** 條款解讀僅為合規風險標示，供決策者判斷；條款可能不經通知更改，引用以核查當日原文為準。條款原文以英文為準，中文皆為研究員的內容轉述，非官方譯文。
>
> **新鮮度說明**：本次 `browser.open` 返回的官方文件皆為新抓取快照，抓取時間 **2026-12-04 11:01–11:03 UTC（即 19:01–19:03 CST）**，較 R07-05／R08-03 使用的 2026-12-03 20:14 UTC 快照更新約 15 小時。**本輪快照確認條款版本無更新**（現行版仍為 2026-11-24 生效，全文仍為 516 行；舊版仍為 2025-06-30 生效，505 行；Service Guidelines 仍為 2026-06-30 生效，140 行；robots.txt 仍為 25 行）。結論的有效期以本次快照時間為準，啟用前須重核最新版。
>
> **基準說明**：本機研究目錄非 git checkout，父任務基線 commit 未於本機重核，沿用任務給定值。

## 0. 核對範圍與方法

本任務逐項核對 `R07-05-berriz-terms.md`（276 行）與 `R08-03-berriz-合規覆核.md`（293 行）的全部條款引用：條文號、行號、原文逐字、生效日期、URL。核對方法為本次重新直接讀取以下官方頁面全文（皆為 2026-12-04 11:01–11:03 UTC 新鮮快照）：

| # | 文件 | URL | 快照行數 | 生效日（附則） |
|---|---|---|---|---|
| E-C-01 | Terms of Use（英文，現行版） | https://statics.berriz.in/policy/en/terms.html | 516 行 | 2026-11-24（L512–L514） |
| E-C-02 | Terms of Use（英文，舊版） | https://statics.berriz.in/policy/en/terms_250630.html | 505 行 | 2025-06-30（L501–L503） |
| E-C-03 | Berriz Service Guidelines（英文） | https://statics.berriz.in/policy/en/guideline.html | 140 行 | 2026-06-30（L140） |
| E-C-04 | robots.txt | https://berriz.in/robots.txt | 25 行 | — |
| E-C-05 | Privacy Policy（英文，僅核對聯繫信箱） | https://statics.berriz.in/policy/en/privacy_250822.html | 508 行 | — |
| E-C-06 | 官方 API 文件搜尋 | （搜尋，無官方文件） | — | 2026-12-04 |

行號為 `browser.open` 返回的快照行號（0 起始），與 R07-05／R08-03 使用的同一編號方式一致，可直接比對。

## 1. 補正總表

| 編號 | 性質 | 項目 | 影響判定 |
|---|---|---|---|
| **N-1** | 更正（R07-05 發現，針對 `resume-C`） | `terms_250630.html` 的生效日：2026-06-30 → **2025-06-30** | 不影響（見 §4） |
| **N-2** | 新增（R07-05 發現） | 現行有效版本已更新為 **2026-11-24 版（516 行）**；此後引用應以新版為準 | 不影響五類判定；**引用基準改變**（見 §4） |
| **N-3** | 新增（R07-05 發現） | Service Guidelines 全文已核實（140 行，生效日 2026-06-30）；§3／§4 禁令與條款第 8 條互相加強 | 不改變判定方向；衝突跡象證據加強 |
| **N-5** | 更正（R08-03 發現，針對 R07-05） | 第 11 條被刪除的事由：並非「與公司提供的服務無關的貼文」；實際刪除為舊版第 2 項及舊版第 8 項尾句 | 不影響（見 §4） |
| **N-6** | 補充（R08-03 發現，針對 R07-05 §3.10） | 新版第 10 條第 2 項新增兩款公司使用會員貼文的許可 | 不影響（見 §4） |
| — | **本輪新發現** | **無新的引用誤差**（見 §2.6） | — |

**結論**：N-1／N-2／N-3／N-5／N-6 為全部須補正之處。本輪逐項重核全部關鍵條文引文後，**未發現 R07-05／R08-03 有任何其他條文號、行號、原文、日期或 URL 錯誤**。§3 為逐項核對無誤的完整記錄；§5 的 O-01～O-03 為補充觀察，**不是錯誤、無須補正**。

## 2. 逐項補正詳情

### 2.1 N-1：舊版條款生效日更正（R07-05 發現，針對 `resume-C`）

| 項目 | 內容 |
|---|---|
| **舊文** | `resume-C-合規矩陣.md` §3.1／§4 表格稱 `terms_250630.html` 版「生效日 2026-06-30」 |
| **新文** | 該版生效日為 **2025-06-30**。附則原文（舊版 L501–L503）：*“These Terms of Service shall take effect on June 30, 2025”*，與檔名 `250630`（25 年 06 月 30 日）一致。2026-06-30 是 Service Guidelines 的生效日，先前報告疑似將兩者混淆。 |
| **證據來源** | 本次新鮮快照：https://statics.berriz.in/policy/en/terms_250630.html，L501–L503（2026-12-04 11:01 UTC）；R07-05 §1.2 N-1、§2 E-B-02 |
| **本輪核對** | ✅ 確認屬實，補正成立 |
| **影響** | 不影響任何合規判定（見 §4）。僅日期記錄更正；此後引用舊版須寫 2025-06-30。 |

### 2.2 N-2：現行有效版本已更新（R07-05 發現）

| 項目 | 內容 |
|---|---|
| **舊文** | 先前報告（`resume-C`、R06-04）核查的版本為 `terms_250630.html`（2025-06-30 生效） |
| **新文** | App Store／Google Play 官方連結指向的通用版 `terms.html` 已是**新版，全文 516 行，附則生效日 2026-11-24**（L512–L514）：*“These Terms of Service shall take effect on November 24, 2026.”* 關鍵合規條文（第 4、8、10、12、13、18 條）在新版中實質不變（逐條比對見 §3），第 3 條第 6 項、第 6 條、第 11 條、第 14 條第 2 項、第 15 條第 4 項等有文字修訂。**此後引用 Berriz 條款應以 2026-11-24 版為準，250630 版僅作歷史對照。** |
| **證據來源** | 本次新鮮快照：https://statics.berriz.in/policy/en/terms.html，L512–L514，全文 516 行（2026-12-04 11:01 UTC）；R07-05 §1.2 N-2、§2 E-B-01 |
| **本輪核對** | ✅ 確認屬實，補正成立；本輪快照確認自 R07-05／R08-03 核查後**無更新** |
| **影響** | 五類判定不變；但**引用基準改變**：此後一切引用須以 2026-11-24 版的行號與文字為準（見 §4）。 |

### 2.3 N-3：Service Guidelines 全文已核實（R07-05 發現）

| 項目 | 內容 |
|---|---|
| **舊文** | 先前待確認事項 U-C-10：Service Guidelines 全文未核實 |
| **新文** | Guidelines 全文 140 行，**生效日 2026-06-30**（L140）：*“These Guidelines shall come into effect on June 30, 2026.”* 其中 §3 明文禁止「未經授權存取服務的伺服器或網路系統以盜取或查看資料」（L90）；§4 規定會員僅得在授權範圍內「個人保留或使用」官方內容（L96），並禁止「向未經授權的第三方提供內容」（L103）及為商業目的複製／修改內容（L101）。**Guidelines 是條款第 2 條第 2 項明文列為條款一部分的文件**（現行版 L27–L32），其禁令與條款第 8 條互相加強，而非僅供參考。 |
| **證據來源** | 本次新鮮快照：https://statics.berriz.in/policy/en/guideline.html，L90、L94–L105、L129–L138、L140（2026-12-04 11:01 UTC）；R07-05 §1.2 N-3、§2 E-B-03 |
| **本輪核對** | ✅ 確認屬實，補正成立；引文逐字相符（見 §3） |
| **影響** | 不改變判定方向；自動存取／資料儲存／再發布三類的衝突跡象證據**加強**（見 §4）。U-C-10 關閉。 |

### 2.4 N-5：第 11 條被刪除事由的更正（R08-03 發現，針對 R07-05）

| 項目 | 內容 |
|---|---|
| **舊文** | R07-05 §1.2 N-2、§3.10 及 §2 版本關係說明稱：新版第 11 條「刪除『與公司提供的服務無關的貼文』一項」（刪除貼文事由由 8 項減為 7 項，刪除該項） |
| **新文** | **該項並未刪除**：舊版第 6 項「the post is not related to the Service provided by the Company」（舊版 L226）→ 新版第 5 項「the post is not related to the Service provided by the Company」（現行版 L235），文字相同、僅順位前移。實際變更為兩處——(1) 刪除舊版第 2 項「the post corrupts the public order and morals」（舊版 L218）；(2) 刪除舊版第 8 項尾句「or the Company's policy」（舊版 L230：「the post is found to violate any applicable laws or the Company's policy」→ 新版第 7 項 L239 僅寫「the post is found to violate any applicable laws」）。新版第 11 條第 1 項共 7 項（現行版 L227–L239），舊版 8 項（舊版 L216–L230），對照如下： |

新舊對照（本輪新鮮快照核對，R08-03 §4.1 表格確認無誤）：

| 順位 | 舊版（2025-06-30，8 項） | 新版（2026-11-24，7 項） |
|---|---|---|
| 1 | 誹謗／中傷（L216） | 誹謗／中傷（L227） |
| 2 | **「the post corrupts the public order and morals」（L218）——已刪除** | 刑事關聯（L229） |
| 3 | 刑事關聯（L220） | 侵害著作權等權利（L231） |
| 4 | 侵害著作權等權利（L222） | 未經授權廣告（L233） |
| 5 | 未經授權廣告（L224） | **與公司服務無關（L235）——仍存在** |
| 6 | **與公司服務無關（L226）** | 刊登期已過（L237） |
| 7 | 刊登期已過（L228） | 違反適用法律（L239） |
| 8 | 違反適用法律**或公司政策**（L230） | —（「或公司政策」尾句已刪除） |

| 項目 | 內容 |
|---|---|
| **證據來源** | 本次新鮮快照：現行版 https://statics.berriz.in/policy/en/terms.html L221–L239；舊版 https://statics.berriz.in/policy/en/terms_250630.html L210–L230（2026-12-04 11:01 UTC）；R08-03 §4.1 |
| **本輪核對** | ✅ 確認屬實，補正成立；R08-03 §4.1 對照表逐行無誤 |
| **影響** | 不影響任何合規判定：第 11 條為貼文刪除事由，與自動存取／儲存／再發布的五類判定無關（見 §4）。 |

### 2.5 N-6：第 10 條第 2 項新版新增兩款（R08-03 發現，補充 R07-05 §3.10）

| 項目 | 內容 |
|---|---|
| **舊文** | R07-05 §3.10 的版本差異表未列出第 10 條第 2 項的修訂 |
| **新文** | 舊版第 10 條第 2 項（舊版 L189）僅一句話：公司未經會員同意，不得將會員貼文用於服務內展示以外的目的。新版第 10 條第 2 項（現行版 L193–L200）在同一句之後新增兩款許可——(1) 為服務宣傳之必要範圍內使用貼文（L196–L197：*“Use of posts to the extent they are necessary for the promotion of the Service (e.g., preparing promotional materials, selecting best comments, or other promotional activities within the Service)”*）；(2) 為統計分析與服務品質改善目的使用貼文（L199–L200：*“Use of posts for statistical analysis and other purposes aimed at improving the quality of the Service”*）。 |
| **證據來源** | 本次新鮮快照：現行版 https://statics.berriz.in/policy/en/terms.html L193–L200；舊版 https://statics.berriz.in/policy/en/terms_250630.html L189（2026-12-04 11:01 UTC）；R08-03 §4.2 |
| **本輪核對** | ✅ 確認屬實，補正成立 |
| **影響** | 不影響任何合規判定：此修訂約束的是**公司對會員貼文的使用**，不涉及 CHASING 對官方內容的抓取與轉載（見 §4）。僅補充版本差異記錄。 |

### 2.6 本輪新發現：無新的引用誤差

本輪以 2026-12-04 11:01–11:03 UTC 新鮮快照，逐項重核 R07-05 §3／§5 及 R08-03 §3／§4／§5／§7 的全部條款引用（條文號、行號、原文逐字、生效日期、URL），結果如下：

- **關鍵合規條文引文全部逐字相符**，行號與 R07-05／R08-03 記錄一致（見 §3 核對表）。
- **版本／日期／行數全部一致**：現行版 2026-11-24／516 行、舊版 2025-06-30／505 行、Guidelines 2026-06-30／140 行、robots.txt 25 行；自 R08-03 快照（2026-12-03 20:14 UTC）後**無更新**。
- **URL 全部有效且指向同一文件**：`terms.html`、`terms_250630.html`、`guideline.html`、`robots.txt`、`privacy_250822.html` 本輪皆成功讀取。
- 因此，**除 N-1／N-2／N-3／N-5／N-6 外，本輪未發現任何新的引用誤差**。§1 總表即為全部須補正之處的完整清單。

## 3. 逐項核對結果（本輪新鮮快照，全部無誤）

下表為 R07-05／R08-03 全部關鍵條文引用的本輪覆核結果。行號為本次快照行號；「結果」欄 ✅ 表示與報告記載逐字／逐項相符。

### 3.1 現行版 Terms of Use（2026-11-24，516 行）

| 條文 | 快照行號 | 報告引文／記載 | 結果 |
|---|---|---|---|
| 第 1 條第 1 項（營運方 Kakao Entertainment Corp.） | L6–L8 | 相符 | ✅ |
| 第 1 條第 2 項（韓國及全球會員均受約束） | L10 | 相符 | ✅ |
| 第 2 條第 2 項（Privacy Policy 與 Guidelines 為條款一部分） | L27–L32 | 相符 | ✅ |
| 第 3 條第 1–2 項（修訂權；一般 7 日／不利 30 日通知） | L38–L42 | 相符 | ✅ |
| 第 3 條第 6 項（Guidelines 重大修訂須公告＋個別通知） | L55–L56 | 相符 | ✅ |
| 第 4 條第 4 項（可因不當系統存取終止合約） | L71–L73 | *“The Company may reject a sign-up application or terminate a service use contract after approval if the Company determines in its reasonable discretion that it is not appropriate to approve the sign-up application because it has found any instances of inappropriate system access, account theft, or provision of false information during the sign-up application process.”* | ✅ 逐字相符 |
| 第 6 條第 3 項（中止服務須提前以電子郵件充分通知） | L101–L103 | 相符 | ✅ |
| 第 6 條第 4 項（免費服務變更／中止，法律有補償規定時依法律補償） | L105–L107 | 相符 | ✅ |
| 第 8 條第 1 項（僅個人非商業使用） | L126–L128 | *“The Members may use the content, i.e., posts, media clips, live streams, artist profiles, etc., provided through the Service (hereinafter ‘Content’) for personal and non-commercial purposes only, and the Members are allowed to engage in other activities permitted by the Company, such as posting comments to the content.”* | ✅ 逐字相符 |
| 第 8 條第 2 項（不得超出授權範圍使用內容） | L130–L131 | 相符 | ✅ |
| 第 8 條第 3 項柱文（未經公司同意從事下列行為者承擔全部民事及／或刑事責任） | L133–L134 | 相符 | ✅ |
| 第 8 條第 3 項第 1 款（禁商業目的） | L136 | *“Using the Service or content for commercial purposes;”* | ✅ 逐字相符 |
| 第 8 條第 3 項第 2 款（禁未經授權複製或散布） | L138 | *“Reproducing or distributing the content without authorization;”* | ✅ 逐字相符 |
| 第 8 條第 3 項第 7 款（禁未經授權存取伺服器／網路系統） | L148 | *“Accessing the server or network system for the Service in an unauthorized manner;”* | ✅ 逐字相符 |
| 第 8 條第 5 項（Guidelines 禁止行為亦不得從事） | L170–L171 | 相符 | ✅ |
| 第 10 條第 1 項（會員貼文版權歸會員） | L190–L191 | 相符 | ✅ |
| 第 10 條第 2 項（新增兩款公司使用會員貼文許可） | L193–L200 | 見 §2.5（N-6） | ✅ |
| 第 10 條第 6 項（公司內容版權歸公司；禁為營利加工販售） | L217–L219 | *“Copyright and other rights to any posts and content created by the Company shall vest to the Company. Members shall not use, nor shall they allow third parties to use, any materials posted within the Service for profit, including but not limited to engaging in an act of processing and selling information gained from using the Service, and infringement of copyright to the posts shall be governed by applicable laws.”* | ✅ 逐字相符 |
| 第 11 條第 1 項（刪除貼文事由 7 項） | L227–L239 | 見 §2.4（N-5 更正後） | ✅ |
| 第 12 條第 3 項（違規可刪除貼文、限制使用、取消會員資格或終止合約；行使前給予至少 10 日說明機會） | L258–L261 | 相符 | ✅ |
| 第 13 條（違反第 8 條或 Guidelines 致公司受損，可能承擔民事及刑事責任） | L270–L272 | *“The Company and the Members shall be responsible to each other for any damages caused by their respective fault. In particular, if the Company suffers damages due to a Member’s violation of Article 8 of these Terms or the Berriz Service Guidelines, such Member may be subject to civil and criminal liability resulting from such violation.”* | ✅ 逐字相符 |
| 第 14 條第 2 項（會員原因致服務中斷，公司免責，除非因公司故意或過失） | L279–L280 | 相符 | ✅ |
| 第 15 條第 4 項（付費產品以韓元計價） | L311–L312 | 相符 | ✅ |
| 第 18 條第 6 項（粉絲會內容僅限非商業使用） | L353 | *“The fan club members may use the content acquired during their use of the Fan Club Service only for non-commercial purposes.”* | ✅ 逐字相符 |
| 第 18 條第 7 項（禁將粉絲會專屬內容貼到服務外平台） | L355–L356 | *“Fan club members shall not post any content such as fan club-exclusive posts, videos, images, etc. provided as a benefit for using the Fan Club Service on any platform or social media other than the Service.”* | ✅ 逐字相符 |
| 第 18 條第 8 項（粉絲會會員須遵守 Guidelines 等） | L358–L359 | 相符 | ✅ |
| 第 18 條第 9 項第 2 款第 C 目（異常方式使用粉絲會服務，如駭客、冒充、非法程式，可永久限制） | L376–L377 | 相符 | ✅ |
| 第 24 條（準據法韓國法律，韓國法院管轄） | L500–L502 | 相符 | ✅ |
| 附則（生效日 2026-11-24） | L512–L514 | *“These Terms of Service shall take effect on November 24, 2026.”* | ✅ |

### 3.2 舊版 Terms of Use（2025-06-30，505 行）

| 條文 | 快照行號 | 報告引文／記載 | 結果 |
|---|---|---|---|
| 第 3 條第 6 項（重大修訂依本條通知） | L55–L56 | 相符 | ✅ |
| 第 4 條第 4 項（與現行版文字相同） | L71–L73 | 相符 | ✅ |
| 第 8 條第 1 項／第 3 項第 1／2／7 款（與現行版文字相同） | L122–L124／L132／L134／L144 | 相符 | ✅ |
| 第 10 條第 2 項（僅一句話，無新增兩款） | L189 | 見 §2.5（N-6） | ✅ |
| 第 10 條第 6 項（與現行版文字相同） | L206–L208 | 相符 | ✅ |
| 第 11 條第 1 項（刪除貼文事由 8 項） | L216–L230 | 見 §2.4（N-5 更正後） | ✅ |
| 第 14 條第 2 項（會員原因致服務中斷，公司免責；無「除非因公司故意或過失」） | L270 | 相符 | ✅ |
| 第 18 條第 6–7 項（與現行版文字相同） | L340–L343 | 相符 | ✅ |
| 附則（生效日 2025-06-30） | L501–L503 | *“These Terms of Service shall take effect on June 30, 2025”* | ✅ |

### 3.3 Service Guidelines（2026-06-30，140 行）

| 條款 | 快照行號 | 報告引文／記載 | 結果 |
|---|---|---|---|
| §3（禁未經授權存取伺服器／網路系統以盜取或查看資料） | L90 | *“Engaging in unauthorized access to the Service's servers or network systems to misappropriate or view data”* | ✅ 逐字相符 |
| §4（僅授權範圍內個人保留／使用） | L96 | *“Members may personally keep or use the Content officially provided within the Service within an authorized scope.”* | ✅ 逐字相符 |
| §4（禁為商業目的複製／修改內容） | L101 | 相符 | ✅ |
| §4（禁向未經授權的第三方提供內容） | L103 | *“Providing Content to unauthorized third parties”* | ✅ 逐字相符 |
| §6（違規可暫時或永久限制存取） | L129–L138 | 相符 | ✅ |
| 附則（生效日 2026-06-30） | L140 | *“These Guidelines shall come into effect on June 30, 2026.”* | ✅ |

### 3.4 robots.txt（25 行）與聯繫管道

| 項目 | 快照 | 報告記載 | 結果 |
|---|---|---|---|
| robots.txt 全文 25 行；`Allow: /`；禁 `/private/`、`/signin/`、`/signup/`、`/auth/`、`/account/`、`/my/`、`/notification/`、`/test-home/`、`/dev/`；附 sitemap | L0、L2、L4–L20、L23 | R07-05 §5.1、R08-03 §3（L0–L23，L23 為最後一則內容行 Sitemap，L24 為空行） | ✅ 相符 |
| `support@berriz.in` 為 Berriz 客服聯繫信箱（通用客服） | Privacy Policy L306（*“Contact: Berriz customer support … support@berriz.in”*）、L393、L501、L505 | R08-03 §7.2（多方交叉確認） | ✅ 存在性相符；**是否受理數據授權申請仍為 UNVERIFIED**（見 §6） |
| 官方 API 文件搜尋 | 本輪搜尋（2026-12-04）未返回任何 Berriz 官方開發者文件或公開 API 說明；結果僅有 Melon MCP Server（Melon 音樂服務，非 Berriz）、Kakao Corp. 開發者平台（母公司 KakaoTalk 等，非 Berriz）及上線新聞稿 | R07-05 N-4、R08-03 §7.1 | ✅ 定性不變：無官方公開／開發者 API 文件；`svc-api.berriz.in` 仍為非官方公開文件化的內部端點 |

## 4. 判定變化登記（補正對五類判定的影響）

判定基礎：現行版條款（生效日 2026-11-24）＋Service Guidelines（生效日 2026-06-30），核查快照 2026-12-04 11:01 UTC。

### 4.1 因補正而改變的判定：無

**沒有任何一項合規判定因 N-1／N-2／N-3／N-5／N-6 而改變。** 各項不改變的理由如下：

| 補正 | 不改變判定的理由 |
|---|---|
| N-1（舊版生效日 2026-06-30 → 2025-06-30） | 僅日期記錄錯誤；關鍵合規條文在兩版中實質相同，日期本身不參與五類判定的條文依據。 |
| N-2（現行版更新為 2026-11-24） | 改變的是**引用基準**（此後以 2026-11-24 版為準），不是判定結果；關鍵條文在新版中仍然存在、文字實質相同。 |
| N-3（Guidelines 全文核實） | 新增證據（Guidelines §3／§4）與條款第 8 條方向一致，**加強**而非推翻原有衝突跡象；五類判定的方向與等級不變。 |
| N-5（第 11 條更正） | 第 11 條為公司刪除會員貼文的事由清單，與自動存取／資料儲存／再發布／商業使用四類判定無關；更正前後皆不影響五類判定。 |
| N-6（第 10 條第 2 項補充） | 修訂約束的是**公司對會員貼文的使用**，不涉及 CHASING 對官方內容的抓取與轉載；與五類判定無關。 |

### 4.2 不變的判定（全部維持，與 R07-05／R08-03 一致）

| 權限 | 判定 | 依據（條文，現行版 2026-11-24） |
|---|---|---|
| ① 公開可讀 | ✅ 部分可讀 | 公告列表／詳情、日曆免登入可讀（2026-12-01 已驗證；本輪未重測端點可用性）；完整服務須註冊會員（第 4 條第 1–2 項）。**僅指人以瀏覽器免登入讀取頁面，不等於允許自動存取、儲存或轉載。** |
| ② 自動存取 | ❌ 有直接衝突跡象 | 第 8 條第 3 項第 7 款（L148）；第 4 條第 4 項（L71–L73）；Guidelines §3（L90）；無公開 API 文件 |
| ③ 資料儲存 | ❌ 無授權依據 | 條款全文無儲存／快取授權條文；第 8 條第 1 項（L126–L128）；第 10 條第 6 項（L217–L219）；Guidelines §4（L94–L105） |
| ④ 再發布 | ❌ 有直接衝突跡象 | 第 8 條第 3 項第 2 款（L138）；第 10 條第 6 項（L217–L219）；第 18 條第 7 項（L355–L356）；Guidelines §4（L101–L103） |
| ⑤ 商業使用 | ❌ 明文禁止 | 第 8 條第 1 項（L126–L128）；第 8 條第 3 項第 1 款（L136）；第 18 條第 6 項（L353）；Guidelines §4（L101） |

**其餘不變的定性（技術推論，與 R07-05／R08-03 一致）**：

- RES-006 審查 Major-1 經獨立重核確認屬實：現行每小時自動抓取並公開轉載，在條文字面上有直接衝突跡象；此一定性為條文字面與現行作法的對照結果，**不是法律結論**。
- 五類之中沒有任何一類為「明文允許自動採集後公開轉載」。即使 CHASING 目前為非商業免費工具，「個人」要件仍未滿足（公開網站轉載不是個人使用），前三類的衝突跡象不受「非商業」身分消除。
- robots.txt 的定位不變：`Allow: /` 允許善意爬蟲爬取公開頁，但它不是授權條款，不能凌駕第 8 條的禁令；且 robots.txt 規範的是公開網頁路徑，不涉及 `svc-api.berriz.in` 的 API 端點。
- `svc-api.berriz.in` 仍為非官方公開文件化的內部端點；無官方公開／開發者 API 文件（本輪搜尋再確認，見 §3.4）。
- 授權管道：唯一已驗證的聯繫管道為通用客服（`support@berriz.in`、客服中心 `https://berriz.in/en/support`、韓國電話 1522-7035）；其是否受理第三方數據使用授權申請仍為 **UNVERIFIED**（見 §6）。
- 建議維持 RES-007／RES-008「限制或停用（二選一，待批准）」；依 D12，本輪不改變正式採集狀態。

## 5. 補充觀察（不是錯誤，無須補正）

以下三項為本輪逐項核對時注意到的細節，**皆不構成 R07-05／R08-03 的引用誤差**，僅作版本差異記錄的完整性補充；不影響任何判定。

| 編號 | 觀察 | 說明 |
|---|---|---|
| O-01 | R07-05 §3.10 第 6 條行只提及第 3 項新增電郵通知，未提及第 2 項新增內容 | 新版第 6 條第 2 項（L97–L99）新增：公司限制／中止服務時，在事先通知可行的情況下，須提前通知開始時間、恢復時間與理由。舊版第 6 條第 2 項（舊版 L95–L96）無此句。R07-05 的描述本身無誤，僅未窮舉；第 6 條非關鍵合規條文，不影響判定。 |
| O-02 | R07-05 §3.10 未列出第 18 條第 13 項的修訂 | 新版第 18 條第 13 項（L397–L399）新增「in advance」及「對粉絲會會員權利義務有重大影響的變更須事先個別通知」；舊版第 13 項（舊版 L384–L385）僅寫「透過公告等通知」。R07-05 §1.2 N-2 的列舉有「等」字涵蓋，不構成錯誤；第 18 條第 13 項非關鍵合規條文，不影響判定。 |
| O-03 | R07-05 §3.5 提及 FANS 條款對照（第 10 條第 3 項第 12 款） | 該對照涉及另一平台（FANS）的條款，不在 Berriz 引用核對範圍內，本輪未重核，沿用原報告表述；不影響 Berriz 五類判定。 |

## 6. 未重核／待確認事項（沿用 R07-05／R08-03，本輪未改變狀態）

| # | 項目 | 原因／下一步 |
|---|---|---|
| U-B-01（沿用） | 行程「事實」與平台「內容」的法律邊界 | 須決策者／法律判斷；本文件不是法律意見 |
| U-B-02（沿用） | Berriz 條款韓文版全文 | 本輪僅讀取英文版；韓文版是否存在、內容是否與英文版一致，本次未核實 |
| U-B-03（沿用） | 日曆端點當前即時可用狀態 | 本輪依任務限制**未重新請求該端點**（不得探測）；R07-05／R08-03 的兩次 HTTP 403 記錄沿用原報告，端點即時可用狀態仍標 UNVERIFIED，不得以 403 推定端點失效或被封鎖 |
| U-B-04（沿用） | 條款修訂歷史（2025-06-30 → 2026-11-24 之間是否另有中間版本） | 兩版頁尾皆附「View the previous version」連結，本輪未逐一追溯中間版本；關鍵條文在兩版實質相同，中間版本不影響本次判定 |
| U-B-05（沿用） | X、YouTube、Instagram 三源的條款逐條核對 | 本任務範圍僅 Berriz；D30 替代來源暫不立項，啟用前須另行核查 |
| U-B-06（沿用） | Starship 官網使用條款全文 | 現行來源 3 的條款狀態仍未核實 |
| U-08-03-01（沿用） | 通用客服信箱 `support@berriz.in` 是否受理第三方數據使用授權申請 | 須待批准後實際聯繫方可確認；本輪僅驗證信箱存在性（Privacy Policy L306、L393、L501、L505）。授權申請信草稿見 `CHASING-Berriz-授權申請信-草稿.md`（僅供創始人審核，禁止寄出） |
| U-08-03-02（沿用） | Kakao Entertainment 是否另有未公開的合作／授權計畫 | 公開搜尋無法核實；僅能以聯繫管道問詢確認 |
| U-08-03-03（沿用） | 正式採集器（GitHub Actions）的 Berriz 兩源是否仍成功抓取 | 須閱讀 Actions 既有執行日誌確認；本輪未讀取日誌 |
| U-08-03-04（沿用） | 已發布事件中有多少含有經 `tokenClash` 合併的 Berriz 內容 | 須以執行日誌逐筆比對還原；無法從 id 計數得知 |

## 7. 研究方法與限制聲明

- **方法**：唯讀研究，僅用 `browser.search` 與 `browser.open` 讀取公開條款頁原文與搜尋結果；未登入任何帳號、未申請任何 API key、未啟用正式採集、未繞過存取控制、未修改任何正式檔案、未探測 Berriz 新端點、未重新請求日曆端點。舊版檔案凍結未動，補正僅以本新增文件登記。
- **新鮮度限制**：官方文件讀取結果為 2026-12-04 11:01–11:03 UTC 的抓取快照；快照之後的即時變更不在本次核查範圍內。本文件結論僅對核查快照當日讀取的版本（現行版生效日 2026-11-24）有效，啟用前須重核最新版。
- **非法律意見**：本文件的「直接衝突跡象」「明文禁止」等定性，指的是條文字面與現行／擬議作法的對照結果，不是法律結論；是否構成違約或侵權、以及「行程事實」與「內容」的邊界（U-B-01），須由決策者或法律專業判斷。
- **未執行事項**：未修改正式採集器、Actions、前端、資料庫、main、v0.2-accounts-sync、migration、Supabase；未啟用新來源；未申請付費服務；未聯繫任何平台申請授權；未推送或合併分支。
- **待決策事項**：D-B-03（是否將 N-1／N-2／N-3／N-5／N-6 登記入 `resume-C` 的更正附註及 R06-03 Source Registry 的 `license_note`）與 D-08-03-01（是否將 N-5／N-6 登記入 RES-007 報告的更正附註）——本文件即為該登記的內容草案，登記本身須待批准後由協調員執行；D-08-03-02（是否批准向 `support@berriz.in` 發送書面授權請求）須創始人確認授權申請信內容後才聯繫。

## 8. 來源清單（原始 URL，核查快照 2026-12-04 11:01–11:03 UTC）

- Berriz Terms of Use（現行版，生效日 2026-11-24）：https://statics.berriz.in/policy/en/terms.html
- Berriz Terms of Use（舊版，生效日 2025-06-30）：https://statics.berriz.in/policy/en/terms_250630.html
- Berriz Service Guidelines（生效日 2026-06-30）：https://statics.berriz.in/policy/en/guideline.html
- Berriz robots.txt：https://berriz.in/robots.txt
- Berriz Privacy Policy（僅核對聯繫信箱）：https://statics.berriz.in/policy/en/privacy_250822.html
- Berriz 客服中心：https://berriz.in/en/support
- 先前研究：`R07-05-berriz-terms.md`、`R08-03-berriz-合規覆核.md`、`resume-C-合規矩陣.md`、`CHASING-RES-006-審查.md`、`CHASING-Berriz-決策簡報.md`
- 授權申請信草稿（同任務子任務 C 交付）：`CHASING-Berriz-授權申請信-草稿.md`

---

*本文件僅為合規研究，不構成法律意見；引用條款以官方頁面核查當日原文為準，條款可能不經通知更改。舊版檔案凍結未動，補正僅以本文件登記。*
