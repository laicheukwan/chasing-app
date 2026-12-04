# ROLLBACK.md — 遠端 migration 回滾方案（chasing-dev）

> 適用範圍：分支 `v0.2-accounts-sync` 的 `supabase/migrations/` 0001–0014 首次套用至遠端 Supabase 開發專案 chasing-dev（Free、新加坡區，project ref `arzmicnoslhdjmhpfjqk`）之前與之後的回滾。**D-7／M-02 未定**：0013／0014 是否與 0001–0012 同批首次遠端套用，留待部署決策（dry-run 預期檔數同批為 14、另批為 12）。
>
> 最高原則：
>
> 1. **優先使用安全的前向修復 migration**（新增一個 migration 修正問題），而不是把已套用的 migration 刪掉重來。
> 2. **禁止擅自重置（reset）遠端資料庫，禁止刪除使用者資料。** 任何涉及刪資料的操作，必須先經使用者明確確認。
> 3. **已套用的 migration 檔案不可修改。** 出錯只能以新 migration 修正；未正式套用前的檔案修正不在此限（本輪 0001–0006 在首次正式套用前的修正即屬此類）。
> 4. 回滾前必須先有備份；沒有備份就不要動手。
> 5. **預檢基準鎖定（2026-12-03，V02-SEC-07，P07-10）**：本文件鎖定於分支 `v0.2-accounts-sync` HEAD `cfa4b438`、migration 0001–0012（物件預期值見第 0／5.1 節）。**更新（2026-12-03，V02-SEC-08）**：新增 migration 0013 後，舊基準（`cfa4b438`／0001–0012）**已失效**，不得依舊版指引執行任何步驟；新基準須待 V02-SEC-08 推送後重新鎖定（以推送後 HEAD 為準、migration 0001–0013），重新鎖定前，Mac 端不得執行 link／備份／dry-run／套用。**更新（2026-12-04，V02-SEC-09）**：新增 migration 0014 後，V02-SEC-08 推送後鎖定的基準（HEAD `0b92fa7a`、migration 0001–0013）**已失效**，不得依舊版指引執行任何步驟；新基準須待 V02-SEC-09 推送後重新鎖定（以推送後 HEAD 為準、migration 0001–0014、物件預期值見第 0／5.1／5.1a 節，具體推送後 HEAD 見 `SEC-09-完成報告.md`），重新鎖定前，Mac 端不得執行 link／備份／dry-run／套用。若政策定案須修改任何 migration 檔案，預檢基準即失效：須待新版 migration 在本機完成完整回歸驗收後，由協調員重新核對 SHA、重算物件預期值並更新本文件與 supabase/REMOTE_APPLY.md，重新鎖定基準並註明新 HEAD，方可執行 link／備份／dry-run／套用；基準鎖定前，Mac 端不得依舊版指引執行任何步驟；以舊版 migration 為準的備份與 dry-run 輸出一律作廢重做。僅改文件文字（不改 migration 內容）不觸發本規則。

## 0. 本輪 migration 內容速查

| 檔案 | 內容 | 物件數 |
| --- | --- | --- |
| 0001 `init_profiles_preferences` | `profiles`、`user_preferences`（2 張表，含 `handle_new_user` 觸發器函數與 `on_auth_user_created` 觸發器） | 2 表 |
| 0002 `user_collections` | `user_follows`、`user_favorites`、`user_events`、`user_fanclubs` | 4 表 |
| 0003 `posts_conversations` | `posts`、`conversations`、`messages`＋狀態守衛／訊息上限觸發器 | 3 表 |
| 0004 `claims_reviews_reports` | `claim_codes`、`reviews`、`reports` | 3 表 |
| 0005 `notifications_audit` | `notifications`、`audit_log` | 2 表 |
| 0006 `storage_avatars` | Storage bucket `avatars`（公開 bucket、檔案大小與 MIME 限制）＋ `storage.objects` 上 4 條政策 | 1 bucket |
| 0007 `api_grants` | 顯式授權（因專案「自動授予 API 權限」已關閉）：schema 用量、public／storage 表權限、序列用量、函數執行權、`alter default privileges` | 授權 |
| 0008 `account_deletion` | S0 帳號刪除匿名化：public.anonymize_user＋redact_pii＋mask_contact_on_write（SECURITY DEFINER，只准 service_role）；7 個保留表外鍵欄位改可空、7 個保留表加 anonymized_at 標記欄；放寬 reports_has_target 約束 | 3 函數 |
| 0009 `audit_pseudonym` | S0-L3 假名化（B01）：`audit_log` 加 `actor_pseudonym`／`target_pseudonym` 及版本欄 4 個；新表 `audit_hmac_key_registry`；`anonymize_user` 改三參數 `(uuid, text, int)`（舊一參數版於本檔 DROP）；新函數 `audit_pseudonym`／`backfill_audit_pseudonyms`／`check_audit_hmac_key`／`guard_audit_log_no_contact`＋觸發器 `trg_audit_log_no_contact` | 1 表＋4 函數＋1 觸發器 |
| 0010 `account_deletion_jobs` | S0-L4／S0-L5 刪除狀態機（B02＋B03）：新表 `account_deletion_jobs`；新 RPC `start_deletion_job`／`advance_deletion_job`／`mark_avatar_manual_cleaned`＋helpers `is_user_deletion_in_progress`／`avatar_paths_for_user`／`list_orphan_avatar_prefixes`／`validate_avatar_path`／`guard_deletion_in_progress`；13 張表加刪除進行中守衛觸發器 | 1 表＋8 函數＋13 觸發器 |
| 0011 `log_retention` | S0-L6 90 天保留（B04）：新表 `retention_exceptions`／`retention_cleanup_runs`；清理函數 `cleanup_audit_logs`（dry-run 預設 true）＋例外守衛／稽核函數 5 個；例外三項必填、覆核上限 365 天、`created_at` 鎖定 | 2 表＋6 函數 |
| 0012 `favorite_snapshots` | F-17 快照欄位（B05）：`user_favorites` 加 11 個 `snapshot_*` 欄；新函數 `protect_favorite_snapshot`／`force_favorite_snapshot_defaults`／`backfill_favorite_snapshots`＋快照守衛／預設觸發器 | 11 欄＋3 函數＋2 觸發器 |
| 0013 `pair_limit_reviews_pause` | 情境化 F-14-PAIR 守衛＋F-09 評價寫入暫停（V02-SEC-08）：`posts` 加 `event_id`（text，可空，無 FK）；`conversations` 加 `context_key`（text，觸發器寫入後收緊 NOT NULL）、生成列 `party_lo`／`party_hi`；新函數 `guard_conversation_context_daily_limit`（SECURITY DEFINER）／`guard_post_event_link`（普通函數）＋觸發器 2 個＋索引 2 個（`idx_conversations_context_pair_created`、`uq_conversations_context_open` 部分唯一索引）；一句 `REVOKE INSERT ON public.reviews FROM authenticated`（RLS 政策保留，不刪歷史評價） | 2 欄＋3 欄＋2 函數＋2 觸發器＋2 索引 |
| 0014 `sec09_service_role_context_snapshot_timezone` | service_role 統一判斷＋standalone 上限＋活動重新關聯版本化＋快照時間解析＋UTC 日邊界顯式錨定（V02-SEC-09，SHA `8d4ca54d…`，1417 行）：新表 `event_context_aliases`、`venue_timezones`（31 列種子）；新函數 `is_service_role`（普通）、`resolve_event_canonical`、`context_keys_for_canonical`、`guard_event_context_aliases`、`relink_post_event`（SECURITY DEFINER）、`parse_snapshot_time`、`backfill_favorite_snapshots_v2`（SECURITY DEFINER）、`mark_legacy_snapshot_times`（SECURITY DEFINER）＋同名覆寫函數 9 個；新觸發器 `trg_event_context_aliases_guard`＋索引 5 個（含 2 個 PK 隱含索引）；新政策 `venue_timezones_select_all`；新欄位 `audit_log.actor_role`／`detail`、`conversations.created_by_role`（NOT NULL DEFAULT 'authenticated'）、`user_favorites.snapshot_timezone`／`snapshot_time_precision`；新唯讀視圖 `v_context_key_audit`（僅 service_role 可讀）；`mark_legacy_snapshot_times()` 於檔尾呼叫一次（只標示、不改數值） | 2 表＋8 函數＋1 觸發器＋5 索引＋1 政策＋1 視圖＋5 欄 |

