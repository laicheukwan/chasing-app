# SEC-09 任務 5：UTC 日限額時區依賴＋反序回歸 5 項 FAIL 分析

> 設計工人 A5（唯讀分析）。不改任何程式碼、不跑測試寫入、不推送。
> 基線：分支 `v0.2-accounts-sync`，工程基線 `0b92fa7a`，HEAD `0a3b82c9`（任務書給定；本機 `branch/` 為檔案快照、非 git checkout，HEAD 未在本機以 git 核實，見 §6）。
> 凍結：migration 0001–0013 不動；新修復一律進新 migration 0014（`20261202000014_…`）。
> 決策依據：HQ-PM-D05–D10（`branch/DECISIONS.md` L380–393）；HQ-PM-D11（F-14 結構化欄位或前綴選擇）尚未批准，涉及 F-14 統一身份契約的任務暫緩——本文件不提任何身份契約變更。

## 0. 結論先行

1. **時區依賴屬實，但影響有限且目前無使用者可見故障**：四個 F-14 日計數守衛皆用 `created_at >= date_trunc('day', now())`，其「日」邊界由執行期 session 的 `TimeZone` 設定決定；專案內沒有任何 `SET TIME ZONE`／`ALTER DATABASE|ROLE … SET timezone` 把它釘住，語義完全依賴「Supabase 預設 UTC」這一未寫入 schema 的前提。現行環境下 session 時區確為 UTC，故行為與已批准的「UTC 日」定義一致。
2. **建議最小修復（方案 A）**：在新 migration 0014 以 `CREATE OR REPLACE` 將四個守衛的日邊界改為 UTC 顯式錨定，寫法見 §2.1。修復在現行環境下行為不變（零使用者可見變化）、不動儲存資料、不動 0001–0013、不動上限數字與身份契約；純粹消除隱式依賴。
3. **「每日」改為 KST 日是產品決策，不得自行定案**（§5 決策 D-1）。若 PM 日後選 KST，同一錨定技術換 `Asia/Seoul` 即可，但須重檢 B07 校準數字與 UI 文案。
4. **反序 23 項 FAIL 與時區無關**（修正：A5 初版寫「反序同一 5 項 FAIL」為誤——5 項只是其中「已知接受」部分；SEC-09 實測反序為 23 項＝5 已知接受＋16 基線順序假象＋2 衍生元測試，見 `dbtest/stage-b/sec09/sec09-regression-results.md` §4 對帳）：R-27、R-35、R-48、G-01 是「精確計數型」斷言（全域表、無套件範圍限定），R-88 是「重複鍵假設型」（E 帳號生命週期碰撞）。五項皆屬 D-FINALQA-01 選 A 已接受的既有限制；建議**維持接受為已知限制**，不於 SEC-09 內改測試。時區修復後，反序預期為 23 項 FAIL（組成如上，§4.3）。
5. **與 D05／D06 無關**：F-14 日邊界是純時間問題；Artist／Event 永久 UUID 是身份問題；兩者正交（§1.5）。

---

## 1. 時區核查結果

### 1.1 日計數守衛清單（全部命中同一表達式）

| 守衛 | 位置 | 上限 | 日計數表達式 |
|---|---|---|---|
| `guard_post_daily_limit()` | 0003（`supabase/migrations/20261202000003_posts_conversations.sql` L136–160） | 帖子 35／日 | `created_at >= date_trunc('day', now())`（L152） |
| `guard_report_daily_limit()` | 0004（`supabase/migrations/20261202000004_claims_reviews_reports.sql` L210–232） | 舉報 10／日 | 同式（L226） |
| `guard_conversation_daily_limit()` | 0003（L344 前後，`guard_conversation_daily_limit`） | 對話 15／日 | 同式 |
| `guard_conversation_context_daily_limit()` | 0013（`supabase/migrations/20261202000013_pair_limit_reviews_pause.sql` L176） | F-14-PAIR：同對同情境 1／日 | 同式；檔頭明載「日邊界為資料庫時區日，即 UTC 日」 |

另有測試鏡像使用同一表達式作斷言計數（`dbtest/16-b07-tests.sql`：B07-14a L501／14b L549／14c L581／14d L630／14f L769／14i L857 等），見 §1.6 的盲點。

**不在範圍內**：`guard_message_limit()`（0003 L414–431）為「每人每會話 10 條」，無日計數，不受時區影響。`created_at` 各表皆為 `timestamptz default now()`，儲存的是絕對時刻，不受時區設定影響——時區只影響「日邊界」這一比較點。

### 1.2 語義：`date_trunc('day', now())` 的邊界由 session 時區決定

