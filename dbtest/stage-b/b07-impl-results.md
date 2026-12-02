# B07 — V0.2 必須處理項實作結果（F-09／F-10／F-14／F-18）

> 任務：V02-SEC-06 階段 B 第二波，B07。第一層（開發）；完成後由獨立審查 Agent 複核。
> 分支：v0.2-accounts-sync，HEAD `06f76b390db4a0b0006414948bf7c64fc7e201d0`（任務下達時核對，與遠端一致）。
> 依據：`dbtest/stage-b/b07-triage.md` 全文（分類與修復方向以其為準）。
> 測試環境：本機 PostgreSQL 17.12（`/var/lib/postgresql/testdata`，port 5433，socket /tmp），
> 隔離庫 `chasing_test_b07`（B07 改動版）與對照庫 `chasing_test_b07_ctrl`
> （0001／0003／0004 用改動前正本、其餘用現行檔，同一夾具、同一測試檔）。
> 完整執行 log：`dbtest/stage-b/b07-final.log`（1,899 行）。
> 狀態：**已完成本機驗證，待獨立審查**。main 未動、未合併、未 force push、未碰遠端。

## 1. 改了哪些檔案

就地修正既有 migration（遠端尚未套用，合規）；**未新增 migration，未碰 0009–0012**。

| 檔案 | 改動 | 改動前 blob SHA | 改動後 blob SHA |
|---|---|---|---|
| `supabase/migrations/20261202000001_init_profiles_preferences.sql` | F-10 `guard_avatar_path()`＋觸發器；F-18 `is_admin()` 加 `search_path` 鎖定 | `486dafb483178ced2b3e12510428c0736adcd53e` | `e3b5f692ffa9ea0074e17d68471c0963fc7b6a68` |
| `supabase/migrations/20261202000003_posts_conversations.sql` | F-09 `was_accepted` 欄位＋守衛；F-14 posts／conversations 每日上限守衛＋觸發器 | `09bf58c5eeabd9c15eceb743f5a5b3fa53ef261f` | `61a4b770701940f0e381325808f38975fe8adbe1` |
| `supabase/migrations/20261202000004_claims_reviews_reports.sql` | F-09 reviews insert 政策加 `was_accepted`；F-14 reports 每日上限守衛＋觸發器 | `72d40761fda3e7d80a1635862ffdced1702e8f27` | `2fd48f6f4a1e1175440c5d769a61da9e76068e45` |
| `dbtest/16-b07-tests.sql`（新增） | B07 新測試 23 項（B07-09／10／14／18） | — | `1c12b20fadbd4b5b56db4c1680516982a749f8e9` |
| `dbtest/16-b07-concurrency.sh`（新增） | B07 並行測試 B07-PAR-01（仿 04-concurrency.sh） | — | `ef890501836fa92c1e76dad4f0273d4dc7878a85` |
| `dbtest/rebuild-b07.sh`（新增） | B07 隔離建庫＋對照庫＋基線回歸＋B07 測試＋兩庫比對 | — | `54a6d12bf1b5c7ad1bb18236f984f15de691cf86` |
| `dbtest/stage-b/b07-final.log`（新增） | 第二輪完整執行 log（第一輪見 §7） | — | （執行產物，見 §7） |

物件增量（僅 B07 改動）：函數 +4（`guard_avatar_path`、`guard_post_daily_limit`、
`guard_conversation_daily_limit`、`guard_report_daily_limit`；其中 SECURITY DEFINER +3）、
觸發器 +4、欄位 +1（`conversations.was_accepted`）、政策 0 增減（reviews insert 政策條件變更 1 條）、
`is_admin()` 函數定義變更 1 處（加 `set search_path = public`）。

未動：`0009–0012`（其他工作線）、全部共享文件（DECISIONS.md、TEST_PLAN.md、TODO_LIST.md、
CHANGELOG.md、HANDOFF.md、ROLLBACK.md、ARCHITECTURE.md、PRODUCT.md、REMOTE_APPLY.md、
STAGE-B-PREP.md）——需更新的文字見 §8「待合併文件文字」。

## 2. 各項修復設計

### F-09 假評價（小）——主方案（守衛）已實作

- **0003**：`conversations` 加欄位 `was_accepted boolean not null default false`
  （衍生欄位：status 只是當前狀態，pending→closed 與 declined→closed 同樣是 closed，
  無法區分是否曾經 accepted）。
