# R08-05：migration 0013 唯讀核查——F-14 相容性及防繞過證據

- 任務 ID：CHASING-RES-008-W3（任務 5）
- 研究日期：2026-12-04（CST）
- 研究員：RES-008 子研究員
- 工作目錄：`~/workspace/research/chasing-res-001-004/`
- 狀態：RESEARCHED / PENDING REVIEW（未標記 APPROVED）
- 性質：唯讀研究。**未修改任何分支、未 checkout、未修改任何 migration、未操作遠端資料庫、未執行任何測試、未部署；D11 繼續凍結，本報告僅提證據與建議，不實作正式契約。**
- 前置文件：`R07-03-identity-contract.md`（§7、§7.6 M-01～M-08）、`CHASING-RES-006-恢復交付-回報.md`（SEC-08 唯讀審查 §5.2／§5.3／§5.4）、`resume-B-身份契約-KST-夾具.md`（C-F14-1～6 草案）

> **閱讀說明**：本報告嚴格區分四類陳述——
> - **已驗證事實**：本次以唯讀方式直接讀取遠端分支檔案原文（`git fetch`＋`git show`＋`git rev-parse`），附檔案路徑、分支 HEAD、blob SHA 與行號。
> - **技術推論**：由已驗證事實推導的工程判斷，標明「推論」。
> - **候選方案**：尚未批准、尚未執行的建議做法，標明「候選方案」。
> - **待確認事項／UNVERIFIED**：本次無法核實者（主要是須遠端資料庫實測的行為），留空、不推測填補。
>
> **本報告不是工程驗收。** 0013 尚未套用於正式遠端（正式遠端套用仍待批准）；本報告只核對檔案文字與其在同一分支內 0001–0012 的互動，不證明遠端執行行為。SEC-08 任務背景所載「完整回歸 333/333」為先前任務的測試證據，本輪未重跑、未覆核，不作本輪已驗證事實。

## 0. 基準與取得方式

| 項目 | 值 |
|---|---|
| 研究分支 | `research/data-sources`，遠端 HEAD `e8edd4203a7565a552e758d0e1191840b1db66d9`（任務給定，已核對 `git rev-parse origin/research/data-sources` 一致） |
| 工程基線 | `25ae56c070fbee97f96b68bcc97028e97b0fe6db`（任務給定；`25ae56c`→`e8edd420` 僅 `DECISIONS.md` 一檔 ＋13 行，任務給定，已於 `git diff --stat` 確認僅一檔） |
| 研究基準 | `868162299feda772205f27cf99b6023d06241bda`（任務給定） |
| 核查對象分支 | `v0.2-accounts-sync`，遠端 HEAD **`0a3b82c9b2b627fbbe36be01b49d4309f68d1066`**（任務給定，已核對一致） |
| 核查對象檔案 | `supabase/migrations/20261202000013_pair_limit_reviews_pause.sql` |
| 檔案行數 | **255 行**（與 SEC-08 記錄一致） |
| **檔案完整 blob SHA** | **`2c4398f992033d60b6cf5f04d3bb9629be0e95f1`**（`git rev-parse origin/v0.2-accounts-sync:<path>`，與 SEC-08 記錄的 `2c4398f9` 前綴一致） |
| 取得方式 | 唯讀：`git fetch origin v0.2-accounts-sync`（僅更新遠端追蹤參照）→ `git show origin/v0.2-accounts-sync:<path>` 輸出至 `/tmp/mig0013.sql` 閱讀 → `git rev-parse` 取 blob SHA；**未 checkout、未切換分支、未修改工作目錄任何檔案**。本地 clone 副本（`chasing-app/`，HEAD `d6b4188`）內無 0013——此為 clone 未同步所致，不影響核查（核查對象以遠端分支為準）。工作目錄 `chasing-app/` 的既有未提交研究文件狀態未被本輪改變。 |
| D11 狀態 | **繼續凍結**（遠端 `DECISIONS.md` L298、L311 已親自核對：F-14 結構化欄位或前綴選擇尚未批准，F-14 正式身份契約不得實作） |
| D12–D18 | 已親自核對遠端 `DECISIONS.md` L301–L309：D12 Berriz 維持現狀、D13 TWICE 為第三組對照藝人、D14 開放 Layer 2／3 合規身份驗證、D15 Event＋Session UUID 分層僅隔離原型、D16 新版測試夾具、D17 UI V2 資料契約草案暫不正式接入、D18 允許 RES-008 研究分支原型及測試 |

### 0.1 migration 0001–0013 完整 blob SHA（同一分支 HEAD 0a3b82c9，唯讀取得）

| 檔案 | blob SHA |
|---|---|
| `20261202000001_init_profiles_preferences.sql` | `9d8d3937473e990558916892ce2ee294de8f7007` |
| `20261202000002_user_collections.sql` | `aaa03983d3927917d627610c468e79a89b172925` |
| `20261202000003_posts_conversations.sql` | `784fb423bb1f98daae7a88ca9ba25fced581be4f` |
| `20261202000004_claims_reviews_reports.sql` | `962eb1b820d31bdc71eb12b6d1bc19357d529a86` |
| `20261202000005_notifications_audit.sql` | `1f06d50ac36dd992e0c75ffe955fdde7d3ee3ee3` |
| `20261202000006_storage_avatars.sql` | `7953a7083478841fbdb886e8af9db8c1715f9c1f` |
| `20261202000007_api_grants.sql` | `9d1923f6e3777204ccb49341ade8a4232fbffd94` |
| `20261202000008_account_deletion.sql` | `c69f85618d145aabfba521f951dc79b35a0b7e33` |
| `20261202000009_audit_pseudonym.sql` | `28bdfa6d6b13cd287ff4bac6494b18dece6e09c4` |
| `20261202000010_account_deletion_jobs.sql` | `99a003caa8d331b6dff61a27ffb3a65ce88df47e` |
| `20261202000011_log_retention.sql` | `58ee58b5b7f601dbc0d40b1ede58ec9d216c5b05` |
| `20261202000012_favorite_snapshots.sql` | `51c15884792c0540dff7fe0664f9e126906cf7cb` |
| `20261202000013_pair_limit_reviews_pause.sql` | **`2c4398f992033d60b6cf5f04d3bb9629be0e95f1`** |

## 1. 總結論

### 1.1 核心判定：R07-03 §7.1 的 UNVERIFIED 現已解除（檔案文字層面）

R07-03 §7.1 記載 F-14-PAIR 實作細節對當時 clone 而言為 UNVERIFIED（clone 內無 0013）。本輪以唯讀方式取得含 0013 的遠端分支後確認：

