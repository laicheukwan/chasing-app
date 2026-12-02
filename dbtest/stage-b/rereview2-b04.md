# B04 第五波定向重審報告 — F-RV-06／F-RV-08 修復（V02-SEC-06 階段 B）

> 重審者：第五波定向重審 Agent（與前面各輪 B04 的修復者及審查者皆為不同人，未參與前面任何一輪 B04 工作）。
> 重審對象：重審報告 `dbtest/stage-b/rereview-b04.md`、第五波修復成果 `dbtest/stage-b/fix2-b04-results.md`、migration 0011（第五波修復版）、`dbtest/14-b04-tests.sql`。
> 分支：v0.2-accounts-sync。絕未碰 main、未做遠端寫入、未索取或使用任何資料庫密碼、未修改任何實作檔案或共享文件。
> 測試環境：本機 PostgreSQL 17.12，叢集 `/var/lib/postgresql/testdata`，port 5433，socket `/tmp`。共用庫 `chasing_test` 全程未動；未跑 `dbtest/rebuild-pg17.sh`。
> 重審者自建隔離庫：`chasing_test_rerev2_b04`（主庫，0001–0012 明確清單；基線）、`chasing_test_rerev2_b04_14`（14 號檔專用新鮮庫，0001–0012 明確清單）、`chasing_test_rerev2_b04_probe`（自寫探針庫，0001–0012 明確清單）、`chasing_test_rerev2_b04_conc`（並行腳本自建）。
> 重審者自寫腳本（未改工作區檔案）：`/tmp/rerev2-b04/setup-rerev2.sh`、`/tmp/rerev2-b04/setup-14.sh`、`/tmp/rerev2-b04/build-probe.sh`、`/tmp/rerev2-b04/probes.sql`。探針結果表：`chasing_test_rerev2_b04_probe.public.rv3_results`。

## 1. SHA 核對與分支 HEAD 核對

| 檔案 | 修復成果所載 SHA | 重審者 `git hash-object` 實測 | 一致 |
| --- | --- | --- | --- |
| `supabase/migrations/20261202000011_log_retention.sql` | `58ee58b5b7f601dbc0d40b1ede58ec9d216c5b05` | `58ee58b5b7f601dbc0d40b1ede58ec9d216c5b05` | ✅ 一致 |
| `dbtest/14-b04-tests.sql` | `ff93c93ed8d8486ba47c90f8463f57977804c041` | `ff93c93ed8d8486ba47c90f8463f57977804c041` | ✅ 一致 |

- 分支 HEAD：`git ls-remote https://github.com/laicheukwan/chasing-app.git v0.2-accounts-sync` 實測為 `06f76b390db4a0b0006414948bf7c64fc7e201d0`，與任務書給定 HEAD 一致。✅
- 透明說明：重審者第一次跑 14 號檔時，自寫的 `sed` 兩段替換造成庫名雙重取代（`chasing_test_rerev2_b04_rerev2_b04`），psql 以 exit=3 失敗、0 項斷言寫入；此為重審者腳本錯誤，與受審程式碼無關（與上一輪重審者遇到的同一陷阱）。修正為佔位符三段式替換後，另建新鮮庫重跑，全數通過（見 §2.1）。該雙重取代只影響被棄用的 14 號檔複本，主庫基線複本只含 `chasing_test`（不含 `chasing_test_b04`）故未受影響，基線結果有效。

## 2. 親手重跑結果

### 2.1 B04 新測試（`dbtest/14-b04-tests.sql`，新鮮隔離庫重跑）

**29／29 PASS，0 FAIL**——B04-01～B04-29 全數通過，與第五波修復者結論一致。新鮮庫套用 migration 為明確清單 **0001–0012**（含 0009）。

重點明細（親手核對，非僅計數）：

