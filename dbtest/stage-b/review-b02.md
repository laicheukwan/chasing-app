# B02＋B03 獨立審查報告 — 帳號刪除 Edge Function、刪除狀態及冪等恢復（S0-L5、F-12）＋ Storage 頭像清理（S0-L4）

> 審查者：第二層獨立審查 Agent（與第一層修復者不同 Agent，未參與實作）。
> 審查對象：分支 v0.2-accounts-sync，HEAD 06f76b39（任務開始時核對；審查過程未推送、未碰 main）。
> 成果文件：dbtest/stage-b/b02-results.md；改動檔案：supabase/migrations/20261202000010_account_deletion_jobs.sql、
> supabase/functions/delete-account/index.ts、dbtest/13-b02-tests.sql。
> 審查環境：本機 PostgreSQL 17.12（叢集 /var/lib/postgresql/testdata，port 5433，socket /tmp），
> 隔離庫 **chasing_test_rev_b02**（審查者自建；共用庫 chasing_test 與修復者庫 chasing_test_b02 皆未動）。
> Migration 以明確清單 0001–0010 套用（不用 glob；未跑 dbtest/rebuild-pg17.sh，該腳本以 glob 套用含 0011／0012）。
> 審查過程未修改任何實作檔案、未改共享文件；探針只寫入隔離庫的自建表（rev_guard_probe、rev_bypass_probe、rev_note）與 /tmp/rev-b02/ 下的檔案。
> 結論先行：**不通過——須修復 1 項 P1 後再審**（F-R1，見 §6）。其餘經驗證部分全部成立。

## 1. SHA 核對

| 檔案 | 成果文件所列 SHA | 審查者實測 `git hash-object` | 一致 |
| --- | --- | --- | --- |
| supabase/migrations/20261202000010_account_deletion_jobs.sql（812 行） | `6c67746bb41be306438bade96cbff94ab83fc1e3` | `6c67746bb41be306438bade96cbff94ab83fc1e3` | ✓ |
| supabase/functions/delete-account/index.ts（610 行） | `b3bf4583ba9163a66b50ebc698aef2bd53297f19` | `b3bf4583ba9163a66b50ebc698aef2bd53297f19` | ✓ |
| dbtest/13-b02-tests.sql（698 行） | `aaa639973a9988c7fee8b9991b77a65f6e1c723c` | `aaa639973a9988c7fee8b9991b77a65f6e1c723c` | ✓ |
| dbtest/stage-b/b02-final.log（55 行） | `1aaf7df543d31fc2bf6d8b7545a49bdf1a4d7846` | `1aaf7df543d31fc2bf6d8b7545a49bdf1a4d7846` | ✓ |

四項 SHA 全部一致。審查時核對的分支 HEAD 為 06f76b39，與成果文件一致。
（註：工作區 ~/workspace/dev/chasing 非 git 倉庫，無法以 git 驗證 HEAD；SHA 以 hash-object 核對檔案內容為準。）

## 2. 親手重跑結果

### 2.1 新測試 dbtest/13-b02-tests.sql：17／17 PASS（檔內項目）＋ B02-08 另行重現 PASS

審查者以 sed 複本（僅將資料庫名改為 chasing_test_rev_b02）重跑，完整輸出 /tmp/rev-b02/b02-run2.log。
順序：全新隔離庫 → 先跑基線套件（§2.2）→ 再跑 13 號測試（確認基線後仍通過）。

