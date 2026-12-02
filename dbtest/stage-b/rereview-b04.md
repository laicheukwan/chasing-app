# B04 重審報告 — F-RV-03／F-RV-01／F-RV-02／F-RV-05 第三波修復（V02-SEC-06 階段 B，第四波重審）

> 重審者：第四波重審 Agent（與第一層修復者、第二層審查者、第三波修復者皆為不同人，未參與前面任何一輪 B04 工作）。
> 重審對象：審查報告 `dbtest/stage-b/review-b04.md`、第三波修復成果 `dbtest/stage-b/fix-b04-results.md`、migration 0011（修復版）、`dbtest/14-b04-tests.sql`、`dbtest/stage-b/b04-concurrency.sh`。
> 分支：v0.2-accounts-sync。絕未碰 main、未做遠端寫入、未索取或使用任何資料庫密碼、未修改任何實作檔案。
> 測試環境：本機 PostgreSQL 17.12，叢集 `/var/lib/postgresql/testdata`，port 5433，socket `/tmp`。共用庫 `chasing_test` 全程未動；未跑 `dbtest/rebuild-pg17.sh`。
> 重審者自建隔離庫：`chasing_test_rerev_b04`（主庫，0001–0012 明確清單）、`chasing_test_rerev_b04_conc`（並行腳本自建）、`chasing_test_rerev_b04_probe`（自寫探針庫，0001–0012 明確清單；建庫後重建過 4 次，每次皆為全新庫）。
> 重審者自寫腳本（未改工作區檔案）：`/tmp/rerev-b04/setup-rerev.sh`、`/tmp/rerev-b04/build-probe.sh`、`/tmp/rerev-b04/probes.sql`、`/tmp/rerev-b04/probes-conc.sh`。探針結果表：`chasing_test_rerev_b04_probe.public.rv2_results`。

## 1. SHA 核對與分支 HEAD 核對

| 檔案 | 修復成果所載 SHA | 重審者 `git hash-object` 實測 | 一致 |
| --- | --- | --- | --- |
| `supabase/migrations/20261202000011_log_retention.sql` | `de9ab826d25590740800d9afdfdc6fe432622c71` | `de9ab826d25590740800d9afdfdc6fe432622c71` | ✅ 一致 |
| `dbtest/14-b04-tests.sql` | `512083d48d58fef9ab002eaa549819504b644fc4` | `512083d48d58fef9ab002eaa549819504b644fc4` | ✅ 一致 |
| `dbtest/stage-b/b04-concurrency.sh` | `aad0718a0e7c255eaf5e1bffd587c5e23fd7e91d` | `aad0718a0e7c255eaf5e1bffd587c5e23fd7e91d` | ✅ 一致 |

- 分支 HEAD：`git ls-remote https://github.com/laicheukwan/chasing-app.git v0.2-accounts-sync` 實測為 `06f76b390db4a0b0006414948bf7c64fc7e201d0`，與任務書給定 HEAD 一致（本輪 `ls-remote` 可達，前兩輪稱不可達的問題本輪不存在）。✅
- 透明說明：重審者第一次跑 14 號檔時，自寫複本腳本的兩段 `sed` 先後替換造成庫名雙重取代（`chasing_test_rerev_b04_rerev_b04`），psql 以 exit=3 失敗、0 項斷言寫入；此為重審者腳本錯誤，與受審程式碼無關。修正複本腳本後重跑，全數通過（見 §2.1）。

## 2. 親手重跑結果

### 2.1 B04 新測試（`dbtest/14-b04-tests.sql`，主庫重跑）

**26／26 PASS，0 FAIL**——B04-01～B04-26 全數通過，與第三波修復者結論一致。主庫套用 migration 為明確清單 **0001–0012**（依任務書要求；修復者主庫為 0001–0008＋0011、另以含 0009 的庫補跑）。0009 的 F-R1 守衛與 0010／0012 並存時 14 號檔仍 26／26 全過，佐證修復者 §3「B01 文件對 L61–66 的描述是誤讀、0009 守衛未被放寬」的結論。

### 2.2 並行腳本（`dbtest/stage-b/b04-concurrency.sh`，原樣執行）

**2／2 PASS**，皆為結果 X（清理成功、例外寫入明確報錯、無靜默刪除），與修復者結論一致：

