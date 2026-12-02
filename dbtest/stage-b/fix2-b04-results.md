# B04 第五波修復成果 — F-RV-06／F-RV-08（V02-SEC-06 階段 B）

> 任務：B04 第四波重審修復（重審報告 `dbtest/stage-b/rereview-b04.md`，結論：不通過（有條件））。
> 修復者：第五波新 Agent（與前面各輪 B04 的修復者及審查者皆為不同人，未參與前面任何一輪 B04 工作）。
> 分支：v0.2-accounts-sync。`git ls-remote https://github.com/laicheukwan/chasing-app.git v0.2-accounts-sync`
> 實測 HEAD 為 `06f76b390db4a0b0006414948bf7c64fc7e201d0`，與任務書給定 HEAD 一致。絕未碰 main、
> 未合併、未 force push、未做任何遠端寫入、未索取或使用任何資料庫密碼。
> 日期：2026-12-02。測試環境：本機 PostgreSQL 17.12，叢集 `/var/lib/postgresql/testdata`，
> port 5433，socket `/tmp`。共用庫 `chasing_test` 全程未動；未跑 `dbtest/rebuild-pg17.sh`。

## 結論

- **F-RV-06（P2）已修復並驗證**：`created_at` 由觸發器鎖定——INSERT 時不論指定何值一律覆寫為
  `now()`，UPDATE 改寫即明確拒絕；重審員的兩條重現（RV2-365-B INSERT／UPDATE 路徑）皆重現並被拒，
  365 天上限在錨點鎖定後確實不可繞過。
- **F-RV-08（P3，文件項）已修復**：migration 0011 內的兩處不準確描述已就地更正
  （直接呼叫觸發器函數的機制、DELETE 分支讀 `audit_log` 的存在性檢查）；`fix-b04-results.md`
  §2.3 的對應文字更正見末節「待合併文件文字」（本輪未直接改共享文件／成果文件，只改文字）。
- **F-RV-07（P3，觀察項）**：不需程式修復，手冊句見末節「待合併文件文字」。
- **新測試 29／29 PASS**（B04-01～B04-29，含新增 B04-27～B04-29），**並行測試 2／2 PASS**
  （B04-PAR-01／B04-PAR-02 重跑）；基線 **122 PASS／4 FAIL／共 126 項**，與重審者實測完全一致
  （FAIL 皆為已知項，見 §4.2）。
- **新增 SECURITY DEFINER 函數 0 個**：本次修復只擴充既有非 DEFINER 觸發器函數
  `maintain_retention_exception_updated`，未新增任何函數。

## 1. 改了哪些檔案

| 檔案 | 說明 | git hash-object SHA | 行數 |
| --- | --- | --- | --- |
| `supabase/migrations/20261202000011_log_retention.sql`（修改） | F-RV-06 錨點鎖定＋F-RV-08 註解更正（就地修正；遠端尚未套用） | `58ee58b5b7f601dbc0d40b1ede58ec9d216c5b05` | 561（原 525） |
| `dbtest/14-b04-tests.sql`（修改） | B04-19～B04-26 夾具調整（不再顯式指定 `created_at`，錨點改 `now()`）；新增 B04-27～B04-29（3 項）；檔頭註解更新 | `ff93c93ed8d8486ba47c90f8463f57977804c041` | 983（原 821） |
| `dbtest/stage-b/fix2-b04-results.md`（本文件，新增） | 成果文件 | （寫入後 SHA 見交接訊息） | — |

未改動的文件：全部既有 migration（0001–0010／0012，尤其未碰 0008–0010／0012）、
全部既有測試檔（除 14 號檔）、`b04-setup.sh`、`b04-concurrency.sh`、`b04-results.md`、
`fix-b04-results.md`、`review-b04.md`、`rereview-b04.md`、全部共享文件
（DECISIONS.md／TEST_PLAN.md／TODO_LIST.md／HANDOFF.md／ARCHITECTURE.md／
ROLLBACK.md／REMOTE_APPLY.md／STAGE-B-PREP.md）。需更新的文字見末節「待合併文件文字」。

## 2. 各項修復設計

### 2.1 F-RV-06（P2）：`created_at` 錨點鎖定

