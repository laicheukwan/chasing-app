# B04 獨立審查報告 — S0-L6：90 天安全日誌保留期限（V02-SEC-06 階段 B，第二層）

> 審查者：獨立審查 Agent（未參與第一層實作，與修復者不同人）。
> 審查對象：修復者成果文件 `dbtest/stage-b/b04-results.md`、migration 0011、`dbtest/14-b04-tests.sql`。
> 分支：v0.2-accounts-sync（任務書給定 HEAD 06f76b39；本機工作目錄非 git 倉庫、`git ls-remote` 不可達，故 HEAD 未能獨立核對，以任務書為準）。絕未碰 main、未做遠端寫入、未索取或使用任何資料庫密碼。
> 測試環境：本機 PostgreSQL 17.12，叢集 `/var/lib/postgresql/testdata`，port 5433，socket `/tmp`。
> 審查庫（皆為審查者自建隔離庫，共用 `chasing_test` 全程未動）：
> - `chasing_test_rev_b04`：0001–0008＋0011（主審查庫，親手重跑基線＋14）
> - `chasing_test_rev_b04_ctrl`：0001–0008（對照庫，不含 0011）
> - `chasing_test_rev_b04_s0`：0001–0008＋0009＋0011（補跑 06 S0 全套）
> - `chasing_test_rev_b04_probe`：0001–0008＋0011（審查者自寫探針庫，獨立 as_of 與夾具）
> - `chasing_test_rev_b04_0010`：0001–0008＋0010（核查修復者提到的 0010 發現是否仍存在）
> 探針腳本（審查者自寫，未改工作區檔案）：`/tmp/rev-b04/probes.sql`、`/tmp/rev-b04/probes-auth.sql`、建庫腳本 `/tmp/rev-b04/setup-rev.sh`。

## 1. SHA 核對

| 檔案 | 成果文件所載 SHA | 審查者 `git hash-object` 實測 | 一致 |
| --- | --- | --- | --- |
| `supabase/migrations/20261202000011_log_retention.sql` | `35e008ffb122c147d236f1ee0290840e1a54fb04` | `35e008ffb122c147d236f1ee0290840e1a54fb04` | ✅ 一致 |
| `dbtest/14-b04-tests.sql` | `f2e25d0c4b047fefe86075b34b7d2595d24983f5` | `f2e25d0c4b047fefe86075b34b7d2595d24983f5` | ✅ 一致 |
| `dbtest/stage-b/b04-setup.sh` | `7a09766e7a53aaf4857384a2daf719615542b989` | `7a09766e7a53aaf4857384a2daf719615542b989` | ✅ 一致 |

## 2. 親手重跑結果

### 2.1 B04 新測試（`dbtest/14-b04-tests.sql`，審查者自建庫重跑）

**18／18 PASS，0 FAIL**——與修復者結論一致，逐項重現（B04-01～B04-18 全數 PASS，含 dry-run 分組、90 天邊界、缺項例外、覆核／解除到期、業務表不變、留痕、授權、參數防呆）。

### 2.2 基線回歸（審查者自建庫，0001–0008＋0011）

| 套件 | 審查者重跑（B04 庫） | 修復者自述 | 對照庫（無 0011，審查者重跑） |
| --- | --- | --- | --- |
| 03 RLS＋03c（R-01～R-55） | 54 PASS／0 FAIL | 54／0 | 54 PASS／0 FAIL |
| 05 授權（G-01～G-09） | 9 PASS／0 FAIL | 9／0 | 9 PASS／0 FAIL |
| 06 S0（S0-00～S0-08） | 僅 S0-04 PASS；S0-05～S0-08 NOT RUN | 同左 | 僅 S0-04 PASS；S0-05～S0-08 NOT RUN |
| 07 S2（R-56～R-70） | 15 PASS／0 FAIL | 15／0 | 15 PASS／0 FAIL |
| 08 第 6 輪（R-71～R-85） | 14 PASS／**1 FAIL（R-85）** | 同左 | 15 PASS／0 FAIL |
| 08 第 6 輪（G-10～G-14） | 5 PASS／0 FAIL | 5／0 | 5 PASS／0 FAIL |
| 09 第二輪（R-86～R-90、G-15～G-16） | 5＋2 PASS／0 FAIL | 同左 | 5＋2 PASS／0 FAIL |
| 10 第三輪（R-91～R-102） | 12 PASS／0 FAIL | 12／0 | 12 PASS／0 FAIL |
| **合計** | **117 PASS／1 FAIL／118** | 同左 | **118 PASS／0 FAIL／118** |

