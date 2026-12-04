# SEC-09 任務 1：service_role／session_user 角色判斷、審計及權限邊界 — 核查與修復設計

> 任務：CHASING SEC-09 設計工人 A1（任務 1：service_role／session_user）
> 性質：**唯讀分析＋修復設計**。本文件不改任何程式碼、不跑測試寫入、不推送。
> 基線：分支 `v0.2-accounts-sync`，HEAD `0a3b82c9`，工程基線 `0b92fa7a`。
> 對應：R02 報告 §5.3（`SEC-08-恢復交付報告.md`）、DECISIONS.md 第 4 項（service_role 受控維護例外，已批准）、`sec08/01-context-model.md` §3.5／§5.6。
> 凍結：migration 0001–0013 凍結；新修復一律進新 migration **0014**（`20261202000014_…`）。
> 限制：僅隔離環境及既有開發分支；禁止合併 main、部署、遠端遷移、付費、正式資料修改及範圍外功能（HQ-PM-D08）。
> 日期：2026-12-04。作者：設計工人 A1。

---

## §1 結論總覽

| # | 判定 | 嚴重度 | 說明 |
|---|---|---|---|
| 1 | **0013 豁免在 PostgREST／Data API 路徑下確實靜默失效** | 中 | `session_user` 經 API 恆為 `authenticator`，`guard_conversation_context_daily_limit` L107／L119／L143 三處條件永遠為假。本地直連測試全部 PASS 是因為測試以 `psql -U service_role` 直連，`session_user` 確為 `service_role`——測試覆蓋了錯誤的路徑。 |
| 2 | **失效方向為 fail-closed，無提權向量** | — | 豁免失效只會讓 service_role 也受日計數／未結束檢查約束；一般使用者無法偽造 `session_user='service_role'`（經 API 它恆為 `authenticator`）。DECISIONS.md 第 4 項已批准的「受控維護例外」在 API 路徑上實際不存在，但不構成安全漏洞。R02「不建議停止推送」的結論維持。 |
| 3 | **失效範圍比 R02 §5.3 更大：同一缺陷類別共 8 處** | 中 | 除 0013 外，0003 兩處日限額、0004 一處日限額、0001 `guard_avatar_path`、0011 `cleanup_audit_logs` 皆用 `session_user` 判斷。0011 的情況最嚴重：經 RPC 以 service_role key 呼叫清理函數會被**拒絕**（fail-closed 反向——預期呼叫者被擋下），Edge Function 清理路徑實際不可用。 |
| 4 | **庫內同時存在兩種「半套」機制，各盲一條路徑** | 中 | `auth.jwt()->>'role'` 模式（0008／0009／0010／0012）認 API、不認直連 SQL（無 JWT 即拒絕）；`session_user` 模式認直連、不認 API。今日**沒有任何一個統一判斷同時覆蓋兩條路徑**，只有 0010 `guard_deletion_in_progress` 的雙條件例外。 |
| 5 | **`audit_log.actor_id` 為 NULL 的判定成立，且 §5.6 稽核查詢按原文確實不可行** | 中 | service_role JWT 無使用者 `sub`，`auth.uid()` 恆為 NULL；直連 SQL 亦無 JWT。稽核列只能證明「發生過一次 service_role 操作」，無法歸屬到人、無原因。§5.6「列出 service_role 建立且無對應稽核列的對話」不可行，因為 `conversations` 沒有任何欄位記錄建立時角色——「無稽核列的對話」會命中全部一般使用者對話。 |
| 6 | **今日無 fail-open** | — | 全庫核查：沒有任何 SECURITY DEFINER 函數以 `current_user` 做授權判斷（0010 註解已明示此為禁區）。`current_user` 豁免只出現在普通（非 DEFINER）觸發器函數，經 API 時 `current_user` 即 SET ROLE 目標，運作正常；風險只在「日後若有人把其中一個改為 DEFINER，豁免會靜默恆真」。 |
| 7 | **修復方向**：新增統一判斷 helper＋0014 替換守衛判斷＋補稽核欄位 | — | 詳見 §5。最小修復只動判斷與稽核，**不動情境鍵派生邏輯、不動 `evt:` 前綴、不動計數規則**（見 §8 D11 暫緩標記）。 |

---

## §2 機制說明：為什麼 `session_user` 在 API 路徑下是錯的

### 2.1 兩條呼叫路徑

| 路徑 | 連線身份 | `session_user` | `current_user`（普通函數內） | `current_role` | `auth.jwt()->>'role'` |
|---|---|---|---|---|---|
| **直連 SQL**（`psql -U service_role`、Dashboard SQL Editor 以 postgres） | 登入角色本人 | 登入角色（`service_role`／`postgres`） | ＝登入角色 | ＝登入角色 | 無 JWT → `''`（NULL） |
| **PostgREST／Data API**（含 RPC、Edge Function 經 supabase-js） | 一律以 `authenticator` 連線，再 `SET ROLE` 切換 | **恆為 `authenticator`** | ＝SET ROLE 目標（`authenticated`／`anon`／`service_role`） | ＝SET ROLE 目標 | ＝JWT 的 `role` 聲明 |

本地測試 harness（`dbtest/rebuild-b07.sh` L148–L158、L192）**只走直連路徑**：建庫、套 migration、跑測試全部以 `psql -U service_role` 或 `-U tester` 執行；`authenticator` 角色在本地根本不存在，從未模擬 `SET ROLE`。因此 B07-14r／14s（service_role 豁免測試）PASS 只證明直連路徑，API 路徑從未被測過。0003 註解 L124–L127「實測確認」指的也是直連實測。

### 2.2 四種身份來源的行為矩陣（含 SECURITY DEFINER）

| 判斷來源 | 普通函數內 | SECURITY DEFINER 函數內 | 經 API 可靠？ | 直連可靠？ | 可偽造？ |
|---|---|---|---|---|---|
| `session_user` | 登入角色 | 登入角色（不受 DEFINER 影響） | **否**：恆為 `authenticator` | 是 | 否（API 使用者無法改登入角色） |
| `current_user` | SET ROLE 目標／登入角色 | **函數擁有者**（恆為擁有者） | 是（僅普通函數） | 是（僅普通函數） | 否；但函數若改為 DEFINER，豁免靜默恆真＝fail-open |
| `current_role` | SET ROLE 目標／登入角色 | **不受 DEFINER 影響**，仍為 SET ROLE 目標／登入角色（PostgreSQL 文件行為，見 §5.1 註） | 是 | 是 | 否（見 §5.1 偽造分析） |
| `auth.jwt()->>'role'` | JWT `role` 聲明 | 同左（讀 GUC，不受 DEFINER 影響） | 是 | **否**：無 JWT → `''` | 否（JWT 由 GoTrue 簽發，PostgREST 驗證後才寫入 GUC） |
| `auth.role()` | ＝JWT `role`，無 JWT 時回 `anon`（Supabase 實作） | 同左 | 是 | 否（回 `anon`） | 否；但**本地 stub 沒有此函數**，migration 用它會使本地測試無法套用，須改用 `auth.jwt()->>'role'`（見 §5.1） |
| `auth.uid()` | JWT `sub` | 同左 | service_role JWT 無 `sub` → NULL | 無 JWT → NULL | —（身份識別用，非角色判斷） |

