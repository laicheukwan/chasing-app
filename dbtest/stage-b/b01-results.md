# B01 成果文件 — Audit Log 假名化識別碼（S0-L3）

> 任務：V02-SEC-06 階段 B 之 B01（第一層：開發）。分支 v0.2-accounts-sync，
> HEAD 06f76b39（任務開始時核對；本輪未推送、不碰 main、不合併）。
> 測試環境：本機 PostgreSQL 17.12，隔離庫 chasing_test_b01（port 5433，socket /tmp）；
> 共用庫 chasing_test 未動（重跑後仍為 126/126，見 §4）。
> 完整執行日誌：dbtest/stage-b/b01-final.log（最後一次全量重跑）。

## 1. 改了哪些檔案

| 檔案 | 性質 | git hash-object SHA | 行數 |
| --- | --- | --- | --- |
| supabase/migrations/20261202000009_audit_pseudonym.sql | 新增（migration 0009，B01 專用） | `2ec40c1f11cc1b63f4dd583f78ea6bca6c01c280` | 539 |
| dbtest/12-b01-tests.sql | 新增（B01 測試，10 案例／19 斷言） | `5527f885b7c7f890c8eb9ed5196f8dda44117439` | 421 |
| dbtest/rebuild-b01.sh | 新增（隔離庫建庫＋回歸腳本） | `a535d8b6a409b1653d8c404a909c263170582207` | 149 |
| dbtest/06-s0-tests.sql | 修改（僅 S0-L3 相關斷言同步更新，見 §5） | `d6efc6bee5a8b709f9508fccaa3479bac36844de` | — |
| dbtest/stage-b/b01-final.log | 新增（最後一次全量重跑的原始輸出） | `35393a7f1d8e1f7cf7b42c060fa8a6000622e208` | — |

未動：DECISIONS.md、TEST_PLAN.md、TODO_LIST.md、CHANGELOG.md、HANDOFF.md、
ROLLBACK.md、ARCHITECTURE.md、PRODUCT.md、REMOTE_APPLY.md、STAGE-B-PREP.md、
0001–0008 migration、其他任務的檔案。需更新的文字見 §7「待合併文件文字」。

## 2. 設計決策

### 2.1 假名格式（STAGE-B-PREP.md §6 待確認事項 1 的定案）

- 格式：`psn:v<金鑰版本>:<64 位小寫 hex>`，共 71 字元。
  例：`psn:v1:2b017e90…`（hex 為 HMAC-SHA256 輸出）。
- 演算法：`HMAC-SHA256(使用者 UUID 字串, 金鑰)`，pgcrypto `hmac()`。
  同一使用者＋同一金鑰＋同一版本 → 假名穩定一致，稽核鏈可追溯；
  不同金鑰或不同版本 → 假名不同（B01-02／B01-03 驗證）。
- **不用 UUID 格式**：UUID 形假名與真實使用者 UUID 無法區分，查詢時易被
  誤認為可直接關聯帳號的識別碼，也可能被誤 join 回 auth.users；
  `psn:` 前綴使「已假名化」狀態一目了然。現有查詢改以假名欄位查詢，
  不改既有 UUID 欄位的型別與索引。
- **不用無金鑰雜湊**：md5(user_id)／sha256(user_id) 可被任何人重算，
  UUID 空間可枚舉，等同明文；本設計明令禁止（B01-04 驗證假名不等於
  md5／sha256 無金鑰雜湊、不含原始 UUID 子字串、非 UUID 格式）。
- 函數：`public.audit_pseudonym(p_user_id uuid, p_hmac_key text, p_key_version int default 1)`。
  金鑰為空或版本 < 1 即拋錯；EXECUTE 只授予 service_role。
- 誠實表述：假名化資料仍可能屬於個人資料（持有金鑰者可由假名反推對應帳號），
  文件與註解中絕不宣稱「完全匿名化」；對外一律寫「假名化處理」。

### 2.2 金鑰注入與存放（S0-L3 要求 2）

- 注入方式：**參數傳入**。`anonymize_user(p_user_id, p_hmac_key, p_key_version)`、
  `backfill_audit_pseudonyms(p_hmac_key, p_key_version)`、
  `audit_pseudonym(p_user_id, p_hmac_key, p_key_version)` 的金鑰皆為呼叫參數，
  由呼叫方（service_role／Edge Function）傳入。
