# A02 Edge Function 實作及驗收需求（V0.2 帳號系統）

> 狀態：階段 B 已實作（2026-12-02）：migration 0010（`account_deletion_jobs`＋刪除狀態機 RPC）與 `supabase/functions/delete-account/index.ts` 已寫（見 `dbtest/stage-b/b02-results.md` §8）；遠端部署＋端到端驗收待 migration 套用後（T-V02-03、T-S0-02）。相關決策：D002（郵箱＋密碼）、D013（S0 帳號刪除）、D014（守衛明確拒絕）、D016（Resend SMTP）；S0-L3／L4／L5／L6、F-17、F-19 的階段 B 設計見 STAGE-B-PREP.md。
>
> 本次更新說明：以下 §2.2（六步順序）、§2.3（錯誤碼）、§2.5（S0-L4）、§2.6（S0-L5）、§2.7（S0-L3）已按已批准的階段 B 決策重寫，取代本文件舊版與批准內容矛盾的推薦——舊版第 2 步後才處理頭像、未在 anonymize 前撤銷 session、audit_log 寫原始 UUID。舊版 S0-L3「保留原始 UUID」的推薦（見 DECISIONS.md 待決 S0-L3）已被假名化方向取代；DECISIONS.md 已於本輪更新（十項決策全部標記 APPROVED）。

## 1. 範圍

A02 覆蓋：帳號註冊、登入、登出、個人資料同步、帳號刪除（含刪除前身份再驗證）。不含：A03 資料同步細節、A04 訪客合併、A05 郵件範本（見 TEST_PLAN.md T-V02-01～13）。

## 2. delete-account Edge Function 需求

### 2.1 呼叫方式

- 僅登入使用者可呼叫；函數以呼叫者的 JWT 驗證身份，**絕不接受前端傳入的 user_id 參數**（傳入即忽略，以 JWT 的 sub 為準，防止刪他人帳號）。
- 呼叫前前端必須先做身份再驗證（重新輸入密碼；見 T-V02-03），未再驗證直接刪帳號必須被拒。
- 並行請求：同一帳號同時發起兩次刪除，第二次必須回 `DELETION_IN_PROGRESS`（或等效的「刪除進行中」錯誤），不得並行執行兩次 anonymize／刪 Auth；第二次請求應等待或被拒，絕不重複破壞已處理資料。
- service_role key 只放 Edge Function 的伺服器環境變數（Supabase Dashboard → Edge Functions → Secrets），絕不進前端、絕不進倉庫。
- 部署前置 Secrets（Dashboard → Edge Functions → Secrets，部署前須先設定）：`SUPABASE_URL`、`SUPABASE_SERVICE_ROLE_KEY`、`AUDIT_HMAC_KEY`（HMAC 金鑰，僅伺服器端存取）、`AUDIT_HMAC_KEY_VERSION`（版本號整數，部署時與金鑰版本一致，預設 1）。缺 `AUDIT_HMAC_KEY` 時刪除流程 fail-closed（第 3 步回 `ANONYMIZE_FAILED`，不刪 Auth、不刪檔案）。金鑰值絕不寫進文件、倉庫或聊天；輪換時以新版本號部署，舊列保留舊假名與舊版本號（見 §2.7）。

### 2.2 執行步驟（六步順序，不可亂）

> 設計前提（見 §2.6）：資料庫 anonymize 與 Auth API 刪除是兩個系統的兩次操作，**不得假設為單一原子交易**。任一步驟失敗，流程停在該步驟，留下明確的階段狀態，供重試或人工處理。

