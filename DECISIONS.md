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
- 評估補充（2026-12-03，V02-SEC-07）：**開始評估 Resend 接入已批准；不批准購買、配置或正式啟用**。唯讀評估完成（見 V02-SEC-07-IMPACT.md §7）：SMTP `smtp.resend.com`、埠 465／587、Username `resend`、Password ＝ API key；Supabase 內建 2 封／小時、Custom SMTP 起始 30 封／小時、每用戶 60 秒冷卻；**最大阻斷為 CHASING 目前沒有自有寄件網域**（未驗證網域只能寄給 Resend 帳號本人，階段一測試須用 `onboarding@resend.dev` 只寄本人）；金鑰應使用「Sending access」並限定單一網域；未確認事項 14 項（U-01～U-14）。T-V02-13 維持 BLOCKED，真實郵件驗證待使用者操作；Supabase SMTP 設定本輪不得改。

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
- 實施補充（F-23，使用者 2026-12-02 19:04 正式批准，附五項補充要求，見 `dbtest/stage-b/f23-b06-results.md` §7、`fix-f23-results.md` §7）：(1) 避免誤判普通數字／生日／藝人名稱／多語言暱稱／粉絲用語——誤判面已驗證夠窄（F23-01～36 案例），但審查 D1（P1）抓出漏判：無空格國碼前綴 `+86`／`0086`／`+886`／`00886` 手機未遮罩，已於第三波修復 0008（模式現接受該等前綴，含去零台灣號；裸號 `912345678`／`8613812345678` 設計上不遮罩）；(2) 誤判測試案例已建——`dbtest/11-f23-tests.sql` F23-01～36＋LIM-01／02＋B06-01～05，43／43 PASS；(3) 後續前端提供遮罩提示——**已排 Stage C（2026-12-03，V02-SEC-07 批准）**，任務 C-F23-01～04（遮罩提示、誤判說明、使用者修正／申訴、多語言體驗）見 V02-SEC-07-IMPACT.md §6.2，本輪無前端程式碼；(4) profiles SELECT／授權已核查——select 政策 `using (true)`、9 個公開欄、profiles 無 email 欄、`auth.users` 對 anon／authenticated 零授權、0 個 public views、匿名僅見遮罩後值；(5) 本條即 DECISIONS.md 批准標記。**D2 使用者須知**：8 位 5／6／9 開頭數字（如訂單號 `91234567`、會員號 `61234567`）會被當作香港電話遮罩，使用者須被告知；迴避方式：以空格／橫線分段或改放非公開私訊。已知限制：F23-LIM-01（帶空格手機 `138 1234 5678` 不遮罩，best-effort）、F23-LIM-02／02X（相鄰兩支電話第二支不遮罩，Postgres 正則無 lookahead）。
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
- 實作狀態：階段 B 已實作（2026-12-02，B07）：`was_accepted`＋觸發器已入 0003，reviews INSERT 政策已入 0004（現為「reviews 只能評價自己已完成的對話」）。本機驗證：R-52／R-82／R-102 更新後全數 PASS（最終完整回歸基線 126／126）；B07 新測試 28／28 PASS（`dbtest/16-b07-tests.sql`）。**已確認（2026-12-03，V02-SEC-07）**：替代方案已選定——**V0.4 前暫收回 authenticated 的 reviews INSERT 權限**（擇一執行，另一選項「維持 was_accepted 政策」不再並列）。推薦方案 A（見 V02-SEC-07-IMPACT.md §5）：新 migration 0013 `REVOKE INSERT ON public.reviews FROM authenticated`，RLS 政策保留為第二層，不動表結構、不刪歷史評價。本地測試陷阱：`tester` 角色有獨立 CRUD 授權，REVOKE 對它無效，實作時須同步在 `dbtest/00b-grants.sql` 鏡像收回＋新增真實 `authenticated` 角色探針測試，否則本地回歸為假綠燈。**已實作（2026-12-03，V02-SEC-08）**：migration 0013 僅一句 `revoke insert on public.reviews from authenticated;`（L255），不動 RLS 政策、不刪歷史評價、不動 SELECT 授權；`dbtest/00b-grants.sql` 已鏡像收回 tester 的 reviews INSERT；新增授權層探針 G-17～G-20＋F09-PAUSE-02（見 TEST_PLAN.md V02-SEC-08 章節）；17 項 reviews 相關測試全數 PASS（4 項轉暫停期否定測試、4 項維持否定方向拒絕層改為權限層、3 項分流至 service_role 對照 R-51-SR／R-82-SR／R-83-SR、其餘保留），原「合法評價可寫入」預期移交 V0.4 驗收（見 `sec08/02-f09-revoke-plan.md` §7.6）；完整回歸 333／333 PASS。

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
- 要求：上限以實測最大值 ×1.5、四捨五入至 5 的倍數訂定（實測最大值：帖子 22、舉報 4、對話 10，審查員獨立確認）；「每日」以資料庫時區日（UTC，非 KST）計，為已知限制；每對（發起人，擁有者）每日 1 條對話見 F-14-PAIR（另立決策條目，2026-12-03）。
- 理由：舊版無每日上限，單一帳號可無限刷帖子／舉報／對話（見 TEST_PLAN.md T-REV-16）。
- 生效範圍：V0.2 階段 B（B07，就地修 0001／0003／0004）。
- 狀態：APPROVED（2026-12-02，階段 B 已實作；**最終上限數字已確認（2026-12-03，V02-SEC-07）**：每帳號每日發帖 35 條、舉報 10 條、發起對話 15 條，以 UTC 日計算，與現有實作完全一致，無需修改）。
- 實作狀態：階段 B 已實作（2026-12-02，B07）：`guard_post_daily_limit`／`guard_report_daily_limit`／`guard_conversation_daily_limit`＋觸發器。本機驗證：B07 新測試 28／28 PASS（含 B07-PAR-01 並行，第二工作階段被拒）。V02-SEC-07 核對（P01，2026-12-03）：35／10／15 三項數字、計數主體、計數範圍、UTC 日邊界皆與實作一致；並行防護（建議鎖＋計數）帖子有實測證據，舉報／對話並行未直接測試；刪除後重建與直接 API 呼叫皆擋得住；多帳號倍增額度為已知緩解邊界（V0.3 再處理）。**舉報申訴渠道**：舉報 10／日為硬拒絕，schema 內無申訴／緊急求助通道；建議首選方案 S-0 管理員代提交（零程式修改，見 V02-SEC-07-IMPACT.md §3），是否採納及是否寫入產品說明待用戶定案。真實環境並行抽查待遠端驗證。

## F-14-PAIR：每對使用者每日發起對話上限 1 條

