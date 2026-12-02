# B02＋B03 成果文件 — 帳號刪除 Edge Function、刪除狀態及冪等恢復機制（S0-L5、F-12）＋ Storage 頭像清理（S0-L4）

> 任務：V02-SEC-06 階段 B 之 B02＋B03（第一層：開發）。分支 v0.2-accounts-sync，
> HEAD 06f76b39（任務開始時核對；本輪未推送、不碰 main、不合併）。
> 測試環境：本機 PostgreSQL 17.12，隔離庫 chasing_test_b02（port 5433，socket /tmp）；
> 共用庫 chasing_test 未動。完整執行日誌：dbtest/stage-b/b02-final.log
> （13-b02-tests.sql 的原始輸出，55 行）。

## 1. 改了哪些檔案

| 檔案 | 性質 | git hash-object SHA | 行數 |
| --- | --- | --- | --- |
| supabase/migrations/20261202000010_account_deletion_jobs.sql | 新增（migration 0010，B02＋B03 專用） | `6c67746bb41be306438bade96cbff94ab83fc1e3` | 812 |
| supabase/functions/delete-account/index.ts | 新增（delete-account Edge Function） | `b3bf4583ba9163a66b50ebc698aef2bd53297f19` | 610 |
| dbtest/13-b02-tests.sql | 新增（B02 測試，18 案例） | `aaa639973a9988c7fee8b9991b77a65f6e1c723c` | 698 |
| dbtest/stage-b/b02-final.log | 新增（13 號測試原始輸出） | `1aaf7df543d31fc2bf6d8b7545a49bdf1a4d7846` | 55 |

未動：DECISIONS.md、TEST_PLAN.md、TODO_LIST.md、CHANGELOG.md、HANDOFF.md、
ROLLBACK.md、ARCHITECTURE.md、PRODUCT.md、REMOTE_APPLY.md、STAGE-B-PREP.md、
A02-EDGE-FUNCTION.md、0001–0009 migration、其他任務的檔案、06-s0-tests.sql。
需更新的文字見 §8「待合併文件文字」。
測試建庫用明確 migration 清單 0001–0010（不用 glob，見 §7 跨線發現第 2 項）；
0011／0012 屬其他線，不套用、不改動。

## 2. 六步流程與狀態機設計

### 2.1 六步流程（A02-EDGE-FUNCTION.md §2.2，B01 整合後）

| 步驟 | 動作 | 失敗處理 |
| --- | --- | --- |
| 第 1 步 | 驗證 JWT、確認再驗證已通過（10 分鐘閾值，見 §2.3），建立／恢復刪除任務（`started`，含冪等鍵與再驗證時間）。缺 AUDIT_HMAC_KEY 時在任何寫入前 fail-closed 拒絕。 | `REAUTH_REQUIRED`（401／403）；不做任何寫入 |
| 第 2 步 | 撤銷全部 session／refresh token（Admin API `signOut(token, 'global')`），再以 `getUser` 驗證（僅供記錄，見 §2.4）。此步在 anonymize **之前**（F-12 預防）。 | `SESSION_REVOKE_FAILED`；停下，不呼叫 anonymize |
| 第 3 步 | 以 service_role 呼叫 `anonymize_user(p_user_id, p_hmac_key, p_key_version)`（B01 三參數簽名；一參數舊版已 DROP，不傳金鑰即被金鑰守衛拒絕）。回傳「已匿名化」錯誤（S0-08）視為成功、繼續第 4 步。更新狀態為 `anonymized`。 | 其他錯誤停下，回 `ANONYMIZE_FAILED`，不刪 Auth、不刪檔案 |
| 第 4 步 | 以 Admin API 刪除 `auth.users`。更新狀態為 `auth_deleted`。 | `AUTH_DELETE_FAILED`；前端顯示「請聯絡管理員」，管理員按手冊清理殘留參照後重呼叫（anonymize 回「已匿名化」視為成功）。**不得重跑 anonymize_user** |
| 第 5 步 | 以 Storage API 刪除 `avatars/<user_id>/` 下的頭像檔案（路徑只用伺服器端派生的快照，見 §3），刪後以 list 輔助驗證；失敗重試一次（上限 2 次嘗試）。更新狀態為 `avatar_cleaned` 或 `avatar_pending_manual`。 | `AVATAR_DELETE_FAILED`；帳號已刪除，頭像轉管理員人工清理；此錯誤不撤銷已完成的刪除 |
| 第 6 步 | 確認 audit_log 已有 `account_deleted` 稽核（以 `target_pseudonym` 查詢，見 B01 §9.3），缺失才補一筆，絕不重複寫入。更新狀態為 `completed`。 | 稽核寫入失敗不撤銷刪除；記錄錯誤供覆核，仍回傳成功 |

