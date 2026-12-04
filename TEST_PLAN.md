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
| reviews | R-50（A 評價 B 成功）、R-51（重複評價被唯一約束拒絕）、R-52（未接受對話寫評價被拒，階段 B 改為否定測試；declined→closed 寫評價 → 拒絕）、R-53（B 評價 A 成功）、R-54（非參與者評價被拒） | PASS |
| Storage 頭像 | R-39（A 上傳自己資料夾成功）、R-40（A 上傳 B 資料夾被拒）、R-41（頭像公開可讀）、R-42／R-43（A 更新／刪除 B 的物件 0 列） | PASS |

> 註（2026-12-03，V02-SEC-08）：上表為 0001–0008 驗證時的原始預期，歷史紀錄保留不改。F-09 暫停期起，R-50／R-51／R-52／R-53／R-54 改為暫停期預期（R-50／R-53 轉否定測試、R-51 改寫分流至 R-51-SR、R-52／R-54 維持否定方向拒絕層改為權限層），見下方「V02-SEC-08 實作與回歸」章節；完整回歸 333／333 PASS。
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
| T-V02-03 | A02 | T-V02-01 通過 | 帳號刪除：未再驗證身份直接刪；再驗證後刪 | 未驗證無法刪除；刪除後舊工作階段全部失效，公開內容顯示為已註銷 | 待跑 | BLOCKED | 同上；S0 已決定（D013），資料庫層 T-S0-01 PASS；階段 B（B02＋B03）已實作刪除狀態機（migration 0010＋delete-account Edge Function，本機 B02-01～21 21／23 PASS，2 項為既有跨套件順序問題）；端到端仍待遠端套用＋A02 Edge Function 驗證（T-S0-02） |
| T-V02-04 | A02 | T-V02-01 通過 | 個人資料匯出 | 只匯出自己的資料，不含他人資料與任何金鑰 | 待跑 | BLOCKED | 同上 |
| T-V02-05 | A03 | T-V02-01 通過 | 帳號 A 在設備 1 設定暱稱、頭像、關注、收藏、個人行程；設備 2 登入同一帳號 | 設備 2 看到同一份資料 | 待跑 | BLOCKED | 同上 |
| T-V02-06 | A03 | T-V02-01 通過 | 收藏一條活動後，該活動從 events.json 移除 | 收藏歷史仍可查看快照（已結束／已移除） | 待跑 | BLOCKED | 階段 B（B05）快照欄位已備妥（migration 0012，B05-01～19 19／19 PASS）；仍須遠端套用 0001–0013＋A03 前端實作後驗收 |
| T-V02-07 | A04 | 帳號 A、帳號 B | 帳號 B 直接呼叫 API 讀帳號 A 的收藏、對話、個人行程 | 全部被拒（回傳空或 403），不只畫面隱藏 | 待跑（資料庫層隔離已由本機 RLS 測試 R-04～R-08／R-18／R-25／R-38 覆蓋並通過；端到端 API 測試仍待遠端套用） | BLOCKED | 同上 |
| T-V02-08 | A04 | 訪客本機有暱稱、頭像、已加入頻道 | 訪客登入帳號後觸發合併，再重跑一次合併 | 雲端為空才寫入本機值；重跑不產生重複 | 待跑 | BLOCKED | 同上 |
| T-V02-09 | A04 | 帳號 A 已登入 | 登出後檢查本機 | 私人畫面、快取、即時訂閱已清除；共享行程快取保留 | 待跑（離線快取隔離已由本機 T-OFF-07 覆蓋並通過；登出流程本身須待 A02 有登入／登出後才可驗證） | BLOCKED | 同上 |
| T-V02-10 | A04 | 帳號 A 已登入 | 關閉 Supabase 連線（或模擬後端故障）後瀏覽 | 行程、日曆、地圖照常使用本機快取與共享 JSON | 待跑（離線快取及提示已由本機 T-OFF-01～07 覆蓋並通過；真實 Supabase 中斷測試仍待遠端套用） | BLOCKED | 同上；首次離線缺口已由 D015（B＋C）處理，見上方 T-OFF-04 備註 |
| T-V02-11 | A04 | 帳號 A 已登入 | 兩台設備同時改暱稱；雙擊提交同一發帖 | 後寫入者勝出，另一台下次同步被校正；重複提交只產生一筆 | 待跑 | BLOCKED | 同上 |
| T-V02-12 | A01 | Supabase 專案已建 | 以訪客身份嘗試新增帖子、發訊息、讀取舉報佇列；嘗試把自己帖子狀態改為 published、把信用分直接寫入新數值 | 全部被拒；API 回應不含他人郵箱、領取碼明文、service_role 金鑰 | 待跑（資料庫層對應行為已由本機 RLS 測試覆蓋並通過：R-03／R-12／R-09／R-20／R-21／R-24／R-27；端到端 API 測試仍待遠端套用） | BLOCKED | 同上 |
| T-A01-01 | A01 | 本機 PostgreSQL 16 驗證已完成 | 見上方「A01 migration 本機驗證」章節 | 見上方 | 0001–0008 套用成功；RLS 54 項＋授權 9 項＋並行測試全數通過；2026-12-02 第四批重驗 87 項全過（RLS 54、授權 9、S0 9、S2 15、並行 C3 守住 10 條） | PASS | 見上方 |
| T-V02-13 | A05 | Supabase 專案已建 | 驗證郵件、重設密碼郵件、過期連結 | 皆可正常寄達；過期連結有正確提示 | 待跑 | BLOCKED | 阻斷：SMTP 供應商已選 Resend Free（D016）；待使用者完成註冊＋階段一測試（onboarding@resend.dev 只寄本人）＋真實郵件驗證；遠端套用亦待確認 |
| T-V02-14 | A06 | V0.2 各階段完成 | 既有功能回歸：行程列表、日曆、地圖、投票、FanHub、收信箱 | 無回歸問題 | 待跑 | NOT RUN | — |

## 第五批：雲端備份＋dry-run 前置（2026-12-02，本輪；不含密碼的操作）

| 測試／核查 ID | 對應任務 | 方法 | 預期結果 | 實際結果 | 狀態 | 備註 |
|---|---|---|---|---|---|---|
| T-CLOUD-01 | A01 | 雲端工具盤點：`which psql pg_dump`、CLI `--version` | psql／pg_dump 可用、CLI 3.5.0 | 原本缺失，已用 apt 裝好 psql／pg_dump 16.15（`/usr/bin/psql`；`apt-get update -o Acquire::Languages=none && apt-get install -y --no-install-recommends postgresql-client-16`；VM 更換後重裝約需 10 分鐘，因 apt 出口頻寬約 13 kB/s）；CLI 3.5.0 存在，單一 binary、不自帶 Postgres 工具 | PASS | 僅客戶端；server 仍缺，見 T-CLOUD-04 |
| T-CLOUD-02 | A01 | 官方文件核對連線參數＋openssl s_client 驗證兩端 TLS | 主機／埠／用戶／模式／sslmode 與官方一致；憑證 SAN 與主機相符 | 6543 是 Transaction 模式、不是 Session pooler（Session 是同主機 5432）；直連 5432（用戶 postgres，Free IPv6-only）是 migration／pg_dump 正路；兩端真實 TLS 皆有效（TLS 1.3，SAN 相符，Supabase 私有 CA；系統預設 CA 商店驗證失敗屬預期，sslmode=require）。**更正**：先前「雲端 TCP 連通 OK、pooler TLS Verify 0」是出口代理攔截造成的假象（無憑證時 Verify 0 是空洞的，從未連上 Supabase） | PASS | 須修正的文件見下方 |
| T-CLOUD-03 | A01 | 密碼驗證失敗原因排查（不索取密碼；指引 vs 官方文件） | 定位失敗路徑與頭號嫌疑 | CLI 路徑下用戶格式錯誤可排除（CLI 自行連線，不手打用戶）；指引 §3「點顯示／複製密碼」是錯的（Dashboard 不顯示密碼）；頭號嫌疑：密碼特殊字元未做 URL 百分比編碼；次要：直連 IPv6-only、曾重設密碼、IP 封禁無法排除；Mac 自編客戶端只與手動 psql／pg_dump 路徑相關。9 條待確認問題已列出（見 HANDOFF.md 遠端套用狀態） | PASS | 診斷完成；密碼本身未索取、未驗證 |
| T-CLOUD-04 | A01 | 本機 PostgreSQL server 是否還在 | rebuild.sh 可跑 | **不在**：/usr/lib/postgresql、/var/lib/postgresql 皆不存在，本地 RLS 測試庫已隨 VM 更換消失；重跑本地測試須重裝 server（或 Docker）。客戶端重裝 ≠ server | BLOCKED | 不重跑已完成的測試；本地重驗待 server 重建 |
| T-A01-03 | A01 | `supabase db push --remote --dry-run`（須先 link；link 須密碼） | 只列印將套用的 migration，不寫入 | **未執行**：CLI `--help` 已核實 dry-run 只列印、不寫入（但仍須連遠端讀 migration 歷史）；前置 link 未完成（Mac 密碼驗證失敗）；雲端亦無合規密碼輸入途徑、且出口網路攔截 Postgres 連線、雲端 CLI 未登入（`Access token not provided`） | BLOCKED | 阻斷：密碼問題＋雲端出口攔截；待使用者用重設後的新密碼（2026-12-02 18:04 已重設）在 Mac 上重試 link→dry-run |
| T-BKP-01 | A01 | 遠端唯讀備份（`supabase db dump --remote` 或 pg_dump）＋完整性驗證 | 備份檔非空可用、還原比對一致 | **未執行**：同 T-A01-03，卡在密碼＋雲端出口攔截＋雲端 CLI 未登入。本機演練（第四批，本地測試庫）仍有效：pg_dump 94,330 位元組、還原比對一致 | BLOCKED | 備份檔絕不提交 GitHub |
| T-CLOUD-05 | A01 | 主對話實測雲端連線（2026-12-02 06:29）：pg_dump 直連 5432、openssl 兩端、api.supabase.com 443、雲端 CLI link | 定位雲端能否執行備份／dry-run | pg_dump 直連 5432 報 `received invalid response to SSL negotiation`；openssl 兩端皆 `wrong version number`（非 TLS 回應）；HTTPS 443 正常（api.supabase.com 回 401，未授權但連通）；雲端 CLI 未登入，`link` 在問密碼前報 `Access token not provided`。**結論：雲端無法執行遠端備份與真正 dry-run；唯一可行執行環境是使用者 Mac（2026-12-02 18:04 用戶已重設資料庫密碼，先前密碼均已失效）。**禁止繞過攔截（隧道、降級 TLS 皆不准） | PASS | 密碼只經由主對話 stdin 一次性傳遞，未寫入任何檔案；`remote-run/` 只有 migration 副本（已核對與分支一致），備份檔未產生 |

### 第 5 輪 migration 安全審查（靜態審查，2026-12-02 夜間任務；委派審查員完整報告已送達）

範圍：0001–0008 全檔逐行核對（1,290 行）＋物件計數複驗。**更正：本輪先前的自查結論「P0 缺陷 0 項」是錯的。**委派審查員的完整報告（2026-12-02 22:39 送達）指出 **1 項 P0、7 項 P1、12 項 P2，另 4 項待驗證**；自查只抓到其中 P1 兩項（T-REV-01/02）與 P2 三項（T-REV-06），漏了 P0（F-01：自查只驗了 M1 的 INSERT 分支，未驗 UPDATE 分支）。以下以委派審查員報告為準（編號 F-01–F-20、V-01–V-04），自查的 T-REV-01/02/06 已併入對應 F 項並以審查員版本為準。

