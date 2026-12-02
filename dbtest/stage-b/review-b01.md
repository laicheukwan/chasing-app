# B01 獨立審查報告 — Audit Log 假名化識別碼（S0-L3，第二層）

> 審查者：第二層獨立審查 Agent（與第一層修復者不同人，未參與實作）。
> 審查對象：分支 v0.2-accounts-sync，修復者成果文件 dbtest/stage-b/b01-results.md。
> 審查環境：本機 PostgreSQL 17.12，叢集 /var/lib/postgresql/testdata（port 5433，socket /tmp）；
> 自建隔離庫 **chasing_test_rev_b01**（owner service_role），自寫重建腳本 /tmp/rev-b01/rebuild-rev.sh。
> 未跑 dbtest/rebuild-pg17.sh；未動共用庫 chasing_test（僅唯讀核查，仍為 126/126）；
> migration 以明確清單 0001–0009 套用（不含平行工作線的 0010–0012）。
> 本審查只做審查與測試，**未修改任何實作檔案與共享文件**；發現缺陷只記錄，不自行修復。
> 完整執行日誌：/tmp/rev-b01/rebuild-rev.log（全量重跑）、/tmp/rev-b01/probes.log（繞過探針）。

## 0. 限制聲明

- 工作區副本內**沒有 .git 目錄**（`find ~/workspace/dev -name .git` 無結果），故無法以 `git ls-remote`／`git diff` 核對分支 HEAD 06f76b39，也無法對 06-s0-tests.sql 做字面 diff。SHA 核對改以 `git hash-object` 對照成果文件；06 修改複核改以舊版斷言輸出（dbtest/stage-b/f23-b06-baseline.log、dbtest/baseline-pg17-20261202.log 的 S0-06／S0-07 PASS 文字）＋0008 migration 原文＋TEST_PLAN.md T-S0-01 備註重建舊斷言，再逐處對照現檔（見 §3）。
- 遠端驗證項目（真實 Supabase、Vault／Secrets 金鑰存放、A02 Edge Function 串接、回填執行）一律標 **NOT RUN**，絕不寫 PASS（見 §6）。

## 1. SHA 核對

| 檔案 | 成果文件所載 SHA | 實測 `git hash-object` | 一致 |
| --- | --- | --- | --- |
| supabase/migrations/20261202000009_audit_pseudonym.sql | `2ec40c1f…c280` | `2ec40c1f11cc1b63f4dd583f78ea6bca6c01c280` | ✅ |
| dbtest/12-b01-tests.sql | `5527f885…7439` | `5527f885b7c7f890c8eb9ed5196f8dda44117439` | ✅ |
| dbtest/rebuild-b01.sh | `a535d8b6…2207` | `a535d8b6a409b1653d8c404a909c263170582207` | ✅ |
| dbtest/06-s0-tests.sql | `d6efc6be…44de` | `d6efc6bee5a8b709f9508fccaa3479bac36844de` | ✅ |
| dbtest/stage-b/b01-final.log | `35393a7f…2208` | `35393a7f1d8e1f7cf7b42c060fa8a6000622e208` | ✅ |

五檔 SHA **全部一致**，審查對象即修復者所交付的檔案。

## 2. 親手重跑結果（自建隔離庫 chasing_test_rev_b01）

| 套件 | 修復者自述 | 獨立重跑 | 結論 |
| --- | --- | --- | --- |
| B01 新測試（12-b01-tests.sql，B01-01～B01-10） | 19 PASS／0 FAIL | **19 PASS／0 FAIL** | ✅ 一致 |
| RLS 03＋03c（R-01～R-55） | 54 PASS | **54 PASS／0 FAIL** | ✅ |
| 授權 05（G-01～G-09） | 9 PASS | **9 PASS／0 FAIL** | ✅ |
| S0 06（S0-00～S0-08，含修改後斷言） | 9 PASS | **9 PASS／0 FAIL** | ✅ |
| S2 07（R-56～R-70） | 15 PASS | **15 PASS／0 FAIL** | ✅ |
| 第 6 輪 08（R-71～R-85） | 15 PASS | **15 PASS／0 FAIL** | ✅ |
| 第 6 輪 08（G-10～G-14） | 5 PASS | **5 PASS／0 FAIL** | ✅ |
| 第 6 輪第二輪 09（R-86～R-90） | 5 PASS | **5 PASS／0 FAIL** | ✅ |
| 第 6 輪第二輪 09（G-15～G-16） | 2 PASS | **2 PASS／0 FAIL** | ✅ |
| 第 6 輪第三輪 10（R-91～R-102） | 12 PASS | **12 PASS／0 FAIL** | ✅ |
| 並行 04（C3 上限） | 通過（A 訊息數＝10） | **通過（C3 A 訊息數＝10，第二會話被拒）** | ✅ |
| **合計** | 126＋19＝145 | **145 PASS／0 FAIL** | ✅ |

