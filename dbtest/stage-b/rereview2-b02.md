# B02 定向重審報告（第二輪）— N-R1／N-R2 第五波修復

> 重審者：第五波定向重審 Agent（與前面各輪 B02 的修復者及審查者皆為不同 Agent，未參與前面任何一輪 B02 的工作）。
> 重審對象：分支 v0.2-accounts-sync；工作區 `~/workspace/dev/chasing/v0.2`（本機無 `.git`，HEAD `06f76b39` 未能於本輪以 `git ls-remote` 重驗，沿用前輪核對結果，見 §1 限制）。
> 原重審報告：dbtest/stage-b/rereview-b02.md（有條件通過；N-R1、N-R2 為兩項 P3）。
> 第五波修復成果：dbtest/stage-b/fix2-b02-results.md。
> 重審環境：本機 PostgreSQL 17.12（叢集 /var/lib/postgresql/testdata，port 5433，socket /tmp），隔離庫 **chasing_test_rerev2_b02**（重審者自建；共用庫 chasing_test、前輪各庫皆未動）。Migration 以明確清單 **0001–0010** 套用（與修復者範圍一致；未跑 dbtest/rebuild-pg17.sh）。
> 重審過程未修改任何實作檔案、未改共享文件；探針只寫入隔離庫的自建表（public.rerev2_probe）與 /tmp/rerev2-b02/ 下的檔案；競態腳本以複本執行，未覆蓋修復者的日誌。
> 結論先行：**通過**（見 §8）。N-R1、N-R2 皆已修復並經親手驗證結案；未發現新缺陷。

## 1. SHA 核對

| 檔案 | 修復成果文件所列 SHA | 重審者實測 `git hash-object` | 一致 |
| --- | --- | --- | --- |
| supabase/migrations/20261202000010_account_deletion_jobs.sql（837 行） | `99a003caa8d331b6dff61a27ffb3a65ce88df47e` | `99a003caa8d331b6dff61a27ffb3a65ce88df47e` | ✓ |
| supabase/functions/delete-account/index.ts（719 行） | `eb5cc0ba57f1bd62328fa7bad18fac2820a485d0` | `eb5cc0ba57f1bd62328fa7bad18fac2820a485d0` | ✓ |
| dbtest/13-b02-tests.sql（946 行） | `14145c665e04fb24e361ae99f65017d37c71cf27` | `14145c665e04fb24e361ae99f65017d37c71cf27` | ✓ |

三項 SHA 全部一致。修復前 SHA 亦與重審報告 §1 一致（0010 `f8431754…`、index.ts `008f9d51…`、13 號檔 `f2115fbc…`，見修復成果文件 §1）。

**限制**：本機工作區 `~/workspace/dev/chasing` 非 git 倉庫（`git rev-parse` 報 not a git repository），本輪無法以 `git ls-remote` 重驗遠端 HEAD `06f76b39`／main `c8bc2b1`；SHA 核對以工作區檔案為準，前輪已核對的 HEAD 沿用、不冒充為本輪重驗。

## 2. 親手重跑結果

執行順序：全新隔離庫 → 基線抽查（§2.2）→ 13 號測試（§2.1）→ 競態 B02-08 → 自建探針（§3／§4）→ 舊版對照（§5）。基線先、13 後，避開修復者 §4.4 所述的 R-35／R-88 順序污染。

### 2.1 新測試 dbtest/13-b02-tests.sql：22／22 PASS（檔內）＋ B02-08 PASS

輸出 dbtest/stage-b/rereview2-b02-13.log（執行身份 service_role，依檔頭說明）。

