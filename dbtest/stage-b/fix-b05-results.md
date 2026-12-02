# B05 第三波修復成果文件 — F-RV-01／F-RV-02／F-RV-03

> 任務：V02-SEC-06 階段 B 第三波（修復 Agent，與第一層修復者及第二層審查者皆為不同 Agent）。
> 審查報告：`dbtest/stage-b/review-b05.md`（結論：不通過，僅 1 項 P1 阻擋 F-RV-01）。
> 分支 `v0.2-accounts-sync`，遠端 HEAD 已核對：`06f76b390db4a0b0006414948bf7c64fc7e201d0`
> （`git ls-remote`，與任務起點一致）；main `c8bc2b1`，未碰 main、未合併、未 force push。
> 完成日期：2026-12-02。測試環境：本機 PostgreSQL 17.12，
> 隔離庫 `chasing_test_fix_b05`（port 5433，socket /tmp，與共用 `chasing_test` 分離）；
> 另建 `chasing_test_fix_b05_base`（0001–0008，計數基線）、
> `chasing_test_fix_b05_s0`（0001–0009＋0012，06 S0 三參數套件）、
> `chasing_test_fix_b05_ctrl`（0001–0008、不含 0012，對照實驗）。
> 建庫腳本 `dbtest/stage-b/fix-b05-build.sh`，完整日誌
> `dbtest/stage-b/fix-b05-final.log`（exit=0）。

## 1. 改了哪些檔案

| 檔案 | 說明 | git hash-object SHA |
| --- | --- | --- |
| `supabase/migrations/20261202000012_favorite_snapshots.sql`（修改） | F-RV-01 守衛改按欄位粒度、F-RV-02 回填計數（見 §2） | `51c15884792c0540dff7fe0664f9e126906cf7cb` |
| `dbtest/15-b05-tests.sql`（修改） | 新增 B05-15～B05-19（見 §4） | `d78864d5ab518b1b6d53850d1069f183206e20c6` |
| `dbtest/stage-b/fix-b05-build.sh`（新增） | 本輪建庫＋回歸腳本（自寫，不跑 `rebuild-pg17.sh`） | —（工作腳本） |
| `dbtest/stage-b/fix-b05-final.log`（新增） | 本輪完整執行日誌 | —（證據） |
| `dbtest/stage-b/fix-b05-results.md`（新增） | 本文件 | — |

- 只改上述缺陷相關部分：守衛邏輯、回填計數、計數文字（見 §2.3）。
  未碰 0008–0011、未改任何共享文件（DECISIONS.md／TEST_PLAN.md／TODO_LIST.md／
  CHANGELOG.md／HANDOFF.md／ROLLBACK.md／ARCHITECTURE.md／PRODUCT.md／REMOTE_APPLY.md／
  STAGE-B-PREP.md／b05-results.md）。需合併的文字見 §7。
- 未新增 SECURITY DEFINER 函數（新增函數 0 個；既有 `backfill_favorite_snapshots`
  仍為唯一新增的 SECURITY DEFINER 函數）。

## 2. 修復設計

### 2.1 F-RV-01（P1）：守衛改「按欄位粒度、首次為準」

**根因（與審查報告一致）**：舊版 `protect_favorite_snapshot()` 的 (b) 分支以
「本句 UPDATE 的 OLD 列 `snapshot_title` 是否為 NULL」判斷是否為回填路徑。
第 1 句寫入 title 後，OLD 列即被視為「已建立快照」，後續語句全部被擋；
回填又只處理 title 為 NULL 的列，資料列永久卡在不完整快照。

**修復（審查員建議方案 b）**：(b) 分支改為按欄位粒度判斷——service_role 寫入時，
9 個快照內容欄位（title／star／starts_at／date_text／location／city／address／
source_url／tags）只有舊值為 NULL 者可填補新值，已有非 NULL 值的欄位不得覆蓋；
整句 UPDATE 含任一違規欄位即整句拒絕、原值不變。`snapshot_status` 仍隨時可改
（同步流程路徑）。使用者寫入快照欄位仍由 (a) 分支一律拒絕（未動）。