- `now()` 為 `timestamptz`（交易開始時刻）；`date_trunc('day', timestamptz)` 會先按當下 session 的 `TimeZone` GUC 換算為本地牆鐘時間再截斷到 00:00。
- 全專案 grep：`supabase/migrations/`、`dbtest/`（含 `*.sh`）、`branch/*.md` 內**沒有任何** `SET TIME ZONE`、`set timezone`、`ALTER DATABASE … SET timezone`、`ALTER ROLE … SET timezone`。唯一相關設定是註解中的宣稱（0003 L135：「『日』以資料庫時區的日為準（Supabase 為 UTC 日，非 KST 日）」；DECISIONS.md F-14 條：「『每日』以資料庫時區日（UTC，非 KST）計，為已知限制」）。
- 本機測試庫實測時區為 `Etc/UTC`（`dbtest/stage-b/rev-b07/build-rev.log:1948`：`db timezone=Etc/UTC now=2026-12-02 11:48:35.540331+00`）。遠端 chasing-dev 的即時 `current_setting('timezone')` **未核查**（NOT RUN，見 §6）。
- 對照：專案內已有顯式錨定的先例——0012 快照時間轉換用 `AT TIME ZONE 'Asia/Seoul'`（`20261202000012_favorite_snapshots.sql` L282–288）。F-14 是唯一依賴隱式 session 時區的日邊界。

### 1.3 影響一：跨日邊界——KST 使用者的「每日」在 09:00 重置

UTC 日邊界 = KST 09:00。對 KST 使用者（目標用戶為韓國追星族，活動時間一律以 KST 公布）：

- KST 00:00–08:59 的建立計入**前一個** UTC 日；KST 09:00–23:59 計入當日 UTC 日。
- **同一 KST 日曆日內可達兩倍上限**：用戶在 KST 某日 00:00–08:59 用完當日 UTC 額度（35 帖），09:00 後 UTC 換日又得全新 35 帖，合計 70 帖／KST 日；F-14-PAIR 同理，同一 KST 日可對同一情境建 2 條對話（00:00–08:59 一條用昨日 UTC 額度，09:00 後一條用今日 UTC 額度）。這不是繞過程式錯誤，而是「UTC 日」定義本身的數學後果；濫用預算若以 KST 日衡量即為 2 倍。
- 反之，KST 深夜（23:00，UTC 14:00）發帖的用戶，其額度與 KST 當天凌晨的發帖共用同一 UTC 日——與直覺的「午夜重置」不符。
- 現有「跨日」測試**測不到這一點**：B07-14b（帖子跨日，16 號檔 L526–567）、B07-14i／14j（PAIR 跨日）皆以 `now() - interval '1 day'` 模擬「昨日」——24 小時前恆早於今日 00:00，**在任何時區下都會通過**。它們驗證的是「24 小時前不計入」，不是「日曆日邊界在哪」。00:00–09:00 KST 窗口（UTC 前一日 15:00–24:00）目前零覆蓋。

### 1.4 影響二：DB 時區被改——靜默語義變更，且測試看不見

- 改動路徑：有 SQL Editor／`postgres` 角色權限者執行 `ALTER DATABASE … SET timezone`（或 Supabase 平台方變更預設）；PostgREST／Edge Function 的 session 本身無法由一般使用者改時區（無 raw SQL 途徑），故**惡意使用者無法利用**，風險來自誤操作與平台變更，機率低。
- 一旦發生，四個守衛的邊界**同時**移動（皆用同一表達式，彼此一致，不會出現帖子用 UTC、對話用 KST 的分裂），但「每日」的含義、`35／10／15` 的校準基礎（B07 以 UTC 日量測基線最大值 22／4／10 再 ×1.5 而得）與已批准的 UTC 日定義全部悄悄失效——**且沒有任何測試會變紅**（見 §1.6）。這是本問題真正的嚴重性：不是高機率故障，而是「故障不可見」。
- `now()` 的交易時刻語義不受影響（同一交易內所有守衛看到同一 `now()`）；advisory lock 鍵（`20261214`／`20261216`）、`session_user = 'service_role'` 豁免、`search_path = public` 皆與時區無關，不須動。

### 1.5 影響三：KST 使用者感知與 UI 文案落差

- 若 UI 寫「每日」而不註明重置時刻，KST 用戶自然理解為午夜重置；實際為 09:00 KST。被拒用戶在 KST 凌晨會困惑（「明明是新的一天，為什麼還說今日已達上限」），09:00 後又突然放行。
- 此為文案／產品說明問題，不由 DB 修復解決；若維持 UTC 日，建議 UI V2／Stage C 文案註明重置時刻（須另行定案，見 §5 決策 D-4）。F-23 前端遮罩提示已排 Stage C（DECISIONS.md），可一併處理。

### 1.6 與 D05／D06 永久身份無關（正交性）

