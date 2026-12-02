# AGENTS.md — CHASING AI 開發工作規範

> 每次開發的預設入口。先讀本文件，再讀 HANDOFF.md。

## 開發原則

- 不重寫整個專案，不動正式分支（main），不合併，不 force push，不刪除分支。
- 局部增量修改：只改與任務相關的檔案與函數；禁止無關格式化與全量覆寫。
- 保留現有 UI、品牌色 #567ACE、響應式布局、GitHub Pages + PWA 部署、每小時活動抓取。
- 所有新增或重要修改的程式碼附清楚的繁體中文註解。
- 不在聊天中輸出完整程式碼；直接操作專案檔案。

## GitHub-first 永久開發規則（2026-12-02 新增，本輪起適用）

- GitHub 為程式碼、產品決策及開發文件的唯一權威來源；本機或雲端工作副本只是按需建立的暫存，不依賴永久本機專案，副本與分支不一致時以 GitHub 為準。
- 所有 Coding AI 接手前必須核對 AGENTS.md、HANDOFF.md、任務 ID、分支及 HEAD（`git ls-remote` 核對遠端 HEAD，不以本機副本推測）；接手前先確認最新分支 head 與未提交變更，保護既有工作成果。
- 不重複讀取整個倉庫，不重新分析已確認決策；優先使用 git diff、索引、局部搜尋及增量測試（見下方「文件讀取順序」與「Token 使用控制」）。
- 多 Agent 協作必須明確任務邊界，避免同時修改相同文件；同一文件同一時間只有一個工作線在改。
- 私密憑證、使用者資料及資料庫備份不得提交 GitHub（見下方「安全限制及授權邊界」）。
- 未經批准不得修改 main、正式部署或執行遠端 migration；遠端 migration 套用前須由使用者看過套用指引並確認，只給指引、不直接對遠端專案套用。
- 每輪完成後更新必要交接文件（見下方「任務完成後的文件更新」）；安全審查及必要測試不得因節省 Token 而省略；無法執行的測試標記 NOT RUN 或 BLOCKED，並寫明原因，不得虛報測試成功。
- 如其他 Coding AI 需要工具專屬規則文件，只建立簡短入口引用本文件，避免多份規則互相矛盾；工具專屬規則不得與本文件衝突，衝突時以本文件為準。

## 三層品質控制制度（2026-12-02 新增，V02-SEC-06 已批准）

- 第一層開發 Agent：負責實作及單元測試。
- 第二層獨立審查 Agent：負責安全審查、越權分析及修復核查。
- 第三層自動化測試：負責可重現的驗證及回歸測試。
- 要求：修復者不得兼任審查者（第二層必須委派與修復者不同的獨立 Agent）；對每項安全限制測試 INSERT、UPDATE、DELETE、SELECT 及適用的 RPC；覆蓋普通使用者、其他使用者、匿名使用者及服務角色；測試直接 API 存取、越權、並行操作及失敗恢復；重跑受影響的 RLS、授權、S0、S2、並行限制及新增案例；未執行測試不得標記 PASS；已修改但未驗證的缺陷標記 PATCHED / TEST BLOCKED；修復 Agent 不得單獨宣布安全驗收通過；獨立審查發現新缺陷時，重新進入修復與驗證流程。

## 文件讀取順序

1. AGENTS.md（本文件）
2. HANDOFF.md（目前版本、分支、正在執行的任務、下一步）
3. TODO_LIST.md 相關任務
4. DECISIONS.md 相關決策
5. PRODUCT.md、ARCHITECTURE.md、TEST_PLAN.md 的必要章節

禁止每次無差別讀取所有文件及完整程式庫。初次建立索引時可進行必要的全局探索，後續採用定向讀取。

## Token 使用控制

- 優先搜尋相關函數、元件及資料結構；只讀取相關檔案及必要依賴。
- 重用現有元件、函數及樣式。
- 合併同類任務，避免重複工具操作。

## 程式碼修改範圍與品質

- 推送 index.html 前必須跑 `python3 workspace/dev/chasing/check-handlers.py`（43 個內聯呼叫函數須全數有定義）與 `node --check`（兩個 script 區塊）。只跑 `node --check` 不夠。
- 推送 data/curated-events.json 前：本地先對一遍（條數、id 唯一、日期格式），用 `json.dumps(..., ensure_ascii=False, indent=2)` 不加 sort_keys 重寫；diff 只能有預期的改動。
- data/events.json 由 GitHub Actions 自動生成，禁止手動改；curated-events.json 是人工維護檔，events.json 是合併後的輸出。
- 每次大檔推送走 push-files 流程（見倉庫外的工作筆記），推前先確認分支 head 與遠端內容一致。

## 測試及驗收

- 修改後執行相關測試；每版本結束前執行完整必要回歸測試。
- 涉及安全或資料完整性的修改立即執行相關測試。
- 不得為節省 Token 而跳過必要測試；不得虛報測試成功。
- 無法執行的測試標記 NOT RUN 或 BLOCKED，並寫明原因。

## 安全限制及授權邊界

- 前端禁止出現明文密碼、service_role 金鑰、SMTP 憑證；service_role 只放伺服器環境變數。
- anon key（Supabase publishable key，`sb_publishable_…` 格式）是公開金鑰，**可以**進前端公開配置；公開配置放獨立 config.js（或 cloud.js 頂部常數），GMAPS_KEY 也遷入該檔，不要散在 index.html。
- 私密金鑰（service_role key、資料庫密碼、SMTP 密碼）絕不經聊天傳遞、不進倉庫、不寫進任何文件；只留在使用者自己的電腦與 Supabase 後台。
- 不將真實個人資料、測試帳號密碼或金鑰提交至 GitHub。
- 涉及費用、外部帳號、私密金鑰、正式資料、重大架構變更、公開部署時，先取得授權。
- 不擅自購買付費服務，不建立 Supabase 專案（由使用者本人建立）。
- 遠端 migration 套用前，須由使用者看過套用指引（見 ARCHITECTURE.md／HANDOFF.md）並確認；只給指引、不直接對遠端專案套用。

## 任務完成後的文件更新

- 更新 TODO_LIST.md 對應任務狀態、CHANGELOG.md、HANDOFF.md。
- 有架構變更時更新 ARCHITECTURE.md；有新產品決策時更新 DECISIONS.md。
- 有測試結果時更新 TEST_PLAN.md；有已確認的產品需求變更時更新 PRODUCT.md。
- 只更新受影響的章節，不重寫全部文件。

## 新對話及其他 AI 接手

- 入口：先讀 AGENTS.md，再讀 HANDOFF.md（當前版本、分支、最近完成事項、下一步任務 ID、阻斷項）。
- 再按「文件讀取順序」讀相關任務與決策，不要從頭重讀整個倉庫。
- 接手前先確認最新分支 head 與未提交變更，保護既有工作成果。
