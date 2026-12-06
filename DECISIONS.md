# DECISIONS.md — 已確認的產品與技術決策

> 每項決策包含唯一編號、確認日期、內容、理由、生效範圍、狀態。
> 未經使用者確認，不得擅自推翻已生效決策。

## D001：採用 Supabase Free 作為託管後端

- 確認日期：2026-12-02
- 內容：CHASING 的雲端後端採用 Supabase 免費版（Auth、PostgreSQL、Realtime、Storage、Edge Functions）。
- 理由：無伺服器要維護；帳號、權限（RLS）、即時通訊皆為現成功能；免費版 $0 起步，額度足夠開發與小規模試用。
- 生效範圍：V0.2 全部雲端功能。
- 狀態：生效中。

## D002：初期採用郵箱＋密碼註冊及登入

- 確認日期：2026-12-02
- 內容：帳號系統初期只支援郵箱＋密碼註冊及登入，含郵箱驗證、忘記密碼、重設密碼。
- 理由：實作單純，Supabase Auth 內建流程；第三方登入日後再評估。
- 生效範圍：V0.2 帳號系統（A02）。
- 狀態：生效中。

## D003：每人每會話最多 10 條訊息，由後端配置及校驗

- 確認日期：2026-12-02
- 內容：真人對話每人每個會話最多發送 10 條訊息；上限由後端配置，伺服器端計數擋下第 11 條，不能只靠前端。
- 理由：保持對話簡短，降低騷擾與洗版成本；伺服器端執行才防繞過。
- 生效範圍：V0.3 真人通訊。
- 狀態：生效中。

## D004：快捷回覆與自由文字輸入並存

- 確認日期：2026-12-02
- 內容：對話同時提供快捷回覆選項與自由打字輸入。
- 理由：快捷回覆降低溝通門檻，自由打字保留彈性；使用者已選自由打字為主要方式。
- 生效範圍：V0.3 真人通訊。
- 狀態：生效中。

## D005：聯絡方式由後端自動檢測及打碼

- 確認日期：2026-12-02
- 內容：訊息中的手機號與通訊帳號由後端檢測並在顯示層自動打碼；普通使用者無法透過 API 取得未打碼內容。
- 理由：防詐騙與隱私外洩；聯絡方式只在雙方同意面交後才開放。
- 生效範圍：V0.3 真人通訊。
- 狀態：生效中。

## D006：社群功能僅向受邀使用者開放內測

- 確認日期：2026-12-02
- 內容：FanHub 真人互動與聊天功能只向受邀使用者開放；受邀資格由服務端驗證；社群與聊天功能設全域開關。
- 理由：試用規模小、營運人力有限，先以受邀內測驗證流程與安全。
- 生效範圍：V0.3。
- 狀態：生效中。

## D007：最低限度營運，處理必要舉報

- 確認日期：2026-12-02
- 內容：營運只做最低限度：處理必要舉報與待審內容；不承諾長期維護運營。
- 理由：使用者已明確表示不會後續維護運營；若無人處理舉報，不應開放真人交易與聊天，寧可停在「帳號＋同步」階段。
- 生效範圍：全版本。
- 狀態：生效中。

## D008：保留已結束活動的收藏歷史快照

- 確認日期：2026-12-02
- 內容：活動收藏保存必要快照（標題、日期、地點等），活動從 events.json 移除後仍可查看歷史紀錄。
- 理由：收藏是使用者的個人紀錄，不應因共享行程下架而消失。
- 生效範圍：V0.2 收藏功能（A03）。
- 狀態：生效中。

## D009：關注藝人預設私人，預留可選公開能力

- 確認日期：2026-12-02
- 內容：關注藝人預設只有本人可見；資料結構預留日後可選公開的能力，但本輪不實作公開。
- 理由：關注偏好屬個人隱私；先預留欄位，避免日後改表。
- 生效範圍：V0.2 關注功能（A03）。
- 狀態：生效中。

## D010：逐版本實作，每階段獨立驗收

- 確認日期：2026-12-02
- 內容：V0.2、V0.3、V0.4 逐版本實作；每階段獨立分支、獨立驗收、可單獨回滾；任一階段都可停下，網站維持在該階段的可用狀態。
- 理由：降低一次改動過大的風險；每階段驗收通過且使用者確認後，才開下一階段。
- 生效範圍：全版本。
- 狀態：生效中。

## D011：自訂網域更換已延期

- 確認日期：2026-12-02
- 內容：自訂網域（候選 chasing4u.com，Cloudflare 註冊 $11.17/年）延期執行；待全部內容完成、且開始有人使用網站時再更換。
- 理由：現階段使用者未定，網域不是優先事項；GitHub Pages 免費託管已夠用。
- 生效範圍：部署與網域。
- 狀態：生效中（延期）。

## D012：TODO_LIST.md 為倉庫內唯一待辦來源

- 確認日期：2026-12-02
- 內容：TODO_LIST.md 是倉庫內統一的待辦清單；助理側的待辦只記在助理這邊，不寫進倉庫文件、不推 GitHub。
- 理由：使用者已明確指示建立倉庫內待辦制度；避免助理側待辦與倉庫待辦混淆。
- 生效範圍：專案管理。
- 狀態：生效中。

## D013：帳號刪除——刪除私人資料，僅匿名化保留必要歷史紀錄

- 確認日期：2026-12-02
- 內容：使用者刪除帳號時，刪除郵箱、頭像、私人收藏、關注、偏好及其他非必要個人資料；僅匿名化保留必要的交易、對話及安全歷史紀錄；已刪除帳號在所有對外顯示處統一為「已刪除的使用者」。
  - 硬刪除（私人資料）：profiles、user_preferences、user_follows、user_favorites、user_events、user_fanclubs、notifications、未發布的帖子草稿（pending／rejected，且無對話／領取碼／舉報參照）、未完成的領取碼（pending／expired）、頭像檔案（Storage avatars/{user_id}/）。
  - 匿名化保留（必要歷史）：已發布／已關閉的帖子、已關閉或刪除時關閉的對話及其訊息、評價、舉報、已核銷的領取碼、稽核紀錄。保留列的個人識別資訊清除方式：外鍵欄位（作者、對話雙方、發送人、評價雙方、舉報人／被舉報人／處理人、領取人／核銷人、稽核行為人）置 NULL，並加 anonymized_at 標記；被刪帳號本人撰寫文字中的聯絡方式（郵箱、中國大陸／台灣／香港手機）由伺服器端規則遮罩；對方撰寫、提及被刪帳號的文字不自動改寫，留待管理員在舉報／爭議處理時人工覆核。
  - 顯示規則：profiles 缺列，或保留列的 anonymized_at 非空，一律顯示「已刪除的使用者」。
  - 執行方式：資料庫層由 public.anonymize_user(uuid)（SECURITY DEFINER，只准 service_role 執行）依「先刪未完成領取碼 → 關閉並匿名化對話 → 匿名化訊息 → 刪無參照草稿／匿名化其餘帖子 → 匿名化評價／舉報／稽核 → 硬刪私人表與通知 → 刪頭像 Storage 列 → 寫入 account_deleted 稽核 → 回傳 ready_for_auth_deletion」順序執行；函數不刪除 auth.users，Auth 帳號由 A02 的 Edge Function 在收到回傳後以 Admin API 刪除，頭像檔案本體由 Edge Function 以 Storage API 刪除。完整帳號刪除介面（含刪除前身份再驗證）歸入 A02，本輪只做資料庫層。
  - 保留期限：匿名化保留的歷史保留至相關爭議／稽核需求結束；建議管理員每年覆核一次，逾期的匿名化紀錄由人工清理；V0.2 不做自動刪除，避免營運無人值守時誤刪爭議證據。