### 2.2 刪除狀態表（migration 0010，`account_deletion_jobs`）

- 欄位：`id`、`user_id`（**刻意無外鍵**——設 RESTRICT 會擋 Admin API 刪 Auth，
設 CASCADE 會連狀態紀錄一併刪掉；任務列須在 Auth 刪除後留存供稽核）、
`idempotency_key`（`UNIQUE (user_id, idempotency_key)`）、整體 `status`、
四個分階段狀態（`stage_sessions`／`stage_anonymize`／`stage_auth`／`stage_avatar`，
取值 pending／in_progress／done／failed／manual_required）、`attempts`／`max_attempts`
（預設 3，含首次）、`avatar_attempts`／`avatar_max_attempts`（預設 2＝首次＋重試一次）、
`error_code`／`error_detail`（不含密碼、Token、完整聯絡方式）、
`reauth_verified_at`、`avatar_paths`（頭像路徑快照）、各階段時間戳、
`completed_at`／`failed_at`、`created_at`／`updated_at`。
- 部分唯一索引：同一帳號同一時間只能有一個進行中任務
（`WHERE status NOT IN ('completed', 'failed')`），終態不擋新任務。
- 存取控制：RLS 啟用且不設任何政策；0007 預設授權會給 anon／authenticated
表級權限，本檔立即收回，只留 service_role。
- 依賴：`mark_avatar_manual_cleaned` 寫入 audit_log 時使用 0009 的
`target_pseudonym`／`target_pseudonym_key_version` 欄位；套用順序須為 0009 → 0010。

### 2.3 狀態機與三個 RPC（只准 service_role 呼叫；0007 預設授權立即收回）

整體狀態轉換表（`advance_deletion_job` 以行鎖＋條件 UPDATE 強制，
預期狀態不符回 `STATUS_CONFLICT`，不覆寫他人已推進的狀態）：

```
started → sessions_revoked → anonymized → auth_deleted
→ avatar_cleaned → completed
→ avatar_pending_manual → completed（頭像待人工清理時；階段保持
manual_required、不謊報 done，錯誤碼 AVATAR_DELETE_FAILED 保留）
任一非終態 → failed（失敗後以同一冪等鍵重試可恢復，或以新鍵開新任務）
終態：completed、failed（failed 不得再以 advance 推進）
```

- `start_deletion_job(p_user_id, p_idempotency_key, p_reauth_verified_at, p_max_attempts default 3)`：
再驗證須在 10 分鐘內（允許 1 分鐘時鐘偏差），過期／缺失／未來皆拋
`REAUTH_REQUIRED`；同一鍵重放：已 completed 回傳已完成（不建新任務）、
failed 且未達上限則 attempts+1、狀態由各階段推導恢復點繼續重試、
達上限拋 `MAX_ATTEMPTS_EXCEEDED`、進行中拋 `DELETION_IN_PROGRESS`；
不同鍵但已有進行中任務亦拋 `DELETION_IN_PROGRESS`。
並行防線：使用者建議鎖（與 anonymize_user 相同做法）＋部分唯一索引。
- `advance_deletion_job(...)`：條件 UPDATE（`FOR UPDATE` 行鎖），驗證
任務存在（`JOB_NOT_FOUND`）、使用者相符（`USER_MISMATCH`）、轉換合法
（`INVALID_TRANSITION`）、階段與整體狀態一致（`INVALID_STAGE`）、
頭像重試未超限（`AVATAR_MAX_ATTEMPTS_EXCEEDED`）、頭像快照路徑逐一驗證
（`INVALID_AVATAR_PATH`）。階段完成時寫入對應時間戳。
- `mark_avatar_manual_cleaned(p_job_id, p_user_id, p_cleaned_paths, p_target_pseudonym)`：
要求狀態為 `avatar_pending_manual`；清理路徑須逐一驗證（前綴為該帳號、
且在任務快照內）；假名須符合 `^psn:v[0-9]+:[0-9a-f]{64}$`（`INVALID_PSEUDONYM`）；
通過後階段翻 done、狀態記 completed，並補 `avatar_manual_cleanup` 稽核
（目標為假名，不寫原始 UUID）。
- 輔助函數：`is_user_deletion_in_progress`（SECURITY DEFINER；
非 service_role 只能查自己，查他人回 false，不洩漏）、
`avatar_paths_for_user`（service_role only，伺服器端派生路徑清單）、
`list_orphan_avatar_prefixes`（service_role only，孤兒頭像發現路徑）、
`validate_avatar_path`（純格式驗證，見 §3）。

