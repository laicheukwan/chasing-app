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

## 規劃中的架構（V0.2 起）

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
| user_favorites | user_id、event_id（字串），複合 PK | 收藏活動，只存 event_id 參照；快照欄位已實作（0012，11 個 snapshot_* 欄，見 A03） |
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
- 管理員設定（F-18，階段 B 已實作，2026-12-02，B07）：`is_admin()` 已設 `search_path = public`；管理員由專案擁有者在 Dashboard 或 Admin API 設定 `app_metadata.is_admin=true`（手動流程，見 REMOTE_APPLY.md）；管理員人選／多人管理員／新增管理員審批流程待使用者決定。
- 守衛模式（B07，與 S1 同模式）：每日上限守衛（posts／reports／conversations）以 advisory lock＋計數防並行繞過；「每日」以資料庫時區日（UTC，非 KST）計，為已知限制。
- Storage：頭像專用 bucket，路徑以 user_id 分資料夾（如 `avatars/{user_id}/avatar.jpg`），RLS 管控讀寫；profiles 只存路徑，不存圖片本體。
- Edge Functions：帳號刪除、領取碼產生與核銷、舉報受理、訪客資料合併、管理員審核、信用分重算等須伺服器判斷的動作。
- Realtime：只訂閱自己的對話與通知，不訂閱全站廣播。

### V02-SEC-06 已批准架構決策（2026-12-02，全部 APPROVED）

- **F-08 Edge Function 控制層**：訊息及聯絡方式存取以 Edge Function 為安全控制層，驗證 JWT、對話參與者身分及對話狀態，未滿足雙方同意條件前只回傳符合遮罩規則的內容；contact_revealed_at 由受信任的伺服器流程控制。V0.2 先封閉不安全的 API 入口（收回不必要的 messages 原始資料表直接存取權限，核對 RPC、views、Storage、Realtime 及其他入口），完整訊息 Edge Function 於 V0.3 開發，不提前擴大版本範圍。階段 A 修復中。
- **S0-L3 Audit Log 假名化方向**：優先採用假名化識別碼，避免長期保留可直接關聯使用者帳號的原始 UUID；不採用可輕易枚舉或反推的簡單雜湊，如採用 HMAC，金鑰僅允許伺服器端存取、不得提交 GitHub；Audit Log 僅具必要權限的管理或服務角色可存取。階段 B 已實作（2026-12-02，B01，migration 0009）：假名格式 `psn:v<版本>:<HMAC-SHA256(user_uuid, 金鑰) 64 位 hex>`；金鑰由呼叫方參數傳入，無預設金鑰、無 fallback，存放於 Supabase Vault 或 Edge Function Secrets（`AUDIT_HMAC_KEY`／`AUDIT_HMAC_KEY_VERSION`）；輪換以新版本號部署，舊列保留舊假名與舊版本號，不重寫；`anonymize_user` 改三參數 `(uuid, text, int)`（舊一參數版已於 0009 DROP）；`audit_log` 加 `actor_pseudonym`／`target_pseudonym` 及版本欄；回填 helper `backfill_audit_pseudonyms(key, version)`（service_role 專用、冪等）。金鑰注入方式：Edge Function 從 Secrets 讀取後傳入，缺金鑰 fail-closed（見 A02-EDGE-FUNCTION.md）。
- **F-19 獨立 invites 表**：受邀內測採用獨立 invites 資料表（支援邀請建立、有效期限、使用狀態及撤銷；邀請驗證由伺服器端執行；普通使用者不得列舉他人邀請記錄）。V0.3，未實作。
- **S0-L6 90 天保留機制**：一般安全日誌預設保留 90 天，例外另行管理（須有理由、覆核日期及解除條件）；設計自動清理或定期清理機制，清理前測試及 dry-run；90 天不適用於業務資料、備份或依法保存的記錄。階段 B 已實作（2026-12-02，B04，migration 0011）：新表 `retention_exceptions`（理由＋覆核日期＋解除條件三項必填；覆核上限為建立日＋365 天，協調員定案）＋`retention_cleanup_runs`；清理函數 `cleanup_audit_logs(dry_run 預設 true, retention_days 預設 90, as_of)`（SECURITY DEFINER；dry-run 不寫入，計數不符中止／回滾；第 90 天保留、第 91 天刪除）。
- **F-17 快照資料結構方向**：user_favorites 補快照欄位（活動識別碼、名稱、藝人、時間、場館、來源資訊中實際可取得的必要欄位＋快照建立時間），與現有 events.json、收藏功能及雲端同步相容；快照須區分於最新活動狀態，活動取消或時間變更時不得誤顯示為有效最新資訊。階段 B 已實作（2026-12-02，B05，migration 0012）：`user_favorites` 加 11 個 `snapshot_*` 欄（僅 `snapshot_taken_at`、`snapshot_status` NOT NULL；狀態 `active`／`cancelled`／`changed`／`removed`）；不變性守衛——使用者全部快照欄位拒絕寫入，service_role 狀態恆可寫、9 個內容欄位僅 NULL 時可填（`snapshot_taken_at` 例外可寫，協調員定案：回填須改寫 taken_at）；純 HH:MM 時間以 Asia/Seoul（KST）轉換。顯示規則：活動取消或時間變更時，舊快照不得誤顯示為有效最新資訊（見 DECISIONS.md F-17）。

