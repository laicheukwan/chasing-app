# ARCHITECTURE.md — CHASING 技術架構

> 技術架構的主要依據。完整設計見《CHASING 帳號系統與雲端資料架構升級》（2026-12-02，14 頁設計文件）。
> 本文件明確區分「已實作架構」與「規劃中的架構」。

## 已實作架構（V0.1，線上運行中）

### 部署

- GitHub Pages 靜態站：https://laicheukwan.github.io/chasing-app/，倉庫 laicheukwan/chasing-app，分支 main。
- PWA：manifest.webmanifest（名稱 CHASING、主題色 #567ACE）+ sw.js（頁面快取優先、data/events.json 網路優先）。
- 託管免費；自訂網域已延期（見 DECISIONS.md D011）。

### 前端

- 單一 index.html（約 2,936 行、94 個函數），內聯 CSS 與 JS；無建置步驟。
- 五大分頁：行程、日曆、投票、FanHub、「我的」；另有收信箱、領取碼、信用評價、舉報等彈窗流程。
- Google 地圖嵌入（iframe 方式；JS API 升級見 TODO #4）。
- 品牌色 #567ACE，深色底 #1b1c26；文字版 wordmark。

### 共享行程資料

- 人工檔 data/curated-events.json（147 條，人工維護、優先）。
- 自動抓取：GitHub Actions 每小時跑 scripts/fetch-events.mjs（7 個來源：YouTube、IVE 官網、Starship 官網、X、IG、Berriz 公告、Berriz 日曆 API），合併後寫 data/events.json（148 條）+ data/state.json。
- 工作流程只寫 events.json 與 state.json，絕不改 curated-events.json。
- 前端讀 data/events.json，驗證 id／date／title 格式，壞資料直接丟棄。

### 本機資料（單機原型）

- localStorage `chasing-db`：一個 JSON 大包（藝人、行程、投票、頻道、無料、周邊、已加入頻道、聯絡串、使用者、評價、場館情報、抓取計數）。
- 版本鍵 `chasing-db-ver`，目前為 `2026-12-02-launch-clean`；版本不符整包刪除重建。
- 散落鍵：`chasing-nickname`（預設 No.1）、`chasing-avatar`（Data URL）、`chasing-theme`、`chasing-sync`。
- 使用者以暱稱字串識別，無帳號、無 user_id；信用分由本機自算。

## 規劃中的架構（V0.2 起，尚未實作）

### 新增一層 Supabase，不搬家

- GitHub Pages、PWA、每小時抓取、共享 JSON 全部保留；只新增 Supabase（Auth、PostgreSQL、Realtime、Storage、Edge Functions）。
- 前端新增 cloud.js 模組，負責登入狀態、雲端讀寫與即時訂閱；既有渲染函數改讀統一資料介面。
- 專案地區：新加坡區（建立專案時選；國內連線穩定度須在 A01 以真實網路實測）。

### 金鑰與身份硬規則

- 前端只能出現公開的 anon key，其權限完全由 RLS 決定。
- service_role 金鑰絕不進前端、倉庫或任何提交紀錄，只放 Edge Functions 的伺服器環境變數。
- 密碼永遠不經過前端程式碼，註冊、登入、重設密碼一律交給 Auth。
- 私人郵箱只存在 Auth 內部，不進任何公開資料表。

### 資料表及關聯

- 永久 user_id 直接採用 `auth.users.id`（UUID），不自建編號。
- 共享行程不入庫；雲端只存收藏的 `event_id` 參照。

| 資料表 | 關鍵欄位 | 說明 |
|---|---|---|
| profiles | user_id（PK）、nickname、avatar_path、bio、credit_score（唯讀彙總）、deals_count、is_new | 與 auth.users 一對一；註冊時由觸發器自動建立 |
| user_preferences | user_id（PK）、theme_mode、language、notify_flags（JSONB） | 取代本機散落的偏好鍵 |
| user_follows | user_id、star_id，複合 PK | 關注藝人；star_id 須先映射為穩定代碼（現有 s1–s10 為本機序號） |
| user_favorites | user_id、event_id（字串），複合 PK | 收藏活動，只存 event_id 參照；另存快照欄位（見 A03） |
| user_events | id、user_id、title、starts_at、location、note、linked_event_id（可空） | 個人行程（新增功能） |
| user_fanclubs | user_id、fanclub_id，複合 PK | 已加入頻道，取代本機 joinedFanclubs |
| posts | id、author_id、kind（info／free／goods）、star_id、title、body、status（pending／published／rejected／closed）、price、deal_type、venue、meet_where、meet_time | FanHub 三類內容統一狀態機；只有 published 對他人可見 |
| conversations | id、post_id、initiator_id、owner_id、status（pending／accepted／declined／closed）、contact_revealed_at | 由聯絡申請升級；一組（帖子、申請人）只能有一條未關閉對話 |
| messages | id、conversation_id、sender_id、body、client_msg_id（冪等鍵）、created_at、read_at | 每邊最多 10 條，由伺服器端計數執行 |
| claim_codes | id、post_id、claimer_id、code_hash、status（pending／used／expired）、used_by、used_at、expires_at | 伺服器發碼、只存雜湊、一次性核銷 |
| reviews | id、conversation_id、reviewer_id、reviewee_id、stars（1–5）、body | 一條已完成對話每方只能評一次 |
| reports | id、reporter_id、target_user_id／target_post_id／target_message_id（可空）、type、detail、status（open／reviewing／actioned／dismissed）、handled_by、handled_at | 舉報只受理與排隊，不自動懲罰 |
| notifications | id、user_id、type、ref_id、read_at | 站內通知；Realtime 推送 |
| audit_log | id、actor_id、action、target_type、target_id、created_at | 只寫不改；審核、處置、核銷、帳號刪除留痕 |