**`snapshot_taken_at` 的例外——設計決定（須重審者裁決，見 §2.2）**：
`taken_at` 不受「只填 NULL 欄」限制，service_role 可寫。理由：
(1) 它是 NOT NULL 欄位（default `now()`），舊值永不為 NULL，「只填 NULL 欄」
對它無從適用；若凍結它，回填函數（須把它改寫為 `created_at`，B05-07 斷言）
與分句填補皆會被擋——字面套用方案 b 會直接破壞回填；
(2) 它是後端 bookkeeping 時間戳，非使用者可見的歷史內容（標題／時間／場館），
9 個內容欄位的不變性不受影響；
(3) service_role 是受信的同步後端（已可改 status、可填寫快照、可刪列），
`taken_at` 單獨可寫不新增實質越權面。
使用者寫入 `taken_at` 仍由 (a) 分支全數拒絕（B05-19 驗證 11／11）。

### 2.2 RV-02 `taken_at` 期望無法同時滿足——不可能性的說明

審查員探針 RV-02 要求「service_role 改已有快照列的 10 個內容欄位（含
`taken_at`）全部被拒」，RV-03 要求「分 10 句逐欄寫入未快照列全部成功（含
`taken_at`）」。經核查，**兩者以無狀態的列級守衛無法同時滿足**：
在 `taken_at` 寫入語句執行當下，兩列的狀態無從區分——舊值皆為 INSERT 時的
`now()`（NOT NULL default），且其餘 9 個內容欄位皆已為非 NULL
（RV-03 此時已寫完前 9 句）。任何只看 OLD／NEW 列的謂詞都無法區分
「已建立快照列的 `taken_at` 覆寫」與「分句填補中的 `taken_at` 寫入」。
本輪的取捨：優先滿足 RV-03（任務明文要求「分多句逐欄寫入未快照列須全部成功」）
與回填（B05-07），`taken_at` 採 §2.1 的例外；RV-02 的 9 個內容欄位仍全部被拒，
僅 `taken_at` 一欄改為 service_role 可寫（B05-16 將此行為寫成斷言，含還原原值）。
若重審者堅持 RV-02 的 `taken_at` 亦須凍結，則須另立「快照已封存」標記
（審查報告提及的另一方案）或接受 RV-03 的 `taken_at` 句失敗——兩者皆超出
本次「方案 b」的修復範圍，請協調員裁決。

### 2.3 F-RV-02（P3）：回填 filled 只計 title 成功寫入者

回填 found 分支內，`title` 缺失／空白（無 `title` 鍵、空字串、全空白）者視為
單列解析失敗：不寫入、不計 `filled`、不改 status，計入 `errors` 並列入
`error_event_ids`；該列保持 `snapshot_title` 為 NULL，下次重跑可再試。
選擇：計入 `errors`（審查員建議），不記為 `removed`——該活動確實存在於
`events.json`，只是缺少建立快照所必需的 title；記為 `removed` 會誤導為
「活動已下架」。修復後重跑 `filled` 可歸零（B05-18 驗證重跑 filled=0、
errors=4）。

### 2.4 F-RV-03（P3）：物件計數文字更正（以本輪實測為準）

本輪實測（口徑：public schema；函數 `pg_proc`、觸發器 `pg_trigger` 非內部且屬
public 表、索引 `pg_indexes`、政策 `pg_policies`；基線庫 0001–0008 vs 修復庫
0001–0008＋0012，名稱 diff 逐項歸因）：

| 物件 | 基線（0001–0008） | ＋0012 後 | 增量 | 歸因 |
| --- | --- | --- | --- | --- |
| public 函數 | 19 | 22 | **＋3** | `backfill_favorite_snapshots`、`protect_favorite_snapshot`、`force_favorite_snapshot_defaults` |
| SECURITY DEFINER 函數 | 7 | 8 | ＋1 | `backfill_favorite_snapshots` |
| 觸發器（public 表，非內部） | 39 | 41 | **＋2** | `trg_user_favorites_protect_snapshot`、`trg_user_favorites_force_snapshot_defaults` |
| 索引（public） | 34 | 36（原始值） | ＋2 原始值，**0012 佔 ＋1** | `idx_user_favorites_snapshot_status`（0012）；另 ＋1 為 `test_results_pkey`（02a 測試表的主鍵，量測時序差異，非 0012） |
| RLS 政策（public） | 28 | 28 | 0 | 無新增政策 |
| `user_favorites` 觸發器 | 3 | 5 | ＋2 | 同上兩個快照觸發器 |