| 編號 | 結果（審查者重跑） |
| --- | --- |
| B02-01 再驗證過期／缺失／未來皆 REAUTH_REQUIRED | PASS |
| B02-02 建立任務 started／attempts=1 | PASS |
| B02-03 非法轉換／狀態衝突／階段不一致皆拒，狀態不變 | PASS |
| B02-04 完整推進至 completed，四階段 done、時間戳齊全、頭像快照 2 條 | PASS |
| B02-05 同一冪等鍵重放回 completed、不建新任務 | PASS |
| B02-06 刪除進行中寫入被拒，他人寫入不受影響，錯誤訊息無結構資訊 | PASS |
| B02-06b service_role 豁免 | PASS |
| B02-07 不同冪等鍵並行請求 DELETION_IN_PROGRESS | PASS |
| B02-09 失敗→同一鍵重試→頭像轉人工→手動清理完成（錯誤碼保留、稽核 1 筆） | PASS |
| B02-10 重試有界（MAX_ATTEMPTS_EXCEEDED／AVATAR_MAX_ATTEMPTS_EXCEEDED） | PASS |
| B02-11 頭像路徑驗證／伺服器端派生／孤兒前綴／非 service_role 被拒 | PASS |
| B02-12 F-12 本地模擬（無金鑰拒絕、殘留帖子處理、假名稽核、重複 anonymize 信號） | PASS |
| B02-12b 殘留 JWT 寫入被 DB 守衛擋下 | PASS |
| B02-13 Auth 刪除不受任務列阻擋，刪後任務列留存 | PASS |
| B02-14 普通使用者讀任務表 0 列、查他人回 false、tester 呼叫 RPC 42501 | PASS |
| B02-15 advance 任務不存在 JOB_NOT_FOUND／使用者不符 USER_MISMATCH | PASS |
| B02-16 failed 終態不得再 advance（STATUS_CONFLICT） | PASS |

B02-08（雙會話並行競態）不在 13 號檔案內，審查者以自己的雙會話探針重現（全新使用者 S=eeeeeeee-…，
會話 1 持建議鎖 sleep 3 秒，會話 2 在 0.5 秒後發起）：會話 1 建任務成功（started），
會話 2 以 `DELETION_IN_PROGRESS` 被拒，S 的任務僅 1 筆。**B02-08 確認 PASS**。
合計新測試 18／18 通過（17 檔內＋B02-08 雙會話重現）。

### 2.2 基線回歸套件（同一隔離庫，0010 套用後重跑；階段 A 基線 126／126）

| 套件 | 審查者重跑結果 | 修復者所列 |
| --- | --- | --- |
| 03 RLS＋03c（R-01～R-55） | **54／54 PASS** | 54／54 ✓ |
| 05 授權（G-01～G-09） | **9／9 PASS** | 9／9 ✓ |
| 06 S0（S0-00～S0-08） | **9／9 PASS** | 9／9 ✓ |
| 07 S2（R-56～R-70） | **15／15 PASS** | 15／15 ✓ |
| 08 第 6 輪（R-71～R-85、G-10～G-14） | **19／20 PASS，僅 R-85 FAIL** | 19／20，僅 R-85 ✓ |
| 09 第 6 輪第二輪（R-86～R-90、G-15～G-16） | **7／7 PASS** | 7／7 ✓ |
| 10 第 6 輪第三輪（R-91～R-102） | **12／12 PASS** | 12／12 ✓ |
| 04 並行（C3 訊息上限） | **PASS**（10 條守住，第二會話被拒） | PASS ✓ |

合計 **125／126 PASS**，唯一 FAIL 為 R-85，與修復者結論一致。

### 2.3 R-85 核對（SECURITY DEFINER 函數清單）

實測清單共 10 個（皆 owner=service_role），與 R-85 失敗訊息一致：
`advance_deletion_job`、`anonymize_user`、`avatar_paths_for_user`、`guard_message_limit`、
`handle_new_user`、`is_user_deletion_in_progress`、`list_orphan_avatar_prefixes`、
`mark_avatar_manual_cleaned`、`mask_contact_on_write`、`start_deletion_job`。
修復者 §5.3 所列本輪新增 6 個（start／advance／mark_avatar_manual_cleaned／
avatar_paths_for_user／list_orphan_avatar_prefixes／is_user_deletion_in_progress）**完整無遺漏**；
其餘 4 個為階段 A 已有。`guard_deletion_in_progress` 與 `validate_avatar_path`
確為非 SECURITY DEFINER，與修復者說明一致。
**結論：R-85 FAIL 純屬預期清單未更新，非行為回歸；合併時按修復者 §5.3 更新即可。**

## 3. B04 守衛缺陷修復的逐表驗證（重點）