- 確認日期：2026-12-03（V02-SEC-07）
- 內容：每對使用者（無向對）每日發起對話上限 1 條。
- 要求：計數及例外規則待評估（見 V02-SEC-07-IMPACT.md §4）：建議雙向共用（A→B 與 B→A 共用同一限額）、四種狀態（pending／accepted／declined／closed）一律計數、被拒重試不消耗、取消不退回、首版除 service_role 外無例外、沿用 UTC 日；實作載體建議為追蹤 migration 新檔（0013），不就地改 0003。
- 理由：F-14 原始動機是「向同一受害者跨多個帖子各開一條對話、各發 10 條訊息」的騷擾向量；無 pair 限額時，攻擊者可在 15 條上限內向同一受害者開 15 條對話，每條被接受後各發 10 條＝150 條／日；有 pair 限額後，同一受害者每日至多 1 條對話＝10 條／日。
- 生效範圍：V0.2（追蹤 migration 0013，待實作）。
- 狀態：APPROVED（2026-12-03，**上限數字及情境化計數規則已批准並已實作，見下**）。
- 實作狀態：**已實作（2026-12-03，V02-SEC-08）**：migration 0013 情境化守衛（見 `sec08/01-context-model.md` §5）：情境＝（無向對，情境鍵），情境鍵由伺服器端派生（已連結活動 `evt:<event_id>`、未連結 `standalone:<post_id>`，D-3 fallback 放行）；同對同情境同 UTC 日 1 條、雙向共用、四種狀態全計、關閉不退額度、未結束（pending／accepted）跨日亦擋；新增 `posts.event_id`、`conversations.context_key`、生成列 `party_lo`／`party_hi`、守衛函數 2 個、觸發器 2 個、索引 2 個（詳見 DECISIONS.md「V02-SEC-08 協調員定案 D-1～D-7」）。本機驗證：新增 B07-14f～14t 15 項＋B07-PAR-02～05 4 項全數 PASS；完整回歸 333／333 PASS。SEC-07 全域 pair 方案已取代、不得照搬。

## F-18：管理員角色——is_admin()

- 確認日期：2026-12-02
- 內容：`is_admin()` 供管理員專用政策使用；管理員身分由專案擁有者在 Dashboard 或 Admin API 設定 `app_metadata.is_admin=true`。**初期僅產品所有者本人擔任管理員**（2026-12-03，V02-SEC-07 已確認人選範圍）；實際帳號待安全配置（帳號由使用者選定，不寫入本文件）。
- 要求：`is_admin()` 設 `search_path = public`；管理員設定為手動流程（見 ARCHITECTURE.md）；新增第二名管理員須使用者另行批准，不得自行擴增；安全配置流程、權限驗證及撤銷方案見 V02-SEC-07-IMPACT.md §6.1（Dashboard 手動設定為首選；授予後須重新登入、驗證、記錄三處；每月定期核查；撤銷時須同時撤銷全部工作階段）。
- 理由：舊版 `is_admin()` 無 search_path 設定，存在搜尋路徑劫持風險，且管理員設定方式未文件化（見 TEST_PLAN.md T-REV-19(c)）。
- 生效範圍：V0.2 階段 B（B07，就地修 0001）。
- 狀態：APPROVED（2026-12-02，階段 B 已實作；**管理員人選已確認（2026-12-03，V02-SEC-07）：初期僅產品所有者本人；實際帳號待安全配置**）。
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

## D-FINALQA-01：接受「基線先」為必要測試執行順序

- 確認日期：2026-12-03（V02-SEC-07，用戶選項 A）
- 內容：接受「基線先」為必要測試執行順序（`final-rebuild.sh` 已載明），不改 16 號套件；日後另立完整測試隔離任務，涵蓋全部六項已知順序依賴。
- 理由：16 號套件的 B07-09b 依賴 10 號套件建立的對話 `bbbbbbbb-0096`（accepted→closed、A 已評 B）；基線後置順序（新套件先、基線後）下，16 先跑時該對話尚不存在，評價 INSERT 以 RLS 拒絕而 FAIL。支援順序（基線先，標準及反序 13→12→11）三輪皆 307／307，不影響驗收；基線後置探針 301／307 的 6 項 FAIL（R-27、R-35、R-48、G-01、R-88、B07-09b）為不支援順序的既有限制，不是回歸，不得為使其變綠而改測試或改實作。**更新（2026-12-03，V02-SEC-08）**：B07-09b 改為暫停期否定測試後，42501 權限檢查先於外鍵檢查，反序下亦 PASS；baseline-last 預期改為 **5 項 FAIL**（R-27、R-35、R-48、G-01、R-88），實作員／審查員／回歸員三方皆同（見 TEST_PLAN.md V02-SEC-08 章節）。
- 生效範圍：測試執行（全部完整回歸）。
- 狀態：APPROVED（2026-12-03，選項 A）。
- 實作狀態：已生效（測試執行順序）；選項 B（16 自建 accepted→closed 對話夾具，須複製 0096 完整狀態）留作日後測試硬化任務，未開立。**更新（2026-12-04，V02-SEC-09）**：SEC-09 完整回歸實測 baseline-last 為 **4 項 FAIL**（G-01、R-27、R-35、R-48），皆在已知接受 5 項內（R-88 本輪 PASS），登記維持 5 項不變；反序（reverse）預期修正為 **23 項 FAIL**＝5 已知接受＋16 基線順序假象＋2 衍生元測試（MC-04、SR-LOCAL-13），見 `sec09/05-timezone-analysis.md` §4.3（A5 初版「反序同一 5 項 FAIL」已修正為 23 項組成）。選項 A 維持不變。

## CORS：正式公開前核實並收緊允許來源

