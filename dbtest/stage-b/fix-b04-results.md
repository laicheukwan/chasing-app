# B04 第三波修復成果 — F-RV-03／F-RV-01／F-RV-02（V02-SEC-06 階段 B）

> 任務：B04 審查修復（審查報告 `dbtest/stage-b/review-b04.md`，結論：不通過（有條件））。
> 修復者：第三波新 Agent（與第一層修復者及第二層審查者皆為不同人）。
> 分支：v0.2-accounts-sync（任務書給定 HEAD 06f76b39；本機工作目錄非 git 倉庫、
> `git ls-remote` 不可達，故 HEAD 未能獨立核對，以任務書為準）。絕未碰 main、
> 未合併、未 force push、未做任何遠端寫入、未索取或使用任何資料庫密碼。
> 日期：2026-12-02。測試環境：本機 PostgreSQL 17.12，叢集 `/var/lib/postgresql/testdata`，
> port 5433，socket `/tmp`。共用庫 `chasing_test` 全程未動。

## 結論

- **F-RV-03（P1）已修復並驗證**：清理函數開頭鎖 `retention_exceptions`（SHARE MODE），
  兩種並行時序（摘要期間、DELETE 執行期間）皆重測通過，無靜默刪除。
- **F-RV-01（P2）已修復並驗證**：覆核日期上限為建立日＋365 天（CHECK 約束強制，
  INSERT／UPDATE 皆擋）；續留須重新登記理由（續留守衛強制），每次續留亦不超過上限。
- **F-RV-02（P2）已修復並驗證**：例外表新增 `updated_at`／`updated_by`（觸發器維護），
  新增／續留／解除皆寫入 `audit_log`（`retention_exception_created／_updated／_released`，
  內容最小化）；級聯刪除不偽造解除紀錄。
- **F-RV-05（P3）**：僅需手冊註明，文字見末節「待合併文件文字」。
- **新測試 26／26 PASS**（B04-01～B04-26，含新增 B04-19～B04-26），**並行測試 2／2 PASS**
  （B04-PAR-01／B04-PAR-02）；基線與對照庫逐項比對一致，修復本身除 R-85 預期字串
  外無任何回歸（R-85 原已 FAIL 待批准，見下）。
- **新增 SECURITY DEFINER 函數 1 個**：`log_retention_exception_change`（觸發器函數，
  名稱與理由見 §2.3；R-85 核准清單更新提案隨之改為 9 個，見「待合併文件文字」）。

## 1. 改了哪些檔案

| 檔案 | 說明 | git hash-object SHA | 行數 |
| --- | --- | --- | --- |
| `supabase/migrations/20261202000011_log_retention.sql`（修改） | F-RV-01／F-RV-02／F-RV-03 修復（就地修正；遠端尚未套用） | `de9ab826d25590740800d9afdfdc6fe432622c71` | 525（原 351） |
| `dbtest/14-b04-tests.sql`（修改） | 新增 B04-19～B04-26（8 項）；檔頭註解更新 | `512083d48d58fef9ab002eaa549819504b644fc4` | 821（原 483） |
| `dbtest/stage-b/b04-concurrency.sh`（新增） | 並行測試 B04-PAR-01／B04-PAR-02（雙會話 shell 腳本，沿用 04／16 範式） | `aad0718a0e7c255eaf5e1bffd587c5e23fd7e91d` | 192 |
| `dbtest/stage-b/fix-b04-results.md`（本文件） | 成果文件 | （寫入後 SHA 見交接訊息） | — |

未改動的文件：全部既有 migration（0001–0010／0012，尤其未碰 0008–0010／0012）、
全部既有測試檔、`b04-setup.sh`、`b04-results.md`、`review-b04.md`、全部共享文件
（DECISIONS.md／TEST_PLAN.md／TODO_LIST.md／HANDOFF.md／ARCHITECTURE.md／
ROLLBACK.md／REMOTE_APPLY.md／STAGE-B-PREP.md）。需更新的文字見末節「待合併文件文字」。

## 2. 各項修復設計

### 2.1 F-RV-03（P1）：清理函數開頭鎖 `retention_exceptions`（SHARE MODE）

**問題根源（審查報告 §4）**：READ COMMITTED 下 DELETE 陳述的快照取於陳述開始時，
執行期間才提交的例外對該快照不可見，`has_valid_retention_exception`（STABLE）在
該陳述內沿用同一快照；摘要／實際筆數核對只能比出「摘要快照與 DELETE 開始快照之間」
的差異，覆蓋不了 DELETE 執行期。

**修復**：`cleanup_audit_logs` 在授權檢查通過後、計算截止點與摘要之前，執行：

```sql
lock table public.retention_exceptions in share mode;
```

