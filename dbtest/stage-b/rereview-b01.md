# B01 第四波重審報告 — F-R1～F-R4 第三波修復（V02-SEC-06 階段 B）

> 重審者：第四波重審 Agent（與第一層修復者、第二層審查者、第三波修復者皆為不同 Agent，未參與前面任何一輪 B01 工作）。
> 審查對象：分支 v0.2-accounts-sync，HEAD 06f76b390db4a0b0006414948bf7c64fc7e201d0（未動 main、未合併）。
> 原審查報告：dbtest/stage-b/review-b01.md（結論：不通過；F-R1 為 P2，F-R2／F-R3／F-R4 為 P3）。
> 第三波修復成果：dbtest/stage-b/fix-b01-results.md。
> 重審環境：本機 PostgreSQL 17.12，叢集 /var/lib/postgresql/testdata（port 5433，socket /tmp）；
> 自建隔離庫 **chasing_test_rerev_b01**（owner service_role），自寫重建腳本 /tmp/rerev-b01/rebuild-rerev.sh。
> 未跑 dbtest/rebuild-pg17.sh；共用庫 chasing_test 未動（本叢集內目前無名為 chasing_test 的資料庫，見 §1）。
> migration 以明確清單 0001–0012 套用（不用 glob；與第三波的 0001–0009 範圍不同，見 §2 說明）。
> 本重審只做重審與測試，**未修改任何實作檔案與共享文件**；發現缺陷只記錄，不自行修復。
> 執行日誌：/tmp/rerev-b01/rebuild-rerev.log（重建＋基線）、/tmp/rerev-b01/b01-run.log（12 號檔）、
> /tmp/rerev-b01/probes.log（第一段探針，N10 段因授權問題中斷，見 §5 註）、/tmp/rerev-b01/probes2.log（第二段探針）；
> 探針檔：/tmp/rerev-b01/probes.sql、/tmp/rerev-b01/probes2.sql；探針結果表：隔離庫內 public.rerev_results（40 列）。

## 0. 限制聲明

- 工作區副本內**沒有 .git 目錄**，故無法以 `git ls-remote` 核對分支 HEAD 06f76b39；SHA 核對以 `git hash-object` 對照修復成果文件（見 §1）。
- 遠端驗證項目（真實 Supabase、Vault／Secrets 金鑰存放、A02 Edge Function 串接、回填執行、真實 Data API 越權驗證）一律標 **NOT RUN**，絕不寫 PASS（見 §6）。
- 11-f23-tests.sql、14-b04-tests.sql 不在本輪任務範圍，未跑，標 NOT RUN（14-b04 與 F-R1 的已知衝突見 §5，修復者 fix-b01-results.md §5.1 已載明，屬 B04 線待處理）。

## 1. SHA 核對

| 檔案 | 修復成果文件所載 SHA | 實測 `git hash-object` | 一致 |
| --- | --- | --- | --- |
| supabase/migrations/20261202000009_audit_pseudonym.sql（716 行） | `28bdfa6d6b13cd287ff4bac6494b18dece6e09c4` | `28bdfa6d6b13cd287ff4bac6494b18dece6e09c4` | ✅ |
| dbtest/12-b01-tests.sql（722 行） | `1b1c37449d9c286c23e16a9722019b5ed9ec2c43` | `1b1c37449d9c286c23e16a9722019b5ed9ec2c43` | ✅ |

兩檔 SHA **全部一致**，重審對象即第三波修復者所交付的檔案。另核對：修復前 SHA 與審查報告核對值一致（0009 `2ec40c1f…c280`、12 號檔 `5527f885…7439`，見修復成果文件 §1，起點正確）。

