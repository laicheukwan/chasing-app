# B05 獨立審查報告 — 收藏活動快照（F-17）

> 審查者：第二層獨立審查 Agent（與第一層修復者不同人，未參與實作）。
> 審查對象：migration `20261202000012_favorite_snapshots.sql`、
> 測試 `dbtest/15-b05-tests.sql`（成果文件 `dbtest/stage-b/b05-results.md`）。
> 審查日期：2026-12-02。審查結論：**不通過——須修復後重審（僅 1 項 P1 阻擋，其餘皆通過）**，見 §6。

## 0. 審查方式與環境

- 審查者親手重建隔離庫，不跑修復者的建庫腳本、不動共用庫 `chasing_test`、不改任何實作檔案與共享文件。
- 測試叢集：`/var/lib/postgresql/testdata`，PostgreSQL **17.12**，port 5433，socket /tmp（與修復者相同版本）。
- 隔離庫（審查者自建）：
  - `chasing_test_rev_b05`：0001–0008 → 插入 0012 前已存在的 2 列收藏 → 0012 → 00b／02a／02b／03b；跑 15-b05＋基線回歸＋針對性 B05-S0＋自寫繞過探針（`/tmp/rev-b05-probes.sql`、`/tmp/rev-b05-probes2.sql`）。
  - `chasing_test_rev_b05_base`：僅 0001–0008（物件計數對照基線）。
  - `chasing_test_rev_b05_s0`：0001–0009＋0012（補跑修復者 NOT RUN 的 06 S0 全套件，0009 為 B01 的三參數版 `anonymize_user`）。
- 寫死庫名的檔案以 sed 副本執行（`/tmp/rev-b05-dbtest/`），diff 已核對只差庫名。
- 審查者自寫建庫腳本 `/tmp/rev-b05-build.sh`；完整日誌 `/tmp/rev-b05-build.log`。
- 未執行：正式遠端 migration、遠端寫入、密碼索取／使用、main 修改、正式部署。

## 1. SHA 與分支核對

| 檔案 | 成果文件所稱 SHA | 審查者實測 `git hash-object` | 一致？ |
| --- | --- | --- | --- |
| `supabase/migrations/20261202000012_favorite_snapshots.sql` | `fa7d6a6455645e1c2f0b25c3884f5758c7dffd6d` | `fa7d6a6455645e1c2f0b25c3884f5758c7dffd6d` | ✅ 一致 |
| `dbtest/15-b05-tests.sql` | `f6c72be7864481c072a39acb4ecbffb53e19cdd2` | `f6c72be7864481c072a39acb4ecbffb53e19cdd2` | ✅ 一致 |

- 遠端分支核對（`git ls-remote`＋全新 shallow clone，唯讀）：`v0.2-accounts-sync` HEAD 確為
  `06f76b390db4a0b0006414948bf7c64fc7e201d0`，main 為 `c8bc2b1`，與修復者所稱一致。
- ⚠️ 注意：遠端 HEAD `06f76b39` 的 migration 只到 0008，**0012 與 15-b05-tests.sql 尚未在遠端分支上**，
  僅存於本機工作區（與 0009／0010／0011 相同，皆為未推送的平行工作線檔案）。本次審查的是本機檔案，
  SHA 與成果文件一致；推送與否不屬審查範圍，但合併前須確認這些檔案已上分支。

## 2. 親手重跑結果

### 2.1 新測試 B05-01～B05-14＋B05-S0：15／15 PASS

| 編號 | 結果 |
| --- | --- |
| B05-01～B05-14 | 全部 PASS（與修復者一致） |
| B05-S0（針對性驗證，0008 一參數版 `anonymize_user` 硬刪帶快照收藏） | PASS（審查者親手重跑：狀態 `ready_for_auth_deletion`，收藏殘留 0 列，profiles 已刪） |