- **0013 檔案存在，255 行，blob SHA `2c4398f992033d60b6cf5f04d3bb9629be0e95f1`，與 SEC-08 記錄一致**（已驗證事實）。
- **F-14-PAIR 情境化方案的檔案文字與任務簡述一致**：每對每情境每日 1 條、雙向共用；情境鍵由伺服器端派生為 `evt:<event_id>` 或 `standalone:<post_id>`（0013 L56–57、L133、L136）。
- **R07-03 的三選一中，0013 實作的是選項 A（維持現狀）**，而 R07-03 首選為 B（`f14-ctx:` 前綴＋`event_uuid` 後綴）、不推薦 A。**相容性結論：0013 與 R07-03 草案在「命名空間分離」與「後綴永久身份」兩點上不相容（須 PM 定案 D-07-09 後另立任務改動）；在「伺服器端派生」「快照一次」「合併不遷移計數」等行為層面則與草案一致。** 詳見 §4。
- **防繞過結論：核心計數邏輯有多層已驗證的防護（伺服器端派生、客戶端自帶鍵拒絕、生成列正規化無向對、建議鎖＋部分唯一索引縱深防禦、每人每日 15 條總上限保留）；但有三項已驗證的缺口與兩項仍須遠端實測的事項。** 詳見 §5。
- **本輪新發現一項互動缺口（G-4）**：0013「被拒（declined）不算未結束、次日可重申請」的用戶規則，會被 0003 既有唯一索引 `uq_conversations_open`（`status <> 'closed'`）擋下——declined 的對話在被手動關閉（closed）前，同一帖子＋同一申請人無法重建對話。詳見 §5.4、§7。

### 1.2 逐條核對總表（摘要；詳見 §3）

| 核對項 | 判定 |
|---|---|
| 情境鍵生成方式（伺服器端派生，`evt:`／`standalone:`） | ✅ 已驗證（0013 L56–57、L125–136） |
| 每日限額邏輯（同對同情境同 UTC 日 1 條，四種狀態皆計、關閉不退額度） | ✅ 已驗證（L151–178；UTC 日見 §3.7 限制） |
| 雙向共用計數（無向對生成列＋建議鎖＋計數查詢鍵一致） | ✅ 已驗證（L76–80、L151–152、L161–162、L174–175） |
| 客戶端偽造情境鍵防護（自帶鍵拒絕、鍵凍結、帖子連結守衛） | ✅ 已驗證（L107–120、L196–213） |
| standalone 未連結帖子重發新帖取全新額度（SEC-08 §5.2） | ⚠️ **缺口仍存在，屬已批准的已知殘留風險**（D-3，L9–17、L136；見 §5.1） |
| Event 改名／合併拆分限額、無別名映射（SEC-08 §5.4） | ⚠️ **缺口仍存在**（無 Registry、無 FK、無別名映射；D-4，L68；見 §5.2） |
| service_role 豁免（檔案內邏輯） | ✅ 檔案內邏輯已驗證（L107、L119、L143–146）；⚠️ **經 PostgREST 是否生效仍 UNVERIFIED**（SEC-08 §5.3，REMOTE TEST REQUIRED；見 §5.5） |
| 稽核欄位（豁免寫入 audit_log；拒絕未寫入） | ⚠️ 部分缺口（L143–146 有豁免稽核；F-14 拒絕無稽核寫入；actor_id 恆為 NULL 的機制已驗證；見 §5.6） |
| F-09 reviews INSERT 暫停 | ✅ 已驗證（L255；0004 RLS 政策保留；見 §6） |
| 與 R07-03 三選一的相容性 | ⚠️ 實作選項 A；R07-03 首選 B、不推薦 A（見 §4） |
| 與 R07-03 合併安全契約 M-01～M-08 的相容性 | ⚠️ M-08 實質符合（快照不重算）；M-02／M-03 無對應實作（無合併流程）；M-01／M-04～M-07 屬 Registry／流程層，0013 無對應條文（見 §4.4） |

## 2. 0013 結構總覽（已驗證事實）

0013 由兩部分組成（檔頭 L1–48）：

- **(a) F-14-PAIR 情境化守衛**（L50–233）：新增 `posts.event_id`、`conversations.context_key`、`party_lo`、`party_hi`；`guard_conversation_context_daily_limit()`（SECURITY DEFINER，L92–182）＋觸發器（L185–187）；`guard_post_event_link()`（L196–211）＋觸發器（L213–215）；支撐索引 `idx_conversations_context_pair_created`（L218–219）；部分唯一索引 `uq_conversations_context_open`（L226–228）；`context_key` 收緊 NOT NULL（L233）。
- **(b) F-09 評價寫入暫停**（L235–255）：`revoke insert on public.reviews from authenticated;`（L255）。

決策依據（檔頭 L3–22）：F-14-PAIR 情境化計數為用戶定案（見 `sec08/01-context-model.md`，該文件不在本次核查範圍內，引用狀態 UNVERIFIED——本報告只核對 0013 本身）；F-09 暫停為 V02-SEC-07 已批准（2026-12-03，V0.4 前暫停 authenticated 的 reviews INSERT）；協調員定案 D-1～D-7（2026-12-03）：D-1 活動級粒度、D-2 情報帖不豁免、D-3 未連結帖子 fallback 獨立鍵放行、D-4 本輪不做活動註冊表、D-5 DB 只定錯誤前綴、D-6 夾具重設範圍、D-7 套用批次留待部署決策。

## 3. 逐條核對表

### 3.1 情境鍵生成方式

| # | 核對項 | 檔案證據 | 判定 |
|---|---|---|---|
| 3.1-1 | 已連結帖子：`'evt:' \|\| posts.event_id` | L56、L132–133：`if v_event_id is not null then new.context_key := 'evt:' \|\| v_event_id;` | ✅ 已驗證 |
| 3.1-2 | 未連結帖子（D-3）：`'standalone:' \|\| post_id`，不拒絕 | L57、L134–136；檔頭 L9–17 明言不採 `[F14_CTX_UNLINKED]` 拒絕方案 | ✅ 已驗證 |
| 3.1-3 | 派生時機：INSERT 當下由守衛函數派生，寫入後凍結 | L72（欄位）、L125–136（派生）、L106–116（UPDATE 分支凍結檢查） | ✅ 已驗證 |
| 3.1-4 | 派生輸入：帖子連結的 `posts.event_id`，非標題／slug／URL 參數 | L127–131：`select p.event_id … where p.id = new.post_id` | ✅ 已驗證 |
| 3.1-5 | 帖子不存在時防禦性拒絕，不預設放行 | L127–131：`if not found then raise exception '找不到對應帖子，無法派生情境'` | ✅ 已驗證 |
| 3.1-6 | `posts.event_id` 為 `text`、可空、**無 FK**（活動不在 DB 內，無表可掛） | L68：`alter table public.posts add column if not exists event_id text;`；L64–67 註解 | ✅ 已驗證（無 FK 即無值域約束，見 §5.2 G-2、§5.7 G-7） |
| 3.1-7 | 值域正確性依賴「只有 service_role 可寫 `posts.event_id`」 | L196–213 `guard_post_event_link()`；檔頭 D-4（L19–20） | ✅ 已驗證（機制）；⚠️ 值域本身無 Registry 對照，見 §5.7 |
| 3.1-8 | 派生移至 service_role 豁免判斷之前（豁免不跳過派生，否則 service_role 寫入列的 `context_key` 為 NULL、違反 NOT NULL） | 檔頭 L24–27 差異說明 (a)；L125–146 順序：派生（步驟 2）先於豁免（步驟 3） | ✅ 已驗證 |

