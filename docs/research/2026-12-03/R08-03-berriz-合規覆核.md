# R08-03：Berriz 合規覆核——條款、授權及替代來源再核實

- 任務 ID：CHASING-RES-008-W3（任務 3）
- 研究日期：2026-12-04（CST）
- 研究員：RES-008 子研究員
- 工作目錄：`~/workspace/research/chasing-res-001-004/`
- 狀態：RESEARCHED / PENDING REVIEW（未標記 APPROVED）
- 性質：唯讀研究。**未停用、未擴大採集、未繞過 HTTP 403、未修改正式採集器、Actions、前端、資料庫、main、v0.2-accounts-sync、migration、Supabase；未啟用新來源、未申請付費服務、未聯繫平台申請授權；未推送或合併分支。**
- 前置文件：`R07-05-berriz-terms.md`（本報告重新親自讀取條款全文後覆核其引用）、`resume-C-合規矩陣.md`（§3.1、§4）、`R07-06-coverage.md`（替代來源覆蓋率）、`R06-04-三團跨平台可行性.md`
- 決策依據：HQ-PM-D12（Berriz 維持現狀，繼續合規研究；正式採集變更須另行明確批准，不得擴大採集或繞過存取限制）——遠端 `DECISIONS.md` L303 已親自核對

> **閱讀說明**：本報告嚴格區分四類陳述——
> - **已驗證事實**：本次以 `browser.open` 直接讀取官方條款頁原文，或以唯讀方式讀取分支內檔案原文，且附原始 URL／路徑與核查日期。
> - **技術推論**：由已驗證事實推導的工程判斷，標明「推論」。
> - **候選方案**：尚未批准、尚未執行的建議做法，標明「候選方案」。
> - **待確認事項／UNVERIFIED**：本次無法核實者，留空、不推測填補。
>
> **本報告不是法律意見。** 條款解讀僅為合規風險標示，供決策者判斷；條款可能不經通知更改，引用以核查當日原文為準。條款原文以英文為準，中文皆為研究員的內容轉述，非官方譯文。
>
> **新鮮度說明（重要）**：本次 `browser.open` 返回的四份官方文件皆為同一抓取快照，抓取時間 **2026-12-03 20:14 UTC（即 2026-12-04 04:14 CST）**，即本任務開始（04:39 CST）前約 25 分鐘；以 `max_age_minutes=30` 要求更新副本仍返回同一快照。因此本輪「重新親自讀取」確認的是該快照的文字內容，快照之後的即時變更（如有）不在本次核查範圍內。結論的有效期以快照時間為準，啟用前須重核最新版。

## 0. 現行採集狀態（本次唯讀核實，分支內檔案證據）

| 項目 | 已驗證事實 |
|---|---|
| 採集器 | `chasing-app/scripts/fetch-events.mjs`：Berriz 公告（來源 6，`GET /service/v1/community/7/notices`＋逐則詳情）與 Berriz 日曆（來源 7，`GET /service/v1/calendar/schedule?communityId=7&year=&month=&timeZone=Asia/Seoul&languageCode=en`，取當月＋下月） |
| 頻率 | `.github/workflows/update-events.yml`：`cron: '0 * * * *'`，**每小時整點**自動執行 |
| 請求特徵 | 兩源皆附 `Origin: https://berriz.in` 與 `Referer: https://berriz.in/`（fetch-events.mjs L609–610、L682–683）；端點為未文件化的內部 API（見 §7.1） |
| 去重 | `dedupe()`（L785–804）：自動事件若與已策展事件 `tokenClash` 即跳過，不寫入；因此自動抓取的 Berriz 內容多數合併進既有策展事件、失去 `auto-berriz-*` id |
| 已發布數據 | `origin/main` 的 `data/events.json`（148 筆）中，僅 **1 筆**保留 `auto-berriz-cal-*` id（2026-12-02〈Renegade〉發行，日曆源；其餘 147 筆為其他 id）。**技術推論**：此數字不代表 Berriz 實際貢獻——經 `tokenClash` 合併的 Berriz 內容已失去來源標記，實際有多少已發布事件含有 Berriz 來源內容，**無法從 id 計數得知（UNVERIFIED，須以執行日誌逐筆比對）**。此為本次新增的溯源缺口記錄（見 §6.3） |

## 1. 總結論

### 1.1 核心判定：RES-007 的條文引用基本準確，五類判定不變；發現兩項引用更正

本輪重新親自讀取 Berriz 官方條款英文版**兩個版本全文**（現行版 516 行、舊版 505 行）＋Service Guidelines 全文（140 行）＋robots.txt（25 行）後確認：

- **關鍵合規條文全部仍然存在，文字與 RES-007 引文逐字相符**：第 4 條第 4 項、第 8 條第 1 項／第 3 項第 1／2／7 款、第 10 條第 6 項、第 12 條第 3 項、第 13 條、第 18 條第 6–7 項、第 18 條第 9 項第 2 款第 C 目（見 §3 對照表）。
- **條款版本／日期無更新**：現行版仍為 **2026-11-24 生效**（附則 L512–L514）；舊版仍為 **2025-06-30 生效**（附則 L501–L503）；Service Guidelines 仍為 **2026-06-30 生效**（L140）。行數與快照一致（516／505／140／25 行），未觀察到新版。
- **兩項引用更正（N-5、N-6，見 §4）**：皆不影響五類合規判定，但 RES-007 §3.10 的版本差異描述須修正登記。
- **五類判定不變**（見 §5）：公開可讀 ✅ 部分可讀；自動存取 ❌ 有直接衝突跡象；資料儲存 ❌ 無授權依據；再發布 ❌ 有直接衝突跡象；商業使用 ❌ 明文禁止。
- **授權可能性**：仍無官方公開／開發者 API 文件；未發現任何 API 授權計畫或授權申請管道；唯一已驗證的聯繫管道為通用客服（`support@berriz.in`、客服中心 `https://berriz.in/en/support`、韓國電話 1522-7035），其是否受理資料使用授權申請**未驗證**（見 §7）。
- **建議維持 RES-007「限制或停用（二選一）」**（見 §10）；依 D12，**本輪不改變正式採集狀態**，建議待批准。