結論：**只有 `current_role` 單一條件同時覆蓋直連＋API＋DEFINER 三種情境**。`auth.jwt()->>'role'` 是正確的第二證據，但不能單獨使用（直連盲區）。

### 2.3 0001 註解的前提錯誤

0001 `guard_avatar_path` 註解 L98–L100 稱「`session_user` 恆為真實呼叫者」。此命題**只在直連成立**；經 PostgREST 時「真實呼叫者」是 JWT 角色，`session_user` 卻是連線池角色 `authenticator`。全庫以此前提寫成的註解（0001、0003 L124–L127、0011 L384–L385、0013）都須在 0014 一併修正，否則下一輪工人會繼續沿用錯誤心智模型。

---

## §3 逐點核查：全庫角色判斷清單

### 3.1 Pattern B — `session_user` 判斷（API 路徑失效，8 處）

| 位置 | 函數 | DEFINER？ | API 路徑行為 | 失效後果（方向） |
|---|---|---|---|---|
| 0013 L107 | `guard_conversation_context_daily_limit` UPDATE 分支 | 是 | service_role 經 API 改 `context_key` 被當一般使用者擋下（`[F14_CTX_TAMPER]`） | fail-closed；回填只能走直連 SQL（與 0013 檔頭註解一致，無矛盾） |
| 0013 L119 | 同上，拒絕客戶端自帶鍵 | 是 | 條件永假 → service_role 自帶 `context_key` 也會被拒 | fail-closed；但下方一律以派生值覆寫，實務無影響 |
| 0013 L143 | 同上，豁免＋寫稽核列 | 是 | **豁免永不生效**：service_role 經 API 建對話受日計數／未結束檢查約束，且**不寫稽核列** | fail-closed；但 DECISIONS.md 第 4 項批准的例外實際不存在，且無痕跡（R02 §5.3 3a 核心） |
| 0003 L145 | `guard_post_daily_limit`（35 則／日） | 是 | service_role 經 API 受 35 則上限約束 | fail-closed；管理匯入／夾具經 API 會被限額擋下 |
| 0003 L337 | `guard_conversation_daily_limit`（15 條／日） | 是 | service_role 經 API 受 15 條上限約束 | fail-closed；與 0013 豁免疊加：管理員代發經 API 會被兩層限額擋下 |
| 0004 L219 | `guard_report_daily_limit`（10 則／日） | 是 | service_role 經 API 受 10 則上限約束 | fail-closed；影響小（舉報匯入罕見） |
| 0001 L109 | `guard_avatar_path` | 否 | service_role 經 API 寫非 NULL `avatar_path` 被拒（隨後 `auth.uid()` 為 NULL 亦拒） | fail-closed；匿名化不受影響（它寫 NULL，L111 前置放行），但管理流程經 API 設定頭像路徑不可用 |
| 0011 L431 | `cleanup_audit_logs` | 是 | **最嚴重**：經 RPC 以 service_role key 呼叫時，`session_user='authenticator'` 不在 `('postgres','service_role')` 內，且 `is_admin()` 對 service_role JWT 亦為 false（見 §3.4）→ 拋錯拒絕 | fail-closed 反向：**預期呼叫者（Edge Function）被擋下**，清理只能走 postgres 直連 SQL Editor。90 天保留的自動清理入口實際不可用 |

### 3.2 Pattern A — `auth.jwt()->>'role'` 判斷（直連 SQL 路徑失效，8 處）

| 位置 | 函數 | DEFINER？ | 直連行為 | 備註 |
|---|---|---|---|---|
| 0008 L263 | `anonymize_user`（v1） | 是 | `psql -U service_role` 無 JWT → 拒絕 | 設計上是 RPC 入口（Edge Function），直連拒絕可接受；S0 測試以 stub `app.role='service_role'` 模擬 JWT 才通過 |
| 0009 L285／L475 | `backfill_audit_pseudonyms`／`anonymize_user`（v2） | v2 是 | 同上 | 同上 |
| 0010 L133／L320／L345／L397／L539／L749 | `is_user_deletion_in_progress`／`avatar_paths_for_user`／`list_orphan_avatar_prefixes`／`start_deletion_job`／`advance_deletion_job`／`mark_avatar_manual_cleaned` | 是 | 同上 | 同上；皆為 RPC 入口 |
| 0012 L243 | `backfill_favorite_snapshots` | 是 | 同上 | 同上 |

**判定**：Pattern A 的函數皆為「只應經 RPC 呼叫」的入口函數，直連拒絕不構成缺陷，**0014 不動它們**（見 §5.4 範圍界定）。改動它們會放寬直連呼叫權，屬安全相關變更，須另行批准。

### 3.3 Pattern C — `current_user` 判斷（普通函數，API 路徑正常，10 處）

`protect_profile_server_fields`（0001 L64）、`protect_created_at`（0001 L145）、`force_created_at_now`（0001 L166）、`guard_post_status`（0003 L52／L61）、`guard_conversation_status`（0003 L233）、`protect_message_fields`（0003 L501）、`guard_report_fields`（0004 L161／L171）、`protect_notification_fields`（0005 L51）、`protect_favorite_snapshot`（0012 L141／L197）、`guard_post_event_link`（0013 L201）。

**判定**：全部為普通（非 DEFINER）觸發器函數，經 API 時 `current_user` 即 SET ROLE 目標，判斷正確。0013 的 `guard_post_event_link`（`current_user`）與情境守衛（`session_user`）行為不一致，正是 R02 §5.3 指出的「同一批管理流程的兩半走不同路徑」——前者經 API 放行，後者經 API 失效。

**殘留風險**：若日後有人把其中任一改為 SECURITY DEFINER，`current_user` 即恆為擁有者，豁免靜默恆真（fail-open）。0010 `guard_deletion_in_progress` 註解已明示此禁區。見 §5.5 第二階段硬化建議。

### 3.4 `is_admin()` 與 service_role 的交互