**問題根源（重審報告 §5）**：CHECK 約束 `retention_exceptions_review_within_365d`
只限制 `review_due_at <= created_at + 365 天`，但 `created_at` 可在 INSERT 時指定未來日期、
在 UPDATE 時任意改寫；0011 內沒有任何觸發器或約束保護 `created_at`。實測：
`created_at='2027-12-02'`＋`review_due_at='2028-12-01'` 成功寫入，距今 729 天，上限實質無界。

**修復**：擴充既有觸發器函數 `maintain_retention_exception_updated()`（BEFORE INSERT OR UPDATE，
非 SECURITY DEFINER；沿用重審員建議的「同一觸發器」方案，不新增守衛函數）：

```sql
-- F-RV-06：鎖定 created_at（上限錨點）。
if tg_op = 'INSERT' then
  new.created_at := now();
elsif tg_op = 'UPDATE' then
  if new.created_at is distinct from old.created_at then
    raise exception 'created_at 不可改寫：例外建立日為覆核日期 365 天上限的機器錨點，寫入後不得更改';
  end if;
end if;
```

- **INSERT 覆寫（非拒絕）**：依任務書定案，寫入方指定的任何 `created_at` 一律覆寫為 `now()`
  （建立日＝寫入當下）。覆寫發生在 BEFORE 觸發器，故 CHECK 隨後以真實 `now()` 為錨點評估，
  未來覆核日即被拒。覆寫是靜默的——寫入成功時回傳的 `created_at` 即為 `now()`，
  管理員在結果中可直接看到實際值（B04-27 驗證指定 2020-01-01 者實際寫為 `now()`）。
- **UPDATE 拒絕**：任何改寫 `created_at` 的 UPDATE（未來或過去日期皆拒）明確拋錯，列保持原值
  （B04-28 驗證兩種方向皆拒）。`is distinct from` 涵蓋 NULL 比較，`created_at` 為 NOT NULL
  故實務上即不等值比較。
- **不影響其他觸發器**：`warn_incomplete_retention_exception`（BEFORE INSERT OR UPDATE，
  只讀 NEW 的三項欄位發 NOTICE）與 `guard_retention_exception_renewal`（BEFORE UPDATE，
  只讀 OLD／NEW 的覆核日期與理由）皆不碰 `created_at`；`log_retention_exception_change`
  （AFTER）不受影響。觸發器執行順序以名稱字母序計，`maintain` 先於 `warn`，但兩者無相依。
- **CHECK 本身不動**：`review_due_at <= created_at + 365 天` 的語義不變，錨點既已鎖定，
  上限即為機器強制。`review_due_at` 為 NULL（缺項例外）時仍通過 CHECK（缺項例外仍可寫入、
  清理時判無效，既有設計不變）。
- **檔頭與 CHECK 註解已更新**：0011 檔頭規則摘要與 CHECK 約束旁皆補上 F-RV-06 錨點保護說明。

**測試夾具調整（B04-19～B04-26）**：原夾具顯式指定 `created_at`（以固定 `as_of` 為錨點），
修復後須同步調整，否則邊界測試失效。調整方式（未放寬任何守衛）：

- **B04-19**：錨點改為 `now()`——同一交易內 `now()` 不變，與觸發器寫入的 `created_at`
  完全一致；三筆 INSERT 不再指定 `created_at`。剛好＋365 天可寫、＋366 天與＋365 天＋1 秒拒絕，
  斷言與原版相同。
- **B04-20**：錨點改為從列上讀取實際 `created_at`（`select created_at … where log_id=…`），
  再以該值＋366 天做 UPDATE 拒絕測試；斷言「列保持原值」改為與讀取值比對。
- **B04-21～B04-26**：INSERT 不再指定 `created_at`（觸發器寫為 `now()`，約等於 `as_of`，
  覆核日皆為 `as_of`＋30／300 天，距真實建立日遠小於 365 天，CHECK 皆通過）；
  B04-21 的說明文字由「覆核日期延至建立日＋300 天」更正為「覆核日期延至 as_of＋300 天
  （距建立日約 300 天，上限內）」，斷言本身（`review_due_at = as_of + 300 天`）不變。
- **B04-24** 的清理筆數預期（刪 4 筆）不變：L20 的覆核日為 `now()`＋365 天（B04-19 寫入），
  以 `as_of` 為參考時間仍有效，故保留；其餘邏輯不變。

