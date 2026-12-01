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
- 2026-12-01：清除演示數據上線（main ebedf6a）；文字版 logo、分享標題、麵包屑清理上線。

## 正在執行的任務

- A01：後端基礎設施（migration 0001–0007 已建並推分支，本機驗證通過；遠端套用待使用者看過指引後確認，本輪不直接套用）。
- A06：安全及驗收（本機修復與瀏覽器測試完成；RLS 測試本機完成；跨設備測試待遠端專案套用後執行）。

## 下一步任務 ID

- 使用者確認遠端 migration 套用指引（見 ARCHITECTURE.md「遠端 migration 套用指引」）→ 套用 0001–0007 至 chasing-dev → 套用後驗證 → T-V02-01～13 解除 BLOCKED。
- A02 前置決策：S0（帳號刪除與匿名化保留衝突）、S2（守衛靜默還原改拋錯或接受靜默），開始前須定。
- A02（帳號系統）、A03（個人資料雲端化）、A04（跨設備同步）、A05（郵件服務）依序執行。
- V0.2 驗收通過前，不得進入 V0.3。

## 剩餘阻斷項

- 遠端 migration 套用待使用者確認：指引已寫進 ARCHITECTURE.md／HANDOFF.md；本輪只給指引、不直接對遠端專案套用。私密金鑰不經聊天傳遞。
- SMTP 供應商未確認：不得擅自購買服務；先完成可獨立實作的程式碼及本地測試。
- 關注藝人是否本地保存、文字版 logo 不滿意之處、競品對標 8 方向選哪幾個：待使用者決定（見 TODO_LIST.md 開放項）。
- A01 延後決策項 S4／S5／S6／S9／S10／S14（見 ARCHITECTURE.md）；回滾方案不完整，建議補 ROLLBACK.md。

## 測試及啟動命令

- 推 index.html 前：`python3 workspace/dev/chasing/check-handlers.py`（43 個內聯呼叫函數須全數有定義）＋ `node --check`（兩個 script 區塊）。
- A06 邏輯測試：`node workspace/dev/chasing/v0.2/test-a06.js workspace/dev/chasing/deploy-staging/index.html`（17 項，舉報不遞迴／不扣分／跳脫正確）。
- A06 瀏覽器測試：Chrome 157＋puppeteer-core，見工作區 `workspace/dev/chasing/v0.2/browser-test-results.md`（file:// 載入分支版 index.html＋data/events.json；Chrome 須加 --hatch-webgl-allowed-domains-file／--hatch-webgl-allowed-domains-sha256）。
- A01 本機資料庫測試：`bash workspace/dev/chasing/v0.2/dbtest/rebuild.sh`（重建 PostgreSQL 16 測試庫、套用 0001–0007、跑 RLS 54 項＋授權 9 項）；並行測試：`bash workspace/dev/chasing/v0.2/dbtest/04-concurrency.sh`（須先跑 rebuild.sh）。
- 推 curated-events.json 前：本地核對條數、id 唯一、日期格式；`json.dumps(..., ensure_ascii=False, indent=2)` 不加 sort_keys 重寫。
- 本機最新前端：workspace/dev/chasing/deploy-staging/index.html（A06 修改後版本＋舉報標籤修正，已推分支 7902e70，與線上 main 不再一致）。
- 抓取測試：`node scripts/fetch-events.mjs`（需在倉庫目錄；X／IG 無金鑰時跳過）。

## 最近有效的 commit

- main：ebedf6a（2026-12-01T16:00:37Z，清除演示數據）。
- v0.2-accounts-sync 最新工作提交：7902e70（2026-12-02，index.html 舉報標籤修正）；本輪另有 migration 修復 5470673、e268bdf、d0f891c、1227011、02ee751，文件更新 4f7b270、8f80ac7、d473586、5463862。分支 head 以 GitHub 為準。