| 步驟 | 動作 | 失敗處理 |
| --- | --- | --- |
| 第 1 步 | 驗證 JWT、確認再驗證已通過（否則回 401／403，不做任何事）。建立刪除狀態記錄（狀態：`started`，含開始時間與請求 idempotency key）。 | `REAUTH_REQUIRED`；不做任何寫入。 |
| 第 2 步 | **撤銷該使用者的全部 session／refresh token**（Admin API `signOut` 全部工作階段），再驗證該使用者的 JWT 已失效。此步必須在呼叫 anonymize_user **之前**完成——否則兩步之間使用者仍可登入寫入，新寫入列的 FK 仍指向 auth.users，Admin API 刪帳號時會被 ON DELETE RESTRICT 擋下（F-12 競態）。同時前端進入「刪除進行中」狀態，禁止該帳號發起新的寫入操作。 | `SESSION_REVOKE_FAILED`；停下，不呼叫 anonymize。 |
| 第 3 步 | 以 service_role 呼叫 `public.anonymize_user(<jwt sub>, <AUDIT_HMAC_KEY>, <AUDIT_HMAC_KEY_VERSION>)`（三參數簽名，0009；金鑰取自 Edge Function Secrets，缺金鑰 fail-closed——回 `ANONYMIZE_FAILED`，不刪 Auth、不刪檔案）；函數回傳 `ready_for_auth_deletion` 才繼續。回傳「已匿名化」錯誤（重複呼叫，S0-08）時**視為成功**、繼續第 4 步（冪等重試，見 §2.6）。更新刪除狀態為 `anonymized`。 | 其他錯誤時停下，回 `ANONYMIZE_FAILED`，不刪 Auth、不刪檔案。 |
| 第 4 步 | 以 Admin API 刪除 `auth.users` 該帳號。更新刪除狀態為 `auth_deleted`。 | `AUTH_DELETE_FAILED`；前端顯示「請聯絡管理員」，管理員以後台 Dashboard → Authentication 手動刪除（人工備援）。**不得重跑 anonymize_user**（profiles 列已刪，重跑會被守衛拒絕）。殘留參照的清理見 §2.6 手冊。 |
| 第 5 步 | 以 Storage API 刪除頭像檔案：路徑由伺服器端 `avatar_paths_for_user` 派生（快照存於 `account_deletion_jobs` 任務列），**不以使用者傳入路徑刪除**；刪後以 list 驗證；失敗時重試一次（頭像 attempts 上限 2），仍失敗則回傳明確錯誤碼並寫入 audit_log（動作 `avatar_delete_failed`），管理員在 Dashboard Storage 手動刪除（見 §2.5）。更新刪除狀態為 `avatar_cleaned`（或 `avatar_pending_manual`）。 | `AVATAR_DELETE_FAILED`；帳號已刪除，頭像檔案留待管理員清理；此錯誤不撤銷已完成的刪除。 |
| 第 6 步 | 寫入 audit_log（`account_deleted`，以 `target_pseudonym` 確認，行為人為**假名化識別碼**，見 §2.7，不寫原始 UUID）。更新刪除狀態為 `completed`。回傳成功；前端清除本機私人資料、快取、即時訂閱，導回訪客狀態。 | audit_log 寫入失敗不撤銷刪除；記錄錯誤供管理員覆核，仍回傳成功（帳號已刪，刪除狀態以 `completed` 為準，附註 audit 待補）。 |

### 2.3 錯誤碼（前端只顯示友善訊息，不暴露 SQL／資料庫結構）

| 錯誤碼 | 含義 | 前端顯示 |
| --- | --- | --- |
| `REAUTH_REQUIRED` | 未再驗證 | 請重新輸入密碼確認身份 |
| `DELETION_IN_PROGRESS` | 同一帳號已有刪除正在進行（並行請求） | 帳號刪除進行中，請稍候 |
| `SESSION_REVOKE_FAILED` | 撤銷 session／refresh token 失敗 | 刪除失敗，請稍後再試 |
| `ANONYMIZE_FAILED` | anonymize_user 失敗（非「已匿名化」重複錯誤） | 刪除失敗，請稍後再試 |
| `AUTH_DELETE_FAILED` | Admin API 刪 Auth 失敗 | 刪除未完成，請聯絡管理員 |
| `AVATAR_DELETE_FAILED` | 頭像檔案刪不掉 | 帳號已刪除，頭像檔案將由管理員清理 |

> 註：anonymize_user 回傳「已匿名化」錯誤（S0-08）**不是**錯誤碼，是冪等重試的成功信號——Edge Function 內部視為成功、繼續第 4 步，不回傳給前端。