**修復策略**：F-01（P0）已就地修正於 0003（見 T-REV-04），重跑測試 BLOCKED（本地測試庫已消失，待環境重建後補 R-65 及相關回歸）。F-02–F-07（P1）皆附確切修復 SQL，但 F-04 涉及產品決策（已發布帖子錯字修正流程）、F-08 涉及架構定案（D005 API 層遮罩），其餘須重跑相關測試——本地測試庫已消失，故本輪不就地改檔，全部記錄於下表、待測試環境重建後同批修復並重跑。F-09–F-20（P2）記錄待辦，V-01–V-04 待驗證（套用後唯讀核查或 A02 階段確認）。

**2026-12-02 階段 A 完成補記（V02-SEC-06）**：測試環境已重建（PostgreSQL 17.12，見 TEST-ENV-README.md）；F-01–F-08 全部修復並重跑驗證（T-REV-01～11 已更新）；第二輪 F-21–F-24、N-01、N-02 修復並經獨立審查驗證；第三輪 F-25（P1，INSERT 自帶 created_at 可偽造）修復並經獨立審查驗證結案；完整基線 126／126 PASS（RLS 54、授權 9、S0 9、S2 15、第 6 輪 R 15／G 5、第二輪 R 5／G 2、第三輪 R 12，並行 C3 通過），證據 dbtest/round6c-final.log；獨立安全審查結論：通過（唯一新發現 N-06 為 P3，見 T-REV-21）。

