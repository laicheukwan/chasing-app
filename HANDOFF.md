# HANDOFF.md — CHASING 交接備忘

> 新對話或其他 AI 接手時的快速入口。只記錄當前狀態與下一步。

## 當前版本及分支

- 當前版本：V0.2 帳號與雲端同步（開發中，未發布）。
- 當前分支：v0.2-accounts-sync（自 main ebedf6a 開出；絕對不要碰 main、不要合併）。
- 線上版本：main c9a49c72（2026-12-03，每小時自動抓取工作流程提交；c8bc2b1 之後的例行推進，非人工改動）；線上行程 147 條人工＋148 條共享（含 1 條自動抓取）。

## 開發專案（chasing-dev，已建）

- 專案：chasing-dev，Free，新加坡區；Project URL https://arzmicnoslhdjmhpfjqk.supabase.co。
- 公開金鑰（publishable key，新版格式，可進前端公開配置）：`sb_publishable_2c4bJFdhxApyIerjejRJHA_5JKnwi2-`。
- 設定：Data API 開啟；自動授予 API 權限：關閉（故補 0007 顯式授權）；自動啟用 RLS：開啟（與 migration 不衝突）；GitHub 自動部署：未連接。
- 私密憑證（service_role key、資料庫密碼）絕不在聊天裡索取、不寫進倉庫；由使用者本人在 Dashboard 或自己電腦的 CLI 操作。

## 最近完成事項