### A01 審查與本機驗證（2026-12-02，已完成）

- 審查範圍：migrations 0001–0006（100 條陳述式，pglast 語法解析全數通過；25 個外鍵全為 `on delete restrict`；14 張 public 表全數啟用 RLS；依賴順序正確）。
- 必須修復（已修，見下）：M1——conversations 新增無 INSERT 守衛，任何登入使用者可直接寫入 `status='accepted'` 並偽造 contact_revealed_at，繞過帖主同意；修法：guard_conversation_status 加 INSERT 分支，強制 `status='pending'`、`contact_revealed_at=NULL`，觸發器改為 BEFORE INSERT OR UPDATE。M2——messages UPDATE 政策只驗參與者身份、不驗欄位，任何參與者可改他人 body、冒充 sender_id、跨會話搬移；修法：新增 protect_message_fields 觸發器，非 service_role 只能改 read_at，其餘欄位不得改動。
- S2（2026-12-02 已定案，D014）：上述守衛的靜默還原／降級已全部改為明確拋錯（RAISE EXCEPTION，通用繁體中文訊息，不暴露 SQL、資料庫結構或敏感資訊）；合法路徑（pending 新增、作者改自己帖子、只改 read_at 的標已讀、service_role）不受影響。回歸測試 R-56～R-70 共 15 項全數通過；03 測試檔斷言已同步更新（R-09／R-11／R-14／R-37 改為明確拒絕；R-45 預期改 6 筆、G-05 改 7 筆，因 C7 不再建立）。
- 並行繞過（已修）：S1——guard_message_limit 無鎖計數，兩個並行會話同時發第 10 條訊息可雙雙放行（本機實測 C3 變 11 條）；修法：計數前取 `pg_advisory_xact_lock(20261202, hashtext(conversation_id || ':' || sender_id))` 交易級建議鎖；修復後重測為 10 條，第二會話被守衛拒絕。
- 一併修復的小項：S3——補索引（conversations initiator_id／owner_id、claim_codes claimer_id、reports reporter_id、已發布帖子部分索引）；S7——user_preferences `for all` 政策含 DELETE，刪列後 handle_new_user 不會重建，改拆為 select／insert／update 三條政策；S8——avatars bucket 補 file_size_limit 512 KB＋allowed_mime_types（image/jpeg、png、webp）；S12——claim_codes.code_hash 補唯一索引。
- 已決定並實作（2026-12-02）：S0——帳號刪除定案為「刪除私人資料、匿名化保留必要歷史」（D013），migration 0008 實作 public.anonymize_user(uuid)（SECURITY DEFINER，只准 service_role 執行；函數擁有者改為 service_role，使 S2 守衛以 current_user 判斷時放行；函數內守衛以 auth.jwt()->>'role' 判斷，因 SECURITY DEFINER 內的 current_user 是函數擁有者）；0008 放寬 7 個保留表外鍵為可空（posts.author_id、conversations initiator_id／owner_id、messages.sender_id、reviews reviewer_id／reviewee_id、reports.reporter_id）並放寬 reports_has_target 約束；已刪除帳號統一顯示「已刪除的使用者」；函數不刪 auth.users（由 A02 Edge Function 以 Admin API 刪除），頭像檔案本體亦由 Edge Function 以 Storage API 刪除。資料庫層測試 T-S0-01（S0-00～S0-08）全數通過；遠端驗證 T-S0-02 待套用後執行（注意：anonymize_user 只能由 service_role JWT 呼叫，SQL Editor 無 JWT 無法直接行使，須經 A02 Edge Function 或帶 service_role 的測試呼叫）。**2026-12-02 第四批核查（見 TEST_PLAN.md T-S0-01、v0.2/round4/anonymize-audit.md）**：SECURITY DEFINER 通過（prosecdef=t、擁有者 service_role）；search_path 通過（SET search_path = public、全限定引用；redact_pii 僅用內建函數，無風險，列為觀察）；EXECUTE 通過（0007 寬授權會在函數建立時放行 anon／authenticated，但 0008 在建立後立即 REVOKE，只剩 service_role；維護注意：日後若 DROP＋CREATE 重建本函數，預設授權會再次放行，須重複 REVOKE）；重複執行被拒屬預期（S0-08，機制為刪 profiles 列後再次呼叫在存在檢查拋錯，並行另由建議鎖擋下）。核查抓出 2 個真問題並已修（0008 原檔修正，遠端未套用前屬允許範圍）：(1) 對話 UPDATE 的 `anonymized_at is null` 過濾使雙方先後刪帳號時第二方 UUID 殘留，改為不設過濾、`anonymized_at` 以 coalesce 保留首次時間；(2) 帖子 venue／meet_where／meet_time 未經 redact_pii（實測殘留手機號），三欄同以 redact_pii 處理。修正後重驗 87 項全過，無回歸。設計限制（已於 2026-12-02 批准為 S0-L1～S0-L6，見 DECISIONS.md；以下為批准前的現況描述，實作狀態見各決策條目）：對方自由文字可能提及被刪帳號（函數刻意不改寫，須人工覆核）、散文式 PII 僅 best-effort、audit_log.target_id 現況保留 UUID（已批准改為假名化識別碼，見 S0-L3）、頭像檔案本體依賴 A02 Edge Function（失敗成孤兒檔案）、Auth 刪除兩步流程失敗殘留、保留歷史無自動到期刪除（S0-L6 已批准一般安全日誌保留 90 天）。S2——見上一條（D014）。S4（已發布帖子編輯不重審）、S5（declined→closed 也能評價）、S6（被拒未關閉擋重申請）、S9（audit_log 無寫入來源）、S10（管理員可改 reports 任意欄位）、S14（conversations 新增不驗帖子已發布）列為延後決策項，不在本輪悄悄改。**2026-12-02 階段 B 更新**：`anonymize_user` 已於 0009 改為三參數 `(uuid, text, int)`（舊一參數版已 DROP；金鑰由呼叫方參數傳入，見 S0-L3）；刪除流程改為六步狀態機（B02＋B03，migration 0010＋delete-account Edge Function：重新驗證 10 分鐘→撤銷工作階段→匿名化→刪 Auth→刪頭像→以假名確認；`account_deletion_jobs` 記錄階段狀態，頭像失敗轉 `avatar_pending_manual`，可重試或由管理員手動清理）；`audit_log.target_id` 已改為假名化識別碼；保留歷史已有自動到期刪除（S0-L6，見上）；S5 已修復（F-09：`conversations.was_accepted`＋reviews INSERT 政策，見 DECISIONS.md F-09）。
- 回滾方案：ROLLBACK.md 已新增（2026-12-02，倉庫根目錄），含執行前核對與備份（Free 無自動備份／PITR，以 pg_dump 備份）、執行順序、停止條件、部分成功恢復流程（注意：32 條 CREATE POLICY 與觸發器無 IF NOT EXISTS，整檔重跑會報 42710，只能前向修復）、不可逆操作表、前端／DB 版本對照、恢復後驗證。仍無可執行 down migration，以前向修復 migration 為原則；已套用的檔案不可改、只能以新 migration 還原。本輪 0001／0003／0005 的修改發生在首次正式套用前（遠端一個 migration 都還沒套用），屬未上線檔案的修正，不違反此規則。
- 本機驗證環境：PostgreSQL 16.15（本機安裝，port 5433）；stub 的 auth schema（auth.users、auth.uid()／auth.jwt() 以 session 變數模擬身份）與 storage schema（storage.buckets／objects、storage.foldername）；測試角色 tester（扮演 authenticated）、service_role（BYPASSRLS）、anon、authenticated。重建腳本見工作區 `workspace/dev/chasing/v0.2/dbtest/rebuild.sh`，測試腳本 03-rls-tests.sql、03b／03c、04-concurrency.sh、05-grant-check.sql、06-s0-tests.sql、07-s2-tests.sql。
- stub 限制（須誠實記錄）：真實 JWT 簽發與驗證、GoTrue 註冊／驗證／重設流程、Realtime 訂閱、Storage 檔案本體上傳與 512 KB／格式限制的伺服器端執行、service_role key 的實際權限邊界、Supabase Dashboard 的備份與恢復操作，stub 無法覆蓋，留待遠端套用後以真實 Auth／Data API／Storage 驗證。並行工作線的本機環境有差異：各子環境的 PostgreSQL 須各自安裝或重建（有工作線起初找不到 postgres，以快取 .deb 安裝；有工作線自建叢集改走 port 5434，因 5433 被另一工作線佔用）；全新叢集首次跑 rebuild.sh 須先預建 tester／service_role 角色。**2026-12-02 第五批更正：本機 PostgreSQL 16 server 已隨 VM 部署更換消失（/usr/lib/postgresql、/var/lib/postgresql 不存在），rebuild.sh 目前跑不起來；psql／pg_dump 16.15 客戶端已用 apt 裝好（`apt-get update -o Acquire::Languages=none && apt-get install -y --no-install-recommends postgresql-client-16`，VM 更換後重裝約需 10 分鐘，因 apt 出口頻寬很慢），但那只是客戶端——要重跑本地測試須另裝 server（或 Docker）。**
- 驗證結果：T-A01-01 PASS——0001–0008 依序套用全數成功；RLS 測試 54 項全數通過（跨帳號隔離、敏感欄位、posts／conversations 狀態守衛、訊息 10 條上限、reports／reviews／claim_codes／audit_log／notifications、Storage 頭像）；授權測試 9 項全數通過（見 0007）；並行測試 S1 修復後通過；S0 測試 9 項、S2 回歸 15 項全數通過。測試細節見 TEST_PLAN.md。
- 首次離線缺口（已處理，D015）：採 B＋C——重用現有 Service Worker（CACHE_NAME 升為 chasing-v3；私人請求顯式排除：路徑／查詢字串含 supabase／auth／token／password／session／private、/api/ 開頭、帶 Authorization 標頭、或非 GET，一律不攔截、不快取；events.json 維持 network-first＋快取 fallback）＋index.html 離線提示橫條（顯示快取時間、超過 1 小時加註「数据可能过期」、無快取顯示合理空狀態、恢復網路／回到前景時重新抓取）。本機測試 T-OFF-01～07 全數通過。**2026-12-02 第四批已補真實 SW 驗證**：localhost＋無頭 Chrome，R1–R7 全過（SW 註冊成功、events.json 被快取、離線重載 148 張卡、橫條與過期提醒、恢復連線重抓、回到前景重抓、0 pageerror）。**首訪競態（已查明、如實記錄）**：index.html 在 window load 才註冊 SW，首訪抓 events.json 發生在 SW 接管前，故首訪快照裡它不在 chasing-v3 內，線上重載一次後才寫入；首訪離線的 148 張卡由 localStorage（chasing-db）兜底，功能上沒有缺口。是否把 SW 註冊提早屬於前端改動，本輪不做。限制：從未訪問過網站的使用者首次離線仍只能看到空狀態（明確不承諾修復，不採 HTML 內嵌快照）；真實瀏覽器內的 SW 註冊與快取仍待部署到 HTTPS 環境後真機再驗一次；登出隔離驗證待 A02 後的 T-V02-09。