| 編號 | 結果（重審者重跑） |
| --- | --- |
| B02-01 再驗證過期／缺失／未來皆 REAUTH_REQUIRED | PASS |
| B02-02 建立任務 started／attempts=1 | PASS |
| B02-03 非法轉換／狀態衝突／階段不一致皆拒，狀態不變 | PASS |
| B02-04 完整推進至 completed，四階段 done、時間戳齊全、頭像快照 2 條 | PASS |
| B02-05 同一冪等鍵重放回 completed、不建新任務 | PASS |
| B02-06 刪除進行中寫入被拒，他人寫入不受影響，錯誤訊息無結構資訊 | PASS |
| B02-06b service_role 豁免 | PASS |
| B02-07 不同冪等鍵並行請求 DELETION_IN_PROGRESS | PASS |
| B02-09 失敗→同一鍵重試→頭像轉人工→手動清理完成（錯誤碼保留、稽核 1 筆） | PASS |
| B02-10 重試有界（MAX_ATTEMPTS_EXCEEDED／AVATAR_MAX_ATTEMPTS_EXCEEDED） | PASS |
| B02-11 頭像路徑驗證／伺服器端派生／孤兒前綴／非 service_role 被拒 | PASS |
| B02-12 F-12 本地模擬（無金鑰拒絕、殘留帖子處理、假名稽核、重複 anonymize 信號） | PASS |
| B02-12b 殘留 JWT 寫入被 DB 守衛擋下 | PASS |
| B02-13 Auth 刪除不受任務列阻擋，刪後任務列留存 | PASS |
| B02-14 普通使用者讀任務表 0 列、查他人回 false、tester 呼叫 RPC 42501 | PASS |
| B02-15 advance 任務不存在 JOB_NOT_FOUND／使用者不符 USER_MISMATCH | PASS |
| B02-16 failed 終態不得再 advance（STATUS_CONFLICT） | PASS |
| B02-17 F-R1 DB 層前提：J 失敗→重試恢復 auth_deleted，快照 1 條仍在、可被 service_role 重讀；K 空快照對照 | PASS |
| B02-18 F-R2 DB 層契約：三種失敗三種互異錯誤碼 | PASS |
| B02-19 F-R5：拒絕檔名 `.`／`..`／`...`，正常檔名通過 | PASS |
| **B02-20 N-R1：反斜線拒、`%` 允（函數層＋advance 層）** | **PASS** |
| **B02-21 N-R2：pending_manual → failed 後 manual_required 保留，重試恢復為 avatar_pending_manual** | **PASS** |

B02-08（雙會話並行競態）：以 `dbtest/stage-b/b02-race.sh` 的**複本**執行（僅改 LOGDIR 為 /tmp/rerev2-b02，腳本本體不變；日誌已複回 dbtest/stage-b/rereview2-b02-race-{pre,s1,s2}.log）。結果 PASS：會話 1 建任務成功（started），會話 2 以 `DELETION_IN_PROGRESS` 被拒，S 的任務僅 1 筆。
合計 B02 新測試 **23／23 PASS**，與修復者結論一致。

### 2.2 基線抽查（同一隔離庫，0001–0010 套用後，基線先跑；執行身份與 rebuild-pg17.sh 一致）

| 套件 | 重審者重跑結果 | 修復者所列 |
| --- | --- | --- |
| 03 RLS＋03c（R-01～R-55＋R-46b，實 54 項） | **53／54 PASS，僅 R-52 FAIL** | 53／54，僅 R-52 ✓ |
| 05 授權（G-01～G-09） | **9／9 PASS** | 9／9 ✓ |
| 06 S0（S0-00～S0-08） | **9／9 PASS** | 9／9 ✓ |

R-52 失敗訊息為 reviews INSERT 被 RLS 拒絕（`new row violates row-level security policy for table "reviews"`），與前兩輪已知的成因一致（migration 0004 的 reviews INSERT 政策要求 `c.was_accepted`，測試期望仍按舊的寬鬆政策撰寫），與本輪修復無關。本輪依任務範圍僅抽查 03／05／06，未全量重跑 07／08／09／10／04——該等套件不在本次定向範圍內，標 NOT RUN（非 PASS），見 §7。

## 3. 重審者自己的 N-R1 探針：SQL／TS 對照 16／16 一致

探針檔 dbtest/stage-b/rereview2-b02-my-probes.sql（結果寫入隔離庫 `public.rerev2_probe`），輸出 dbtest/stage-b/rereview2-b02-myprobes.log。SQL 側以 `chr(92)` 構造真實反斜線；TS 側自 `/tmp/rerev2-b02/ts-check.mjs`：從 index.ts 原文擷取 `validateAvatarPath` 函數本體（不手抄），以 Node 內建 `module.stripTypeScriptTypes` 去型別後執行，同一組檔名比對，輸出 dbtest/stage-b/rereview2-b02-ts-check.log。