合計：**20 張 public 表、50 個函數（51 次 CREATE OR REPLACE 定義，`anonymize_user` 於 0008 與 0009 各定義一次，實為同一函數）、63 個 distinct 觸發器（information_schema 92 個 event 列；另 1 個 on_auth_user_created 在 auth.users）、31 條 public 政策＋4 條 storage 政策、56 個索引、29 個外鍵（0008 放寬其中 7 個保留表外鍵欄位為可空，on delete restrict 不變）**。全部 20 張表皆啟用 RLS。（2026-12-04 V02-SEC-09 完整重建後重計，PostgreSQL 17.12，隔離庫 chasing_sec09，見 TEST_PLAN.md T-REV-03／T-REV-22 SEC-09 更新與 ROLLBACK.md §5.1a；0001–0004 含階段 B 就地修：F-09 `conversations.was_accepted`、F-10 `guard_avatar_path`、F-14 每日上限守衛、F-18 `is_admin` search_path、F-23／B06 遮罩與 created_at 守衛。）本輪 migration 只有新建物件與授權，**沒有任何 `DROP`、`DELETE`、`TRUNCATE`——惟一例外是 0009 DROP 舊一參數版 `anonymize_user(uuid)`（函數簽名變更，非資料刪除；見第 7 節）**；首次套用本身不刪除既有資料。**0013 回填註解**：0013 首次套用時庫尚無對話列，可直接收緊 `context_key NOT NULL`；若日後套用在已有對話列的庫上，須先回填（以 service_role 按當下 `posts.event_id` 派生舊列的 `context_key`，未連結者回填 `'standalone:' || post_id`）再收緊，否則 NOT NULL 會失敗（見 supabase/REMOTE_APPLY.md §8.3）。**0014 回填註解**：0014 首次套用時庫尚無收藏列，回填 v2 預期為 no-op；若日後套用在已有收藏的庫上，須以 service_role 手動執行 `backfill_favorite_snapshots_v2`（傳入合併後的 `data/events.json` 的 events 陣列，見 supabase/REMOTE_APPLY.md §8.4）；`mark_legacy_snapshot_times()` 於 0014 文末自動呼叫一次，只標示、不改數值。

## 1. 遠端 migration 執行前的核對及備份

### 1.1 執行前核對清單（每項打勾後才可開始）

- [ ] 確認目標專案是 **chasing-dev**（project ref `arzmicnoslhdjmhpfjqk`，URL https://arzmicnoslhdjmhpfjqk.supabase.co），不是正式專案。Dashboard 左上角專案名稱與 ref 須一致。
- [ ] 確認本地分支是 `v0.2-accounts-sync`，`supabase/migrations/` 內只有 0001–0014 十四個檔案，檔名與順序與下表一致；不要混入其他分支或本機測試用的 SQL。
- [ ] 確認遠端資料庫目前狀態：用 publishable key 唯讀探測 `GET /rest/v1/profiles?select=user_id&limit=1`，預期為 `404 {"code":"PGRST205","message":"Could not find the table 'public.profiles' in the schema cache"}`（表不存在，migration 尚未套用）。若回 200 且有資料，表示 migration 已套用過，**立即停下**，不要重跑，改走第 4 節。**注意：單表 404 不能單獨證實空庫，另須執行唯讀管理端查詢 Q1–Q6（見 supabase/REMOTE_APPLY.md 第 6 節），在 Dashboard SQL Editor 執行後回報。**
- [ ] 確認 Auth 健康：`GET /auth/v1/health`（須帶 `apikey` 標頭）預期為 `200 {"version":"v2.199.0","name":"GoTrue",...}`。
- [ ] 確認目前遠端有無真實使用者資料：Dashboard → Authentication → Users 使用者數；Table Editor 檢查 public schema 是否已有非系統表。若已有真實使用者資料，**先停下並回報**，不要直接套用或回滾。
- [ ] 備份已完成（見 1.2），備份檔已離開 Supabase 平台（存在本機或使用者自己的儲存位置），並記錄備份檔名與時間。

### 1.2 免費方案可用的備份與恢復方法

**先說限制（已核實，2026-12-02）：Supabase Free 沒有自動備份、沒有每日備份、沒有 point-in-time recovery（PITR）。** 每日備份是 Pro（$25／月，保留 7 天）起才有；PITR 是 Pro 以上的付費附加功能。Free 專案唯一的備份就是自己手動匯出的 dump；刪除專案會連同其備份一併刪除。因此每次 migration 前都必須手動備份。

- **保留期限（S0-L6，2026-12-02 已批准）**：一般安全日誌保留 90 天；備份不受 90 天期限影響——備份保留依既有規則（見本節），不因 90 天期限刪除。

#### 方法 A：`pg_dump` 經直連／連接池（建議，免裝 Docker）

**本方法須在使用者自己的 Mac 上執行。**雲端 VM 的 Postgres 連線被出口網路攔截（直連 5432 與 pooler 6543 皆收到非 TLS 回應，pg_dump 報 `received invalid response to SSL negotiation`），雲端無法備份；禁止繞過攔截（隧道、降級 TLS 皆不准）。

連線字串在 Dashboard → Project Settings → Database → Connection string 取得，**密碼只在使用者自己的電腦輸入，不要貼到聊天或 GitHub**：

```bash
# 直連（須支援 IPv6 的網路；chasing-dev 資料庫主機為 db.arzmicnoslhdjmhpfjqk.supabase.co，port 5432）
# 執行時 pg_dump 會互動提示輸入密碼（畫面不顯示字元），絕對不要把密碼寫進指令（見下方）
pg_dump "postgresql://postgres@db.arzmicnoslhdjmhpfjqk.supabase.co:5432/postgres?sslmode=verify-full&sslrootcert=<專案 CA 憑證路徑>" \
  -F c -f chasing-dev-YYYYMMDD-HHMM-before-migration.dump

# 若直連不通（例如網路無 IPv6），改用 Session 模式 pooler（port 5432，用戶須為 postgres.<project-ref>）
pg_dump "postgresql://postgres.arzmicnoslhdjmhpfjqk@aws-0-ap-southeast-1.pooler.supabase.com:5432/postgres?sslmode=verify-full&sslrootcert=<專案 CA 憑證路徑>" \
  -F c -f chasing-dev-YYYYMMDD-HHMM-before-migration.dump
```

- `-F c` 為自訂格式，恢復用 `pg_restore -d`；或用 `-F p` 出純 SQL，恢復用 `psql -f`。
- ⚠️ **絕對不要把密碼寫進指令**：不要寫進連線字串（進 shell 歷史與處理程序清單）、不要寫進 `-p`、不要用 `PGPASSWORD=<密碼> pg_dump …` inline 寫法（同樣進歷史）。一律讓 `pg_dump` 互動提示輸入；若指令須在腳本裡自動帶密碼，先以互動方式讀入再用後即清：
  ```bash
  read -s PGPASSWORD
  export PGPASSWORD
  pg_dump "postgresql://postgres@db.arzmicnoslhdjmhpfjqk.supabase.co:5432/postgres?sslmode=verify-full&sslrootcert=<專案 CA 憑證路徑>" \
    -F c -f chasing-dev-YYYYMMDD-HHMM-before-migration.dump
  unset PGPASSWORD
  ```
  （`read -s` 輸入時不回顯；用完立刻 `unset PGPASSWORD`，不要留在環境變數裡。）
- ⚠️ 密碼含 `@ : / ? # % &` 等特殊字元時，寫進連線字串前須先做 URL 百分比編碼，否則會報密碼錯誤（看起來像密碼錯、實際密碼是對的）；**本指引的寫法根本不把密碼寫進字串**，上面這條只在你自行改用字串寫法時才適用。
- TLS：**原生連線一律 `sslmode=verify-full`，不得降為 `sslmode=require`**。`sslmode=require` 只加密、不驗證伺服器憑證，不防中間人，本指引不接受。完整驗證須從 Dashboard 下載專案 CA 憑證（Project Settings → Database → SSL Configuration → Download certificate），再用 `?sslmode=verify-full&sslrootcert=<憑證路徑>`。**Mac 探針須先確認該 CA 下載入口仍存在**：若 Dashboard 上找不到下載入口，先停下回報，不得自行改用 `require`。CLI 路徑（方法 B）的 TLS 由 CLI 自行處理，不經此處的連線字串。
- ⚠️ **不要走 port 6543**：6543 是 Transaction 模式 pooler，不支援 prepared statements 與 session 狀態，migration／pg_dump 不要用它。Session 模式 pooler 是同主機的 5432（見上）。
- ⚠️ **pg_dump 版本要求**：遠端是 PostgreSQL 17.12，pg_dump 須至少是 17（17.x 或更新；16.x 備份 17 會被拒，報 `aborting because of server version mismatch`）。Mac 上先跑 `pg_dump --version` 確認；若是 16.x，須另行取得 PostgreSQL 17 客戶端（使用者 Mac 已有自行編譯的 17.12 原生客戶端；**不得將 Homebrew 或 Docker 作為必須的前置條件**）。雲端 VM 目前只有 pg_dump 16.15，這是雲端備份的第二重阻斷（第一重是出口網路攔截）。
- 備份後立即驗證：`pg_restore -l <備份檔> | head` 能列出內容，且檔案大小不為 0；只備份不驗證等於沒備份。**此法只適用 `-F c` 自訂格式備份**；CLI 產生的純 SQL 檔（方法 B）不能用 `pg_restore -l`，改用 grep／head＋`psql -f` 試還原到本機空庫（見 REMOTE_APPLY.md 第 4.2 節第 4 步；三檔 roles → schema → data 順序還原＋政策計數；若本機無伺服器，試還原為 BLOCKED，須註明「試還原 BLOCKED，備份未經還原驗證」，不得寫成「試還原通過」）。**每個備份檔都要做 SHA-256 校驗**：`shasum -a 256 <備份檔>`，第二份拷貝產生後以同一份校驗值比對一次，還原前再驗一次；校驗值連同檔案清單交給助理留檔。
- 恢復（只在需要時執行，且須使用者確認）：`pg_restore -d "postgresql://..." -c <備份檔>`（`-c` 會先清掉現有物件再恢復，等於整庫還原）。⚠️ 原生 `pg_dump` 備的是整庫，含 `auth`／`storage` 等平台 schema；整庫還原（`-c`）會動到這些平台 schema，只能在情況 E 且使用者明確確認時執行，還原後以第 5 節核對 public 物件，平台 schema 的權限／角色報錯須逐條核對、不可直接忽略。能以前向修復解決的，絕對不要走整庫還原。