### 2.2 F-RV-08（P3，文件項）：兩處描述更正

重審報告 §5 指出 `fix-b04-results.md` §2.3 對 `log_retention_exception_change` 的兩處描述不準確，
安全結論不變（甚至更強），但描述與機制不符。本輪更正：

1. **「直接呼叫時無觸發上下文即原樣回傳、不寫稽核列」**——實測：PostgreSQL 在函數體執行前即以
   `trigger functions can only be called as triggers` 拒絕直接呼叫，`tg_op is null` 的防衛分支
   實際上不可達。0011 內三處相關描述皆已更正：`log_retention_exception_change` 的函數體註解、
   檔尾授權段落的註解；同樣寫法的 `maintain_retention_exception_updated` 與
   `guard_retention_exception_renewal` 的「直接呼叫（無觸發上下文）時不做任何事」註解亦一併更正
   （同一事實錯誤、同一檔案）。防衛分支本身保留（縱深防禦，不刪除程式碼）。
2. **「不讀其他資料」**——DELETE 分支實際上以主鍵查 `audit_log` 的存在性
   （`exists (select 1 from public.audit_log where id = old.log_id)`）。0011 的函數頭註解已更正為
   「除 DELETE 分支以主鍵查父日誌存在性外，不讀其他資料（該檢查僅判斷父日誌是否仍在、
   不回傳、不寫入任何內容）」。
3. `fix-b04-results.md` §2.3 的對應文字更正見末節「待合併文件文字」第 2 節（本輪未直接改該文件，
   供協調員合併時採用）。

### 2.3 F-RV-07（P3，觀察項）：手冊加一句話

不需程式修復。手冊句見末節「待合併文件文字」第 1 節（接續 `fix-b04-results.md`
「待合併文件文字」第 1 節「清理期間補例外」段）。

## 3. 重審員重現案例驗證（RV2-365-B）

重審報告 §5 F-RV-06 的兩條重現，皆以測試 B04-27／B04-29 重現並驗證被拒
（測試庫 `chasing_test_fix2_b04`，migration 明確清單 0001–0012；參考時間與重審一致）：

| 重現 | 操作 | 驗證結果 |
| --- | --- | --- |
| RV2-365-B INSERT 路徑（B04-27a） | `insert … (log_id=L28, review_due_at='2028-12-01 12:00:00+00', created_at='2027-12-02 12:00:00+00')` | **被拒**：`retention_exceptions_review_within_365d` CHECK 違規（觸發器先將 `created_at` 覆寫為 `now()`，覆核日超出 `now()`＋365 天）；無殘留列 |
| RV2-365-B UPDATE 路徑第一步（B04-29a） | 正常建立例外後 `update … set created_at='2027-12-02 12:00:00+00'` | **被拒**：`created_at 不可改寫：例外建立日為覆核日期 365 天上限的機器錨點，寫入後不得更改`；列保持原值 |
| RV2-365-B UPDATE 路徑第二步（B04-29b） | 續 `update … set review_due_at='2028-12-01 12:00:00+00'` | **被拒**：`retention_exceptions_review_within_365d` CHECK 違規；列保持原值（覆核日仍為 `as_of`＋30 天） |
| 上限不可繞過補充（B04-29c） | `update … set review_due_at = created_at + interval '366 days'`（真實建立日錨點） | **被拒**：CHECK 違規；列保持原值 |
| INSERT 覆寫陽性對照（B04-27b） | `insert … (created_at='2020-01-01')`，覆核日 `now()`＋30 天 | 寫入成功，`created_at` 實際為 `now()`（`2026-12-02 12:11:58.383937+00`），非指定值 |

## 4. 測試結果

### 4.1 新測試：dbtest/14-b04-tests.sql —— 29／29 PASS，0 FAIL

執行環境：隔離庫 `chasing_test_fix2_b04`（0001–0012 明確清單＋00-setup／00b／02a／02b／03b
夾具，見 `/tmp/fix2-b04/setup.sh`；`chasing_test` 共用庫未動）。參考時間固定
`2026-12-02 12:00:00+00`（B04-19 錨點改為 `now()`，見 §2.1）。

