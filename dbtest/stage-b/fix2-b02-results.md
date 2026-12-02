# N-R1／N-R2 修復成果 — V02-SEC-06 階段 B 第五波（B02 重審跟進）

> 修復者：第五波修復 Agent（與前面各輪 B02 的修復者及審查者皆為不同 Agent，未參與前面任何一輪 B02 工作）。
> 重審報告：dbtest/stage-b/rereview-b02.md（有條件通過；N-R1、N-R2 為兩項 P3，實際行為安全、不阻擋驗收）。
> 分支 v0.2-accounts-sync，HEAD 經 `git ls-remote` 核對為 `06f76b39`（main `c8bc2b1`）；本輪未碰 main、未合併、未 force push、未推送（只寫工作區檔案，推送由主對話決定）。
> 測試環境：本機 PostgreSQL 17.12（叢集 /var/lib/postgresql/testdata，port 5433，socket /tmp），隔離庫 **chasing_test_fix2_b02** 及對照庫 **chasing_test_fix2_b02_ctrl**（修復者自建；共用庫 chasing_test、此前各輪的庫皆未動）。Migration 以明確清單 **0001–0010** 套用；未跑 dbtest/rebuild-pg17.sh。
> 結論先行：**N-R1、N-R2 皆已修復並經親手驗證**。B02 新測試 23／23 PASS（含 B02-20、B02-21），審查員 21 項探針 21／21 PASS，基線 122／126（FAIL 為前兩輪已知的 R-52／R-82／R-85／R-102，與本輪修復無關）。

## 1. 修改檔案與 SHA

| 檔案 | 改動 | 行數 | 修復後 `git hash-object` SHA | 修復前 SHA（重審報告 §1） |
| --- | --- | --- | --- | --- |
| supabase/migrations/20261202000010_account_deletion_jobs.sql | N-R1 反斜線檢查修正；N-R2 failed 保留 manual_required；兩處註解 | 837（原 816） | `99a003caa8d331b6dff61a27ffb3a65ce88df47e` | `f8431754d706737bd646258a31150b488d4cb4d0` |
| supabase/functions/delete-account/index.ts | N-R2：resumedPending 分支加可到達前提註解（無行為改動） | 719（原 711） | `eb5cc0ba57f1bd62328fa7bad18fac2820a485d0` | `008f9d51a0de7abe44f5f8a3536deeca65bea3b4` |
| dbtest/13-b02-tests.sql | 新增 B02-20（N-R1）、B02-21（N-R2）＋夾具 M／N；檔頭註解更新 | 946（原 837） | `14145c665e04fb24e361ae99f65017d37c71cf27` | `f2115fbc8fe665b61b5e7e6eedd2dcf5d8982ea3` |
| dbtest/stage-b/fix2-b02-build.sh | 新增（建庫腳本，改編自 fix-b02-build.sh，庫名 chasing_test_fix2_b02） | — | `a2ce49eefacad1b4e18ed74df6e056091ea8dbb5` | — |
| dbtest/stage-b/fix2-b02-ctrl-build.sh | 新增（對照庫建庫腳本，庫名 chasing_test_fix2_b02_ctrl） | — | `bc5c4eb93d3f7ce8040de09c04b34e5034c33598` | — |

未改其他檔案：尤其未碰 0008／0009／0011／0012 與任何共享文件；未新增 SECURITY DEFINER 函數（本輪 DB 改動只動 `validate_avatar_path` 一個純格式函數的檢查式與 `advance_deletion_job` 的一個 UPDATE 分支）。

## 2. 修復設計

### 2.1 N-R1（P3）：SQL 版 `validate_avatar_path` 不拒反斜線