- **無預設金鑰、無 fallback 明文**：`p_hmac_key` 預設為 NULL（＝未提供，
  不是預設金鑰）；未提供即拋錯拒絕執行（B01-09c／B01-09d 驗證）。
  金鑰絕不寫死在 migration 檔、絕不上 GitHub、絕不寫進任何檔案；
  本輪測試只用明顯的測試值 `'test-only-key'`／`'another-test-key'`。
- 存放建議：Supabase Vault（建議，可版本化保管）或 Edge Function Secrets
  （`AUDIT_HMAC_KEY`）；二選一，不得同時寫進程式碼或文件。
  資料庫內絕不存金鑰明文。
- 函數內不存金鑰：`audit_pseudonym` 為無狀態純函數，每次呼叫皆須傳入金鑰。

### 2.3 金鑰輪換方案（金鑰版本欄位設計）

- 版本欄位：audit_log 新增 **兩個**版本欄位——`actor_pseudonym_key_version`、
  `target_pseudonym_key_version`（各與該側假名成對出現，CHECK 約束強制）。
  分兩欄的原因：同一列的行為人與目標可能是不同使用者、在不同時間、
  不同金鑰版本下被刪除，單一版本欄無法同時記錄兩側。
  假名字串本身亦內嵌版本（`psn:v<版本>:`），欄位與字串互為備援。
- 輪換流程：新金鑰以新版本號部署（例如 v1 → v2），新寫入的假名一律用新版本；
  舊列保留舊假名與舊版本號，**不重寫**。
- 輪換後舊假名可追溯：管理員持舊金鑰可重新算出同一假名來查詢；
  舊金鑰須與新金鑰並存保管至舊假名不再需要追溯為止。
- 限制（已寫入 migration 註解）：帳號刪除後原始 UUID 已移除，舊假名無法再由
  原始 UUID 重新算出新版本假名（無從重算），故輪換絕不改寫既有假名；
  跨版本對照須同時持有新舊金鑰，此為設計取捨，非缺陷。
- 金鑰遺失：舊假名無法再由使用者 UUID 算出，只能以假名本身查詢；
  稽核鏈不斷（假名仍穩定對照同一帳號的各筆紀錄），但失去「由帳號反查其假名」
  的能力。金鑰須備份保管，不得單點存放。

### 2.4 刪除後連結處理（S0-L3 要求 3）

- `anonymize_user` 步驟 (6c) 改為假名（取代 0008「target_id 保留原始 UUID」的舊設計）：
  - 行為人側：`actor_id` 置 NULL，寫入 `actor_pseudonym`（HMAC 假名）＋版本號。
  - 目標側：只有 `target_type = 'user'` 的目標才指向使用者 UUID，此類列的
    `target_id` 置 NULL，寫入 `target_pseudonym`（同一假名）＋版本號；
    `target_type` 為 posts 等其他類型的列，其 `target_id` 不是使用者識別碼，絕不動。
  - 雙側同一假名，稽核鏈可追溯；原始 UUID 連結已移除（B01-05 全表掃描驗證為 0 筆）。
- 步驟 (9)：`account_deleted` 紀錄不再寫原始 UUID——`target_id` 置 NULL、
  `target_pseudonym` 寫入假名；刪除流程本身的稽核紀錄仍可追溯
  （管理員持金鑰算出同一假名即可查到本筆紀錄）。
- 回傳值的 `user_id` 仍為原始 UUID：回傳只給 service_role 呼叫方
  （Edge Function 須以此 UUID 刪除 Auth 帳號與 Storage 檔案），不寫入 audit_log。
- 既有列回填（STAGE-B-PREP.md §6 待確認事項 1 的定案）：0009 套用時**不自動回填**
  （回填須金鑰，migration 執行時無金鑰可用）；新增冪等 helper
  `public.backfill_audit_pseudonyms(p_hmac_key, p_key_version)`（只准 service_role），
  由管理員／Edge Function 在套用後另行執行。回填範圍：全部 `actor_id` 非空的列，
  以及 `target_type = 'user'` 且 `target_id` 非空的列；非 user 目標絕不動；
  已假名化的列自動跳過，重跑安全（B01-10 驗證重跑 0／0）。
  未回填前，既有列仍保留原始 UUID（管理員唯讀、不對外暴露），為已知過渡狀態，
  須在回填完成後才算關閉。
