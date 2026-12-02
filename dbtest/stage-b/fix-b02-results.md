# F-R1～F-R5 修復成果文件 — V02-SEC-06 階段 B 第三波（B02＋B03 審查修復）

> 任務：修復獨立審查報告 `dbtest/stage-b/review-b02.md` 的 5 項缺陷
> （F-R1 P1 阻擋項＋F-R2～F-R5 P3）。修復者為第三波新 Agent，
> 與第一層修復者及第二層審查者皆不同人。
> 分支 v0.2-accounts-sync，HEAD 經 `git ls-remote` 核對為
> `06f76b39`（main `c8bc2b1`）；本輪未推送、不碰 main、不合併、不 force push。
> 測試環境：本機 PostgreSQL 17.12，隔離庫 `chasing_test_fix_b02`
> （port 5433，socket /tmp）；共用庫 `chasing_test` 未動；
> 未跑 `dbtest/rebuild-pg17.sh`；migration 以明確清單 0001–0010 套用。

## 0. 結論先行

- F-R1（P1）已修復：重試入口重讀任務列頭像快照；快照讀不到／不可用時
  轉 `avatar_pending_manual` 並留稽核，絕不靜默視為無頭像。
- F-R2／F-R3／F-R5 已修復；F-R4 已修復（B02-08 證據改放正式目錄）。
- 新測試 21／21 PASS（13 號檔內 20 項＋B02-08 雙會話競態 1 項）；
  審查員 21 項探針重現 21／21 PASS；並行 C3 測試 PASS。
- 基線 122／126，FAIL 為 R-52／R-82／R-102／R-85——與**原版 0010
  的對照庫完全相同**（見 §5.2），屬修復前即存在的失敗，非本輪回歸；
  其中 R-52／R-82／R-102 為 0004 政策與測試期望不一致（見 §5.3），
  不屬本輪修復範圍，未改 0003／0004。
- 未新增 SECURITY DEFINER 函數；未動 0008／0009／0011／0012 與共享文件。
- Edge Function 端到端重試仍須遠端實測（REMOTE TEST REQUIRED，見 §6）；
  `deno check` 本輪 NOT RUN（本機無 deno）。

## 1. 改了哪些檔案

| 檔案 | 性質 | git hash-object SHA（修復後） | 行數 |
| --- | --- | --- | --- |
| supabase/functions/delete-account/index.ts | 修改（F-R1／F-R2／F-R3＋F-R5 TS 對照） | `008f9d51a0de7abe44f5f8a3536deeca65bea3b4` | 711（原 610） |
| supabase/migrations/20261202000010_account_deletion_jobs.sql | 修改（僅 F-R5 的 validate_avatar_path） | `f8431754d706737bd646258a31150b488d4cb4d0` | 816（原 812） |
| dbtest/13-b02-tests.sql | 修改（新增 B02-17／18／19＋夾具 J／K／L） | `f2115fbc8fe665b61b5e7e6eedd2dcf5d8982ea3` | 837（原 698） |
| dbtest/stage-b/b02-race.sh | 新增（F-R4：B02-08 競態腳本，正式目錄） | `499cc8fa09466b8f68aee80cf23556580b6b66b8` | — |
| dbtest/stage-b/b02-review-probes.sql | 新增（F-R4 配套：審查員 21 項探針重建為正式檔案） | `92b5ef7a746b33673f2b2d04fbb1227b07080bf7` | — |
| dbtest/stage-b/fix-b02-build.sh | 新增（建庫腳本，明確清單 0001–0010） | `881dc0fe2c84c85bf6c4a573246ced9721e6e22a` | — |
| dbtest/stage-b/fix-b02-final.log | 新增（B02 21 列＋探針 21 列＋基線總計） | `c366a00734a1748931ad163ed5307c0fbb988ebc` | 45 |

修復前 SHA 核對（與審查報告 §1 一致）：index.ts
`b3bf4583ba9163a66b50ebc698aef2bd53297f19`、0010
`6c67746bb41be306438bade96cbff94ab83fc1e3`、13 號檔
`aaa639973a9988c7fee8b9991b77a65f6e1c723c`。