### 3.2 每日限額邏輯

| # | 核對項 | 檔案證據 | 判定 |
|---|---|---|---|
| 3.2-1 | 同對同情境同日 1 條 | L168–178：`select count(*) … where context_key = … and party_lo = … and party_hi = … and created_at >= date_trunc('day', now())`，`if v_today >= 1 then raise '[F14_CTX_DAILY] …'` | ✅ 已驗證 |
| 3.2-2 | 四種狀態皆計（pending／accepted／declined／closed），關閉不退額度 | L170–176 計數查詢無狀態過濾；檔頭 L58–62 及 L168–170 註解 | ✅ 已驗證 |
| 3.2-3 | 未成功不消耗（失敗的 INSERT 不產生列） | L176–178 註解；PostgreSQL 交易語義（失敗 INSERT 不留列） | ✅ 已驗證（檔案文字＋資料庫語義） |
| 3.2-4 | 未結束檢查跨日有效（pending／accepted 視為未結束；declined 不計入） | L155–166：`status in ('pending', 'accepted')`，`raise '[F14_CTX_OPEN] …'` | ✅ 已驗證；⚠️ 與 0003 舊索引的互動見 §5.4 G-4 |
| 3.2-5 | 建議鎖與計數查詢鍵一致（防併發重複建立） | L151–152：`pg_advisory_xact_lock(20261216, hashtext(new.context_key || ':' || least(…) || ':' || greatest(…)))`；計數查詢用 `context_key`＋`party_lo`／`party_hi` 生成列（值與 `least`／`greatest` 相同） | ✅ 已驗證 |
| 3.2-6 | 觸發器執行順序：`force_created_at` → 情境守衛 → 每日 15 條守衛 → 狀態守衛，無死結循環 | 檔頭 L84–91；觸發器名：`trg_conversations_force_created_at`（0003）、`trg_conversations_guard_context_daily_limit`（L185）、`trg_conversations_guard_daily_limit`（0003）、`trg_conversations_guard_status`（0003）；PostgreSQL 同一時機觸發器按名稱字母序執行 | ✅ 已驗證（名稱＋PostgreSQL 字母序語義） |
| 3.2-7 | 每帳號每日 15 條總上限保留 | 檔頭 L62；0003 `guard_conversation_daily_limit()`（L328–352）：`if v_count >= 15 then raise '每人每日最多建立 15 條對話'`，同為 SECURITY DEFINER＋`session_user` 豁免 | ✅ 已驗證（跨檔核對 0003 blob `784fb423…`） |

### 3.3 雙向共用計數

| # | 核對項 | 檔案證據 | 判定 |
|---|---|---|---|
| 3.3-1 | 無向對正規化為 STORED 生成列 `party_lo`／`party_hi`（`least`／`greatest`），客戶端不可寫入 | L76–80；檔頭 L35：生成列本身即拒絕寫入 | ✅ 已驗證 |
| 3.3-2 | 計數查詢與未結束檢查皆以 `party_lo`／`party_hi` 比對，不以發起／擁有方向區分 | L158–162、L171–175 | ✅ 已驗證 |
| 3.3-3 | 自我對話排除（`initiator_id <> owner_id`） | 0003 L208：`constraint conversations_initiator_not_owner check (initiator_id <> owner_id)` | ✅ 已驗證（跨檔核對） |
| 3.3-4 | RLS INSERT 政策要求申請人即本人且帖子已發布未軟刪 | 0003 L360–384：`with check (auth.uid() = initiator_id and exists (select 1 from posts … status='published' and deleted_at is null))` | ✅ 已驗證（跨檔核對） |

### 3.4 防偽造／防竄改

| # | 核對項 | 檔案證據 | 判定 |
|---|---|---|---|
| 3.4-1 | 客戶端自帶 `context_key` 即拒絕 `[F14_CTX_TAMPER]`（非 service_role） | L119–120 | ✅ 已驗證 |
| 3.4-2 | `context_key` 寫入後不可改（UPDATE 分支，非 service_role 改動即拒絕） | L106–116：`if new.context_key is distinct from old.context_key then raise '[F14_CTX_TAMPER] …'` | ✅ 已驗證 |
| 3.4-3 | `posts.event_id` 只有 service_role 可寫／改；一般使用者 INSERT 自帶或 UPDATE 改動即拒絕 | L196–213 `guard_post_event_link()`（非 SECURITY DEFINER，豁免判斷用 `current_user`，L192 註解） | ✅ 已驗證 |
| 3.4-4 | `created_at` 不可偽造（非 service_role 一律覆寫為 `now()`） | 0003 `trg_conversations_force_created_at`＋0001 `force_created_at_now()`；0013 檔頭 L84–86 說明日邊界依賴此正規化 | ✅ 已驗證（跨檔核對） |
| 3.4-5 | 錯誤前綴契約：`[F14_CTX_DAILY]`／`[F14_CTX_OPEN]`／`[F14_CTX_TAMPER]`；訊息不含表名／欄位名 | 檔頭 L37–40；L111、L120、L165、L178 | ✅ 已驗證 |
| 3.4-6 | 縱深防禦：部分唯一索引 `uq_conversations_context_open`（同一情境同時最多一條未結束對話），即使守衛被繞過仍生效；對 service_role 同樣生效 | L222–228；L224–225 註解 | ✅ 已驗證 |

### 3.5 standalone 未連結帖子（SEC-08 §5.2）