- 理由：A01 審查發現的 S0 衝突——posts.author_id、conversations initiator_id／owner_id、messages.sender_id、reviews reviewer_id／reviewee_id 皆為 NOT NULL＋ON DELETE RESTRICT，刪帳號當時只能硬刪這些歷史紀錄，與設計文件「公開內容匿名化保留」衝突。本決策定案為「刪除私人資料、匿名化保留必要歷史」，以 migration 0008 放寬保留表外鍵為可空並加 anonymized_at 標記解決；墓碑表（deleted_users）不採用，因為外鍵置 NULL 後保留列已無 user_id 可 join 回墓碑表，無法驅動對外顯示，刪除稽核由 audit_log 的 account_deleted 紀錄承擔。
- 生效範圍：V0.2 A01（資料庫層，migration 0008）／A02（Edge Function 串接與刪除介面）。
- 狀態：生效中。

## D014：守衛靜默還原改為明確拒絕

- 確認日期：2026-12-02
- 內容：資料庫守衛遇到非法寫入時，改為明確拋出錯誤（RAISE EXCEPTION），不再靜默把值改回舊值或降級。受影響的守衛：0001 的 protect_profile_server_fields（credit_score／deals_count）、0003 的 guard_post_status（INSERT 非 pending 狀態、UPDATE 轉移 author_id）、0003 的 guard_conversation_status（INSERT 非 pending 狀態／自行寫入聯絡方式揭露時間、UPDATE 改動關鍵欄位）、0003 的 protect_message_fields（改動 read_at 以外欄位）、0005 的 protect_notification_fields（改動收件人／類型／關聯 id）。錯誤訊息使用通用繁體中文（例如「不允許修改此欄位」「只有管理員可以將帖子設為已發布」），絕不暴露 SQL、資料庫結構、欄位名、表名或敏感資訊。前端收到拒絕時顯示友善提示，不得把失敗操作顯示為成功。
- 理由：靜默還原會讓前端誤以為寫入成功，使用者看不到錯誤、問題也難以追蹤；明確拒絕才能讓前端正確提示、讓測試驗證非法操作確實被擋下。合法路徑不受影響：狀態為 pending（含預設值）的新增照常放行、作者改自己的帖子內容照常放行、只改 read_at 的標已讀照常放行、service_role（管理流程）不受限。
- 生效範圍：V0.2 A01／A06。
- 狀態：生效中。

## D015：離線顯示公共行程快取及過期提示，私人資料絕不進入快取

- 確認日期：2026-12-02
- 內容：重用現有 Service Worker，實作公共活動資料快取及離線提示：(a) 離線時顯示「你目前離線，顯示快取行程」及上次成功抓到 `data/events.json` 的快取時間（本地時間，存於 localStorage `chasing-events-cached-at`）；(b) 快取超過 1 小時顯示「資料可能過期」；(c) 離線且無快取時顯示「離線且無快取行程，請連線後再試」；(d) 恢復網路（`online` 事件）及回到前景（`visibilitychange`）時重新抓取 `events.json` 並更新畫面與快取時間；(e) Service Worker 快取只含公開資源，私人訊息、Auth 憑證及其他帳號敏感資料絕不納入公共快取，登出／切換帳號後私人資料須隔離。快取版本由 `chasing-v2` 升為 `chasing-v3`。
- 理由：CHASING 是追星出行工具，使用者常在地鐵、場館等網路不穩的地方查看行程，離線仍能看到上次行程比白屏有用；但快取時間必須誠實顯示，超過 1 小時要提醒可能過期，避免使用者按舊時間白跑；私人資料一旦進了共享快取就可能在登出或換帳號後外洩，必須在 SW 層顯式排除，不能只靠「跨域擋掉」。
- 生效範圍：V0.2 A04／PWA（`sw.js`、`index.html` 離線提示橫條與 `loadSharedEvents`）。
- 狀態：生效中。

### 不採用的做法

- **HTML 內嵌活動快照**：不採用。快照會讓首屏變大、且與每小時更新的 `events.json` 容易不一致；從未訪問過網站的使用者仍無法完全離線首次載入，此缺口明確不承諾修復（見 TEST_PLAN.md T-OFF-04 備註）。
- **快取私人資料以求離線可用**：不採用。私人訊息、Auth 憑證、帳號敏感資料永遠不寫入 Service Worker 快取；SW 以同源檢查＋顯式關鍵字／路徑／`Authorization` 標頭三道防線排除。

### 實作要點（供驗收對照）

- `sw.js`：`CACHE_NAME` 為 `chasing-v3`（舊版 `chasing-v2` 由 activate 事件按 `chasing-v\d+` 規則清除）；`events.json` 維持 network-first＋快取 fallback；新增私人請求顯式排除（路徑或查詢字串含 `supabase`／`auth`／`token`／`password`／`session`／`private`、`/api/` 開頭、或帶 `Authorization` 標頭、或非 GET，一律不攔截、不快取）。
- `index.html`：頂部新增 `#offlineBar` 離線提示橫條（品牌色 `#567ACE`，深色主題共用變數）；`loadSharedEvents` 成功時寫入 `chasing-events-cached-at`；`updateOfflineBar()` 按連線狀態顯示／隱藏；`online` 事件觸發重新抓取並提示「已恢复连线，行程已更新」；`visibilitychange` 回到前景時（且曾離開過）重新抓取；離線且無任何行程時行程列表顯示離線空狀態；`resetDatabase()` 同步清除 `chasing-events-cached-at`。
- 已知限制：站內現無登出流程與 Supabase 連線（A02 未做），登出後的完整隔離驗證仍待 T-V02-09；真實瀏覽器內的 SW 註冊與快取待部署到 HTTPS 環境後驗證（`file://` 無法註冊 SW，本機 HTTP 被 Chrome 157 Local Network Access 檢查擋下）。


## D016：採用 Resend Free 作為 Supabase Auth 的 SMTP 寄件服務

- 確認日期：2026-12-02
- 內容：CHASING 的 Supabase Auth 郵件（註冊驗證信、重設密碼信、magic link、邀請信）經自訂 SMTP 由 Resend Free 方案寄出；Supabase Dashboard → Authentication → Email → SMTP Settings，Host `smtp.resend.com`、Port `465`、Username `resend`、Password 為僅具 Sending access 權限的 Resend API key（`re_…`），寄件人為已驗證網域上的地址（階段一測試期間暫用 `onboarding@resend.dev`，僅寄給 Resend 帳號本人）。不購買網域、不開通付費服務；私密金鑰只由使用者本人在自己的電腦與 Supabase／Resend 後台操作，絕不經聊天、GitHub 或前端傳遞。
- 理由：Supabase 預設郵件服務只寄給專案 Team 成員、限 2 封／小時、無 SLA，官方明言不可作生產用途；Resend Free 為 $0／月、每月 3,000 封、每日 100 封、最多 3 個驗證網域，超額只停發不扣費，額度足夠開發與小規模試用，且 Resend 官方與 Supabase 官方文件皆確認此接法適用。
- 生效範圍：V0.2 帳號系統（A02）與郵件發送（A05）。
- 狀態：生效中。

