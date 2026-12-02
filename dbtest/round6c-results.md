# CHASING V0.2 第 6 輪第三輪修復結果（V02-SEC-06，F-25）

> 執行者：第一層修復工作者（第三輪）。分支 v0.2-accounts-sync（main 未動）。
> 範圍：只修 F-25（P1），不碰其他缺陷、不實作 V0.3／V0.4。
> 環境：本機隔離 PostgreSQL 17.12，叢集 /var/lib/postgresql/testdata，port 5433，
> 資料庫 chasing_test。測試 harness：dbtest/（00-setup.sql stub auth／storage；
> 無真實 JWT／Storage／Realtime／PostgREST——結果須標明此差異，見 §6）。
> 瀏覽器測試 NOT RUN（原因見 §6）；本輪不改前端 index.html。
> 證據：完整重建＋基線輸出全文見 `dbtest/round6c-final.log`；
> 修復前基線重跑（114／114）見 `dbtest/round6c-baseline.log`；
> 中途兩輪（含新套件測試檔本身的設計疏漏）見下方 §3 中途記錄。
> 本節只續寫、不覆蓋上方第一輪／第二輪結果。

## 1. 執行摘要

| 套件 | 項目 | 結果 |
| --- | --- | --- |
| RLS 03＋03c（R-01～R-55，含 R-46b） | 54 | 54 PASS／0 FAIL |
| 授權 05（G-01～G-09） | 9 | 9 PASS／0 FAIL |
| S0 06（S0-00～S0-08） | 9 | 9 PASS／0 FAIL |
| S2 07（R-56～R-70，含 R-65 擴充版） | 15 | 15 PASS／0 FAIL |
| 第 6 輪 08（R-71～R-85） | 15 | 15 PASS／0 FAIL |
| 第 6 輪 08（G-10～G-14） | 5 | 5 PASS／0 FAIL |
| 第 6 輪第二輪 09（R-86～R-90） | 5 | 5 PASS／0 FAIL |
| 第 6 輪第二輪 09（G-15～G-16） | 2 | 2 PASS／0 FAIL |
| 第 6 輪第三輪 10（R-91～R-102） | 12 | 12 PASS／0 FAIL |
| 並行上限 04（C3） | 1 | 通過（10 條，第二會話被拒） |
| **合計** | **126＋並行** | **126／126 PASS** |

- F-25 就地修正於既有 migration 檔（0001–0004），**未新增 migration**。
- 未修改 TEST_PLAN.md、DECISIONS.md、AGENTS.md、HANDOFF.md、TODO_LIST.md、
  CHANGELOG.md、A02-EDGE-FUNCTION.md、STAGE-B-PREP.md、TEST-ENV-README.md。
- 未推送 GitHub、未碰 main、未做遠端連線、未使用任何資料庫密碼。

## 2. F-25 修復（P1）：INSERT 自帶 created_at 可偽造——已修復，已驗證 PASS

- 缺陷重現（修復前親手驗證，本機 PostgreSQL 17.12，chasing_test）：
  使用者 A `insert into user_follows (user_id, star_id, created_at) values
  (A, 'F25-PROBE', '2020-01-01')` 成功、存入值即為 2020-01-01；
  `insert into posts (...) values (..., A, 'free', 'F25 探針帖', '2030-06-01')`
  同樣成功、存入值即為 2030-06-01。與審查員報告一致。
- 修法（按審查員推薦、已採納）：**INSERT 分支強制覆寫為 now()**（非明確拒絕）——
  created_at 是伺服器端產生的中繼資料，各表皆為 default now()，客戶端本不應提供；
  覆寫是標準伺服器端正規化。只對非 service_role 覆寫，service_role 豁免
  （夾具／管理匯入／匿名化流程保留控制權）。