- D05（Artist UUID 為永久關聯鍵）：F-14 計數鍵是**使用者** UUID（`author_id`／`reporter_id`／`initiator_id`），不是藝人 UUID；藝人身份如何映射不影響任何一個守衛的計數。
- D06（獨立永久 Event UUID）：0013 的 PAIR 計數鍵是 `(context_key, party_lo, party_hi, created_at 日)`；`context_key` 由 `posts.event_id` 派生（`evt:<event_id>` 或 `standalone:<post_id>`），在建立當下凍結。Event UUID 是否永久、是否改名／合併，影響的是**哪幾篇帖子共用同一個情境鍵**（身份問題；SEC-08 §5.4 已登記「改名／合併會拆分限額、無別名映射」為 V0.3 跟進項），不影響**日邊界在哪**（時間問題）。時區錨定只改時間謂詞，不碰 `event_id`／`context_key`／`party_lo`／`party_hi`，故不觸及 D06「具體 Event／Context 契約須經 PM 聯合審批後實作」的限制，亦不觸及未批准的 HQ-PM-D11（F-14 結構化欄位或前綴選擇）。
- 唯一交集是測試層：B07-14i／14j 同時覆蓋「跨日」與「情境」；時區新測試（§4）應沿用既有情境鍵寫法，不得藉機改動情境契約。

### 1.7 自我一致盲點（為何現有回歸測不出時區問題）

守衛與測試斷言共用同一表達式 `date_trunc('day', now())`：在非 UTC session 下，守衛的邊界與測試的計數查詢**一起**移動，兩邊永遠一致，測試永遠 PASS。只有用**絕對時刻字面**（例如 `'2026-12-02 16:00:00+00'`）寫斷言，才能釘住語義。§4 的新測試即以此原則設計。

---

## 2. 修復設計（最小修復，進 migration 0014）

### 2.1 建議方案 A：UTC 顯式錨定（首選）

**改動**：在新 migration 0014（`20261202000014_…`）中，對以下四個函數執行 `CREATE OR REPLACE`（觸發器、鎖、豁免、上限數字皆不動；`CREATE OR REPLACE` 不影響已掛載的觸發器）：

| 函數 | 原表達式 | 新表達式 |
|---|---|---|
| `guard_post_daily_limit()`（0003） | `created_at >= date_trunc('day', now())` | `created_at >= (date_trunc('day', now() AT TIME ZONE 'UTC') AT TIME ZONE 'UTC')` |
| `guard_report_daily_limit()`（0004） | 同上 | 同上 |
| `guard_conversation_daily_limit()`（0003） | 同上 | 同上 |
| `guard_conversation_context_daily_limit()`（0013，日計數步驟 6） | 同上 | 同上 |

**為何必須是雙重 `AT TIME ZONE`**：`now() AT TIME ZONE 'UTC'` 得 `timestamp`（UTC 牆鐘）；`date_trunc('day', …)` 得 UTC 午夜的 `timestamp`；若直接拿它與 `timestamptz` 比較，PostgreSQL 會按 session 時區解讀該 `timestamp`，依賴又回來了。外層再 `AT TIME ZONE 'UTC'` 才把它還原為「UTC 午夜這一瞬間」的 `timestamptz`，比較自此與 session 時區無關。單次 `AT TIME ZONE` 是**錯誤**寫法，審查時須特別核對。

**備選寫法**（不採用為首選）：PostgreSQL 16+ 支援三參數 `date_trunc('day', now(), 'UTC')`；本機測試庫為 PG 17.12，支援，但遠端 chasing-dev 的 PG 版本未在本輪核實，故首選全版本通用的雙重 `AT TIME ZONE` 寫法。0014 實作時可由實作者核對遠端版本後二選一，不得兩種並存。

**取捨與理由**：

- 贊成：改動面極小（4 行謂詞＋註解）；現行環境下行為**完全不變**（session 已是 UTC，錨定前後邊界同一瞬間），零使用者可見變化、零資料遷移（`created_at` 仍為絕對時刻）；徹底消除 §1.4 的靜默變更風險；與已批准的 UTC 日定義完全一致，**不須產品決策**；與 0012 快照的顯式錨定風格一致。
- 反對／代價：多一個 migration（0014）與四個函數的重新部署；測試鏡像查詢亦須同步處理（見 §4），否則新 TZ 測試與舊鏡像混用同一表達式會掩蓋效果。皆為一次性小成本。
- 不做的事：不改上限數字（35／10／15 已批准）、不改豁免與鎖、不改 `force_created_at_now`、不動 0001–0013、不動任何身份欄位。

### 2.2 備選方案 B：維持現況，文件化為已知限制（零程式風險）

僅在 DECISIONS.md／ARCHITECTURE.md 增補：「F-14 日邊界依賴 DB 預設時區 UTC；若日後變更 DB 時區，須同步重檢四守衛」。代價：風險仍在（§1.4 的不可見性不變），且每一次遠端套用／平台升級都要人手記得核對。僅在 PM 不批准任何 0014 改動時採用。