審查者以自己的探針（/tmp/rev-b02/guard-probe3.sql，全新使用者 U=99999999-…，與夾具無重疊）
對 13 張掛載守衛的表逐表驗證，分三階段：

### 3.1 Phase 1——無刪除任務時，正常寫入不再報 `record "new" has no field "user_id"`

| 表 | 操作 | 結果 |
| --- | --- | --- |
| profiles | UPDATE nickname | OK |
| user_preferences | UPDATE theme_mode | OK |
| user_follows | INSERT | OK |
| user_favorites | INSERT／UPDATE | OK／OK |
| user_events | INSERT | OK |
| user_fanclubs | INSERT | OK |
| notifications | INSERT | BLOCKED（見註 1） |
| posts | INSERT／UPDATE | OK／OK |
| messages | INSERT | OK |
| conversations | INSERT（已發布帖子） | OK |
| reviews | INSERT（已關閉對話） | OK |
| reports | INSERT | OK |
| claim_codes | INSERT | BLOCKED（見註 1） |

註 1：兩項 BLOCKED 皆非守衛問題，而是既有政策：claim_codes 使用者本就不可直接寫入
（基線 R-30 即為此預期）；notifications 使用者不可直接寫入（系統寫入）。
錯誤訊息分別為 RLS 拒絕，與刪除守衛無關。**全部 13 張表皆未出現
`record "new" has no field` 或任何守衛誤擋，B04 指出的 CASE 缺陷確認修好。**

### 3.2 Phase 2——刪除進行中，寫入仍被拒（逐表）

13 張表 INSERT 全數以「帳號刪除進行中，暫時無法寫入」被拒（GUARD-BLOCKED），
另 posts／user_favorites 的 UPDATE 亦被拒；他人（B）寫入不受影響（OK）；
DELETE 不擋（符合設計，刪自己的資料不產生新殘留參照）。

### 3.3 Phase 3——任務轉 failed 後，寫入恢復

user_favorites／posts 寫入恢復成功。守衛只在非終態任務存在時生效，符合設計。

（說明：審查者第一版探針誤以夾具管理員 C 的 UUID（33333333-…）作探針使用者；
結果與第二版一致，但為求嚴謹，已以全新使用者 U 重跑並以第二版數字為準。）

## 4. 審查者自己的繞過探針（修復者沒用過的，21／21 PASS）

探針檔 /tmp/rev-b02/bypass-probe.sql，結果表 public.rev_bypass_probe（隔離庫內）：

| 探針 | 結果 |
| --- | --- |
| 經 advance 偽造他人頭像路徑 | PASS（INVALID_AVATAR_PATH，狀態不變） |
| 經 advance 傳遍歷路徑 `../etc/passwd` | PASS（INVALID_AVATAR_PATH） |
| mark_avatar_manual_cleaned 在非 pending_manual 狀態呼叫 | PASS（STATUS_CONFLICT） |
| 再驗證邊界：9 分 59 秒前 | PASS（通過） |
| 再驗證邊界：10 分 1 秒前 | PASS（REAUTH_REQUIRED） |
| 再驗證邊界：未來 59 秒（1 分鐘偏差內） | PASS（通過） |
| 再驗證邊界：未來 61 秒 | PASS（REAUTH_REQUIRED） |
| 以不存在的 Auth 使用者開任務 | PASS（「找不到 Auth 使用者」） |
| 空白冪等鍵 | PASS（「缺少冪等鍵」） |
| max_attempts=6（超出 1–5） | PASS（拒絕） |
| 重放已完成的刪除任務（E，key-e-1） | PASS（already_completed，任務仍 1 筆） |
| tester 直接 INSERT 任務表 | PASS（RLS 拒絕） |
| tester 直接 DELETE 任務列 | PASS（影響 0 列，RLS 擋下） |
| tester 呼叫 avatar_paths_for_user | PASS（42501） |
| tester 呼叫 list_orphan_avatar_prefixes | PASS（42501） |
| 查自己刪除狀態（進行中） | PASS（true） |
| 查他人刪除狀態 | PASS（false，不洩漏） |
| anon 呼叫 start_deletion_job | PASS（42501） |
| anon 呼叫 advance_deletion_job | PASS（42501） |
| anon／authenticated 直接 SELECT 任務表 | PASS（permission denied，表級權限已收回） |