| 編號 | 重審實測 |
| --- | --- |
| B04-19 | PASS：覆核日期上限強制，剛好建立日＋365 天可寫，＋366 天與＋365 天＋1 秒皆被 CHECK 拒絕，無殘留列（錨點為 `now()`，與觸發器寫入的 `created_at` 一致） |
| B04-20 | PASS：UPDATE 覆核日期至建立日＋366 天被 CHECK 拒絕，列保持原值（建立日＋365 天；錨點從列上讀取） |
| B04-21 | PASS：續留成功，覆核日期延至 as_of＋300 天（距建立日約 300 天，上限內）；`updated_at` 由觸發器更新，`updated_by` 為 NULL（service_role 無 JWT）；`audit_log` 有 1 筆 `retention_exception_updated` |
| B04-24 | PASS：清理刪 4 筆（L20b／L22／L23／L24），L24 例外列級聯消失且無 `retention_exception_released` 紀錄；有效例外 L20／L21 的日誌仍保留 |
| B04-27 | PASS：重審員 INSERT 重現被 CHECK 拒絕（無殘留列）；指定過去 `created_at`（2020-01-01）者寫入成功但 `created_at` 被覆寫為 `now()`（`2026-12-02 12:16:59.450802+00`） |
| B04-28 | PASS：UPDATE 改寫 `created_at`（未來／過去日期）皆被明確拒絕（`created_at 不可改寫`），列保持原值 |
| B04-29 | PASS：兩步繞過重現皆被拒（`created_at 不可改寫`／CHECK），覆核日延至建立日＋366 天亦拒；列保持原值 |

夾具調整核對：B04-19～B04-26 不再顯式指定 `created_at`（B04-27／28／29 刻意指定者除外，用以驗證覆寫／拒絕）；B04-19 錨點改 `now()`、B04-20 錨點改從列上讀取；B04-21 說明文字已更正為「as_of＋300 天（距建立日約 300 天，上限內）」。斷言本身未放寬——B04-19 的三向邊界（＋365 天可寫／＋366 天拒／＋365 天＋1 秒拒）與 B04-20 的「列保持原值」皆與原版相同，且皆通過。B04-27 前的 `\c chasing_test_b04 service_role` 身份切換在檔內（第 833 行），上一輪修復者所述的初版身份錯誤已修正。

### 2.2 並行腳本（`dbtest/stage-b/b04-concurrency.sh`，原樣執行，額外加跑）

**2／2 PASS**，皆為結果 X，與修復者結論一致（本輪定向範圍未要求，額外加跑；`B04_CONC_DB=chasing_test_rerev2_b04_conc`，自建隔離庫）：

| 編號 | 重審實測 |
| --- | --- |
| B04-PAR-01（摘要期間補例外） | PASS：清理刪 100003 筆（含 M2 與 10 萬 bulk），B 的例外寫入阻塞至清理提交後因外鍵明確失敗（exit=1），無針對已刪 M2 的例外列 |
| B04-PAR-02（DELETE 期間補例外） | PASS：B2 經觀測確認阻塞於 SHARE 鎖後被取消（exit=1），B1 終止釋放列鎖，A 繼續刪 M1／M2／M3 成功，無針對已刪 M2 的例外列 |

### 2.3 基線回歸（主庫，0001–0012）

| 套件 | 重審者重跑 | 修復者自述 | 說明 |
| --- | --- | --- | --- |
| 03 RLS＋03c（R-01～R-55，含 R-46b） | 53 PASS／**1 FAIL（R-52）** | 53 PASS／1 FAIL（R-52） | 同左 |
| 05 授權（G-01～G-09） | 9 PASS／0 FAIL | 9／0 | 一致 |
| 06 S0（S0-00～S0-08，含 0009） | 9 PASS／0 FAIL | 9／0 | 一致 |
| 07 S2（R-56～R-70） | 15 PASS／0 FAIL | 15／0 | 一致 |
| 08 第 6 輪（R-71～R-85） | 13 PASS／**2 FAIL（R-82、R-85）** | 13 PASS／2 FAIL（R-82、R-85） | 同左 |
| 08 第 6 輪（G-10～G-14） | 5 PASS／0 FAIL | 5／0 | 一致 |
| 09 第二輪（R-86～R-90、G-15～G-16） | 5＋2 PASS／0 FAIL | 5＋2 PASS／0 FAIL | 一致 |
| 10 第三輪（R-91～R-102） | 11 PASS／**1 FAIL（R-102）** | 11 PASS／1 FAIL（R-102） | 同左 |
| **合計** | **122 PASS／4 FAIL／126** | **122 PASS／4 FAIL／126** | **狀態完全一致** |