附註：重建腳本初版以 `s/chasing_test/…/g` 複製 12 號檔時，把檔內寫死的 `\c chasing_test_b01` 誤寫為 `chasing_test_rerev_b01_b01`，致 12 號檔首次執行在第一個 `\c` 即報錯中斷（基線套件當時已跑完，不受影響）。已修正為 `s/chasing_test_b01/chasing_test_rerev_b01/g` 重新產生複本再跑 12 號檔；此為重審者自有腳本錯誤，與修復成果無關，基線結果取自同一隔離庫、同一重建流程，順序與 rebuild-b01.sh 一致（基線 → 並行 → B01）。

## 2. 親手重跑結果（自建隔離庫 chasing_test_rerev_b01，migration 0001–0012）

| 套件 | 第三波自述（0001–0009） | 獨立重跑（0001–0012） | 結論 |
| --- | --- | --- | --- |
| B01 新測試（12-b01-tests.sql，B01-01～B01-14） | 39 PASS／0 FAIL | **39 PASS／0 FAIL** | ✅ 一致（且在本輪更廣的 0001–0012 下仍全過） |
| RLS 03＋03c（R-01～R-55） | 53 PASS／1 FAIL（R-52） | **53 PASS／1 FAIL（R-52）** | ✅ 同 |
| 授權 05（G-01～G-09） | 9 PASS | **9 PASS／0 FAIL** | ✅ |
| S0 06（S0-00～S0-08） | 9 PASS | **9 PASS／0 FAIL** | ✅ |
| S2 07（R-56～R-70） | 15 PASS | **15 PASS／0 FAIL** | ✅ |
| 第 6 輪 08（R-71～R-85） | 13 PASS／2 FAIL（R-82、R-85） | **13 PASS／2 FAIL（R-82、R-85）** | ✅ 同（R-85 內涵見下） |
| 第 6 輪 08（G-10～G-14） | 5 PASS | **5 PASS／0 FAIL** | ✅ |
| 第 6 輪第二輪 09（R-86～R-90） | 5 PASS | **5 PASS／0 FAIL** | ✅ |
| 第 6 輪第二輪 09（G-15～G-16） | 2 PASS | **2 PASS／0 FAIL** | ✅ |
| 第 6 輪第三輪 10（R-91～R-102） | 11 PASS／1 FAIL（R-102） | **11 PASS／1 FAIL（R-102）** | ✅ 同 |
| 並行 04（C3 上限） | 通過（A 訊息數＝10） | **通過（C3 A 訊息數＝10，第二會話被拒）** | ✅ |
| **合計** | 126＋39＝165（4 FAIL） | **161 PASS／4 FAIL／共 165** | ✅ 無新回歸 |

### 4 項 FAIL 皆為已知／預期，與本修復無關

- **R-52／R-82／R-102**：`new row violates row-level security policy for table "reviews"`。與第三波所述一致：0004 已含階段 A 的 F-09 修復（reviews INSERT 政策要求對話 `was_accepted`），而 03／08／10 測試仍按舊寬鬆政策預期，屬平行工作線的測試／政策不一致，本修復未碰 0004。任務書已列為已知例外。
- **R-85**：SECURITY DEFINER 函數清單不符。本輪（0001–0012）實測為 **16 個**：advance_deletion_job、anonymize_user、avatar_paths_for_user、backfill_favorite_snapshots、cleanup_audit_logs、guard_conversation_daily_limit、guard_message_limit、guard_post_daily_limit、guard_report_daily_limit、handle_new_user、is_user_deletion_in_progress、list_orphan_avatar_prefixes、log_retention_exception_change、mark_avatar_manual_cleaned、mask_contact_on_write、start_deletion_job。第三波（0001–0009）為 7 個（核准的 4 個＋3 個 B07 每日上限守衛）；多出的 9 個皆來自平行工作線的 0010–0012，與本修復無關。關鍵核對：**`check_audit_hmac_key`（F-R3 新增）經查 `prosecdef = false`，非 SECURITY DEFINER**；`audit_pseudonym`、`backfill_audit_pseudonyms` 亦皆非 definer——修復者「未新增 SECURITY DEFINER 函數」之說法**屬實**。R-85 的失敗屬跨線整合問題（同審查報告 §7 第 3 點提醒），三線合併後須由協調員同步更新 R-85 期望清單，否則遠端套用後回歸仍會失敗。