| 編號 | 內容 | 結果 |
| --- | --- | --- |
| B04-01～B04-18 | 既有 18 項（dry-run 分組、90 天邊界、例外三項、覆核／解除到期、業務表不變、留痕、授權、參數防呆） | PASS（全數重現，與重審結論一致） |
| B04-19 | 覆核日期上限 INSERT：剛好建立日＋365 天可寫，＋366 天與＋365 天＋1 秒皆被 CHECK 拒絕，無殘留列（錨點改 `now()`） | PASS |
| B04-20 | UPDATE 覆核日期至建立日＋366 天被 CHECK 拒絕，列保持原值（錨點改為從列上讀取） | PASS |
| B04-21 | 續留成功：重新登記理由＋覆核日期延至 as_of＋300 天（距建立日約 300 天，上限內）；`updated_at` 由觸發器更新，service_role 無 JWT 故 `updated_by` 為 NULL；`audit_log` 有 1 筆 `retention_exception_updated` | PASS |
| B04-22 | 理由為空的例外延長覆核日期被續留守衛明確拒絕，列保持原值 | PASS |
| B04-23 | 例外變更皆留痕：新增／續留／解除各 1 筆（`target_id` 皆為例外列 id，不含原始日誌 UUID；service_role 寫入故 actor 為 NULL） | PASS |
| B04-24 | 級聯刪除不偽造解除紀錄：清理刪 4 筆（L20b／L22／L23／L24），L24 例外列級聯消失且無 `retention_exception_released` 紀錄；有效例外 L20／L21 的日誌仍保留 | PASS |
| B04-25 | 管理員 C 經 Data API 路徑新增／續留／解除例外皆留痕（actor 皆為 C）；`updated_by` 為 C；SECURITY DEFINER 觸發器寫入未被 RLS 擋下 | PASS |
| B04-26 | 普通使用者 B 寫例外被 RLS 拒絕，且未產生例外列、未產生 `retention_exception_created` 稽核列 | PASS |
| B04-27 | F-RV-06：重審員 INSERT 重現被 CHECK 拒絕（無殘留列）；指定過去 `created_at`（2020-01-01）者寫入成功但 `created_at` 被覆寫為 `now()` | PASS |
| B04-28 | F-RV-06：UPDATE 改寫 `created_at`（未來／過去日期）皆被明確拒絕（`created_at 不可改寫`），列保持原值 | PASS |
| B04-29 | F-RV-06：先改 `created_at` 再延覆核日的兩步重現皆被拒，覆核日延至真實建立日＋366 天亦拒；列保持原值 | PASS |

**透明說明：B04-27～B04-29 初版曾 FAIL 一次（已修正，非程式問題）**：初版把三個新測試放在
B04-25／B04-26 之後、檔尾 `\c service_role` 之前，當時連線身份仍為 `tester`，夾具日誌的
`audit_log` INSERT 被 RLS 拒絕（`new row violates row-level security policy for table "audit_log"`），
三項皆記為「意外錯誤」。此為測試檔身份切換錯誤（B04-25／B04-26 的前置夾具日誌是由 service_role
先建好，見檔內註解），與修復程式碼無關。已在 B04-27 前補 `\c chasing_test_b04 service_role`
切換身份，重建庫全量重跑後 29／29 PASS。

### 4.2 並行測試：dbtest/stage-b/b04-concurrency.sh —— 2／2 PASS（重跑）

執行環境：腳本自建隔離庫 `chasing_test_fix_b04_conc`（0001–0008＋0011，腳本原樣執行），
參考時間 `2026-12-03 00:00:00+00`。`created_at` 鎖定不影響並行路徑（腳本的例外寫入本就不指定
`created_at`，覆核日皆在 `now()`＋365 天內）。

| 編號 | 內容 | 結果 |
| --- | --- | --- |
| B04-PAR-01 | 摘要期間補例外：清理成功刪 100003 筆，B 的例外寫入阻塞至清理提交後因外鍵明確失敗，無靜默刪除 | PASS（結果 X） |
| B04-PAR-02 | DELETE 期間補例外：B2 經觀測確認阻塞於 SHARE 鎖後被取消，A 繼續刪 M1／M2／M3 成功，無靜默刪除 | PASS（結果 X） |

### 4.3 基線回歸：修復庫（0001–0012）

