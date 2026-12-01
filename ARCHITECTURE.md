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

- 前端只能出現公開的 anon key，其權限完全由 RLS 決定。Supabase 新版公開金鑰格式為 `sb_publishable_…`（publishable key），供前端 supabase-js 使用；舊版 anon JWT（`eyJ…`）同為公開金鑰，兩者皆可進前端。
- 公開配置（Project URL＋publishable key）放獨立 config.js（或 cloud.js 頂部常數）；GMAPS_KEY 也遷入該檔，不要散在 index.html。目前 index.html 內 GMAPS_KEY 為空字串（keyless iframe 模式），不是洩漏，但日後填入真實 key 時必須放 config.js。
- service_role 金鑰絕不進前端、倉庫或任何提交紀錄，只放 Edge Functions 的伺服器環境變數。
- 私密金鑰（service_role key、資料庫密碼、SMTP 密碼）絕不經聊天傳遞、不寫進倉庫與文件；只留在使用者自己的電腦與 Supabase 後台。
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

### A01 審查與本機驗證（2026-12-02，已完成）

- 審查範圍：migrations 0001–0006（100 條陳述式，pglast 語法解析全數通過；25 個外鍵全為 `on delete restrict`；14 張 public 表全數啟用 RLS；依賴順序正確）。
- 必須修復（已修，見下）：M1——conversations 新增無 INSERT 守衛，任何登入使用者可直接寫入 `status='accepted'` 並偽造 contact_revealed_at，繞過帖主同意；修法：guard_conversation_status 加 INSERT 分支，強制 `status='pending'`、`contact_revealed_at=NULL`，觸發器改為 BEFORE INSERT OR UPDATE。M2——messages UPDATE 政策只驗參與者身份、不驗欄位，任何參與者可改他人 body、冒充 sender_id、跨會話搬移；修法：新增 protect_message_fields 觸發器，非 service_role 只能改 read_at，其餘欄位強制還原舊值。
- 並行繞過（已修）：S1——guard_message_limit 無鎖計數，兩個並行會話同時發第 10 條訊息可雙雙放行（本機實測 C3 變 11 條）；修法：計數前取 `pg_advisory_xact_lock(20261202, hashtext(conversation_id || ':' || sender_id))` 交易級建議鎖；修復後重測為 10 條，第二會話被守衛拒絕。
- 一併修復的小項：S3——補索引（conversations initiator_id／owner_id、claim_codes claimer_id、reports reporter_id、已發布帖子部分索引）；S7——user_preferences `for all` 政策含 DELETE，刪列後 handle_new_user 不會重建，改拆為 select／insert／update 三條政策；S8——avatars bucket 補 file_size_limit 512 KB＋allowed_mime_types（image/jpeg、png、webp）；S12——claim_codes.code_hash 補唯一索引。
- 已記錄、未在本輪決定的項目：S0——帳號刪除與設計文件第 9 頁衝突：posts.author_id、conversations initiator_id／owner_id、messages.sender_id、reviews reviewer_id／reviewee_id 皆 NOT NULL＋RESTRICT，刪帳號目前須硬刪這些紀錄，與「公開內容匿名化保留」衝突；A02 開始前須決定（欄位改 nullable＋匿名化，或改設計為硬刪）。正確刪除順序：去識別化 reports／audit_log → 匿名化 posts／conversations／messages／reviews（目前因 NOT NULL 做不到）→ 刪個人表 → 刪 Storage 頭像 → 寫稽核 → 最後刪 auth.users。S2——守衛觸發器靜默還原／降級（回 200）與設計文件第 11 頁驗收「預期全部被拒」不一致；A02 決定改為拋錯或接受靜默。S4（已發布帖子編輯不重審）、S5（declined→closed 也能評價）、S6（被拒未關閉擋重申請）、S9（audit_log 無寫入來源）、S10（管理員可改 reports 任意欄位）、S14（conversations 新增不驗帖子已發布）列為延後決策項，不在本輪悄悄改。
- 回滾方案不完整：0001–0007 只有正向建表，沒有可執行的 down migration，只有原則文字；建議補 ROLLBACK.md（正確反向刪除順序與資料遺失風險），且已套用的檔案不可改、只能以新 migration 還原。本輪 0001–0006 的修改發生在首次正式套用前，屬未上線檔案的修正，不違反此規則。
- 本機驗證環境：PostgreSQL 16.15（本機安裝，port 5433）；stub 的 auth schema（auth.users、auth.uid()／auth.jwt() 以 session 變數模擬身份）與 storage schema（storage.buckets／objects、storage.foldername）；測試角色 tester（扮演 authenticated）、service_role（BYPASSRLS）、anon、authenticated。重建腳本見工作區 `workspace/dev/chasing/v0.2/dbtest/rebuild.sh`，測試腳本 03-rls-tests.sql、03b／03c、04-concurrency.sh、05-grant-check.sql。
- 驗證結果：T-A01-01 PASS——0001–0007 依序套用全數成功；RLS 測試 54 項全數通過（跨帳號隔離、敏感欄位、posts／conversations 狀態守衛、訊息 10 條上限、reports／reviews／claim_codes／audit_log／notifications、Storage 頭像）；授權測試 9 項全數通過（見 0007）；並行測試 S1 修復後通過。測試細節見 TEST_PLAN.md。
- current_user 與 PostgREST：PostgREST 以 authenticator 連線、每請求 SET LOCAL ROLE 為 anon／authenticated，守衛函數的 `current_user <> 'service_role'` 判斷在 API 路徑下成立；直接連資料庫或未來 SECURITY DEFINER RPC 會被守衛擋下，長期可考慮改用 `auth.jwt() ->> 'role'` 判斷。管理員流程（發布帖子、讀舉報佇列、讀 audit_log）必須走 service_role（PostgREST service_role key 或 Edge Function）；以 authenticated 身份即使 app_metadata 標 is_admin，也讀不到 pending 帖子與他人資料——這是預期行為。
- 首次離線缺口（待後續決定）：index.html 內嵌 seed events 為空（`events: []`），loadSharedEvents 讀 data/events.json 失敗時回傳 false、本機資料不動；回訪者靠快取可瀏覽，首次離線訪客會看到「没有符合条件的行程。」。修復選項：(a) 內嵌 events.json 快照作 seed；(b) sw.js 安裝時預快取 ./data/events.json；(c) 抓取失敗且本機無行程時顯示明確離線提示。

