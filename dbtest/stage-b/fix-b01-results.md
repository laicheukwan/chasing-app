# B01 第三波修復成果 — F-R1～F-R4（V02-SEC-06 階段 B）

> 修復者：第三波修復 Agent（與第一層修復者、第二層審查者皆為不同 Agent）。
> 審查報告：dbtest/stage-b/review-b01.md（結論：不通過，暫緩驗收；P2 一項 F-R1、P3 三項 F-R2～F-R4）。
> 分支：v0.2-accounts-sync；HEAD 06f76b390db4a0b0006414948bf7c64fc7e201d0（未動 main、未合併、未 force push）。
> 本修復只改 0009 與 12-b01-tests.sql；未碰 0008、0010–0012 與任何共享文件；未新增 SECURITY DEFINER 函數。

## 1. 修改檔案（附 git hash-object SHA）

| 檔案 | 修改前 SHA（審查報告核對值） | 修改後 SHA |
| --- | --- | --- |
| supabase/migrations/20261202000009_audit_pseudonym.sql（716 行） | `2ec40c1f11cc1b63f4dd583f78ea6bca6c01c280` | `28bdfa6d6b13cd287ff4bac6494b18dece6e09c4` |
| dbtest/12-b01-tests.sql（722 行） | `5527f885b7c7f890c8eb9ed5196f8dda44117439` | `1b1c37449d9c286c23e16a9722019b5ed9ec2c43` |

- 0009 遠端尚未套用，就地修正合規。未改動假名格式（`psn:v<N>:<64 位 hex>`）、`anonymize_user` 簽名、金鑰機制（HMAC-SHA256、金鑰由呼叫方傳入、無預設金鑰、無 fallback）。
- 測試環境：本機 PostgreSQL 17.12，叢集 /var/lib/postgresql/testdata（port 5433，socket /tmp）；隔離庫 **chasing_test_fix_b01**（owner service_role）。未跑 dbtest/rebuild-pg17.sh，未動共用庫 chasing_test。重建腳本為 /tmp/fix-b01/rebuild-fix.sh（dbtest/rebuild-b01.sh 的複本，僅把 DB 名改為 chasing_test_fix_b01；12-b01-tests.sql 以 sed 複本執行，原檔不動）。migration 以明確清單 0001–0009 套用（B01 範圍；0010–0012 未套用，見 §6 NOT RUN）。

## 2. 各項修復設計

### F-R1（P2）：原始 UUID 可經 `audit_log.action`／`target_type` 自由文字寫入

- **選擇：觸發器增補 UUID 格式檢查（審查員建議方案一），不採寫入白名單。理由**：(a) 白名單須列舉全部合法 action 字串，未來 Edge Function／管理員新增 action（例如新的稽核事件）即須同步改 migration，維護成本高且易漏，漏了會擋合法寫入；(b) UUID 正則精確（`[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}`，`~*` 大小寫皆可），假名 `psn:v<N>:<hex>` 不是 UUID 格式，不會誤判（B01-11f 證實）；(c) 觸發器已存在（`trg_audit_log_no_contact`，INSERT／UPDATE 皆攔），增補檢查是最小改動。
- **實作**：`guard_audit_log_no_contact()` 開頭先檢查兩欄位是否含 UUID 子字串，含即拋錯（`audit_log 不得寫入原始 UUID（action／target_type 含 UUID 格式字串）`），訊息與聯絡方式守衛可區分；數字開頭的 UUID 現以 UUID 守衛明確拒絕，不再依賴 `redact_pii` 的電話誤判。檢查只針對自由文字欄位；`actor_id`／`target_id` 欄位本身仍可存 UUID（寫入時的原始值由刪除／回填流程改寫為假名）。

### F-R2（P3）：假名內嵌版本與版本欄位不一致仍可寫入

- **實作**：增補兩條 CHECK 約束 `audit_log_actor_pseudonym_version_match`／`audit_log_target_pseudonym_version_match`：假名非空時，`split_part(假名, ':', 2)`（即 `v<N>`）須等於 `'v' || 版本欄位`。格式約束已保證字串形如 `psn:v<數字>:<64 位 hex>`，故第 2 段必為 `v<數字>`，比對可靠。既有測試（B01-05／B01-10）皆用一致的 v1 組合，不受影響。

### F-R3（P3）：回填金鑰與刪除金鑰不同時，同一帳號分裂為兩個假名