| 檔名 | SQL 版 | TS 版 | 一致 |
| --- | --- | --- | --- |
| 反斜線開頭 `\a.jpg` | 拒 | 拒 | ✓ |
| 反斜線中間 `a\b.jpg` | 拒 | 拒 | ✓ |
| 反斜線結尾 `a.jpg\` | 拒 | 拒 | ✓ |
| 連續兩個反斜線 `a\\b.jpg` | 拒 | 拒 | ✓ |
| 多個反斜線 `a\b\c.jpg` | 拒 | 拒 | ✓ |
| `%` 開頭 `%a.jpg` | 允 | 允 | ✓ |
| `%` 中間 `a%b.jpg` | 允 | 允 | ✓ |
| `%` 結尾 `a.jpg%` | 允 | 允 | ✓ |
| 單獨 `%` | 允 | 允 | ✓ |
| `100%.jpg` | 允 | 允 | ✓ |
| 對照 `avatar.jpg` | 允 | 允 | ✓ |
| 對照 `.`／`..` | 拒 | 拒 | ✓ |
| 對照巢狀 `a/b.jpg` | 拒 | 拒 | ✓ |
| 對照首尾空白 ` a.jpg`／`a.jpg ` | 拒 | 拒 | ✓ |

SQL 16／16、TS 16／16，兩版對同一組路徑的判定**完全一致**。另以 TS 額外驗證他人前綴與空檔名皆拒（與 SQL 一致）。N-R1 的分歧已消除：SQL 版現以 `position(chr(92) in p_path) = 0` 檢查（0010 第 300 行，附繁體中文註解說明舊 LIKE 模式語義錯誤與 `%` 政策），不依賴字面量跳脫設定。

## 4. 重審者自己的 N-R2 探針：獨立夾具重驗＋其他轉換抽查

探針同 §3 檔案（Q1–Q5）＋修正檔 dbtest/stage-b/rereview2-b02-my-probes-correction.sql（Q3b／Q4b），輸出 dbtest/stage-b/rereview2-b02-myprobes-correction.log。合計 33 項中 31 PASS；其餘 2 項為首版探針預期寫錯（見 §4.2，屬探針錯誤、非實作缺陷，已以新夾具修正重驗通過）。

### 4.1 N-R2 核心（獨立夾具 Q1，`32323232-…`，與 B02-21 的 N 夾具不同）

| 探針 | 結果 |
| --- | --- |
| nr2-q1-retain：`avatar_pending_manual → failed` 後 `stage_avatar` 仍為 `manual_required` | PASS |
| nr2-q1-resume：同一鍵重試恢復為 `avatar_pending_manual`（`resumed=true`、`attempts=2`） | PASS |
| nr2-q1-snapshot：重試恢復後快照 1 條仍在 | PASS |
| nr2-q1-complete：恢復後推進至 `completed`，`stage_avatar` 保持 `manual_required` | PASS |

DB 層分支經 RPC **可到達**，與 B02-21 的結論互相獨立印證。

### 4.2 其他狀態轉換抽查（未破壞）

| 探針 | 結果 |
| --- | --- |
| nr2-q2-completed：`avatar_cleaned → completed`，`stage_avatar` 保持 `done` | PASS |
| nr2-q3-failed-stage：`auth_deleted → failed`（auth 步驟失敗）後 `stage_avatar` 仍為 `pending`（未被誤寫 `manual_required`） | PASS |
| nr2-q3b-resume（修正後）：同一鍵重試恢復為 `anonymized`，重跑 auth 步後可推進至 `completed` | PASS |
| nr2-q4-failed-stage：`anonymized → failed`（anonymize 步驟失敗）後 `stage_avatar` 仍為 `pending` | PASS |
| nr2-q4b-resume（修正後）：同一鍵重試恢復為 `sessions_revoked`，重跑 anonymize 步後可推進至 `completed` | PASS |
| nr2-q5-failed-stage／nr2-q5-resume：`started → failed` 後 `stage_avatar` 仍為 `pending`，重試恢復為 `started` | PASS |

**首版探針的兩項 FAIL（據實記錄，非實作缺陷）**：首版 nr2-q3-resume 預期 `auth_deleted`、nr2-q4-resume 預期 `anonymized`，實測分別回 `anonymized`、`sessions_revoked`。經核對 `start_deletion_job` 恢復 CASE（0010 第 447–455 行）與 B02-09 註解（sessions 步驟失敗後「恢復到 started（各階段皆未完成）」），恢復點按「最後一個 `done` 的階段」推導：失敗的那一步其階段會被 advance 記為 `failed`，故重試回到上一個已完成步驟、重跑失敗步驟——Q3 的 auth 步失敗（`stage_auth='failed'`）應回 `anonymized`，Q4 的 anonymize 步失敗（`stage_anonymize='failed'`）應回 `sessions_revoked`。首版預期誤把「失敗前狀態」當恢復點。修正檔以新夾具 Q3b／Q4b 按正確預期重跑，皆 PASS，且兩者重跑失敗步驟後皆可推進至 `completed`。原兩項 FAIL 保留於 `rerev2_probe` 表中備查，不塗改。

新分支的範圍精確性亦得證：只有 `stage_avatar` 原為 `manual_required` 時轉 failed 才保留該值；其餘階段轉 failed 時 `stage_avatar` 皆維持原值（`pending`），未被誤寫。

## 5. 舊版對照：B02-20／B02-21 在舊版下確實 FAIL（非空轉）

重建方法：取現行 0010，僅還原兩處功能改動——第 300 行改回 `and p_path not like '%\%'`、刪除第 676 行 `when p_new_status = 'failed' and stage_avatar = 'manual_required' then 'manual_required'`——其餘（含兩處繁體中文註解）不動。`diff` 證實與現行檔僅此 2 行差異；還原檔 SHA `822c0ed8b791b8cf6982ab9a7f800512cf932158`（與修復前原檔 SHA `f8431754…` 不同，因註解未還原——僅功能行還原，行為即為舊版行為）。以該檔建對照庫 **chasing_test_rerev2_b02_old**（0001–0009 同現行，僅 0010 為還原版），跑同一份 13 號測試：

| 對照庫 13 號測試 | 結果 |
| --- | --- |
| B02-20 | **FAIL**——「含反斜線的檔名未被拒絕」（舊版 LIKE 語義） |
| B02-21 | **FAIL**——「轉 failed 後人工清理信號遺失：status=failed，stage_avatar=failed」 |
| 其餘 B02-01～B02-19 | 全部 PASS |

對照庫合計 20／22，恰為 B02-20／B02-21 兩項 FAIL；新版庫 22／22。兩項新測試在舊版下必敗、新版下才通過，**測試有效、非空轉**。輸出 dbtest/stage-b/rereview2-b02-old-13.log，建庫日誌 dbtest/stage-b/rereview2-b02-old-build.log。

## 6. 修復者誠實邊界核對（任務第 5 項）

| 修復者主張 | 重審核對 |
| --- | --- |
| DB 層分支現可到達 | **準確**。B02-21（13 號檔）＋ §4.1 獨立夾具 Q1 皆以純 RPC 證明 `avatar_pending_manual → failed → 同一鍵重試` 回 `avatar_pending_manual`。 |
| 現行 Edge 無路徑產生該狀態 | **準確**。靜讀 index.ts 全部 `advance` 呼叫端：轉 failed 的只有三處——第 473 行（`started → failed`，sessions 步）、第 522 行（`sessions_revoked → failed`，anonymize 步）、第 563 行（`anonymized → failed`，auth 步）；無任何呼叫以 `avatar_pending_manual` 為預期狀態轉 failed。第 702 行完成推進以變數 `status`（`avatar_pending_manual`／`avatar_cleaned` → `completed`），非失敗路徑。第 5–6 步之間崩潰的殘留任務仍走管理員 `mark_avatar_manual_cleaned` 路徑（既有設計）。index.ts 的 `resumedPending` 分支（第 588–599 行）邏輯正確，新增註解已寫明此邊界，分支本身為直接 RPC／日後 Edge 失敗路徑的正確處理，不得刪除。 |
| `stage_avatar='done'` 分支未動 | **準確**。恢復 CASE 的 `when stage_avatar = 'done' then 'avatar_cleaned'`（第 448 行）仍在；advance 的 `completed` 分支（`when p_new_status = 'completed' then stage_avatar`）未改；新增的 failed 分支只在 `stage_avatar = 'manual_required'` 時觸發，`done` 不受影響。與修復者 §6.3 一致：`avatar_cleaned` 恢復分支同樣無法經 RPC 到達（轉換表無 `avatar_cleaned → failed`），屬防禦性代碼、實際行為安全，本輪未動。 |
| TS 版不需改動 | **準確**。§3 對照證明 TS 版 `validateAvatarPath` 本已拒反斜線、允 `%`，與修復後 SQL 版完全一致；index.ts 本輪只有 8 行註解新增（去型別後 25,903 字元，與修復者數字一致，見 §7）。 |

## 7. 其他檢查與未執行項

- **TS 語法檢查**：Node 24 內建 `module.stripTypeScriptTypes` 去型別後以 `vm.SourceTextModule` 解析 index.ts 全文（`--experimental-vm-modules`，不連結 import），**語法通過**（去型別後 25,903 字元，與修復者一致）。此檢查僅證明檔案可解析，不等同 `deno check`。輸出 dbtest/stage-b/rereview2-b02-ts-check.log。
- **`deno check`：NOT RUN**（本機無 deno，與前輪記錄一致，不冒充）。部署前仍須以 `deno check` 驗證。
- **Edge Function 端到端：REMOTE TEST REQUIRED**（本地無法執行 Edge Function：`storage.remove` 是否確實以快照路徑被呼叫、快照讀不到分支是否轉 `avatar_pending_manual`、F-R1 端到端重試——皆須遠端套用 migration＋部署後實測，不得因本輪通過而標記為已驗證）。
- **基線 07／08／09／10／04：NOT RUN**（本輪任務範圍僅抽查 03／05／06；修復者對照庫已跑全量 122／126，本輪不重複全量，僅確認抽查範圍無新回歸）。
- **原審查員 21 項探針：NOT RUN**（本輪定向範圍未要求；修復者已於對照庫重現 21／21 PASS，本輪以自建探針 §3／§4 替代重驗）。

## 8. 缺陷結案表與整體驗收建議

| 缺陷 | 原嚴重度 | 重審結論 |
| --- | --- | --- |
| N-R1 SQL 版 `validate_avatar_path` 不拒反斜線 | P3 | **結案**：改為 `position(chr(92))` 檢查；SQL／TS 兩版 16 組路徑判定完全一致（§3）；舊版對照證實 B02-20 在舊版下 FAIL（§5）。 |
| N-R2 恢復點推導的 avatar 分支經 RPC 無法到達 | P3 | **結案**：advance 轉 failed 時保留 `manual_required`；DB 層分支經 RPC 可到達（B02-21＋獨立夾具 Q1，§4.1）；其他轉換未破壞（§4.2）；舊版對照證實 B02-21 在舊版下 FAIL（§5）。修復者對「現行 Edge 仍無觸發路徑」的誠實邊界核對準確（§6）。 |

**整體驗收建議：通過。**

理由：
- 兩項 P3 皆已修復並經親手驗證結案：B02 新測試 23／23 PASS（含 B02-20、B02-21 與競態 B02-08）；自建探針 N-R1 對照 16／16 一致、N-R2 核心 4／4＋回歸抽查 9／9（修正後）通過；舊版對照 20／22、恰為兩項新測試 FAIL，證明測試非空轉。
- 基線抽查 03（53／54，僅已知 R-52）、05（9／9）、06（9／9）與修復者一致，無新回歸。
- 本輪未發現新缺陷；首版探針的 2 項 FAIL 經查為探針預期寫錯，已修正重驗通過（§4.2），不列為缺陷。
- 保留條件與前輪相同：(1) R-52（及未於本輪重跑的 R-82／R-85／R-102）仍待協調員定案測試期望／清單更新；(2) 正式部署與端到端驗收仍須遠端實測（`deno check`、F-R1 端到端重試、`storage.remove` 實際呼叫、快照讀不到分支轉人工）——本地皆無法執行，一律維持 REMOTE TEST REQUIRED。

## 附錄：重審產物與日誌位置

- 本報告：dbtest/stage-b/rereview2-b02.md
- 建庫腳本為 /tmp/rerev2-b02/build.sh（改編自 fix2-b02-ctrl-build.sh，庫名 chasing_test_rerev2_b02）；建庫日誌：dbtest/stage-b/rereview2-b02-build.log
- 13 號測試輸出：dbtest/stage-b/rereview2-b02-13.log；競態日誌：dbtest/stage-b/rereview2-b02-race-{pre,s1,s2}.log
- 基線抽查日誌：dbtest/stage-b/rereview2-b02-base-{03,03c,05,06}.log
- 重審者新探針：dbtest/stage-b/rereview2-b02-my-probes.sql、rereview2-b02-my-probes-correction.sql；輸出：dbtest/stage-b/rereview2-b02-myprobes.log、rereview2-b02-myprobes-correction.log；TS 對照腳本在 /tmp/rerev2-b02/ts-check.mjs，輸出 dbtest/stage-b/rereview2-b02-ts-check.log
- 舊版對照：還原版 0010 在 /tmp/rerev2-b02-old/migrations/（僅 2 行功能還原，見 §5）；建庫日誌 dbtest/stage-b/rereview2-b02-old-build.log；測試輸出 dbtest/stage-b/rereview2-b02-old-13.log
- 隔離庫：chasing_test_rerev2_b02、chasing_test_rerev2_b02_old（PG 17.12，port 5433，socket /tmp；與 chasing_test 及前輪各庫分離；VM 更換即消失，正式證據以本報告與上述日誌檔為準）
- 未執行的測試：`deno check`（NOT RUN，本機無 deno）、Edge Function 遠端部署與端到端刪除重試（REMOTE TEST REQUIRED）、基線 07／08／09／10／04 與原審查員 21 項探針（NOT RUN，不在本輪定向範圍內）
- 未修改的檔案：本輪未修改任何實作檔案；新增檔案僅為本報告與上述 `rereview2-b02-*` 日誌／探針檔（dbtest/stage-b/ 下的新檔）。