### 2.3 備選方案 C：改為 KST 日（須 PM 批准，不得自行定案）

技術上與方案 A 相同，只把錨定時區換成 `'Asia/Seoul'`；但語義改變：

- KST 日邊界 = UTC 前一日 15:00；B07 校準數字（35／10／15）是在 UTC 日下量測的，改 KST 日後基線最大值可能不同（同一批基線夾具按 KST 日分組計數會變），須重跑量測並由 PM 重新確認數字。
- 現有 B07-14b／14i／14j 的「昨日」模擬（`now() - 1 day`）在 KST 錨定下仍通過，但其斷言文字須更新；UI「每日」文案則與用戶直覺一致。
- **本文件不推薦也不反對 C，只要求由 PM 決定**（§5 決策 D-1）。在 PM 決定前，預設維持 UTC（已批准定義），方案 A 即為正確的最小修復。

### 2.4 0014 實作要點（供實作者，不含完整 SQL——實作須另行批准）

1. 檔頭註解：載明 UTC 錨定意圖、引用本文件、四函數清單、回滾方式（還原舊表達式即 `CREATE OR REPLACE` 回去；行為上等價於方案 B）。
2. 每函數附繁體中文註解說明雙重 `AT TIME ZONE` 的必要性（防日後有人「簡化」成單次寫法）。
3. 同步更新 `dbtest/` 內的日計數鏡像查詢**或**改用絕對字面（§4.1）；不得只改 DB 不改測試鏡像，否則 TZ 切換測試無法證偽。
4. 0014 不得夾帶其他修復（D08：限已批准任務）；特別不得順手改 5 項 FAIL 的測試斷言（§3）。

---

## 3. 反序回歸 5 項 FAIL 逐項分析

### 3.1 背景

- 支援順序（基線先：標準、重複、新套件反序 13→12→11）三輪皆 333／333；基線 126／126 保留。
- 非支援順序探針 baseline-last（新套件先 11→12→13→b02-race→14→b04-conc→15→16→16-b07-conc，基線後 03→03c→05→06→07→08→09→10→04-conc）：SEC-08 Run 3 為 **329 PASS／5 FAIL／334**（多 1 項為 B02-08 並行列；`dbtest/stage-b/sec08/sec08-regression-results.md` Run 3；日誌 `probe-baseline-last-20261203.log`）。Final QA 初版探針為 301／307、6 項 FAIL（多 B07-09b）。
- D-FINALQA-01 選 A（2026-12-03，V02-SEC-07 已批准）：接受「基線先」為必要執行順序，不改 16 號套件；選項 B（16 自建 accepted→closed 對話夾具）留作日後測試硬化任務，**未開立**。SEC-08 更新登記：baseline-last 預期由 6 項改為 5 項（B07-09b 已轉 PASS）。

### 3.2 總表

| test_id | 斷言內容 | 反序實測（Run 3） | 根因分類 | 建議 |
|---|---|---|---|---|
| R-27 | 管理員讀 `reports` 應為 1 筆（03 L284–289） | 22 筆，預期 1 | 精確計數（全域表） | 接受為已知限制 |
| R-35 | 管理員讀 `audit_log` 應為 1 筆（03 L354–359） | 58 筆，預期 1 | 精確計數（全域表，含觸發器寫入） | 接受為已知限制 |
| R-48 | 匿名讀已發布帖子應為 5 篇（03 L44–49） | 76 篇，預期 5 | 精確計數（全域表） | 接受為已知限制 |
| G-01 | 匿名讀已發布帖子應為 6 篇（05 L77–83，含 03c 發布的 P6） | 77 篇，預期 6 | 精確計數（全域表；與 R-48 同根因，差 1 即 P6） | 接受為已知限制 |
| R-88 | profiles bio／nickname 含聯絡方式寫入時遮罩，UPDATE＋INSERT 兩路徑（09 L118–208） | UPDATE 路徑 PASS，僅 INSERT 路徑 FAIL：`duplicate key value violates unique constraint "users_pkey"` | 重複鍵假設（E 帳號生命週期） | 接受為已知限制 |

### 3.3 R-27——管理員舉報佇列計數

