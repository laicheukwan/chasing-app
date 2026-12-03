# V02-SEC-07 影響評估 — 產品政策定案與部署前影響評估

> 任務：V02-SEC-07（產品政策定案與部署前影響評估）
> 授權日期：2026-12-03（用戶 03:09 授權）
> 性質：**決策登記、唯讀分析、影響評估、必要文件更新**。本文件不修改任何業務程式碼、migration、Edge Function 或遠端資料庫；所列方案皆須另行批准實作後才可執行。
> 基準：分支 `v0.2-accounts-sync` HEAD `cfa4b438a829b8762be8b5335c41e051ef382f6e`（2026-12-03 以 `git ls-remote` 核對；main `c9a49c72`，為 chasing-bot 每小時例行自動採集提交，非人工開發衝突）。
> Migration 範圍：0001–0012（已建、未遠端套用）；正式遠端套用仍待使用者批准。
> 測試基線（Final QA，2026-12-03 03:00）：PostgreSQL 完整回歸 307/307（三輪）、原始基線 126/126、Deno check PASS、Edge Function mock＋單元 35/35、獨立探針 6/6。
> 詳細分析證據：`sec07/p01-p02.md`、`sec07/p03.md`、`sec07/p04.md`、`sec07/p05.md`、`sec07/p06.md`、`sec07/p07.md`、`sec07/regression-plan.md`（本機工作副本，未隨本輪推送；本文件集中記錄結論、方案與證據要點）。

## §1 八項政策登記狀態

以下八項皆已由用戶於 2026-12-03 03:09 批准為產品政策，並於本輪登記入 `DECISIONS.md`（狀態 APPROVED）。**政策批准 ≠ 實作批准**：實作狀態另行記錄，未完成項目不得標記為 DONE。

| # | 政策 | 批准內容 | DECISIONS.md 登記 | 實作狀態 |
|---|---|---|---|---|
| 1 | D-FINALQA-01 | 選項 A：接受「基線先」為必要測試執行順序；日後另立完整測試隔離任務，涵蓋全部六項已知順序依賴 | 已登記（新增決策卡） | 已生效（測試執行順序）；選項 B 的夾具自建任務未開立 |
| 2 | F-14 | 每帳號每日發帖 35 條、舉報 10 條、發起對話 15 條，以 UTC 日計算 | 已登記（原「待產品確認」改為已確認） | 已實作（B07，0003／0004 守衛），數字與實作一致，無需修改 |
| 3 | F-14-PAIR | 每對使用者每日發起對話上限 1 條 | 已登記（新增決策條目） | **未實作**；計數及例外規則待決策（見 §4） |
| 4 | F-09 | V0.4 前暫停 authenticated 的 reviews INSERT | 已登記（替代方案已選定，見 §5） | **未實作**；推薦方案 A（新 migration 0013 `REVOKE INSERT`），待批准實作 |
| 5 | F-18 | 初期僅產品所有者本人擔任管理員 | 已登記（原「管理員人選待定」改為已定人選範圍） | 機制已實作（`is_admin()`）；實際帳號待安全配置（見 §6） |
| 6 | F-23 | 前端 PII 遮罩提示安排於 Stage C | 已登記（F-08 實施補充新增） | 伺服器端遮罩已實作；前端提示未實作（Stage C 任務 C-F23-01～04，見 §6） |
| 7 | SMTP | 開始評估 Resend 接入 | 已登記（D016 補充） | 評估完成（見 §7）；**不批准購買、配置或正式啟用** |
| 8 | CORS | 正式公開前核實並收緊允許來源 | 已登記（新增決策條目） | **未實作**；方案見 §8，屬部署前改動，部署本身亦未批准 |

## §2 現有實作與批准政策的差異表

| 政策 | 現有實作（HEAD cfa4b438） | 批准政策 | 差異／處置 |
|---|---|---|---|
| D-FINALQA-01 | 基線先跑三輪 307/307；基線後置探針 301/307（6 項 FAIL：R-27、R-35、R-48、G-01、R-88、B07-09b） | 接受基線先為必要順序 | 無差異；僅登記狀態改變，測試本體不改 |
| F-14 | `guard_post_daily_limit`（0003:136，≥35 拒）、`guard_report_daily_limit`（0004:210，≥10 拒）、`guard_conversation_daily_limit`（0003:328，≥15 拒）；UTC 日（`date_trunc('day', now())`）；service_role 豁免、管理員不豁免 | 35／10／15，UTC 日 | **完全一致，無需修改**；只改文件文字（DECISIONS.md／TEST_PLAN.md「待產品確認」→已確認） |
| F-14-PAIR | 未實作（0003 註解明載未實作；夾具 C1–C5 等同日多條合法對話） | 每對每日 1 條 | **缺口**：須新增守衛＋測試；實作前須先重設 6 處夾具／測試衝突（見 §4.3） |
| F-09 | `was_accepted` 政策已實作（0003／0004）；authenticated 仍有 reviews INSERT 權限（0007:24 全表授權） | V0.4 前暫停 authenticated reviews INSERT | **缺口**：須新 migration 0013 收回 INSERT；RLS 政策保留為第二層（見 §5） |
| F-18 | `is_admin()` 讀 JWT `app_metadata.is_admin`（0001:26–33，search_path 已鎖定）；管理員政策已實作 | 僅產品所有者本人任管理員 | 無程式差異；缺安全配置流程的執行與記錄（見 §6） |
| F-23 | 伺服器端遮罩已實作（0008 `redact_pii`＋三觸發器，11 號套件 43/43） | 前端提示排 Stage C | 無程式差異；前端任務已登記（C-F23-01～04） |
| SMTP | 未啟用自訂 SMTP（Supabase 內建 2 封／小時，僅 Team 成員） | 開始評估 Resend | 評估完成；最大阻斷為無自有寄件網域（見 §7） |
| CORS | delete-account 回 `Access-Control-Allow-Origin: *`；`Allow-Headers` 缺 `apikey`／`x-client-info`；無 `Vary: Origin` | 公開前收緊 | **缺口**：須改 `index.ts`（白名單反射＋補標頭），屬部署前改動（見 §8） |

## §3 P01 — F-14 限額核對結論（無需修改）

- 三項數字、計數主體（發帖 `author_id`／舉報 `reporter_id`／對話 `initiator_id`）、計數範圍（全部狀態皆計，含已關閉／已下架；無軟刪除排除）、UTC 日邊界（`created_at >= date_trunc('day', now())`，用戶體感為每日 08:00 CST 重置）皆與現有實作一致。
- 並行防護：三守衛皆先取交易級建議鎖（`pg_advisory_xact_lock(20261214, hashtext(uuid))`）再計數；B07-PAR-01（帖子）實測 PASS；舉報／對話並行未直接測試（缺口，見 §10）。
- 刪除後重建：一般使用者無 DELETE 政策，硬刪不可行；軟刪／關閉不釋放額度；身份欄位不可轉移。唯一殘留為 service_role 管理流程硬刪的副作用，非用戶繞過路徑。
- 直接 API 呼叫：觸發器在 DB 層，不論前端／PostgREST／SQL 一律觸發；`force_created_at_now` 使偽造 `created_at` 無效。
- 已知繞過邊界（不屬本次缺陷）：多帳號可倍增額度（無裝置／IP 層限制，V0.3 再處理）；管理員以 authenticated 身份同樣受限。
- 可選硬化（未定案）：以 `(created_at AT TIME ZONE 'UTC')::date` 比對，使 UTC 日邊界不依賴 DB 時區設定。
- 測試缺口：跨日重置只測了帖子（B07-14b），舉報／對話無跨日測試；並行只測了帖子（B07-PAR-01）。
- **舉報限額與安全求助（P01-4）**：舉報 10／日為硬拒絕，schema 內無申訴／緊急求助通道。建議首選方案 S-0（零程式修改）：管理員代提交——用戶經站外聯絡產品所有者，由管理員經 service_role 代建舉報（B07-14e 已證實 service_role 豁免），並在產品內寫明代提交渠道。S-1（溢出佇列）與 S-2（用戶教育）列為備選；不建議按自由文字 `type` 豁免緊急舉報。是否採 S-0 及是否寫入產品說明，待用戶定案。

## §4 P02 — F-14-PAIR 最小實作方案（不自行定案）

### §4.1 推薦的最小實作形狀