- **鎖的位置**：授權檢查之後（未授權者不持鎖、快速失敗），摘要之前（摘要與 DELETE
  看到同一份已提交的例外集合）。dry-run 亦持鎖：使 dry-run 結果在隨後的執行中穩定，
  且例外寫入方不會在 dry-run 期間看到一半的摘要。鎖隨交易結束釋放（清理通常為單一交易）。
- **為何是 SHARE MODE**：SHARE 與例外寫入所需的 ROW EXCLUSIVE（INSERT／UPDATE／DELETE）
  衝突，故清理期間任何例外新增／修改／解除都會阻塞至清理提交；鎖粒度最小，只影響
  例外表，不鎖 `audit_log`（清理本身的 DELETE 不受影響），亦不影響業務表。
  未選 SERIALIZABLE：`SET LOCAL TRANSACTION ISOLATION LEVEL` 須在交易的第一條查詢前
  執行，測試檔的 DO 區塊內清理呼叫前已有其他陳述，會直接報錯，可靠性不如 LOCK TABLE。
- **寫入方的結果**：清理提交後恢復執行——若對應日誌已被刪，寫入因外鍵失敗而**明確報錯**
  （非靜默，B04-PAR-01 實測為 `violates foreign key constraint
  "retention_exceptions_log_id_fkey"`）；若日誌仍在（例外保留者），寫入成功。
- **筆數核對保留為縱深防禦**：例外寫入已由鎖擋下，核對捕捉其他並行改動（例如清理期間
  有其他路徑刪了 `audit_log` 列）；不一致仍明確拋錯回滾。
- **殘留情境（已驗證無靜默刪除）**：若另一會話同時持有待刪日誌列的列鎖、又嘗試寫例外，
  會形成鎖等待環（A 等 B 的列鎖、B 等 A 的 SHARE 鎖），死鎖偵測將中止其中一方
  （40P01、明確報錯、交易回滾）。本輪初版 PAR-02 曾以單一 B 會話重現此環，實測為
  B 的 INSERT 被取消後 A 繼續完成（結果 X）；雙結果斷言同時接受死鎖中止清理的一方
  （結果 Y：清理回滾、B 的例外寫入成功、日誌保留）。兩種結果皆無靜默刪除。
- **檔頭註解已更新**：清理函數的「並行安全」段落改寫為鎖為主、筆數核對為縱深防禦，
  並註明死鎖殘留情境；0011 檔頭規則摘要亦補上並行安全說明。

### 2.2 F-RV-01（P2）：覆核日期上限＝建立日＋365 天（協調員定案）

**定案**：覆核日期最長不得超過例外建立日起 365 天；到期前須管理員覆核續留或刪除，
續留須重新登記理由並設新的覆核日期（每次續留亦不超過 365 天）。

**實作**（兩層，皆在 0011 內）：

1. **CHECK 約束**（機器上限，INSERT 與 UPDATE 皆擋）：
   ```sql
   constraint retention_exceptions_review_within_365d
     check (review_due_at is null
            or review_due_at <= created_at + interval '365 days')
   ```
   錨點為 `created_at`（例外建立日），非續留當下——「最長不得超過例外建立日起 365 天」
   的字面要求。`review_due_at` 為 NULL（缺項例外）時不受限（NULL 通過 CHECK），缺項
   例外仍可寫入、清理時判無效（既有設計不變）。邊界：剛好＋365 天可寫，＋365 天＋1 秒
   拒絕（B04-19 驗證）。
2. **續留守衛觸發器** `guard_retention_exception_renewal()`（BEFORE UPDATE，非 DEFINER）：
   延長覆核日期（`NEW.review_due_at > OLD.review_due_at`）時，理由須非空，否則明確拒絕
   （`續留須重新登記理由：延長覆核日期時，須同時登記保留理由（理由不得為空）`）。
   設計取捨（已在函數註解寫明）：只強制「延長時理由在案」，不強制理由文字逐字改寫——
   理由不變時逼管理員改字是無意義操作；理由缺失的例外不得延長（須先補理由，即重新登記
   之舉）。`OLD.review_due_at` 為 NULL（先前缺項、只補填日期）不算延長，不觸發本守衛；
   缺理由的例外仍會被清理函數判為無效（單一執法點不變）。

**審查探針影響**：審查員 RV-P1「覆核＋3650 天留」與 RV-P8「覆核日期可延至 2036 年仍有效」
兩項預期已被本定案取代——此類例外現在無法建立（CHECK 拒絕），非回歸，屬政策變更。

### 2.3 F-RV-02（P2）：例外變更留痕（`updated_at`／`updated_by`＋`audit_log`）