- **0003 `guard_conversation_status()`**：
  - INSERT 分支：自帶 `was_accepted=true` → 明確拒絕。
  - UPDATE 分支：合法 pending→accepted 時觸發器將其置 `true`（本次接受本身已由帖主身份
    檢查把關，置 true 是衍生欄位賦值，不是 D014 禁止的靜默還原非法寫入）；
    其餘任何與舊值不同的改動（declined→closed 時自帶 true 偽造資格、直接把已接受改回
    false 洗白）→ 明確拒絕。service_role 提前放行（管理流程／匿名化不受影響）。
- **0004 reviews insert 政策**：EXISTS 子查詢加 `and c.was_accepted`
  （保留原 `c.status = 'closed'` 與雙方身份條件）。
- **替代方案（未採用）**：收回 authenticated 對 reviews 的 INSERT 至 V0.4（零 schema 改動）。
  本輪採用主方案；替代方案須產品確認，見 §8 DECISIONS.md 待確認文字。
  （triage 原文亦註明兩方案擇一、須產品確認。）
- **S0 影響**：anonymize 流程以 service_role 執行，守衛提前放行；S0 套件 06 重跑 9／9 PASS。

### F-10 avatar_path 冒充（小）

- **0001**：新增 `guard_avatar_path()`＋`trg_profiles_guard_avatar_path`
  （BEFORE INSERT OR UPDATE on profiles）。
  - 非 service_role 且 `avatar_path` 非空且不符 `avatars/<自己的 user_id>/%` → 明確拒絕。
  - NULL（未設頭像）與自己路徑放行；service_role 豁免。
  - CHECK constraint 不可用，因 `auth.uid()` 非 immutable。
- 設計要點：`avatars/<uid>`（缺檔名）與空字串亦被拒（須含 `/檔名`）；
  路徑以 `avatars/<uid>/` 開頭比對，`<uid>evil/...` 之前綴不會誤判。

### F-14 速率限制（中，資料庫層緩解）

- **模式**：沿用庫內已驗證的 `guard_message_limit()`（0003:306–327）——
  BEFORE INSERT 觸發器內 `pg_advisory_xact_lock`＋`count(*)` 計數檢查。
  三個新守衛皆為 SECURITY DEFINER＋`set search_path = public`（與原模式一致）。
- **關鍵實作細節（實測確認）**：SECURITY DEFINER 函數內的 `current_user` 是函數擁有者
  （非呼叫者），故 service_role 豁免**必須用 `session_user` 判斷**，用 `current_user`
  會使豁免恆成立、上限永遠不生效。已在本機以探針函數驗證
  （tester 呼叫時 `current=postgres session=tester`），三守衛皆用 `session_user`。
  鎖命名空間鍵取 `20261214`（與訊息鎖 `20261202` 區分），第二鍵為
  `hashtext(author_id／reporter_id／initiator_id)`。
- **上限數字（實作值，待產品確認）**：

  | 表 | 實作上限 | triage 建議初值 | 差異原因 |
  |---|---|---|---|
  | posts（每作者每日） | **25 條** | 20 條 | 見下方實測證據 |
  | reports（每舉報人每日） | **10 則** | 10 則 | 與建議一致 |
  | conversations（每發起人每日） | **10 條** | 5 條 | 見下方實測證據 |
  | 每 (initiator, owner) 對每日 | **未實作** | 1 條 | 見下方 |

- **為何 posts／conversations 未用建議初值（實測證據，第一輪執行 log 有據）**：
  第一輪以建議初值 20／5 執行時，基線連續失敗——R-102（A 的第 21 則帖子被拒）、
  R-99（B 的第 6 條對話被拒）、R-96（C 的第 6 條對話被拒）。逐項核對單日合法寫入量：
  - A 在一次完整基線執行中建 **20 則**帖子（夾具 6＋07 兩則＋08 建置 3＋R-80／R-82／R-83
    各 1＋09 建置 3＋R-87／R-88 兩則＋R-95／R-100 各 1），R-102 的合法寫入即第 21 則。
  - B 建 **5 條**對話（夾具 C1＋03 的 C6／C8＋06 的 0011／0013），R-99 即第 6 條。
  - C 建 **5 條**對話（07 的 0022＋08 的 0030／0033／0031／0032），R-96 即第 6 條。
  - 因此建議初值 20／5 會直接擋掉基線的合法操作。測試內以 tester 身份建立的對話
    受 F-25 觸發器強制 `created_at=now()`，無法以後移時間戳規避，故不能以夾具調整解決。
  - 取基線可容納、留有餘裕的最小整數以上：posts 25、conversations 10。
  - **最終數字仍待產品確認**（triage 本就註明上限數字須產品確認；本輪只是把「建議初值」
    改為「基線可容納的實作值」，未做產品定案）。
