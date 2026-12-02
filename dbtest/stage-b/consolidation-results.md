# V02-SEC-06 階段 B 合併成果（Consolidation Results）

> 合併 Agent 交付，2026-12-02。分支 `v0.2-accounts-sync`（HEAD `06f76b390db4a0b0006414948bf7c64fc7e201d0`，以 GitHub 為準）；main 未動。**本輪不推送 GitHub**（推送由協調員執行）；**正式遠端 migration 尚未批准**，本輪無任何遠端寫入。
>
> 工作目錄 `~/workspace/dev/chasing/v0.2/`；分支文件副本在 `branch/`；migration 在 `supabase/migrations/`；測試在 `dbtest/`；階段 B 成果文件在 `dbtest/stage-b/`。所有文件文字為繁體中文。

## 0. 家長兩處直接編輯核對結果（任務四第 1 項）

| 位置 | 核對結果 |
|---|---|
| `branch/STAGE-B-PREP.md` 第 3 行 | ✅ 仍在，原文未動：「狀態：階段 B 已授權實作（使用者 2026-12-02 19:04 批准 B01–B07；原「只做技術方案及測試準備、不實作」限制已失效）。」 |
| `branch/HANDOFF.md` 第 73 行內容 | ✅ 仍在，原文未動（因本輪在上方插入 1 行完成事項，現為第 74 行）：「遠端 migration 套用：**尚未批准**。2026-12-02 部署順序已調整：先完成階段 B 資料庫工作再整理最終 migration 清單；正式套用須使用者另行批准（先前「原則上已批准」的說法已失效，不得據此執行）。」 |

另：HANDOFF.md 第 40 行節標題舊文「原則上已批准套用」與第 73 行矛盾，已隨本次更新改為「尚未批准；dry-run 後停下等最終執行確認」；REMOTE_APPLY.md §6 引言「用戶原則上已批准套用」亦已改為「正式套用尚未批准」。兩處皆為配合家長編輯的一致性修正，未動家長原文。

## 1. 合併了哪些文件（任務一）

只改受影響章節，未重寫整檔；未改任何實作檔案（migration、Edge Function、測試邏輯），除任務二指定的測試期望更新外。SHA 為 `git hash-object`（2026-12-02 合併完成時量測；推送前須重核）。

### 1.1 `branch/` 共享文件（9 檔，推送後對應分支根目錄）