## 3. 原審查探針逐項重驗（review-b01.md §4／§5 原案例，探針檔 /tmp/rerev-b01/probes.sql）

探針帳號 K／L 為全新（與審查者 I／J、修復者 E／F／H 皆不同）；探針金鑰亦不同。

| 探針 | 原案例 | 重驗結果 |
| --- | --- | --- |
| O1（F-R1） | `insert … values ('user abcdefab-1234-4000-8000-000000000001 deleted', 'posts')` | ✅ PASS：被拒，`audit_log 不得寫入原始 UUID（action 含 UUID 格式字串）` |
| O2（F-R1） | `insert … values ('id a1b2c3d4-1234-4000-8000-000000000001', 'posts')` | ✅ PASS：被拒，同上（UUID 守衛） |
| O3（F-R1） | 數字開頭 UUID `55555555-5555-…` 寫入 action | ✅ PASS：被拒，訊息為 UUID 守衛（不再依賴 `redact_pii` 的電話誤判） |
| O4（F-R2） | `('psn:v2:' \|\| repeat('a',64), 1, 'rerev-o4', 'posts')` | ✅ PASS：被拒，`violates check constraint "audit_log_actor_pseudonym_version_match"` |
| O5（F-R4） | `insert … values ('call +886912345678', 'posts')` | ✅ PASS：被拒（聯絡方式守衛） |
| O6（F-R4） | `insert … values ('電話 0912 345 678', 'posts')` | ✅ PASS：被拒（聯絡方式守衛） |
| O7（F-R3） | 使用者 L 刪除用金鑰 A2 v4、回填用金鑰 B2 v4 | ✅ PASS：金鑰 B2 回填被拒（指紋校驗 `HMAC 金鑰與版本不符`），拒絕後遺留原始列仍在（fail-closed）；改以金鑰 A2 回填成功，L 的 4 筆紀錄收斂為同一假名（鏈未分裂） |

**原審查探針 7／7 PASS。F-R1～F-R4 原案例全部結案。**

## 4. 重審者新構造探針結果（探針檔 /tmp/rerev-b01/probes.sql、probes2.sql；結果表 public.rerev_results）

共 40 項：**37 PASS／0 FAIL／3 INFO**。O 系列 7 項見 §3；其餘 33 項如下。

### 4.1 UUID 變體（F-R1 守衛的覆蓋邊界）

| 探針 | 內容 | 結果 |
| --- | --- | --- |
| N1 | 大寫 UUID `ABCDEFAB-1234-4000-8000-000000000001` 寫入 action | ✅ PASS：被拒（UUID 守衛，`~*` 大小寫皆可，與修復設計一致） |
| N2 | 大寫 UUID 寫入 target_type | ✅ PASS：被拒 |
| N3 | 無連字號 32 位 hex `abcdefab123440008000000000000001` 寫入 action | ⚠️ INFO：**可寫入**。守衛只認完整 8-4-4-4-12 格式；32 位 hex 亦可為 md5，無法與雜湊區分，屬已知限制（見 §5 殘留 R-N3，P3 以下） |
| N4／N4b | UUID 子字串藏在較長句子中；UUID 加大括號 `{…}` | ✅ PASS：皆被拒 |
| N5／N5b | 假名格式字串寫入 action（`psn:v1:`／`psn:v3:` ＋ 64 位 hex） | ✅ PASS：正常寫入，守衛不誤判假名 |
| N6 | 非完整 UUID（第二段僅 3 位 hex） | ✅ PASS：正常寫入，未被誤判（邊界正確） |
| N7 | UPDATE 把既有列假名改為版本不一致組合（字串 v2／欄位 1） | ✅ PASS：被拒（版本一致約束在 UPDATE 亦生效） |
| N8 | UPDATE 向 target_type 注入 UUID | ✅ PASS：被拒（UUID 守衛） |
| N9 | UPDATE 注入 +886 手機 | ✅ PASS：被拒（聯絡方式守衛） |

