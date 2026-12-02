# B07 缺陷修復結果（D1／D2／D5）——V02-SEC-06 階段 B 第四波

> 修復者：本波修復 Agent（新的修復者，與 B07 第一層修復者及第二層審查者皆為不同 Agent）。
> 審查依據：`dbtest/stage-b/review-b07.md`（結論：不通過（有條件））。
> 分支：v0.2-accounts-sync，HEAD `06f76b390db4a0b0006414948bf7c64fc7e201d0`（任務下達時核對）。
> main 未動、未合併、未 force push、未碰遠端、未索取／使用任何資料庫密碼。
> 測試環境：本機 PostgreSQL 17.12（`/var/lib/postgresql/testdata`，port 5433，socket /tmp），
> 隔離庫 `chasing_test_fix_b07`（修復版）與 `chasing_test_fix_b07_ctrl`（對照庫，
> 0001／0003／0004 用改動前正本、其餘用現行檔，同一夾具、同一測試檔）。
> 未跑 `dbtest/rebuild-pg17.sh`，未動共用庫 `chasing_test`。
> 狀態：**D1／D2／D5 皆已修復並重跑驗證，待獨立審查**。

## 1. 改了哪些檔案

就地修正既有 migration 與測試檔（遠端尚未套用，合規）；**未新增 migration，未碰 0008–0012，
未改任何共享文件（DECISIONS.md、TEST_PLAN.md、HANDOFF.md 等皆未動），未新增 SECURITY DEFINER 函數
（事實上未新增任何函數；`guard_avatar_path` 仍為非 SECURITY DEFINER）**。

| 檔案 | 改動 | 改動前 blob SHA | 改動後 blob SHA |
|---|---|---|---|
| `supabase/migrations/20261202000001_init_profiles_preferences.sql` | D5：`guard_avatar_path()` 補四項邊界（見 §4） | `e3b5f692ffa9ea0074e17d68471c0963fc7b6a68` | `9d8d3937473e990558916892ce2ee294de8f7007` |
| `supabase/migrations/20261202000003_posts_conversations.sql` | D2：posts 上限 25→35、conversations 上限 10→15（見 §3） | `61a4b770701940f0e381325808f38975fe8adbe1` | `784fb423bb1f98daae7a88ca9ba25fced581be4f` |
| `supabase/migrations/20261202000004_claims_reviews_reports.sql` | D2：reports 上限維持 10，補量測依據註解（見 §3） | `2fd48f6f4a1e1175440c5d769a61da9e76068e45` | `962eb1b820d31bdc71eb12b6d1bc19357d529a86` |
| `dbtest/16-b07-tests.sql` | D1：U4 換 UUID；D2：新上限數字（14a／14b／14d／14e、U2 帖子補 5 篇）；D5：新增 B07-10g～10j | `1c12b20fadbd4b5b56db4c1680516982a749f8e9` | `0033c7e07afd673a3cdf302d2e609a2e2fca437d` |
| `dbtest/16-b07-concurrency.sh` | D1：U5 換 UUID；D2：前置 24→34 則、競態第 25→35 帖 | `ef890501836fa92c1e76dad4f0273d4dc7878a85` | `8a2665a28f28cb6c161201a6c6e562ba29448f61` |

改動前 SHA 與審查報告 §1 核對一致（0001／0003／0004／16 檔／並行腳本五項皆一致）。

本波新增的工作檔案（證據，非交付程式碼）：
`dbtest/stage-b/fix-b07/build-fix-b07.sh`（隔離建庫腳本）、`build-ctrl.log`、
`build-fix.log`、`measure-ctrl.log`（D2 量測輸出）、`d1-verify.log`（D1 根因驗證）、
`patch-16.py`（16 檔改動腳本）、`d5-tests.sql`（D5 新測試原文）。

## 2. D1（P1）——B07 測試帳號 U4／U5 與 B02 的 K／L 撞號