### 2.4 安全要求

- anonymize_user 只能由 service_role JWT 呼叫（0008 已 REVOKE anon／authenticated 的 EXECUTE；維護注意：日後若 DROP＋CREATE 重建本函數，預設授權會再次放行，須重複 REVOKE）。
- Edge Function 不得記錄密碼、JWT、service_role key；日誌只記假名化識別碼與步驟結果（見 §2.7）。
- 刪除完成後該帳號的舊 JWT 必須全部失效（第 2 步已撤銷全部 session；Supabase 刪 auth.users 後既有 session 即失效，驗收時確認）。
- 刪除狀態記錄本身不得含密碼、Token、完整聯絡方式或無必要的原始訊息；僅 service_role／管理員可讀，普通使用者不得經 Data API 讀取他人的刪除狀態。

### 2.5 S0-L4：頭像孤兒文件清理（階段 B 實作需求）

- 帳號刪除流程須處理該帳號擁有的頭像文件；檔案本體由 Edge Function 以 Storage API 刪除（0008 只刪 storage.objects 資料列，不刪檔案本體）。
- **嚴格驗證**：刪除前驗證 Storage bucket 為 `avatars`、物件路徑前綴為 `avatars/<jwt sub>/`（與呼叫者 JWT 的 sub 完全一致）；路徑必須由伺服器端從 JWT 派生，**禁止依照使用者任意提供的路徑執行刪除**（前端傳入的路徑一律忽略）。
- **禁止誤刪**：路徑前綴不符、bucket 不符、或物件所有權無法確認時，拒絕刪除並記錄；誤刪其他使用者文件的測試必須為拒絕（見 §3）。
- **驗證＋重試**：刪檔後以 list 驗證該前綴下已無物件；失敗時重試一次（上限一次重試，兩次嘗試後即停，不無限重試）；仍失敗回傳 `AVATAR_DELETE_FAILED` 並寫入 audit_log（含假名化識別碼、失敗原因、待清理路徑前綴），刪除狀態記為 `avatar_pending_manual`。
- **管理員人工清理方案**：管理員在 Supabase Dashboard → Storage → avatars bucket，依 audit_log 記錄的路徑前綴手動刪除殘留檔案；清理後以 service_role 呼叫 `mark_avatar_manual_cleaned` 標記完成，並在 audit_log 補一筆 `avatar_manual_cleanup`（行為人為管理員假名化識別碼）。手冊全文見 `dbtest/stage-b/b02-results.md` §8.1。V0.2 不做排程清理任務（需額外 cron／排程 Edge Function，成本高於收益）；孤兒檔案僅為一張頭像圖片、URL 含隨機使用者 UUID 路徑、不可被列舉發現，殘留風險為低。孤兒前綴可經 `list_orphan_avatar_prefixes` 列出核對。
- 驗收：孤兒文件可被發現（list 驗證／audit_log 記錄）、可重試（一次重試後仍失敗有明確錯誤碼）、可人工清理（Dashboard 手動刪除流程已寫入手冊）；誤刪他人文件測試為拒絕。

### 2.6 S0-L5：帳號刪除冪等可重試流程（階段 B 實作需求）