| 檔案 | SHA | 合併內容摘要 |
|---|---|---|
| `branch/DECISIONS.md` | `6840498c6d0173ae0bdf393539e766900aa032fb` | F-23 標記已獲使用者批准（2026-12-02，附五項補充要求落實情形＋D2 使用者須知）；S0-L3／L4／L5／L6、F-17 標記階段 B 已實作（附實作要點）；F-19 維持 V0.3；新增 F-09／F-10／F-14／F-18 條目（F-14 最終上限 35／10／15，fix-b07 取代舊 25／10／10）；兩項協調員定案（覆核上限 365 天、`snapshot_taken_at` 例外） |
| `branch/TEST_PLAN.md` | `63445e40675e9f08788e93534359d7dc516203ae` | 新增階段 B 專節（T-B01-01～10、T-B02-01～18、B04-01～29＋PAR、B05-01～19、B07-01～28、F-23 案例、R-52／R-82／R-102、R-85）；T-REV-12／13／14／16／19／21 改已修復已驗證；新增 T-REV-22（R-85 最終 16）；T-REV-03 補階段 B 重計；T-V02-03／06 前置條件更新；R-52 列更新；已知限制、 B02-06／B02-11 既有問題、測試帳號 UUID 登記、REMOTE TEST REQUIRED 彙總 |
| `branch/TODO_LIST.md` | `9b7fc35e1c2ed9f8d1072263904df69ecbca45a9` | 新增 V02-SEC-06-B 行（DONE，含測試編號）；已批准決策段補階段 B 完成；A01 行補階段 B 摘要；開放項補 F-23 前端遮罩提示待辦、B07 待產品確認項；Resend／T-S0-02 維持 BLOCKED（A05 行原文已載明） |
| `branch/CHANGELOG.md` | `ed02d9d6892fd0c3daee9c726300072bbea8da4f` | 新增階段 B 條目（各任務、migration 0009–0012、測試增量、最終回歸 305／307、物件計數） |
| `branch/HANDOFF.md` | `406a18178baba764c7d7ad0bee7d5c8ed41d320b` | 最近完成事項補階段 B 完成摘要；遠端套用狀態改為 0001–0012／18 張（第 73 行「尚未批准」原文保留）；遠端套用後驗證清單函數列更新；下一步任務 ID 更新（階段 A／B 皆已完成，正式套用仍待批准） |
| `branch/ROLLBACK.md` | `17f9c939540ddcda9c332b14ebdc482076df3092` | 物件計數更新為實測（18 表、40 函數、60 distinct 觸發器、30＋4 政策、49 索引、29 外鍵）；§0 補 0009–0012 列；執行順序補至 0012；§2.3 補 0009–0012 失敗處理；§3 計數更新；§4.1 查詢預期更新；§4.2 補情況 G；§5.1 全數更新（40 函數名已與實測逐一核對）；§6.2 補階段 B 觸發器／函數（含簽名）／新表／版本號＋只回滾 0009–0012 說明；§7 補不可逆點（回填、快照 DROP、金鑰遺失、清理執行、0009 DROP 舊簽名）；§8／§9 改 0001–0012；§1.2 pg_dump 升級說法改為不得以 Homebrew／Docker 為必須前置條件；§4.4 演練數字標註為 0001–0008 歷史紀錄 |
| `branch/ARCHITECTURE.md` | `f1faf909f9d3567f21a2c57e9cf3c22cbf3f1147` | S0-L3／S0-L6／F-17 改階段 B 已實作（假名格式與金鑰注入、保留機制、快照欄位＋顯示規則）；S0 段補階段 B 更新（anonymize_user 三參數、六步狀態機、S5 已修復）；F-18 管理員設定＋守衛模式補充；user_favorites 列、套用後驗證（18 張）、帳號刪除（0010 狀態機）更新；節標題「尚未實作」改為「V0.2 起」 |
| `branch/A02-EDGE-FUNCTION.md` | `8b3a261f5d6d086d3a20393ad581afc0c619f69d` | 狀態改階段 B 已實作；`anonymize_user` 改三參數簽名（金鑰取自 `AUDIT_HMAC_KEY`／`AUDIT_HMAC_KEY_VERSION` Secrets，缺金鑰 fail-closed）；部署前置 Secrets 清單新增；第 3 步（三參數呼叫）、第 5 步（伺服器端派生頭像路徑＋快照）、第 6 步（以 `target_pseudonym` 確認）、§2.5（`mark_avatar_manual_cleaned`＋手冊落點）、§2.6（再驗證 10 分鐘、`account_deletion_jobs` 表、手冊落點）、§2.7（假名化已實作＋輪換定案）更新；§4 前置條件改 0001–0012、F-17 改 migration 0012；§5 缺口改已實作 |
| `branch/STAGE-B-PREP.md` | `69b43c4037cd98ae8a384b686e1e2a561501be82` | 第 3 行家長編輯原文保留；§1.5／§2.6／§6 待確認事項第 1–6 項標記已定案（金鑰存放與輪換、回填規則、假名格式、管理員動作名與手冊落點、再驗證 10 分鐘、`account_deletion_jobs` 表、例外存放與起算點、覆核上限 365 天、KST 換算、狀態更新觸發點、觸發器守衛、taken_at 例外）；第 7 項維持 V0.3；第 8 項部分已決（測試環境已重建為 PG 17.12，遠端仍待 dry-run） |

### 1.2 `supabase/REMOTE_APPLY.md`（SHA `e5d96846d4ded54a3d638da9609391b59e536dd2`）

- §1 改寫：CLI v3.5.0 已安裝並登入，可跳過；**不得將 Homebrew 或 Docker 作為必須的前置條件**（使用者 Mac 已有自行編譯的 PostgreSQL 17.12 原生客戶端、本機無 Docker、Homebrew 安裝曾失敗）。
- §4.1／§4.3 pg_dump 升級說法修正：先跑 `pg_dump --version` 確認須為 17.x（預期 17.12），不再寫 `brew install postgresql@17`。
- §4.2 備份驗證預期更新：套用後 `CREATE TABLE` 約 20 條（18 張 public 表＋storage.buckets、storage.objects）、`CREATE POLICY` 34 條（30 public＋4 storage）；§4.4 演練數字標註為 0001–0008 歷史紀錄（階段 B 後須以 0001–0012 重演）。
- migration 清單更新為 0001–0012（含各檔 SHA 與套用順序；見 §5 及文件開頭）：§0 步驟 2（12 個檔案）、§5 dry-run 清單（12 檔）、§5「數字不是 8」改「不是 12」、Dashboard 備選改 0001 至 0012。
- §6 引言「原則上已批准」改「正式套用尚未批准」；§6.1 預期表改 18 張（附 4 張新表名，註明第四批探測時範圍為 14 張）；Q1／Q4 註記改 18 張／0001–0012。
- §7「核對 14 張表」改 18 張；新增階段 B 套用後唯讀核查（R-85 16 名清單、覆核上限 365 天、0011 F-RV-06 鎖定邏輯、F-18 管理員流程、觸發器停用權限）。
- 新增 §8 套用後回填步驟：8.1 B01 金鑰版本一致操作（fix-b01 §7 原文：當前版本 MAX 查詢、指紋登記表核查、錯誤處理、輪換規則）；8.2 B05 遠端套用後手動觸發一次回填（`backfill_favorite_snapshots(jsonb)`，service_role 專用，filled／errors 核對）。