### 2.4 刪除期間寫入守衛與殘留 JWT 處理

- 守衛：`guard_deletion_in_progress()` 掛在 13 張表（profiles、
user_preferences、user_follows、user_favorites、user_events、user_fanclubs、
notifications、posts、messages、conversations、reviews、reports、claim_codes）
的 INSERT／UPDATE；刪除進行中，該帳號的寫入／編輯明確拋錯
「帳號刪除進行中，暫時無法寫入」（S2 風格，不靜默還原；訊息無表名／欄位名／SQL）。
service_role 豁免（anonymize／夾具／管理流程）；DELETE 不擋。
- **B04 指出的 CASE 缺陷已修復**（見 §7 第 1 項）：初版以單一 CASE 表達式
參照各表 `NEW` 欄位，PL/pgSQL 首次執行即按觸發表型別解析全部欄位，
任一表皆報 `record "new" has no field "user_id"`；已改為
`TG_TABLE_NAME` IF／ELSIF 分支，每條參照欄位的陳述式只在對應表觸發時
才執行。本輪最終重建後夾具與全部基線套件的 tester 寫入皆通過（見 §5），
B02-06／B02-12b 另驗證刪除進行中的寫入仍被拒。
- 殘留 JWT 的處理與限制（A02 §2.2 第 2 步＋本函數註解）：
撤銷的是 refresh token／session；已發出的 access token 在到期前仍可能
通過簽名驗證（PostgREST 的 RLS 只看 JWT 內容、不查 session 是否撤銷），
故舊 JWT 理論上仍可呼叫 Data API 直到過期。本流程以 DB 層守衛為第二道
防線：刪除進行中，該帳號的任何 INSERT／UPDATE 皆被拒；私人資料在第 3 步
即被硬刪除，殘留 JWT 讀不到私人資料；公開內容本就公開可讀，無額外洩漏。
因此 Edge Function 不以「舊 JWT 是否仍能 getUser」作為失敗條件
（只記錄、不停下）。此限制須遠端實測確認（見 §6）。

### 2.5 再驗證（Edge Function 端）

- 前端須在呼叫前以 `signInWithPassword` 重新輸入密碼（T-V02-03）。
- 判定以伺服器端信號為準，前端自稱的時間不採信：(a) JWT 的 `amr` 陣列中
method=password 且 timestamp 在 10 分鐘內；或 (b) Auth 使用者的
`last_sign_in_at` 在 10 分鐘內。兩者皆無／皆過期 → `REAUTH_REQUIRED`。
amr／last_sign_in_at 是否在重新驗證時刷新，須遠端實測確認（見 §6）。

## 3. 頭像清理與重試設計（S0-L4／B03）

- 路徑來源：只用伺服器端派生的路徑——第 2 步後、anonymize 前以
`avatar_paths_for_user` 快照 storage.objects 中該帳號的列，
再與 anonymize 回傳的 `storage_paths_to_delete` 合併（去重）；
前端傳入的 user_id／路徑一律忽略。
- 驗證（DB `validate_avatar_path` 與 Edge Function TS 版同規則，雙重檢查）：
格式須為 `<user_id>/<檔名>`，檔名前綴須與 JWT 的 sub 完全一致，
檔名為單一段（不得含 `/`、`..`、反斜線）、不得為空、不得首尾含空白
（首尾空白在不同儲存後端的處理不一致，易造成資料列與檔案本體對不上）。
bucket 固定為 `avatars`（Edge Function 以 `from('avatars')` 操作）。
- 刪檔：`storage.from('avatars').remove(paths)`；失敗重試一次
（上限 2 次嘗試，不無限重試）；仍失敗則記 `avatar_pending_manual`
（錯誤碼 `AVATAR_DELETE_FAILED`＋待清理路徑快照皆在任務列中），
帳號刪除不撤銷，轉管理員人工清理（手冊見 §8 第 1 項；audit 動作
`avatar_manual_cleanup`，目標為假名化識別碼）。
- 驗證限制（誠實說明）：anonymize 已刪 storage.objects 資料列，
故刪後的 list 驗證可能因列已刪而恆為空，不能單獨證明檔案本體已刪；
以 `remove()` 的回傳為主要成功信號，list 僅作輔助。遠端驗收 V-B01
須以檔案 URL／Storage API 再確認本體已刪（見 §6）。
- 發現路徑：`list_orphan_avatar_prefixes()` 列出無對應 auth.users 列的
avatars 前綴，供管理員發現孤兒檔案（B02-11 驗證可發現、可清理）。