- 絕對數與審查報告（函數 15→18、觸發器 35→37、索引 35→36）不同，
  是因平行工作線此後新增了物件（本輪基線已含 `guard_*_daily_limit` 等
  3 個 SECURITY DEFINER 函數）；**增量一致**（函數＋3、觸發器＋2、索引＋1、
  政策＋0），名稱 diff 證明 0012 無多餘物件。
- b05-results.md §5.3／§8.5 的「函數 11→12、觸發器 17→19、索引 18→19」
  確為錯誤（函數漏計兩個觸發器函數；絕對數口徑已過時），**以本節為準**。
  migration 0012 檔內經 grep 核對無物件計數文字，無可更正處；
  b05-results.md 為第一層成果文件，本輪未直接改，正確計數寫於此處供協調員合併
  （見 §7；合併時請用增量表述，絕對數會隨平行工作線繼續漂移）。
- R-85 的 SECURITY DEFINER 枚舉現為 8 個函數（見 §5.3），08 測試檔的斷言
  更新屬協調員範圍，本輪未碰 08 檔。

### 2.5 F-RV-04（P3，已揭露）：確認揭露文字完整，無程式修復

Migration 0012 檔頭註解仍完整保留：「韓／日活動皆為 UTC+9，Asia/Seoul 換算數值一致；
UTC+9 以外場館的純時間換算可能差時區，顯示時以 `snapshot_date_text` 原文為準，
日後同步流程可按場館時區精修。」（第 50–52 行，grep 核對。）本輪未改時區規則。

## 3. 回填部分快照列的範圍決定（記錄）

F-RV-01 修復後，部分快照列（title 已寫、其餘 NULL）可由 service_role UPDATE
分句補完（B05-17 證明）；回填函數仍只處理 `snapshot_title IS NULL` 的列，
不主動補完部分列——維持 0012 原契約與 B05-07／B05-08 語義，不擴大範圍。
舊版守衛已造成的卡住列（若有）以 UPDATE 補完，不需刪除重建。

## 4. 新增測試（15-b05-tests.sql，B05-15～B05-19）

| 編號 | 內容 | 對應探針 |
| --- | --- | --- |
| B05-15 | service_role 分 10 句逐欄寫入未快照列 `(A, rv-nosnap)`，10 句全部成功，10 個欄位值皆正確，狀態 active | RV-03 |
| B05-16 | service_role 改已有快照列 `(A, ive-aaa-1205)` 的 9 個內容欄位全部被拒；`snapshot_status` 可改（changed→active 還原）；`snapshot_taken_at` 由 service_role 可寫（§2.2 設計決定，寫入後還原原值） | RV-02（除 `taken_at` 一欄，見 §2.2） |
| B05-17 | (a) RV-03-wedge 重現：已寫完的 rv-nosnap 列再跑回填，filled=0、不動它；(b) 模擬舊卡住列 `(A, b05-partial)`（僅 title）可由 service_role 分句補完其餘 8 欄＋taken_at；(c) 混合寫入（可填＋已填同句）整句被拒且原值不變；(d) 補完後覆蓋仍被拒 | RV-03-wedge |
| B05-18 | 混合陣列回填：filled=2（rv-time24＋rv-ok）／removed=動態預期（2）／errors=4（異常 tags／非法日期／無 title／空 title，皆列入 `error_event_ids`）；無 title／空 title 列未寫入（title 仍 NULL、star／location 仍 NULL、狀態未改）；time 24:00 存為次日 00:00 KST；重跑 filled=0、errors=4 | RV-07b |
| B05-19 | 使用者逐欄 UPDATE 全部 11 個快照欄位，11／11 被拒，錯誤訊息無結構資訊，值不變 | RV-01 |

