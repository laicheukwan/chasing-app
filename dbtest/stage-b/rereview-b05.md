# B05 第四波重審報告 — F-RV-01／F-RV-02／F-RV-03 修復重審

> 重審者：第四波重審 Agent（與第一層修復者、第二層審查者、第三波修復者皆為不同 Agent，未參與前面任何一輪 B05 工作）。
> 重審對象：原審查報告 `dbtest/stage-b/review-b05.md`、第三波修復成果 `dbtest/stage-b/fix-b05-results.md`、
> 改動檔案 `supabase/migrations/20261202000012_favorite_snapshots.sql`、`dbtest/15-b05-tests.sql`。
> 重審日期：2026-12-02。重審結論：**通過——F-RV-01／F-RV-02／F-RV-03 全部結案，建議驗收通過**（見 §7）。
> 殘留者皆為修復範圍外既有問題（R-52／R-82／R-102 漂移、R-85 枚舉待更新、F-RV-04 已揭露限制），不阻擋 B05。

## 0. 重審方式與環境

- 重審者親手重建隔離庫，不跑修復者的建庫腳本、不跑 `dbtest/rebuild-pg17.sh`、不動共用庫 `chasing_test`、不改任何實作檔案與共享文件。
- 測試叢集：`/var/lib/postgresql/testdata`，PostgreSQL **17.12**，port 5433，socket /tmp。
- 自寫建庫腳本 `/tmp/rerev-b05-build.sh`（完整日誌 `/tmp/rerev-b05-build.log`，exit=0）、
  自寫探針 `/tmp/rerev-b05-probes.sql`（結果寫入主庫 scratch 表 `public.rerev_b05_probes`，不動 `test_results`）。
- 隔離庫（重審者自建）：
  - `chasing_test_rerev_b05`（主庫）：0001–0008 → 插入 0012 前已存在的 2 列收藏 → 0012 → 00b／02a／02b／03b；
    跑 15-b05＋基線回歸（03／03c／05／07／08／09／10）＋並行 04＋針對性 B05-S0（一參數版）＋自寫探針 RR-00～RR-12。
  - `chasing_test_rerev_b05_base`：僅 0001–0008（F-RV-03 物件計數基線）。
  - `chasing_test_rerev_b05_s0`：0001–0009＋0012（06 S0 三參數套件＋15-b05＋B05-S0 三參數版）。
  - `chasing_test_rerev_b05_full`：0001–0012 全清單（明確逐檔列出，含 0009–0011；15-b05＋基線回歸全套）。
  - `chasing_test_rerev_b05_ctrl`：0001–0008、不含 0012；初版只跑 03／03c／08／10（見 §5.4 說明），
    已重建第二版以與主庫完全相同的套件順序（03／03c／05／07／08／09／10）重跑（腳本 `/tmp/rerev-b05-ctrl2.sh`，日誌 `/tmp/rerev-b05-ctrl2.log`）。
- migration 皆以明確清單逐檔套用，未用 glob。
- 寫死庫名的檔案以 sed 副本執行（`/tmp/rerev-b05-dbtest/`）；diff 核對：每檔差異行數恰為 `2 × 含庫名行數`
  （00-setup 4、02b 6、05 4、08 14、09 18、10 6、04 2、06 12），只差庫名。
- 未執行：正式遠端 migration、遠端資料庫寫入、密碼索取／使用、main 修改、正式部署、購買服務、刪除既有文件。

## 1. SHA 與分支核對

| 檔案 | 修復成果文件所稱 SHA | 重審者實測 `git hash-object` | 一致？ |
| --- | --- | --- | --- |
| `supabase/migrations/20261202000012_favorite_snapshots.sql` | `51c15884792c0540dff7fe0664f9e126906cf7cb` | `51c15884792c0540dff7fe0664f9e126906cf7cb` | ✅ 一致 |
| `dbtest/15-b05-tests.sql` | `d78864d5ab518b1b6d53850d1069f183206e20c6` | `d78864d5ab518b1b6d53850d1069f183206e20c6` | ✅ 一致 |

- 遠端分支核對（`git ls-remote`，唯讀）：`v0.2-accounts-sync` HEAD 確為
  `06f76b390db4a0b0006414948bf7c64fc7e201d0`，main 為 `c8bc2b1bbeb04cf518efe1a748a81fd4592afdf2`，與任務起點一致。