- 新 migration 0013（不得就地改 0003，保全已驗證基線 blob）：新增守衛函數 `guard_conversation_pair_daily_limit()`（SECURITY DEFINER、`search_path = public`、service_role 豁免，先取交易級建議鎖再計數，計數 ≥1 即明確拒絕）＋ BEFORE INSERT 觸發器，掛在 `public.conversations` 上，與現有每日 15 條守衛並存、各自獨立判定。
- 計數條件（無向對＋UTC 日）：`((initiator_id = NEW.initiator_id AND owner_id = NEW.owner_id) OR (initiator_id = NEW.owner_id AND owner_id = NEW.initiator_id)) AND created_at >= date_trunc('day', now())`。
- 鎖鍵：新第一鍵（例如 `20261215`，與現有三守衛共用的 `20261214` 區分）＋正規化後的對雜湊（`hashtext(least(a,b)::text || ':' || greatest(a,b)::text)`）；觸發器字母序固定，取鎖順序一致，無死結風險。
- 附帶複合索引 `idx_conversations_pair_created (initiator_id, owner_id, created_at)`（資料量小時非必需，成本低，應一併做）。
- 替代方案（不推薦首選）：生成列＋唯一索引強制——改表結構、須回填既有列，且 `created_at` 由另一觸發器寫入，生成列取值須核對觸發器順序，複雜度高於觸發器方案。

### §4.2 計數規則建議（六問，待用戶定案）

| 問題 | 建議 | 理由／備註 |
|---|---|---|
| A→B 與 B→A 是否共用同一限額 | **雙向共用（無向對共用 1 條／日）** | 保護對象是「這一對關係」；單向計數會被反向再開一條繞過；用戶理解成本最低 |
| pending／accepted／declined／closed 如何計數 | **四種狀態一律計數**（只看當日是否已建立過該對對話列） | 限額計的是「發起」行為；declined／closed 不計會使「被拒→重發」「關閉→重發」無限洗申請。註：conversations 只有 pending／accepted／declined／closed 四種狀態，無 rejected／cancelled（任務書中的 rejected 即 declined，cancelled 以 closed 表達） |
| 重試／取消／刪除／重新發起是否消耗額度 | 被拒重試不消耗（未寫入即不計）；取消不退回；使用者無法硬刪；關閉後同日重發被 pair 限額擋下、次日放行 | 與 F-14 現有語義一致 |
| UTC 跨日及並行 | 沿用 UTC 日（與 F-14 一致，邊界每日 08:00 CST）；並行以建議鎖＋同一交易內計數保證原子性 | 若日後 F-14 改時區，pair 限額須同步改 |
| 是否需要例外 | **首版除 service_role 外無例外**；is_admin 不豁免；申訴走管理員 service_role 代發（操作層，非 DB 例外） | 按狀態的例外（declined 後可重發等）會 reopen 已堵住的繞過路徑；無信用分欄位可作等級例外 |
| 與 15 條上限／既有對話／10 條訊息限制是否衝突 | **無衝突，互為補充** | 兩守衛並存取較嚴者；pair 限額只攔 INSERT，不影響既有對話讀寫與狀態流轉；有 pair 限額後，同一受害者每日至多 1 條對話＝10 條訊息（須先被接受），反比無 pair 限額時的 15 條對話×10 條＝150 條 |

### §4.3 實作前置：基線夾具與測試衝突（須先重設，否則實作即破壞回歸）

關鍵機制：夾具以 service_role 寫入可豁免守衛而建得進去，但計數查詢不分寫入角色——夾具列仍計入 pair 計數，導致其後 tester 身份的同對 INSERT 全數被拒。

| 位置 | 衝突內容 |
|---|---|
| `dbtest/02b-fixtures.sql:40–49` | C1–C5：B→A 同日 5 條（不同帖子） |
| `dbtest/03-rls-tests.sql:148–153`（C6）、`:559–560`（C8） | C6、C8 皆為 tester 身份 B→A（關閉後再申請的合法路徑測試） |
| `dbtest/10-round6c-tests.sql:181–185`（R-99 的 0096） | 0096：tester 身份 B→A，accepted→closed，供 B07-09b 評價測試用 |
| `dbtest/16-b07-tests.sql` B07-14d | U1→U2 同日 15 條（16 篇不同帖子），第 2 條起會被 pair 守衛拒絕 |
| `dbtest/16-b07-tests.sql` B07-09d／09g | U3→U2 同日 2 條（09d 建 0011、09g 建 0013），09g 的建立被拒 |
| `dbtest/16-b07-tests.sql` B07-09f | service_role 寫入，豁免，不受影響 |

最小重設方向：夾具 C1–C5 以 service_role 身份改寫 `created_at` 分散到不同 UTC 日（service_role 豁免 `force_created_at_now`，可自帶日期）；03 的 C6／C8、10 的 0096、16 的 09d／09g／14d 換對、換日或改測 pair 限額本身，逐項決定。**前車之鑑**：tester 身份建立的對話日期無法後移（F-25 觸發器強制 `created_at=now()`），只能換對、不能換日；換日只適用於 service_role 前置列。

### §4.4 待用戶決策的開放問題（10 項）

1. 是否確認雙向共用（A→B 與 B→A 共用 1 條／日）？若否，改為分向計數？
2. 被拒後反向：A→B 被拒後，同日 B→A 是否放行？（首版建議：不放行，嚴格共用；上線後依申訴量再評估。）
3. 未關閉對話的跨日情形：若一對已有昨日建立、至今未關閉的對話，今日向該對另一帖子發起新對話是否允許？（只計「當日建立」則允許；若要「每對同時最多 1 條未關閉」，須另加部分唯一索引，超出本次範圍。）
4. 例外：除 service_role 外，是否設任何例外？（首版建議：無 DB 例外，申訴走管理員 service_role 代發。）
5. 時區：pair 限額沿用 UTC 日（與 F-14 一致），或隨 F-14 日後一併改為 CST／KST 日？（建議與 F-14 綁定，不單獨改。）
6. 錯誤文案：前端向用戶顯示的 pair 限額提示文字（例如「你們今天已發起過一次對話申請，請明天再試」），由誰定稿？（DB 拋錯訊息為「每對使用者每日最多發起 1 條對話」，前端文案另定。）
7. 實作載體：追蹤 migration 新檔（建議）或就地改 0003？（建議追蹤 migration，保全已驗證基線；檔名／編號由協調員定。）
8. 夾具重設授權：是否批准重設 02b／03／10／16 的相關夾具與測試？重設本身即改測試檔，須單獨批准，且重設後須重跑完整回歸驗證無破壞。
9. 上線順序：pair 限額是否與 F-14 確認一併上線，或等 F-14 遠端套用後再以追蹤 migration 上線？（建議後者：F-14 已驗證不動，pair 限額獨立驗證、獨立套用。）
10. 舉報申訴渠道（§3）：是否採 S-0 管理員代提交為正式求助渠道，並在產品內寫明聯絡方式？是否日後評估 S-1 溢出佇列？

## §5 P03 — F-09 評價權限最小安全方案

### §5.1 推薦方案：A——新 migration 收回 `authenticated` 的 reviews INSERT

- 新 migration 0013（不得就地改 0007）：僅含 `revoke insert on public.reviews from authenticated;` 及註解（說明暫停原因 F-09、V0.4 恢復方式、0007 預設授權不影響既有表、RLS 政策保留為第二層）。
- 不動：RLS INSERT 政策（0004:95–112）全文、`was_accepted` 欄位與守衛、全部 4 個 reviews 觸發器、SELECT／UPDATE／DELETE 授權部分、`service_role` 授權。不新增任何生產函數、觸發器、政策、視圖或表。
- 物件計數不變：政策 34、觸發器 60 distinct、函數 40、SECURITY DEFINER 16 皆不變（T-REV-03／R-85 不受影響）。V0.4 恢復只需一句 `grant insert … to authenticated`，RLS 政策與全部守衛零重建、零漂移風險。
- 不採用的方案：B（改 RLS 政策為拒絕——DROP 會使政策數 34→33 且 V0.4 重建有漂移風險；`WITH CHECK (false)` 語義晦澀且防線只剩一層）；C（守衛觸發器擋下——不是邊界控制、新增函數＋觸發器各 1 個、V0.4 須記得拆除）；D（A＋B 或 A＋C 同時做——違反最小，追加的第二道生產機制在暫停期間永遠短路、無法被測試驗證）。