- 實作（改動最小、最一致的一種：新增一個共用函數＋每表一個觸發器，皆為純新增，
  未改動任何既有函數／觸發器的行為）：
  - 0001 新增共用函數 `force_created_at_now()`（非 SECURITY DEFINER；非
    service_role 時 `new.created_at := now()`，否則原值放行）；同時更新
    protect_created_at 的註解（原寫「F-25 待協調員定案」，現指明 INSERT 路徑
    由 force_created_at_now 覆蓋）。
    0001 新 blob SHA：`61228506805bcdd195c0066dda522db128f16749`。
  - 0002 四張集合表各掛一個 BEFORE INSERT 觸發器
    （trg_user_follows／user_favorites／user_events／user_fanclubs_force_created_at）。
    0002 新 blob SHA：`1e51004d7bda01cc63029f1d843d0257ed871a84`。
  - 0003 posts／conversations／messages 各掛一個 BEFORE INSERT 觸發器
    （trg_posts／trg_conversations／trg_messages_force_created_at）。
    0003 新 blob SHA：`09bf58c5eeabd9c15eceb743f5a5b3fa53ef261f`。
  - 0004 reviews／reports 各掛一個 BEFORE INSERT 觸發器
    （trg_reviews／trg_reports_force_created_at）。
    0004 新 blob SHA：`72d40761fda3e7d80a1635862ffdced1702e8f27`。
  - 未變動：0005（`1f06d50ac36dd992e0c75ffe955fdde7d3ee3ee3`）、
    0006（`7953a7083478841fbdb886e8af9db8c1715f9c1f`）、
    0007（`9d1923f6e3777204ccb49341ade8a4232fbffd94`）、
    0008（`df86aeb67f2df66c24a271cf20f0ef94d823df32`）。
  - 所有新增及修改程式碼皆附繁體中文註解。
  - 觸發器執行順序無干擾：每表的新觸發器只改 created_at，與既有 INSERT 守衛
    （guard_post_status／guard_conversation_status／guard_message_limit／
    guard_report_fields／mask_contact_on_write）檢查的欄位皆不重疊。
- 覆寫行為（每張表皆同）：
  - 非 service_role INSERT 自帶任何 created_at（過去或未來）→ 存入值為 now()
    （與交易開始時間相同，誤差 0；測試以 ±10 分鐘／＋1 分鐘容許窗斷言）。
  - service_role INSERT 自帶 created_at → 原值存入（豁免）。
  - 不帶 created_at 的正常 INSERT → 預設值 now()，不受影響。
  - 不在修復範圍的 5 張含 created_at 表（profiles、user_preferences、
    notifications、audit_log、claim_codes）未加觸發器：無使用者 INSERT 路徑。
- 測試（新增 `dbtest/10-round6c-tests.sql`，R-91～R-102，共 12 項）：
  - R-91～R-99：九張表各一案，INSERT 自帶 2020-01-01 → 存入值皆為 now()
    前後容許誤差內（實測存入 2026-12-02 10:33:41 UTC 前後，非偽造值）。**PASS**
  - R-100：posts INSERT 自帶未來日期 2030-06-01 → 同樣被覆寫為 now()。**PASS**
  - R-101：service_role 帶值 INSERT 九張表 → 皆原值存入 2020-01-01，豁免生效。**PASS**
  - R-102：正常不帶 created_at 的 INSERT 九張表 → 皆寫入成功，created_at 皆為
    now() 前後容許誤差內。**PASS**
  - 既有 R-79／R-80（F-05 UPDATE 守衛）、R-89（N-01 五處 UPDATE 守衛）、
    R-86／R-90（F-21）、G-13（上限）、R-85（SECURITY DEFINER 清單）重跑全過。**PASS**
- 證據：`dbtest/round6c-final.log`（R-91～R-102）。

## 3. 完整基線重跑結果

- 執行：`bash dbtest/rebuild-pg17.sh`（重建＋全部套件），輸出全文見
  `dbtest/round6c-final.log`。
- RLS 54／授權 9／S0 9／S2 15／第 6 輪 R 15／第 6 輪 G 5／
  第二輪 R 5／第二輪 G 2／第三輪 R 12，共 **126／126 PASS**；
  並行 C3 通過（測試前 9 條，會話1 exit=0、會話2 exit=1，測試後 10 條）。
- 修復前基線重跑：`bash dbtest/rebuild-pg17.sh`（改檔前）114／114 PASS，
  見 `dbtest/round6c-baseline.log`。