## 4. B01 整合（跨線提醒）

- `anonymize_user` 簽名已改為三參數
`anonymize_user(p_user_id uuid, p_hmac_key text, p_key_version int default 1)`
（0009；一參數舊版已 DROP）。Edge Function 以
`rpc("anonymize_user", { p_user_id, p_hmac_key, p_key_version})` 呼叫，
金鑰取自 Edge Function Secrets `AUDIT_HMAC_KEY`（版本號
`AUDIT_HMAC_KEY_VERSION`，預設 1）；缺金鑰或版本號無效時，
在任何刪除寫入前即回 500 拒絕執行，不得 fallback 舊簽名或跳過假名化。
- 假名算法與 0009 的 `audit_pseudonym` 一致
（HMAC-SHA256，WebCrypto 算出，格式 `psn:v<版本>:<64 位 hex>`）；
稽核寫入／查詢一律用假名：步驟 6 以 `target_pseudonym` 查詢
`account_deleted`（不再以 `target_id`＝原始 UUID 判斷，見 B01 §9.3）；
頭像失敗稽核（`avatar_delete_failed`，新動作名，見 §8）與手動清理稽核
皆以假名為目標，不寫原始 UUID。
- 本地測試以測試金鑰 `'test-only-key'`／版本 1 驗證：
無金鑰 anonymize 以金鑰守衛拒絕（B02-12）；`account_deleted` 稽核
以假名呈現、target_id 為 NULL（B02-12）；手動清理以錯誤假名拒絕
（B02-09，`INVALID_PSEUDONYM`）。
- 部署前置：Supabase Dashboard → Edge Functions → Secrets 須設定
`AUDIT_HMAC_KEY`（與 Vault／回填所用金鑰同一把、同一版本號）；
金鑰絕不寫進程式碼、文件或聊天。

## 5. 測試結果

測試庫：隔離庫 `chasing_test_b02`（PostgreSQL 17.12，port 5433，socket /tmp），
明確 migration 清單 0001–0010（0009 含 B01；0011／0012 屬其他線，不套用），
再加 00-setup／00b／02a／02b／03b。建庫腳本見 /tmp/b02/build-b02.sh
（明確檔名清單，不用 glob）。

### 5.1 新測試 dbtest/13-b02-tests.sql：18／18 PASS

