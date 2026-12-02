# B07 — P2 問題分類報告（F-09～F-20）

> 任務：V02-SEC-06 階段 B，B07。**本文件只做分類，不寫程式碼、不改 migration、不改測試。**
> 分支：v0.2-accounts-sync，HEAD `06f76b390db4a0b0006414948bf7c64fc7e201d0`（已用 `git ls-remote` 核對遠端一致，2026-12-02）。
> 依據：`branch/TEST_PLAN.md` T-REV-05／06／12～19、`branch/DECISIONS.md` F-17／F-19，
> 定向核對 `supabase/migrations/20261202000001～0008` 現況（未重做階段 A 審查）。
> 注意：migration 檔案不在 `branch/` 目錄內，核對的是工作目錄 `~/workspace/dev/chasing/v0.2/supabase/migrations/` 的副本。

## 分類總表

| 編號 | 問題簡述 | 分類 | 工作量 | 備註 |
|------|----------|------|--------|------|
| F-09 | reviews 可評價「從未被接受」的對話（假評價） | **V0.2 必須處理** | 小 | T-REV-12；修復 SQL 已給，需產品確認 |
| F-10 | profiles.avatar_path 無驗證（可冒充他人頭像／外部追蹤像素） | **V0.2 必須處理** | 小 | T-REV-13；修復 SQL 已給 |
| F-11 | 0007 alter default privileges 會自動授權未來新建函數 | **已知限制（流程規範）** | — | T-REV-05／06(4)；非程式缺陷 |
| F-12 | anonymize 與 Auth 刪除之間的競態（帳號可卡住） | **V0.2 必須處理（A02 層，非 migration）** | 中 | T-REV-14；T-S0-02 須覆蓋 |
| F-13 | credit_score／deals_count 無彙總機制（永遠是預設值） | **V0.3 延後（實為 V0.4 定案）** | — | T-REV-15；不擋部署 |
| F-14 | posts／reports／conversations 建立無速率限制 | **V0.2 必須處理（資料庫層緩解版）** | 中 | T-REV-16；見下方「判斷修正」 |
| F-15 | bucket `ON CONFLICT DO NOTHING` 可能靜默沿用舊設定 | **V0.2 必須處理（核查項，零程式改動）** | 極小 | T-REV-17；套用後 SELECT 核查 |
| F-16 | ROLLBACK.md 兩處不準確 | **已修正，無待辦** | — | T-REV-18；2026-12-02 夜間已修正 |
| F-17 | D008 收藏快照未落實 | **已定案，不重分類** | — | 階段 B（DECISIONS.md APPROVED） |
| F-18 | is_admin 設定流程缺失（管理員政策成死碼） | **V0.2 必須處理（最小可行方案）** | 小 | T-REV-19(c)；見下方專節 |
| F-19 | D006 受邀內測無 schema 支援 | **已定案，不重分類** | — | V0.3（DECISIONS.md APPROVED） |
| F-20 | redact_pii 為 best-effort（殘留風險） | **已知限制** | — | T-REV-19(d)；不得對外宣稱已完全消除 |

---

## 逐項分類

### F-09 — reviews 可評價「從未被接受」的對話（V0.2 必須處理，小）

- **依據**：T-REV-12（TEST_PLAN.md:178）。0004:92–105 的 reviews insert 政策只驗 `c.status = 'closed'` 與雙方身份；conversations.status 是當前狀態（0003:152–153，`pending／accepted／declined／closed`），pending→closed（申請人撤回／帖主關閉）與 declined→closed 的對話同樣滿足條件，無法區分是否曾經 accepted。A 向 B 發申請、B 拒絕、任一方關閉後，A 即可留一條公開 1 星評價給 B——無任何實際交易；待 V0.4 彙總進 credit_score 後影響更大。
- **現況核對**：0004:58–71 reviews 表已建，select 政策為 `using (true)`（0004:87–90），評價一經寫入即公開可讀。前端現況：`branch/index.html:1495, 2443–2444` 的 reviews 仍是本機 localStorage（`ChasingDatabase.reviews`），V0.2 前端尚未寫入 Supabase reviews 表——直接 API 呼叫是目前唯一的寫入途徑。
- **必須處理的理由**：公開可讀的評價欄位可被零成本偽造，屬資料完整性缺口；V0.4 信用分彙總後會把假評價變成假信用分，現在不修等於把髒資料留給 V0.4。
- **建議修復方向**（沿用 T-REV-12 已給的修復 SQL，就地改檔，遠端尚未套用故允許）：
  - 0003 conversations 加欄位 `was_accepted boolean not null default false`；`guard_conversation_status()` UPDATE 分支：使用者試圖改動 was_accepted（INSERT 時非 false、UPDATE 時與舊值不同且非本次合法接受）→ 明確拒絕；合法 pending→accepted 時觸發器將其置 true（衍生欄位，非靜默還原非法寫入）。
  - 0004 reviews insert 政策的 EXISTS 子查詢加入 `and c.was_accepted`。
  - 回歸測試（T-REV-12 所列）：declined 後關閉再評價 → 拒絕；accepted 後關閉 → 可評價；anonymize 流程不受影響（S0 重跑）。