| 編號 | 重審實測 |
| --- | --- |
| B04-PAR-01（摘要期間補例外） | PASS：清理刪 100003 筆（含 M2 與 10 萬 bulk），B 的例外寫入阻塞至清理提交後因外鍵明確失敗（exit=1），無針對已刪 M2 的例外列 |
| B04-PAR-02（DELETE 期間補例外） | PASS：B2 經觀測確認阻塞於 SHARE 鎖後被取消（exit=1），B1 終止釋放列鎖，A 繼續刪 M1／M2／M3 成功，無針對已刪 M2 的例外列 |

註：PAR-02 的 B2 是被腳本以 `pg_cancel_backend` 主動取消（腳本設計如此），而非死鎖偵測中止；阻塞本身經 `pg_stat_activity`（`wait_event_type='Lock'`）觀測確認。修復者成果文件已如實說明此設計。

### 2.3 基線回歸（主庫，0001–0012）

| 套件 | 重審者重跑 | 修復者自述（0001–0008＋0011 庫） | 說明 |
| --- | --- | --- | --- |
| 03 RLS＋03c（R-01～R-55） | 53 PASS／**1 FAIL（R-52）** | 53 PASS／1 FAIL（R-52） | 同左 |
| 05 授權（G-01～G-09） | 9 PASS／0 FAIL | 9／0 | 一致 |
| 06 S0（S0-00～S0-08） | **9 PASS／0 FAIL** | 僅 S0-04 PASS，S0-05～S0-08 NOT RUN | 本輪含 0009，故全套可跑；S0-04 為真正的 `permission denied for function anonymize_user`（42501），非「函數不存在」假象 |
| 07 S2（R-56～R-70） | 15 PASS／0 FAIL | 15／0 | 一致 |
| 08 第 6 輪（R-71～R-85） | 13 PASS／**2 FAIL（R-82、R-85）** | 13 PASS／2 FAIL（R-82、R-85） | 同左（僅 R-85 字串不同，見下） |
| 08 第 6 輪（G-10～G-14） | 5 PASS／0 FAIL | 5／0 | 一致 |
| 09 第二輪（R-86～R-90、G-15～G-16） | 5＋2 PASS／0 FAIL | 5＋2 PASS／0 FAIL | 一致 |
| 10 第三輪（R-91～R-102） | 11 PASS／**1 FAIL（R-102）** | 11 PASS／1 FAIL（R-102） | 同左 |
| **合計** | **122 PASS／4 FAIL／126** | 114 PASS／4 FAIL／118 | 總數差異只因本輪含 0009，S0 全套 9 項皆可跑（修復者庫缺 0009，S0-05～S0-08 為 NOT RUN）；FAIL 項目完全相同 |

- **R-52／R-82／R-102**：三者皆為 `new row violates row-level security policy for table "reviews"`，與修復者自述一致（平行線 reviews RLS 漂移，非 B04 造成；原審查時三者皆 PASS，期間平行工作線改動所致）。重審者未獨立核查平行線，僅確認失敗訊息與修復者所述相同、且與 B04 改動無關（B04 未碰 reviews 或 0003／0004）。
- **R-85**：FAIL，屬設計預期的清單變更，但**實測清單在本輪為 15 個**，不是修復者提案的 9 個（見 §6.2）：`advance_deletion_job,anonymize_user,avatar_paths_for_user,backfill_favorite_snapshots,cleanup_audit_logs,guard_conversation_daily_limit,guard_message_limit,guard_post_daily_limit,guard_report_daily_limit,handle_new_user,is_user_deletion_in_progress,list_orphan_avatar_prefixes,log_retention_exception_change,mark_avatar_manual_cleaned,mask_contact_on_write,start_deletion_job`。其中 B04 的兩個（`cleanup_audit_logs`、`log_retention_exception_change`）如預期在列；其餘多出的 6 個來自 0009／0010／0012 及 0006 平行線改動（見 §6.2），非 B04 引入。

## 3. 原審查探針重驗（F-RV-03 兩種時序、F-RV-01／F-RV-02、F-RV-05）

重審者以自寫探針庫與自寫雙會話腳本（`/tmp/rerev-b04/probes-conc.sh`，非修復者的 `b04-concurrency.sh`）重現原審查的兩種時序，另加三種自有變體。參考時間 `2026-12-03 00:00:00+00`（與原審查探針一致）。