- **R-85**：審查者重現 FAIL，內容與修復者一致（`anonymize_user,cleanup_audit_logs,guard_message_limit,handle_new_user,mask_contact_on_write`）。對照庫 118／118 全過，證明 R-85 FAIL 唯一由 0011 造成，屬設計預期的清單變更；修復者提出的更新後預期字串與實測清單逐字一致。**確認**。
- **06 S0-04**：審查者重現「PASS 但原因錯誤」——拒絕原因為 `function public.anonymize_user(unknown, unknown) does not exist`（0009 未套用），非預期的 42501 權限拒絕。修復者的註記屬實。
- **06 S0-05～S0-08 NOT RUN**：審查者在 0001–0008＋0011 庫重現（06 檔在 S0-05 的 `grant execute … anonymize_user(uuid, text, int)` 處以 `function … does not exist` 中斷，exit=3）。**但審查者額外補跑**：在 `chasing_test_rev_b04_s0`（0001–0008＋**0009**＋0011）重跑 06，**S0-00～S0-08 9／9 PASS**，其中 S0-04 為真正的 `permission denied for function anonymize_user`（42501），其餘基線僅 R-85 FAIL。結論：0011 未造成任何 S0 回歸；修復者「待 0009 套用後重跑」一項已由本次審查補跑通過。

### 2.3 新增物件清單核對（B04 庫 vs 對照庫，pg 目錄逐項比對）

修復者稱 0011 新增「2 表、3 函數（僅 `cleanup_audit_logs` 為 SECURITY DEFINER）、2 條 RLS 政策、3 個索引」——實測完整，**無遺漏、無多餘物件**：

- 表：`retention_exceptions`、`retention_cleanup_runs`（皆已啟用 RLS）。
- 函數：`cleanup_audit_logs(boolean, integer, timestamptz)`、`has_valid_retention_exception(uuid, timestamptz)`、`warn_incomplete_retention_exception()`；其中僅 `cleanup_audit_logs` 為 SECURITY DEFINER（`has_valid` 為 STABLE SQL、非 DEFINER；`warn_…` 為普通觸發器函數、非 DEFINER）。SECURITY DEFINER 清單由對照庫 4 個變為 B04 庫 5 個，與 R-85 實測字串一致。
- 政策：`retention_exceptions 僅管理員可讀寫`（FOR ALL）、`retention_cleanup_runs 僅管理員可讀`（SELECT）。
- 觸發器：`trg_retention_exceptions_warn_incomplete`（僅 1 個）。
- 索引：`idx_retention_exceptions_review_due`、`idx_retention_exceptions_release_due`、`idx_audit_log_created_at`、`idx_retention_cleanup_runs_run_at`（另含主鍵／唯一鍵索引）。

## 3. 審查者自寫探針結果（修復者沒用過的案例，獨立 as_of `2026-12-03 00:00:00+00`）