另：雙會話並行刪除重現見 §2.1（B02-08），S 的任務僅 1 筆。

## 5. Edge Function 靜態審查（supabase/functions/delete-account/index.ts，610 行，全文靜讀）

### 5.1 六步順序與 A02 規格對照

| 步驟 | A02 規格 | 實作 | 對照 |
| --- | --- | --- | --- |
| 第 1 步 | 驗證 JWT＋再驗證，建任務 started；未再驗證 REAUTH_REQUIRED、不寫入 | 先 getUser 驗 JWT，再 isReauthFresh（amr 或 last_sign_in_at，10 分鐘），通過才 rpc start_deletion_job；已完成任務直接回成功 | ✓ 一致 |
| 第 2 步 | 撤銷全部 session（anonymize 之前），失敗 SESSION_REVOKE_FAILED 停下 | `admin.auth.admin.signOut(token, "global")`，失敗即 advance 至 failed 並回錯誤；getUser 複核僅記錄、不作失敗條件（見 §5.3 註） | ✓ 基本一致 |
| 第 3 步 | anonymize_user 三參數；「已匿名化」視為成功；其他錯誤 ANONYMIZE_FAILED | 傳 p_hmac_key／p_key_version；訊息含「找不到使用者檔案」視為成功續行；其餘錯誤 advance 至 failed | ✓ 一致 |
| 第 4 步 | Admin API 刪 auth.users；失敗 AUTH_DELETE_FAILED，不得重跑 anonymize | deleteUser；not found 視為成功；其餘錯誤 advance 至 failed | ✓ 一致 |
| 第 5 步 | Storage 刪 avatars/<user_id>/，重試一次，失敗轉 avatar_pending_manual | remove() 上限 2 次嘗試；失敗寫 avatar_delete_failed 稽核（假名）並轉 avatar_pending_manual | ✓ 一致（但重試恢復有 F-R1，見 §6） |
| 第 6 步 | 確認 account_deleted 稽核存在，缺失才補，絕不重複 | 以 target_pseudonym 查詢，缺失才 insert | ✓ 一致 |

### 5.2 10 分鐘閾值、錯誤碼、冪等邏輯

- 閾值：Edge Function 常數 REAUTH_MAX_AGE_MS = 10 分鐘，CLOCK_SKEW_MS = 60 秒；
  DB 層以獨立探針驗證邊界（9 分 59 秒通過、10 分 1 秒拒絕、未來 59 秒通過、未來 61 秒拒絕），與常數一致。
- 錯誤碼：REAUTH_REQUIRED／DELETION_IN_PROGRESS／SESSION_REVOKE_FAILED／ANONYMIZE_FAILED／
  AUTH_DELETE_FAILED／AVATAR_DELETE_FAILED／MAX_ATTEMPTS_EXCEEDED 皆有對應友善訊息，
  不含 SQL／結構資訊；401／403／409／500 的狀態碼區分合理。
- 冪等：同一鍵重放已完成任務直接回成功；failed 任務由 start_deletion_job 依階段推導恢復點；
  advance 以行鎖＋條件 UPDATE 防並行覆寫。DB 層已驗證，Edge Function 層的狀態分派
  （依 job.status 決定從哪一步繼續）與 DB 狀態機一致——**但第 5 步恢復有 F-R1 缺陷**。

### 5.3 金鑰與敏感資訊

- service_role key、AUDIT_HMAC_KEY、AUDIT_HMAC_KEY_VERSION 一律取自 Deno.env（Secrets），
  缺 SUPABASE_URL／SUPABASE_SERVICE_ROLE_KEY 回 500，缺 HMAC 金鑰或版本號無效時在任何刪除寫入前
  fail-closed 回 500；全檔 grep 無寫死金鑰、密碼、Token。