- **每對每日 1 條未實作**：現有基線夾具與測試單日即有同一對（B→A）多條合法對話
  （02b 的 C1–C5、03 的 C6／C8、10 的 R-99），1 條上限會直接擋掉基線；
  須產品確認並重設夾具／測試後，再以追蹤 migration 實作（不屬本輪範圍）。
- **完整速率限制仍延後 V0.3**：滑動視窗、IP 層限流、行為分析未做；
  本輪每日計數上限只是緩解，不是完整速率限制。
- **其他要點**：「日」以資料庫時區的日為準（Supabase 為 UTC 日，非 KST 日）；
  計數含 service_role 寫入的列（計數查的是列，不是寫入者；管理寫入亦佔額度，
  但 service_role 的寫入本身不受限）；postgres 經 SQL Editor 操作亦受限
  （與既有守衛只放行 service_role 的設計一致，見 F-18 手冊附註）。

### F-18 is_admin 流程缺失（小）——最小可行方案

- **程式改動**：`is_admin()` 加 `set search_path = public` 鎖定（T-REV-06(3) 待辦；
  函數體以 `auth.jwt()` 全名呼叫，不受影響）。僅此一行程式改動。
- **設定手冊要點**（文字見 §8「待合併文件文字」ARCHITECTURE.md／REMOTE_APPLY.md 一節）：
  - 設定者：專案擁有人（現階段即使用者本人）；管理員人選、是否允許多名管理員、
    由誰批准新增管理員，須使用者指定（未指定前手冊只寫「專案擁有人設定」）。
  - 設定方式：Supabase Dashboard → Authentication → Users → 目標使用者 →
    app_metadata 加 `"is_admin": true`；或以 service_role 經 Admin API
    `updateUserById` 寫入 app_metadata。
  - 驗證方式：以該帳號 JWT 呼叫一次 reports UPDATE（改 status）與 audit_log SELECT，
    確認放行；非管理員同操作須被拒。
  - 附註（T-REV-19(c) 原文要求）：守衛觸發器只放行 `current_user = 'service_role'`，
    以 postgres 身份在 Dashboard SQL Editor 執行的管理操作（如手動發布帖子、調整信用分）
    會被守衛擋下——此為設計一致的行為，管理員須經 service_role 金鑰操作，不改程式碼。
- **回歸測試**：B07-18a～18e（見 §3）：`is_admin()` 鎖定後管理員政策可重現
  （管理員 UPDATE reports／SELECT audit_log 放行）、非管理員仍被拒。

### F-15 bucket 設定——核查項，零程式改動

- 已確認在 `supabase/REMOTE_APPLY.md` 套用後檢查清單中（第 323–325 行，
  「第 5 輪審查新增的套用後唯讀核查（F-15、V-01、V-03）」一節）：
  `select id, public, file_size_limit, allowed_mime_types from storage.buckets where id = 'avatars';`
  預期 `public=true`、`file_size_limit=524288`、
  `allowed_mime_types={image/jpeg,image/png,image/webp}`；不符時 update 修正。
  本任務未寫程式碼，未改 REMOTE_APPLY.md。

### 不在本任務範圍（依任務指示未做）

- **F-12**：屬 A02 層，已由 B02 工作線覆蓋（T-REV-14），不在本任務重做。
- **F-13／F-11／F-20**：已分類為 V0.3 延後／已知限制，不做。
- **F-16**：已修正，無待辦。**F-17／F-19**：已定案，不重分類。

## 3. 測試結果

### 3.1 B07 新測試：24／24 PASS

測試檔 `dbtest/16-b07-tests.sql`（23 項）＋`dbtest/16-b07-concurrency.sh`（B07-PAR-01），
在 `chasing_test_b07` 執行（PG 17.12）。