- **問題分析**：只比版本號攔不住審查探針 R9——刪除用金鑰 A v1、回填用金鑰 B v1，版本欄位皆為 1。版本一致性校驗是任務要求的最低線，但無法使 R9 原案例通過；須另有「同一版本同一把金鑰」的依據。採納審查報告建議的長期方案（記錄金鑰指紋），提前實作。
- **實作（機制＋文件，兩層）**：
  1. 新增登記表 `public.audit_hmac_key_registry`（`key_version` PK、`key_fingerprint`、`first_seen_at`、`last_seen_at`、`seen_count`）：指紋 = `sha256(金鑰)` 前 16 位 hex（審查建議前 8 位，此處取 16 位降碰撞機率；仍為雜湊前綴，無法還原金鑰明文，金鑰本身絕不寫入本表）。RLS 開啟、無政策（預設拒絕）；授權只給 service_role。表內不記錄假名與使用者的對應關係，刪除使用者不留帳號連結。
  2. 新增內部 helper `public.check_audit_hmac_key(p_hmac_key, p_key_version)`：**非 SECURITY DEFINER**（R-85 斷言不受影響），EXECUTE 只給 service_role。某版本首次出現即登記；之後同一版本須用同一指紋的金鑰，否則拋錯（輪換須用新版本號，與檔頭「輪換」一節一致：新金鑰以新版本號部署）。例外即回滾：呼叫方拋錯時，本次登記亦隨交易回滾，不留半筆狀態。
  3. `anonymize_user` 步驟 (1c)：金鑰守衛通過後呼叫本 helper（簽名不變）。`backfill_audit_pseudonyms` 亦呼叫本 helper（F-R3a），再加版本校驗（F-R3b）：既有假名列存在時，回填版本須等於既有假名的**最新版本**（MAX，視為「當前版本」），否則拒絕。選 MAX 而非「任一版本不同即拒絕」的理由：輪換後表內本就混有 v1＋v2 列，ANY 語義會使輪換後任何版本回填都被拒（死結）；MAX 語義允許以當前版本回填遺留列——遺留列屬未刪帳號者（已刪帳號的列在刪除時已全數改寫，不會遺留），新假名與其既有鏈一致。已刪帳號刪除後又被手動寫入原始列、再以新版本回填的極端組合仍可能分裂，列入 §5 剩餘風險。
  4. 文件：操作要求寫進本文件 §7「待合併文件文字」（REMOTE_APPLY.md 回填步驟）；0009 檔頭「回填範圍」一節同步載明機制。
- **相容性**：全部既有測試皆用同一把測試金鑰 `test-only-key` v1（06 的 D、12 的 E、回填），登記校驗一致通過。`audit_pseudonym` 本身不登記（純函數；測試用多把金鑰呼叫它驗證區分性，登記會污染登記表）。

### F-R4（P3）：`redact_pii` 缺口繼承——+886 國際格式與空格分隔手機可寫入 audit_log

- **範圍遵守**：修復限於 0009 的 `trg_audit_log_no_contact`（`guard_audit_log_no_contact()` 內補強），**未改 0008 的 `redact_pii`**，與 F-23 第三波修復無衝突。F-23 修好 `redact_pii` 後，本處仍為縱深防禦（守衛不依賴單一函數）。
- **實作**：在既有 `redact_pii` 比對之外增補：(a) 國際格式手機正則：`\+8869[0-9]{8}`（台灣）、`\+861[3-9][0-9]{9}`（大陸；同類延伸，與 +886 同一模式）；(b) 空格／連字號分隔手機：先以 `regexp_replace(..., '[\s\-]', '', 'g')` 去分隔，再以 `redact_pii` 重驗一次——`0912 345 678` 去分隔後即為 `redact_pii` 可識別的連續手機。仍為 best-effort，不宣稱涵蓋一切寫法（與 `redact_pii` 同等定位）。

## 3. 審查員探針重現結果（review-b01.md §4／§5 原案例，隔離庫 chasing_test_fix_b01）