- **斷言**：`select count(*) from public.reports` 以管理員身份應為 1（02b 夾具僅 1 筆舉報）。
- **反序根因**：`reports` 為全域表，新套件先跑時已寫入 21 筆：B07-14c 10 筆（16 號檔 L570–603，迴圈建 10 則舉報測上限）＋B07-14e 1 筆（service_role 超限寫入，L655–675）＋B07-PAR-04 並行腳本 10 筆（`16-b07-concurrency.sh` L126–133，9 筆前置＋1 筆競態寫入，第 11 筆被拒）。1＋10＋1＋10 = 22，與實測完全吻合。
- **精確根因分類**：精確計數假設「執行至此時全庫只有 02b 的 1 筆舉報」——該假設只在基線先順序成立。斷言本身測的是 RLS 可見性（管理員看得到佇列），計數是實現手段而非目的；但改寫斷言即改驗收基準。
- **建議：接受為已知限制**。理由：D-FINALQA-01 選 A 已批准此類順序依賴；R-27 在支援順序下 PASS，產品行為（管理員可讀佇列）無問題。日後硬化方向（僅供參考，不在本輪執行）：改為增量斷言（記錄 03 執行前筆數，斷言 `執行後 − 執行前 = 1` 且該 1 筆為 02b 舉報）或以 `reporter_id`／`target` 限定範圍；兩者皆須改測試檔並重跑三輪回歸，屬選項 B 擴大任務。

### 3.4 R-35——管理員 audit_log 計數

- **斷言**：管理員讀 `audit_log` 應為 1 筆（02b 夾具僅 1 筆，02b L38）。
- **反序根因**：`audit_log` 為 append-only 全域日誌，新套件先跑時寫入 57 筆，實測 58。已識別的直接寫入：12 號檔 22 處 `insert into public.audit_log`、14 號檔 10 處；其餘為觸發器／守衛產生的列（0013 service_role 豁免稽核寫入 `conversation.create.service_role`、B01 假名化、B04 保留例外等）。完整逐源分解**未在本輪完成**（NOT RUN，見 §6；32 筆直接寫入＋約 25 筆觸發器寫入為估算，須以分解探針核實）。
- **精確根因分類**：與 R-27 同型，但更嚴重——`audit_log` 的寫入方最多（測試直寫＋多個守衛間接寫入），精確計數 `= 1` 對任何執行順序變化都脆弱。
- **建議：接受為已知限制**。理由同 R-27。日後硬化方向：增量斷言，或斷言「含 02b 那 1 筆」而非總數等於 1；`audit_log` 的正確性應由各寫入方的專項測試覆蓋，而非由全域計數覆蓋。

### 3.5 R-48——匿名已發布帖子計數（03）

- **斷言**：匿名 `select count(*) from public.posts where status = 'published' and deleted_at is null` 應為 5（02b 發布 P1–P5，02b L28–32）。
- **反序根因**：新套件先跑時共新增 71 篇已發布帖子，實測 76。分解（已閉合）：02b 5 ＋ 16 號檔 U2 夾具 16 篇（L37–53）＋ 14f–14t 情境夾具 38 篇（L696–733，`test-ctx-14f`～`test-ctx-14t`）＋ 並行腳本 17 篇（PAR02 1 篇、PAR03 2 篇、PAR05 14 篇，`16-b07-concurrency.sh` L71／L96／L155 起）= 76。11／12／13／14／15 號檔不建帖子（grep 確認無 `insert/update public.posts`）。
- **精確根因分類**：精確計數；R-48 與 G-01 是同一根因的兩次量測（見 §3.6）。Final QA 初版探針 R-48 為 21 篇（5＋U2 16 篇），SEC-08 新增 14f–14t＋PAR 夾具後升至 76——**計數隨新套件擴充而漂移**，是此類斷言的結構性缺陷：每加一個建帖測試，baseline-last 的 FAIL 數字就變大，但產品行為完全沒變。
- **建議：接受為已知限制**。理由同 R-27。日後硬化方向：斷言改為「包含 P1–P5 且不含待審帖」（存在性＋排除性），或限定 `author_id`／`id` 前綴範圍；R-49（匿名看不到待審帖子，應為 0）同檔案內已是排除性寫法，反序下未 FAIL，可作參照。

### 3.6 G-01——匿名已發布帖子計數（05 授權檢查）

- **斷言**：匿名讀已發布帖子應為 6 篇（P1–P5＋03c 發布的 P6，05 L77–83；03c L6–9 以 service_role 將 `aaaaaaaa-0006` 置為 published）。
- **反序根因**：與 R-48 同一根因。05 在 03c 之後執行，故實測 77 = R-48 的 76 ＋ P6 的 1。R-48 與 G-01 的差值恆為 1，本身就是「兩斷言皆耦合於同一全域計數、且 G-01 額外依賴 03c 已執行」的證據。
- **精確根因分類**：精確計數；兼有套件內順序依賴（05 依賴 03c 先跑——但 03c 在基線內，支援順序下恆成立，故未被列為獨立問題）。
- **建議：接受為已知限制**。理由同 R-27。日後硬化方向與 R-48 相同，兩項應同批處理（共用同一計數口徑）。

### 3.7 R-88——profiles 遮罩，INSERT 路徑重複鍵