- **R-52／R-82／R-102**：三者皆為 `new row violates row-level security policy for table "reviews"`，與修復者／上一輪重審者所述相同（平行線 reviews RLS 漂移，非 B04 造成；B04 未碰 reviews 或 0003／0004）。
- **R-85**：FAIL，屬設計預期的清單變更。本輪實測清單為 **15 個**，與修復者提案逐字一致：`advance_deletion_job,anonymize_user,avatar_paths_for_user,backfill_favorite_snapshots,cleanup_audit_logs,guard_conversation_daily_limit,guard_message_limit,guard_post_daily_limit,guard_report_daily_limit,handle_new_user,is_user_deletion_in_progress,list_orphan_avatar_prefixes,log_retention_exception_change,mark_avatar_manual_cleaned,mask_contact_on_write,start_deletion_job`。其中 B04 的兩個（`cleanup_audit_logs`、`log_retention_exception_change`）如預期在列；修復者「新增 SECURITY DEFINER 函數 0 個」的說法屬實——清單與上一輪重審實測相同，本輪修復未新增任何 SECURITY DEFINER 函數。在批准前，R-85 維持 FAIL。

## 3. 重審員重現案例重跑（RV2-365-B，自寫探針庫）

參考時間為真實 `now()`（2026-12-02 UTC）；RV2-365-B 的精確值（`created_at='2027-12-02 12:00:00+00'`、`review_due_at='2028-12-01 12:00:00+00'`）原樣重用。全部以 **service_role** 身份執行（最強繞過候選：bypass RLS）。

| 編號 | 探針 | 結果 |
| --- | --- | --- |
| RV3-365-B1 | INSERT 指定未來 `created_at`＋遠期覆核日（距今 729 天） | PASS：被 CHECK 拒絕，無殘留列 |
| RV3-365-B2a | UPDATE 改寫 `created_at` 為未來日期 | PASS：被 `created_at 不可改寫` 明確拒絕，列保持原值 |
| RV3-365-B2b | 續延覆核日至 2028-12-01 | PASS：被 CHECK 拒絕，列保持原值 |
| RV3-365-B3 | 延覆核日至真實建立日＋366 天 | PASS：被 CHECK 拒絕，列保持原值 |

**F-RV-06 的兩條原重現皆已被堵上。**

## 4. 重審者自有探針（新繞過檢查，探針庫，18 項全數 PASS）