- 不變量（CHECK 約束，寫入即強制）：每一側「原始 UUID 與假名互斥」
  （`actor_id` 與 `actor_pseudonym` 不同時有值，target 側亦然）；
  假名與版本號成對出現；假名字串符合 `^psn:v[0-9]+:[0-9a-f]{64}$`。

### 2.5 存取控制核查（S0-L3 要求 4）

- 核查結果：現況已足夠，**無缺口、未新增放寬政策**。
  0005 政策「audit_log 僅管理員可讀」（`using (public.is_admin())`）＋
  0007 授權：一般使用者經 Data API 讀 audit_log 恆為空（R-34，
  B01-06／06b／06c 在假名化紀錄存在後重驗仍為空）；寫入無政策即被拒（R-33）。
  新假名欄位與新函數同受此政策保護；新函數 EXECUTE 只授予 service_role。
- 新索引：`idx_audit_log_actor_pseudonym`、`idx_audit_log_target_pseudonym`，
  供管理員以假名查稽核鏈。

### 2.6 內容限制核查（S0-L3 要求 5）

- 核查結果：`mask_contact_on_write` **未覆蓋** audit_log（只處理 posts／reviews／profiles），
  已補強——新增觸發器 `trg_audit_log_no_contact`（BEFORE INSERT OR UPDATE）：
  `action`／`target_type` 一旦含可識別的郵箱／手機（以 `redact_pii` 比對），
  即明確拒絕寫入（不靜默遮罩——稽核紀錄不得被觸發器改寫原意）。
  B01-08／08b 驗證含手機／郵箱的寫入被拒，正常寫入放行（B01-08c）。
- 結構性保障：audit_log 本無自由文字欄位（只有 actor_id／action／target_type／
  target_id），密碼／token／完整聯絡方式無處可存；既有寫入路徑只有
  anonymize_user 步驟 9（action／target_type 為固定字串）與管理員手動寫入。
- 限制：此為 best-effort 檢查（與 redact_pii 同等範圍），不得對外宣稱已完全消除
  所有個人識別資訊。

### 2.7 其他實作要點

- `anonymize_user` 簽名改為 `(p_user_id uuid, p_hmac_key text default null, p_key_version int default 1)`；
  舊的一參數版 `anonymize_user(uuid)` 已在 0009 內以 `DROP FUNCTION` 明確刪除
  （PostgreSQL 的 CREATE OR REPLACE 只取代相同簽名，不先 DROP 會殘留舊版、
  繼續以原始 UUID 寫入 audit_log）。舊呼叫仍可解析（預設 NULL），但 service_role
  不帶金鑰呼叫會在守衛處被拒（fail-closed）。**A02 Edge Function 呼叫時須改傳金鑰**
  （見 §7 待合併文字）；V0.2 部署前須完成此改動，否則刪除流程會在金鑰守衛處失敗。
- 本檔**不新增 SECURITY DEFINER 函數**：新函數只准 service_role 執行，service_role
  本就有全部權限，無須 definer；且 08 回歸 R-85 斷言 SECURITY DEFINER 函數恰為
  核准的 4 個，新增 definer 會破壞基線。觸發器守衛函數亦為非 definer
  （呼叫 redact_pii 須 service_role 權限；非 service_role 寫入會因權限不足而失敗，
  fail-closed，不會繞過檢查）。
- pgcrypto：與 Supabase 一致裝進 `extensions` schema
  （`create schema if not exists extensions; create extension if not exists pgcrypto with schema extensions;`）；
  函數以 `set search_path = public, extensions` 呼叫 `hmac()`。
  注意：pgcrypto 的 `hmac` 要求資料與金鑰皆為 bytea，須以 `convert_to(..., 'UTF8')` 轉碼
  （首輪測試即因此報 `function hmac(text, bytea, unknown) does not exist`，已修正）。

## 3. 測試結果

### 3.1 新測試（dbtest/12-b01-tests.sql，10 案例／19 斷言）

