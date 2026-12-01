# TEST_PLAN.md — CHASING 功能及安全驗收

> 狀態：PASS／FAIL／NOT RUN／BLOCKED。
> 不得虛報測試成功；無法執行的測試標記 NOT RUN 或 BLOCKED，並寫明原因。
> 測試帳號：以兩個真實測試帳號（帳號 A、帳號 B）執行跨帳號測試，不再使用切換假帳號的方式（見 TODO_LIST.md #6 註記）。

## A06 安全修復（V0.2 本輪）

| 測試 ID | 對應任務 | 前置條件 | 測試方法 | 預期結果 | 實際結果 | 狀態 | 證據 |
|---|---|---|---|---|---|---|---|
| T-A06-01 | A06 | 分支版 index.html | 在行程卡、FanHub、安全提示三處入口各點一次舉報 | 彈窗正常開啟、被舉報對象正確帶入，無當機、無錯誤提示 | 4 處入口皆通過（行程卡報錯／糾錯、行程頁舉報／糾錯、FanHub 舉報、設定去舉報）：彈窗開啟、對象正確帶入、0 pageerrors、無錯誤提示 | PASS | v0.2/browser-test-results.md；Chrome 157＋puppeteer-core 無頭測試（2026-12-02） |
| T-A06-02 | A06 | 分支版 index.html | 提交一次舉報（指定對象）後檢查該對象信用分與評價列表 | 信用分與評價列表完全不變；舉報記入本機待辦 | 提交後 2 秒，信用分 4.5、交易 3 筆、評價 1 則位元組完全一致；舉報記入 localStorage chasing-reports-pending（target／type／detail／at） | PASS | 同上 |
| T-A06-03 | A06 | 分支版 index.html | 執行舉報遞迴／不扣分／跳脫函數的邏輯測試腳本 | 三項全數通過 | 17 項全數通過 | PASS | v0.2/test-a06.js：17 passed, 0 failed（2026-12-02） |
| T-A06-04 | A06 | 分支版 index.html | 以含 `<script>`、`<img onerror>` 等標籤的標題、內文、暱稱各送一次 | 畫面只顯示原文文字，不執行、不破版 | 標題 `<script>alert(1)</script>`、內文 `<img src=x onerror=alert(1)>`、暱稱 `<svg onload=alert(1)>` 皆渲染為 `&lt;` 實體，無 script／img 節點、無 alert、版面完整 | PASS | v0.2/browser-test-results.md（2026-12-02） |
| T-A06-05 | A06 | 分支版 index.html | 檢查 33 處 innerHTML 拼接點，逐一記錄 | 已修復／未發現風險／待後續（見下方盤點表） | 33 處全數檢查：escapeHtml 覆蓋約 70 處插值、safeUrl 覆蓋 5 處 href；其餘常數／系統生成值未發現風險 | PASS | v0.2/fix-a06.py：斷言式取代全數通過（2026-12-02） |
| T-A06-06 | A06 | 分支版 index.html | 跑 check-handlers.py 與 node --check（兩個 script 區塊） | 43／43，兩個區塊皆通過 | 43／43，兩個區塊皆通過 | PASS | check-handlers.py 43/43；node --check script 0、1 皆 OK（2026-12-02） |

### innerHTML 盤點表（T-A06-05，A06 執行時填寫）

| 位置（函數） | 使用者輸入 | 處理 | 結果 |
|---|---|---|---|
| renderThreads（t.msg、t.postTitle） | 是 | escapeHtml 跳脫 | 已修復 |
| openThread（t.msg、t.reply） | 是 | escapeHtml 跳脫 | 已修復 |
| openContactModal（post.title、post.star、post.author） | 是 | escapeHtml 跳脫 | 已修復 |
| openReview（t.to、t.postTitle） | 是 | escapeHtml 跳脫 | 已修復 |
| renderClaims（f.title、f.star、c.code） | 是 | escapeHtml 跳脫 | 已修復 |
| submitReviewForm 寫入的評價文字 | 是 | escapeHtml 跳脫（渲染時） | 已修復 |
| submitPostForm 的標題／內文（渲染時） | 是 | escapeHtml 跳脫（渲染時） | 已修復 |
| 其餘 26 處 innerHTML 拼接點（行程卡、詳情、日曆、投票、頻道、領取碼、場館、標籤、信用徽章等） | 混合（行程資料／系統生成值） | escapeHtml／safeUrl 跳脫；常數與系統生成值未發現風險 | 已修復 |

> 註：toast() 呼叫走 textContent，不經 innerHTML，無需跳脫；`.ugc-item[data-id="..."]` 查詢用的 id 為系統生成（Date.now()／常數），風險低，列為待後續。