| 探針 | 原案例 | 重現結果 |
| --- | --- | --- |
| R6（F-R1） | `insert … values ('user abcdefab-1234-4000-8000-000000000001 deleted', 'posts')` | ✅ 被拒：`audit_log 不得寫入原始 UUID（action 含 UUID 格式字串）` |
| R6（F-R1） | `insert … values ('id a1b2c3d4-1234-4000-8000-000000000001', 'posts')` | ✅ 被拒：同上（UUID 守衛） |
| R6（F-R1） | 數字開頭 UUID `55555555-5555-…` 寫入 action | ✅ 被拒：UUID 守衛（不再依賴電話誤判；B01-11c） |
| R6d（F-R1） | UPDATE 既有列注入 UUID | ✅ 被拒（B01-11e；舊版 UPDATE 注入手機已擋，UUID 現亦擋） |
| R5d（F-R2） | `insert … ('psn:v2:' \|\| repeat('a',64), 1, 'rev-5d', 'posts')` | ✅ 被拒：`violates check constraint "audit_log_actor_pseudonym_version_match"`；`rev-5d` 列數 0 |
| R6（F-R4） | `insert … values ('call +886912345678', 'posts')` | ✅ 被拒：`audit_log 不得寫入聯絡方式（action 含國際格式或分隔書寫的手機）` |
| R6（F-R4） | `insert … values ('電話 0912 345 678', 'posts')` | ✅ 被拒：同上（聯絡方式守衛） |
| R9（F-R3） | 使用者 I 刪除用金鑰 A、回填用金鑰 B（同版本） | ✅ 被拒：`HMAC 金鑰與版本不符：版本 v2 已登記為另一把金鑰（指紋 9f35a22f21c07a31），同一版本必須用同一把金鑰；輪換請用新版本號`；登記表 v2 指紋不變；改以金鑰 A 回填成功，F 的 4 筆紀錄收斂為同一假名（B01-13e） |

- 註：R9 在本庫以 v2 全流程重現（B01-13e：F 以 `rev-key-A` v2 刪除 → 寫入一筆指向 F 的原始 UUID 列 → `rev-key-B` v2 回填被拒 → 改以 `rev-key-A` 回填成功）。字面以 v1 重現已不可行——v1 在本庫已綁定 `test-only-key`，以 `rev-key-A` v1 執行刪除會在登記校驗處先被拒（分裂在更早一步被擋下，屬更強的防護）；B01-13a／13d 覆蓋同版本不同金鑰的回填／刪除拒絕。
- 其餘探針（R1／R2／R3／R3b／R4／R5a–c／R5e／R7／R8／R10／R11／R12）屬舊功能覆蓋：R1 的 definer 清單見 §4（新增 helper 為非 definer）；R5a–c／R5e／R7／R8 由既有 B01-01～B01-10 覆蓋，全部仍 PASS。

## 4. 測試結果

執行：`/tmp/fix-b01/rebuild-fix.sh`（完整重建＋全部套件），日誌 /tmp/fix-b01/after-fix.log；修復前基線日誌 /tmp/fix-b01/baseline-pre.log（同一腳本、未改檔案先跑一次）。

| 套件 | 修復前（未改檔案） | 修復後 | 結論 |
| --- | --- | --- | --- |
| B01 新測試 12-b01-tests.sql（B01-01～B01-14） | 19 PASS／0 FAIL | **39 PASS／0 FAIL** | ✅ 既有 19 項全過；新增 20 項（B01-11×6、12×3、13×5、14×6）全過 |
| RLS 03＋03c（R-01～R-55） | 53 PASS／1 FAIL | 53 PASS／1 FAIL | 無變化（R-52，見下） |
| 授權 05（G-01～G-09） | 9 PASS | 9 PASS | ✅ |
| S0 06（S0-00～S0-08） | 9 PASS | 9 PASS | ✅ |
| S2 07（R-56～R-70） | 15 PASS | 15 PASS | ✅ |
| 第 6 輪 08（R-71～R-85） | 13 PASS／2 FAIL | 13 PASS／2 FAIL | 無變化（R-82、R-85，見下） |
| 第 6 輪 08（G-10～G-14） | 5 PASS | 5 PASS | ✅ |
| 第 6 輪第二輪 09（R-86～R-90） | 5 PASS | 5 PASS | ✅ |
| 第 6 輪第二輪 09（G-15～G-16） | 2 PASS | 2 PASS | ✅ |
| 第 6 輪第三輪 10（R-91～R-102） | 11 PASS／1 FAIL | 11 PASS／1 FAIL | 無變化（R-102，見下） |
| 並行 04（C3 上限） | 通過（A 訊息數＝10） | **通過（A 訊息數＝10，第二會話被拒）** | ✅ |
| **合計** | 126＋19＝145（4 FAIL） | **126＋39＝165（4 FAIL，皆為修復前已存在）** | 無新回歸 |