- R-85 明確重驗通過：「SECURITY DEFINER 函數恰為核准的 4 個（handle_new_user／anonymize_user／guard_message_limit／mask_contact_on_write），守衛函數皆非 SECURITY DEFINER」——修復者「0009 未新增 SECURITY DEFINER 函數」之說法**屬實**。
- 修復者 b01-final.log 的統計（B01 19／19、S0 9／9）與本次獨立重跑一致，無出入。
- 共用庫 chasing_test 未動：唯讀核查仍為 126 PASS／0 FAIL。

## 3. 06-s0-tests.sql 修改逐處複核（6 處）

舊斷言以 f23-b06-baseline.log／baseline-pg17-20261202.log 的舊 PASS 文字重建：
舊 S0-06＝「無孤立紀錄：全部 16 張表皆無指向 D 的外鍵殘留（audit_log.target_id 保留 UUID 屬設計，不計）」；
舊 S0-07＝「…account_deleted 稽核已寫入」（未載明假名；0008 步驟 9 原設計為 target_id 寫原始 UUID，見 0008 檔案第 47、357、393 行）。

| # | 修改處（現檔行號） | 複核結論 |
| --- | --- | --- |
| 1 | 四處 `anonymize_user('4444…', 'test-only-key')` 呼叫（S0-04 L92、S0-05 L111、S0-00 L132、S0-08 L367） | ✅ 合理且必要。一參數版已 DROP，不補金鑰測試無法執行；僅為簽名同步，未放寬任何斷言。 |
| 2 | S0-05 臨時授權／收回改為三參數簽名 `anonymize_user(uuid, text, int)`（L103、L124） | ✅ 合理且必要。舊簽名授權語句在 0009 後會報錯；授權測試的本質（JWT 守衛擋下 tester）不變。 |
| 3 | S0-06 新增 `audit_log.target_id = D` 為 0 的檢查（L300–302）；註解說明舊設計已被 0009 取代（L286–288） | ✅ **更嚴格**。舊版明文排除 target_id（「屬設計，不計」）；新版要求 actor／target 兩側原始連結皆為 0，覆蓋面擴大，非放寬。 |
| 4 | S0-07 `account_deleted` 斷言改為 `target_id IS NULL AND target_pseudonym = audit_pseudonym(D, 'test-only-key', 1)` 為 1 筆（L347–349）；PASS 文字補「（假名化、無原始 UUID）」 | ✅ **更嚴格**。舊版只要求紀錄存在（且依 0008 設計寫原始 UUID）；新版要求「無原始 UUID」且「假名等於以測試金鑰獨立算出的期望值」，為等值斷言而非存在性斷言。附註：此斷言與 B01-01 的獨立 HMAC 驗算形成鏈條（B01-01 已驗證函數本身等於原始 pgcrypto HMAC），故不存在「函數與斷言同錯而互證」的循環。 |
| 5 | 檔頭補 0009 簽名與假名化變更註解（L8–10） | ✅ 純註解，無行為影響。 |
| 6 | S0-06 PASS 文字改為「audit_log 的 actor／target 原始 UUID 連結已移除、改寫假名」 | ✅ 與新斷言一致；舊文字「target_id 保留 UUID 屬設計，不計」已刪除，無殘留誤導文字（全檔 grep 確認無「保留 UUID 屬設計」殘留）。 |

**複核結論：6 處修改全部合理，無一處放寬。S0-06／S0-07 的新斷言確實更嚴格，且確實驗證「刪除後原始 UUID 連結為 0、假名等於期望值」。舊版一參數 `anonymize_user(uuid)` 已無殘留（見 §4 R1：僅 1 個過載；R7a：一參數呼叫在金鑰守衛被拒，fail-closed）。**