| 測試／核查 ID | 對應任務 | 內容 | 預期結果 | 實際結果 | 狀態 | 測試結果 | 備註 |
|---|---|---|---|---|---|---|---|
| T-REV-01（F-03） | A01 | messages 在 pending 對話中能否發送（同意門檻是否由資料庫強制） | 只有 accepted 對話可發訊息 | PASS——messages insert 政策已加 `c.status = 'accepted'`（0003 新 blob `5936db8c6a845918cd782cbb2e5cbbdc6b8af5e1`）；回歸 R-75（pending／declined／closed 發送被拒）、R-76（accepted 雙方可發）PASS；10 條上限不變（C3 並行重跑通過、G-06／G-13 仍拒第 11 條）。證據：dbtest/round6-final.log。 | 已修復，已驗證 | PASS | P1；V0.3 發訊息功能上線前必須修復並重跑 RLS／並行測試 |
| T-REV-02（F-02） | A01 | conversations 新增時 owner_id 是否等於帖子作者、帖子是否已發布 | 聯絡申請只能向帖子作者、針對已發布帖子提出 | PASS——0003 insert 政策＋guard INSERT 分支已加 owner＝作者／published／未軟刪檢查（0003 新 blob `5936db8c6a845918cd782cbb2e5cbbdc6b8af5e1`）；回歸 R-71（owner 非作者被拒）、R-72（pending／rejected／已軟刪申請被拒）、R-73（作者已刪帳號申請被拒）、R-74（正常申請通過）PASS；夾具 02b 已同步修正（先發布 P1–P5、C1–C5 改為 B→A）。證據：dbtest/round6-final.log。 | 已修復，已驗證 | PASS | P1；與 T-REV-01 同批修復 |
| T-REV-03 | A01 | 物件計數複驗（表／政策／觸發器／函數／索引／外鍵） | 與 ROLLBACK.md 第 0 節一致 | 表 14（RLS 全開）、政策 32（28 public＋4 storage）、觸發器 17（16 public＋1 auth）、函數 11、索引 18、外鍵 25（全 restrict）——全部一致第 6 輪修復後重計（PostgreSQL 17.12，chasing_test）：表 14（RLS 全開）、政策 32（28 public＋4 storage）、觸發器 20（原 17，＋trg_reports_guard_fields／trg_posts_mask_contact／trg_reviews_mask_contact）、函數 13（原 11，＋guard_report_fields／mask_contact_on_write）、索引 18（顯式建立者，不含主鍵／唯一自動索引）、外鍵 25（全 restrict）——其餘與 ROLLBACK.md 第 0 節一致。第 6 輪第二輪修復後重計（PostgreSQL 17.12，chasing_test）：表 14（產品；另 3 張測試 harness 表）、政策 32（28 public＋4 storage）、觸發器 26（25 public＋1 auth；原 20，＋trg_profiles_mask_contact、trg_user_preferences_protect_created_at、trg_user_follows／user_favorites／user_events／user_fanclubs_protect_created_at）、函數 14（原 13，＋protect_created_at）、索引 18、外鍵 25——其餘與 ROLLBACK.md 第 0 節一致。第 6 輪第三輪修復後重計（PostgreSQL 17.12，chasing_test）：表 14（產品；另 3 張測試 harness 表）、政策 32（28 public＋4 storage）、觸發器 35（34 public＋1 auth；原 26，＋9 個 trg_*_force_created_at）、函數 15（原 14，＋force_created_at_now）、索引 18、外鍵 25——其餘與 ROLLBACK.md 第 0 節一致。階段 B 完整重建後重計（2026-12-02，PostgreSQL 17.12，chasing_test_final，0001–0012＋00b）：表 18（RLS 全開）、政策 34（30 public＋4 storage）、觸發器 60 個 distinct（85 個 event 列；另 auth.users 1 個 on_auth_user_created）、函數 40、索引 49、外鍵 29（全 restrict）、public views 0、SECURITY DEFINER 16（見下方階段 B 註記 R-85 最終清單）。證據：dbtest/stage-b/final-rebuild.log、final-object-counts.txt。V02-SEC-08 完整重建後重計（2026-12-03，PostgreSQL 17.12，chasing_test_b07，0001–0013＋00b）：表 18（RLS 全開）、政策 34（30 public＋4 storage）、觸發器 62 個 distinct（89 個 event 列；另 auth.users 1 個 on_auth_user_created）、函數 42、索引 51（遷移層；重建庫量得 53，多出的 2 個為測試 scaffolding：`test_results_pkey`、`test_b02_jobs_pkey`）、外鍵 29（全 restrict）、public views 0、SECURITY DEFINER 17。證據：`dbtest/stage-b/sec08/sec08-run1-standard.log`。 | PASS | PASS | — |
| T-REV-04（F-01） | A01 | 先前修復是否仍在（M1／M2／S7／C3／anonymize 兩項） | 修復皆在檔內 | PASS——0003 的 INSERT 與 UPDATE 分支檢查皆確認在檔；R-65 已擴充為完整版（任一參與方 UPDATE 偽造 contact_revealed_at 被明確拒絕、值仍為 NULL、錯誤訊息無表名／欄位名）PASS；R-84（service_role 仍可寫入、正常 decline／close 不受影響）PASS；T-A01-01 conversations 相關項重跑全過（RLS 54＋S2 15）。證據：dbtest/round6-final.log。基線報告舊版「R-65 PASS」只覆蓋舊版案例，不代表 F-01 完整驗證，此處以擴充版為準。 | 已修復，已驗證 | PASS | P0；重跑測試：新增案例 R-65（任一參與方 UPDATE 偽造 contact_revealed_at 被明確拒絕、未寫入；service_role 仍可寫入；正常 accept／decline／close 不受影響；錯誤訊息不含表名／欄位名 D014）＋重跑 T-A01-01 conversations 相關項。測試環境重建後立即重跑；未重跑前不得宣稱已驗證 |
| T-REV-05 | A01 | RLS 與 0007 授權一致性、SECURITY DEFINER、anonymize 權限 | 授權模型與 RLS 一致；敏感函數僅 service_role | anon 僅 SELECT、authenticated CRUD（仍受 RLS 把關）、service_role BYPASSRLS；anonymize_user／redact_pii 皆 REVOKE anon／authenticated、僅 GRANT service_role，且 anonymize_user 有 OWNER TO service_role（守衛 current_user 判斷才放行）；handle_new_user 有 search_path 鎖定；is_admin 為純 SQL、無表參照。0007 的 alter default privileges 會自動授權未來新建函數——已在 0008 與 TEST_PLAN 備註維護警告（重建函數須重複 REVOKE）第 6 輪修復後備註：0007 的 storage 授權已收緊（F-07）、messages SELECT 已收回 authenticated（F-08a），授權模型仍與 RLS 一致；新增 2 個 SECURITY DEFINER 函數（guard_message_limit、mask_contact_on_write）皆有 search_path 鎖定；0007 的 alter default privileges 只保留 public schema（F-11 流程規範）。 | PASS | PASS | P2：未來新增 SECURITY DEFINER 函數時須記得 REVOKE（流程提醒，非程式缺陷） |
| T-REV-06（F-05 部分＋F-14 部分＋F-11） | A01 | P2 強化項（不改檔，記錄待辦） | — | (1) notifications 的 created_at 已隨 F-05 修復（0005 protect_notification_fields 已加檢查，R-79 覆蓋）；(2) Storage／posts／reports／conversations 建立仍無數量／頻率上限（待辦，見 T-REV-16）；(3) is_admin() search_path 未動（待辦）；(4) 0007 的 alter default privileges：storage 四條已刪除（F-07），public 保留（F-11 流程規範）。 | 部分已修復（(1) 已修復，已驗證） | PASS（第 (1) 項，R-79） | P2；公開內測前處理 (2)，(1)(3) 隨下次 migration 順手修 |
| T-REV-07（F-04） | A01 | 已發布帖子內容能否自由改（審核是否可被繞過） | 已發布帖子內容凍結，改內容須先下架再重新送審 | PASS——按已批准決策實作（作者可以修改自己發布的帖子，修改後必須重新審核），未用審查員的拒絕 SQL：guard_post_status UPDATE 分支在已發布帖子內容改動時將 new.status 置為 'pending'（0003 新 blob `5936db8c6a845918cd782cbb2e5cbbdc6b8af5e1`）；回歸 R-77（改標題→pending、匿名不可見、自行發布／轉移作者被拒）、R-78（正常下架放行）PASS。證據：dbtest/round6-final.log。第二輪 F-21（P1）：第一輪的 F-04 條件含 `and new.deleted_at is null`，作者可用兩次 UPDATE 繞過重審（先改內容＋下架、再取消下架，未審核內容即以 published 公開；審查員親手重現、修復者修復前探針證實）。已刪除該條件（0003 新 blob `052fb925f2805447cf9f748f0bcb52746ee25471`），已發布帖內容改動即轉 pending、無論是否同時下架；另加縱深防禦：已發布帖由已軟刪恢復顯示時亦轉 pending。回歸 R-86（改內容＋下架→pending、取消下架→仍 pending、匿名不可見、純下架→仍 published、恢復顯示→pending、單步改內容→pending）、R-90（service_role 下架／恢復不受限）PASS。證據：dbtest/round6b-final.log。 | 已修復，已驗證（按已批准決策） | PASS | P1；已批准決策：作者可改、改後轉 pending 重新審核（DECISIONS.md F-04）；審查員原拒絕方案已取代。 |
| T-REV-08（F-05） | A01 | created_at 能否由列擁有人任意改寫 | created_at 不可改寫 | PASS——0001 protect_profile_server_fields、0005 protect_notification_fields、0003 guard_conversation_status UPDATE 分支各加 created_at 改動即拒絕；posts 的 created_at 由 F-04 的 guard_post_status 覆蓋（改動即拒絕、不轉 pending）；回歸 R-79（四處 created_at 被拒、值不變）、R-80（正常寫入不受影響）PASS。新 blob：0001 `e283b99e70bac30b83f5dbe052b2c2bdcd0b5055`、0005 `1f06d50ac36dd992e0c75ffe955fdde7d3ee3ee3`、0003 `5936db8c6a845918cd782cbb2e5cbbdc6b8af5e1`。證據：dbtest/round6-final.log。第二輪 N-01（P2）：0002 四張集合表（user_follows／user_favorites／user_events／user_fanclubs）與 0001 user_preferences 的 created_at 先前無守衛、同 F-05 類別可偽造；已比照 F-05 掛共用 protect_created_at（改動即明確拒絕；0001 新 blob `f56d4f6d28cde246cda73fb16832cd64ceef15d7`、0002 新 blob `41bdc785a3a2074a8fa85dcef1eae050f7e7cdd5`）。回歸 R-89（五處改寫皆被拒、值不變、訊息無結構資訊；正常寫入不受影響；service_role 不受限）PASS。證據：dbtest/round6b-final.log。第三輪 F-25（P1）：INSERT 時自帶 created_at 可偽造（F-05／N-01 只覆蓋 UPDATE）；已按審查員推薦的覆寫修法修復——0001 新增共用函數 force_created_at_now（非 service_role 的 INSERT 一律強制覆寫 created_at 為 now()，service_role 豁免），九張使用者可 INSERT 的表（user_follows／user_favorites／user_events／user_fanclubs／posts／conversations／messages／reports／reviews）各掛一個 BEFORE INSERT 觸發器（0001 新 blob `61228506805bcdd195c0066dda522db128f16749`、0002 新 blob `1e51004d7bda01cc63029f1d843d0257ed871a84`、0003 新 blob `09bf58c5eeabd9c15eceb743f5a5b3fa53ef261f`、0004 新 blob `72d40761fda3e7d80a1635862ffdced1702e8f27`）；profiles／notifications／audit_log／claim_codes 無使用者 INSERT 路徑，未加修復。回歸 R-91～R-99（九張表 INSERT 自帶 2020-01-01 皆被覆寫為 now()）、R-100（posts 自帶未來日期 2030-06-01 同樣被覆寫）、R-101（service_role 帶值 INSERT 九張表皆原值存入）、R-102（正常不帶 created_at 的 INSERT 九張表皆不受影響）PASS；物件計數：觸發器 26→35、函數 14→15，其餘不變。證據：dbtest/round6c-final.log。更正（第三輪獨立審查 N-06，P3）：user_preferences 實有使用者 INSERT 政策（0001:152–154），上述「無使用者 INSERT 路徑」對該表說法不準確；該表未掛覆寫觸發器，見 T-REV-21。 | 已修復，已驗證 | PASS | P1；審查員自查的 T-REV-06(1) 只評 P2，審查員評 P1（頂帖向量），以審查員版本為準 |
| T-REV-09（F-06） | A01 | reports INSERT 能否偽造處理狀態 | 舉報新增時 status 只能是 open，handled_by／handled_at 不可自帶 | PASS——0004 新增 guard_report_fields()＋trg_reports_guard_fields（0004 新 blob `8dd91484336d2f979068bd2be46f893a1162b95f`）；回歸 R-81（(a) 帶 status='actioned'／handled_by 新增被拒、(b) 正常舉報放行、(c) 非管理員 UPDATE 0 列、(d) 管理員改狀態放行、改 detail／reporter 被拒）PASS；(e) S0 9 項重跑全過。注意：service_role 在 UPDATE 時全面放行（S0 匿名化須改寫 reporter_id 等欄位），與字面「只准改狀態與處理資訊」不同，見 round6-results.md §5 N-03。證據：dbtest/round6-final.log。 | 已修復，已驗證 | PASS | P1；重跑測試：(a) 帶 status='actioned'／handled_by 新增 → 拒絕；(b) 正常舉報（open）→ 放行；(c) 非管理員 UPDATE → 拒絕；(d) 管理員改 status／handled_by → 放行，改 detail／reporter → 拒絕；(e) S0 匿名化流程中 reports 改寫不受影響（S0 9 項重跑） |
| T-REV-10（F-07） | A01 | 0007 對 storage schema 的授權是否過寬 | 最小權限：只需 storage.objects 寫入 | PASS——0007 已按修復 SQL 修改（0007 新 blob `915616a3c1755ea9a37cc9aee79151efc022a31f`）；授權 9 項重跑全過；新增 G-10（authenticated 建 bucket 被權限拒絕）、G-11（本人頭像上傳／更新／刪除正常）、G-14（匿名讀頭像正常）PASS。V-01 真實 storage.buckets 政策核查仍待套用後唯讀核查。證據：dbtest/round6-final.log。 | 已修復，已驗證 | PASS | P1；重跑測試：授權 9 項重跑；新增案例：(a) authenticated 呼叫 Storage API 建 bucket → 被拒；(b) 頭像上傳／更新／刪除本人檔案仍正常；(c) 匿名讀取頭像仍正常。另做 V-01 唯讀核查 |
| T-REV-11（F-08） | A01 | D005「普通使用者無法透過 API 取得未打碼內容」是否在 migration 層實現 | 未打碼聯絡方式不可經 API 取得 | PASS（V0.2 範圍：封閉入口＋寫入遮罩；完整訊息 Edge Function 屬 V0.3，未做）——0007 收回 authenticated 對 messages 的直接 SELECT（0007 新 blob `915616a3c1755ea9a37cc9aee79151efc022a31f`）；guard_message_limit 改為 SECURITY DEFINER（0003 新 blob `5936db8c6a845918cd782cbb2e5cbbdc6b8af5e1`）；0008 新增 mask_contact_on_write 寫入遮罩（0008 新 blob `0ab1b7e2e7c825f0b5310603fd139428503aa158`）；回歸 G-12（直接查 messages 被權限拒絕、守衛函數直接呼叫報錯不洩漏）、G-13（accepted 發送仍正常、上限仍生效）、R-82／R-83（寫入遮罩／正常寫入不受影響）、R-85（無視圖、SECURITY DEFINER 恰為核准的 4 個）PASS。遮罩為 best-effort，不得對外宣稱已完全消除聯絡方式。證據：dbtest/round6-final.log。第二輪 F-22（P2）：寫入遮罩未覆蓋 posts.title，標題含手機號會原文存入；mask_contact_on_write 的 posts 分支已補 title 遮罩（0008 新 blob `df86aeb67f2df66c24a271cf20f0ef94d823df32`）；回歸 R-87（INSERT 與 UPDATE 路徑皆遮罩、正常標題原樣存入）PASS。第二輪 F-23（P2）：寫入遮罩未覆蓋 profiles.bio／nickname，bio 含手機號可被匿名讀到原文（profiles select 政策為 using (true)）；已比照 F-08b 加寫入遮罩觸發器 trg_profiles_mask_contact（0008 新 blob 同上）。依據：協調員依已批准的 F-08「公開 posts、reviews 等欄位須有伺服器端防洩漏措施」中的「等欄位」所做的實施決定，供用戶最終確認。回歸 R-88（UPDATE 與 INSERT 路徑皆遮罩、匿名只讀到遮罩後的值、正常 bio／nickname 原樣存入）PASS。第二輪 F-24（P2，文字更正＋已知限制）：第一輪報告『寫入（INSERT／UPDATE 標已讀）仍保留』的說法不成立——只對『不帶 RETURNING 的 INSERT』成立；UPDATE 標已讀因 PostgreSQL 要求 SELECT 權限而被 42501 拒絕（G-16 實測），PostgREST return=representation 的 INSERT 亦同，只有 return=minimal 可寫入。已更正 round6-results.md §2 F-08a 文字；記錄為 V0.2 已知限制（直接 API 的標已讀已封閉，V0.3 由 Edge Function 負責）；不建議為此恢復 SELECT；未改程式碼。回歸 G-16（authenticated 標已讀預期 42501、目標訊息 read_at 仍為 NULL）PASS。第二輪 N-02（縱深防禦）：anon 對 messages 的 SELECT 已一併收回（0007 新 blob `9d1923f6e3777204ccb49341ade8a4232fbffd94`）；anon 查 messages 恆為 0 列（RLS 擋下，無洩漏），收回零功能影響，防日後政策誤改開口。回歸 G-15（anon 查 messages → 42501；authenticated 直接查 → 42501 不變；accepted 發送仍正常由 G-13 重跑覆蓋）PASS。證據：dbtest/round6b-final.log。 | 已修復，已驗證（V0.2 範圍） | PASS | P1；V0.2 範圍已驗證（封閉入口＋寫入遮罩）；完整訊息 Edge Function 屬 V0.3，驗收時以 publishable key 直接查詢驗證未打碼手機號不可得。 |
| T-REV-12（F-09） | A01 | 可否評價「從未被接受過」的對話 | 只有實際完成過的對話可評價 | **缺口**：reviews insert 政策只驗 `c.status = 'closed'` 與雙方身份；conversations.status 是當前狀態——pending→closed（申請人撤回／帖主關閉）與 declined→closed 的對話同樣滿足條件，無法區分是否曾經 accepted。A 向 B 發申請、B 拒絕、任一方關閉後，A 即可留一條公開 1 星評價給 B——無任何實際交易；待 V0.4 彙總進 credit_score 後影響更大。修復 SQL（就地改 0003＋0004，待測，需產品確認）：0003 conversations 加欄位 `was_accepted boolean not null default false`；guard_conversation_status UPDATE 分支：使用者試圖改動 was_accepted（INSERT 時非 false、UPDATE 時與舊值不同且非本次合法接受）→ 拒絕；合法 pending→accepted 時觸發器將其置 true（衍生欄位，非靜默還原非法寫入）；0004 reviews insert 政策的 EXISTS 子查詢加入 `and c.was_accepted` | 已修復，已驗證（階段 B，B07：0003 加 was_accepted＋觸發器，0004 reviews INSERT 政策加 c.was_accepted；R-52 改為否定測試，R-82／R-102 測試內新建接受→關閉對話） | PASS | P2；重跑測試：declined 後關閉再評價 → 拒絕（R-52、B07-09a／09g）；accepted 後關閉 → 可評價（R-82、R-102、B07-09b／09e）；anonymize 流程不受影響（S0 重跑 9／9 PASS）。**已確認（2026-12-03，V02-SEC-07）**：替代方案已選定——V0.4 前暫收回 authenticated 的 reviews INSERT 權限（見 DECISIONS.md F-09）；推薦方案 A（新 migration 0013 REVOKE，RLS 政策保留），待批准實作；受影響測試及新舊對照見 V02-SEC-07-IMPACT.md §5（禁止單純刪除失敗斷言）。**已實作（2026-12-03，V02-SEC-08）**：migration 0013 僅一句 `revoke insert on public.reviews from authenticated;`（L255），不動 RLS 政策、不刪歷史評價、不動 SELECT 授權；`dbtest/00b-grants.sql` 已鏡像收回 tester 的 reviews INSERT；新增授權層探針 G-17～G-20＋F09-PAUSE-02；17 項 reviews 相關測試全數 PASS（4 項轉暫停期否定測試、4 項維持否定方向拒絕層改為權限層、3 項分流至 service_role 對照 R-51-SR／R-82-SR／R-83-SR、其餘保留），原「合法評價可寫入」預期移交 V0.4 驗收（見 `sec08/02-f09-revoke-plan.md` §7.6）；完整回歸 333／333 PASS（見下方 V02-SEC-08 章節）。 |
| T-REV-13（F-10） | A01 | profiles.avatar_path 是否經驗證 | 頭像路徑只能是自己的 avatars 資料夾 | **缺口**：profiles update 政策允許使用者改自己列的任意欄位，protect_profile_server_fields 只護 credit_score／deals_count；avatar_path 無任何約束，可設為他人頭像路徑（如 `avatars/<他人 user_id>/avatar.jpg`）或任意外部 URL。影響低：冒充他人頭像造成混淆；外部 URL 若被前端以 `<img>` 渲染，可作追蹤像素。修復 SQL（0001 就地修正，待測）：新增 guard_avatar_path()＋trg_profiles_guard_avatar_path（非 service_role 且 avatar_path 非空且不符 `avatars/<自己的 user_id>/%` → 拒絕；CHECK constraint 不可用，因 auth.uid() 非 immutable） | 已修復，已驗證（階段 B，B07：0001 新增 guard_avatar_path()＋trg_profiles_guard_avatar_path；本人 avatars/<uid>/＋檔名必填，拒他人路徑／外部 URL／空檔名／..／逾 1024 字元／NULL auth.uid()；service_role 豁免） | PASS | P2；重跑測試：設他人路徑／外部 URL → 拒絕；設自己路徑／NULL → 放行（B07 新測試 28／28 PASS）。 |
| T-REV-14（F-12） | A02 | anonymize 與 Auth 刪除之間的競態 | 刪帳號流程不可卡住 | **缺口**：anonymize_user（0008）完成後，Auth 帳號由 A02 Edge Function 另行刪除；兩步之間使用者仍可登入寫入（session 未撤銷）；新寫入的 posts／messages 其 FK 仍指向 auth.users，Admin API 刪帳號時被 ON DELETE RESTRICT 擋下；而 anonymize_user 開頭的守衛要求 profiles 列存在——profiles 已刪，故不可重跑，帳號卡在「已匿名化、Auth 仍在」的狀態。同理，claim_codes 若出現 `status='pending' 且 used_by 已設` 的異常一致狀態（步驟 2 只刪 claimer_id=用戶的 pending／expired、只匿名化 status='used'），殘留列亦會擋住 Auth 刪除。修正：屬 A02 層，非 migration——Edge Function 須在呼叫 anonymize 前撤銷該用戶 session／refresh token；刪 Auth 失敗時須有清理殘留參照再重試刪 Auth 的手冊（不得重跑 anonymize） | 已實作（階段 B，B02＋B03：六步刪除流程已納入「先撤銷工作階段再匿名化」，`account_deletion_jobs` 記錄各階段狀態，刪 Auth 失敗可重試且不重跑 anonymize；本機 B02-01～21 21／23 PASS，B02-08 並行 PASS） | PASS（本機部分） | P2；A02 驗收 T-S0-02 須覆蓋「anonymize 後、刪 Auth 前有新寫入」的情境（遠端，NOT RUN）。與 S0-L5 相關 |
| T-REV-15（F-13） | A01 | credit_score／deals_count 是否有彙總機制 | 信用分須隨評價更新 | **缺口**：0001 註解稱兩欄位「只由伺服器彙總寫入」，0001–0008 沒有任何觸發器／函數／排程會更新它們；credit_score 將永遠是預設 4.5，deals_count 永遠是 0。修正：V0.4 定案彙總責任方（Edge Function 或排程任務），並注意彙總時須跳過 reviewer_id／reviewee_id 為 NULL 的匿名化評價 | 待 V0.4 定案 | NOT RUN | P2；不擋部署 |
| T-REV-16（F-14） | A01 | posts／reports／conversations 建立是否有速率限制 | 建立行為有上限，防洗版 | **缺口**：只有 messages 有 10 條上限（0003）。posts 建立、reports 建立、conversations 建立皆無數量／頻率限制。影響：洗版（大量發帖）、塞爆舉報佇列、向同一受害者跨多個帖子各開一條對話、各發 10 條訊息（繞過單會話上限）。緩解須在 Edge Function 或 API 閘道層做，本輪 migration 無法以純 RLS 合理實現，不擋部署，記入 V0.3 待辦。階段 B 已改以 migration 內 advisory lock＋計數實作（B07）：posts 35／reports 10／conversations 15 每日（實測最大值 posts 22、reports 4、conversations 10，公式 最大值×1.5 取 5 倍數；「每日」為 DB 時區日 UTC，非 KST，為已知限制；每對每日 1 條未實作）。 | 已修復，已驗證（階段 B，B07；B07-PAR-01 並行 PASS） | PASS | P2；**最終上限數字已確認（2026-12-03，V02-SEC-07）**：posts 35／reports 10／conversations 15，與實作一致；V02-SEC-07 併核對舉報／對話並行未直接測試、刪除後重建與直接 API 呼叫皆擋得住，詳見 V02-SEC-07-IMPACT.md §3；真實環境並行抽查待遠端驗證。新增 F-14-PAIR 每對每日 1 條（DECISIONS.md）。**已實作（2026-12-03，V02-SEC-08）**：情境化計數（每對每情境每日 1 條、雙向共用，migration 0013），新增 B07-14f～14t 15 項＋B07-PAR-02～05 4 項全數 PASS；完整回歸 333／333（見下方 V02-SEC-08 章節）。 |
| T-REV-17（F-15） | A01 | bucket ON CONFLICT DO NOTHING 是否會靜默沿用舊設定 | 套用後 bucket 設定須符合預期 | **缺口**：0006:12-14 的 `ON CONFLICT DO NOTHING`——若 avatars bucket 已存在但設定不同（非公開、上限非 512KB、MIME 白名單不同），INSERT 被跳過，設定不會被修正。修正（套用後驗證，非改檔）：`select id, public, file_size_limit, allowed_mime_types from storage.buckets where id = 'avatars';` 預期 public=true、file_size_limit=524288、allowed_mime_types={image/jpeg,image/png,image/webp}；不符時 update storage.buckets 設定之。已列入 REMOTE_APPLY.md 套用後檢查清單 | 待套用後核查 | NOT RUN | P2 |
| T-REV-18（F-16） | A01 | ROLLBACK.md 兩處不準確 | 文件與實際物件／行為一致 | (a) §2.1「先跑 0007 會因表不存在而報錯」不成立：`GRANT … ON ALL TABLES` 在零表時成功（授權零個物件，不報錯）；真正的順序依賴較 subtle：預設授權只對執行者（postgres）新建的物件生效（見 V-03）。(b) §6.2 第 1 步列出不存在的觸發器 `trg_user_follows_updated_at`——user_follows 沒有 updated_at 欄位、0002 未建此觸發器；因寫法是 `DROP TRIGGER IF EXISTS`，執行無害，但文件與實際物件清單不符。**已修正**（2026-12-02 夜間）：(a) §2.1 第 7 行改為「先跑亦不會報錯（零表時授權零個物件、不報錯），但 0001–0006 的表將只靠預設授權覆蓋、無法立即驗證，故仍須最後執行」；(b) 刪除 §6.2 的 trg_user_follows_updated_at 一行 | 已修正 | — | P2；文件修正，無程式改動 |
| T-REV-19（F-17／F-19／F-18／F-20） | A01 | migration 與已確認決策是否一致（D008／D006／is_admin／redact_pii） | 決策有對應 schema 或明確記載落差 | (a) F-17 D008 未落實：D008 要求收藏保存快照（標題、日期、地點），活動下架後仍可查看；但 0002 的 user_favorites 只存 (user_id, event_id)，無快照欄位；0002 檔頭註解更稱「共享行程不入庫：收藏只存 event_id 參照」。修正：產品定案——補快照欄位（新 migration 加 title／starts_at／location 等欄位）或修訂 D008。非安全問題。(b) F-19 D006 受邀內測無 schema 支援：0001–0008 沒有邀請表、邀請標誌或開關欄位；V0.3 須另加 migration（例如 profiles.is_invited 或獨立 invites 表＋RLS 條件）。(c) F-18 管理員身份配置流程缺失：is_admin() 讀 auth.jwt() → 'app_metadata' →> 'is_admin'，但 0001–0008 與 DECISIONS 均未說明由誰、如何設定該標誌；若從未設定，管理員政策即為死碼，舉報只能經 service_role 處理。另：守衛觸發器只放行 current_user = 'service_role'，以 postgres 身份在 Dashboard SQL Editor 執行的管理操作（如手動發布帖子、調整信用分）會被守衛擋下，管理員須經 service_role 金鑰操作——此為設計一致的行為，但應寫入手冊。(d) F-20 redact_pii 為 best-effort（殘留風險，已於文件承認）：0008 的遮罩只處理連續數字的手機（中／台／港）與郵箱；帶空格或橫線的手機（如 `138 1234 5678`）、微信號、QQ 號、姓名等不在範圍；無需改檔，但對外不得宣稱「匿名化後絕無個人識別資訊」；管理員年度覆核（D013）須包含此類殘留的抽查 | 已修復，已驗證（階段 B：(a) F-17 快照欄位已實作，migration 0012，B05-01～19 19／19 PASS；(c) is_admin 配置流程已寫入 ARCHITECTURE.md 及 REMOTE_APPLY.md，is_admin() 已設 search_path = public，B07 測試 PASS；(b) F-19 獨立 invites 表維持 V0.3，未實作；(d) redact_pii 殘留風險已記載，F23-LIM-01／02／02X 見下方階段 B 註記） | PASS | P2；(a) 完成；(b) V0.3；(c) 完成；(d) 持續有效。 |
| T-REV-20（V-01–V-04） | A01／A02 | 待驗證事項 | 套用後唯讀核查或 A02 階段確認 | V-01：storage.buckets 現行政策是否允許 authenticated INSERT（決定 F-07 實際可利用性）——驗證（唯讀，Dashboard SQL Editor）：`select policyname, cmd, roles from pg_policies where schemaname='storage' and tablename='buckets';` 若存在 authenticated 的 INSERT 政策，F-07 即為實際可利用；若無，F-07 降為縱深防禦。已列入 REMOTE_APPLY.md 套用後檢查清單。V-02：claim_codes.code_hash 暴露面——0004 的 select 政策讓 claimer 與帖子作者可讀 code_hash；若 A02 Edge Function 生成的代碼熵低（如 6 位數字）且雜湊無鹽，作者可離線暴力破解冒領。需查 A02 代碼生成方式（長度／字元集／是否加鹽／雜湊演算法）；若確認短碼無鹽，升為 P1，修正方向為高熵代碼（≥128 bit）＋加鹽雜湊，或不經 API 暴露 code_hash（改視圖／RPC）。V-03：alter default privileges 未寫 FOR ROLE——預設授權只對執行該語句的角色（套用者 postgres）新建的物件生效；套用後核對 `select * from pg_default_acl;` 確認 defaclrole 為 postgres 且覆蓋 public／storage。已列入 REMOTE_APPLY.md 套用後檢查清單。V-04：若 migration 前 chasing-dev 已有 auth.users，這些用戶將無 profiles 列（無 backfill 語句），anonymize_user 對其拋錯、前端亦無檔案可用；ROLLBACK.md §1.1 已有「先停下並回報」的程序覆蓋；若現場確有測試帳號，須補一條 backfill migration（`insert into profiles/user_preferences select id from auth.users on conflict do nothing`）。Q3（auth.users 計數）已確認為 0，現場無既有用戶，V-04 目前不適用 | 待套用後核查 | NOT RUN | — |
| T-REV-21（N-06） | A01 | user_preferences INSERT 時自帶 created_at 是否被覆寫；0002 註解稱該表無使用者 INSERT 路徑是否準確 | 全部使用者可 INSERT 的表皆覆寫 created_at，或註解準確說明例外 | 第三輪獨立審查發現（2026-12-02，P3）：user_preferences 有使用者 INSERT 政策（0001:152–154「preferences 只能新增自己的列」），未掛 force_created_at 觸發器；0002 註解稱 profiles／user_preferences／notifications／audit_log／claim_codes「無使用者 INSERT 路徑」，對該表說法錯誤。實際影響極低、不可利用：handle_new_user 註冊時已為每位使用者建立偏好列，user_id 為主鍵，自行 INSERT 撞 PK 失敗；無 DELETE 路徑，列不會被刪後重建；created_at 不參與任何排序／佇列。 | 已結案（階段 B，B06：修法一＋修法二並行——0001 補 trg_user_preferences_force_created_at，0002 註解修正；B06-01～05 PASS，見 dbtest/11-f23-tests.sql） | PASS | P3；已結案。 |
| T-REV-22（R-85 回歸） | A01／A02 | R-85 SECURITY DEFINER 函數清單預期值須隨階段 B 更新 | 預期值與最終 0001–0012 全量重建實測一致 | 合併時以最終全量重建實測更新 `dbtest/08-round6-tests.sql` R-85 預期——**最終實測 16 個**（字母序）：advance_deletion_job、anonymize_user、avatar_paths_for_user、backfill_favorite_snapshots、cleanup_audit_logs、guard_conversation_daily_limit、guard_message_limit、guard_post_daily_limit、guard_report_daily_limit、handle_new_user、is_user_deletion_in_progress、list_orphan_avatar_prefixes、log_retention_exception_change、mark_avatar_manual_cleaned、mask_contact_on_write、start_deletion_job。`backfill_audit_pseudonyms`（B01 回填 helper）不在此清單（非 SECURITY DEFINER，以 GRANT 限 service_role）。R-85 已更新並於最終完整回歸 PASS（PostgreSQL 17.12，chasing_test_final）。舊提案（4、5、8、9、15 個）全部作廢。**V02-SEC-08 更新（2026-12-03）**：實測 **17 個**（新增 `guard_conversation_context_daily_limit`，字母序在 `guard_conversation_daily_limit` 之前）；`guard_post_event_link` 為普通函數，不在清單內。證據：`dbtest/stage-b/sec08/sec08-run1-standard.log`（R-85 PASS）。 **V02-SEC-09 更新（2026-12-04）**：實測 **20 個**（新增 `is_service_role` 除外——其為普通函數；新增 DEFINER 為 `relink_post_event`、`backfill_favorite_snapshots_v2`、`mark_legacy_snapshot_times`，字母序見 R-85；另新增唯讀視圖 `v_context_key_audit` 恰 1 個，REVOKE ALL 予 anon／authenticated（D-REV-SEC09-01 觀察項 O-1 修復前為 REVOKE SELECT，殘留無效寫權限位；修復後 anon／authenticated 對該視圖零權限）、僅 service_role 可讀）。證據：`dbtest/stage-b/sec09/sec09-run2-standard.log`（R-85 PASS，主庫物件計數 表=20／政策=35／觸發器 distinct=63／event 列=92／函數=50／索引=56／外鍵=29／DEFINER=20／視圖=1）。**V02-SEC-09 修復（2026-12-04，D-REV-SEC09-01）**：0014 SHA `8d4ca54d6e730d961137961201c120e84f502ead`（1417 行；修復前 `cd060910…`、1367 行）；`relink_post_event()` 二次 relink 補寫（舊 canonical → 新 canonical）列，該列不以被 relink 的帖子有無對話為條件；兩處別名寫入改為先查存在性再寫入（防 `ON CONFLICT DO NOTHING` 推測寫入觸發 BEFORE 觸發器產生的幽靈稽核列，MC-24 曾 12／14，修復後 12／12）；新增回歸 B07-14ae／14af／14ag（17 號檔）；標準輪重跑 412 項＝408 PASS／1 FAIL（R-35，已知接受）／1 SKIP（MC-12）／2 NOT RUN（S09SNAP-18／20），未解釋 FAIL 為零；物件計數不變。證據：`dbtest/stage-b/sec09/sec09-fix/sec09-fix-standard.log`。 | 已修復，已驗證（階段 B 合併） | PASS | P2；各輪數字因套用範圍不同而異，不得照抄舊數字，須以最終全量重建實測為準。 |