- **斷言**：兩段式。第一段（UPDATE 路徑，09 L118–168）：A 的 bio／nickname 含手機／郵箱寫入時被遮罩為 `[已移除的聯絡方式]`，正常值原樣存入，匿名只讀到遮罩後的值。第二段（INSERT 路徑，09 L171–208）：以 service_role 直接 `insert into auth.users ('55555555-…', 'e@test.local')` 建 E 帳號，刪 profiles 後以含聯絡方式重建，驗證 INSERT 路徑亦遮罩，事後清理 E 全套帳號。
- **反序根因**：第二段假設 `auth.users` 內不存在 E（`55555555-5555-5555-5555-555555555555`）。baseline-last 下 11 號檔前置已建立 E（`finalqa-results.md` §1.4：「09 R-88 刪 E 全套帳號，但 11／12 的前置會重建（11 INSERT auth.users、12 upsert profiles）」；`fix2-b02-results.md` §4.4 亦有相同觀察：13 先跑時 E 已存在），故 `insert into auth.users` 報 `duplicate key value violates unique constraint "users_pkey"`，例外處理分支寫入 FAIL。注意：**UPDATE 路徑在反序下仍 PASS**（Run 3 detail 同時出現 UPDATE 路徑 PASS 文字與 INSERT 路徑錯誤），遮罩功能本身無問題。
- **精確根因分類**：重複鍵假設／夾具生命週期碰撞——09 假設自己擁有 E 帳號的建立權，但 E 是多套件共用的帳號（11 建、12 upsert、09 建後刪）。與前四項不同，此項不是計數問題，是**固定 UUID 的所有權衝突**。
- **建議：接受為已知限制**。理由：D-FINALQA-01 選 A 已涵蓋（登記文字為「5 項 FAIL 皆為基線須先跑的既有限制」）；遮罩行為在支援順序下兩路徑皆 PASS。日後硬化方向（最便宜的一項）：第二段改用全庫 grep 確認無重用的專用 UUID 作 E（或先 `delete … if exists` 再建）；改動僅限 09 號檔一段，但仍須改測試＋重跑回歸，屬選項 B 任務，不得在 SEC-09 內順手改。

### 3.8 對照：B07-09b 為何由 FAIL 轉 PASS（證明分類正確）

B07-09b（16 號檔）：原為「合法評價可寫入」肯定測試，依賴 10 號檔建立的對話 `bbbbbbbb-0096`（accepted→closed、A 已評 B），基線後置時對話不存在，評價 INSERT 以 RLS 拒絕而 FAIL。SEC-08 將其改為 F-09 暫停期否定測試後，`REVOKE INSERT ON public.reviews FROM authenticated` 使 42501 權限檢查**先於**外鍵／存在性檢查，反序下亦 PASS（Run 3 庫內親查 PASS）。對照意義：**權限層先於存在性檢查的斷言具順序穩健性；依賴全域計數或特定列存在的斷言不具**。五項 FAIL 皆屬後者，故不是「修一個地方就全綠」的問題，而是測試設計模式問題——這正是 D-FINALQA-01 選 A（接受限制、日後另立硬化任務）而非逐項打補丁的理由。

---

## 4. 驗證計畫

### 4.1 時區相關新增測試（隨 0014 實作，測試檔須另立／擴充，不得改既有斷言）

設計原則：**一律用絕對時刻字面，不用 `date_trunc('day', now())` 作斷言**（否則重蹈 §1.7 盲點）；**專用 UUID、套件內自足**（不得重蹈 §3 的順序依賴——新測試在 baseline-last 下亦須 PASS）。

| 編號 | 內容 | 做法要點 | 預期 |
|---|---|---|---|
| TZ-01 | UTC 日邊界對（帖子） | service_role 以固定 `created_at` 字面建兩帖：UTC 午夜前 1 秒（`…T23:59:59+00`）與 UTC 午夜整點（`…T00:00:00+00`，以執行當日 UTC 午夜動態算出）；再以 tester 建帖至上限邊界，核對計數 | 前者不計入今日，後者計入；第 36 帖被拒 |
| TZ-02 | KST 窗口（帖子） | service_role 建一帖 `created_at = <當日> 16:00:00+00`（= KST 次日 01:00）；斷言其計入 UTC 當日、不計入 KST 次日 | 釘住已批准的 UTC 語義；若 PM 日後選 KST，此測試須同步翻轉（見 §5） |
| TZ-03 | Session 時區切換（帖子／舉報／對話各一） | 同一測試內 `SET LOCAL TIME ZONE 'Asia/Seoul'`（或另開 session `SET TIME ZONE`）後重跑 TZ-01 的邊界斷言，期望計數**完全相同** | **修復前 FAIL、修復後 PASS**——本輪唯一能證偽時區依賴的測試 |
| TZ-04 | PAIR 情境日邊界 | 對 TZ-01／TZ-03 的情境版：同對同情境在 UTC 午夜前後各建一條（第一條先關閉），斷言第二條放行（已跨 UTC 日）／未關閉時跨日仍擋（`[F14_CTX_OPEN]`） | 與 B07-14i／14j 一致，但以絕對時刻釘住邊界 |
| TZ-05 | 並行雙時區 | 兩 session 分別設 UTC 與 Asia/Seoul 同時向同一帳號建帖至上限；斷言總量仍守住 35、第二方被拒 | 守衛計數不受呼叫方 session 時區影響 |
| TZ-06 | 舉報／對話邊界抽查 | TZ-01 的舉報版與對話版（各取邊界對即可，不須重做全套上限） | 三表行為一致 |
| TZ-07 | 回歸不變 | 既有 B07-14a～14e、14f～14t、B07-PAR-01～05 全數重跑 | 標準順序下全數 PASS（錨定前後行為一致的直接證據） |