`is_admin()`（0001 L26–L31）讀 `auth.jwt() -> 'app_metadata' ->> 'is_admin'`。service_role JWT 沒有 `app_metadata.is_admin` → 對 service_role 恆為 false。此為**正確設計**（管理員與 service_role 是兩個身份，SEC-07 §4.2 已定管理員不豁免），但它使 0011 `cleanup_audit_logs` 的授權檢查出現雙重否定：API 路徑 service_role 同時 fails `session_user` 檢查與 `is_admin()` 檢查，無任何分支放行。0014 修復 0011 時須保留「管理員（is_admin）可呼叫」分支，只補 service_role 分支（見 §5.3）。

### 3.5 audit_log 寫入點清單（與本任務相關）

| 寫入點 | action | actor_id | 問題 |
|---|---|---|---|
| 0013 L143–L145 | `conversation.create.service_role` | `auth.uid()` → **恆 NULL** | 守衛自寫（優點：不依賴呼叫方）；但 API 路徑豁免不生效時此列亦不寫入；無原因、無角色欄位 |
| 0008／0009 `anonymize_user` | `account_deleted` 等 | 假名化後寫入 `actor_pseudonym`／`target_pseudonym`（0009） | 帳號刪除路徑已有假名歸屬；與本任務無直接關係，列為對照 |
| 0011 `cleanup_audit_logs` | `retention_cleanup` 摘要列 | （函數內寫入） | 清理本身留痕；但函數 API 路徑不可呼叫（§3.1） |
| 0010 刪除任務函數 | （多處） | — | 皆經 Pattern A 守衛；與本任務無直接關係 |

其餘管理流程（`posts.event_id` 事後糾正、舉報處理）依 `sec08/01-context-model.md` §3.5 要求「呼叫方同步寫 audit_log」，但**無 DB 層強制**——呼叫方忘記即無痕跡。這是 C6-5「無稽核的豁免即後門」所指的缺口；0013 已把對話豁免改為守衛自寫，`event_id` 糾正仍無守衛自寫（見 §7 殘留 R-SR-05）。

---

## §4 判定細節

### 4.1 豁免是否確實靜默失效 — 是（API 路徑），已驗證至程式碼層級，待遠端實證

證據鏈（無需遠端即可確立程式碼層級結論，遠端實證只為確認生產行為與程式碼一致）：

1. PostgREST 連線模型：Supabase Data API 一律以 `authenticator` 角色建立連線池連線，再以 `SET ROLE` 切換為 JWT 角色。此為 Supabase／PostgREST 公開架構，非推測。
2. PostgreSQL 語義：`session_user` 是登入角色，不受 `SET ROLE` 影響；`SET ROLE` 只改變 `current_user`／`current_role`。
3. 0013 三處條件皆為 `session_user = 'service_role'`；經 API 時左值恆為 `'authenticator'`，條件恆假。
4. 本地測試盲區：`dbtest/rebuild-b07.sh` 全程 `psql -U service_role` 直連；B07-14r／14s 的 PASS 不能外推至 API 路徑。R02 已確認此點。
5. 對照證據：同一 migration 內 `guard_post_event_link` 用 `current_user`，經 API 可放行——兩守衛在同一請求內行為分裂，進一步佐證 `session_user` 是錯誤的判斷來源。

**「靜默」成立**：失效時無任何錯誤、無日誌、無稽核列；管理員代發只會收到 `[F14_CTX_DAILY]`／`[F14_CTX_OPEN]`（看似普通限額），無法從錯誤分辨「豁免不存在」與「真的超額」。

### 4.2 fail-closed 方向是否正確 — 是

- 豁免失效 → 限額照常生效 → 無提權、無繞過、無資料外洩向量。
- 一般使用者無法把 `session_user` 變成 `service_role`：API 路徑它是 `authenticator`；直連需要 DB 層 `service_role` 登入權限（等同已擁有資料庫）。
- 唯一反向 fail-closed（預期呼叫者被擋）是 0011 `cleanup_audit_logs`（§3.1）：那是可用性缺陷，不是安全缺陷。
- 因此 R02「不建議停止推送／遠端套用」的結論維持；修復可排入 0014，不須緊急 hotfix。

### 4.3 actor 為 NULL 的影響

| 影響 | 程度 | 說明 |
|---|---|---|
| 無法歸屬到具體管理員 | 中 | service_role JWT 的 `sub` 不是使用者；DB 層永遠無法知道是哪位管理員操作的。歸屬只能由呼叫方（Edge Function／管理流程）補寫第二列（見 §5.4）。 |
| 無法區分「哪一次豁免是哪個管理流程」 | 中 | 無原因欄位；多個管理流程共用同一 `action` 時事後無法區分。須補 `detail` 欄位＋呼叫方約定（見 §5.4）。 |
| 稽核查詢不可行（§5.6 原文） | 中 | 見 §4.4。 |
| 偽造面 | 無 | R02 已驗證：一般使用者無法寫入 `audit_log`（無 INSERT 政策；service_role 繞過 RLS）。NULL actor 不是偽造入口。 |
| B01 假名化交互 | 無 | `actor_id` NULL＋`actor_pseudonym` NULL 滿足 0009 XOR CHECK（兩側皆空允許）；守衛寫的列在帳號刪除時不受影響（actor 不是使用者）。 |

### 4.4 §5.6 稽核查詢為何按原文不可行 — 兩個獨立原因

原文查詢（`sec08/01-context-model.md` §5.6）：「`conversations` 中 `created_at` 當日新增、且無 `audit_log`（`target_type='conversations'`、`target_id = conversations.id`）對應者」。

- **原因一（母體無法枚舉）**：查詢要找的是「service_role 建立的對話」中缺少稽核列的子集，但 `conversations` 沒有角色標記，母體無法定義；按原文跑會把**全部一般使用者對話**列為異常（誤報率 100%）。
- **原因二（守衛自寫使檢查空洞化）**：直連路徑下守衛每次豁免都寫稽核列，檢查永遠通過；API 路徑下守衛不寫列，但那些對話又無法與一般對話區分——檢查在兩條路徑上同時失效。
- **修復**：須補 `conversations.created_by_role` 角色標記（§5.4），查詢改寫為以該欄位定義母體。修訂版查詢見 §5.4.3。

---

## §5 最小修復設計（migration 0014）

### 5.1 設計原則