### 1.3 已核對未改動的實作檔案（SHA 驗證通過，與各輪修復版本一致）

| 檔案 | SHA |
|---|---|
| `supabase/migrations/20261202000001_init_profiles_preferences.sql` | `9d8d3937473e990558916892ce2ee294de8f7007` |
| `supabase/migrations/20261202000002_user_collections.sql` | `aaa03983d3927917d627610c468e79a89b172925` |
| `supabase/migrations/20261202000003_posts_conversations.sql` | `784fb423bb1f98daae7a88ca9ba25fced581be4f` |
| `supabase/migrations/20261202000004_claims_reviews_reports.sql` | `962eb1b820d31bdc71eb12b6d1bc19357d529a86` |
| `supabase/migrations/20261202000005_notifications_audit.sql` | `1f06d50ac36dd992e0c75ffe955fdde7d3ee3ee3` |
| `supabase/migrations/20261202000006_storage_avatars.sql` | `7953a7083478841fbdb886e8af9db8c1715f9c1f` |
| `supabase/migrations/20261202000007_api_grants.sql` | `9d1923f6e3777204ccb49341ade8a4232fbffd94` |
| `supabase/migrations/20261202000008_account_deletion.sql` | `c69f85618d145aabfba521f951dc79b35a0b7e33` |
| `supabase/migrations/20261202000009_audit_pseudonym.sql` | `28bdfa6d6b13cd287ff4bac6494b18dece6e09c4` |
| `supabase/migrations/20261202000010_account_deletion_jobs.sql` | `99a003caa8d331b6dff61a27ffb3a65ce88df47e` |
| `supabase/migrations/20261202000011_log_retention.sql` | `58ee58b5b7f601dbc0d40b1ede58ec9d216c5b05` |
| `supabase/migrations/20261202000012_favorite_snapshots.sql` | `51c15884792c0540dff7fe0664f9e126906cf7cb` |
| `supabase/functions/delete-account/index.ts` | `eb5cc0ba57f1bd62328fa7bad18fac2820a485d0` |

最終 migration 清單 0001–0012 無版本號重用、無遺漏（0005／0006／0007 與 push-src 已推送版本一致，未變動）。

## 2. 測試檔更新（任務二）

### 2.1 R-52／R-82／R-102（B07 審查建議，測試期望更新，非實作改動）

| 測試 | 檔案（SHA） | 更新內容 | 結果 |
|---|---|---|---|
| R-52 | `dbtest/03-rls-tests.sql`（`67ecc2b583491c39b8f4254f4878b5d95f80988e`） | 改為否定測試：未接受對話（declined→closed）寫評價被拒 | PASS |
| R-82 | `dbtest/08-round6-tests.sql`（`f5a13a0f1118841a794d7c98f7da1bc0fe73312b`） | 測試內新建接受→關閉的對話（`bbbbbbbb-0040…`，post `aaaaaaaa-0034…`）再寫評價 | PASS |
| R-102 | `dbtest/10-round6c-tests.sql`（`0aba9c2f325590e7cc9d3c07284aed63ba1feaf2`） | 測試內新建接受→關閉的對話（`bbbbbbbb-0094…`）再寫評價 | PASS |

**未改 `dbtest/14-b04-tests.sql`**（SHA `ff93c93ed8d8486ba47c90f8463f57977804c041`）：B04 修復者已實測證實 B01 指稱的 L61–66 問題是誤讀（UUID 是夾具 actor_id，action 本身已正確），該檔無需修改。

### 2.2 R-85（最終 SECURITY DEFINER 清單，以最終 0001–0012 全量重建實測為準）

`dbtest/08-round6-tests.sql` 預期已更新為實測 16 個（字母序）：