### 第五批修正的文件（本輪）

- REMOTE_APPLY.md：§3 密碼來源寫錯已更正（Dashboard 不顯示密碼）；§4.1 刪 `-p` 帶密碼建議、改互動提示；§4.3 補 `?sslmode=require`、特殊字元編碼警告、PGPASSWORD 備選、IPv6-only 說明；§4.2 澄清套用前／後備份的預期數字；§5 dry-run 結尾措辭改為「以 CLI 顯示為準」（未經真實執行核對）；§3 補 link 失敗停手規則與待確認問題；新增雲端路徑說明（CLI 3.5.0＋psql／pg_dump 16.15 已備，但出口政策＋無合規密碼輸入途徑，備份／dry-run 仍須在 Mac 上執行；6543 是 Transaction 模式）。
- ROLLBACK.md：§2.1 執行順序補 0008（原表只到 0007）、CLI 改為方法一（建議）、Dashboard SQL Editor 改為備選；§2.3 補 0008 失敗處理；§4.1 觸發器 18→17、函數 9→11、修 OR 優先順序 bug 並補 anonymize_user／redact_pii；§4.2 補情況 F（0008）；§5.1 觸發器／函數數字與清單更正；§6.2 函數刪除補 anonymize_user／redact_pii、修 is_admin(uuid)→is_admin()、migration 歷史補 0008；§7 S0 行改為已定案（D013）；§1.2 方法 A 的 Session pooler（port 6543）改為直連 5432 為主、Session pooler 5432 為備援，補 sslmode 與編碼提醒；方法 B 改以 `--remote` 為建議寫法，修正「db dump 須 Docker」的錯誤說法。**第 5 輪審查 F-16 修正**：§2.1 第 7 行「先跑 0007 會因表不存在而報錯」不成立，改為先跑亦不會報錯（零表時授權零個物件），但 0001–0006 的表將只靠預設授權覆蓋、無法立即驗證，故仍須最後執行；§6.2 刪除不存在的觸發器 `trg_user_follows_updated_at`（user_follows 無 updated_at 欄位、0002 未建此觸發器）。
- **supabase/migrations/20261202000003_posts_conversations.sql（F-01，P0，就地修正）**：在 `guard_conversation_status` 的 UPDATE 分支、關鍵欄位檢查前，加入 `contact_revealed_at` 改動即明確拒絕的檢查（附繁體中文註解，說明 INSERT 分支早已擋下、UPDATE 分支先前漏了；service_role 在函數開頭已提前放行，不受影響）。新 blob SHA（git hash-object）`ca5d8e558ea68dc4f6680b4b51a10bde2a2a7688`。重跑測試 BLOCKED（本地測試庫已消失），新增案例 R-65 及相關回歸待環境重建後執行。
- REMOTE_APPLY.md：新增套用後檢查清單項目——F-15 bucket 設定核查（`select id, public, file_size_limit, allowed_mime_types from storage.buckets where id = 'avatars'`，預期 public=true、524288、{image/jpeg,image/png,image/webp}，不符時 update 修正）；V-01 storage.buckets 政策核查（`select policyname, cmd, roles from pg_policies where schemaname='storage' and tablename='buckets'`）；V-03 預設授權核查（`select * from pg_default_acl`，確認 defaclrole 為 postgres 且覆蓋 public／storage）。
- 實數核對（2026-12-02，以分支 migration 檔案逐檔計數）：表 14、政策 32（28 public＋4 storage）、觸發器 17（16 public＋1 auth）、函數 11、索引 18、外鍵 25。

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