未動：0001–0009／0011／0012 migration、DECISIONS.md、TEST_PLAN.md、
TODO_LIST.md、CHANGELOG.md、HANDOFF.md、ROLLBACK.md、ARCHITECTURE.md、
PRODUCT.md、REMOTE_APPLY.md、STAGE-B-PREP.md、A02-EDGE-FUNCTION.md、
其他任務檔案、06-s0-tests.sql 等基線套件。

## 2. 各項修復設計

### 2.1 F-R1（P1）：重試恢復時頭像快照遺失 → 重讀任務列快照

**缺陷**：`avatarPaths` 是函數內區域變數，每次呼叫重設；快照只在
`status === "sessions_revoked"` 時取。首次呼叫推進至 `anonymized`／
`auth_deleted` 後崩潰／失敗再重試（A02 §2.6 的 F-12 重試路徑）時，
第 5 步見空陣列即視為無頭像，不呼叫 `storage.remove()` 卻推進至
`avatar_cleaned`→`completed`，無稽核、無 `avatar_pending_manual` 旗標。

**修復**（index.ts，重試入口，`start_deletion_job` 回傳之後、第 2 步之前）：

```ts
let avatarSnapshotUnknown = false;
if (status === "anonymized" || status === "auth_deleted" || status === "avatar_pending_manual") {
  const { data: jobRow, error: jobRowError } = await admin
    .from("account_deletion_jobs")
    .select("avatar_paths")
    .eq("id", jobId)
    .single();
  if (jobRowError || !jobRow) {
    avatarSnapshotUnknown = true;                       // 讀不到 → 未知
  } else if (Array.isArray(jobRow.avatar_paths) && jobRow.avatar_paths.length > 0) {
    const snapshotPaths = (jobRow.avatar_paths as string[])
      .filter((p) => validateAvatarPath(userId, p));
    if (snapshotPaths.length > 0) {
      avatarPaths = snapshotPaths;                      // 非空快照 → 採用
    } else {
      avatarSnapshotUnknown = true;                     // 非空但皆驗證失敗 → 未知
    }
  }
  // 快照為空陣列 → 視為無頭像，avatarPaths 保持 []（見下方理由）。
}
```

設計要點：

- **讀取來源**：以 service_role 經 PostgREST 讀 `account_deletion_jobs`
  的 `avatar_paths` 列（第 3 步的 advance 寫入）。未改 `start_deletion_job`
  的回傳形狀（任務要求 0010 只動 F-R5），故不用 RPC 回傳快照。
- **不用 `avatar_paths_for_user` 補救**：anonymize 已刪 `storage.objects`
  資料列，重跑恆為空（審查報告 §6 已指出）；唯一可靠來源是任務列快照。
- **空快照視為無頭像的理由**：快照由第 3 步的 advance 在寫入
  `anonymized` 時一併寫入列中，非空快照必已寫入；空快照即代表第 3 步
  當時伺服器端派生的路徑為空。此判斷與審查報告的修復方向
  （「讀不到或為空才視為無頭像」）一致。
- **快照未知 → 轉人工，不靜默**（第 5 步，`status === "auth_deleted"`
  且非 `avatar_pending_manual` 恢復時）：

```ts
} else if (avatarSnapshotUnknown) {
  await admin.from("audit_log").insert({           // 留稽核
    actor_id: null, action: "avatar_delete_failed", target_type: "user",
    target_id: null, target_pseudonym: userPseudonym,
    target_pseudonym_key_version: hmacKeyVersion, });
  const adv = await advance(jobId, "auth_deleted", "avatar_pending_manual",
    "avatar", "manual_required", {
      errorCode: "AVATAR_DELETE_FAILED",
      errorDetail: "avatar snapshot unreadable on resume",
      avatarAttempts: 0, });
  if (!adv.ok) return advanceErrorResponse(adv);
  status = "avatar_pending_manual";
  avatarPendingManual = true;
}
```

  帳號刪除本身不撤銷（第 6 步照常以 `manual_required` 完成），頭像留待
  管理員按任務列快照人工核對清理；`error_code` 保留
  `AVATAR_DELETE_FAILED` 供追溯。
- **`avatar_pending_manual` 恢復時**：沿用舊行為（不再刪檔、直接完成，
  階段保持 `manual_required`）；人工旗標已在列中，快照未知不影響該路徑，
  故 `resumedPending` 分支優先於未知分支。