- 0012 在非空表上的套用：套用前 2 列收藏，套用後 `snapshot_taken_at` 非空 2／2、
  `snapshot_status` 為 `active` 2／2、`snapshot_title` 為 NULL 2／2，與修復者 §5.1 一致。

### 2.2 基線回歸（`chasing_test_rev_b05`）

| 套件 | 修復者實測 | 審查者親手重跑 | 一致？ |
| --- | --- | --- | --- |
| RLS 03＋03c（R-01～R-55） | 54／54 | **54 PASS／0 FAIL** | ✅ |
| 授權 05（G-01～G-09） | 9／9 | **9 PASS／0 FAIL** | ✅ |
| S2 07（R-56～R-70） | 15／15 | **15 PASS／0 FAIL** | ✅ |
| 第 6 輪 08（R-71～R-85） | 14／15（僅 R-85） | **14 PASS／1 FAIL（僅 R-85）** | ✅ |
| 第 6 輪 08（G-10～G-14） | 5／5 | **5 PASS／0 FAIL** | ✅ |
| 第 6 輪第二輪 09（R-86～R-90） | 5／5 | **5 PASS／0 FAIL** | ✅ |
| 第 6 輪第二輪 09（G-15～G-16） | 2／2 | **2 PASS／0 FAIL** | ✅ |
| 第 6 輪第三輪 10（R-91～R-102） | 12／12 | **12 PASS／0 FAIL** | ✅ |
| 並行上限 04（C3） | 通過 | **通過**（會話1 exit=0、會話2 exit=1「每人每會話最多 10 條訊息」，測試後 10 條） | ✅ |
| `test_results` 全表 | 131 PASS／1 FAIL | **131 PASS／1 FAIL，共 132 列** | ✅ |
| S0 06（S0-00～S0-08） | NOT RUN | 見 §2.3（審查者已補跑） | — |

- **R-85 FAIL（預期，非缺陷）**：FAIL 明細全文僅為
  `SECURITY DEFINER 函數清單不符：anonymize_user,backfill_favorite_snapshots,guard_message_limit,handle_new_user,mask_contact_on_write；`
  R-85 的其餘兩項檢查（public 無視圖、守衛觸發器函數不得為 SECURITY DEFINER）皆通過，
  失敗原因確為枚舉須加入 `backfill_favorite_snapshots`。正確更新後枚舉為上述 5 個函數。
  修復者稱「守衛觸發器函數皆非 SECURITY DEFINER，R-85 第三項檢查仍通過」✅ 屬實。

### 2.3 補跑：06 S0 全套件（修復者 NOT RUN 的缺口，本審查已補上）

- 第二庫 `chasing_test_rev_b05_s0`（0001–0009＋0012，0009 為 B01 三參數版）：
  - **S0-00～S0-08：9／9 PASS**（更新後的 06 檔，`anonymize_user(uuid, text, int)`＋測試金鑰）。
  - **B05-01～B05-14 在 0009 下：14／14 PASS**（0012 與 0009 無衝突）。
  - **B05-S0 三參數版：PASS**（`anonymize_user(..., 'test-only-key')` 硬刪帶快照收藏，
    狀態 `ready_for_auth_deletion`，收藏殘留 0 列，profiles 已刪）。
- 結論：修復者「0012 不破壞 `anonymize_user` 硬刪收藏路徑」的結論得獨立證實，
  且優於針對性驗證——完整 06 套件在 0009＋0012 下全過。修復者 §6 第 1 項阻斷理由屬實
  （當時 06 已改三參數版、0009 超出 B05 指派範圍），但該缺口現已由本審查補上，不再是缺口。

### 2.4 物件計數核對（審查者自建基線庫對照）