### 0007 API 授權與 chasing-dev 設定相容性（2026-12-02）

- 開發專案 chasing-dev（Free、新加坡區）：Project URL https://arzmicnoslhdjmhpfjqk.supabase.co；公開金鑰為新版 publishable key（`sb_publishable_…`），可進前端公開配置；Data API 開啟；GitHub 自動部署未連接。
- 專案設定「自動授予 API 權限：關閉」與 0001–0006 不相容：原 migration 沒有任何 GRANT，anon／authenticated 對新表零權限，RLS 再正確也會在權限層被拒（42501）。修正：新增 0007 migration 加顯式授權（schema 用量；public／storage 表 anon 僅 SELECT、authenticated／service_role 完整 CRUD；序列用量；函數執行權；另設 alter default privileges 讓未來新建物件自動授權）。本機以 anon／authenticated 角色驗證 9 項全數通過（匿名讀已發布帖子、匿名寫入被拒、登入者讀寫自己資料、授權未削弱 RLS）。
- 專案設定「自動啟用 RLS：開啟」與 migration 內的 `enable row level security` 不衝突，確認無需修改。
- 免費版 7 天閒置自動暫停仍是已知限制（見 TODO_LIST.md 開放項）：正式開放註冊前須定案保活／手動恢復／升 Pro $25／月。

### 遠端 migration 套用指引（只給指引，本輪不直接套用）

- 前置：使用者已看過本指引並確認執行；套用對象為開發專案 chasing-dev（Free、新加坡區），不是正式專案；正式專案日後另建，套用前再確認。
- 安全配置：私密憑證（service_role key、資料庫密碼）絕不在聊天裡索取、不寫進倉庫；由使用者本人在 Supabase Dashboard 操作，或以 Supabase CLI 在自己電腦登入後執行，私密金鑰只留在他自己的電腦與 Supabase 後台。
- 方法一（Dashboard SQL Editor，建議）：登入 Supabase Dashboard → 選 chasing-dev → 左側 SQL Editor → New query → 依序貼上 `supabase/migrations/` 內 0001 至 0007 的完整內容、每檔 Run 一次；順序不可亂（0007 授權必須在 0001–0006 之後）。每檔執行成功會顯示 Success；任一檔報錯即停下、不要續跑後面的檔，把錯誤訊息貼回來處理。
- 方法二（Supabase CLI）：在自己電腦安裝 Supabase CLI → `supabase link --project-ref arzmicnoslhdjmhpfjqk`（會要求輸入資料庫密碼，只在自己電腦輸入）→ `supabase db push`（只推 migrations 資料夾內的檔案）。
- 套用後驗證（Dashboard → Table Editor／SQL Editor）：14 張 public 表存在且 RLS 皆為啟用；storage.buckets 有 avatars（公開、512 KB、上限圖片格式）；以兩個測試帳號登入前端，互讀對方 follows／對話應為空；匿名訪客可讀已發布帖子、看不到待審帖子。
- 套用後才可進行的測試：T-V02-01～13（見 TEST_PLAN.md）；套用前這些測試維持 BLOCKED，不得虛報。
- 正式專案提醒：免費版最多 2 個專案；chasing-dev 僅供開發測試，正式上線前另建正式專案、重跑同一套 migration，並在正式專案重設 RLS 驗證。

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
| supabase/migrations/ | 版本化 SQL（V0.2 A01；0001–0007 已於本機 PostgreSQL 16 驗證套用＋RLS 54 項＋授權 9 項＋並行測試全數通過；遠端套用待使用者確認指引後執行，見上方「遠端 migration 套用指引」） |
| workspace/dev/chasing/check-handlers.py | 推 index.html 前的接線檢查（43 個內聯呼叫函數須全數有定義） |