- **問題**（重審 §7.1）：0010 第 294 行 `p_path not like '%\%'` 經 `od -c`＋`chr(92)` 校準證實語義為「以 `%` 結尾」，既不匹配反斜線也不匹配 `%`；註解稱「不得含反斜線」與程式碼不符，且與 TS 版（拒反斜線、允 `%`）分歧。此行修復前即存在，非本輪回歸。
- **修復**（0010 `validate_avatar_path`）：刪 `and p_path not like '%\%'`，改為 `and position(chr(92) in p_path) = 0`，附繁體中文註解說明舊模式語義錯誤與 `%` 政策。選 `chr(92)` 而非字面 `'\'` 或正確 LIKE 模式 `'%\\%'` 的理由：`chr(92)` 即反斜線，不依賴 `standard_conforming_strings` 的字面量跳脫設定，在任何設定下語義唯一；且 `position()` 比 LIKE 模式直觀，不會再被誤讀。
- **一致性**：`%` 在 Storage 物件名中無害，兩版皆允許（舊版誤拒結尾為 `%` 的路徑亦隨之修正——該路徑舊版經 SQL `advance` 寫快照會回 `INVALID_AVATAR_PATH`，Edge 即回 500 `JOB_START_FAILED`，屬誤導性錯誤）。TS 版 `validateAvatarPath` 本已拒反斜線、允 `%`，**不需改動**。
- **測試敏感度**：B02-20 在舊版下必 FAIL（重審已實測反斜線回 `true`；結尾 `%` 舊版亦被拒），修復後才通過，測試有效而非空轉。

### 2.2 N-R2（P3）：`start_deletion_job` 恢復點推導的 avatar 分支經 RPC 無法到達

- **問題**（重審 §7.2）：三點實測證實——(a) 非 failed 任務重試一律拋 `DELETION_IN_PROGRESS`；(b) 正常 `stage='avatar'` 的 failed 推進把 `stage_avatar` 蓋為 `failed`，銷毀 CASE 要測試的 `manual_required`；(c) Edge 從不由 pending_manual 推進至 failed。故 F-R1 的 `resumedPending` 分支為死碼，實際行為安全。
- **選項選擇：選 (ii)——以保留失敗前階段的方式修復，使分支可到達。**
  - **不選 (i) 文件化死碼的理由**：轉換表明確允許 `avatar_pending_manual → failed`、恢復 CASE 明確處理 `manual_required`，把該分支標為死碼會讓 DB 契約與程式碼互相矛盾；且未來若 Edge 增加失敗路徑（例如第 6 步稽核確認失敗），會靜默恢復到錯誤步驟（`auth_deleted`，重刪頭像而非跳過刪檔），屬潛伏的語義陷阱。保留信號的成本極低，修掉比文件化更符合本函數既有的設計。
  - **修復**（0010 `advance_deletion_job` 的 UPDATE）：`stage_avatar` 的 CASE 在 `when p_new_status = 'completed' then stage_avatar` 之後、`when p_stage = 'avatar' then p_stage_status` 之前，加一分支：`when p_new_status = 'failed' and stage_avatar = 'manual_required' then 'manual_required'`，附繁體中文註解。與轉 `completed` 時保留 `manual_required` 是**同一設計理由**（人工清理信號不丟失）：`manual_required` 表示「頭像仍待人工清理」，失敗並未使該事實失效，蓋為 `failed` 才是銷毀資訊。
  - **範圍精確性**：該分支只可能在 `avatar_pending_manual → failed` 時觸發（其餘狀態的 `stage_avatar` 不可能是 `manual_required`；`completed` 的 `manual_required` 無出轉換）。其餘階段轉 `failed` 時仍記 `failed`，恢復點由更早已完成的階段推導，不受影響。`start_deletion_job` 的恢復 CASE 本身**不需改動**（已正確處理 `manual_required`），只在其註解加一行前提說明；`index.ts` 的 `resumedPending` 分支邏輯正確，**不需改行為**，只加註解寫明可到達前提（見下）。
  - **誠實的到達邊界（本修復的極限）**：本修復使 DB 層分支經 RPC **可到達**（B02-21 證明：`avatar_pending_manual → failed → 同一鍵重試` 回 `avatar_pending_manual`）。但現行 Edge **沒有任何路徑**會把 `avatar_pending_manual` 推進至 failed——第 5 步轉人工後同一呼叫即進第 6 步完成任務；第 5–6 步之間崩潰而殘留 `avatar_pending_manual` 的任務，重試仍得 `DELETION_IN_PROGRESS`，須走管理員 `mark_avatar_manual_cleaned` 路徑（既有設計，見 B02-09）。因此 Edge `resumedPending` 分支的**生產觸發條件目前仍不存在**；觸發者只可能是直接 RPC 或日後 Edge 失敗路徑。修復消除的是 DB 層的不可到達性，不是憑空創造一個 Edge 觸發器——`index.ts` 的新增註解已把這一點寫明，分支本身為該情形的正確處理，不得刪除。