- 確認日期：2026-12-03（V02-SEC-07）
- 內容：正式公開前核實並收緊 delete-account Edge Function 的允許來源（CORS）；Data API／Auth／Storage／Realtime 的 CORS 由 Supabase 平台統一回 `*`，無後台開關可收緊，該處安全只能靠 RLS／JWT／Storage 政策。
- 要求：白名單為 `https://laicheukwan.github.io`（精確比對）＋開發來源 `http://localhost:8000`／`http://127.0.0.1:8000`（精確比對，僅 `ALLOW_DEV_ORIGINS` 明確為 `"true"` 時生效，預設關）；不加入 `null`（`file://`）、不加入 `*`、不加入 `https://chasing4u.com`（啟用自訂網域時再加）；`Allow-Headers` 補齊 `authorization, x-client-info, apikey, content-type`（僅 OPTIONS 回應；實際回應移除 `Allow-Headers`）；全部回應皆帶 `Vary: Origin`；`Max-Age: 86400`（僅 OPTIONS）；不設 `Allow-Credentials`；錯誤回應仍須帶 CORS 標頭；白名單放程式碼常數，開發開關放 Edge Function Secrets。**更正（2026-12-03，V02-SEC-08，見 `sec08/04-cors-design.md` 附錄）**：SEC-07 §8 原建議「本機來源採前綴比對（任意埠）」已被推翻——任務書明確禁止寬鬆前綴比對，改以逐條列出埠號的精確比對取代；`chasing4u.com` 不預先加入。
- 理由：現況 `Access-Control-Allow-Origin: *`，且 `Allow-Headers` 缺 `apikey`／`x-client-info`，真實瀏覽器經 supabase-js 呼叫時預檢可能失敗（本機 mock 測試覆蓋不到）；CORS `*` 本身對本端點的實質風險為低（刪除須有效 JWT＋10 分鐘內再驗證），收緊屬縱深防禦＋落實公開前要求。CORS 不得替代身分驗證（非瀏覽器客戶端不受 CORS 約束）。
- 生效範圍：`supabase/functions/delete-account/index.ts`（部署前改動，須與部署同一批或先於部署執行）。
- 狀態：APPROVED（2026-12-03，**政策已批准；實作已完成，見下**）。
- 實作狀態：**已實作（2026-12-03，V02-SEC-08）**：`supabase/functions/delete-account/index.ts` 改為白名單反射（見 `sec08/04-cors-design.md`、DECISIONS.md「V02-SEC-08 D-CORS-01～07」）：正式僅 `https://laicheukwan.github.io` 精確比對（解析後 `.origin` 逐條 `===`）、開發來源 `http://localhost:8000`／`http://127.0.0.1:8000` 須 `ALLOW_DEV_ORIGINS` 明確為 `"true"` 才生效（預設關）、全部回應皆帶 `Vary: Origin`、OPTIONS 補齊 `authorization, x-client-info, apikey, content-type` 並帶 `Max-Age: 86400`、實際回應移除 `Allow-Headers`；`deno check` PASS、Edge Function mock 測試 35→52（38 mock＋14 pure，新增 CORS-01～17）；獨立審查自寫 CORS 探針 33 項檢查全數 PASS。驗證仍以真實瀏覽器＋真實部署執行（T-CORS-01／R-01～R-06，REMOTE TEST REQUIRED，NOT RUN），mock 不能代替；部署本身亦未批准。

## V02-SEC-08 正式產品決策與實作登記（2026-12-03）

> 本節登記 V02-SEC-08（政策實作與部署前驗收）已批准的 11 項正式產品決策
> （SEC-08 §1，皆為 APPROVED，2026-12-03）、協調員定案 D-1～D-7、
> D-CORS-01～07 及本輪實作結果（IMPLEMENTED）。區分說明：
> APPROVED＝政策已批准；IMPLEMENTED＝本輪已實作並經三層驗收。
> 正式遠端套用、Edge Function 部署、Stage C、V0.3、付費服務均未批准。
> 設計／證據文件：`sec08/01-context-model.md`、`sec08/02-f09-revoke-plan.md`、
> `sec08/03-fixture-scope.md`、`sec08/04-cors-design.md`、
> `dbtest/stage-b/sec08/review-sec08.md`（獨立審查）、
> `dbtest/stage-b/sec08/sec08-regression-results.md`（正式回歸）。

### 11 項正式產品決策（SEC-08 §1）

| # | 決策 | 狀態 | 備註 |
|---|---|---|---|
| 1 | D-FINALQA-01 選 A（接受「基線先」為必要測試執行順序，不改 16 號套件） | APPROVED（2026-12-03，V02-SEC-07） | 本輪更新：baseline-last 預期由 6 項 FAIL 改為 5 項（R-27、R-35、R-48、G-01、R-88；B07-09b 已轉 PASS） |
| 2 | F-14 每日上限：帖子 35 條、舉報 10 條、對話 15 條，以 UTC 日計 | APPROVED（2026-12-03，V02-SEC-07）；IMPLEMENTED（階段 B，B07） | 與實作一致，無需修改 |
| 3 | F-14-PAIR 情境化：每對每情境每日 1 條、雙向共用 | APPROVED（2026-12-03）；IMPLEMENTED（2026-12-03，V02-SEC-08，migration 0013） | 取代 SEC-07 全域 pair 方案，不得照搬 |
| 4 | service_role 僅限受控維護例外（豁免只跳過日計數與未結束檢查，不跳過情境鍵派生；豁免時守衛本身寫入 `audit_log`，管理員不豁免） | APPROVED；IMPLEMENTED（2026-12-03，V02-SEC-08，migration 0013） | 見 `sec08/01-context-model.md` §3.5 |
| 5 | 舉報申訴初期管理員人工受理（S-0 管理員代提交模式，零程式修改） | APPROVED（2026-12-03，V02-SEC-07） | 舉報 10／日為硬拒絕，schema 內無申訴／緊急求助通道；是否寫入產品說明待用戶定案 |
| 6 | F-09：V0.4 前暫停 authenticated 的 reviews INSERT（方案 A，migration 0013 一句 REVOKE；RLS 政策保留為第二層，不刪歷史評價） | APPROVED（2026-12-03，V02-SEC-07）；IMPLEMENTED（2026-12-03，V02-SEC-08，migration 0013） | 恢復（V0.4，須另行批准）：`GRANT INSERT ON public.reviews TO authenticated;` |
| 7 | F-18：僅產品所有者任管理員（初期僅產品所有者本人；實際帳號待安全配置；新增管理員須另行批准） | APPROVED（2026-12-03，V02-SEC-07）；IMPLEMENTED（階段 B，B07，`is_admin()`＋`search_path = public`） | 管理員流程端到端 T-F18-REMOTE-01 為 REMOTE TEST REQUIRED，NOT RUN |
| 8 | F-23：前端遮罩提示排 Stage C（任務 C-F23-01～04） | APPROVED（2026-12-03，V02-SEC-07） | Stage C 開發未批准；本輪只交付 UI V2 契約（`V02-SEC-08-UI-CONTRACT.md` §5），無前端程式碼 |
| 9 | SMTP 保留 Resend 研究、Stage C 再測（開始評估已批准；不購買／不配置／不啟用；最大阻斷為無自有寄件網域） | APPROVED（2026-12-03，V02-SEC-07） | 階段一真實郵件未驗證，T-V02-13 維持 BLOCKED；未確認事項 U-01～U-14 |
| 10 | CORS 精確解析 Origin、正式／開發分離（正式僅 `https://laicheukwan.github.io` 精確比對；開發僅 8000 埠、預設關） | APPROVED（2026-12-03，V02-SEC-07）；IMPLEMENTED（2026-12-03，V02-SEC-08，delete-account） | 真實瀏覽器預檢 R-01～R-06 為 REMOTE TEST REQUIRED，NOT RUN；部署未批准 |
| 11 | 批准新增 migration 0013 及必要夾具重設 | APPROVED（2026-12-03）；IMPLEMENTED（2026-12-03，V02-SEC-08） | 0013 SHA `2c4398f9…`（255 行）；夾具重設範圍見 `sec08/03-fixture-scope.md`；0001–0012 凍結，未動 |