| 編號 | 探針 | 結果 |
| --- | --- | --- |
| RV2-PAR-A | 摘要期間補例外（原審查 RV-P5b 時序；5 萬筆 bulk 拖慢摘要） | PASS（結果 X：清理成功，B 阻塞後外鍵明確失敗，無靜默刪除） |
| RV2-PAR-B | DELETE 期間補例外（原審查 RV-P5a 時序；B1 鎖住 M1／M2／M3，A 的 DELETE 阻塞，B2 補例外） | PASS（結果 X：B2 經觀測確認阻塞於 SHARE 鎖後被取消，A 刪三列成功，無靜默刪除） |
| RV2-PAR-C | 自有變體：例外在清理開始前一刻已提交（搶鎖成功路徑） | PASS（結果 Y：日誌與例外皆保留） |
| RV2-PAR-D | 自有變體：清理期間 UPDATE 補齊缺項例外（由無效變有效） | OBSERVE（見 §5 F-RV-07） |
| RV2-PAR-E | 自有變體：清理期間 DELETE（解除）一筆有效例外 | PASS（DELETE 阻塞至清理提交後成功 DELETE 1；日誌保留、例外列消失、解除稽核列存在） |
| RV2-365-A | 覆核上限邊界（新錨點 created 2026-01-15：剛好＋365 天可寫、＋365 天＋1 秒拒絕） | PASS |
| RV2-REN-A | 續留：理由非空不變、只延日期放行；空白理由延長被守衛拒絕 | PASS（前者為修復者已載明的設計取捨） |
| RV2-REN-B | 有理由的續留超過建立日＋365 天仍被 CHECK 拒絕，列保持原值 | PASS |
| RV2-AUD-A | 新增／續留／解除各 1 筆稽核列；target_id 為例外列 id（非原始日誌 UUID）；理由內的手機號 `13800138000` 與電郵 `test@example.com` 未出現在任何 `retention_exception_*` 稽核列 | PASS |
| RV2-AUD-C | 管理員 C 更新：updated_at 跨交易嚴格推進、updated_by=C、稽核列 actor=C | PASS |
| RV2-DRY-A | F-RV-05：全數保留列 dry-run 日期範圍為 NULL（to_delete=0、retained=1、oldest/newest 皆 NULL） | PASS（與原審查所述一致，無資料錯誤，僅需手冊註明） |

**F-RV-03 結案：✅ 已修復。** 兩種原審查時序皆通過，且三種自有變體中兩種通過、一種為觀察項（F-RV-07，非靜默刪除）。

## 4. SECURITY DEFINER 函數 `log_retention_exception_change` 審查結論

**結論：行為安全，可接受；但修復者成果文件對它的兩處描述不準確（文件問題，非功能缺陷，見 §5 F-RV-08）。**

親手驗證（探針庫，`rv2_results`）：

| 編號 | 探針 | 結果 |
| --- | --- | --- |
| RV2-DEF-D | 定義核查：`prosecdef=true`，擁有者 `service_role`，`search_path=public` | PASS |
| RV2-DEF-A-SR | service_role 直接呼叫 | 無稽核列寫入（呼叫在函數體執行前即被 PostgreSQL 以 `trigger functions can only be called as triggers` 拒絕；寫入前後計數 14→14 不變） |
| RV2-DEF-A-ANON | anon 直接呼叫 | 同上：拒絕、無寫入 |
| RV2-DEF-A-B | 普通使用者 B 直接呼叫 | 同上：拒絕、無寫入 |
| RV2-DEF-B | anon 嘗試以該函數建立觸發器 | 被拒（`permission denied for table retention_exceptions`） |
| RV2-DEF-C | 普通使用者 B 寫例外（RLS） | 被 RLS 拒絕，且未產生任何 `retention_exception_*` 稽核列 |
| RV2-OBJ | `cleanup_audit_logs` 原始碼含 `LOCK TABLE public.retention_exceptions IN SHARE MODE`（直接以 `pg_get_functiondef` 核對；重審者探針初版以含參數名的 identity-args 字串比對失敗為探針錯誤，已更正） | PASS（確認） |