## 4. 獨立繞過探針結果（修復者未用過的探針；探針檔 /tmp/rev-b01/probes.sql）

探針帳號 I=88888888…、J=99999999…（全新）；探針金鑰 'rev-key-A'／'rev-key-B'（與修復者測試金鑰不同）。

| 探針 | 內容 | 結果 |
| --- | --- | --- |
| R1 | 函數清單：anonymize_user 過載數、SECURITY DEFINER 數量與名單、新函數是否 definer | PASS：僅 1 個過載；definer 恰 4 個（anonymize_user／guard_message_limit／handle_new_user／mask_contact_on_write，與核准清單一致）；audit_pseudonym／backfill 皆非 definer |
| R2 | tester／anon／authenticated 對三函數的 EXECUTE 權限（has_function_privilege） | PASS：三者皆無；service_role 三者皆可 |
| R3-anon／R3-auth | anon／authenticated（非管理員）直接讀 audit_log 全部欄位（含假名欄位） | PASS：皆為 0 筆 |
| R3b | authenticated 角色直接呼叫 audit_pseudonym | PASS：42501 被拒 |
| R4 | 假名性質（自有金鑰）：穩定性、金鑰／版本／使用者可區分、三把錯誤金鑰暴力比對 | PASS：同輸入穩定；任一維度不同即不同；三把錯誤金鑰皆無法命中（不知金鑰不可反推） |
| R5a／R5b／R5c／R5e | CHECK 約束：actor_id 與假名並存、格式錯誤假名、假名無版本號、已假名化列寫回原始 UUID | PASS：全部被拒 |
| R5d | 假名字串內嵌版本 v2、欄位版本 1 的不一致組合 | **INFO（見缺陷 F-R2）**：被允許寫入，未以約束強制一致 |
| R6 | 聯絡方式觸發器多種寫法：+886 手機、帶標籤郵箱、空格分隔手機、target_type 純數字手機、action 內嵌 UUID | **INFO（見缺陷 F-R1、F-R4）**：+886 手機與空格手機漏網寫入；字母開頭 UUID 可寫入 action；數字開頭 UUID 被拒僅因 redact_pii 誤判前 8 位數字為電話 |
| R6d | UPDATE 既有列注入手機 | PASS：被拒 |
| R7a | service_role 以一參數呼叫 anonymize_user(J) | PASS：金鑰守衛拒絕，J 仍在（fail-closed） |
| R7b／R7c | tester 執行 anonymize_user／backfill | PASS：皆 42501 被拒 |
| R8a／R8c／R8d／R8e | 空字串金鑰、版本 NULL、版本 -1、UUID NULL | PASS：全部被拒 |
| R8b | 空白字串金鑰 ' ' | INFO：被接受（技術上為有效 HMAC 金鑰，僅記錄，非缺陷） |
| R9 | 刪除用金鑰 A、回填用金鑰 B 混用；全表殘留掃描 | **INFO（見缺陷 F-R3）**：同一使用者 I 同時存在 A 假名 3 筆與 B 假名 1 筆（鏈分裂）；全表原始 UUID 殘留 actor=0、target=0 |
| R10 | anonymize_user 回傳 jsonb 是否含原始 user_id | INFO：含原始 UUID（僅 service_role 可見，文件稱 by design，供 Edge Function 刪 Auth／Storage 用；不寫入 audit_log） |
| R11 | audit_log 欄位盤點 | INFO：UUID 型別欄位僅 id、actor_id、target_id；其餘為 text／timestamptz／int，無其他 UUID 欄位可洩漏 |
| R12 | 全表最終掃描（探針操作後） | PASS：actor 原始 UUID 殘留 0 筆；user 目標原始 UUID 殘留 0 筆；含假名列 14 筆 |

## 5. 新發現缺陷清單

### F-R1（P2）：原始 UUID 可經 `audit_log.action`／`target_type` 自由文字寫入，繞過假名化