### 協調員定案 D-1～D-7（2026-12-03，F-14-PAIR 情境化）

> D-1、D-3 已於 2026-12-04 獲 PM（產品所有者）批准。

| 編號 | 定案 | 狀態 |
|---|---|---|
| D-1 | 活動級粒度：同一活動的不同物品／不同帖子共用額度（有意的 fail-closed 選擇；伺服器端無法區分「同一物品重複發帖」與「同一活動的兩件不同物品」） | APPROVED（PM 2026-12-04）；IMPLEMENTED（0013） |
| D-2 | 情報帖不豁免：`kind=info` 與交易類同一規則，情報帖亦須情境鍵 | APPROVED；IMPLEMENTED（0013） |
| D-3 | 未連結帖子採 fallback 獨立鍵放行（`context_key = 'standalone:' || post_id`），**明確記錄偏離設計文件建議的拒絕 `[F14_CTX_UNLINKED]` 及理由**：多數帖子本就無對應活動，拒絕會阻斷既有正常對話功能、超出批准範圍；fallback 仍對未連結帖子執行每對每帖每日 1 條，嚴於現況。本檔（0013）不使用 `[F14_CTX_UNLINKED]`，僅檔頭註解說明不採用 | APPROVED（PM 2026-12-04）；IMPLEMENTED（0013） |
| D-4 | 本輪不做活動註冊表（`event_id` 值域正確性依賴管理員簽發；日後若建註冊表再補 FK／存在性檢查，屬 V0.3 工作） | APPROVED |
| D-5 | DB 只定錯誤前綴，文案由 UI V2 契約另定（前綴 `[F14_CTX_DAILY]`／`[F14_CTX_OPEN]`／`[F14_CTX_TAMPER]`；用戶可見文案待產品定稿，DB 只定前綴與技術訊息） | APPROVED；IMPLEMENTED（0013＋`V02-SEC-08-UI-CONTRACT.md` §2） |
| D-6 | 夾具重設範圍：02b 的 C1–C5 以新增 `02c-pair-context.sql`（僅 B07 庫）指定五個不同情境鍵保留既有覆蓋；B07-14d 的 16 篇帖子指定互不相同的情境鍵；另立新夾具覆蓋同情境拒絕路徑；新對／新情境鍵／UUID 全庫 grep 確認無重用 | APPROVED；IMPLEMENTED（見 `sec08/03-fixture-scope.md`） |
| D-7 | 0013 是否與 0001–0012 同批首次遠端套用，**留待部署決策，未定**（沿用 SEC-07 §10.4 M-02；不阻塞實作；本檔不寫死套用批次） | **未定** |

### D-CORS-01～07（2026-12-03，delete-account CORS）

| 編號 | 定案 | 狀態 |
|---|---|---|
| D-CORS-01 | 白名單放程式碼常數＋開發開關放 Secret（`ALLOW_DEV_ORIGINS` 只作開關，不放名單內容） | APPROVED；IMPLEMENTED |
| D-CORS-02 | 開發僅 8000 埠（`http://localhost:8000`／`http://127.0.0.1:8000`）；5500（Live Server）不加入，無實證、有需要時逐條加 | APPROVED；IMPLEMENTED |
| D-CORS-03 | `Access-Control-Max-Age: 86400`（24 小時） | APPROVED；IMPLEMENTED |
| D-CORS-04 | 接線採改簽名傳 `req`（`jsonResponse`／`errorResponse` 收 `req`，經單一 `corsHeaders(req)` 產生標頭）；handler 出口 wrapper 方案不採用，不得兩種並存 | APPROVED；IMPLEMENTED |
| D-CORS-05 | 實際回應移除 `Allow-Headers`（職責分明；`Allow-Headers` 只用於 OPTIONS） | APPROVED；IMPLEMENTED |
| D-CORS-06 | 部署批次：CORS 修正與 delete-account 部署同一批（或先於部署），不得晚於部署 | APPROVED；部署本身未批准 |
| D-CORS-07 | mock 回歸數 35→52（新增 CORS-01～17；38 mock＋14 pure） | APPROVED；IMPLEMENTED（52／52 PASS） |

### 本輪實作結果（IMPLEMENTED，2026-12-03，V02-SEC-08）

- **migration 0013**（`supabase/migrations/20261202000013_pair_limit_reviews_pause.sql`，SHA `2c4398f992033d60b6cf5f04d3bb9629be0e95f1`，255 行）：情境化 F-14-PAIR 守衛（`posts.event_id`、`conversations.context_key`、生成列 `party_lo`／`party_hi`、守衛函數 2 個、觸發器 2 個、索引 2 個）＋F-09 一句 `REVOKE INSERT ON public.reviews FROM authenticated`。0001–0012 凍結，12／12 blob SHA 核對一致，未動。0013 檔頭載明回填註解：已有對話列的庫須先回填再收緊 NOT NULL。
- **物件計數**（重建後實測，與預期一致）：函數 40→**42**、觸發器 distinct 60→**62**（event 列 85→89）、SECURITY DEFINER 16→**17**（新增 `guard_conversation_context_daily_limit`）、索引 51（遷移層；重建庫量得 53，多出的 2 個為測試 scaffolding）、表 18、政策 34（30 public＋4 storage）、外鍵 29。
- **測試總數 333**（舊 317 目標作廢；基線 126／126 保留；新增 27 項：G-17～G-20、F09-PAUSE-02、R-51-SR／R-82-SR／R-83-SR、B07-14f～14t 15 項、B07-PAR-02～05；B02-08 僅由 b02-race.sh 寫入，不計入標準流程總數）。三輪回歸＋反序輪皆 **333／333**；對照庫（0001–0012）預期差異僅 R-85／G-17／G-19。
- **B01-05 探針修復**：僅改探針查詢一處（`dbtest/12-b01-tests.sql`：`account_deleted` 檢查加 `actor_id is null` 條件，唯一限定本次刪除留痕的列，排除 14 號套件先執行時留存的 B04 夾具列）；標準順序與反序重跑皆 **333／333**，順序相依已消除。
- **`deno check` PASS**（exit 0，零型別錯誤）；Edge Function mock 測試 **35→52**（38 mock＋14 pure）。
- **獨立審查 CONDITIONAL PASS**（`dbtest/stage-b/sec08/review-sec08.md`）：唯一缺陷 D-REV-01（文件行，`dbtest/stage-b/edge-func/README.md` L85 CORS `*` 描述與已實作白名單反射矛盾）已由本輪文件 Agent 修正，修正後即為 PASS，不須重跑回歸。審查員自寫 CORS 探針 33 項檢查全數 PASS。
- **D-FINALQA-01 更新**：baseline-last 預期由 6 項 FAIL 改為 5 項（R-27、R-35、R-48、G-01、R-88；B07-09b 已轉 PASS）。
- **保留 REMOTE TEST REQUIRED**（皆 NOT RUN，不得寫成已驗證）：CORS R-01～R-06、遠端套用（0001–0013，D-7 未定）、回填（B01 金鑰／版本一致回填、B05、0013 已有對話列回填）、Vault 金鑰、A02 端到端（T-V02-03／T-S0-02）、Resend 階段一真實郵件、T-F18-REMOTE-01、T-F23-FE-01。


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