1. **統一判斷、單一來源**：全庫角色判斷收斂到一個 helper，消除三種模式並存。
2. **最小差異**：只換判斷謂詞，不動計數邏輯、不限額數字、不動情境鍵派生、不動 `evt:`／`standalone:` 前綴（D11 暫緩，見 §8）。
3. **可稽核**：每次豁免皆留痕（守衛自寫＋呼叫方補寫），稽核查詢須可行。
4. **fail-closed 守恆**：修復後豁免只在「確實是 service_role」時生效；判斷函數缺失／異常時寫入被拒，不靜默放行。
5. **0001–0013 檔案凍結**：0014 以 `CREATE OR REPLACE FUNCTION` 覆寫函數本體，不編輯舊檔案；舊檔案註解錯誤以 0014 檔頭註解＋DECISIONS.md 補登，不回頭改舊檔。

### 5.2 核心：統一判斷 helper

```sql
-- 0014：service_role 統一判斷（取代散落的 session_user／current_user 豁免判斷）
-- 為何三分支 OR（缺一不可）：
--   (a) current_role = 'service_role'
--       主判斷。PostgreSQL 文件行為：current_role 反映 SET ROLE 目標，
--       且不受 SECURITY DEFINER 影響（與 current_user 不同）。
--       覆蓋：PostgREST（SET ROLE service_role）＋直連 psql -U service_role
--       ＋ Edge Function 直連 pg（service_role DB 角色）。
--       ⚠ 本分支依賴文件行為，須以 SR-LOCAL-01 在 PostgreSQL 17.12 本地實證
--        （authenticator＋SET ROLE＋DEFINER 函數內四值對照），實證通過前
--         0014 不得視為完成。
--   (b) coalesce((auth.jwt() ->> 'role'), '') = 'service_role'
--       第二證據，與 0008／0009／0010／0012 既有寫法一致。
--       覆蓋 API 路徑；直連時無 JWT → ''，不生效（由 (a)(c) 覆蓋直連）。
--       不用 auth.role()：生產 auth schema 有此函數，但本地 stub 沒有；
--       用 auth.jwt()->>'role' 使 0014 在本地測試庫可直接套用。
--   (c) session_user = 'service_role'
--       直連相容分支。覆蓋直連 SQL（含本地測試 harness 全程 psql -U service_role）。
--       經 API 時恆為 'authenticator'，不生效、無害。
-- 偽造分析：三分支皆不可由 API 使用者偽造——
--   (a) SET ROLE 須為 authenticator 連線池角色或 DB 超級使用者，API 使用者
--       無任意 SQL 執行權；(b) JWT 由 GoTrue 簽發、PostgREST 驗證後才寫入
--       request.jwt.claims GUC；(c) 須 DB 層 service_role 登入權限。
--   直接 SQL 使用者（postgres／service_role DB 角色）本就擁有全部資料權限，
--   不構成新增攻擊面。
-- 函數形態：普通 SQL 函數（STABLE），不須 SECURITY DEFINER——
--   三個判斷來源皆不受 DEFINER 影響；普通函數亦使 R-85（SECURITY DEFINER 計數 17）
--   不變，減少回歸擾動。search_path 不鎖定亦可（無表存取），但為一致性仍鎖定 public。
create or replace function public.is_service_role()
returns boolean
language sql
stable
set search_path = public
as $$
  select current_role = 'service_role'
      or coalesce((auth.jwt() ->> 'role'), '') = 'service_role'
      or session_user = 'service_role';
$$;

-- 授權：0007 的 alter default privileges 已覆蓋未來新建函數的 EXECUTE 授權
-- （anon／authenticated／service_role）；此處顯式授權一次，防預設授權日後被改。
grant execute on function public.is_service_role() to anon, authenticated, service_role;
```

### 5.3 0014 內容清單（第一階段：必須）

| # | 改動 | SQL 草案（要點） | 影響 |
|---|---|---|---|
| 1 | 新增 helper `is_service_role()` | 見 §5.2 | 新增物件 1 個（普通函數）；R-85 不變 |
| 2 | 0013 情境守衛三處判斷替換 | `guard_conversation_context_daily_limit()` 全函數 `CREATE OR REPLACE`：L107／L119／L143 的 `session_user = 'service_role'`／`session_user <> 'service_role'` 改為 `public.is_service_role()`／`not public.is_service_role()`；其餘邏輯（派生、鎖、計數、索引）**一字不動** | 豁免在 API 路徑生效；稽核列開始寫入；UPDATE 回填經 API 可用 |
| 3 | 0003 兩處日限額守衛判斷替換 | `guard_post_daily_limit()` L145、`guard_conversation_daily_limit()` L337：`if session_user = 'service_role' then return new; end if;` 改為 `if public.is_service_role() then return new; end if;` | 管理匯入經 API 不再被 35／15 上限誤擋 |
| 4 | 0004 舉報日限額守衛判斷替換 | `guard_report_daily_limit()` L219 同上 | 同上（10 則上限） |
| 5 | 0001 頭像路徑守衛判斷替換 | `guard_avatar_path()` L109 同上；並修正 L98–L100 錯誤註解（在 0014 檔頭說明，不改 0001 檔案） | 管理流程經 API 設定頭像路徑可用 |
| 6 | 0011 清理函數授權修復 | `cleanup_audit_logs()` L431–L434 改為：`if not public.is_service_role() and session_user <> 'postgres' and not public.is_admin() then raise exception ...; end if;`（保留 postgres 直連分支與管理員分支，只補 service_role 分支） | Edge Function 經 RPC 清理可用；其餘呼叫者仍拒絕 |
| 7 | audit_log 加 `actor_role`＋`detail` 欄位 | 見 §5.4.1 | 稽核列可標角色、可附原因／來源 |
| 8 | 0013 守衛稽核列補角色與來源 | INSERT 改為寫入 `actor_role='service_role'`、`detail=jsonb_build_object('via','guard_conversation_context_daily_limit','role','service_role')`（見 §5.4.2） | 豁免列可與一般列區分；偽造面不變（仍只有守衛／service_role 可寫） |
| 9 | 0013 守衛 UPDATE 分支補變更稽核 | service_role 實際改動 `context_key` 時寫入一列（見 §5.4.2） | 回填／糾正留痕（C1-5／C6-5 要求） |
| 10 | `conversations` 加 `created_by_role` 標記 | 見 §5.4.3 | §5.6 稽核查詢變為可行 |
| 11 | 註解修正 | 0014 檔頭載明：0001／0003／0011／0013 關於 `session_user` 的註解前提（「恆為真實呼叫者」）只在直連成立，API 路徑以 `is_service_role()` 為準 | 防下一輪工人沿用錯誤心智模型 |