### §5.2 寫入路徑核查：無遺漏

唯一不受控的一般使用者寫入路徑是經 PostgREST／Data API 以 `authenticated` 角色直接 INSERT，收回權限後即在權限層被拒（42501）。其餘路徑或本已拒絕（anon、UPDATE／DELETE 無政策），或刻意保留（`service_role`、匿名化流程），或根本不存在（無 RPC／視圖會寫入 reviews；無任何 SECURITY DEFINER 函數會 INSERT reviews；16 個 SECURITY DEFINER 中觸及 reviews 者僅 2 個且皆非 INSERT：`mask_contact_on_write` 只轉換當筆 body、`anonymize_user` 只 UPDATE 匿名化）。

### §5.3 最大陷阱：本地 `tester` 角色有獨立 CRUD 授權

本地測試以獨立角色 `tester` 執行（`dbtest/00-setup.sql:11-12` 建角色，`:100-101` 授予全部 public 表 CRUD；`dbtest/00b-grants.sql` 再次授予）。`tester` 不是 `authenticated` 的成員，生產 migration 的 `REVOKE … FROM authenticated` 對它完全無效。**若只做 0013 不動測試，本地既有測試仍會全部照舊 PASS，套件無法驗證暫停是否生效——本地 307/307 會是假綠燈。** 必須同時做兩件測試側的事（皆不動生產邏輯）：(a) 在 `dbtest/00b-grants.sql` 鏡像收回 `tester` 的 reviews INSERT（`revoke insert on public.reviews from tester;`，加註解說明為生產 0013 的鏡像）；(b) 新增真實 `authenticated` 角色探針測試（仿 G-12 模式，見 §10 G-17～G-20）。另：0007 的 `alter default privileges` 只對未來新建的表生效，不會恢復已存在 reviews 表的已收回權限（須寫入 0013 註解）；未來 migration 若重跑 `grant … on all tables` 會悄悄恢復，須以常駐探針測試防範。

### §5.4 保留的資料結構及安全保護（全部保留，不得刪除或放寬）

- 表結構：`reviews` 本體、UNIQUE (conversation_id, reviewer_id)、CHECK stars 1–5、CHECK reviewer ≠ reviewee、外鍵 ON DELETE RESTRICT、0008 放寬 reviewer／reviewee 可空＋`anonymized_at`。
- 讀取政策 `USING (true)` 保留——暫停只停寫入，不停讀取；歷史評價繼續公開可讀。**不刪除任何歷史評價**（不 DELETE／TRUNCATE／DROP TABLE、不刪列）。
- INSERT 政策（0004:95–112）保留全文，V0.4 恢復即用；`was_accepted` 防線保留（B07-09c／09d／09f 完全不受影響）。
- 4 個觸發器保留：`trg_reviews_updated_at`、`trg_reviews_force_created_at`（F-25）、`trg_reviews_mask_contact`（F-08）、`trg_reviews_guard_deletion`（S0-L5）。
- 暫停期間的管理寫入走 `service_role`（與現行 R-101 豁免一致）；不得為此臨時恢復 `authenticated` INSERT。

### §5.5 受影響測試（17 項，無一項單純刪除斷言）

| 分類 | 測試 |
|---|---|
| 改為暫停期否定測試（4 項＋2 段） | R-50、R-53、R-99、B07-09b；R-102 reviews 段、B07-09e 後半（拆分改寫） |
| 保留否定方向，拒絕層級改為權限層（4 項） | R-52、R-54、B07-09a、B07-09g（註解須更新：`was_accepted` 邏輯本身由 V0.4 驗收再驗） |
| 改寫分流至 `service_role` 對照（3 項） | R-51（唯一約束覆蓋移交 R-51-SR）、R-82（遮罩覆蓋移交 R-82-SR）、R-83（正常寫入覆蓋移交 R-83-SR） |
| 完全保留（4 項＋S0 組） | R-101、B07-09c／09d／09f、06 S0 全組、G-01～G-09、R-85 |

新增測試：F09-PAUSE-01（真實 `authenticated` 角色探針：`has_table_privilege('authenticated', 'public.reviews', 'INSERT') = false`＋實際 INSERT 報權限錯誤＋SELECT 仍可讀）、F09-PAUSE-02（`tester` 鏡像收回生效證明）、R-51-SR／R-82-SR／R-83-SR（`service_role` 對照）。原預期版本須登記為「V0.4 驗收測試」（R-50／R-53、R-51、R-52、R-82／R-83、R-99、R-102、B07-09b、B07-09e），暫停期間不以原預期執行、不刪除、不改寫成永久否定測試。V0.4 恢復步驟：新 migration 還原 GRANT → 移除 00b 鏡像 → F09-PAUSE-01 預期翻轉 → 恢復原預期並完整回歸 → 特別重跑 R-52／B07-09a／B07-09g 確認拒絕回到 RLS 層。

**重要分層提醒（回歸計畫 §0.3）**：本地測試 harness 有兩個層次——政策層（`tester` 角色，授權獨立於 0007，測 RLS／守衛）與授權層（真實 `anon`／`authenticated` 角色，05／08 號套件的 G 系列，測 GRANT／REVOKE）。`REVOKE INSERT ON public.reviews FROM authenticated` **不會改變任何 tester 執行的測試結果**。因此政策層測試（R-50／R-51／R-53／R-54、R-82、R-99／R-102、B07-09a～09g）須保留原預期（只加註解標示層次），授權層新增 G-17～G-20（見 §10）。執行 Agent 動手前須逐檔核對各測試段落的 `\c`／`\connect` 角色，不得憑推測改預期。**不得把 tester 執行的 R-50／B07-09b 等「成功寫入」結果寫成「使用者可以評價」**。

## §6 P04 — F-18 單一管理員安全配置流程／F-23 Stage C 任務登記

### §6.1 F-18：`is_admin()` 機制與配置流程

- 機制：`is_admin()`（0001:26–33）讀取呼叫者 JWT 內 `app_metadata.is_admin`，缺失或非真值回 `false`；`app_metadata` 使用者自己改不到，只有持有 service_role 金鑰者（經 Dashboard 或 Admin API）才能設定；函數為純 SQL、STABLE、非 SECURITY DEFINER、`search_path = public` 已鎖定。
- 管理員可動用權限：讀全部舉報佇列、更新舉報狀態（守衛只准改狀態／處理資訊欄位）、讀 `audit_log`（僅 SELECT）、讀寫 `retention_exceptions`、讀 `retention_cleanup_runs`、呼叫 `log_retention_exception_change`。
- 邊界：以 `postgres` 身份在 Dashboard SQL Editor 執行的操作沒有 JWT，會被守衛擋下——管理員日常操作須走 Data API＋管理員 JWT，或經 service_role 金鑰；SQL Editor 不是管理員操作入口。管理員權限 ≠ service_role：帳號匿名化、刪 Auth 帳號、刪頭像檔案仍只由 service_role／A02 Edge Function 執行。
- 推薦方式：Supabase Dashboard 手動設定（首選）——不須在本機或任何文件中接觸 service_role 金鑰；單一管理員、一次性操作，手動成本最低。備選 Admin API（`updateUserById` 設 `app_metadata.is_admin = true`）僅在需批次／程式化操作時使用，且須以服務端環境變數傳金鑰、事後清除指令歷史。**不推薦以 SQL 直接改 `auth.users.raw_app_meta_data`**（繞過 Auth 層、無驗證、易誤寫 JSON）。
- 步驟：前置確認（0001–0012 已套用、目標帳號已註冊可登入、執行者持有 Dashboard 存取權）→ Dashboard → Authentication → Users → 編輯 `app_metadata` 加入 `"is_admin": true`（保留既有欄位，不得覆寫整個 `app_metadata`）→ 目標帳號**重新登入**取得新 JWT（舊 JWT 在過期前仍無管理員標誌，屬預期）→ 驗證（管理員可讀舉報佇列／改狀態／讀 `audit_log`；改舉報 `detail`／`reporter_id` 應被拒；普通帳號對照只能看到自己的舉報、`audit_log` 被拒）→ 記錄三處（service_role 寫入 `audit_log` 的授權事件，`target_id` 為假名化識別碼，不得寫原始 UUID；DECISIONS.md F-18 條目補 dated 備註；HANDOFF.md 或安全配置紀錄留存「現任管理員」條目）。
- 定期核查（每月一次；公開內測／正式公開前加做一次；授權變更後立即做；懷疑外洩時立即做）：誰是管理員（恰為 1 人，即產品所有者本人）、管理員能做什麼（正向）、管理員不能做什麼（邊界）、非管理員仍被拒（對照）、異常授權發現、帳號狀態、測試帳號清理（遠端驗證用的臨時測試管理員標誌須移除）。
- 撤銷：Dashboard 移除標誌（改 `false` 或刪鍵）→ **立即撤銷該帳號全部工作階段**（Admin API `signOut` 全部 session／refresh token，不可省略，否則舊 JWT 在過期前仍帶管理員標誌）→ 驗證撤銷成功 → 記錄（`audit_log` 的 `admin_revoked` 事件＋DECISIONS.md 備註＋更新現任管理員紀錄）。緊急情況（懷疑憑證外洩）：立即撤銷標誌＋工作階段，核查 `audit_log` 的管理員操作，如外洩及於 service_role 金鑰則按專案金鑰輪換流程更換，必要時暫停舉報處理佇列的新處置。
- 風險提醒：單點風險（僅一人，若帳號無法登入則舉報無人處理；緩解為確保郵箱與密碼重設通道有效、將緊急聯絡人／備援管理員人選寫入安全配置紀錄、新增第二名管理員須使用者另行批准）；憑證外洩（外洩者可讀全部舉報、讀 `audit_log`、改舉報狀態、讀寫保留例外；不能刪帳號／改舉報原始內容／寫入 `audit_log`）；誤授權風險（標誌須寫 `app_metadata` 而非使用者可改的 `user_metadata`；不得覆寫整個 `app_metadata`）；死碼風險（若從未授予任何管理員，`is_admin()` 政策即為死碼，正式公開前必須完成授予＋驗證）。