## 5. 測試結果

測試環境：本機 PostgreSQL 17.12，隔離庫 `chasing_test_fix_b05`
（migration 明確清單 0001–0008＋0012，未用 glob；兩階段建庫：先 0001–0008 →
插入 0012 前已存在的 2 列收藏 → 再套用 0012）。
寫死庫名的檔案以 sed 副本執行（`/tmp/fix-b05-dbtest/`，只改庫名）。

### 5.1 0012 在非空表上的套用驗證

- 0012 套用前已存在的 2 列收藏：套用後 `snapshot_taken_at` 非空 2／2、
  `snapshot_status` 為 `active` 2／2、`snapshot_title` 為 NULL 2／2。符合預期。

### 5.2 新測試：B05-01～B05-19＋B05-S0，20／20 PASS，0 FAIL

| 編號 | 結果 |
| --- | --- |
| B05-01～B05-14 | 全部 PASS（與第一層／審查者一致；B05-07 filled=4／removed=2／errors=0、B05-08 重跑 filled=0 皆維持） |
| B05-15（RV-03） | PASS：分 10 句寫入全部成功 |
| B05-16（RV-02） | PASS：9 個內容欄位全部被拒；status 可改；`taken_at` service_role 可寫（§2.2） |
| B05-17（RV-03-wedge） | PASS：wedge 列回填不動；模擬卡住列可分句補完；混合寫入整句被拒；補完後覆蓋仍被拒 |
| B05-18（RV-07b） | PASS：filled=2／removed=2／errors=4；無 title／空 title 列未寫入；重跑 filled=0 |
| B05-19（RV-01） | PASS：使用者逐欄改 11 欄全部被拒 |
| B05-S0 | PASS（0008 一參數版 `anonymize_user` 硬刪帶快照收藏，狀態 `ready_for_auth_deletion`，收藏殘留 0 列，profiles 已刪） |

- 同一套件在 `chasing_test_fix_b05_s0`（0001–0009＋0012）亦為 **20／20 PASS**。

### 5.3 回歸套件（主庫 `chasing_test_fix_b05`）

| 套件 | 第一層／審查者實測 | 本輪實測 | 說明 |
| --- | --- | --- | --- |
| RLS 03＋03c（R-01～R-55） | 54／54 | **53 PASS／1 FAIL（R-52）** | 見 §5.4，非本輪造成 |
| 授權 05（G-01～G-09） | 9／9 | **9 PASS／0 FAIL** | 無回歸 |
| S2 07（R-56～R-70） | 15／15 | **15 PASS／0 FAIL** | 無回歸 |
| 第 6 輪 08（R-71～R-85） | 14／15（僅 R-85） | **13 PASS／2 FAIL（R-82、R-85）** | R-82 見 §5.4；R-85 為預期枚舉差異 |
| 第 6 輪 08（G-10～G-14） | 5／5 | **5 PASS／0 FAIL** | 無回歸 |
| 第 6 輪第二輪 09（R-86～R-90） | 5／5 | **5 PASS／0 FAIL** | 無回歸 |
| 第 6 輪第二輪 09（G-15～G-16） | 2／2 | **2 PASS／0 FAIL** | 無回歸 |
| 第 6 輪第三輪 10（R-91～R-102） | 12／12 | **11 PASS／1 FAIL（R-102）** | 見 §5.4，非本輪造成 |
| 並行上限 04（C3） | 通過 | **通過**（會話1 exit=0、會話2 exit=1「每人每會話最多 10 條訊息」，測試後 10 條） | 無回歸 |
| S0 06（S0-00～S0-08） | 審查者補跑 9／9 | **9 PASS／0 FAIL**（s0 庫，0009 三參數版） | 無回歸 |