## 已批准：帳號匿名化六項設計限制（S0-L1～S0-L6）

> 來源：2026-12-02 第四批 anonymize 核查列出的 6 項設計限制（見 TEST_PLAN.md T-S0-01 備註、TODO_LIST.md 開放項）。使用者已於 2026-12-02 正式批准以下六項決策（任務 V02-SEC-06），取代本節原先的推薦方案；與原推薦矛盾處以批准內容為準（特別是 S0-L3 與 S0-L6）。狀態：APPROVED（2026-12-02）。

### S0-L1：對方訊息中的個人資料

- 狀態：APPROVED（2026-12-02）。
- 內容：保留必要歷史訊息，提供隱私申訴及人工遮罩機制。
- 要求：不因單方帳號註銷而任意刪除另一方合法持有的全部歷史訊息；已註銷帳號的直接身分關聯依既有匿名化規則（D013）處理；支援針對殘留個人資料提出隱私申訴；管理員遮罩操作須有權限限制及必要稽核記錄；避免在稽核記錄中再次保存被遮罩的完整個人資料。
- 實作狀態：政策已確認；完整申訴介面屬相關功能階段（階段 C），未實作。

### S0-L2：自由文字中的個人識別資訊

- 狀態：APPROVED（2026-12-02）。
- 內容：自動遮罩配合人工覆核。
- 要求：在伺服器端處理可識別的電話、電子郵件、社交帳號及其他聯絡資訊；不依賴前端遮罩作為唯一安全措施；對無法可靠識別的自由文字提供人工覆核機制；測試不同語言、空格、分隔符號及常見規避格式；明確記錄自動識別的限制，不宣稱可以完全消除所有個人識別資訊；未經批准，不引入付費 AI 審核服務。
- 實作狀態：伺服器端遮罩機制（redact_pii）已有 best-effort 基礎；完整人工覆核機制屬相關功能階段，未實作。

### S0-L3：Audit Log 假名化識別碼

- 狀態：APPROVED（2026-12-02）。
- 內容：優先採用假名化識別碼，避免長期保留可直接關聯使用者帳號的原始 UUID。
- 要求：設計穩定且具安全性的假名化識別機制；不採用可輕易枚舉或反推的簡單雜湊方案；如採用 HMAC，金鑰僅允許伺服器端存取，不得提交 GitHub；帳號刪除後，移除不必要的直接身分關聯；Audit Log 僅允許具必要權限的管理或服務角色存取；普通使用者不得透過 Data API 讀取完整 Audit Log；不得在 Audit Log 保存密碼、Token、完整聯絡方式或無必要的原始訊息；假名化資料仍可能屬於個人資料，不得宣稱已完全匿名。
- 驗收：確認普通使用者無法存取、跨帳號無法越權、帳號刪除後不存在不必要的直接 UUID 關聯。
- 實作狀態：階段 B 已實作（2026-12-02，B01，migration 0009）：假名格式 `psn:v<版本>:<HMAC-SHA256(user_uuid, 金鑰) 64 位 hex>`；金鑰由呼叫方參數傳入，無預設金鑰、無 fallback，存放於 Supabase Vault 或 Edge Function Secrets（`AUDIT_HMAC_KEY`／`AUDIT_HMAC_KEY_VERSION`）；輪換以新版本號部署，舊列保留舊假名與舊版本號，不重寫；`anonymize_user` 改三參數 `(uuid, text, int)`（舊一參數版已於 0009 DROP）；`audit_log` 加 `actor_pseudonym`／`target_pseudonym` 及版本欄位（XOR CHECK＋格式 CHECK）；新觸發器 `trg_audit_log_no_contact` 拒絕 `action`／`target_type` 自由文字中的聯絡方式與 UUID；回填 helper `backfill_audit_pseudonyms(key, version)`（service_role 專用、冪等）；金鑰版本登記表 `audit_hmac_key_registry`（指紋為 sha256 前 16 位 hex）＋非 DEFINER 校驗 helper `check_audit_hmac_key`。帳號刪除後 actor／target（user 目標）原始 UUID 連結已移除、改寫假名，`account_deleted` 以假名留痕；audit_log 僅管理員／service_role 可讀。假名化資料仍可能屬個人資料，不得宣稱已完全匿名。本機驗證：B01 新測試 B01-01～B01-14 共 39／39 PASS（`dbtest/12-b01-tests.sql`）；階段 B 最終完整回歸基線 126／126 PASS（PostgreSQL 17.12，`dbtest/stage-b/final-rebuild.sh`）。殘留：R-N14（P3，已確認：已刪帳號＋管理員手寫原始列＋新版本回填可使同一帳號分裂為兩個假名，須同一手冊以同一金鑰／版本執行）、R-N3（P3 以下：無橫線 32 位 hex 不被 UUID 守衛攔截）。遠端套用、回填執行、真實金鑰存放、A02 Edge Function 串接待驗證（見 `dbtest/stage-b/b01-results.md` §7、`fix-b01-results.md` §7）。
- 注意：此決策取代夜間推薦方案「保留原始 UUID」（原 S0-L3 推薦方案作廢）。

### S0-L4：Storage 頭像孤兒文件

- 狀態：APPROVED（2026-12-02）。
- 內容：自動清理、失敗重試及管理員備援。
- 要求：帳號刪除流程須處理該帳號擁有的頭像文件；嚴格驗證 Storage bucket、物件路徑及所有權；禁止依照使用者任意提供的路徑執行刪除；清理失敗須記錄可重試狀態；採用有上限的重試機制，避免無限循環；提供管理員人工清理方案；禁止誤刪其他使用者文件。
- 實作狀態：階段 B 已實作（2026-12-02，B02＋B03，migration 0010＋`supabase/functions/delete-account/index.ts`）：頭像清理納入六步刪除流程第 5 步（見 S0-L5）；路徑一律由伺服器端依 `avatars/<user_id>/` 派生，`avatar_paths_for_user`（service_role 專用）列出該使用者頭像，禁止依使用者任意提供路徑刪除；清理失敗改 `avatar_pending_manual`、記錄 `avatar_delete_failed` 稽核列、可上限重試（attempts 上限 2），管理員可經 `mark_avatar_manual_cleaned`（service_role 專用）標記手動完成；孤兒前綴可經 `list_orphan_avatar_prefixes` 列出核對。手冊見 `dbtest/stage-b/b02-results.md` §8.1。本機驗證：B02-13～B02-16（頭像路徑／孤兒清理）PASS；B02 新測試共 21／23 PASS（其餘 2 項為既有跨套件順序問題，見 TEST_PLAN.md）。

### S0-L5：帳號刪除失敗恢復

- 狀態：APPROVED（2026-12-02）。
- 內容：採用冪等、可重試的帳號刪除流程。
- 要求：刪除前驗證使用者身分，必要時重新驗證；建立明確的刪除狀態及階段記錄；刪除期間限制相關帳號的新增及修改操作；處理既有 Session、JWT 及並行請求造成的競態；分別追蹤資料匿名化、Storage 清理及 Auth 帳號刪除狀態；任一階段失敗後可安全恢復，不重複破壞已處理資料；帳號刪除完成後，不保留超出必要範圍的個人資料；不得將資料庫與 Auth API 之間的跨系統操作假設為單一原子交易。
- 實作狀態：階段 B 已實作（2026-12-02，B02＋B03，migration 0010＋`supabase/functions/delete-account/index.ts`，見 S0-L4）：冪等、可重試刪除流程（六步，見 S0-L4；重新驗證門檻為最近 10 分鐘內驗證過）；`account_deletion_jobs` 記錄整體＋4 階段狀態與 attempts（上限 3，頭像上限 2）；刪除進行中守衛覆蓋 13 張表；任一階段失敗後可安全重試，不重複破壞已處理資料；跨系統操作不假設為單一原子交易。本機驗證：B02 新測試 21／23 PASS（B02-08 並行 1 任務；2 項 FAIL 為既有跨套件順序問題，見 TEST_PLAN.md）；`deno check` NOT RUN。遠端驗證須覆蓋 F-12 及 T-S0-02（A02 Edge Function 端到端）。