### 修復
- U4：`14141414-1414-1414-1414-141414141414` → **`c2c2c2c2-c2c2-c2c2-c2c2-c2c2c2c2c2c2`**
  （16 號檔 6 處全換；修復前先 `grep` 整個 `dbtest/` 目錄確認新 UUID 無重用——
  全目錄僅審查報告提及 `c2c2c2c2…` 為建議值，無任何檔案實際使用該完整 UUID）。
- U5：`15151515-1515-1515-1515-151515151515` → **`d3d3d3d3-d3d3-d3d3-d3d3-d3d3d3d3d3d3`**
  （並行腳本 1 處；同樣先 `grep` 整個 `dbtest/` 確認無重用）。
- 16 號檔與並行腳本的檔頭註解已記下撞號原因與新 UUID 來源，供協調員登記測試帳號。

### 根因驗證（修復者親手在修復庫核對，非採信審查報告）
- 13 號檔 K=`14141414…` 留有狀態 `auth_deleted` 的刪除任務、L=`15151515…` 留有
  狀態 `started` 的刪除任務（`account_deletion_jobs` 實查）。
- 以**本人身份**查詢（`app.current_user` 設為該使用者——`is_user_deletion_in_progress()`
  只回答 service_role JWT 或本人查詢，以 service_role 資料庫角色、未設
  `app.current_user` 查詢會回 `false`，屬函數定義所致，不得據此判斷）：
  K 與 L 皆為 `true`，新 U4／U5 皆為 `false`（見 `d1-verify.log`）。
- 故舊 UUID 下 B07-14b 與 B07-PAR-01 的寫入確會被 `guard_deletion_in_progress()` 擋下；
  換號後兩項皆 PASS（見 §5）。

## 3. D2（P1）——F-14 上限數字實測依據有誤、conversations 零餘裕

### 量測方法（修復者親手量測，非採信審查員數字）
- 對照庫 `chasing_test_fix_b07_ctrl`（0001／0003／0004 用改動前正本，**無 F-14 上限**，
  故量到的是真實嘗試量／成功寫入量，不受上限截斷）。
- 跑完基線套件 03–15（**16 號檔之前**——16 號檔會為 U1／U4／U5 寫入大量當日列，
  污染基線量），再以守衛同一「日」定義（`created_at >= date_trunc('day', now())`、
  同一時區）按 `author_id`／`reporter_id`／`initiator_id` 分組計數，取各表最大值。
- 量測輸出見 `measure-ctrl.log`；量測時 `now()=2026-12-02 12:06 UTC`，日界為當日 00:00 UTC。

### 量測值（與審查員實測交叉核對一致）
| 表 | 量測最大值 | 最大使用者 | 次高 | 審查員實測 | B07 初版所稱 |
|---|---|---:|---:|---:|---:|
| posts（每作者每日） | **22** | A（`11111111…`） | B：1 | A 22 | 20 |
| reports（每舉報人每日） | **4** | A（`11111111…`） | B：1 | A 4 | —（未量） |
| conversations（每發起人每日） | **10** | B（`22222222…`） | C：7 | B 10／C 7 | B 5／C 5 |

### 公式與新數字
公式（任務指定）：**量測最大值 × 1.5、取整至 5 的倍數**。

| 表 | 公式 | 舊值 | **新值** | 新值比基線最大值多 | 餘裕 |
|---|---|---:|---:|---:|---:|
| posts | 22 × 1.5 = 33 → 35 | 25 | **35** | +13 | 約 59% |
| reports | 4 × 1.5 = 6 → 10 | 10 | **10（不變）** | +6 | 150% |
| conversations | 10 × 1.5 = 15 → 15 | 10 | **15** | +5 | 50% |

- 舊值問題確認：conversations 舊上限 10 恰等於基線最大嘗試量、零餘裕；posts 舊上限 25
  僅比最大值多 3。新值已修正此問題。
- reports 新值與 triage 建議初值 10 一致，故數字維持 10 不變，僅在 0004 註解補上量測依據。
- **最終數字仍待產品確認**——本輪只是以正確量測重定實作值，**不得宣稱為已定案**；
  上限數字已寫入 0003／0004 註解與 16 號檔註解，皆標明「最終數字待產品確認」。
  產品確認後須更新 DECISIONS.md（本輪未改共享文件）。