執行環境：chasing_test_b01（0001–0009＋夾具＋基線），
`PGHOST=/tmp PGPORT=5433 psql -d chasing_test_b01 -U service_role -f dbtest/12-b01-tests.sql`
（經 dbtest/rebuild-b01.sh 全量重跑）。

| 案例 | 內容 | 結果 |
| --- | --- | --- |
| B01-01 | 同一 user_id＋同一金鑰 → 假名穩定一致；格式 `psn:v1:<64 位 hex>`；與獨立 HMAC-SHA256 驗算（不經函數、直接呼叫 pgcrypto）相符 | PASS |
| B01-02 | 不同金鑰 → 假名不同 | PASS |
| B01-03 | 不同金鑰版本 → 假名前綴與雜湊皆不同（v2 前綴正確） | PASS |
| B01-04 | 假名無法逆推：不含原始 UUID 子字串；hex ≠ md5(UUID)、≠ sha256(UUID) 無金鑰雜湊；非 UUID 格式 | PASS |
| B01-05 | 刪除 E 後：全表掃描 actor_id／target_id 原始 UUID 皆 0 筆；假名保留且雙側一致；非 user 目標（帖子）未動；account_deleted 以假名留痕 | PASS |
| B01-06／06b／06c | authenticated（tester 模擬）／anon／authenticated 角色讀 audit_log 皆為空 | PASS ×3 |
| B01-07／07b | 管理員讀到 7 筆、其中假名化 6 筆；service_role 讀到 7 筆 | PASS ×2 |
| B01-08／08b／08c | 含手機的 action 被拒；含郵箱的 target_type 被拒；正常寫入放行（已清理） | PASS ×3 |
| B01-09／09b | tester 呼叫 audit_pseudonym／backfill_audit_pseudonyms 被拒（42501） | PASS ×2 |
| B01-09c | service_role 不帶金鑰呼叫 anonymize_user(F) 被拒（金鑰守衛），且 F 的 profiles 仍在（未刪一半） | PASS |
| B01-09d／09e | audit_pseudonym 金鑰為空被拒（無預設金鑰、無 fallback）；版本 0 被拒 | PASS ×2 |
| B01-10 | 回填 helper：H 雙側＋夾具舊列皆假名化，非 user 目標保留；重跑 0／0（冪等） | PASS |

**新測試合計：19 PASS／0 FAIL。**

### 3.2 回歸套件（同一隔離庫重跑，0001–0009）

| 套件 | 結果 |
| --- | --- |
| RLS 03＋03c（R-01～R-55） | 54 PASS／0 FAIL |
| 授權 05（G-01～G-09） | 9 PASS／0 FAIL |
| S0 06（S0-00～S0-08） | 9 PASS／0 FAIL |
| S2 07（R-56～R-70） | 15 PASS／0 FAIL |
| 第 6 輪 08（R-71～R-85） | 15 PASS／0 FAIL |
| 第 6 輪 08（G-10～G-14） | 5 PASS／0 FAIL |
| 第 6 輪第二輪 09（R-86～R-90） | 5 PASS／0 FAIL |
| 第 6 輪第二輪 09（G-15～G-16） | 2 PASS／0 FAIL |
| 第 6 輪第三輪 10（R-91～R-102） | 12 PASS／0 FAIL |
| 並行 04（C3 上限） | 通過：C3 中 A 的訊息數＝10，第二會話被守衛拒絕 |

**回歸合計：126 PASS／0 FAIL，與階段 A 完整基線 126／126 一致，無回歸。**
全庫 test_results 共 145 項（126＋19），FAIL＝0。
共用庫 chasing_test 未動（唯讀核查仍為 126/126）。

### 3.3 執行過程中的真實失敗與修正（皆已重跑通過，不隱藏）

1. 首輪：`function hmac(text, bytea, unknown) does not exist`——pgcrypto 的 hmac
   要求資料與金鑰皆為 bytea。修正：兩側皆 `convert_to(..., 'UTF8')`
   （migration 0009 與 B01-01 獨立驗算同步修正）。當時 S0-00～S0-03／S0-06～S0-08
   連帶失敗（anonymize 內部呼叫失敗），修正後全數通過。