#### 方法 B：Supabase CLI dump（須先完成 CLI 登入／link，見 `supabase/REMOTE_APPLY.md`；待探針裁定，暫不列為首選）

> CLI 路徑待探針裁定前，**方法 A 的原生 pg_dump 為目前首選**。若探針證明 CLI 在你的 Mac 上走得通，兩者擇一即可。**順序：先完成 link，再跑探針**（`db dump --remote` 須靠 link 記錄才知道目標專案；link 卡住時先診斷密碼問題，探針結果才有意義；原生 pg_dump 不須 link，可在 link 卡住時獨立執行）。

**本方法同樣須在使用者自己的 Mac 上執行**（Mac 的 CLI 已登入、直連 Postgres 正常；雲端 CLI 未登入，`link` 會先報 `Access token not provided`，且 CLI 的 db 指令仍需走被攔截的 Postgres 連線）。

```bash
# 建議寫法（與 REMOTE_APPLY.md 第 4.1 節一致；三檔：角色／結構／資料）
supabase db dump --remote -f chasing-dev-YYYYMMDD-HHMM-roles.sql --role-only
supabase db dump --remote -f chasing-dev-YYYYMMDD-HHMM-schema.sql
supabase db dump --remote -f chasing-dev-YYYYMMDD-HHMM-data.sql --data-only --use-copy

# 備選：以連線字串指定資料庫（--remote=<url> 方式；舊寫法 --db-url 在 CLI v3 已棄用、v4 移除）
# 連線字串不要寫進指令：先以互動方式讀入再用後即清（同方法 A 的 read -s 用法）
read -s SUPABASE_DB_URL
export SUPABASE_DB_URL
supabase db dump --remote="$SUPABASE_DB_URL" -f schema.sql
supabase db dump --remote="$SUPABASE_DB_URL" -f data.sql --data-only --use-copy
supabase db dump --remote="$SUPABASE_DB_URL" -f roles.sql --role-only
unset SUPABASE_DB_URL
```

注意：`supabase db dump --remote` **是否需要 Docker 尚待確認**（B-FINAL-05，2026-12-03）：CLI 官方參考文件寫 `db dump` 是「Runs `pg_dump` in a container」，與本文件舊版「不需要 Docker」的說法衝突，而使用者 Mac 沒有 Docker。先跑 `supabase db dump --remote --dry-run` 探針（印出實際要執行的 pg_dump 指令）再決定；若需 Docker，方法 B 在 Mac 上走不通，改用方法 A 的原生 pg_dump。**dry-run 是否寫入遠端，未確認，待 Mac 探針**：首次執行 dry-run 時必做寫入探針（執行前記下 Q4，執行後重查 Q4 比對；Q4 多出任何列或 Q1 表數有變，立即停下回報），見 REMOTE_APPLY.md 第 5 節。預設 dump 只有 schema、不含資料與自訂角色，且排除 `auth`／`storage` 等平台 schema——單一檔案不是整庫備份，須用上面三檔寫法補齊。連線字串同樣只放環境變數，不要寫進會提交的檔案；`--remote=<url>` 方式亦然。CLI 備份是純 SQL 檔，驗證改用 grep／head（`CREATE TABLE` 套用後預期 18 條、`CREATE POLICY` 30 條；storage 的 4 條政策不在 schema 檔內）＋`psql -f` 試還原到本機空庫，**不可用 `pg_restore -l`**（只適用 `-F c` 檔）。還原順序：roles → schema → data。**CLI 三檔重演要求**：重演時須以同樣的三檔順序還原、比對表數與政策計數，不得只重演單一檔就認定備份可用；每個備份檔都要做 SHA-256 校驗（見方法 A）。

#### 備份還原演練（2026-12-02，已在本機驗證）

備份方法本身已在本機 stub 測試庫演練通過（0001–0008 範圍，2026-12-02）：`pg_dump -U postgres -d chasing_test` 得 94,330 位元組、含 32 條 CREATE POLICY；還原到新建空庫 `chasing_restore_test` exit 0、0 錯誤；兩庫比對一致（表 16、函數 11、觸發器 16、RLS 政策 28＋4、14 張表開啟 RLS、逐表行數全一致、test_results 72 行全 PASS）。階段 B 後（0001–0014）須以新範圍重演一次再套用。注意：本地 stub 庫沒有 `supabase_migrations.schema_migrations` 表（migration 是用 plain psql 套用的，屬預期）；遠端 push 時 CLI 會自行建立 migration 歷史。演練記錄見工作區 `workspace/dev/chasing/v0.2/round4/backup-rehearsal.md`。

#### 方法 C：Dashboard 備份（Free 無法依靠）

Dashboard → Settings → Database → Backups：Free 專案此處沒有可恢復的自動備份，**不要以為它有**。只能作為檢查入口，不能當作備份手段。

#### Storage 備份說明

- 資料庫 dump **不包含 Storage 檔案**（頭像圖片等），也不包含 Auth 使用者（`auth.users`）、Auth 設定、API keys、SMTP 設定、Edge Functions 程式碼。
- 本輪 0006 只建立 `avatars` bucket 架構與政策；首次套用前 bucket 內尚無使用者檔案，因此只需記錄 bucket 設定（bucket id `avatars`、公開、檔案大小上限、允許的 MIME 類型），無檔案可備份。
- 一旦有使用者上傳頭像，備份須另做：經 Storage API 或 Dashboard 逐一下載 `avatars/` 下的檔案到本機；Supabase 沒有一鍵匯出整個 bucket 的功能。恢復時再逐一上傳回同一路徑，並核對 `storage.objects` 的 `owner`（使用者 id）是否一致。
- Auth 使用者與設定無法用 dump 還原：須另行記錄（使用者數、SMTP 設定值、Auth → Providers 開關狀態）；最壞情況須在新專案重建使用者並請使用者重設密碼。

## 2. migration 執行順序與停止條件

### 2.1 執行順序（0001 → 0014，順序不可亂）

| 順序 | 檔案 | 備註 |
| --- | --- | --- |
| 1 | 0001 `init_profiles_preferences` | 含 `auth.users` 觸發器；須最先執行 |
| 2 | 0002 `user_collections` | 依賴 `profiles` |
| 3 | 0003 `posts_conversations` | 依賴 `profiles`、`posts` |
| 4 | 0004 `claims_reviews_reports` | 依賴 `posts`、`conversations` |
| 5 | 0005 `notifications_audit` | 依賴 `profiles` 等 |
| 6 | 0006 `storage_avatars` | 建立 bucket 與 storage 政策 |
| 7 | 0007 `api_grants` | 授權須在建表完成後：它對 0001–0006 建好的表授權；先跑亦不會報錯（零表時授權零個物件、不報錯），但 0001–0006 的表將只靠預設授權覆蓋、無法立即驗證，故須在 0001–0006 之後執行 |
| 8 | 0008 `account_deletion` | 帳號刪除匿名化（`anonymize_user`、`redact_pii`、保留表外鍵放寬可空）；須在 0001–0007 之後執行，因它依賴 0001–0006 的表與 0007 的授權模型 |
| 9 | 0009 `audit_pseudonym` | 假名化（`audit_log` 加假名欄、`audit_hmac_key_registry`、`anonymize_user` 改三參數）；依賴 0005 的 `audit_log` 與 0008 的 `anonymize_user` |
| 10 | 0010 `account_deletion_jobs` | 刪除狀態機（`account_deletion_jobs`、刪除進行中守衛）；依賴 0001–0005 的表與 0009 的三參數 `anonymize_user` |
| 11 | 0011 `log_retention` | 90 天保留（`retention_exceptions`／`retention_cleanup_runs`／`cleanup_audit_logs`）；依賴 0005 的 `audit_log` |
| 12 | 0012 `favorite_snapshots` | 快照欄位（`user_favorites` 加 11 個 `snapshot_*` 欄）；依賴 0002 的 `user_favorites` |
| 13 | 0013 `pair_limit_reviews_pause` | 情境化 F-14-PAIR 守衛與 F-09 評價寫入暫停（V02-SEC-08）；依賴 0003 的 `posts`／`conversations`；**D-7 未定**：是否與 0001–0012 同批首次套用 |
| 14 | 0014 `sec09_service_role_context_snapshot_timezone` | service_role 統一判斷＋standalone 上限＋活動重新關聯版本化＋快照時間解析＋UTC 日邊界顯式錨定（V02-SEC-09）；依賴 0003／0005／0012／0013；須在 0013 之後套用；**D-7／M-02 未定**：0013／0014 是否與 0001–0012 同批首次套用 |
| 15 | 0015 `sec10_declined_reapply_alias_audit` | SEC-10 最小安全修復（V02-SEC-10，HQ-PM-D22–D24）：G-4 索引謂詞收窄（M-1）＋別名 INSERT 稽核改 AFTER 觸發器（D20-I-03）；依賴 0003（`uq_conversations_open`）與 0014（`guard_event_context_aliases`／`trg_event_context_aliases_guard`）；須在 0014 之後套用；禁止改寫 0001–0014；回滾＝新 migration（forward-fix），無可執行 down migration |