| 編號 | 覆蓋 | 結果 |
| --- | --- | --- |
| B02-01 | 再驗證過期 11 分鐘／缺失／未來 5 分鐘皆以 REAUTH_REQUIRED 拒絕（閾值 10 分鐘） | PASS |
| B02-02 | 建立任務：started，attempts=1 | PASS |
| B02-03 | 非法轉換／狀態衝突／階段不一致皆被拒，任務仍停在 started | PASS |
| B02-04 | 完整推進 started→sessions_revoked→anonymized→auth_deleted→avatar_cleaned→completed，四階段皆 done、時間戳齊全、頭像快照 2 條 | PASS |
| B02-05 | 同一冪等鍵重放回 completed、不建新任務（E 的任務仍為 1 筆） | PASS |
| B02-06 | 刪除進行中：F 的收藏／關注／改 profiles／發帖／發起對話皆被明確拒絕；他人 A 寫入不受影響；錯誤訊息無結構資訊 | PASS |
| B02-06b | service_role 豁免（anonymize／管理流程不受守衛擋） | PASS |
| B02-07 | 不同冪等鍵的並行刪除請求以 DELETION_IN_PROGRESS 拒絕 | PASS |
| B02-08 | 雙會話並行競態：會話1建任務成功，會話2被建議鎖序列化後以 DELETION_IN_PROGRESS 拒絕；G 的任務僅 1 筆 | PASS |
| B02-09 | 失敗→同一鍵重試恢復（attempts=2）→頭像失敗轉 avatar_pending_manual→手動清理完成：他人／快照外路徑被拒，錯誤假名被拒，正確路徑＋假名完成且補 avatar_manual_cleanup 稽核 1 筆（目標為假名、無原始 UUID），錯誤碼保留 | PASS |
| B02-10 | 重試有界：同一鍵第 3 次重試以 MAX_ATTEMPTS_EXCEEDED 拒絕（上限 3）；新鍵可開新任務；頭像 avatar_attempts=3 超限以 AVATAR_MAX_ATTEMPTS_EXCEEDED 拒絕 | PASS |
| B02-11 | 頭像路徑驗證：自己路徑通過，他人前綴／絕對／遍歷／巢狀／空檔名／首尾空白皆拒；伺服器端派生只回自己 2 條；孤兒前綴可發現、可清理；非 service_role 查路徑被拒 | PASS |
| B02-12 | F-12 本地模擬：無金鑰 anonymize 以金鑰守衛拒絕；撤銷前寫入的帖子經 anonymize 處理、無殘留參照；account_deleted 稽核以假名呈現；重複 anonymize 以「找不到使用者檔案」拒絕（冪等信號）；任務經 auth_deleted→avatar_cleaned→completed | PASS |
| B02-12b | 殘留 JWT 寫入被 DB 守衛擋下：i2 任務在 sessions_revoked 時，收藏與訊息寫入皆被拒 | PASS |
| B02-13 | Auth 刪除不受任務列阻擋（無外鍵）；刪 Auth 後 H 的 completed 任務列仍留存供稽核 | PASS |
| B02-14 | 普通使用者讀刪除任務表為 0 列；查他人刪除狀態回 false（不洩漏）；tester 呼叫 start_deletion_job 以 42501 拒絕；另以 anon／authenticated 直接探測皆 42501 | PASS |
| B02-15 | advance 任務不存在回 JOB_NOT_FOUND，使用者不符回 USER_MISMATCH | PASS |
| B02-16 | failed 終態任務不得再以 advance 推進（STATUS_CONFLICT） | PASS |

修復過程中的兩個真缺陷（皆已修復並重測通過，見 §7）：
- B02-09 初版 FAIL：轉入 `avatar_pending_manual` 時錯誤碼被 UPDATE 的
CASE 清掉（只在 `failed` 與 `completed` 時保留）。已修：`failed` 與
`avatar_pending_manual` 轉換皆寫入錯誤碼，`completed` 時保留。
- B02-11 初版 FAIL：首尾含空白的檔名通過驗證。已修：`validate_avatar_path`
與 Edge Function TS 版皆加首尾空白拒絕。

### 5.2 回歸套件（同一隔離庫，0010 套用後重跑；階段 A 基線 126／126）

| 套件 | 結果 |
| --- | --- |
| 03 RLS＋03c（R-01～R-55） | 54／54 PASS |
| 05 授權（G-01～G-09） | 9／9 PASS |
| 06 S0（S0-00～S0-08） | 9／9 PASS |
| 07 S2（R-56～R-70） | 15／15 PASS |
| 08 第 6 輪（R-71～R-85、G-10～G-14） | 19／20 PASS，僅 R-85 FAIL（見下方） |
| 09 第 6 輪第二輪（R-86～R-90、G-15～G-16） | 7／7 PASS |
| 10 第 6 輪第三輪（R-91～R-102） | 12／12 PASS |
| 04 並行（C3 訊息上限） | PASS（上限守住 10 條，第二會話被拒） |

合計 125／126 PASS。唯一 FAIL 為 **R-85**（SECURITY DEFINER 函數清單
不符）：實測清單 10 個，較階段 A 核准的 4 個多出本輪新增的 6 個
（見 §5.3）。這是預期清單未更新所致，非行為回歸；依跨線提醒，
由協調員在合併時統一更新 R-85，本輪不改 R-85。

### 5.3 本輪新增的 SECURITY DEFINER 函數清單（供合併時核對 R-85）