## 階段 B 測試編號與已知限制（2026-12-02，V02-SEC-06 階段 B）

> 本節為階段 B 合併新增。測試皆於本機 PostgreSQL 17.12、隔離庫 `chasing_test_final` 執行（`dbtest/stage-b/final-rebuild.sh`，證據 `dbtest/stage-b/final-rebuild.log`）。最終完整回歸：test_results 305 PASS／2 FAIL／307（基線 126／126；新套件 11：43／43、12：39／39、13：21／23、14：29／29、15：19／19、16：28／28；並行 S1、B02-08、B04-PAR-01／02、B07-PAR-01 全數 PASS）。2 項 FAIL 為既有跨套件順序問題（見下方），與階段 B 無關。
>
> 2026-12-03 Final QA（V02-SEC-06 B-FINAL-01～06）：B02-06／B02-11 已修復（見下方「既有問題」更新），完整回歸 **307／307 PASS**（三輪：標準、重複、反序 13→12→11；基線 126／126；證據 `dbtest/stage-b/finalqa/`，見 `finalqa-results.md`）；獨立審查結論 PASS、無缺陷（`dbtest/stage-b/finalqa/review-finalqa-bfinal04.md`，審查員親手重跑 307／307 標準＋反序、13 單獨 23／23、`deno check` exit 0、edge-func 35／35、自寫探針 6／6）。測試計數：基線 126／整合 307／edge-func 35／`deno check` PASS。Edge Function 僅 1 處日誌修復（F-BFINAL03-01，P3；`supabase/functions/delete-account/index.ts`）。新決策卡 D-FINALQA-01（P3，測試設計限制）見下方，**已確認：選項 A（2026-12-03，V02-SEC-07）**。

### 新測試編號對照

| 測試編號 | 任務 | 對應測試檔／測試列 | 結果 |
|---|---|---|---|
| T-B01-01～T-B01-10 | B01（S0-L3 假名化） | `dbtest/12-b01-tests.sql` B01-01～B01-14（39 列）：T-B01-01 假名穩定一致＋格式＋獨立 HMAC-SHA256 驗算；T-B01-02 不同金鑰假名不同；T-B01-03 不同版本假名不同；T-B01-04 假名無法逆推（非 md5／sha256 無金鑰雜湊、非 UUID 格式）；T-B01-05 刪除後原始 UUID 連結移除、假名保留、非 user 目標不動；T-B01-06／06b／06c 一般用戶／anon／authenticated 讀 audit_log 為空；T-B01-07／07b 管理員／service_role 可讀；T-B01-08／08b／08c 含聯絡方式寫入被拒、正常寫入放行；T-B01-09／09b／09c 回填 helper（冪等、非 user 目標不動）；T-B01-10 金鑰版本登記與校驗 | 39／39 PASS |
| T-B02-01～T-B02-18 | B02＋B03（S0-L4／S0-L5 刪除流程） | `dbtest/13-b02-tests.sql` B02-01～B02-16＋B02-06b／B02-12b（23 列；B02-08 為雙會話並行競態）：刪除狀態機轉換、冪等重放、刪除期間寫入被拒、並行刪除請求只成功一次、頭像路徑驗證（偽造他人路徑被拒、任意路徑被拒）、重試次數有界、F-12 競態情境（本地可驗部分）、管理員手動清理、RLS／RPC 權限 | **23／23 PASS**（B-FINAL-01 修復後，完整回歸三輪皆 307／307；修復前 21／23，B02-06、B02-11 FAIL，見下方既有問題） |
| B04-01～B04-29＋B04-PAR-01／02 | B04（S0-L6 90 天保留） | `dbtest/14-b04-tests.sql` B04-01～B04-29；`dbtest/stage-b/b04-concurrency.sh` B04-PAR-01／02 | 29／29＋2／2 PASS |
| B05-01～B05-19＋B05-S0 | B05（F-17 快照） | `dbtest/15-b05-tests.sql` B05-01～B05-19；B05-S0 為手動目標核對（等效覆蓋現由 06 套件 9／9 提供） | 19／19 PASS |
| B07-01～B07-28＋B07-PAR-01 | B07（F-09／F-10／F-14／F-18） | `dbtest/16-b07-tests.sql` 28 項；`dbtest/16-b07-concurrency.sh` B07-PAR-01 | 28／28＋1／1 PASS |
| F23-01～F23-36＋LIM-01／02＋B06-01～05 | F-23（寫入遮罩）＋B06（N-06） | `dbtest/11-f23-tests.sql`：誤判案例 F23-01～36（含國碼前綴 D1 修復案例 F23-25～36）、已知限制 LIM-01／02、B06 案例 B06-01～05 | 43／43 PASS |
| R-52／R-82／R-102（更新） | B07 審查建議 | `dbtest/03-rls-tests.sql` R-52 改為否定測試（未接受對話寫評價被拒）；`dbtest/08-round6-tests.sql` R-82、`dbtest/10-round6c-tests.sql` R-102 測試內新建接受→關閉對話再寫評價 | 全數 PASS（最終回歸基線 126／126） |
| R-85（更新） | T-REV-22 | `dbtest/08-round6-tests.sql` R-85 預期改為最終實測 16 個 SECURITY DEFINER（見 T-REV-22） | PASS |

### 已知限制（階段 B）