### 4.2 金鑰輪換流程（F-R3 機制的縱深驗證）

| 探針 | 內容 | 結果 |
| --- | --- | --- |
| N13a | 新金鑰 `rerev-key-C` v3 刪除使用者 K（此前 MAX 版本為 v2） | ✅ PASS：成功，K 的 3 筆（行為人／目標／account_deleted）皆為同一 v3 假名；登記表新增 v3 列 |
| N13b | 舊版本回填（`test-only-key` v1，當前已為 v3） | ✅ PASS：被拒（版本校驗：當前版本為 v3） |
| N13c | 同版本錯金鑰回填（`rerev-key-D` v3） | ✅ PASS：被拒（指紋校驗） |
| N13d | 同金鑰＋當前版本回填（`rerev-key-C` v3） | ✅ PASS（探針預期修正後）：回傳 `actor_rows=1`，為行為人 B 在 `rerev-k2` 的原始 actor 側——`anonymize_user(K)` 依設計不動他人行為人側，回填按設計處理全部 actor 列；已驗證該假名等於 `audit_pseudonym(B, 'rerev-key-C', 3)`。原探針預期 0／0 有誤（0／0 只在回填前已無原始列時成立，如 B01-10 重跑），非產品缺陷 |
| N14 | F-R3 極端組合（修復者 §5 風險 3 實測） | ⚠️ INFO：**分裂確實發生**，見 §5 殘留 R-N14（P3，已披露的已知風險） |
| N11 | `audit_pseudonym` 以全新金鑰 v9 呼叫 | ✅ PASS：登記表無 v9 列（純函數，不登記、不污染） |
| N12 | 登記表指紋正確性 | ✅ PASS：v3 指紋 `c17f930dae18490e` 等於 `sha256('rerev-key-C')` 前 16 位；登記表無金鑰明文殘留。另核對：v1 指紋 `4e43957abd8862fd`、v2 指紋 `9f35a22f21c07a31` 與修復者成果文件 §4 所載一致 |
| N15 | 空白字串金鑰 `' '` | ⚠️ INFO：可算出假名（技術上為有效 HMAC 金鑰，與審查報告 R8b 觀察一致；僅記錄，非缺陷） |

### 4.3 指紋登記表本身的權限

| 探針 | 內容 | 結果 |
| --- | --- | --- |
| N10-anon-read／write／helper | anon 讀／寫登記表、直接呼叫 `check_audit_hmac_key` | ✅ PASS：讀被拒 42501（無 SELECT 權限）、寫被拒 `permission denied for table`、helper 被拒 `permission denied for function` |
| N10-auth-read／write／helper | authenticated 同上 | ✅ PASS：三者皆被拒 |
| N10-tester-read／write／helper | tester（一般用戶）同上 | ✅ PASS：讀為 0 筆（RLS 無政策）、寫被拒（RLS 政策）、helper 被拒 42501 |
| N10-svc-read | service_role 讀登記表 | ✅ PASS：可見（當時 2 筆版本列）；最終登記表共 6 列（v1～v6，見 §4.2） |

### 4.4 B01 核心功能複核（探針後）

| 探針 | 內容 | 結果 |
| --- | --- | --- |
| CORE-1 | 探針後 K／L／M／N 的 actor 原始 UUID 殘留 | ✅ PASS：0 筆 |
| CORE-2 | 探針後 K／L／M／N 的 user 目標原始 UUID 殘留 | ✅ PASS：0 筆 |
| CORE-3 | 探針後一般用戶讀 audit_log | ✅ PASS：仍為空 |
| CORE-4 | 全表掃描 action／target_type 含 UUID 格式 | ✅ PASS：0 筆 |