- **測試敏感度**：B02-21 在舊版下必 FAIL（重審探針 rrx-pending-manual-resume 已實測重試回 `auth_deleted`），修復後才通過。

## 3. 新增測試

- **B02-20（N-R1）**：夾具 M=`16161616-…`（新帳號，不動 E–L 既有夾具）。函數層：`chr(92)` 構造的真實反斜線檔名須拒；`%` 檔名（中段 `a%b.jpg`、結尾 `a%.jpg`、`100%.jpg`）須通過。advance 層：反斜線快照須回 `INVALID_AVATAR_PATH` 且任務狀態不變；`%` 快照須寫入成功。
- **B02-21（N-R2）**：夾具 N=`17171717-…`（新帳號）。推進至 `avatar_pending_manual`（快照 1 條，`stage_avatar='manual_required'`）→ 再失敗一次（`avatar_pending_manual → failed`，模擬第 6 步稽核確認失敗）→ 斷言轉 failed 後 `stage_avatar` 仍為 `manual_required`（舊版會被蓋為 `failed`）→ 同一鍵重試恢復為 `avatar_pending_manual`（`resumed=true`、`attempts=2`、快照 1 條仍在）→ 經 Edge 第 6 步路徑推進至 `completed`，階段保持 `manual_required`。

## 4. 測試結果

測試庫：隔離庫 `chasing_test_fix2_b02`（PG 17.12，port 5433，socket /tmp），建庫腳本 `dbtest/stage-b/fix2-b02-build.sh`（明確清單 0001–0010＋00-setup／00b／02a／02b／03b）；基線以 rebuild-pg17.sh 的身份執行（03／07／08／09／10 以 tester，03c／05／06 以 service_role）。

### 4.1 新測試 dbtest/13-b02-tests.sql：22／22 PASS（檔內）＋ B02-08 PASS

| 編號 | 結果 |
| --- | --- |
| B02-01～B02-07、B02-06b | PASS（與重審一致） |
| B02-08（雙會話並行競態，b02-race.sh 複本執行，僅改 LOGDIR／庫名，未覆蓋前輪日誌） | PASS（會話 1 建任務成功，會話 2 以 DELETION_IN_PROGRESS 被拒；S 的任務僅 1 筆） |
| B02-09～B02-16、B02-12b | PASS（與重審一致） |
| B02-17（F-R1：快照 survives failed→resume，可被重讀） | PASS |
| B02-18（F-R2：三種失敗三種互異錯誤碼） | PASS |
| B02-19（F-R5：拒絕檔名 .／..／...，正常檔名通過） | PASS |
| B02-20（N-R1：反斜線拒、% 允，函數層＋advance 層） | PASS |
| B02-21（N-R2：pending_manual → failed 後 manual_required 保留，重試恢復為 avatar_pending_manual） | PASS |

合計 B02 新測試 **23／23 PASS**。原始輸出：`dbtest/stage-b/fix2-b02-13.log`；競態日誌：`dbtest/stage-b/fix2-b02-race-{pre,s1,s2}.log`；匯總：`dbtest/stage-b/fix2-b02-final.log`。

### 4.2 審查員 21 項探針重現：21／21 PASS

探針檔 `dbtest/stage-b/b02-review-probes.sql`（sed 複本，僅改庫名為對照庫，探針內容未改），輸出 `dbtest/stage-b/fix2-b02-probes.log`：forge-avatar-via-advance、traversal-avatar-via-advance、forge-no-state-change、advance-clean-path、manual-clean-wrong-state、reauth 四項、start 三項、replay-completed、tester 六項、anon 兩項，全部 PASS。

### 4.3 基線回歸套件