| 編號 | 探針 | 結果 |
| --- | --- | --- |
| RV3-SR-UPD-PAST | service_role 改寫 `created_at` 為過去日期（2020-01-01） | PASS：被 `created_at 不可改寫` 拒絕，列保持原值——**service_role 無豁免**，觸發器對所有角色一視同仁（觸發器不受 RLS bypass 影響） |
| RV3-SR-UPD-NOOP | service_role 以相同值寫 `created_at`（`set created_at = <現值>`） | PASS：放行、列不變——`is distinct from` 無誤拒 |
| RV3-COMBO | 同一 UPDATE 同時改 `created_at`＋`review_due_at`（2027-12-02／2028-12-01） | PASS：被 `created_at` 守衛拒絕（先於 CHECK），列保持原值 |
| RV3-BOUND-A | 覆核日恰為建立日＋365 天（錨點為真實 `now()`） | PASS：可寫，`created_at`＝`now()` |
| RV3-BOUND-B | 覆核日＝建立日＋365 天＋1 秒 | PASS：被 CHECK 拒絕，無殘留列 |
| RV3-INS-PAST | INSERT 指定過去 `created_at`（2020-01-01），覆核日為 `now()`＋30 天 | PASS：寫入成功，`created_at` 被覆寫為 `now()` |
| RV3-DEL-A | 管理員直接刪除例外列（父日誌仍在） | PASS：寫 1 筆 `retention_exception_released` 稽核列 |
| RV3-DEL-B | 刪除父日誌（級聯刪除例外列） | PASS：不寫 `released` 稽核列 |
| RV3-DEF-A | service_role 直接呼叫 `log_retention_exception_change()` | PASS：在函數體執行前被 `trigger functions can only be called as triggers` 拒絕 |
| RV3-DEF-B | service_role 直接呼叫 `maintain_retention_exception_updated()` | PASS：同上被拒 |
| RV3-DEF-C | anon 直接呼叫 `log_retention_exception_change()` | PASS：同上被拒 |
| RV3-DEF-D | `pg_get_functiondef` 核對 `log_retention_exception_change` 原始碼 | PASS：含 DELETE 分支 `exists (select 1 from public.audit_log where id = old.log_id)` |
| RV3-DEF-E | `pg_get_functiondef` 核對 `maintain_retention_exception_updated` 原始碼 | PASS：含 `new.created_at := now()` 與 `created_at 不可改寫` |
| RV3-DEF-F | `log_retention_exception_change` 定義核查 | PASS：`prosecdef=true`，擁有者 `service_role` |

另補驗（探針庫外直接查詢）：`guard_retention_exception_renewal()` 與 `warn_incomplete_retention_exception()` 直接呼叫亦皆被同一機制拒絕——四個觸發器函數皆然，無例外。

**service_role 繞過結論**：service_role **不能**改寫 `created_at`——觸發器在 RLS 之外執行，bypassrls 不影響觸發器守衛；亦無任何豁免設計（程式碼中無角色分支）。此為正確結果：上限錨點對管理員與 service_role 同樣鎖定。唯一未在本機驗證的前提是：Data API 角色在真實 Supabase 上無法 `ALTER TABLE ... DISABLE TRIGGER`／`DROP TRIGGER`（觸發器守衛的通用前提；本機測試庫中 service_role 為庫擁有者，無法以此證明 Supabase 角色授權，見 §6）。

## 5. F-RV-08 文件更正核對

逐處核對 migration 0011 內的相關描述，皆準確：

| 位置 | 描述 | 核對 |
| --- | --- | --- |
| `maintain_retention_exception_updated` 函數頭註解（L217） | 「只改當筆 NEW 的欄位、不讀其他資料、非 SECURITY DEFINER」 | ✅ 準確：函數只讀寫當筆 NEW／OLD，不讀其他表（`auth.uid()` 不讀資料） |
| 同函數 `tg_op is null` 註解（L232–236） | 直接呼叫在函數體執行前即被拒，防衛分支不可達，僅為縱深防禦 | ✅ 準確（RV3-DEF-B 實測） |
| `guard_retention_exception_renewal` 註解（L276–279） | 同上 | ✅ 準確（直接查詢補驗被拒） |
| `log_retention_exception_change` 函數頭註解（L318–322） | 「除 DELETE 分支以主鍵查父日誌存在性外，不讀其他資料（該檢查僅判斷父日誌是否仍在、不回傳、不寫入任何內容）」 | ✅ 準確（RV3-DEF-D 原始碼核對＋RV3-DEL-A／B 行為驗證） |
| 同函數 `tg_op is null` 註解（L330–335） | 直接呼叫根本進不了函數體 | ✅ 準確（RV3-DEF-A／C 實測） |
| 檔尾授權段落註解（L541–545） | 直接呼叫被拒，連執行都進不去，更不會寫稽核列 | ✅ 準確 |