- **替代方案（若產品認為 reviews 功能在 V0.4 前不應開放寫入）**：在 0007 收回 authenticated 對 reviews 的 INSERT 授權，直至 V0.4 再開放；零 schema 改動，同樣堵住缺口。兩方案擇一，**須產品確認**（T-REV-12 原文亦註明「需產品確認」）。
- **工作量**：小（1 欄位＋1 守衛分支＋1 政策條件＋3 項回歸測試；替代方案更小）。

### F-10 — profiles.avatar_path 無驗證（V0.2 必須處理，小）

- **依據**：T-REV-13（TEST_PLAN.md:179）。0001:39 `avatar_path text` 無任何約束；`protect_profile_server_fields()`（0001:52–64）只護 credit_score／deals_count；profiles update 政策允許使用者改自己列的任意欄位。
- **現況核對**：可設為他人頭像路徑（如 `avatars/<他人 user_id>/avatar.jpg`）或任意外部 URL。0006 Storage 政策本身正確（上傳限自己資料夾），但 avatar_path 欄位與 Storage 政策是兩條獨立路徑——欄位值不受 Storage 政策約束。
- **必須處理的理由**：冒充他人頭像造成身份混淆；外部 URL 若被前端以 `<img>` 渲染，可作追蹤像素（profiles select 政策為公開可讀，影響面是全站訪客）。缺口可利用、修復成本小，符合「留下可利用的安全／資料完整性缺口」。
- **建議修復方向**（沿用 T-REV-13 已給的修復 SQL，0001 就地修正）：
  - 新增 `guard_avatar_path()`＋`trg_profiles_guard_avatar_path`（非 service_role 且 avatar_path 非空且不符 `avatars/<自己的 user_id>/%` → 明確拒絕；CHECK constraint 不可用，因 `auth.uid()` 非 immutable）。
  - 回歸測試：設他人路徑／外部 URL → 拒絕；設自己路徑／NULL → 放行。
- **工作量**：小（1 函數＋1 觸發器＋3 項測試）。

### F-11 — 0007 alter default privileges 自動授權未來新建函數（已知限制，流程規範）

- **依據**：T-REV-05（TEST_PLAN.md:171）、T-REV-06(4)（TEST_PLAN.md:172）。0007:55–62 的 `alter default privileges in schema public` 會自動授權未來新建的表／函數；0007:64–66 已明文記載「public schema 預設授權保留（F-11 已定案的流程規範，不擅自收緊）」，0008:126–128 亦有對應維護警告（重建函數須重複 REVOKE）。
- **分類理由**：審查員原文定性為「流程提醒，非程式缺陷」。預設授權是刻意保留的設計（避免下次新增 migration 又漏授權），無法也不應以程式「修復」；風險只在「未來 DROP＋CREATE 重建 SECURITY DEFINER 函數時，預設授權會再次放行 anon／authenticated」。
- **處理**：不寫程式碼。建議文件落點：在 `supabase/REMOTE_APPLY.md` 套用後維護檢查清單加一條——「凡 DROP＋CREATE 重建 SECURITY DEFINER 函數，須重跑對應 REVOKE 並以 `select proacl from pg_proc` 核對」（0008:126–130 已是此模式的範例）。現有文件已有記載，本項僅為提醒落點建議。
- **影響範圍**：所有未來新建／重建的 SECURITY DEFINER 函數；現況 0008 的 anonymize_user／redact_pii 已正確 REVOKE，經驗證無問題。

