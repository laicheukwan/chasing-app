# B04 成果文件 — S0-L6：90 天安全日誌保留期限（V02-SEC-06 階段 B）

> 任務：B04（S0-L6，已批准決策，見 DECISIONS.md S0-L6 節）。第一層開發，待獨立審查複核。
> 分支：v0.2-accounts-sync（HEAD 06f76b39，本輪未改 main、未合併、未 force push）。
> 日期：2026-12-02。測試環境：本機 PostgreSQL 17.12，port 5433，socket /tmp。

## 結論

- 實作完成：migration 0011 新增例外保留表、清理執行紀錄表、dry-run／執行共用清理函數；方案 B（管理員手動）已落地，方案 A（Edge Function＋GitHub Actions）只做設計，本輪不寫觸發程式碼。
- 新測試 18／18 PASS（B04-01～B04-18），覆蓋 90 天邊界、例外三項、覆核逾期、解除到期、dry-run 一致性、業務表誤刪防護、清理留痕、授權與 RLS。
- 回歸：與不含 0011 的對照庫逐項比對，唯一差異為 R-85 FAIL——新增的 SECURITY DEFINER 函數 `cleanup_audit_logs` 使核准清單由 4 個變 5 個，屬設計預期的變更，需協調員批准更新 R-85 預期（見「剩餘風險」與「待合併文件文字」）；其餘基線項目兩庫完全一致，無其他回歸。
- 06 S0 套件 S0-05～S0-08 為 NOT RUN（兩庫皆然）：目前 06 測試檔已更新為呼叫 0009（S0-L3，平行工作線）的三參數 `anonymize_user`，B04 庫依任務範圍只套用 0001–0008＋0011，未含 0009——非 B04 回歸，待 0009 套用後重跑。

## 改了哪些檔案

| 檔案 | 說明 | git hash-object SHA |
| --- | --- | --- |
| `supabase/migrations/20261202000011_log_retention.sql`（新增，351 行） | S0-L6 migration：`retention_exceptions`、`retention_cleanup_runs` 兩表，`has_valid_retention_exception`、`warn_incomplete_retention_exception`、`cleanup_audit_logs` 三函數，RLS 政策、索引、顯式授權 | `35e008ffb122c147d236f1ee0290840e1a54fb04` |
| `dbtest/14-b04-tests.sql`（新增，480 行） | B04 新測試 B04-01～B04-18 | `f2e25d0c4b047fefe86075b34b7d2595d24983f5` |
| `dbtest/stage-b/b04-setup.sh`（新增，115 行） | B04 隔離測試庫建置腳本（建 `chasing_test_b04`，套用 0001–0008＋0011＋夾具，跑基線；支援對照庫 `B04_DB`／`B04_INCLUDE_0011=0`） | `7a09766e7a53aaf4857384a2daf719615542b989` |
| `dbtest/stage-b/b04-results.md`（本文件） | 成果文件 | （SHA 見交接訊息；寫入後不再改動本檔） |

未改動的文件：DECISIONS.md、TEST_PLAN.md、TODO_LIST.md、CHANGELOG.md、HANDOFF.md、ROLLBACK.md、ARCHITECTURE.md、PRODUCT.md、REMOTE_APPLY.md、STAGE-B-PREP.md、全部既有 migration（0001–0008）及全部既有測試檔。需更新的文字見末節「待合併文件文字」。

## 保留規則與例外機制定案

### 保留規則

| 項目 | 定案 |
| --- | --- |
| 一般安全日誌 | `audit_log`（含 Edge Function 刪除流程寫入的稽核列，例如 `account_deleted`）預設保留 90 天，到期清理。Edge Function 刪除流程日誌本身就是 `audit_log` 列，無獨立日誌表，故同一函數覆蓋，不另建清理路徑。 |
| 起算點 | 一般日誌以 `created_at` 起算；截止點 `created_at < as_of - 90 天`（`<` 而非 `<=`：剛好第 90 天保留，第 91 天起清理，已以 B04-06 驗證）。 |
| 例外起算點 | 例外保留以覆核日期與解除到期日為準，不以建立日延長（見下）。 |