- **F23-LIM-01**：帶空格手機（如 `138 1234 5678`）不遮罩，redact_pii 僅 best-effort。
- **F23-LIM-02／LIM-02X**：相鄰兩支電話第二支不遮罩（Postgres 正則無 lookahead；02X 為國碼開頭第一支的同類情形）。
- **F-RV-04**：UTC＋9 以外時區純 HH:MM 快照時間轉換待補（B05 時間轉換目前只處理 KST）。
- **R-N14（P3，已確認）**：已刪帳號＋管理員手寫原始列＋新版本回填可使同一帳號分裂為兩個假名；須同一手冊以同一金鑰／版本執行回填。
- **R-N3（P3 以下）**：無橫線 32 位 hex 不被 UUID 守衛攔截。
- **F-20（best-effort）**：redact_pii 殘留風險持續有效（帶空格／橫線手機、微信號、QQ 號、姓名不在範圍）；不得對外宣稱已完全消除聯絡方式。
- **F-14「每日」定義**：以資料庫時區日（UTC，非 KST）計，為已知限制；每對（發起人，擁有者）每日 1 條對話未實作。
- **D2 使用者須知（F-23）**：8 位 5／6／9 開頭數字（如訂單號 `91234567`、會員號 `61234567`）會被當作香港電話遮罩；迴避方式：以空格／橫線分段或改放非公開私訊。

### 既有問題：B02-06／B02-11（已於 Final QA 修復，B-FINAL-01，2026-12-03）

最終完整回歸 2 項 FAIL 皆為跨套件執行順序造成的假失敗，實測查證如下，不得據此改實作。**修復（B-FINAL-01，只改 `dbtest/13-b02-tests.sql` 一檔，SHA `14145c66…` → `ee3cf18ac01e471be5cfd6a0c44bf28583ffb9cc`）：前置明確 upsert E–L 的 profiles 列（`insert … on conflict (user_id) do nothing`，與 12 號檔同模式）；孤兒前綴改用 `b3b3b3b3-b3b3-b3b3-b3b3-b3b3b3b3b3b3`（全庫 grep 確認無任何套件用作測試帳號或物件前綴），夾具 INSERT、B02-11 的發現／清理／再查三處一併改；檔頭註解登記隔離說明。安全斷言與攻擊覆蓋率未動（B02-06 五項守衛拒絕＋他人不受影響＋錯誤訊息無結構資訊；B02-11 路徑驗證＋派生＋孤兒發現／清理＋非 service_role 拒絕，皆原樣保留）。修復後完整回歸三輪皆 307／307 PASS（標準、重複、反序 13→12→11），13 單獨跑全新庫 B02 23／23 PASS；獨立審查親手重跑亦 307／307（標準＋反序）及 23／23，確認無削弱。證據：`dbtest/stage-b/finalqa/finalqa-results.md` §1 及 `review-finalqa-bfinal04.md` §2.1–2.2。**

- **B02-06「刪除進行中改 profiles 竟成功」**：`12-b01-tests.sql` L589／608 對使用者 F（`66666666-…`）呼叫 `anonymize_user`，硬刪 F 的 profiles 列；`13-b02-tests.sql` 前置只 INSERT auth.users（on conflict do nothing），未重建 profiles 列。B02-06 時 profiles UPDATE 命中 0 列、不觸發觸發器、不拋錯，遂判 FAIL。守衛觸發器 `trg_profiles_guard_deletion` 存在，同測試的 favorites／follows 檢查亦正確被擋。單獨重跑 13 套件時 B02-06 PASS（見 `fix2-b02-results.md`）。
- **B02-11「孤兒前綴未被列出：NULL」**：`11-f23-tests.sql` 在 auth.users 建立使用者 K（`99999999-…`），故 13 的 `99999999-…` 頭像前綴不再是孤兒。單獨重跑 13 套件時 B02-11 PASS。
- 根因：各套件共用同一測試庫、夾具互相污染；測試帳號 UUID 跨套件重用。後續須以測試帳號 UUID 登記（見下方）避免重用，或以隔離庫分套件執行。

### 已知限制（Final QA 新增）：決策卡 D-FINALQA-01（P3，測試設計限制，**待用戶確認**，2026-12-03）

- **問題**：16 號套件的 B07-09b 依賴 10 號套件建立的對話 `bbbbbbbb-0096`（accepted→closed、A 已評 B）。基線後置順序（新套件先、基線後）下，16 先跑時該對話尚不存在，評價 INSERT 以 RLS 拒絕而 FAIL。審查員已驗證屬實（16 號檔第 78 行註解自承用「R-99 的 0096 對話」，測試本體只做 INSERT、不自建對話；10 號檔第 181–189 行建立該對話；基線後置重跑親自重現此 FAIL）。
- **影響範圍**：僅非支援順序（基線後置）。支援順序（基線先，標準及反序 13→12→11）三輪皆 307／307，不影響驗收。基線後置探針結果為 301／307，6 項 FAIL 為**基線套件 5 項**（R-27、R-35、R-48、G-01、R-88）＋**16 號套件 1 項**（B07-09b），皆為「基線須先跑」的既有限制（`finalqa-results.md` §2.4 舊版「6 項 FAIL 全在基線套件」用詞不精確，B-FINAL-06 已更正；審查員觀察項，見 `review-finalqa-bfinal04.md` §5）。
- **更新（2026-12-03，V02-SEC-08）**：B07-09b 改為暫停期否定測試後，42501 權限檢查先於外鍵檢查，反序下亦 PASS；baseline-last 預期改為 **5 項 FAIL**（R-27、R-35、R-48、G-01、R-88），實作員／審查員／回歸員三方皆同（`dbtest/stage-b/sec08/sec08-regression-results.md` Run 3）。選項 B（16 自建 accepted→closed 對話夾具）仍留作日後測試硬化任務，未開立。
- **審查員建議（選項 A）**：接受「基線先」為必要執行順序（`final-rebuild.sh` 已載明），不改 16；選項 B（後續另立任務，讓 16 自建 accepted→closed 對話夾具，須複製 10 的完整狀態：已發布帖子、發起人 B、帖主 A、accepted→closed、A 已評 B）留作日後測試硬化任務，非本輪驗收阻擋項。
- **狀態：已定案——選項 A（2026-12-03，V02-SEC-07 用戶批准）。** 接受「基線先」為必要執行順序（`final-rebuild.sh` 已載明），不改 16 號套件；日後另立完整測試隔離任務，涵蓋全部六項已知順序依賴。

### V02-SEC-07 回歸測試計畫（2026-12-03，僅計畫，尚未實作）

- **基線**：PostgreSQL 完整回歸 307／307（三輪）、原始基線 126／126、Deno check PASS、Edge Function mock＋單元 35／35、獨立探針 6／6（Final QA，2026-12-03）。
- **目標總數 317 項**（**已作廢，2026-12-03，V02-SEC-08**：原 317 基於 SEC-07 全域 pair 方案計畫；情境化方案取代全域方案後，目標重算為 **333 項**，見下方 V02-SEC-08 章節）：307 基線＋新增 10 項——B07-14f～14j（舉報／對話並行、跨日、刪除後重建、直接 API 呼叫各 1 項）5 項、B07-PAR-02（F-14-PAIR 並行）1 項、G-17～G-20（真實 `authenticated` 角色 reviews 寫入探針）4 項；目標 **317／317 × 3 輪**（標準、重複、反序 13→12→11），基線 126／126 保留。
- **保留**：全部 307 項現有測試（預期不變），其中 reviews 相關 17 項維持原有安全覆蓋——4 項轉為「暫停期」否定測試、4 項維持否定方向（拒絕層改為授權層）、3 項改寫為雙路徑對照（tester／service_role）、其餘全數保留；原有 V0.4 預期另立驗收測試（R-51-SR、R-82-SR、R-83-SR），**禁止單純刪除失敗斷言**。
- **新增 migration 建議**：新檔 0013（F-14-PAIR 守衛＋F-09 REVOKE），不就地修訂 0001–0012——可追溯性佳、保留已凍結基線 blob SHA、回歸成本低、部署風險低；0013 套用後物件計數預估：函數 40→41、觸發器 60→61（事件列另計）、SECURITY DEFINER 16→17（R-85 須更新）。**實作結果（2026-12-03，V02-SEC-08）**：函數實為 40→**42**（預估漏計普通函數 `guard_post_event_link`）、觸發器實為 60→**62** distinct（89 事件列），其餘與預估一致。
- **決策點**：M-01～M-04（migration 載體、0013 批次範圍、夾具重設授權、部署順序）、P-01～P-07（P-01 F-14-PAIR 計數規則為全部新 pair 測試的阻擋項；P-04 政策登記——本輪已登記）。完整新舊對照、夾具衝突清單及工作量估算見 V02-SEC-07-IMPACT.md §10：**約 0.75–1.0 × Final QA，約 6–10 人時**；三層驗收（執行 Agent、獨立審查 Agent、完整回歸）不變。

### V02-SEC-08 實作與回歸（2026-12-03，已實作並驗收）

> 基準：分支 `v0.2-accounts-sync` HEAD `00515f782d4360e6e3db6f66be66718ef4311fc3`；
> main `c9a49c72`。migration 0013（SHA `2c4398f9…`，255 行）；0001–0012 凍結，
> 12／12 blob SHA 核對一致，未動。測試皆於本機 PostgreSQL 17.12 執行。
> 設計文件：`sec08/01-context-model.md`（情境模型）、`sec08/02-f09-revoke-plan.md`
> （F-09 稽核）、`sec08/03-fixture-scope.md`（夾具重設範圍）、
> `sec08/04-cors-design.md`（CORS 設計）。
> 獨立審查：`dbtest/stage-b/sec08/review-sec08.md`（CONDITIONAL PASS，唯一缺陷
> D-REV-01 為文件行，已修正）；正式回歸：`dbtest/stage-b/sec08/sec08-regression-results.md`。

- **測試總數 333 項**（舊 317 目標作廢）：基線 307（Final QA）＋新增 27 項。
  新增明細：G-17～G-20（授權層探針，4 項）、F09-PAUSE-02（00b 鏡像生效證明，1 項）、
  R-51-SR／R-82-SR／R-83-SR（service_role 對照，3 項）、B07-14f～14t（情境化，15 項）、
  B07-PAR-02～05（並行，4 項）。B02-08 僅由 `b02-race.sh` 寫入，不計入標準流程總數
  （以統計口徑計的基線為 306，306＋27＝333，與實測一致）。
- **完整回歸三輪＋反序輪皆 333／333 PASS**：Run 1 標準順序、Run 2 重複執行、
  Run 3 新套件反序（baseline-last，329 PASS／5 FAIL／334，多 B02-08 一列）、
  Run 4 新套件反序（16→15→14→13→12→11）。基線 126／126 全數保留。
  對照庫（0001–0012）預期差異僅 R-85／G-17／G-19。
- **baseline-last 預期更新**：5 項 FAIL（R-27、R-35、R-48、G-01、R-88）；
  B07-09b 已轉 PASS（42501 權限檢查先於外鍵檢查）。D-FINALQA-01 選項 A 維持不變。
- **B01-05 探針修復**：Run 4 初版 1 項非預期 FAIL（B01-05，順序相依：14 號套件先執行時
  留存的 B04 夾具列使探針查詢取到非本次刪除留痕的列）；僅改探針查詢一處
  （`dbtest/12-b01-tests.sql`：`account_deleted` 檢查加 `actor_id is null` 條件），
  標準順序與反序重跑（Run 1b／Run 4b）皆 **333／333**，順序相依已消除。
  產品行為本身正確（E 的原始 UUID 連結全表掃描為 0 筆），非產品缺陷。
- **reviews 相關 17 項**（F-09 暫停期）：4 項轉否定測試（R-50、R-53、R-99、B07-09b，
  合法評價被權限層拒絕 42501，未寫入）；2 段拆分改寫（R-102 reviews 段、B07-09e 後半）；
  4 項維持否定方向、拒絕層改為權限層（R-52、R-54、B07-09a、B07-09g，訊息含
  `permission denied`）；3 項分流至 service_role 對照（R-51-SR 唯一約束 23505、
  R-82-SR 遮罩、R-83-SR 原樣存入）；4 項＋S0 組完全保留（R-101、B07-09c／09d／09f）。
  原「合法評價可寫入」預期移交 V0.4 驗收，**禁止單純刪除失敗斷言**。