- 主庫 `test_results` 全表：131 PASS／4 FAIL（R-52、R-82、R-85、R-102）。
- **R-85 FAIL（預期，非缺陷）**：08 的 R-85 斷言 SECURITY DEFINER 函數枚舉。
  本輪實測清單為 8 個函數：`anonymize_user,backfill_favorite_snapshots,guard_conversation_daily_limit,guard_message_limit,guard_post_daily_limit,guard_report_daily_limit,handle_new_user,mask_contact_on_write`。
  相對審查時的 5 個，多出 `guard_*_daily_limit` ×3（平行工作線新增），0012 本身
  只貢獻 `backfill_favorite_snapshots`（§2.4：secdef 7→8）。枚舉更新屬協調員範圍。

### 5.4 R-52／R-82／R-102 FAIL——既有漂移，非本輪造成（附對照實驗）

- **現象**：三項皆為 `insert into public.reviews` 被 RLS 拒絕
  （`new row violates row-level security policy for table "reviews"`）。
- **根因**：0004 的 reviews INSERT 政策現要求對話 `status='closed'` **且**
  `was_accepted`（F-09 收緊）；而 C5（declined→closed，從未被接受）與
  0032（C 對 P5 的對話，關閉前從未被接受）的 `was_accepted` 皆為 false，
  故評價寫入被拒。但 03／08／10 測試檔仍按舊的寬鬆政策寫期望
  （R-52 註解明言「現行政策允許，屬已知寬鬆（S5）」；R-82 預期 B 可評價已關閉的 C5；
  R-102 預期 C 可評價已關閉的 0032）。即 migration 0004 與測試檔之間的既有不一致，
  與 0012 無關——0012 只動 `user_favorites`（守衛＋回填），不觸及 reviews／conversations，
  本輪新增測試亦只寫 `user_favorites`。
- **對照實驗**：另建控制庫 `chasing_test_fix_b05_ctrl`（0001–0008，**不套用 0012**，
  亦不跑 15 號檔），依相同順序跑 03／03c／05／07／08／09／10——
  **R-52、R-82、R-102 以完全相同的錯誤訊息失敗**（RLS 53／54、08 R 13／15、
  10 R 11／12，與主庫一致）。證實三項失敗在無 0012 時已存在。
- **處置**：超出本次修復範圍（任務明文：只修 F-RV-01～F-RV-04，不改其他任務檔案，
  尤其不碰 0008–0011；0004／03／08／10 皆不在範圍內）。請協調員裁決：
  更新測試期望以符合 F-09 收緊後的政策，或另立任務處理。R-101 的對照組
  （service_role 寫入，不受 RLS 限制）仍通過，進一步證實是政策而非資料問題。

## 6. REMOTE TEST REQUIRED（須真實 Supabase 才能驗證，本輪 NOT RUN，絕不冒充 PASS）

- T-V02-06 完整驗收、抓取流程更新 `snapshot_status` 端到端、A03 多設備同步端到端、
  真實 JWT／Data API 行為、遠端 migration 套用本身（與第一層成果文件 §7 相同，
  本輪未執行任何遠端寫入，未索取或使用資料庫密碼）。

## 7. 待合併文件文字（本輪未直接改共享文件，以下文字供協調員合併）

### 7.1 DECISIONS.md — F-17 實作狀態（取代第一層 §8.2 的對應段落）

> 實作狀態：階段 B 已實作並通過本機驗證（2026-12-02，B05，第三波修復後）：
> migration `20261202000012_favorite_snapshots.sql` 新增 11 個 `snapshot_*` 欄位、
> CHECK 約束（四種狀態）、`snapshot_status` 索引、快照不可變守衛（D014 風格明確拒絕：
> 使用者不得改寫任何快照欄位；service_role 的 `snapshot_status` 隨時可改，
> 9 個內容欄位按「欄位粒度、首次為準」——只有舊值為 NULL 者可填補，已有值者不得覆蓋，
> 單句與分句寫入皆適用；`snapshot_taken_at` 例外由 service_role 可寫，理由見
> fix-b05-results.md §2.1／§2.2）、INSERT 正規化、回填函數
> `backfill_favorite_snapshots(jsonb)`（只授權 service_role；title 缺失／空白者計入
> errors、不計 filled、不寫入）。本機測試 20／20 PASS（`dbtest/15-b05-tests.sql`，
> B05-01～B05-19＋B05-S0）；回歸：授權 9／9、S2 15／15、第 6 輪第二輪 5／5＋2／2、
> 並行通過、S0 06 在 0009＋0012 下 9／9；RLS 53／54、第 6 輪 13／15、第三輪 11／12，
> 其餘 3 項 FAIL（R-52／R-82／R-102）為 0004 F-09 政策收緊與測試檔期望之間的既有漂移，
> 與 0012 無關（對照實驗證實），R-85 為預期的 SECURITY DEFINER 枚舉差異。
> 遠端套用＋T-V02-06 完整驗收待遠端套用及 A03 實作後執行。