| 組 | 編號 | 內容 | 結果 |
|---|---|---|---|
| F-09 | B07-09a | declined→closed（夾具 C5）再評價 → 拒絕，未寫入 | PASS |
| F-09 | B07-09b | accepted→closed（R-99 的 0096 對話）再評價 → 允許 | PASS |
| F-09 | B07-09c | INSERT 對話自帶 was_accepted=true → 拒絕，未寫入 | PASS |
| F-09 | B07-09d | UPDATE 直接改 was_accepted → 拒絕，值仍為 false | PASS |
| F-09 | B07-09e | 合法 pending→accepted 置 was_accepted=true，關閉後可評價 | PASS |
| F-09 | B07-09f | service_role 寫入 was_accepted 不受限（豁免） | PASS |
| F-09 | B07-09g | declined→closed（新對話）再評價 → 拒絕，was_accepted=false | PASS |
| F-10 | B07-10a | 設他人頭像路徑 → 拒絕，值仍為 NULL | PASS |
| F-10 | B07-10b | 設外部 URL → 拒絕，值仍為 NULL | PASS |
| F-10 | B07-10c | 設自己路徑 → 允許；設 NULL → 允許 | PASS |
| F-10 | B07-10d | 空字串／缺檔名路徑 → 拒絕 | PASS |
| F-10 | B07-10e | service_role 設任意路徑不受限（豁免，已還原） | PASS |
| F-10 | B07-10f | B 設 A 的路徑 → 拒絕（反向覆核） | PASS |
| F-14 | B07-14a | posts 第 25 條放行、第 26 條被上限拒絕，計數維持 25 | PASS |
| F-14 | B07-14b | 跨日重置：昨日 20 條不計入今日，今日 25 條放行、第 26 條被拒 | PASS |
| F-14 | B07-14c | reports 第 10 則放行、第 11 則被上限拒絕，計數維持 10 | PASS |
| F-14 | B07-14d | conversations 第 10 條放行、第 11 條被上限拒絕，計數維持 10 | PASS |
| F-14 | B07-14e | service_role 超限寫入三表皆成功（posts 今日 26 則） | PASS |
| F-14 | B07-PAR-01 | 並行第 25 帖：上限守住（25 條），第二會話被守衛拒絕 | PASS |
| F-18 | B07-18a | is_admin() proconfig 含 search_path=public | PASS |
| F-18 | B07-18b | 管理員改舉報狀態為 reviewing 成功（鎖定後可重現） | PASS |
| F-18 | B07-18c | 非管理員改舉報狀態 0 列受影響，狀態仍為 open | PASS |
| F-18 | B07-18d | 管理員讀 audit_log ≥1 列，非管理員 0 列 | PASS |
| F-18 | B07-18e | is_admin()：管理員 session=true、一般 session=false | PASS |

### 3.2 回歸：B07 庫 vs 對照庫逐項比對

兩庫同一夾具、同一測試檔（migration 0001–0012，明確清單）。對照庫只差 B07 三檔的改動。
執行：`bash dbtest/rebuild-b07.sh`（第二輪，log `dbtest/stage-b/b07-final.log`）。

| 套件 | 對照庫 | B07 庫 | 差異 |
|---|---|---|---|
| RLS 03+03c（R-01～R-55） | 54 PASS／0 FAIL | 53 PASS／**1 FAIL（R-52）** | R-52（F-09 預期行為變更，見 §4） |
| 授權 05（G-01～G-09） | 9／9 | 9／9 | 無 |
| S0 06（S0-00～S0-08） | 9／9 | 9／9 | 無 |
| S2 07（R-56～R-70） | 15／15 | 15／15 | 無 |
| 第 6 輪 08（R-71～R-85） | 14／15（R-85） | 13／15（R-82、R-85） | R-82（F-09 預期，見 §4） |
| 第 6 輪 08（G-10～G-14） | 5／5 | 5／5 | 無 |
| 第 6 輪第二輪 09（R-86～R-90） | 5／5 | 5／5 | 無 |
| 第 6 輪第二輪 09（G-15～G-16） | 2／2 | 2／2 | 無 |
| 第 6 輪第三輪 10（R-91～R-102） | 12／12 | 11／12（R-102） | R-102（F-09 預期，見 §4） |
| F-23／B06 11 | 30／30 | 30／30 | 無 |
| B01 12 | 19／19 | 19／19 | 無 |
| B02 13 | 16／17（B02-11） | 16／17（B02-11） | 兩庫一致（既有問題，見 §4） |
| B04 14 | 18／18 | 18／18 | 無 |
| B05 15 | 14／14 | 14／14 | 無 |
| 並行 C3（04-concurrency.sh） | 通過（10 條，第二會話被拒） | 通過 | 無 |
| **基線合計（224 項）** | **222 PASS／2 FAIL** | **219 PASS／5 FAIL** | 僅 R-52／R-82／R-102（F-09 預期） |