- **重現方式**（隔離庫 chasing_test_rev_b01，service_role）：
  ```sql
  insert into public.audit_log (action, target_type)
  values ('user abcdefab-1234-4000-8000-000000000001 deleted', 'posts');
  -- 結果：INSERT 0 1（寫入成功）
  insert into public.audit_log (action, target_type)
  values ('id a1b2c3d4-1234-4000-8000-000000000001', 'posts');
  -- 結果：INSERT 0 1（寫入成功）
  ```
  探針後已清理上述兩筆（DELETE 2 筆，複查為 0）。
- **原因**：觸發器 `trg_audit_log_no_contact` 只以 `redact_pii()` 前後比對判斷聯絡方式；`redact_pii` 不識別 UUID 格式。實測：`55555555-5555-…` 會被拒，僅因其前 8 位純數字被誤判為電話（`redact_pii` 輸出 `user [已移除的聯絡方式]-5555-…`）；首段含字母的 UUID（如 `abcdefab-…`、`a1b2c3d4-…`）完全通過。
- **影響**：S0-L3 的核心保證是「audit_log 內不再有原始 UUID 連結」；此路徑可在假名化紀錄旁重新寫入明文 UUID，使假名與真實帳號可直接對照。利用條件窄（寫入須 service_role；合法寫入方目前只有 `anonymize_user` 步驟 9 的固定字串與管理員手動寫入），故定 P2 而非 P1；但修復者成果文件 §8.5 自己指出「未來寫入方應直接寫假名欄位——目前只寫在文件，未以資料庫約束強制」，本缺陷正是該缺口的實證。
- **建議修復**：觸發器增補 UUID 格式子字串檢查（`action`／`target_type` 含 `xxxxxxxx-xxxx-…` 格式即拒絕），或將寫入方收斂為固定 action 白名單；修復後以本探針的兩組 UUID 重測。

### F-R2（P3）：假名字串內嵌版本與版本欄位可不一致，互為備援未被強制

- **重現方式**：`insert into public.audit_log (actor_pseudonym, actor_pseudonym_key_version, action, target_type) values ('psn:v2:' || repeat('a',64), 1, 'rev-5d', 'posts');` → 寫入成功（探針後已刪除該筆）。
- **影響**：設計稱「欄位與字串互為備援」，但 CHECK 約束只驗證「有假名即有版本號」（空值成對），不驗證兩者相等。輪換後依版本查帳的管理員可能誤判假名所用金鑰；跨版本對照的可靠性下降。低嚴重度。
- **建議修復**：增補 CHECK 約束，比對字串 `psn:v<數字>:` 部分與版本欄位相等（或以 generated column 衍生其一）。

### F-R3（P3）：回填金鑰與刪除金鑰不同時，同一帳號的稽核鏈分裂為兩個假名

- **重現方式**：使用者 I 以金鑰 A 刪除（3 筆 A 假名）；刪除後再寫一筆指向 I 的原始 UUID 列，以金鑰 B 回填 → I 同時存在 A 假名 3 筆與 B 假名 1 筆。版本欄位皆為 1，無法從版本區分「同版本不同金鑰」。
- **影響**：管理員持單一金鑰查不到該帳號的全部紀錄；若誤以為已完整追溯，可能遺漏紀錄。屬操作風險（文件已載明輪換取捨，但未載明「回填必須用與刪除同一把金鑰」的操作要求）。
- **建議修復**：操作手冊／REMOTE_APPLY.md 明文規定回填金鑰須與刪除時相同；長期可考慮記錄金鑰指紋（如 HMAC 金鑰的 sha256 前 8 位，不存明文）以便核對。

### F-R4（P3）：聯絡方式守衛繼承 `redact_pii` 的既有覆蓋缺口（+886 國際格式、空格分隔手機可寫入）

- **重現方式**：`insert … values ('call +886912345678', 'posts')` 寫入成功；`insert … values ('電話 0912 345 678', 'posts')` 寫入成功（探針後皆已清理）。對照：`a@b.com` 郵箱、`13812345678` 純數字手機、`0912345678` 皆被正確拒絕；UPDATE 注入亦被拒（R6d PASS）。
- **影響**：守衛為 best-effort（文件已誠實載明），缺口屬 `redact_pii` 既有範圍問題，非 B01 引入；audit_log 寫入又僅限 service_role，故定 P3。建議與 F-R1 一併處理時順手擴充 `redact_pii` 的國際格式／空格分隔模式，或在 B01 觸發器內補強。