### F-12 — anonymize 與 Auth 刪除之間的競態（V0.2 必須處理，A02 層，非 migration，中）

- **依據**：T-REV-14（TEST_PLAN.md:180）。0008 anonymize_user（0008:258–267）開頭守衛要求 profiles 列存在——profiles 已刪故不可重跑；流程是 anonymize 後由 A02 Edge Function 另行刪 Auth 帳號，兩步之間使用者仍可登入寫入（session 未撤銷）；新寫入的 posts／messages 其 FK 仍指向 auth.users，Admin API 刪帳號時被 ON DELETE RESTRICT 擋下，帳號卡在「已匿名化、Auth 仍在」的狀態。同理，`status='pending' 且 used_by 已設` 的 claim_codes 異常一致狀態（0008:270–280 的步驟 2 只刪 claimer_id=用戶的 pending／expired、只匿名化 status='used'）殘留列亦會擋住 Auth 刪除。
- **現況核對**：0008:270–280 的 claim_codes 處理與上述描述一致；0008 函數內已有同一帳號不可並行執行的建議鎖（`pg_advisory_xact_lock(20261208, …)`），但該鎖只防並行重複執行，不防「anonymize 後、刪 Auth 前」的新寫入。
- **必須處理的理由**：帳號刪除是 V0.2 驗收項 T-V02-03（「刪除後舊工作階段全部失效，公開內容顯示為已註銷」）；卡住的帳號是該驗收項的直接失敗模式，且殘留的 Auth 帳號仍可登入寫入，屬資料完整性缺口。修正屬 A02 層（T-REV-14 原文明確指出「非 migration」），故不在下一波 migration 實作內，但**驗收責任在 V0.2，不可延後至 V0.3**。
- **建議修復方向**（A02 Edge Function 設計／實作時執行）：
  1. Edge Function 在呼叫 anonymize 前先撤銷該用戶的 session／refresh token（GoTrue Admin API），使兩步之間無法再寫入。
  2. 刪 Auth 失敗時的手冊：清理殘留參照（新寫入的 posts／messages／異常 claim_codes）再重試刪 Auth，**不得重跑 anonymize**（0008:258–267 守衛會拋錯，且重跑無意義）。
  3. 驗收：T-S0-02 須覆蓋「anonymize 後、刪 Auth 前有新寫入」的情境（T-REV-14 原文要求）。
- **工作量**：中（Edge Function 流程改動＋手冊＋1 項端到端驗收情境）。

### F-13 — credit_score／deals_count 無彙總機制（V0.3 延後；實為 V0.4 定案）

- **依據**：T-REV-15（TEST_PLAN.md:181）。0001:34 註解稱兩欄位「只由伺服器彙總寫入」，0001:41–42 為 `credit_score numeric(3,1) default 4.5`、`deals_count integer default 0`；全檔 grep 確認 0001–0008 沒有任何觸發器／函數／排程會更新它們（唯一相關程式碼是 0001:52–64 的寫入保護觸發器，作用是擋使用者改寫，不是彙總）。
- **延後理由**：T-REV-15 原文「不擋部署」；彙總責任方（Edge Function 或排程任務）須 V0.4 定案，V0.2／V0.3 階段無定案可依。且現況無實際危害：前端未顯示這兩個欄位（`branch/index.html` 全檔無 `credit_score／deals_count` 引用），預設值不會被使用者看到而誤認。
- **V0.2 階段緩解措施**：
  1. 前端保持不顯示 credit_score／deals_count（現況已如此，勿新增顯示）。
  2. 文件記錄：0001:34 註解已說明「只由伺服器彙總寫入」；建議在 ARCHITECTURE.md 彙總段加一句「V0.4 前兩欄位恆為預設值（4.5／0），不代表真實信用」，避免日後有人誤讀。
  3. 彙總實作時須跳過 reviewer_id／reviewee_id 為 NULL 的匿名化評價（T-REV-15 原文要求）。
- **工作量**：V0.2 階段零程式改動（僅一句文件備註）。

### F-14 — posts／reports／conversations 建立無速率限制（V0.2 必須處理，資料庫層緩解版，中）

