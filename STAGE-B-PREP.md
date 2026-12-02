# STAGE-B-PREP.md — 階段 B 準備總檔（V0.2 後續任務）

> 狀態：階段 B 已授權實作（使用者 2026-12-02 19:04 批准 B01–B07；原「只做技術方案及測試準備、不實作」限制已失效）。本文件為階段 B 準備總檔，實作、migration、Edge Function 程式碼及 GitHub 推送按階段 B 授權進行；不碰 main。正式遠端 migration 仍須使用者另行批准。
>
> 範圍：S0-L6（90 天保留期限）、F-17（收藏活動快照）、F-19（invites 表架構摘要）、帳號及雲端同步驗收準備（T-V02-01～13）。S0-L3／L4／L5 的 Edge Function 需求見 A02-EDGE-FUNCTION.md §2.5～2.7。階段 C（V0.3 完整訊息 Edge Function、受邀社群及 invites 表完整流程、完整社群審核與隱私申訴介面、V0.4）只記錄於 §5，不準備實作細節。

## 1. S0-L6：90 天保留期限機制設計

### 1.1 期限規則

- **一般安全日誌保留 90 天**：audit_log 及其他安全相關日誌，預設保留 90 天（自紀錄建立日起算），到期後清理。
- **例外保留**：涉及安全事件、未結爭議或依法需要保存的資料，可依必要性例外保留，超過 90 天。例外不是預設，須逐筆成立。
- **例外記錄要求**：每筆例外保留須有三項記錄——理由（何事、為何須保留）、覆核日期（下次覆核何時）、解除條件（何種情況到期可刪，例如爭議結案後 30 天）。三項缺一不可，否則不得例外保留。
- **禁止無限期保存**：不允許以例外機制無限期保存全部使用者資料；例外須有解除條件，覆核日期到期未覆核者，視為應清理（管理員須在覆核日前決定續留或刪除，不得靜默續留）。
- **90 天期限的適用邊界**：90 天期限**不得誤用於**所有業務資料、備份或依法保存的記錄——業務資料（帖子、對話、評價、收藏等）依 D013 及各自產品規則保留；資料庫備份依 ROLLBACK.md 備份策略處理，不受 90 天清理影響；依法保存的記錄（如有）依法律要求期限保存。

### 1.2 清理對象清單

| 對象 | 適用 90 天？ | 說明 |
| --- | --- | --- |
| audit_log（一般稽核紀錄：登入、操作、核銷等） | 是 | 到期清理；例外須符合 §1.1 三項記錄 |
| audit_log（account_deleted 及爭議相關紀錄） | 是，但例外常見 | 帳號刪除稽核屬安全事件，常須例外保留至爭議期結束；例外須登記理由／覆核日／解除條件 |
| Edge Function 刪除流程日誌（步驟結果、錯誤碼） | 是 | 只記假名化識別碼與步驟結果；到期清理 |
| 匿名化保留的歷史（posts／conversations／messages／reviews／reports 保留列） | 否 | 依 D013「保留至相關爭議／稽核需求結束」，不適用 90 天自動清理；由管理員每年覆核一次人工清理（見 §1.1，90 天不得誤用於業務資料） |
| 已刪除帳號的殘留孤兒頭像檔案 | 否（不適用期限） | 依 S0-L4 人工清理流程處理，發現即清理，不等 90 天 |
| 資料庫備份（pg_dump） | 否 | 依 ROLLBACK.md 備份策略；備份內的舊日誌不因 90 天清理而追溯刪除 |
| 使用者業務資料（收藏、關注、個人行程、帖子） | 否 | 依產品規則保留；收藏快照見 §2 |

### 1.3 清理機制：Edge Function＋外部免費 cron vs 管理員手動執行

Supabase 免費版無內建排程（pg_cron／Scheduled Functions 須付費方案），故清理觸發只能二選一。**不購買額外服務**。