- 注意（與原審查相同）：遠端 HEAD `06f76b39` 的 migration 只到 0008，**0012 與 15-b05-tests.sql 尚未在遠端分支上**，
  僅存於本機工作區。本次重審的是本機檔案，SHA 與修復成果文件一致；推送與否不屬重審範圍，但合併前須確認這些檔案已上分支。

## 2. 親手重跑結果

### 2.1 新測試 B05-01～B05-19＋B05-S0：20／20 PASS（三庫一致）

| 庫 | B05-01～B05-19 | B05-S0 | 合計 |
| --- | --- | --- | --- |
| 主庫 `chasing_test_rerev_b05`（0001–0008＋0012） | 19／19 | PASS（一參數版 `anonymize_user`） | **20／20** |
| s0 庫 `chasing_test_rerev_b05_s0`（0001–0009＋0012） | 19／19 | PASS（三參數版，`test-only-key`） | **20／20** |
| full 庫 `chasing_test_rerev_b05_full`（0001–0012 全清單） | 19／19 | （未在 full 庫加跑，見 §2.4） | **19／19** |

- 0012 在非空表上的套用（主庫）：套用前 2 列收藏，套用後 `snapshot_taken_at` 非空 2／2、
  `snapshot_status` 為 `active` 2／2、`snapshot_title` 為 NULL 2／2，與第三波 §5.1 一致。
- 關鍵明細（主庫 `test_results` 全文核對）：
  - B05-07：`filled=4／removed=2／errors=0`；B05-08 重跑 `filled=0`。
  - B05-15：分 10 句寫入全部成功；B05-16：9 內容欄全部被拒、status 可改、taken_at 由 service_role 可寫（已還原原值）；
    B05-17：wedge 列回填不動、模擬卡住列可分句補完、混合寫入整句被拒、補完後覆蓋仍被拒；
    B05-18：`filled=2（rv-time24＋rv-ok）／removed=2／errors=4`，重跑 `filled=0、errors=4`；
    B05-19：使用者逐欄改 11 欄全部被拒。

### 2.2 基線回歸（主庫）

| 套件 | 第三波實測 | 重審者親手重跑 | 一致？ |
| --- | --- | --- | --- |
| RLS 03＋03c（R-01～R-55） | 53／54（僅 R-52） | **53 PASS／1 FAIL（僅 R-52）** | ✅ |
| 授權 05（G-01～G-09） | 9／9 | **9 PASS／0 FAIL** | ✅ |
| S2 07（R-56～R-70） | 15／15 | **15 PASS／0 FAIL** | ✅ |
| 第 6 輪 08（R-71～R-85） | 13／15（R-82、R-85） | **13 PASS／2 FAIL（R-82、R-85）** | ✅ |
| 第 6 輪 08（G-10～G-14） | 5／5 | **5 PASS／0 FAIL** | ✅ |
| 第 6 輪第二輪 09（R-86～R-90） | 5／5 | **5 PASS／0 FAIL** | ✅ |
| 第 6 輪第二輪 09（G-15～G-16） | 2／2 | **2 PASS／0 FAIL** | ✅ |
| 第 6 輪第三輪 10（R-91～R-102） | 11／12（僅 R-102） | **11 PASS／1 FAIL（僅 R-102）** | ✅ |
| 並行上限 04（C3） | 通過 | **通過**（會話1 exit=0、會話2 exit=1「每人每會話最多 10 條訊息」，測試後 10 條） | ✅ |
| S0 06（S0-00～S0-08，s0 庫） | 9／9 | **9 PASS／0 FAIL** | ✅ |
| `test_results` 全表（主庫） | 131 PASS／4 FAIL | **133 PASS／4 FAIL，共 137 列** | △ 見 §2.3 |

- FAIL 明細（主庫，全文）：
  - R-52：`C5 評價被拒（與預期政策不符）：new row violates row-level security policy for table "reviews"`。
  - R-82：`寫入含聯絡方式的帖子／評價被拒：new row violates row-level security policy for table "reviews"`。
  - R-102：`意外錯誤：new row violates row-level security policy for table "reviews"`。
  - R-85：`SECURITY DEFINER 函數清單不符：anonymize_user,backfill_favorite_snapshots,guard_conversation_daily_limit,guard_message_limit,guard_post_daily_limit,guard_report_daily_limit,handle_new_user,mask_contact_on_write；`
    （僅枚舉一項不符；其餘兩項子檢查——public 無視圖、守衛觸發器函數不得為 SECURITY DEFINER——皆通過，
    與原審查 §2.2 所述一致。）