### S0-L6：安全日誌保留期限

- 狀態：APPROVED（2026-12-02）。
- 內容：一般安全日誌保留 90 天，必要例外另行管理。
- 要求：一般安全日誌預設保留 90 天；涉及安全事件、未結爭議或依法需要保存的資料，可依必要性例外保留；例外記錄須有理由、覆核日期及解除條件；不允許以例外機制無限期保存全部使用者資料；設計自動清理或定期清理機制；清理前提供測試及 dry-run，避免誤刪必要資料；優先使用現有免費基礎設施，不購買額外服務；不將 90 天期限誤用於所有業務資料、備份或依法保存的記錄。
- 適用範圍：90 天僅適用於一般安全日誌；D013 的匿名化歷史保留（保留至相關爭議／稽核需求結束）及備份保留（見 ROLLBACK.md）不受本決策影響。
- 實作狀態：階段 B 已實作（2026-12-02，B04，migration 0011）：新表 `retention_exceptions`（例外須同時有理由 `reason`、`review_due_at` 覆核日期、`release_condition` 解除條件三者，缺一不可；`release_due_at` 選填）＋`retention_cleanup_runs`（清理執行紀錄）；清理函數 `cleanup_audit_logs(dry_run 預設 true, retention_days 預設 90, as_of)`（SECURITY DEFINER，dry-run 不寫入；計數不符即中止／回滾；第 90 天保留、第 91 天刪除）。**協調員定案：覆核日期上限 365 天**——`review_due_at` 不得晚於建立日＋365 天（F-RV-01）。**協調員定案：`created_at` 鎖定**——INSERT 寫入即覆寫為 `now()`，UPDATE 改寫 `created_at` 直接拒絕（F-RV-06）；`updated_at`／`updated_by` 由觸發器維護，例外建立／更新／解除寫入最小內容稽核列（F-RV-02）。本機驗證：B04 新測試 B04-01～B04-29 共 29／29 PASS（`dbtest/14-b04-tests.sql`）＋並行 B04-PAR-01／02 2／2 PASS。殘留：F-RV-04（UTC＋9 以外時區純 HH:MM 快照時間轉換待補）、F-RV-05／F-RV-07（手動核對事項，見 `fix-b04-results.md`）。遠端驗證待套用後（rereview2-b04 遠端項目 a–d）。
- 注意：此決策取代夜間推薦方案「人工每年覆核、不自動刪除」（原 S0-L6 推薦方案作廢）。

## F-04：已發布帖子修改——改後重新審核

- 確認日期：2026-12-02
- 內容：允許作者修改帖子，但修改後必須重新審核。
- 要求：作者可以修改自己發布的帖子；涉及公開內容、交易條件、活動資訊、圖片、地點及聯絡資訊的修改，必須重新進入審核流程；重新審核期間不得向普通使用者展示未審核的新內容；作者不得直接修改審核狀態、審核人員、審核時間等管理欄位；審核狀態轉換必須由伺服器端控制；防止透過直接 API、批次更新或並行請求繞過審核；可提出保留上一個已審核版本的設計，但未經批准不得引入複雜版本管理架構。部署前必須完成相關資料庫安全限制。
- 理由：已發布帖子若可自由改內容，審核形同虛設（見 TEST_PLAN.md T-REV-07）；完全凍結又使錯字修正須管理員介入，改後重審兼顧安全與作者修正需求。
- 生效範圍：V0.2 階段 A（資料庫安全限制）／V0.3 帖子審核流程。
- 狀態：APPROVED（2026-12-02）。
- 實作狀態：階段 A 資料庫安全限制已修復並驗證（2026-12-02：guard_post_status 改動轉 pending；F-21 兩步繞過已封；基線 126／126 PASS，獨立審查通過）。
- 注意：此決策取代夜間審查員 T-REV-07 的「拒絕已發布帖子內容改動」修復 SQL——正確做法是改動後狀態轉為 pending 重新審核，而非拒絕。

## F-08：聯絡方式遮罩架構——Edge Function 控制層

- 確認日期：2026-12-02
- 內容：採用 Edge Function 作為訊息及聯絡方式存取的安全控制層。
- 要求：普通使用者不得透過 Data API 直接取得未遮罩的原始聯絡資訊；收回不必要的 messages 原始資料表直接存取權限；核對 RPC、views、Storage、Realtime 及其他可能暴露原始資料的入口；Edge Function 必須驗證 JWT、對話參與者身分及對話狀態；未滿足雙方同意條件前，僅允許取得符合遮罩規則的內容；contact_revealed_at 必須由受信任的伺服器流程控制；服務端高權限金鑰不得暴露於前端；公開 posts、reviews 等欄位須有伺服器端聯絡方式防洩漏措施；不得僅依賴前端隱藏或 CSS 遮罩。V0.2 部署前先封閉不安全的 API 入口。完整訊息 Edge Function 於 V0.3 開發，不因本次架構決策提前擴大版本範圍。（實施補充，2026-12-02：profiles.bio／nickname 明確列入遮罩範圍——profiles select 政策為 using (true)，屬「等欄位」開放範圍；寫入遮罩觸發器 trg_profiles_mask_contact 已於階段 A 實作並驗證，見 TEST_PLAN.md T-REV-11 F-23，供用戶最終確認。）
- 實施補充（F-23，使用者 2026-12-02 19:04 正式批准，附五項補充要求，見 `dbtest/stage-b/f23-b06-results.md` §7、`fix-f23-results.md` §7）：(1) 避免誤判普通數字／生日／藝人名稱／多語言暱稱／粉絲用語——誤判面已驗證夠窄（F23-01～36 案例），但審查 D1（P1）抓出漏判：無空格國碼前綴 `+86`／`0086`／`+886`／`00886` 手機未遮罩，已於第三波修復 0008（模式現接受該等前綴，含去零台灣號；裸號 `912345678`／`8613812345678` 設計上不遮罩）；(2) 誤判測試案例已建——`dbtest/11-f23-tests.sql` F23-01～36＋LIM-01／02＋B06-01～05，43／43 PASS；(3) 後續前端提供遮罩提示——待辦（見 TODO_LIST.md），本輪無前端程式碼；(4) profiles SELECT／授權已核查——select 政策 `using (true)`、9 個公開欄、profiles 無 email 欄、`auth.users` 對 anon／authenticated 零授權、0 個 public views、匿名僅見遮罩後值；(5) 本條即 DECISIONS.md 批准標記。**D2 使用者須知**：8 位 5／6／9 開頭數字（如訂單號 `91234567`、會員號 `61234567`）會被當作香港電話遮罩，使用者須被告知；迴避方式：以空格／橫線分段或改放非公開私訊。已知限制：F23-LIM-01（帶空格手機 `138 1234 5678` 不遮罩，best-effort）、F23-LIM-02／02X（相鄰兩支電話第二支不遮罩，Postgres 正則無 lookahead）。
- 理由：migration 層沒有遮罩機制，任何會寫 API 的使用者可用 publishable key 直接查原始欄位取得未打碼聯絡方式，前端遮罩形同虛設（見 TEST_PLAN.md T-REV-11）；D005 的後半句須由伺服器控制層實現。
- 生效範圍：V0.2 階段 A（封閉 API 入口）／V0.3（完整訊息 Edge Function）。
- 狀態：APPROVED（2026-12-02）。
- 實作狀態：階段 A 封閉 API 入口已修復並驗證（2026-12-02：messages SELECT 已收回、寫入遮罩覆蓋 posts／reviews／profiles；基線 126／126 PASS，獨立審查通過）；完整 Edge Function 屬 V0.3，未實作。