## HQ-PM-D19 至 D21（2026-12-04，APPROVED）

- D19：Muse 恢復 SEC-09 原有兩批 182＋8 檔推送；先核對原 manifest、遠端 HEAD 與凍結 migration 0001–0013。僅允許決策同步及原交付所需文件更新，不新增功能；衝突或授權失敗即停止。
- D20：聯合安全唯讀核查 migration 0014、F-14、declined 唯一索引、未批准參數、canonical 合併及稽核殘留；不得修碼或套用 migration。交付證據、風險及待批准事項。
- D21：InstaBox 暫停新開發，保留 RES-008；僅允許 D20 唯讀協查。
- D11 繼續凍結；D12 不變。禁止合併 main、部署、遠端 migration、正式採集變更、付費及擴大範圍。Supabase 部署未批准。

### HQ-PM-D05～D10 實作狀態（2026-12-04，V02-SEC-09）

> APPROVED＝政策已批准；IMPLEMENTED＝本輪已實作並經三層驗收（完整回歸＋獨立審查＋複審）。
> 正式遠端套用、Edge Function 部署、Stage C、V0.3、付費服務均未批准。
> 實作：migration 0014（SHA `8d4ca54d…`，1417 行）；證據見「V02-SEC-09 實作登記」一節。

| 編號 | 決策 | 狀態 | 實作狀態（SEC-09） |
|---|---|---|---|
| HQ-PM-D05 | Artist UUID 為永久關聯鍵，保留既有七個 UUID；slug、外部 ID、別名為映射 | APPROVED | **未實作（本輪不觸及）**：0014 無任何 Artist UUID 異動、無簽發流程、無 Registry（MC-23 靜態閘門 9／9 PASS）；永久關聯鍵的 Registry 落地須 PM 聯合審批，屬 V0.3／待定。見下方「身份安全契約更新」C1 |
| HQ-PM-D06 | 獨立永久 Event UUID，保留來源映射及歷史身份；具體 Event/Context 契約須經 PM 聯合審批後實作 | APPROVED | **部分實作（過渡落地）**：0014 以「雙層身份過渡」落地——`context_key` 繼續由 slug 派生、不由 UUID 派生；`event_context_aliases` 過渡別名表＋`relink_post_event()` 保留來源映射及歷史身份（舊值 canonical 解析、成環檢查、稽核列）。**未實作**：未建活動註冊表、未加 Event UUID 欄位、未加存在性檢查／FK；具體 Event/Context 契約仍須 PM 聯合審批。見 C4／C5 |
| HQ-PM-D07 | 先核實 Berriz 條款，再決定是否停用；不得自行修改正式採集 | APPROVED | **未執行**：Berriz 條款核實未做；正式採集未動（0014 不含採集內容，MC-23 PASS） |
| HQ-PM-D08 | Muse SEC-09 允許隔離環境修復及測試，限已批准任務；原工程基線 0b92fa7a | APPROVED | **IMPLEMENTED**：SEC-09 五項修復（service_role 統一判斷、standalone K=2、活動重新關聯版本化、快照時間解析、UTC 日邊界顯式錨定）皆在隔離環境完成並經三層驗收；工程基線 0b92fa7a，分支 HEAD 0a3b82c9 |
| HQ-PM-D09 | InstaBox RES-007 允許研究分支原型及測試；原工程基線 c39e861b | APPROVED | **非本輪範圍**：本輪未動 InstaBox 研究分支 |
| HQ-PM-D10 | IVE、aespa 及一組對照藝人；對照組由 InstaBox 提案並說明理由 | APPROVED | **未實作（本輪不觸及）**：0014 不含多藝人資料／Artist 異動；對照組提案待 InstaBox |

### HQ-PM-D11（F-14 結構化欄位或前綴選擇）——尚未批准，涉及任務暫緩

- 狀態：**未批准**（2026-12-04，SEC-09 執行期間仍未批准）。
- 暫緩範圍（0014 一律不做，MC-23 靜態閘門 9／9 PASS 為證）：不決定 `evt` 前綴三選一；不改 `context_key` 前綴／派生規則（`evt:`／`standalone:` 維持 0013 原樣）；不引入結構化情境欄位；不建活動註冊表（存在性檢查、FK、來源同步）；不把 `evt-<slug>` 寫入 `posts.event_id`；不加 Event UUID 欄位。
- 影響：身份安全契約 C5-1 的命名空間切換方案、UI V2 契約的錯誤前綴三選一皆維持暫緩（見 `V02-SEC-09-UI-CONTRACT.md` §2 註記）。

### D-PEND-01～D-PEND-18（SEC-09 待決策，皆寫入 0014 檔頭；本輪皆未定案，實作以設計建議值為準）