- 其他已知限制不變：每 (initiator, owner) 對每日 1 條仍未實作；「日」為資料庫時區日（UTC）；
  計數含 service_role 寫入的列。

### 測試配合改動（16 號檔）
- B07-14a：posts 第 35 條放行、第 36 條被拒；B07-14b：跨日重置，今日 35／36 條；
  B07-14d：conversations 第 15 條放行、第 16 條被拒（U2 帖子由 11 篇補至 16 篇，
  供 15 條對話＋第 16 次嘗試＋14e 的 service_role 對話使用；14e 的 service_role
  對話改用第 16 篇帖子 `…000025`，避開 14d 已佔用的 `…000020` 唯一約束）；
  B07-14e：service_role 超限寫入後 posts 今日計數 36 則；B07-14c（reports 10／11）不變。
- 並行腳本：前置 34 則、競態第 35 帖，預期上限守住 35 條。

## 4. D5（P3）——`guard_avatar_path` 三項邊界缺口

位置：`supabase/migrations/20261202000001_init_profiles_preferences.sql` 的
`guard_avatar_path()`（BEFORE INSERT OR UPDATE on profiles，非 SECURITY DEFINER）。
審查報告列為「皆無直接利用價值」，本輪按任務要求仍全部修復（遍歷亦修，不只記錄）。

### 修復設計
| 缺口 | 修復 | 說明 |
|---|---|---|
| D5-a 空檔名 | 模式改為 `avatars/<uid>/_%` | LIKE 的 `_` 恰配一字元，`avatars/<uid>/`（斜線後無檔名）不再通過；舊模式 `/%` 的 `%` 可匹配空字串 |
| D5-b 遍歷字串 | `..` 作為路徑段出現即拒絕（`%/../%`、`%/..`、`../%`） | Storage key 雖為字面字串、不會真的遍歷，但拒絕可避免日後有按路徑解析的程式誤判／繞過；檔名內含 `..`（如 `a..b.jpg`）非路徑段，不擋 |
| D5-c 無長度上限 | **`char_length(avatar_path) > 1024` 即拒絕** | 上限值 **1024 字元**；理由：Storage 物件 key（S3）上限為 1024 位元組，合法頭像路徑為 `avatars/`＋36 字元 UUID＋`/`＋檔名，遠低於此值，1024 留有充分餘裕，同時封死以超長字串佔用欄位／繞過前端長度檢查的濫用 |
| D5-d `auth.uid()` 為 NULL 時放行 | `auth.uid() IS NULL` 時明確拒絕（service_role 除外） | 無 JWT（如 postgres 經 SQL Editor）即無法證明寫入者身份，不得寫入任何頭像路徑；與其他守衛「只放行 service_role、postgres 亦受限」的口徑一致 |

### 豁免設計（寫明）
- service_role 豁免改以 **`session_user = 'service_role'`** 判斷（原為 `current_user`）。
  本函數目前非 SECURITY DEFINER 時兩者相同，但 `session_user` 恆為真實呼叫者，
  日後若改為 SECURITY DEFINER 也不會誤判；與 F-14 三守衛的豁免口徑一致。
- 檢查順序：service_role 豁免 → `avatar_path IS NULL` 放行 → `auth.uid() IS NULL` 拒絕 →
  長度檢查 → 模式／遍歷檢查。註冊時 `handle_new_user` 以 NULL 寫入 profiles，
  在 `auth.uid()` 檢查前即放行，不受影響；匿名化走 service_role，亦不受影響。
- 錯誤訊息：模式／遍歷不符為原訊息「頭像路徑必須位於自己的 avatars 資料夾」；
  NULL uid 為「未登入時不允許設定頭像路徑」；超長為「頭像路徑過長（上限 1024 字元）」。

### 新測試（16 號檔 B07-10g～10j）
- B07-10g（D5-a）：`avatars/<A>/` → 拒絕，值仍 NULL。
- B07-10h（D5-b）：`avatars/<A>/../../<B>/x.jpg` 與 `avatars/<A>/..` 兩種寫法皆拒絕。
- B07-10i（D5-c）：前綴 45 字元＋1000 字元（共 1045）→ 拒絕；前綴＋979 字元
  （共恰 1024）→ 放行，寫入後還原為 NULL。