### 1.2 本輪新發現（兩項更正＋三項新增）

| # | 項目 | 說明 |
|---|---|---|
| **N-5（更正）** | 第 11 條被刪除的事由 | RES-007 §3.10 稱新版第 11 條「刪除『與公司提供的服務無關的貼文』一項」。**有誤**：該項在舊版為第 6 項（terms_250630 L226），在新版仍為第 5 項（terms L235），並未刪除。實際被刪除的是舊版第 2 項「the post corrupts the public order and morals」（terms_250630 L218）；另舊版第 8 項尾句「or the Company's policy」在新版第 7 項中被刪除（新版只寫「violates any applicable laws」，terms L239）。合規判定不受影響（第 11 條非關鍵合規條文），但引用須更正。 |
| **N-6（更正／補充）** | 第 10 條第 2 項新版新增兩款 | RES-007 §3.10 未列出：新版第 10 條第 2 項新增兩款公司使用會員貼文的許可——(1) 服務宣傳用途（terms L196–197）、(2) 統計分析與服務品質改善用途（terms L199–200）；舊版第 2 項僅一句話（terms_250630 L189），無此兩款。此修訂與 CHASING 合規判定無關（約束對象為公司對會員貼文的使用），僅補充版本差異記錄。 |
| **N-7（新增）** | 日曆端點第二次 403 | 本輪以 `browser.open` 單次請求日曆端點，再次返回 **HTTP 403**（見 §6.2）。與 RES-007 的 403 合計為連續兩次公開文字抓取工具視角被拒；端點即時可用狀態仍標 **UNVERIFIED**，不得推定端點失效或採集器被封鎖。本輪依指示未重試、未更換參數、未以其他工具或端點繞過。 |
| **N-8（新增）** | 已發布數據的 Berriz 溯源缺口 | `origin/main` 的 `data/events.json`（148 筆）僅 1 筆保留 `auto-berriz-*` id；其餘 Berriz 內容經 `tokenClash` 合併後失去來源標記，實際 Berriz 佔比無法從 id 計數得知（見 §0、§6.3）。此缺口影響「Berriz 來源事件處置」（D-B-02）的執行——若決議下架或改為僅連結，須先以執行日誌逐筆還原來源，否則無法完整列出受影響事件。 |
| **N-9（新增）** | 授權管道核查結果 | 本輪搜尋未發現 Berriz／Kakao Entertainment 的開發者 API 文件、API 授權計畫或授權申請管道；通用客服管道已驗證存在（見 §7.2），但其是否受理資料使用授權申請未驗證。Kakao Entertainment 新聞稿稱 Berriz 為「IP 持有者與合作夥伴可加入的模組化平台」——此為 IP 入駐合作模式，非第三方數據授權計畫，不得以此推定存在數據授權管道。 |

### 1.3 五類權限判定總表（Berriz，現行有效版本 2026-11-24，與 RES-007 一致、無變化）

✅＝條款明文允許或已驗證可行；⚠️＝有條件／受限／灰色地帶；❌＝條款明文禁止或有直接衝突跡象；UNVERIFIED＝本次無法核實。「公開可讀」僅指人以瀏覽器免登入讀取頁面，不等於允許自動存取、儲存或轉載。

| 權限 | 判定 | 依據（條文，現行版） |
|---|---|---|
| ① 公開可讀 | ✅ 部分可讀 | 公告列表／詳情、日曆免登入可讀（2026-12-01 已驗證；本輪日曆端點公開抓取見 §6.2 的 403 記錄）；完整服務須註冊會員（第 4 條第 1–2 項） |
| ② 自動存取 | ❌ 有直接衝突跡象 | 第 8 條第 3 項第 7 款（禁未經授權存取伺服器／網路系統）；第 4 條第 4 項（可因不當系統存取終止合約）；Guidelines §3（禁未經授權存取伺服器／網路系統以盜取或查看資料）；無公開 API 文件 |
| ③ 資料儲存 | ❌ 無授權依據 | 條款全文無儲存／快取授權條文；第 8 條第 1 項僅個人非商業使用；第 10 條第 6 項公司內容版權歸公司；Guidelines §4 僅允許授權範圍內的個人保留／使用 |
| ④ 再發布 | ❌ 有直接衝突跡象 | 第 8 條第 3 項第 2 款（禁未經授權複製或散布）；第 10 條第 6 項（禁為營利加工販售服務所得資訊）；第 18 條第 7 項（禁將粉絲會專屬內容貼到服務外平台／社群媒體）；Guidelines §4（禁向未經授權的第三方提供內容） |
| ⑤ 商業使用 | ❌ 明文禁止 | 第 8 條第 1 項（僅個人非商業使用）；第 8 條第 3 項第 1 款（禁將服務或內容用於商業目的）；第 18 條第 6 項（粉絲會內容僅限非商業使用）；Guidelines §4（禁為商業目的複製／修改內容） |

**判讀要點（技術推論，與 RES-007 一致）**：五類之中沒有任何一類為「明文允許自動採集後公開轉載」。即使 CHASING 目前為非商業免費工具，「個人」要件仍未滿足（公開網站轉載不是個人使用），前三類的衝突跡象不受「非商業」身分消除。

## 2. 條款證據清單（本輪直接讀取）