## 5. 剩餘缺陷／限制清單

### R-N14（P3，已披露的已知風險；F-R3 極端組合，實測屬實）

- **重現方式**（隔離庫 chasing_test_rerev_b01，service_role；探針檔 probes2.sql N14）：
  1. 使用者 M 以金鑰 D v5 刪除（M 的列改寫為 v5 假名）。
  2. 使用者 N 以金鑰 E v6 刪除（表內 MAX 版本變為 v6）。
  3. 手動寫入一筆指向 M 的原始 UUID 列（`rerev-m2`，模擬刪除後才被發現的遺留列）。
  4. 以金鑰 E v6 執行回填 → **被允許**；結果 M 分裂為 v5 假名 1 筆（`rerev-m1`）＋v6 假名 1 筆（`rerev-m2`）。
- **原因**：回填的兩道校驗皆通過——版本校驗只比「回填版本＝表內 MAX 版本」（6＝6），指紋校驗只比「v6 登記的金鑰」（E＝E）；資料庫層面無法知道 `rerev-m2` 這筆原始列屬於「v5 已刪帳號的遺留列」而非「v6 的新列」。修復者成果文件 §5 風險 3 已誠實披露此組合，本重審以獨立探針證實其確實可發生。
- **影響評估（P3，不阻擋驗收）**：觸發條件苛刻——須 service_role 手動寫入已刪帳號的原始列（正常流程不會發生：刪除會改寫該帳號全部列；回填為套用後一次性操作），且須違反手冊「回填一律用刪除時的同一把金鑰與版本」的操作要求。正常流程與手冊內操作不受影響；O7 證實手冊內操作（同金鑰＋同版本回填）正確收斂。
- **建議（後續，不屬本輪修復範圍）**：可考慮在回填時增補「同一使用者已有假名列時，回填版本須等於該使用者既有假名版本」的逐列校驗（或等效的逐使用者版本一致性檢查），使此極端組合亦被拒；或至少將「已刪帳號刪除後又被手動寫入原始列時，須以刪除時的金鑰與版本回填、不得以輪換後的新版本回填」寫入手冊（修復者 §7 待合併文字第 5 步已部分覆蓋「輪換後回填遺留列請以當前版本金鑰執行」——該句與本案例衝突，建議協調員合併時區分「未刪帳號的遺留列」與「已刪帳號的遺留列」兩種情形）。

### R-N3（P3 以下，已知限制；無連字號 UUID 可寫入自由文字欄位）

- **重現方式**：`insert into public.audit_log (action, target_type) values ('ref abcdefab123440008000000000000001', 'posts')` → 寫入成功（探針後已清理）。
- **影響評估**：32 位 hex 去連字號後可還原為 UUID，但同形字串亦可為 md5 雜湊；全面攔截 32 位 hex 會誤判合法雜湊字串。寫入又僅限 service_role，風險低。列為已知限制，不建議為此放寬或收緊現有守衛；若日後要處理，應以「32 位 hex 前後有 UUID 語境」等更精確的規則評估，而非一刀切。

### 非缺陷觀察（僅記錄）

- 空白字串金鑰 `' '` 可算出假名（N15）：技術上為有效 HMAC 金鑰，與審查報告 R8b 觀察一致；金鑰管理屬呼叫方責任，不構成繞過。
- N13d 原探針預期 0／0 有誤（見 §4.2 說明）：回填按設計處理全部 actor 列，`actor_rows=1` 為正確行為，探針已修正為 PASS，非產品問題。

## 6. 對第三波修復者結論的逐項確認／反駁