- 2026-12-02：建立專案文件制度（AGENTS.md、PRODUCT.md、ARCHITECTURE.md、DECISIONS.md、TODO_LIST.md、CHANGELOG.md、TEST_PLAN.md、HANDOFF.md），分支 v0.2-accounts-sync（42ee65a）。
- 2026-12-02：固化 D001–D012 產品與技術決策。
- 2026-12-02：A06 安全修復（本機部分）已推分支（d5c93e2）：舉報遞迴修復、假核實移除、XSS 跳脫；邏輯測試 17／17 通過；check-handlers 43／43、node --check 通過。
- 2026-12-02：A01 migration 0001–0006 已建檔並推分支（168ff24～cbb6d55）：14 張表＋RLS＋頭像 Storage；僅寫檔未執行。
- 2026-12-02：A01 審查＋本機驗證完成：M1／M2／S1／S7 四個真漏洞已修復並重測通過（5470673、e268bdf、d0f891c、1227011）；新增 0007 顯式授權（02ee751）；RLS 54 項、授權 9 項、並行測試全數通過（T-A01-01／T-A01-02 PASS）。
- 2026-12-02：T-A06-01／02／04 瀏覽器自動化測試全數通過（Chrome 157＋puppeteer-core）；舉報彈窗標籤修正為「舉報只受理、不自動扣分」（7902e70）。
- 2026-12-02：第三批完成（READY FOR REMOTE）：S0 帳號刪除定案（D013），migration 0008 實作並通過 T-S0-01（S0-00～S0-08）；S2 守衛改明確拒絕（D014），回歸測試 R-56～R-70 15 項通過；離線策略 B＋C（D015），T-OFF-01～07 通過；SMTP 選定 Resend Free（D016）；新增 ROLLBACK.md；決策 D013–D016 已寫入 DECISIONS.md。本機重驗全數通過（RLS 54 項、授權 9 項、S0 9 項、S2 15 項、並行、C3 10 條、瀏覽器 T-A06-01／02／04、T-A06-03 17／17、check-handlers 43／43）。遠端套用 0001–0008 待使用者明確批准，本輪不直接套用。
- 2026-12-02：第四批完成（遠端驗證前置）：git ls-remote 核實分支 head 8661487、main c8bc2b1；14 張表公開探針全回 404 PGRST205、Storage 無 bucket；唯讀管理端查詢包（Q1–Q6）與 Mac 版 CLI 指引寫進 supabase/REMOTE_APPLY.md；anonymize_user 核查抓出並修復 2 個真問題（對話匿名化過濾致第二方 UUID 殘留、帖子 venue／meet_where／meet_time 未遮罩），0008 修正後本機重驗 87 項全過；真實 SW 驗證 R1–R7 全過（localhost＋無頭 Chrome）；備份還原演練成功（94,330 位元組，還原庫與來源庫一致）。使用者 Mac 的 Supabase CLI v3.5.0 已安裝並登入，dry-run 從 link 開始，待使用者執行後回報。
- 2026-12-02：第五批進行中（雲端備份＋dry-run 前置，不含密碼的操作）：REMOTE_APPLY.md／ROLLBACK.md 已知不一致已修正（§3「點顯示／複製密碼」是錯的——Dashboard 不顯示密碼；6543 是 Transaction 模式、不是 Session pooler，migration／pg_dump 應走直連 5432；觸發器 17 個、函數 11 個，§6 反向刪除補 0008 與 anonymize_user／redact_pii；S0 已定案）；Mac 密碼驗證失敗原因已排查（頭號嫌疑：密碼特殊字元未做 URL 百分比編碼；CLI 路徑下用戶格式錯誤可排除；直連 IPv6-only 須注意）；雲端 VM 已裝 psql／pg_dump 16.15（apt，VM 更換後重裝約需 10 分鐘），但出口政策擋下直連 Postgres TCP、且雲端無合規密碼輸入途徑，備份與 dry-run 仍須在 Mac 上執行；先前「雲端 TCP 連通 OK、pooler TLS Verify 0」是出口代理攔截造成的假象，已更正（真實 TLS 經 CONNECT 隧道驗證有效，Supabase 私有 CA，sslmode=require）。本地 PostgreSQL 16 測試庫已隨 VM 更換消失，rebuild.sh 須重裝 server 後才能再跑。密碼交接方式由使用者決定（醒後在自己 Mac 終端機親自輸入，或明確同意一次貼上），由主對話執行 link→備份→dry-run，結果交回核對。
- 2026-12-02 06:29：主對話實測（決定性）——雲端出口網路攔截 Postgres 連線：直連 5432 與 pooler 6543 的 SSL 交涉都收到非 TLS 回應（pg_dump：`received invalid response to SSL negotiation`；openssl：`wrong version number`），兩端皆然；HTTPS 443 正常（api.supabase.com 回 401，未授權但連通）。雲端 CLI 未登入，`supabase link` 在問密碼前就因缺少 access token 而失敗（`Access token not provided`）。2026-12-02 18:04 用戶已重設資料庫密碼，先前兩組密碼均已失效、不得再使用；新密碼由用戶自行保管。雲端無法執行遠端備份與真正 dry-run（即使有 token，CLI 的 db 指令仍需走被攔截的 Postgres 連線）。備份＋dry-run 的唯一可行執行環境仍是使用者 Mac（已登入 CLI、直連 Postgres 正常），以重設後的新密碼重試 REMOTE_APPLY.md 第 3–5 步。禁止繞過攔截（隧道、降級 TLS 皆不准）。密碼只經由主對話 stdin 一次性傳遞，未寫入任何檔案；雲端暫存目錄 `remote-run/` 只有 migration 副本（已核對與分支一致），備份檔未產生。
- 2026-12-02 夜間任務後續：第 5 輪 migration 安全審查完成（0001–0008 全檔 1,290 行＋物件計數複驗；委派審查員完整報告 22:39 送達）。**更正：先前自查結論「P0 缺陷 0 項」是錯的——審查員報告指出 1 項 P0、7 項 P1、12 項 P2、另 4 項待驗證（見 TEST_PLAN.md T-REV-01～20）。P0 為 F-01：M1／S11 修復不完整，`contact_revealed_at` 可經 UPDATE 由任一參與方偽造（INSERT 已擋、UPDATE 漏了）；已就地修正於 0003（UPDATE 分支加入改動即拒絕的檢查，附繁體中文註解；新 blob SHA `ca5d8e55…7688`），重跑測試 BLOCKED（本地測試庫已消失，待環境重建後補 R-65 及相關回歸）。P1 七項（F-02 conversations 新增不驗 owner／帖子狀態、F-03 pending 對話可發訊息、F-04 已發布帖子內容可自由改、F-05 created_at 可改寫、F-06 reports 可偽造處理狀態、F-07 storage 授權過寬、F-08 D005 API 層未實現）皆附確切修復 SQL 記入 TEST_PLAN.md；其中 F-04 涉及產品決策（已發布帖子錯字修正流程）、F-08 涉及架構定案（D005 API 層遮罩），其餘待測試環境重建後同批修復並重跑測試，V0.3 發訊息功能上線前必須修復。P2 十二項（F-09～F-20）記錄待辦；V-01～V-04 待驗證（F-15／V-01／V-03 已列入 REMOTE_APPLY.md 套用後唯讀核查清單；V-02 待 A02 階段確認）。ROLLBACK.md 兩處不準確亦已修正（F-16：§2.1「先跑 0007 會報錯」不成立、§6.2 不存在的 `trg_user_follows_updated_at`）。物件計數全數一致（表 14、政策 32、觸發器 17、函數 11、索引 18、外鍵 25）。夜間任務文件推送情形：僅 ROLLBACK.md 修正 d9b543d 已上分支；其餘 13 個文件（REMOTE_APPLY.md、ROLLBACK.md 第二次補充、HANDOFF.md、TODO_LIST.md、TEST_PLAN.md、ARCHITECTURE.md、AGENTS.md、DECISIONS.md、A02-EDGE-FUNCTION.md、dbtest/08-remote-acceptance.sql、MAC-CLEANUP-PLAN.md、CHANGELOG.md、supabase/migrations/20261202000003_posts_conversations.sql F-01 修正）已在雲端工作區備妥，但推送確認卡在 180 秒內未獲批准而逾時未落地——推送批次已停止，待使用者醒後批准重推。
- 2026-12-02：V02-SEC-06 階段 A 完成（分支 head 2f3e12b7，Wave 2 推送 39 個檔案）：十項正式決策全部寫入 DECISIONS.md 並標記 APPROVED；測試環境重建為 PostgreSQL 17.12（見 TEST-ENV-README.md、dbtest/rebuild-pg17.sh）；F-01（P0）＋F-02～F-08（P1）全部修復並重跑驗證，第二輪 F-21–F-24、N-01、N-02 修復並經獨立審查驗證，第三輪 F-25（P1，INSERT 自帶 created_at 可偽造）修復並經獨立審查驗證結案；完整基線 126／126 PASS（RLS 54、授權 9、S0 9、S2 15、第 6 輪 R 15／G 5、第二輪 R 5／G 2、第三輪 R 12，並行 C3 通過），證據 dbtest/round6c-final.log；獨立安全審查結論：通過；唯一新發現 N-06（P3，user_preferences 註解不準確＋未掛覆寫觸發器，實務不可利用）登記待辦（TEST_PLAN.md T-REV-21），下批順手處理。瀏覽器測試 T-A06-01／02／04 本輪 NOT RUN（前端未改）；遠端仍為空庫，套用 0001–0008 待使用者以重設後的新密碼執行 link→備份→dry-run 後批准。
- 2026-12-02：V02-SEC-06 階段 B 完成（合併，本機驗證；待協調員推送）：B01 假名化（migration 0009，B01-01～14 39／39 PASS）；B02＋B03 刪除狀態機（migration 0010＋delete-account Edge Function，B02-01～21 21／23 PASS，2 項為既有跨套件順序問題，單獨重跑 13 套件時皆 PASS）；B04 90 天保留（migration 0011，B04-01～29 29／29＋PAR-01／02 2／2 PASS；覆核上限 365 天）；B05 快照欄位（migration 0012，B05-01～19 19／19 PASS；snapshot_taken_at 例外）；B07 就地修 0001／0003／0004（F-09／F-10／F-14／F-18，B07 28／28＋PAR-01 PASS；F-14 上限 posts 35／reports 10／conversations 15 待產品確認）；F-23＋B06（F23-01～36＋LIM-01／02＋B06-01～05 43／43 PASS；F-23 已獲使用者批准，附五項補充要求）；R-52／R-82／R-102 測試期望更新、R-85 預期改為實測 16 個 SECURITY DEFINER。最終完整回歸 test_results 305／307 PASS（基線 126／126；證據 dbtest/stage-b/final-rebuild.log，隔離庫 chasing_test_final，PostgreSQL 17.12）。物件計數（0001–0012 全量重建實測）：表 18、政策 34（30 public＋4 storage）、觸發器 60 distinct（85 event 列）、函數 40、索引 49、外鍵 29、SECURITY DEFINER 16。遠端套用改為 0001–0012，正式套用仍待使用者批准（見下方「剩餘阻斷項」）。
- 2026-12-02：V02-SEC-06 決策批准：使用者正式批准十項決策（S0-L1～S0-L6 帳號匿名化設計限制、F-04 已發布帖子改後重審、F-08 聯絡方式遮罩架構、F-17 收藏活動快照、F-19 受邀內測獨立 invites 表），狀態 APPROVED，分支 HEAD bbf62d0b；三層品質控制制度寫入 AGENTS.md。階段 A（F-04、F-08 入口封閉修復）進行中，階段 B（S0-L3、S0-L4、S0-L5、S0-L6、F-17）及 V0.3（F-08 完整 Edge Function、F-19 invites 表）未實作。決策內容見 DECISIONS.md。
- 2026-12-03：V02-SEC-06 Final QA 完成（B-FINAL-01～06，測試批 6a06579e，文件批本輪推送）：B-FINAL-01 夾具隔離（只改 `dbtest/13-b02-tests.sql`：E–L profiles upsert 前置、孤兒前綴改 `b3b3b3b3-…`），B02-06／B02-11 已修復；B-FINAL-02 完整回歸三輪皆 307／307 PASS（標準、重複、反序 13→12→11；基線 126／126；13 單獨 23／23；證據 `dbtest/stage-b/finalqa/`）；B-FINAL-03 delete-account 僅 1 處日誌修復（F-BFINAL03-01，P3），`deno check` exit 0（Deno 2.9.8），edge-func mock 測試 35／35 PASS（`dbtest/stage-b/edge-func/`）；B-FINAL-04 獨立審查結論 PASS、無缺陷（審查員親手重跑 307／307 標準＋反序、13 單獨 23／23、deno check exit 0、edge-func 35／35、自寫探針 6／6；報告 `dbtest/stage-b/finalqa/review-finalqa-bfinal04.md`）；B-FINAL-05 `supabase/REMOTE_APPLY.md` 及 `branch/ROLLBACK.md` 修正（三檔備份、`--db-url` 棄用、pg_dump 至少 17、Q1–Q6 套用後預期、部署前停止點、Docker 待確認探針）；B-FINAL-06 文件更新（TEST_PLAN／HANDOFF／TODO_LIST／CHANGELOG）＋分批推送。遠端套用 0001–0012 仍待使用者批准（見下方「剩餘阻斷項」）。
- 2026-12-03：V02-SEC-07 完成（產品政策定案與部署前影響評估，分支 head cfa4b438）：八項政策已定案登記（DECISIONS.md）——D-FINALQA-01 選項 A（接受「基線先」為必要執行順序）、F-14 上限 posts 35／reports 10／conversations 15（UTC 日，與實作一致）、F-14-PAIR 每對每日 1 條（計數及例外規則待定案，10 項待決策）、F-09 暫收回 authenticated reviews INSERT（方案 A，新 migration 0013）、F-18 初期僅產品所有者本人任管理員（帳號待安全配置）、F-23 前端遮罩提示排 Stage C（C-F23-01～04）、開始評估 Resend（不購買／不配置／不啟用；最大阻斷為無自有寄件網域）、正式公開前收緊 CORS（白名單＋Vary: Origin＋補齊 Allow-Headers）；唯讀影響評估 P01–P07 及回歸測試計畫（目標 317／317 × 3 輪，約 0.75–1.0 × Final QA，約 6–10 人時）見 `branch/V02-SEC-07-IMPACT.md`。本輪不改業務程式碼／migration／Edge Function／遠端資料庫。實作（migration 0013、夾具重設、CORS 收緊、Stage C）待使用者另行批准；正式遠端套用、Edge Function 部署、Stage C、V0.3、付費服務均未批准。
- 2026-12-03：V02-SEC-08 完成（政策實作與部署前驗收，本輪推送）：migration 0013（SHA `2c4398f9…`，255 行：情境化 F-14-PAIR 守衛＋F-09 一句 REVOKE）＋夾具重設（02c 僅 B07 庫、03／05／07／08／10／16 改寫、00b 鏡像、rebuild-b07.sh 迴圈參數化）＋CORS 收緊（delete-account 白名單反射）皆已實作；三層驗收：完整回歸三輪＋反序輪皆 333／333 PASS（基線 126／126；舊 317 目標作廢）、`deno check` PASS、Edge Function mock 35→52 PASS、獨立審查 CONDITIONAL PASS（唯一缺陷 D-REV-01 文件行已修正）；B01-05 探針修復後兩種順序皆 333／333；UI V2 前端契約已交付（`V02-SEC-08-UI-CONTRACT.md`，只交付契約、不改前端程式碼）。0001–0012 凍結未動。D-7（0013 是否與 0001–0012 同批首次遠端套用）留待部署決策，未定；正式遠端套用、Edge Function 部署、Stage C、V0.3、付費服務均未批准。
- 2026-12-04：V02-SEC-09 完成（授權 HQ-PM-D08，隔離環境修復及測試；工程基線 0b92fa7a，分支 HEAD 0a3b82c9）：migration 0014（SHA `8d4ca54d…`，1417 行；修復前 `cd060910…`、1367 行）：`is_service_role()` 統一 helper（JWT role 或 session_user 雙條件，不讀 `current_role`）、standalone 每對每日 K=2、`relink_post_event()` 唯一入口＋過渡別名表 `event_context_aliases`＋唯讀視圖 `v_context_key_audit`、快照三欄＋`snapshot_time_precision` 枚舉＋場館時區表 `venue_timezones`（31 列種子）＋解析器 `parse_snapshot_time`＋回填 v2、四函數日邊界雙重 `AT TIME ZONE 'UTC'`；三層驗收：完整回歸（回歸工人親手 run3）standard／repeat 405／1（R-35）／1 SKIP／2 NOT RUN、reverse 380／23（5 已知接受＋16 基線順序假象＋2 衍生元測試）、baseline-last 402／4，總數 333→409（＋76）；`deno check` PASS、mock 52／52；獨立審查 CONDITIONAL PASS（唯一缺陷 D-REV-SEC09-01，P2，relink 別名鏈缺口）；修復後複審 PASS（無缺陷；標準輪親手重跑 412 項＝408／1／1／2，未解釋 FAIL 零；附帶修復幽靈稽核列 MC-24 12／12 及 O-1 REVOKE ALL；新增 B07-14ae／14af／14ag）；物件計數表 20、政策 35、觸發器 distinct 63（event 列 92）、函數 50、索引 56、外鍵 29、SECURITY DEFINER 20、視圖 1。0001–0013 凍結 13／13 未動。身份安全契約更新（對接 R02 §6 C1–C6，寫入 DECISIONS.md）＋UI V2 介面影響清單（`V02-SEC-09-UI-CONTRACT.md`，只交付契約、不改前端程式碼）已交付。待決策：D-PEND-01～18、A5 §5 D-1～D-5、A3 §9 D-01／D-02／D-04／D-05／D-06／D-10、D-7／M-02（0013／0014 批次）、HQ-PM-D11 未批准。正式遠端套用、Edge Function 部署、Stage C、V0.3、付費服務均未批准。**本輪分批推送進行中（見 CHANGELOG.md SEC-09 條目；第一批 SHA 待填）。**
- 2026-12-01：清除演示數據上線（main ebedf6a）；文字版 logo、分享標題、麵包屑清理上線。