關聯：auth.users (1)—(1) profiles；profiles (1)—(N) posts／user_follows／user_favorites／user_events／user_fanclubs／reviews／reports；posts (1)—(N) conversations／claim_codes；conversations (1)—(N) messages，且每對話最多 2 條 reviews（雙方各一）。外鍵刪除預設限制刪除，帳號刪除走專門流程，不用連鎖刪除硬刪社群紀錄。

### API、Auth、RLS 及 Storage

- Auth：郵箱＋密碼註冊／驗證／登入／重設密碼／登出／刪除帳號；工作階段由 Auth 自動刷新；多設備同時登入允許。
- RLS：全部資料表啟用，預設全拒、逐表開白名單；判斷一律用伺服器端 `auth.uid()`，不相信前端傳來的 user_id；管理員身份放 Auth 的 app_metadata。
- Storage：頭像專用 bucket，路徑以 user_id 分資料夾（如 `avatars/{user_id}/avatar.jpg`），RLS 管控讀寫；profiles 只存路徑，不存圖片本體。
- Edge Functions：帳號刪除、領取碼產生與核銷、舉報受理、訪客資料合併、管理員審核、信用分重算等須伺服器判斷的動作。
- Realtime：只訂閱自己的對話與通知，不訂閱全站廣播。

### 本機快取及雲端同步策略

- 雲端是登入使用者資料的主要可信來源；localStorage 只做顯示快取與離線瀏覽。
- 登入後先顯示本機快取，雲端回來後以雲端版本為準並更新快取。
- 個人資料與偏好：以伺服器 updated_at 較新者為準（last-write-wins）。
- 關注、收藏、已加入頻道：集合操作，以聯集與明確的加入／移除動作合併，不整包覆蓋。
- 帖子與訊息：只新增、不覆蓋；編輯帖子需帶原版本號，版本不符回傳衝突。
- 重複提交：發帖、申請、領取、評價、發訊息都帶客戶端冪等鍵，伺服器以唯一約束擋重複。
- 登出後清除私人畫面、快取及即時訂閱；共享行程快取保留。
- 後端故障時公共活動仍可瀏覽（行程、日曆、地圖走本機快取與共享 JSON）。

### 資料遷移、備份及回滾機制

- 遷移原則：只遷真資料，不搬假紀錄。2026-12-02 上線清理已清空種子帖子／交易／對話／評價，本機聯絡串、評價、領取紀錄不合併、不遷移（單機演示紀錄），只遷暱稱、頭像、已加入頻道與偏好。
- 訪客合併：一次性、可重入、冪等，由 Edge Function 執行；雲端為空才寫入本機值，雲端已有值不覆蓋；已加入頻道聯集併入。
- 回滾點：合併功能上線前本機資料格式不先動；先上「登入後讀雲端」，確認穩定後才開啟合併寫入；合併出問題關閉開關即回到本機歸本機、雲端歸雲端。
- 備份：免費版無自動備份，免費期定期手動匯出資料庫備份到倉庫以外的位置；正式使用後以 Pro 的每日備份為主。
- 資料庫變更一律用版本化 SQL migration（見 supabase/migrations/），並附回滾方案。

### 安全設計

- 全部對外暴露的私人資料表及即時訂閱啟用 RLS；信用分、審核狀態、管理員欄位限伺服器寫入。
- 使用者內容一律以文字節點或跳脫後再渲染；連結欄位只允許 http／https 並驗證格式。
- 註冊、發帖、舉報、發訊息設頻率上限；訊息上限由伺服器端執行；手機號與通訊帳號在顯示層打碼。
- 帳號刪除：再次輸入密碼驗證身份、明列將刪除的資料清單、輸入確認字樣後由 Edge Function 執行；個人資料直接刪除，已公開帖子與評價匿名化為「已註銷使用者」，舉報與稽核紀錄去識別化保留。
- 未完成安全驗收的真人社群功能不得公開；不得將模擬資料或模擬回覆偽裝成真實使用者活動。

## 關鍵檔案與函數位置索引

| 檔案／位置 | 說明 |
|---|---|
| index.html（約 2,936 行） | 單一前端；94 個函數；兩個 script 區塊 |
| index.html 約第 2635 行 openReportModal | 舉報入口（A06 已修復遞迴錯誤） |
| index.html 約第 2645 行 submitReportForm | 舉報提交（A06 已移除假核實邏輯） |
| index.html renderThreads／openThread／openContactModal／openReview／renderClaims | 使用者輸入進 innerHTML 的位置（A06 已加跳脫，見 TEST_PLAN.md） |
| scripts/fetch-events.mjs | 7 個來源自動抓取；去重、KST 日期換算、簽售平台識別 |
| .github/workflows/update-events.yml | 每小時 cron + 手動觸發；只寫 data/events.json + data/state.json |
| data/curated-events.json | 人工維護檔（147 條）；data/events.json 為合併輸出（148 條），禁止手改 |
| supabase/migrations/ | 版本化 SQL（V0.2 A01，尚未執行；待 Supabase 專案建立後套用） |
| workspace/dev/chasing/check-handlers.py | 推 index.html 前的接線檢查（43 個內聯呼叫函數須全數有定義） |