0011 全檔已無「直接呼叫即原樣回傳」或無條件的「不讀其他資料」殘留描述（grep 核對：僅剩 L217 一處「不讀其他資料」，該處對 `maintain` 函數本身準確）。

**F-RV-08 已修復：✅ 結案。**

## 6. 剩餘缺陷清單

**本輪未發現新缺陷。** 剩餘項目皆為已知／設計取捨，非缺陷：

1. **R-85 維持 FAIL（待批准，非缺陷）**：SECURITY DEFINER 核准清單在最終 migration 清單（0001–0012）下實測為 15 個，修復者提案與本輪實測逐字一致；須協調員更新 TEST_PLAN.md 後，R-85 才能轉 PASS。在批准前維持 FAIL。
2. **R-52／R-82／R-102（平行線漂移，非 B04 造成）**：三者皆為 reviews RLS 拒絕，與上一輪重審及修復者所述相同；須協調員確認平行線是否已知／另案處理。
3. **INSERT 覆寫是靜默的（任務書定案，非缺陷）**：管理員指定 `created_at` 時不會收到錯誤，寫入成功但值被改為 `now()`；寫入結果中可直接看到實際值（B04-27／RV3-INS-PAST 皆驗證）。若日後須遷移歷史例外（確實需要回填建立日），沒有合規路徑，須另立 migration 處理，不得為此放寬守衛（修復者 §5 已載明，本輪認同）。
4. **舊例外無法再續留超過建立日＋365 天（定案本意，非回歸）**：錨點鎖定後，超過一年者到期即無法續留，該日誌將於下次清理時刪除；到期前管理員須決定續留或刪除（修復者 §5 已載明，本輪認同）。
5. **F-RV-07（P3，觀察項，仍未合併手冊句）**：清理期間補齊例外回傳 `UPDATE 0` 的手冊句，修復者已寫進「待合併文件文字」第 1 節，但共享文件本輪未合併（不在本輪修復範圍，亦不在本重審範圍）。非驗收阻擋項；請協調員在合併時連同 F-RV-06 手冊句、F-RV-08 文字更正、R-85 15 個版本一併處理。
6. **REMOTE TEST REQUIRED（須真實 Supabase 才能驗證，本機無法覆蓋）**：(a) 遠端套用修復版 0011 後核對 `maintain_retention_exception_updated` 含 F-RV-06 鎖定邏輯；(b) 以管理員真實 JWT 經 Data API 指定未來 `created_at` 寫入例外：應成功但 `created_at` 實際為寫入當下（覆寫），覆核日超過寫入當下＋365 天者應被 CHECK 拒絕；(c) 以管理員真實 JWT 嘗試 UPDATE 改寫 `created_at`：應明確被拒；(d) 確認 Data API 角色（authenticated／service_role）在真實 Supabase 上無法停用或刪除 `retention_exceptions` 上的觸發器（觸發器守衛的通用前提；本機 service_role 為庫擁有者，無法以此證明）。(a)–(c) 為修復者 §6 已列項目，(d) 為本輪新增。

## 7. 對修復者結論的逐項確認

| 修復者結論 | 重審結果 |
| --- | --- |
| F-RV-06 已修復（INSERT 覆寫＋UPDATE 拒絕） | ✅ 確認（RV2-365-B 兩條重現皆被拒；自寫探針 18／18；service_role 亦無豁免） |
| F-RV-08 已修復（兩處描述更正） | ✅ 確認（0011 內四處相關描述皆準確；直接呼叫四函數皆被拒；DELETE 分支 exists 檢查存在且行為正確） |
| F-RV-07 不需程式修復，手冊句已備妥 | ✅ 確認（手冊句見修復者「待合併文件文字」第 1 節；尚未合併進共享文件，見 §6 第 5 項） |
| 新測試 29／29、並行 2／2 | ✅ 確認（親手重跑，見 §2.1／§2.2） |
| 基線 122／126，與重審者一致 | ✅ 確認（FAIL 項目完全相同；見 §2.3） |
| R-85 更新提案為 15 個版本 | ✅ 確認（本輪實測清單與提案逐字一致；在批准前維持 FAIL） |
| 新增 SECURITY DEFINER 函數 0 個 | ✅ 確認（R-85 清單與上一輪相同；僅擴充既有非 DEFINER 觸發器函數） |
| B04-19～B04-26 夾具調整未放寬守衛 | ✅ 確認（斷言不變，三向邊界與「列保持原值」皆通過；見 §2.1） |