- B07-10j（D5-d）：以 **postgres 角色**直接 UPDATE（無 JWT、`auth.uid()` 為 NULL），
  即使路徑前綴屬該使用者本人亦被拒；service_role 豁免仍由 B07-10e 覆蓋（放行）。

## 5. 測試結果

執行：`bash dbtest/stage-b/fix-b07/build-fix-b07.sh fix`（完整 log
`dbtest/stage-b/fix-b07/build-fix.log`，1,110 行）與 `… build-fix-b07.sh ctrl`
（對照庫建庫＋基線＋量測，log `build-ctrl.log`）。
基線規模說明：本次基線共 **273 項**（審查時為 265 項；B04 由 18 項增至 26 項，
係其他工作線在審查後新增測試所致——數字以本次實測為準）。

### 5.1 B07 新測試：28／28 PASS（原 24 項＋D5 新增 4 項）
| 組 | 結果 |
|---|---|
| F-09 B07-09a～09g | 7／7 PASS |
| F-10 B07-10a～10f（舊） | 6／6 PASS |
| F-10 B07-10g～10j（D5 新增） | 4／4 PASS |
| F-14 B07-14a～14e（新上限 35／10／15） | 5／5 PASS |
| F-18 B07-18a～18e | 5／5 PASS |
| 並行 B07-PAR-01（新 U5、前置 34 則、競態第 35 帖） | PASS |
| **合計** | **28／28 PASS** |

其中 B07-14b（跨日重置）與 B07-PAR-01（並行上限）——即審查 D1 指出的兩項 FAIL——
本次在修復庫重跑皆 PASS。任務所稱「須 24／24」為修復前原測試數；D5 新增 4 項後
總數為 28，故以 28／28 結案（原 24 項無一刪改）。

### 5.2 基線回歸：修復庫 vs 對照庫
| 套件 | 對照庫 | 修復庫 | 差異 |
|---|---:|---:|---|
| RLS 03+03c（R-01～R-55） | 54／54 | 53／54（R-52） | R-52（F-09 預期，見 §6） |
| 授權 05（G-01～G-09） | 9／9 | 9／9 | 無 |
| S0 06（S0-00～S0-08） | 9／9 | 9／9 | 無 |
| S2 07（R-56～R-70） | 15／15 | 15／15 | 無 |
| 第 6 輪 08（R-71～R-85） | 14／15（R-85） | 13／15（R-82、R-85） | R-82（F-09 預期） |
| 第 6 輪 08（G-10～G-14） | 5／5 | 5／5 | 無 |
| 第 6 輪第二輪 09（R-86～R-90） | 5／5 | 5／5 | 無 |
| 第 6 輪第二輪 09（G-15～G-16） | 2／2 | 2／2 | 無 |
| 第 6 輪第三輪 10（R-91～R-102） | 12／12 | 11／12（R-102） | R-102（F-09 預期） |
| F-23／B06 11 | 43／43 | 43／43 | 無 |
| B01 12 | 39／39 | 39／39 | 無 |
| B02 13 | 18／20（B02-06、B02-11） | 18／20（B02-06、B02-11） | 兩庫一致（既有，D4） |
| B04 14 | 26／26 | 26／26 | 無 |
| B05 15 | 19／19 | 19／19 | 無 |
| 並行 C3（04-concurrency.sh） | 通過（上限守住 10 條） | 通過（上限守住 10 條） | 無 |
| **基線合計（273 項）** | **270 PASS／3 FAIL** | **267 PASS／6 FAIL** | 僅 R-52／R-82／R-102（F-09 預期） |
| B07 新測試 16 | —（對照庫未跑） | 28／28 | — |
| **全庫合計** | — | **295 PASS／6 FAIL／共 301 項** | — |