- **刪除前驗證身份**：第 1 步驗證 JWT＋再驗證；再驗證門檻為最近 10 分鐘內驗證過（階段 B 已定案），逾時要求重新驗證。
- **刪除狀態及階段記錄**：全流程以 `account_deletion_jobs` 表記錄狀態機——整體狀態＋4 階段狀態：`started` → `sessions_revoked` → `anonymized` → `auth_deleted` → `avatar_cleaned`（或 `avatar_pending_manual`）→ `completed`；每階段寫入時間戳；attempts 上限 3、頭像 attempts 上限 2；狀態記錄僅 service_role／管理員可讀。
- **刪除期間限制操作**：第 2 步撤銷 session 後，該帳號的舊 JWT 即失效，伺服器端寫入自然被拒；前端在刪除進行中禁止該帳號發起新的寫入（發帖、發訊息、改資料、收藏）；並行刪除請求回 `DELETION_IN_PROGRESS`。
- **Session／JWT／並行競態**：第 2 步先撤銷 session 再 anonymize，消除「anonymize 後、刪 Auth 前有新寫入」的窗口；若第 2 步與第 3 步之間仍有寫入競爭（例如撤銷前已發出的請求），刪 Auth 失敗時按以下手冊處理，不得重跑 anonymize。
- **各階段分別追蹤**：資料匿名化、Storage 清理、Auth 帳號刪除三個階段的狀態分開記錄；任一階段失敗後可安全恢復，不重複破壞已處理資料（anonymize 重複呼叫視為成功；Auth 已刪則跳過；頭像已刪則 list 驗證通過即視為成功）。
- **F-12 情境（anonymize 後、刪 Auth 前有新寫入）**：
  1. 預防：第 2 步先撤銷 session／refresh token，使新寫入無法發生。
  2. 若刪 Auth 仍失敗（例如殘留參照：anonymize 前已寫入、撤銷前已發出的 posts／messages，或 claim_codes 出現 `status='pending' 且 used_by 已設` 的異常一致狀態）：Edge Function 回 `AUTH_DELETE_FAILED`，前端顯示「請聯絡管理員」。
  3. 管理員手冊（不得重跑 anonymize）：管理員以 service_role 在 Dashboard SQL Editor 查詢殘留參照（指向該 auth.users id 的 posts／messages／claim_codes 等列），按 D013 規則人工匿名化或刪除殘留列（保留列置 NULL＋anonymized_at、草稿／未完成領取碼刪除），確認無殘留 FK 後，以 Dashboard → Authentication 手動刪除該 Auth 帳號，或重呼叫 delete-account Edge Function（anonymize 回「已匿名化」視為成功、繼續刪 Auth）。手冊全文見 `dbtest/stage-b/b02-results.md` §8.1（頭像手動清理）及 ROLLBACK.md §4.2 情況 G／§6.2。
  4. 驗收：T-S0-02 必須覆蓋此情境（見 §3）。
- **完成後不保留超出必要範圍的個人資料**：刪除完成後，profiles、私人收藏、關注、偏好、頭像檔案皆已刪除；僅 D013 規定的匿名化歷史保留，且 audit_log 行為人為假名化識別碼（見 §2.7）。
- **不得假設單一原子交易**：資料庫與 Auth API 之間的跨系統操作不是一個交易；設計上接受中間狀態（半完成），以狀態機＋冪等重試＋人工備援處理，不以「全部成功或全部失敗」為前提寫程式。

### 2.7 S0-L3：假名化 Audit Log（階段 B 已實作，2026-12-02，B01，migration 0009）

> 假名格式 `psn:v<版本>:<HMAC-SHA256(user_uuid, 金鑰) 64 位 hex>`；金鑰取自 Edge Function Secrets `AUDIT_HMAC_KEY`／`AUDIT_HMAC_KEY_VERSION`，缺金鑰 fail-closed；`anonymize_user` 改三參數 `(uuid, text, int)`；回填 helper `backfill_audit_pseudonyms(key, version)`（service_role 專用、冪等，須以同一金鑰／版本執行，見 R-N14）。本機驗證：B01-01～14 39／39 PASS。過渡期缺口（audit_log 保留原始 UUID）已關閉。