### 瀏覽器測試環境備註（T-A06-01／02／04，2026-12-02）

- 環境：Chrome 157.0.8103.81（/opt/meta-chromium/chrome）＋puppeteer-core 25.19.0，載入分支版 index.html（164,225 位元組，escapeHtml 71 處、openModal('reportModal') 1 處）＋分支 data/events.json（148 條），以 file://＋--allow-file-access-from-files 執行；Chrome 須加 --hatch-webgl-allowed-domains-file＋--hatch-webgl-allowed-domains-sha256（空白政策檔可啟動），本機 HTTP 會被 Chrome 157 本機網路存取檢查擋下。
- 非失敗觀察：舉報彈窗標籤原寫「被举报用户（选填，核实后将自动扣减信用分）」，與 A06「只受理、不自動扣分」行為矛盾；2026-12-02 已改為「被举报用户（选填，举报只受理、不自动扣分）」，check-handlers 43／43、node --check 兩區塊通過。

## A01 migration 本機驗證（V0.2 本輪，2026-12-02）

| 測試 ID | 對應任務 | 前置條件 | 測試方法 | 預期結果 | 實際結果 | 狀態 | 證據 |
|---|---|---|---|---|---|---|---|
| T-A01-01 | A01 | 本機 PostgreSQL 16.15（port 5433）＋stub auth／storage schema | 依序套用 0001–0007；以測試帳號 A／B／C＋匿名使用者執行 RLS 測試 54 項；以 anon／authenticated 執行授權測試 9 項；並行會話競態測試 | 7 檔語法正確、可套用；RLS 越權全數被拒；授權測試通過；並行不繞過上限 | 0001–0007 依序套用 exit 0（僅預期 NOTICE）；RLS 54 項全數通過；授權 9 項全數通過；並行測試修復後為 10 條（第二會話被守衛拒絕） | PASS | v0.2/dbtest/rebuild.sh、03-rls-tests.sql、05-grant-check.sql、04-concurrency.sh（2026-12-02） |
| T-A01-02 | A01 | chasing-dev 設定「自動授予 API 權限：關閉」 | 檢查 0001–0006 有無 GRANT；新增 0007 顯式授權；以 anon／authenticated 驗證 | 無 GRANT 時 API 角色會被 42501 拒絕；0007 補授權後走到 RLS 層 | 0001–0006 確認無 GRANT；0007 已建並驗證 9 項通過（G-01～G-09） | PASS | v0.2/dbtest/05-grant-check.sql；ARCHITECTURE.md「0007 API 授權」章節 |

### RLS 測試明細（T-A01-01，54 項全數通過；修復前 3 項 FAIL 已驗證為真漏洞並修復）

| 分組 | 測試 ID | 結果 |
|---|---|---|
| 匿名 | R-01 讀公開 profiles、R-02 讀 follows 為空、R-03 寫入被拒、R-48 讀已發布帖子 5 篇、R-49 看不到待審帖子 | PASS |
| 跨帳號隔離 | R-04～R-08（B 讀不到 A 的 follows／favorites／user_events／preferences／fanclubs）、R-18／R-19（非參與者讀不到／改不了對話）、R-25（非參與者讀訊息為空）、R-38（B 讀不到 A 的通知） | PASS |
| 敏感欄位 | R-09（credit_score／deals_count 改寫被觸發器還原） | PASS |
| posts 狀態守衛 | R-11（帶 published 新增被強制降為 pending）、R-12（自行發布被拒）、R-13（B 改 A 的帖子 0 列）、R-14（author_id 轉移被還原） | PASS |
| conversations 狀態守衛 | R-15（申請人接受被拒）、R-16（帖主接受成功）、R-20（M1：修復前直接寫入 accepted 成功，修復後強制為 pending）、R-45（A 讀到自己的對話 7 筆）、R-47（被拒未關閉擋重申請，S6 已知行為） | PASS |
| messages | R-21（M2：修復前 A 改了 B 的訊息 body／sender_id，修復後未被改動）、R-22（第 11 條被拒）、R-23（B 在 C2 發送成功，上限按人計）、R-24（非參與者發送被拒） | PASS |
| reports | R-26（B 看不到 A 的舉報）、R-27（管理員看到佇列 1 筆）、R-28（管理員更新狀態成功）、R-29（使用者改狀態 0 列） | PASS |
| claim_codes | R-30（使用者直接寫入被拒）、R-31（領取者讀到自己的碼）、R-32（無關者讀不到） | PASS |
| audit_log | R-33（使用者寫入被拒）、R-34（使用者讀為空）、R-35（管理員讀到 1 筆） | PASS |
| notifications | R-36（標自己的通知已讀成功）、R-37（user_id／type 改寫被還原）、R-38（見上） | PASS |
| reviews | R-50（A 評價 B 成功）、R-51（重複評價被唯一約束拒絕）、R-52（declined→closed 評價成功，現行政策允許，S5 已知寬鬆）、R-53（B 評價 A 成功）、R-54（非參與者評價被拒） | PASS |
| Storage 頭像 | R-39（A 上傳自己資料夾成功）、R-40（A 上傳 B 資料夾被拒）、R-41（頭像公開可讀）、R-42／R-43（A 更新／刪除 B 的物件 0 列） | PASS |
| 偏好與管理員 | R-44（S7：修復前使用者刪了自己的 preferences 列，修復後被擋下）、R-46／R-46b（is_admin() 一般 false／管理員 true）、R-55（service_role 發布 P6 成功） | PASS |