| 方案 | 做法 | 成本 | 風險 | 建議 |
| --- | --- | --- | --- | --- |
| A. Edge Function＋外部免費 cron 觸發 | 清理邏輯寫成 Edge Function（service_role，僅接受帶簽名／密鑰的觸發請求）；由外部免費 cron 服務（例如 GitHub Actions 每月定時工作流程——倉庫已有每小時抓取工作流程，可複用同一免費額度）每月呼叫一次，觸發時先 dry-run、確認後執行 | $0（複用現有 GitHub Actions 免費額度）；實作約 1 天 | 觸發密鑰外洩會讓任何人觸發清理（須以密鑰＋IP／請求簽名防護，密鑰只放 Secrets）；cron 服務故障會靜默停擺（須有「上次清理時間」記錄，管理員每月檢查一次） | **優先採用**：自動化程度高、成本為零；但須先落實觸發鑑權與失敗告警，否則寧可選手動 |
| B. 管理員手動執行 | 管理員每月在 Dashboard SQL Editor 執行清理 SQL（先 dry-run SELECT、確認筆數後再 DELETE），結果記入 audit_log | $0；實作零（只需 SQL 腳本＋手冊） | 依賴人工記得執行；無人值守時逾期清理（與 D007「最低限度營運」一致，可接受）；人為誤操作風險（以 dry-run＋交易＋備份緩解） | **保底方案**：階段 B 先落地 B（手冊＋SQL 草稿），A 待 Edge Function 基礎穩定後再接；B 永遠保留為 A 故障時的備援 |

### 1.4 清理前測試及 dry-run

- 清理 SQL／Edge Function 必須先有 dry-run 模式：只輸出「將刪除的筆數、按表／按動作分組、最早／最晚建立日期、例外保留筆數」，不執行 DELETE。
- dry-run 驗收標準（見 §4 草稿 dbtest/stage-b/04-s0-l6-retention-dryrun.sql）：
  1. dry-run 輸出格式固定（表名、將刪筆數、例外保留筆數、日期範圍），管理員可直接核對。
  2. dry-run 結果與實際執行結果一致（同條件重跑，筆數差為零；例外記錄一筆不少）。
  3. 例外記錄檢查：每一筆例外保留皆有理由、覆核日期、解除條件；缺任一項者，dry-run 將其列為「應清理」而非例外。
  4. 誤刪防護：dry-run 須能證明清理條件未命中業務資料（抽查：業務表筆數在清理前後不變；備份不受影響）。
- 首次正式清理前，須在本機測試庫以複製資料完整跑一次 dry-run＋執行＋還原演練；遠端首次清理須先 pg_dump 備份（見 ROLLBACK.md）。

### 1.5 待確認事項（階段 B 實作時）【階段 B 已定案，見 §6 第 5 項】

- 例外保留記錄存放在哪裡（建議：audit_log 內以 `retention_exception` 動作記錄，或獨立小表；須定案，不新增表者須說明查詢方式）。→ **已定案（B04，migration 0011）：獨立表 `retention_exceptions`；例外建立／更新／解除另寫最小內容稽核列（`retention_exception_created`／`_updated`／`_released`）。**
- 90 天起算點：以紀錄建立日（created_at）為準，抑或以事件結束日為準（例如爭議結案日）——建議一般日誌用建立日，例外保留用解除條件到期日。→ **已定案：一般日誌以 `created_at` 起算（第 90 天保留、第 91 天刪除）；覆核上限為建立日＋365 天（協調員定案）。**
- 方案 A 的觸發鑑權方式（密鑰放 GitHub Actions Secrets 抑或 Supabase Secrets）及失敗告警渠道（無人值守時，誰收到通知）。→ **未定案：清理函數 `cleanup_audit_logs` 本身已實作（SECURITY DEFINER、service_role 專用、dry-run 預設 true），由管理員手動呼叫或後續排程觸發；觸發方式與告警渠道待 A02／營運定案。**

## 2. F-17：收藏活動快照 schema 設計（D008 落實）

### 2.1 現況缺口

- D008 要求收藏保存必要快照（標題、日期、地點等），活動從 events.json 移除後仍可查看歷史紀錄。
- 現況：0002 的 user_favorites 只存 (user_id, event_id)，無快照欄位；0002 檔頭註解更稱「共享行程不入庫：收藏只存 event_id 參照」。D008 未落實（見 TEST_PLAN.md T-REV-19(a)）。
- 相依性：T-V02-06（收藏後活動從 events.json 移除，收藏歷史仍可查看快照）須此快照欄位才能通過。