**非缺陷觀察（僅記錄）**：空白字串金鑰 `' '` 可算出假名（R8b）——技術上為有效 HMAC 金鑰，不構成繞過；回傳 jsonb 含原始 user_id（R10）——僅 service_role 可見、文件已載明 by design，不寫入 audit_log。

## 6. 對修復者結論的逐項確認／反駁

| 修復者結論（b01-results.md） | 審查結論 |
| --- | --- |
| 新測試 19／19 PASS | ✅ 確認（獨立重跑 19／19） |
| 回歸 126／126 PASS，無回歸 | ✅ 確認（獨立重跑 126／126，合計 145／145） |
| 0009 未新增 SECURITY DEFINER 函數，R-85 通過 | ✅ 確認（R-85 PASS；definer 恰核准的 4 個） |
| 舊一參數 `anonymize_user(uuid)` 已 DROP，無殘留 | ✅ 確認（僅 1 個過載；一參數呼叫 fail-closed） |
| 06 修改合理、新斷言更嚴格而非放寬 | ✅ 確認（§3 逐處複核，6 處皆合理；S0-06／S0-07 更嚴格） |
| 無預設金鑰、無 fallback、未傳金鑰 fail-closed | ✅ 確認（0009 內無金鑰字串、無 fallback 邏輯；R7a／R8a／B01-09c 皆 fail-closed；測試檔僅 'test-only-key'／'another-test-key' 測試值） |
| 回填冪等、非 user 目標不動 | ✅ 確認（B01-10 重跑 0／0；R9 全表殘留 0） |
| 平行工作線 0010–0012 與 R-85 衝突屬跨線整合問題，不屬 B01 | ✅ 確認（本次以明確清單 0001–0009 重跑，不受影響；三線合併後 R-85 仍須協調員同步更新，見 §7） |
| 遠端套用、回填執行、真實金鑰存放、A02 串接須遠端驗證 | ✅ 確認；本次全部標 **NOT RUN**（未執行、未寫 PASS） |
| F-R1～F-R4（§5） | ❌ 修復者未發現／未提及的新缺陷，須進入修復流程 |

## 7. 整體驗收建議：**不通過（暫緩驗收，待第三波針對修復後重驗）**

**理由**：B01 的核心功能經驗證屬實——假名演算法正確（獨立 HMAC 驗算相符）、刪除後原始 UUID 連結確實移除、存取控制無缺口、基線 126 項無回歸、06 修改更嚴格、舊函數無殘留、金鑰處理 fail-closed。但本次獨立探針抓出 1 項 P2 缺陷（F-R1）：原始 UUID 可經 `audit_log.action`／`target_type` 自由文字寫入，繞過假名化——這直接削弱 S0-L3 要求 B01 提供的核心保證（audit_log 內無原始 UUID 連結），且修復成本小（觸發器增補 UUID 格式檢查，或收斂寫入白名單）。依 AGENTS.md 三層品質控制制度，新缺陷須重新進入修復與驗證流程。

**建議後續**：
1. 第三波修復 F-R1（P2，必須）；F-R2／F-R3／F-R4（P3）建議同批處理或記入待辦，其中 F-R3 至少須落入手冊文字（回填金鑰須與刪除金鑰相同）。
2. 修復後由獨立審查以本報告 §4 探針（特別是 R6 的 UUID 寫入探針）重驗，F-R1 探針須轉為 PASS 方可驗收。
3. 跨線整合提醒（不屬 B01，但影響合併）：0010–0012 新增的 SECURITY DEFINER 函數與 R-85「恰為核准的 4 個」斷言衝突，三線合併後須由協調員同步更新 R-85 期望清單或收緊 definer 使用，否則遠端套用後回歸會失敗。
4. 遠端項目維持 NOT RUN：0009 遠端套用、回填執行、Vault／Secrets 金鑰存放、A02 Edge Function 串接、真實 Data API 越權驗證，皆待正式批准與 A02 完成後執行；A02 呼叫簽名須改傳金鑰（修復者 §8.1 已載明），否則刪除流程會在金鑰守衛處失敗（fail-closed）。