| # | 文件 | 版本／生效日 | 證據連結 | 核查日期 | 讀取結果 |
|---|---|---|---|---|---|
| E-08-01 | Terms of Use（英文，現行版） | **生效日 2026-11-24**（附則，L512–L514） | https://statics.berriz.in/policy/en/terms.html | 2026-12-04（快照 2026-12-03 20:14 UTC） | 全文 516 行已讀；與 RES-007 記錄一致，無更新 |
| E-08-02 | Terms of Use（英文，舊版） | **生效日 2025-06-30**（附則，L501–L503） | https://statics.berriz.in/policy/en/terms_250630.html | 2026-12-04（快照 2026-12-03 20:14 UTC） | 全文 505 行已讀；與 RES-007 記錄一致 |
| E-08-03 | Berriz Service Guidelines（英文） | **生效日 2026-06-30**（附則，L140） | https://statics.berriz.in/policy/en/guideline.html | 2026-12-04（快照 2026-12-03 20:14 UTC） | 全文 140 行已讀；與 RES-007 記錄一致 |
| E-08-04 | robots.txt | — | https://berriz.in/robots.txt | 2026-12-04（快照 2026-12-03 20:14 UTC） | 全文 25 行已讀；與 RES-007 記錄一致（`Allow: /`，禁帳號／私有路徑） |
| E-08-05 | 官方 API 文件搜尋 | — | （搜尋，無官方文件） | 2026-12-04 | 以 “Berriz developer API documentation Kakao Entertainment public API” 搜尋，結果僅有上線新聞稿，無任何官方開發者文件或 API 說明（見 §7.1） |
| E-08-06 | 客服聯繫管道搜尋 | — | App Store／隱私政策／商店頁（見 §7.2） | 2026-12-04 | `support@berriz.in` 多方交叉確認；客服中心 `https://berriz.in/en/support`；韓國電話 1522-7035（僅韓國境內） |
| E-08-07 | 日曆端點單次公開請求 | — | `https://svc-api.berriz.in/service/v1/calendar/schedule?communityId=7&year=2026&month=12&timeZone=Asia/Seoul&languageCode=en` | 2026-12-04 | **HTTP 403**，未取得內容；未重試、未更換參數、未繞過（見 §6.2） |

**版本關係說明（已驗證事實，與 RES-007 一致）**：`terms.html` 頁尾附「View the previous version」連結；兩版行數差 11 行（516 vs 505）。**關鍵合規條文（第 4、8、10、12、13、18 條）在兩版中實質相同**，本報告 §3 以現行版為準引文，舊版差異另註（§4）。

## 3. 逐條覆核（現行版 2026-11-24，RES-007 引用逐字比對）

下表為 RES-007 引用的全部關鍵條文的本輪覆核結果：**引文內容全部無誤，行號與 RES-007 記錄一致**（行號為 `browser.open` 返回的快照行號）。

| 條文 | 現行版行號 | RES-007 引文 | 本輪覆核 |
|---|---|---|---|
| 第 1 條（營運方 Kakao Entertainment Corp.；準據法韓國法律見第 24 條） | L6–L8；L500–L502 | 相符 | ✅ 無誤 |
| 第 2 條第 2 項（Privacy Policy 與 Guidelines 為條款一部分） | L27–L32 | 相符 | ✅ 無誤 |
| 第 3 條第 6 項（Guidelines 重大修訂須公告＋個別通知） | L55–L56 | 相符 | ✅ 無誤 |
| 第 4 條第 4 項（可因不當系統存取終止合約） | L71–L73 | *“The Company may reject a sign-up application or terminate a service use contract … because it has found any instances of inappropriate system access, account theft, or provision of false information …”* | ✅ 逐字相符 |
| 第 8 條第 1 項（僅個人非商業使用） | L126–L128 | *“The Members may use the content … for personal and non-commercial purposes only …”* | ✅ 逐字相符 |
| 第 8 條第 3 項柱文（未經公司同意從事下列行為者承擔全部民事及／或刑事責任） | L133–L134 | 相符 | ✅ 無誤 |
| 第 8 條第 3 項第 1 款（禁商業目的） | L136 | *“Using the Service or content for commercial purposes;”* | ✅ 逐字相符 |
| 第 8 條第 3 項第 2 款（禁未經授權複製或散布） | L138 | *“Reproducing or distributing the content without authorization;”* | ✅ 逐字相符 |
| 第 8 條第 3 項第 7 款（禁未經授權存取伺服器／網路系統） | L148 | *“Accessing the server or network system for the Service in an unauthorized manner;”* | ✅ 逐字相符 |
| 第 8 條第 5 項（Guidelines 禁止行為亦不得從事） | L170–L171 | 相符 | ✅ 無誤 |
| 第 10 條第 6 項（公司內容版權歸公司；禁為營利加工販售） | L217–L219 | *“Copyright and other rights to any posts and content created by the Company shall vest to the Company. Members shall not use, nor shall they allow third parties to use, any materials posted within the Service for profit, including but not limited to engaging in an act of processing and selling information gained from using the Service …”* | ✅ 逐字相符 |
| 第 12 條第 3 項（違規可刪除貼文、限制使用、取消會員資格或終止合約；行使前給予至少 10 日說明機會） | L258–L261 | 相符 | ✅ 無誤 |
| 第 13 條（違反第 8 條或 Guidelines 致公司受損，可能承擔民事及刑事責任） | L270–L272 | 相符 | ✅ 逐字相符 |
| 第 18 條第 6 項（粉絲會內容僅限非商業使用） | L353 | *“The fan club members may use the content acquired during their use of the Fan Club Service only for non-commercial purposes.”* | ✅ 逐字相符 |
| 第 18 條第 7 項（禁將粉絲會專屬內容貼到服務外平台） | L355–L356 | *“Fan club members shall not post any content such as fan club-exclusive posts, videos, images, etc. provided as a benefit for using the Fan Club Service on any platform or social media other than the Service.”* | ✅ 逐字相符 |
| 第 18 條第 9 項第 2 款第 C 目（異常方式使用粉絲會服務，如駭客、冒充、非法程式，可永久限制） | L376–L377 | 相符 | ✅ 無誤 |
| Guidelines §3（禁未經授權存取伺服器／網路系統以盜取或查看資料） | L90 | *“Engaging in unauthorized access to the Service's servers or network systems to misappropriate or view data”* | ✅ 逐字相符 |
| Guidelines §4（僅授權範圍內個人保留／使用；禁向未經授權的第三方提供內容；禁為商業目的複製／修改） | L94–L105 | *“Members may personally keep or use the Content officially provided within the Service within an authorized scope.”*／*“Providing Content to unauthorized third parties”* | ✅ 逐字相符 |
| Guidelines §6（違規可暫時或永久限制存取） | L129–L138 | 相符 | ✅ 無誤 |
| robots.txt（`Allow: /`；禁 `/private/`、`/signin/`、`/signup/`、`/auth/`、`/account/`、`/my/`、`/notification/`、`/test-home/`、`/dev/`） | L0–L23 | 相符 | ✅ 無誤 |