執行方式（二選一，皆由使用者本人在自己的電腦操作；私密憑證不離開他自己的電腦；**雲端 VM 只能做驗證與文件工作，不能執行備份／dry-run／套用**——出口網路攔截 Postgres 連線、雲端 CLI 未登入、且無合規密碼輸入途徑）：

- **方法一（建議）：Supabase CLI**——`supabase link --project-ref arzmicnoslhdjmhpfjqk`（會要求輸入資料庫密碼，只在自己電腦輸入）→ 備份探針（先 link，再跑 `db dump --remote --dry-run` 探針；原生 pg_dump 不須 link，可在 link 卡住時獨立執行）→ `supabase db push --remote --dry-run` 預檢 → 確認後 `supabase db push --remote`。CLI 會自動按版本順序執行，並把已套用的版本寫入 `supabase_migrations.schema_migrations`。**dry-run 是否寫入遠端，未確認，待 Mac 探針**（首次執行時必做寫入探針：執行前記下 Q4，執行後重查 Q4 比對）。詳細步驟見 `supabase/REMOTE_APPLY.md`。
- **方法二（備選）：Dashboard SQL Editor——須同等批准，禁止擅自手動套用**。CLI 預演跑不起來時，先停下回報，不得自行改走 Dashboard。經批准後：登入 Dashboard → chasing-dev → 左側 SQL Editor → New query → 依序貼上每個檔案的完整內容、每檔 Run 一次；每檔顯示 Success 才跑下一檔。注意：用此方法執行時 CLI 的 migration 歷史表不會寫入（見 4.1 第 5 條）。

### 2.2 停止條件（出現任一項即停，不要續跑後面的檔案）

- 任一檔案回報錯誤（error／failed），即使錯誤看起來很小。
- 出現 `42501`（權限不足）、`42P07`（物件已存在）、`42P01`（表不存在）、`42710`（政策／觸發器已存在）等錯誤碼。
- 執行後探測結果與預期不符（例如跑完 0001 後 `profiles` 仍查不到）。
- 執行過程中 Dashboard 顯示專案異常、連線中斷、或懷疑貼錯檔案／貼到錯誤專案。
- 停下後：把**完整錯誤訊息原文**（含錯誤碼）與「停在哪一檔、該檔之前哪些已成功」貼回來處理；不要自己猜測重跑。

### 2.3 失敗處理（執行中出錯時）

1. 停下，不跑後面的檔案。
2. 記錄：失敗的檔案編號、錯誤訊息原文、已成功的檔案清單。
3. 判斷失敗位置：見第 4 節，用唯讀查詢確認遠端實際已建好的物件，不要憑記憶推測。
4. 若失敗發生在 0001–0006 且遠端尚無使用者資料：通常可用第 4.2 節的前向修復處理（補一條修正 migration），不要直接刪表重來。
5. 若失敗發生在 0007（授權）：先檢查 0001–0006 的表是否齊全；授權檔本身不建表、不刪資料，重跑前須先確認是授權語句報錯還是前面的表缺失。
6. 若失敗發生在 0008（帳號刪除）：0008 只新增函數、放寬欄位可空與約束，不刪資料；先確認錯誤訊息，再按第 4.2 節情況 F 以前向修復補齊。
7. 若失敗發生在 0009–0014：先確認錯誤訊息，再按第 4.2 節情況 G 以前向修復補齊。0009 含 `DROP FUNCTION IF EXISTS public.anonymize_user(uuid)`（有 IF EXISTS 保護，重跑不會因此報錯）；但若 0009 在 DROP 後、三參數版建成前失敗，舊簽名已消失、A02 刪除流程暫不可用，須優先補齊三參數版；0011 的 `cleanup_audit_logs` 預設 dry-run，不會在套用時刪資料；0012 只加欄位，不刪資料；**0013 另含**：`posts.event_id`／`conversations.context_key`／`party_lo`／`party_hi` 加欄、守衛函數與觸發器、2 個索引、`REVOKE INSERT ON public.reviews FROM authenticated`——若失敗在 `context_key SET NOT NULL` 收緊（已有對話列的庫未先回填），先依 supabase/REMOTE_APPLY.md §8.3 回填舊列再收緊；若失敗在 REVOKE 之後、守衛建成之前，reviews 已暫停寫入但情境守衛未生效，須優先補齊守衛函數與觸發器。**0014 另含**：新表 2 張、新欄 5 個、新函數 8 個（＋同名覆寫 9 個）、新觸發器 1 個、新索引 5 個、新政策 1 個、新視圖 1 個——若失敗在 `conversations.created_by_role SET NOT NULL` 收緊，既有列皆得 DEFAULT 值，收緊本身不應失敗；若失敗在 `mark_legacy_snapshot_times()` 檔尾呼叫，該呼叫只標示、不改數值，可由前向修復 migration 補呼叫一次（冪等）；若失敗在回填 v2 函數建立之前，舊 v1 函數仍可用（僅標記棄用），須優先補齊 v2 再改呼叫。

## 3. 冪等性：哪些語句重跑安全，哪些不安全

這一點決定部分失敗後能不能「重跑同一檔」，須先講清楚（已逐檔核對）：

| 語句種類 | 本輪寫法 | 重跑同一檔是否安全 |
| --- | --- | --- |
| 建表 | `CREATE TABLE IF NOT EXISTS`（20 張表皆是） | 安全，已存在的表會被跳過 |
| 啟用 RLS | `ALTER TABLE … ENABLE ROW LEVEL SECURITY`（20 張表） | 安全，重複執行無害 |
| 函數 | `CREATE OR REPLACE FUNCTION`（50 個皆是；51 次定義，`anonymize_user` 於 0008／0009 各定義一次） | 安全，會直接覆蓋為新版本 |
| 政策 | `CREATE POLICY`（**無 `IF NOT EXISTS`**；public 共 30 條） | **不安全**，重跑會報 `42710 already exists` 而整檔失敗 |
| 觸發器 | `CREATE TRIGGER`（**無 `DROP … IF EXISTS` 保護**，僅 1 處有） | **不安全**，重跑會報物件已存在 |
| Storage 政策 | 0006 先 `DROP POLICY IF EXISTS` 再建（4 條） | 安全 |
| Storage bucket | `INSERT INTO storage.buckets …` | 須看是否帶 `ON CONFLICT`；重跑前先查 bucket 是否已存在 |
| 授權 | `GRANT …`（0007） | 安全，重複授權無害 |
| 外鍵 | 建表時一併定義（29 個，全部 `on delete restrict`） | 隨建表語句，不單獨重跑 |

結論：**部分失敗後絕對不要整檔重跑。** 正確做法是查出哪些語句已成功、哪些未執行，只補執行未成功的部分（見第 4 節）。

## 4. 部分 migration 成功時的恢復流程

### 4.1 先查清遠端實際狀態（唯讀查詢，不寫入）

在 Dashboard SQL Editor 執行以下唯讀查詢，記下結果再決定下一步：