- **殘留風險（誠實說明）**：若首次呼叫的步驟 2.5 快照與 anonymize 回傳
  皆未取到路徑，快照為空但檔案仍可能存在；此情形首次呼叫本身亦會靜默
  跳過，不屬本修復範圍，以 `list_orphan_avatar_prefixes` 孤兒掃描為後備
  發現路徑（程式碼註解已載明）。

### 2.2 F-R2（P3）：`advance()` 一律映射為 409 → 區分錯誤映射

- 新增 `advanceErrorResponse(adv)`：只有 `STATUS_CONFLICT`（真正的並行衝突）
  回 409 `DELETION_IN_PROGRESS`；`INVALID_TRANSITION`／`INVALID_STAGE`／
  `JOB_NOT_FOUND`／`USER_MISMATCH`／`AVATAR_MAX_ATTEMPTS_EXCEEDED`／
  `INVALID_AVATAR_PATH` 等程式錯誤，以及 RPC 連線失敗，一律回 500
  `JOB_START_FAILED`（並記 log 含原始 `error_code` 與 `current_status`）。
- `advance()` 的 RPC 連線層錯誤回傳碼由 `JOB_START_FAILED` 改為
  `ADVANCE_RPC_FAILED`，與 RPC 回傳的 `error_code` 區分開。
- 6 處呼叫端（第 2／3／4／5 步兩處／第 6 步）全數改為
  `if (!adv.ok) return advanceErrorResponse(adv);`。
  第 1 步 `start_deletion_job` 的 409 映射未動——該 RPC 拋出的
  `DELETION_IN_PROGRESS`／`MAX_ATTEMPTS_EXCEEDED` 本就是真實衝突／上限，
  映射正確。

### 2.3 F-R3（P3）：`userClient` 改用 publishable key

- `userClient`（只調 `auth.getUser`）改以 `SUPABASE_PUBLISHABLE_KEY`
  建 client，舊名 `SUPABASE_ANON_KEY` 為 fallback；兩者皆缺時 fail-closed
  回 500，不 fallback service_role key（與檔內 HMAC 金鑰 fail-closed 同模式）。
- service_role client（`admin`）未動，仍執行 RPC／Admin API／Storage。
- 部署注意：Supabase 預設提供 `SUPABASE_ANON_KEY`，故一般部署不須額外
  設定；若環境只提供 `SUPABASE_PUBLISHABLE_KEY` 亦可（見 §6）。

### 2.4 F-R4（P3）：B02-08 證據改放正式目錄

- 新增 `dbtest/stage-b/b02-race.sh`：雙會話競態腳本（會話 1 持建議鎖建任務
  sleep 3 秒，會話 2 在 0.5 秒後發起，應以 `DELETION_IN_PROGRESS` 被拒；
  最終任務僅 1 筆），日誌寫 `dbtest/stage-b/b02-race-pre.log`／
  `b02-race-s1.log`／`b02-race-s2.log`，結果回填 `test_results` 的 B02-08 列。
- 13 號檔頭註解已改指此腳本；`dbtest/stage-b/fix-b02-final.log` 匯總全部
  21 項 B02 結果（見 §4），不再依賴 /tmp。
- 附帶發現：本輪執行期間 VM 更換，`/tmp/rev-b02/` 與 `/tmp/b02/`（含審查員
  探針原檔與第一層建庫腳本）已被清空，證實 F-R4 的問題屬實；審查員探針
  已依審查報告 §4 原文重建為 `dbtest/stage-b/b02-review-probes.sql`
  （只改庫名，探針內容未改），見 §4.2。

### 2.5 F-R5（P3）：`validate_avatar_path` 拒絕檔名 `.`

- migration 0010：加 `and substring(p_path from length(p_user_id::text) + 2)
  not in ('.', '..')`（`'..'` 本已由 `%..%` 拒絕，此處一併明示）。
- Edge Function TS 版 `validateAvatarPath` 同步加
  `if (filename === "." || filename === "..") return false;`
 （檔頭註明與 0010 同規則，雙重檢查；`'..'` 本已由 `includes("..")` 拒絕）。
- 遠端尚未套用，就地修正合規；未新增 SECURITY DEFINER 函數。