### 2.2 建議欄位清單（user_favorites 新增快照欄位）

快照欄位取自 events.json 實際可取得的欄位（以現有 events.json 結構為準：id、title、date、time、location、city、address、star、scope、tags、ticket_url）。只存「收藏時實際可取得的必要欄位」，不複製完整第三方內容。

| 欄位 | 類型 | 說明 |
| --- | --- | --- |
| event_id | text（既有，主鍵之一） | 活動識別碼；收藏時寫入，永不更改 |
| snapshot_title | text | 活動名稱（收藏時的 title） |
| snapshot_star | text | 藝人（收藏時的 star，例如 IVE；成員名以 star 欄位為準） |
| snapshot_starts_at | timestamptz，nullable | 活動時間（由 date＋time 換算；time 為「未公布」時存 NULL，不得編造時間） |
| snapshot_date_text | text，nullable | 活動日期／時間原文（date＋time 原字串，保留「未公布」等原文，避免換算失真） |
| snapshot_location | text，nullable | 場館（location） |
| snapshot_city | text，nullable | 城市（city） |
| snapshot_address | text，nullable | 地址（address） |
| snapshot_source_url | text，nullable | 來源資訊（ticket_url；即活動來源連結） |
| snapshot_tags | text[]，nullable | 活動標籤（tags；例如 頒獎禮、主持、已官宣） |
| snapshot_taken_at | timestamptz，not null，default now() | 快照建立時間（收藏當下） |
| snapshot_status | text，not null，default 'active' | 快照時的活動狀態：`active`（有效）／`cancelled`（已取消）／`changed`（時間或場館已變更）／`removed`（已從 events.json 移除）。狀態由同步流程更新，見 §2.3 |
| created_at／updated_at | timestamptz（既有） | 收藏建立／更新時間 |

- **不存的欄位**：desc 全文、guide／route 全文（非必要內容，禁止無限制複製第三方完整內容）；不存任何其他使用者的個人資料；不存聯絡方式。
- **快照不可變原則**：snapshot_* 欄位一經寫入即為「收藏時的歷史資訊」，使用者不得自行改寫快照（RLS with check 須擋下快照欄位的 UPDATE；只有同步流程／service_role 可更新 snapshot_status）。

### 2.3 歷史資訊 vs 最新狀態

- 收藏列表預設顯示**最新活動狀態**：活動仍在 events.json 時，顯示最新 title／時間／場館（以 events.json 為準，快照僅作備援）。
- 活動取消或時間變更時：列表須明確標示「已取消」或「時間已變更（原時間：快照時間）」，**不得將舊快照誤顯示為有效最新資訊**。顯示規則：
  - `snapshot_status = 'cancelled'` → 顯示「已取消」，灰化，不提供「前往」導引。
  - `snapshot_status = 'changed'` → 顯示最新時間＋「原定時間」對照。
  - `snapshot_status = 'removed'`（已從 events.json 移除且無取消公告）→ 顯示「此活動已從行程列表移除，以下為你收藏時的紀錄」，只顯示快照，不顯示為可前往的有效行程。
- 狀態更新來源：每小時抓取流程比對 events.json 時更新 snapshot_status（活動消失→`removed`；官方公告取消→`cancelled`；時間／場館變更→`changed`）。狀態更新須以 service_role 執行，不得由使用者經 Data API 自行改寫。

### 2.4 RLS 與讀取規則

- 收藏及快照預設僅擁有者可讀取（沿用現有政策「favorites 只能讀寫自己的列」：`auth.uid() = user_id`）。
- 快照欄位隨收藏列一同受 RLS 保護；不得新增允許他人讀取快照的政策（D009 關注預設私人精神一致）。
- 與現有 events.json、收藏功能及雲端同步相容：快照是 user_favorites 列的附屬欄位，不改 events.json 結構；多設備同步時快照隨收藏列同步（A03），衝突規則沿用「後寫入者勝出」，但快照欄位以首次收藏時的快照為準、不以後寫入覆蓋歷史快照（snapshot_taken_at 最早者勝出）。

### 2.5 是否新增 migration：建議新增 migration 0009