| 物件 | 基線（0001–0008）實測 | ＋0012 後實測 | 增量 | 修復者所稱 | 核對 |
| --- | --- | --- | --- | --- | --- |
| public 函數（`pg_proc`） | 15 | 18 | **＋3**（`backfill_favorite_snapshots`、`protect_favorite_snapshot`、`force_favorite_snapshot_defaults`） | 11→12（＋1） | ❌ 見 F-RV-03 |
| SECURITY DEFINER 函數 | 4 | 5 | ＋1（`backfill_favorite_snapshots`） | 4→5 | ✅ |
| 觸發器（public 表，非內部） | 35 | 37 | ＋2（`trg_user_favorites_protect_snapshot`、`trg_user_favorites_force_snapshot_defaults`） | 17→19（＋2） | △ 增量對，絕對數不符 |
| 索引（public） | 35 | 36 | ＋1（`idx_user_favorites_snapshot_status`） | 18→19（＋1） | △ 增量對，絕對數不符 |
| RLS 政策（public） | 28 | 28 | 0（無新增政策） | 無新增政策 | ✅ |
| `user_favorites` 觸發器 | 3 | 5 | ＋2 | — | ✅ |

- 增量（函數＋3、觸發器＋2、索引＋1）皆可由 diff 精確歸因於 0012，無多餘物件。
- 函數計數錯誤見 §4 F-RV-03。

## 3. 審查者自寫繞過探針（修復者沒用過的探針）

探針寫入 `public.rev_b05_probes`（審查者 scratch 表，不動 `test_results`）：
41 行探針紀錄，20 PASS、9 OBSERVED／INFO／CONFIRMED、9 BLOCKED（RV-03 子項，預期內的拒絕紀錄）、
3 FAIL——其中 2 項為探針本身寫法錯誤（RV-04、RV-11），已修正重跑並改判 PASS（見下方）；
**真正指向產品問題的 FAIL 為 1 項：RV-03（F-RV-01，P1）**。

| 探針 | 內容 | 結果 |
| --- | --- | --- |
| RV-01 | 使用者逐欄 UPDATE 全部 11 個快照欄位（title／star／starts_at／date_text／location／city／address／source_url／tags／taken_at／status） | ✅ PASS：11／11 被拒，錯誤訊息無結構資訊 |
| RV-02 | service_role 逐欄 UPDATE 已有快照列的 10 個內容欄位（含 `snapshot_taken_at`） | ✅ PASS：10／10 被拒；`snapshot_status` 可改（changed→active 還原） |
| RV-03 | service_role 分 10 句 UPDATE 逐欄寫入尚未建立快照的列 | ❌ **FAIL：僅首句（title）成功，其餘 9 句被拒** → F-RV-01（P1） |
| RV-03-wedge | 追認：被卡住的列能否由回填補救 | ❌ **CONFIRMED：永久卡住**（回填回傳 filled=0，該列未被處理）→ F-RV-01 |
| RV-04 → RV-04-corrected | 使用者 INSERT 非法狀態 `deleted` | 原探針誤判 FAIL；修正後 ✅ PASS：寫入時被正規化為 `active`，非法值未入庫 |
| RV-04-sr | service_role INSERT 非法狀態 `deleted` | ✅ PASS：被 CHECK 約束拒絕 |
| RV-05 | service_role INSERT 自帶偽造時間／狀態 | ✅ PASS：被保留（豁免正規化，管理匯入路徑，符合設計） |
| RV-06 | 使用者 INSERT 3636 字長文＋他人電話／信箱進自己列的快照欄位 | OBSERVED：可寫入，無長度上限、無內容驗證；只影響寫入者自己的列（設計已承認，見 §5） |
| RV-07a | 回填參數非陣列／NULL | ✅ PASS：明確拒絕「回填參數須為活動陣列」 |
| RV-07b | 回填混合正常／異常列（tags 為字串、非法日期 `2026-13-45`、無 title、time `24:00`、空字串 title、正常列） | ✅ PASS：異常列被跳過（errors=2，`error_event_ids` 正確），正常列仍填入，整批未回滾；time `24:00` 存為次日 00:00 KST（`2026-12-20 15:00:00+00`），換算正確；無 title／空字串 title 行為見 F-RV-02（P3） |
| RV-08 | removed 列的活動重新上架後重跑回填 | ✅ PASS：可再填入（filled=1，狀態回到 `active`） |
| RV-09 | service_role 連線但未設 `app.role` 時呼叫回填 | INFO：被 JWT 守衛拒絕（stub 預設 role=`authenticated`；真實 Supabase 以 RPC JWT 為準，須遠端驗證） |
| RV-10 | 使用者刪除＋重建自己的收藏 | OBSERVED：可寫入全新快照，舊快照隨列刪除而消失（見 §5） |
| RV-11 → RV-11-corrected | 僅改非快照欄位；混合快照欄位整句 UPDATE | 原探針變數型別錯誤 FAIL；修正後 ✅ PASS：混合寫入整句被拒、原值不變 |
| RV-12 | 使用者把快照欄位設為相同值 | ✅ PASS：不觸發守衛（`IS DISTINCT FROM` 為 false），值未變、無旁路 |
| RV-13 | 他人 UPDATE／DELETE 他人收藏列 | ✅ PASS：皆 0 列受影響，擁有者列仍在 |
| RV-14 | anon 直接讀 `user_favorites` | ✅ PASS：0 列（RLS） |
| RV-16 | 使用者 upsert 覆蓋快照（`ON CONFLICT DO UPDATE`） | ✅ PASS：被守衛拒絕，原值不變；`DO NOTHING` 不觸發守衛、快照不變 |
| RV-17 | service_role 狀態來回切換 removed→active | OBSERVED：無狀態機限制（設計如此，見 §5） |