2. 首輪：R-85 失敗——因重建腳本初版以 glob 套用目錄內全部 migration，
   含平行工作線新增的 0010–0012（S0-L5／S0-L6／F-17），其 SECURITY DEFINER
   函數使 R-85「恰為核准的 4 個」斷言失敗。此失敗**非 B01 造成**（0009 未新增
   任何 SECURITY DEFINER 函數）。修正：rebuild-b01.sh 改為只套用 0001–0009
   明確清單（見 §6）；R-85 恢復通過。
3. B01-01 獨立驗算曾報 `function hmac(bytea, bytea, unknown) does not exist`——
   測試區塊預設 search_path 不含 extensions。修正：驗算式改寫
   `extensions.hmac(...)` 全名；函數本身以 `set search_path` 解析，不受影響。
4. 並行測試初版未執行——rebuild-b01.sh 的 sed 複本把 `PGDATABASE=chasing_test`
   換了兩次（`chasing_test_b01_b01`，第二個表達式重複替換已替換的字首）。
   修正：刪除多餘的第二個替換表達式；重跑後 C3＝10、第二會話被拒。
5. rebuild-b01.sh 另修一處 shell 陷阱：glob 不可在變數賦值右側展開
   （賦值不做路徑展開），migration 迴圈改為 `for m in <glob>` 寫法。

## 4. 測試環境與隔離說明

- 叢集：/var/lib/postgresql/testdata（與其他工作線共用），port 5433，socket /tmp，
  PostgreSQL 17.12；叢集啟動時已在執行中，未重建叢集。
- 隔離庫：chasing_test_b01（owner service_role）。**未跑 dbtest/rebuild-pg17.sh**，
  共用庫 chasing_test 未動（唯讀核查：126/126 PASS，與階段 A 基線一致）。
- 建庫腳本：dbtest/rebuild-b01.sh——照 rebuild-pg17.sh 流程（00-setup →
  migrations → 00b → 02a → 02b → 03b → 基線套件 → 並行 → B01），但：
  (a) DB 名改為 chasing_test_b01；(b) 測試檔以 /tmp/b01/sql 複本執行，
  複本只把 `chasing_test` 換成 `chasing_test_b01`，原檔不動；
  (c) 只套用 migrations 0001–0009（平行工作線的 0010＋不套用，見 §3.3 第 2 項）；
  (d) 並行腳本亦為 sed 複本（/tmp/b01/04-concurrency-b01.sh）。
- 角色：tester／service_role（bypassrls）／anon／authenticated（與 rebuild-pg17.sh 相同）。

## 5. 基線測試 06-s0-tests.sql 的同步更新（須獨立審查留意）

S0-L3 已批准的假名化方向**取代**了 0008／06 原先「account_deleted 保留原始 UUID」
的設計；06 的兩處斷言若不更新，B01 的驗收條件（要求 3）與基線會直接矛盾。
本次只改 06 中與此決策變更直接相關的 6 處，其餘斷言一字未動：

1. 四處 `anonymize_user('4444…')` 呼叫補傳測試金鑰 `'test-only-key'`
   （S0-04、S0-05、S0-00、S0-08；僅供測試）。
2. S0-05 的臨時授權／收回改為三參數簽名 `anonymize_user(uuid, text, int)`
   （一參數版已在 0009 內 DROP，舊簽名授權語句會報錯）。
3. S0-06：新增 `audit_log.target_id = D` 為 0 的檢查；PASS 文字改為
   「audit_log 的 actor／target 原始 UUID 連結已移除、改寫假名」
   （舊文字「target_id 保留 UUID 屬設計，不計」已刪除）。
4. S0-07：`account_deleted` 斷言改為 `target_id IS NULL AND target_pseudonym =
   audit_pseudonym(D, 'test-only-key', 1)` 為 1 筆；PASS 文字補「（假名化、無原始 UUID）」。
5. 檔頭補一行註解說明 0009 的簽名與假名化變更。

此為「因已批准決策變更而同步更新測試期望」，不是為掩蓋缺陷而放寬測試：
舊斷言本身就是被 S0-L3 取代的舊設計；新斷言更嚴格（要求原始連結為 0、
假名等於以測試金鑰算出的期望值）。請獨立審查 Agent 複核此判斷。