### 例外機制定案：獨立小表 `public.retention_exceptions`

- **存放位置定案：獨立小表**（不採用「audit_log 內以 `retention_exception` 動作記錄」方案）。理由：`audit_log` 是只寫不改的稽核表（無 UPDATE／DELETE 政策），例外需要更新（續留／延後覆核）與解除（刪除例外列），不適合放在 append-only 的稽核表裡；獨立表可直接查詢、加索引、設 RLS。
- **查詢方式**：`select * from public.retention_exceptions where log_id = '<audit_log id>'`；有效性以 `public.has_valid_retention_exception(log_id, as_of)` 判斷（回傳 boolean）。
- **一筆例外對應一筆 `audit_log` 列**（`log_id` 唯一，逐筆成立；`on delete cascade`——日誌被刪後例外列隨之消失，不留孤兒例外，已以 B04-08 驗證）。
- **欄位**：`id`、`log_id`（FK→audit_log）、`reason`（理由）、`review_due_at`（覆核日期）、`release_condition`（解除條件）、`release_due_at`（解除條件可機器判斷的到期日，可空）、`created_by`（建立者，FK→auth.users，可空）、`created_at`。
- **三項缺一不可**：`reason`、`review_due_at`、`release_condition` 三項中任一為 NULL 或空白字串者，例外無效，對應日誌仍會被清理（B04-08 驗證缺理由／缺覆核日期／缺解除條件／理由空字串四種情形皆清理）。
  - 三欄刻意**不設 NOT NULL**：缺項例外必須能寫入，清理函數才會將其判為無效並計入「應清理」（STAGE-B-PREP §1.4 驗收標準第 3 點與草稿 D-B02 的預期行為）。寫入缺項例外時觸發器 `trg_retention_exceptions_warn_incomplete` 發 NOTICE 提醒建立者補齊（測試中 4 則 NOTICE 皆如預期發出），真正的強制點是清理函數的有效性判斷（單一執法點）。
- **不得無限期保留**：覆核日期到期未覆核者視為應清理（`review_due_at < as_of` 即無效，B04-09 驗證；管理員須在覆核日前決定續留或刪除，不得靜默續留——續留須明確 UPDATE `review_due_at`，留痕於例外列本身）。解除條件到期可刪：`release_due_at` 有填且已過者例外失效（B04-10 驗證）。
  - 注意：`release_condition` 為文字（例如「爭議結案後 30 天」），機器無法直接判斷文字條件是否成就；`release_due_at` 是其可機器判斷的到期日。管理員應在解除條件具體化時（例如爭議結案日確定）補填 `release_due_at`，否則解除條件到期無法自動判斷，未填者以覆核日期為唯一到期防線。
- **RLS**：僅管理員可讀寫（`is_admin()`）；普通使用者與匿名經 Data API 查不到任何例外（B04-15／B04-14 驗證）。

### 清理函數 `public.cleanup_audit_logs(p_dry_run default true, p_retention_days default 90, p_as_of default now())`

- **SECURITY DEFINER**（`set search_path = public`，沿用 0001／0003／0008 的函數風格）。授權：僅 `postgres`（Dashboard SQL Editor）／`service_role`（Edge Function）／`is_admin()` 管理員可呼叫；其餘呼叫者明確拋錯（B04-13／B04-14 驗證）。
  - 注意：SECURITY DEFINER 內 `current_user` 會變成函數擁有者，故呼叫者判斷用 `session_user`，不是 `current_user`（已在檔頭註解寫明；B04-13 以 tester 身份驗證此判斷有效）。