| # | 核對項 | 檔案證據 | 判定 |
|---|---|---|---|
| 3.5-1 | 重發新帖可取全新額度：新帖子＝新 `post_id`＝新 `standalone:<post_id>` 情境鍵＝全新每日額度＋全新未結束槽位 | L134–136 fallback 派生；`posts.id` 為 `uuid` 主鍵（0003 L18–19，`default gen_random_uuid()`）——每則新帖必然產生全新鍵 | ⚠️ **缺口仍存在（已驗證）**；但屬檔頭 D-3 已批准的已知殘留風險（L9–17：多數帖子本就無對應活動，拒絕會阻斷既有正常對話功能；fallback 仍執行每對每帖每日 1 條，嚴於現況），須列入 V0.3 跟進，不得在本輪擅自改動 |
| 3.5-2 | 上限封頂：無論多少新帖，同一發起人每日最多 15 條對話（0003 守衛） | 0003 L328–352 | ✅ 已驗證（緩解存在，但不消除情境級繞過） |
| 3.5-3 | 帖子為軟刪除（`deleted_at`），不硬刪；硬刪除不開放給一般使用者 | 0003 L11、L27、L185 | ✅ 已驗證（「刪帖重發」須走新帖流程，仍產生新 `post_id`；軟刪除本身不回收額度） |
| 3.5-4 | 每人每日最多建立 35 則帖子（0003 守衛），限制重發頻率 | 0003 L313 註解（F-14 緩解：posts 每人每日最多 35 條） | ✅ 已驗證（跨檔核對；緩解，非消除） |

### 3.6 service_role 豁免

| # | 核對項 | 檔案證據 | 判定 |
|---|---|---|---|
| 3.6-1 | 情境守衛（SECURITY DEFINER）以 `session_user = 'service_role'` 判斷豁免 | L107（UPDATE 分支）、L119（自帶鍵檢查）、L143（INSERT 豁免） | ✅ 已驗證（檔案文字） |
| 3.6-2 | 豁免只跳過日計數與未結束檢查，不跳過情境鍵派生；豁免寫入由守衛本身寫 audit_log（`conversation.create.service_role`） | 檔頭 L24–32 差異說明 (a)(b)；L143–146 | ✅ 已驗證（檔案文字） |
| 3.6-3 | 管理員（`is_admin()`）不豁免，以 authenticated 身份發起對話時同樣受限 | L147–150 註解；0001 L26–32 `is_admin()` 以 JWT `app_metadata.is_admin` 判斷 | ✅ 已驗證（跨檔核對） |
| 3.6-4 | 帖子連結守衛（非 SECURITY DEFINER）以 `current_user` 判斷豁免——與情境守衛的 `session_user` 不同，但符合各自函數性質（0003 L124–125 已載明理由：SECURITY DEFINER 函數內 `current_user` 為函數擁有者，故須用 `session_user`；並註明「實測確認」） | L192、L201；0003 L124–125 | ✅ 已驗證（檔案內一致；兩種判斷各有依據） |
| 3.6-5 | 經 PostgREST 的 service_role 豁免是否生效 | **檔案文字無法證明**。PostgREST 以 `authenticator` 角色連線、再 `SET ROLE` 為 JWT 角色——`session_user` 在此路徑下是否為 `service_role`，須以遠端實測確認；此為 Supabase 架構層面的技術推論，非本輪已驗證事實 | ❓ **UNVERIFIED——REMOTE TEST REQUIRED**（沿用 SEC-08 §5.3；見 §5.5） |
| 3.6-6 | 豁免 INSERT 若隨後被其他守衛拒絕，交易回滾一併撤銷 audit 列 | L147–150 註解 | ✅ 已驗證（檔案文字主張；交易語義一致） |

### 3.7 每日邊界（UTC 日）

| # | 核對項 | 檔案證據 | 判定 |
|---|---|---|---|
| 3.7-1 | 日邊界為 `date_trunc('day', now())`（資料庫時區日） | L176；0003 L129、L318、L345 同一寫法 | ✅ 已驗證（寫法） |
| 3.7-2 | 資料庫時區是否被 migration 鎖定為 UTC | 0001–0013 全文檢索 `TIME ZONE`／`timezone`／`set_config`：**0 命中** | ❓ **UNVERIFIED**——「每日＝UTC 日」依賴 Supabase 資料庫預設時區為 UTC，此為外部平台預設，非 migration 內已驗證事實；遠端套用前應以唯讀查詢確認 `SHOW timezone`（須批准後由 Mac 預檢執行，本輪不操作資料庫） |
| 3.7-3 | 情境鍵本身不含日期（日期由計數器邊界處理） | L133、L136 鍵格式無日期成份 | ✅ 已驗證（符合 R07-03 §7.4-4） |

### 3.8 稽核欄位

| # | 核對項 | 檔案證據 | 判定 |
|---|---|---|---|
| 3.8-1 | service_role 豁免建立對話時寫入 `audit_log`（`actor_id`、`action='conversation.create.service_role'`、`target_type='conversations'`、`target_id=new.id`） | L143–146 | ✅ 已驗證 |
| 3.8-2 | `actor_id` 取 `auth.uid()`；service_role JWT 無使用者 sub 時為 NULL；`audit_log.actor_id` 欄位可空 | L145；0005 L74–80：`actor_id uuid references auth.users (id)`（無 NOT NULL） | ✅ 已驗證——SEC-08 恢復交付所述「稽核列 actor 恆為 NULL」在機制上成立：經 PostgREST 的 service_role 呼叫無使用者 JWT，`auth.uid()` 為 NULL；經直接連線無 JWT 時亦為 NULL。**「恆為」二字須遠端實測確認**（若管理流程以某使用者 JWT＋service_role 角色呼叫，`auth.uid()` 可非 NULL——此路徑是否存在未驗證），本輪僅驗證欄位可空＋取值來源 |
| 3.8-3 | F-14 拒絕（`[F14_CTX_DAILY]`／`[F14_CTX_OPEN]`／`[F14_CTX_TAMPER]`）是否寫入 `audit_log` | 0013 全文檢索 `audit_log`：僅 L28–29（檔頭說明）、L143–146（豁免寫入）兩處；**拒絕分支無任何寫入** | ⚠️ **缺口（已驗證）**：與 R07-03 草案 C-F14-6（每次 F-14 拒絕須記 `audit_log`）不符；但 C-F14-6 為未批准草案條文，非已批准要求——見 §4.3 |
| 3.8-4 | service_role 經 UPDATE 改寫 `context_key` 時是否寫入稽核 | L106–109：UPDATE 分支 service_role 直接 `return new`，無 audit 寫入、無檢查 | ⚠️ **缺口（已驗證）**：管理員改寫情境鍵在程式碼層無稽核；檔頭僅要求 `posts.event_id` 的事後糾正「須同步寫 audit_log，由管理流程負責」（L193–194），對 `conversations.context_key` 的改寫無同等文字要求 |
| 3.8-5 | 0009 假名審計機制是否被 0013 引用 | 0013 全文無 `pseudonym`／0009 引用 | ✅ 已驗證（未引用；R07-03 C-F14-6 所稱「沿用 0009 假名審計機制」在 0013 內無對應實作） |