- 身份一律以 JWT sub 為準；請求 body 的 user_id／avatar_paths 刻意不讀取（註解明示）。
- 日誌只記 job id 與步驟結果，不記密碼、JWT、金鑰；error_detail 寫入任務列前截斷 200 字元。
- 假名算法為 WebCrypto HMAC-SHA256，格式 `psn:v<版本>:<64 位 hex>`，與 0009 的 audit_pseudonym 同算法
  （一致性須遠端實測，修復者已列 REMOTE TEST REQUIRED，審查者同意）。

### 5.4 語法檢查（本輪所做與未做）

- `deno check`：**NOT RUN**（本機無 deno，與修復者記錄一致，不冒充）。
- 審查者另做：Node 24 內建 `module.stripTypeScriptTypes` 去型別後以 `vm.SourceTextModule` 解析，
  **語法通過**（去型別後 21,316 字元）。此檢查僅證明檔案可解析，不等同 `deno check`（無型別檢查、
  無 `jsr:@supabase/supabase-js@2` 解析、無 Deno API 檢查）。部署前仍須以 deno check 驗證。
- 第 2 步「getUser 複核僅記錄」：A02 §2.2 要求「再驗證該使用者的 JWT 已失效」，實作改為只記錄、
  不作失敗條件。修復者已在成果文件 §2.4 誠實揭露理由（已發出的 access token 到期前仍可通過簽名驗證；
  DB 守衛為第二道防線）。審查者接受此揭露為已知限制（殘留 JWT 寫入確由 DB 守衛擋下，已驗證），
  但遠端驗收仍須實測 signOut 是否確實撤銷全部 refresh token（修復者已列 REMOTE TEST REQUIRED）。

## 6. 新發現缺陷清單

### F-R1（P1）：重試恢復時頭像快照遺失，第 5 步靜默跳過刪檔，卻謊報 avatar_cleaned

- **位置**：supabase/functions/delete-account/index.ts
  - 第 374 行：`let avatarPaths: string[] = [];`（函數內區域變數，每次呼叫重設）
  - 第 417 行：快照只在 `status === "sessions_revoked"` 時取（`avatar_paths_for_user`）
  - 第 435 行：anonymize 回傳路徑合併只在 `status === "sessions_revoked"` 時執行
  - 第 509–519 行：第 5 步在 `status === "auth_deleted"` 或 `"avatar_pending_manual"` 時執行，
    其中 `validPaths = avatarPaths.filter(...)`，`avatarOk = validPaths.length === 0`（無頭像即視為已清理）
  - 全檔無任何讀取 `account_deletion_jobs` 表的查詢（grep 確認：只有 RPC 呼叫與 audit_log 讀寫），
    `start_deletion_job` 回傳亦不含 `avatar_paths`。
- **重現方式（純程式碼路徑，無須遠端）**：
  1. 首次呼叫：使用者有頭像，第 3 步 advance 寫入任務快照 avatar_paths（第 464 行），
     推進至 `anonymized` 或 `auth_deleted` 後函數逾時／崩潰（或第 4 步 AUTH_DELETE_FAILED 後重試——
     即 A02 §2.6 記載的 F-12 重試路徑：管理員清理殘留參照後重呼叫）。
  2. 重試呼叫：`start_deletion_job` 依階段恢復為 `anonymized`／`auth_deleted`，
     第 2.5 步與第 3 步皆被跳過，`avatarPaths` 保持 `[]`。
  3. 第 5 步：`validPaths = []` → `avatarOk = true` → 不呼叫 `storage.remove()`，
     直接 advance 至 `avatar_cleaned`，第 6 步記 `completed`。
- **影響**：頭像檔案本體殘留在 Storage（仍可經 URL 存取），任務狀態卻謊報 `avatar_cleaned`，
  無 `avatar_delete_failed` 稽核、無 `avatar_pending_manual` 旗標，管理員手冊與人工清理路徑完全收不到信號。
  唯一後備是 `list_orphan_avatar_prefixes` 孤兒掃描，但 A02 §2.5 已定 V0.2 不做排程清理，
  等於無人會發現。DB 層本身無錯（快照仍在任務列中，B02-09／B02-12 驗證通過），缺陷只在 Edge Function
  未在恢復時重讀快照。注意：anonymize 後 `storage.objects` 資料列已刪，故不能以重跑
  `avatar_paths_for_user` 補救，必須讀任務列的 `avatar_paths` 快照。