## 4. 版本差異更正（N-5、N-6）

### 4.1 N-5：第 11 條被刪除事由的更正

| 項目 | 舊版（2025-06-30，8 項） | 新版（2026-11-24，7 項） |
|---|---|---|
| 第 1 項 | 誹謗／中傷（L216） | 誹謗／中傷（L227） |
| 第 2 項 | **「the post corrupts the public order and morals」（L218）** | 刑事關聯（L229） |
| 第 3 項 | 刑事關聯（L220） | 侵害著作權等權利（L231） |
| 第 4 項 | 侵害著作權等權利（L222） | 未經授權廣告（L233） |
| 第 5 項 | 未經授權廣告（L224） | **與公司服務無關（L235）** |
| 第 6 項 | **與公司服務無關（L226）** | 刊登期已過（L237） |
| 第 7 項 | 刊登期已過（L228） | 違反適用法律（L239） |
| 第 8 項 | 違反適用法律**或公司政策**（L230） | —（已刪除；新版第 7 項僅寫「違反適用法律」，「或公司政策」尾句已刪除） |

**結論**：實際變更為——刪除舊版第 2 項（敗壞公共秩序與善良風俗），並刪除舊版第 8 項的「或公司政策」尾句；「與公司提供的服務無關的貼文」一項**仍然存在**（舊第 6 項→新第 5 項）。RES-007 §3.10 與 §1.2 表格中「刪除『與公司提供的服務無關的貼文』一項」的表述**有誤**，應更正登記（待決策 D-08-03-01）。**合規判定不受影響**：第 11 條為貼文刪除事由，與自動存取／儲存／再發布的五類判定無關。

### 4.2 N-6：第 10 條第 2 項新版新增兩款（補充）

- 舊版第 10 條第 2 項（terms_250630 L189）：僅一句話——公司未經會員同意，不得將會員貼文用於服務內展示以外的目的。
- 新版第 10 條第 2 項（terms L193–L200）：在同一句之後新增兩款許可——(1) 為服務宣傳之必要範圍內使用貼文（如製作宣傳資料、選拔優秀評論，terms L196–L197）；(2) 為統計分析與服務品質改善目的使用貼文（terms L199–L200）。
- **合規判定不受影響**：此修訂約束的是公司對會員貼文的使用，不涉及 CHASING 對官方內容的抓取與轉載。僅補充版本差異記錄，RES-007 §3.10 的差異表應補登此項。

### 4.3 其餘版本差異（與 RES-007 §3.10 一致，本輪確認無誤）

| 條文 | 舊版 | 新版 | 影響 |
|---|---|---|---|
| 第 3 條第 6 項 | 重大修訂依本條通知 | 須「公告＋個別通知」 | 無（程序性） |
| 第 6 條 | 服務變更／中止，公司得不補償（除法律另有規定外） | 實質相同，文字重組，新增中止須提前以電子郵件充分通知 | 無 |
| 第 14 條第 2 項 | 會員原因致服務中斷，公司免責 | 增列「除非因公司故意或過失」 | 無 |
| 第 15 條第 4 項 | 無 | 新增：付費產品以韓元計價，外幣付款匯率隨市場波動 | 無 |

## 5. 合規矩陣（Berriz 單源，五類判定，逐項附條文、日期、URL）

判定基礎：現行版條款（生效日 2026-11-24，https://statics.berriz.in/policy/en/terms.html）＋Service Guidelines（生效日 2026-06-30，https://statics.berriz.in/policy/en/guideline.html），核查快照 2026-12-03 20:14 UTC。與 §1.3 同表，此處附逐項判定理由與現行作法對照。

| 權限 | 判定 | 條文依據（現行版） | 判定理由 |
|---|---|---|---|
| ① 公開可讀 | ✅ 部分可讀 | 第 4 條第 1–2 項（須註冊會員始取得會員身分）；公告／日曆免登入可讀為 2026-12-01 已驗證事實，非條文授權 | 公告列表／詳情、日曆免登入可讀（2026-12-01 已驗證；本輪日曆端點公開抓取見 §6.2）；完整服務須註冊會員。**僅指人以瀏覽器免登入讀取頁面，不等於允許自動存取、儲存或轉載。** |
| ② 自動存取 | ❌ 有直接衝突跡象 | 第 8 條第 3 項第 7 款（terms L148）；第 4 條第 4 項（terms L71–L73）；Guidelines §3（guideline L90） | 每小時無人值守自動呼叫未文件化的內部 API 端點（`svc-api.berriz.in`，見 §7.1），屬本款字面所指「未經授權存取伺服器／網路系統」的射程；Guidelines §3 更明言「盜取或查看資料」亦在禁止之列。是否構成法律上的「不當系統存取」，須由決策者／法律判斷，本報告不作法律結論。 |
| ③ 資料儲存 | ❌ 無授權依據 | 第 8 條第 1 項（terms L126–L128）；第 10 條第 6 項（terms L217–L219）；Guidelines §4（guideline L94–L105） | 條款全文無儲存／快取授權條文；Guidelines §4 的「個人保留或使用」限定在「授權範圍內」，而條款全文沒有任何條文授權以自動化方式保留後向不特定第三方（網站訪客）提供。 |
| ④ 再發布 | ❌ 有直接衝突跡象 | 第 8 條第 3 項第 2 款（terms L138）；第 10 條第 6 項（terms L217–L219）；第 18 條第 7 項（terms L355–L356）；Guidelines §4（guideline L101–L103） | 每小時抓取公告／日曆內容並寫入 `data/events.json`、於公開網站以事件形式提供，屬於「複製」後「散布」的字面射程；CHASING 未持有 Kakao Entertainment 的授權（先前研究未發現任何授權紀錄，本輪亦未發現）。第 18 條第 7 項的直接約束對象是粉絲會專屬內容（範圍窄於第 8 條），為加強而非唯一依據——即使某條公告不屬粉絲會專屬內容，第 8 條第 1 項／第 3 項第 2 款仍適用。 |
| ⑤ 商業使用 | ❌ 明文禁止 | 第 8 條第 1 項（terms L126–L128）；第 8 條第 3 項第 1 款（terms L136）；第 18 條第 6 項（terms L353）；Guidelines §4（guideline L101） | 條文明文禁止將服務或內容用於商業目的。CHASING 目前為非商業免費工具，此類目前不衝突（技術推論：現況相容，不等於授權）；日後若引入任何變現（廣告、聯盟行銷、付費功能），此款即直接適用。 |