- **寫入形狀固定**：函數只寫 `action` 為三個固定字串（`retention_exception_created／_updated／_released`）、`target_type='retention_exception'`、`target_id` 為觸發列自身的 id、`actor_id=auth.uid()` 的稽核列；無任何呼叫者控制的自由文字寫入（理由／解除條件文字不進稽核列，RV2-AUD-A 已驗證手機號與電郵無外洩）。觸發器本身只在 `retention_exceptions` 的 INSERT／UPDATE／DELETE 上觸發，而該表的寫入受「僅管理員可讀寫」RLS 保護，非管理員無法觸發它。
- **一處如實記錄的讀取**：DELETE 分支含 `exists (select 1 from public.audit_log where id = old.log_id)`——函數確實讀了 `audit_log`（僅以主鍵查存在性，決定是否為級聯刪除；不回傳、不寫入任何內容）。修復者稱「不讀其他資料」並不精確，但此讀取無法洩漏資料或偽造內容（見 §5 F-RV-08）。
- **觸發器授權**：三個新觸發器函數皆授予 anon／authenticated／service_role（沿用 0008 F-11 流程規範），與既有 `warn_incomplete_retention_exception` 寫法一致；`log_retention_exception_change` 為 SECURITY DEFINER 的理由成立（`audit_log` 不開放 API 角色 INSERT，管理員經 Data API 寫例外時觸發器須以擁有者身份寫稽核列；B04-25 已驗證該路徑留痕且 actor 正確）。

## 5. 剩餘缺陷清單

### F-RV-06（P2，新發現）：覆核日期 365 天上限可經 `created_at` 操縱繞過——CHECK 錨點不受保護

- **重現方式（探針庫，皆可重現；管理員／service_role 身份）**：
  1. INSERT 路徑：`insert into retention_exceptions (log_id, reason, review_due_at, release_condition, created_by, created_at) values ('<log>', '…', '2028-12-01 12:00:00+00', '結案後 30 天', '<admin>', '2027-12-02 12:00:00+00');`——`created_at` 為未來日期，`review_due_at` 恰為 `created_at + 365 天`，CHECK 通過；距今（2026-12-02）實為 **729 天**。`has_valid_retention_exception(..., now())` 回 `true`，dry-run 確認該筆 2025-09-01 的日誌被例外保留。
  2. UPDATE 路徑：先正常建立例外（`created_at='2026-12-02'`），再 `update retention_exceptions set created_at='2027-12-02 12:00:00+00'`（成功，無任何守衛），然後 `update ... set review_due_at='2028-12-01 12:00:00+00'`（成功）。
- **原因**：CHECK 約束只限制 `review_due_at <= created_at + 365 天`，但 `created_at` 本身可由寫入方在 INSERT 時任意指定、在 UPDATE 時任意改寫；0011 內沒有任何觸發器或約束保護 `created_at`（`maintain_retention_exception_updated` 只維護 `updated_at`／`updated_by`；三個觸發器皆不碰 `created_at`）。`created_at` 可設為任意未來日期，故上限實質上無界（設為 2100 年即可保留至 2101 年）。
- **影響**：F-RV-01 修復宣稱的機器上限「覆核日期最長不得超過例外建立日起 365 天」在正常路徑成立，但對有意操縱的管理員完全無效；「禁止無限期保存」的定案未被機器完整落實。威脅模型限於管理員／service_role（普通使用者與匿名受 RLS 阻擋，無法寫入例外表），須刻意操作才會觸發，非意外誤觸；但管理員正是例外機制的唯一操作者，錨點不受保護即上限不受保護。
- **修復方向（建議，不由重審者實作）**：以觸發器強制 `created_at := now()`（INSERT 時）並拒絕 UPDATE 改寫 `created_at`（沿用 `maintain_retention_exception_updated` 的寫法，在同一觸發器或新增守衛內處理；`updated_at` 已是此模式）。注意：B04-19～B04-24 的夾具目前顯式指定 `created_at`（以固定 `as_of` 為錨點做邊界測試），修復後須同步調整測試夾具（例如以 `now()` 為錨點重算邊界，或在測試內放寬後再驗證），否則測試會因錨點被覆寫而失效——此為修復時須一併處理的測試相依性。
- **附帶說明**：重審者初次重驗時曾以字面值 `'2028-12-02'`（`created_at + 366 天`，因 2028 年為閏年）測試而被 CHECK 正確拒絕，一度以為繞過不存在；以 `interval '365 days'` 精確計算（`2027-12-02 + 365 天 = 2028-12-01`）重測後確認繞過成立。上述兩條重現皆以精確的 365 天間隔寫入。

### F-RV-07（P3，觀察項）：清理期間補齊缺項例外，補齊方只看到 `UPDATE 0`、無明確錯誤