## F-09：評價須完成交易——conversations.was_accepted

- 確認日期：2026-12-02
- 內容：只有「已接受」的對話完成後才可寫評價；未接受（pending／declined）的對話寫評價須被拒。
- 要求：`conversations` 新增 `was_accepted` 欄位，由觸發器在合法 pending→accepted 轉換時才設為 true，不得由使用者直接寫入；reviews INSERT 政策要求對話 `was_accepted` 為 true；測試須覆蓋未接受對話寫評價被拒（R-52 改為否定測試）及接受→關閉後寫評價成功（R-82／R-102 測試內新建對話）。
- 理由：舊政策只要求對話 closed，declined→closed 的對話也可寫評價，評價可信度形同虛設（見 TEST_PLAN.md T-REV-12）。
- 生效範圍：V0.2 階段 B（B07，就地修 0003／0004）。
- 狀態：APPROVED（2026-12-02，階段 B 已實作）。
- 實作狀態：階段 B 已實作（2026-12-02，B07）：`was_accepted`＋觸發器已入 0003，reviews INSERT 政策已入 0004（現為「reviews 只能評價自己已完成的對話」）。本機驗證：R-52／R-82／R-102 更新後全數 PASS（最終完整回歸基線 126／126）；B07 新測試 28／28 PASS（`dbtest/16-b07-tests.sql`）。**待產品確認**：替代方案——在 V0.4 前暫時收回 authenticated 的 reviews INSERT 權限，擇一執行（見 TODO_LIST.md）。

## F-10：頭像路徑守衛——guard_avatar_path

- 確認日期：2026-12-02
- 內容：profiles.avatar_url 只准寫入本人頭像路徑 `avatars/<uid>/`，拒絕他人路徑、外部 URL、空檔名、`..` 路徑穿越、超長路徑及未登入寫入。
- 要求：`guard_avatar_path()`＋觸發器驗證路徑前綴與檔名；路徑逾 1024 字元拒絕；`auth.uid()` 為 NULL 時拒絕；service_role 豁免（以 `session_user` 判斷）。
- 理由：舊版無路徑驗證，使用者可把頭像指向他人檔案或外部 URL（見 TEST_PLAN.md T-REV-13）。
- 生效範圍：V0.2 階段 B（B07，就地修 0001）。
- 狀態：APPROVED（2026-12-02，階段 B 已實作）。
- 實作狀態：階段 B 已實作（2026-12-02，B07，0001）：`guard_avatar_path()`＋`trg_profiles_guard_avatar_path`。本機驗證：B07 新測試 28／28 PASS。

## F-14：每日建立上限——防刷量守衛

- 確認日期：2026-12-02
- 內容：同一作者／舉報人／發起人每日建立上限——帖子 35 條、舉報 10 條、對話 15 條；以 advisory lock＋計數防並行繞過。
- 要求：上限以實測最大值 ×1.5、四捨五入至 5 的倍數訂定（實測最大值：帖子 22、舉報 4、對話 10，審查員獨立確認）；「每日」以資料庫時區日（UTC，非 KST）計，為已知限制；每對（發起人，擁有者）每日 1 條對話未實作。
- 理由：舊版無每日上限，單一帳號可無限刷帖子／舉報／對話（見 TEST_PLAN.md T-REV-16）。
- 生效範圍：V0.2 階段 B（B07，就地修 0001／0003／0004）。
- 狀態：APPROVED（2026-12-02，階段 B 已實作；**最終上限數字待產品確認**）。
- 實作狀態：階段 B 已實作（2026-12-02，B07）：`guard_post_daily_limit`／`guard_report_daily_limit`／`guard_conversation_daily_limit`＋觸發器。本機驗證：B07 新測試 28／28 PASS（含 B07-PAR-01 並行，第二工作階段被拒）。**待產品確認**：最終上限數字 35／10／15（本輪 b07-impl-results §8.1 舊數字 25／10／10 已由 fix-b07 取代）；真實環境並行抽查待遠端驗證。

## F-18：管理員角色——is_admin()

- 確認日期：2026-12-02
- 內容：`is_admin()` 供管理員專用政策使用；管理員身分由專案擁有者在 Dashboard 或 Admin API 設定 `app_metadata.is_admin=true`。
- 要求：`is_admin()` 設 `search_path = public`；管理員設定為手動流程（見 ARCHITECTURE.md）；管理員人選／多人管理員／新增管理員審批流程待使用者決定。
- 理由：舊版 `is_admin()` 無 search_path 設定，存在搜尋路徑劫持風險，且管理員設定方式未文件化（見 TEST_PLAN.md T-REV-19(c)）。
- 生效範圍：V0.2 階段 B（B07，就地修 0001）。
- 狀態：APPROVED（2026-12-02，階段 B 已實作；**管理員人選待使用者決定**）。
- 實作狀態：階段 B 已實作（2026-12-02，B07，0001）：`is_admin()`＋`search_path = public`。本機驗證：B07 新測試 28／28 PASS。遠端驗證：管理員流程端到端待套用後執行（見 REMOTE_APPLY.md）。

## F-17：收藏活動快照

- 確認日期：2026-12-02
- 內容：保留收藏當時的必要活動資訊。
- 要求：活動下架、更新或來源失效後，使用者仍可查看收藏時的必要資訊；快照至少涵蓋活動識別碼、活動名稱、藝人、時間、場館及來源資訊中實際可取得的必要欄位；記錄快照建立時間；區分收藏時的歷史資訊與最新活動狀態；活動取消或時間變更時，不得將舊快照誤顯示為有效最新資訊；收藏及快照預設僅擁有者可讀取；禁止無限制複製第三方完整內容或不必要個人資料；設計與現有 events.json、收藏功能及雲端同步相容的資料結構。
- 理由：D008 要求收藏保存快照，但 0002 的 user_favorites 只存 (user_id, event_id)，無快照欄位，決策未落實（見 TEST_PLAN.md T-REV-19(a)）。
- 生效範圍：V0.2 階段 B（A03 收藏功能）。
- 狀態：APPROVED（2026-12-02）。
- 實作狀態：階段 B 已實作（2026-12-02，B05，migration 0012）：`user_favorites` 加 11 個 `snapshot_*` 欄位（僅 `snapshot_taken_at`、`snapshot_status` NOT NULL；狀態 `active`／`cancelled`／`changed`／`removed`）；不變性守衛——使用者：全部快照欄位拒絕寫入；service_role：狀態恆可寫，9 個內容欄位僅 NULL 時可填（逐欄）；INSERT 正規化；`backfill_favorite_snapshots(jsonb)`（service_role 專用）；純 HH:MM 時間以 Asia/Seoul（KST）轉換，否則為 NULL、原文存 `snapshot_date_text`。**協調員定案：`snapshot_taken_at` 例外**——service_role 可寫入 `snapshot_taken_at`（回填須將其改寫為 `created_at`；RV-02 與 RV-03 無狀態列級守衛無法同時滿足，見 `fix-b05-results.md` §7）。無「快照已封存」標記（範圍外）。本機驗證：B05 新測試 B05-01～B05-19 共 19／19 PASS（`dbtest/15-b05-tests.sql`）＋B05-S0 手動核對（等效覆蓋現由 06 套件 9／9 提供）；遠端套用後須手動觸發一次回填（見 REMOTE_APPLY.md）。殘留：F-RV-04（UTC＋9 以外時區純 HH:MM 轉換待補）。
- 顯示規則（見 ARCHITECTURE.md）：活動取消或時間變更時，舊快照不得誤顯示為有效最新資訊。