`advance_deletion_job`、`anonymize_user`、`avatar_paths_for_user`、`backfill_favorite_snapshots`、`cleanup_audit_logs`、`guard_conversation_daily_limit`、`guard_message_limit`、`guard_post_daily_limit`、`guard_report_daily_limit`、`handle_new_user`、`is_user_deletion_in_progress`、`list_orphan_avatar_prefixes`、`log_retention_exception_change`、`mark_avatar_manual_cleaned`、`mask_contact_on_write`、`start_deletion_job`

`backfill_audit_pseudonyms`（B01 回填 helper）不在此清單（非 SECURITY DEFINER，以 GRANT 限 service_role）。舊提案（4、5、8、9、15 個）全部作廢——各輪數字因套用範圍不同而異，不得照抄。R-85 於最終完整回歸 PASS。

## 3. 最終物件計數（任務三，實測）

環境：PostgreSQL 17.12，隔離庫 `chasing_test_final`（port 5433，socket /tmp）；計數於 00-setup＋migration 0001–0012＋00b 之後、02a 之前量測（`test_results` 未建，不計入）。證據：`dbtest/stage-b/final-object-counts.txt`。

| 項目 | 實測 |
|---|---|
| public 表（RLS 皆啟用） | **18**：account_deletion_jobs、audit_hmac_key_registry、audit_log、claim_codes、conversations、messages、notifications、posts、profiles、reports、retention_cleanup_runs、retention_exceptions、reviews、user_events、user_fanclubs、user_favorites、user_follows、user_preferences |
| 政策 | **30 public＋4 storage.objects = 34**（reviews 政策現為「reviews 只能評價自己已完成的對話」，F-09 was_accepted） |
| 觸發器 | **60 distinct**（public schema；information_schema event 列 85 條）＋1 on auth.users（`on_auth_user_created`） |
| 函數 | **40**（41 次 CREATE OR REPLACE 定義，`anonymize_user` 於 0008／0009 各定義一次；40 個函數名已與實測逐一核對，見 ROLLBACK.md §5.1） |
| 索引 | **49**（public） |
| 外鍵 | **29**（public，全部 `on delete restrict`） |
| public views | **0** |
| SECURITY DEFINER | **16**（見 §2.2 清單；更正各輪舊文「15 個」——印出的清單一直是 16 個名） |

## 4. 完整回歸總數與逐項 FAIL 定性（任務三）

執行方式：`dbtest/stage-b/final-rebuild.sh`（可重現；`--db-only` 只建庫不跑測試；日誌 `dbtest/stage-b/final-rebuild.log`，完成 2026-12-02 12:24:41 UTC）。**未直接跑 `dbtest/rebuild-pg17.sh`**（它重建共用的 `chasing_test`）；本腳本只用自己的庫 `chasing_test_final`（並行庫 `chasing_test_final_conc`，B04-PAR 範圍 0001–0008＋0011）。執行順序：基線套件先（03、03c、05、06、07、08、09、10、04 並行），再跑新套件（11、12、13、b02-race、14、b04-concurrency、15、16、16-b07-concurrency）。

| 套件 | 內容 | 結果 |
|---|---|---|
| 基線（03／03c／05／06／07／08／09／10＋04 並行） | RLS 54、授權 9、S0 9、S2 15、第 6 輪 R 15／G 5、第二輪 R 5／G 2、第三輪 R 12 | **126／126 PASS** |
| 11（F-23＋B06） | F23-01～36＋LIM-01／02＋B06-01～05 | **43／43 PASS** |
| 12（B01） | B01-01～14 | **39／39 PASS** |
| 13（B02） | B02-01～21（含 B02-08 並行） | **21／23 PASS**（B02-06、B02-11 FAIL，見下方） |
| 14（B04） | B04-01～29＋B04-PAR-01／02（獨立庫） | **29／29＋2／2 PASS** |
| 15（B05） | B05-01～19（B05-S0 為手動目標核對，等效覆蓋現由 06 套件 9／9 提供） | **19／19 PASS** |
| 16（B07） | B07 28 項＋B07-PAR-01 | **28／28＋1／1 PASS** |
| 並行 | S1（04-concurrency.sh，10 列，第二工作階段被拒）、B02-08（1 任務，第二請求 `DELETION_IN_PROGRESS`）、B04-PAR-01／02、B07-PAR-01（35 列，第二工作階段被拒） | **全數 PASS** |
| **總計（test_results）** | | **305 PASS／2 FAIL／307** |

### 4.1 FAIL 定性：B02-06／B02-11（皆為既有跨套件順序問題，與階段 B 無關，未修復）