```sql
-- 1. 哪些 public 表已存在（預期 20 張；見第 0 節清單）
select tablename from pg_tables where schemaname = 'public' order by 1;

-- 2. 哪些表已啟用 RLS（預期 20 張皆為 true）
select tablename, rowsecurity from pg_tables where schemaname = 'public' order by 1;

-- 3. 政策數量（預期 public 30 條；另 storage.objects 上 4 條）
select count(*) from pg_policies where schemaname = 'public';
select policyname from pg_policies where schemaname = 'storage' and tablename = 'objects';

-- 4. 觸發器與函數（預期 distinct 觸發器 63 個，皆在 public schema；information_schema event 列 92 條；另 auth.users 上 on_auth_user_created 1 個；函數 50 個）
select count(distinct trigger_name) from information_schema.triggers where trigger_schema = 'public';
select count(*) from information_schema.triggers where trigger_schema = 'public';
select proname from pg_proc p join pg_namespace n on n.oid = p.pronamespace
  where n.nspname = 'public' and (p.proname like 'guard_%' or p.proname in
  ('handle_new_user','is_admin','set_updated_at','anonymize_user','redact_pii',
   'audit_pseudonym','backfill_audit_pseudonyms','check_audit_hmac_key','guard_audit_log_no_contact',
   'guard_conversation_context_daily_limit','guard_post_event_link',
   'start_deletion_job','advance_deletion_job','mark_avatar_manual_cleaned','is_user_deletion_in_progress',
   'avatar_paths_for_user','list_orphan_avatar_prefixes','validate_avatar_path','guard_deletion_in_progress',
   'cleanup_audit_logs','has_valid_retention_exception','warn_incomplete_retention_exception',
   'maintain_retention_exception_updated','guard_retention_exception_renewal','log_retention_exception_change',
   'protect_favorite_snapshot','force_favorite_snapshot_defaults','backfill_favorite_snapshots',
   'mask_contact_on_write','protect_created_at','force_created_at_now')) order by 1;

-- 5. CLI migration 歷史（只有用 CLI db push 執行時才有紀錄；用 Dashboard SQL Editor 逐檔執行時此表為空，屬正常）
--    後果：Dashboard 套用後歷史表缺口——CLI 會認定 14 個 migration 皆未套用，日後再跑 `db push` 只會報錯；
--    經 Dashboard 套用後絕對不要再跑 `db push`，後續修正一律以前向修復 migration、經同一批准流程執行（見 REMOTE_APPLY.md 第 5 節備選段落）。
select version from supabase_migrations.schema_migrations order by version;

-- 6. Storage bucket（預期有 avatars）
select id, public from storage.buckets;
```

### 4.2 恢復策略（按情況選擇，優先順序由上而下）

**情況 A：失敗檔是 0001–0006，且失敗原因只是某條政策／觸發器已存在（42710），其餘語句皆成功。**
前向修復：新建一個修正 migration（例如 `20261202000008_fix_<問題簡述>.sql`），內容只寫「先 `DROP POLICY IF EXISTS`／`DROP TRIGGER IF EXISTS` 再重建」的那幾條語句，依正常流程套用。不要改原檔、不要整檔重跑。

**情況 B：失敗檔是 0001–0006，且失敗原因是中途語法或依賴錯誤，導致該檔後半段未執行。**
前向修復：先用 4.1 的查詢確認該檔內哪些表／政策／觸發器已建好；新建修正 migration，只補執行未成功的語句（建表用 `IF NOT EXISTS`、政策先 `DROP IF EXISTS` 再建、觸發器先 `DROP IF EXISTS` 再建）。補完後重跑第 5 節的完整性驗證。

**情況 C：失敗檔是 0007（授權），0001–0006 皆成功。**
授權檔不建表、不刪資料：先確認錯誤訊息；若只是個別 `GRANT` 語句問題，新建修正 migration 只補該條授權；若是 0001–0006 其實有表缺失，先回情況 B 補表，再補授權。

**情況 D：整檔執行到一半連線中斷，無法判斷哪些語句已執行。**
不要猜。先跑 4.1 全部查詢，逐項對照該檔的語句清單，確認已成功與未執行的語句，再按情況 B 補齊。對照時以查詢結果為準，不以「應該跑到哪裡」推測。

**情況 E：已確認需要整體還原（例如貼錯專案、或套用了錯誤版本的 migration）。**
只有在使用者明確確認、且已有第 1.2 節的備份時，才可執行第 6 節的反向刪除。**禁止用 `supabase db reset` 重置遠端資料庫**（該指令是針對本機開發環境設計的，誤用會清空整個遠端資料庫且無法復原）。

**情況 F：失敗檔是 0008（帳號刪除），0001–0007 皆成功。**
0008 只新增函數、放寬欄位可空與約束，不刪資料：先確認錯誤訊息；若只是個別語句問題，新建修正 migration 只補該語句；若是 0001–0007 其實有物件缺失，先回情況 B 補齊，再補 0008 的語句。

**情況 G：失敗檔是 0009–0014，0001–0008 皆成功。**
0009–0014 只新增表／欄位／函數／觸發器（0009 另 DROP 舊一參數 `anonymize_user(uuid)`，有 IF EXISTS 保護；0013 另含一句 `REVOKE INSERT ON public.reviews FROM authenticated`），不刪資料：先以 4.1 查詢確認各檔哪些物件已建好；新建修正 migration 只補未成功的語句（建表用 `IF NOT EXISTS`、加欄用 `IF NOT EXISTS`、政策先 `DROP IF EXISTS` 再建、觸發器先 `DROP IF EXISTS` 再建、函數用 `CREATE OR REPLACE`）。若 0009 在 DROP 舊簽名後失敗，優先補三參數版 `anonymize_user(uuid, text, int)`，再補其餘語句。**若 0013 在 `context_key SET NOT NULL` 收緊處失敗（已有對話列未先回填）**：先依 supabase/REMOTE_APPLY.md §8.3 回填舊列（service_role，按當下 `posts.event_id` 派生，未連結者 `'standalone:' || post_id`），核對全部非 NULL 後再收緊；若 0013 在 REVOKE 之後、守衛建成之前失敗，優先補齊守衛函數 `guard_conversation_context_daily_limit`／`guard_post_event_link` 與 2 個觸發器，再補其餘語句。**若 0014 在 `conversations.created_by_role SET NOT NULL` 收緊處失敗**：既有列皆得 DEFAULT 值，收緊本身不應失敗，先以 4.1 查詢確認是否為前置加欄未成功；若失敗在 `mark_legacy_snapshot_times()` 檔尾呼叫，該呼叫只標示、不改數值，可由前向修復 migration 補呼叫一次（冪等）。補完後重跑第 5 節的完整性驗證。

### 4.3 恢復後必須重做的事

- 重跑第 5 節全部驗證（表／索引／函數／觸發器／RLS 清單核對＋越權測試）。
- 在 `HANDOFF.md` 記錄：失敗檔、錯誤碼、已成功的檔案、補救用的修正 migration 編號。

## 5. 恢復後的完整性及安全驗證

### 5.1 物件清單核對（Dashboard SQL Editor，唯讀）

對照第 0 節與 4.1 的數字，全部須一致才算通過：

| 核對項 | 預期 |
| --- | --- |
| public 表 | 18 張：profiles、user_preferences、user_follows、user_favorites、user_events、user_fanclubs、posts、conversations、messages、claim_codes、reviews、reports、notifications、audit_log、audit_hmac_key_registry、account_deletion_jobs、retention_exceptions、retention_cleanup_runs |
| RLS 已啟用 | 18 張皆為 true |
| 政策 | public 30 條、storage.objects 4 條 |
| 觸發器 | distinct 62 個（public schema；information_schema event 列 89 條），含 on_auth_user_created、狀態守衛、訊息上限、欄位保護、updated_at、刪除進行中守衛、每日上限守衛、快照守衛、保留例外守衛、情境守衛（0013：`trg_conversations_guard_context_daily_limit`、`trg_posts_guard_event_link`） |
| 函數 | 42 個：handle_new_user、is_admin、set_updated_at、guard_post_status、guard_conversation_status、guard_message_limit、protect_message_fields、protect_notification_fields、protect_profile_server_fields、anonymize_user、redact_pii、mask_contact_on_write、protect_created_at、force_created_at_now、guard_report_fields、guard_avatar_path、guard_post_daily_limit、guard_report_daily_limit、guard_conversation_daily_limit、audit_pseudonym、backfill_audit_pseudonyms、check_audit_hmac_key、guard_audit_log_no_contact、start_deletion_job、advance_deletion_job、mark_avatar_manual_cleaned、is_user_deletion_in_progress、avatar_paths_for_user、list_orphan_avatar_prefixes、validate_avatar_path、guard_deletion_in_progress、cleanup_audit_logs、has_valid_retention_exception、warn_incomplete_retention_exception、maintain_retention_exception_updated、guard_retention_exception_renewal、log_retention_exception_change、protect_favorite_snapshot、force_favorite_snapshot_defaults、backfill_favorite_snapshots、guard_conversation_context_daily_limit、guard_post_event_link（其中 SECURITY DEFINER 17 個，見 TEST_PLAN.md T-REV-22） |
| 外鍵 | 29 個，全部 `on delete restrict` |
| 索引 | 51 個 |
| Storage bucket | `avatars` 存在，公開 |
| 授權（0007） | anon 僅 SELECT public 表、authenticated／service_role 完整 CRUD、序列用量、函數執行權（見 `dbtest/05-grant-check.sql` 的 9 項檢查＋F-09 暫停期授權層探針 5 項 G-17～G-20、F09-PAUSE-02） |

> 0014 套用後：以上 §5.1 預期值（0001–0013）不再適用，改以 §5.1a 預期值為準（表 20、政策 35、觸發器 distinct 63／event 列 92、函數 50、索引 56、外鍵 29、SECURITY DEFINER 20、視圖 1）。

### 5.1a SEC-09（migration 0014）物件計數（主庫實測，2026-12-04，`dbtest/stage-b/sec09/sec09-run2-standard.log`）

0014 SHA `8d4ca54d6e730d961137961201c120e84f502ead`（1417 行；D-REV-SEC09-01 修復後，見下方註）。0001–0013 凍結不動。