**不動的東西**：0001–0013 檔案本體；情境鍵派生（`evt:`／`standalone:`）；計數規則與上限數字；`uq_conversations_context_open`（對 service_role 同樣生效，維持）；RLS 政策；0007 授權（見 §5.6 例外說明）；Pattern A 入口函數（`anonymize_user` 等，見 §3.2）；`is_admin()` 定義。

### 5.4 稽核設計

#### 5.4.1 audit_log 欄位擴充

```sql
-- 角色標記：寫入當下的呼叫角色。守衛自寫列填 'service_role'；
-- 呼叫方補寫列由呼叫方填寫（Edge Function 填 'service_role'，管理員填 'admin'）。
alter table public.audit_log
  add column if not exists actor_role text;

alter table public.audit_log
  add constraint chk_audit_log_actor_role
  check (actor_role is null or actor_role in ('service_role', 'authenticated', 'anon', 'postgres', 'admin'));

-- 結構化附註：原因、來源、舊值／新值等。守衛自寫列只填固定鍵（via／role），
-- 不含使用者輸入；呼叫方補寫列可填 reason（原因須由管理流程提供，DB 不驗證內容）。
-- 注意：0009 的 trg_audit_log_no_contact 掃描自由文字欄位；0014 實作前須核對
-- 該觸發器是否覆蓋 detail（若覆蓋，守衛寫入的固定鍵不受影響；呼叫方寫入的
-- reason 須遵守同一「不得含聯絡方式／UUID」規則，見 §7 R-SR-06）。
alter table public.audit_log
  add column if not exists detail jsonb;

create index if not exists idx_audit_log_actor_role
  on public.audit_log (actor_role, created_at);
create index if not exists idx_audit_log_action_created
  on public.audit_log (action, created_at);
```

不新增 `reason text` 獨立欄位：原因語義各流程不同（代發原因、回填原因、糾正原因），以 `detail.reason` 統一承載，避免欄位膨脹。`actor_id` 保持原樣（NULL 即代表「service_role 身份，無個人歸屬」；個人歸屬見 §5.4.4）。

#### 5.4.2 守衛寫入列（修訂版）

```sql
-- 0013 INSERT 分支步驟 3（取代原 L143–L145）：
if public.is_service_role() then
  insert into public.audit_log (actor_id, action, target_type, target_id, actor_role, detail)
  values (auth.uid(), 'conversation.create.service_role', 'conversations', new.id,
          'service_role',
          jsonb_build_object('via', 'guard_conversation_context_daily_limit',
                             'role', 'service_role'));
  return new;
end if;

-- 0013 UPDATE 分支（新增：service_role 實際改動 context_key 時留痕；
--   未改動（僅其他欄位）不寫列，避免噪音）：
if tg_op = 'UPDATE' then
  if public.is_service_role() then
    if new.context_key is distinct from old.context_key then
      insert into public.audit_log (actor_id, action, target_type, target_id, actor_role, detail)
      values (auth.uid(), 'conversation.context_key.change.service_role', 'conversations', new.id,
              'service_role',
              jsonb_build_object('via', 'guard_conversation_context_daily_limit',
                                 'old_context_key', old.context_key,
                                 'new_context_key', new.context_key));
    end if;
    return new;
  end if;
  -- …原有一般使用者凍結檢查不動…
end if;
```

交易性：與原設計相同——豁免列與對話列同一交易，後續守衛拒絕即一併回滾，無幽靈列。

#### 5.4.3 `conversations.created_by_role` 與修訂版稽核查詢

```sql
-- 角色標記欄位：建立當下的呼叫角色。預設 'authenticated'（一般使用者路徑）；
-- 守衛在 INSERT 分支豁免時改寫為 'service_role'（與 context_key 派生同一位置）。
-- 凍結：UPDATE 分支任何角色皆不得改動（連 service_role 亦不得改； forensic 標記）。
alter table public.conversations
  add column if not exists created_by_role text not null default 'authenticated';

alter table public.conversations
  add constraint chk_conversations_created_by_role
  check (created_by_role in ('authenticated', 'anon', 'service_role'));

-- 寫入點：0013 守衛 INSERT 分支，步驟 2（派生）之後、步驟 3（豁免）之內——
--   只在豁免分支內改寫，其餘路徑保留預設值；不在守衛外另立觸發器（派生與標記同一函數，見 01 §3.4）。
--   if public.is_service_role() then new.created_by_role := 'service_role'; end if;
-- 凍結檢查（併入同一守衛 UPDATE 分支，一般使用者分支之後、service_role 分支之前，
--   即任何角色改動皆拒絕）：
--   if new.created_by_role is distinct from old.created_by_role then
--     raise exception '[F14_CTX_TAMPER] 不允許修改情境識別';
--   end if;
--   （沿用同一錯誤前綴：此欄位與 context_key 同屬情境識別，不另立前綴。）
-- 回填：生產庫遠端尚未套用 0001–0013、尚無對話列，預設值即正確，無須回填；
--   若 0014 日後套用在已有對話列的庫上，須先以 audit_log 對照回填
--   service_role 建立的列，再收緊（部署前置檢查，見 §6.4）。
```

修訂版每月對帳查詢（取代 §5.6 原文不可行版本）：

```sql
-- Q-SR-1：service_role 建立但無守衛稽核列的對話（異常，須追查）
--   母體以 created_by_role 定義；只查 90 天保留期內（0011 清理會刪舊稽核列，
--   超過保留期的缺列無法判定，見 §7 R-SR-04）。
select c.id, c.created_at, c.context_key, c.initiator_id, c.owner_id
from public.conversations c
where c.created_by_role = 'service_role'
  and c.created_at >= now() - interval '90 days'
  and not exists (
    select 1 from public.audit_log a
    where a.target_type = 'conversations'
      and a.target_id = c.id
      and a.action = 'conversation.create.service_role'
  );

-- Q-SR-2：計數對照（應相等；呼叫方補寫列用不同 action，不計入）
select
  (select count(*) from public.conversations
    where created_by_role = 'service_role'
      and created_at >= now() - interval '90 days') as sr_conversations,
  (select count(*) from public.audit_log
    where action = 'conversation.create.service_role'
      and created_at >= now() - interval '90 days') as sr_audit_rows;

-- Q-SR-3：context_key 變更對帳（應全數有變更列）
select c.id, c.created_at
from public.conversations c
where c.created_by_role = 'service_role'
  and not exists (
    select 1 from public.audit_log a
    where a.target_type = 'conversations'
      and a.target_id = c.id
      and a.action = 'conversation.context_key.change.service_role'
  );
--   （註：Q-SR-3 只作「有變更列者皆有紀錄」的抽查方向；無母體標記可列出
--   「曾被改過鍵的對話」，因鍵的舊值只在 detail 內。此為可接受的限制，
--   變更列本身即為完整證據。）
```