- **B02-06「刪除進行中改 profiles 竟成功」**：`12-b01-tests.sql` L589／608 對使用者 F（`66666666-…`）呼叫 `anonymize_user`，硬刪 F 的 profiles 列；`13-b02-tests.sql` 前置只 INSERT auth.users（on conflict do nothing），未重建 profiles 列。B02-06 時 profiles UPDATE 命中 0 列、不觸發觸發器、不拋錯，遂判 FAIL。守衛觸發器 `trg_profiles_guard_deletion` 存在，同測試的 favorites／follows 檢查亦正確被擋。
- **B02-11「孤兒前綴未被列出：NULL」**：`11-f23-tests.sql` 在 auth.users 建立使用者 K（`99999999-…`），故 13 的 `99999999-…` 頭像前綴不再是孤兒。
- **驗證**：合併時以全新隔離庫 `chasing_test_verify13` 單獨重跑 13 套件（migration 0001–0012＋夾具，不跑 11／12），B02-06 與 B02-11 皆 PASS，13 套件 22／22 PASS（B02-08 為獨立 race 腳本，不在 SQL 檔內）。根因為各套件共用同一測試庫、夾具互相污染＋測試帳號 UUID 跨套件重用；登記見 TEST_PLAN.md 階段 B 註記（測試帳號 UUID 登記）。
- **驗證過程說明**：首次驗證嘗試誤用 `final-run/` 副本（內含 `\c chasing_test_final`），13 套件跑進最終回歸庫；該次執行於前置夾具即失敗退出（exit 3），未寫入任何 test_results 列，事後核對 `chasing_test_final` 仍為 307／305／2、B02 列仍為 23 列，證據未受污染；第二次以正確指向 `chasing_test_verify13` 的副本重跑，結果如上。驗證用庫已刪除。

### 4.2 本輪未發現新回歸

除上述 2 項既有跨套件順序問題外，無新 FAIL。`deno check`（`delete-account/index.ts`）NOT RUN（本機無 deno）；T-A06 瀏覽器測試 NOT RUN（前端未改）。

## 5. REMOTE TEST REQUIRED 彙總（皆 NOT RUN）

- 遠端 migration 套用 0001–0012（正式套用尚未批准）。
- 回填執行：B01 金鑰／版本一致回填（見 REMOTE_APPLY.md §8.1）、B05 套用後手動一次回填（§8.2）。
- Vault／Secrets 金鑰存放（`AUDIT_HMAC_KEY`／`AUDIT_HMAC_KEY_VERSION`）。
- A02 delete-account Edge Function 端到端（T-V02-03、T-S0-02，含 F-12 重試）。
- `deno check`（`delete-account/index.ts`）；真實 JWT／Data API 檢查；F-15 bucket 檢查；F-18 管理員流程端到端；T-V02-06 完整驗收（須 A03）；快照狀態更新（每小時抓取流程，A03）；F-14 真實環境並行抽查；Resend 階段一真實郵件（BLOCKED）；rereview2-b04 遠端項目 a–d（0011 含 F-RV-06 鎖定邏輯核對、admin JWT 經 Data API 指定未來 `created_at` 應成功但被覆寫為 `now()`、`review_due_at` 逾 now()＋365 天被拒、UPDATE `created_at` 明確被拒、Data API 角色無法停用／刪除 `retention_exceptions` 觸發器之確認）。

## 6. 剩餘風險／阻斷項

- **正式遠端套用尚未批准**（HANDOFF.md 第 73 行原文）。下一步：使用者在 Mac 上以重設後的新密碼執行 link→備份→dry-run→回報 Q1–Q6→助理確認→使用者正式批准→套用 0001–0012→遠端驗收。
- Resend 階段一真實郵件未驗證，A05／T-V02-13 維持 BLOCKED；T-S0-02 維持 BLOCKED（待套用＋A02 Edge Function）。
- 待產品確認：F-14 最終上限數字（目前 posts 35／reports 10／conversations 15）；F-09 替代方案擇一（維持 was_accepted 政策，或 V0.4 前暫收回 authenticated 的 reviews INSERT）；每對（發起人，擁有者）每日 1 條對話未實作；F-18 管理員人選待使用者指定（多人管理員／新增審批流程亦待定）。
- 待使用者決定：F-23 前端遮罩提示（待 A03 前端實作時一併做）；D2 使用者須知（8 位 5／6／9 開頭數字會被當作香港電話遮罩）須告知使用者。
- 已知限制：F23-LIM-01／LIM-02／LIM-02X、F-RV-04（UTC＋9 以外時區純 HH:MM 轉換）、R-N14（P3，已確認，假名分裂）、R-N3（P3 以下）、F-20 best-effort、F-14「每日」為 DB 時區日（UTC，非 KST）。
- F-19 維持 V0.3；F-13 維持 V0.4；F-11 為流程規範，非缺陷。
- `branch/*.sha` 檔已過期（例如 `DECISIONS.md.sha` 仍為舊值），推送前不得以其為準，須重算（本文件 SHA 皆為合併完成時重算）。