| 核對項 | 預期（0014 後） |
| --- | --- |
| public 表 | 20 張（18＋`event_context_aliases`、`venue_timezones`） |
| RLS 已啟用 | 20 張皆為 true |
| 政策 | public 31 條、storage.objects 4 條（合計 35；新增 `venue_timezones_select_all` 1 條） |
| 觸發器 | distinct 63 個（event 列 92 條；新增 `trg_event_context_aliases_guard` 1 個） |
| 函數 | 50 個（其中 SECURITY DEFINER 20 個，見 TEST_PLAN.md T-REV-22 SEC-09 補充） |
| 外鍵 | 29 個（28 RESTRICT＋1 既存 CASCADE `retention_exceptions_log_id_fkey`） |
| 索引 | 56 個（遷移層；實庫 58，另 2 個為測試 scaffolding） |
| 視圖 | public 1 個：`v_context_key_audit`（唯讀，僅 service_role 可讀；D-REV-SEC09-01 觀察項 O-1 已修：`REVOKE ALL` 收回 anon／authenticated 全部權限位，含原先殘留的無效寫權限位） |
| 新增欄位 | `audit_log.actor_role`、`audit_log.detail`；`conversations.created_by_role`（NOT NULL DEFAULT 'authenticated'）；`user_favorites.snapshot_timezone`、`user_favorites.snapshot_time_precision` |

> D-REV-SEC09-01 修復註（2026-12-04，獨立審查 P2）：`relink_post_event()` 在舊值已是別名時再次 relink 會靜默丟失新等價關係——修復為寫入前解析舊值 canonical、另寫（舊 canonical → 新 canonical）列；該列不以被 relink 的帖子有無對話為條件（審查探針逐字重跑實證：P2 無對話時（舊→新）列根本不會嘗試寫入，審查報告 §6 的「PK 衝突」機制描述不準確，缺失 canonical 列的結論屬實）。另附帶修復幽靈稽核列：`ON CONFLICT DO NOTHING` 的推測寫入仍觸發 BEFORE 觸發器（實證 INSERT 0 0 仍生 1 筆稽核列），兩處別名寫入皆改為先查存在性再寫入（ON CONFLICT 僅留作並行 backstop）。新增回歸 B07-14ae／14af／14ag（17 號檔）；標準輪重跑 412 項＝408 PASS／1 FAIL（R-35，已知接受）／1 SKIP／2 NOT RUN，未解釋 FAIL 為零；物件計數與上表一致（表 20／政策 35／觸發器 63／92／函數 50／索引 56／外鍵 29／DEFINER 20／視圖 1）。證據：`dbtest/stage-b/sec09/sec09-fix/sec09-fix-standard.log`（標準輪，含對照庫、場景 B、規模檔、演練、Deno、MC-27）。

### 5.1b SEC-10（migration 0015）物件計數（主庫實測，2026-12-04，`dbtest/stage-b/sec10/sec10-standard.log`）

0015 SHA `c3d0d5ccd8ea35e10dbcf38ced55c885ae69aceb`（52 行；SHA-256 `2f7910e50dc28c97bda795c948af8c2e8bb6754cc2f1c4009bf528b332c4ffdc`）。0001–0014 凍結不動（0014 SHA `8d4ca54d…`、1417 行不變）。

| 核對項 | 預期（0015 後） |
| --- | --- |
| public 表 | 20 張（與 0014 相同，無新增表） |
| RLS 已啟用 | 20 張皆為 true |
| 政策 | public 31 條、storage.objects 4 條（合計 35；無新增政策） |
| 觸發器 | distinct 64 個（event 列 92 條；新增 `trg_event_context_aliases_audit` 1 個 AFTER INSERT；`trg_event_context_aliases_guard` 改為 BEFORE UPDATE／DELETE，INSERT 事件移除） |
| 函數 | 50 個（其中 SECURITY DEFINER 20 個；`guard_event_context_aliases` 本體不動，兩觸發器共用同一函數，無新增函數） |
| 外鍵 | 29 個（不變） |
| 索引 | 56 個（遷移層；`uq_conversations_open` DROP 後重建，謂詞改為 `status IN ('pending','accepted')`，總數不變） |
| 視圖 | public 1 個：`v_context_key_audit`（不變） |

> SEC-10 修復註（2026-12-04，HQ-PM-D22–D24）：G-4（M-1）收窄 `uq_conversations_open` 謂詞，declined／closed 不再佔位，次日重申請放行；同日重申請仍由守衛步驟 6 日計數擋下，pending／accepted 跨日仍被本索引擋下（B07-14s）。D23 將別名 INSERT 稽核改 AFTER 觸發器，ON CONFLICT 落敗者不再留幽靈稽核列；UPDATE／DELETE 拒絕保留 BEFORE 觸發器。0014 L~640「並行落敗者仍可能留 1 筆幽靈列」註解自 0015 起失效；O-D20-A-1 的等價關係靜默丟失（非稽核問題）仍屬 V0.3 範圍，不在本輪。R-35 原始斷言（03 號檔）不動，仍為已知接受 FAIL；隔離驗證見 24 號檔（S10-R35-01～04，差量計數）。MC-02 預期值隨 0015 更新（觸發器 distinct 63→64，見 26 號檔與 TEST_PLAN.md SEC-10 補充）。回滾＝新 migration（forward-fix）；損壞版單交易滾回演練見 MC-25／26（0015 版）。

### 5.2 安全驗證（越權測試重跑）

- 重跑 `TEST_PLAN.md` 的 **T-A01-01**（RLS 54 項：跨帳號隔離、敏感欄位、posts／conversations 狀態守衛、訊息 10 條上限、reports／reviews／claim_codes／audit_log／notifications、Storage 頭像）與**授權 9 項＋F-09 暫停期授權層探針 5 項**（G-17～G-20、F09-PAUSE-02，見 `dbtest/05-grant-check.sql`：authenticated reviews INSERT 被 42501 拒絕、service_role 仍可寫入、anon 對照、公開讀不變、00b 鏡像生效證明）。
- 用 publishable key 唯讀探測 `GET /rest/v1/profiles?select=user_id&limit=1`：migration 完整套用後應回 200（空陣列 `[]`，因尚無使用者資料）；若回 404 PGRST205，表示表仍不存在，migration 未完整套用。
- 任一項不通過即視為恢復未完成，回到第 4 節處理，不要標記為完成。

## 6. 反向刪除順序（整體還原時才用，須使用者明確確認＋已有備份）

> 只適用情況 E。本節的每條 `DROP` 都會連同該表的**全部資料**一起刪除；遠端已有真實使用者資料時，執行本節等於刪除使用者資料，**必須先經使用者逐項確認**。能用第 4 節前向修復解決的，絕對不要用本節。

### 6.1 順序原則

外鍵全部是 `on delete restrict`，子表必須先於父表刪除；觸發器與政策依附於表，刪表時會一併刪除，但為求明確，先顯式清理觸發器與函數，再刪表，最後撤授權與 Storage bucket。

### 6.2 反向刪除步驟（Dashboard SQL Editor，依序執行，每步確認成功才繼續）

