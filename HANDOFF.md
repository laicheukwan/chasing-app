# HANDOFF.md — CHASING 交接備忘

> 新對話或其他 AI 接手時的快速入口。只記錄當前狀態與下一步。

## 當前版本及分支

- 當前版本：V0.2 帳號與雲端同步（開發中，未發布）。
- 當前分支：v0.2-accounts-sync（自 main ebedf6a 開出；絕對不要碰 main、不要合併）。
- 線上版本：main ebedf6a（2026-12-01，清除演示數據）；線上行程 147 條人工＋148 條共享（含 1 條自動抓取）。

## 最近完成事項

- 2026-12-02：建立專案文件制度（AGENTS.md、PRODUCT.md、ARCHITECTURE.md、DECISIONS.md、TODO_LIST.md、CHANGELOG.md、TEST_PLAN.md、HANDOFF.md），分支 v0.2-accounts-sync（42ee65a）。
- 2026-12-02：固化 D001–D012 產品與技術決策。
- 2026-12-02：A06 安全修復（本機部分）已推分支（d5c93e2）：舉報遞迴修復、假核實移除、XSS 跳脫；邏輯測試 17／17 通過；check-handlers 43／43、node --check 通過。
- 2026-12-02：A01 migration 0001–0006 已建檔並推分支（168ff24～cbb6d55）：14 張表＋RLS＋頭像 Storage；僅寫檔未執行。
- 2026-12-01：清除演示數據上線（main ebedf6a）；文字版 logo、分享標題、麵包屑清理上線。

## 正在執行的任務

- A01：後端基礎設施（migration 檔案已建並推分支，待 Supabase 專案建立後套用、國內連線實測、RLS 越權測試）。
- A06：安全及驗收（本機修復完成；RLS、跨設備、訪客合併測試待 Supabase 專案建立）。

## 下一步任務 ID

- A01（待 Supabase 專案建立後：套用 migration、國內連線實測、RLS 越權測試）。
- A02（帳號系統）、A03（個人資料雲端化）、A04（跨設備同步）、A05（郵件服務）依序執行。
- V0.2 驗收通過前，不得進入 V0.3。

## 剩餘阻斷項

- Supabase 專案未建：由使用者本人建立（新加坡區），再提供專案網址與公開金鑰；私密金鑰不經聊天傳遞。
- SMTP 供應商未確認：不得擅自購買服務；先完成可獨立實作的程式碼及本地測試。
- 關注藝人是否本地保存、文字版 logo 不滿意之處、競品對標 8 方向選哪幾個：待使用者決定（見 TODO_LIST.md 開放項）。

## 測試及啟動命令

- 推 index.html 前：`python3 workspace/dev/chasing/check-handlers.py`（43 個內聯呼叫函數須全數有定義）＋ `node --check`（兩個 script 區塊）。
- A06 邏輯測試：`node workspace/dev/chasing/v0.2/test-a06.js workspace/dev/chasing/deploy-staging/index.html`（17 項，舉報不遞迴／不扣分／跳脫正確）。
- 推 curated-events.json 前：本地核對條數、id 唯一、日期格式；`json.dumps(..., ensure_ascii=False, indent=2)` 不加 sort_keys 重寫。
- 本機最新前端：workspace/dev/chasing/deploy-staging/index.html（A06 修改後版本，sha256 c973bfed…；已推分支 d5c93e2，與線上 main 不再一致）。
- 抓取測試：`node scripts/fetch-events.mjs`（需在倉庫目錄；X／IG 無金鑰時跳過）。

## 最近有效的 commit

- main：ebedf6a（2026-12-01T16:00:37Z，清除演示數據）。
- v0.2-accounts-sync 最新工作提交：cbb6d55（2026-12-01T17:36:24Z，A01 migration 0006）；其後文件類更新見 commit 記錄，分支 head 以 GitHub 為準。