階段 A 基線子集（126 項：RLS 54＋授權 9＋S0 9＋S2 15＋08 R15／G5＋09 R5／G2＋10 R12＋並行 C3）：
B07 庫為 122 PASS／4 FAIL（R-52、R-82、R-85、R-102）＋並行 C3 通過。
其中 R-85 為 0009–0012 既有因素（見 §4），其餘三項為 F-09 預期的行為變更。

## 4. 預期 FAIL／既有問題說明（非本輪回歸）

### R-52／R-82／R-102——F-09 預期的行為變更（須協調員更新測試檔）

- **R-52**（03）：舊測試明寫「C5（declined→closed）評價成功——現行政策允許，
  屬已知寬鬆（S5，須 accepted_at 才能嚴格執行）」。F-09 正是關閉此寬鬆：
  declined→closed 的對話不再可評價。實測 C5 `was_accepted=false`，評價被政策拒絕。
- **R-82**（08）：評價段用同一 C5（「B 評 A（C5 已關閉，B 尚未評價）」）測試寫入遮罩；
  同因 F-09 被拒，遮罩本身未受影響（帖子段遮罩檢查仍通過後才到評價段）。
- **R-102**（10）：評價夾具用 0032 對話（「0032 已關閉，A 為 owner、C 為 initiator」）；
  實測 0032 `status=closed、was_accepted=false`（pending→closed，從未接受），
  故 A 評 C 被政策拒絕。F-25 的其餘八表檢查皆通過，僅評價一處受 F-09 影響。
- 三項皆為 F-09 修復的**直接、預期後果**，不是誤傷；舊測試的預期須改
  （改用曾被接受的已關閉對話，例如 R-83 的 0033——C 已評 A，A 尚未評 C——
  或 R-99 的 0096）。更新提案見 §8 TEST_PLAN.md 一節；**本輪未改 03／08／10**
  （共享基線檔，屬協調員權責）。

### R-85——SECURITY DEFINER 枚舉須更新（0009–0012 既有因素＋本輪 3 個新函數）

- R-85 斷言 public schema 的 SECURITY DEFINER 函數「恰為核准的 4 個」
  （`anonymize_user,guard_message_limit,handle_new_user,mask_contact_on_write`）。
- 對照庫實測 12 個（0009–0012 新增 8 個，與 B04／B05 成果文件一致）：
  `advance_deletion_job,anonymize_user,avatar_paths_for_user,backfill_favorite_snapshots,cleanup_audit_logs,guard_message_limit,handle_new_user,is_user_deletion_in_progress,list_orphan_avatar_prefixes,mark_avatar_manual_cleaned,mask_contact_on_write,start_deletion_job`。
- B07 庫實測 15 個（對照庫 12 個＋本輪 3 個 F-14 守衛）：
  上列＋`guard_conversation_daily_limit,guard_post_daily_limit,guard_report_daily_limit`。
- R-85 的第三項檢查（守衛觸發器函數不得為 SECURITY DEFINER）仍通過：
  `guard_avatar_path`、`guard_post_status`、`guard_conversation_status`、
  `guard_report_fields` 等皆非 SECURITY DEFINER；三個新 F-14 守衛雖為
  SECURITY DEFINER，但屬計數守衛（與 `guard_message_limit` 同一模式），
  不在 R-85 第三項的守衛函數名單內。
- 更新提案見 §8（枚舉改為 15 個，須協調員批准；批准前 R-85 維持 FAIL）。

### B02-11——既有跨套件順序問題，兩庫一致，非本輪造成

- B02-11 預期 `99999999-…` 為「孤兒前綴」（storage 有該前綴檔案、無對應 auth.users 列）。
- 本輪執行順序（任務指定：11→12→13）中，11-f23-tests.sql 先建立了
  `99999999-9999-9999-9999-999999999999` 使用者，故 13 跑到 B02-11 時該前綴不再是孤兒，
  `list_orphan_avatar_prefixes()` 回 NULL → FAIL。
- B02 自家執行（`stage-b/b02-final.log`）時 B02-11 為 PASS（當時 11 未在其前執行）。
- 兩庫（對照／B07）皆 FAIL，內容一致；與 B07 改動無關。修復屬 11／13 號檔的
  測試帳號協調（例如 11 改用其他 UUID、或 13 的孤兒前綴改用未建帳號），
  不屬本任務範圍，記於此供協調員處理。

### 第一輪執行（已作廢的嘗試，記錄備查）

- 第一輪以 triage 建議初值 posts 20／conversations 5 執行，另對 02b 夾具複本做
  created_at 分散調整（C1–C5 分散在過去 5 天）。結果：R-102／R-99／R-96
  仍被上限擋下（§2 F-14 的實測證據），且 B07-09b／09e／09g 連帶失敗。