## 4. F-14 相容性證據（對照 R07-03 統一身份契約草案）

### 4.1 情境鍵三選一：0013 實作選項 A，R07-03 首選 B

| 選項 | 內容（R07-03 §7.3） | 0013 實作 | 相容性 |
|---|---|---|---|
| **A：維持現狀** | `evt:<event_id>`／`standalone:<post_id>`；全程式碼庫以 `evt:` 精確匹配，禁 `evt` 前綴模糊匹配；註解與測試明文標示與 `evt-<slug>` 的區別 | **即 0013 的實作**（L56–57、L133、L136） | ✅ 與選項 A 完全一致 |
| **B：改用 `f14-ctx:` 前綴（R07-03 首選）** | `f14-ctx:evt:<event_uuid>`／`f14-ctx:standalone:<post_id>`；後綴改用永久 `event_uuid` | ❌ 未實作：無 `f14-ctx:` 字串（0013 全文檢索 0 命中）；後綴為現行 `event_id`，非 `event_uuid` | ❌ 不相容（須 PM 定案 D-07-09 後另立任務改動；D11 凍結，本輪不實作） |
| **C：結構化欄位** | `context_type`＋`context_ref` 兩欄 | ❌ 未實作：0013 用單一 `text` 欄位 `context_key`（L72） | ❌ 不相容（須另立 migration＋完整回歸；同上） |

**技術推論**：選項 A 的殘留風險在 0013 內未獲機器層面的緩解——檔案內沒有任何程式碼對 `context_key` 做前綴匹配（全文檢索 `like 'evt%'`／`starts_with`／正則皆 0 命中），故「人眼易混、機器可分」的狀態目前成立；風險在於日後任何新增程式碼若以 `evt` 前綴模糊匹配，可能跨命名空間誤判（R07-03 §7.2、§7.5 C-F14-3）。此為**流程／紀律層面的殘留風險**，非 0013 本身的程式錯誤。改動為 B 只涉情境鍵構造處（伺服器端一處）與對應測試，但因 D11 凍結且 0013 已通過 333/333 回歸（任務背景），改動須 PM 批准 D-07-09 後另立任務執行，**不得在本輪擅自改動**。

### 4.2 後綴身份：0013 沿用現行 `event_id`，繼承其不穩定性

- R07-03 §4.3 C-EVT-3（已驗證事實）：現行 event id 不穩定——人工 id 無年份（`ive-gda-0110`）、自動 id 隨來源變（同一活動在 Berriz 公告與日曆各得一 id）、`auto-ive-<base64>` 取句子前 60 字元改一字即換 id、`dedupe`／`tokenClash` 不比對藝人。
- 0013 的情境鍵後綴直接沿用該 `event_id`（L133；`posts.event_id` 註解 L64–67 明言「沿用 0002 `user_favorites.event_id` 的命名空間，即 `data/events.json` 的 id」）。**技術推論**：情境鍵因此繼承現行 id 的全部不穩定性——同一活動換一個 id 即換一個情境命名空間，限額隨之拆分（見 §5.2）。R07-03 §7.4-1 的雙軌期安排（Registry 上線後後綴改用 `event_uuid`，舊鍵於切換日 UTC 日邊界後自然過期、歷史計數不遷移）在 0013 內無對應條文，屬未來切換事項。

### 4.3 C-F14-1～C-F14-6 對照

| 草案條文 | 0013 對應 | 判定 |
|---|---|---|
| C-F14-1（命名空間分離：情境鍵不得寫入任何身份欄位；身份值不得直接用作情境鍵） | `context_key` 為 `conversations` 表獨立欄位（L72），未寫入任何身份欄位；情境鍵由伺服器端經 `'evt:' \|\| event_id` 構造（L133），非身份值直用 | ✅ 實質符合 |
| C-F14-2（後綴值域禁令＋伺服器端正則／值域校驗，失敗拒絕） | 後綴只允許 `event_id` 或 `post_id` 兩種來源（L132–136），未填入藝人／slug／標題；**但無任何正則或值域校驗**——`posts.event_id` 為自由 `text`，無 FK、無 Registry 對照，任何文字皆可成為後綴 | ⚠️ 部分符合：來源限制符合，校驗缺失（見 §5.7 G-7） |
| C-F14-3（字首衝突防範，首選 B） | 實作 A（見 §4.1） | ❌ 不符合首選 |
| C-F14-4（情境鍵快照一次、合併不遷移計數、切換日 UTC 日邊界） | 快照一次：UPDATE 分支凍結（L106–116）✅；合併不遷移：無合併流程、無遷移程式碼 ✅（以「無實作」的方式符合）；Registry 切換：無對應條文（未來事項） | ✅ 快照／不遷移部分符合；切換部分未實作（未來事項） |
| C-F14-5（每日邊界與雙向共用） | 雙向共用 ✅（§3.3）；每日邊界為 DB 時區日 ✅（寫法），但 UTC 锁定未驗證（§3.7） | ✅ 實質符合，時區一項 UNVERIFIED |
| C-F14-6（每次 F-14 拒絕須記 `audit_log`，沿用 0009 假名機制） | **未實作**（§3.8-3：拒絕分支無寫入；未引用 0009） | ❌ 不符合草案；但草案未批准，**不構成對已批准要求的違反**，列為候選改進 |

### 4.4 合併安全契約 M-01～M-08 對照