#### 5.4.4 個人歸屬：呼叫方補寫第二列（流程約定，非 DB 強制）

DB 層永遠無法知道 service_role 背後的自然人。歸屬方案：

- **管理員代發流程**（Edge Function 或管理後台）：在呼叫 DB 寫入的同一交易／同一操作內，另寫一列 `audit_log`，`action='conversation.create.service_role.caller'`，`actor_id=<管理員 UUID>`（Edge Function 從自身 auth 上下文取得）、`actor_role='admin'`、`target_id=<對話 id>`、`detail=jsonb_build_object('reason', <原因>)`。
- **對帳**：以 `target_id`＋`created_at` 時間窗關聯守衛列與呼叫方列；只有守衛列而無呼叫方列 → 「豁免有痕跡但無人認領」，列入月度異常追查（與 Q-SR-1 同級）。
- **原因**：DB 不驗證原因內容；原因詞彙由管理流程約定（例如 `appeal_proxy` 申訴代提交、`fixture` 夾具、`import` 匯入、`backfill` 回填、`correction` 糾正），寫入 `detail.reason`。
- **C6-5 對應**：此雙列制即 R02 §6 C6-5「守衛本身寫入＋每月稽核列出無對應列的操作」的可行化版本；跨系統（InstaBox）對帳須另行協調（見 §8）。

### 5.5 第二階段硬化（建議，非最小修復；須協調員另行確認是否納入 0014）

將 Pattern C 的 10 處 `current_user` 豁免判斷一併改為 `public.is_service_role()`。理由：消除「日後改為 DEFINER 即 fail-open」的潛在風險，統一全庫判斷來源。風險：改動面擴大（10 個函數），須完整回歸證明行為零變化。若協調員要求嚴格最小修復，第二階段可獨立為 0015，本輪只做第一階段（§5.3）。

### 5.6 錯誤碼

- **無新增 DB 錯誤前綴**。豁免生效後，管理員代發不再誤觸 `[F14_CTX_DAILY]`／`[F14_CTX_OPEN]`；一般使用者路徑的三個前綴（`[F14_CTX_DAILY]`／`[F14_CTX_OPEN]`／`[F14_CTX_TAMPER]`）語義不變。
- `uq_conversations_context_open` 的 23505 → `[F14_CTX_OPEN]` 對映（UI V2 契約）不變；該索引對 service_role 同樣生效（0013 設計已定，豁免不繞過唯一索引）。
- `is_service_role()` 缺失時的行為：0014 若部分套用（helper 未建而守衛已替換），寫入時拋 `42883 function does not exist`，屬 fail-closed（寫入被拒、可見錯誤）；0014 檔內 helper 須置於所有替換之前，且 migration 以單一交易套用，此情境只在手動分段執行時出現，部署指引須註明不得分段。

### 5.7 本地可驗證 vs 須 REMOTE TEST REQUIRED

| 項目 | 驗證環境 | 說明 |
|---|---|---|
| `current_role` 在 DEFINER 內反映 SET ROLE（SR-LOCAL-01） | 本地 | PostgreSQL 17.12＋`authenticator`＋`SET ROLE` 模擬；須在 0014 定稿前實證 |
| helper 三分支真值表、守衛替換、稽核列、對帳查詢 | 本地 | 全部可在隔離庫驗證（§6） |
| 333 全量回歸＋反序 | 本地 | 同上 |
| 豁免經真實 PostgREST 生效（SR-API-01） | **REMOTE TEST REQUIRED** | 須遠端套用後，以 service_role key 經 Data API 建對話實證（R02 R-2 保留項） |
| `cleanup_audit_logs` 經真實 RPC 可呼叫（SR-API-02） | **REMOTE TEST REQUIRED** | 須遠端套用後，以 service_role key 經 RPC dry-run 實證 |
| 管理員代發端到端（Edge Function＋呼叫方補寫列） | **REMOTE TEST REQUIRED** | 須 A02 Edge Function 部署後；V0.2 階段無此流程，列為 V0.3／Stage C 追蹤 |
| `auth.role()` 與 `auth.jwt()->>'role'` 在生產的一致性 | **REMOTE TEST REQUIRED** | 僅作抽查；0014 不用 `auth.role()`，此項為文件完整性 |

---

## §6 測試計畫

### 6.1 受影響的既有測試（須重跑；預期原則：除註明外全部維持）

| 測試 ID | 套件 | 與本修復的關係 | 預期變化 |
|---|---|---|---|
| B07-14r／14s | 16-b07 | service_role 豁免（直連路徑） | **維持 PASS**；直連路徑行為不變。若 FAIL 即為回歸 |
| B07-14f～14t（15 項） | 16-b07 | 情境守衛全套 | 維持 PASS（計數／派生邏輯未動） |
| R-51-SR／R-82-SR／R-83-SR | reviews service_role 對照 | 同一豁免語義家族 | 維持 PASS |
| G-17～G-20 | 授權層探針 | 0007 未動 | 維持 PASS |
| F09-PAUSE-02 | 00b 鏡像證明 | 0007／0013 REVOKE 未動 | 維持 PASS |
| R-85 | SECURITY DEFINER 清單（17 個） | helper 為普通函數 | **維持 17**；若實作改 helper 為 DEFINER，須同步更新 R-85 為 18（須在實作批註明） |
| S0 組（06，9 項） | 帳號刪除 | `anonymize_user` 未動；但其內部 UPDATE 會觸發 0013 UPDATE 分支（新稽核列寫入路徑） | 維持 PASS；另須確認匿名化流程不因新增稽核列而多出非預期列（見 SR-LOCAL-12） |
| B04 組（14，含清理測試） | 14-b04 | `cleanup_audit_logs` 授權改動 | 既有 postgres／管理員路徑維持 PASS；新增 service_role 路徑見 SR-LOCAL-09 |
| B01 組（12，39 項） | 12-b01 | audit_log 加欄位 | 維持 PASS；須確認 XOR CHECK／no_contact 觸發器與新欄位無衝突（見 SR-LOCAL-11） |
| B05 組（15） | 15-b05 | `protect_favorite_snapshot` 未動（第一階段） | 維持 PASS |
| 03 RLS／07 S2／04 並行／B07-PAR-02～05 | 各套件 | 回歸基線 | 維持 PASS；總數 333 須重算為 333＋新增項 |
| 05-grant-check | 授權 | helper EXECUTE 授權 | 維持 PASS；新增 helper 授權探針見 SR-LOCAL-02 |

### 6.2 新增測試（本地，檔案建議：`dbtest/17-sr-tests.sql`＋harness 擴充）