## 正在執行的任務

- A01：後端基礎設施（migration 0001–0013 已建，階段 B＋V02-SEC-08 完成，待推送；本機驗證通過；遠端套用狀態：尚未批准，待使用者執行 dry-run 後明確批准）。
- A06：安全及驗收（本機修復、瀏覽器測試、S2 回歸、離線測試完成；RLS 測試本機完成；跨設備測試待遠端專案套用後執行）。

## 遠端套用狀態：前置核實完成，待使用者執行 dry-run（尚未批准；dry-run 後停下等最終執行確認）

- 待套用 migration：0001–0014 共 14 檔（0007 授權須在 0001–0006 之後，0008–0012 依序最後，0013、0014 依序最後；**D-7／M-02 未定**：0013／0014 是否與 0001–0012 同批首次遠端套用，留待部署決策；dry-run 預期檔數同批為 14、0013／0014 另批為 12）。**預檢基準鎖定規則**：V02-SEC-08 推送後鎖定的基準（HEAD `0b92fa7a`、migration 0001–0013）因新增 0014 而**已失效**，不得依舊版指引執行任何步驟；新基準須待 V02-SEC-09 推送後重新鎖定（以推送後 HEAD 為準、migration 0001–0014、SHA 與物件預期值見 REMOTE_APPLY.md／ROLLBACK.md 更新後版本），重新鎖定前，Mac 端不得執行 link／備份／dry-run／套用；以舊版 migration 為準的備份與 dry-run 輸出一律作廢重做。僅改文件文字（不改 migration 內容）不觸發本規則。
- 預檢結果（2026-12-02，第四批；階段 B 更新）：git ls-remote 核實分支 head 8661487、main c8bc2b1；遠端專案可達（/auth/v1/health 200，GoTrue v2.199.0；publishable key 有效）；14 張預期表經 Data API 逐一查詢全回 404 PGRST205，Storage bucket 列表回空陣列（第四批時範圍為 0001–0008；階段 B 後預期表為 18 張，套用後須按 18 張核對）；唯讀管理端查詢包（Q1–Q6）已備妥，待使用者在 Dashboard SQL Editor 執行後回報（公開探針不能單獨證實空庫）；本機 PostgreSQL 17.12 已依序套用 0001–0012 全數成功（階段 B 最終完整回歸 test_results 305／307 PASS，2 項為既有跨套件順序問題，見 TEST_PLAN.md）；備份還原演練成功；Mac 版 CLI 指引見 supabase/REMOTE_APPLY.md。使用者 Mac 的 Supabase CLI v3.5.0 已安裝並登入，dry-run 從 link 開始。
- 風險：免費版無自動備份／PITR，套用前須先 pg_dump 備份（見 ROLLBACK.md）；32 條 CREATE POLICY 與觸發器無 IF NOT EXISTS，整檔重跑會報 42710，失敗時以前向修復 migration 處理、不要整檔重跑；0008 的 anonymize_user 只能由 service_role JWT 呼叫，遠端驗證須經 A02 Edge Function（T-S0-02 仍 BLOCKED）。
- 阻斷（2026-12-02 第五批，06:29 更新；2026-12-02 18:04 用戶已重設資料庫密碼，先前兩組密碼均已失效）：Mac 的 `link` 因資料庫密碼驗證失敗而卡住。請以重設後的新密碼重試 REMOTE_APPLY.md 第 3–5 步。雲端無法代跑：出口網路攔截 Postgres 連線（5432／6543 皆收到非 TLS 回應，pg_dump 報 `received invalid response to SSL negotiation`；HTTPS 443 正常），雲端 CLI 未登入（`link` 先報 `Access token not provided`），且雲端無合規密碼輸入途徑；第二組密碼在雲端從未到達驗證階段（連線在認證前就斷了），不能說它對或錯。禁止繞過攔截（隧道、降級 TLS 皆不准）。