- **依據**：T-REV-16（TEST_PLAN.md:182）。只有 messages 有 10 條上限（0003:306–327 `guard_message_limit()`）；posts 建立、reports 建立、conversations 建立皆無數量／頻率限制。影響：洗版（大量發帖）、塞爆舉報佇列、向同一受害者跨多個帖子各開一條對話、各發 10 條訊息（繞過單會話上限）。
- **判斷修正（本任務的重點判斷）**：T-REV-16 原文稱「緩解須在 Edge Function 或 API 閘道層做，本輪 migration 無法以純 RLS 合理實現，不擋部署」。前半句對「純 RLS」成立，但**資料庫層另有已驗證可行的模式**：`guard_message_limit()`（0003:306–327）並非 RLS，而是 BEFORE INSERT 觸發器內 `pg_advisory_xact_lock(20261202, …)`＋`count(*)` 的計數檢查，且並行測試 C3（`dbtest/04-concurrency.sh`，雙會話同時發第 10 條）已通過、基線 126／126 PASS 含此項。同一模式可直接套用於 posts／reports／conversations 的建立上限（例如每人每日 N 條），不需要 Edge Function 即可在 V0.2 落地。因此「不擋部署」的前提不完整——V0.2 階段已有可行的資料庫層緩解，不應留待 V0.3。
- **必須處理的理由**：跨對話繞過訊息上限是已在案的騷擾向量（同一受害者、多帖子、多對話各 10 條）；在以陌生人見面為核心功能的應用中，洗版與騷擾屬於可利用的安全缺口；修復模式已在庫內驗證，成本可控。
- **建議修復方向**（新 migration 或就地補充，視下一波實作安排；遠端尚未套用）：
  - 仿 `guard_message_limit()` 模式，為 posts／reports／conversations 各加一個 BEFORE INSERT 計數守衛（`pg_advisory_xact_lock`＋按日計數），例如：posts 每人每日上限、reports 每人每日上限、conversations 每人每日新增上限＋每 (initiator, owner) 對每日新增上限。**上限數字須產品確認**（建議初值：posts 20／日、reports 10／日、conversations 5／日且每對每日 1 條；僅為建議值）。
  - 回歸測試：正常建立放行；超限被拒；雙會話並行超限仍被拒（仿 C3）；service_role 不受限（管理流程／S0 不受影響）。
- **V0.3 延後部分**：真正的滑動視窗頻率限制、IP 層限流、行為分析仍屬 V0.3 Edge Function／API 閘道層；V0.2 的每日計數上限只是緩解，不是完整速率限制，須如實記錄。
- **工作量**：中（3 個守衛函數＋觸發器＋並行測試；模式已有，屬複製改寫）。

### F-15 — bucket `ON CONFLICT DO NOTHING` 可能靜默沿用舊設定（V0.2 必須處理，核查項，零程式改動）

- **依據**：T-REV-17（TEST_PLAN.md:183）。0006:12–14 的 `ON CONFLICT DO NOTHING`——若 avatars bucket 已存在但設定不同（非公開、上限非 512KB、MIME 白名單不同），INSERT 被跳過，設定不會被修正。
- **現況核對**：chasing-dev 遠端探針（HANDOFF.md 第四批）顯示 Storage bucket 列表為空陣列，現場 bucket 尚不存在，衝突分支目前不會觸發；但套用時若專案狀態有變，仍須核查。
- **處理**：不改檔。套用後執行唯讀核查（T-REV-17 已給 SQL，已列入 `supabase/REMOTE_APPLY.md` 套用後檢查清單）：
  `select id, public, file_size_limit, allowed_mime_types from storage.buckets where id = 'avatars';`
  預期 `public=true、file_size_limit=524288、allowed_mime_types={image/jpeg,image/png,image/webp}`；不符時 `update storage.buckets` 設定之。
- **工作量**：極小（1 條查詢；屬 REMOTE TEST REQUIRED，見下方）。

### F-16 — ROLLBACK.md 兩處不準確（已修正，無待辦）