| 編號 | 來源 | 事項 | 0014 實作採用的建議值 |
|---|---|---|---|
| D-PEND-01 | A2 P-01 | standalone 上限 K 值 | K＝2（B07-14u～14ad、PAR-06～09 PASS） |
| D-PEND-02 | A2 P-02 | B07-14o 預期翻轉（改寫後同日新申請改拒） | 已按翻轉後語義斷言並 PASS；PM 批准仍待決 |
| D-PEND-03 | A2 P-03 | 過渡別名表 0014 內建（退路：禁止改寫＋全部延後） | 已內建 `event_context_aliases` |
| D-PEND-04 | A2 P-05 | 新錯誤前綴 `[F14_CTX_STANDALONE_DAILY]`／`[F14_CTX_RELINK]` | DB 側已採用；用戶文案由 UI V2 契約另定（D-5） |
| D-PEND-05 | A3 D-02 | 舊回填函數 `backfill_favorite_snapshots` 是否停用 | 本檔不 REVOKE，僅標記棄用 |
| D-PEND-06 | A3 D-04 | 24:00 接受為次日 00:00（沿用 B05-18 已斷言行為） | 沿用 B05-18 行為 |
| D-PEND-07 | A3 D-05 | 區間時間是否可存起點 | NULL＋`unparseable` |
| D-PEND-08 | A3 D-06 | `（CST）`未來是否可憑城市消歧 | NULL＋`unparseable`，不得僅憑縮寫換算 |
| D-PEND-09 | A3 D-01 | DECISIONS.md F-17 與 STAGE-B-PREP.md §2.6 的「純 HH:MM 以 Asia/Seoul 轉換」決策文字須更新 | 0014 不可自行改決策文件；實作以 A3 設計為準（來源時區以場館時區表／時區標示為準，未知時存 NULL） |
| D-PEND-10 | A3 D-03 | CHECK 約束中 `client_supplied` 的 timezone 例外 | 允許 `client_supplied` 時 timezone 為 NULL |
| D-PEND-11 | A1 §5.5 | 第二階段硬化（Pattern C 10 處 `current_user` 改為 helper）須協調員另行確認 | 本檔不做 |
| D-PEND-12 | A1 §8.2 | `conversations.created_by_role` 新欄位（結構變更） | 已加（NOT NULL DEFAULT 'authenticated'） |
| D-PEND-13 | A3 §7.3 | 窄幅修正機制（`correct_legacy_snapshot_times`）須協調員批准 | 本檔不建；退回「僅標示、不修正數值」（`mark_legacy_snapshot_times` 只標示）；S09SNAP-18 因此 NOT RUN |
| D-PEND-14 | A5 §5 D-1 | 「每日」維持 UTC 日或改 KST 日 | 維持 UTC（A5 §5 D-1 同款，見下方 A5 待決策表） |
| D-PEND-15 | A3 D-07 | `assumed_kst` 列的顯示附註文案由 PM 定 | 建議文案「時間以首爾時間推算，未經場館核實」，最終文案待 PM 定 |
| D-PEND-16 | A1 §8.2 | C6-5 跨系統對帳（InstaBox）須 PM 聯合確認 | 未確認 |
| D-PEND-17 | A2 P-04 | `data/event-identity.json` 過渡簽發另立任務 | 未立項 |
| D-PEND-18 | A2 P-06 | 14x「無對話帖子可直接改寫」保留（初次連結路徑） | 保留 |

### A5 §5 待決策（`sec09/05-timezone-analysis.md` §5；D-1 即 D-PEND-14）

| 編號 | 事項 | 本輪狀態 |
|---|---|---|
| A5 D-1 | 「每日」維持 UTC 日，或改 KST 日 | 未定；0014 維持 UTC＋雙重 `AT TIME ZONE 'UTC'` 錨定。若選 KST：錨定改 `Asia/Seoul`、B07-14a～14e 量測重做、TZ-02 斷言翻轉、UI 文案更新 |
| A5 D-2 | 是否批准 0014（UTC 顯式錨定＋TZ-01～TZ-07） | 0014 已實作並經驗收；是否批准其為正式 migration、是否與 0013 同批套用，併入 D-7／M-02 部署決策，未定 |
| A5 D-3 | 是否開立反序 5 項 FAIL 的測試硬化任務（D-FINALQA-01 選項 B 擴大版） | 未開立；維持選 A（反序 23 項 FAIL 為預期，組成見 D-FINALQA-01 更新） |
| A5 D-4 | UI 文案：是否註明限額重置時刻（KST 09:00＝CST 08:00） | 未定；文案定稿屬 Stage C／UI V2 範圍，見 `V02-SEC-09-UI-CONTRACT.md` §2.5 |
| A5 D-5 | 遠端 chasing-dev 的 `current_setting('timezone')` 核查 | 未核查；REMOTE TEST REQUIRED，須使用者在 Mac／Dashboard 執行唯讀查詢後回報 |

### A3 §9 待決策（`sec09/03-snapshot-design.md` §9；D-01 即 D-PEND-09，餘為本節專屬編號）

| 編號 | 事項 | 本輪狀態 |
|---|---|---|
| A3 D-01 | F-17 決策文字更新（純 HH:MM 以 Asia/Seoul 轉換 → 來源時區以場館時區表／標示為準） | 未定；見 D-PEND-09 |
| A3 D-02 | 舊回填函數是否停用 | 未定；見 D-PEND-05 |
| A3 D-04 | 24:00 接受為次日 00:00 | 未定；見 D-PEND-06 |
| A3 D-05 | 區間時間是否可存起點 | 未定；見 D-PEND-07 |
| A3 D-06 | `（CST）`未來是否可憑城市消歧 | 未定；見 D-PEND-08 |
| A3 D-10 | 遠端核查封口（Edge Functions 清單、函數呼叫紀錄、Actions 紀錄三項核查） | 未封口；結果待寫入 HANDOFF.md／TEST_PLAN.md。未封口前，A3 立項文件須標註「倉庫內無路徑，遠端待核實」 |
| A3 D-03／D-07／D-08／D-09 | CHECK 例外再確認／assumed_kst 文案／標示與查表衝突／文件更正（REMOTE_APPLY.md 回填步驟明確為合併後 `data/events.json`＋呼叫改 v2；STAGE-B-PREP.md §4.2「A03 已實作」為錯誤陳述） | 未定；其中 D-09(a) 的 REMOTE_APPLY.md 回填步驟文字已於本輪 SEC-09 文件更新中順手更正（僅文件文字，不改 migration；D-09(b) 的 STAGE-B-PREP.md 更正未做，待決） |

### D-7／M-02（0013／0014 遠端套用批次）——未定

- 0013 是否與 0001–0012 同批首次遠端套用仍未定（沿用 SEC-07 §10.4 M-02）；**0014 亦未定**：0014 須排在 0013 之後套用，若 0013 另批，0014 的遠端套用與驗收亦順延。dry-run 預期檔數：同批 14、0013 另批時 0014 亦另批（見 REMOTE_APPLY.md／ROLLBACK.md SEC-09 更新）。正式遠端套用仍待使用者批准。

## V02-SEC-09 實作登記（2026-12-04）

> 任務：SEC-09 五項修復（service_role 統一判斷、standalone 上限、活動重新關聯版本化、
> 收藏快照時間解析、UTC 日邊界顯式錨定）。授權：HQ-PM-D08（隔離環境修復及測試，
> 限已批准任務；原工程基線 0b92fa7a）。設計文件：`sec09/01～05`。
> 正式遠端套用、Edge Function 部署、Stage C、V0.3、付費服務均未批准。
> 完整報告：`SEC-09-完成報告.md`（goals 檔案區）。

### 實作結果（IMPLEMENTED，2026-12-04，V02-SEC-09）