## 7. 推送計畫（任務四，不推送）

### 7.1 推送來源與對應關係

- 推送來源目錄：`~/workspace/dev/chasing/v0.2/push-src/`（見 `push-src.muse-github-snapshot-sync.json`：owner `laicheukwan`、repo `chasing-app`、branch `v0.2-accounts-sync`、上次提交 `2f3e12b7456d73d391cc702983481918bdd46497`）。
- 對應關係 1:1：`push-src/*.md` → 分支根目錄 `*.md`；`push-src/supabase/*` → `supabase/*`；`push-src/dbtest/*` → `dbtest/*`。
- 同步步驟（協調員執行）：(1) 將合併後的 `branch/` 檔案複製到 `push-src/` 根目錄（覆蓋同名檔）；(2) 將新／改的 `supabase/` 與 `dbtest/` 檔案複製到 `push-src/supabase/`、`push-src/dbtest/`（含新增目錄 `supabase/functions/delete-account/`）；(3) 以 `diff -rq` 與 `git hash-object` 核對 push-src 與工作區一致（SHA 須與本文件 §7.2 一致）；(4) 按 §7.2 分批提交推送。**不要直接推送工作區 `branch/` 或頂層 `dbtest/`／`supabase/`**（內含 `.sha` 檔、`supabase/.temp`、測試中間產物，不屬推送範圍）。
- 前置核對：`git ls-remote` 核實遠端分支 head（上次核實 8661487，推送前重核）；main `c8bc2b1` 絕不碰；不合併、不 force push。

### 7.2 分批清單（每批一個 commit，訊息含任務 ID）

**第 1 批 — `V02-SEC-06-B: migrations 0009-0012 + 0001/0002/0003/0004/0008 fixes + delete-account Edge Function`**

| 檔案（推送路徑） | SHA |
|---|---|
| `supabase/migrations/20261202000001_init_profiles_preferences.sql` | `9d8d3937473e990558916892ce2ee294de8f7007` |
| `supabase/migrations/20261202000002_user_collections.sql` | `aaa03983d3927917d627610c468e79a89b172925` |
| `supabase/migrations/20261202000003_posts_conversations.sql` | `784fb423bb1f98daae7a88ca9ba25fced581be4f` |
| `supabase/migrations/20261202000004_claims_reviews_reports.sql` | `962eb1b820d31bdc71eb12b6d1bc19357d529a86` |
| `supabase/migrations/20261202000008_account_deletion.sql` | `c69f85618d145aabfba521f951dc79b35a0b7e33` |
| `supabase/migrations/20261202000009_audit_pseudonym.sql` | `28bdfa6d6b13cd287ff4bac6494b18dece6e09c4` |
| `supabase/migrations/20261202000010_account_deletion_jobs.sql` | `99a003caa8d331b6dff61a27ffb3a65ce88df47e` |
| `supabase/migrations/20261202000011_log_retention.sql` | `58ee58b5b7f601dbc0d40b1ede58ec9d216c5b05` |
| `supabase/migrations/20261202000012_favorite_snapshots.sql` | `51c15884792c0540dff7fe0664f9e126906cf7cb` |
| `supabase/functions/delete-account/index.ts` | `eb5cc0ba57f1bd62328fa7bad18fac2820a485d0` |

註：0005／0006／0007 與已推送版本一致，不在本批。

**第 2 批 — `V02-SEC-06-B: merge shared docs (DECISIONS/TEST_PLAN/TODO/CHANGELOG/HANDOFF/ROLLBACK/ARCHITECTURE/A02/STAGE-B-PREP/REMOTE_APPLY)`**