- **依據**：T-REV-18（TEST_PLAN.md:184）。(a) §2.1「先跑 0007 會報錯」不成立（`GRANT … ON ALL TABLES` 在零表時成功）；(b) §6.2 列出不存在的觸發器 `trg_user_follows_updated_at`（user_follows 沒有 updated_at 欄位、0002 未建此觸發器；因寫法是 `DROP TRIGGER IF EXISTS`，執行無害）。
- **狀態**：2026-12-02 夜間已修正（(a) 改述為順序依賴較 subtle 的說明，(b) 刪除該行）。本任務確認無殘留待辦，不列入任何清單。

### F-17 — D008 收藏快照未落實（已定案，不重分類）

- **依據**：T-REV-19(a)（TEST_PLAN.md:185）、DECISIONS.md「F-17：收藏活動快照」（APPROVED，2026-12-02）。0002:33–39 的 user_favorites 只存 `(user_id, event_id)`，無快照欄位；0002 檔頭註解更稱「共享行程不入庫：收藏只存 event_id 參照」。
- **狀態**：已批准「補快照欄位」，生效範圍 V0.2 階段 B（A03 收藏功能）。依任務指示不在本任務重分類之列。附註：`dbtest/stage-b/05-f17-favorite-snapshot.sql` 已存在（其他工作線備妥，本任務未碰）。

### F-18 — is_admin 設定流程缺失（V0.2 必須處理，最小可行方案，小）

- **依據**：T-REV-19(c)（TEST_PLAN.md:185）。`is_admin()`（0001:23–29）讀 `auth.jwt() -> 'app_metadata' ->> 'is_admin'`，但 0001–0008 與 DECISIONS 均未說明由誰、如何設定該標誌；全檔 grep 確認 `app_metadata` 的設定方式在 DECISIONS.md／ARCHITECTURE.md／REMOTE_APPLY.md 皆無記載（ARCHITECTURE.md:79 只有一句「管理員身份放 Auth 的 app_metadata」）。
- **是否阻擋驗收——判斷：是，部分阻擋**。`is_admin()` 被三處政策使用：reports UPDATE（0004:212–217，管理員改狀態／handled_by）、audit_log SELECT（0005:90）。若從未設定，管理員政策即為死碼，舉報只能經 service_role 處理——而 service_role 繞過 RLS，T-REV-09 回歸 R-81(d)「管理員改狀態放行」在測試 harness 內驗證過的管理員路徑，在真實 chasing-dev 上無法重現（harness 以測試設定模擬 JWT，真實環境須經 Admin API 設定 app_metadata）。審查端到端驗收時，「管理員經 API 處理舉報／讀取 audit_log」是 V0.2 驗收 T-V02-12 相關管理流程的必要環節，沒有設定流程就無法驗收。
- **最小可行方案（不擴大範圍）**：
  1. **手冊**（文件，無程式碼）：在 ARCHITECTURE.md 或 REMOTE_APPLY.md 增一節「管理員設定」——設定者：專案擁有人（現階段即使用者本人）；設定方式：Supabase Dashboard → Authentication → Users → 目標使用者 → app_metadata 加 `"is_admin": true`，或以 service_role 經 Admin API `updateUserById` 寫入 app_metadata；驗證方式：以該帳號 JWT 呼叫一次 reports UPDATE（改 status）與 audit_log SELECT，確認放行；非管理員同操作須被拒。
  2. **順手修**（T-REV-06(3) 待辦）：`is_admin()` 加 `set search_path = public` 鎖定（0001:23–29 現無 search_path 鎖定；同檔案其他 SECURITY DEFINER 函數已有此模式，如 `guard_message_limit()` 0003:306–327）。一併在下次 migration 順手做，不另開 migration。
  3. **回歸測試**：管理員 JWT 可 UPDATE reports 狀態／SELECT audit_log；非管理員 UPDATE reports 0 列／SELECT audit_log 被拒；未設定 is_admin 的帳號視同非管理員。
  4. **手冊附註**（T-REV-19(c) 原文要求）：守衛觸發器只放行 `current_user = 'service_role'`，以 postgres 身份在 Dashboard SQL Editor 執行的管理操作（如手動發布帖子、調整信用分）會被守衛擋下——此為設計一致的行為，管理員須經 service_role 金鑰操作，寫入手冊即可，不改程式碼。
- **工作量**：小（手冊半頁＋1 行函數改動＋3 項測試）。
- **剩餘疑問**：管理員人選與設定權責須使用者指定（是否允許多名管理員、由誰批准新增管理員）。