- **傾向新增 migration 0009**（而非修改既有 0002），理由：
  - 相依性：0001–0008 已定稿、待遠端套用；直接改 0002 會使已套用的遠端庫與 migration 檔不一致，須重跑整檔（32 條政策無 IF NOT EXISTS，重跑會報錯）。
  - 可追蹤性：新 migration 有獨立版本號，ROLLBACK.md 反向刪除清單可逐項對照；回滾時只需處理 0009 的欄位，不動 0002。
- **0009 內容建議**：`ALTER TABLE user_favorites ADD COLUMN` 上述快照欄位；回填規則——既有收藏列（若有）以 events.json 當前資料回填快照（找得到活動者填入，找不到者 snapshot_status 記為 `removed`、其餘快照欄位留 NULL）；回填後快照欄位設 NOT NULL 者僅 snapshot_taken_at（預設 now()）與 snapshot_status（預設 'active'），其餘可空（避免回填失敗）；補 RLS 條件——禁止使用者 UPDATE 快照欄位（新增政策或以觸發器守衛，風格沿用 D014 明確拒絕）；補索引（snapshot_status，供清理／狀態查詢用）。
- **回滾方式**：0009 的反向操作為 `ALTER TABLE user_favorites DROP COLUMN` 各快照欄位（須先確認無程式依賴快照欄位）；回滾不恢復被 DROP 的快照資料（回滾前須先備份，見 ROLLBACK.md）；回滾後 T-V02-06 回到未通過狀態，須在 TEST_PLAN.md 標記。
- **不建立 migration 檔案**：本輪只寫設計，0009 檔案由階段 B 實作時建立。

### 2.6 待確認事項（階段 B 實作時）【階段 B 已定案，見 §6 第 6 項】

- snapshot_starts_at 換算規則：date＋time 皆有時以何時區換算（建議 Asia/Seoul 活動當地時間存入 timestamptz，顯示時再轉 CST；time 為「未公布」時一律 NULL）。→ **已定案：純 HH:MM 時間以 Asia/Seoul（KST）轉換，否則為 NULL、原文存 `snapshot_date_text`。**
- 狀態更新的觸發點：每小時抓取流程是否直接寫資料庫（須 service_role，不可經前端），或由獨立 Edge Function 執行。→ **已定案：每小時抓取流程（A03）以 service_role 直寫，狀態恆可寫；遠端驗證待 A03。**
- 快照欄位 UPDATE 守衛的實作方式：RLS 政策抑或觸發器（風格須與 D014 一致：明確拒絕，不靜默還原）。→ **已定案：觸發器（`trg_user_favorites_protect_snapshot`＋`trg_user_favorites_force_snapshot_defaults`）；使用者寫入快照欄位明確拒絕，service_role 狀態恆可寫、內容欄僅 NULL 時可填（`snapshot_taken_at` 例外可寫，協調員定案）。**

## 3. F-19：invites 表架構摘要（只記錄）

> 完整流程屬 V0.3（受邀社群），本節只記錄架構決策及驗收要求，不寫實作細節、不建立 invites 表。

- **架構決策**：獨立 invites 表（不以 profiles.is_invited 單一旗標代替），以便記錄邀請建立、有效期限、使用狀態、撤銷。
- **欄位方向**（階段 B 只定方向，欄位細節由 V0.3 定案）：邀請碼識別、建立者、被邀請對象（可空，開放式邀請碼無預設對象）、有效期限、使用狀態（未使用／已使用／已撤銷／已過期）、建立時間、使用時間、撤銷時間及理由。
- **邀請碼安全要求**：
  - 邀請碼須足夠隨機（建議密碼學安全隨機，長度由 V0.3 定案，不得用可預測的順序編號）；
  - 不可明文保存可直接使用的憑證（邀請碼只存雜湊，驗證時比對雜湊；原始邀請碼只在建立時向建立者顯示一次）；
  - 防重複使用（一次性邀請碼使用後即失效；多次使用邀請碼以次數上限控制者，須以資料庫原子操作扣減次數）；
  - 防並行兌換競態（兌換須以單一交易完成「檢查未使用→標記已使用」兩步，不得以先讀後寫留出窗口）；
  - 伺服器端驗證（邀請資格由服務端驗證，不得只靠前端判斷；見 D006）。