**欄位**：`retention_exceptions` 新增 `updated_at timestamptz not null default now()`、
`updated_by uuid references auth.users (id) on delete set null`，由觸發器
`maintain_retention_exception_updated()`（BEFORE INSERT OR UPDATE，非 DEFINER）維護：
`NEW.updated_at := now()`（與既有 `set_updated_at()` 慣例一致）、
`NEW.updated_by := auth.uid()`（當前身份；經 Dashboard SQL Editor 直接操作時無 JWT，
`updated_by` 為 NULL，屬實記錄）。

**稽核寫入**：觸發器 `log_retention_exception_change()`（AFTER INSERT OR UPDATE OR DELETE）
將例外的新增／續留／解除寫入 `audit_log`：

| 操作 | action | target_type | target_id |
| --- | --- | --- | --- |
| 新增 | `retention_exception_created` | `retention_exception` | 例外列 id |
| 續留（UPDATE） | `retention_exception_updated` | `retention_exception` | 例外列 id |
| 解除（DELETE，父日誌仍在） | `retention_exception_released` | `retention_exception` | 例外列 id |

- **內容最小化（沿用 B01 假名化方向）**：只有動作、例外列本身的 id、行為人
  （`auth.uid()`）。**不含**原始日誌 UUID（`log_id`）、**不含**理由／解除條件文字
  （理由可能含案件細節，解除條件可能含聯絡方式）。稽核鏈以例外列 id 對照
  `retention_exceptions`；解除後例外列已刪，稽核列仍保留例外 id 與時間，
  可追溯「何時有例外被解除」，但無法由此反推原始日誌內容（B04-23 驗證無外洩）。
- **級聯刪除不留痕**：父日誌被清理函數刪除時，例外列隨之級聯消失——這不是管理員
  解除例外，故不寫 `retention_exception_released`。判斷方式：DELETE 觸發器內檢查
  父日誌是否仍在（仍在＝管理員直接刪除例外列，記為解除；已不在＝級聯，跳過）。
  同一交易內父列刪除對觸發器查詢可見，故判斷可靠（B04-24 驗證清理刪 4 筆且
  `released` 為 0）。
- **新增 SECURITY DEFINER 函數（名稱與理由）**：`log_retention_exception_change`
  為 SECURITY DEFINER，理由：`audit_log` 依 0005 設計不開放任何 API 角色 INSERT
  （只走 service_role 寫入），管理員經 Data API 新增／修改例外時，若觸發器以呼叫者
  身份寫 `audit_log`，會被 RLS 擋下、整個例外寫入失敗。為使例外變更在任何呼叫路徑
  下皆留痕，觸發器須以函數擁有者身份寫入（擁有者為 postgres／service_role，
  bypassrls）。本函數只寫固定形狀的稽核列（動作字串固定、無呼叫者控制的自由文字、
  不讀其他資料），無法被用來偽造任意稽核內容或洩漏資料；直接呼叫時無觸發上下文即
  原樣回傳、不寫稽核列。另兩個新觸發器函數（`maintain_retention_exception_updated`、
  `guard_retention_exception_renewal`）皆非 DEFINER。R-85 影響見 §5 與「待合併文件文字」。
- **EXECUTE 授權**：三個新觸發器函數皆授予 anon／authenticated／service_role
  （觸發器函數須由觸發使用者持有 EXECUTE，否則寫入失敗，0008 F-11 流程規範；
  沿用 `warn_incomplete_retention_exception` 的授權寫法）。

### 2.4 F-RV-05（P3）：僅手冊註明

全數保留的動作列 dry-run 日期範圍為 NULL（`min／max … filter` 無符合列時為 NULL），
無資料正確性問題，不需程式修復。註明文字見末節「待合併文件文字」第 1 節。

## 3. 跨線整合核查：B01 第三波 F-R1（已完成，實測澄清）

B01 第三波成果文件（`dbtest/stage-b/fix-b01-results.md` §「跨線已知衝突」）稱
14-b04-tests.sql L61–66「以原始 UUID 字串作為 `audit_log.action` 寫入
（例如 `action = '11111111-1111-1111-1111-111111111111'`）」，F-R1 守衛上線後會被拒，
要求 B04 線把 action 改為非 UUID 字串。**實測證明該描述是誤讀**：

- 該 UUID（`11111111-…`）是夾具的 **`actor_id`**（使用者 A），不是 `action`；
  夾具的 `action` 本身已是 `login`／`account_deleted` 等非 UUID 字串——正是 B01 文件
  自己建議的補救寫法（「改以非 UUID 的 action 字串（例如 `'login'`）重寫」）。