## 4. 新發現缺陷清單

### F-RV-01（P1）：快照守衛以「單句 OLD 列」判斷快照是否建立，分多次 UPDATE 寫入快照會卡住資料列

- **重現方式**（`chasing_test_rev_b05`，探針 RV-03／RV-03-wedge）：
  1. 以 service_role 新增一列尚未建立快照的收藏（`snapshot_title` 為 NULL），例如 `(A, rv-nosnap)`。
  2. 以 service_role 分 10 句 UPDATE 逐欄寫入快照內容（title、star、starts_at、date_text、location、city、address、source_url、tags、taken_at）。
  3. 結果：僅第 1 句（`snapshot_title`）成功，其餘 9 句皆被守衛以「不允許修改此欄位」拒絕。
  4. 追認：該列現為 `snapshot_title='RV回填標題'`、其餘內容欄位全 NULL；再以 service_role 呼叫
     `backfill_favorite_snapshots`（陣列含該活動）回填，回傳 `filled=0`——回填只處理
     `snapshot_title IS NULL` 的列，該列已被跳過；後續任何 service_role UPDATE 亦因
     `old.snapshot_title` 非 NULL 而被拒。**該列永久處於不完整快照，只剩刪除重建可修復。**
- **根因**：`protect_favorite_snapshot()` 的 (b) 分支以「本句 UPDATE 的 OLD 列 `snapshot_title` 是否為 NULL」
  決定是否為回填路徑。第 1 句寫入 title 後，OLD 列即被視為「已建立快照」，後續語句全部被擋。
  守衛的註解承諾「其餘快照內容欄位只有在該列尚未建立快照時可寫入」，實作只對「單句寫入全部欄位」
  （回填函數的做法）成立，對任何分句／增量寫入不成立。
- **影響**：回填函數本身因單句 UPDATE 不受影響（B05-07／B05-08 通過即證）；但 A03 同步流程或管理匯入
  若以多句 UPDATE 補寫快照（例如先寫 title 再補場館、或部分欄位失敗後重試），會拋錯且可能把資料列
  卡在不完整快照狀態；該狀態既不能由守衛允許的 UPDATE 修復，也不能由回填修復。
  目前無前端／A03 實作依賴此路徑，故為潛在而非現行故障，但屬於守衛語義與其文件承諾不符的真缺陷。