## 8. 整體驗收建議

**通過——F-RV-06 與 F-RV-08 皆已結案，無新缺陷。**

- 通過的理由：F-RV-06 的核心保證——「覆核日期最長不得超過例外建立日起 365 天」的機器強制——現已完整落實：INSERT 時任何指定值一律覆寫為 `now()`（未來覆核日隨即被 CHECK 拒絕），UPDATE 改寫 `created_at`（未來或過去、單獨或合併）皆明確拒絕且列保持原值；邊界恰為＋365 天可寫、＋365 天＋1 秒拒絕；service_role 亦無豁免；重審者以自寫探針嘗試多種繞過（過去日期、同值寫入、合併改寫、邊界）皆未找到新缺口。F-RV-08 的兩處不準確描述皆已在 migration 0011 內更正，且經原始碼核對與直接呼叫實測驗證準確。新測試 29／29、並行 2／2、基線 122／126（FAIL 皆為已知項，無新回歸）。
- 須在驗收後處理（不阻擋通過）：R-85 核准清單更新為 15 個版本待批准；R-52／R-82／R-102 平行線漂移待協調員確認；F-RV-07 手冊句、F-RV-06 手冊句、F-RV-08 文字更正、R-85 字串須由協調員一併合併進共享文件（修復者「待合併文件文字」已備妥，本輪重審者未代合併）；遠端套用與遠端驗收仍待使用者另行批准，遠端驗收項目見 §6 第 6 項（含新增的 (d) 觸發器停用權限確認）。

## 附錄：重審執行記錄

- 主庫：`chasing_test_rerev2_b04`（`/tmp/rerev2-b04/setup-rerev2.sh`；明確清單 0001–0012，未用 glob、未跑 `rebuild-pg17.sh`、未動共用庫與遠端）。基線 122 PASS／4 FAIL；R-85 實測清單 15 個。
- 14 號檔庫：`chasing_test_rerev2_b04_14`（`/tmp/rerev2-b04/setup-14.sh`；新鮮庫，明確清單 0001–0012）。B04-01～B04-29 29／29 PASS。
- 探針庫：`chasing_test_rerev2_b04_probe`（`/tmp/rerev2-b04/build-probe.sh`；明確清單 0001–0012）。自寫探針 18 項全數 PASS（`rv3_results`）。
- 並行庫：`chasing_test_rerev2_b04_conc`（`b04-concurrency.sh` 原樣執行，`B04_CONC_DB` 指向本庫）。B04-PAR-01／02 皆 PASS（結果 X）。
- 透明說明：重審者第一次跑 14 號檔時自寫複本腳本的 `sed` 兩段替換造成庫名雙重取代（`chasing_test_rerev2_b04_rerev2_b04`），psql 以 exit=3 失敗、0 項斷言寫入；此為重審者腳本錯誤，與受審程式碼無關。修正為佔位符三段式替換後另建新鮮庫重跑，全數通過。另：探針初版以 `00000000-0000-0000-0000-0000000000a1` 作夾具 actor_id，觸發 `audit_log_actor_id_fkey` 外鍵錯誤而中斷一次；改用 14 號檔既有的使用者 A（`11111111-1111-1111-1111-111111111111`）後重跑，全數通過。以上皆為探針腳本問題，不影響受審程式碼的結論。