### §6.2 F-23：Stage C 任務登記（C-F23-01～04，本輪不改前端）

| 任務 | 優先級 | 依賴 | 驗收要點 |
|---|---|---|---|
| C-F23-01 遮罩提示 | P1 | A03 前端；伺服器端遮罩已實作（0008） | 8 個欄位（發帖 title／body／venue／meet_where／meet_time、評價 body、個人檔案 nickname／bio）皆有提示；含聯絡方式的內容提示正確出現，不含者不誤提示；送出後提示與實際儲存值一致；不以 CSS 隱藏原文實作 |
| C-F23-02 誤判說明 | P1 | C-F23-01 文案；`11-f23-tests.sql` 實測行為 | 文案涵蓋正常遮罩／已知誤判（D2：8 位 5／6／9 開頭數字會被當香港電話遮罩，必須主動告知）／已知漏判（LIM-01 帶空格手機、LIM-02／02X 緊鄰雙電話第二支不遮罩，best-effort，不宣稱絕無 PII）；給出迴避方式（空格／橫線分段或改放非公開私訊）；不含「絕對安全」「完全匿名」等過度承諾 |
| C-F23-03 使用者修正／申訴 | P2 | C-F23-01 入口；`reports` 佇列（0004 已實作）；完整申訴介面另立任務（S0-L1） | 使用者可從遮罩提示到達修正／申訴入口（不多於兩次點擊）；自行修正後重送，正確分段的數字不再被遮罩；申訴送出後管理員可在 `reports` 佇列看到，處理狀態對申訴人可見；修正／申訴流程不繞過已發布帖子改動重審（F-04） |
| C-F23-04 多語言體驗 | P2 | C-F23-01～03 文案；產品語言定案（簡／繁） | 中／英／韓三語下提示、說明、入口文案皆完整且語意一致；藝人名稱（中／韓／英）、多語言暱稱、粉絲用語、`D+96`、生日皆不觸發提示；三語句中夾帶手機／郵箱皆正確觸發提示且提示語言與介面語言一致；`[已移除的聯絡方式]` 標記按介面語言有解釋 |

待用戶／產品確認：提示時機定案（送出前即時預檢、送出後比對回傳值，或兩者並行，建議並行）；產品語言定案（中文用簡體或繁體）；完整申訴介面是否與 C-F23-03 同批做，或另立 Stage C 任務。

## §7 P05 — Resend SMTP 唯讀評估結論

> 查閱日期 2026-12-03，全部為官方文件（Resend／Supabase 官方文件）；無法從官方文件確認者一律標示「未確認」，不推測。禁止購買、註冊、修改 DNS、建立金鑰、發送郵件或修改任何 Supabase 設定。

- **免費額度**：Resend Free 每月 3,000 封、每日 100 封（UTC 日）；超額只停發、不扣費（無超額付費機制）。
- **SMTP 參數**：`smtp.resend.com`，埠 465／587，Username `resend`，Password ＝ API key；Supabase 官方列 Resend 為相容的 Custom SMTP 供應商。
- **最大阻斷：CHASING 目前沒有自有寄件網域**。未驗證網域只能寄給 Resend 帳號本人（否則 403）；階段一測試須用 `onboarding@resend.dev` 只寄本人。網域驗證（SPF／DKIM／DMARC）為第二階段，待網域確定後再做。
- **Supabase 限流**：內建寄件服務 2 封／小時（僅 Team 成員、不可作生產用途）；Custom SMTP 起始 30 封／小時；每用戶 60 秒冷卻。
- **金鑰安全是最大操作風險**：SMTP 密碼就是同一支 API key，持有人可用該 key 經 SMTP 與 REST API 寄信；應使用「Sending access」並限定單一網域，存放於伺服器端環境變數／密碼管理器，絕不進前端程式碼或 Git。
- **未確認事項共 14 項（U-01～U-14）**：DKIM／SPF／MX 記錄確切值、DMARC 政策值、Supabase SMTP 客戶端加密方式與建議埠號、Management API 設定 Custom SMTP 的欄位名稱、SMTP 失敗重試政策、失敗錯誤呈現方式、API key 是否僅顯示一次、定期輪換週期、API key 是否有到期日、Supabase 端 `smtp_pass` 儲存與加密方式、`suppressed@resend.dev` 是否支援 `+` 標籤、Resend SMTP 寄送是否計入每秒 10 請求的 API 限流、備用 SMTP 服務價格與免費額度、內建寄件 2 封／小時是否可能變動（官方明言可能隨時變動）。
- **測試方法（未執行）**：以免費額度測一封驗證信＋一封重設信（階段一只寄本人）；失敗處理與回退方案見 `sec07/p05.md` §7。**T-V02-13 維持 BLOCKED**，真實郵件驗證待使用者操作；Supabase SMTP 設定本輪不得改。

## §8 P06 — CORS 評估結論