- **修復方向（建議，不由審查者修復）**：將 (b) 分支的允許條件改為「只填補尚為 NULL 的內容欄位」
  （新值寫入舊值為 NULL 的欄位可放行；覆蓋已有非 NULL 值仍拒絕），如此「首次快照為準」按欄位粒度
  仍成立，且增量填補與重試皆可進行；或另立「快照已封存」標記，與 `snapshot_title` 是否為 NULL 脫鉤。
  第三波修復時須補測試：service_role 分句寫入未快照列全欄位成功、已填欄位覆蓋仍被拒、
  部分快照列可由回填或 UPDATE 補完。

### F-RV-02（P3）：回填把「無 title／空字串 title」的活動計為 filled

- **重現方式**（探針 RV-07b）：回填陣列含一筆只有 id／star／date／time、無 `title` 鍵的活動，
  對應收藏列回填後 `snapshot_title` 仍為 NULL、`snapshot_status='active'`、`snapshot_taken_at` 已寫入，
  但回傳 `filled` 計入該列（實測混合陣列 `filled=4` 含此列）；另 `title=""` 的活動回填後
  `snapshot_title=''`，被視為已建立快照。
- **影響**：`filled` 計數失真（未真正建立快照卻計入）；無 title 列每次重跑都會被重計，`filled` 恆不歸零，
  管理員無法以「重跑 filled=0」判斷回填完成；空字串 title 的列前端會顯示空白標題。
  真實 `events.json` 的活動皆有 title，實務觸發機率低；且無 title 列因 title 仍為 NULL，下次重跑會再試，
  屬自癒範圍，故評 P3。
- **修復方向（建議）**：回填時 `title` 缺失／空白者視為單列解析失敗，計入 `errors` 並跳過該列（不寫入、不計 filled）。

### F-RV-03（P3）：成果文件 §8.5 的物件計數文字錯誤（函數 11→12）

- **實測**（同口徑 `pg_proc`／`pg_trigger`／`pg_indexes`，public schema；基線庫 vs 0012 庫）：
  函數 15→18（**＋3**，非＋1）、觸發器 35→37（＋2）、索引 35→36（＋1）。
  修復者稱「函數 11→12（新增 `backfill_favorite_snapshots`）」，漏計兩個新增觸發器函數
  （`protect_favorite_snapshot`、`force_favorite_snapshot_defaults`）；觸發器與索引的增量正確，
  但絕對數 17／18 亦與同口徑實測（35／35）不符，顯示既有「11／17／18」計數口徑不明或已過時
  （可能為階段 A 早期的計數，未含 F-21～F-25 新增的函數／觸發器）。
- **影響**：僅文件文字錯誤，不影響資料庫行為；但 §8.5 文字若照抄進 ROLLBACK.md／REMOTE_APPLY.md，
  會把錯誤計數寫進合併文件；R-85 的枚舉更新本身正確（5 個 SECURITY DEFINER 函數），不受此影響。
- **修復方向（建議）**：協調員合併時以本次實測增量為準——函數＋3、觸發器＋2、索引＋1、政策＋0；
  既有絕對計數（11／17／18）須另行以統一口徑重計，不得直接沿用。

### F-RV-04（P3，已揭露，非新發現）：UTC+9 以外場館的純時間換算差 1 小時

- 修復者已在成果文件 §3.1 揭露：韓／日活動皆 UTC+9，Asia/Seoul 換算數值一致；UTC+9 以外場館
  （如高雄，UTC+8）的純時間換算會差 1 小時；顯示以 `snapshot_date_text` 原文為準緩解。
- 審查者獨立驗證：B05-01 的高雄活動 17:00 存為 `2026-12-05 08:00:00+00`（即 17:00 KST），
  而高雄當地 17:00 實為 `09:00:00+00`，確差 1 小時；`snapshot_date_text` 保留原文無誤。
- 規則本身符合 STAGE-B-PREP §2.6 建議（Asia/Seoul），不違背設計；列為 P3 觀察，不阻擋驗收。
  日後同步流程可按場館時區精修。