- 陽性對照：在含 0009 的庫（`chasing_test_fix_b04_s0`）上，F-R1 守衛確實生效——
  以 service_role 寫入 `action = 'user 11111111-… deleted'` 被明確拒絕
  （`audit_log 不得寫入原始 UUID（action 含 UUID 格式字串）`），而 14 檔案在該庫
  **26／26 全過**。
- 結論：L61–66 無需修改（把 `account_deleted` 改成 `test_action` 反而會破壞 B04-02
  的分組斷言）；0009 的守衛**絕未放寬**（本輪未碰 0009）。本輪新增測試的夾具日誌
  亦一律用 `action = 'login'`（非 UUID 字串），與 F-R1 相容。

## 4. 測試結果

### 4.1 新測試：dbtest/14-b04-tests.sql —— 26／26 PASS，0 FAIL

執行環境：隔離庫 `chasing_test_fix_b04`（0001–0008＋0011＋02a／02b＋03b＋基線後執行，
見 §4.3）；另在含 0009 的庫 `chasing_test_fix_b04_s0`（0001–0009＋0011）重跑，
同為 26／26 PASS（見 §4.4）。參考時間固定 `2026-12-02 12:00:00+00`。

| 編號 | 內容 | 結果 |
| --- | --- | --- |
| B04-01～B04-18 | 既有 18 項（dry-run 分組、90 天邊界、例外三項、覆核／解除到期、業務表不變、留痕、授權、參數防呆） | PASS（全數重現，與第一層／審查結論一致） |
| B04-19 | 覆核日期上限：剛好建立日＋365 天可寫，＋366 天與＋365 天＋1 秒皆被 CHECK 拒絕，無殘留列 | PASS |
| B04-20 | UPDATE 覆核日期至建立日＋366 天被 CHECK 拒絕，列保持原值 | PASS |
| B04-21 | 續留成功：重新登記理由＋覆核日期延至建立日＋300 天（上限內）；`updated_at` 由觸發器更新（跨交易嚴格比較），service_role 無 JWT 故 `updated_by` 為 NULL；`audit_log` 有 1 筆 `retention_exception_updated` | PASS |
| B04-22 | 理由為空的例外延長覆核日期被續留守衛明確拒絕（`續留須重新登記理由`），列保持原值 | PASS |
| B04-23 | 例外變更皆留痕：新增／續留／解除各 1 筆 `retention_exception_created／_updated／_released`（`target_id` 皆為例外列 id，不含原始日誌 UUID；service_role 寫入故 actor 為 NULL）；`updated_at`／`updated_by` 由觸發器維護 | PASS |
| B04-24 | 級聯刪除不偽造解除紀錄：清理刪 4 筆（L20b／L22／L23／L24），L24 例外列級聯消失且無 `retention_exception_released` 紀錄；有效例外 L20／L21 的日誌仍保留 | PASS |
| B04-25 | 管理員 C 經 Data API 路徑新增／續留／解除例外皆留痕（created／updated／released 各 1 筆，actor 皆為 C）；`updated_by` 為 C；SECURITY DEFINER 觸發器寫入未被 RLS 擋下 | PASS |
| B04-26 | 普通使用者 B 寫例外被 RLS 拒絕，且未產生例外列、未產生 `retention_exception_created` 稽核列 | PASS |

補充：B04-21 的 `updated_at` 嚴格比較須跨交易（同一交易內 `now()` 不變），故以前置
DO 區塊先建例外、下一 DO 區塊再續留；B04-25 曾因 `min(uuid)` 不存在失敗一次
（PostgreSQL 無 uuid 的 min 聚合），已改為 `limit 1` 取 actor 後通過。

### 4.2 並行測試：dbtest/stage-b/b04-concurrency.sh —— 2／2 PASS

執行環境：隔離庫 `chasing_test_fix_b04_conc`（0001–0008＋0011，腳本自建），
參考時間 `2026-12-03 00:00:00+00`（與審查探針一致），全程約 8 秒。

| 編號 | 內容 | 結果 |
| --- | --- | --- |
| B04-PAR-01 | 摘要期間補例外（RV-P5b 類比）：10 萬筆 bulk 舊日誌拖慢摘要，於摘要期間為 M2 補例外。清理成功刪 100003 筆（含 M2 與 10 萬 bulk），B 的例外寫入阻塞至清理提交後因外鍵明確失敗（`violates foreign key constraint "retention_exceptions_log_id_fkey"`），無針對已刪 M2 的例外列、無靜默刪除 | PASS（結果 X） |
| B04-PAR-02 | DELETE 期間補例外（RV-P5a 類比）：B1 鎖住 M1／M2／M3 列，A 的 DELETE 阻塞（經觀測確認），B2 再為 M2 補例外——經觀測確認 B2 阻塞於 SHARE 鎖後被取消，B1 終止釋放列鎖，A 繼續刪 M1／M2／M3 成功；無針對已刪 M2 的例外列、無靜默刪除 | PASS（結果 X） |