- **現況**：delete-account（`supabase/functions/delete-account/index.ts`，唯一 Edge Function）全部回應（含錯誤回應）皆帶 `Access-Control-Allow-Origin: *`；OPTIONS 預檢有處理（204，位置正確，在驗證之前）；**未設 `Vary: Origin`**；`Access-Control-Allow-Headers` 只有 `authorization, content-type`，**缺 `apikey`、`x-client-info`**——對照 Supabase 官方 Edge Functions CORS 範本，這兩項是 supabase-js 實際會送的標頭，**真實瀏覽器經 supabase-js 呼叫時預檢可能失敗**；本機 mock 測試只送 `Content-Type`＋`Authorization`，35/35 PASS 覆蓋不到此缺口，**須在遠端驗收（T-V02-03）以真實瀏覽器驗證**。
- **風險評級：低**。CORS `*` 本身對本端點的實質風險為低：刪除須有效 JWT＋10 分鐘內再驗證；CORS 放行的是「瀏覽器准許讀回應」，不是「伺服器准許操作」；localStorage 的 token 受同源政策保護，其他來源網站拿不到受害者 token。真正的 token 風險在 XSS，不在 CORS。收緊屬縱深防禦＋落實使用者已批准的公開前要求，不是堵住正在發生的漏洞。
- **設計文件缺席**：`A02-EDGE-FUNCTION.md` 全文零處提及 CORS；`DECISIONS.md` 全文零處提及 CORS；任務所指「D005 相關段落」經核查與 CORS 無關——D005 是聯絡方式打碼，CORS 收緊是本次新立的獨立事項，D005 不可引用為 CORS 依據。
- **公開前最小修正方案（本輪不修改程式碼）**：只改 `supabase/functions/delete-account/index.ts` 一檔——`jsonResponse()` 與 OPTIONS 分支改為白名單反射＋補 `Vary: Origin`，OPTIONS 另補 `Access-Control-Max-Age`；檔案頂部新增 `ALLOWED_ORIGINS` 常數（或由 Edge Function Secrets 的 `ALLOWED_ORIGINS` 環境變數讀取，推薦程式碼常數為主）。白名單：`https://laicheukwan.github.io`（精確比對）＋ `http://localhost:<任意埠>`／`http://127.0.0.1:<任意埠>`（前綴比對，推薦）＋ 未來 `https://chasing4u.com`（啟用自訂網域時才加）；**不加入 `null`（`file://`）、不加入 `*`**。標頭：`Allow-Origin` 為白名單內反射該 Origin、白名單外不回此標頭；`Allow-Headers: authorization, x-client-info, apikey, content-type`；`Allow-Methods: POST, OPTIONS`；全部回應皆帶 `Vary: Origin`；不設 `Allow-Credentials`（維持現況，不用 cookie 驗證）。實作要點：無 `Origin` 標頭的請求（curl／伺服器對伺服器）不走 CORS 邏輯、不得因缺 Origin 而拒絕；錯誤回應必須走同一組 CORS 標頭產生邏輯（現況已是單一路徑）；OPTIONS 維持在 handler 最開頭；比對用精確字串比對＋`startsWith`，不要用 `includes()` 或寬鬆正則。
- **其他端點**：Supabase Data API／Auth／Storage／Realtime 的 CORS 由平台統一回 `*`，**Dashboard 沒有開關可收緊**，該處安全只能靠 RLS／JWT／Storage 政策，不得誤以為 CORS 能擋。Storage 公開讀取（`avatars` 公開 bucket）屬產品設計，非 CORS 問題。
- **驗證方式（部署後，皆為 REMOTE TEST REQUIRED）**：curl 預檢測試（正式來源反射、本機來源反射、非允許來源無 `Allow-Origin`、`file://` 無 `Allow-Origin`）＋ 真實瀏覽器測試（T-V02-03 端到端內，GitHub Pages 正式站以 supabase-js 呼叫）＋ 錯誤回應帶標頭測試；mock 測試建議補一項預檢帶 `apikey`／`x-client-info` 的案例。**CORS 不得替代身分驗證**：curl／Postman／非瀏覽器客戶端仍可直接呼叫端點（`Origin` 可任意偽造）。
- 待協調員決定：白名單本機來源採前綴比對（A，建議）或明確列出常用埠（B，須先確認前端常用開發埠）；白名單放程式碼常數或 Edge Function Secrets 環境變數（建議程式碼常數）；修正屬部署前改動，須與 delete-account 部署同一批（或先於部署）執行，部署本身仍待使用者批准。

## §9 P07 — Mac 遠端預檢文件核查結論

> 核查檔案：`supabase/REMOTE_APPLY.md`、`branch/ROLLBACK.md`。核查方法：本機 CLI 3.5.0 `--help`（`supabase --help`、`db dump --help`、`db push --help`、`link --help`，只跑 `--help`，未連遠端、未執行任何 db／link 指令）＋ Supabase CLI 官方參考文件＋本機唯讀核對。核查結果：**旗標全部屬實**（`db dump --remote`／`--dry-run`／`--role-only`／`--data-only`／`--use-copy`／`-f`、`db push --remote`／`--dry-run`、`link --project-ref` 皆真實存在；預設目標皆為本機，`link` 除外；`--help` 中無已棄用旗標；`--db-url` 已不在 `--help` 中；`link` 無 `--password` 旗標，密碼只能互動輸入）；RA 開頭 12 個 migration SHA 與本地檔案 12/12 一致；本專案無 `roles.sql`／`seed.sql`／`config.toml`，RA §5「預期只列 12 個 migration」正確。

### §9.1 問題總覽（按嚴重度）

| 編號 | 嚴重度 | 問題 |
|---|---|---|
| P07-04-a | 高 | 兩檔皆把 `sslmode=require` 列為預設，`verify-full` 列為可選，與「維持 verify-full、不降低 TLS 驗證」的規則直接衝突 |
| P07-05-a | 高 | RA §4.3／RB 方法 A 首選範例把密碼寫進連線字串（進 shell 歷史與處理程序清單） |
| P07-07-a | 高 | 兩檔皆無備份檔 SHA-256 校驗 |
| P07-07-b | 高 | RA §4.2 試還原步驟用單一檔名，與三檔寫法脫節 |
| P07-07-c | 高 | 試還原在 Mac 上可能 BLOCKED（無本機伺服器），指引只寫「先跳過」 |
| P07-08-a | 高 | 無禁止未批准 Dashboard 手動套用的警告；備選路徑繞過全部安全控制 |
| P07-08-b | 高 | Dashboard 套用後歷史表缺口的後果未寫明 |
| P07-09-a | 高 | RA 把未經證實的「dry-run 不寫入」寫成既定事實 |
| P07-10-a | 高 | 缺預檢基準重新鎖定規則 |
| P07-01-a | 中 | RA §5 確認提示「預設為 No」未獲 `--help` 支持 |
| P07-01-b | 中 | 兩檔皆未提及 `link --skip-pooler`，與自身 pooler 規則留缺口 |
| P07-02-a | 中 | link 與探針順序未明文 |
| P07-03-a | 中 | 主／備份方法標示兩檔不一致；RA 把未裁定的 CLI 路徑列為首選 |
| P07-04-b | 中 | `verify-full` 的 CA 憑證下載路徑未經 Mac 驗證 |
| P07-05-b | 中 | `PGPASSWORD` 建議不完整（打在指令列上亦入歷史） |
| P07-05-c | 中 | RB 方法 B `--remote="$SUPABASE_DB_URL"` 環境變數寫法有同樣漏洞 |
| P07-05-d | 中 | 探針／dry-run 輸出貼給助理前無遮蔽檢查 |
| P07-06-a | 中 | Storage bucket 設定快照無可執行步驟 |
| P07-06-b | 中 | 平台設定備份只有原則、無清單 |
| P07-07-d | 中 | CLI 三檔試還原從未演練，預期錯誤未列 |
| P07-07-e | 中 | `grep -c supabase_migrations` 預期值為推測 |
| P07-01-c | 低 | RA 未明寫本輪 Vault 為無操作 |
| P07-01-d | 低 | token 權限範圍（`database_write` 等）未提 |
| P07-03-b | 低 | 探針前置條件未要求記錄 |
| P07-04-c | 低 | CLI 路徑 TLS 未說明 |
| P07-05-e | 低 | RA §8.1 金鑰留痕不可抹除未明寫 |
| P07-07-f | 低 | 角色檔內容預期未寫 |
| 附記-1 | 中 | RB §2.1 中 0007 與 0008 皆寫「須最後執行」，措辭矛盾 |
| 附記-2 | 中 | `.sha` 附檔與現行檔案內容不符；HEAD 未能於本機驗證（協調員已以 `git ls-remote`＋淺 clone diff 核對：本地 7 份文件與 GitHub HEAD `cfa4b438` 內容一致，見 §9.3） |
| 附記-3 | 低 | `head -20` 標頭預期未區分 CLI 與原生檔 |
| 附記-4 | 低 | Q4 報錯說明重複句 |

### §9.2 本輪已套用的修正（寫入 REMOTE_APPLY.md／ROLLBACK.md）