## 遠端套用後驗證清單（批准後執行，本輪不執行）

- 核對全部預期資料表（20 張：0001–0013 的 18 張＋0014 的 `event_context_aliases`、`venue_timezones`）、索引、函數（SECURITY DEFINER 20 個：advance_deletion_job、anonymize_user、avatar_paths_for_user、backfill_favorite_snapshots、backfill_favorite_snapshots_v2、cleanup_audit_logs、guard_conversation_context_daily_limit、guard_conversation_daily_limit、guard_message_limit、guard_post_daily_limit、guard_report_daily_limit、handle_new_user、is_user_deletion_in_progress、list_orphan_avatar_prefixes、log_retention_exception_change、mark_avatar_manual_cleaned、mark_legacy_snapshot_times、mask_contact_on_write、relink_post_event、start_deletion_job；另 set_updated_at、is_admin、handle_new_user、protect_profile_server_fields、guard_post_status、guard_conversation_status、protect_message_fields、guard_message_limit、protect_notification_fields、anonymize_user）、觸發器及 RLS（皆啟用）。
- 驗證 avatars bucket、512 KB 限制及圖片格式限制（image/jpeg、png、webp）。
- 使用匿名角色及兩個獨立普通測試帳號進行越權讀寫測試（對應本機 R-01～R-55 的等效驗證）。
- 驗證私人資料隔離、訊息欄位保護及並行訊息上限（第 11 條被拒；雙人同時發送不繞過）。
- 使用真實 Auth、Data API、Storage 驗證本地 stub 無法覆蓋的行為（真實 JWT、GoTrue 流程、Realtime、Storage 檔案本體）。
- 更新 T-V02-01 至 T-V02-13 的實際狀態；不得因 migration 套用成功而將未執行測試標記為 PASS。
- 中國內地無代理連線測試若需使用者協助，提供最短操作指引。