| 套件 | 本輪結果（對照庫，標準順序） | 前兩輪結果 |
| --- | --- | --- |
| 03 RLS＋03c（R-01～R-55＋R-46b，實 54 項） | 53／54 PASS，僅 R-52 FAIL | 53／54，僅 R-52 ✓ |
| 05 授權（G-01～G-09） | 9／9 PASS | 9／9 ✓ |
| 06 S0（S0-00～S0-08） | 9／9 PASS | 9／9 ✓ |
| 07 S2（R-56～R-70） | 15／15 PASS | 15／15 ✓ |
| 08 第 6 輪（R-71～R-85、G-10～G-14） | 18／20 PASS，FAIL 為 R-82、R-85 | 18／20，R-82、R-85 ✓ |
| 09 第 6 輪第二輪（R-86～R-90、G-15～G-16） | 7／7 PASS | 7／7 ✓ |
| 10 第 6 輪第三輪（R-91～R-102） | 11／12 PASS，僅 R-102 FAIL | 11／12，僅 R-102 ✓ |
| 04 並行（C3 訊息上限） | PASS（10 條守住，第二會話被拒） | PASS ✓ |

合計 **122／126 PASS**，FAIL 為 R-52／R-82／R-102／R-85，與前兩輪**完全一致**。四項失敗成因皆與本輪修復無關（見 §5）。

### 4.4 執行順序對照實驗：R-35／R-88 的假性失敗（已排除為回歸）

- 本輪第一個庫（`chasing_test_fix2_b02`）先跑 13 號測試、後跑基線時，基線為 120／126，多出 R-35 與 R-88 兩項 FAIL。經查皆為**執行順序造成的既有夾具污染，與本輪修復無關**：
  - R-35：斷言管理員讀 `audit_log` 為 1 筆；13 號測試（B02-09／B02-12）先寫入稽核列，計數變為 3 筆。
  - R-88：INSERT 路徑先 `insert into auth.users ('55555555-…', …)`；13 號測試已建 E 帳號且帶刪除任務，報 `duplicate key value violates unique constraint "users_pkey"`；其例外處理還會刪 E 的 auth.users 列。E 為 13 號檔自始即有的夾具，與本輪新增的 M／N 無關。
- **對照證明**：另建對照庫 `chasing_test_fix2_b02_ctrl`，以重審同款順序（基線先、13 後）重跑全部套件：基線回 122／126（FAIL 僅 R-52／R-82／R-85／R-102），13 號檔 22／22 PASS，B02-08 PASS，探針 21／21 PASS。§4.1–4.3 的數字以對照庫為準；第一個庫的 13 號檔（22／22）與競態（PASS）結果亦與對照庫一致。
- 教訓（供後續輪次）：基線與 13 號測試共用同一庫時，**須先跑基線、後跑 13**（重審的順序），否則 R-35／R-88 會假性失敗；13 號測試本身在兩種順序下皆全過。

### 4.5 Edge Function 語法檢查

- `deno check`：**NOT RUN**（本機無 deno，與前輪記錄一致，不冒充）。
- 另做：Node 24 內建 `module.stripTypeScriptTypes` 去型別後以 `vm.SourceTextModule` 構造解析（`--experimental-vm-modules`，不連結 import），**語法通過**（去型別後 25,903 字元，前輪為 25,540 字元，差值為本輪新增的 8 行註解）。此檢查僅證明檔案可解析，不等同 `deno check`（無型別檢查、無 `jsr:@supabase/supabase-js@2` 解析、無 Deno API 檢查）。日誌：`dbtest/stage-b/fix2-b02-ts-check.log`。部署前仍須以 `deno check` 驗證。

## 5. 基線 FAIL 說明（與前輪一致，未解、非本輪範圍）

- R-52／R-82／R-102：`reviews` INSERT 被 RLS 拒絕（migration 0004 的 reviews INSERT 政策要求 `c.was_accepted`，測試期望仍按舊的寬鬆政策撰寫）。重審 §2.3 已確認成因；本輪未改 0003／0004 與基線測試檔。
- R-85：SECURITY DEFINER 函數清單不符——實測 13 個（0001–0010 範圍），預期清單未更新；本輪未新增 SECURITY DEFINER 函數。注意：重審 §2.4 指出合併時須按 0001–0012 的實測清單（16 個）更新，此處 13 個是 0001–0010 範圍的數字（0011／0012 的 6 個未計入本輪建庫範圍，扣掉重疊的 `guard_*` 等函數後為 13 個），兩者並不矛盾。

## 6. 剩餘風險與未驗證項