- 中途記錄：第一次含 10 的完整重建為 122／126，4 項失敗皆為新測試檔本身的
  設計疏漏（產品程式碼未因此改動）：
  - R-96／R-102：誤用已有未關閉對話的（帖子、申請人）組合，觸發唯一索引
    uq_conversations_open——B 在 P1–P5 皆已有未關閉對話（C1／C2／C3／C6／C8），
    B 在 P5 的 C8 為 declined（未關閉）。已改用 C 申請（R-96 用 0034 帖，
    R-102 用 P5；兩處舊對話皆已關閉）。
  - R-99／R-101：誤用 C4 做評價——C4 的雙向評價皆已存在（03／06 夾具）。
    已改為 R-99 自建對話（B→A，0034 帖，接受後關閉再評價），R-101 改用
    0032（A 評 C，尚無任何評價）。
  第二次完整重建為 125／126，唯一失敗 R-102 是驗證查詢前未把
  app.current_user 切回 A——七處 A 所有的行被 RLS 藏起而誤判 NULL
  （與 09 的 G-16 補充驗證同一教訓）。已補 `set_config('app.current_user', 'A')`
  並重跑全過；產品程式碼未因此改動。
- 物件計數（第三輪修復後重計，PostgreSQL 17.12，chasing_test）：
  表 14（產品；另 3 張測試 harness 表 test_results／test_r84_sr／test_s0_result）、
  政策 32（28 public＋4 storage）、觸發器 35（34 public＋1 auth；原 26，
  ＋9 個 trg_*_force_created_at）、函數 15（原 14，＋force_created_at_now）、
  索引 18（顯式建立者，不含主鍵／唯一自動索引）、外鍵 25（全 restrict）；
  SECURITY DEFINER 函數仍恰為核准的 4 個
  （handle_new_user／anonymize_user／guard_message_limit／mask_contact_on_write，
  R-85 覆蓋）。

## 4. TEST_PLAN.md 併入清單（第三輪增補，供協調員併入；本輪未直接改 TEST_PLAN.md）

以下逐條列出 T-REV-08 狀態更新的確切文字。「狀態」與「測試結果」欄依此改寫；
未列出的欄位不動。F-25 在 T-REV-08 下增補，不另立編號。

- **T-REV-08（F-05＋N-01＋F-25）**：狀態維持「**已修復，已驗證**」，測試結果欄補一段：
  「第三輪 F-25（P1）：INSERT 時自帶 created_at 可偽造（F-05／N-01 只覆蓋
  UPDATE）；已按審查員推薦的覆寫修法修復——0001 新增共用函數
  force_created_at_now（非 service_role 的 INSERT 一律強制覆寫 created_at
  為 now()，service_role 豁免），九張使用者可 INSERT 的表
  （user_follows／user_favorites／user_events／user_fanclubs／posts／
  conversations／messages／reports／reviews）各掛一個 BEFORE INSERT 觸發器
  （0001 新 blob `61228506805bcdd195c0066dda522db128f16749`、0002 新 blob
  `1e51004d7bda01cc63029f1d843d0257ed871a84`、0003 新 blob
  `09bf58c5eeabd9c15eceb743f5a5b3fa53ef261f`、0004 新 blob
  `72d40761fda3e7d80a1635862ffdced1702e8f27`）；profiles／user_preferences／
  notifications／audit_log／claim_codes 無使用者 INSERT 路徑，未加修復。
  回歸 R-91～R-99（九張表 INSERT 自帶 2020-01-01 皆被覆寫為 now()）、
  R-100（posts 自帶未來日期 2030-06-01 同樣被覆寫）、R-101（service_role
  帶值 INSERT 九張表皆原值存入）、R-102（正常不帶 created_at 的 INSERT
  九張表皆不受影響）PASS；物件計數：觸發器 26→35、函數 14→15，其餘不變。
  證據：dbtest/round6c-final.log。」
- **T-REV-03**：狀態維持「PASS」，測試結果欄補一句：「第 6 輪第三輪修復後重計
  （PostgreSQL 17.12，chasing_test）：表 14（產品；另 3 張測試 harness 表）、
  政策 32（28 public＋4 storage）、觸發器 35（34 public＋1 auth；原 26，
  ＋9 個 trg_*_force_created_at）、函數 15（原 14，＋force_created_at_now）、
  索引 18、外鍵 25——其餘與 ROLLBACK.md 第 0 節一致。」

## 5. 影響核查結果與新發現