- **migration 0014**（`supabase/migrations/20261202000014_sec09_service_role_context_snapshot_timezone.sql`，SHA `8d4ca54d6e730d961137961201c120e84f502ead`，1417 行；修復前 `cd060910…`、1367 行）：`is_service_role()` 統一 helper（JWT role 或 session_user 雙條件，不讀 `current_role`）；`audit_log.actor_role`／`detail`、`conversations.created_by_role`；standalone 每對每日 K=2（D-PEND-01 建議值）；`relink_post_event()` 唯一入口＋過渡別名表 `event_context_aliases`＋唯讀視圖 `v_context_key_audit`；快照三欄＋`snapshot_time_precision` 枚舉＋場館時區表 `venue_timezones`（31 列種子）＋解析器 `parse_snapshot_time`＋回填 v2（舊 v1 凍結標記棄用）；四函數日邊界雙重 `AT TIME ZONE 'UTC'`。0001–0013 凍結，13／13 blob SHA 核對一致，未動。
- **物件計數**（重建後實測，主庫 0001–0014 vs 對照庫 0001–0013）：表 20／18、政策 35／34、觸發器 distinct 63／62（event 列 92／89）、函數 50／42、索引 56／51（遷移層）、外鍵 29／29、SECURITY DEFINER 20／17（新增 `relink_post_event`、`backfill_favorite_snapshots_v2`、`mark_legacy_snapshot_times`）、視圖 1／0。
- **測試總數 412**（SEC-08 333 → SEC-09 409 → 修復後 412；無移除、無更名）：新增 B07-14u～14ad（10）、B05-12-v2（1）、SR-LOCAL-01～13（13）、S09SNAP-01～20（20）、TZ-01～07（7）、MC-01～28（主庫 21＋衛星庫 7）、PAR-06～09（4）、B07-14ae／14af／14ag（3，D-REV-SEC09-01 修復新增）。
- **完整回歸（回歸工人親手 run3）**：standard／repeat 405／1（R-35，已知接受）／1 SKIP（MC-12）／2 NOT RUN（S09SNAP-18／20），總計 409；reverse 380／23（5 已知接受＋16 基線順序假象＋2 衍生元測試，加總精確）；baseline-last 402／4（皆在已知接受 5 項內）。對帳 333→409（＋76，無移除、無更名）。`deno check` PASS、`deno test` 52／52。
- **獨立審查 CONDITIONAL PASS**（`dbtest/stage-b/sec09/review-sec09.md`）：唯一缺陷 D-REV-SEC09-01（P2，relink 別名鏈缺口）；另 2 項 P3 觀察項（O-1 視圖殘留寫權限位、O-2 回歸腳本共用庫名不可並行）。
- **修復＋複審 PASS**（`dbtest/stage-b/sec09/review-sec09-fix.md`）：D-REV-SEC09-01 已修復（寫入前解析舊值 canonical 並寫入舊 canonical → 新 canonical 列；機制更正：審查報告 §6「PK 衝突丟棄」說法不準確，實為 `v_has_conv` 門檻跳過，結論屬實）；附帶修復幽靈稽核列（MC-24 12／12）及 O-1（REVOKE ALL）；新增測試 B07-14ae／14af／14ag。複審標準輪親手重跑 412 項＝408 PASS／1 FAIL（R-35）／1 SKIP／2 NOT RUN，未解釋 FAIL 零；`deno check` PASS、`deno test` 52／52。缺陷：無。僅 3 項 P3 觀察項（O-R2-1 A5 標題殘留「5 項 FAIL」字樣、O-R2-2 並行落敗者仍可能留 1 筆幽靈稽核列、O-R2-3 視圖 anomaly 欄在無權讀別名表的角色下誤報）。
- **UI V2 介面影響清單**：`V02-SEC-09-UI-CONTRACT.md`（新增，只交付契約、不改前端程式碼）：錯誤碼前綴不變，新增 `[F14_CTX_STANDALONE_DAILY]`／`[F14_CTX_RELINK]`；14o 翻轉對前端文案的影響；快照三欄＋精度枚舉；評價停用狀態不變；管理員權限不變；D11 未批准的部分明確標記暫緩。
- **保留 REMOTE TEST REQUIRED**（皆 NOT RUN，不得寫成已驗證）：遠端套用（0001–0014，D-7／M-02 未定）、回填（B01／B05 v2／0013 已有對話列）、SR-API-01～04（service_role 豁免經真實 PostgREST）、S09SNAP-20（待 A03 Edge Function `sync-favorite-snapshots`）、A5 D-5 遠端時區核查、Vault 金鑰、A02 端到端（T-V02-03／T-S0-02）、Resend 階段一真實郵件、T-F18-REMOTE-01、T-F23-FE-01、CORS R-01～R-06。

### 身份安全契約更新（V02-SEC-09，對接 R02 §6 C1–C6）

> 寫入本檔（而非獨立文件）的理由：身份安全契約是產品決策的一部分，與
> HQ-PM-D05～D10、D-1～D-7、F-14／F-17 條目同處一檔，後續輪次查決策只須
> 讀本檔，不會與獨立文件分叉；R02 §6 原為提案（寫在恢復交付報告內），
> 其正式落點須與決策登記同檔才能被引用與追蹤。狀態分三類：
> **已由 0014 落實**（本機三層驗收通過）、**仍待 Registry／遠端實證**
> （未實作或未驗證，不得寫成已落實）、**因 D11 暫緩**（HQ-PM-D11 未批准，
> 不得自行定案）。

