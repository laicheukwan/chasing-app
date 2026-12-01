# TEST_PLAN.md — CHASING 功能及安全驗收

> 狀態：PASS／FAIL／NOT RUN／BLOCKED。
> 不得虛報測試成功；無法執行的測試標記 NOT RUN 或 BLOCKED，並寫明原因。
> 測試帳號：以兩個真實測試帳號（帳號 A、帳號 B）執行跨帳號測試，不再使用切換假帳號的方式（見 TODO_LIST.md #6 註記）。

## A06 安全修復（V0.2 本輪）

| 測試 ID | 對應任務 | 前置條件 | 測試方法 | 預期結果 | 實際結果 | 狀態 | 證據 |
|---|---|---|---|---|---|---|---|
| T-A06-01 | A06 | 分支版 index.html | 在行程卡、FanHub、安全提示三處入口各點一次舉報 | 彈窗正常開啟、被舉報對象正確帶入，無當機、無錯誤提示 | 4 處入口皆通過（行程卡報錯／糾錯、行程頁舉報／糾錯、FanHub 舉報、設定去舉報）：彈窗開啟、對象正確帶入、0 pageerrors、無錯誤提示。本輪 index.html 改版後重跑仍 PASS。註：重跑時曾因測試腳本用繁體「舉報／糾錯」對簡體頁面文字而誤判 FAIL（產品無問題），腳本已修正為簡體字串後重測通過 | PASS | v0.2/browser-test-results.md；Chrome 157＋puppeteer-core 無頭測試（2026-12-02；/tmp/pptr-test/test-a06.js，T-A06-01 重測見 test-a0601b.js） |
| T-A06-02 | A06 | 分支版 index.html | 提交一次舉報（指定對象）後檢查該對象信用分與評價列表 | 信用分與評價列表完全不變；舉報記入本機待辦 | 提交後 2 秒，信用分 4.5、交易 3 筆、評價 1 則位元組完全一致；舉報記入 localStorage chasing-reports-pending（target／type／detail／at） | PASS | 同上 |
| T-A06-03 | A06 | 分支版 index.html | 執行舉報遞迴／不扣分／跳脫函數的邏輯測試腳本 | 三項全數通過 | 17 項全數通過 | PASS | v0.2/test-a06.js：17 passed, 0 failed（2026-12-02） |
| T-A06-04 | A06 | 分支版 index.html | 以含 `<script>`、`<img onerror>` 等標籤的標題、內文、暱稱各送一次 | 畫面只顯示原文文字，不執行、不破版 | 標題 `<script>alert(1)</script>`、內文 `<img src=x onerror=alert(1)>`、暱稱 `<svg onload=alert(1)>` 皆渲染為 `&lt;` 實體，無 script／img 節點、無 alert、版面完整 | PASS | v0.2/browser-test-results.md（2026-12-02） |
| T-A06-05 | A06 | 分支版 index.html | 檢查 33 處 innerHTML 拼接點，逐一記錄 | 已修復／未發現風險／待後續（見下方盤點表） | 33 處全數檢查：escapeHtml 覆蓋約 70 處插值、safeUrl 覆蓋 5 處 href；其餘常數／系統生成值未發現風險 | PASS | v0.2/fix-a06.py：斷言式取代全數通過（2026-12-02） |
| T-A06-06 | A06 | 分支版 index.html | 跑 check-handlers.py 與 node --check（兩個 script 區塊） | 43／43，兩個區塊皆通過 | 43／43，兩個區塊皆通過（本輪改版後重跑，含 sw.js node --check） | PASS | check-handlers.py 43/43；node --check script 0、1 皆 OK（2026-12-02） |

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
| T-A01-01 | A01 | 本機 PostgreSQL 16.15（port 5433）＋stub auth／storage schema | 依序套用 0001–0008；以測試帳號 A／B／C＋匿名使用者執行 RLS 測試 54 項；以 anon／authenticated 執行授權測試 9 項；並行會話競態測試；S0 測試 9 項；S2 回歸測試 15 項 | 8 檔語法正確、可套用；RLS 越權全數被拒；授權測試通過；並行不繞過上限；S0／S2 測試通過 | 0001–0008 依序套用 exit 0（僅預期 NOTICE）；RLS 54 項全數通過；授權 9 項全數通過；並行測試修復後為 10 條（第二會話被守衛拒絕）；S0-00～S0-08 9 項全數通過；R-56～R-70（S2）15 項全數通過。註：S2 之後 03 測試檔斷言已更新（R-09／R-11／R-14／R-37 改為明確拒絕；R-45 預期改 6 筆、G-05 改 7 筆，因 C7 不再建立）；04-concurrency.sh 修復 set -e 導致結論印不出的問題 | PASS | v0.2/dbtest/rebuild.sh、03-rls-tests.sql、05-grant-check.sql、04-concurrency.sh、06-s0-tests.sql、07-s2-tests.sql（2026-12-02） |
| T-A01-02 | A01 | chasing-dev 設定「自動授予 API 權限：關閉」 | 檢查 0001–0006 有無 GRANT；新增 0007 顯式授權；以 anon／authenticated 驗證 | 無 GRANT 時 API 角色會被 42501 拒絕；0007 補授權後走到 RLS 層 | 0001–0006 確認無 GRANT；0007 已建並驗證 9 項通過（G-01～G-09） | PASS | v0.2/dbtest/05-grant-check.sql；ARCHITECTURE.md「0007 API 授權」章節 |
| T-A01-03 | A01 | 使用者 Mac 已安裝 Supabase CLI v3.5.0 並登入；link 尚未執行；遠端尚未套用 | 使用者在 Mac 執行 supabase/REMOTE_APPLY.md 第 3–5 步（link → 備份 → db push --dry-run），回報輸出；另在 Dashboard SQL Editor 執行唯讀查詢 Q1–Q6 回報結果 | dry-run 列出 0001–0008 共 8 檔、無 ERROR；Q1–Q6 全為 0（空庫證實） | 待跑 | BLOCKED | 阻斷：須使用者本人在 Mac 執行（link／備份／dry-run、Q1–Q6）；dry-run 通過且助理確認後才執行真正套用 |