與重審者實測逐項一致（重審報告 §2.3：122 PASS／4 FAIL／126）：

| 套件 | 本輪修復庫 | 重審者實測 | 說明 |
| --- | --- | --- | --- |
| 03 RLS＋03c（R-01～R-55） | 53 PASS／1 FAIL（R-52） | 53 PASS／1 FAIL（R-52） | 同左 |
| 05 授權（G-01～G-09） | 9 PASS／0 FAIL | 9／0 | 一致 |
| 06 S0（S0-00～S0-08） | 9 PASS／0 FAIL | 9／0 | 一致（含 0009；S0-04 為真正的 42501 拒絕） |
| 07 S2（R-56～R-70） | 15 PASS／0 FAIL | 15／0 | 一致 |
| 08 第 6 輪（R-71～R-85） | 13 PASS／2 FAIL（R-82、R-85） | 13 PASS／2 FAIL（R-82、R-85） | 同左 |
| 08 第 6 輪（G-10～G-14） | 5 PASS／0 FAIL | 5／0 | 一致 |
| 09 第二輪（R-86～R-90、G-15～G-16） | 5＋2 PASS／0 FAIL | 5＋2 PASS／0 FAIL | 一致 |
| 10 第三輪（R-91～R-102） | 11 PASS／1 FAIL（R-102） | 11 PASS／1 FAIL（R-102） | 同左 |
| **合計** | **122 PASS／4 FAIL／126** | **122 PASS／4 FAIL／126** | **狀態完全一致** |

- **R-52／R-82／R-102（皆 FAIL，平行線漂移，非本修復造成）**：三者皆為
  `new row violates row-level security policy for table "reviews"`，與重審者所述相同；
  本修復未碰 reviews 或 0003／0004。
- **R-85（FAIL，預期變更待批准）**：本輪實測清單為 15 個，與重審報告 §2.3 逐字一致：
  `advance_deletion_job,anonymize_user,avatar_paths_for_user,backfill_favorite_snapshots,cleanup_audit_logs,guard_conversation_daily_limit,guard_message_limit,guard_post_daily_limit,guard_report_daily_limit,handle_new_user,is_user_deletion_in_progress,list_orphan_avatar_prefixes,log_retention_exception_change,mark_avatar_manual_cleaned,mask_contact_on_write,start_deletion_job`。
  其中 B04 的兩個（`cleanup_audit_logs`、`log_retention_exception_change`）如預期在列；
  其餘多出的來自 0009／0010／0012 及 0006 平行線改動，非 B04 引入。
  **注意**：`fix-b04-results.md`「待合併文件文字」第 3 節提案的 9 個版本已過時（僅適用於
  0001–0008＋0011 的庫），合併時須以最終 migration 清單重算，採用本輪實測的 15 個版本
  （見末節「待合併文件文字」第 3 節）；在批准前，R-85 維持 FAIL。
- **修復本身零回歸**：基線 FAIL 項目與重審者完全相同；14 號檔 29／29、並行 2／2 全過。
- **04 並行測試 NOT RUN**：`04-concurrency.sh` 寫死共用的 `chasing_test` 庫，不在任務要求的
  回歸清單內，且執行會干擾平行工作線，故未跑。B04 的並行覆蓋已由 `b04-concurrency.sh`
  （B04-PAR-01／02）取代。

## 5. 剩餘風險／阻斷項

- **INSERT 覆寫是靜默的**：管理員指定 `created_at` 時不會收到錯誤，寫入成功但值被改為 `now()`。
  此為任務書定案（覆寫而非拒絕），寫入結果中可直接看到實際 `created_at`；若日後須遷移
  歷史例外（確實需要回填建立日），沒有合規路徑，須另立 migration 處理，不得為此放寬守衛。
- **上限錨點改為真實建立日後，舊例外無法再續留超過建立日＋365 天**：此為定案本意
  （「最長不得超過例外建立日起 365 天」），非回歸；到期前管理員須決定續留（新覆核日仍不得
  超過建立日＋365 天，超過一年者無法再續留，該日誌將於下次清理時刪除）或刪除。
- **R-85 待批准（更新後為 15 個）**：SECURITY DEFINER 核准清單須由協調員更新為本輪實測的
  15 個版本（見 §4.3 與末節第 3 節），取代 `fix-b04-results.md` 提案的 9 個版本。
  在批准前，R-85 維持 FAIL。