## 合併策略（分支合回 main 時，保護 main 自動採集的最新活動資料）

- main 的 data/events.json、data/state.json、data/curated-events.json 由每小時自動抓取工作流程更新，分支的 data 檔是舊的，合併時絕不以分支的舊 data 檔覆蓋 main 的新資料。
- 合併前先 rebase 到最新 main；合併時以 main 的三個 data 檔為準，只合併分支的程式碼（index.html、sw.js）、migration、文件變更。
- 合併前核對 main 的最新 events.json 條數與 updatedAt，合併後確認行程數未倒退。

## 下一步任務 ID

- V02-SEC-08（政策實作與部署前驗收）已完成並推送（見「最近完成事項」）；V02-SEC-09 已完成並分批推送（本輪，見 CHANGELOG.md SEC-09 條目）。下一步為使用者定案 D-7／M-02（0013／0014 是否與 0001–0012 同批首次遠端套用），其後仍為使用者 Mac 預檢（下方第二條）＋正式套用待批准。**注意：0014 推送後，預檢基準須待新 HEAD 重新鎖定後再執行（見 REMOTE_APPLY.md）；舊基準（0b92fa7a／0001–0013）已失效。**
- 使用者在自己的 Mac 上用重設後的新密碼（2026-12-02 18:04 已重設，先前密碼均已失效）重試 supabase/REMOTE_APPLY.md 第 3–5 步（link → 備份 → db push --dry-run）→ 回報 dry-run 輸出與管理端查詢 Q1–Q6 結果 → 助理確認後給出真正套用指令 → 套用 0001–0014 至 chasing-dev（**D-7／M-02 未定**：0013／0014 是否同批，待部署決策；dry-run 預期檔數同批 14、另批 12）→ 執行上方「遠端套用後驗證清單」→ T-V02-01～13、T-S0-02 更新實際狀態。雲端不執行備份／dry-run／套用（出口攔截＋未登入＋無合規密碼輸入途徑）。**注意：V02-SEC-09 推送後，預檢基準須待新版本重新鎖定後再執行（見 REMOTE_APPLY.md）。**
- V02-SEC-06 階段 A：修復 F-01～F-08（F-04 改後轉 pending 重審、F-08 封閉 messages 直接存取入口），獨立審查＋回歸測試（見 TEST_PLAN.md T-REV-01～20；三層品質控制制度見 AGENTS.md）——已完成；階段 B：S0-L3 假名化、S0-L4／S0-L5（A02）、S0-L6 90 天保留機制、F-17 快照欄位、F-09／F-10／F-14／F-18、F-23／B06——已完成（最終完整回歸 305／307 PASS）；階段 C：S0-L1 完整申訴介面、S0-L2 人工覆核機制；V0.3：F-08 完整訊息 Edge Function、F-19 獨立 invites 表。
- 批准後才開始 A02（帳號系統，含 Edge Function 串接 anonymize_user）；A02 前置決策 S0／S2 已定案（D013／D014），無需再問。
- A03（個人資料雲端化）、A04（跨設備同步）、A05（郵件服務，Resend 階段一測試）依序執行。
- V0.2 驗收通過前，不得進入 V0.3。