- **TLS（P07-04）**：全部原生連線字串範例改為 `sslmode=verify-full&sslrootcert=<專案 CA 憑證路徑>`，**不得降為 `sslmode=require`**；TLS 段落改寫為強制 verify-full；新增 Mac 探針須先確認 Dashboard CA 下載入口仍存在（若無，先停下回報，不得自行改用 `require`）；新增 CLI 路徑 TLS 由 CLI 自行處理的說明。
- **密碼（P07-05）**：全部範例改為不含密碼的寫法（pg_dump 互動提示輸入）；新增「絕對不要把密碼寫進指令」段落（含 `read -s PGPASSWORD` 用法與用後 `unset PGPASSWORD`）；`--remote=<url>` 方式改以 `read -s` 讀入；探針／dry-run 輸出貼給助理前須先遮蔽檢查；§8.1 補「Dashboard 查詢歷史無法由使用者抹除」。
- **主／備對調（P07-03）**：RA §4.1 改為「待探針裁定，暫不列為首選」，§4.3 原生 pg_dump 改為目前首選；指令速查表相應改寫；RB 方法 B 加註待定路徑說明與裁定規則。
- **順序（P07-02）**：明文「先完成第 3 步 link，再跑探針」，附四點理由；RB 方法一同步改寫（link → dump 探針 → push dry-run → 真正套用；原生 pg_dump 不須 link，可在 link 卡住時獨立執行）。
- **確認提示與 Vault（P07-01）**：RA §5「預設為 No」改為「確切措辭與預設答案未獲 `--help` 證實，待 Mac 探針記錄」；新增 link 連線方式待探針確認（`--skip-pooler` 缺口）；新增探針記錄要求（`database_write` 等 scope 報錯不要誤判為密碼錯誤）；明寫本輪 Vault 為無操作。
- **備份範圍（P07-06）**：新增「套用前設定快照」段落（Storage bucket 設定唯讀查詢＋平台設定逐頁抄錄清單，只記名稱／開關／數字，不抄金鑰本身）；RA §4.3 加 `-F c` 備選寫法，對齊停止點。
- **完整性（P07-07）**：新增 SHA-256 校驗步驟（每個備份檔都要做，第二份拷貝後比對、還原前再驗）；§4.2 試還原改寫為三檔（roles → schema → data）順序還原＋政策計數；試還原在 Mac 上若無本機伺服器即為 BLOCKED，須在停止點註明「試還原 BLOCKED，備份未經還原驗證」，不得寫成「試還原通過」；§4.2 第 3 步拆分三檔 grep 預期＋角色檔預期（近空，非平台角色的 `CREATE ROLE` 先停下回報）＋`supabase_migrations` 改為「未確認，待 Mac 探針記錄」；§4.4 補 CLI 三檔重演要求。
- **Dashboard 手動套用（P07-08）**：RA §5 備選段落與 RB §2.1 方法二皆改寫為「須同等批准，禁止擅自手動套用」——CLI 預演跑不起來時先停下回報，不得自行改走 Dashboard；經批准改走 Dashboard 後，絕對不要再跑 `db push`（會認定 12 個 migration 皆未套用而重報錯），後續修正一律以前向修復 migration、經同一批准流程執行；RB §4.1 第 5 條補歷史缺口後果；RA 停止點新增未經批准未在 Dashboard 執行 migration 的勾選項。
- **dry-run 寫入（P07-09）**：RA §5「dry-run 雖不寫入」改寫為「是否寫入遠端，未確認，待 Mac 探針」；RA §4.1 探針段落「唯讀探針」改寫；新增「dry-run 寫入探針」小節（首次執行 dry-run 時必做：執行前記下 Q4，執行後重查 Q4 比對，兩者一致方可認定無寫入；Q4 多出任何列或 Q1 表數有變，立即停下回報）；RB 方法一補同款未確認說明。
- **預檢基準鎖定（P07-10）**：RA 開頭新增「預檢基準鎖定規則」段落、RB §0 新增第 5 條、RA §5 停止點新增基準有效勾選項——若政策定案須修改任何 migration 檔案，預檢基準即失效：須待新版 migration 在本機完成完整回歸驗收後，由協調員重新核對 SHA、重算物件預期值並更新兩份文件，重新鎖定基準並註明新 HEAD，方可執行 link／備份／dry-run／套用；基準鎖定前 Mac 端不得依舊版指引執行任何步驟；以舊版 migration 為準的備份與 dry-run 輸出一律作廢重做。僅改文件文字（不改 migration 內容）不觸發本規則。
- **附記修正**：RB §2.1 第 7 列改為「故須在 0001–0006 之後執行」、第 8 列改為「須在 0001–0007 之後執行」；RA §4.2 第 2 步 `head -20` 預期補「標頭不同但檔案非空且 grep 數字符合時，先記錄標頭原文交給助理判斷」；RA §6.3 末刪除與 §6.2 重複的 Q4 報錯說明句。

### §9.3 待 Mac 探針的未確認事項（共 6 處，不得以推測填補）

1. `db push --dry-run` 是否寫入 migration metadata／Vault（P07-09-a）。
2. `db dump --remote --dry-run` 是否寫入遠端（P07-09）。
3. push 確認提示的確切措辭與預設答案（P07-01-a）。
4. link 預設連線是否為 6543 Transaction pooler（P07-01-b）。
5. CLI schema dump 是否含 `supabase_migrations`（P07-07-e）。
6. Dashboard CA 憑證下載入口是否仍存在（P07-04-b）。

### §9.4 附記：`.sha` 附檔與現行檔案內容不符

- `supabase/REMOTE_APPLY.md.sha` 與 `branch/ROLLBACK.md.sha` 所載雜湊與現行檔案內容不符（P07 附記-2）。協調員已核對：本地 7 份待更新文件（DECISIONS.md、TODO_LIST.md、HANDOFF.md、TEST_PLAN.md、CHANGELOG.md、ROLLBACK.md、supabase/REMOTE_APPLY.md）與 GitHub HEAD `cfa4b438` 內容一致（淺 clone diff，2026-12-03）；`.sha` 檔所載為更早版本的雜湊，屬陳舊殘留，與現行檔案版本無關。
- 本輪已為本次改動的 7 份文件重新產生 `.sha`（SHA-256，格式與既有檔案一致）；其餘文件的 `.sha` 仍為陳舊值，留待下輪統一刷新或隨該文件下次改動時刷新，不得以 `.sha` 檔作為版本核對依據——版本核對以 `git ls-remote`／GitHub 檔案內容為準。

## §10 回歸測試計畫（只提出計畫，不提前實作）

### §10.1 基線與前提

- Final QA 基線：PostgreSQL 307/307（三輪）、原始基線 126/126、Deno check PASS、Edge Function 35/35、獨立探針 6/6；物件計數：表 18（RLS 全開）、政策 30 public＋4 storage、觸發器 60 distinct（85 event 列）、函數 40、索引 49、外鍵 29、SECURITY DEFINER 16。
- **前提（P-04）**：本計畫制定時，DECISIONS.md／TEST_PLAN.md 尚未登記本輪批准；協調員已於本輪先行登記（見 §1），實作方可開工。

### §10.2 測試總表（保留／修改／新增）

- **保留（預期不變，直接重跑）**：T-A06-01～06、T-OFF-01～07、R-01～R-49（除 R-50～R-54 外）、R-55～R-70、R-71～R-81、R-83～R-84、R-86～R-101、G-01～G-16、S0-00～S0-08、F23-01～36＋LIM-01／02＋B06-01～05（43/43）、B01-01～14（39/39）、B02-01～21（23/23）、B04-01～29＋PAR-01／02（29/29＋2/2）、B05-01～19（19/19）、B07-09c／09d／09f、B07-10a～10j、B07-14a～14e、B07-18a～18e、B07-PAR-01、04-concurrency／b02-race／b04-concurrency、Edge Function 35/35＋Deno check；T-V02-01～14、T-V03-01～05、T-V04-01～04、T-A01-03、T-BKP-01、T-REV-15／17／20 維持 BLOCKED／NOT RUN。
- **修改**：R-85（SECURITY DEFINER 清單 16→**17**，新增 `guard_conversation_pair_daily_limit`）；T-REV-03 物件計數（函數 40→**41**、觸發器 60→**61** distinct、85→**86** event 列，其餘不變，須以最終全量重建實測為準，不得照抄）；R-50／R-51／R-53／R-54、R-82、R-99／R-102、B07-09a／09b／09e／09g——**預期不變**，只加檔頭／行內註解標示「政策層（tester 角色）」，明確本測試驗證政策與守衛，不驗證 authenticated 表級授權，授權層見新增 G-17～G-20（§5.5 的分層說明）；B07-09b 另加註 D-FINALQA-01 選項 A；T-REV-12（F-09 定案登記）、T-REV-16（F-14 定案登記＋pair 限額改為「0013 實作」）、16 號檔頭註解、T-REV-11（F-23 前端提示排 Stage C，D2 使用者須知仍待傳達）為文件更新。
- **新增**：B07-14f（同對同日第 2 條被拒）、B07-14g（跨日重置）、B07-14h（不同對隔離）、B07-14i（反向是否計為同一對，條件式，依 P-01 決策而定）、B07-14j（service_role 豁免）、B07-PAR-02（F-14-PAIR 並行，雙向／同向並行只成功 1 條）；G-17（authenticated INSERT reviews → 42501）、G-18（anon INSERT reviews → 42501）、G-19（service_role INSERT reviews 成功，事後清理測試列）、G-20（公開讀不變）；T-F18-REMOTE-01（遠端核查，NOT RUN）、T-F23-FE-01（瀏覽器，NOT RUN，待 Stage C）、T-CORS-01（公開前手動核查，NOT RUN）、T-SMTP-EVAL-01／02（BLOCKED，待使用者操作）；順序探針重跑（baseline-last 仍預期 301/307，與 Final QA 一致）。
- **預計測試總數**：307＋5＋1＋4 ＝ **317 項**可執行 PG 測試（R-85 為修改項，不另計）；另 T-F18-REMOTE-01、T-F23-FE-01、T-CORS-01、T-SMTP-EVAL-01／02 為 NOT RUN／BLOCKED，不計入 317。完整回歸目標為 **317／317**，三輪（標準、重複、反序 13→12→11）皆同；基線 126／126 須全數保留。