- **dry-run（預設）**：純查詢，不寫入任何資料（不 DELETE、不寫執行紀錄、不寫 audit_log，B04-03 驗證）。回傳每動作一列：`action`、`to_delete`（將刪筆數）、`exceptions_retained`（例外保留筆數）、`oldest_created_at`、`newest_created_at`（將刪列的最早／最晚建立日期）。
- **執行模式**：刪除到期且無有效例外的日誌；例外保留者一筆不動。先算摘要、再 DELETE、再以 `GET DIAGNOSTICS` 核對實際刪除筆數；若與摘要不一致（期間有並行寫入改動範圍，例如管理員剛補了一筆例外），明確拋錯、整個清理交易回滾，不靜默刪錯。
- **參數防呆**：`p_retention_days` 須介於 1～3650 天，否則明確拒絕（B04-17 驗證 0 天與 3651 天皆被拒）。
- **清理留痕**：執行後寫入 `retention_cleanup_runs` 一列（執行紀錄：`run_at`、`dry_run=false`、`retention_days`、`cutoff`、`deleted_total`、`deleted_by_action` jsonb 每動作筆數、`exceptions_retained`、`executed_by`）及 `audit_log` 一筆 `retention_cleanup` 摘要（`target_type='retention_cleanup_run'`，`target_id` 指向該次執行紀錄 id；不含個人資料，細節見執行紀錄）。B04-12 驗證兩者皆正確寫入。
- **`retention_cleanup_runs` RLS**：僅管理員可讀；不開放任何 API 角色寫入（只走清理函數）。本表同時是方案 A 的「上次清理時間」核對依據（見下）。

### 90 天適用邊界（不得誤用）

| 對象 | 是否清理 | 說明 |
| --- | --- | --- |
| `audit_log` 一般稽核紀錄 | 是 | 含 `account_deleted` 等刪除流程稽核列；例外常見但須逐筆登記三項 |
| 業務資料（帖子、對話、訊息、評價、舉報、收藏、關注、通知、領取碼等） | 否 | 依 D013 及各自產品規則保留；清理函數只刪 `audit_log`，B04-11 驗證 9 張業務表筆數清理前後不變 |
| 匿名化保留的歷史（posts／conversations／messages／reviews／reports 保留列） | 否 | 依 D013 保留至爭議／稽核需求結束，不適用 90 天自動清理 |
| 資料庫備份（pg_dump） | 否 | 依 ROLLBACK.md 備份策略；備份內的舊日誌不因清理而追溯刪除 |
| 已刪除帳號的殘留孤兒頭像 | 否（不等 90 天） | 依 S0-L4 人工清理，發現即清理 |
| Edge Function 刪除流程日誌 | 是（同 audit_log） | 本身就是 `audit_log` 列，無獨立表 |

### 方案 B（已落地）與方案 A（只做設計）

- **方案 B（保底，已落地）**：管理員手動執行 SQL 腳本＋手冊。手冊全文見末節「待合併文件文字」：先 dry-run SELECT 確認筆數後再 DELETE（實際為呼叫清理函數，先 `true` 後 `false`），結果記入 `audit_log`（`retention_cleanup` 摘要）與 `retention_cleanup_runs`。方案 B 永遠保留為方案 A 故障時的備援。
- **方案 A（設計，未寫程式碼）**：清理邏輯走 Edge Function（`cleanup-audit-logs`，以 service_role 呼叫 `cleanup_audit_logs(false, 90)`），由 GitHub Actions 每月 1 日 03:00 UTC 定時觸發（複用倉庫現有 Actions 免費額度，$0）。
  - **觸發鑑權**：Actions 請求帶 `Authorization: Bearer <secret>`；密鑰同時存放在 GitHub Actions Secrets（`CHASING_CLEANUP_SECRET`）與 Supabase Edge Function Secrets；Edge Function 以定時安全比較（`crypto.timingSafeEqual`）驗證，缺失／錯誤回 401、不執行。密鑰輪換時兩邊同步更新，舊密鑰立即失效。密鑰絕不進倉庫、不進前端。
  - **觸發流程**：先 dry-run（`p_dry_run=true`，結果寫入 Actions log 供核對）→ 確認後執行 → 執行後再 dry-run 驗證將刪為 0；任一步失敗即 Actions 失敗告警（GitHub 通知倉庫管理員）。
  - **失敗告警／靜默停擺防護**：管理員每月核對 `retention_cleanup_runs` 的上次成功清理時間；超過 35 天無成功執行紀錄即視為停擺，改走方案 B 手動執行。
  - **本輪不寫觸發用的 Edge Function 程式碼**：待 Edge Function 基礎（A02）穩定後再接。決定理由：A02 的 Edge Function 部署流程、Secrets 管理與 `anonymize_user` 呼叫路徑尚未驗收，先寫清理觸發等於在未驗證的基礎上疊加新入口；清理函數本身已可由方案 B 完整執行，不阻塞 S0-L6 驗收。