- **存取控制**：普通使用者不得列舉他人邀請記錄（RLS：使用者只能看到自己建立或自己收到的邀請；未授權者查詢回空）；邀請建立及撤銷僅管理員或具邀請權限者可執行。
- **與 D006 的關係**：FanHub 真人互動與聊天功能只向受邀使用者開放；受邀資格由服務端驗證；社群與聊天功能設全域開關（開關機制由 V0.3 定案）。
- **驗收要求（V0.3）**：邀請碼不可枚舉、不可重複使用、並行兌換只成功一次、過期邀請碼兌換被拒、已撤銷邀請碼兌換被拒、普通使用者無法列舉他人邀請記錄。

## 4. 帳號及雲端同步驗收準備（T-V02-01～T-V02-13）

### 4.1 執行前置條件清單

| 測試 | 前置條件 | 類別 |
| --- | --- | --- |
| T-V02-01 註冊／登入 | 遠端 0001–0008 已套用；Resend SMTP 已設（D016 階段一真實郵件驗證通過） | 須遠端套用後＋須 Resend |
| T-V02-02 重設密碼 | T-V02-01 通過；Resend SMTP 已設 | 須遠端套用後＋須 Resend |
| T-V02-03 帳號刪除 | T-V02-01 通過；delete-account Edge Function 已部署；S0-L4／L5 已實作；S0-L3 假名化已實作（階段 B） | 須遠端套用後＋須 A02 |
| T-V02-04 個人資料匯出 | T-V02-01 通過；匯出走 RLS（只讀自己的列） | 須遠端套用後 |
| T-V02-05 多設備同步 | T-V02-01 通過；A03 已實作 | 須遠端套用後＋須 A03 |
| T-V02-06 收藏快照 | T-V02-01 通過；A03 已實作；F-17 快照欄位已上線（階段 B，migration 0009 建議） | 須遠端套用後＋須 A03＋須階段 B（0009） |
| T-V02-07 雙帳號越權 | 遠端已套用；兩個測試帳號已建 | 須遠端套用後 |
| T-V02-08 訪客合併 | T-V02-01 通過；A04 已實作 | 須遠端套用後＋須 A04 |
| T-V02-09 登出清理 | T-V02-01 通過；A02 登入／登出已實作；A04 已實作 | 須遠端套用後＋須 A02＋須 A04 |
| T-V02-10 離線 | T-V02-01 通過；A04 已實作（離線快取規則 T-OFF-01～07 已通過；真實 Supabase 中斷測試待遠端套用） | 須遠端套用後＋須 A04 |
| T-V02-11 並行 | T-V02-01 通過；A04 已實作 | 須遠端套用後＋須 A04 |
| T-V02-12 訪客越權 | 遠端已套用 | 須遠端套用後 |
| T-V02-13 郵件 | Resend 階段一真實郵件驗證通過（D016）；遠端已套用 | 須遠端套用後＋須 Resend |
| T-S0-02 帳號刪除遠端驗收 | 遠端 0001–0008 已套用；delete-account Edge Function 已部署；S0-L4／L5 已實作；須覆蓋 F-12 情境 | 須遠端套用後＋須 A02；現 BLOCKED |

### 4.2 整合缺口清單（對照 A02／A03／A04 範圍）