### §10.3 新舊對照（政策導致預期改變者）

- **F-09**：終端使用者（authenticated）寫評價由「對話 accepted→closed 且為參與者時 INSERT 成功」改為「一律 42501 權限拒絕，未寫入」（新增 G-17）；假評價／重複評價／非參與者評價的拒絕層改為授權層 42501（先於政策）；`was_accepted` 政策本身保留，不刪除、不放寬，政策層測試全部保留原預期；service_role 寫評價保留（新增 G-19）；公開讀評價不變（新增 G-20）；V0.4 重新開放時僅須 `GRANT INSERT` 還原，政策層測試無須重寫，重新開放當輪須把 G-17 改回「成功寫入」預期並完整重跑 317 項。**未削弱的理由**：REVOKE 是加嚴不是放寬；`was_accepted` 政策與全部 11 項政策層測試原樣保留；新增授權層測試覆蓋暫停本身的四個面，覆蓋只增不減。
- **B07-09b（D-FINALQA-01 選項 A ＋ F-09 的交互）**：測試本體（tester 角色）不變，仍為寫入 1 列 PASS；測試語義改為「`was_accepted` 政策允許此寫入」，終端使用者語義已暫停（G-17），不得引用 B07-09b 證明使用者可評價；順序依賴不變（基線後置探針仍預期 FAIL）。
- **F-14**：B07-14a～14e、B07-PAR-01 預期完全不變，只改狀態為已批准。
- **D-FINALQA-01**：支援順序三輪目標改為 317/317；基線後置探針仍預期 301/307、同 6 項 FAIL，此為不支援順序的既有限制，不是回歸，不得為使其變綠而改測試或改實作。
- **R-85 與物件計數**：SECURITY DEFINER 16→17（＋`guard_conversation_pair_daily_limit`）；函數 40→41；觸發器 60／85→61／86；其餘不變（0013 不新增表／政策／索引／外鍵；REVOKE 不產生物件）。
- **無預期改變的政策**：F-23（11 號套件 43/43 不變；新增 T-F23-FE-01，NOT RUN）、F-18（B07-18a～18e 不變；新增 T-F18-REMOTE-01，NOT RUN）、SMTP（無 DB 測試改動；T-V02-13 維持 BLOCKED；新增 T-SMTP-EVAL-01／02）、CORS（無 DB 測試改動；新增 T-CORS-01，NOT RUN）。

### §10.4 Migration 評估：新增 0013 vs 修訂既有 0001–0012

**建議：新增 migration 0013**（`supabase/migrations/20261202000013_pair_limit_reviews_pause.sql`，檔名由執行 Agent 依既有命名慣例定），內容：(1) F-14-PAIR 守衛函數＋觸發器；(2) F-09 `REVOKE INSERT ON public.reviews FROM authenticated;`（附繁體中文註解：V0.4 前暫停，重新開放時以 GRANT 還原；`was_accepted` 政策保留）；(3) 檔頭註解載明決策編號（F-14-PAIR、F-09）、批准日期、回滾方式（DROP TRIGGER／FUNCTION＋GRANT 還原）。不動 0001–0012 任一檔案；不動 0007 的 `alter default privileges`。

| 維度 | A. 新增 0013（建議） | B. 修訂既有 migration |
|---|---|---|
| 可追溯性 | 優：政策變更有獨立 dated migration；Final QA 的 12 份 migration blob SHA 保持有效 | 差：改寫已驗證檔案，須更新全部 blob SHA 記錄；事後難區分基線與變更 |
| 回歸成本 | 低：基線 307 項仍以 0001–0012＋0013 重建驗證；舊證據繼續有效 | 高：0003／0004／0007 一改，Final QA 的 307/307 證據即失效，須重建完整基線並重新登記全部 SHA |
| 部署風險 | 低：0013 可隨 0001–0012 一同首次套用（尚未遠端套用，無既有資料要遷移）；失敗時可單獨回滾 0013 | 中：失去「已驗證 blob＝將套用 blob」的對應關係 |
| 遠端套用文件影響 | 小：REMOTE_APPLY.md 只須在套用清單加 0013 一檔 | 大：dry-run 預期檔數、blob SHA 核對表、回滾手冊皆須重寫 |

**決策點（須協調員／使用者定案，本計畫不自行定案）**：M-01 採方案 A 或 B（建議 A）；M-02 0013 是否與 0001–0012 同批首次遠端套用，抑或先套用 0001–0012、0013 另批（dry-run 預期檔數不同，須先定）；M-03 F-09 以 REVOKE 實作，抑或改 0004 政策（建議 REVOKE；若選政策改法，G-17 設計與 §10.3 對照表須重寫，且 tester 層測試預期將翻轉，須重新評估）；M-04 F-14-PAIR 計數規則（§4.4 P-01）定案後，0013 的守衛邏輯才能寫，未定案前不得實作。

### §10.5 預估工作量（相對規模，以 Final QA B-FINAL-01～06 為 1 單位；量級估計，非承諾）

| 任務 | 相對規模 | 人時量級 | 內容 |
|---|---|---|---|
| 實作（執行 Agent） | 約 0.2 | 約 2–4 人時 | 0013（pair 守衛＋REVOKE，附繁體中文註解）；新增測試 B07-14f～14j（5）、B07-PAR-02（1）、G-17～G-20（4）；修改 R-85、T-REV-03 計數、16 號檔頭與 B07-09 註解；TEST_PLAN.md／DECISIONS.md 登記；單套件本地試跑（16、05、08） |
| 獨立審查（獨立審查 Agent） | 約 0.25 | 約 2–3 人時 | 親手重跑新增測試；探針：pair 守衛繞過嘗試（並行、跨日邊界、反向、service_role 豁免）、authenticated 角色實測 G-17（不得只看 tester 結果）、0007 預設授權互動核查、R-85 重新計數、測試帳號 UUID 無重用核查（新配對須全庫 grep） |
| 完整回歸（第三層） | 約 0.3 | 約 2–3 人時（含機器執行時間） | 三輪完整回歸（標準、重複、反序 13→12→11），目標 317/317；並行四套全跑；物件計數比對；13 單獨探針＋baseline-last 探針重跑；Deno check＋Edge Function 35/35 重跑 |
| **合計** | **約 0.75–1.0** | **約 6–10 人時** | 不含遠端驗證（另計） |
| 遠端驗證（另計） | — | 待使用者批准後另估 | T-V02-01～14、T-F18-REMOTE-01、T-CORS-01、F-14 真實環境並行抽查、Resend 真實郵件；皆須使用者在 Mac 上執行 link／備份／dry-run 前置，本輪不列入 |

### §10.6 前置依賴（哪些政策細節未定會擋住哪些測試）