**PAR-02 初版假通過（已修正，不隱瞞）**：初版以單一 B 會話在交易內輪詢
`pg_stat_activity` 等 A 阻塞，實測 B 的 DO 迴圈 20 秒內從未觀測到 A（逾時），
A 在 B 逾時回滾後才刪列——該版的 PASS 是假的（B 根本沒嘗試 INSERT）。現場診斷證明：
持鎖交易內部輪詢 `pg_stat_activity` 只看到自己（同庫其他後端不可見），而主腳本
以新會話輪詢則看得到（第三會話對照確認）。已重構為 B1（持鎖睡眠）／B2（確認 A
阻塞後才 INSERT）分工、全部觀測由主腳本以新會話執行；重跑後 B2 的阻塞經觀測確認
（`wait_event_type='Lock'`），取消與終止皆如預期，7.9 秒內真通過。另修一個輪詢
自匹配缺陷：定位 B1 的查詢曾以 `query like '%pg_sleep(60)%'` 同時命中輪詢會話自身
（查詢文字本身含該字樣），改以 `wait_event='PgSleep'` 定位（B1 為唯一 PgSleep 後端）。

### 4.3 基線回歸：修復庫 vs 對照庫（皆以當前工作目錄檔案建庫）

兩庫皆以 `b04-setup.sh` 重建（0001–0008＋夾具＋基線；修復庫另加 0011；
對照庫 `chasing_test_fix_b04_ctrl`，`B04_INCLUDE_0011=0`）。共用庫未動。

| 套件 | 修復庫（0011 修復版） | 對照庫（無 0011） | 差異 |
| --- | --- | --- | --- |
| 03 RLS＋03c（R-01～R-55） | 53 PASS／1 FAIL（R-52） | 53 PASS／1 FAIL（R-52） | 無 |
| 05 授權（G-01～G-09） | 9 PASS／0 FAIL | 9 PASS／0 FAIL | 無 |
| 06 S0（S0-00～S0-08） | 1 PASS（僅 S0-04）／S0-05～S0-08 NOT RUN | 同左 | 無 |
| 07 S2（R-56～R-70） | 15 PASS／0 FAIL | 15 PASS／0 FAIL | 無 |
| 08 第 6 輪（R-71～R-85） | 13 PASS／2 FAIL（R-82、R-85） | 13 PASS／2 FAIL（R-82、R-85） | 僅 R-85 字串（見下） |
| 08 第 6 輪（G-10～G-14） | 5 PASS／0 FAIL | 5 PASS／0 FAIL | 無 |
| 09 第 6 輪第二輪（R-86～R-90、G-15～G-16） | 5＋2 PASS／0 FAIL | 5＋2 PASS／0 FAIL | 無 |
| 10 第 6 輪第三輪（R-91～R-102） | 11 PASS／1 FAIL（R-102） | 11 PASS／1 FAIL（R-102） | 無 |
| **合計（基線）** | **114 PASS／4 FAIL／共 118 項** | **114 PASS／4 FAIL／共 118 項** | **狀態完全一致** |

- **修復本身零回歸**：兩庫 `test_results` 全表逐項比對，狀態完全一致；
  唯一實質差異是 R-85 的 FAIL 字串（修復庫多 `cleanup_audit_logs` 與
  `log_retention_exception_change` 兩個名字；其餘 R-91～R-100 的差異僅為時間戳）。
- **R-85（兩庫皆 FAIL，預期變更）**：修復庫實測清單為
  `anonymize_user,cleanup_audit_logs,guard_conversation_daily_limit,guard_message_limit,guard_post_daily_limit,guard_report_daily_limit,handle_new_user,log_retention_exception_change,mask_contact_on_write`（9 個）；
  對照庫為 7 個（少前述 2 個）。更新後預期字串見「待合併文件文字」。
- **R-52／R-82／R-102（兩庫皆 FAIL，平行線漂移，非本修復造成）**：三者皆因
  `new row violates row-level security policy for table "reviews"`（R-52：C5 評價被拒；
  R-82：寫入含聯絡方式的帖子／評價被拒；R-102：意外錯誤同訊息）。審查時三者皆 PASS，
  期間平行工作線改動了 reviews 相關行為（0003／0004 於 12-02 11:26／11:35 被改，
  含 B07 每日上限守衛改為 SECURITY DEFINER）。本修復未碰 reviews 或 0003／0004，
  亦未改共享文件；此三項屬跨線漂移，請協調員確認平行線是否已知／另案處理。
  同理，對照庫的 R-85 清單已有 B07 的 3 個 `guard_*_daily_limit`（審查時僅 5 個），
  亦為同一漂移所致。