- full 庫（0001–0012）回歸：全表 132 PASS／4 FAIL，同為 R-52／R-82／R-85／R-102；
  R-85 的清單為 16 個函數（見 §4），其餘三項錯誤訊息與主庫完全相同。0012 與 0009–0011 無衝突。

### 2.3 關於「131 PASS／4 FAIL」與「133 PASS／4 FAIL」的差異

- 第三波成果文件 §5.3 稱主庫全表「131 PASS／4 FAIL」；重審者實測為 **133 PASS／4 FAIL（共 137 列）**。
- 雙方各套件數字完全一致（§2.2 表），且各套件 PASS 數相加恰為 53＋9＋15＋13＋5＋5＋2＋11＋20＝**133**；
  對照庫第二版（無 0012、不跑 15 號檔）全表為 113 PASS／4 FAIL（共 117 列），117＋20（B05）＝137，亦與主庫總數吻合。
- 結論：**修復成果文件的總數加總有誤（少算 2），行為本身無差異**。非程式缺陷，僅報告數字小瑕疵，
  協調員合併時以各套件數字（133 PASS／4 FAIL）為準。見 §6 觀察項 O-1。

### 2.4 未執行（NOT RUN）

- T-V02-06 完整驗收、抓取流程更新 `snapshot_status` 端到端、A03 多設備同步端到端、
  真實 JWT／Data API 行為、遠端 migration 套用本身：皆維持 NOT RUN，絕不冒充 PASS。
- full 庫未加跑針對性 B05-S0：s0 庫已證 0009＋0012 下三參數版通過，主庫已證 0008＋0012 下一參數版通過；
  full 庫與 s0 庫的差異僅 0010／0011（與 `anonymize_user` 硬刪收藏路徑無關），故不補跑亦不影響結論。

### 2.5 物件計數核對（F-RV-03 的數字部分，見 §4）

| 物件 | 基線（0001–0008）實測 | ＋0012 後實測 | 增量 | 第三波所稱 | 核對 |
| --- | --- | --- | --- | --- | --- |
| public 函數（`pg_proc`） | 19 | 22 | **＋3** | ＋3 | ✅ |
| SECURITY DEFINER 函數 | 7 | 8 | ＋1 | ＋1 | ✅ |
| 觸發器（public 表，非內部） | 39 | 41 | **＋2** | ＋2 | ✅ |
| 索引（public） | 34 | 36（原始值） | ＋2 原始值，**0012 佔 ＋1** | 同左 | ✅ |
| RLS 政策（public） | 28 | 28 | 0 | 0 | ✅ |
| `user_favorites` 觸發器 | 3 | 5 | ＋2 | ＋2 | ✅ |

- 新增函數名稱 diff（基線 → 主庫）：`backfill_favorite_snapshots`、`protect_favorite_snapshot`、
  `force_favorite_snapshot_defaults`，無多餘物件。
- 索引名稱 diff：0012 佔 `idx_user_favorites_snapshot_status`；另一 ＋1 為 `test_results_pkey`
  （02a 測試表的主鍵，量測時序差異，非 0012），與第三波 §2.4 的說明一致。
- full 庫（0001–0012）計數：函數 40、SECURITY DEFINER 16、觸發器 60、索引 50、政策 30、
  `user_favorites` 觸發器 6（多出 `trg_user_favorites_guard_deletion`，來自 0010，與 0012 無關）。

## 3. 原審查探針重驗（重審者自寫探針，`/tmp/rerev-b05-probes.sql`）

探針寫入 `public.rerev_b05_probes`（重審者 scratch 表，不動 `test_results`）；13 項探針，12 PASS、1 OBSERVED、0 FAIL。
每項皆以新 event_id 或獨立斷言重跑，非複製 15 號檔的測試邏輯。