### 0007 API 授權與 chasing-dev 設定相容性（2026-12-02）

- 開發專案 chasing-dev（Free、新加坡區）：Project URL https://arzmicnoslhdjmhpfjqk.supabase.co；公開金鑰為新版 publishable key（`sb_publishable_…`），可進前端公開配置；Data API 開啟；GitHub 自動部署未連接。
- 專案設定「自動授予 API 權限：關閉」與 0001–0006 不相容：原 migration 沒有任何 GRANT，anon／authenticated 對新表零權限，RLS 再正確也會在權限層被拒（42501）。修正：新增 0007 migration 加顯式授權（schema 用量；public／storage 表 anon 僅 SELECT、authenticated／service_role 完整 CRUD；序列用量；函數執行權；另設 alter default privileges 讓未來新建物件自動授權）。本機以 anon／authenticated 角色驗證 9 項全數通過（匿名讀已發布帖子、匿名寫入被拒、登入者讀寫自己資料、授權未削弱 RLS）。
- 專案設定「自動啟用 RLS：開啟」與 migration 內的 `enable row level security` 不衝突，確認無需修改。
- 免費版 7 天閒置自動暫停仍是已知限制（見 TODO_LIST.md 開放項）：正式開放註冊前須定案保活／手動恢復／升 Pro $25／月。