## 3. 新增測試

- **B02-17（F-R1 DB 層前提）**：J（有頭像）推進至 `auth_deleted`（快照在轉
  `anonymized` 時寫入，與 Edge Function 第 3 步呼叫一致）→ 第 5 步失敗轉
  `failed` → 同一鍵重試恢復為 `auth_deleted`（attempts=2），斷言快照 1 條
  仍在任務列、且可以 service_role 讀取（即 Edge Function 重試入口的查詢
  `select avatar_paths from account_deletion_jobs where id = <job_id>`），
  再推進至 `completed`。K（無頭像）對照：空快照恢復後仍為空陣列。
  Edge Function 本體是否確實以快照呼叫 `storage.remove`、快照讀不到時是否
  轉 `avatar_pending_manual`，須遠端實測（REMOTE TEST REQUIRED）。
- **B02-18（F-R2 DB 層契約）**：同一任務一次觸發三種失敗，斷言
  `advance_deletion_job` 回三種互異錯誤碼（`STATUS_CONFLICT`／
  `INVALID_TRANSITION`／`INVALID_STAGE`），任務仍停在 `started`——此為
  TS 層 `advanceErrorResponse` 能區分 409 與 500 的前提。
- **B02-19（F-R5）**：`validate_avatar_path` 拒絕 `<uuid>/.`、`<uuid>/..`、
  `<uuid>/...`；正常檔名 `avatar.jpg`／`a.`／`.hidden` 仍通過（修復範圍精確、
  無過度拒絕）。
- 夾具：新增 J=`13131313-…`（含頭像列）、K=`14141414-…`（無頭像）、
  L=`15151515-…`（B02-18 用）；不動 A／B／C 既有夾具與 E–I。

## 4. 測試結果

測試庫：隔離庫 `chasing_test_fix_b02`（PG 17.12，port 5433，socket /tmp），
建庫腳本 `dbtest/stage-b/fix-b02-build.sh`（明確清單 0001–0010＋
00-setup／00b／02a／02b／03b）；基線以 rebuild-pg17.sh 的身份執行
（03／07／08／09／10 以 tester，03c／05／06 以 service_role）。

### 4.1 新測試 dbtest/13-b02-tests.sql：20／20 PASS（檔內）＋ B02-08 PASS

| 編號 | 結果 |
| --- | --- |
| B02-01～B02-07、B02-06b | PASS（與審查重跑一致） |
| B02-08（雙會話並行競態，b02-race.sh） | PASS（會話 1 建任務成功，會話 2 以 DELETION_IN_PROGRESS 被拒；S 的任務僅 1 筆） |
| B02-09～B02-16、B02-12b | PASS（與審查重跑一致） |
| B02-17（F-R1：快照 survives failed→resume，可被重讀） | PASS |
| B02-18（F-R2：三種失敗三種互異錯誤碼） | PASS |
| B02-19（F-R5：拒絕檔名 .／..／...，正常檔名通過） | PASS |

合計 B02 新測試 **21／21 PASS**（原始輸出：`dbtest/stage-b/fix-b02-13.log`；
匯總：`dbtest/stage-b/fix-b02-final.log`，SHA 見 §1）。

### 4.2 審查員 21 項探針重現：21／21 PASS

探針檔 `dbtest/stage-b/b02-review-probes.sql`（審查報告 §4 原文重建，
只改庫名），輸出 `dbtest/stage-b/fix-b02-probes.log`：

| 探針 | 結果 |
| --- | --- |
| forge-avatar-via-advance、traversal-avatar-via-advance、forge-no-state-change、advance-clean-path、manual-clean-wrong-state | PASS |
| reauth-9m59s、reauth-10m01s、reauth-future-59s、reauth-future-61s | PASS |
| start-nonexistent-user、start-empty-key、start-max-attempts-6 | PASS |
| replay-completed | PASS |
| tester-direct-insert-job、tester-direct-delete-job、tester-avatar-paths、tester-list-orphan、self-deletion-status、other-deletion-status | PASS |
| anon-start-job、anon-advance-job | PASS |

### 4.3 基線回歸套件（同一隔離庫）