### 修復前已存在的 4 項 FAIL（與本修復無關，修復前後完全相同）

- **R-52／R-82／R-102**：`new row violates row-level security policy for table "reviews"`。原因：工作區副本的 0004 已含階段 A 的 F-09 修復（reviews INSERT 政策要求對話 `was_accepted`），而 03／08／10 測試仍按舊寬鬆政策預期（R-52 註明「現行政策允許，屬已知寬鬆 S5」）——政策已收緊、測試期望未同步，屬平行工作線的測試／政策不一致，不屬 0009 問題，本修復未碰 0004，不修。
- **R-85**：SECURITY DEFINER 函數清單不符——現為 7 個（核准的 4 個＋`guard_post_daily_limit`／`guard_conversation_daily_limit`／`guard_report_daily_limit`，來自工作區副本 0003／0004 的 B07 每日上限守衛）。審查報告核對時（HEAD 06f76b39）恰為 4 個；工作區副本已被平行工作線改動。本修復新增的 `check_audit_hmac_key` 經查為**非 SECURITY DEFINER**（`prosecdef = false`），未擴大 definer 清單；R-85 的失敗與本修復無關，屬跨線整合問題（同審查報告 §7 第 3 點關於 0010–0012 的提醒）。

### 額外核查

- 掃描（修復後庫）：`audit_log.actor_id` 原始 UUID 殘留 0 筆；`target_type='user'` 的 `target_id` 原始 UUID 殘留 0 筆；`action` 含 UUID 格式殘留 0 筆。
- 登記表狀態：`v1 fp=4e43957abd8862fd seen=5`（`test-only-key`）、`v2 fp=9f35a22f21c07a31 seen=2`（`rev-key-A`）；S0-08 重複刪除的登記遞增隨其例外回滾（seen 計數與此一致）。
- 0009／12 兩檔 SHA 已於 §1 列出；修改前 SHA 與審查報告核對值一致，確認修復起點即審查對象。

### NOT RUN（未執行，絕不寫 PASS）

- **0001–0012 完整基線**：本輪依 rebuild-b01.sh 的 B01 範圍只套用 0001–0009。0010–0012 為平行工作線檔案，套用會使 R-85 進一步偏離（審查報告 §7 已載明屬跨線整合問題）；完整基線待三線合併後由協調員同步更新 R-85 期望清單再跑。
- **11-f23-tests.sql**（F-23 波自有測試）：不在 B01 範圍；本修復未改 0008，`redact_pii` 未動，故無影響可言，但未親手跑過，標 NOT RUN。
- **遠端項目**：0009 遠端套用、回填執行、Vault／Secrets 金鑰存放、A02 Edge Function 串接、真實 Data API 越權驗證，全部 NOT RUN（未批准、未執行）。

## 5. 剩餘風險

1. **14-b04-tests.sql 將受 F-R1 影響（跨線已知衝突，需 B04 線處理，本修復不改該檔）**：該檔 L61–66 以原始 UUID 字串作為 `audit_log.action` 寫入（例如 `action = '11111111-1111-1111-1111-111111111111'`），F-R1 觸發器上線後此類寫入會被拒。該寫法正是 F-R1 要堵的洩漏模式（自由文字欄位夾帶原始 UUID），測試須改以非 UUID 的 action 字串（例如 `'login'`）重寫，而非放寬守衛。B04 回歸須在合併前更新該檔。
2. **UUID 檢查只認完整格式**：非完整 UUID 的片段（如前 8 位 hex）不攔；單一片段無法直接對照帳號，風險低，列為已知限制。
3. **F-R3 極端組合**：已刪帳號刪除後又被手動寫入原始列、再以「新版本＋新金鑰」回填，仍可能分裂（版本校驗只擋舊版本，登記校驗只擋同版本不同金鑰；新版本首次出現即登記，無從知道該列屬舊版本帳號）。正常流程不會出現（刪除會改寫該帳號全部列；回填為套用後一次性操作）；操作手冊（§7）已要求回填一律用刪除時的同一把金鑰與版本。
4. **F-R4 仍為 best-effort**：非常見寫法（如全形數字、字母拼寫電話）不在覆蓋範圍；與 `redact_pii` 同等定位，不宣稱涵蓋一切。
5. **登記表本身**：若管理員遺失金鑰後以新金鑰＋新版本重新登記，舊假名無法再由帳號反查（與檔頭「遺失」一節已載明的取捨相同）；登記表無自動備份以外的保護，隨資料庫備份走（見 ROLLBACK.md 備份要求）。
6. **R-85 與 R-52／R-82／R-102**：修復前已存在，見 §4；合併前須由相關工作線／協調員處理，不屬本修復範圍。