| 探針 | 內容 | 結果 |
| --- | --- | --- |
| RR-00 | B05-16 還原獨立核查：`ive-aaa-1205` 的 `taken_at` 須等於 `created_at` 且非 2030 | ✅ PASS（`taken_at=created_at=2026-12-02 12:04:40.929117+00`） |
| RR-01 | RV-01 重驗：使用者逐欄改 11 個快照欄位 | ✅ PASS：11／11 被拒，錯誤訊息無結構資訊，值不變 |
| RR-02 | RV-02 重驗：service_role 改已有快照列 10 欄 | ✅ PASS：9 內容欄全部被拒；`taken_at` 由 service_role 可寫（實測寫入 2030-06-06 後還原原值），整列最終與原值一致 |
| RR-03 | RV-03 重驗：service_role 分 10 句逐欄寫入未快照列 `(A, rv2-nosnap)` | ✅ PASS：10／10 成功，10 欄值皆正確 |
| RR-04 | RV-03-wedge 重驗：部分快照列 `(A, rv2-partial)` 僅 title | ✅ PASS：回填不動它（filled=0）；其後可由 service_role 分句補完 8 欄＋taken_at，不再卡住 |
| RR-05 | 混合寫入（可填＋已填同句）整句被拒、原值不變（新列 `(A, rv2-mixed)` 獨立重驗） | ✅ PASS：star 仍 NULL、title 不變（原子拒絕） |
| RR-06 | **新**：`taken_at`＋title 同句寫入 | ✅ PASS：整句被拒，taken_at 與 title 皆不變（例外無搭便車旁路） |
| RR-07 | **新**：把已填欄位清空為 NULL | ✅ PASS：被拒，值不變 |
| RR-08 | **新**：無操作寫入（同值／NULL→NULL）不誤擋 | ✅ PASS：皆通過（`IS DISTINCT FROM` 語義） |
| RR-09 | **新**：全空白 title（`"   "`）回填 | ✅ PASS：計 errors（首跑 errors=1）、不寫入、不計 filled；重跑 filled=0；列保持 title NULL、狀態未改 |
| RR-10 | **新**：部分快照列上 service_role 手改 taken_at 後回填是否修復 | OBSERVED：回填不修復（見 §5.2） |
| RR-11 | **新**：使用者在未快照列上寫 taken_at／status | ✅ PASS：皆被拒（例外只屬 service_role） |
| RR-12 | **新**：回填確實須改寫 taken_at（構造 created_at 為 2026-01-15 的舊列） | ✅ PASS：回填把 taken_at 由 INSERT 預設值改寫為舊 created_at（見 §5.1 證據 (1)） |

- 探針執行中的一次插曲（已處理，不影響結果）：首跑時 tester 角色對 scratch 表無權限，
  RR-01 的 DO 區塊在寫入探針表時報 `permission denied for table rerev_b05_probes` 而中止；
  已由 service_role 補 `GRANT ALL … TO tester, anon, authenticated` 後完整重跑，
  RR-00～RR-12 全數有結果。探針表權限問題只屬重審 scratch 表，與實作無關。

## 4. 各項缺陷是否結案

### F-RV-01（P1）：快照守衛分句寫入卡死不完整快照 —— ✅ 結案

- 修復屬實：守衛 (b) 分支已改為按欄位粒度判斷（舊值為 NULL 者可填補，已有非 NULL 值者不得覆蓋），
  15 號檔 B05-15／B05-16／B05-17 全數 PASS，重審者以新 event_id 獨立重驗 RR-03／RR-04／RR-05 亦全數 PASS。
- 原卡死場景已不存在：部分快照列可由回填以外的 service_role UPDATE 分句補完（RR-04），
  且回填仍只處理 title 為 NULL 的列（契約維持，見第三波 §3；重審者確認 B05-17(a) 與 RR-04 的 wedge 列回填皆為 filled=0、不動列）。

### F-RV-02（P3）：回填把「無 title／空字串 title」計為 filled —— ✅ 結案

- 修復屬實：B05-18 親手重跑 PASS——`filled=2（rv-time24＋rv-ok）／removed=2／errors=4`，
  無 title／空 title 列未寫入（title 仍 NULL、star／location 仍 NULL、狀態未改），重跑 `filled=0、errors=4`。