## 6. 其他任務範圍的發現（未自行修，僅記錄）

1. 平行工作線的 migrations 0010（account_deletion_jobs）、0011（log_retention）、
   0012（favorite_snapshots）新增 SECURITY DEFINER 函數
   （advance_deletion_job、avatar_paths_for_user、backfill_favorite_snapshots、
   cleanup_audit_logs、is_user_deletion_in_progress、list_orphan_avatar_prefixes、
   mark_avatar_manual_cleaned、start_deletion_job 等）——與 08 回歸 R-85
   「SECURITY DEFINER 函數恰為核准的 4 個」斷言衝突。實測：套用 0010–0012 後
   R-85 FAIL。B01 的重建腳本已排除 0010＋，故 B01 基線不受影響；
   但三線合併後 R-85 須由協調員／相關工作線同步更新（更新期望清單或收緊
   definer 使用），否則遠端套用後的回歸會失敗。此為跨線整合問題，不屬 B01。
2. `is_admin()` 的管理員標誌設定流程仍待確認（TEST_PLAN.md T-REV-19(c) F-18）——
   audit_log 的管理員唯讀政策依賴此函數；B01 只驗證政策本身，未觸及標誌設定流程。

## 7. REMOTE TEST REQUIRED（須真實 Supabase 才能驗證）

以下項目本機 stub 無法覆蓋，標 NOT RUN（絕不寫 PASS）：

1. **Vault／Edge Function Secrets 金鑰存放**：本機測試只用參數傳入測試金鑰；
   真實金鑰存入 Supabase Vault 或 Edge Function Secrets、Edge Function 讀取
   金鑰後呼叫 `anonymize_user`／`audit_pseudonym` 的端到端流程，須遠端驗證。
2. **遠端 migration 套用**：0009 在 chasing-dev 尚未套用（正式套用須使用者另行批准）；
   須在 Mac 上以重設後的新密碼執行 link → 備份 → dry-run → 套用（見 REMOTE_APPLY.md）。
   注意：遠端套用時 `create extension if not exists pgcrypto with schema extensions`
   預期為無操作（Supabase 預裝 pgcrypto 於 extensions schema），須在套用後唯讀核查
   `select extname from pg_extension where extname = 'pgcrypto'`。
3. **回填執行**：`backfill_audit_pseudonyms` 須在遠端 0009 套用後、以真實金鑰、
   service_role 身份另行執行；執行前須先 pg_dump 備份；執行後以唯讀查詢核查
   原始 UUID 殘留為 0（見下方待合併文字的核查 SQL）。
4. **真實 Data API 越權驗證**：B01-06／06b／06c 為本機 stub 驗證；遠端須以兩個
   獨立測試帳號 JWT＋訪客身份經 Data API 讀取 audit_log 重驗（對應草稿
   dbtest/stage-b/03-s0-l3-audit-pseudonym.sql 的 P-B01／P-B02）。
5. **A02 Edge Function 串接**：delete-account Edge Function 傳入金鑰呼叫
   `anonymize_user`、寫入 `account_deleted` 假名紀錄的端到端流程，須 A02 完成後驗證
   （T-V02-03／T-S0-02）。
6. **遠端 RLS／授權回歸**：0009 套用後，遠端須重跑等效於本機 03／05／06／07／08／09／10
   的驗收（見 dbtest/08-remote-acceptance.sql）。

## 8. 剩餘風險／阻斷項

1. **A02 呼叫簽名未同步**：`anonymize_user` 現須金鑰參數；A02 Edge Function
   （未實作）若仍按舊文件以一參數呼叫，service_role 會在金鑰守衛處失敗
   （fail-closed，刪除不會靜默成功，但使用者會看到刪除失敗）。須在 A02 實作時
   改傳金鑰（見 §7 待合併文字），並以 T-V02-03 驗證。
2. **回填前為已知過渡狀態**：0009 套用後、回填執行前，既有 audit_log 列仍保留
   原始 UUID（管理員唯讀、不對外暴露）。回填須有人執行（管理員／Edge Function），
   無人執行則過渡狀態持續；建議將回填列入遠端套用後驗證清單，不得遺漏。