- **修復方向（供第三波）**：重試入口（第 366 行之後）若 `status` 為 `anonymized`／`auth_deleted`／
  `avatar_pending_manual`，以 service_role 讀取任務列的 `avatar_paths` 作為 `avatarPaths` 初值
  （讀不到或為空才視為無頭像）；並補一項 DB 層／Edge Function 層測試：任務在 `auth_deleted`
  且快照非空時重試，驗證 Storage remove 確實被呼叫（或至少任務不以空快照推進至 avatar_cleaned）。
- **嚴重度理由**：P1 而非 P0——帳號刪除本身（anonymize＋刪 Auth）不受影響，私人資料已刪；
  但 S0-L4「頭像可重試、可人工清理」的驗收承諾在重試路徑上被靜默破壞，且狀態謊報使問題不可見。

### F-R2（P3）：advance() 輔助函數把所有推進失敗都映射為 DELETION_IN_PROGRESS（409）

- 位置：index.ts 的 `advance` 包裝（第 309 行）——RPC 回 `ok=false` 時不論是
  STATUS_CONFLICT、INVALID_TRANSITION 還是 INVALID_STAGE，呼叫端一律回 409 DELETION_IN_PROGRESS。
  並行衝突時正確，但程式錯誤（如階段不一致）會被誤報為「刪除進行中」，掩蓋真正的 bug。
  建議：按 RPC 的 error_code 區分回傳（STATUS_CONFLICT→409；INVALID_TRANSITION／INVALID_STAGE→500 內部錯誤）。

### F-R3（P3）：使用者身份驗證用的 userClient 以 service_role key 作 API key

- 位置：index.ts 第 265 行——`createClient(supabaseUrl, serviceRoleKey, { global: { headers: { Authorization: Bearer <user token> } } })`。
  目前只呼叫 `auth.getUser(token)`，伺服器端使用，不構成當下漏洞；但該 client 的 `apikey` 標頭即 service_role key，
  日後若有人在此 client 上加查詢即繞過 RLS。建議改用 publishable key 建 userClient（防禦縱深）。

### F-R4（P3，報告問題）：修復者「18／18」的證據分散

- dbtest/stage-b/b02-final.log 的 test_results 只有 17 列，無 B02-08；
  B02-08 的證據只在 /tmp/b02/race*.log（臨時目錄，VM 更換即消失）。
  審查者已獨立重現 B02-08 並確認通過，故不影響結論；但建議將 B02-08 回填進 test_results
  或把 race 日誌存入 dbtest/stage-b/，使「18／18」可由單一檔案佐證。

### F-R5（P3，極輕微）：validate_avatar_path 允許檔名為單一 `.`

- 位置：migration 0010 的 `validate_avatar_path`——檔名 `.` 不含 `/`、`..`、反斜線與首尾空白，
  故通過驗證。`avatars/<uuid>/.` 並非有效檔案，Storage remove 時為無操作，無遍歷風險；
  僅建議順手加上 `filename not in ('.',)` 的拒絕以求嚴謹。不影響驗收。

### 未列為新缺陷的已知限制（修復者已誠實揭露，審查者同意）

- 舊 access token 在到期前仍可能通過簽名驗證（DB 守衛為第二道防線，已逐表驗證）。
- 頭像 list 驗證在 anonymize 後恆為空，不能單獨證明本體已刪（以 remove() 回傳為主信號）。
- `amr`／`last_sign_in_at` 是否在重新驗證時刷新、WebCrypto 假名與 DB 假名是否逐字一致、
  `auth.admin.signOut／deleteUser` 的實際簽名與行為——一律 REMOTE TEST REQUIRED，不得標 PASS。

## 7. 對修復者結論的逐項確認／反駁