- **F-14-PAIR 情境化**：B07-14f～14t（同情境同日第 2 條被 `[F14_CTX_DAILY]` 拒、
  不同情境各 1 條放行、反向共用、未結束跨日 `[F14_CTX_OPEN]`、declined 後次日重申請、
  未連結帖子 fallback 獨立鍵、自帶 `context_key`／`event_id` 被 `[F14_CTX_TAMPER]` 拒、
  管理員改 `event_id` 後新對話取新鍵、service_role 豁免＋稽核列 2 筆等）＋
  B07-PAR-02～05（同向／反向競態、舉報競態、對話總上限競態）全數 PASS。
- **CORS**：`deno check` PASS（exit 0，零型別錯誤，Deno 2.9.8）；
  Edge Function mock 測試 **35→52**（38 mock＋14 pure，新增 CORS-01～17）；
  獨立審查自寫 CORS 探針 33 項檢查全數 PASS（見 `dbtest/stage-b/sec08/review-sec08-cors-probe.test.ts`）。
- **物件計數**（重建後實測）：函數 40→42、觸發器 distinct 60→62（event 列 85→89）、
  SECURITY DEFINER 16→17（新增 `guard_conversation_context_daily_limit`）、
  索引 51（遷移層）、表 18、政策 34、外鍵 29（見上方 T-REV-03）。
- **D-REV-01 已修正**：`dbtest/stage-b/edge-func/README.md` L85 CORS `*`「屬觀察項，未改」
  改為已實作白名單反射的正確描述；獨立審查修正後即為 PASS，不須重跑回歸。

### V02-SEC-09（2026-12-04，service_role 統一判斷＋standalone 上限＋活動重新關聯版本化＋快照時間解析＋UTC 日邊界顯式錨定）

> 授權：HQ-PM-D08（隔離環境修復及測試，限已批准任務；原工程基線 0b92fa7a）。
> 設計文件：`sec09/01-servicerole-design.md`、`sec09/02-context-design.md`、
> `sec09/03-snapshot-design.md`、`sec09/04-migration-compat.md`、
> `sec09/05-timezone-analysis.md`（A5 預期已修正為反序 23 項組成）。
> 正式回歸：`dbtest/stage-b/sec09/sec09-regression-results.md`（回歸工人親手 run3）。
> 獨立審查：`dbtest/stage-b/sec09/review-sec09.md`（CONDITIONAL PASS，
> 唯一缺陷 D-REV-SEC09-01，P2）；修復複審：`dbtest/stage-b/sec09/review-sec09-fix.md`（PASS，無缺陷）。

- **migration 0014**（`supabase/migrations/20261202000014_sec09_service_role_context_snapshot_timezone.sql`，
  SHA `8d4ca54d6e730d961137961201c120e84f502ead`，1417 行；修復前 `cd060910…`、1367 行）：
  `is_service_role()` 統一 helper（JWT role 或 session_user 雙條件，不讀 `current_role`）；
  `audit_log.actor_role`／`detail`、`conversations.created_by_role`；
  standalone 每對每日 K=2（D-PEND-01 建議值）；`relink_post_event()` 唯一入口＋
  過渡別名表 `event_context_aliases`＋唯讀視圖 `v_context_key_audit`；
  快照三欄＋`snapshot_time_precision` 枚舉＋場館時區表 `venue_timezones`（31 列種子）＋
  解析器 `parse_snapshot_time`＋回填 v2（舊 v1 凍結標記棄用）；四函數日邊界雙重
  `AT TIME ZONE 'UTC'`。0001–0013 凍結，13／13 blob SHA 核對一致，未動。
- **測試總數 412 項**（SEC-08 333 → SEC-09 409 → 修復後 412；無移除、無更名）：
  新增明細：B07-14u～14ad（情境 K=2／版本化重新關聯／別名歸併，10 項）、
  B05-12-v2（回填 v2 探針，1 項）、SR-LOCAL-01～13（service_role 本地四值／豁免對帳，13 項）、
  S09SNAP-01～20（快照時間解析／回填 v2，20 項，18／20 NOT RUN）、
  TZ-01～07（UTC 日邊界／雙時區，7 項）、MC-01～28（相容性閘門，28 項；主庫 21 列＋
  衛星庫 7 列：場景 B 3、規模檔 1、演練 3）、PAR-06～09（並行，4 項）、
  B07-14ae／14af／14ag（D-REV-SEC09-01 修復新增，3 項）。基線 126／126 保留。
- **完整回歸（回歸工人親手 run3）**：standard／repeat 405／1（R-35，已知接受）／
  1 SKIP（MC-12）／2 NOT RUN（S09SNAP-18／20），總計 409；reverse 380／23
  （5 已知接受＋16 基線順序假象＋2 衍生元測試，加總精確）；baseline-last 402／4
  （皆在已知接受 5 項內）。對帳 333→409（＋76，無移除、無更名）。
  `deno check` PASS、`deno test` 52／52。
- **R-85 更新**：實測 **20 個** SECURITY DEFINER（新增 `relink_post_event`、
  `backfill_favorite_snapshots_v2`、`mark_legacy_snapshot_times`；`is_service_role` 為
  普通函數，不在清單內）；另新增唯讀視圖 `v_context_key_audit` 恰 1 個
  （見上方 T-REV-22 SEC-09 更新）。
- **獨立審查 CONDITIONAL PASS**：唯一缺陷 D-REV-SEC09-01（P2，relink 別名鏈缺口：
  舊值已是別名時再次 relink 靜默丟失新等價關係，跨帖限額拆分重現；屬設計缺口，
  實作與 A2 草稿 §3.4.2(b) 逐字一致）。另 2 項 P3 觀察項（O-1 視圖殘留寫權限位、
  O-2 回歸腳本共用庫名不可並行）。
- **修復＋複審 PASS**：D-REV-SEC09-01 已修復（寫入前解析舊值 canonical 並寫入
  舊 canonical → 新 canonical 列，該列不以被 relink 的帖子有無對話為條件；
  機制更正：審查報告 §6「PK 衝突丟棄」說法不準確，實為 `v_has_conv` 門檻跳過，
  結論屬實）；附帶修復幽靈稽核列（MC-24 12／12）及 O-1（REVOKE ALL）；
  新增測試 B07-14ae／14af／14ag。複審標準輪親手重跑 412 項＝408 PASS／1 FAIL
  （R-35）／1 SKIP／2 NOT RUN，未解釋 FAIL 零；`deno check` PASS、`deno test` 52／52。
  缺陷：無。僅 3 項 P3 觀察項（O-R2-1 A5 標題殘留「5 項 FAIL」字樣、O-R2-2 並行
  落敗者仍可能留 1 筆幽靈稽核列、O-R2-3 視圖 anomaly 欄在無權讀別名表的角色下誤報）。
- **D-FINALQA-01 更新**：baseline-last 預期維持 5 項 FAIL（SEC-09 實測 4 項，皆在
  5 項內；R-88 本輪 PASS）；反序預期修正為 23 項 FAIL（5 已知接受＋16 基線順序假象＋
  2 衍生元測試），見 `sec09/05-timezone-analysis.md` §4.3。選項 A 維持不變。
- **物件計數**（重建後實測，主庫 0001–0014 vs 對照庫 0001–0013）：表 20／18、
  政策 35／34、觸發器 distinct 63／62（event 列 92／89）、函數 50／42、
  索引 56／51（遷移層）、外鍵 29／29、SECURITY DEFINER 20／17、視圖 1／0
  （見上方 T-REV-03 註記與 ROLLBACK.md §5.1a）。
- **待決策**：D-PEND-01～18（皆寫入 0014 檔頭，本輪皆未定案）；A5 §5 D-1～D-5
  （「每日」UTC vs KST 等）；A3 §9 D-01／D-02／D-04／D-05／D-06／D-10；
  D-7／M-02（0013／0014 是否與 0001–0012 同批首次遠端套用）；HQ-PM-D11 未批准，
  涉及 F-14 統一身份契約的任務暫緩。見 DECISIONS.md「V02-SEC-09 實作登記」。
- **殘留風險**：舊 canonical 已另行合併他處仍被 `ON CONFLICT` 靜默丟棄；並行同別名
  relink 落敗者仍可能留 1 筆幽靈稽核列；歷史報告仍載修復前 SHA（故意未改寫）；
  A2 設計 §3.4.2(b) 仍寫舊程序，建議補勘誤註。見 DECISIONS.md 同節。

### V02-SEC-10（2026-12-04，G-4 跨日重申請＋canonical 並行 relink 幽靈稽核＋R-35 測試隔離）

- **批准**：HQ-PM-D22（G-4：允許 declined 後跨 UTC 日再次申請，保留既有每日限制）、HQ-PM-D23（部署前修復 canonical 並行 relink 重複建立稽核缺陷）、HQ-PM-D24（修正 R-35 測試隔離，重新驗證權限，保留歷史 FAIL）、HQ-PM-D25（SEC-10 僅隔離環境最小修復及回歸測試，基線 cc21c079，migration 0001–0014 保留）。D11 及其他未批准參數（K=2、U-01～U-04 等）凍結；Berriz 依 D26–D31 獨立管理。
- **Migration**：新增 0015 `sec10_declined_reapply_alias_audit`（52 行，SHA `c3d0d5cc…`）：(1) G-4 主選 M-1——`uq_conversations_open` 謂詞由 `status <> 'closed'` 收窄為 `status IN ('pending','accepted')`，與守衛步驟 5 未結束定義一致；(2) D20-I-03——別名 INSERT 稽核改 AFTER 觸發器（`trg_event_context_aliases_audit`），UPDATE／DELETE 拒絕保留 BEFORE 觸發器（`trg_event_context_aliases_guard`）；`guard_event_context_aliases` 函數本體不動，兩觸發器共用。禁止改寫 0001–0014；回滾＝新 migration。
- **新增測試**（`dbtest/22-sec10-g4-tests.sql`、`23-sec10-alias-tests.sql`／`23-sec10-alias-parallel.sh`、`24-sec10-r35-isolation.sql`、`25-sec10-migrate.sql`／`25-sec10-scenb-prehash.sql`／`25-sec10-drill25.sql`／`25-sec10-drill26.sql`、`26-sec10-mc02.sql`／`26-sec10-mc22.sql`、`dbtest/rebuild-sec10.sh`；主庫 0001–0015 與對照庫 0001–0014 同檔對照）：
  - **S10-G4-01～06**：declined 昨日→次日重申請成功；declined 當日→同日仍被 `[F14_CTX_DAILY]` 擋下；pending／accepted 昨日→次日仍被擋；索引謂詞靜態檢查；次日重申請成功後同日再次申請仍被日計數擋下。對照庫 S10-G4-01／05／06 須 FAIL（缺陷重現）。
  - **S10-AL-01～04**：循序 ON CONFLICT 落敗者無幽靈列；並行 relink（真並行，兩會話）別名列＝稽核列＝1；UPDATE／DELETE 別名仍被拒；正常 INSERT 恰寫 1 筆稽核列。對照庫 S10-AL-01／02 須 FAIL（幽靈列重現）。
  - **S10-R35-01～04**：普通使用者讀 audit_log 為空、寫入被拒；管理員差量驗證（受控動作前後計數差恰 1 筆，且可按 target_id 精確指認）；管理員可讀特定稽核列。兩庫皆須 PASS。**R-35 原始斷言（03 號檔）不動，仍為已知接受 FAIL**——修正的是隔離缺陷，不得以放寬斷言把它改成 PASS。
  - **S10-MIG-01～05**：schema_migrations 15 條版本記錄；觸發器已拆分；別名列＝稽核列（幽靈列為 0）；既有資料雜湊比對（場景 B／規模檔庫）；無未知視圖異常（已知殘留僅 O-D20-A-1 一筆，V0.3 範圍）。對照庫 S10-MIG-01／02／03 須 FAIL（無 0015；MIG-03 因並行幽靈列而不等）。
  - **S10-MC01-01／MC-01、S10-MC02-01／MC-02、S10-MC22-01／MC-22**：MC-01／MC-02／MC-22 預期值隨 0015 更新——版本記錄 14→15、觸發器 distinct 63→64（新增 `trg_event_context_aliases_audit`），函數維持 50，event 列維持 92，其餘不變；僅在 0015 已套用時重評（upsert），對照庫保留 21 號檔結果。