| 編號 | 探針 | 結果 |
| --- | --- | --- |
| RV-P1／P1b | 邊界：剛好 90 天留、90 天＋1 秒刪；`review_due_at == as_of` 留、−1 秒刪；`release_due_at == as_of` 留、−1 秒刪；理由／解除條件空白字串刪；覆核已過但解除在未來仍刪（AND 邏輯，非 OR）；覆核＋3650 天留 | PASS |
| RV-P3 | 例外指向不存在的 log 列 → FK 拒絕，無孤兒例外 | PASS |
| RV-P4 | 兩次 dry-run 後 `audit_log`／`retention_cleanup_runs`／`retention_exceptions` 筆數皆不變 | PASS |
| RV-P5a | **並行：DELETE 執行期間提交的例外新增**（見 §4 F-RV-03） | **FAIL（新缺陷 P1）** |
| RV-P5b | 並行：例外在摘要計算期間（DELETE 開始前）提交 → 拋錯＋完整回滾 | PASS |
| RV-P6a | 普通使用者 B：讀例外／執行紀錄 0 列；INSERT 例外／執行紀錄被 RLS 拒絕；UPDATE／DELETE 例外 0 列被改動 | PASS |
| RV-P6b | 匿名：讀 0 列、INSERT 被拒、呼叫清理被拒；`has_valid_retention_exception` 對 anon 回 false（RLS 在函數內生效，無洩漏） | PASS（探針初版預期寫錯已更正，見 §5） |
| RV-P6c | 管理員 C：讀例外 2 筆、執行紀錄 2 筆；INSERT／UPDATE／DELETE 例外皆成功 | PASS |
| RV-P6d | service_role：讀例外／執行紀錄正常（bypassrls，Edge Function 路徑） | PASS |
| RV-P7 | 業務表 9 張筆數不變；執行紀錄＋1；保留例外剩 3 筆；`retention_cleanup` 摘要 1 筆 | PASS |
| RV-P8 | 覆核日期可延至 2036 年仍有效；表無 `updated_at`／`updated_by`；例外變更不寫 `audit_log` | OBSERVE（見 §4 F-RV-01／F-RV-02） |
| RV-P10 | 保留天數 1／3650 接受，−5 明確拒絕 | PASS |
| RV-P12 | 直接刪除日誌列 → 例外級聯消失，無孤兒例外 | PASS |
| RV-P13 | dry-run 回傳日期範圍非空（將刪筆數＞0 時） | PASS |

## 4. 新發現缺陷清單

### F-RV-03（P1）：並行核對無法攔截 DELETE 執行期間提交的例外新增，例外對應日誌會被靜默刪除

- **與設計宣稱不符**：0011 檔頭註解與 `b04-results.md` 皆稱「期間有並行寫入改動範圍（例如管理員剛補了一筆例外）→ 明確拋錯、整個清理交易回滾」。實測證明此保證只在「例外提交於摘要計算期間、DELETE 陳述開始之前」的窄窗口成立，**DELETE 陳述執行期間提交的例外完全不被攔截**。
- **重現方式（兩會話，審查者探針庫，皆可重現）**：
  1. 插入 3 筆舊日誌 M1／M2／M3（`login`，120 天前）。
  2. 會話 B：`BEGIN; SELECT … FROM audit_log WHERE id IN (M1,M2,M3) FOR UPDATE;` 鎖住三列。
  3. 會話 A：執行 `select * from cleanup_audit_logs(false, 90, '2026-12-03'::timestamptz)`；以 `pg_stat_activity` 確認 A 處於 `wait_event_type='Lock'`（阻塞於 DELETE 的列鎖）。
  4. 會話 B：為 M2 插入完整有效的例外（理由、覆核日 2027-01-01、解除條件齊全）並 `COMMIT`（`INSERT 0 1`、`COMMIT` 皆成功）。
  5. 結果：A 恢復後**成功回傳，無任何錯誤**，`login` 刪除 3 筆、保留 1 筆；M1／M2／M3 全數被刪（M2 的例外隨日誌級聯消失）；`retention_cleanup_runs` 新增一筆記 `login=3`。
  6. 對照實驗 RV-P5b：同一例外若在摘要計算期間提交（20 萬筆 bulk 列使摘要耗時約 13 秒，於摘要期間提交），A 拋錯「清理筆數與 dry-run 摘要不一致（預期 200003 筆、實際刪除 200002 筆）」並完整回滾（C1／C2／C3 與 20 萬 bulk 列皆在、runs 不變）。
- **原因**：READ COMMITTED 下，DELETE 陳述的快照取於陳述開始時；執行期間才提交的例外列對該快照不可見，且 `has_valid_retention_exception`（STABLE）在該陳述內沿用同一快照。摘要與實際筆數的核對只能比出「摘要快照與 DELETE 開始快照之間」的差異，覆蓋不了 DELETE 執行期。
- **影響**：清理大表需數秒時，管理員在清理期間補的例外（例如事故調查中緊急保留某筆日誌）會無效且無任何告警；例外機制的「逐筆保留」保證在並行下破裂；執行紀錄還會把該筆記為已刪除，事後難以察覺。
- **修復方向（建議，不由審查者實作）**：函數開頭 `LOCK TABLE public.retention_exceptions IN SHARE MODE`（擋住清理期間的例外寫入直至提交，鎖粒度最小且只影響例外表）；或 `SET LOCAL TRANSACTION ISOLATION LEVEL SERIALIZABLE`（並行寫入改動謂詞範圍時以 40001 失敗重試）；或執行後以新快照再驗證已刪 id 是否曾有有效例外（需先改級聯行為，較複雜，不建議）。修復後須以 RV-P5a／RV-P5b 兩種時序重測。
- **附帶反駁**：修復者以「清理函數有摘要／實際筆數核對」為由未跑 04 並行測試——此理由不成立，核對並非完整的並行防護，並行面向須補驗證。