- **重現（RV2-PAR-D）**：M2 有一筆缺理由的無效例外；清理執行期間，另一會話 `UPDATE retention_exceptions SET reason='…' WHERE log_id=M2`。該 UPDATE 被 SHARE 鎖阻塞，清理提交後恢復執行時例外列已隨日誌級聯消失，故為 `UPDATE 0`，無錯誤。
- **影響**：日誌被刪是正確的（清理快照時該例外無效，逐筆保留保證未被破壞），不構成靜默刪除；但管理員補齊的意圖無聲落空——他只看到 `UPDATE 0`，若不檢查影響筆數，不易察覺「例外來不及補齊、日誌已刪」。與 INSERT 路徑（外鍵明確報錯）相比，UPDATE 路徑的提示較弱。
- **建議**：手冊加一句話（「清理期間補齊例外若回傳 UPDATE 0，代表對應日誌已被清理刪除」）；或在應用層檢查影響筆數。非驗收阻擋項。

### F-RV-08（P3，文件項）：修復者成果文件對 `log_retention_exception_change` 的兩處描述不準確

1. 「直接呼叫時無觸發上下文即原樣回傳、不寫稽核列」——實測：PostgreSQL 在函數體執行前即以 `trigger functions can only be called as triggers` 拒絕直接呼叫，`tg_op is null` 的防衛分支實際上不可達。安全結論不變（甚至更強：連執行都進不去），但描述與機制不符。
2. 「不讀其他資料」——DELETE 分支實際上以主鍵查 `audit_log` 的存在性（見 §4）。僅為存在性判斷，不洩漏、不寫入，安全結論不變，但描述應更正為「除 DELETE 分支以主鍵查父日誌存在性外，不讀其他資料」。
- **建議**：隨下一輪修復更新 `fix-b04-results.md` §2.3 的文字；不影響驗收（除非與 F-RV-06 同批處理）。

## 6. 對修復者結論的逐項確認／反駁

| 修復者結論 | 重審結果 |
| --- | --- |
| F-RV-03 已修復（LOCK TABLE，兩種時序皆通過） | ✅ 確認（RV2-PAR-A／B 自寫重現皆 PASS；另加三種變體，見 §3） |
| F-RV-01 已修復（建立日＋365 天 CHECK＋續留守衛） | ⚠️ **部分確認**：正常路徑全部驗證通過（RV2-365-A、RV2-REN-A／B、B04-19～B04-22），但 `created_at` 錨點可操縱（F-RV-06，P2），上限非完整機器強制 |
| F-RV-02 已修復（updated_at／updated_by＋audit_log 留痕，內容最小化） | ✅ 確認（RV2-AUD-A／C、B04-21／23／25／26；手機號與電郵無外洩） |
| F-RV-05 僅需手冊註明 | ✅ 確認（RV2-DRY-A 重現 NULL 範圍，無資料錯誤） |
| 新測試 26／26、並行 2／2 | ✅ 確認（親手重跑，見 §2.1／2.2） |
| 基線除 R-85 外無回歸（R-52／R-82／R-102 為平行線漂移） | ✅ 確認（FAIL 項目與修復者完全相同；見 §2.3） |
| R-85 核准清單更新為 9 個 | ⚠️ **須修正**：在最終 migration 清單（0001–0012）下實測為 **15 個**（見 §2.3）。修復者的 9 個字串只適用於 0001–0008＋0011 的庫；多出的 6 個（0010 的 `advance_deletion_job`／`is_user_deletion_in_progress`／`start_deletion_job`、0012 的 `backfill_favorite_snapshots`、0006 的 `avatar_paths_for_user`／`list_orphan_avatar_prefixes`／`mark_avatar_manual_cleaned`）來自平行線，非 B04 引入。合併時須以最終 migration 清單重新計算 R-85 預期字串，不可直接採用 9 個版本 |
| `log_retention_exception_change` 只寫固定形狀稽核列、不讀其他資料、直接呼叫原樣回傳 | ⚠️ 行為結論確認，但兩處描述不準確（F-RV-08，見 §4／§5） |
| 0010 `guard_deletion_in_progress` 發現為誤讀（B01 文件）／0009 守衛未被放寬 | ✅ 確認：14 號檔在含 0009 的 0001–0012 庫上 26／26 全過；本輪未重驗 0010 本身 |
| 06 S0-05～S0-08 待 0009 套用後重跑 | ✅ 已由本輪補跑：含 0009 的主庫 S0-00～S0-08 9／9 PASS，S0-04 為真正的 42501 拒絕 |