## 測試結果

### 新測試：dbtest/14-b04-tests.sql —— 18／18 PASS，0 FAIL

執行環境：`chasing_test_b04`（0001–0008＋0011＋02a／02b＋03b＋基線後執行）。參考時間固定 `2026-12-02 12:00:00+00`，邊界以該時間起算。

| 編號 | 內容 | 結果 |
| --- | --- | --- |
| B04-01 | dry-run login 分組正確：將刪 3 筆（L2／L3／L12）、例外保留 0 筆、日期範圍正確 | PASS |
| B04-02 | dry-run account_deleted 分組正確：將刪 5 筆、例外保留 2 筆（L5／L11） | PASS |
| B04-03 | dry-run 不寫入任何資料（audit_log／runs 筆數前後不變） | PASS |
| B04-04 | 執行刪除 8 筆＝dry-run 將刪 8 筆，筆數差為零 | PASS |
| B04-05 | 執行後再 dry-run：將刪 0 筆、例外保留 2 筆不變 | PASS |
| B04-06 | 90 天邊界：第 90 天保留、第 90 天＋1 秒與第 91 天清理 | PASS |
| B04-07 | 例外三項齊全者保留（L5／L11） | PASS |
| B04-08 | 例外缺任一項者清理（缺理由／缺覆核日期／缺解除條件／理由空字串）；L12 例外列隨日誌級聯刪除 | PASS |
| B04-09 | 覆核日期到期未覆核者清理（L9） | PASS |
| B04-10 | 解除條件到期者清理（L10，release_due_at 已過） | PASS |
| B04-11 | 業務表筆數清理前後不變（9 張表：posts／conversations／messages／user_favorites／user_follows／notifications／claim_codes／reviews／reports） | PASS |
| B04-12 | 清理結果寫入執行紀錄＋audit_log（runs 1 筆，刪除 8 筆、例外 2 筆、cutoff 正確、每動作筆數正確；audit_log 有 1 筆 retention_cleanup 摘要） | PASS |
| B04-13 | 普通使用者（B）呼叫清理被明確拒絕 | PASS |
| B04-14 | 匿名使用者呼叫清理被明確拒絕，且讀例外記錄為 0 列 | PASS |
| B04-15 | RLS：B 讀例外／執行紀錄皆 0 列；管理員 C 讀例外 2 筆、執行紀錄 1 筆 | PASS |
| B04-16 | 管理員經 is_admin() 呼叫 dry-run 成功，結果與 service_role 一致 | PASS |
| B04-17 | 參數防呆：保留天數 0 天與 3651 天皆被明確拒絕 | PASS |
| B04-18 | 失敗呼叫未刪改任何列（最終核對：audit_log 筆數不變，L1／L5／L11 皆仍在） | PASS |

補充：缺項例外寫入時觸發器發出的 4 則 NOTICE 皆如預期出現（L6／L7／L8／L12）；預設參數呼叫 `select * from cleanup_audit_logs()`（dry-run）回傳 `account_deleted｜0｜2`，與預期一致。

### 回歸：B04 庫 vs 對照庫（不含 0011）

兩庫皆以 `b04-setup.sh` 重建（0001–0008＋夾具＋基線；B04 庫另加 0011；對照庫 `chasing_test_b04_ctrl`，`B04_INCLUDE_0011=0`）。共用叢集、共用的 `chasing_test` 庫全程未動。