## 剩餘阻斷項

- 遠端 migration 套用：**尚未批准**。2026-12-02 部署順序已調整：先完成階段 B 資料庫工作再整理最終 migration 清單；正式套用須使用者另行批准（先前「原則上已批准」的說法已失效，不得據此執行）。待使用者執行管理端查詢 Q1–Q6 與 dry-run 後回報，dry-run 通過且助理確認、使用者正式批准後才執行真正套用（指引見 supabase/REMOTE_APPLY.md；私密金鑰不經聊天傳遞）。
- D-FINALQA-01（測試設計限制，2026-12-03 Final QA 新增）：**已確認：選項 A（2026-12-03，V02-SEC-07）**。16 號套件 B07-09b 依賴 10 號套件對話 `bbbbbbbb-0096`，僅基線後置順序 FAIL；接受「基線先」為必要執行順序，不改 16；選項 B 留作日後硬化任務，未開立。見 TEST_PLAN.md 及 DECISIONS.md。**更新（2026-12-04，V02-SEC-09）**：baseline-last 預期維持 5 項 FAIL（SEC-09 實測 4 項，皆在 5 項內；R-88 本輪 PASS）；反序預期修正為 23 項 FAIL（5 已知接受＋16 基線順序假象＋2 衍生元測試），見 `sec09/05-timezone-analysis.md` §4.3。
- V02-SEC-07 待決策（2026-12-03）：F-14-PAIR 計數及例外規則（10 項，見 V02-SEC-07-IMPACT.md §4.4）**已定案並已實作（2026-12-03，V02-SEC-08：D-1～D-6，見 DECISIONS.md）**；舉報申訴渠道建議 S-0 管理員代提交是否採納（已批准管理員人工受理，是否寫入產品說明待定案）；**D-7／M-02 未定**：0013／0014 是否與 0001–0012 同批首次遠端套用（dry-run 預期檔數同批 14、另批 12）；Resend 未確認事項 U-01～U-14 及階段一真實郵件驗證（待使用者操作）；CORS 白名單細節已定案並已實作（精確比對、僅 8000 埠、Max-Age 86400，見 DECISIONS.md D-CORS-01～07）。
- V02-SEC-09 待決策（2026-12-04，皆未定案）：D-PEND-01～18、A5 §5 D-1～D-5、A3 §9 D-01／D-02／D-04／D-05／D-06／D-10、HQ-PM-D11 未批准（F-14 結構化欄位或前綴選擇，涉及 F-14 統一身份契約的任務暫緩）。見 DECISIONS.md「V02-SEC-09 實作登記」。
- Supabase CLI：使用者 Mac 已安裝 v3.5.0 並登入；link 尚未執行。
- SMTP 供應商已選 Resend Free（D016）：待使用者完成註冊、建 Sending access API key、在 Supabase 填 SMTP（階段一用 onboarding@resend.dev 只寄本人）並發驗證信＋重設密碼信各一封；網域驗證為第二階段，待網域確定後再做。未完成真實郵件驗證前，A05 及 T-V02-13 維持 BLOCKED。
- 關注藝人是否本地保存、文字版 logo 不滿意之處、競品對標 8 方向選哪幾個：待使用者決定（見 TODO_LIST.md 開放項）。
- A01 延後決策項 S4／S5／S6／S9／S10／S14（見 ARCHITECTURE.md）；T-S0-02 遠端驗證待套用後＋A02 Edge Function。