前置：harness 須新增 `authenticator` 角色（PostgREST 登入角色替身）及 `SET ROLE` 模擬；stub `auth.jwt()` 已讀 `app.role`，可模擬 JWT 角色；`request.jwt.claims` 不須模擬（0014 不用 `auth.role()`）。

| 測試 ID | 類別 | 內容 | 預期 |
|---|---|---|---|
| SR-LOCAL-01 | 機制驗證 | 以 `authenticator` 連線＋`SET ROLE service_role`，在 SECURITY DEFINER 函數內讀 `session_user`／`current_user`／`current_role`／`auth.jwt()->>'role'` 四值 | `authenticator`／擁有者／`service_role`／`service_role`；此項為 0014 定稿的前置關卡 |
| SR-LOCAL-02 | 正常路徑 | `is_service_role()` 四路徑真值表：直連 service_role／直連 postgres／SET ROLE service_role／SET ROLE authenticated（＋app.role 對照） | 依序 true／false／true／false；且 `app.role` 與 DB 角色不一致時以 DB 角色為準（記錄行為） |
| SR-LOCAL-03 | 豁免路徑（API 模擬） | `authenticator`＋`SET ROLE service_role`＋`app.role='service_role'` 建同情境第 2 條對話 | 放行；`context_key` 已派生；稽核列 1 筆且 `actor_role='service_role'`、`actor_id` NULL；`created_by_role='service_role'` |
| SR-LOCAL-04 | 豁免路徑（直連） | `psql -U service_role` 同 SR-LOCAL-03 | 放行；與 0013 既有 B07-14r 一致（雙路徑對照） |
| SR-LOCAL-05 | 偽造路徑 | authenticated（SET ROLE authenticated＋app.role authenticated）同情境第 2 條被拒；自帶 `context_key` 被拒 `[F14_CTX_TAMPER]`；自帶 `created_by_role` 被拒；直接 INSERT `audit_log` 被 RLS 拒絕 | 全部拒絕；錯誤前綴正確 |
| SR-LOCAL-06 | 稽核 | Q-SR-1／Q-SR-2 在「豁免有列」時回 0 異常、計數相等；手動刪一列稽核列後 Q-SR-1 命中該對話（以測試庫手動 DELETE 模擬缺列，僅測試用） | 查詢可行；缺列可被發現 |
| SR-LOCAL-07 | 豁免路徑（UPDATE） | service_role 改 `context_key` 放行＋寫入 `conversation.context_key.change.service_role` 列（detail 含舊／新鍵）；一般使用者改被拒 | 如預期；`created_by_role` 改動被拒（任何角色） |
| SR-LOCAL-08 | 豁免路徑（日限額） | API 模擬 service_role 連建 36 則帖子／16 條對話／11 則舉報皆放行；authenticated 對照組在上限處被拒 | 豁免生效；一般使用者限額不變 |
| SR-LOCAL-09 | 豁免路徑（清理） | API 模擬 service_role 呼叫 `cleanup_audit_logs(dry_run)` 成功；authenticated 被拒；postgres 直連成功 | 如預期 |
| SR-LOCAL-10 | 並行 | 兩路徑同時豁免寫入（API 模擬 service_role＋直連 service_role 同情境各建 1 條，先關閉前一條）不互相干擾；鎖順序不變（B07-PAR-02 模式重跑） | 全部放行；無死結 |
| SR-LOCAL-11 | 相容 | audit_log 新欄位與 0009 XOR CHECK／`trg_audit_log_no_contact`／假名回填無衝突；B01 套件全數重跑 | B01 39 項維持 PASS |
| SR-LOCAL-12 | 相容 | S0 匿名化全流程重跑：`anonymize_user` 內部 UPDATE 不因 0013 UPDATE 分支新稽核列而失敗；匿名化後稽核列數符合預期（新增列只在實際改鍵時出現，匿名化不改鍵故為 0） | S0 9 項維持 PASS |
| SR-LOCAL-13 | 回歸 | 完整回歸 333＋新增項（標準、重複、反序三輪） | 全數 PASS；總數重算後寫入 TEST_PLAN.md |

### 6.3 新增測試（遠端，REMOTE TEST REQUIRED）

| 測試 ID | 內容 | 前置 |
|---|---|---|
| SR-API-01 | 以 service_role key 經 Data API 建同情境第 2 條對話，驗證放行＋稽核列 `actor_role='service_role'`（R02 R-2 的實證） | 遠端套用 0001–0014 |
| SR-API-02 | 以 service_role key 經 RPC 呼叫 `cleanup_audit_logs(p_dry_run=>true)`，驗證可呼叫 | 同上 |
| SR-API-03 | 以 authenticated key 建同情境第 2 條對話，驗證仍被拒（對照） | 同上 |
| SR-API-04 | 以 service_role key 經 Data API 改 `posts.event_id`，驗證放行（`guard_post_event_link` 對照組，預期本就正常） | 同上 |

### 6.4 部署前置檢查（0014 套用時）

1. `SR-LOCAL-01` 已通過（`current_role` 文件行為實證）。
2. 生產庫對話列為空（遠端尚未套用 0001–0013）→ `created_by_role` 預設值即正確，無須回填；若屆時已有對話列，須先以 audit_log 對照回填再套用。
3. 0014 檔內順序：helper 建置在所有守衛替換之前；單一交易套用，不得分段。
4. 套用後重跑 Q-SR-2（應為 0／0）及既有回歸探針 G-17。

---

## §7 風險及殘留