註：TZ-01／TZ-02 的「執行當日」須以測試執行時刻動態推導（不得寫死日期，否則隔日失效）；`created_at` 回填須經 service_role（`force_created_at_now` 只豁免 service_role，一般使用者無法自帶 `created_at`）。

### 4.2 回歸執行計畫

1. 0014 套用至全新隔離庫（PG 17.12，沿用 `rebuild-b07.sh` 模式）→ 跑 TZ-01～TZ-07 → 跑完整回歸三輪（標準、重複、新套件反序 13→12→11）→ 跑 baseline-last 探針。
2. 驗收判據：三輪皆 333／333（＋新增 TZ 項計入總數，總數須重算並登記）；TZ-03 在修復前對照庫（0001–0013）FAIL、修復後 PASS（對照實驗，證明測試有效）；物件計數：函數數不變（`CREATE OR REPLACE` 不新增函數），觸發器／索引／政策不變。

### 4.3 反序回歸預期結果（修復後）

- **反序（reverse）預期為 23 項 FAIL**（修正：初版寫「同一 5 項 FAIL」只計了已知接受部分；SEC-09 實測反序 380 PASS／23 FAIL／406，組成＝5 已知接受（R-27、R-35、R-48、G-01、R-88）＋16 基線順序假象（G-05、G-07、G-14、G-16、R-101、R-102、R-12、R-15、R-26、R-32、R-41、R-45、R-51-SR、R-84、R-96、R-99；對照庫反序亦同批出現）＋2 衍生元測試（MC-04、SR-LOCAL-13，其判定未區分順序假象）；依據見 `dbtest/stage-b/sec09/sec09-regression-results.md` §4 對帳）。時區修復不觸及全域計數斷言與 E 帳號生命週期，故不改變其中任何一項。
- **baseline-last 預期為 4 項 FAIL**（SEC-09 實測 402 PASS／4 FAIL／409：G-01、R-27、R-35、R-48，皆在已知接受 5 項內；R-88 本輪 PASS。初版寫的 329／334、同一 5 項為 SEC-08 Run 3 數字，見 §3.1，SEC-09 總數已為 409）。若實作後 baseline-last 的 FAIL 超出已知接受 5 項範圍，即為異常，須停下調查，不得以「修復副作用」帶過。
- 支援順序三輪維持 333／333（＋TZ 新增項）。
- **反序全綠（334／334）不是本輪目標**。要全綠須另立測試硬化任務（D-FINALQA-01 選項 B 的擴大版：R-27／R-35／R-48／G-01 改增量／範圍斷言，R-88 改專用 UUID），須 PM 另行批准（見 §5 決策 D-3）；在該任務完成並重跑三輪之前，D-FINALQA-01 登記維持「反序 23 項 FAIL 為預期（組成如上）」。

---

## 5. 待 PM 決定的事項

| 編號 | 事項 | 本文件立場 | 須決定的內容 |
|---|---|---|---|
| D-1 | 「每日」定義：維持 UTC 日，或改為 KST 日 | 建議維持 UTC＋方案 A 錨定；改 KST 亦可行但須重檢校準數字與文案 | **產品決策，不得由工程自行定案**。若選 KST：錨定改 `Asia/Seoul`、B07-14a～14e 量測重做、TZ-02 斷言翻轉、UI 文案更新 |
| D-2 | 是否批准 0014（UTC 顯式錨定＋TZ-01～TZ-07） | 建議批准；成本小、行為不變、消除不可見風險 | 批准／不批准；若不批准，退回方案 B（文件化已知限制） |
| D-3 | 是否開立反序 5 項 FAIL 的測試硬化任務（D-FINALQA-01 選項 B 擴大版） | 建議維持選 A（接受限制），硬化任務可排期但非 SEC-09 範圍 | 是否開立、排期、是否接受其間 baseline-last 維持已知接受 5 項內的 FAIL（SEC-09 實測 4 項） |
| D-4 | UI 文案：是否註明限額重置時刻（KST 09:00） | 建議註明（若維持 UTC 日） | 文案定稿屬 Stage C／UI V2 範圍，與本文件無關，僅提請注意 |
| D-5 | 遠端 chasing-dev 的 `current_setting('timezone')` 核查 | 須於遠端套用前以唯讀查詢核實（見 §6） | 由使用者在 Mac／Dashboard 執行唯讀查詢後回報 |