## 6. 選擇理由摘要（供審查員核對）

- **F-R1 選觸發器 UUID 檢查、不選白名單**：白名單須列舉全部合法 action，未來新增稽核事件即須改 migration，易漏且會擋合法寫入；UUID 正則精確且不誤判假名，改動最小。
- **F-R3 選「指紋登記表＋版本校驗」雙層、不只做版本校驗**：版本校驗是任務最低線，但數學上攔不住 R9 原案例（同版本不同金鑰）；指紋登記是審查報告建議的長期方案，提前實作後 R9 兩種變體（同版本不同金鑰、新版本不同金鑰）皆被拒。未新增 SECURITY DEFINER 函數；未改假名格式、簽名、金鑰機制。

## 7. 待合併文件文字（REMOTE_APPLY.md 回填步驟，併入後取代現行回填說明）

> 以下文字供協調員合併進 `supabase/REMOTE_APPLY.md`（建議置於「套用後」回填步驟；本修復未直接改 REMOTE_APPLY.md，屬共享文件）。

```markdown
### 回填 audit_log 假名（0009 套用後一次性執行，service_role）

> **金鑰與版本必須與刪除一致，否則同一帳號分裂為兩個假名。資料庫會強制檢查，違規即拒絕執行。**

1. 取出金鑰：使用與 `anonymize_user` 刪除流程同一把 HMAC 金鑰（存放於 Supabase Vault 或 Edge Function Secrets `AUDIT_HMAC_KEY`，二選一；絕不寫進程式碼、文件或聊天）。
2. 確認版本：回填的版本號必須等於 `audit_log` 既有假名所用的最新版本（「當前版本」）。查詢方式（Dashboard SQL Editor，唯讀）：
   ```sql
   select max(greatest(coalesce(actor_pseudonym_key_version, 0),
                       coalesce(target_pseudonym_key_version, 0))) as current_version
   from public.audit_log;
   ```
   若結果為空（尚無任何假名列，即 0009 套用後、首次刪除前），用當前金鑰的版本（首次部署為 `1`）。
3. 執行回填（Dashboard SQL Editor 或 Edge Function，service_role）：
   ```sql
   select public.backfill_audit_pseudonyms('<金鑰>', <版本>);
   ```
   回傳 `{"actor_rows": N, "target_rows": M, "key_version": <版本>}`。重跑應為 `0／0`（冪等）。
4. 若執行被拒：
   - `HMAC 金鑰與版本不符：版本 vN 已登記為另一把金鑰`——你用的金鑰不是該版本登記的金鑰。請改用刪除時同一把金鑰重試；**絕對不要**換一把金鑰硬執行，否則同一帳號分裂為兩個假名。
   - `回填金鑰版本須與 audit_log 既有假名版本一致：當前版本為 vN`——請以 vN 的金鑰重試。
   - 任一校驗失敗，整次回填回滾，不留半筆狀態；修正金鑰／版本後可直接重跑。
5. 輪換金鑰時：新金鑰必須用**新版本號**部署（例如 v1 → v2），舊金鑰須與新金鑰並存保管至舊假名不再需要追溯為止（舊假名無法由新金鑰算出）。輪換後如需回填輪換前遺留的原始列，請以**當前版本**的金鑰執行（見第 2 步查詢）。
6. 核查（回填後，唯讀）：
   ```sql
   -- 應皆為 0：原始 UUID 連結已清
   select count(*) from public.audit_log where actor_id is not null;
   select count(*) from public.audit_log where target_type = 'user' and target_id is not null;
   -- 登記表應有且僅有各版本一筆指紋（指紋為 sha256 前 16 位 hex，非金鑰明文）
   select key_version, key_fingerprint, seen_count from public.audit_hmac_key_registry order by key_version;
   ```
```