- **06 S0-05～S0-08 NOT RUN（兩庫皆然，非 B04 回歸）**：06 測試檔依賴 0009
  （S0-L3）的三參數 `anonymize_user`，未含 0009 的庫在 S0-05 中斷；S0-04 在兩庫
  皆 PASS，但拒絕原因為「2 參數函數不存在」，非預期的 42501（與審查結論一致）。
  含 0009 的庫補跑結果見 §4.4。
- **04 並行測試 NOT RUN**：`04-concurrency.sh` 寫死共用的 `chasing_test` 庫，不在
  任務要求的回歸清單內，且執行會干擾平行工作線，故未跑。B04 的並行覆蓋已由
  `b04-concurrency.sh`（B04-PAR-01／02）取代。

### 4.4 06 S0 全套（0009 庫補跑）：9／9 PASS

執行環境：隔離庫 `chasing_test_fix_b04_s0`（0001–0009＋0011，明確清單，未用 glob；
0009 僅為測試而套用，未修改）。14 檔案在該庫亦 26／26 PASS（見 §4.1）。

| 編號 | 結果 |
| --- | --- |
| S0-00～S0-03、S0-05～S0-08 | PASS |
| S0-04 | PASS，且為真正的 `permission denied for function anonymize_user`（42501），非「函數不存在」假象——審查員以 0009 庫補跑的結論已由本輪重現 |

## 5. 剩餘風險／阻斷項

- **R-85 待批准（更新後為 9 個）**：SECURITY DEFINER 核准清單須由協調員更新為
  `anonymize_user,cleanup_audit_logs,guard_conversation_daily_limit,guard_message_limit,guard_post_daily_limit,guard_report_daily_limit,handle_new_user,log_retention_exception_change,mask_contact_on_write`。
  其中 3 個 `guard_*_daily_limit` 來自 B07 平行線（0003／0004），2 個來自 B04
  （`cleanup_audit_logs` 為第一層已批准方向、`log_retention_exception_change` 為本輪
  新增，理由見 §2.3）。在批准前，R-85 維持 FAIL。更新文字見下。
- **R-52／R-82／R-102 待確認**：三者為平行線漂移（reviews RLS），與本修復無關，
  但基線數字由審查時的 117／118 降為 114／118；請協調員確認平行線是否已知／另案處理，
  否則合併時的基線敘述須以對照庫為準（114／118，差異皆為已知漂移）。
- **06 待 0009 套用後重跑**：未含 0009 的庫 S0-05～S0-08 為 NOT RUN（兩庫皆然）；
  含 0009 的庫已 9／9 PASS（§4.4），正式合併後仍須在最終 migration 清單下重跑一次。
- **例外機制依賴管理員每月覆核**（與第一層結論相同）：覆核逾期例外會被自動清理
  （符合「不得靜默續留」），上限改為建立日＋365 天後，管理員須在到期前決定續留或刪除；
  緩解為手冊要求每月先查即將到期覆核的例外（30 天內到期者列出），再執行清理。
- **清理期間的例外寫入會阻塞**：SHARE 鎖使清理期間的例外寫入等待至清理提交（通常數秒，
  大表清理可能更久）；管理員不應長時間掛起未提交的例外編輯交易，否則清理會等它。
  若寫入方在清理提交後恢復執行、對應日誌已被刪，寫入因外鍵明確報錯——管理員須知
  該報錯代表「日誌已刪、例外來不及」，非系統錯誤（手冊已寫明，見下）。
- **`updated_by`／稽核 `actor_id` 在無 JWT 時為 NULL**：經 Dashboard SQL Editor 直接
  操作時，`auth.uid()` 為 NULL，`updated_by` 與稽核列的 `actor_id` 皆為 NULL（屬實記錄，
  非缺失）。如需追溯直接 SQL 操作者，須以其他管道（例如 SQL Editor 操作紀錄）對照。
- **遠端未套用**：正式遠端 migration 仍須使用者另行批准；本輪未做任何遠端寫入、
  未索取或使用資料庫密碼。遠端套用前須注意 0011 已改（新 SHA 見 §1），REMOTE_APPLY.md
  的 0011 說明須隨本次修復更新（例如新增的 definer 函數與觸發器）。

## 6. REMOTE TEST REQUIRED（須真實 Supabase 才能驗證，本機 stub 無法覆蓋）