---

## 6. NOT RUN 項目及未驗證事項（本輪皆未執行，不得寫成已驗證）

1. **未改任何程式碼、未寫 0014、未跑任何測試**（任務限定唯讀分析；本機測試庫狀態未核實）。
2. **遠端 chasing-dev 時區未核查**：`SHOW timezone`／`current_setting('timezone')` 及 PG 版本未查（須遠端批准＋使用者操作；D-5）。
3. **R-35 完整逐源分解未做**：57 筆新增 audit 列中，12 號檔直寫 22 處、14 號檔直寫 10 處已確認，其餘觸發器產生列的逐源歸屬須以分解探針核實（§3.4 的「約 25 筆」為估算）。
4. **R-48／G-01 分解以靜態 grep＋算術閉合核實**（02b 5＋U2 16＋14f–14t 38＋並行腳本 17＝76；＋P6＝77），未以執行期逐套件計數探針重跑確認。
5. **HEAD 未以 git 核實**：本機 `branch/` 為檔案快照、非 git checkout；HEAD `0a3b82c9` 取自任務書，DECISIONS.md L380–393 的 D05–D10 內容已親讀核對。
6. **0014 實作、TZ 測試撰寫與執行、完整回歸重跑**：皆待 D-2 批准後由實作／回歸工作線執行；本文件只給設計。
7. **Supabase 平台方是否可能變更預設時區**：未向官方文件核實；本文件的風險評估基於「預設 UTC 且無 schema 內釘住」這一已核實的事實，不依賴平台方承諾。

---

## 附錄：證據索引

- 守衛：0003 L119–160（帖子守衛＋上限量測註解）、L344 前後（對話守衛）；0004 L205–232（舉報守衛）；0013 L160–180（PAIR 日計數步驟 6）、檔頭 L60–70（UTC 日計數規則）。
- 決策：`branch/DECISIONS.md` F-14（「每日」以 DB 時區日 UTC 計，為已知限制）、F-14-PAIR、D-FINALQA-01（含 SEC-08 更新：baseline-last 5 項 FAIL）、HQ-PM-D05–D10（L380–393）、V02-SEC-08 登記表。
- 回歸證據：`dbtest/stage-b/sec08/sec08-regression-results.md` Run 3（329／334、5 項 FAIL 逐字訊息、B07-09b PASS 親查）；`dbtest/stage-b/sec08/probe-baseline-last-20261203.log`（G-01 77／R-27 22／R-35 58／R-48 76／R-88 重複鍵）；`dbtest/stage-b/finalqa/finalqa-results.md` §2.4（初版探針 301／307、R-27 12／R-35 49／R-48 21／G-01 22）及 §4（D-FINALQA-01 決策卡）。
- 夾具來源：`dbtest/02b-fixtures.sql` L11–38（P1–P5 發布、audit 1 筆、舉報 1 筆）；`dbtest/03-rls-tests.sql` L44–49（R-48）、L284–289（R-27）、L354–359（R-35）；`dbtest/05-grant-check.sql` L77–83（G-01）、`dbtest/03c-admin-check.sql`（P6 發布）；`dbtest/09-round6b-tests.sql` L118–208（R-88 兩路徑）；`dbtest/16-b07-tests.sql` L37–53（U2 16 篇）、L526–567（14b）、L570–603（14c）、L655–675（14e）、L696–733（14f–14t 38 篇）；`dbtest/16-b07-concurrency.sh` L71／L96／L126–133／L155 起（PAR02 1 篇、PAR03 2 篇、PAR04 10 則舉報、PAR05 14 篇）；`dbtest/stage-b/sec08/probe-baseline-last-sec08.sh` L42–45（探針執行順序）。
- 時區實測：`dbtest/stage-b/rev-b07/build-rev.log:1948`（`db timezone=Etc/UTC`）；0012 快照顯式錨定：`20261202000012_favorite_snapshots.sql` L282–288（`AT TIME ZONE 'Asia/Seoul'`）。
- R02 報告：`~/workspace/goals/chasing-idol-itinerary-website/files/SEC-08-恢復交付報告.md` L60–65（完整回歸 333／333、反序探針 329／334、D-FINALQA-01 由 6 項更新為 5 項）。