## F-19：受邀內測制度——獨立 invites 資料表

- 確認日期：2026-12-02
- 內容：採用獨立 invites 資料表支援受邀內測。
- 要求：支援邀請建立、有效期限、使用狀態及撤銷；邀請碼須具有足夠隨機性，不得以容易枚舉的短碼作為唯一安全憑證；避免明文保存可直接使用的邀請憑證；防止邀請碼重複使用及並行兌換競態；邀請驗證由伺服器端執行；普通使用者不得列舉其他人的邀請記錄；區分一般活動瀏覽、帳號註冊及受邀社群功能的存取權限。
- 理由：D006 受邀內測在 0001–0008 沒有任何 schema 支援（見 TEST_PLAN.md T-REV-19(b)）；本輪只記錄正式架構決策及驗收要求，獨立 invites 表及完整邀請流程安排於 V0.3，不提前實作。
- 生效範圍：V0.3。
- 狀態：APPROVED（2026-12-02）。
- 實作狀態：V0.3，未實作。階段 B 已確認不提前實作（見 `dbtest/stage-b/b07-triage.md`：F-19 維持 V0.3）。


## HQ-PM 決策 D05 至 D10（2026-12-04，APPROVED）

來源：https://chatgpt.com/space/page_3dd58f353bb481918ddbddee28e85e6c

以下 HQ-PM-D05 至 HQ-PM-D10 對應 PM 對話中的 D05 至 D10，與歷史 D005 至 D010 為不同編號，不覆蓋既有政策。

- HQ-PM-D05：Artist UUID 為永久關聯鍵，保留既有七個 UUID；slug、外部 ID、別名為映射。
- HQ-PM-D06：獨立永久 Event UUID，保留來源映射及歷史身份；具體 Event/Context 契約須經 PM 聯合審批後實作。
- HQ-PM-D07：先核實 Berriz 條款，再決定是否停用；不得自行修改正式採集。
- HQ-PM-D08：Muse SEC-09 允許隔離環境修復及測試，限已批准任務；原工程基線 0b92fa7a。
- HQ-PM-D09：InstaBox RES-007 允許研究分支原型及測試；原工程基線 c39e861b。
- HQ-PM-D10：IVE、aespa 及一組對照藝人；對照組由 InstaBox 提案並說明理由。

前置關卡：核對上輪 manifest、SHA、原始報告及測試證據；Muse R02 尚待 PM 獨立讀取。F-14 結構化欄位或前綴選擇（HQ-PM-D11）尚未批准。保留 migration 0001–0013 歷史。禁止合併 main、部署、遠端遷移、付費、正式採集變更及擴大範圍。本次僅同步決策文件，不構成工程驗收或新增授權。


## HQ-PM 決策 D12 至 D18（2026-12-04，APPROVED）

- HQ-PM-D12：Berriz 維持現狀，繼續合規研究；正式採集變更須另行明確批准，不得擴大採集或繞過存取限制。
- HQ-PM-D13：正式確認 TWICE 為第三組對照藝人，範圍 IVE、aespa、TWICE。
- HQ-PM-D14：開放 Layer 2／3 合規身份驗證，僅允許合法授權的來源及存取方式；未知 ID 不得猜測。
- HQ-PM-D15：研究 Event＋Session UUID 分層，僅隔離原型，正式契約待審批。
- HQ-PM-D16：建立新版測試夾具，保留舊版及規則映射。
- HQ-PM-D17：完善 UI V2 資料契約草案，暫不正式接入。
- HQ-PM-D18：允許 RES-008 研究分支原型及測試。

HQ-PM-D11 繼續凍結，F-14 正式身份契約不得實作。RES-008 工程基線：25ae56c070fbee97f96b68bcc97028e97b0fe6db。先核對 RES-007 manifest、SHA、Diff、報告及測試證據。禁止合併 main、部署、遠端遷移、付費、正式採集變更、繞過存取限制及擴大範圍。遇基線不符、授權缺失、來源拒絕、身份衝突或資料污染，停止相關操作並回報。


## HQ-PM-D19 至 D21（2026-12-04，APPROVED）

- D19：Muse 恢復 SEC-09 原有兩批 182＋8 檔推送；先核對原 manifest、遠端 HEAD 與凍結 migration 0001–0013。僅允許決策同步及原交付所需文件更新，不新增功能；衝突或授權失敗即停止。
- D20：聯合安全唯讀核查 migration 0014、F-14、declined 唯一索引、未批准參數、canonical 合併及稽核殘留；不得修碼或套用 migration。交付證據、風險及待批准事項。
- D21：InstaBox 暫停新開發，保留 RES-008；僅允許 D20 唯讀協查。
- D11 繼續凍結；D12 不變。禁止合併 main、部署、遠端 migration、正式採集變更、付費及擴大範圍。Supabase 部署未批准。


## HQ-PM-D22 至 D25（2026-12-04，APPROVED）

來源：https://chatgpt.com/space/page_3dd58f353bb481918ddbddee28e85e6c
驗收證據：https://chatgpt.com/space/page_644ff391a6688191bf41bf573bd337d2

- HQ-PM-D22：允許 declined 後跨 UTC 日再次申請，保留既有每日限制；不得繞過封鎖、權限或其他已批准限制。
- HQ-PM-D23：部署前修復 canonical 並行 relink 重複建立稽核缺陷。
- HQ-PM-D24：修正 R-35 測試隔離，重新驗證權限，保留歷史 FAIL。
- HQ-PM-D25：Muse SEC-10 僅允許隔離環境最小修復及回歸測試，工程基線 cc21c07985689aecbcec802cfa9cd02019a3c662；保留 migration 0001–0014，必要 schema 修復追加 migration。不得藉此批准其他參數或身份契約。

D11 及其他未批准參數繼續凍結，D12、D21 維持。禁止合併 main、部署、遠端 migration、付費、正式採集變更及擴大範圍。Supabase 部署仍未批准。遇基線不符、政策衝突、未解釋測試失敗或授權問題停止並回報。


## HQ-PM-D26 至 D31（2026-12-04，APPROVED）

來源：https://chatgpt.com/space/page_3dd58f353bb481918ddbddee28e85e6c
Berriz R02：https://chatgpt.com/space/page_b59bfa0e379c8191a5c6029e0d3b090b