- **影響核查（修復前後皆已查，零回歸風險已證實）**：
  - `dbtest/` 全部測試檔與 8 個 migration 皆無任何 INSERT 帶 created_at
    （grep 僅命中 test_results 訊息字串、SELECT／UPDATE 斷言與欄位定義，
    無業務表 INSERT 自帶 created_at）；覆寫修法未改動任何既有測試，
    完整基線 126／126 PASS 證實零回歸。
  - 前端 `branch/index.html` 與 `branch/A02-EDGE-FUNCTION.md` 皆無 created_at
    字串（各 0 次）；前端不傳 created_at，覆寫對前端零影響。
  - 夾具（02b-fixtures.sql）與既有測試的 INSERT 皆不帶 created_at，
    寫入路徑全走 default now()，與覆寫結果一致。
- **新發現：無**（N-06 起無新增編號）。本輪未發現新的產品缺陷。
  中途記錄的兩次失敗皆為新測試檔本身的設計疏漏（見 §3），已修正測試檔，
  非產品問題。

## 6. NOT RUN／BLOCKED 項與 stub 差異（第三輪沿用第一輪 §6）

- **瀏覽器測試 T-A06-01／02／04：NOT RUN**——理由同第一輪 §6；本輪不改前端
  index.html；修復為 migration 層，以資料庫測試驗證為準。
- **V-01 真實 storage.buckets 政策核查：NOT RUN**——理由同第一輪 §6。
- **Stub 差異**：同第一輪 §6（真實 JWT／Storage／Realtime／PostgREST 未覆蓋，
  留待遠端套用後驗證）。補充：本機以 `current_user <> 'service_role'` 判斷豁免；
  遠端以 postgres 套用 migration、PostgREST 以 authenticated／service_role 連線，
  角色名稱一致，豁免語義不變；匿名化流程（service_role）寫入 created_at 的
  豁免行為與本機一致（R-101 覆蓋）。
- **未執行測試不得標記 PASS**：本節所有 PASS 皆有對應測試執行紀錄，
  見 `dbtest/round6c-final.log`；無 PATCHED／TEST BLOCKED 的修復項。

## 7. 檔案變更清單（第三輪）

- 修改（migration，就地修正，未新增檔案）：
  - `supabase/migrations/20261202000001_init_profiles_preferences.sql`
    → blob `61228506805bcdd195c0066dda522db128f16749`（F-25：新增共用
    force_created_at_now＋更新 protect_created_at 註解）
  - `supabase/migrations/20261202000002_user_collections.sql`
    → blob `1e51004d7bda01cc63029f1d843d0257ed871a84`（F-25：四張集合表掛觸發器）
  - `supabase/migrations/20261202000003_posts_conversations.sql`
    → blob `09bf58c5eeabd9c15eceb743f5a5b3fa53ef261f`（F-25：posts／conversations／
    messages 掛觸發器）
  - `supabase/migrations/20261202000004_claims_reviews_reports.sql`
    → blob `72d40761fda3e7d80a1635862ffdced1702e8f27`（F-25：reviews／reports 掛觸發器）
  - 未變動：0005（`1f06d50ac36dd992e0c75ffe955fdde7d3ee3ee3`）、
    0006（`7953a7083478841fbdb886e8af9db8c1715f9c1f`）、
    0007（`9d1923f6e3777204ccb49341ade8a4232fbffd94`）、
    0008（`df86aeb67f2df66c24a271cf20f0ef94d823df32`）。
  - 所有新增及修改程式碼皆附繁體中文註解。
- 修改（測試 harness）：
  - `dbtest/rebuild-pg17.sh`（加入 10 執行；新增第三輪 R-91～R-102 統計；
    RLS 統計改用正則＋R-46b，因 `R-100` 字串排序小於 `R-56`、舊區間查詢
    會把 R-100～R-102 誤計入 RLS 套件——舊查詢在 114 項基線時恰好正確，
    新編號引入後必須改；其餘套件統計查詢不受影響，因 R-91～R-102 皆落在
    既有區間之外）
  - `dbtest/round6-results.md`（本節為續寫新節）
- 新增（測試）：
  - `dbtest/10-round6c-tests.sql`（R-91～R-102，共 12 項）
  - `dbtest/round6c-final.log`（完整重建＋基線輸出全文）
  - `dbtest/round6c-baseline.log`（修復前基線重跑 114／114）
  - `dbtest/round6c-results.md`（本文件）