1. **Edge 端到端仍須遠端實測（REMOTE TEST REQUIRED）**：`storage.remove` 是否確實以快照路徑被呼叫、快照讀不到分支是否轉 `avatar_pending_manual`、F-R1 端到端重試、`deno check`——本地皆無法執行，不得因本輪通過而標記為已驗證。
2. **N-R2 的到達邊界**（見 §2.2）：DB 層分支已可到達，但現行 Edge 無任何路徑會產生 `avatar_pending_manual → failed` 的任務；第 5–6 步之間崩潰的殘留任務仍走管理員 `mark_avatar_manual_cleaned` 路徑。若日後 Edge 要讓該分支在生產中真正被觸發，須另設計一條失敗路徑（例如第 6 步稽核確認失敗時轉 failed，而非僅回錯誤），屬 A02 後續設計，不在本輪範圍。
3. **N-R2 的 `avatar_cleaned` 恢復分支同樣不可到達**：恢復 CASE 的 `stage_avatar = 'done' → 'avatar_cleaned'` 分支亦無法經 RPC 到達（轉換表無 `avatar_cleaned → failed`；`stage_avatar='done'` 的任務只可能處於 `avatar_cleaned` 或 `completed`，皆不能轉 failed）。該分支是防禦性代碼、實際行為安全（失敗任務不可能帶著 `done` 的頭像階段），本輪未動；若協調員要求一併處理，建議同樣文件化而非硬改轉換表（允許 `avatar_cleaned → failed` 會擴大狀態機，須另行設計）。
4. **R-52／R-82／R-102 與 R-85**（見 §5）：仍待協調員定案（更新測試期望／清單，或調整政策／夾具）。
5. **基線執行順序敏感**（見 §4.4）：R-35／R-88 在「13 先、基線後」的順序下假性失敗，後續輪次須維持「基線先、13 後」的順序，或將 13 與基線分庫執行。

## 附錄：本輪產物與日誌位置

- 本報告：dbtest/stage-b/fix2-b02-results.md
- 建庫腳本：dbtest/stage-b/fix2-b02-build.sh、dbtest/stage-b/fix2-b02-ctrl-build.sh；建庫日誌：dbtest/stage-b/fix2-b02-build.log、dbtest/stage-b/fix2-b02-ctrl-build.log（建庫複本在 /tmp/fix2-b02／/tmp/fix2-b02-ctrl，VM 更換即消失，正式證據以本報告與 dbtest/stage-b 下的日誌為準）
- 13 號測試輸出：dbtest/stage-b/fix2-b02-13.log（主庫）、dbtest/stage-b/fix2-b02-ctrl-13.log（對照庫）；競態日誌：dbtest/stage-b/fix2-b02-race-{pre,s1,s2}.log、dbtest/stage-b/fix2-b02-ctrl-race-{pre,s1,s2}.log
- 基線日誌：dbtest/stage-b/fix2-b02-base-{03,03c,04,05,06,07,08,09,10}.log（主庫，13 先跑）、dbtest/stage-b/fix2-b02-ctrl-base-{03,03c,04,05,06,07,08,09,10}.log（對照庫，基線先跑）
- 探針輸出：dbtest/stage-b/fix2-b02-probes.log（對照庫，21／21 PASS）
- 匯總：dbtest/stage-b/fix2-b02-final.log（B02 23 項＋探針 21 項＋基線 122／126，以對照庫為準）
- TS 語法檢查：dbtest/stage-b/fix2-b02-ts-check.log；檢查腳本在 /tmp/fix2-b02/ts-check.mjs（臨時檔，VM 更換即消失）
- 隔離庫：chasing_test_fix2_b02、chasing_test_fix2_b02_ctrl（PG 17.12，port 5433，socket /tmp；與 chasing_test 及前輪各庫分離；VM 更換即消失，正式證據以本報告與上述日誌檔為準）
- 未執行的測試：`deno check`（NOT RUN，本機無 deno）、Edge Function 遠端部署與端到端刪除重試（REMOTE TEST REQUIRED）
- 未修改的檔案：除 §1 所列三個實作／測試檔與新增的建庫腳本、日誌、報告外，本輪未修改任何檔案；未改 0008／0009／0011／0012，未改共享文件。