| 套件 | 結果 |
| --- | --- |
| 03 RLS＋03c（R-01～R-55，R-10／R-17 為編號空缺，實 53 項） | 52／53 PASS，FAIL 為 R-52 |
| 05 授權（G-01～G-09） | 9／9 PASS |
| 06 S0（S0-00～S0-08） | 9／9 PASS |
| 07 S2（R-56～R-70） | 15／15 PASS |
| 08 第 6 輪（R-71～R-85、G-10～G-14） | 18／20 PASS，FAIL 為 R-82、R-85 |
| 09 第 6 輪第二輪（R-86～R-90、G-15～G-16） | 7／7 PASS |
| 10 第 6 輪第三輪（R-91～R-102） | 11／12 PASS，FAIL 為 R-102 |
| 04 並行（C3 訊息上限） | PASS（上限守住 10 條，第二會話被拒） |

合計 **122／126 PASS**，FAIL 為 R-52、R-82、R-102、R-85。
R-85 為已知預期清單問題（SECURITY DEFINER 函數清單未更新，
審查報告 §2.3 已確認；本輪未新增 SECURITY DEFINER 函數，清單不變）。
R-52／R-82／R-102 見 §5.2／§5.3。

## 5. 基線差異說明（重要）

### 5.1 執行方法更正

首輪基線誤以 service_role 跑全部套件（03／07／08／09／10 須以 tester，
service_role 有 bypassrls 使 RLS 測不到），結果不可用；已重建庫並以
rebuild-pg17.sh 的正確身份重跑，§4.3 數字來自重跑後的正確執行。
（教訓：基線套件的執行身份須與 rebuild-pg17.sh 一致，不得全用 service_role。）

### 5.2 對照實驗：R-52／R-82／R-102 與本輪修復無關

審查報告稱基線 125／126（僅 R-85 FAIL），本輪同一流程為 122／126，
多出 R-52／R-82／R-102 三項 FAIL。為排除本輪修復所致，以**還原的原版
0010**（移除 F-R5 改動，`git hash-object` 核對與審查前 SHA
`6c67746b…` 完全一致）另建對照庫 `chasing_test_fix_b02_orig`，跑完整
基線：結果同為 **122／126，FAIL 同為 R-52／R-82／R-102／R-85**。
另：對照庫上跑新版 13 號檔為 19／20，唯一 FAIL 為 B02-19
（原版 0010 允許檔名 `.`）——反向證明 B02-19 確實能抓到 F-R5 缺陷。
結論：三項 FAIL 在修復前即存在，非本輪回歸；本輪 DB 改動只動
`validate_avatar_path` 一個純格式函數，reviews 測試未呼叫它。

### 5.3 R-52／R-82／R-102 的成因（已定位，未修——超出本輪範圍）

三項皆為 reviews INSERT 被 RLS 拒絕（`new row violates row-level
security policy for table "reviews"`）。成因：migration 0004 的 reviews
INSERT 政策要求 `c.was_accepted`（F-09 修復：須曾被接受過），而夾具對話
C5（pending→declined→closed，從未接受）與 0032（直接關閉，未經接受）
的 `was_accepted` 皆為 false；但 R-52／R-82／R-102 的測試期望仍按舊的
寬鬆政策（S5 已知寬鬆：declined→closed 亦可評價）撰寫。三項測試期望
與現行政策不一致，須由協調員決定：更新測試期望（承認 F-09 收緊），或
調整政策／夾具。本輪按任務邊界未動 0003／0004 與基線測試檔，僅如實回報。
（分支 HEAD 經 `git ls-remote` 核對仍為 06f76b39；審查員 125／126 與本輪
122／126 的差異，推測為審查時所用的 /tmp 複本狀態不同，現 /tmp 已清空
無法再核對——此亦為 F-R4 要求證據進正式目錄的原因。）

## 6. REMOTE TEST REQUIRED（未在遠端驗證，不得標 PASS）

- **F-R1 端到端重試**：部署後以真實帳號演練——首次呼叫推進至
  `auth_deleted` 後中斷（或第 4 步 AUTH_DELETE_FAILED 後重呼叫），重試時
  驗證 Storage `remove()` 確實以任務列快照路徑被呼叫、頭像本體消失、
  任務記 `avatar_cleaned`（非 `avatar_pending_manual`）；另演練快照
  讀不到的分支（須以測試手段模擬任務列讀取失敗）驗證轉
  `avatar_pending_manual` 並留 `avatar_delete_failed` 稽核。
  本地 B02-17 只驗 DB 層前提（快照留存＋可讀），不等同端到端驗證。