- **R-52／R-82／R-102 待確認**：三者為平行線漂移（reviews RLS），與本修復無關，
  但基線數字為 122／126；請協調員確認平行線是否已知／另案處理。
- **`tg_op is null` 防衛分支保留**：三個觸發器函數的該分支實際上不可達（直接呼叫在函數體
  執行前即被 PostgreSQL 拒絕），本輪只更正註解、未刪除分支（縱深防禦、最小改動）。
- **遠端未套用**：正式遠端 migration 仍須使用者另行批准；本輪未做任何遠端寫入、
  未索取或使用資料庫密碼。遠端套用前須注意 0011 已改（新 SHA 見 §1），REMOTE_APPLY.md
  的 0011 說明須隨本次修復更新（例如 `created_at` 鎖定行為與新的觸發器邏輯）。

## 6. REMOTE TEST REQUIRED（須真實 Supabase 才能驗證，本機 stub 無法覆蓋）

- 遠端套用修復版 0011 後核對物件：`maintain_retention_exception_updated` 含 F-RV-06
  的 `created_at` 鎖定邏輯（INSERT 覆寫為 `now()`、UPDATE 改寫明確拒絕）；
  其餘物件與第三波相同（CHECK 約束、3 個觸發器、4 個函數）。
- 以管理員真實 JWT 經 Data API 寫入例外時指定未來 `created_at`：寫入應成功但 `created_at`
  實際為寫入當下時間（覆寫），覆核日超過寫入當下＋365 天者應被 CHECK 拒絕
  （本機以 service_role／tester stub 驗證，B04-27）。
- 以管理員真實 JWT 嘗試 UPDATE 改寫 `created_at`：應明確被拒，列保持原值
  （本機驗證，B04-28／B04-29）。

## 待合併文件文字（本輪未直接改共享文件，以下文字供協調員／下一輪合併）

### 1. 管理員手動清理手冊（方案 B）補充——接續 fix-b04-results.md「待合併文件文字」第 1 節

> **清理期間補齊例外（F-RV-07 手冊句，2026-12-02）**
>
> - 清理期間補齊例外若回傳 UPDATE 0，代表對應日誌已被清理刪除（例外列隨日誌級聯消失）。
>   這不是寫入失敗，而是補齊來不及——該例外在清理快照時尚未有效（缺項），故對應日誌已被
>   刪除；請先確認該日誌是否確已刪除，再決定是否須以其他方式補救（日誌已刪者無法再為其建立例外）。
>
> **覆核日期上限與錨點保護（F-RV-06，2026-12-02）**
>
> - 例外建立日（`created_at`）由資料庫自動寫為建立當下時間，管理員寫入時指定的建立日會被
>   覆寫；建立後不得更改（UPDATE 改寫即被拒絕）。覆核日期最長不得超過例外建立日起 365 天
>   （資料庫 CHECK 約束強制，超過者寫入即被拒絕）——建立日既已鎖定，上限無法以未來日期繞過。

### 2. fix-b04-results.md §2.3 文字更正（F-RV-08，取代原文相關句子）