- 重審者新探針 RR-09 補強：全空白 title（`"   "`）同樣計 errors、不寫入、不計 filled，重跑 filled=0。
  回填 `filled` 計數現可歸零，管理員可以「重跑 filled=0」判斷回填完成。

### F-RV-03（P3）：成果文件 §8.5 物件計數文字錯誤 —— ✅ 結案（以增量表述為準）

- 數字核對：本輪實測增量與第三波 §2.4 完全一致（函數＋3、觸發器＋2、索引＋1（0012）、政策＋0；
  SECURITY DEFINER ＋1），名稱 diff 證明 0012 無多餘物件（§2.5）。
- 0012 migration 檔內經 grep 核對**無物件計數文字**，無可更正處；錯誤文字只存在於第一層成果文件
  `b05-results.md` §5.3／§8.5（「函數 11→12、觸發器 17→19、索引 18→19」），第三波未直接改該檔，
  正確計數已寫在 `fix-b05-results.md` §2.4／§7.2 供協調員合併。**合併時請用增量表述，絕對數會隨平行工作線漂移**
  （本輪 full 庫絕對數已為函數 40／觸發器 60／索引 50／政策 30）。

### F-RV-04（P3，已揭露）：UTC+9 以外場館的純時間換算差 1 小時 —— 維持觀察，不阻擋

- 揭露文字完整保留於 0012 檔頭註解（第 50–52 行，第三波已 grep 核對；重審者確認檔頭仍有該段文字）。
  時區規則未改，符合 STAGE-B-PREP §2.6 建議；列為 P3 觀察，不阻擋驗收。

## 5. `snapshot_taken_at` 例外的裁決：接受取捨

第三波的取捨是：`snapshot_taken_at` 不受「只填 NULL 欄」限制，service_role 可寫；
RV-02 的 9 個內容欄位仍全部被拒，僅 `taken_at` 一欄改為 service_role 可寫，
並以 B05-16 將此行為寫成斷言（含寫入後還原原值）。**重審者裁決：取捨成立，接受。** 理由如下：

### 5.1 獨立驗證修復者的「不可能性」主張——成立（兩項證據皆親手重現）

**證據 (1)：回填確實須改寫 `taken_at`（NOT NULL、舊值永不為 NULL）。**
重審者新探針 RR-12：以 service_role 構造 `created_at='2026-01-15 08:00:00+00'` 的無快照列
（INSERT 時 `taken_at` 為當下 `now()`，與 `created_at` 不同）；回填後 `taken_at` 被改寫為舊的 `created_at`
（`2026-01-15`），`filled` 計入該列。B05-07 亦斷言所有回填列 `taken_at = created_at`。
若凍結 `taken_at`，回填函數的 UPDATE 會被守衛擋下，回填即失敗——字面套用方案 b 確實破壞回填。
（附註：RR-12 同時證實 `created_at` 觸發器未對 service_role 強制覆寫，否則舊值無法構造；
使用者寫入 `created_at` 仍由 F-25 守衛處理，與本項無關。）

**證據 (2)：RV-02 與 RV-03 在無狀態列級守衛下確實無法同時滿足。**
重審者以 RV-02／RV-03 的原始探針逐項重驗（RR-02／RR-03）：
- RV-02 的已建立快照列（`ive-aaa-1205`）：寫 `taken_at` 當下，OLD 列為 9 個內容欄皆非 NULL、`taken_at` 非 NULL（INSERT 時的 `now()`）、status `active`。
- RV-03 的分句填補列（`rv2-nosnap`，寫完前 9 句後）：寫 `taken_at` 當下，OLD 列同樣為 9 個內容欄皆非 NULL、`taken_at` 非 NULL（INSERT 時的 `now()`）、status `active`。
- 列級觸發器守衛只能看到本句 UPDATE 的 OLD／NEW 兩列；兩種寫入在守衛可見的決策特徵上（各內容欄是否為 NULL、`taken_at` 是否為 NULL、NEW 與 OLD 是否不同）完全相同。
  任何只看 OLD／NEW 的謂詞，若放行 RV-03 的 `taken_at` 寫入，必然也放行 RV-02 的；若拒絕 RV-02 的，也必然拒絕 RV-03 的。
  實測亦然：兩處 `taken_at` 寫入皆成功（RR-02、RR-03），而兩處的內容欄覆寫皆被拒。