| 檔案（推送路徑） | SHA |
|---|---|
| `DECISIONS.md` | `6840498c6d0173ae0bdf393539e766900aa032fb` |
| `TEST_PLAN.md` | `63445e40675e9f08788e93534359d7dc516203ae` |
| `TODO_LIST.md` | `9b7fc35e1c2ed9f8d1072263904df69ecbca45a9` |
| `CHANGELOG.md` | `ed02d9d6892fd0c3daee9c726300072bbea8da4f` |
| `HANDOFF.md` | `406a18178baba764c7d7ad0bee7d5c8ed41d320b` |
| `ROLLBACK.md` | `17f9c939540ddcda9c332b14ebdc482076df3092` |
| `ARCHITECTURE.md` | `f1faf909f9d3567f21a2c57e9cf3c22cbf3f1147` |
| `A02-EDGE-FUNCTION.md` | `8b3a261f5d6d086d3a20393ad581afc0c619f69d` |
| `STAGE-B-PREP.md` | `69b43c4037cd98ae8a384b686e1e2a561501be82` |
| `supabase/REMOTE_APPLY.md` | `e5d96846d4ded54a3d638da9609391b59e536dd2` |

**第 3 批 — `V02-SEC-06-B: stage-b tests 11-16 + R-52/R-82/R-102/R-85 updates + results and final regression evidence`**

| 檔案（推送路徑） | SHA |
|---|---|
| `dbtest/03-rls-tests.sql` | `67ecc2b583491c39b8f4254f4878b5d95f80988e` |
| `dbtest/08-round6-tests.sql` | `f5a13a0f1118841a794d7c98f7da1bc0fe73312b` |
| `dbtest/10-round6c-tests.sql` | `0aba9c2f325590e7cc9d3c07284aed63ba1feaf2` |
| `dbtest/11-f23-tests.sql` | `1ce16b1747fc97ef4a542732fb3014054679609d` |
| `dbtest/12-b01-tests.sql` | `1b1c37449d9c286c23e16a9722019b5ed9ec2c43` |
| `dbtest/13-b02-tests.sql` | `14145c665e04fb24e361ae99f65017d37c71cf27` |
| `dbtest/14-b04-tests.sql` | `ff93c93ed8d8486ba47c90f8463f57977804c041` |
| `dbtest/15-b05-tests.sql` | `d78864d5ab518b1b6d53850d1069f183206e20c6` |
| `dbtest/16-b07-tests.sql` | `0033c7e07afd673a3cdf302d2e609a2e2fca437d` |
| `dbtest/16-b07-concurrency.sh` | `8a2665a28f28cb6c161201a6c6e562ba29448f61` |
| `dbtest/stage-b/b01-results.md` | `0452103309887d534a8ac89958a246c356fccabc` |
| `dbtest/stage-b/b02-results.md` | `8c875b2c82b49fb63e2946025ae4998eb9dccb6b` |
| `dbtest/stage-b/b04-results.md` | `79cf6c966e0f9b9395735f9287cf087d421acf56` |
| `dbtest/stage-b/b05-results.md` | `406117cb06cadd391526f7bee3cb8ad66a7ff6ad` |
| `dbtest/stage-b/b07-impl-results.md` | `5f7903d629f39cdaa29fa490296bbc46c2a8a365` |
| `dbtest/stage-b/f23-b06-results.md` | `e752fee577ce96a513ed3f85f6605d0189f2d374` |
| `dbtest/stage-b/fix-b01-results.md` | `64539ccf1552affdaa3c9f260938201c14d35ef6` |
| `dbtest/stage-b/rereview-b01.md` | `1da771ec368c4a3355acc87ac8f5a13c1d16e156` |
| `dbtest/stage-b/fix-b02-results.md` | `f0bec3d6832e6a51bd54eada5a4cc32259d7a5f0` |
| `dbtest/stage-b/fix2-b02-results.md` | `8a0f709369c079197a39cc2549fb117225ddb4e6` |
| `dbtest/stage-b/rereview2-b02.md` | `a610a59e32abf5837226980b34581b68d0958233` |
| `dbtest/stage-b/fix-b04-results.md` | `8d900255bc6bb1a74eadd6a0b7cbbe970eb2d84d` |
| `dbtest/stage-b/fix2-b04-results.md` | `dea01511916ad5048f52e89beb19984de556eb09` |
| `dbtest/stage-b/fix-b05-results.md` | `d1c6bac202f48a473f40f861a97ee27a15d338dc` |
| `dbtest/stage-b/rereview-b05.md` | `bfa90770763da0ebf9c870dc696299af38b988b4` |
| `dbtest/stage-b/fix-b07-results.md` | `a9878c0d543a50b566a7bc60002285645672b0e0` |
| `dbtest/stage-b/rereview-b07.md` | `e5bd1dbc37c3539f0c1dd8dc88c3122030017361` |
| `dbtest/stage-b/fix-f23-results.md` | `f1e8cfdabe332e0619a3246e9fc6c2f33e13fb3b` |
| `dbtest/stage-b/rereview-f23.md` | `b55f5e1280269a7e587b0b34c5c7aedb95587c68` |
| `dbtest/stage-b/b07-triage.md` | `16ca731dce5fdebf80f0894a009abc3a746f6c75` |
| `dbtest/stage-b/rereview-b04.md` | `24fc37db8b04f8db82d75132d58f867ab8a881b9` |
| `dbtest/stage-b/rereview2-b04.md` | `97dd542fe862fd36332178bab3d460f2873cea12` |
| `dbtest/stage-b/review-b01.md` | `c47ff8ff46d35e9936ccf339097adfdd54c115c6` |
| `dbtest/stage-b/review-b02.md` | `32894e6a0a29b0b55fb6c5f467cdf787732df4b1` |
| `dbtest/stage-b/review-b04.md` | `33dfc775d79f2f98f78e072459815c09162ee8f3` |
| `dbtest/stage-b/review-b05.md` | `cd3a9b3de2112da0d46d73d666779522fd6b6193` |
| `dbtest/stage-b/review-b07.md` | `4c96513023722c3ef88166a9a19ce52a55fc01c0` |
| `dbtest/stage-b/review-f23-b06.md` | `11bf1745a8d1bb56f6016edb634d8b5759fcb46b` |
| `dbtest/stage-b/b02-race.sh` | `499cc8fa09466b8f68aee80cf23556580b6b66b8` |
| `dbtest/stage-b/b04-concurrency.sh` | `aad0718a0e7c255eaf5e1bffd587c5e23fd7e91d` |
| `dbtest/stage-b/b04-setup.sh` | `7a09766e7a53aaf4857384a2daf719615542b989` |
| `dbtest/stage-b/final-rebuild.sh` | `0288d4f55c50472ba9a01830e7ea997b473353bb` |
| `dbtest/stage-b/final-rebuild.log` | `53c8c1d69b4fc3a0d0fda8fc5cb0cc9b0209264d` |
| `dbtest/stage-b/final-object-counts.txt` | `87f03834d928dd87ac2f9207b2e88374e3626bee` |
| `dbtest/stage-b/consolidation-results.md` | `5329269cb6f12d6a064f8bc0abf531e167fdab27`（填入前量測；若本文件再改，推送前重算） |