### 遠端 migration 套用指引（只給指引，本輪不直接套用；狀態：READY FOR REMOTE，待使用者明確批准）

- 前置：使用者已看過本指引並確認執行；套用對象為開發專案 chasing-dev（Free、新加坡區），不是正式專案；正式專案日後另建，套用前再確認。
- 安全配置：私密憑證（service_role key、資料庫密碼）絕不在聊天裡索取、不寫進倉庫；由使用者本人在 Supabase Dashboard 操作，或以 Supabase CLI 在自己電腦登入後執行，私密金鑰只留在他自己的電腦與 Supabase 後台。
- 預檢結果（2026-12-02，第四批更新）：git ls-remote 核實分支 head 8661487、main c8bc2b1；遠端專案可達（/auth/v1/health 200，GoTrue v2.199.0；publishable key 有效）；14 張預期表經 Data API 逐一查詢全回 404 PGRST205，Storage bucket 列表回空陣列；唯讀管理端查詢包（Q1–Q6）已備妥（supabase/REMOTE_APPLY.md 第 6 節），待使用者在 Dashboard SQL Editor 執行後回報——公開探針不能單獨證實空庫；本機 stub PostgreSQL 16 已依序套用 0001–0008 全數成功（第四批重驗 87 項全過）；備份還原演練成功（pg_dump 94,330 位元組，還原庫與來源庫一致）；Mac 版 CLI 指引見 supabase/REMOTE_APPLY.md。使用者 Mac 的 Supabase CLI v3.5.0 已安裝並登入，dry-run 從 link 開始。待套用 migration：0001–0008 共 8 檔（0007 授權須在 0001–0006 之後；0008 須最後，因它依賴 0001–0006 的表與 0007 的授權模型）。**2026-12-02 第五批更正與補充**：6543 是 Transaction 模式 pooler、不是 Session pooler（Session 是同主機 5432）；migration／pg_dump 應走直連 5432（Free IPv6-only）或 Session pooler 5432，不要走 6543。先前「雲端 TCP 連通 OK、pooler TLS Verify 0」是出口代理攔截造成的假象，已更正（真實 TLS 經 CONNECT 隧道驗證有效，TLS 1.3、SAN 相符、Supabase 私有 CA，sslmode=require）。Mac 的 link 因資料庫密碼驗證失敗而卡住（頭號嫌疑：密碼特殊字元未編碼；詳見 REMOTE_APPLY.md 第 3 步補充）；雲端 VM 出口政策擋下直連 Postgres TCP，且雲端無合規密碼輸入途徑，備份與 dry-run 須在 Mac 上執行；密碼交接方式待使用者決定後由主對話執行。**2026-12-02 06:29 主對話實測（決定性）**：雲端出口網路攔截 Postgres 連線（直連 5432 與 pooler 6543 的 SSL 交涉都收到非 TLS 回應，pg_dump 報 `received invalid response to SSL negotiation`，openssl 報 `wrong version number`；HTTPS 443 正常，api.supabase.com 回 401）；雲端 CLI 未登入，`link` 在問密碼前報 `Access token not provided`；第二組密碼從未到達驗證階段，不能說它對或錯；雲端無法執行遠端備份與真正 dry-run，唯一可行執行環境仍是使用者 Mac。2026-12-02 18:04 用戶已重設資料庫密碼，先前兩組密碼均已失效；請以重設後的新密碼重試。禁止繞過攔截（隧道、降級 TLS 皆不准）。
- 0008 套用注意：函數 anonymize_user 的擁有者須為 service_role（migration 內有 ALTER FUNCTION ... OWNER TO service_role；以 postgres 身份執行 SQL Editor／CLI 時生效）；函數執行權已在檔內收回（REVOKE FROM public／anon／authenticated，只 GRANT 給 service_role），0007 的 alter default privileges 不會重新放行（REVOKE 在 CREATE 之後）。遠端驗證 T-S0-02 須經 A02 Edge Function 或帶 service_role 的測試呼叫（SQL Editor 無 JWT，無法直接行使）。
- 方法一（建議，Supabase CLI）：在自己電腦安裝 Supabase CLI → `supabase link --project-ref arzmicnoslhdjmhpfjqk`（會要求輸入資料庫密碼，只在自己電腦輸入）→ `supabase db push --remote --dry-run` 先預檢 → 確認後 `supabase db push --remote`（只推 migrations 資料夾內的檔案）。詳細步驟見 `supabase/REMOTE_APPLY.md`。
- 方法二（備選，Dashboard SQL Editor）：登入 Supabase Dashboard → 選 chasing-dev → 左側 SQL Editor → New query → 依序貼上 `supabase/migrations/` 內 0001 至 0008 的完整內容、每檔 Run 一次；順序不可亂（0007 授權必須在 0001–0006 之後，0008 最後）。每檔執行成功會顯示 Success；任一檔報錯即停下、不要續跑後面的檔，把錯誤訊息貼回來處理。注意：用此方法執行時 CLI 的 migration 歷史表不會寫入。套用前先用 pg_dump 備份（Free 無自動備份，見 ROLLBACK.md）。
- 套用後驗證（Dashboard → Table Editor／SQL Editor）：18 張 public 表存在且 RLS 皆為啟用；storage.buckets 有 avatars（公開、512 KB、上限圖片格式）；以兩個測試帳號登入前端，互讀對方 follows／對話應為空；匿名訪客可讀已發布帖子、看不到待審帖子；核對函數清單（40 個，SECURITY DEFINER 16 個，見 TEST_PLAN.md T-REV-22）與觸發器清單皆存在。
- 套用後才可進行的測試：T-V02-01～13、T-S0-02（見 TEST_PLAN.md）；套用前這些測試維持 BLOCKED，不得因 migration 套用成功而將未執行測試標記為 PASS。
- 正式專案提醒：免費版最多 2 個專案；chasing-dev 僅供開發測試，正式上線前另建正式專案、重跑同一套 migration，並在正式專案重設 RLS 驗證。