- 唯一出路是另立狀態（例如「快照已封存」標記，與 `taken_at` 是否為 NULL 脫鉤）或接受 RV-03 的 `taken_at` 句失敗——
  兩者皆超出本次「方案 b」的修復範圍，且前者須新增欄位／migration，不屬第三波任務。修復者的主張成立。

### 5.2 風險可接受（威脅模型是使用者竄改，仍被擋下）

- 使用者寫入 `taken_at` 仍由 (a) 分支全數拒絕：B05-19（11／11）＋重審者 RR-01（11／11）＋RR-11（未快照列上寫 taken_at／status 亦被拒）。
- service_role 是受信的同步後端：已可改 status、可填寫快照、可刪列；`taken_at` 單獨可寫不新增實質越權面。
  `taken_at` 是後端 bookkeeping 時間戳，非使用者可見的歷史內容（標題／時間／場館）；9 個內容欄位的不變性不受影響。
- 例外無搭便車旁路：重審者新探針 RR-06 證實，單句同時改 `taken_at`＋title 會整句被拒，taken_at 亦不變；
  RR-07 證實把已填欄位清空為 NULL 亦被拒；RR-08 證實無操作寫入不誤擋。
- B05-16 確實鎖住該行為：斷言 service_role 可寫 `taken_at` 且寫入後還原原值；重審者獨立核查 RR-00 證實
  15 號檔跑完後 `ive-aaa-1205` 的 `taken_at` 等於 `created_at`、非 2030。

### 5.3 觀察：例外＋回填跳過的交互（RR-10，OBSERVED，非缺陷）

- 重審者新探針 RR-10：部分快照列（title 已寫）上 service_role 手改 `taken_at` 為 2030 後，
  再跑回填（含該活動）回傳 filled=0、title 不變、**taken_at 仍為 2030**——回填只處理 title 為 NULL 的列，
  title 已寫者連 `taken_at` 也不碰，故手改值永久留存，只能再以 service_role UPDATE 改回。
- 評級：觀察項，不列為缺陷。理由：(a) 只有 service_role 可造成（使用者寫入仍被拒）；
  (b) 與已接受的設計行為同類——service_role 可任意切換 `snapshot_status`（RV-17，無狀態機限制，設計如此）；
  (c) `taken_at` 不影響使用者可見的歷史內容顯示。建議：同步流程（A03）不應手改 `taken_at`；
  若日後要把 `taken_at` 納入「最早者勝出」的嚴格語義，須另立封存標記（見 §5.1），不屬本次修復範圍。

### 5.4 替代方案（重審者認為不成立，故不採用，僅記錄）

- **替代方案 A：凍結 `taken_at`、接受 RV-03 的 `taken_at` 句失敗。** 不採用：回填（證據 (1)）會直接失敗，
  且分句填補的第 10 句（taken_at）失敗會使任務明文要求的「分多句逐欄寫入未快照列須全部成功」不成立。
- **替代方案 B：另立「快照已封存」標記。** 技術上可行，是審查報告提及的另一方案；但須新增欄位與 migration、
  改動回填與守衛的狀態機，超出本次「方案 b」修復範圍，且 `taken_at` 例外的殘留風險已可接受（§5.2）。
  若協調員日後要求 RV-02 的 `taken_at` 亦須凍結，再以獨立任務實作本方案；本次不阻擋驗收。

## 6. 剩餘缺陷／觀察清單