| 修復者結論（b02-results.md） | 審查結果 |
| --- | --- |
| SHA 四項與檔案一致 | **確認**（§1 全部一致） |
| 新測試 18／18 PASS | **確認**（審查者重跑 17／17 檔內＋B02-08 雙會話重現 PASS；但證據分散見 F-R4） |
| B04 守衛 CASE 缺陷已修復 | **確認**（13 張表逐表驗證，正常寫入無 `record "new" has no field`，刪除中寫入全被拒，見 §3） |
| B02-09／B02-11 初版 FAIL 皆已修復並重測通過 | **確認**（重跑全過；審查者另以偽造路徑探針驗證 INVALID_AVATAR_PATH 與狀態不變） |
| 回歸 125／126，唯一 FAIL 為 R-85 預期 | **確認**（審查者重跑同為 125／126；R-85 新函數清單核對完整，見 §2.3） |
| 六步流程與 A02 規格一致 | **部分反駁**：全新流程一致；但**重試恢復路徑的第 5 步不一致**（F-R1，P1）——恢復時頭像快照遺失，靜默跳過刪檔並謊報 avatar_cleaned。修復者「冪等重試安全」的結論對頭像步驟不成立 |
| 再驗證 10 分鐘閾值、錯誤碼、冪等重試邏輯正確 | **確認**（DB 層邊界探針 9 分 59 秒／10 分 1 秒／未來 59／61 秒皆如預期；錯誤碼齊全） |
| 金鑰取自 Secrets 且缺金鑰 fail-closed、無敏感資訊寫進程式碼 | **確認**（靜讀全檔＋grep，無寫死金鑰） |
| deno check NOT RUN（可接受的記錄） | **確認**；審查者另以 Node 去型別＋vm 解析通過語法檢查（不等同 deno check，部署前仍須補） |
| REMOTE TEST REQUIRED 清單完整 | **確認**，並補充：F-R1 的修復驗證亦須納入遠端驗收（重試路徑的頭像刪除） |

## 8. 整體驗收建議

**不通過（須修復後再審）。**

理由：DB 層（migration 0010：狀態機、三個 RPC、刪除守衛、頭像路徑驗證、手動清理）經驗證全部正確，
基線 125／126 無回歸，R-85 為預期清單問題；但 Edge Function 有 1 項 P1 缺陷（F-R1）：
重試恢復至 `anonymized`／`auth_deleted` 時頭像快照遺失，第 5 步靜默跳過刪檔卻回報 `avatar_cleaned`，
且此路徑正是 A02 §2.6 記載的 F-12 重試流程（刪 Auth 失敗→管理員清理→重呼叫）必經之路。
缺陷可修復且修復面小（重試入口重讀任務列快照＋補一項重試測試），不影響 DB 層設計；
修復後只需針對 F-R1 重審 Edge Function 相關部分（F-R2／F-R3／F-R5 為 P3，可與 F-R1 同批順手處理，
F-R4 為報告整理），無須重跑全部基線，但須重跑 13 號測試確認無連帶影響。
遠端部署與端到端驗收（T-V02-03、T-S0-02、V-B01）仍維持 REMOTE TEST REQUIRED，不在本輪驗收範圍。

## 附錄：審查產物與日誌位置

- 本報告：dbtest/stage-b/review-b02.md
- 審查者建庫腳本：/tmp/rev-b02/build.sh（明確 migration 清單 0001–0010）
- 審查者重跑日誌：/tmp/rev-b02/build.log、/tmp/rev-b02/b02-run2.log、/tmp/rev-b02/base-*.log、/tmp/rev-b02/base-04.log
- 審查者探針：/tmp/rev-b02/guard-probe3.sql（逐表守衛）、/tmp/rev-b02/bypass-probe.sql（21 項繞過探針）、
  /tmp/rev-b02/race-s1.log、/tmp/rev-b02/race-s2.log（B02-08 雙會話重現）
- 隔離庫：chasing_test_rev_b02（PG 17.12，port 5433，socket /tmp；與 chasing_test、chasing_test_b02 分離）
- 未執行的測試：deno check（NOT RUN，無 deno）、Edge Function 遠端部署與端到端刪除（REMOTE TEST REQUIRED，
  須遠端套用 0001–0010＋部署後執行）
