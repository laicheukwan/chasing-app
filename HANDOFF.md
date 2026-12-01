# HANDOFF.md — CHASING 交接備忘

> 新對話或其他 AI 接手時的快速入口。只記錄當前狀態與下一步。

## 當前版本及分支

- 當前版本：V0.2 帳號與雲端同步（開發中，未發布）。
- 當前分支：v0.2-accounts-sync（自 main ebedf6a 開出；絕對不要碰 main、不要合併）。
- 線上版本：main ebedf6a（2026-12-01，清除演示數據）；線上行程 147 條人工＋148 條共享（含 1 條自動抓取）。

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
- 2026-12-01：清除演示數據上線（main ebedf6a）；文字版 logo、分享標題、麵包屑清理上線。

## 正在執行的任務

- A01：後端基礎設施（migration 0001–0008 已建並推分支，本機驗證通過；遠端套用狀態 READY FOR REMOTE，待使用者明確批准後執行）。
- A06：安全及驗收（本機修復、瀏覽器測試、S2 回歸、離線測試完成；RLS 測試本機完成；跨設備測試待遠端專案套用後執行）。

## 遠端套用狀態：READY FOR REMOTE（待使用者明確批准後執行）

- 待套用 migration：0001–0008 共 8 檔（0007 授權須在 0001–0006 之後，0008 最後）。
- 預檢結果：遠端專案可達（/auth/v1/health 200，GoTrue v2.199.0；publishable key 有效）；public.profiles 查詢回 404 PGRST205，確認 migration 尚未套用、無既有資料、無 migration 歷史；本機 stub PostgreSQL 16 已依序套用 0001–0008 全數成功；Supabase CLI 單機版已備妥（3.5.0），真正的 CLI dry run 須使用者先完成 login＋link。
- 風險：免費版無自動備份／PITR，套用前須先 pg_dump 備份（見 ROLLBACK.md）；32 條 CREATE POLICY 與觸發器無 IF NOT EXISTS，整檔重跑會報 42710，失敗時以前向修復 migration 處理、不要整檔重跑；0008 的 anonymize_user 只能由 service_role JWT 呼叫，遠端驗證須經 A02 Edge Function（T-S0-02 仍 BLOCKED）。

## 遠端套用後驗證清單（批准後執行，本輪不執行）

- 核對全部預期資料表（14 張）、索引、函數（set_updated_at、is_admin、handle_new_user、protect_profile_server_fields、guard_post_status、guard_conversation_status、protect_message_fields、guard_message_limit、protect_notification_fields、anonymize_user）、觸發器及 RLS（皆啟用）。
- 驗證 avatars bucket、512 KB 限制及圖片格式限制（image/jpeg、png、webp）。
- 使用匿名角色及兩個獨立普通測試帳號進行越權讀寫測試（對應本機 R-01～R-55 的等效驗證）。
- 驗證私人資料隔離、訊息欄位保護及並行訊息上限（第 11 條被拒；雙人同時發送不繞過）。
- 使用真實 Auth、Data API、Storage 驗證本地 stub 無法覆蓋的行為（真實 JWT、GoTrue 流程、Realtime、Storage 檔案本體）。
- 更新 T-V02-01 至 T-V02-13 的實際狀態；不得因 migration 套用成功而將未執行測試標記為 PASS。
- 中國內地無代理連線測試若需使用者協助，提供最短操作指引。

## 下一步任務 ID

- 使用者明確批准遠端套用 → 套用 0001–0008 至 chasing-dev → 執行上方「遠端套用後驗證清單」→ T-V02-01～13、T-S0-02 更新實際狀態。
- 批准後才開始 A02（帳號系統，含 Edge Function 串接 anonymize_user）；A02 前置決策 S0／S2 已定案（D013／D014），無需再問。
- A03（個人資料雲端化）、A04（跨設備同步）、A05（郵件服務，Resend 階段一測試）依序執行。
- V0.2 驗收通過前，不得進入 V0.3。

## 剩餘阻斷項