### RLS 測試明細（T-A01-01，54 項全數通過；修復前 3 項 FAIL 已驗證為真漏洞並修復）

| 分組 | 測試 ID | 結果 |
|---|---|---|
| 匿名 | R-01 讀公開 profiles、R-02 讀 follows 為空、R-03 寫入被拒、R-48 讀已發布帖子 5 篇、R-49 看不到待審帖子 | PASS |
| 跨帳號隔離 | R-04～R-08（B 讀不到 A 的 follows／favorites／user_events／preferences／fanclubs）、R-18／R-19（非參與者讀不到／改不了對話）、R-25（非參與者讀訊息為空）、R-38（B 讀不到 A 的通知） | PASS |
| 敏感欄位 | R-09（credit_score／deals_count 改寫被明確拒絕，值維持 4.5／0，訊息無結構資訊；S2） | PASS |
| posts 狀態守衛 | R-11（帶 published 新增被明確拒絕，未寫入任何列；S2）、R-12（自行發布被拒）、R-13（B 改 A 的帖子 0 列）、R-14（author_id 轉移被明確拒絕，作者維持不變；S2） | PASS |
| conversations 狀態守衛 | R-15（申請人接受被拒）、R-16（帖主接受成功）、R-20（M1：修復前直接寫入 accepted 成功，修復後被明確拒絕）、R-45（A 讀到自己的對話 6 筆 C1–C6；C7 因 S2 被拒未建立）、R-47（被拒未關閉擋重申請，S6 已知行為） | PASS |
| messages | R-21（M2：修復前 A 改了 B 的訊息 body／sender_id，修復後被明確拒絕）、R-22（第 11 條被拒）、R-23（B 在 C2 發送成功，上限按人計）、R-24（非參與者發送被拒） | PASS |
| reports | R-26（B 看不到 A 的舉報）、R-27（管理員看到佇列 1 筆）、R-28（管理員更新狀態成功）、R-29（使用者改狀態 0 列） | PASS |
| claim_codes | R-30（使用者直接寫入被拒）、R-31（領取者讀到自己的碼）、R-32（無關者讀不到） | PASS |
| audit_log | R-33（使用者寫入被拒）、R-34（使用者讀為空）、R-35（管理員讀到 1 筆） | PASS |
| notifications | R-36（標自己的通知已讀成功）、R-37（user_id／type 改寫被明確拒絕，欄位維持不變；S2）、R-38（見上） | PASS |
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
| G-05 | 登入者 A 讀到自己的對話 7 筆（C1–C6＋C8；C7 因 S2 被拒未建立） | PASS |
| G-06 | A 在 C2 發第 11 條被守衛拒絕（非 42501，證明 INSERT 授權已通） | PASS |
| G-07 | 匿名讀到 A 的公開頭像 1 個 | PASS |
| G-08 | 登入者 A 上傳到自己的頭像資料夾成功 | PASS |
| G-09 | 登入者 B 讀不到 A 的 follows（授權未削弱 RLS） | PASS |