| 編號 | 條款 | 0013 對應 | 判定 |
|---|---|---|---|
| M-01 | 合併保留歷史及舊 ID | 0013 無合併流程；`posts.event_id` 無版本／歷史欄位 | —（Registry／流程層，本檔不適用） |
| M-02 | 禁止合併後限額重設 | 無合併流程、無計數遷移程式碼；但亦無「合併時禁止重設」的守衛——合併若以「改 `posts.event_id`」實現，新對話即以新鍵計數，舊鍵額度實質作廢、新鍵額度全新（見 §5.2） | ⚠️ 行為層面存在重設路徑（經 event_id 改寫），無防護 |
| M-03 | 禁止合併放大額度 | 同上：合併當日，同一對可先在舊鍵下建 1 條、再在新鍵下建 1 條（若管理員當日改寫 `event_id`），合計 2 條，超過合併前任一情境的 1 條；但受每人每日 15 條總上限封頂 | ⚠️ 存在放大路徑（管理員操作觸發，低頻率） |
| M-04 | 收藏與個人行程不因合併失效 | 0013 不觸及 `user_favorites`／`user_events`；R07-03 C-EVT-2 禁止用新 id 改寫現有收藏關聯——0013 未違反（未改寫任何收藏） | ✅ 未違反 |
| M-05 | 合併須人工批准並留檔 | 0013 無合併流程；`posts.event_id` 寫入限 service_role（人工管理流程） | —（流程層） |
| M-06 | 合併可逆，但不溯及既往 | 無對應條文 | —（流程層） |
| M-07 | 重定向不得成環、不得懸空 | 無重定向機制 | —（Registry 層） |
| M-08 | 合併不得改變已建立對話的情境鍵 | UPDATE 分支凍結 `context_key`（L106–116）；事後改 `event_id` 不溯及既往（L72–74 註解：「鍵在建立當下凍結，事後改 event_id 不溯及既往」） | ✅ 實質符合 |

**結論（技術推論）**：M-02／M-03 的缺口不是 0013「寫錯了」，而是 0013 的設計邊界——D-4 明確本輪不做活動註冊表，值域正確性依賴管理員簽發。只要 `event_id` 的寫入權限確實只掌握在可信的管理流程手中，M-02／M-03 的違反路徑就只存在於管理員操作中；但程式碼層沒有第二道防線。V0.3 M2 註冊表（含改名／合併／別名程序，SEC-08 恢復交付要求）上線前，此缺口應登記為已知殘留風險。

## 5. 防繞過證據

### 5.1 已驗證的防護（控制有效）

| # | 控制 | 證據 | 強度 |
|---|---|---|---|
| P-1 | 情境鍵一律伺服器端派生，客戶端不得傳入 | L119–120（自帶鍵拒絕）、L125–136（派生） | 強 |
| P-2 | 無向對生成列，方向互換不產生新額度 | L76–80、L161–162、L174–175 | 強 |
| P-3 | 建議鎖＋計數查詢鍵一致，併發重複建立被序列化 | L151–152、L168–178 | 強（單庫交易內；跨庫／跨實例不適用——本專案單庫，適用） |
| P-4 | 部分唯一索引縱深防禦（守衛被繞過時仍擋未結束重複） | L226–228 | 強（未結束維度）；每日計數維度無索引級防護，僅靠守衛函數 |
| P-5 | 客戶端不得自寫 `posts.event_id`、不得改 `context_key`、不得偽造 `created_at` | L119–120、L106–116、L196–213、0003 force_created_at | 強 |
| P-6 | 每人每日 15 條總上限（跨情境封頂） | 0003 L328–352 | 中（封頂總量，不封頂情境級繞過） |
| P-7 | `initiator <> owner`、RLS 申請人身份、帖子須已發布未軟刪 | 0003 L208、L360–384 | 強 |
| P-8 | `context_key` NOT NULL 收緊（無鍵的歷史列不得存在；首次套用前須回填） | L233；檔頭 L21–23 回填要求 | 強（首次套用）；⚠️ 若日後套用在已有對話列的庫上未回填，NOT NULL 會失敗——檔頭已載明前置檢查 |

### 5.2 防繞過缺口清單

| 編號 | 缺口 | 機制（已驗證） | 嚴重度 | 狀態／跟進 |
|---|---|---|---|---|
| **G-1** | standalone 未連結帖子重發新帖可取全新額度（SEC-08 §5.2） | 新帖＝新 `post_id`（uuid）＝新 `standalone:` 鍵（L136）；每人每日可建 35 則帖子（0003）；同一對每日總上限 15 條封頂 | 中 | **已批准的已知殘留風險**（D-3）；V0.3 跟進；本輪不改 |
| **G-2** | Event 改名／合併／`event_id` 改寫會拆分限額，無別名映射（SEC-08 §5.4） | `event_id` 為自由 `text`、無 FK、無 Registry（L68）；`context_key` 建立當下凍結、事後不重算（L72–74 註解、L106–116）；管理員改寫 `event_id` 後新對話以新鍵計數 | 中 | 未修復；V0.3 M2 註冊表應含改名／合併／別名程序（SEC-08 要求）；R07-03 M-02／M-03 為候選契約，待 PM 批准 D-07-11 |
| **G-3** | 情境鍵沿用不穩定的現行 `event_id`（R07-03 C-EVT-3） | 後綴為 `data/events.json` 的 id（L64–67 註解）；自動 id 隨來源變、改一字即換 id（R07-03 §4.3 已驗證事實） | 中 | 待 PM 定案 D-07-09（三選一首選 B＋後綴改 `event_uuid`）後另立任務 |
| **G-4** | **（本輪新發現）**「declined 不算未結束、次日可重申請」的用戶規則，會被 0003 既有唯一索引擋下 | 見 §7 詳述 | 中低 | 待 PM／Muse 確認：declined 對話的關閉流程是否已定義；或 0013 是否應在次日重申請路徑放寬舊索引 |
| **G-5** | 管理員改寫 `posts.event_id` 可使同一對同日取得第 2 條對話（M-03 類比缺口） | 管理員改寫後新對話派生新鍵（L132–133）；舊鍵當日計數不遷移、不合併（L72–74 註解） | 低（管理員操作、低頻） | 建議：`event_id` 糾正應記錄原因並寫入 `audit_log`（檔頭 L193–194 已要求流程層，程式碼未強制）；V0.3 註冊表上線後以 `event_uuid`＋重定向解決 |
| **G-6** | service_role 經 UPDATE 改寫 `context_key` 無程式碼層稽核 | L106–109：service_role UPDATE 直接放行，無 audit 寫入 | 低（管理員操作） | 建議：比照 INSERT 豁免寫入 audit 列，或明文要求管理流程記錄；待 PM 確認是否補入後續 migration（D11 凍結，本輪不改） |
| **G-7** | `event_id` 無值域校驗：管理員筆誤即可靜默產生全新情境命名空間 | 無 FK、無正則、無 Registry 對照（L68；D-4）；R07-03 C-F14-2 要求校驗失敗拒絕——未實作 | 低（管理員操作） | 待 Registry（D-4／V0.3 M2）上線後補校驗；過渡期建議管理流程雙人核對（候選方案） |
| **G-8** | F-14 拒絕無稽核寫入，事後無法從 `audit_log` 統計拒絕／濫用模式 | §3.8-3（全文僅兩處 `audit_log` 引用，皆為豁免寫入） | 低 | 候選改進：拒絕時寫入假名化稽核列（R07-03 C-F14-6 草案）；須 PM 批准後另立任務 |