| 契約 | 0014 落實情形 | 狀態 |
|---|---|---|
| C1-1 簽發權（artist_id＋uuid 同一受控流程一次配對簽發） | 未落實：0014 無 Artist 異動、無簽發流程 | 仍待 Registry |
| C1-2 固定時點（首次分配即固定、不可變主鍵） | 未落實：無 Registry、無不可改約束 | 仍待 Registry |
| C1-3 不可變更原則（改名／成員變動不改 id） | 未落實：無 Registry | 仍待 Registry |
| C1-4 合併時的主鍵處理（留較早者、被合併筆標 merged、不物理刪除） | 未落實：無 Artist 合併流程 | 仍待 Registry |
| C1-5 變更稽核（history／previous_ids＋audit_log，uuid 永不重用） | 部分：0014 為活動別名變更寫稽核列（`event.alias.created`），但藝人身份變更稽核須 Registry | 仍待 Registry |
| C1-6 遷移要求（s1–s10 不得再新增，須按 legacy_mapping 轉換） | 未落實：無 legacy_mapping 表 | 仍待 Registry |
| C2-1～C2-6（MBID／QID 可信來源、格式唯一、衝突 pending_review、未綁定 fallback、變更流程、狀態誠實） | 未落實：0014 不觸及外部 ID | 仍待 Registry |
| C3-1（Event.artist_ids 皆須為 Registry 內 artist_id slug） | 未落實：Event.artist_ids 無實例 | 仍待 Registry |
| C3-2（F-14 情境鍵只由 event_id 派生，與 artist_ids 數量無關） | **已由 0014 落實並強化**：0013 活動級粒度維持；別名歸併使同一 canonical 家族共用同一情境鍵（14o／14ae／14af／14ag PASS）；不得按藝人拆分情境鍵、不得按藝人數倍增額度 | 已落實 |
| C3-3（團體 vs 成員事件互不推導） | 未落實：須 Registry 的 Event 粒度定義 | 仍待 Registry |
| C3-4（多藝人事件去重不得只比標題，須比對 artist_ids） | 未落實：採集去重未改 | 仍待 Registry |
| C4-1（映射表設計：legacy_mapping＋legacy_event_ids） | 部分：0014 `event_context_aliases` 為活動層過渡別名表（舊 event_id → canonical，附原因），非 Registry；藝人 legacy_mapping 未建 | 部分落實／仍待 Registry |
| C4-2（映射表只由受控管理流程寫入） | **已由 0014 落實（活動別名部分）**：別名寫入僅 service_role 經 `relink_post_event()`；RLS 啟用、無政策（預設拒絕）、anon／authenticated 零權限；成環檢查前置 | 已落實（活動別名部分） |
| C4-3（映射條目一經建立不得物理刪除、不得原地改寫目標） | 未落實：別名列無 DB 層禁 DELETE／禁改寫目標的守衛；修正流程未成文 | 仍待 Registry 流程 |
| C4-4（映射錯誤修正流程：新增正確映射＋舊條目標記 superseded／merged＋history＋audit_log） | 部分：0014 以「另寫新 canonical 列、原列保留不動」處理二次 relink（D-REV-SEC09-01 修復），符合「不原地改寫」原則，但無 superseded 標記、無 history 欄、無成文修正流程 | 部分落實／仍待流程 |
| C4-5（未驗證映射不得上線） | 未落實：無 Registry 驗證狀態機 | 仍待 Registry |
| C5-1（命名空間衝突警告：`evt:` vs `evt-<slug>`，切換前禁止寫入） | **因 D11 暫緩**：切換方案未定案；0014 明文禁止把 `evt-<slug>` 寫入 `posts.event_id`（MC-23 PASS） | D11 暫緩 |
| C5-2（合併不得重置限額） | **已由 0014 落實**：二次 relink 補寫舊 canonical → 新 canonical 列，合併後舊鍵當日已建對話計入主鍵計數（14ae／14af PASS；D-REV-SEC09-01 修復前缺口已關閉） | 已落實 |
| C5-3（改名／別名／延期／場館變更不得拆分或重置情境） | **已由 0014 落實**：`event_id` 不變 → 情境鍵不變；改名經 relink 後以 canonical 等價鍵歸併（14o PASS） | 已落實 |
| C5-4（拆分須明確、不得追溯拆分已建立對話的情境） | **已由 0014 落實（維持凍結語義）**：已建立對話的 `context_key` 凍結不變，拆分只影響新建對話；拆分操作程序本身未成文 | 已落實（語義）／流程待定 |
| C5-5（Registry 落地後的存在性檢查 M2） | 未落實：值域正確性仍依賴管理員簽發（D-4） | 仍待 Registry M2 |
| C5-6（`standalone:` fallback 邊界：禁止用於已連結活動帖子） | 未落實：DB 無法發現同一作者同日多個 `standalone:` 鍵＋相同標題模式；僅稽核查詢建議 | 仍待稽核／V0.3 |
| C6-1（絕不信任客戶端身份：六項皆伺服器端派生／管理員簽發） | **已由 0014 落實並擴大**：延續 0013 封堵；新增直接改寫 `posts.event_id` 以 `[F14_CTX_RELINK]` 拒絕（唯一入口 `relink_post_event`）；SR-LOCAL-07 偽造 `context_key` 後還原驗證 PASS | 已落實 |
| C6-2（名字永不作身份） | 未落實：去重／匹配規則未改 | 仍待 Registry |
| C6-3（跨系統重放防護：版本號＋雜湊快照同步） | 未落實：無跨系統同步流程 | 仍待流程 |
| C6-4（冒用藝人身份防護：官方主張須關聯 artist_id＋來源） | 未落實：無 Registry 查核 | 仍待 Registry |
| C6-5（service_role 例外可稽核） | **部分落實**：豁免判斷改由 `is_service_role()` 統一（直連＋API JWT 雙條件，SR-LOCAL-01～13 PASS；R02 §5.3 3a 的直連限定已修復）；`audit_log` 補 `actor_role`＋`detail`（`via`／`role`／舊鍵／新鍵）；但 actor 仍為 NULL（R02 §5.3 3b 殘留）、API 路徑實證仍待遠端（SR-API-01～04，REMOTE TEST REQUIRED） | 部分落實／仍待遠端實證 |
| C6-6（多帳號倍增為已知邊界，不得宣稱已解決） | **維持已知邊界**：0014 不解決多帳號倍增；契約文字不得出現「已防多帳號」類表述 | 已登記（邊界） |

### 殘留風險（SEC-09，R02 §5 延續；見完整報告 §9）

- R-1（R02 §5.2）：未連結帖子重發新帖可取全新額度，仍成立（D-3 已批准取捨）；0014 以 standalone K=2 封頂倍增，根治須 V0.3 內容層偵測或修訂 D-3。
- R-2（R02 §5.3 3a）：service_role 豁免經真實 PostgREST 是否生效，仍待遠端實證（SR-API-01～04；本地 stub 模擬不能代替）。3b：稽核列 actor 仍為 NULL；0014 已補 `actor_role`＋`detail`，歸屬仍須管理流程另行記錄。
- R-3（R02 §5.4＋D-REV-SEC09-01 修復後殘留）：單次／二次 relink 的改名／合併已由別名表＋等價鍵歸併覆蓋；殘留——舊 canonical 已另行合併他處仍被 `ON CONFLICT` 靜默丟棄；並行同別名 relink 落敗者仍可能留 1 筆幽靈稽核列（O-R2-2）；`event_id` 值域正確性仍依賴管理員簽發（D-4）。
- R-4：A2 設計 §3.4.2(b) 仍寫舊程序（`ON CONFLICT DO NOTHING`），建議補勘誤註（文件層，不阻斷）。
- R-5：歷史報告仍載修復前 SHA（`cd060910…`／1367 行，故意未改寫，見完整報告 §10）；引用時以修復後 SHA `8d4ca54d…`／1417 行為準。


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