### 並行測試（S1，T-A01-01 一部分）

- 修復前：兩個會話同時以 A 身份向 C3（已有 A 的 9 條）發第 10 條，雙雙成功，C3 變 11 條——上限可被並行繞過。
- 修復後（guard_message_limit 加 pg_advisory_xact_lock）：重測 C3 為 10 條，第二會話被守衛拒絕（「每人每會話最多 10 條訊息」）。
- 測試腳本修正（2026-12-02）：04-concurrency.sh 原有 `set -e`，第二會話被拒時 psql 非 0 退出會直接中止腳本、印不出結論；已改為不用 `set -e`、以 exit code 判定（第二會話須被拒且總數 10 條才 PASS）。

### S2 回歸測試（D014，R-56～R-70，15 項全數通過）

| 測試 ID | 守衛 | 方法 | 預期結果 | 狀態 |
|---|---|---|---|---|
| R-56／R-57 | protect_profile_server_fields（0001） | A 改自己的 credit_score／deals_count；對照組改 bio | 改分數被明確拒絕、值不變、訊息無結構資訊；改 bio 放行 | PASS |
| R-58／R-59 | guard_post_status INSERT（0003） | A 帶 published／rejected 新增；對照組帶 pending／不帶 status 新增 | 非 pending 被明確拒絕、未寫入；pending 放行 | PASS |
| R-60／R-61 | guard_post_status UPDATE（0003） | A 轉移 author_id 給 B；對照組改自己帖子標題 | 轉移被明確拒絕、作者不變；改標題放行 | PASS |
| R-62／R-63／R-64 | guard_conversation_status INSERT（0003） | B 直接寫入 accepted 對話；B 帶 contact_revealed_at 寫入；對照組正常申請 | 前兩者被明確拒絕、未寫入；正常申請放行（pending、無揭露時間） | PASS |
| R-65／R-66 | guard_conversation_status UPDATE（0003） | B 改對話 post_id／initiator_id；對照組帖主接受申請 | 改關鍵欄位被明確拒絕；帖主接受放行 | PASS |
| R-67／R-68 | protect_notification_fields（0005） | A 改自己通知的 user_id／type／ref_id；對照組標已讀（只改 read_at） | 改欄位被明確拒絕；標已讀放行 | PASS |
| R-69／R-70 | protect_message_fields（0003） | A 改 B 訊息的 body／sender_id；對照組 B 標自己訊息已讀 | 改他人訊息被明確拒絕；標已讀放行 | PASS |

> 註：錯誤訊息皆為通用繁體中文，不含 SQL、欄位名、表名。service_role 對照沿用既有 R-55（03c-admin-check.sql）。

### S0 帳號刪除測試（D013，migration 0008）