| 函數 | 用途 |
| --- | --- |
| `start_deletion_job(uuid, text, timestamptz, int)` | 建立／恢復刪除任務（冪等入口，第 1 步） |
| `advance_deletion_job(uuid, uuid, text, text, text, text, text, text, int, text[])` | 條件 UPDATE 推進刪除任務（防並行競態） |
| `mark_avatar_manual_cleaned(uuid, uuid, text[], text)` | 管理員手動清理頭像後結案（S0-L4 人工路徑） |
| `avatar_paths_for_user(uuid)` | 伺服器端派生的頭像路徑清單（S0-L4） |
| `list_orphan_avatar_prefixes()` | 孤兒頭像前綴清單（S0-L4 發現路徑） |
| `is_user_deletion_in_progress(uuid)` | 刪除進行中查詢（供刪除守衛觸發器使用） |

非 SECURITY DEFINER（不列入 R-85 清單）：
`guard_deletion_in_progress()`（觸發器守衛，須依呼叫者身份判斷豁免）、
`validate_avatar_path(uuid, text)`（純格式驗證，不讀資料）。

### 5.4 TypeScript 檢查

- 本機無 deno（`deno: command not found`），`deno check` 為 **NOT RUN**，
不得冒充。部署前須以 deno check 驗證。
- 以 `npx tsc --noEmit --skipLibCheck` 做的部分檢查：除環境相關的兩類
錯誤外無其他錯誤——`Cannot find module 'jsr:@supabase/supabase-js@2'`
與 `Cannot find name 'Deno'`（無 Deno 工具鏈即無法解析，屬預期）。
此檢查不等同 `deno check`，僅證明檔案無語法錯誤、自身程式碼無型別錯誤。

## 6. REMOTE TEST REQUIRED 清單

以下一律未在遠端驗證，須遠端套用 0001–0010＋部署 Edge Function 後執行，
不得標記 PASS：

- **Edge Function 部署與端到端刪除（T-V02-03、T-S0-02）**：註冊→再驗證→
呼叫 delete-account→六步完成→舊 session 失效、公開內容顯示
「已刪除的使用者」、頭像檔案消失、重複刪除被拒（草稿 01／02 的
R-B01～R-B05、V-B01～V-B04 須逐項核對）。
- **T-S0-02 遠端部分（F-12）**：anonymize 後、刪 Auth 前有新寫入的情境——
驗證第 2 步撤銷 session 後新寫入被拒；人工模擬殘留參照使刪 Auth 失敗時，
驗證重試流程（清理殘留參照→重呼叫刪除→anonymize「已匿名化」視為成功→
刪 Auth 成功），且全程不重跑 anonymize。本地可驗部分見 B02-12／B02-12b。
- **再驗證信號刷新**：`amr`／`last_sign_in_at` 是否在 `signInWithPassword`
重新驗證時刷新；若不刷新，須改以 Edge Function 內直接驗證密碼的方式處理，
不得放寬為信任前端時間。
- **Session 撤銷的實際行為**：`admin.signOut(jwt, 'global')` 是否撤銷全部
refresh token；舊 access token 撤銷後 `getUser` 是否仍成功（見 §2.4 限制）。
- **Supabase JS Admin API 方法名**：`auth.admin.signOut`、`auth.admin.deleteUser`、
`auth.admin.getUserById` 的實際簽名與行為以部署時 supabase-js 版本為準。
- **頭像本體刪除驗證（V-B01）**：見 §3 驗證限制——須以檔案 URL／Storage API
再確認檔案本體已刪，不能只看 list 為空。
- **AUDIT_HMAC_KEY 部署**：Edge Function Secrets 須設定與 Vault／回填同一把
金鑰及版本號；缺金鑰時刪除應 fail-closed（回 500、不做任何寫入）。
- **WebCrypto 假名與 DB 假名一致性**：Edge Function 算出的
`psn:v<版本>:<hex>` 須與 `audit_pseudonym` 算出的同一假名逐字一致
（同一使用者＋同一金鑰＋同一版本），否則步驟 6 的稽核查詢會誤判缺失而重複寫入。
- **登入後半完成狀態行為（R-B03）**：anonymize 已執行、Auth 仍在時重新登入，
應看不到個人資料、私人表為空、公開內容顯示「已刪除的使用者」。
- **並行刪除請求（R-B04）**：同一帳號同時發起兩次 delete-account 呼叫，
第二次回 `DELETION_IN_PROGRESS`，最終只刪一次（DB 層見 B02-07／B02-08）。

## 7. 剩餘風險／阻斷項／跨線發現