| 決策點 | 未定內容 | 擋住的測試／工作 | 建議方向 |
|---|---|---|---|
| P-01 F-14-PAIR 計數規則 | (a) declined／closed 後是否計入；(b) 反向是否計為同一對；(c) 被拒後重申請同日是否仍被拒；(d) service_role 是否豁免；(e) 拒絕錯誤訊息文案 | B07-14f～14j、B07-PAR-02、0013 守衛實作全部 | (a) 計入；(b) 無序對；(c) 是，仍被拒；(d) 是，豁免；(e) 通用繁體中文，依 D014 不含表名／欄位名 |
| P-02 F-09 實作方式 | REVOKE（建議）或改政策 | G-17～G-20 的設計；若選改政策，tester 層 R-50／B07-09b 預期須翻轉 | REVOKE |
| P-03 F-18 管理員人選 | 產品所有者是否只有一人 | T-F18-REMOTE-01；管理員設定流程文件確認 | 初期僅使用者本人 |
| P-04 DECISIONS.md／TEST_PLAN.md 登記 | §10.1 政策尚未寫入倉庫文件 | 全部實作 | 協調員先登記（本輪已完成），再開實作任務 |
| P-05 CORS 允許來源清單 | 正式公開來源未定（自訂網域已延期，D011） | T-CORS-01 | 公開前再定；本輪只登記測試 ID，不執行 |
| P-06 Resend 評估範圍 | 階段一測試是否只寄本人？真實郵件驗證由誰執行？ | T-SMTP-EVAL-01／02、T-V02-13 | 階段一 `onboarding@resend.dev` 只寄本人；真實郵件驗證待使用者操作；本輪不啟用 Supabase 自訂 SMTP |
| P-07 遠端套用批准 | 0001–0012（＋0013）遠端套用仍待使用者批准 | 全部 REMOTE TEST REQUIRED | 維持 BLOCKED／NOT RUN；本地 317 項先行 |

### §10.7 三層驗收（後續實作必須遵守）

1. **第一層（執行 Agent）**：實作 0013 與 §10.2 的測試修改／新增；單套件試跑通過；更新 TEST_PLAN.md、DECISIONS.md、CHANGELOG.md、HANDOFF.md；不得自行宣布安全驗收通過。
2. **第二層（獨立審查 Agent，與執行 Agent 不同人）**：安全審查＋越權分析＋修復核查，親手重跑新增與受影響測試（含真實 authenticated 角色的 G-17、pair 並行 B07-PAR-02、R-85 重新計數）；發現新缺陷時重新進入修復與驗證流程。
3. **第三層（完整回歸）**：自 0001–0012＋0013 全新重建隔離庫，三輪（標準、重複、反序 13→12→11）皆須 **317／317 PASS**，基線 126／126 保留；並行四套全過；物件計數與 §10.3 一致；Deno check exit 0、Edge Function 35／35；13 單獨探針 23／23、baseline-last 探針 301／307（已知限制）；任一 FAIL 皆須定性（真缺陷／夾具問題／順序限制），不得為求全綠而弱化斷言。

## §11 必須修改的檔案、migration 及最小方案清單

### §11.1 本輪已修改的檔案（文件更新，2026-12-03）

| 檔案 | 改動 |
|---|---|
| `DECISIONS.md` | 登記八項政策（§1）；F-14／F-09／F-18 狀態更新；新增 F-14-PAIR、CORS 決策條目；D016 補充 Resend 評估範圍 |
| `TEST_PLAN.md` | T-REV-12／T-REV-16 定案登記；D-FINALQA-01 狀態改為已批准選項 A；新增 V02-SEC-07 回歸計畫章節（317 項目標、新測試 ID、0013 方案） |
| `TODO_LIST.md` | 新增 V02-SEC-07 任務列（評估 DONE，實作待批准）；開放項更新（D-FINALQA-01 已批准；B07 待確認項已決；新增 F-14-PAIR 計數規則、Stage C C-F23-01～04、Resend 評估、CORS 收緊、0013 實作批） |
| `HANDOFF.md` | 新增 V02-SEC-07 完成紀錄；下一步與剩餘阻斷項更新 |
| `CHANGELOG.md` | 新增 2026-12-03 V02-SEC-07 條目 |
| `supabase/REMOTE_APPLY.md` | P07 修正（§9.2 所列：TLS、密碼、主／備對調、順序、確認提示、備份範圍、完整性、Dashboard 手動套用、dry-run 寫入、預檢基準鎖定） |
| `ROLLBACK.md` | P07 修正（同上，RB 對應段落） |
| `V02-SEC-07-IMPACT.md`（本文件，新增） | 集中記錄詳細方案及證據 |

### §11.2 下一批准後才可執行的最小方案（實作批，尚未批准）

| 項目 | 內容 | 批准狀態 |
|---|---|---|
| 新 migration 0013 | `20261202000013_pair_limit_reviews_pause.sql`：F-14-PAIR 守衛函數＋觸發器（＋複合索引）＋ F-09 `REVOKE INSERT ON public.reviews FROM authenticated` | 待批准（須先定案 §4.4 P-01 計數規則＋M-01～M-04） |
| 測試檔改動 | `dbtest/00b-grants.sql` 鏡像收回 tester reviews INSERT；新增 B07-14f～14j、B07-PAR-02、G-17～G-20、F09-PAUSE-01／02、R-51-SR／R-82-SR／R-83-SR；修改 R-85 預期、T-REV-03 計數、16 號檔頭與 B07-09 註解；重設 02b／03／10／16 夾具衝突（須單獨批准） | 待批准 |
| Edge Function 改動 | `supabase/functions/delete-account/index.ts` CORS 收緊（白名單反射＋補標頭＋`Vary: Origin`） | 待批准（部署前改動，與部署同一批；部署本身亦未批准） |
| 文件 | `A02-EDGE-FUNCTION.md` 補 CORS 要求段落；`REMOTE_APPLY.md` 套用清單加 0013 一檔（M-02 定案後）；預檢基準重新鎖定（若 0013 採納，須待新版 migration 完整回歸驗收後重算物件預期值並更新 RA／RB） | 待批准 |

## §12 未批准事項與下一步

- **未批准**：正式遠端套用（0001–0012 及 0013）、Edge Function 部署、Stage C 開發、V0.3 開發、付費服務、Resend 購買／配置／正式啟用、Dashboard 手動 migration 套用。
- **下一步（待產品所有者批准實作）**：(1) 定案 §4.4 的 F-14-PAIR 計數規則（P-01）及 §10.4 的 M-01～M-04；(2) 批准夾具重設（§4.3）；(3) 開立實作批（新 migration 0013＋測試改動＋三層驗收，目標 317/317）；(4) CORS 收緊與 delete-account 部署同一批執行（部署批准另行取得）；(5) F-18 管理員安全配置由使用者本人在 Dashboard 執行（帳號由其選定）；(6) Resend 階段一測試由使用者操作（`onboarding@resend.dev` 只寄本人）；(7) Mac 預檢：link → 備份 → dry-run 寫入探針（§9.3 六項未確認事項待 Mac 實測裁定）。
- **本輪完成後停止**，等待產品所有者批准實作。

## 附錄 A：證據來源

- P01＋P02：`sec07/p01-p02.md`（232 行；出處：0003:136–160、:328–352；0004:210–234；0007；`dbtest/16-b07-tests.sql`；`dbtest/02b-fixtures.sql`；TEST_PLAN.md T-REV-16；DECISIONS.md F-14）。
- P03：`sec07/p03.md`（出處：0004:58–112；0007:24；0008／0009／0010；`dbtest/00-setup.sql`／`00b-grants.sql`；03／08／10／16 號套件 reviews 相關測試）。
- P04：`sec07/p04.md`（出處：0001:26–33；0004:149–258；0005:90；0011:110–144、383、432；0008:110–201；`dbtest/11-f23-tests.sql` 43/43；`dbtest/03c-admin-check.sql`；REMOTE_APPLY.md §7）。
- P05：`sec07/p05.md`（382 行；查閱日期 2026-12-03；全部為 Resend／Supabase 官方文件，來源清單見該檔 §10）。
- P06：`sec07/p06.md`（出處：`supabase/functions/delete-account/index.ts` 全文 721 行；`branch/A02-EDGE-FUNCTION.md`；Supabase 官方 Edge Functions CORS 範本；`dbtest/stage-b/edge-func/handler.mock.test.ts:246–247`）。
- P07：`sec07/p07.md`（核查方法：本機 CLI 3.5.0 `--help` 四份輸出；Supabase CLI 官方參考文件 `db dump` 條目；本機唯讀核對：migration SHA 12/12 一致、無 `roles.sql`／`seed.sql`／`config.toml`）。
- 回歸計畫：`sec07/regression-plan.md`（250 行；基線證據：`dbtest/stage-b/finalqa/finalqa-results.md`、`review-finalqa-bfinal04.md`；TEST_PLAN.md T-REV-03／T-REV-22）。

## 附錄 B：本輪文件變更的 commit

- 本輪單一 commit（推送後補 SHA）：見 CHANGELOG.md 2026-12-03 V02-SEC-07 條目。