**robots.txt 的定位（技術推論，與 RES-007 一致）**：`https://berriz.in/robots.txt`（25 行，E-08-04）允許善意爬蟲爬取公開頁（`Allow: /`，僅禁帳號／私有路徑），但它不是授權條款，不能凌駕第 8 條的禁令；且 robots.txt 規範的是公開網頁路徑，不涉及 `svc-api.berriz.in` 的 API 端點。

## 6. 日曆端點 HTTP 403 與現行採集狀態

### 6.1 本輪 403 記錄（據實記錄，不作過度推論）

- 本輪以 `browser.open` 單次請求日曆端點 `GET /service/v1/calendar/schedule?communityId=7&year=2026&month=12&timeZone=Asia/Seoul&languageCode=en`，返回 **HTTP 403（access denied）**，未取得內容。依任務限制與工具指示，**未重試、未更換參數、未以其他工具或端點繞過**。
- 此為**連續第二次**公開文字抓取工具視角被拒（第一次為 RES-007，2026-12-04 04:14 CST；第二次為本輪，2026-12-04 約 04:50 CST）。兩次皆為同一工具、同一端點、同一結果。
- 此 403 僅證明「本次公開文字抓取工具的請求被拒」，**不能證明**端點已下線、已封鎖採集器、或已改為須登入——抓取工具的客戶端特徵（IP、請求標頭）與正式採集器（GitHub Actions，附 `Origin`／`Referer` 標頭，見 §0）不同，兩者結果不可互相推定。
- 先前驗證（2026-12-01，日曆接口免登入可用）仍為最後一次成功的可用性驗證；**端點當前的即時可用狀態，本輪標 UNVERIFIED**。
- **新增建議（候選方案，須批准後由協調員執行）**：以合規方式確認正式採集環境的可用狀態——僅閱讀 GitHub Actions `update-events.yml` 的既有執行日誌（成功／失敗記錄），不發起新的探測請求、不更換參數、不繞過。若日誌顯示 Berriz 兩源持續成功，則 403 僅為抓取工具視角問題；若日誌顯示 Berriz 兩源持續失敗，則須按停止條件回報並由決策者定案（見 §11 D-08-03-04）。

### 6.2 兩次 403 的累積意義（技術推論）

- 單次 403 可視為偶發；連續兩次（間隔約半小時、同一工具）仍不足以推定端點狀態——抓取工具的出口 IP 可能被 WAF 規則擋下，而與端點本身的授權狀態無關。**不得以兩次 403 逕行認定端點失效、採集器被封鎖，或逕行認定採集器仍正常**；三種命題皆未獲證實，皆標 UNVERIFIED。
- 但兩次 403 構成一項**營運風險信號**：若正式採集器亦開始收到 403，現行每小時自動抓取將靜默產出空數據（或沿用舊數據），而 `dedupe`／`tokenClash` 機制不會告警來源失效。此風險與合規判定無關，屬採集可靠性事項，列入待決策 D-08-03-04（是否為採集器加來源級成功／失敗告警，候選方案）。

### 6.3 已發布數據的 Berriz 溯源缺口（N-8）

- `origin/main` 的 `data/events.json`（148 筆）僅 1 筆保留 `auto-berriz-cal-*` id（見 §0）。經 `tokenClash` 合併的 Berriz 內容已失去來源標記。
- **影響**：若決策者採行建議 B（停用）並要求「既有 Berriz 來源事件改為僅保留官方連結或暫時下架」（RES-007 D-B-02），執行者無法僅憑 `events.json` 的 id 列出全部受影響事件——須先以 Actions 執行日誌或重新比對還原來源。此為執行前置缺口，須在 D-B-02 決策時一併處理（待決策 D-08-03-05）。

## 7. 授權可能性調查

### 7.1 官方 API 授權：無

- 本輪以 “Berriz developer API documentation Kakao Entertainment public API” 搜尋（2026-12-04），結果僅有 Berriz 上線新聞稿（Kakao Entertainment 新聞稿、Korea Herald、allkpop、Music Business Worldwide 等），**未返回任何官方開發者文件、API 說明、開發者入口或授權申請頁面**。
- `svc-api.berriz.in` 仍為**非官方公開文件化的內部端點**，此一定性與 R06-04、RES-007 一致，本輪獨立確認。
- **技術推論**：無公開 API 文件即無「公開授權」可主張；現行呼叫未文件化端點的行為，在條文字面上只能歸入「未經授權存取」（第 8 條第 3 項第 7 款）的射程，不得以「端點打得開」推定已獲授權。

### 7.2 聯繫管道：僅通用客服已驗證存在