- 第二輪改為 posts 25／conversations 10、移除夾具調整（夾具恢復正本原樣）、
  並把 B07 測試帳號 U2 由 `12121212…` 改為 `20202020…`（見下），全部通過。
  第一輪 log 僅存於 /tmp（`/tmp/b07/rebuild-b07.log`，未歸檔至工作區；第二輪
  `b07-final.log` 已存檔）；第一輪的教訓已寫入 §5。

## 5. 本輪發現的其他事項（未自行修，記於此）

1. **測試帳號 UUID 衝突（已在本輪規避）**：本輪初版 B07 測試用 U2=`12121212…`，
   與 13-b02-tests.sql 自用的 I=`12121212…` 撞號；B02 測試為 I 留有
   `status='sessions_revoked'` 的進行中刪除任務，使 `guard_deletion_in_progress()`
   擋下所有涉及 U2 的寫入（B07-09e／09g 第一輪 FAIL）。已改用 `20202020…`
   （全庫 grep 確認無其他檔案使用），第二輪通過。建議協調員：各線測試帳號 UUID
   應登記避免重用（11 號檔的 5555–9999 與 B01／B02 的 E／F／H 亦有重疊，見 B02-11）。
2. **SECURITY DEFINER 函數內 `current_user` 陷阱**：見 §2 F-14。任何未來的新守衛
   若為 SECURITY DEFINER 且須判斷呼叫者身份，必須用 `session_user`，不得用
   `current_user`（後者恆為函數擁有者）。建議寫入 ARCHITECTURE.md 守衛模式一節
   （文字見 §8）。
3. **計數含 service_role 寫入的列**：F-14 計數查的是當日列數，不分寫入者；
   管理寫入（如 08／09 建置帖）亦佔用該作者當日額度。現行基線下 A 的額度
   有 5 則餘裕（20／25），短期無礙；若未來基線再增 A 的寫入，可能觸頂，
   屆時須同步調整上限或建置寫入的 created_at。
4. **「日」為資料庫時區日**：F-14 的 `date_trunc('day', now())` 以資料庫時區為準
   （Supabase 為 UTC 日，非 KST 日）。使用者感知的「今日」以 KST 計會有一天
   8 小時的落差邊界，屬已知限制（緩解層級可接受；完整限流 V0.3 再議）。

## 6. REMOTE TEST REQUIRED（須真實 Supabase 才能驗證，本輪未做 stub 冒充）

| # | 項 | 須在 chasing-dev 確認的內容 |
|---|---|---|
| 1 | F-15 | 套用後 `select id, public, file_size_limit, allowed_mime_types from storage.buckets where id = 'avatars';` 預期 public=true、524288、{image/jpeg,image/png,image/webp}；不符時 update 修正（已列入 REMOTE_APPLY.md 檢查清單，第 323–325 行） |
| 2 | F-18 | 管理員設定流程端到端：在 Dashboard 或經 Admin API 為測試帳號設 app_metadata `is_admin=true`，再以該帳號 JWT 驗證 reports UPDATE／audit_log SELECT 放行、非管理員被拒（手冊見 §8） |
| 3 | F-09／F-10／F-14 | 本機 PostgreSQL 可驗觸發器與政策邏輯；遠端套用後須抽查回歸（以 publishable key 直接呼叫驗證拒絕行為），不得因本機通過即標記遠端 PASS |
| 4 | F-14（補充） | 真實環境的並行行為（PostgREST 連線池下的 advisory lock 效果）建議套用後抽查一次，不強制列為驗收門檻 |
| 5 | F-12 | T-S0-02：真實 Auth＋A02 Edge Function 下「anonymize 後、刪 Auth 前有新寫入」的情境不卡住（A02 工作線驗收，本任務未碰） |

## 7. 剩餘風險／阻斷項

- **R-52／R-82／R-102 測試檔待更新**：F-09 關閉 S5 寬鬆後，三處舊測試預期與新政策
  衝突（見 §4）。在協調員更新 03／08／10 之前，基線維持 3 項 FAIL（皆為預期，
  非回歸）。本輪未改共享測試檔。
- **R-85 枚舉待批准**：SECURITY DEFINER 核准清單須由協調員更新為 15 個
  （見 §4、§8），否則基線維持 1 項 FAIL。
- **B02-11 既有 FAIL**：跨套件測試帳號順序問題（見 §4），待協調員處理。
- **F-14 上限數字未定**：25／10／10 為實作值（基線可容納），最終數字待產品確認；
  每對每日 1 條未實作，須產品確認＋夾具／測試重設後再做。