- 遠端套用修復版 0011 後核對物件：`retention_exceptions` 新增 `updated_at`／`updated_by`
  與 CHECK 約束 `retention_exceptions_review_within_365d`；3 個新觸發器
  （`trg_retention_exceptions_maintain_updated`、`trg_retention_exceptions_guard_renewal`、
  `trg_retention_exceptions_audit_change`）與 4 個函數
  （`maintain_retention_exception_updated`、`guard_retention_exception_renewal`、
  `log_retention_exception_change`（SECURITY DEFINER）、`cleanup_audit_logs` 含 LOCK TABLE）。
- 以管理員真實 JWT 經 Data API 新增／續留／解除例外，核對 `audit_log` 有對應
  `retention_exception_*` 紀錄且 `updated_by` 為該管理員（本機以 `app.current_user`
  stub 驗證，B04-25）。
- 以管理員真實 JWT 在清理執行期間嘗試新增例外：應阻塞至清理提交（或明確報錯），
  絕無靜默刪除（本機以雙會話驗證，B04-PAR-01／02；遠端 Edge Function 觸發路徑
  仍待 A02 上線後演練）。

## 待合併文件文字（本輪未直接改共享文件，以下文字供協調員／下一輪合併）

### 1. 管理員手動清理手冊（方案 B）補充——接續 b04-results.md「待合併文件文字」第 1 節

> **覆核日期上限與續留規則（F-RV-01，協調員定案，2026-12-02）**
>
> - 覆核日期最長不得超過例外建立日起 365 天（資料庫 CHECK 約束強制，超過者寫入
>   即被拒絕）。到期前須管理員覆核續留或刪除；續留須重新登記理由並設新的覆核日期，
>   每次續留亦不超過建立日＋365 天（續留時理由不得為空，否則寫入被拒）。
> - 續留：`update public.retention_exceptions set reason = '<重新登記的理由>', review_due_at = '<新覆核日期>' where log_id = '<audit_log id>';`（須在原覆核日前決定；新覆核日期仍不得超過例外建立日＋365 天，超過一年者無法再續留，該日誌將於下次清理時刪除）。
> - 例外變更留痕：每次新增／續留／解除皆自動寫入 `audit_log`
>   （`retention_exception_created／_updated／_released`，`target_type='retention_exception'`），
>   並更新例外列的 `updated_at`／`updated_by`；管理員可以
>   `select * from public.audit_log where action like 'retention_exception\_%' order by created_at desc;`
>   追溯例外變更歷史。稽核列內容最小化（只有例外列 id 與行為人，不含原始日誌 UUID
>   與理由文字）；父日誌被清理刪除時，例外列隨之級聯消失，不另寫解除紀錄。
>
> **清理期間補例外（F-RV-03）**
>
> - 清理執行期間新增／修改／解除例外會阻塞至清理提交（清理函數開頭鎖例外表）。
>   若對應日誌已被清理刪除，寫入會因外鍵明確報錯（非靜默），代表「日誌已刪、例外來不及」；
>   若日誌仍在（例外保留者），寫入成功。請勿在清理執行期間長時間掛起未提交的例外編輯。
>
> **dry-run 日期範圍為空（F-RV-05 手冊註明）**
>
> - dry-run 回傳中，將刪筆數為 0 的動作列，其最早／最晚建立日期（`oldest_created_at`／
>   `newest_created_at`）為空屬正常（該動作無待刪列可供計算範圍），不是資料缺失。
>   核對時只看將刪筆數與例外保留筆數即可。

### 2. DECISIONS.md —— S0-L6 實作狀態補充（接續 b04-results.md 第 2 節）

> - 覆核上限（2026-12-02 協調員定案，migration 0011 修復版）：例外覆核日期最長不得
>   超過例外建立日起 365 天（CHECK 約束 `retention_exceptions_review_within_365d` 強制）；
>   續留須重新登記理由並設新覆核日期，每次續留亦不超過建立日＋365 天
>   （觸發器 `guard_retention_exception_renewal` 強制延長時理由在案）。
> - 例外變更留痕（同上）：`retention_exceptions` 新增 `updated_at`／`updated_by`
>   （觸發器維護），新增／續留／解除皆寫入 `audit_log`
>   （`retention_exception_created／_updated／_released`，內容最小化，不含原始日誌
>   UUID 與理由文字）；父日誌被清理刪除時例外列級聯消失，不另寫解除紀錄。
> - 並行安全（同上）：清理函數開頭鎖 `retention_exceptions`（SHARE MODE），清理期間
>   的例外寫入阻塞至清理提交；DELETE 執行期間提交的例外不再被靜默刪除（雙會話測試
>   B04-PAR-01／02 驗證）。
> - 本機測試 26／26 PASS（dbtest/14-b04-tests.sql，B04-01～B04-26）＋並行 2／2 PASS
>   （dbtest/stage-b/b04-concurrency.sh）；基線與對照庫一致，僅 R-85 須更新核准清單
>   （見 TEST_PLAN.md 一節）；遠端套用與遠端驗收待辦（見 fix-b04-results.md
>   REMOTE TEST REQUIRED）。