| 管道 | 內容 | 證據 | 是否受理資料授權申請 |
|---|---|---|---|
| 電子郵件 | `support@berriz.in` | App Store 官方列表（`apps.apple.com/us/app/berriz/id6737214694`，Customer Center／Contact 欄位）；Berriz 隱私政策頁（`statics.berriz.in/policy/en/privacy_250822.html`，GDPR 權利聯繫信箱）；`shop.berriz.in` 客服信箱；多方交叉一致 | **UNVERIFIED**——該信箱為通用客服信箱（1:1 問詢、訂單／帳號問題）；是否受理第三方數據使用授權申請，本輪未驗證 |
| 客服中心網頁 | `https://berriz.in/en/support` | App Store 官方列表 Customer Center 欄位 | **UNVERIFIED**——同上；且本輪未開啟該頁核對其問詢分類（開啟網頁屬公開頁面讀取，可由後續任務補核） |
| 韓國電話 | 1522-7035（僅韓國境內） | `shop.berriz.in`、berriz.in 頁尾 | **不適用**——用戶不在韓國境內；且電話管道不適合書面授權申請 |
| Kakao Entertainment 新聞稿 | Berriz 為「IP 持有者與合作夥伴可加入的模組化平台」 | `newsroom.kakaoent.com`（2025-03-25 上線稿） | **不適用**——此為 IP 入駐合作模式（藝人／內容 IP 加入 Berriz 開設社區），非第三方數據授權計畫；不得以此推定存在數據授權管道 |

**授權路徑評估（技術推論）**：

- 唯一可嘗試的授權路徑是向通用客服信箱 `support@berriz.in` 發送書面請求，說明 CHASING 為非商業免費工具、僅轉載行程事實與官方連結，請求允許低頻自動查詢或人工引用（沿用 RES-007 建議 C）。
- 成功機率**無法評估（UNVERIFIED）**：無任何公開紀錄顯示 Kakao Entertainment 曾向第三方授予 Berriz 數據使用授權；通用客服信箱通常只處理帳號／訂單／技術問題，授權請求可能不被受理或轉介無門。
- **未聯繫、未申請**：依 D12 與任務限制，聯繫須待批准後才進行；本輪僅調查管道存在性，未發送任何郵件或問詢。
- **D14 的約束**：HQ-PM-D14 開放 Layer 2／3 合規身份驗證，但「僅允許合法授權的來源及存取方式」——在取得授權前，Berriz 不得作為 Layer 2／3 身份驗證的授權來源引用。

### 7.3 授權條款：無可引用的授權條款

- 條款全文無任何「第三方數據授權」「API 授權」「合作夥伴數據使用」條文；第 8 條第 1 項僅允許「公司允許的其他活動」（如對內容發表評論），未列舉數據授權。
- **待確認事項**：Kakao Entertainment 是否另有未公開的合作／授權計畫（例如僅對 IP 持有者開放），本輪以公開搜尋無法核實，標 UNVERIFIED。

## 8. 替代來源評估（IVE 行程，逐項覆蓋度與合規性）

本節重用 R07-06／R06-04 的已驗證事實並註明出處；**本輪未重查**替代來源的頁面（任務範圍為 Berriz 覆核；替代來源頁面狀態沿用 2026-12-04 R07-06 的實查記錄）。合規狀態除註明者外皆為 UNVERIFIED——啟用任何替代來源前須另行逐條核對其條款。

| 替代來源 | 公開行程覆蓋度 | 合規性 | 評估（技術推論） |
|---|---|---|---|
| Starship 官網 IVE 頁（`starship-ent.com/musician/ive`） | ❌ 無行程表（R07-06 §4.5 實查：僅 2021–2026 專輯清單） | UNVERIFIED（U-B-06 沿用） | 不能替代 Berriz 的行程功能 |
| IVE 日本官網（`ive-official.com`） | 存在，行程內容 UNVERIFIED（R06-04 §3.1.1） | UNVERIFIED | 須實查行程內容與條款後再評估 |
| X 官方帳號（`@IVEstarship`、`@IVE_twt`） | ✅ 有（巡演、安可等公告；R06-04 §3.1.3） | UNVERIFIED（U-B-05 沿用；X API 已改 pay-per-use） | 覆蓋度高但非結構化，須逐條解析貼文文本；自動存取須付費 API，條款未逐條核對 |
| YouTube（頻道 ID `UC-Fnix71vRP64WXeo0ikd0Q`，已驗證） | ⚠️ 部分（MV／預告／直播預告；幾乎無售票結構化欄位） | UNVERIFIED（U-B-05 沿用；須免費 API key） | 僅作補充，不能作行程主源 |
| Instagram（`@ivestarship`） | ⚠️ 部分（海報／行程圖多為圖片內文，不可機讀） | UNVERIFIED（U-B-05 沿用；須 Meta App＋審核） | 僅作補充，不能作行程主源 |
| Melon Ticket（經 Berriz／X 公告連結引用） | ✅ 有（售票頁本身；R06-04 §3.1.5／§4.5） | 無公開 API；僅以人工核對公告連結方式引用，不得自動抓取座位／餘票 | 可作售票事實的引用源，不能作自動行程源 |
| Ticketmaster Discovery API | ✅ 有（海外場；IVE 藝人頁 ID 2860741 已驗證） | ✅ **唯一有官方 API 授權的來源**（須申請 key；條款保留限流／封鎖定時批量抓取之權，須改低頻＋快取；E2／`resume-C` §3.5） | 海外場補充；韓日場覆蓋 UNVERIFIED；須待批准 D-C-06 後有條件啟用 |
| Kakao 官方新聞稿（Berriz 入駐／活動公告） | 間接（僅能證明活動存在；R07-05 §7） | 公開新聞稿引用無合規疑慮（技術推論） | 不能作結構化行程源 |
| Bubble for STARSHIP | ❌ 無（1 對 1 私訊，非行程源；R06-04 §3.1.4） | 否決：付費牆內私訊，不得採集 | 不列為來源 |