### F-RV-01（P2）：覆核日期無上限，管理員可實質無限期保留單筆日誌

- **重現**：例外 `review_due_at` 設為 as_of＋3650 天仍判有效、對應日誌保留；再 `UPDATE review_due_at = '2036-12-03'` 仍有效；可反覆延長，無任何機器上限。
- **影響**：STAGE-B-PREP §1.1「禁止無限期保存」目前只靠管理員自律；單筆日誌可被無限期保留（雖須逐筆操作、不可批量保留全部，但與「例外須有解除條件、不得靜默續留」的精神有落差）。
- **建議**：定案覆核日期上限（例如自例外建立日起 ≤1 年）或單次延長上限，並寫入管理員手冊；若協調員接受「管理員逐筆明確延長即為合規」，則將此項降為文件註記。

### F-RV-02（P2）：例外的新增／續留／解除無任何留痕，事後無法稽核

- **重現**：`retention_exceptions` 無 `updated_at`／`updated_by` 欄位（`information_schema` 核實）；管理員 UPDATE `review_due_at` 後，`audit_log` 內無任何對應記錄（僅有清理本身的 `retention_cleanup` 摘要）。
- **影響**：無法事後回答「誰在何時延長了哪筆例外」；例外機制本身的濫用（例如反覆延長）無跡可查。
- **建議**：加 `updated_at`＋`updated_by` 欄位，或以觸發器將例外變更寫入 `audit_log`（例如 `retention_exception_updated` 摘要，不含日誌內容）。

### F-RV-05（P3，觀察項）：全數保留的動作列，dry-run 日期範圍為 NULL

- **重現**：執行後再 dry-run，`account_deleted` 列為 `to_delete=0、exceptions_retained=2、oldest/newest=NULL`（`min／max … filter` 無符合列時為 NULL）。
- **影響**：無資料正確性問題；但 STAGE-B-PREP §1.4 要求 dry-run 輸出「日期範圍」供管理員核對，全保留時範圍為空易生誤解。
- **建議**：手冊註明「將刪為 0 的動作列日期範圍為空屬正常」，或回傳保留列的日期範圍並加欄位說明（後者改動較大，前者即可）。

## 5. 已排除的疑似問題（驗證後無問題，不列為缺陷）

- **F-RV-04（已排除）**：`has_valid_retention_exception` 對 `anon`／`authenticated` 開放 EXECUTE，初看像「已知 log UUID 即可探測例外有效性」的洩漏點。實測：該函數**非** SECURITY DEFINER，函數內的 `retention_exceptions` 查詢受 RLS 約束——anon 與非管理員 B 呼叫一律回 `false`，管理員 C 與 service_role 回 `true`（同一 log id、同一 as_of 三方驗證）。無洩漏。探針初版預期 `true` 為探針錯誤，已更正為 PASS。
- **`cleanup_audit_logs` 的 EXECUTE 授權出現 PUBLIC**：PostgreSQL 函數預設 ACL 即允許 PUBLIC 執行，非 0011 造成；函數內部以 `session_user`／`is_admin()` 把關（B04-13／B04-14 已驗證），無越權。
- **`grant execute on warn_incomplete_retention_exception() to anon…`**：觸發器函數不需要 EXECUTE 授權，多餘但無害。

## 6. 對修復者結論的逐項確認／反駁