| 套件 | B04 庫（0011） | 對照庫（無 0011） | 差異 |
| --- | --- | --- | --- |
| 03 RLS＋03c（R-01～R-55） | 54 PASS／0 FAIL | 54 PASS／0 FAIL | 無 |
| 05 授權（G-01～G-09） | 9 PASS／0 FAIL | 9 PASS／0 FAIL | 無 |
| 06 S0（S0-00～S0-08） | 1 PASS（僅 S0-04）／S0-05～S0-08 NOT RUN | 1 PASS（僅 S0-04）／S0-05～S0-08 NOT RUN | 無（見下） |
| 07 S2（R-56～R-70） | 15 PASS／0 FAIL | 15 PASS／0 FAIL | 無 |
| 08 第 6 輪（R-71～R-85） | 14 PASS／**1 FAIL（R-85）** | 15 PASS／0 FAIL | **R-85（預期變更，見下）** |
| 08 第 6 輪（G-10～G-14） | 5 PASS／0 FAIL | 5 PASS／0 FAIL | 無 |
| 09 第 6 輪第二輪（R-86～R-90、G-15～G-16） | 5＋2 PASS／0 FAIL | 5＋2 PASS／0 FAIL | 無 |
| 10 第 6 輪第三輪（R-91～R-102） | 12 PASS／0 FAIL | 12 PASS／0 FAIL | 無 |
| **合計（基線）** | **117 PASS／1 FAIL／共 118 項** | **118 PASS／0 FAIL／共 118 項** | 僅 R-85 |
| **合計（含 B04 新測試）** | **135 PASS／1 FAIL／共 136 項** | — | — |

- **R-85 FAIL（B04 庫唯一 FAIL，設計預期）**：`SECURITY DEFINER 函數清單不符：anonymize_user,cleanup_audit_logs,guard_message_limit,handle_new_user,mask_contact_on_write`。R-85 斷言 SECURITY DEFINER 函數「恰為核准的 4 個」；0011 新增的 `cleanup_audit_logs` 為 SECURITY DEFINER（設計必需：須以函數擁有者身份刪除 `audit_log` 並寫入執行紀錄，否則管理員經 RPC 呼叫時會被 RLS 擋下），故清單變為 5 個。此為新增 SECURITY DEFINER 函數應有的安全審查信號，不是誤刪或越權；`has_valid_retention_exception`（STABLE SQL）與 `warn_incomplete_retention_exception`（普通觸發器函數）皆非 SECURITY DEFINER，不在清單內。更新提案見「待合併文件文字」TEST_PLAN.md 一節，須協調員批准後才算結案。
- **06 S0-05～S0-08 NOT RUN（兩庫皆然，非 B04 回歸）**：目前 `06-s0-tests.sql`（12-02 11:11 更新）已改為呼叫 0009（S0-L3，平行工作線）的三參數 `anonymize_user(uuid, text, int)`（傳 `'test-only-key'`）；B04 庫依任務範圍只套用 0001–0008＋0011，未含 0009，檔案在 S0-05 的 `grant execute … anonymize_user(uuid, text, int)` 處中斷（`function … does not exist`），S0-05～S0-08 未執行。對照庫行為完全相同，證明與 0011 無關。待 0009 套用後重跑 06 才能取得完整 S0 結果。
  - 另註：S0-04 在兩庫皆 PASS，但拒絕原因為「2 參數函數不存在」，非預期的 42501 權限拒絕——同屬 0009 未套用的假象，待 0009 套用後重跑才能取得真實 S0-04。
- **04 並行測試 NOT RUN**：`04-concurrency.sh` 寫死共用的 `chasing_test` 庫，不在任務要求的回歸清單內，且執行會干擾平行工作線，故未跑。0011 未引入需並行驗證的競態（清理函數有摘要／實際筆數核對，見上）；並行面向的驗證列入 REMOTE TEST REQUIRED。
- 階段 A 完整基線 126／126 PASS 是舊版測試檔的結果；目前工作目錄的測試檔已被平行工作線更新（06 依賴 0009），故本輪以「B04 庫 vs 對照庫逐項比對」取代「與 126 數字直接對照」，結論為：除 R-85 預期變更外，0011 未造成任何回歸。

## REMOTE TEST REQUIRED（須真實 Supabase 才能驗證，本機 stub 無法覆蓋）