| 編號 | 風險／殘留 | 程度 | 處理 |
|---|---|---|---|
| R-SR-01 | `current_role` 文件行為若與實測不符（PostgreSQL 版本差異） | 中 | SR-LOCAL-01 為前置關卡；若實測不符，改為雙條件 `(b) OR (c)`（即 R02 建議的 `auth.jwt()->>'role' OR session_user`），放棄 `(a)`，不硬推 |
| R-SR-02 | 修復後 service_role 經 API 的豁免**首次真正生效**：過去被限額擋下的管理流程突然放行 | 低 | 行為改變是批准的例外本意；但首次管理員代發前須先完成 SR-API-01 實證（R02 要求保留） |
| R-SR-03 | `created_by_role` 只標記 `conversations`，其他表的 service_role 操作仍無行級角色標記 | 低 | 本任務範圍只覆蓋對話豁免稽核（R02 §5.3）；其他表的對帳仍依賴各守衛自寫列，跨表統一標記屬 V0.3 範圍 |
| R-SR-04 | 90 天保留期外對帳不可行（0011 清理刪舊稽核列） | 低 | 已批准的保留政策（D015）的固有後果；Q-SR-1 限 90 天內，文件載明，不視為缺陷 |
| R-SR-05 | `posts.event_id` 事後糾正仍無守衛自寫稽核列（只靠呼叫方約定） | 中 | 超出最小修復範圍；建議 V0.3 在 `guard_post_event_link` 增補變更列（比照 §5.4.2），本輪登記不實作 |
| R-SR-06 | `detail.reason` 由呼叫方自由寫入，可能含聯絡方式／UUID，觸發 0009 `trg_audit_log_no_contact` 或寫入敏感資料 | 低 | 0014 實作前核對該觸發器覆蓋範圍；管理流程約定 reason 只用固定詞彙（`appeal_proxy`／`fixture`／`import`／`backfill`／`correction`），不得寫自由文字 |
| R-SR-07 | helper 採三分支 OR：任一分支誤判即豁免成立 | 低 | 三分支皆不可由 API 使用者偽造（§5.2）；本地測試須覆蓋「authenticated＋偽造 app.role」組合，證明 DB 角色分支不被 JWT 分支反向利用（見 SR-LOCAL-02 備註：不一致組合在生產不會出現，因 PostgREST 由同一 JWT 派生兩者） |
| R-SR-08 | 本地測試環境現況：PostgreSQL server 已隨 VM 更換消失（HANDOFF 記載），SR-LOCAL 系列目前 **NOT RUN** | — | 本文件為設計，不含測試執行；實作批須先重建測試庫（`rebuild-pg17.sh`）再跑 SR-LOCAL 系列，不得虛報 |

---

## §8 暫緩項與須另行批准項

### 8.1 屬於 D11 暫緩範圍（本文件不得寫成已定案）

- **F-14 結構化欄位或前綴選擇（HQ-PM-D11，未批准）**：情境鍵應為 `evt:` 前綴、結構化欄位、或其他前綴方案的三選一，本文件**不決定、不推薦、不預設**。0014 只換角色判斷，不動 `context_key` 派生邏輯（`'evt:' || event_id`／`'standalone:' || post_id` 維持 0013 原樣）。
- **Event／Context 契約（HQ-PM-D06）**：獨立永久 Event UUID 的具體 Event／Context 契約須經 PM 聯合審批後實作；本文件不涉及、不設計。
- **活動註冊表 M2**：`event_id` 值域驗證升級（`known_events` 表＋FK／存在性檢查）屬 V0.3，不在本文件範圍。

### 8.2 須 PM／協調員另行批准（本文件只提案，不構成授權）

| 項 | 批准方 | 說明 |
|---|---|---|
| migration 0014 的實作與遠端套用 | PM／使用者 | 含 helper、守衛替換、audit_log 欄位、`created_by_role` 欄位；實作批另立任務（D08：限已批准任務） |
| `conversations.created_by_role` 新欄位 | PM | 新增 schema 欄位（非 D11，但屬結構變更）；若不批准，§5.6 查詢維持不可行，Q-SR-1／Q-SR-2 改為「只計稽核列總數、不查缺列」的降級版 |
| 第二階段硬化（Pattern C 10 處改為 helper） | 協調員 | 可納入 0014 或獨立為 0015；見 §5.5 |
| SR-API-01～04 遠端驗證 | 使用者 | 須遠端套用後執行；首次管理員代發前必須完成 SR-API-01 |
| C6-5 跨系統對帳（InstaBox） | PM（聯合） | 雙列制與對帳查詢為 CHASING 側設計；InstaBox 側是否採用同一 action 命名與欄位，須聯合確認 |

### 8.3 本文件已定案的部分（不須再批准，僅供實作批遵循）

- 核查結論（§1／§3／§4）：豁免 API 路徑靜默失效、fail-closed、actor NULL、§5.6 不可行。
- 修復技術選型：`current_role` 為主判斷＋`auth.jwt()->>'role'`＋`session_user` 三分支 OR（但 SR-LOCAL-01 實證為前置關卡，若實測不符則退回雙條件，見 R-SR-01）。
- 不動清單（§5.3 末段）：情境鍵派生、計數規則、上限數字、RLS、0007、Pattern A 入口函數。

---

## 附錄 A：全庫角色判斷模式總表（核查依據）

| 模式 | 判斷式 | 出現位置 | 經 API | 直連 | DEFINER 安全 |
|---|---|---|---|---|---|
| B | `session_user = 'service_role'` | 0001 L109、0003 L145／L337、0004 L219、0011 L431、0013 L107／L119／L143 | ✗ | ✓ | ✓（session_user 不受 DEFINER 影響） |
| A | `auth.jwt()->>'role' = 'service_role'` | 0008 L263、0009 L285／L475、0010 L133／L320／L345／L397／L539／L749、0012 L243 | ✓ | ✗（無 JWT） | ✓ |
| A＋B 混合 | `current_user = 'service_role' OR auth.jwt()->>'role' = 'service_role'` | 0010 L175–L176（`guard_deletion_in_progress`，非 DEFINER） | ✓ | ✓（current_user 分支） | —（函數明定不得改為 DEFINER） |
| C | `current_user = 'service_role'`／`<>` | 0001 L64／L145／L166、0003 L52／L61／L233／L501、0004 L161／L171、0005 L51、0012 L141／L197、0013 L201 | ✓（普通函數） | ✓（普通函數） | ✗（改為 DEFINER 即恆真） |
| 新（0014） | `is_service_role()`（三分支 OR） | 0014（提案） | ✓ | ✓ | ✓ |

## 附錄 B：引用來源

- R02 報告：`~/workspace/goals/chasing-idol-itinerary-website/files/SEC-08-恢復交付報告.md` §5.3、§6 C1–C6（C6-5）、§7 R-2／R-3。
- 設計：`sec08/01-context-model.md` §3.5（受控例外）、§5.6（稽核查詢，原文不可行）、§4.1（0013 物件清單）。
- 決策：DECISIONS.md 第 4 項（service_role 受控維護例外）、HQ-PM-D05～D10（L384–391）、D11 暫緩註記。
- Migration：0001 L98–L109、0003 L124–L145／L337、0004 L210–L219、0005 L71–L91、0008 L220–L263、0009 L271–L285、0010 L125–L176、0011 L384–L434、0012 L136–L243、0013 全檔。
- 測試：`dbtest/00-setup.sql`（stub auth.jwt／app.role）、`dbtest/rebuild-b07.sh` L148–L192、16-b07-tests.sql B07-14r／14s、TEST_PLAN.md（R-51-SR／R-82-SR／R-83-SR、G-17～G-20、R-85）。