- **優先採用假名化識別碼**：audit_log 的 `actor_id`／`target_id` 不再長期保留可直接關聯使用者帳號的原始 UUID；改寫假名化識別碼（例如 HMAC（使用者 UUID，伺服器端金鑰）），同一使用者在不同紀錄中的假名化識別碼一致，以保留稽核鏈的追溯能力。
- **不採用可輕易枚舉或反推的簡單雜湊**：禁止無金鑰雜湊（如 SHA-256（UUID））、禁止截斷 UUID、禁止以可預測的順序編號代替 UUID。
- **金鑰管理**：如採用 HMAC，金鑰僅允許伺服器端存取（Supabase Edge Function Secrets 或 Vault），**不得提交 GitHub、不得寫進任何文件、不得經聊天傳遞**；金鑰輪換方案已定案（階段 B）：以新版本號部署，舊列保留舊假名與舊版本號，不重寫；回填須以同一金鑰／版本執行，不得靜默斷鏈（R-N14，見 TEST_PLAN.md 階段 B 註記）。
- **帳號刪除後移除不必要的直接身分關聯**：帳號刪除完成後，audit_log 中該使用者的原始 UUID 不得再以可直接關聯的形式保留；既有紀錄的原始 UUID 已按階段 B 方案改寫為假名化識別碼（回填規則：`backfill_audit_pseudonyms(key, version)`，同一金鑰／版本執行；新寫入由觸發器 `trg_audit_log_no_contact` 守衛）。
- **存取控制**：Audit Log 僅具必要權限的管理或服務角色可存取（現況 0005 政策：管理員唯讀）；普通使用者不得透過 Data API 讀取完整 Audit Log；跨帳號讀取他人稽核紀錄必須被拒。
- **內容限制**：不得保存密碼、Token、完整聯絡方式或無必要的原始訊息；日誌只記行為人假名化識別碼、動作、對象類型、時間與步驟結果。
- **誠實表述**：假名化資料仍可能屬於個人資料（金鑰持有者可反推），**不得宣稱已完全匿名**；對外說明須寫為「假名化處理」，不寫「已完全匿名」。
- **過渡期**：階段 B 假名化實作已落地（migration 0009），audit_log 不再保留原始 UUID；本機驗收 B01-01～14 39／39 PASS，遠端驗收待套用後執行。
- 驗收：普通使用者無法存取 Audit Log（Data API 讀取被拒）、跨帳號無法越權（帳號 B 讀帳號 A 的稽核紀錄被拒）、帳號刪除後不存在不必要的直接 UUID 關聯（抽查已刪帳號的 audit_log 紀錄，actor_id／target_id 已為假名化識別碼、無原始 UUID）。

## 3. 測試準備（遠端套用後執行，見 dbtest/08-remote-acceptance.sql 草稿、dbtest/stage-b/ 階段 B 草稿）

- **Auth**：註冊→驗證信→登入（T-V02-01）、忘記／重設密碼（T-V02-02）、刪除前再驗證（T-V02-03）。
- **RLS 雙帳號越權**：帳號 A／B 互讀收藏、對話、個人行程，全部被拒（T-V02-07；資料庫層已由本機 R-04～R-08／R-18／R-25／R-38 覆蓋）。
- **Storage**：上傳頭像（512KB、image-only、owner 綁定）、讀他人頭像（公開讀應成功）、刪帳號後頭像檔案消失（S0-L4；草稿見 dbtest/stage-b/02-s0-l4-avatar-cleanup.sql）。
- **API 授權**：訪客寫入被拒、把自己帖子改 published 被拒、信用分直寫被拒（T-V02-12；資料庫層已由本機 R-03／R-09／R-12／R-20／R-21／R-24／R-27 覆蓋）。
- **帳號刪除端到端**：刪後舊 session 失效、公開內容顯示「已刪除的使用者」、頭像檔案已刪、重複刪除被拒（T-V02-03、T-S0-02）。
- **失敗重試（S0-L5，草稿見 dbtest/stage-b/01-s0-l5-delete-retry.sql）**：模擬第 3 步後中斷（Auth 仍在），重跑刪除應成功（冪等）；模擬刪 Auth 失敗，錯誤碼正確、管理員可按 §2.6 手冊清理殘留參照再重試（不得重跑 anonymize）；模擬刪檔失敗，錯誤碼正確、管理員可手動清理（S0-L4）。
- **F-12 情境（T-S0-02 必須覆蓋）**：anonymize 後、刪 Auth 前有新寫入的情境——驗證第 2 步撤銷 session 後新寫入被拒；若人工模擬殘留參照使刪 Auth 失敗，驗證重試流程（清理殘留參照→重呼叫刪除→anonymize「已匿名化」視為成功→刪 Auth 成功），且全程不重跑 anonymize。
- **假名化 Audit Log（S0-L3，草稿見 dbtest/stage-b/03-s0-l3-audit-pseudonym.sql）**：普通使用者讀取 Audit Log 被拒、跨帳號越權被拒、刪除後 UUID 關聯檢查。
- 測試帳號用專用測試郵箱，**絕不用真實使用者資料**；測試完成後刪除測試帳號（走同一刪除流程，順便驗證）。