| 測試 ID | 對應任務 | 前置條件 | 測試方法 | 預期結果 | 實際結果 | 狀態 | 證據 |
|---|---|---|---|---|---|---|---|
| T-S0-01 | S0 | 本機 PostgreSQL 16（port 5433）；0008 已套用；測試帳號 D（44444444…） | 跑 06-s0-tests.sql（S0-00～S0-08） | 9 項全數通過：私人資料無殘留、匿名化保留正確且 PII 已清除、顯示為「已刪除的使用者」、兩層權限皆擋下非 service_role、無孤立紀錄、auth.users 未被函數刪除、重複呼叫被拒 | 9 項全數通過；驗證中抓出並修復 2 個真問題：(1) reports_has_target 約束擋住「唯一目標即被刪帳號」的舉報匿名化，0008 已放寬；(2) 測試夾具對話 UUID 與 03 的 C6–C8 撞號，改用 bbbbbbbb-0011～0013。2026-12-02 第四批核查再抓出 2 個真問題並修復（探針實測）：(1) 對話 UPDATE 的 `anonymized_at is null` 過濾使雙方先後刪帳號時第二方 UUID 殘留，改為不設過濾、`anonymized_at` 以 coalesce 保留首次時間；(2) 帖子 venue／meet_where／meet_time 未經 redact_pii（實測殘留手機號），三欄同以 redact_pii 處理。修正後本機重驗：rebuild 87 項全過（RLS 54、授權 9、S0 9、S2 15），S0 探針 A／B 皆 PASS，無回歸。核查另確認：SECURITY DEFINER（prosecdef=t、擁有者 service_role）、search_path（SET search_path = public、全限定引用）、EXECUTE 僅 service_role（0008 在建立後立即 REVOKE anon／authenticated；維護注意：日後若 DROP＋CREATE 重建本函數，預設授權會再次放行，須重複 REVOKE）、重複執行被拒屬預期（S0-08）。設計限制（待使用者決定，見 TODO_LIST.md 開放項）：對方自由文字可能提及被刪帳號、散文式 PII 僅 best-effort、audit_log.target_id 保留 UUID、頭像檔案本體依賴 A02 Edge Function、Auth 刪除兩步流程失敗殘留、保留期限未定。 | PASS | v0.2/dbtest/06-s0-tests.sql（2026-12-02） |
| T-S0-02 | S0 | 遠端 chasing-dev 已套用 0008（待使用者確認套用指引後執行） | 在遠端以測試帳號重跑 06-s0-tests.sql 的等效驗證 | 與 T-S0-01 相同預期 | 待跑 | BLOCKED | 阻斷：遠端 migration 套用待使用者確認；另注意：anonymize_user 只能由 service_role JWT 呼叫，遠端驗證須經 A02 的 Edge Function 或帶 service_role 的測試呼叫，SQL Editor（postgres 身份、無 JWT）無法直接行使 |

### 離線快取及提示測試（D015，T-OFF-01～T-OFF-07，7 項全數通過）

| 測試 ID | 對應任務 | 前置條件 | 測試方法 | 預期結果 | 實際結果 | 狀態 | 證據 |
|---|---|---|---|---|---|---|---|
| T-OFF-01 | A04／PWA | 改版後 index.html＋分支 data/events.json（148 條） | 線上載入頁面，等待 3 秒 | 行程卡正常渲染；localStorage chasing-events-cached-at 已寫入；線上時離線橫條隱藏；無 pageerror | 行程卡 148 張，快取時間已寫入，橫條隱藏，0 pageerrors | PASS | v0.2/round3/offline-test.js、offline-test-results.md（2026-12-02） |
| T-OFF-02 | A04／PWA | T-OFF-01 通過（已有快取） | 攔截 events.json＋覆寫 navigator.onLine=false＋派發 offline 事件後重載 | 行程卡數量不變；橫條顯示快取時間；未滿 1 小時不顯示過期提醒 | 離線重載後仍 148 張；橫條顯示快取時間 | PASS | 同上 |
| T-OFF-03 | A04／PWA | 快取時間改為 2 小時前 | 離線重載 | 橫條加註「数据可能过期」 | 橫條顯示過期提醒 | PASS | 同上 |
| T-OFF-04 | A04／PWA | 全新瀏覽器 context（無快取） | 離線載入 | 行程卡 0 張；橫條與列表皆顯示合理空狀態 | 空狀態正確顯示 | PASS | 同上；註：從未訪問過網站的使用者首次離線仍只能看到空狀態（D015 明確不承諾修復，不採 HTML 內嵌快照） |
| T-OFF-05 | A04／PWA | 離線後恢復網路 | 派發 online 事件 | 快取時間更新，橫條隱藏，行程卡不變 | 快取時間已更新（2 秒前），橫條隱藏 | PASS | 同上 |
| T-OFF-06 | A04／PWA | 頁面切到背景再回前景 | visibilitychange 回到前景 | events.json 重新抓取 1 次 | 重新抓取 1 次 | PASS | 同上 |
| T-OFF-07 | A04／PWA | sw.js（staging/sw.js） | 以 Node vm 模擬 Service Worker 環境執行 install／activate／fetch | install 快取 8 項核心資源；activate 清除舊版 chasing-v2；公開 events.json 與靜態資源可快取；跨域 Supabase、/auth/callback、帶 token 查詢字串、/api/、帶 Authorization 標頭、POST 一律不攔截、不快取 | 全部通過；最終快取鍵只含核心資源＋events.json＋logo.png，無任何私人字樣 | PASS | 同上 |