| 整合點 | 範圍 | 狀態 |
| --- | --- | --- |
| 註冊／登入／登出 UI 與 session 管理 | A02 | 缺口：前端現無登入／登出流程；A02 須先補，否則 T-V02-09 無從驗證 |
| 刪除前身份再驗證 | A02 | 缺口：前端須做重新輸入密碼；Edge Function 須驗證再驗證已通過（見 A02-EDGE-FUNCTION.md §2.2 第 1 步） |
| 帳號刪除六步流程（含先撤銷 session、冪等重試、頭像清理、假名化 audit） | A02＋階段 B | 缺口：設計已定（A02 §2.5～2.7），實作屬階段 B |
| 個人資料雲端化（profiles／preferences 同步） | A03 | 缺口：同步順序與衝突規則待 A03 定義（後寫入者勝出，T-V02-11） |
| 收藏／關注／個人行程同步 | A03 | 缺口：同上；收藏快照欄位另須階段 B migration 0009（見 §2） |
| 訪客合併（登入後觸發一次、雲端為空才寫入本機值、重跑不重複） | A04 | 缺口：待 A04 實作 |
| 登出清理（私人畫面、快取、即時訂閱清除；共享行程快取保留） | A02＋A04 | 部分覆蓋：離線快取隔離已由 T-OFF-07 覆蓋；登出流程本身待 A02 |
| 離線功能（D015 公共行程快取＋過期提示、私人資料絕不進快取） | A04／PWA | 已覆蓋：T-OFF-01～07 通過；真機再驗待遠端套用 |
| 郵件（註冊驗證信、重設密碼信走 Resend） | A05 | 缺口：待使用者完成 Resend 註冊＋階段一真實郵件驗證；T-V02-13 BLOCKED |
| 邀請／受邀社群 | V0.3 | 不屬本階段：只記錄架構摘要（見 §3），不準備實作細節 |

### 4.3 Auth、RLS、Storage、API 授權及雙帳號越權測試準備清單

- **測試帳號需求**：
  - 測試帳號 A、測試帳號 B：專用測試郵箱（絕不用真實使用者資料），皆完成郵箱驗證，可登入；A、B 各有一份收藏、對話、個人行程、關注，供越權測試用。
  - 訪客身份：無 JWT，只帶 publishable key，供 T-V02-12 用。
  - 管理員身份：is_admin 標誌的設定流程待確認（見 TEST_PLAN.md T-REV-19(c) F-18）；在設定流程定案前，管理操作經 service_role 執行，並寫入手冊。
  - 測試完成後，測試帳號走同一帳號刪除流程刪除（順便驗證刪除流程）。
- **測試腳本位置規劃**：
  - dbtest/08-remote-acceptance.sql：遠端套用後驗收（物件清單＋雙帳號越權 curl 範本），既有檔案，本輪不改。
  - dbtest/stage-b/：階段 B 測試草稿（新目錄，本輪建立；見 README.md）——01-s0-l5-delete-retry.sql、02-s0-l4-avatar-cleanup.sql、03-s0-l3-audit-pseudonym.sql、04-s0-l6-retention-dryrun.sql、05-f17-favorite-snapshot.sql。全部標明 DRAFT、未執行，執行前須先完成對應實作（Edge Function／migration 0009）及遠端套用。
  - 本機資料庫測試：dbtest/rebuild.sh（重建 PostgreSQL 16 測試庫）＋ 06-s0-tests.sql、07-s2-tests.sql；注意：本機 PostgreSQL 16 server 已隨 VM 部署更換消失（見 HANDOFF.md），重跑前須先重裝 server（或 Docker），見 ARCHITECTURE.md。
- **測試執行順序建議**：遠端套用 0001–0008 → ROLLBACK.md 完整性驗證 → T-V02-01／02（Auth＋Resend）→ T-V02-07／12（越權，雙帳號）→ A02 Edge Function 部署 → T-V02-03／T-S0-02（刪除端到端＋F-12）→ 階段 B（0009＋S0-L3／L6）→ T-V02-06（快照）→ A03／A04（T-V02-04／05／08／09／10／11）→ A05（T-V02-13）→ T-V02-14 回歸。

## 5. 階段 C 記錄（只記錄，不準備實作細節）

- V0.3 完整訊息 Edge Function（D003 10 條上限伺服器端執行、D004 快捷回覆＋自由打字、D005 聯絡方式後端檢測打碼）。
- 受邀社群及 invites 表完整流程（D006；架構摘要見 §3）。
- 完整社群審核與隱私申訴介面（D007 最低限度營運；舉報流程）。
- V0.4（範圍待 V0.3 驗收後定案）。
- 以上皆屬階段 C，本文件不寫實作細節；階段 B 實作時不得提前做階段 C 的內容。

## 6. 留給階段 B 實作時待確認的事項（彙總）【2026-12-02 階段 B 已定案第 1–6 項，第 7 項維持 V0.3，第 8 項部分未決】