**綜合評估（技術推論）**：

- **沒有任何單一替代來源能完整取代 Berriz**：Berriz 公告＋日曆是唯一同時具備「結構化行程（日期／場館／售票連結）＋免登入可讀＋高覆蓋」的 IVE 來源；X 覆蓋度接近但非結構化，Ticketmaster 只覆蓋海外場，Starship 官網無行程表。
- **三團通用層仍是官方社群（X／YouTube／Instagram）**（R07-06 §2）：三團皆有官方帳號，模式可重用，只須更換 handle／頻道 ID；但三者皆為非結構化貼文／圖片，且各自條款未逐條核對——替代來源的合規風險並未消失，只是從 Berriz 轉移到 X／YouTube／Instagram。
- **合規優先於覆蓋**：依 D14，Layer 2／3 身份驗證僅允許合法授權的來源及存取方式；任何替代來源的正式啟用，皆須先完成條款逐條核對並取得批准，不得以「覆蓋度高」為由逕行啟用。

## 9. 保留／限制／停用建議（候選方案，不得自行執行）

**以下皆為建議，不得自行改變正式採集狀態；每項皆標明待批准事項，由決策者定案後才執行。依 D12，Berriz 維持現狀，本輪不改變正式採集狀態。**

### 9.1 建議等級：維持 RES-007「限制或停用（二選一，待批准）」

- **建議 A（限制，較低衝擊）**：暫停每小時自動抓取與公開轉載全文的做法，改為**人工核對、僅附官方公告連結與開售時間**的引用模式：事件只記錄行程事實（日期、場館、售票連結），不複製公告正文、不長期快取全文；同時停止呼叫未文件化的 `svc-api.berriz.in` 端點，改以公開頁面人工核對。**候選方案**，須待批准。注意：此模式是否合規仍受 U-B-01（事實／內容邊界）影響，須決策者判斷。
- **建議 B（停用，較高保護）**：在合規決策完成前，暫停 Berriz 兩源（公告＋日曆）的正式採集，網站上既有 Berriz 來源事件改為僅保留官方連結或暫時下架，待取得 Kakao Entertainment 書面授權或合規決策後再恢復。**候選方案**，須待批准。執行前置缺口：須先以 Actions 執行日誌逐筆還原經 `tokenClash` 合併的 Berriz 內容（見 §6.3 N-8），否則無法完整列出受影響事件。
- **建議 C（授權路徑，長期）**：向 Kakao Entertainment 申請書面授權，說明 CHASING 為非商業免費工具、僅轉載行程事實與官方連結，請求允許低頻自動查詢或人工引用。**候選方案**，未聯繫、未申請，須待批准後才聯繫。聯繫窗口：`support@berriz.in`（App Store 官方客服信箱，本輪多方交叉確認，見 §7.2）；成功機率無法評估（見 §7.2）。
- **不建議**：維持現行每小時自動抓取並公開轉載不變。本輪覆核確認衝突跡象與 RES-007 相同（未減弱）；新增的 N-7（連續兩次 403）與 N-8（溯源缺口）為營運風險信號而非合規緩解。繼續維持等於接受第 8 條第 3 項第 2／7 款、第 4 條第 4 項及第 13 條的風險（帳號／合約終止、民事及／或刑事責任）。

### 9.2 待批准事項（沿用 RES-007 D-B-01～D-B-04，新增 D-08-03-01～D-08-03-05）

| 編號 | 事項 | 來源 |
|---|---|---|
| D-B-01（沿用） | Berriz 採行建議 A（限制）、建議 B（停用）或維持現況（三選一）；Registry 中 `berriz-ive` 的 `license_status` 改為 `blocked` 或維持 `review_needed` 並加註「現行使用中、待合規決策」 | §9.1 |
| D-B-02（沿用） | 既有 `data/events.json` 中 Berriz 來源事件的處置（保留／改為僅連結／下架） | §9.1 |
| D-B-03（沿用） | 是否將更正（N-1 生效日、N-2 現行版 2026-11-24、N-3 Guidelines 證據）登記入 `resume-C` 的更正附註及 R06-03 Source Registry 的 `license_note`；**本輪新增 N-5、N-6 一併登記** | §1.2、§4 |
| D-B-04（沿用） | 日曆端點當前可用狀態是否由正式採集環境另行確認（本輪 403 僅為抓取工具視角，見 §6.1） | §6.1 |
| D-08-03-01（新增） | 是否將 N-5（第 11 條更正）與 N-6（第 10 條第 2 項補充）登記入 RES-007 報告的更正附註 | §4 |
| D-08-03-02（新增） | 是否批准向 `support@berriz.in` 發送書面授權請求（建議 C），以及請求函的內容與用詞（須決策者確認後才聯繫） | §7.2、§9.1 |
| D-08-03-03（新增） | 替代來源的條款逐條核對順序：X、YouTube、Instagram 三源（U-B-05）與 Starship 官網（U-B-06）是否立項核對；核對前不得啟用正式採集 | §8 |
| D-08-03-04（新增） | 是否以合規方式確認正式採集環境的 Berriz 可用狀態（僅閱讀 Actions 既有執行日誌），以及是否為採集器加來源級成功／失敗告警（候選方案） | §6.1、§6.2 |
| D-08-03-05（新增） | 若採行建議 B，執行前是否先以 Actions 執行日誌逐筆還原經 `tokenClash` 合併的 Berriz 內容（N-8 溯源缺口），以完整列出受影響事件 | §6.3 |

## 10. 待確認事項（UNVERIFIED 清單，本任務）