### 7.3 協調員決定事項（不在上述三批內）

- **測試 harness 檔**（Wave 1／2 未推送過，本地重現測試所需）：`dbtest/00-setup.sql`（`4b1bc1a65b72e944aae2c56b573e20305eb422f6`）、`00b-grants.sql`（`29d56a50b61dcaa80bba8aabe89dad739422e62f`）、`02a-users.sql`（`7cc1c1e412e017f18ee16e6823bc30196624c072`）、`02b-fixtures.sql`（`3b3f20c77544fe46fa2cf66bb21dc42116742bb2`）、`03b-storage-admin.sql`（`cee542b2715e06077bb45b36d81cece2964c14ff`）、`03c-admin-check.sql`（`5347da0849c4c4c626dd73dd81b0f543877fbf26`）、`04-concurrency.sh`（`b4313bf45388008ede688cd4c91df24f2f03fc9c`）、`05-grant-check.sql`（`3e5874551a40191baece37bf4fd7a1b58cba179e`）、`06-s0-tests.sql`（`d6efc6bee5a8b709f9508fccaa3479bac36844de`）、`07-s2-tests.sql`（`e86ead80cd1f26b548cd800870456ad37a894e52`）、`rebuild.sh`（`4cb5a05e91c50aaaf947615ed547719bcc35638e`）、`rebuild-b01.sh`（`a535d8b6a409b1653d8c404a909c263170582207`）、`rebuild-b07.sh`（`54a6d12bf1b5c7ad1bb18236f984f15de691cf86`）。若要分支上的測試可獨立重現，建議補推（可併入第 3 批或另立第 4 批）。
- **中間產物，不建議推送**：`dbtest/stage-b/` 下的各輪 `*.log`（除 `final-rebuild.log` 外）、`*-probes.sql`、`fix-*-build.sh`／`fix2-*-build.sh`／`fix2-*-ctrl-build.sh`／`fix-b05-build.sh`、`fix-b07/`、`rev-b07/`、`rereview-b07/` 目錄、`final-run/`（sed 副本，與原檔重複）。證據已收斂於 `final-rebuild.log`＋各 `*-results.md`／`review-*.md`／`rereview-*.md`。
- `branch/*.sha` 檔已過期，不推送；`supabase/.temp` 不推送；`branch/index.html`、`branch/MAC-CLEANUP-PLAN.md` 非本輪範圍，不在本批。