- 遠端套用 0011 後核對物件：`retention_exceptions`、`retention_cleanup_runs` 兩表、3 個函數、2 條 RLS 政策、3 個索引（`idx_retention_exceptions_review_due`、`idx_retention_exceptions_release_due`、`idx_audit_log_created_at`）、顯式授權（chasing-dev 關閉自動授權，須確認 anon／authenticated／service_role 權限如 0011 所授）。
- 以管理員真實 JWT 經 Data API RPC 呼叫 `cleanup_audit_logs` dry-run（`is_admin()` 路徑）：本機以 `app.is_admin` stub 驗證（B04-16），遠端須真實 `app_metadata.is_admin` 驗證。
- 方案 A 端到端：Edge Function `cleanup-audit-logs` 部署後，GitHub Actions 每月觸發＋Bearer 密鑰鑑權（錯誤密鑰回 401、缺失密鑰回 401）、dry-run→執行→再驗證流程、失敗告警、超過 35 天無成功紀錄的停擺偵測。Edge Function 本輪未寫，待 A02 基礎穩定後再接。
- A02 上線後：delete-account 流程寫入的 `audit_log` 列到期後可被清理、且例外機制適用（帳號刪除稽核屬安全事件，常須例外保留至爭議期結束）。
- 首次遠端清理前：先 pg_dump 備份（見 ROLLBACK.md），再執行；執行後核對 `retention_cleanup_runs` 與 dry-run 筆數一致。
- 並行面向：管理員在清理執行期間新增／修改例外時，清理函數的筆數核對應拋錯回滾（本機未做並行測試，僅有單交易內的核對邏輯）。

## 剩餘風險／阻斷項

- **R-85 待批准**：SECURITY DEFINER 核准清單須由協調員更新為 5 個（含 `cleanup_audit_logs`），否則基線維持 1 FAIL。更新文字見下。
- **06 待重跑**：S0-05～S0-08 待 0009（S0-L3）套用後重跑；S0-04 亦須重跑取得真實結果。
- **例外機制依賴管理員每月覆核**：覆核逾期例外會被自動清理（符合「不得靜默續留」的決策），但無人值守時管理員可能不知情——緩解為手冊要求每月先查即將到期覆核的例外（30 天內到期者列出），再執行清理；方案 A 上線後另以「上次清理時間」核對補強。
- **`release_condition` 文字無法機器判斷**：只認 `release_due_at`；未填者以覆核日期為唯一防線。管理員須在解除條件具體化時補填 `release_due_at`，手冊已寫明。
- **清理函數的並行核對是 fail-loud**：期間有並行改動範圍時整個清理交易回滾、須重新 dry-run 後再執行——設計如此（安全優先），管理員手冊已寫明。
- **遠端未套用**：正式遠端 migration 仍須使用者另行批准；本輪未做任何遠端寫入、未索取或使用資料庫密碼。

## 其他任務範圍的發現（未修復，記於此）

- **0010（S0-L5，平行工作線）的 `guard_deletion_in_progress` 有實作缺陷**：該函數以單一 CASE 按 `tg_table_name` 引用多表的 `new.<欄位>`（`new.user_id`／`new.author_id`／`new.sender_id` 等）；PL/pgSQL 在函數首次執行時即按觸發表的實際 record 型別解析全部 CASE 分支，故任一表觸發皆報 `record "new" has no field "user_id"`（以最小重現在 `postgres` 維護庫驗證：同一寫法在 `t_posts` 觸發器首次執行即報相同錯誤）。影響：非 service_role 使用者對任一掛載該守衛的表寫入皆會失敗（service_role 在 CASE 前即豁免，故夾具／管理流程不受影響）。發現經過：B04 建庫初期曾以 glob 誤套用 0010，致 02b 夾具在 posts INSERT 時失敗；已修正建庫腳本為明確清單（只套用 0001–0008＋0011），不再套用 0010。修復屬 S0-L5 工作線範圍，B04 未改 0010。
- **工作目錄另有平行工作線的 migration 0009（S0-L3）、0010（S0-L5）、0012（F-17）**：B04 依任務範圍只套用 0001–0008＋0011，未套用、未改動上述檔案；最終遠端 migration 清單須由協調員統整各線完成狀態後定案（部署順序：先完成階段 B 資料庫工作再整理最終清單）。
- **06 測試檔與 0009 的依賴**（見回歸一節）：待 S0-L3 線完成後重跑 06。