- **F-09 方案選擇未確認**：主方案已實作；替代方案（收回 reviews INSERT 至 V0.4）
  須產品確認擇一（見 §8）。
- **F-18 管理員權責未定**：管理員人選、是否多名、由誰批准新增，須使用者指定。
- **遠端尚未套用**：migration 0001–0012（含本輪改動）待使用者批准後套用至 chasing-dev；
  正式套用仍須另行批准。本輪不執行遠端操作。
- **獨立審查待執行**：本文件為第一層（開發）成果，須由不同的獨立審查 Agent 複核；
  修復者不得單獨宣布安全驗收通過。

## 8. 待合併文件文字（本輪未直接改共享文件，文字備妥於此）

### 8.1 DECISIONS.md —— 新增／更新決策

> **F-09 假評價——主方案已實作（2026-12-02，B07）**：`conversations` 加衍生欄位
> `was_accepted`（合法 pending→accepted 時由觸發器置 true，使用者不得自行改動），
> reviews insert 政策加 `c.was_accepted` 條件；declined→closed 與 pending→closed
> 的對話不可評價。替代方案（收回 authenticated 對 reviews 的 INSERT 至 V0.4）
> **未採用，待產品確認擇一**：若產品認為 reviews 功能在 V0.4 前不應開放寫入，
> 可改採收回授權方案（零 schema 改動），屆時須回滾 was_accepted 相關改動。
>
> **F-14 每日建立上限——資料庫層緩解已實作（2026-12-02，B07）**：posts 每作者每日
> **25 條**、reports 每舉報人每日 **10 則**、conversations 每發起人每日 **10 條**
> （advisory-lock＋按日計數，仿 `guard_message_limit()` 模式；service_role 豁免）。
> triage 建議初值為 20／10／5；實測基線單日合法寫入量已達 posts 20、對話各 5，
> 故取基線可容納的 25／10。**最終數字待產品確認**。每 (initiator, owner) 對每日
> 1 條未實作，須產品確認＋夾具／測試重設後再做。完整滑動視窗／IP 限流仍屬 V0.3。
>
> **F-18 管理員設定流程——最小可行方案已落地（2026-12-02，B07）**：設定者為專案擁有人
> （現階段即使用者本人）；設定方式見 ARCHITECTURE.md「管理員設定」一節；
> `is_admin()` 已加 `search_path = public` 鎖定。管理員人選、是否多名、由誰批准新增，
> **須使用者指定**。
>
> **R-85 SECURITY DEFINER 核准清單更新提案（待批准）**：由 4 個改為 15 個，新增
> `advance_deletion_job,avatar_paths_for_user,backfill_favorite_snapshots,cleanup_audit_logs,guard_conversation_daily_limit,guard_post_daily_limit,guard_report_daily_limit,is_user_deletion_in_progress,list_orphan_avatar_prefixes,mark_avatar_manual_cleaned,start_deletion_job`
> （0009–0012 的 8 個＋本輪 F-14 的 3 個；其中 F-14 三守衛為計數守衛，
> 與 `guard_message_limit` 同一模式）。更新後預期字串為
> `'advance_deletion_job,anonymize_user,avatar_paths_for_user,backfill_favorite_snapshots,cleanup_audit_logs,guard_conversation_daily_limit,guard_message_limit,guard_post_daily_limit,guard_report_daily_limit,handle_new_user,is_user_deletion_in_progress,list_orphan_avatar_prefixes,mark_avatar_manual_cleaned,mask_contact_on_write,start_deletion_job'`。
> 在批准前，R-85 維持 FAIL。

### 8.2 TEST_PLAN.md —— T-REV-12／13／16／19(c) 更新＋B07 測試編號