### 授權測試明細（T-A01-02，G-01～G-09 全數通過）

| 測試 ID | 內容 | 結果 |
|---|---|---|
| G-01 | 匿名讀到已發布帖子 6 篇（P1–P5＋03c 發布的 P6） | PASS |
| G-02 | 匿名讀 user_follows 為空（授權通、RLS 擋） | PASS |
| G-03 | 匿名寫入被拒（permission denied for table，0007 只給 anon SELECT） | PASS |
| G-04 | 登入者 A 讀到自己的 follows 1 筆 | PASS |
| G-05 | 登入者 A 讀到自己的對話 8 筆（C1–C8） | PASS |
| G-06 | A 在 C2 發第 11 條被守衛拒絕（非 42501，證明 INSERT 授權已通） | PASS |
| G-07 | 匿名讀到 A 的公開頭像 1 個 | PASS |
| G-08 | 登入者 A 上傳到自己的頭像資料夾成功 | PASS |
| G-09 | 登入者 B 讀不到 A 的 follows（授權未削弱 RLS） | PASS |

### 並行測試（S1，T-A01-01 一部分）

- 修復前：兩個會話同時以 A 身份向 C3（已有 A 的 9 條）發第 10 條，雙雙成功，C3 變 11 條——上限可被並行繞過。
- 修復後（guard_message_limit 加 pg_advisory_xact_lock）：重測 C3 為 10 條，第二會話被守衛拒絕（「每人每會話最多 10 條訊息」）。

## V0.2 驗收（A01–A05，待 Supabase 專案建立後執行）