| 修復者結論（fix-b01-results.md） | 重審結論 |
| --- | --- |
| 0009 觸發器增補 UUID 格式檢查；數字開頭 UUID 現以 UUID 守衛明確拒絕 | ✅ 確認（O1／O2／O3、N1／N2／N4 皆以 UUID 守衛訊息被拒） |
| 兩條 CHECK 約束校驗假名版本 | ✅ 確認（O4、N7；INSERT 與 UPDATE 皆生效） |
| 新增 audit_hmac_key_registry 指紋登記表防金鑰分裂 | ✅ 確認（O7、N13a～d、N11／N12；登記表權限見 §4.3，anon／authenticated／tester 皆不可讀寫） |
| F-R4 只在 0009 守衛內補強，未改 0008 的 redact_pii | ✅ 確認（O5／O6 及 B01-14 全過；本輪未發現 0008 行為變化，11-f23-tests.sql 未跑故標 NOT RUN） |
| B01 測試 39／39 | ✅ 確認（獨立重跑 39／39，且在更廣的 0001–0012 下仍全過） |
| R-52／R-82／R-102 為修復前已存在、與本修復無關 | ✅ 確認（本輪重跑結果相同） |
| R-85 失敗與本修復無關（0001–0009 時為 7 個 definer） | ✅ 確認（本輪 0001–0012 為 16 個，增量全來自 0010–0012；`check_audit_hmac_key` 確為非 definer） |
| 遠端套用、回填執行、真實金鑰存放、A02 串接須遠端驗證 | ✅ 確認；本次全部標 **NOT RUN**（未執行、未寫 PASS） |
| §5 剩餘風險 3（已刪帳號＋新版本回填仍可能分裂） | ⚠️ 經本重審 N14 獨立探針證實**確實可發生**，列為殘留 P3（R-N14），見 §5 |
| §5 剩餘風險 1（14-b04-tests.sql 將受 F-R1 影響） | 未驗證（B04 線檔案，不屬本輪範圍，標 NOT RUN）；邏輯上成立——該檔以原始 UUID 字串作 action 寫入，F-R1 上線後會被拒，須由 B04 線改以非 UUID 字串重寫 |

## 7. 整體驗收建議：**通過（建議驗收 F-R1～F-R4 修復）**

**理由**：原審查的 4 項缺陷（F-R1 P2、F-R2／F-R3／F-R4 P3）經原案例逐項重驗全部結案；重審者 33 項新探針中 30 項 PASS、0 FAIL；B01 新測試 39／39 在 0001–0012 下重跑全過；基線 161／165，4 項 FAIL 皆為修復前已存在且與本修復無關（R-52／R-82／R-102 為 F-09 政策／測試不一致，R-85 為跨線 definer 清單未同步）；核心功能（假名穩定性、金鑰守衛、刪除後連結移除、管理員可讀／一般用戶不可讀）經驗證無損；新增的指紋登記表權限正確（非 service_role 不可讀寫，helper 不可直接呼叫），且未新增 SECURITY DEFINER 函數。

**附帶條件與提醒**：
1. 殘留 R-N14（P3）：極端組合下同一帳號仍可能分裂為兩個假名（須 service_role 手動寫入＋違反手冊操作）。已由修復者披露、本重審實測證實；建議記入待辦（逐使用者版本一致性校驗或手冊文字區分兩種遺留列情形），不阻擋本次驗收。
2. 殘留 R-N3（P3 以下）：無連字號 32 位 hex 不受 UUID 守衛攔截，列為已知限制。
3. 跨線整合提醒（不屬 B01，但影響合併）：0010–0012 新增的 SECURITY DEFINER 函數使 R-85 期望清單（核准的 4 個）進一步偏離（本輪實測 16 個）；三線合併後須由協調員同步更新 R-85 期望清單，否則遠端套用後回歸會失敗。另 14-b04-tests.sql 須由 B04 線配合 F-R1 改寫（修復者 §5.1）。
4. 遠端項目維持 NOT RUN：0009 遠端套用、回填執行、Vault／Secrets 金鑰存放、A02 Edge Function 串接、真實 Data API 越權驗證，皆待正式批准與 A02 完成後執行。