- 遠端 migration 套用待使用者明確批准（狀態 READY FOR REMOTE；指引見 ARCHITECTURE.md／本文件上方；私密金鑰不經聊天傳遞；批准前不執行）。
- SMTP 供應商已選 Resend Free（D016）：待使用者完成註冊、建 Sending access API key、在 Supabase 填 SMTP（階段一用 onboarding@resend.dev 只寄本人）並發驗證信＋重設密碼信各一封；網域驗證為第二階段，待網域確定後再做。未完成真實郵件驗證前，A05 及 T-V02-13 維持 BLOCKED。
- 關注藝人是否本地保存、文字版 logo 不滿意之處、競品對標 8 方向選哪幾個：待使用者決定（見 TODO_LIST.md 開放項）。
- A01 延後決策項 S4／S5／S6／S9／S10／S14（見 ARCHITECTURE.md）；T-S0-02 遠端驗證待套用後＋A02 Edge Function。

## 測試及啟動命令

- 推 index.html 前：`python3 workspace/dev/chasing/check-handlers.py`（43 個內聯呼叫函數須全數有定義）＋ `node --check`（兩個 script 區塊）。
- A06 邏輯測試：`node workspace/dev/chasing/v0.2/test-a06.js workspace/dev/chasing/deploy-staging/index.html`（17 項，舉報不遞迴／不扣分／跳脫正確）。
- A06 瀏覽器測試：Chrome 157＋puppeteer-core，見工作區 `workspace/dev/chasing/v0.2/browser-test-results.md`（file:// 載入分支版 index.html＋data/events.json；Chrome 須加 --hatch-webgl-allowed-domains-file／--hatch-webgl-allowed-domains-sha256）；測試腳本在 /tmp/pptr-test/test-a06.js（T-A06-01／02／04 全套）與 test-a0601b.js（T-A06-01 簡體字串重測）。注意：頁面 UI 為簡體，測試腳本的按鈕文字必須用簡體（曾因繁體字串誤判 FAIL，產品無問題）。
- A01 本機資料庫測試：`bash workspace/dev/chasing/v0.2/dbtest/rebuild.sh`（重建 PostgreSQL 16 測試庫、套用 0001–0008、跑 RLS 54 項＋授權 9 項）；並行測試：`bash workspace/dev/chasing/v0.2/dbtest/04-concurrency.sh`（須先跑 rebuild.sh；2026-12-02 已修 set -e 導致結論印不出的問題）；S0 測試：`psql -U service_role -f workspace/dev/chasing/v0.2/dbtest/06-s0-tests.sql`（rebuild 後手動加跑）；S2 回歸：`psql -U tester -f workspace/dev/chasing/v0.2/dbtest/07-s2-tests.sql`（rebuild 後手動加跑）。
- 離線測試：`node workspace/dev/chasing/v0.2/round3/offline-test.js`（T-OFF-01～07；載入 /tmp/offline-test/index.html＋data/events.json；SW 以 Node vm 模擬）。
- Supabase CLI（單機版，不需 Docker）：`workspace/dev/chasing/v0.2/bin/supabase --version`（3.5.0）；login／link／push 須使用者在自己電腦操作。
- 推 curated-events.json 前：本地核對條數、id 唯一、日期格式；`json.dumps(..., ensure_ascii=False, indent=2)` 不加 sort_keys 重寫。
- 本機最新前端：workspace/dev/chasing/deploy-staging/index.html（A06 修改後版本＋舉報標籤修正，已推分支 7902e70，與線上 main 不再一致）。
- 抓取測試：`node scripts/fetch-events.mjs`（需在倉庫目錄；X／IG 無金鑰時跳過）。

## 最近有效的 commit

- main：ebedf6a（2026-12-01T16:00:37Z，清除演示數據）。
- v0.2-accounts-sync 分支 head 以 GitHub 為準；本輪工作提交見 CHANGELOG.md「V0.2」章節（migration 1019add、前端 4f3f2fc、ROLLBACK.md 38a64e9、DECISIONS.md d10ce85、文件 dc5f242；本文件更新為最後一個提交）。