| 測試 ID | 對應任務 | 前置條件 | 測試方法 | 預期結果 | 實際結果 | 狀態 | 證據 |
|---|---|---|---|---|---|---|---|
| T-V02-01 | A02 | Supabase 專案已建（新加坡區） | 真實郵箱註冊、驗證、登入 | 註冊驗證信寄達，驗證後可登入 | 待跑 | BLOCKED | 阻斷：開發專案 chasing-dev 已建；遠端 migration 套用待使用者確認指引後執行（見 ARCHITECTURE.md 套用指引），套用前維持 BLOCKED |
| T-V02-02 | A02 | T-V02-01 通過 | 忘記密碼、重設密碼 | 重設信寄達，新密碼可登入，舊工作階段失效 | 待跑 | BLOCKED | 同上 |
| T-V02-03 | A02 | T-V02-01 通過 | 帳號刪除：未再驗證身份直接刪；再驗證後刪 | 未驗證無法刪除；刪除後舊工作階段全部失效，公開內容顯示為已註銷 | 待跑 | BLOCKED | 同上；另須先決定 S0（帳號刪除與匿名化保留衝突，見 ARCHITECTURE.md） |
| T-V02-04 | A02 | T-V02-01 通過 | 個人資料匯出 | 只匯出自己的資料，不含他人資料與任何金鑰 | 待跑 | BLOCKED | 同上 |
| T-V02-05 | A03 | T-V02-01 通過 | 帳號 A 在設備 1 設定暱稱、頭像、關注、收藏、個人行程；設備 2 登入同一帳號 | 設備 2 看到同一份資料 | 待跑 | BLOCKED | 同上 |
| T-V02-06 | A03 | T-V02-01 通過 | 收藏一條活動後，該活動從 events.json 移除 | 收藏歷史仍可查看快照（已結束／已移除） | 待跑 | BLOCKED | 同上 |
| T-V02-07 | A04 | 帳號 A、帳號 B | 帳號 B 直接呼叫 API 讀帳號 A 的收藏、對話、個人行程 | 全部被拒（回傳空或 403），不只畫面隱藏 | 待跑（資料庫層隔離已由本機 RLS 測試 R-04～R-08／R-18／R-25／R-38 覆蓋並通過；端到端 API 測試仍待遠端套用） | BLOCKED | 同上 |
| T-V02-08 | A04 | 訪客本機有暱稱、頭像、已加入頻道 | 訪客登入帳號後觸發合併，再重跑一次合併 | 雲端為空才寫入本機值；重跑不產生重複 | 待跑 | BLOCKED | 同上 |
| T-V02-09 | A04 | 帳號 A 已登入 | 登出後檢查本機 | 私人畫面、快取、即時訂閱已清除；共享行程快取保留 | 待跑 | BLOCKED | 同上 |
| T-V02-10 | A04 | 帳號 A 已登入 | 關閉 Supabase 連線（或模擬後端故障）後瀏覽 | 行程、日曆、地圖照常使用本機快取與共享 JSON | 待跑 | BLOCKED | 同上；另有首次離線缺口（seed events 為空，見 ARCHITECTURE.md），修復選項待決定 |
| T-V02-11 | A04 | 帳號 A 已登入 | 兩台設備同時改暱稱；雙擊提交同一發帖 | 後寫入者勝出，另一台下次同步被校正；重複提交只產生一筆 | 待跑 | BLOCKED | 同上 |
| T-V02-12 | A01 | Supabase 專案已建 | 以訪客身份嘗試新增帖子、發訊息、讀取舉報佇列；嘗試把自己帖子狀態改為 published、把信用分直接寫入新數值 | 全部被拒；API 回應不含他人郵箱、領取碼明文、service_role 金鑰 | 待跑（資料庫層對應行為已由本機 RLS 測試覆蓋並通過：R-03／R-12／R-09／R-20／R-21／R-24／R-27；端到端 API 測試仍待遠端套用） | BLOCKED | 同上 |
| T-A01-01 | A01 | 本機 PostgreSQL 16 驗證已完成 | 見上方「A01 migration 本機驗證」章節 | 見上方 | 0001–0007 套用成功；RLS 54 項＋授權 9 項＋並行測試全數通過 | PASS | 見上方 |
| T-V02-13 | A05 | Supabase 專案已建 | 驗證郵件、重設密碼郵件、過期連結 | 皆可正常寄達；過期連結有正確提示 | 待跑 | BLOCKED | 阻斷：SMTP 供應商未確認；遠端套用亦待確認 |
| T-V02-14 | A06 | V0.2 各階段完成 | 既有功能回歸：行程列表、日曆、地圖、投票、FanHub、收信箱 | 無回歸問題 | 待跑 | NOT RUN | — |

## V0.3 規劃測試（僅列出，暫不執行）

| 測試 ID | 對應任務 | 測試方法 | 預期結果 | 狀態 |
|---|---|---|---|---|
| T-V03-01 | B03 | 帳號 A、帳號 B 在兩台設備完整走一次申請、同意、對話 | 真實收發訊息；全程無任何系統代發訊息 | NOT RUN |
| T-V03-02 | B04 | 同一會話由同一人連發第 11 條訊息；雙人同時發送 | 第 11 條被伺服器拒絕並提示原因；併發不繞過上限 | NOT RUN |
| T-V03-03 | B04 | 訊息含手機號與通訊帳號，帳號 B 查看；帳號 B 直接呼叫 API | 他人畫面看不到完整號碼；API 不回傳未打碼內容 | NOT RUN |
| T-V03-04 | B05 | 封鎖、舉報、未讀提示 | 功能正常；非參與者讀不到訊息 | NOT RUN |
| T-V03-05 | B02 | 未受邀帳號嘗試使用社群與聊天功能 | 無法使用 | NOT RUN |

## V0.4 規劃測試（僅列出，暫不執行）

| 測試 ID | 對應任務 | 測試方法 | 預期結果 | 狀態 |
|---|---|---|---|---|
| T-V04-01 | C01 | 交易狀態完整走一次申請→接受→確認→完成，另走取消與爭議 | 狀態轉換正確 | NOT RUN |
| T-V04-02 | C02 | 同一領取碼在兩台設備核銷 | 第二次核銷被拒，不可重複核銷 | NOT RUN |
| T-V04-03 | C03 | 未完成交易即評價；嘗試直接寫入信用分 | 未完成不得評價；信用分無法擅自修改 | NOT RUN |
| T-V04-04 | C04 | 爭議與舉報紀錄查詢 | 紀錄可追蹤 | NOT RUN |