### 5.3 尚無法驗證的防繞過主張（UNVERIFIED）

| # | 主張 | 原因 |
|---|---|---|
| U-05-01 | 經 PostgREST 的 service_role 豁免是否生效（SEC-08 §5.3） | 須遠端實測（見 §5.5）；檔案文字無法證明 |
| U-05-02 | 「每日」是否確為 UTC 日 | migration 未鎖定時區（§3.7-2）；須遠端唯讀查詢 `SHOW timezone` |
| U-05-03 | 333/333 完整回歸是否覆蓋上述缺口的測試案例 | 本輪未讀取測試證據文件（任務範圍為唯讀核查 0013 本身）；回歸證據引用任務背景，不作本輪已驗證事實 |
| U-05-04 | 正式遠端套用後 `context_key` 回填是否正確執行 | 0013 尚未套用正式遠端；回填為部署時前置檢查（檔頭 L21–23），執行狀態 UNVERIFIED |

### 5.4 G-4 詳述（本輪新發現：0013 與 0003 既有索引的互動）

**已驗證事實**：

1. 0013 的未結束檢查只把 `pending`／`accepted` 視為未結束（L155–166）；註解明言不含 `declined` 的理由是「被拒後次日重申請的用戶規則會被架空」（L155–157 註解）。
2. 但 0003 既有唯一索引 `uq_conversations_open` 的定義為（0003 L216–218）：
   `create unique index … on public.conversations (post_id, initiator_id) where status <> 'closed';`
   即**同一帖子＋同一申請人，只要既有列不是 `closed`（含 `declined`），新列即違反唯一約束（23505）**。
3. 因此：同一帖子被拒（`declined`）後，即使次日、即使 0013 的兩項檢查皆通過，INSERT 仍會被 0003 的舊索引以 23505 擋下，**除非該 declined 對話先被任一方關閉為 `closed`**（0003 `guard_conversation_status` 允許非 pending 狀態改為 `closed`；RLS UPDATE 政策允許對話雙方改狀態）。
4. 0013 檔頭稱 23505「亦對映至 `[F14_CTX_OPEN]`」（L37–38）：但此情境下的 23505 來自舊索引、既有列為 `declined`（並非未結束），對映為「同一情境已有未結束的對話」在語義上不準確——使用者會看到「已有未結束對話」，實際上既有對話已被拒絕，只是未關閉。

**技術推論**：0013 的用戶規則（次日可重申請）隱含一個未寫入 0013 的前提——declined 對話須先被關閉。該前提在 0013 或 0003 內均無自動化機制（無觸發器自動關閉 declined 對話；全文檢索 `declined` 的自動轉換 0 命中）。可能的解釋有二：(a) 產品流程本就要求任一方手動關閉 declined 對話（則 0013 的規則完整，但須在 UI／流程文件寫明）；(b) 產品流程未定義關閉步驟（則次日重申請在實務上會被舊索引擋下，用戶規則名不符實）。**何者為真，本輪無法判定**——須 PM／Muse 確認 declined 對話的關閉流程是否已定義（待決策 D-08-05-01）。此缺口不影響安全性（fail-closed 方向：多擋、不少擋），但影響用戶規則的可達性與錯誤訊息的準確性。

### 5.5 §5.3 詳述（service_role 豁免經 PostgREST，REMOTE TEST REQUIRED）

**已驗證事實（檔案文字）**：

- 0013 情境守衛為 SECURITY DEFINER 函數，豁免判斷用 `session_user`（L107、L119、L143）；0003 L124–125 載明理由——SECURITY DEFINER 函數內 `current_user` 為函數擁有者、非呼叫者，故須用 `session_user`，並註明「實測確認」。
- 同一檔案內的 `guard_post_event_link()` 為普通函數（非 DEFINER），豁免判斷用 `current_user`（L192、L201）——兩種判斷各有依據，檔案內一致。
- 0003 的 `guard_conversation_daily_limit()`（15 條總上限）與 0004 的 `guard_report_daily_limit()` 亦用 `session_user` 豁免（0003 L337、0004 L219），為全專案一致模式。

**技術推論（須遠端實測確認，非已驗證事實）**：PostgREST 以 `authenticator` 角色建立資料庫連線，再依 JWT 的 `role` 宣告執行 `SET ROLE`。在此路徑下，`session_user` 恆為 `authenticator`，而 `current_user` 在進入 SECURITY DEFINER 函數後為函數擁有者——兩者皆不等於 `service_role`。若此推論成立，則經 PostgREST（supabase-js 以 service_role key 呼叫、Edge Function 經 Data API 寫入）建立對話時，0013 的豁免分支（L143）**永遠不會執行**：service_role 的寫入將被當作一般使用者計數（fail-closed 方向，無安全漏洞），且豁免稽核列（L144–145）永遠不會產生；同時，若管理流程經 PostgREST 自帶 `context_key`，將被 L119 以 `[F14_CTX_TAMPER]` 拒絕。

**須確認的事項**：(a) 0003 L125 所稱「實測確認」是在何種連線路徑下實測（本地 dbtest 以 `service_role` 角色直接連線？或經 PostgREST？——測試方法文件不在本次核查範圍內，UNVERIFIED）；(b) 遠端管理流程實際以何種路徑寫入對話（直接 Postgres 連線、Edge Function、或 PostgREST）；(c) 若 (a) 僅覆蓋直接連線，則 PostgREST 路徑的豁免失效須登記為已知限制，或改以 `auth.jwt() ->> 'role'` 判斷（候選方案，須另立任務＋回歸，D11 凍結下不得擅自改動）。

**fail-closed 評估**：即使推論成立，後果為「豁免失效、限制收緊」，不產生越權寫入；唯一的功能影響是管理流程經 API 建立對話時可能被限額擋下，且豁免稽核列缺失。嚴重度低，但稽核完整性受損（與 §3.8-2 的 actor NULL 問題疊加：豁免路徑的稽核列在 API 路徑下根本不會產生）。

## 6. F-09 核查（reviews INSERT 暫停）