- **回歸**：完整回歸（基線 03–15→04 並行→16→16 並行→17→19→20→18→21→17 並行→SEC-10 套件→21g）＋對照庫同順序＋場景 B（0001–0014＋夾具→僅套用 0015）＋規模檔（10k，計時套用 0015）＋演練 MC-22／25／26（0015 版，單交易滾回）＋MC-16／28 雙庫比對（允許差異：既有設計聲明項＋8 項 S10 預期修復差異＋R-47／G-05，見 R-02 補充）＋MC-23（0015 靜態閘門，DROP 僅限兩處批准項且同檔重建）＋MC-27（本節與 ROLLBACK.md §5.1b）＋Deno check／test。**R-47 依 HQ-PM-D69／D22 語義更新**：declined 昨日→次日重申請應放行（新斷言 PASS；舊分析「R-47 仍須 PASS（同日重申請被擋靠日計數，與索引無關）」已證偽——02b 夾具把 C1..C5 的 created_at 全移為昨日，步驟 6 日計數從未擋住它，0014 庫上唯一擋住它的是 `uq_conversations_open` 索引，而 M-1 正是收窄該索引謂詞以放行此行為）；同日重申請仍由日計數 `[F14_CTX_DAILY]` 擋下（S10-G4-02 覆蓋）。G-05 預期隨之由 7 筆改為 8 筆（多出 R-47 跨日重申請的新對話）。B07-14s 仍須 PASS（pending 昨日仍在索引謂詞內）。
- **R-02 四輪回歸**（2026-12-04，HQ-PM-D69／D70，證據 `dbtest/stage-b/sec10-r02c/`）：standard／repeat（Worker C，乾淨重跑，腳本退出碼皆 0）主庫 428 PASS／1 FAIL／2 SKIP／2 NOT RUN（共 433；唯一 FAIL 為已知接受 R-35；SKIP＝MC-12、S10-MIG-04；NOT RUN＝S09SNAP-18／20；未解釋 FAIL 0）；reverse（Worker C2）主庫 403 PASS／23 FAIL／2 SKIP／2 NOT RUN（共 430；23 FAIL 全數分類：已知接受 5 項＋基線順序假象 16 項＋衍生元測試 MC-04／SR-LOCAL-13，另 R-16／18／19 缺失為同一順序假象，機制已查實；新增未解釋 FAIL 0）；baseline-last（Worker C2）主庫 425 PASS／4 FAIL／2 SKIP／2 NOT RUN（共 433；4 FAIL 皆已知接受，G-01／R-27／R-48 為新套件先行污染、對照庫同一計數完全抵消；新增未解釋 FAIL 0）。四輪 MC-16／28 皆 PASS，雙庫基線差異皆恰為允許清單 10 項（R-47、G-05、S10-AL-01／02、S10-G4-01／05／06、S10-MIG-01／02／03）；對照庫 S10 預期 FAIL 四輪皆恰為 8 項。**tee 修正**：`rebuild-sec10.sh` 保留 `set -o pipefail`、`run_stage`（PIPESTATUS 取階段真實退出碼）、`run_deno`（失敗回傳非 0），四輪退出碼皆為階段真實退出碼。腳本終版 SHA-256 `7f8e9bde…`（736 行）。獨立審查（Worker D，`review-sec10-r02.md`）判定 CONDITIONAL PASS（無 P0／P1、無新增未解釋 FAIL；僅 P3 文件／殘留項）。R-47／G-05 專項驗證見 `dbtest/stage-b/sec10/sec10r02-r47-g05-verify.log`。
- **物件計數**（重建後實測，主庫 0001–0015 vs 對照庫 0001–0014）：表 20／20、政策 35／35、觸發器 distinct 64／63（event 列 92／92）、函數 50／50、索引 56／56（遷移層）、外鍵 29／29、SECURITY DEFINER 20／20、視圖 1／1（見 ROLLBACK.md §5.1b）。
- **殘留風險**：O-D20-A-1 等價關係靜默丟失（並行 relink 同家族，限額拆分）仍屬 V0.3 範圍，不在本輪；SEC-09 殘留風險清單中「並行落敗者幽靈稽核列」一項已由本輪 D23 關閉（稽核列部分），其餘（standalone 重發、service_role 豁免 PostgREST 靜默失效、Event ID 改名拆分）不變。

### 測試帳號 UUID 登記（B07 修復者建議：各線測試帳號 UUID 不得重用）

已用 UUID（不得重用，新增測試須取新值；完整清單以各測試檔夾具為準）：

- 基線套件（03／05／06／07／08／09／10）：見各檔夾具（A／B／C 等，`11111111-…` 起）。
- 11-f23-tests.sql：E `55555555-…`、F `66666666-…`、G `77777777-…`、H `88888888-…`、K `99999999-…`（K 與 B02-11 衝突，見上方）。
- 12-b01-tests.sql：E `55555555-…`、F `66666666-…`、H `88888888-…`（與 11 重用，已知衝突來源）。
- 13-b02-tests.sql：I `12121212-…`、J `13131313-…`、K `14141414-…`、L `15151515-…`。
- 16-b07-tests.sql：U2 `20202020-…`（原 `12121212-…` 與 13 的 I 衝突，已改）、U4 `c2c2c2c2-…`、U5 `d3d3d3d3-…`（原 `14141414-…`／`15151515-…` 與 13 的 K／L 衝突，已改）。
- R-82／R-102 新建對話：`bbbbbbbb-0040…`（post `aaaaaaaa-0034…`）、`bbbbbbbb-0094…`（review on 0094）。

### REMOTE TEST REQUIRED（階段 B 彙總，皆 NOT RUN）

遠端 migration 套用 0001–0013（**D-7 未定**：0013 是否與 0001–0012 同批首次遠端套用，留待部署決策；dry-run 預期檔數同批為 13、另批為 12）；回填執行（B01 金鑰／版本一致回填、B05 套用後手動一次回填、**0013 已有對話列回填**：已有對話列的庫須先以 service_role 按當下 `posts.event_id` 派生舊列的 `context_key`、未連結者回填 `'standalone:' || post_id`，再收緊 NOT NULL）；Vault／Secrets 金鑰存放；A02 delete-account Edge Function 端到端（T-V02-03、T-S0-02，含 F-12 重試）；`deno check`（`delete-account/index.ts`）；真實 JWT／Data API 檢查；F-15 bucket 檢查；F-18 管理員流程端到端；T-V02-06 完整驗收（須 A03）；快照狀態更新（每小時抓取流程，A03）；F-14 真實環境並行抽查；Resend 階段一真實郵件（BLOCKED）；T-A06 瀏覽器測試 NOT RUN（前端未改）；rereview2-b04 遠端項目 a–d（0011 含 F-RV-06 鎖定邏輯核對、admin JWT 經 Data API 指定未來 `created_at` 應成功但被覆寫為 `now()`、`review_due_at` 逾 now()＋365 天被拒、UPDATE `created_at` 明確被拒、Data API 角色無法停用／刪除 `retention_exceptions` 觸發器之確認）。

> 2026-12-03 V02-SEC-07 新增（皆 NOT RUN，須待實作批准後執行）：T-F18-REMOTE-01（F-18 管理員流程端到端：授予→重新登入→驗證→撤銷）；T-F23-FE-01（F-23 Stage C 前端遮罩提示，須瀏覽器實測）；T-CORS-01（delete-account 真實瀏覽器 CORS 預檢＋錯誤回應標頭，mock 不能代替）；T-SMTP-EVAL-01／02（Resend 階段一真實郵件：`onboarding@resend.dev` 只寄本人＋Supabase Custom SMTP 30 封／小時限流，BLOCKED，待使用者操作）。

> 2026-12-03 V02-SEC-08 補充（T-CORS-01 明細，皆 NOT RUN，部署批准後執行）：R-01 真實瀏覽器經 supabase-js 呼叫（正式站登入→重驗證→刪除，預檢通過、流程完成）；R-02 真實瀏覽器本機開發呼叫（`python http.server` 8000 埠＋`ALLOW_DEV_ORIGINS=true`，測完須把開關關回）；R-03 curl 預檢矩陣（正式／本機／拒絕來源／`null`／無 Origin）；R-04 正式部署開發開關為關（Dashboard 核對 `ALLOW_DEV_ORIGINS` 不存在或為 `"false"`）；R-05 `file://` 真實瀏覽器（預檢失敗、伺服器端無任務建立）；R-06 部署後舊預檢快取過期（Max-Age 86400 期間重測 R-01）。明細見 `sec08/04-cors-design.md` §5.3。

> 2026-12-03 Final QA 補充（清單本身未刪減）：`deno check`（Deno 2.9.8）本機已 PASS、edge-func mock 測試 35／35 PASS，但 mock 不能代替真實驗收——delete-account 另有 7 項 REMOTE TEST REQUIRED（T-V02-03／T-S0-02 端到端、再驗證信號實測、F-12 重試、真實 Storage、真實並行、Resend／SMTP 與 audit_log 真實寫入、部署前 CLI 驗證），見 `dbtest/stage-b/edge-func/README.md`，皆 NOT RUN。

> 2026-12-03 V02-SEC-08 補充：edge-func mock 測試現為 **52／52 PASS**（38 mock＋14 pure，新增 CORS-01～17）；`deno check` 仍 PASS。mock 覆蓋本地行為，不能代替真實驗收——上列 7 項＋CORS R-01～R-06 皆維持 NOT RUN。

> 2026-12-04 V02-SEC-09 補充（皆 NOT RUN，須待遠端套用批准後執行）：遠端套用改為 **0001–0014 共 14 檔**（0014 SHA `8d4ca54d…`，1417 行；**D-7／M-02 未定**：0013／0014 是否與 0001–0012 同批首次遠端套用，留待部署決策；dry-run 預期檔數同批為 14、0013／0014 另批時為 12）；回填執行新增 B05 v2（`backfill_favorite_snapshots_v2`，須傳入合併後的 `data/events.json` 的 events 陣列，首次套用為手動觸發；`mark_legacy_snapshot_times()` 於 0014 文末自動呼叫一次，只標示、不改數值）及 0014 別名表（首次套用為空）；SR-API-01～04（service_role 豁免經真實 PostgREST：JWT role 路徑是否生效＋稽核列是否寫入，本地 stub 模擬不能代替；首次管理員代發前實證）；S09SNAP-20（兩路徑一致，待 A03 Edge Function `sync-favorite-snapshots`）；A5 D-5 遠端 chasing-dev `current_setting('timezone')` 核查；Q1–Q6 套用後預期改為 14 檔（見 REMOTE_APPLY.md §6.3：表 20、政策 35、觸發器 distinct 63／event 列 92、函數 50、索引 56、外鍵 29、SECURITY DEFINER 20、視圖 1）；S09SNAP-18（`correct_legacy_snapshot_times`，D-PEND-13 未獲批准）維持 NOT RUN。測試總數現為 **412**（見上方 V02-SEC-09 節）；`deno check` PASS、`deno test` 仍 52／52，mock 不能代替真實驗收。