1. S0-L3：HMAC 金鑰存放位置（Edge Function Secrets 或 Vault）及輪換方案；既有 audit_log 原始 UUID 的回填範圍與方式；假名化識別碼格式（是否保留 UUID 格式以便現有查詢不改）。→ **【已定案，B01，migration 0009】金鑰存放於 Supabase Vault 或 Edge Function Secrets（`AUDIT_HMAC_KEY`／`AUDIT_HMAC_KEY_VERSION`），由呼叫方參數傳入，無預設／fallback；輪換以新版本號部署，舊列保留舊假名與舊版本號，不重寫；回填以 `backfill_audit_pseudonyms(key, version)` 執行（service_role 專用、冪等，須同一金鑰／版本）；假名格式 `psn:v<版本>:<HMAC-SHA256(user_uuid, 金鑰) 64 位 hex>`（不保留 UUID 格式）。**
2. S0-L3 過渡期：DECISIONS.md 待決 S0-L3 的舊推薦（保留原始 UUID）須由協調員同步更新為假名化方向，不得兩份文件互相矛盾。→ **【已定案】DECISIONS.md S0-L3 已更新為假名化方向並標記階段 B 已實作；舊「保留原始 UUID」推薦作廢。**
3. S0-L4：管理員人工清理的 audit_log 動作名（建議 `avatar_manual_cleanup`）及 Dashboard 操作手冊落點（ROLLBACK.md 或獨立手冊）。→ **【已定案，B02】動作名 `avatar_manual_cleanup`（失敗為 `avatar_delete_failed`）；手冊落點為 `dbtest/stage-b/b02-results.md` §8.1（頭像手動清理）＋ ROLLBACK.md §4.2 情況 G／§6.2；清理後以 service_role 呼叫 `mark_avatar_manual_cleaned` 標記完成。**
4. S0-L5：再驗證有效期閾值（建議 10 分鐘）；刪除狀態記錄的存放位置（建議獨立小表或 audit_log 動作，須定案）；F-12 管理員手冊的落點（ROLLBACK.md 或獨立操作手冊）。→ **【已定案，B02＋B03】再驗證閾值 10 分鐘；刪除狀態存於獨立表 `account_deletion_jobs`（migration 0010，整體＋4 階段狀態，attempts 上限 3、頭像 attempts 上限 2）；F-12 管理員手冊落點為 `dbtest/stage-b/b02-results.md` §8.1 ＋ ROLLBACK.md §4.2 情況 G／§6.2。**
5. S0-L6：例外保留記錄的存放位置；90 天起算點（建立日 vs 事件結束日）；方案 A 觸發鑑權方式及失敗告警渠道。→ **【已定案，B04，migration 0011】例外存於獨立表 `retention_exceptions`（理由＋覆核日期＋解除條件三項必填；覆核上限建立日＋365 天，協調員定案）；90 天以 `created_at` 起算；觸發方式與告警渠道未定案（清理函數本身已實作，dry-run 預設 true，由管理員手動或後續排程呼叫）。**
6. F-17：snapshot_starts_at 時區換算規則；snapshot_status 更新的觸發點（抓取流程直寫或獨立 Edge Function）；快照欄位 UPDATE 守衛的實作方式（RLS 政策或觸發器）。→ **【已定案，B05，migration 0012】純 HH:MM 以 Asia/Seoul（KST）轉換；狀態更新由每小時抓取流程（A03）以 service_role 直寫；守衛以觸發器實作（`trg_user_favorites_protect_snapshot`＋`trg_user_favorites_force_snapshot_defaults`）；`snapshot_taken_at` 例外可由 service_role 寫入（協調員定案）。**
7. F-19：邀請碼長度與雜湊演算法由 V0.3 定案，本階段不決定。
8. 測試環境：本機 PostgreSQL 16 server 須重裝才能重跑 dbtest；遠端套用仍待使用者在 Mac 上執行 link→備份→dry-run（見 HANDOFF.md 阻斷項）。→ **【部分已決】本機測試環境已重建為 PostgreSQL 17.12（見 TEST-ENV-README.md、dbtest/rebuild-pg17.sh；階段 B 最終完整回歸於隔離庫 chasing_test_final 執行，305／307 PASS）；遠端套用仍待使用者在 Mac 上執行 link→備份→dry-run，正式套用尚未批准。**