```sql
-- 第 1 步：刪觸發器（先刪依賴函數的觸發器）
drop trigger if exists on_auth_user_created on auth.users;
drop trigger if exists trg_messages_guard_limit on public.messages;
drop trigger if exists trg_messages_protect_fields on public.messages;
drop trigger if exists trg_posts_guard_status on public.posts;
drop trigger if exists trg_conversations_guard_status on public.conversations;
drop trigger if exists trg_notifications_protect_fields on public.notifications;
drop trigger if exists trg_profiles_protect_server_fields on public.profiles;
drop trigger if exists trg_profiles_updated_at on public.profiles;
drop trigger if exists trg_user_preferences_updated_at on public.user_preferences;
drop trigger if exists trg_user_favorites_updated_at on public.user_favorites;
drop trigger if exists trg_user_events_updated_at on public.user_events;
-- 其餘 updated_at 觸發器（fanclubs、reviews、reports、notifications、conversations、posts、claim_codes）同理逐一刪除；
-- 刪表時會自動清掉殘留觸發器，此步漏刪不致命，但建議先清。
-- 階段 B 新增觸發器（0009–0012＋B07 就地修；刪表時亦會自動清掉，列出以便只回滾 0009–0014 時逐一刪除）：
drop trigger if exists trg_audit_log_no_contact on public.audit_log;
drop trigger if exists trg_profiles_guard_avatar_path on public.profiles;
drop trigger if exists trg_posts_guard_daily_limit on public.posts;
drop trigger if exists trg_reports_guard_daily_limit on public.reports;
drop trigger if exists trg_conversations_guard_daily_limit on public.conversations;
-- V02-SEC-08 新增觸發器（0013）：
drop trigger if exists trg_conversations_guard_context_daily_limit on public.conversations;
drop trigger if exists trg_posts_guard_event_link on public.posts;
-- V02-SEC-09 新增觸發器（0014）：
drop trigger if exists trg_event_context_aliases_guard on public.event_context_aliases;
drop trigger if exists trg_deletion_jobs_updated_at on public.account_deletion_jobs;
drop trigger if exists trg_retention_exceptions_audit_change on public.retention_exceptions;
drop trigger if exists trg_retention_exceptions_guard_renewal on public.retention_exceptions;
drop trigger if exists trg_retention_exceptions_maintain_updated on public.retention_exceptions;
drop trigger if exists trg_retention_exceptions_warn_incomplete on public.retention_exceptions;
drop trigger if exists trg_user_favorites_force_snapshot_defaults on public.user_favorites;
drop trigger if exists trg_user_favorites_protect_snapshot on public.user_favorites;
-- 刪除進行中守衛（13 張表，各 1 個；0001–0005 的表各掛一個）：
drop trigger if exists trg_profiles_guard_deletion on public.profiles;
drop trigger if exists trg_user_preferences_guard_deletion on public.user_preferences;
drop trigger if exists trg_user_follows_guard_deletion on public.user_follows;
drop trigger if exists trg_user_favorites_guard_deletion on public.user_favorites;
drop trigger if exists trg_user_events_guard_deletion on public.user_events;
drop trigger if exists trg_user_fanclubs_guard_deletion on public.user_fanclubs;
drop trigger if exists trg_posts_guard_deletion on public.posts;
drop trigger if exists trg_conversations_guard_deletion on public.conversations;
drop trigger if exists trg_messages_guard_deletion on public.messages;
drop trigger if exists trg_claim_codes_guard_deletion on public.claim_codes;
drop trigger if exists trg_reviews_guard_deletion on public.reviews;
drop trigger if exists trg_reports_guard_deletion on public.reports;
drop trigger if exists trg_notifications_guard_deletion on public.notifications;

-- 第 2 步：刪函數（50 個；簽名以最終實測為準，見 TEST_PLAN.md T-REV-03）
drop function if exists public.handle_new_user() cascade;
drop function if exists public.guard_post_status() cascade;
drop function if exists public.guard_conversation_status() cascade;
drop function if exists public.guard_message_limit() cascade;
drop function if exists public.protect_message_fields() cascade;
drop function if exists public.protect_notification_fields() cascade;
drop function if exists public.protect_profile_server_fields() cascade;
drop function if exists public.set_updated_at() cascade;
drop function if exists public.is_admin() cascade;
drop function if exists public.redact_pii(text) cascade;
drop function if exists public.mask_contact_on_write() cascade;
drop function if exists public.protect_created_at() cascade;
drop function if exists public.force_created_at_now() cascade;
drop function if exists public.guard_report_fields() cascade;
-- 階段 B 新增函數（0009–0012＋B07 就地修；anonymize_user 為三參數版，舊一參數版已於 0009 DROP）：
drop function if exists public.anonymize_user(uuid, text, integer) cascade;
drop function if exists public.audit_pseudonym(uuid, text, integer) cascade;
drop function if exists public.backfill_audit_pseudonyms(text, integer) cascade;
drop function if exists public.check_audit_hmac_key(text, integer) cascade;
drop function if exists public.guard_audit_log_no_contact() cascade;
drop function if exists public.start_deletion_job(uuid, text, timestamp with time zone, integer) cascade;
drop function if exists public.advance_deletion_job(uuid, uuid, text, text, text, text, text, text, integer, text[]) cascade;
drop function if exists public.mark_avatar_manual_cleaned(uuid, uuid, text[], text) cascade;
drop function if exists public.is_user_deletion_in_progress(uuid) cascade;
drop function if exists public.avatar_paths_for_user(uuid) cascade;
drop function if exists public.list_orphan_avatar_prefixes() cascade;
drop function if exists public.validate_avatar_path(uuid, text) cascade;
drop function if exists public.guard_deletion_in_progress() cascade;
drop function if exists public.cleanup_audit_logs(boolean, integer, timestamp with time zone) cascade;
drop function if exists public.has_valid_retention_exception(uuid, timestamp with time zone) cascade;
drop function if exists public.warn_incomplete_retention_exception() cascade;
drop function if exists public.maintain_retention_exception_updated() cascade;
drop function if exists public.guard_retention_exception_renewal() cascade;
drop function if exists public.log_retention_exception_change() cascade;
drop function if exists public.protect_favorite_snapshot() cascade;
drop function if exists public.force_favorite_snapshot_defaults() cascade;
drop function if exists public.backfill_favorite_snapshots(jsonb) cascade;
drop function if exists public.guard_avatar_path() cascade;
drop function if exists public.guard_post_daily_limit() cascade;
drop function if exists public.guard_report_daily_limit() cascade;
drop function if exists public.guard_conversation_daily_limit() cascade;
-- V02-SEC-08 新增函數（0013）：
drop function if exists public.guard_conversation_context_daily_limit() cascade;
drop function if exists public.guard_post_event_link() cascade;
-- V02-SEC-09 新增函數（0014；同名覆寫函數以 CREATE OR REPLACE 覆寫本體，還原須以前向修復 migration 恢復舊本體，不可直接 DROP）：
drop function if exists public.is_service_role() cascade;
drop function if exists public.resolve_event_canonical(text) cascade;
drop function if exists public.context_keys_for_canonical(text) cascade;
drop function if exists public.guard_event_context_aliases() cascade;
drop function if exists public.relink_post_event(uuid, text, text) cascade;
drop function if exists public.parse_snapshot_time(text, text, text, text, boolean) cascade;
drop function if exists public.backfill_favorite_snapshots_v2(jsonb) cascade;
drop function if exists public.mark_legacy_snapshot_times() cascade;

-- 第 2a 步：刪視圖（0014 新增 1 個，唯讀）：
drop view if exists public.v_context_key_audit;

-- 第 3 步：刪表（子表先、父表後；外鍵 restrict 要求此順序）
-- 階段 B 新表先刪（retention_exceptions 參照 audit_log，須先於 audit_log 刪除）：
-- V02-SEC-09 新表（0014；無外鍵，可與其他新表同批刪除）：
drop table if exists public.event_context_aliases;
drop table if exists public.venue_timezones;
drop table if exists public.retention_exceptions;
drop table if exists public.account_deletion_jobs;
drop table if exists public.retention_cleanup_runs;
drop table if exists public.audit_hmac_key_registry;
drop table if exists public.messages;
drop table if exists public.claim_codes;
drop table if exists public.reviews;
drop table if exists public.reports;
drop table if exists public.notifications;
drop table if exists public.audit_log;
drop table if exists public.conversations;
drop table if exists public.posts;
drop table if exists public.user_events;
drop table if exists public.user_favorites;
drop table if exists public.user_follows;
drop table if exists public.user_fanclubs;
drop table if exists public.user_preferences;
drop table if exists public.profiles;

-- 第 4 步：刪 Storage bucket 與其政策（先刪政策，再刪 bucket；bucket 內若有檔案須先逐一下載備份再刪）
delete from storage.objects where bucket_id = 'avatars';
delete from storage.buckets where id = 'avatars';

-- 第 5 步：撤銷 0007 的授權（恢復到 migration 前的預設狀態）
revoke select, insert, update, delete on all tables in schema public from authenticated, service_role;
revoke select on all tables in schema public from anon;
revoke usage on schema public from anon, authenticated, service_role;
alter default privileges in schema public revoke select, insert, update, delete on tables from anon, authenticated, service_role;

-- 第 6 步：清除 CLI migration 歷史（只有用 CLI db push 執行過時才需要）
delete from supabase_migrations.schema_migrations where version in
  ('20261202000001','20261202000002','20261202000003','20261202000004',
   '20261202000005','20261202000006','20261202000007','20261202000008',
   '20261202000009','20261202000010','20261202000011','20261202000012',
   '20261202000013','20261202000014');
```

執行後驗證：重跑 4.1 第 1 條查詢，public schema 應無上述 20 張表；`GET /rest/v1/profiles` 應回到 `404 PGRST205`（表不存在）。然後重跑第 5 節驗證，確認已回到 migration 前狀態。

> **只回滾 0009–0014（不動 0001–0008）時**：DROP TABLE 上述 6 張新表（階段 B 4 張＋0014 的 `event_context_aliases`、`venue_timezones`）＋DROP VIEW `v_context_key_audit`＋DROP COLUMN（`audit_log` 的 `actor_pseudonym`／`target_pseudonym`／`actor_pseudonym_key_version`／`target_pseudonym_key_version`／`actor_role`／`detail`，`user_favorites` 的 11 個 `snapshot_*` 欄＋`snapshot_timezone`／`snapshot_time_precision`，`conversations` 的 `was_accepted`、`context_key`、`party_lo`、`party_hi`、`created_by_role`，`posts` 的 `event_id`）＋DROP INDEX（`idx_conversations_context_pair_created`、`uq_conversations_context_open`、`idx_audit_log_actor_role`、`idx_audit_log_action_created`、`idx_event_context_aliases_canonical`）＋DROP FUNCTION／DROP TRIGGER 本節所列階段 B／SEC-08／SEC-09 新增物件＋**恢復 F-09 評價寫入權限**（`grant insert on public.reviews to authenticated;`，須與 00b 測試鏡像一致恢復，見 `dbtest/00b-grants.sql`）；0001–0004 的就地修（F-09 reviews 政策、`guard_avatar_path`、每日上限守衛、`is_admin` search_path、F-23／B06 遮罩與 created_at 守衛）及 0014 的同名覆寫函數本體（`guard_avatar_path`、三日限額守衛、`cleanup_audit_logs`、`guard_post_event_link`、情境守衛、`protect_favorite_snapshot`、`force_favorite_snapshot_defaults`）須以前向修復 migration 還原，不可直接 DROP 政策或 DROP 覆寫函數（政策無 IF NOT EXISTS，見 §3；覆寫函數 DROP 後會失去舊版行為）。注意：DROP 欄位會連同該欄資料一起刪除，快照資料與情境鍵無法恢復（見第 7 節）；DROP 別名表會連同等價關係一起刪除，已歸併的限額計數無法恢復。