| # | 項目 | 原因／下一步 |
|---|---|---|
| U-B-01（沿用） | 行程「事實」與平台「內容」的法律邊界（沿用 U-C-01） | 須決策者／法律判斷；影響建議 A 的人工引用模式是否合規 |
| U-B-02（沿用） | Berriz 條款韓文版全文 | 本輪僅讀取英文版（App Store 連結的官方英文版）；韓文版是否存在、內容是否與英文版一致，本次未核實 |
| U-B-03（沿用） | 日曆端點當前即時可用狀態 | 本輪公開抓取再次返回 HTTP 403（見 §6.1）；正式採集環境的可用狀態未確認，不得以本次 403 推定端點失效或被封鎖 |
| U-B-04（沿用） | 條款修訂歷史（2025-06-30 → 2026-11-24 之間是否另有中間版本） | 兩版頁尾皆附「View the previous version」連結，本輪未逐一追溯中間版本；關鍵條文在兩版實質相同，中間版本不影響本次判定 |
| U-B-05（沿用） | X、YouTube、Instagram 三源的條款逐條核對（沿用 U-C-09） | 本任務範圍僅 Berriz；替代來源的條款狀態未核對，啟用前須另行核查 |
| U-B-06（沿用） | Starship 官網使用條款全文（沿用 U-C-11） | 現行來源 3（Starship GraphQL）的條款狀態仍未核實 |
| U-08-03-01（新增） | 通用客服信箱 `support@berriz.in` 是否受理第三方數據使用授權申請 | 須待批准後實際聯繫方可確認；本輪僅驗證信箱存在性 |
| U-08-03-02（新增） | Kakao Entertainment 是否另有未公開的合作／授權計畫 | 公開搜尋無法核實；僅能以聯繫管道問詢確認 |
| U-08-03-03（新增） | 正式採集器（GitHub Actions）的 Berriz 兩源是否仍成功抓取 | 須閱讀 Actions 既有執行日誌確認（見 §6.1）；本輪未讀取日誌 |
| U-08-03-04（新增） | 已發布事件中有多少含有經 `tokenClash` 合併的 Berriz 內容 | 須以執行日誌逐筆比對還原（見 §6.3）；無法從 id 計數得知 |

## 11. 研究方法與限制聲明

- **方法**：唯讀研究，僅用 `browser.search` 與 `browser.open` 讀取公開條款頁原文與搜尋結果，以及唯讀 `git` 指令（`git rev-parse`、`git show`、`git diff --stat`、`git ls-tree`）讀取分支內檔案原文；未登入任何帳號、未申請任何 API key、未啟用正式採集、未繞過存取控制、未修改任何正式檔案。日曆端點的一次公開請求返回 HTTP 403，依限制與工具指示未重試、未更換參數、未以其他工具或端點繞過。
- **新鮮度限制**：官方文件讀取結果為 2026-12-03 20:14 UTC 的抓取快照（見卷首說明）；快照之後的即時變更不在本次核查範圍內。本報告結論僅對核查快照當日讀取的版本（現行版生效日 2026-11-24）有效，啟用前須重核最新版。
- **重用說明**：凡標「沿用 R06-04／R07-06／E2／`resume-C`」者，為先前研究已驗證之事實，本輪未重查；凡標「本輪」者，為本次重新直接讀取或搜尋。兩類在 §2、§7、§8 中逐項區分，不得混淆。
- **非法律意見**：本報告的「直接衝突跡象」「明文禁止」等定性，指的是條文字面與現行／擬議作法的對照結果，不是法律結論；是否構成違約或侵權、以及「行程事實」與「內容」的邊界（U-B-01），須由決策者或法律專業判斷。
- **未執行事項**：未修改正式採集器、Actions、前端、資料庫、main、v0.2-accounts-sync、migration、Supabase；未啟用新來源；未申請付費服務；未聯繫任何平台申請授權；未推送或合併分支。
- **基準說明**：研究分支 `research/data-sources` 遠端 HEAD `e8edd4203a7565a552e758d0e1191840b1db66d9`（任務給定，本輪以 `git rev-parse` 核對一致）；工程基線 `25ae56c070fbee97f96b68bcc97028e97b0fe6db`；研究基準 `868162299feda772205f27cf99b6023d06241bda`。

## 12. 來源清單（原始 URL／路徑，核查日期 2026-12-04）

- Berriz Terms of Use（現行版，生效日 2026-11-24）：https://statics.berriz.in/policy/en/terms.html
- Berriz Terms of Use（舊版，生效日 2025-06-30）：https://statics.berriz.in/policy/en/terms_250630.html
- Berriz Service Guidelines（生效日 2026-06-30）：https://statics.berriz.in/policy/en/guideline.html
- Berriz robots.txt：https://berriz.in/robots.txt
- Berriz Google Play：https://play.google.com/store/apps/details?id=com.berriz&hl=en-us&gl=us
- Berriz App Store：https://apps.apple.com/us/app/berriz/id6737214694
- Berriz 隱私政策（客服信箱佐證）：https://statics.berriz.in/policy/en/privacy_250822.html
- Berriz 客服中心：https://berriz.in/en/support
- Kakao Entertainment 上線新聞稿：https://newsroom.kakaoent.com/news/delve-into-kiiikiii-and-crushology-101-kakao-entertainments-global-fan-platform-berriz-launches-worldwide-unites-k-pop-k-drama-and-webtoon-enthusiasts/
- Berriz 日曆端點（公開請求 HTTP 403）：https://svc-api.berriz.in/service/v1/calendar/schedule?communityId=7&year=2026&month=12&timeZone=Asia/Seoul&languageCode=en
- 分支內檔案（`research/data-sources` clone）：`scripts/fetch-events.mjs`（Berriz 兩源 L59–66、L594–709；`dedupe` L785–804）、`.github/workflows/update-events.yml`（每小時 cron）、`data/events.json`（`origin/main`，148 筆）
- 先前研究：`R07-05-berriz-terms.md`、`R07-06-coverage.md`、`resume-C-合規矩陣.md`、`R06-04-三團跨平台可行性.md`、`補充證據-E2-ticketmaster-concertradar.md`

---

*本文件僅為合規研究，不構成法律意見；引用條款以官方頁面核查當日原文為準，條款可能不經通知更改。*