> - **內容最小化（沿用 B01 假名化方向）**：只有動作、例外列本身的 id、行為人
>   （`auth.uid()`）。**不含**原始日誌 UUID（`log_id`）、**不含**理由／解除條件文字
>   （理由可能含案件細節，解除條件可能含聯絡方式）。稽核鏈以例外列 id 對照
>   `retention_exceptions`；解除後例外列已刪，稽核列仍保留例外 id 與時間，
>   可追溯「何時有例外被解除」，但無法由此反推原始日誌內容（B04-23 驗證無外洩）。
> - **新增 SECURITY DEFINER 函數（名稱與理由）**：`log_retention_exception_change`
>   為 SECURITY DEFINER，理由：`audit_log` 依 0005 設計不開放任何 API 角色 INSERT
>   （只走 service_role 寫入），管理員經 Data API 新增／修改例外時，若觸發器以呼叫者
>   身份寫 `audit_log`，會被 RLS 擋下、整個例外寫入失敗。為使例外變更在任何呼叫路徑
>   下皆留痕，觸發器須以函數擁有者身份寫入（擁有者為 postgres／service_role，
>   bypassrls）。本函數只寫固定形狀的稽核列（動作字串固定、無呼叫者控制的自由文字），
>   除 DELETE 分支以主鍵查父日誌存在性外，不讀其他資料（該檢查僅判斷父日誌是否仍在、
>   不回傳、不寫入任何內容），無法被用來偽造任意稽核內容或洩漏資料；直接呼叫時
>   PostgreSQL 在函數體執行前即以 `trigger functions can only be called as triggers`
>   拒絕，連執行都進不去，更不會寫稽核列（函數體內的 `tg_op is null` 防衛分支實際上
>   不可達，僅為縱深防禦）。另兩個新觸發器函數（`maintain_retention_exception_updated`、
>   `guard_retention_exception_renewal`）皆非 DEFINER。R-85 影響見 §5 與「待合併文件文字」。
>
> （更正說明：原文「不讀其他資料」與「直接呼叫時無觸發上下文即原樣回傳、不寫稽核列」
> 兩處描述不準確，安全結論不變。migration 0011 內的對應註解已於第五波修復就地更正。）

### 3. TEST_PLAN.md —— 新增測試編號與 R-85 更新提案（接續 fix-b04-results.md 第 3 節）

> - 新增 B04-27～B04-29（F-RV-06 修復，本機通過 3／3，2026-12-02，
>   見 dbtest/14-b04-tests.sql 與 dbtest/stage-b/fix2-b04-results.md）：
>   B04-27 INSERT 指定未來 `created_at` 的重現被 CHECK 拒絕、指定過去 `created_at`
>   者被覆寫為 `now()`、B04-28 UPDATE 改寫 `created_at`（未來／過去日期）皆被拒、
>   B04-29 兩步繞過重現皆被拒且覆核日延至建立日＋366 天亦拒。
> - B04-19～B04-26 夾具調整（同上）：不再顯式指定 `created_at`（觸發器鎖定為 `now()`），
>   B04-19 邊界錨點改為 `now()`、B04-20 錨點改為從列上讀取實際建立日；斷言不變，
>   既有 26 項仍全數通過（本機 29／29 PASS）。
> - R-85 更新提案（待批准，**取代 fix-b04-results.md 的 9 個版本**）：SECURITY DEFINER 核准清單
>   在最終 migration 清單（0001–0012）下實測為 **15 個**，更新後預期字串為
>   `'advance_deletion_job,anonymize_user,avatar_paths_for_user,backfill_favorite_snapshots,cleanup_audit_logs,guard_conversation_daily_limit,guard_message_limit,guard_post_daily_limit,guard_report_daily_limit,handle_new_user,is_user_deletion_in_progress,list_orphan_avatar_prefixes,log_retention_exception_change,mark_avatar_manual_cleaned,mask_contact_on_write,start_deletion_job'`。
>   其中 B04 的兩個（`cleanup_audit_logs`、`log_retention_exception_change`）如預期在列；
>   其餘多出的 6 個（0010 的 `advance_deletion_job`／`is_user_deletion_in_progress`／
>   `start_deletion_job`、0012 的 `backfill_favorite_snapshots`、0006 的
>   `avatar_paths_for_user`／`list_orphan_avatar_prefixes`／`mark_avatar_manual_cleaned`）
>   來自平行線，非 B04 引入。在批准前，R-85 維持 FAIL（修復庫實測與該字串逐字一致）。

### 4. DECISIONS.md —— S0-L6 實作狀態補充（接續 fix-b04-results.md 第 2 節）

> - 錨點保護（2026-12-02，F-RV-06 修復）：例外建立日（`created_at`）由觸發器
>   `maintain_retention_exception_updated` 鎖定——INSERT 時覆寫為 `now()`、UPDATE 改寫即拒絕；
>   覆核日期上限（建立日＋365 天，CHECK 約束強制）自此無法以未來建立日繞過。
>   本機測試 29／29 PASS（dbtest/14-b04-tests.sql，B04-01～B04-29）＋並行 2／2 PASS
>   （dbtest/stage-b/b04-concurrency.sh）；基線 122／126（FAIL 為 R-52／R-82／R-102
>   平行線漂移與 R-85 待批准，見 TEST_PLAN.md 一節）。