- **F-R3 部署前置**：Edge Function 環境須有 `SUPABASE_PUBLISHABLE_KEY`
  或 `SUPABASE_ANON_KEY`（Supabase 預設提供後者）；缺失時函數 fail-closed
  回 500，部署時須核對 Secrets 清單。
- **deno check**：NOT RUN（本機無 deno）。已做替代檢查：Node 24 內建
  `module.stripTypeScriptTypes` 去型別後以 `vm.SourceTextModule` 解析，
  **語法通過**（去型別後 25,540 字元）；此檢查僅證明檔案可解析，不等同
  `deno check`（無型別檢查、無 `jsr:@supabase/supabase-js@2` 解析、
  無 Deno API 檢查）。`npx tsc` 未能執行（npx 解析到已廢棄的 `tsc@2.0.4`
  套件，非 TypeScript 編譯器；未安裝 typescript 以免污染工作區），
  亦標 NOT RUN。部署前須以 `deno check` 驗證。
- 其餘沿用 b02-results.md §6 清單（T-V02-03、T-S0-02、再驗證信號刷新、
  session 撤銷實測、Admin API 簽名、頭像本體驗證 V-B01、AUDIT_HMAC_KEY
  部署、WebCrypto 假名一致性、R-B03、R-B04）。

## 7. 剩餘風險

1. **F-R1 空快照的殘留歧義**（見 §2.1）：快照為空時視為無頭像；若首次
   呼叫的兩個路徑來源皆失效，檔案可能殘留而不被發現。後備為
   `list_orphan_avatar_prefixes` 孤兒掃描（V0.2 無排程清理，見審查報告 §6）。
2. **R-52／R-82／R-102 測試期望與現行政策不一致**（見 §5.3）：待協調員
   定案；不影響本次 F-R1～F-R5 的修復驗收，但基線數字在定案前維持 122／126。
3. **R-85 預期清單待更新**（見 §4.3）：合併時按 b02-results.md §5.3 更新。
4. **舊 JWT 殘留、頭像 list 驗證限制**：沿用 b02-results.md §7 第 4／5 項，
   本輪未變。
5. **本輪執行期間 VM 更換**：`/tmp` 全部清空、PG 叢集重建（已恢復為
   17.12，port 5433）；本輪所有證據皆在 `dbtest/stage-b/` 正式目錄，
   不受 /tmp 清理影響。隔離庫 `chasing_test_fix_b02`（修復驗證）與
   `chasing_test_fix_b02_orig`（對照）留存於本機叢集，VM 更換即消失；
   正式證據以本文件與 §1 所列日誌檔為準。

## 附錄：本輪產物與日誌位置

- 本報告：`dbtest/stage-b/fix-b02-results.md`
- 建庫腳本：`dbtest/stage-b/fix-b02-build.sh`；建庫日誌：`dbtest/stage-b/fix-b02-build.log`
- 基線日誌：`dbtest/stage-b/fix-b02-base-{03-rls-tests,03c-admin-check,05-grant-check,06-s0-tests,07-s2-tests,08-round6-tests,09-round6b-tests,10-round6c-tests,04}.log`
- 13 號測試輸出：`dbtest/stage-b/fix-b02-13.log`；匯總：`dbtest/stage-b/fix-b02-final.log`
- 競態腳本與日誌：`dbtest/stage-b/b02-race.sh`、`b02-race-pre.log`、`b02-race-s1.log`、`b02-race-s2.log`
- 探針重現：`dbtest/stage-b/b02-review-probes.sql`、`fix-b02-probes.log`
- 對照庫建庫日誌：`dbtest/stage-b/fix-b02-orig-build.log`（建庫腳本為 /tmp 臨時檔，結論見 §5.2；對照庫 `chasing_test_fix_b02_orig` 留存於本機叢集）
- 未執行的測試：`deno check`（NOT RUN，無 deno）、Edge Function 遠端部署與端到端重試（REMOTE TEST REQUIRED，須遠端套用 0001–0010＋部署後執行）