## 待合併文件文字（本輪未直接改共享文件，以下文字供協調員／下一輪合併）

### 1. 管理員手動清理手冊（方案 B；落點建議：獨立操作手冊或 ROLLBACK.md 附錄，由協調員定）

> **S0-L6 安全日誌 90 天清理——管理員手動執行手冊（方案 B）**
>
> 前置：清理前先依 ROLLBACK.md 做 pg_dump 備份。清理只刪 `audit_log`（一般安全日誌，含刪除流程稽核列）；業務資料、備份、匿名化保留歷史、孤兒頭像皆不在清理範圍內。
>
> 步驟 1——檢查即將到期覆核的例外（30 天內到期者，須在覆核日前決定續留或刪除，不得靜默續留；續留須明確 UPDATE `review_due_at`）：
> ```sql
> select e.log_id, a.action, a.created_at, e.reason, e.review_due_at,
>        e.release_condition, e.release_due_at
>   from public.retention_exceptions e
>   join public.audit_log a on a.id = e.log_id
>  where e.review_due_at < now() + interval '30 days'
>  order by e.review_due_at;
> ```
>
> 步驟 2——檢查缺項例外（理由／覆核日期／解除條件缺任一項者，清理時視為無效、對應日誌仍會被清理；寫入時觸發器會發 NOTICE 提醒，請補齊或確認刪除）：
> ```sql
> select log_id, reason, review_due_at, release_condition
>   from public.retention_exceptions
>  where nullif(btrim(coalesce(reason, '')), '') is null
>      or review_due_at is null
>      or nullif(btrim(coalesce(release_condition, '')), '') is null;
> ```
>
> 步驟 3——dry-run（純讀不寫入），核對每動作將刪筆數、例外保留筆數、最早／最晚建立日期：
> ```sql
> select * from public.cleanup_audit_logs(true, 90);
> ```
>
> 步驟 4——執行（實際刪除），核對實際刪除筆數＝步驟 3 的將刪筆數：
> ```sql
> select * from public.cleanup_audit_logs(false, 90);
> ```
> 若執行拋錯「清理筆數與 dry-run 摘要不一致」，表示期間有並行改動（例如剛補了一筆例外），整個清理已回滾、未刪任何列；請重新從步驟 3 開始。
>
> 步驟 5——再 dry-run 一次驗證：將刪筆數應為 0；例外保留筆數應與步驟 3 一致。再查執行紀錄：
> ```sql
> select * from public.cleanup_audit_logs(true, 90);
> select * from public.retention_cleanup_runs order by run_at desc limit 1;
> ```
> 執行紀錄亦可於 `audit_log` 查 `action = 'retention_cleanup'` 的摘要列。
>
> 例外管理：
> - 建立例外：`insert into public.retention_exceptions (log_id, reason, review_due_at, release_condition, release_due_at) values ('<audit_log id>', '<理由>', '<覆核日期>', '<解除條件>', '<解除到期日或 NULL>');`——三項（理由、覆核日期、解除條件）缺一不可；解除條件具體化時（例如爭議結案日確定）請補填 `release_due_at`，否則解除到期無法自動判斷。
> - 續留：`update public.retention_exceptions set review_due_at = '<新覆核日期>' where log_id = '<audit_log id>';`（須在原覆核日前決定）。
> - 解除例外：`delete from public.retention_exceptions where log_id = '<audit_log id>';`——解除後該日誌下次清理即到期刪除。
>
> 注意：不要改 `p_retention_days` 預設 90（改小須有決策依據）；清理函數拒絕 1 天以下／3650 天以上的保留天數。每月執行一次；若方案 A（自動觸發）已上線，仍每月核對 `retention_cleanup_runs` 的上次成功清理時間，超過 35 天無成功紀錄即視為停擺、改走本手冊手動執行。

### 2. DECISIONS.md —— S0-L6 實作狀態（取代「階段 B（保留期限機制），未實作。」）