### 7.2 ROLLBACK.md／REMOTE_APPLY.md §6 物件計數（取代「函數 11→12、觸發器 17→19、索引 18→19」）

> 0012 的物件增量（以本輪實測為準，口徑見 fix-b05-results.md §2.4）：
> 函數 **＋3**（`backfill_favorite_snapshots`、`protect_favorite_snapshot`、
> `force_favorite_snapshot_defaults`）、觸發器 **＋2**、索引 **＋1**
> （`idx_user_favorites_snapshot_status`）、RLS 政策 **＋0**；
> SECURITY DEFINER 函數 ＋1（`backfill_favorite_snapshots`）。
> 請勿再沿用絕對數 11／17／18（口徑已過時）；絕對數隨平行工作線新增物件而漂移，
> 合併時請以增量表述為準。

### 7.3 TEST_PLAN.md — 新增測試編號（B05 第三波）

> | B05-15～B05-19 | F-RV-01 分句寫入／覆蓋拒絕／部分快照補完、F-RV-02 回填計數 | 本機（`dbtest/15-b05-tests.sql`） | 5／5 PASS（2026-12-02，PG 17.12，隔離庫 `chasing_test_fix_b05`；s0 庫亦 20／20） |
> | R-52／R-82／R-102 | reviews 寫入（0004 F-09 政策 vs 測試期望漂移） | 本機回歸 | FAIL（既有漂移，與 0012 無關，對照庫無 0012 亦同樣失敗；待協調員裁決） |
> | R-85 | SECURITY DEFINER 函數枚舉（08） | 本機回歸 | FAIL（預期）：枚舉現為 8 個函數（新增 `backfill_favorite_snapshots` 及平行工作線的 `guard_*_daily_limit` ×3），由協調員更新 08 測試檔 |

## 8. 剩餘風險／未處理

1. **RV-02 `taken_at` 取捨待重審裁決**（見 §2.2）：若重審者堅持 service_role 亦不得改
   已建立快照列的 `taken_at`，須另立「快照已封存」標記或接受 RV-03 的 `taken_at` 句失敗，
   兩者皆超出本次修復範圍。
2. **R-52／R-82／R-102 既有漂移**（見 §5.4）：0004 的 F-09 收緊與 03／08／10 測試期望
   不一致，待協調員裁決，不屬本輪範圍。
3. **R-85 枚舉待協調員更新**（見 §5.3）：08 測試檔的 SECURITY DEFINER 函數枚舉須更新為 8 個函數。
4. **回填須在遠端套用後手動觸發一次**（與第一層 §6 第 3 項相同）：0012 套用後，
   既有收藏列的快照為 NULL，須由同步流程（A03）以當時 `events.json` 呼叫一次
   `backfill_favorite_snapshots`；未回填前前端須把 `snapshot_title` 為 NULL 的列視為
   「快照尚未建立」。部分快照列（title 已寫、其餘 NULL）回填不處理，以 service_role
   UPDATE 補完（見 §3）。
5. **UTC+9 以外場館的純時間換算可能差 1 小時**（F-RV-04，已揭露，見 §2.5）：
   顯示以 `snapshot_date_text` 原文為準可緩解；日後同步流程可按場館時區精修。
6. **平行工作線競態**：本輪執行期間工作區仍有多條平行工作線；本輪未碰 0009–0011
   及其他任務檔案，0012 與 0009–0011 之間無依賴，合併順序不影響 0012。