## 4. T-V02-01 至 T-V02-13 執行前置條件（摘要；完整行見 TEST_PLAN.md，階段 B 前置清單見 STAGE-B-PREP.md）

| 測試 | 前置條件 |
| --- | --- |
| T-V02-01 註冊／登入、T-V02-02 重設密碼 | 遠端 0001–0012 已套用；Resend SMTP 已設（D016，階段一先驗證真實郵件寄達） |
| T-V02-03 帳號刪除 | T-V02-01 通過；delete-account Edge Function 已部署；S0-L4／L5 已實作（階段 B，migration 0010＋delete-account Edge Function） |
| T-V02-04 個人資料匯出 | T-V02-01 通過；匯出走 RLS（只讀自己的列） |
| T-V02-05 多設備同步、T-V02-06 收藏快照 | T-V02-01 通過；A03 已實作；T-V02-06 另須 F-17 快照欄位（階段 B 已實作，migration 0012） |
| T-V02-07 雙帳號越權、T-V02-12 訪客越權 | 遠端已套用；兩個測試帳號已建 |
| T-V02-08 訪客合併、T-V02-09 登出清理、T-V02-10 離線、T-V02-11 並行 | T-V02-01 通過；A04 已實作（T-V02-09 登出流程須待 A02 有登入／登出後才可驗證） |
| T-V02-13 郵件 | Resend 階段一真實郵件驗證通過（D016）；遠端已套用 |

## 5. 整合缺口（檢查結果）

- 註冊／登入／登出：前端現無登入／登出流程（T-V02-09 備註），A02 須先補登入／登出 UI 與 session 管理，否則登出清理無從驗證。
- 資料同步：A03 須定義 profiles／user_preferences／follows／favorites／events／fanclubs 的同步順序與衝突規則（後寫入者勝出，T-V02-11）。
- 離線功能：D015 已定案（公共行程快取＋過期提示、私人資料絕不進快取）；A02 須確保登入狀態下私人請求不進 SW 快取（T-OFF-07 已覆蓋規則，待真機再驗）。
- 訪客合併（A04）：雲端為空才寫入本機值、重跑不產生重複（T-V02-08）；合併須在登入後觸發一次，不得每次登入重寫。
- 郵件（A05）：註冊驗證信與重設密碼信皆走 Resend（D016）；過期連結須有正確提示（T-V02-13）。
- 帳號刪除競態（F-12）：舊版流程在 anonymize 後、刪 Auth 前留有寫入窗口；本文件 §2.2 第 2 步（先撤銷 session）＋§2.6 手冊已覆蓋，階段 B 已實作（六步流程＋`account_deletion_jobs` 狀態機，本機 B02-01～21 21／23 PASS），T-S0-02 遠端驗證待套用後。
- 收藏快照（F-17）：階段 B 已實作（migration 0012，`user_favorites` 加 11 個 `snapshot_*` 欄，B05-01～19 19／19 PASS）；D008 已落實。

## 6. 正式遠端 migration 完成後的驗收流程

1. 跑 ROLLBACK.md 第 5 節完整性驗證（物件清單全數一致）＋第 5.2 節越權測試重跑（RLS 54 項＋授權 9 項）。
2. publishable key 唯讀探測 `GET /rest/v1/profiles` 應回 200 空陣列（不再是 404 PGRST205）。
3. 依第 4 節順序跑 T-V02-01～13；任一項不通過即視為驗收未完成，回到對應階段處理，不要標記為完成。
4. 驗收通過後更新 HANDOFF.md、TEST_PLAN.md、TODO_LIST.md（A01／A02 狀態），再進入 A03。