| # | 核對項 | 檔案證據 | 判定 |
|---|---|---|---|
| 6-1 | `revoke insert on public.reviews from authenticated;` | 0013 L255 | ✅ 已驗證 |
| 6-2 | 只收回表級 INSERT，不改 RLS 政策、不刪歷史評價；RLS INSERT 政策（0004 L95–112，要求對話已 closed＋曾被接受＋評價對象為對方）全文保留，V0.4 恢復授權後立即重新生效 | 0013 L236–241 註解；0004 L95–112（跨檔核對，blob `962eb1b8…`） | ✅ 已驗證 |
| 6-3 | SELECT 授權不動，歷史評價繼續公開可讀 | 0013 L242–243 註解；0004 L86–89 `reviews 公開可讀` 政策（跨檔核對） | ✅ 已驗證 |
| 6-4 | service_role 不受影響（另有授權＋BYPASSRLS） | 0013 L244–246 註解 | ✅ 已驗證（檔案文字主張；`service_role` 的 BYPASSRLS 為 Supabase 平台預設角色屬性，非 migration 內文——標註為平台預設，非本輪檔案證據） |
| 6-5 | 0007 的 `alter default privileges` 只對未來新建表生效，不會恢復已收回權限；真正的恢復風險是有人重跑 `grant … on all tables`（0007 模式），防範靠常駐探針 G-17 | 0013 L247–254 註解；0007 L20–24（跨檔核對：`grant select, insert, update, delete on all tables in schema public to authenticated, service_role;`） | ✅ 已驗證（檔案文字）；⚠️ G-17 探針本身的存在與執行狀態不在本次核查範圍內（UNVERIFIED，引用任務背景） |
| 6-6 | 恢復程序（V0.4，須另行批准）：新 migration 執行 `grant insert on public.reviews to authenticated;` 並同步移除測試鏡像收回、翻轉 G-17／F09-PAUSE-02 預期 | 0013 L252–254 註解 | ✅ 已驗證（程序已載明，未執行） |

## 7. 待決策事項

| 編號 | 事項 | 來源 |
|---|---|---|
| D-08-05-01 | declined 對話的關閉流程是否已定義：被拒後次日重申請是否要求任一方先手動關閉 declined 對話？若否，0013 的用戶規則與 0003 舊索引衝突（G-4），須決定由產品流程補關閉步驟、或由後續 migration 調整舊索引謂詞（`<> 'closed'` → `IN ('pending','accepted')`，須完整回歸） | §5.4 |
| D-08-05-02 | R07-03 三選一（D-07-09）：0013 實作選項 A；R07-03 首選 B。是否批准改為 B（`f14-ctx:` 前綴＋`event_uuid` 後綴）？若批准，須另立任務＋完整回歸；若維持 A，須書面接受「依賴人手不犯錯」的殘留風險並登記 | §4.1 |
| D-08-05-03 | 合併安全契約 M-01～M-08 是否批准為設計基準（D-07-11）：特別是 M-02／M-03（禁止合併後限額重設／放大）——0013 現無對應防護，V0.3 M2 註冊表應含改名／合併／別名程序 | §4.4、§5.2 |
| D-08-05-04 | service_role 豁免經 PostgREST 的遠端實測（REMOTE TEST REQUIRED）：確認 0003「實測確認」的連線路徑，並以遠端唯讀＋受控寫入測試確認豁免在 API 路徑下是否生效；若失效，決定登記為已知限制或另立任務改以 `auth.jwt()` 判斷 | §5.5 |
| D-08-05-05 | 「每日＝UTC 日」的遠端確認：以唯讀查詢確認正式資料庫時區（`SHOW timezone`），或將時區鎖定寫入後續 migration（須批准） | §3.7-2 |
| D-08-05-06 | F-14 拒絕稽核（C-F14-6 草案）：是否要求後續 migration 在拒絕分支寫入假名化稽核列？若是，須 PM 批准後另立任務（D11 凍結，本輪不改） | §3.8-3 |
| D-08-05-07 | service_role 經 UPDATE 改寫 `context_key` 的稽核要求：是否比照 INSERT 豁免寫入 audit 列，或明文要求管理流程記錄 | §3.8-4 |
| D-08-05-08 | D-07-10 關閉確認：本報告已覆核 0013 檔案文字與 R07-03 §7 各條；PM 確認後，R07-03 §7.1 的 UNVERIFIED 可改為「檔案文字已驗證，遠端行為見 U-05-01／U-05-02」 | §1.1 |

## 8. 研究方法與限制聲明

- **方法**：唯讀研究。僅以 `git fetch`（更新遠端追蹤參照）、`git show`、`git rev-parse`、`git grep`、`git ls-tree` 讀取遠端分支檔案文字；未 checkout、未切換分支、未修改任何分支或工作目錄檔案、未操作遠端資料庫、未執行任何 migration 或測試、未部署、未推送或合併分支。
- **核查範圍**：0013 全文 255 行逐行閱讀；互動核對限於同一分支的 0001–0012 相關條文（`guard_conversation_daily_limit`、`uq_conversations_open`、`guard_post_event_link` 模式、`audit_log` 表定義、reviews RLS 政策、0007 授權模式），以 `git show`／`git grep` 取得原文；`sec08/01-context-model.md` 等 SEC-08 任務文件、測試證據（333/333 回歸）、G-17 探針不在本次核查範圍內，引用時標明來源為任務背景或檔案註解，不作本輪已驗證事實。
- **未驗證事項**：任何須遠端資料庫實測的行為（§5.3 U-05-01～U-05-04）皆標 UNVERIFIED；本報告的「已驗證」僅指檔案文字層面，不證明遠端執行行為。
- **D11 凍結**：本報告僅提證據與建議；F-14 正式身份契約（三選一 B／C、結構化欄位、`event_uuid` 後綴、Registry 校驗）皆未實作，任何改動須 PM 批准後另立任務。
- **非法律意見**：本報告只處理 migration 實作核查，不作法律結論。

## 9. 來源清單

- `v0.2-accounts-sync`（HEAD `0a3b82c9`）：`supabase/migrations/20261202000013_pair_limit_reviews_pause.sql`（255 行，blob SHA `2c4398f992033d60b6cf5f04d3bb9629be0e95f1`）
- 同分支：`20261202000001`（blob `9d8d3937…`）、`20261202000002`（`aaa03983…`）、`20261202000003`（`784fb423…`）、`20261202000004`（`962eb1b8…`）、`20261202000005`（`1f06d50a…`）、`20261202000007`（`9d1923f6…`）
- `research/data-sources`（HEAD `e8edd4203a7565a552e758d0e1191840b1db66d9`）：`DECISIONS.md`（D11 凍結 L298／L311；D12–D18 L301–L309）
- 工作目錄：`R07-03-identity-contract.md`（§7、§7.6 M-01～M-08）、`resume-B-身份契約-KST-夾具.md`（C-F14-1～6）
- 任務背景：SEC-08 唯讀審查 §5.2／§5.3／§5.4（引用，不作本輪已驗證事實）、333/333 回歸（引用，不作本輪已驗證事實）

---

*本文件僅為唯讀核查報告，不構成工程驗收；引用檔案以遠端分支 HEAD `0a3b82c9` 核查當日原文為準。*