> - 實作狀態：階段 B 已實作（2026-12-02，migration 0011，分支 v0.2-accounts-sync）：一般安全日誌（`audit_log`）預設保留 90 天（自 `created_at` 起算，剛好第 90 天保留、第 91 天起清理）；例外保留以獨立小表 `retention_exceptions` 逐筆登記（理由、覆核日期、解除條件三項缺一不可，缺項者視為應清理；覆核日期到期未覆核者視為應清理；解除條件到期日 `release_due_at` 已過者可刪）；清理函數 `cleanup_audit_logs` 具 dry-run 模式（預設 dry-run，不寫入），執行結果寫入 `retention_cleanup_runs` 及 `audit_log`（`retention_cleanup` 摘要）；方案 B（管理員手動執行＋手冊）已落地，方案 A（Edge Function＋GitHub Actions 每月觸發）只完成設計與觸發鑑權方案，本輪未寫觸發程式碼（待 A02 基礎穩定後再接）。本機測試 18／18 PASS（dbtest/14-b04-tests.sql，B04-01～B04-18）；回歸與對照庫一致，僅 R-85 因新增 SECURITY DEFINER 函數 `cleanup_audit_logs` 須更新核准清單（4→5 個）待批准；遠端套用與遠端驗收待辦（見 b04-results.md REMOTE TEST REQUIRED）。

### 3. TEST_PLAN.md —— 新增測試編號與 R-85 更新提案

> - 新增 B04-01～B04-18（S0-L6 90 天保留期限，本機通過 18／18，2026-12-02，見 dbtest/14-b04-tests.sql 與 dbtest/stage-b/b04-results.md）：B04-01 dry-run login 分組、B04-02 dry-run account_deleted 分組、B04-03 dry-run 不寫入、B04-04 執行筆數＝dry-run 筆數、B04-05 執行後再 dry-run 將刪為 0、B04-06 第 90 天保留／第 91 天清理、B04-07 例外齊全者保留、B04-08 缺項例外清理、B04-09 覆核逾期清理、B04-10 解除到期清理、B04-11 業務表筆數不變、B04-12 清理留痕、B04-13 普通使用者呼叫被拒、B04-14 匿名呼叫被拒及讀不到例外、B04-15 RLS（B 讀不到、管理員讀得到）、B04-16 管理員經 is_admin() 可呼叫 dry-run、B04-17 保留天數參數防呆、B04-18 失敗呼叫未刪改任何列。
> - R-85 更新提案（待批准）：SECURITY DEFINER 核准清單由 4 個改為 5 個，新增 `cleanup_audit_logs`（S0-L6 清理函數，SECURITY DEFINER 為設計必需：須以函數擁有者身份刪除 `audit_log` 並寫入執行紀錄；呼叫者授權以 `session_user`／`is_admin()` 在函數內把關，B04-13／B04-14／B04-16 已驗證）。更新後預期字串為 `'anonymize_user,cleanup_audit_logs,guard_message_limit,handle_new_user,mask_contact_on_write'`。在批准前，R-85 維持 FAIL（B04 庫實測）。
> - 06 S0-05～S0-08 備註：目前 06 測試檔依賴 0009（S0-L3）的三參數 `anonymize_user`，在未含 0009 的庫上為 NOT RUN；待 0009 套用後重跑 06（S0-04 亦須重跑取得真實結果）。

### 4. ROLLBACK.md —— migration 0011 反向刪除（提案，供協調員確認後寫入）

> - 0011 的反向操作（另立新 migration，不可直接修改已套用的 0011 檔）：
> ```sql
> drop function if exists public.cleanup_audit_logs(boolean, integer, timestamptz);
> drop function if exists public.warn_incomplete_retention_exception();
> drop function if exists public.has_valid_retention_exception(uuid, timestamptz);
> drop table if exists public.retention_cleanup_runs;
> drop table if exists public.retention_exceptions;
> drop index if exists public.idx_audit_log_created_at;
> ```
> - 注意：回滾會刪除全部例外保留記錄與清理執行紀錄（回滾前須先備份，見 ROLLBACK.md 備份策略）；回滾後 S0-L6 回到未實作狀態，B04-01～B04-18 回到未通過狀態，須在 TEST_PLAN.md 標記；已執行的清理無法以回滾恢復被刪日誌（須以 pg_dump 備份還原）。