### F-19 — D006 受邀內測無 schema 支援（已定案，不重分類）

- **依據**：T-REV-19(b)（TEST_PLAN.md:185）、DECISIONS.md「F-19：受邀內測制度——獨立 invites 資料表」（APPROVED，2026-12-02）。全檔 grep 確認 0001–0008 無 `invit` 相關物件；V0.3 須另加 migration（獨立 invites 表＋RLS 條件）。
- **狀態**：已批准獨立 invites 表，生效範圍 V0.3。依任務指示不在本任務重分類之列。

### F-20 — redact_pii 為 best-effort（已知限制）

- **依據**：T-REV-19(d)（TEST_PLAN.md:185）。0008:106–124 的 `redact_pii()` 只處理連續數字的手機（中／台／港）與郵箱；帶空格或橫線的手機（如 `138 1234 5678`）、微信號、QQ 號、姓名等不在範圍；0008:136 註解已承認此限制。
- **分類理由**：散文式個人識別資訊無法以正則完全消除，修復成本遠高於收益（須 NLP／人工覆核）；DECISIONS.md D013 已將「管理員年度覆核」定為配套措施，屬設計上接受的殘留風險。
- **處理**：不寫程式碼。文件落點建議：
  1. DECISIONS.md D013（已記載年度覆核）——覆核須明確包含此類殘留的抽查（T-REV-19(d) 原文要求）。
  2. ARCHITECTURE.md S0 段（已有 best-effort 說明）——保持口徑一致。
  3. 對外口徑：**不得宣稱「匿名化後絕無個人識別資訊」**；使用者可見的帳號刪除說明須用「已移除可識別的聯絡方式」之類的限定表述。
- **影響範圍**：anonymize_user 處理過的保留歷史（posts／reviews／profiles 等文字欄位）及寫入遮罩（mask_contact_on_write，0008:134–136）覆蓋的欄位；殘留形式以帶分隔符的手機、微信／QQ 號、姓名為主。

---

## V0.2 必須處理項清單（供下一波實作）

| # | 項 | 層 | 工作量 | 驗收測試 |
|---|----|----|--------|----------|
| 1 | F-09 假評價：was_accepted 欄位＋guard＋reviews 政策（或替代方案：收回 authenticated INSERT 至 V0.4） | migration（0003＋0004） | 小 | declined 後關閉再評價 → 拒絕；accepted 後關閉 → 可評價；S0 重跑 |
| 2 | F-10 avatar_path 守衛：guard_avatar_path()＋觸發器（0001） | migration（0001） | 小 | 他人路徑／外部 URL → 拒絕；自己路徑／NULL → 放行 |
| 3 | F-12 anonymize／Auth 競態：Edge Function 先撤銷 session＋刪 Auth 失敗清理重試手冊 | A02（非 migration） | 中 | T-S0-02 覆蓋「anonymize 後、刪 Auth 前有新寫入」 |
| 4 | F-14 建立上限：posts／reports／conversations 計數守衛（仿 guard_message_limit 模式） | migration（新） | 中 | 超限被拒；雙會話並行超限仍被拒（仿 C3）；service_role 不受限 |
| 5 | F-15 bucket 設定核查：套用後 SELECT 核對 avatars 設定 | 核查（零程式） | 極小 | 見 REMOTE TEST REQUIRED |
| 6 | F-18 管理員流程：設定手冊＋is_admin() search_path 鎖定＋回歸測試 | 文件＋migration 順手修（0001） | 小 | 管理員 UPDATE reports／SELECT audit_log 放行；非管理員拒絕 |

**註**：F-12 屬 A02 工作線，不在下一波 migration 實作內，但驗收責任在 V0.2，須由 A02 設計時一併處理，不可遺漏。

## V0.3 延後項清單

| # | 項 | 延後理由 | V0.2 緩解措施 |
|---|----|----------|---------------|
| 1 | F-13 credit_score／deals_count 彙總 | 彙總責任方（Edge Function 或排程）須 V0.4 定案（T-REV-15） | 前端不顯示兩欄位（現況已如此）；ARCHITECTURE.md 加一句「V0.4 前恆為預設值」；彙總時跳過匿名化評價 |
| 2 | F-14 完整速率限制（滑動視窗、IP 層限流、行為分析） | 須 Edge Function／API 閘道層，超出資料庫層合理範圍 | V0.2 先以每日計數上限（上表第 4 項）緩解，並如實記錄為緩解而非完整限流 |