| 編號 | 嚴重度 | 內容 | 狀態 |
| --- | --- | --- | --- |
| R-52／R-82／R-102 | 既有漂移（非 B05） | 0004 的 reviews INSERT 政策現要求對話 `status='closed'` **且** `was_accepted`（F-09 收緊），而 03／08／10 測試檔仍按舊寬鬆政策寫期望；三項皆以 `new row violates row-level security policy for table "reviews"` 失敗。重審者對照庫第二版（0001–0008、**不含 0012**、與主庫完全相同套件順序）重現完全相同的三項失敗（全表 113 PASS／4 FAIL，共 117 列；117＋20 B05＝137，與主庫總數吻合），證實與 0012 無關。待協調員裁決（更新測試期望或另立任務）。 | 待協調員裁決，不阻擋 B05 |
| R-85 | 預期（枚舉待更新） | 08 測試檔的 SECURITY DEFINER 函數枚舉須更新。主庫正確清單為 8 個函數（見 §2.2）；full 庫（0001–0012）為 16 個函數。**合併時請以合併當下的實際清單更新 08 檔，不得照抄 8 個**（平行工作線仍在新增函數）。 | 待協調員更新，不阻擋 B05 |
| F-RV-04 | P3（已揭露） | UTC+9 以外場館的純時間換算差 1 小時；顯示以 `snapshot_date_text` 原文為準緩解。 | 觀察，不阻擋 |
| O-1 | 報告小瑕疵 | 第三波成果文件 §5.3「主庫 131 PASS／4 FAIL」加總有誤，實為 133 PASS／4 FAIL（各套件數字相加及對照庫總數皆證）；行為本身無差異。 | 記錄，合併時以 133 為準 |
| O-2 | 觀察 | RR-10：部分快照列上 service_role 手改的 `taken_at` 回填不修復（見 §5.3）。僅 service_role 可造成，與已接受的 status 行為同類。 | 觀察，不阻擋 |
| （初版對照庫） | — | 初版對照庫只跑 03／03c／08／10 時多出 R-84／R-101 FAIL；第二版以完整套件順序重跑後兩項皆通過，證實為跳跑套件造成的夾具狀態缺失，非 0012 所致。初版結果已作廢，以第二版為準。 | 已釐清 |

## 7. 整體驗收建議：通過

- **通過的部分**：F-RV-01（分句寫入、覆蓋拒絕、部分快照補完、混合寫入原子拒絕）經 15 號檔 B05-15～B05-17
  與重審者獨立探針 RR-02～RR-05 全數證實；F-RV-02（回填計數）經 B05-18 與重審者 RR-09 證實，
  含全空白 title 的邊界；F-RV-03（物件計數）經本輪實測增量與名稱 diff 證實，0012 檔內無錯誤計數文字；
  `snapshot_taken_at` 例外經 RR-12（回填須改寫）與 RR-02／RR-03（無狀態守衛無法區分）獨立證實其必要性，
  風險可接受且 B05-16／RR-00 鎖住該行為；基線回歸除已知 R-52／R-82／R-102／R-85 外無回歸
  （對照庫第二版證實三項漂移與 0012 無關）；S0 刪除路徑（完整 06 在 0009＋0012 下 9／9）與並行上限皆通過；
  0012 與 0009–0011 無衝突（full 庫 0001–0012 下 B05 19／19、回歸同為 4 項已知 FAIL）。
- **不通過的理由：無。** 原審查的唯一阻擋項 F-RV-01（P1）已修復並經重審者親手重現／重跑證實；
  F-RV-02／F-RV-03（P3）亦同批結案。殘留的 R-52／R-82／R-102 與 R-85 皆在修復範圍外，
  且皆有對照實驗證實與 0012 無關，不構成 B05 的阻擋項。
- **合併前待辦（協調員範圍，非重審阻擋）**：
  1. 確認 0012 與 15-b05-tests.sql 已上分支（遠端 HEAD 仍只到 0008）。
  2. 以 `fix-b05-results.md` §2.4／§7.2 的增量表述合併物件計數（勿沿用絕對數 11／17／18）；
     並以合併當下的 SECURITY DEFINER 函數實際清單更新 08 檔 R-85 枚舉。
  3. 裁決 R-52／R-82／R-102（0004 F-09 政策 vs 測試期望漂移）。
  4. 遠端套用後手動觸發一次回填（未回填前既有列 title 為 NULL，前端須視為「快照尚未建立」）。
- **仍 NOT RUN（不影響本次驗收，須遠端／A03 後驗證）**：T-V02-06 完整驗收、抓取流程更新 `snapshot_status` 端到端、
  A03 多設備同步端到端、真實 JWT／Data API 行為、遠端 migration 套用本身。
- 本重審未修改任何實作檔案；隔離庫 `chasing_test_rerev_b05`／`chasing_test_rerev_b05_base`／
  `chasing_test_rerev_b05_s0`／`chasing_test_rerev_b05_full`／`chasing_test_rerev_b05_ctrl`
  保留在測試叢集供複核；共用庫 `chasing_test` 未動；未碰 main；未執行任何遠端寫入。