> - T-REV-12（F-09）：**已修復，已驗證**——0003 加 `was_accepted`＋守衛、
>   0004 政策加 `c.was_accepted`（0003 新 blob `61a4b770701940f0e381325808f38975fe8adbe1`、
>   0004 新 blob `2fd48f6f4a1e1175440c5d769a61da9e76068e45`）；回歸 B07-09a～09g
>   7／7 PASS（declined 後關閉再評價 → 拒絕；accepted 後關閉 → 可評價；S0 重跑 9／9）。
>   **舊測試預期更新（待協調員）**：R-52／R-82／R-102 原斷言 declined→closed
>   或從未接受的對話可評價，與新政策衝突；改用曾被接受的已關閉對話
>   （如 0033：C 已評 A、A 尚未評 C；或 0096：A 已評 B、B 尚未評 A）。
> - T-REV-13（F-10）：**已修復，已驗證**——0001 新增 `guard_avatar_path()`＋觸發器
>   （0001 新 blob `e3b5f692ffa9ea0074e17d68471c0963fc7b6a68`）；回歸 B07-10a～10f
>   6／6 PASS（他人路徑／外部 URL → 拒絕；自己路徑／NULL → 放行）。
> - T-REV-16（F-14）：**已修復（資料庫層緩解），已驗證**——0003／0004 新增三個
>   每日上限守衛（advisory-lock＋按日計數；0003 新 blob 同上、0004 新 blob 同上）；
>   上限 posts 25／reports 10／conversations 10（見 DECISIONS.md F-14，待產品確認）；
>   回歸 B07-14a～14e＋B07-PAR-01 6／6 PASS（超限被拒、跨日重置、並行不繞過、
>   service_role 不受限）。完整滑動視窗／IP 限流仍屬 V0.3。
> - T-REV-19(c)（F-18）：**已修復（最小可行方案），已驗證**——`is_admin()` 加
>   `search_path` 鎖定（0001 新 blob 同上）；管理員設定手冊見 ARCHITECTURE.md；
>   回歸 B07-18a～18e 5／5 PASS（管理員 UPDATE reports／SELECT audit_log 放行，
>   非管理員被拒）。
> - R-85 更新提案：見 DECISIONS.md R-85 一節（枚舉改為 15 個，待批准）。

### 8.3 ARCHITECTURE.md —— 新增「管理員設定」一節＋守衛模式備註

> #### 管理員設定（F-18，V0.2 最小可行方案）
>
> 管理員身份放在 Auth 的 `app_metadata`（`is_admin: true`），由 `is_admin()` 讀取；
> 使用者自己改不到 app_metadata。設定者：專案擁有人（現階段即使用者本人）。
> 設定方式（二選一）：（1）Supabase Dashboard → Authentication → Users →
> 目標使用者 → app_metadata 加 `"is_admin": true`；（2）以 service_role 經
> Admin API `updateUserById` 寫入 app_metadata。
> 驗證方式：以該帳號 JWT 呼叫一次 reports UPDATE（改 status）與 audit_log SELECT，
> 確認放行；非管理員同操作須被拒。
> 注意：守衛觸發器只放行 `current_user = 'service_role'`，以 postgres 身份在
> Dashboard SQL Editor 執行的管理操作（如手動發布帖子、調整信用分）會被守衛擋下——
> 此為設計一致的行為，管理員須經 service_role 金鑰操作。
> 管理員人選、是否多名、由誰批准新增，須使用者指定。
>
> #### 守衛函數模式備註（F-14 實作教訓）
>
> SECURITY DEFINER 函數內的 `current_user` 是函數擁有者（非呼叫者）；須判斷呼叫者
> 身份時必須用 `session_user`（例如 service_role 豁免）。計數類守衛
> （`guard_message_limit`、`guard_*_daily_limit`）皆為 SECURITY DEFINER＋
> `search_path` 鎖定＋advisory-lock＋count 模式。
>
> #### 每日建立上限（F-14，資料庫層緩解）
>
> posts 每作者每日 25 條、reports 每舉報人每日 10 則、conversations 每發起人每日
> 10 條（最終數字待產品確認；每對每日 1 條未實作）。「日」以資料庫時區的日為準
> （Supabase 為 UTC 日，非 KST 日）。完整滑動視窗／IP 限流屬 V0.3。

### 8.4 REMOTE_APPLY.md —— 套用後檢查清單補一條（F-18 端到端驗證）

> - **F-18 管理員流程驗證**：依 ARCHITECTURE.md「管理員設定」為測試帳號設
>   app_metadata `is_admin=true`，再以該帳號 JWT 驗證 reports UPDATE（改 status）
>   與 audit_log SELECT 放行、非管理員被拒；驗證後可移除測試帳號的管理員標誌。

### 8.5 ROLLBACK.md —— §0 物件計數（B07 增量，供協調員合併時重計）

> B07 增量（僅本輪改動；0009–0012 的增量由各線成果文件另計，合併時以全庫重計為準）：
> 函數 +4（其中 SECURITY DEFINER +3）、觸發器 +4、欄位 +1
> （`conversations.was_accepted`）、政策 0 增減（reviews insert 政策條件變更 1 條）。