**註**：F-19（獨立 invites 表）已定案屬 V0.3，F-17（收藏快照）已定案屬階段 B，皆不在本任務重分類之列，僅列於總表備查。

## 已知限制清單

| # | 項 | 限制內容 | 影響範圍 | 文件落點 |
|---|----|----------|----------|----------|
| 1 | F-11 預設授權 | 0007 的 alter default privileges 會自動授權未來新建函數；DROP＋CREATE 重建 SECURITY DEFINER 函數後須重跑 REVOKE | 未來新建／重建的 SECURITY DEFINER 函數 | 0007:64–66、0008:126–128 已記載；建議 REMOTE_APPLY.md 維護清單加一條 |
| 2 | F-20 redact_pii best-effort | 只遮連續數字手機（中／台／港）與郵箱；帶分隔符手機、微信／QQ 號、姓名不在範圍 | anonymize 保留歷史與寫入遮罩覆蓋欄位 | DECISIONS.md D013 年度覆核須含抽查；ARCHITECTURE.md S0 段；對外不得宣稱已完全消除 |

## REMOTE TEST REQUIRED（須真實 Supabase 才能確認，本任務未做 stub 冒充驗證）

| # | 項 | 須在 chasing-dev 確認的內容 |
|---|----|------------------------------|
| 1 | F-15 | 套用後 `select id, public, file_size_limit, allowed_mime_types from storage.buckets where id = 'avatars';` 預期 public=true、524288、{image/jpeg,image/png,image/webp}；不符時 update 修正（已列入 REMOTE_APPLY.md 檢查清單） |
| 2 | F-18 | 管理員設定流程端到端：在 Dashboard 或經 Admin API 為測試帳號設 app_metadata `is_admin=true`，再以該帳號 JWT 驗證 reports UPDATE／audit_log SELECT 放行、非管理員被拒 |
| 3 | F-12 | T-S0-02：真實 Auth＋A02 Edge Function 下，「anonymize 後、刪 Auth 前有新寫入」的情境不卡住（本機 stub 無法驗證 GoTrue session 撤銷與 Admin API 刪帳號） |
| 4 | F-09／F-10／F-14 | 本機 PostgreSQL 可驗觸發器與政策邏輯；遠端套用後須抽查回歸（以 publishable key 直接呼叫驗證拒絕行為），不得因本機通過即標記遠端 PASS |
| 5 | F-14（補充） | 真實環境的並行行為（PostgREST 連線池下的 advisory lock 效果）建議套用後抽查一次，不強制列為驗收門檻 |

## 剩餘疑問（須產品／使用者確認）

1. **F-09 方案選擇**：was_accepted 欄位＋守衛（完整修復）vs 收回 authenticated 對 reviews 的 INSERT 至 V0.4（零 schema 改動的封閉方案）——T-REV-12 原文要求產品確認，兩方案擇一。
2. **F-14 上限數字**：posts／reports／conversations 每人每日上限的具體數字未定；本報告建議初值（posts 20／日、reports 10／日、conversations 5／日且每對每日 1 條）僅供產品確認時參考。
3. **F-18 管理員權責**：管理員人選、是否允許多名管理員、由誰批准新增管理員，須使用者指定；未指定前手冊只能寫「專案擁有人設定」。
4. **F-12 Edge Function 細節**：撤銷 session 的具體 API（GoTrue Admin API 刪除該用戶全部 session）與刪 Auth 失敗時清理殘留參照的操作步驟，待 A02 設計時確認。
5. **F-13 彙總責任方**：Edge Function 或排程任務，V0.4 定案，本輪不決定。
6. **F-14 模式適用性覆核**：本報告推翻 T-REV-16「不擋部署」的前提，理由是 `guard_message_limit()` 的 advisory-lock＋count 模式已在庫內驗證（C3 通過）。若下一波實作認為該模式不適用於 posts／reports／conversations（例如計數查詢成本或鎖粒度問題），須由實作方書面說明理由，F-14 退回 V0.3 延後，並記錄為已知限制。