- HQ-PM-D26：Berriz 維持現況；未取得授權，合規風險仍未解除，不得擴大採集、繞過拒絕或新增端點。
- HQ-PM-D27：批准起草書面授權申請信，創始人確認內容並批准寄出前不得聯繫。
- HQ-PM-D28：先唯讀溯源、保留原始備份，不批量刪除，公開內容處置另審。
- HQ-PM-D29：補正研究文件，唯讀核查 Actions 歷史日誌，不發新探測。
- HQ-PM-D30：替代來源暫不立項，D21 維持；僅允許本次明確批准的 Berriz 文件及唯讀核查事項。
- HQ-PM-D31：SEC-10 保持 D22–D25 原範圍；Berriz 獨立任務，正式採集變更須經獨立方案審核及明確批准。

D11 及其他未批准參數凍結，D12 維持。禁止合併 main、部署、遠端 migration、付費、未批准正式採集變更及擴大範圍。Supabase 部署仍未批准。


## HQ-PM-D32 至 D37 及 D11 方向確認（2026-12-04，APPROVED）

- HQ-PM-D32（D-PEND-01）：standalone 每對使用者每日上限 K=2，保留其他既有權限及限額。
- HQ-PM-D33（D-PEND-02）：活動重新關聯後合併計算當日已使用額度，不重新發放。
- HQ-PM-D34（D-PEND-03）：保留 event_context_aliases 過渡別名表。
- HQ-PM-D35（D-PEND-04）：保留現有新增錯誤代碼，UI 友善文案另定。
- HQ-PM-D36（D-PEND-14／A5 D-1、D-4）：維持 UTC 日，UI 顯示本地重置時間。
- HQ-PM-D37（D-PEND-18）：保留現有受控初次活動連結方式。
- HQ-PM-D11：V0.2 採 A 過渡，保留現有 evt:／standalone:；V0.3 以 C 結構化欄位為方向，正式契約另審。此前 D11 凍結記錄由本方向決策補充；具體結構、遷移、Registry 實作仍未批准。

來源：https://chatgpt.com/space/page_3dd58f353bb481918ddbddee28e85e6c
本次僅同步政策，不擴大執行中的 SEC-10 或 Berriz 專項。其他未批准參數繼續凍結。禁止合併 main、部署、遠端 migration、付費及未批准採集變更。Supabase 部署仍未批准。


## HQ-PM-D38 至 D45（2026-12-04，APPROVED）

- HQ-PM-D38（D-PEND-05）：舊版收藏回填函數保留相容性、標記棄用，新流程使用 v2。
- HQ-PM-D39（D-PEND-06）：24:00 接受為翌日 00:00，保留原始文字。
- HQ-PM-D40（D-PEND-07）：保留完整區間，不擅自填入單一精確時間。
- HQ-PM-D41（D-PEND-08）：歧義時區縮寫無充分證據時標記待核實。
- HQ-PM-D42（D-PEND-09）：依核實的來源標示或場館時區，未知則留空。
- HQ-PM-D43（D-PEND-10）：允許保留未知時區，明確標記資料來源，維持既有伺服器驗證及權限規則。
- HQ-PM-D44（D-PEND-13）：V0.2 僅標示歷史時間問題，暫不修改歷史數值。
- HQ-PM-D45（D-PEND-15）：UI 文案：時間曾按韓國時區推算，尚未核實。

來源：https://chatgpt.com/space/page_3dd58f353bb481918ddbddee28e85e6c
僅同步政策，不擴大執行中的 SEC-10 或 Berriz 專項；其他未批准參數及 D11 正式契約實作仍凍結。禁止合併 main、部署、遠端 migration、付費及未批准採集變更。Supabase 部署仍未批准。


## HQ-PM-D46 至 D49（2026-12-04，APPROVED）

- HQ-PM-D46（D-PEND-11）：暫緩第二階段權限硬化；部署前核查現有10處權限判斷，缺陷另審，不授權本輪修碼。
- HQ-PM-D47（D-PEND-12）：保留 conversations.created_by_role，由可信任伺服器端判定並防止偽造。
- HQ-PM-D48（D-PEND-16）：跨系統對帳列為 V0.3 必要驗收項，目前不立項。
- HQ-PM-D49（D-PEND-17）：過渡活動身份文件暫不立項，併入 V0.3 身份契約審核。

來源：https://chatgpt.com/space/page_3dd58f353bb481918ddbddee28e85e6c
僅同步政策，不擴大 SEC-10 或 Berriz 專項；D11 正式契約實作及其他未批准事項仍凍結。禁止合併 main、部署、遠端 migration、付費及未批准採集變更。Supabase 部署仍未批准。


## HQ-PM-D50 至 D55（2026-12-04，APPROVED）

- HQ-PM-D50：方案 B，0001–0012 基礎設施與 0013 起至最終安全修復分兩批；最終清單、依賴、批次操作及回滾須驗證，中間階段不開放使用者。
- HQ-PM-D51：僅規劃 chasing-dev，正式營運環境另審。
- HQ-PM-D52：固定 SHA、可恢復備份、Dry-run、預檢及獨立批准為遠端套用前置關卡。
- HQ-PM-D53：遠端驗收按依賴階段執行，安全阻斷項未通過禁止內測。
- HQ-PM-D54：待 SEC-10 完整獨立驗收後統一批准正式 migration 版本。
- HQ-PM-D55：保留已核實的順序依賴記錄，暫不另立硬化任務；新增或未解釋 FAIL 不得視為已接受。

來源：https://chatgpt.com/space/page_3dd58f353bb481918ddbddee28e85e6c
僅批准部署策略及驗收規則，不授權實際遠端部署或 migration，不擴大 SEC-10 或 Berriz 專項。禁止合併 main、付費及未批准採集變更。


## HQ-PM-D56 至 D61（2026-12-04，APPROVED）

- HQ-PM-D56：UI V2 設計與後端並行，正式整合另審。
- HQ-PM-D57：保留獨立 UI 設計對話，由 PM 統籌。
- HQ-PM-D58：延續 FANZINE、MULTITRACK、STAGE、LIVE 四項初步確認方向，具體介面逐項審核；品牌色 #567ACE 保留。
- HQ-PM-D59：使用示意資料及已核實資料契約，未批准契約不得正式接入。
- HQ-PM-D60：先完成設計系統及核心交互原型，再另行批准 Coding。
- HQ-PM-D61：暫不建立 UI V2 開發分支，設計驗收後另行批准。

來源：https://chatgpt.com/space/page_3dd58f353bb481918ddbddee28e85e6c
僅同步政策，不擴大 SEC-10 或 Berriz 專項，不授權正式 UI Coding、合併 main、部署、遠端 migration、付費或未批准採集變更。正式部署仍未批准。


## HQ-PM-D62 至 D68（2026-12-04，APPROVED）

- HQ-PM-D62：正式支援繁體中文 zh-Hant、簡體中文 zh-Hans、英文 en、韓文 ko。
- HQ-PM-D63：首次進入預設繁體中文。
- HQ-PM-D64：未登入保存於本機，登入後支援帳號語言偏好同步。
- HQ-PM-D65：統一 i18n 語言資源，禁止散落硬編碼介面文字。
- HQ-PM-D66：官方公告保留原文及來源，支援標記譯文，自動翻譯服務另審。
- HQ-PM-D67：V0.2 粉絲投稿及交流保留原文，自動翻譯延後審議。
- HQ-PM-D68：納入 UI V2 設計及後續工程驗收，不擴大 SEC-10。