### 3. TEST_PLAN.md —— 新增測試編號與 R-85 更新提案（取代 b04-results.md 第 3 節的提案）

> - 新增 B04-19～B04-26（F-RV-01／F-RV-02 修復，本機通過 8／8，2026-12-02，
>   見 dbtest/14-b04-tests.sql 與 dbtest/stage-b/fix-b04-results.md）：
>   B04-19 覆核日期上限 INSERT（剛好 365 天可寫、366 天與 365 天＋1 秒拒絕）、
>   B04-20 覆核日期上限 UPDATE、B04-21 續留成功＋留痕、B04-22 續留無理由被拒、
>   B04-23 例外變更留痕（新增／續留／解除皆寫 audit_log，內容最小化）、
>   B04-24 級聯刪除不偽造解除紀錄、B04-25 管理員經 Data API 路徑留痕（含正確行為人）、
>   B04-26 普通使用者寫例外被 RLS 拒絕且無稽核列。
> - 新增 B04-PAR-01／B04-PAR-02（F-RV-03 並行修復，雙會話，本機通過 2／2，
>   見 dbtest/stage-b/b04-concurrency.sh）：PAR-01 摘要期間補例外被攔截、
>   PAR-02 DELETE 期間補例外被攔截（皆為結果 X：清理成功、例外寫入明確報錯、無靜默刪除）。
> - R-85 更新提案（待批准，取代 b04-results.md 的 5 個版本）：SECURITY DEFINER 核准清單
>   由 4 個改為 **9 個**，新增 `cleanup_audit_logs`（S0-L6 清理函數，SECURITY DEFINER
>   為設計必需）、`log_retention_exception_change`（S0-L6 例外變更稽核觸發器函數，
>   SECURITY DEFINER 為設計必需，理由見 fix-b04-results.md §2.3）、
>   `guard_conversation_daily_limit`／`guard_post_daily_limit`／`guard_report_daily_limit`
>   （B07 每日上限守衛，平行線於 0003／0004 改為 SECURITY DEFINER，非 B04 引入）。
>   更新後預期字串為
>   `'anonymize_user,cleanup_audit_logs,guard_conversation_daily_limit,guard_message_limit,guard_post_daily_limit,guard_report_daily_limit,handle_new_user,log_retention_exception_change,mask_contact_on_write'`。
>   在批准前，R-85 維持 FAIL（修復庫實測與該字串逐字一致）。
> - 基線備註：R-52／R-82／R-102 在修復庫與對照庫皆 FAIL（reviews RLS，平行線漂移，
>   與 B04 無關，見 fix-b04-results.md §4.3）；06 S0-05～S0-08 在未含 0009 的庫上為
>   NOT RUN，含 0009 的庫已 9／9 PASS（S0-04 為真正的 42501 拒絕）。

### 4. ROLLBACK.md —— migration 0011 反向刪除（取代 b04-results.md 第 4 節的提案）

> - 0011（修復版）的反向操作（另立新 migration，不可直接修改已套用的 0011 檔）：
> ```sql
> drop trigger if exists trg_retention_exceptions_audit_change on public.retention_exceptions;
> drop trigger if exists trg_retention_exceptions_guard_renewal on public.retention_exceptions;
> drop trigger if exists trg_retention_exceptions_maintain_updated on public.retention_exceptions;
> drop trigger if exists trg_retention_exceptions_warn_incomplete on public.retention_exceptions;
> drop function if exists public.log_retention_exception_change();
> drop function if exists public.guard_retention_exception_renewal();
> drop function if exists public.maintain_retention_exception_updated();
> drop function if exists public.cleanup_audit_logs(boolean, integer, timestamptz);
> drop function if exists public.warn_incomplete_retention_exception();
> drop function if exists public.has_valid_retention_exception(uuid, timestamptz);
> drop table if exists public.retention_cleanup_runs;
> drop table if exists public.retention_exceptions;
> drop index if exists public.idx_audit_log_created_at;
> ```
> - 注意：回滾會刪除全部例外保留記錄（含 `updated_at`／`updated_by`）與清理執行紀錄
>   及例外變更稽核列的對照基礎（回滾前須先備份，見 ROLLBACK.md 備份策略）；回滾後
>   S0-L6 回到未實作狀態，B04-01～B04-26 與 B04-PAR-01／02 回到未通過狀態，須在
>   TEST_PLAN.md 標記；已執行的清理無法以回滾恢復被刪日誌（須以 pg_dump 備份還原）。