3. **金鑰管理風險**：金鑰遺失 → 舊假名無法再由帳號反查（§2.3）；金鑰外洩 →
   持有者可由假名反推帳號（假名化非匿名化）。金鑰須備份保管、只放 Vault／Secrets、
   不得經聊天傳遞。輪換方案已定，但輪換操作本身（新金鑰部署、舊金鑰保管期限）
   須管理員手冊落點（建議：REMOTE_APPLY.md 或獨立操作手冊，由協調員定）。
4. **is_admin 標誌設定流程未定**（見 §6 第 2 項）：audit_log 管理員唯讀政策依賴它；
   若標誌誤發，普通使用者可能取得管理員讀權。此為既有缺口，非 B01 引入。
5. **無 V0.3／V0.4 提前實作**：本輪未做。未來 audit 寫入方（A02 以外的 Edge Function）
   應直接寫假名欄位，不得長期寫入原始 UUID——此規則目前只寫在文件，未以
   資料庫約束強制（新寫入的原始 UUID 仍合法，須靠刪除／回填清除）；建議 A02
   落實「新寫入直接假名化」，並由獨立審查複核。

## 9. 待合併文件文字

> 以下文字供協調員合併進指定文件；本輪未直接改共享文件。

### 9.1 DECISIONS.md — S0-L3 實作狀態（取代「階段 B，未實作」）

```
### S0-L3：Audit Log 假名化識別碼
（原批准內容不變）
-- 實作狀態：階段 B 已實作（2026-12-02，B01，migration 0009）：
--   假名格式 psn:v<版本>:<HMAC-SHA256(user_uuid, 金鑰) 64 位 hex>；
--   金鑰由呼叫方參數傳入，無預設金鑰、無 fallback，存放於 Supabase Vault
--   或 Edge Function Secrets；輪換以新版本號部署，舊列保留舊假名與舊版本號，
--   不重寫；anonymize_user 刪除後 actor／target（user 目標）原始 UUID 連結
--   已移除、改寫假名，account_deleted 以假名留痕；audit_log 僅管理員／service
--   角色可讀（現況政策已足夠，無缺口）；寫入含聯絡方式由觸發器明確拒絕。
--   本機驗證：B01 新測試 19／19 PASS，回歸 126／126 PASS（PG 17.12，
--   隔離庫 chasing_test_b01）。遠端套用、回填執行、真實金鑰存放、
--   A02 Edge Function 串接待驗證（見 b01-results.md §7）。
--   假名化資料仍可能屬個人資料，不得宣稱已完全匿名。
```

### 9.2 TEST_PLAN.md — 新增測試編號

```
-- T-B01-01～T-B01-10（B01，2026-12-02，本機 PASS，PG 17.12）：
--   T-B01-01 假名穩定一致＋格式＋獨立 HMAC-SHA256 驗算；T-B01-02 不同金鑰
--   假名不同；T-B01-03 不同版本假名不同；T-B01-04 假名無法逆推
--   （非 md5／sha256 無金鑰雜湊、非 UUID 格式）；T-B01-05 刪除後原始 UUID
--   連結移除、假名保留、非 user 目標不動；T-B01-06／06b／06c 一般用戶／anon／
--   authenticated 讀 audit_log 為空；T-B01-07／07b 管理員／service_role 可讀；
--   T-B01-08／08b／08c 含聯絡方式寫入被拒、正常寫入放行；T-B01-09／09b／09c／
--   09d／09e 金鑰與權限守衛（EXECUTE 收回、無金鑰拒絕、金鑰為空拒絕、版本拒絕）；
--   T-B01-10 回填 helper（冪等、非 user 目標不動）。
--   測試檔：dbtest/12-b01-tests.sql；建庫：dbtest/rebuild-b01.sh
--   （隔離庫 chasing_test_b01，不動共用庫 chasing_test）。
-- T-S0-06／T-S0-07 更新：06-s0-tests.sql 的 S0-06／S0-07 斷言已按 S0-L3 同步
--   更新（account_deleted 改查假名；target_id 原始連結須為 0）。
--   更新理由：舊斷言為已被 S0-L3 取代的「保留原始 UUID」設計；新斷言更嚴格。
-- REMOTE 待驗（NOT RUN）：P-B01／P-B02（草稿 dbtest/stage-b/03-s0-l3-audit-pseudonym.sql）
--   須遠端以真實 JWT 重驗；回填執行後「當下」唯讀核查（之後新寫入的原始 UUID
--   列屬新寫入，須由寫入方改為假名或再次回填，不計入此次核查）：
--   select count(*) from public.audit_log where actor_id is not null;（預期 0）
--   select count(*) from public.audit_log where target_type = 'user'
--     and target_id is not null;（預期 0）
```