語言與時區獨立；四語排版、缺字、翻譯完整性及切換狀態列入設計驗收。僅政策同步，不擴大 SEC-10 或 Berriz 專項，不授權正式 Coding、付費、部署、遠端 migration 或 main 合併。來源：https://chatgpt.com/space/page_3dd58f353bb481918ddbddee28e85e6c


## HQ-PM-D69 至 D76（2026-12-04，APPROVED）

- HQ-PM-D69：依 D22 更新 R-47、G-05 及四項連帶測試語義，保留同日限制、安全斷言及歷史失敗證據，重新完整回歸，不以新增豁免掩蓋失敗。
- HQ-PM-D70：批准 SEC-10 原範圍修復、回歸、獨立審查、證據清單及開發分支交付，PM 獨立驗收仍必要。
- HQ-PM-D71：修訂 Berriz 授權信產品定位、實際請求頻率、來源署名、未文件化端點及商業承諾，禁止寄出或聯繫。
- HQ-PM-D72：批准認證唯讀核查 Actions 歷史日誌，不觸發新運行。
- HQ-PM-D73：獨立立項研究免費採集可靠性改善方案，暫不修改正式程式。
- HQ-PM-D74：保留資料及原始備份，唯讀核實替代來源，不批量刪除或新增 Berriz 探測。
- HQ-PM-D75：批准研究分支文件補正及交付，保留歷史及溯源證據。
- HQ-PM-D76：批准採集來源資料契約及監測方案設計，Coding 另審。

禁止合併 main、遠端部署、遠端 migration、付費、未批准正式採集變更及寄出授權信。D11 正式契約仍凍結。來源：https://chatgpt.com/space/page_3dd58f353bb481918ddbddee28e85e6c


## HQ-PM-D77 至 D83（2026-12-04，APPROVED）

- HQ-PM-D77：InstaBox 保留研究及合規職責，資料工程移交 Codex。
- HQ-PM-D78：R02 有條件接受，凍結交接基線 f72dc5841e92e2eb52d24a33d41355ce95b138f5。
- HQ-PM-D79：Codex 在已授權環境認證唯讀核查 Actions 歷史日誌，不觸發運行。
- HQ-PM-D80：授權信暫緩寄出，待事實核實後修訂。
- HQ-PM-D81：維持 D26，不擴大 Berriz 實際存取量。
- HQ-PM-D82：Codex 首輪唯讀工程審查及設計補正，Coding 另審。
- HQ-PM-D83：建立獨立資料工程工作台及持久化交接規則。

Muse SEC-10 不受影響。禁止合併 main、部署、遠端 migration、付費、正式採集變更及聯繫 Berriz；D11 正式契約凍結。來源：https://chatgpt.com/space/page_3dd58f353bb481918ddbddee28e85e6c


## HQ-PM-D84 至 D103（2026-12-05，APPROVED）

- HQ-PM-D84：批准 Codex 專用 Worktree /Users/kamenlai/Desktop/chasing-app-data-sources，原基線 d36d0d1441baf99aa53b544a4b5446e718a5d960；先核對遠端與工作區，基線異常停止。
- HQ-PM-D85：DATA-01 唯讀歷史採集核查及工程方案設計，證據基線 f72dc5841e92e2eb52d24a33d41355ce95b138f5；不 Coding、不觸發 Actions 或新探測。
- HQ-PM-D86：有條件接受 DATA-01，保留獨立核查缺口。
- HQ-PM-D87：維持 D26，設計來源級硬性請求限制；正式限額另審。
- HQ-PM-D88：批准 DATA-02 隔離 Coding 及離線測試。
- HQ-PM-D89：獨立告警方案設計，不配置服務。
- HQ-PM-D90：修訂 Berriz 授權信，不寄送。
- HQ-PM-D91：設計14日監控驗收，不啟動觀察。
- HQ-PM-D92：有條件接受 DATA-02，保留 PM 獨立重跑要求。
- HQ-PM-D93：批准原始14檔按 manifest 固定交付研究分支，歷史基線 d36d0d1441baf99aa53b544a4b5446e718a5d960。
- HQ-PM-D94：Berriz 平台總額度及403/429聯合停止；正式數值另審。
- HQ-PM-D95：保留歷史與狀態標記方向，公開展示另審。
- HQ-PM-D96：批准 C01–C05 隔離補正與離線測試；未批准語義停止。
- HQ-PM-D97：批准 DATA-03 adapter、Git publisher、回滾與監控方案設計。
- HQ-PM-D98：有條件接受 R01，保留 C07 及 PM 獨立重跑要求。
- HQ-PM-D99：批准原始12檔按 manifest 固定交付研究分支，歷史基線 97d68881ceaa7b59cdb868940f3ab773c7b6ddc9。
- HQ-PM-D100：批准 C07 未知請求結果持續封鎖的隔離補正。
- HQ-PM-D101：批准七來源 adapter、單一 Git publisher 合成 fixture、本機 bare remote 隔離 Coding 及測試。
- HQ-PM-D102：同 slot 人工更正須明確批准；保留歷史與撤回／取消標記，公開展示另審。
- HQ-PM-D103：單一發布者、免費優先；共享 ledger、正式限額、告警及14日 T0 另審。

以上為歷史批准補登，保留當時基線及限制，不重啟已完成任務。來源：https://chatgpt.com/space/page_3dd58f353bb481918ddbddee28e85e6c

## HQ-PM-D104 至 D112｜Foundation Sprint 01（2026-12-06，APPROVED）

- HQ-PM-D104：接受 DATA-03 隔離驗收，PM 已獨立實測135/135 PASS；正式接入仍 NO-GO。
- HQ-PM-D105：批准已核驗最終16檔按固定 manifest 交付 research/data-sources；不得混入後續實作，不接入正式採集。
- HQ-PM-D106：關閉 C07、C08、C09 隔離缺陷，保留原始 FAIL 與修復證據。
- HQ-PM-D107：歷史資料匯入、備份及回滾，僅離線實作與測試。
- HQ-PM-D108：持久化儲存及可信時鐘，僅技術評估。
- HQ-PM-D109：告警及14日可靠性觀察，僅方案設計，不啟動監控。
- HQ-PM-D110：解除 Muse 待命，更新部署／回滾文件及預檢計畫；不執行遠端 migration。
- HQ-PM-D111：修復 R-TEE-03、測試隔離及反序缺失斷言；不修改業務規則，不改寫既有 migration，不刪減斷言或歷史失敗證據。
- HQ-PM-D112：獨立 QA 核查新交付、重跑及故障注入測試。

工程基線 Muse 2f65b824a62c47aa6f6450710607ced2b4b97d35；Codex 40d0be51fd7bd6c33971a694a2962c0207c0472d。本次決策同步僅 DECISIONS.md；以同步後 HEAD 為交付基線，核對相對工程基線僅決策文件變更。D50 分批策略為 0001–0012、0013–0015；D54 正式 migration 版本批准及遠端套用仍另審。部署文件須統一15檔，未確認遠端寫入語義不得執行 dry-run。Codex 先完成 D105 固定16檔交付，後續新實作推送另批；Muse 新修復推送另批。QA 待候選證據後獨立驗收；保持原有安全限制：禁止修改或合併 main、force push、正式部署、遠端 migration、付費、真實來源請求／正式採集變更、觸發 Actions、寄信及擴大範圍。D11 正式契約凍結，D26 不擴大 Berriz 存取。來源：https://chatgpt.com/space/page_3dd58f353bb481918ddbddee28e85e6c