1. **守衛 CASE 缺陷（B04 指出，本輪已修復並重測通過）**：
初版 `guard_deletion_in_progress` 以單一 CASE 表達式參照各表 `NEW` 欄位，
PL/pgSQL 首次執行即按觸發表型別解析全部欄位，任一表皆報
`record "new" has no field "user_id"`（B04 已在維護庫最小重現驗證）。
修復：改為 `TG_TABLE_NAME` IF／ELSIF 分支（見 migration 0010 註解）。
驗證：最終重建後夾具與全部基線套件的 tester 寫入皆通過，
B02-06／B02-12b 另驗證刪除進行中的寫入仍被拒。跟進提醒收到時，
修復已在檔案內，本輪在最終重建中重新驗證並記於此。
2. **測試腳本不得用 glob 展開 migration 目錄（B04 提醒）**：
本輪第一版建庫曾以 `supabase/migrations/*.sql` 展開，誤套用其他線的
0011／0012；建庫腳本已改為明確檔名清單 0001–0010（/tmp/b02/build-b02.sh）。
另：該次 glob 建庫中 S0 曾報 `function hmac(text, bytea, unknown) does not exist`
而失敗；改回明確清單 0001–0010 後 S0 為 9／9 PASS，未再現。
該 hmac 失敗是否由 0011／0012 引起未確診（兩檔皆無 hmac 呼叫，見 grep），
屬其他線範圍，本輪不修、不深究，請協調員／相關線別核查。
3. **R-85 預期清單待協調員統一更新**（見 §5.2／§5.3）。
4. **舊 JWT 在到期前仍可能通過簽名驗證**（見 §2.4）：DB 守衛為第二道防線，
但「刪除進行中」狀態依賴任務列存在；若任務列被異常刪除，守衛即失效。
任務列只准 service_role 寫入，普通使用者無權刪除，風險為低。
5. **頭像 list 驗證的限制**（見 §3）：anonymize 已刪 storage.objects 列，
list 為空不能單獨證明檔案本體已刪；以 `remove()` 回傳為主要信號。
6. **Edge Function 未部署、未以 deno check 驗證**（見 §5.4）；
部署前須設 `AUDIT_HMAC_KEY`／`AUDIT_HMAC_KEY_VERSION` Secrets。
7. **正式遠端 migration 仍待使用者另行批准**；本輪不做遠端寫入、不索取密碼。
8. **發現的其他線範圍事項，不自行修**：0009 的 `audit_pseudonym` 與
`anonymize_user` 三參數版屬 B01，已按其成果文件 §9.3 整合（見 §4）；
0011（S0-L6）與 0012（F-17）屬其他線，未納入本輪建庫與測試。

## 8. 待合併文件文字

### 8.1 管理員手動清理頭像步驟（供併入手冊，S0-L4）

```text

前置：刪除任務狀態為 avatar_pending_manual（或帳號已刪、audit_log 有
avatar_delete_failed 紀錄）。待清理路徑以前端不可見的任務快照為準：
以 service_role 在 Dashboard SQL Editor 查詢：
select avatar_paths, error_detail from public.account_deletion_jobs
where user_id = '<被刪帳號 UUID>' order by created_at desc limit 1;
（avatar_paths 即為待清理的相對路徑清單，皆為 avatars/<user_id>/ 下的檔案；
絕不清理快照外的任意路徑。）
步驟：
1. Dashboard → Storage → avatars bucket，依上述快照逐一刪除殘留檔案。
只能刪除 avatars/<被刪帳號 UUID>/ 前綴下的檔案；其他使用者的檔案
絕對不得刪除（路徑前綴不符即停下，先核對帳號是否正確）。
2. 刪後驗證：在 Storage → avatars bucket 搜尋該帳號前綴，確認已無物件；
或以 service_role 查詢：
select count(*) from storage.objects
where bucket_id = 'avatars' and name like '<被刪帳號 UUID>/%';
（預期 0；注意：anonymize 已刪 storage.objects 資料列，此查詢為 0
不代表檔案本體已刪，須以第 1 步的 Storage 畫面為準。）
3. 結案：以 service_role 呼叫（Dashboard SQL Editor）：
select public.mark_avatar_manual_cleaned(
'<任務 id>', '<被刪帳號 UUID>',
array['<已刪的相對路徑>',...],
public.audit_pseudonym('<被刪帳號 UUID>', '<HMAC 金鑰>', <版本號>));
（金鑰由管理員在 Dashboard 以參數傳入，不得寫進文件或聊天；
路徑須在任務快照內，否則回 INVALID_AVATAR_PATH；
假名格式錯誤回 INVALID_PSEUDONYM。）
成功回傳 ok=true、status=completed，並補一筆 audit_log
（動作 avatar_manual_cleanup，目標為假名化識別碼）。
4. 若第 3 步回 STATUS_CONFLICT（任務已不在 avatar_pending_manual），
先查任務現況再處理，不得重複結案。
孤兒檔案發現（無任務列可查時）：以 service_role 呼叫
select * from public.list_orphan_avatar_prefixes();
列出的前綴為無對應 auth.users 列的 avatars 物件，發現即按上述步驟清理，不等 90 天。
```