### 9.3 A02-EDGE-FUNCTION.md §2.7 — 呼叫簽名更新（供 A02 實作時引用）

```
-- anonymize_user 簽名已改為 anonymize_user(p_user_id uuid, p_hmac_key text,
-- p_key_version int default 1)（0009）。delete-account Edge Function 呼叫時
-- 須由 Vault／Edge Function Secrets 取出金鑰傳入 p_hmac_key（當下版本號傳入
-- p_key_version）；不傳金鑰會在金鑰守衛處失敗，刪除不會執行。
-- 判斷是否已處理：改查 audit_log 是否已有 account_deleted 紀錄
--（target_pseudonym = 該帳號的假名，以 audit_pseudonym(使用者 UUID, 金鑰, 版本)
-- 算出），不再以 target_id = 原始 UUID 判斷。
-- 日誌只記假名化識別碼與步驟結果（不變）；金鑰不得寫入日誌、不得進前端。
```

### 9.4 ROLLBACK.md — 0009 反向操作（供協調員補入反向刪除清單）

```
-- 0009 反向操作（只在 0009 須回滾時執行，順序與套用相反）：
--   drop trigger trg_audit_log_no_contact on public.audit_log;
--   drop function public.guard_audit_log_no_contact();
--   drop function public.backfill_audit_pseudonyms(text, int);
--   drop function public.audit_pseudonym(uuid, text, int);
--   （anonymize_user 恢復 0008 版：須以 0008 檔案全文重新建立一參數版，
--   並恢復其 owner／grant；不可只 DROP 三參數版，否則刪除函數消失。）
--   alter table public.audit_log drop constraint audit_log_actor_id_xor_pseudonym;
--   alter table public.audit_log drop constraint audit_log_target_id_xor_pseudonym;
--   alter table public.audit_log drop constraint audit_log_actor_pseudonym_version_pair;
--   alter table public.audit_log drop constraint audit_log_target_pseudonym_version_pair;
--   alter table public.audit_log drop constraint audit_log_actor_pseudonym_format;
--   alter table public.audit_log drop constraint audit_log_target_pseudonym_format;
--   drop index if exists public.idx_audit_log_actor_pseudonym;
--   drop index if exists public.idx_audit_log_target_pseudonym;
--   alter table public.audit_log drop column actor_pseudonym,
--     drop column target_pseudonym, drop column actor_pseudonym_key_version,
--     drop column target_pseudonym_key_version;
-- 注意：回滾會刪除已寫入的假名欄位資料；回滾前須先 pg_dump 備份。
-- 已假名化的列無法以回滾恢復原始 UUID（原始連結已移除），回滾只恢復
-- 結構與函數，不恢復被移除的原始 UUID——此為不可逆點，須在回滾決策時明確告知。
```

### 9.5 REMOTE_APPLY.md — 套用後唯讀核查補充（供協調員補入）

```
-- 0009 套用後唯讀核查（Dashboard SQL Editor，postgres 身份）：
--   select count(*) from public.audit_log where actor_pseudonym is not null;
--     （套用當下預期 0；回填執行後再查應 > 0）
--   select proname from pg_proc where proname in
--     ('audit_pseudonym', 'backfill_audit_pseudonyms');
--     （預期 2 列；皆須為非 SECURITY DEFINER——查 prosecdef 應為 false）
--   回填執行（service_role，另行操作，不在 migration 內）：
--     select public.backfill_audit_pseudonyms('<金鑰>', 1);
--     （金鑰由管理員在 Dashboard 以參數傳入，不得寫進文件或聊天；
--      執行前須先 pg_dump 備份。）
--   回填後核查（見 §9.2 的兩條 count(*) 查詢，預期皆為 0）。
```