- 修復未破壞既有測試：兩庫基線差異僅 R-52／R-82／R-102 三項，皆為 F-09 預期的行為變更
  （對照庫三項皆 PASS、修復庫三項皆 FAIL，見 §6）；其餘 FAIL（R-85、B02-06、B02-11）
  兩庫完全一致，與本次修復無關。
- D2 新上限未擋基線：基線在新上限（35／10／15）下與對照庫（無上限）除上述三項外
  全數一致，證明新數字容納現行基線且留有餘裕。

### 5.3 執行過程備註（誠實記錄）
- `build-ctrl.log` 末尾的量測段首次執行時因量測 SQL 的 GROUP BY 寫法錯誤而報錯退出
  （`column "s.u" must appear in the GROUP BY clause`）；已修正量測 SQL（改以
  `order by c desc limit 1` 取最大值），並在對照庫（基線已跑完、16 號檔未跑的狀態）
  上重跑量測，輸出存於 `measure-ctrl.log`，數值與審查員實測一致。建庫腳本內的
  `measure()` 已同步修正。

## 6. 預期 FAIL／既有問題說明（非本次回歸）

- **R-52／R-82／R-102——F-09 預期的行為變更**：與審查報告 §3 相同判斷。declined→closed
  或從未接受的對話不可評價，舊測試預期與新政策衝突；須協調員按審查報告 §3 建議更新
  03／08／10 號檔。本輪未改共享測試檔。
- **R-85——SECURITY DEFINER 枚舉須更新（D3，P2，不屬本任務）**：修復庫實測 16 個
  （`advance_deletion_job,anonymize_user,avatar_paths_for_user,backfill_favorite_snapshots,cleanup_audit_logs,guard_conversation_daily_limit,guard_message_limit,guard_post_daily_limit,guard_report_daily_limit,handle_new_user,is_user_deletion_in_progress,list_orphan_avatar_prefixes,log_retention_exception_change,mark_avatar_manual_cleaned,mask_contact_on_write,start_deletion_job`），
  與審查報告 §7-D3 的 16 個一致。由協調員在合併時統一更新（不得沿用舊數 15）。
- **B02-06／B02-11——既有問題（D4，P2，不屬本任務）**：兩庫皆 FAIL，與 B07 無關。
  B02-06 為 B02 工作線測試順序／任務狀態問題（F 的刪除任務已 `completed`）；
  B02-11 為跨套件測試帳號順序問題。由協調員／B02 工作線處理。

## 7. 剩餘風險／待辦

- **D2 最終數字待產品確認**：posts 35／reports 10／conversations 15 為以正確量測重定的
  實作值，**未定案**。產品確認後須更新 DECISIONS.md（本輪未改共享文件，待合併文字未寫，
  由協調員／產品確認後處理）。若產品定出不同數字，須同步改 0003／0004 與 16 號檔
  （14a／14b／14c／14d／14e）及並行腳本並重跑。
- **D4 既有問題**：B02-06、B02-11 仍 FAIL（兩庫一致，與 B07 無關），待協調員／B02 工作線處理。
- **D3 枚舉待更新**：R-85 須由協調員合併時以全庫重計為準更新為 16 個。
- **R-52／R-82／R-102 測試檔待更新**：須協調員按審查報告 §3 建議修改預期。
- **遠端尚未套用**：migration 0001–0012（含本輪改動）待使用者批准後套用至 chasing-dev；
  正式套用仍須另行批准。本輪不執行遠端操作。
- **REMOTE TEST REQUIRED（本輪未做 stub 冒充）**：F-10 新邊界（空檔名／遍歷／1024 上限／
  NULL uid）與 F-14 新上限（35／10／15）皆只在本機 PostgreSQL 驗證；遠端套用後須以
  publishable key 直接呼叫抽查拒絕行為，不得因本機通過即標記遠端 PASS。
  其餘沿用審查報告 §8 清單（F-15、F-18、F-09／F-10／F-14 遠端抽查、F-14 並行、
  F-12 T-S0-02、F-10 public schema CREATE 權限）。
- **獨立審查待執行**：本文件為修復層成果，須由不同的獨立審查 Agent 複核；
  修復者不得單獨宣布安全驗收通過。