> 測試方法限制（須誠實記錄）：CDP setOfflineMode 擋不住 file:// fetch，離線改用等效模擬（攔截 abort events.json＋覆寫 navigator.onLine＋派發 online／offline 事件）；SW 無法在 file:// 註冊，改以 Node vm 模擬執行 sw.js 驗證。**2026-12-02 第四批已補真實 SW 驗證**：localhost（python http.server）＋無頭 Chrome（Chrome 157＋puppeteer-core），R1–R7 全過——SW 註冊成功（activated，唯一快取 chasing-v3）、events.json 被快取、離線重載 148 張卡、橫條顯示快取時間且＞1 小時顯示「数据可能过期」、恢復連線後重抓且快取時間更新、回到前景重抓 1 次、0 pageerror；證據見 v0.2/round4/sw-real-test-results.md。**首訪競態（已查明、如實記錄）**：index.html 在 window load 才註冊 SW，首訪抓 events.json 發生在 SW 接管前，故首訪快照裡它不在 chasing-v3 內，線上重載一次後才寫入；首訪離線的 148 張卡由 localStorage（chasing-db）兜底，功能上沒有缺口。是否把 SW 註冊提早（例如改到 head 內聯註冊）屬於前端改動，本輪不做。T-OFF-04 的全新 context 離線在真實環境下見瀏覽器斷網錯誤頁（符合預期，SW 未安裝故無快取），應用程式層空狀態仍以 round3 模擬為準；T-OFF-07 的舊版清除與 6 類私人請求排除仍以 round3 vm 模擬為準（真實快取內容已驗證無私人字樣）。真實瀏覽器內的 SW 註冊與快取仍待部署到 HTTPS（GitHub Pages）後真機再驗一次。登出隔離僅驗證一半（站內現無登出流程，完整驗證待 A02 後的 T-V02-09）。

### 本機 stub 環境限制（須誠實記錄）

- 本機 PostgreSQL 16 以 stub auth schema（auth.users、auth.uid()／auth.jwt() 以 session 變數模擬身份）與 stub storage schema（storage.buckets／objects、storage.foldername）驗證；以下行為 stub 無法覆蓋，留待遠端套用後以真實 Auth／Data API／Storage 驗證：真實 JWT 簽發與驗證、GoTrue 註冊／驗證／重設流程、Realtime 訂閱、Storage 檔案本體上傳與 512 KB／格式限制的伺服器端執行、service_role key 的實際權限邊界、Supabase Dashboard 的備份與恢復操作。
- Supabase CLI 單機二進制檔已安裝（v0.2/bin/supabase，3.5.0），未執行 login／link／push；真正的 CLI dry run（supabase db push --dry-run、migration list）須使用者先完成 login＋link。**2026-12-02：使用者 Mac 已安裝 v3.5.0 並登入，dry-run 從 link 開始（指引見 supabase/REMOTE_APPLY.md）。**
- 並行工作線的本機環境有差異（須誠實記錄）：各子環境的 PostgreSQL 須各自安裝或重建（有工作線起初找不到 postgres，以快取 .deb 安裝；有工作線自建叢集改走 port 5434，因 5433 被另一工作線佔用）；全新叢集首次跑 rebuild.sh 須先預建 tester／service_role 角色（否則報錯，既有流程的雞生蛋問題，與 migration 無關）。

## V0.2 驗收（A01–A05，待 Supabase 專案建立後執行）