## 5. 觀察項（非缺陷，記錄供產品／A03 參考）

- **快照內容無驗證（RV-06）**：使用者可把任意長文（含他人電話／信箱、desc 全文）寫入自己列的快照欄位，
  無長度上限、無內容校驗。設計已承認「偽造只影響寫入者自己的顯示」（migration 註解），且 RLS 保證只影響
  寫入者自己的列，故不列為缺陷；但 A03 前端顯示快照時不應信任其內容來自官方來源，長快照顯示宜截斷。
  是否加長度上限屬產品決策。
- **刪除重建可重置快照（RV-10）**：使用者刪除自己的收藏再重建，可寫入全新快照、taken_at 重新起算。
  「快照不可變」僅限單列存續期間；刪除權限使然，無法由守衛阻止，亦符合「刪除收藏即刪除其快照」的語義。
- **狀態無狀態機（RV-17）**：service_role 可把 `snapshot_status` 由 removed 改回 active 等任意切換，
  無狀態轉移限制。設計如此（狀態語義全靠每小時抓取流程自律），不列為缺陷。
- **同值寫入不觸發守衛（RV-12）**：使用者把快照欄位設為與原值相同的值可通過（`IS DISTINCT FROM` 為 false），
  值未變、無旁路。
- **回填 JWT 守衛的 stub 行為（RV-09）**：本機 stub 未設 `app.role` 時預設 role=`authenticated`，
  故 service_role 連線不設 `app.role` 也會被 JWT 守衛拒絕；真實 Supabase 以 RPC 呼叫的 JWT 為準，
  須遠端驗證（REMOTE TEST REQUIRED，已列 NOT RUN）。

## 6. 對修復者結論的逐項確認／反駁

| 修復者結論（成果文件） | 審查結論 |
| --- | --- |
| 檔案 SHA 與 HEAD 一致（§1） | ✅ 確認：兩檔 SHA 一致；遠端 HEAD `06f76b39`、main `c8bc2b1` 一致。但 0012／15 檔尚未在遠端分支上（見 §1） |
| 11 個快照欄位＋守衛＋回填設計（§2） | ✅ 確認：schema 實測 11 欄、型別／NOT NULL／default 皆符；CHECK 四狀態、索引、守衛、INSERT 正規化、回填權限兩層皆如所述；RLS 無新增政策（政策數 28→28） |
| 時區與狀態更新觸發點定案（§3） | ✅ 確認（資料庫層）：Asia/Seoul 換算、未公布／自由文字存 NULL、原文保留皆實測通過；UTC+9 以外差 1 小時為已揭露限制（F-RV-04）；抓取流程寫入屬 A03，未驗證 |
| 顯示規則（§4／§8.1） | ⏸️ 未驗證：屬 A03 前端實作，REMOTE TEST REQUIRED |
| B05-01～B05-14＋B05-S0 15／15 PASS（§5.2） | ✅ 確認：審查者親手重跑 15／15（§2.1） |
| 回歸無異常，唯一 FAIL 為 R-85 預期（§5.3） | ✅ 確認：各套件計數與修復者完全一致，總計 131／132；R-85 確為枚舉差異（§2.2） |
| 06 S0 NOT RUN，以 B05-S0 代替（§5.3／§6） | ✅ 理由屬實，但缺口已由本審查補上：完整 06 在 0009＋0012 下 9／9 PASS（§2.3） |
| 新增 SECURITY DEFINER 函數清單（§5.3／§8.5） | ✅ 確認：新增者確為 `backfill_favorite_snapshots`，R-85 枚舉更新為 5 個函數正確 |
| 物件計數：函數 11→12、觸發器 17→19、索引 18→19（§8.5） | ❌ **反駁（F-RV-03）**：函數應為＋3（15→18）；觸發器／索引增量對、絕對數不符 |
| 回填須在遠端套用後手動觸發一次（§6） | ✅ 確認：migration 本身不回填；未回填前既有列 title 為 NULL，前端須視為「快照尚未建立」 |
| REMOTE TEST REQUIRED 清單（§7） | ✅ 確認：T-V02-06、抓取流程狀態更新、A03 多設備同步、真實 JWT、遠端套用皆維持 NOT RUN，絕不冒充 PASS |
| Migration 編號 0012（§1，PREP 建議 0009 已改配 B01） | ✅ 確認：合理；0012 只依賴 0002 的 `user_favorites`，與 0009–0011 無依賴，合併順序不影響 |