### 合併策略（分支合回 main 時，保護 main 自動採集的最新活動資料）

- main 的 data/events.json、data/state.json、data/curated-events.json 由每小時自動抓取工作流程更新，分支的 data 檔是舊的，合併時絕不以分支的舊 data 檔覆蓋 main 的新資料。
- 合併前先 rebase 到最新 main；合併時以 main 的三個 data 檔為準，只合併分支的程式碼（index.html、sw.js）、migration、文件變更。
- 合併前核對 main 的最新 events.json 條數與 updatedAt，合併後確認行程數未倒退。

### SMTP：Resend Free（D016，2026-12-02 已評估，未驗證寄達）

- 免費額度（Resend 官方，2026-12-02 查證）：每月 3,000 封、每日上限 100 封（UTC 日曆日）；最多 3 個驗證網域；超額回 429，只停發、不扣費；退信率須 ＜4%、垃圾率 ＜0.08%。
- 網域要求：必須自有網域驗證才能寄給任意收件人（Resend 不提供寄件網域）；未驗證前只能用 onboarding@resend.dev 寄給 Resend 帳號本人。DNS：DKIM TXT、SPF TXT（send.<網域>）、MX、DMARC 須自行加。
- Supabase 填法：Dashboard → Authentication → Email → SMTP Settings，Host smtp.resend.com、Port 465、Username resend、Password 為僅 Sending access 權限的 Resend API key（re_…）；寄件人為已驗證網域上的地址（階段一測試期間暫用 onboarding@resend.dev）。
- 階段劃分：階段一先用 onboarding 地址只寄本人，證明 SMTP 通路；階段二等網域確定後再驗證網域、切換正式寄件地址。未完成真實郵件驗證前，A05 及 T-V02-13 維持 BLOCKED；階段一通過 ≠ A05 驗收通過。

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
- 帳號刪除：再次輸入密碼驗證身份、明列將刪除的資料清單、輸入確認字樣後由 Edge Function 執行；個人資料直接刪除，已公開帖子與評價匿名化為「已刪除的使用者」，舉報與稽核紀錄去識別化保留（D013，migration 0008＋階段 B 的 0010 六步刪除狀態機：重新驗證 10 分鐘→撤銷工作階段→匿名化→刪 Auth→刪頭像→以假名確認，見 A02-EDGE-FUNCTION.md）。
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
| supabase/migrations/ | 版本化 SQL（V0.2 A01；0001–0008 已於本機 PostgreSQL 16 驗證套用＋RLS 54 項＋授權 9 項＋S0 9 項＋S2 15 項＋並行測試全數通過；遠端套用待使用者批准，見上方「遠端 migration 套用指引」） |
| ROLLBACK.md | 回滾及恢復機制（備份、執行順序、停止條件、部分成功恢復、不可逆風險、版本相容性、恢復後驗證；2026-12-02 新增） |
| sw.js | Service Worker（CACHE_NAME chasing-v3；events.json network-first＋快取 fallback；私人請求顯式排除；D015） |
| workspace/dev/chasing/check-handlers.py | 推 index.html 前的接線檢查（43 個內聯呼叫函數須全數有定義） |

## DATA-02 隔離候選設計（2026-12-05，未接入）

scripts/data02/採不可變完整generation+CURRENT指標、持久化預算ledger、PENDING冪等Mock發布及provenance sidecar；只在離線暫存store驗證，不取代正式平面events/state。設計及接入前關卡見 docs/research/2026-12-05/DATA-02-design.md。D11與既有UI資料契約不變。


## DATA-02-R01 與 DATA-03 研究交接

DATA-03 設計候選與接入依賴見 docs/research/2026-12-05/DATA-03-integration-plan.md。多 runner 發布需由接收端或持唯一寫入憑證的受控 publisher 檢查代次，單靠 Git 父 SHA 無法驗證租約。D11 仍凍結。


## D99 與 DATA-02-R02／DATA-03 驗收

DATA-03 隔離 publisher 以 Git 原子提交作為可見發布點，受控端序列化租約輪替與發布。私有歷史仍由本機 generation 保存。正式保護依賴與驗證見 docs/research/2026-12-05/DATA-02-R02-DATA-03-offline.md。