## 7. 整體驗收建議

**不通過（有條件）——須修復 F-RV-06（P2）後定向重審。**

- 通過的部分：F-RV-03 的並行缺口已確實堵上（兩種原審查時序＋三種自有變體皆無靜默刪除）；F-RV-02 的留痕完整且內容最小化（無原始 UUID、無聯絡方式外洩，管理員路徑 actor 正確）；F-RV-01 的正常路徑（邊界＋365 天、＋1 秒拒絕、續留須理由在案、續留不超過上限）全部驗證通過；新測試 26／26、並行 2／2、基線除已知漂移與 R-85 預期變更外無回歸；新增 SECURITY DEFINER 函數的行為安全，濫用嘗試皆失敗。
- 不通過的理由：F-RV-06 證明 F-RV-01 修復的核心保證——「覆核日期最長不得超過例外建立日起 365 天」的機器強制——可被管理員經 `created_at` 操縱完整繞過（保留期可達距今 729 天以上，理論上無界）。這不是邊角案例，而是上限機制本身的錨點缺失；修復成本小（觸發器固定 `created_at`＋禁改，連同 B04-19～B04-24 夾具調整），應在本輪解決，不宜留待後續。
- F-RV-07（P3）與 F-RV-08（P3 文件項）不阻擋驗收，可與 F-RV-06 同批處理（前者手冊一句話，後者兩句文字更正）。
- 定向重審範圍（F-RV-06 修復後）：重跑 RV2-365-B 兩條重現（INSERT 未來 `created_at` 被拒、UPDATE 改寫 `created_at` 被拒）＋14 號檔全套（確認夾具調整後 B04-19～B04-24 仍通過）＋基線 03／05／06 抽查；其餘項目本次已驗證通過，不必全量重跑。
- R-85 核准清單更新提案須以最終 migration 清單重算（本輪實測 15 個，修復者提案的 9 個已過時）；在批准前，R-85 維持 FAIL。
- 遠端套用與遠端驗收仍待使用者另行批准；本次重審未做任何遠端操作。另提醒：`fix-b04-results.md` 的「待合併文件文字」（管理員手冊、DECISIONS.md、TEST_PLAN.md、ROLLBACK.md）本輪未由重審者代合併，須由協調員在 F-RV-06 修復後連同 R-85 字串一併處理。

## 附錄：重審執行記錄

- 主庫：`chasing_test_rerev_b04`（`/tmp/rerev-b04/setup-rerev.sh`；明確清單 0001–0012，未用 glob、未跑 `rebuild-pg17.sh`、未動共用庫與遠端）。基線 122 PASS／4 FAIL；14 號檔 26／26 PASS。
- 並行庫：`chasing_test_rerev_b04_conc`（`b04-concurrency.sh` 原樣執行，`B04_CONC_DB` 指向本庫；0001–0008＋0011，腳本自建）。B04-PAR-01／02 皆 PASS（結果 X）。
- 探針庫：`chasing_test_rerev_b04_probe`（`/tmp/rerev-b04/build-probe.sh`；明確清單 0001–0012；建庫後因探針腳本修正重建 4 次）。非並行探針 15 項中 14 PASS、1 FAIL（RV2-365-B，即 F-RV-06）；並行探針 5 項中 4 PASS、1 OBSERVE（RV2-PAR-D）。
- 透明說明：重審者探針初版有三處自身錯誤，皆已更正並如實記錄——(1) `rv2_results` 未授予 tester／anon 寫入權，致 probes.sql 在 `\c tester` 處中斷一次（重建後補授權重跑）；(2) RV2-OBJ 以含參數名的 identity-args 字串比對函數，致 `pg_get_functiondef` 取不到原始碼而誤判 FAIL，後以 `proname` 直接查詢確認 `LOCK TABLE` 存在；(3) RV2-DEF-A／DEF-C 初版以 `trigger` 型別變數接直接呼叫的回傳值，致 `variable has pseudo-type trigger` 錯誤，DEF-A-B／DEF-C 兩項在該輪未寫入結果，後以直接查詢補驗：三種身份直接呼叫皆被 `trigger functions can only be called as triggers` 拒絕、寫入計數不變，B 寫例外被 RLS 拒絕且稽核計數 8→8 不變。以上皆為探針腳本問題，不影響受審程式碼的結論。