## 7. STAGE-B-PREP.md §2 對照

- §2.2 欄位清單：11 欄全數落實，型別與可空性符合；`snapshot_taken_at`／`snapshot_status` 為 NOT NULL＋default，
  其餘可空 ✅。不存欄位（desc／guide／route 全文、他人個資、聯絡方式）✅（B05-09＋schema 實測；使用者自寫
  任意文字進自己列屬設計承認範圍，見 §5）。
- §2.2 快照不可變原則：使用者不得改寫 ✅（RV-01 11／11 欄）；只有同步流程／service_role 可更新狀態 ✅（RV-02）。
- §2.3 歷史 vs 最新狀態：狀態值與顯示規則已寫進待合併文字；資料庫層的狀態寫入路徑（service_role）✅，
  前端顯示未驗證（A03）。
- §2.4 RLS 與讀取規則：僅擁有者可讀 ✅（RV-13／RV-14、B05-06）；無新增他人可讀政策 ✅。
- §2.5 新增 migration 建議：以 0012（而非建議的 0009）實作，理由為 0009 已改配 B01 ✅；
  回填規則（找得到填入、找不到記 removed＋其餘 NULL、僅 NOT NULL 兩欄）✅（B05-07／RV-08）；
  回滾方式（另立 migration DROP COLUMN＋DROP FUNCTION）✅ 文字已備妥。
- §2.6 待確認事項：時區換算（Asia/Seoul）✅、觸發點（抓取流程直寫）✅ 已定案、守衛方式（D014 風格觸發器明確拒絕）✅。
  守衛分句寫入問題（F-RV-01）為 §2.6 未預見的實作缺陷。

## 8. 整體驗收建議：不通過——須修復後重審

- **通過的部分**：快照欄位、守衛（單句寫入路徑）、INSERT 正規化、回填函數（含權限兩層、冪等、單列失敗隔離）、
  資料隔離、RLS、基線回歸（131／132，唯一 FAIL 為預期的 R-85 枚舉）、S0 刪除路徑（完整 06 在 0009＋0012 下 9／9），
  皆經審查者親手重跑證實，修復者結論基本屬實。
- **阻擋項**：僅 **F-RV-01（P1）**——service_role 分句寫入快照會卡住資料列於永久不完整狀態，
  回填與守衛皆無法修復。這是守衛語義與其文件承諾不符的真缺陷，須第三波修復並補測試後重審。
  F-RV-02／F-RV-03（P3）建議同批處理；F-RV-04（P3）為已揭露限制，可不修。
- **重審範圍（第三波完成後）**：F-RV-01 修復的針對性測試（分句寫入成功、已填欄位覆蓋仍被拒、部分快照列可補完）、
  B05 全套件＋受影響基線（03／05／07／08）重跑、物件計數文字修正核對。
- **仍 NOT RUN（不影響本次驗收，須遠端／A03 後驗證）**：T-V02-06 完整驗收、抓取流程更新 `snapshot_status` 端到端、
  A03 多設備同步端到端、真實 JWT／Data API 行為、遠端 migration 套用本身。
- 本審查未修改任何實作檔案；隔離庫 `chasing_test_rev_b05`／`chasing_test_rev_b05_base`／`chasing_test_rev_b05_s0`
  保留在測試叢集供第三波複核；共用庫 `chasing_test` 未動；未碰 main；未執行任何遠端寫入。