## 測試及啟動命令

- 推 index.html 前：`python3 workspace/dev/chasing/check-handlers.py`（43 個內聯呼叫函數須全數有定義）＋ `node --check`（兩個 script 區塊）。
- A06 邏輯測試：`node workspace/dev/chasing/v0.2/test-a06.js workspace/dev/chasing/deploy-staging/index.html`（17 項，舉報不遞迴／不扣分／跳脫正確）。
- A06 瀏覽器測試：Chrome 157＋puppeteer-core，見工作區 `workspace/dev/chasing/v0.2/browser-test-results.md`（file:// 載入分支版 index.html＋data/events.json；Chrome 須加 --hatch-webgl-allowed-domains-file／--hatch-webgl-allowed-domains-sha256）；測試腳本在 /tmp/pptr-test/test-a06.js（T-A06-01／02／04 全套）與 test-a0601b.js（T-A06-01 簡體字串重測）。注意：頁面 UI 為簡體，測試腳本的按鈕文字必須用簡體（曾因繁體字串誤判 FAIL，產品無問題）。
- A01 本機資料庫測試：`bash workspace/dev/chasing/v0.2/dbtest/rebuild.sh`（重建 PostgreSQL 16 測試庫、套用 0001–0008、跑 RLS 54 項＋授權 9 項）；並行測試：`bash workspace/dev/chasing/v0.2/dbtest/04-concurrency.sh`（須先跑 rebuild.sh；2026-12-02 已修 set -e 導致結論印不出的問題）；S0 測試：`psql -U service_role -f workspace/dev/chasing/v0.2/dbtest/06-s0-tests.sql`（rebuild 後手動加跑）；S2 回歸：`psql -U tester -f workspace/dev/chasing/v0.2/dbtest/07-s2-tests.sql`（rebuild 後手動加跑）。注意：全新叢集首次跑 rebuild.sh 須先預建 tester／service_role 角色（否則報錯）；並行工作線各建自有叢集時注意 port 衝突（5433／5434）。**注意（2026-12-02 第五批）：本機 PostgreSQL 16 server 已隨 VM 部署更換消失（/usr/lib/postgresql、/var/lib/postgresql 不存在），rebuild.sh 目前跑不起來；psql／pg_dump 16.15 客戶端已用 apt 裝好（`apt-get update -o Acquire::Languages=none && apt-get install -y --no-install-recommends postgresql-client-16`，VM 更換後重裝約需 10 分鐘，因 apt 出口頻寬很慢），但那只是客戶端——要重跑本地測試須另裝 server（或 Docker），見 ARCHITECTURE.md。**
- 備份還原演練：`pg_dump -U postgres -d chasing_test -f <備份檔>` 後建新庫還原比對（只在本機測試庫做；演練記錄見工作區 workspace/dev/chasing/v0.2/round4/backup-rehearsal.md）。
- 離線測試：`node workspace/dev/chasing/v0.2/round3/offline-test.js`（T-OFF-01～07；載入 /tmp/offline-test/index.html＋data/events.json；SW 以 Node vm 模擬）。真實 SW 驗證：localhost＋無頭 Chrome，見工作區 workspace/dev/chasing/v0.2/round4/sw-real-test-results.md（R1–R7 全過；首訪競態見 TEST_PLAN.md T-OFF 備註）。
- Supabase CLI（單機版，不需 Docker）：`workspace/dev/chasing/v0.2/bin/supabase --version`（3.5.0）；使用者 Mac 已安裝 v3.5.0 並登入；link／備份／dry-run 步驟見 supabase/REMOTE_APPLY.md。
- 推 curated-events.json 前：本地核對條數、id 唯一、日期格式；`json.dumps(..., ensure_ascii=False, indent=2)` 不加 sort_keys 重寫。
- 本機最新前端：workspace/dev/chasing/deploy-staging/index.html（A06 修改後版本＋舉報標籤修正，已推分支 7902e70，與線上 main 不再一致）。
- 抓取測試：`node scripts/fetch-events.mjs`（需在倉庫目錄；X／IG 無金鑰時跳過）。

## 最近有效的 commit

- main：c9a49c72（2026-12-03，每小時自動抓取工作流程提交；c8bc2b1 之後的例行推進，非人工改動）。
- v0.2-accounts-sync 分支 head 以 GitHub 為準；第四批工作提交見 CHANGELOG.md「V0.2」章節（0008 核查修復 c13234c、REMOTE_APPLY.md 95696b6，文件更新見本輪最後一個提交）。