| 測試 ID | 對應任務 | 前置條件 | 測試方法 | 預期結果 | 實際結果 | 狀態 | 證據 |
|---|---|---|---|---|---|---|---|
| T-V02-01 | A02 | Supabase 專案已建（新加坡區） | 真實郵箱註冊、驗證、登入 | 註冊驗證信寄達，驗證後可登入 | 待跑 | BLOCKED | 阻斷：開發專案 chasing-dev 已建；遠端 migration 套用待使用者確認指引後執行（見 ARCHITECTURE.md 套用指引），套用前維持 BLOCKED |
| T-V02-02 | A02 | T-V02-01 通過 | 忘記密碼、重設密碼 | 重設信寄達，新密碼可登入，舊工作階段失效 | 待跑 | BLOCKED | 同上 |
| T-V02-03 | A02 | T-V02-01 通過 | 帳號刪除：未再驗證身份直接刪；再驗證後刪 | 未驗證無法刪除；刪除後舊工作階段全部失效，公開內容顯示為已註銷 | 待跑 | BLOCKED | 同上；S0 已決定（D013），資料庫層 T-S0-01 PASS；端到端仍待 A02 Edge Function 串接 anonymize_user＋Admin API 刪 Auth 帳號＋Storage API 刪頭像 |
| T-V02-04 | A02 | T-V02-01 通過 | 個人資料匯出 | 只匯出自己的資料，不含他人資料與任何金鑰 | 待跑 | BLOCKED | 同上 |
| T-V02-05 | A03 | T-V02-01 通過 | 帳號 A 在設備 1 設定暱稱、頭像、關注、收藏、個人行程；設備 2 登入同一帳號 | 設備 2 看到同一份資料 | 待跑 | BLOCKED | 同上 |
| T-V02-06 | A03 | T-V02-01 通過 | 收藏一條活動後，該活動從 events.json 移除 | 收藏歷史仍可查看快照（已結束／已移除） | 待跑 | BLOCKED | 同上 |
| T-V02-07 | A04 | 帳號 A、帳號 B | 帳號 B 直接呼叫 API 讀帳號 A 的收藏、對話、個人行程 | 全部被拒（回傳空或 403），不只畫面隱藏 | 待跑（資料庫層隔離已由本機 RLS 測試 R-04～R-08／R-18／R-25／R-38 覆蓋並通過；端到端 API 測試仍待遠端套用） | BLOCKED | 同上 |
| T-V02-08 | A04 | 訪客本機有暱稱、頭像、已加入頻道 | 訪客登入帳號後觸發合併，再重跑一次合併 | 雲端為空才寫入本機值；重跑不產生重複 | 待跑 | BLOCKED | 同上 |
| T-V02-09 | A04 | 帳號 A 已登入 | 登出後檢查本機 | 私人畫面、快取、即時訂閱已清除；共享行程快取保留 | 待跑（離線快取隔離已由本機 T-OFF-07 覆蓋並通過；登出流程本身須待 A02 有登入／登出後才可驗證） | BLOCKED | 同上 |
| T-V02-10 | A04 | 帳號 A 已登入 | 關閉 Supabase 連線（或模擬後端故障）後瀏覽 | 行程、日曆、地圖照常使用本機快取與共享 JSON | 待跑（離線快取及提示已由本機 T-OFF-01～07 覆蓋並通過；真實 Supabase 中斷測試仍待遠端套用） | BLOCKED | 同上；首次離線缺口已由 D015（B＋C）處理，見上方 T-OFF-04 備註 |
| T-V02-11 | A04 | 帳號 A 已登入 | 兩台設備同時改暱稱；雙擊提交同一發帖 | 後寫入者勝出，另一台下次同步被校正；重複提交只產生一筆 | 待跑 | BLOCKED | 同上 |
| T-V02-12 | A01 | Supabase 專案已建 | 以訪客身份嘗試新增帖子、發訊息、讀取舉報佇列；嘗試把自己帖子狀態改為 published、把信用分直接寫入新數值 | 全部被拒；API 回應不含他人郵箱、領取碼明文、service_role 金鑰 | 待跑（資料庫層對應行為已由本機 RLS 測試覆蓋並通過：R-03／R-12／R-09／R-20／R-21／R-24／R-27；端到端 API 測試仍待遠端套用） | BLOCKED | 同上 |
| T-A01-01 | A01 | 本機 PostgreSQL 16 驗證已完成 | 見上方「A01 migration 本機驗證」章節 | 見上方 | 0001–0008 套用成功；RLS 54 項＋授權 9 項＋並行測試全數通過；2026-12-02 第四批重驗 87 項全過（RLS 54、授權 9、S0 9、S2 15、並行 C3 守住 10 條） | PASS | 見上方 |
| T-V02-13 | A05 | Supabase 專案已建 | 驗證郵件、重設密碼郵件、過期連結 | 皆可正常寄達；過期連結有正確提示 | 待跑 | BLOCKED | 阻斷：SMTP 供應商已選 Resend Free（D016）；待使用者完成註冊＋階段一測試（onboarding@resend.dev 只寄本人）＋真實郵件驗證；遠端套用亦待確認 |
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