| 修復者結論 | 審查結果 |
| --- | --- |
| 新測試 18／18 PASS | ✅ 確認（審查者自建庫逐項重現） |
| 回歸唯一差異 R-85，屬設計預期 | ✅ 確認（對照庫 118／118 全過；更新後預期字串與實測清單逐字一致） |
| 06 S0-05～S0-08 NOT RUN（0009 未套用，非 B04 回歸） | ✅ 確認原因；**且已由審查者補跑**：含 0009 的庫 S0-00～S0-08 9／9 PASS，S0-04 為真正的 42501 拒絕 |
| S0-04 PASS 但拒絕原因為函數不存在 | ✅ 確認（實測 detail 如修復者所述） |
| 04 並行 NOT RUN（清理函數有筆數核對，故不需並行驗證） | ❌ **反駁**：RV-P5a 證明筆數核對覆蓋不完整（F-RV-03，P1）；並行面向須補驗證 |
| 例外三項缺一不可、覆核逾期清理、解除到期清理、90 天邊界 | ✅ 確認（獨立 as_of 與夾具重現，另覆蓋 `== as_of` 精確邊界與空白字串、AND 邏輯組合） |
| dry-run 絕不寫入、執行筆數＝dry-run 筆數 | ✅ 確認（RV-P4、RV-P5b 對照實驗） |
| 業務表、備份、匿名化保留歷史不受影響 | ✅ 確認業務表 9 張筆數不變；備份與匿名化保留歷史為政策層面（函數只刪 `audit_log`，程式碼與目錄比對佐證），未發現反例 |
| 新增 SECURITY DEFINER 函數清單完整（僅 `cleanup_audit_logs`） | ✅ 確認（pg 目錄逐項比對，無遺漏、無多餘物件） |
| 方案 A 只做設計、本輪不寫觸發程式碼 | ✅ 確認（0011 內無 Edge Function 程式碼，僅設計註解） |
| 0010 `guard_deletion_in_progress` 有單一 CASE 實作缺陷（其他任務範圍的發現） | ❌ **過時**：目前檔案已是 IF／ELSIF 寫法（含「不得以單一 CASE」註解），審查者以 tester 身份 INSERT posts 成功，缺陷已不存在於目前檔案；請協調員確認平行線是否已修復，不列入 B04 缺陷 |

## 7. 整體驗收建議

**不通過（有條件）——須修復 F-RV-03（P1）後重審。**

- 通過的部分：保留規則、例外三項、覆核／解除到期、90 天邊界、dry-run 不寫入、授權與 RLS、業務表隔離、留痕、參數防呆，皆經親手重跑與獨立探針驗證正確；回歸除 R-85 預期變更外無其他差異；新增物件清單完整；S0 全套（含 0009）亦無回歸。
- 不通過的理由：F-RV-03 是核心機制的真缺口——清理函數宣稱的並行保護在 DELETE 執行期間失效，管理員在清理期間補的例外會被靜默刪除且無告警；修復者更以該核對為由略過並行測試，論證已被證偽。此缺陷須修復（建議鎖 `retention_exceptions` 或等效措施）並以 RV-P5a／RV-P5b 兩種時序重測通過後，方可驗收。
- F-RV-01／F-RV-02（P2）建議同批處理：F-RV-01 涉及已批准決策「禁止無限期保存」的落實，至少須由協調員定案覆核上限政策；F-RV-02 為稽核完整性缺口，可記入跟進清單。
- F-RV-05（P3）僅需手冊一句话註明。
- R-85 核准清單更新（4→5 個，含 `cleanup_audit_logs`）建議隨本次修復一併批准，否則基線維持 1 FAIL。
- 遠端套用與遠端驗收仍待使用者另行批准；本次審查未做任何遠端操作。

## 附錄：審查執行記錄

- 審查庫建立：`/tmp/rev-b04/setup-rev.sh`（審查者自寫；明確清單 0001–0008＋0011，未用 glob、未跑 `rebuild-pg17.sh`、未動共用庫與遠端）。
- 探針結果表：`chasing_test_rev_b04_probe.public.rev_probe_results`（RV-P1～RV-P13、RV-P5a／P5b、RV-P6a～P6d；15 項中 13 PASS、1 FAIL（RV-P5a）、1 OBSERVE（RV-P8））。
- 透明說明：核查 0010 時，審查者一次臨時操作曾以未轉換庫名的 `02b-fixtures.sql` 連到共用 `chasing_test`，但首條寫入即因重複主鍵失敗、`ON_ERROR_STOP=1` 立即中止，0 列寫入，共用庫未被改動；隨後改用轉換後副本重建隔離庫完成核查。