## 7. 不可逆操作及資料遺失風險

| 操作 | 是否可逆 | 風險與說明 |
| --- | --- | --- |
| `DROP TABLE`（第 6 節） | **不可逆** | 該表全部資料連同索引、政策、觸發器一併消失；只能用第 1.2 節的備份恢復，備份之後的新資料無法找回 |
| `DELETE FROM storage.objects`（刪頭像檔） | **不可逆** | Storage 檔案刪除後無法從資料庫備份恢復；須事先逐一下載備份 |
| 帳號刪除與匿名化（S0 已定案，D013） | **不可逆** | 帳號刪除流程由 0008 的 `anonymize_user` 執行：私人資料硬刪、必要歷史匿名化保留、已刪除帳號顯示「已刪除的使用者」；匿名化後無法還原原作者身份；完整帳號刪除介面歸 A02（Edge Function 串接），T-S0-02 待遠端套用後驗證。在 A02 完成前不要執行任何帳號刪除 |
| 假名回填（B01，`backfill_audit_pseudonyms`） | **不可逆** | 回填以指定金鑰／版本寫入假名，寫入後無法「取消回填」；以錯誤金鑰或版本回填，會使同一帳號分裂為兩個假名（R-N14），只能以前向修復 migration 以正確金鑰／版本重填、無法自動合併；金鑰遺失後，舊假名仍可讀，但新列無法算出一致假名（須輪換至新版本並登記，見 DECISIONS.md S0-L3） |
| 快照回填（B05，`backfill_favorite_snapshots`） | **不可逆** | 回填寫入的快照欄位無法「取消回填」；DROP 欄位（第 6 節只回滾 0009–0012 時）會連同快照資料一起刪除，只能用備份恢復 |
| 90 天清理執行（B04，`cleanup_audit_logs`） | **不可逆** | 清理刪除的 audit_log 列只能用第 1.2 節的備份恢復；dry-run（預設 true）不寫入，正式執行前務必先以 dry-run 核對筆數；計數不符時函數會中止／回滾，不刪資料 |
| 0009 DROP 舊一參數 `anonymize_user(uuid)` | **不可逆（簽名變更）** | 舊簽名已於 0009 以 `DROP FUNCTION IF EXISTS` 移除；還原舊簽名只能以前向修復 migration 重建一參數版，不得改已套用的 0009 |
| 情境鍵回填（0013，`context_key`） | **不可逆** | 回填寫入的 `context_key` 無法「取消回填」；DROP 欄位（第 6 節只回滾 0009–0014 時）會連同情境鍵一起刪除，只能用備份恢復；以錯誤 `event_id` 回填會使同一對話取錯情境鍵，只能以前向修復 migration 以正確鍵重填 |
| 快照回填 v2（0014，`backfill_favorite_snapshots_v2`） | **不可逆** | 回填寫入的快照欄位（含 `snapshot_timezone`／`snapshot_time_precision`）無法「取消回填」；DROP 欄位（第 6 節只回滾 0009–0014 時）會連同快照資料一起刪除，只能用備份恢復；以錯誤活動 JSON 回填會寫錯快照，只能以前向修復 migration 以正確 JSON 重填 |
| 別名表寫入（0014，`event_context_aliases`） | **不可逆** | 別名列寫入後無法「取消寫入」；DROP 表（第 6 節只回滾 0009–0014 時）會連同等價關係一起刪除，已歸併的限額計數無法恢復，只能用備份恢復；錯誤 relink 只能以正確 relink 覆蓋（另寫 canonical 列），不得原地改寫舊列 |
| 0014 檔尾 `mark_legacy_snapshot_times()` 呼叫 | **不可逆（標示）** | 該呼叫只標示 legacy 列為 `assumed_kst`、不改數值；標示本身無逆操作（須以前向修復 migration 另行處理），但數值未變，風險低 |
| 0013 F-09 `REVOKE INSERT ON public.reviews FROM authenticated` | 可逆 | 只改授權，不刪資料、不刪歷史評價；恢復只需 `grant insert on public.reviews to authenticated;`（見第 6 節只回滾註解） |
| `DELETE`／`TRUNCATE` 使用者資料 | **不可逆** | 只能用備份恢復到備份時間點；備份後的變更全部遺失 |
| 刪除 `auth.users` 使用者 | **不可逆** | Auth 使用者無法由資料庫 dump 還原；刪後該使用者須重新註冊，舊資料關聯（profiles 等）會因外鍵 restrict 而先被擋下或殘留孤兒紀錄 |
| 刪除 Supabase 專案 | **不可逆** | 專案內資料庫、Storage、備份、設定全部消失；Free 專案無自動備份可救回 |
| `supabase db reset`（遠端） | **不可逆** | 會清空整個遠端資料庫；**禁止對遠端執行**，該指令只用於本機開發環境 |
| 前向修復 migration（新增修正檔） | 可逆（可再補修正檔） | 不刪資料，只加／改物件；是本文件推薦的預設做法 |
| 授權變更（0007 的 GRANT／REVOKE） | 可逆 | 只改權限，不動資料；誤授可隨時 REVOKE 收回 |

## 8. 前端與資料庫版本相容性

| 前端版本 | 對應 migration | 說明 |
| --- | --- | --- |
| 分支 `v0.2-accounts-sync` 的 `index.html`（V0.2 帳號＋同步版） | 0001–0014 全部套用 | 前端會呼叫 `profiles`、`user_follows` 等表；須 0001–0014 齊全才能正常運作 |
| 同上，但 migration 只套用到 0006（缺 0007 授權） | 不完整 | 因專案關閉自動授權，anon／authenticated 對新表零權限，呼叫會報 `42501`；補跑 0007 即可，不須回滾前端 |
| 同上，但 migration 被整體還原（第 6 節後） | 無（回到 migration 前） | 前端呼叫任一新表皆回 `404 PGRST205`；須把前端也切回 migration 前的版本（main 分支的 `index.html`），或停用帳號相關功能後再上線 |
| main 分支的 `index.html`（V0.2 之前） | 無 | 不呼叫新表；與 migration 前的資料庫相容 |

- 前端版本鍵：`localStorage` 的 `chasing-db-ver` 目前為 `2026-12-02-launch-clean`；版本不符時前端整包刪除重建。回滾資料庫後若前端版本鍵未同步，會出現「前端以為有帳號功能、資料庫卻無表」的錯位，須一併處理。
- 規則：**資料庫與前端要一起回滾或一起前進，不可只回滾其中一邊就上線。** 回滾後先在本機 stub 驗證對應組合，再部署。
- 正式專案提醒：chasing-dev 僅供開發測試；正式上線前另建正式專案、重跑同一套 migration，並在正式專案重設 RLS 驗證（見 ARCHITECTURE.md）。

## 9. 檢查清單（執行前／執行後各跑一次）

### 執行前
- [ ] 已確認目標專案為 chasing-dev（ref 正確）
- [ ] 已確認 migration 檔案為 0001–0014、順序正確
- [ ] **預檢基準有效**：本文件鎖定的 HEAD（V02-SEC-09 推送後重新鎖定的 HEAD）、migration 0001–0014 與本地檔案 SHA 一致；舊基準（`0b92fa7a`／0001–0013）已失效；若期間任何 migration 檔案被修改，基準即失效，須重新鎖定後再執行（見文件開頭第 5 條最高原則）
- [ ] 已完成第 1.2 節備份，備份檔已驗證可讀、SHA-256 校驗已做且第二份拷貝比對一致、試還原狀態已註明（已通過，或 BLOCKED「備份未經還原驗證」）、備份檔已離開 Supabase 平台
- [ ] 已確認遠端目前無真實使用者資料（或有資料時已先回報並獲確認）
- [ ] 已記錄備份檔名、時間、執行人

### 執行後／恢復後
- [ ] 第 5.1 節物件清單核對全數一致
- [ ] 第 5.2 節越權測試重跑全數通過（RLS 54 項＋授權 9 項＋F-09 暫停期授權層探針 5 項）
- [ ] publishable key 唯讀探測結果符合預期（套用後 200、還原後 404 PGRST205）
- [ ] Auth 健康檢查 200
- [ ] 已在 HANDOFF.md 記錄執行結果（成功／失敗檔／修正 migration 編號）