### 8.2 A02-EDGE-FUNCTION.md 更新文字（供協調員併入）

```text
§2.2 第 3 步（簽名更新，B01）：anonymize_user 簽名已改為三參數
anonymize_user(p_user_id uuid, p_hmac_key text, p_key_version int default 1)
（0009；一參數舊版已 DROP）。delete-account Edge Function 呼叫時須由
Edge Function Secrets（AUDIT_HMAC_KEY／AUDIT_HMAC_KEY_VERSION）取出金鑰
與版本號傳入；不傳金鑰會在金鑰守衛處失敗，刪除不會執行（fail-closed）。
不得 fallback 舊簽名或跳過假名化。
§2.2 第 1 步（再驗證閾值定案，STAGE-B-PREP.md §6 第 4 項）：再驗證有效期
閾值為 10 分鐘（Edge Function 以 JWT amr 或 last_sign_in_at 判定；
伺服器端信號為準，前端自稱的時間不採信）。
§2.2 第 5 步（補充）：頭像路徑只用伺服器端派生的快照
（anonymize 前以 avatar_paths_for_user 取，另與 anonymize 回傳的
storage_paths_to_delete 合併）；檔名不得首尾含空白（與 migration 0010
的 validate_avatar_path 同規則）。刪後 list 驗證可能因 anonymize 已刪
storage.objects 列而恆為空，不能單獨證明檔案本體已刪；以 remove()
回傳為主要成功信號，遠端驗收須以檔案 URL／Storage API 再確認。
§2.2 第 6 步（補充）：anonymize 已寫入 account_deleted 稽核（目標為
假名化識別碼）；Edge Function 只確認該筆存在（以 target_pseudonym 查詢），
缺失才補一筆，絕不重複寫入。
§2.5（補充）：頭像刪檔失敗的 audit_log 動作名為 avatar_delete_failed
（目標為假名化識別碼，失敗原因與待清理路徑記在刪除任務列的
error_detail／avatar_paths）；管理員人工清理的 audit 動作名為
avatar_manual_cleanup（見 §8.1 手冊）。
§2.6（補充）：刪除狀態記錄在獨立小表 account_deletion_jobs（migration 0010），
整體狀態＋四個分階段狀態＋嘗試次數＋錯誤碼＋時間戳；狀態轉換以條件
UPDATE（行鎖）防並行競態；任務層級重試上限 3 次、頭像重試上限 2 次，
超過轉人工處理。刪除期間寫入守衛（guard_deletion_in_progress）覆蓋
13 張表的 INSERT／UPDATE；殘留 JWT 的寫入由 DB 層守衛擋下（見 B02 成果文件 §2.4）。
```

### 8.3 TEST_PLAN.md 新增測試編號（供協調員併入）

```text
T-B02-01～T-B02-18（B02＋B03 本地可驗部分，對應 dbtest/13-b02-tests.sql
的 B02-01～B02-16＋B02-06b／B02-12b；B02-08 為雙會話並行競態）：
刪除狀態機轉換、冪等重放、刪除期間寫入被拒、並行刪除請求只成功一次、
頭像路徑驗證（偽造他人路徑被拒、任意路徑被拒）、重試次數有界、
F-12 競態情境（本地可驗部分）、管理員手動清理、RLS／RPC 權限。
遠端部分見 §6 REMOTE TEST REQUIRED 清單（T-S0-02／T-V02-03 遠端驗收）。
T-REV-22（回歸）：R-85 SECURITY DEFINER 函數清單預期值更新——
加入本輪新增的 6 個函數（見 B02 成果文件 §5.3），由協調員在合併時統一更新。
```
